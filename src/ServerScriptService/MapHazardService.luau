-- Server-managed Map Hazards: Proximity Landmines & Practice Test Bots
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MapRegistry = require(ReplicatedStorage.Shared.MapRegistry)
local WeaponModels = require(ReplicatedStorage.Shared.WeaponModels)
local TerrainService = require(script.Parent.TerrainService)
local WeaponService = require(script.Parent.WeaponService)

local MapHazardService = {}

type MineEntry = {
	model: Model,
	body: Part,
	beacon: Part,
	timerLabel: TextLabel,
	armed: boolean,
	fuseLeft: number,
	graceLeft: number,
	vy: number,
	detonated: boolean,
	fxStyle: string?,
	settledCarveVer: number,
}

type BotEntry = {
	model: Model,
	hrp: BasePart,
	hum: Humanoid,
}

local minesFolder: Folder? = nil
local botsFolder: Folder? = nil
local gravesFolder: Folder? = nil
local mines: { MineEntry } = {}
local bots: { BotEntry } = {}
local gravestones: { { model: Model, pivot: Part, vy: number, settledCarveVer: number } } = {}
local feedbackFXRemote: RemoteEvent? = nil
local started = false

local terrainRayParams = RaycastParams.new()
terrainRayParams.FilterType = Enum.RaycastFilterType.Include
terrainRayParams.FilterDescendantsInstances = { TerrainService.getIslandFolder() }
terrainRayParams.IgnoreWater = true

local function findSurfaceY(x: number, startY: number?): number?
	local sy = startY or 88
	local hit = workspace:Raycast(Vector3.new(x, sy, Config.PLANE_Z), Vector3.new(0, -(sy + 32), 0), terrainRayParams)
	return hit and hit.Position.Y or nil
end

local function makePart(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?, canCollide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = (canCollide == nil)
	p.CanCollide = canCollide or false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function weldTo(root: BasePart, part: BasePart, offset: CFrame)
	part.Anchored = false
	part.CFrame = root.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

-- ==========================================================
-- Proximity Landmines (step near -> arm -> 3..2..1 -> Boom!)
-- ==========================================================
local function armMine(entry: MineEntry, fxStyle: string?)
	if entry.armed or entry.detonated then
		return
	end
	entry.armed = true
	entry.fxStyle = fxStyle
	entry.fuseLeft = Config.LANDMINE.FUSE_SECONDS
	entry.timerLabel.Visible = true
	entry.timerLabel.Text = tostring(math.ceil(entry.fuseLeft))
	entry.beacon.Color = Color3.fromRGB(255, 224, 62)
end

local function spawnMineAt(pos: Vector3, graceSeconds: number?, skinDef: any?)
	if not minesFolder then
		return
	end

	local m = Instance.new("Model")
	m.Name = "BoomMine"

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(0.4, 0.4, 0.4)
	body.Transparency = 1
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.CFrame = CFrame.new(pos)
	body.Parent = m
	m.PrimaryPart = body

	WeaponModels.buildGeometry(m, body, "LandMine", skinDef, false)
	m:ScaleTo(1.25)

	local beacon = (m:FindFirstChild("Sensor") :: Part?) or makePart(m, "Beacon", Vector3.new(0.85, 0.85, 0.85), Color3.fromRGB(235, 48, 42), Enum.Material.Neon, Enum.PartType.Ball)
	if not m:FindFirstChild("Sensor") then
		weldTo(body, beacon, CFrame.new(0, 0.55, 0))
	end

	local bGui = Instance.new("BillboardGui")
	bGui.Name = "MineCountdown"
	bGui.Size = UDim2.new(0, 74, 0, 46)
	bGui.StudsOffset = Vector3.zero
	bGui.StudsOffsetWorldSpace = Vector3.new(0, 2.8, 0)
	bGui.AlwaysOnTop = true
	bGui.Parent = body

	local timerLabel = Instance.new("TextLabel")
	timerLabel.Size = UDim2.new(1, 0, 1, 0)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Font = Enum.Font.SourceSansBold
	timerLabel.TextSize = 34
	timerLabel.TextColor3 = Color3.fromRGB(255, 232, 72)
	timerLabel.TextStrokeColor3 = Color3.fromRGB(10, 10, 14)
	timerLabel.TextStrokeTransparency = 0
	timerLabel.Text = ""
	timerLabel.Visible = false
	timerLabel.Parent = bGui

	m.Parent = minesFolder

	table.insert(mines, {
		model = m,
		body = body,
		beacon = beacon,
		timerLabel = timerLabel,
		armed = false,
		fuseLeft = Config.LANDMINE.FUSE_SECONDS,
		graceLeft = graceSeconds or 0,
		vy = 0,
		detonated = false,
		settledCarveVer = -1,
	})
end

local function spawnMine(x: number, startY: number?)
	local gy = if startY then findSurfaceY(x, startY) else (findSurfaceY(x, 24) or findSurfaceY(x, 60) or findSurfaceY(x, 96))
	if not gy then
		return
	end
	spawnMineAt(Vector3.new(x, gy + 0.42, Config.PLANE_Z), 0, nil)
end

function MapHazardService.placeMine(pos: Vector3, graceSeconds: number?, skinDef: any?)
	spawnMineAt(Vector3.new(pos.X, pos.Y, Config.PLANE_Z), graceSeconds or 1.4, skinDef)
end

-- Spawn a persistent 3D Gravestone monument where a player or bot was eliminated!
function MapHazardService.spawnGravestone(pos: Vector3, victimName: string, graveSkinId: string?)
	if not gravesFolder then
		gravesFolder = workspace:FindFirstChild("BoomGraves") :: Folder?
		if not gravesFolder then
			gravesFolder = Instance.new("Folder")
			gravesFolder.Name = "BoomGraves"
			gravesFolder.Parent = workspace
		end
	end
	local gy = findSurfaceY(pos.X, math.max(pos.Y + 6, 48)) or pos.Y
	local spawnPos = Vector3.new(pos.X, math.max(gy + 1.4, Config.WATER_TOP_Y + 1.5), Config.PLANE_Z)

	local m = Instance.new("Model")
	m.Name = "BoomGravestone"
	m:SetAttribute("VictimName", victimName)
	m:SetAttribute("GravestoneSkin", graveSkinId or "grave_classic")

	local pivot = Instance.new("Part")
	pivot.Name = "Pivot"
	pivot.Size = Vector3.new(0.4, 0.4, 0.4)
	pivot.Transparency = 1
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.CFrame = CFrame.new(spawnPos)
	pivot.Parent = m
	m.PrimaryPart = pivot

	WeaponModels.buildGravestone(m, pivot, graveSkinId)

	local bGui = Instance.new("BillboardGui")
	bGui.Name = "GraveTag"
	bGui.Size = UDim2.new(0, 150, 0, 32)
	bGui.StudsOffset = Vector3.zero
	bGui.StudsOffsetWorldSpace = Vector3.new(0, 3.8, 0)
	bGui.AlwaysOnTop = true
	bGui.MaxDistance = 260
	bGui.Parent = pivot

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.SourceSansBold
	lbl.TextSize = 18
	lbl.TextColor3 = Color3.fromRGB(255, 240, 188)
	lbl.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	lbl.TextStrokeTransparency = 0
	lbl.Text = "R.I.P. · " .. victimName
	lbl.Parent = bGui

	m.Parent = gravesFolder
	table.insert(gravestones, { model = m, pivot = pivot, vy = 0, settledCarveVer = -1 })
end

-- ==========================================================
-- Cartoon Practice Test Bots (pure Parts -> zero HTTP 403 risk!)
-- ==========================================================
local function attachBotTag(head: BasePart, humanoid: Humanoid, displayName: string)
	local gui = Instance.new("BillboardGui")
	gui.Name = "WormsTag"
	gui.Size = UDim2.new(0, 156, 0, 46)
	gui.StudsOffset = Vector3.zero
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4.8, 0) -- floats cleanly ABOVE bot head & antenna!
	gui.AlwaysOnTop = true
	gui.MaxDistance = 320
	gui.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 22)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = displayName
	nameLabel.TextColor3 = Color3.fromRGB(255, 210, 128)
	nameLabel.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	nameLabel.TextStrokeTransparency = 0
	nameLabel.Font = Enum.Font.SourceSansBold
	nameLabel.TextSize = 18
	nameLabel.Parent = gui

	local hpBg = Instance.new("Frame")
	hpBg.AnchorPoint = Vector2.new(0.5, 0)
	hpBg.Position = UDim2.new(0.5, 0, 0, 24)
	hpBg.Size = UDim2.new(0, 88, 0, 18)
	hpBg.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	hpBg.BorderSizePixel = 0
	hpBg.Parent = gui

	local hpBgCorner = Instance.new("UICorner")
	hpBgCorner.CornerRadius = UDim.new(0, 6)
	hpBgCorner.Parent = hpBg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = 1.6
	stroke.Parent = hpBg

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.new(1, -2, 1, -2)
	hpFill.Position = UDim2.new(0, 1, 0, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(78, 224, 88)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 5)
	fillCorner.Parent = hpFill

	local hpText = Instance.new("TextLabel")
	hpText.Size = UDim2.new(1, 0, 1, 0)
	hpText.BackgroundTransparency = 1
	hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpText.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	hpText.TextStrokeTransparency = 0
	hpText.Font = Enum.Font.SourceSansBold
	hpText.TextSize = 15
	hpText.Text = tostring(math.floor(humanoid.Health))
	hpText.Parent = hpBg

	local function refresh()
		local pct = math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1)
		hpFill.Size = UDim2.new(pct, -2, 1, -2)
		hpText.Text = tostring(math.max(0, math.floor(humanoid.Health + 0.5)))
		if pct > 0.55 then
			hpFill.BackgroundColor3 = Color3.fromRGB(78, 224, 88)
		elseif pct > 0.25 then
			hpFill.BackgroundColor3 = Color3.fromRGB(255, 200, 48)
		else
			hpFill.BackgroundColor3 = Color3.fromRGB(240, 62, 52)
		end
	end
	humanoid.HealthChanged:Connect(refresh)
	refresh()
end

local function spawnBot(spec: { name: string, x: number, startY: number?, color: Color3 })
	if not botsFolder then
		return
	end
	local gy = findSurfaceY(spec.x, spec.startY or 62) or findSurfaceY(spec.x, 62)
	local spawnPos = Vector3.new(spec.x, (gy or Config.SPAWN_Y) + 3.2, Config.PLANE_Z)

	local bot = Instance.new("Model")
	bot.Name = "PracticeBot"
	bot.Parent = botsFolder

	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = Vector3.new(2.0, 2.2, 1.4)
	hrp.Transparency = 1
	hrp.Anchored = false
	hrp.CanCollide = true
	hrp.CanQuery = true
	hrp.CanTouch = false
	hrp.CFrame = CFrame.new(spawnPos) * CFrame.Angles(0, math.pi * 0.5, 0) -- face left toward player!
	hrp.Parent = bot
	bot.PrimaryPart = hrp

	local torso = makePart(bot, "Torso", Vector3.new(2.0, 2.1, 1.15), spec.color, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	torso.CanQuery = true
	weldTo(hrp, torso, CFrame.new(0, 0, 0))

	local targetRing = makePart(bot, "TargetRing", Vector3.new(0.18, 1.35, 1.35), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	weldTo(hrp, targetRing, CFrame.new(0, 0.1, -0.56) * CFrame.Angles(0, math.rad(90), 0))
	local targetDot = makePart(bot, "TargetDot", Vector3.new(0.2, 0.65, 0.65), Color3.fromRGB(235, 52, 46), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	weldTo(hrp, targetDot, CFrame.new(0, 0.1, -0.58) * CFrame.Angles(0, math.rad(90), 0))

	local head = makePart(bot, "Head", Vector3.new(1.55, 1.55, 1.55), Color3.fromRGB(255, 224, 112), Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
	head.CanQuery = true
	weldTo(hrp, head, CFrame.new(0, 1.85, 0))

	-- Cute cartoon eyes + antenna bobber
	weldTo(hrp, makePart(bot, "EyeL", Vector3.new(0.24, 0.34, 0.16), Color3.fromRGB(18, 22, 28), Enum.Material.SmoothPlastic), CFrame.new(-0.3, 1.95, -0.7))
	weldTo(hrp, makePart(bot, "EyeR", Vector3.new(0.24, 0.34, 0.16), Color3.fromRGB(18, 22, 28), Enum.Material.SmoothPlastic), CFrame.new(0.3, 1.95, -0.7))
	weldTo(hrp, makePart(bot, "Antenna", Vector3.new(0.14, 0.85, 0.14), Color3.fromRGB(72, 82, 98), Enum.Material.Metal), CFrame.new(0, 2.9, 0))
	weldTo(hrp, makePart(bot, "Bobber", Vector3.new(0.45, 0.45, 0.45), spec.color, Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, 3.35, 0))

	-- Arms & legs (massless visual limbs so knockback flies crisply!)
	weldTo(hrp, makePart(bot, "ArmL", Vector3.new(0.68, 1.75, 0.68), spec.color, Enum.Material.SmoothPlastic), CFrame.new(-1.35, 0.05, 0))
	weldTo(hrp, makePart(bot, "ArmR", Vector3.new(0.68, 1.75, 0.68), spec.color, Enum.Material.SmoothPlastic), CFrame.new(1.35, 0.05, 0))
	weldTo(hrp, makePart(bot, "LegL", Vector3.new(0.75, 1.55, 0.75), Color3.fromRGB(48, 56, 72), Enum.Material.SmoothPlastic), CFrame.new(-0.5, -1.75, 0))
	weldTo(hrp, makePart(bot, "LegR", Vector3.new(0.75, 1.55, 0.75), Color3.fromRGB(48, 56, 72), Enum.Material.SmoothPlastic), CFrame.new(0.5, -1.75, 0))

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = Config.BOTS.MAX_HEALTH
	hum.Health = Config.BOTS.MAX_HEALTH
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.AutoRotate = false
	hum.HipHeight = 1.45
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = bot

	local hl = Instance.new("Highlight")
	hl.Name = "CartoonOutline"
	hl.Adornee = bot
	hl.FillTransparency = 1
	hl.OutlineColor = Color3.fromRGB(16, 20, 28)
	hl.OutlineTransparency = 0.08
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = bot

	attachBotTag(head, hum, spec.name)
	table.insert(bots, { model = bot, hrp = hrp, hum = hum })

	hum.Died:Connect(function()
		task.delay(0.45, function()
			if bot.Parent then
				bot:Destroy()
			end
		end)
	end)
end

-- Check chain-reaction blasts triggering nearby mines!
function MapHazardService.onExplosion(pos: Vector3, radius: number, fxStyle: string?)
	local trigR = radius + 4.5
	for _, entry in mines do
		if not entry.detonated and entry.model.Parent then
			local d = Vector2.new(entry.body.Position.X - pos.X, entry.body.Position.Y - pos.Y).Magnitude
			if d <= trigR then
				armMine(entry, fxStyle)
				-- Hurry up chain-reaction fuse slightly for hilarious combos!
				entry.fuseLeft = math.min(entry.fuseLeft, 1.25)
			end
		end
	end
end

function MapHazardService.reset()
	table.clear(mines)
	table.clear(bots)
	table.clear(gravestones)
	if minesFolder then
		minesFolder:ClearAllChildren()
	end
	if botsFolder then
		botsFolder:ClearAllChildren()
	end
	if gravesFolder then
		gravesFolder:ClearAllChildren()
	end

	local mapDef = TerrainService.getCurrentMap()
	local mineList = mapDef.mineXs or Config.LANDMINE.SPAWN_XS
	local mineStarts = mapDef.mineStarts
	for i, x in mineList do
		spawnMine(x, if mineStarts then mineStarts[i] else nil)
	end
	for _, spec in (mapDef.botSpawns or Config.BOTS.SPAWNS) do
		spawnBot(spec)
	end
end

function MapHazardService.init(fbRemote: RemoteEvent)
	feedbackFXRemote = fbRemote

	minesFolder = workspace:FindFirstChild("BoomMines") :: Folder?
	if not minesFolder then
		minesFolder = Instance.new("Folder")
		minesFolder.Name = "BoomMines"
		minesFolder.Parent = workspace
	end

	botsFolder = workspace:FindFirstChild("BoomBots") :: Folder?
	if not botsFolder then
		botsFolder = Instance.new("Folder")
		botsFolder.Name = "BoomBots"
		botsFolder.Parent = workspace
	end

	gravesFolder = workspace:FindFirstChild("BoomGraves") :: Folder?
	if not gravesFolder then
		gravesFolder = Instance.new("Folder")
		gravesFolder.Name = "BoomGraves"
		gravesFolder.Parent = workspace
	end

	WeaponService.setExplosionHook(MapHazardService.onExplosion)
	WeaponService.setPlaceMineHook(MapHazardService.placeMine)
	-- Wait 2 simulation steps so Terrain voxel collision broadphase is ready before spawning mines & bots
	task.spawn(function()
		RunService.Heartbeat:Wait()
		RunService.Heartbeat:Wait()
		MapHazardService.reset()
	end)

	if started then
		return
	end
	started = true

	local mineProxAccum = 0
	local charCache = setmetatable({}, { __mode = "k" }) :: any
	local function getCharPair(char: Model): (BasePart?, Humanoid?)
		local rec = charCache[char]
		if not rec or not rec.hrp.Parent or not rec.hum.Parent then
			local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char:FindFirstChildOfClass("Humanoid")
			if not hrp or not hum then
				return nil, nil
			end
			rec = { hrp = hrp, hum = hum }
			charCache[char] = rec
		end
		return rec.hrp, rec.hum
	end

	RunService.Heartbeat:Connect(function(dt)
		local curMap = TerrainService.getCurrentMap()
		local hasWater = (curMap.hasWater ~= false)
		local deathY = if hasWater then Config.WATER_DEATH_Y else -48
		local curCarveVer = TerrainService.getCarveVersion()
		local now = os.clock()

		-- 1) Keep bots pinned to 2.5D Z=0 plane & check death plane (cached array -> zero GetChildren/FindFirstChild!)
		for i = #bots, 1, -1 do
			local b = bots[i]
			if not b.model.Parent or b.hum.Health <= 0 then
				if not b.model.Parent then
					table.remove(bots, i)
				end
				continue
			end
			local bPos = b.hrp.Position
			local bwz = MapRegistry.getWaterZoneAt(curMap, bPos.X, bPos.Y + 0.6)
			if bwz and bPos.Y <= bwz.topY - 0.5 then
				b.hum.Health = 0
				if feedbackFXRemote then
					feedbackFXRemote:FireAllClients("splash", Vector3.new(bPos.X, bwz.topY, Config.PLANE_Z))
				end
				continue
			elseif bPos.Y <= deathY then
				b.hum.Health = 0
				if hasWater and feedbackFXRemote then
					feedbackFXRemote:FireAllClients("splash", Vector3.new(bPos.X, Config.WATER_TOP_Y, Config.PLANE_Z))
				end
				continue
			end
			if math.abs(bPos.Z - Config.PLANE_Z) > 0.25 then
				b.hrp.CFrame = CFrame.new(bPos.X, bPos.Y, Config.PLANE_Z) * b.hrp.CFrame.Rotation
				local v = b.hrp.AssemblyLinearVelocity
				b.hrp.AssemblyLinearVelocity = Vector3.new(v.X, v.Y, 0)
			end
		end

		mineProxAccum += dt
		local runMineProx = (mineProxAccum >= 0.065)
		if runMineProx then
			mineProxAccum = 0
		end

		-- 2) Update proximity mines (0 idle raycasts when terrain hasn't carved; 15Hz proximity checks!)
		for i = #mines, 1, -1 do
			local entry = mines[i]
			if entry.detonated or not entry.model.Parent then
				table.remove(mines, i)
				continue
			end

			local pos = entry.body.Position
			if entry.vy ~= 0 or entry.settledCarveVer ~= curCarveVer then
				local hit = workspace:Raycast(pos + Vector3.new(0, 0.4, 0), Vector3.new(0, -1.15, 0), terrainRayParams)
				if not hit then
					entry.settledCarveVer = -1
					entry.vy -= 56 * dt
					local nextY = pos.Y + entry.vy * dt
					local mwz = MapRegistry.getWaterZoneAt(curMap, pos.X, nextY)
					if mwz and nextY <= mwz.topY - 0.3 then
						entry.detonated = true
						entry.model:Destroy()
						table.remove(mines, i)
						if feedbackFXRemote then
							feedbackFXRemote:FireAllClients("splash", Vector3.new(pos.X, mwz.topY, Config.PLANE_Z))
						end
						continue
					elseif nextY <= deathY then
						entry.detonated = true
						entry.model:Destroy()
						table.remove(mines, i)
						if hasWater and feedbackFXRemote then
							feedbackFXRemote:FireAllClients("splash", Vector3.new(pos.X, Config.WATER_TOP_Y, Config.PLANE_Z))
						end
						continue
					end
					entry.model:PivotTo(CFrame.new(pos.X, nextY, Config.PLANE_Z))
				else
					entry.vy = 0
					entry.settledCarveVer = curCarveVer
					local targetY = hit.Position.Y + 0.42
					if math.abs(pos.Y - targetY) > 0.12 then
						entry.model:PivotTo(CFrame.new(pos.X, targetY, Config.PLANE_Z))
					end
				end
			end

			if not entry.armed then
				if entry.graceLeft > 0 then
					entry.graceLeft = math.max(0, entry.graceLeft - dt)
					entry.beacon.Color = Color3.fromRGB(112, 224, 168)
					continue
				end
				local triggered = false
				if runMineProx then
					local trigRSq = Config.LANDMINE.TRIGGER_RADIUS * Config.LANDMINE.TRIGGER_RADIUS
					for _, p in Players:GetPlayers() do
						if p:GetAttribute("GameState") ~= "Match" or not p.Character then
							continue
						end
						local pHrp, pHum = getCharPair(p.Character)
						if pHrp and pHum and pHum.Health > 0 then
							local dx, dy = pHrp.Position.X - pos.X, pHrp.Position.Y - pos.Y
							if (dx * dx + dy * dy) <= trigRSq then
								triggered = true
								break
							end
						end
					end
					if not triggered then
						for _, b in bots do
							if b.model.Parent and b.hum.Health > 0 then
								local dx, dy = b.hrp.Position.X - pos.X, b.hrp.Position.Y - pos.Y
								if (dx * dx + dy * dy) <= trigRSq then
									triggered = true
									break
								end
							end
						end
					end
				end
				if triggered then
					armMine(entry)
				else
					local idlePulse = math.sin(now * 3.0 + i) > 0.35
					entry.beacon.Color = if idlePulse then Color3.fromRGB(255, 78, 62) else Color3.fromRGB(168, 32, 30)
				end
			else
				entry.fuseLeft -= dt
				local rem = math.max(0, entry.fuseLeft)
				entry.timerLabel.Text = tostring(math.max(1, math.ceil(rem)))
				local blink = math.sin(now * (10 + (Config.LANDMINE.FUSE_SECONDS - rem) * 14)) > 0
				entry.beacon.Color = if blink then Color3.fromRGB(255, 245, 92) else Color3.fromRGB(255, 38, 32)
				entry.timerLabel.TextColor3 = if rem < 1.1 then Color3.fromRGB(255, 92, 68) else Color3.fromRGB(255, 240, 96)

				if entry.fuseLeft <= 0 then
					entry.detonated = true
					local blastPos = entry.body.Position
					entry.model:Destroy()
					table.remove(mines, i)
					local blastCfg = Config.LANDMINE
					if entry.fxStyle == "ice" then
						blastCfg = table.clone(Config.LANDMINE)
						blastCfg.FX_STYLE = "ice"
						blastCfg.FREEZE_ON_DAMAGE = true
						blastCfg.FREEZE_SKIP_TURNS = Config.FREEZE_STATUS.DEFAULT_SKIP_TURNS
					end
					WeaponService.detonateAt(blastPos, blastCfg, nil, false)
				end
			end
		end

		-- 3) Let gravestones fall cleanly onto terrain ONLY when terrain carves underneath!
		for i = #gravestones, 1, -1 do
			local g = gravestones[i]
			if not g.model.Parent then
				table.remove(gravestones, i)
				continue
			end
			if g.vy ~= 0 or g.settledCarveVer ~= curCarveVer then
				local gp = g.pivot.Position
				local hit = workspace:Raycast(gp + Vector3.new(0, 0.5, 0), Vector3.new(0, -2.0, 0), terrainRayParams)
				if not hit then
					g.settledCarveVer = -1
					g.vy -= 52 * dt
					local ny = gp.Y + g.vy * dt
					if ny <= deathY - 2 then
						g.model:Destroy()
						table.remove(gravestones, i)
					else
						g.model:PivotTo(CFrame.new(gp.X, ny, Config.PLANE_Z))
					end
				else
					g.vy = 0
					g.settledCarveVer = curCarveVer
					local ty = hit.Position.Y + 1.38
					if math.abs(gp.Y - ty) > 0.14 then
						g.model:PivotTo(CFrame.new(gp.X, ty, Config.PLANE_Z))
					end
				end
			end
		end
	end)
end

return MapHazardService
