-- Optimized Concurrent Priority Preloader for Boom Squad!
-- Eliminates serial batch-barrier stalls: runs a single 24-worker pool across ALL 157 Blender models
-- (65 default Weapon/Env + 92 Skin System v2), publishes live progress attributes for Loading Skeleton UI!
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponMeshData = require(Shared:WaitForChild("WeaponMeshData"))
local SkinsFolder = Shared:WaitForChild("Skins")
local SkinDesignSystem = require(SkinsFolder:WaitForChild("SkinDesignSystem"))
local SkinRegistry = require(SkinsFolder:WaitForChild("SkinRegistry"))

local folder = ReplicatedStorage:FindFirstChild("WeaponMeshes")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "WeaponMeshes"
	folder.Parent = ReplicatedStorage
end

local skinFolder = ReplicatedStorage:FindFirstChild("SkinMeshes")
if not skinFolder then
	skinFolder = Instance.new("Folder")
	skinFolder.Name = "SkinMeshes"
	skinFolder.Parent = ReplicatedStorage
end

-- Helper: normalize legacy default Blender models (180° Y-flip unless NO_FLIP_Y)
local function normalizeWeaponModel(wName: string, container: Instance): Model?
	local model = Instance.new("Model")
	model.Name = wName

	local isEnvProp = (string.sub(wName, 1, 4) == "Env_")
	local parts: { MeshPart } = {}
	for _, d in container:GetDescendants() do
		if d:IsA("MeshPart") then
			local clone = d:Clone()
			clone.Anchored = true
			clone.CanCollide = false
			clone.CanQuery = false
			clone.CanTouch = false
			clone.Massless = true
			clone.CastShadow = isEnvProp
			clone.Parent = model
			table.insert(parts, clone)
		end
	end
	if #parts == 0 then
		model:Destroy()
		return nil
	end

	WeaponMeshData.applyPaletteAndSkin(model, wName, nil, false)

	local cf = model:GetBoundingBox()
	local pivotOffset = WeaponMeshData.PIVOT_OFFSET[wName] or CFrame.new()
	local flipY = if WeaponMeshData.NO_FLIP_Y and WeaponMeshData.NO_FLIP_Y[wName] then CFrame.new() else CFrame.Angles(0, math.pi, 0)
	local invTransform = pivotOffset * flipY * cf:Inverse()

	local pivot = Instance.new("Part")
	pivot.Name = "MeshPivot"
	pivot.Size = Vector3.new(0.2, 0.2, 0.2)
	pivot.Transparency = 1
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.Massless = true
	pivot.CFrame = CFrame.new()
	pivot.Parent = model
	model.PrimaryPart = pivot

	for _, mp in parts do
		mp.CFrame = invTransform * mp.CFrame
	end
	return model
end

-- Helper: normalize Skin System v2 Blender models (NO 180° Y-flip, preserves embedded UV TextureID!)
local function normalizeSkinV2Model(assetName: string, container: Instance, packId: string?): Model?
	local model = Instance.new("Model")
	model.Name = assetName
	local pack = if packId then SkinRegistry.getPack(packId) else nil
	local ov = SkinDesignSystem.buildPackOverrides(pack)

	local parts: { MeshPart } = {}
	for _, d in container:GetDescendants() do
		if d:IsA("MeshPart") then
			local clone = d:Clone()
			clone.Anchored = true
			clone.CanCollide = false
			clone.CanQuery = false
			clone.CanTouch = false
			clone.Massless = true
			clone.CastShadow = false
			SkinDesignSystem.applyPartStyle(clone, ov)
			clone.Parent = model
			table.insert(parts, clone)
		end
	end
	if #parts == 0 then
		model:Destroy()
		return nil
	end

	local cf = model:GetBoundingBox()
	local inv = cf:Inverse()

	local pivot = Instance.new("Part")
	pivot.Name = "MeshPivot"
	pivot.Size = Vector3.new(0.2, 0.2, 0.2)
	pivot.Transparency = 1
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.Massless = true
	pivot.CFrame = CFrame.new()
	pivot.Parent = model
	model.PrimaryPart = pivot

	for _, mp in parts do
		mp.CFrame = inv * mp.CFrame
	end
	return model
end

-- Build single prioritized work queue:
--   Priority 1: WeaponMeshes (30 weapons + env/proj/props)
--   Priority 2: SkinMeshes Hero Items (Bazooka/Grenade/Bat/AirDrop/Rocket/Accent/Grave)
--   Priority 3: SkinMeshes Finisher Props
type Job = {
	kind: string, -- "weapon" | "skin"
	name: string,
	id: number,
	packId: string?,
	prio: number,
}

local queue: { Job } = {}
local totalWeapons = 0
local totalSkins = 0

for wName, id in WeaponMeshData.ASSET_IDS do
	table.insert(queue, { kind = "weapon", name = wName, id = id, prio = 1 })
	totalWeapons += 1
end
if WeaponMeshData.PROP_ASSET_IDS then
	for pName, id in WeaponMeshData.PROP_ASSET_IDS do
		table.insert(queue, { kind = "weapon", name = pName, id = id, prio = 1 })
		totalWeapons += 1
	end
end
for _, entry in SkinRegistry.getAllAssetEntries() do
	local isFin = string.find(entry.name, "_Fin_", 1, true) ~= nil
	table.insert(queue, {
		kind = "skin",
		name = entry.name,
		id = entry.id,
		packId = entry.packId,
		prio = if isFin then 3 else 2,
	})
	totalSkins += 1
end
table.sort(queue, function(a, b)
	if a.prio ~= b.prio then return a.prio < b.prio end
	return a.name < b.name
end)

local totalAll = #queue
local loadedAll = 0
local loadedWeapons = 0
local loadedSkins = 0
local lastReportedPct = -1

ReplicatedStorage:SetAttribute("WeaponMeshesReady", false)
ReplicatedStorage:SetAttribute("SkinMeshesReady", false)
ReplicatedStorage:SetAttribute("LoadStage", "weapons")
ReplicatedStorage:SetAttribute("LoadTotal", totalAll)
ReplicatedStorage:SetAttribute("LoadLoaded", 0)
ReplicatedStorage:SetAttribute("LoadProgress", 0)

local startT = os.clock()

local function markDone(job: Job)
	loadedAll += 1
	if job.kind == "weapon" then
		loadedWeapons += 1
		if loadedWeapons >= totalWeapons and not ReplicatedStorage:GetAttribute("WeaponMeshesReady") then
			ReplicatedStorage:SetAttribute("WeaponMeshesReady", true)
			ReplicatedStorage:SetAttribute("LoadStage", "skins")
			print(string.format("[WeaponMeshPreloader] Ready: %d / %d in %.2fs", #folder:GetChildren(), totalWeapons, os.clock() - startT))
		end
	else
		loadedSkins += 1
		if loadedSkins >= totalSkins and not ReplicatedStorage:GetAttribute("SkinMeshesReady") then
			ReplicatedStorage:SetAttribute("SkinMeshesReady", true)
			print(string.format("[SkinV2Preloader] Ready: %d / %d in %.2fs", #skinFolder:GetChildren(), totalSkins, os.clock() - startT))
		end
	end

	local pct = math.floor((loadedAll / math.max(1, totalAll)) * 100)
	if pct >= lastReportedPct + 2 or loadedAll == totalAll then
		lastReportedPct = pct
		ReplicatedStorage:SetAttribute("LoadLoaded", loadedAll)
		ReplicatedStorage:SetAttribute("LoadProgress", loadedAll / math.max(1, totalAll))
	end
end

local function processJob(job: Job)
	local targetFolder = if job.kind == "weapon" then folder else skinFolder
	if not targetFolder:FindFirstChild(job.name) then
		local ok, loaded = pcall(function()
			return InsertService:LoadAsset(job.id)
		end)
		if ok and loaded then
			local norm = if job.kind == "weapon"
				then normalizeWeaponModel(job.name, loaded)
				else normalizeSkinV2Model(job.name, loaded, job.packId)
			loaded:Destroy()
			if norm then
				norm.Parent = targetFolder
			end
		else
			warn(string.format("[Preloader] Failed %s (%d): %s", job.name, job.id, tostring(loaded)))
		end
	end
	markDone(job)
end

-- Concurrent worker pool (NO batch barriers — fast assets immediately free their slot!)
local WORKERS = 24
local nextIdx = 1
local activeWorkers = 0

for _ = 1, math.min(WORKERS, totalAll) do
	activeWorkers += 1
	task.spawn(function()
		while true do
			local idx = nextIdx
			if idx > totalAll then break end
			nextIdx += 1
			processJob(queue[idx])
		end
		activeWorkers -= 1
	end)
end

while activeWorkers > 0 do
	task.wait(0.05)
end

-- Guarantee ready flags even if a single asset failed transiently
ReplicatedStorage:SetAttribute("WeaponMeshesReady", true)
ReplicatedStorage:SetAttribute("SkinMeshesReady", true)
ReplicatedStorage:SetAttribute("LoadLoaded", totalAll)
ReplicatedStorage:SetAttribute("LoadProgress", 1)
ReplicatedStorage:SetAttribute("LoadStage", "ready")
print(string.format("[Preloader] ALL COMPLETE: %d/%d weapons + %d/%d skins in %.2fs!",
	#folder:GetChildren(), totalWeapons, #skinFolder:GetChildren(), totalSkins, os.clock() - startT))
