-- Shared 3D weapon & gadget geometry builder (single source of truth for BOTH in-game BoomWeapon AND ArsenalPanel ViewportFrames!)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WeaponMeshData = require(script.Parent:WaitForChild("WeaponMeshData"))
local SkinRuntime = require(script.Parent:WaitForChild("Skins"):WaitForChild("SkinRuntime"))

local WeaponModels = {}

-- Check if the preloaded Blender MeshPart template for `wName` is ready in ReplicatedStorage.WeaponMeshes
local function tryBuildFromMeshTemplate(model: Model, pivot: BasePart, wName: string, skinDef: any?, anchorForPreview: boolean?): boolean
	local folder = ReplicatedStorage:FindFirstChild("WeaponMeshes")
	local tmpl = folder and folder:FindFirstChild(wName)
	if not tmpl or not tmpl:IsA("Model") then
		return false
	end

	local applyTint, primaryCol, accentCol, primaryMat, accentMat, trimCol = WeaponModels.getSkinStyle(skinDef, wName)
	local clonedMeshes: { MeshPart } = {}
	for _, desc in tmpl:GetChildren() do
		if desc:IsA("MeshPart") then
			local mp = desc:Clone()
			mp.CanCollide = false
			mp.CanQuery = false
			mp.CanTouch = false
			mp.Massless = true
			mp.Anchored = anchorForPreview and true or false
			-- Template MeshParts already sit in local space relative to (0,0,0) pivot
			mp.CFrame = pivot.CFrame * desc.CFrame
			mp.Parent = model
			if not anchorForPreview then
				local w = Instance.new("WeldConstraint")
				w.Part0 = pivot
				w.Part1 = mp
				w.Parent = mp
			end
			table.insert(clonedMeshes, mp)
		end
	end
	if #clonedMeshes == 0 then
		return false
	end

	WeaponMeshData.applyPaletteAndSkin(model, wName, skinDef, applyTint, primaryCol, accentCol, primaryMat, accentMat, trimCol)
	return true
end

local function makePart(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function weldTo(root: BasePart, part: BasePart, offset: CFrame, anchorForPreview: boolean?, transparency: number?)
	part.CFrame = root.CFrame * offset
	if transparency ~= nil then
		part.Transparency = transparency
	end
	if anchorForPreview then
		part.Anchored = true
		return
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

-- Shared skin tint & material rules (single source of truth for held weapons, previews & projectiles!)
function WeaponModels.getSkinStyle(skinDef: any?, wName: string?): (boolean, Color3?, Color3?, Enum.Material, Enum.Material, Color3?)
	local applyTint = skinDef and skinDef.Id ~= "w_classic" and (skinDef.WeaponType == "All" or (wName ~= nil and skinDef.WeaponType == wName))
	local primaryCol = if applyTint and skinDef.Primary then skinDef.Primary else nil
	local accentCol = if applyTint and skinDef.Accent then skinDef.Accent else nil
	local trimCol = if applyTint and skinDef.Trim then skinDef.Trim else nil
	local accentMat = if applyTint and skinDef.Material == "Metal" then Enum.Material.Metal
		else Enum.Material.SmoothPlastic
	local primaryMat = if applyTint and skinDef.Material == "Metal" then Enum.Material.Metal else Enum.Material.SmoothPlastic
	return applyTint and true or false, primaryCol, accentCol, primaryMat, accentMat, trimCol
end

-- Attach 3D SHAPE-CHANGING SKIN SILHOUETTES (wings, crown, bow, horns, acid tanks, halo ring, rails, spikes, ice crown)
-- scaled automatically to fit ANY weapon, rocket, warhead, bomb, or sub-munition!
function WeaponModels.applySkinSilhouettes(model: Model, pivot: BasePart, skinDef: any?, anchorForPreview: boolean?, skipSparkle: boolean?, wName: string?)
	local applyTint, primaryCol, accentCol = WeaponModels.getSkinStyle(skinDef, wName)
	if not applyTint then
		return
	end
	if skinDef and skinDef.IsV2 then
		SkinRuntime.attachSharedAccent(model, pivot, skinDef.Id, anchorForPreview)
		return
	end

	local skinDefV2 = skinDef and skinDef.IsV2
	if skinDefV2 then
		SkinRuntime.attachSharedAccent(model, pivot, skinDef.Id, anchorForPreview)
		return
	end
	-- All legacy non-Christmas skins have been wiped; only w_classic default remains outside Skin v2!
end

-- Build a crisp 3D Explosion Skin sculptural icon for ViewportFrames (never relies on Particles!)
function WeaponModels.buildExplosionPreview(model: Model, pivot: BasePart, expDef: any?, anchorForPreview: boolean?)
	local coreCol = (expDef and expDef.Core) or Color3.fromRGB(255, 252, 198)
	local midCol = (expDef and expDef.Mid) or Color3.fromRGB(255, 118, 28)
	local ringCol = (expDef and expDef.Ring) or Color3.fromRGB(255, 214, 72)
	local smokeCol = (expDef and expDef.Smoke) or Color3.fromRGB(82, 86, 94)
	local eId = (expDef and expDef.Id) or "exp_classic"

	weldTo(pivot, makePart(model, "Core", Vector3.new(1.5, 1.5, 1.5), coreCol, Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, 0.1, 0), anchorForPreview)
	weldTo(pivot, makePart(model, "Ring", Vector3.new(0.24, 3.25, 3.25), ringCol, Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0, 0.05, 0) * CFrame.Angles(math.rad(68), math.rad(16), 0), anchorForPreview)
	for i = 0, 5 do
		local a = i * (math.pi * 2 / 6)
		weldTo(pivot, makePart(model, "Puff" .. i, Vector3.new(1.05, 1.05, 1.05), if i % 2 == 0 then midCol else smokeCol, if i % 2 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(math.cos(a) * 1.15, math.sin(a) * 0.92 + 0.05, math.sin(a * 2) * 0.45), anchorForPreview)
	end

	if eId == "exp_frost" then
		for i = 0, 3 do
			local a = i * math.pi * 0.5 + math.pi * 0.25
			weldTo(pivot, makePart(model, "Shard" .. i, Vector3.new(0.32, 1.6, 0.32), coreCol, Enum.Material.Ice), CFrame.new(math.cos(a) * 1.25, math.sin(a) * 1.25 + 0.1, 0.35) * CFrame.Angles(0, 0, a - math.pi * 0.5), anchorForPreview)
		end
	elseif eId == "exp_galaxy" then
		weldTo(pivot, makePart(model, "Ring2", Vector3.new(0.2, 3.6, 3.6), midCol, Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0, 0.05, 0) * CFrame.Angles(math.rad(-54), math.rad(38), 0), anchorForPreview)
	elseif eId == "exp_sakura" then
		for i = 0, 4 do
			local a = i * (math.pi * 2 / 5)
			weldTo(pivot, makePart(model, "Petal" .. i, Vector3.new(1.15, 0.16, 0.62), midCol, Enum.Material.Neon), CFrame.new(math.cos(a) * 1.4, math.sin(a) * 1.15 + 0.1, 0.42) * CFrame.Angles(0.3, 0.2, a), anchorForPreview)
		end
	elseif eId == "exp_gold" then
		for i = 0, 3 do
			local a = i * math.pi * 0.5
			weldTo(pivot, makePart(model, "Coin" .. i, Vector3.new(0.22, 0.85, 0.85), ringCol, Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(math.cos(a) * 1.5, math.sin(a) * 1.2 + 0.15, 0.38) * CFrame.Angles(0.4, 0.6, a), anchorForPreview)
		end
	elseif eId == "exp_toxic" then
		for i = 0, 3 do
			local a = i * math.pi * 0.5 + 0.4
			weldTo(pivot, makePart(model, "Bub" .. i, Vector3.new(0.68, 0.68, 0.68), ringCol, Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(math.cos(a) * 1.45, math.sin(a) * 1.3 + 0.2, 0.32), anchorForPreview)
		end
	end
end

local GRAVE_MESH_MAP = {
	grave_classic = { name = "Grave_Classic", scale = 1.48, glow = nil },
}

-- Build 6 distinct 3D Gravestone / Tombstone monuments (single source of truth!)
function WeaponModels.buildGravestone(model: Model, pivot: BasePart, graveId: string?, anchorForPreview: boolean?)
	local gId = graveId or "grave_classic"
	local skipLight = anchorForPreview == true
	-- Skin v2 UV-textured Blender Gravestone Monument override!
	if SkinRuntime.tryBuildGravestone(model, pivot, gId, anchorForPreview) then
		if not skipLight then
			local gl = Instance.new("PointLight")
			gl.Color = Color3.fromRGB(255, 214, 118)
			gl.Brightness = 3.2
			gl.Range = 18
			gl.Parent = pivot
		end
		return
	end
	local gSpec = GRAVE_MESH_MAP[gId] or GRAVE_MESH_MAP.grave_classic
	if WeaponMeshData.attachToPivot(model, pivot, gSpec.name, gSpec.scale, anchorForPreview, not anchorForPreview) then
		WeaponMeshData.applyPaletteAndSkin(model, gSpec.name, nil, false)
		if not skipLight and gSpec.glow then
			local gl = Instance.new("PointLight")
			gl.Color = gSpec.glow
			gl.Brightness = 3.0
			gl.Range = 16
			gl.Parent = pivot
		end
		return
	end
	if gId == "grave_gold" then
		-- Unmistakable 2-handled Champion Trophy Cup on tiered marble base + floating crown!
		weldTo(pivot, makePart(model, "BaseTier1", Vector3.new(3.2, 0.55, 2.2), Color3.fromRGB(36, 38, 48), Enum.Material.Slate), CFrame.new(0, -1.15, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "BaseTier2", Vector3.new(2.2, 0.5, 1.6), Color3.fromRGB(56, 48, 38), Enum.Material.Metal), CFrame.new(0, -0.68, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Plaque", Vector3.new(1.3, 0.36, 0.14), Color3.fromRGB(255, 224, 92), Enum.Material.Neon), CFrame.new(0, -0.68, 0.82), anchorForPreview)
		weldTo(pivot, makePart(model, "Stem", Vector3.new(0.75, 0.95, 0.75), Color3.fromRGB(238, 186, 38), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, -0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "CupLower", Vector3.new(1.05, 1.65, 1.65), Color3.fromRGB(255, 208, 48), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, 0.72, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "CupUpper", Vector3.new(1.25, 2.25, 2.25), Color3.fromRGB(255, 218, 62), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, 1.45, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "CupRim", Vector3.new(0.28, 2.48, 2.48), Color3.fromRGB(255, 240, 128), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0, 2.08, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		for _, side in { -1, 1 } do
			weldTo(pivot, makePart(model, "HandleTop" .. side, Vector3.new(0.95, 0.24, 0.24), Color3.fromRGB(255, 214, 58), Enum.Material.Metal), CFrame.new(side * 1.45, 1.72, 0), anchorForPreview)
			weldTo(pivot, makePart(model, "HandleSide" .. side, Vector3.new(0.26, 1.05, 0.24), Color3.fromRGB(255, 214, 58), Enum.Material.Metal), CFrame.new(side * 1.85, 1.28, 0), anchorForPreview)
			weldTo(pivot, makePart(model, "HandleBot" .. side, Vector3.new(0.95, 0.24, 0.24), Color3.fromRGB(255, 214, 58), Enum.Material.Metal), CFrame.new(side * 1.38, 0.85, 0), anchorForPreview)
		end
		weldTo(pivot, makePart(model, "CrownStar", Vector3.new(0.75, 0.75, 0.75), Color3.fromRGB(255, 68, 62), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, 2.75, 0), anchorForPreview)
		if not skipLight then local gl = Instance.new("PointLight"); gl.Color = Color3.fromRGB(255, 224, 92); gl.Brightness = 3.2; gl.Range = 16; gl.Parent = pivot end
	elseif gId == "grave_sakura" then
		-- Clear Japanese Torii Gate with curved top beam + glowing hanging paper lantern!
		weldTo(pivot, makePart(model, "Base", Vector3.new(3.4, 0.48, 1.8), Color3.fromRGB(168, 162, 170), Enum.Material.Slate), CFrame.new(0, -1.18, 0), anchorForPreview)
		for _, side in { -1, 1 } do
			weldTo(pivot, makePart(model, "Foot" .. side, Vector3.new(0.68, 0.65, 0.68), Color3.fromRGB(48, 44, 52), Enum.Material.Slate), CFrame.new(side * 1.2, -0.78, 0), anchorForPreview)
			weldTo(pivot, makePart(model, "Post" .. side, Vector3.new(2.9, 0.46, 0.46), Color3.fromRGB(238, 72, 118), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(side * 1.15, 0.78, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
			weldTo(pivot, makePart(model, "Tip" .. side, Vector3.new(0.95, 0.34, 0.62), Color3.fromRGB(42, 34, 46), Enum.Material.SmoothPlastic), CFrame.new(side * 1.92, 2.42, 0) * CFrame.Angles(0, 0, math.rad(side * 18)), anchorForPreview)
		end
		weldTo(pivot, makePart(model, "BeamTop", Vector3.new(3.6, 0.38, 0.68), Color3.fromRGB(248, 86, 134), Enum.Material.SmoothPlastic), CFrame.new(0, 2.28, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "BeamCap", Vector3.new(3.75, 0.22, 0.78), Color3.fromRGB(42, 34, 46), Enum.Material.SmoothPlastic), CFrame.new(0, 2.52, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "BeamSub", Vector3.new(2.9, 0.28, 0.38), Color3.fromRGB(255, 168, 206), Enum.Material.SmoothPlastic), CFrame.new(0, 1.62, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Rope", Vector3.new(0.12, 0.62, 0.12), Color3.fromRGB(245, 224, 186), Enum.Material.SmoothPlastic), CFrame.new(0, 1.28, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Lantern", Vector3.new(0.86, 1.08, 0.86), Color3.fromRGB(255, 128, 168), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, 0.62, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "LanternCapT", Vector3.new(0.16, 0.56, 0.56), Color3.fromRGB(42, 34, 46), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, 1.12, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "LanternCapB", Vector3.new(0.16, 0.52, 0.52), Color3.fromRGB(42, 34, 46), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		if not skipLight then local gl = Instance.new("PointLight"); gl.Color = Color3.fromRGB(255, 148, 206); gl.Brightness = 2.6; gl.Range = 14; gl.Parent = pivot end
	elseif gId == "grave_toxic" then
		-- Iconic Yellow/Black Industrial Chemical Barrel with tilted open lid & glowing green slime spill!
		weldTo(pivot, makePart(model, "Puddle", Vector3.new(0.22, 4.0, 3.0), Color3.fromRGB(118, 255, 62), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0.2, -1.28, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "Barrel", Vector3.new(2.75, 2.05, 2.05), Color3.fromRGB(242, 198, 42), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, 0.18, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "StripeTop", Vector3.new(0.32, 2.15, 2.15), Color3.fromRGB(32, 34, 38), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, 0.92, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "StripeBot", Vector3.new(0.32, 2.15, 2.15), Color3.fromRGB(32, 34, 38), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, -0.58, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "SignX1", Vector3.new(0.92, 0.22, 0.14), Color3.fromRGB(28, 32, 28), Enum.Material.SmoothPlastic), CFrame.new(0, 0.18, 1.05) * CFrame.Angles(0, 0, math.rad(45)), anchorForPreview)
		weldTo(pivot, makePart(model, "SignX2", Vector3.new(0.92, 0.22, 0.14), Color3.fromRGB(28, 32, 28), Enum.Material.SmoothPlastic), CFrame.new(0, 0.18, 1.05) * CFrame.Angles(0, 0, math.rad(-45)), anchorForPreview)
		weldTo(pivot, makePart(model, "SlimeRim", Vector3.new(0.36, 1.85, 1.85), Color3.fromRGB(138, 255, 72), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0, 1.56, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "Lid", Vector3.new(0.22, 2.05, 2.05), Color3.fromRGB(52, 58, 52), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(-0.95, 2.05, 0) * CFrame.Angles(0, 0, math.rad(38)), anchorForPreview)
		weldTo(pivot, makePart(model, "Bubble1", Vector3.new(0.62, 0.62, 0.62), Color3.fromRGB(158, 255, 92), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0.45, 2.1, 0.2), anchorForPreview)
		weldTo(pivot, makePart(model, "Bubble2", Vector3.new(0.42, 0.42, 0.42), Color3.fromRGB(158, 255, 92), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(-0.18, 2.55, -0.1), anchorForPreview)
		if not skipLight then local gl = Instance.new("PointLight"); gl.Color = Color3.fromRGB(132, 255, 68); gl.Brightness = 3.0; gl.Range = 15; gl.Parent = pivot end
	elseif gId == "grave_obsidian" then
		-- Iconic Blood Moon Wolf Monument: dark rock grave + glowing red full moon + fierce wolf silhouette head!
		weldTo(pivot, makePart(model, "Base", Vector3.new(3.2, 0.72, 2.1), Color3.fromRGB(30, 32, 42), Enum.Material.Slate), CFrame.new(0, -1.05, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "BloodMoon", Vector3.new(0.32, 2.95, 2.95), Color3.fromRGB(242, 54, 72), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0, 1.35, -0.68) * CFrame.Angles(0, math.rad(90), 0), anchorForPreview)
		weldTo(pivot, makePart(model, "WolfNeck", Vector3.new(1.25, 1.85, 1.05), Color3.fromRGB(24, 24, 34), Enum.Material.Slate), CFrame.new(0, 0.15, 0.05) * CFrame.Angles(0, 0, math.rad(-10)), anchorForPreview)
		weldTo(pivot, makePart(model, "WolfHead", Vector3.new(1.38, 1.15, 1.15), Color3.fromRGB(22, 22, 32), Enum.Material.Slate), CFrame.new(0.18, 1.25, 0.18) * CFrame.Angles(0, 0, math.rad(28)), anchorForPreview)
		weldTo(pivot, makePart(model, "WolfSnout", Vector3.new(1.18, 0.56, 0.78), Color3.fromRGB(22, 22, 32), Enum.Material.Slate), CFrame.new(0.95, 1.62, 0.18) * CFrame.Angles(0, 0, math.rad(34)), anchorForPreview)
		weldTo(pivot, makePart(model, "EarL", Vector3.new(0.45, 0.85, 0.34), Color3.fromRGB(22, 22, 32), Enum.Material.Slate), CFrame.new(-0.35, 2.02, -0.18) * CFrame.Angles(0, 0, math.rad(14)), anchorForPreview)
		weldTo(pivot, makePart(model, "EarR", Vector3.new(0.45, 0.85, 0.34), Color3.fromRGB(22, 22, 32), Enum.Material.Slate), CFrame.new(-0.18, 2.08, 0.52) * CFrame.Angles(0, 0, math.rad(22)), anchorForPreview)
		weldTo(pivot, makePart(model, "EyeL", Vector3.new(0.24, 0.16, 0.24), Color3.fromRGB(255, 68, 82), Enum.Material.Neon), CFrame.new(0.48, 1.48, 0.76), anchorForPreview)
		if not skipLight then local gl = Instance.new("PointLight"); gl.Color = Color3.fromRGB(255, 62, 82); gl.Brightness = 3.2; gl.Range = 16; gl.Parent = pivot end
	elseif gId == "grave_galaxy" then
		-- Unmistakable Crash-Landed UFO Saucer with glowing dome, rim lights & tractor beam cone!
		weldTo(pivot, makePart(model, "BeamBase", Vector3.new(0.18, 2.6, 2.6), Color3.fromRGB(88, 248, 198), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0, -1.25, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "Beam", Vector3.new(1.55, 1.55, 1.55), Color3.fromRGB(88, 248, 198), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0, -0.45, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview, 0.55)
		local ufoTilt = CFrame.new(0, 0.95, 0) * CFrame.Angles(0, 0, math.rad(-14))
		weldTo(pivot, makePart(model, "SaucerBody", Vector3.new(0.62, 3.65, 3.65), Color3.fromRGB(148, 162, 188), Enum.Material.Metal, Enum.PartType.Cylinder), ufoTilt * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "Dome", Vector3.new(1.65, 1.45, 1.65), Color3.fromRGB(92, 242, 255), Enum.Material.Glass, Enum.PartType.Ball), ufoTilt * CFrame.new(0, 0.45, 0), anchorForPreview, 0.18)
		weldTo(pivot, makePart(model, "AlienHead", Vector3.new(0.68, 0.78, 0.62), Color3.fromRGB(98, 238, 118), Enum.Material.SmoothPlastic, Enum.PartType.Ball), ufoTilt * CFrame.new(0, 0.52, 0), anchorForPreview)
		for i = 0, 5 do
			local a = (i / 6) * math.pi * 2
			local lc = if i % 2 == 0 then Color3.fromRGB(98, 255, 198) else Color3.fromRGB(255, 224, 72)
			weldTo(pivot, makePart(model, "RimLight" .. i, Vector3.new(0.36, 0.36, 0.36), lc, Enum.Material.Neon, Enum.PartType.Ball), ufoTilt * CFrame.new(math.cos(a) * 1.72, 0, math.sin(a) * 1.72), anchorForPreview)
		end
		if not skipLight then local gl = Instance.new("PointLight"); gl.Color = Color3.fromRGB(98, 242, 224); gl.Brightness = 3.6; gl.Range = 18; gl.Parent = pivot end
	else
		-- Classic carved stone headstone with clear rounded arch, cross & grassy base flowers
		weldTo(pivot, makePart(model, "Base", Vector3.new(3.1, 0.58, 1.9), Color3.fromRGB(102, 108, 118), Enum.Material.Slate), CFrame.new(0, -1.12, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Stone", Vector3.new(2.25, 2.35, 0.74), Color3.fromRGB(148, 154, 164), Enum.Material.Slate), CFrame.new(0, 0.3, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Arch", Vector3.new(0.74, 2.25, 2.25), Color3.fromRGB(148, 154, 164), Enum.Material.Slate, Enum.PartType.Cylinder), CFrame.new(0, 1.48, 0) * CFrame.Angles(0, math.rad(90), 0), anchorForPreview)
		weldTo(pivot, makePart(model, "CrossV", Vector3.new(0.28, 1.32, 0.86), Color3.fromRGB(238, 242, 248), Enum.Material.SmoothPlastic), CFrame.new(0, 0.72, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "CrossH", Vector3.new(0.92, 0.28, 0.86), Color3.fromRGB(238, 242, 248), Enum.Material.SmoothPlastic), CFrame.new(0, 0.98, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "FlowerStem", Vector3.new(0.12, 0.55, 0.12), Color3.fromRGB(68, 188, 72), Enum.Material.SmoothPlastic), CFrame.new(-1.12, -0.58, 0.55), anchorForPreview)
		weldTo(pivot, makePart(model, "FlowerTop", Vector3.new(0.38, 0.38, 0.38), Color3.fromRGB(255, 214, 72), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(-1.12, -0.28, 0.55), anchorForPreview)
	end
end

-- Build exact 3D weapon/gadget parts attached around `pivot` (optionally anchored for ViewportFrame previews!)
function WeaponModels.buildGeometry(model: Model, pivot: BasePart, wName: string, skinDef: any?, anchorForPreview: boolean?)
	-- Skin v2 FIRST: Bespoke sculpted UV-textured Blender models (preserves TextureID/PBR verbatim!)
	if skinDef and skinDef.IsV2 then
		local builtBespoke = SkinRuntime.tryBuildWeapon(model, pivot, wName, skinDef.Id, anchorForPreview)
		if builtBespoke then
			return
		end
	end

	-- Use our high-detail Blender stylized default MeshParts whenever preloaded, then layer skin silhouettes on top!
	if tryBuildFromMeshTemplate(model, pivot, wName, skinDef, anchorForPreview) then
		WeaponModels.applySkinSilhouettes(model, pivot, skinDef, anchorForPreview, false, wName)
		return
	end

	-- Fallback: procedural primitives while meshes finish preloading (or offline)
	local applyTint, primaryCol, accentCol, primaryMat, accentMat = WeaponModels.getSkinStyle(skinDef, wName)

	if wName == "Bazooka" then
		local _, _, _, _, _, trimCol = WeaponModels.getSkinStyle(skinDef, wName)
		local hwCol = trimCol or Color3.fromRGB(48, 52, 58)
		local hwMat = if applyTint and skinDef.Material == "Metal" then Enum.Material.Metal else Enum.Material.Metal
		weldTo(pivot, makePart(model, "Barrel", Vector3.new(4.6, 1.05, 1.05), primaryCol or Color3.fromRGB(82, 114, 58), primaryMat, Enum.PartType.Cylinder), CFrame.new(1.1, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Stripe", Vector3.new(0.65, 1.16, 1.16), accentCol or Color3.fromRGB(250, 210, 48), accentMat, Enum.PartType.Cylinder), CFrame.new(2.3, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Muzzle", Vector3.new(0.7, 1.48, 1.48), hwCol, hwMat, Enum.PartType.Cylinder), CFrame.new(3.35, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Rear", Vector3.new(0.55, 1.3, 1.3), hwCol, hwMat, Enum.PartType.Cylinder), CFrame.new(-1.15, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "RearGrip", Vector3.new(0.45, 0.95, 0.45), hwCol, Enum.Material.SmoothPlastic), CFrame.new(0.2, -0.78, 0) * CFrame.Angles(0, 0, math.rad(-14)), anchorForPreview)
		weldTo(pivot, makePart(model, "FrontGrip", Vector3.new(0.4, 0.85, 0.42), hwCol, Enum.Material.SmoothPlastic), CFrame.new(2.05, -0.72, 0) * CFrame.Angles(0, 0, math.rad(12)), anchorForPreview)
		weldTo(pivot, makePart(model, "RocketTip", Vector3.new(0.95, 0.72, 0.72), accentCol or Color3.fromRGB(232, 56, 48), if applyTint and skinDef.Material == "Neon" then Enum.Material.Neon else Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(3.65, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Sight", Vector3.new(1.2, 0.45, 0.45), hwCol, hwMat), CFrame.new(0.9, 0.72, 0), anchorForPreview)
	elseif wName == "HomingRocket" then
		weldTo(pivot, makePart(model, "Barrel", Vector3.new(4.8, 1.12, 1.12), primaryCol or Color3.fromRGB(46, 98, 196), primaryMat, Enum.PartType.Cylinder), CFrame.new(1.05, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "ShellBand", Vector3.new(0.7, 1.24, 1.24), accentCol or Color3.fromRGB(240, 246, 255), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(2.25, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Muzzle", Vector3.new(0.68, 1.48, 1.48), Color3.fromRGB(32, 42, 64), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(3.35, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Rear", Vector3.new(0.56, 1.32, 1.32), Color3.fromRGB(32, 42, 64), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(-1.25, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "SeekerPod", Vector3.new(1.15, 0.65, 0.68), Color3.fromRGB(32, 42, 64), Enum.Material.Metal), CFrame.new(1.45, 0.82, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "SeekerEye", Vector3.new(0.45, 0.45, 0.45), accentCol or Color3.fromRGB(72, 238, 255), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(2.05, 0.82, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "MissileTip", Vector3.new(0.95, 0.72, 0.72), Color3.fromRGB(72, 224, 255), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(3.65, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "RearGrip", Vector3.new(0.45, 0.95, 0.45), Color3.fromRGB(36, 42, 54), Enum.Material.SmoothPlastic), CFrame.new(0.25, -0.78, 0) * CFrame.Angles(0, 0, math.rad(-14)), anchorForPreview)
		weldTo(pivot, makePart(model, "FrontGrip", Vector3.new(0.4, 0.85, 0.42), Color3.fromRGB(36, 42, 54), Enum.Material.SmoothPlastic), CFrame.new(2.05, -0.74, 0) * CFrame.Angles(0, 0, math.rad(12)), anchorForPreview)
	elseif wName == "Grenade" then
		weldTo(pivot, makePart(model, "Body", Vector3.new(1.45, 1.75, 1.45), primaryCol or Color3.fromRGB(78, 128, 62), primaryMat, Enum.PartType.Ball), CFrame.new(0, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Band", Vector3.new(1.52, 0.4, 1.52), accentCol or Color3.fromRGB(250, 210, 48), accentMat, Enum.PartType.Cylinder), CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "Neck", Vector3.new(0.55, 0.42, 0.55), Color3.fromRGB(68, 72, 82), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, 0.85, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "Pin", Vector3.new(0.42, 0.42, 0.42), Color3.fromRGB(235, 58, 48), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0.28, 1.05, 0), anchorForPreview)
	elseif wName == "Bat" then
		-- Knob starts right at pivot (0,0,0) so the bat pivots cleanly from the player's hands!
		weldTo(pivot, makePart(model, "Knob", Vector3.new(0.24, 0.66, 0.66), Color3.fromRGB(40, 30, 24), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0.05, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Handle", Vector3.new(1.5, 0.44, 0.44), Color3.fromRGB(58, 42, 34), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0.82, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Club", Vector3.new(3.5, 0.96, 0.96), primaryCol or Color3.fromRGB(224, 174, 88), if applyTint and skinDef.Material == "Metal" then Enum.Material.Metal else Enum.Material.Wood, Enum.PartType.Cylinder), CFrame.new(3.05, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Tip", Vector3.new(0.62, 1.02, 1.02), accentCol or Color3.fromRGB(235, 62, 52), accentMat, Enum.PartType.Cylinder), CFrame.new(4.65, 0, 0), anchorForPreview)
	elseif wName == "Grapple" then
		-- Heavy coiled rope reel + oversized 3-prong steel grappling claw!
		weldTo(pivot, makePart(model, "Body", Vector3.new(1.55, 0.58, 0.56), primaryCol or Color3.fromRGB(54, 68, 84), Enum.Material.Metal), CFrame.new(0.45, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Spool", Vector3.new(0.68, 0.86, 0.86), Color3.fromRGB(224, 186, 98), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0.18, 0.36, 0) * CFrame.Angles(0, math.rad(90), 0), anchorForPreview)
		weldTo(pivot, makePart(model, "RopeShaft", Vector3.new(1.15, 0.2, 0.2), Color3.fromRGB(240, 212, 138), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(1.55, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "ClawHub", Vector3.new(0.62, 0.62, 0.54), accentCol or Color3.fromRGB(72, 224, 192), Enum.Material.Metal, Enum.PartType.Ball), CFrame.new(2.15, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "ProngTop", Vector3.new(0.95, 0.22, 0.22), accentCol or Color3.fromRGB(84, 240, 204), Enum.Material.Neon), CFrame.new(2.42, 0.56, 0) * CFrame.Angles(0, 0, math.rad(-52)), anchorForPreview)
		weldTo(pivot, makePart(model, "ProngBot", Vector3.new(0.95, 0.22, 0.22), accentCol or Color3.fromRGB(84, 240, 204), Enum.Material.Neon), CFrame.new(2.42, -0.56, 0) * CFrame.Angles(0, 0, math.rad(52)), anchorForPreview)
		weldTo(pivot, makePart(model, "ProngFront", Vector3.new(0.75, 0.22, 0.22), Color3.fromRGB(224, 248, 242), Enum.Material.Metal), CFrame.new(2.68, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Grip", Vector3.new(0.38, 0.78, 0.4), Color3.fromRGB(36, 40, 48), Enum.Material.SmoothPlastic), CFrame.new(0.05, -0.52, 0) * CFrame.Angles(0, 0, math.rad(-14)), anchorForPreview)
	elseif wName == "JetBooster" then
		weldTo(pivot, makePart(model, "TankL", Vector3.new(0.72, 1.95, 0.72), primaryCol or Color3.fromRGB(218, 226, 238), Enum.Material.Metal), CFrame.new(-0.32, 0.1, -0.42), anchorForPreview)
		weldTo(pivot, makePart(model, "TankR", Vector3.new(0.72, 1.95, 0.72), primaryCol or Color3.fromRGB(218, 226, 238), Enum.Material.Metal), CFrame.new(-0.32, 0.1, 0.42), anchorForPreview)
		weldTo(pivot, makePart(model, "CapL", Vector3.new(0.72, 0.48, 0.72), accentCol or Color3.fromRGB(235, 68, 56), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(-0.32, 1.08, -0.42), anchorForPreview)
		weldTo(pivot, makePart(model, "CapR", Vector3.new(0.72, 0.48, 0.72), accentCol or Color3.fromRGB(235, 68, 56), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(-0.32, 1.08, 0.42), anchorForPreview)
		weldTo(pivot, makePart(model, "Band", Vector3.new(0.84, 0.42, 1.56), accentCol or Color3.fromRGB(64, 178, 255), accentMat), CFrame.new(-0.32, 0.48, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "NozzleL", Vector3.new(0.54, 0.48, 0.54), Color3.fromRGB(52, 56, 66), Enum.Material.Metal), CFrame.new(-0.32, -0.95, -0.42), anchorForPreview)
		weldTo(pivot, makePart(model, "NozzleR", Vector3.new(0.54, 0.48, 0.54), Color3.fromRGB(52, 56, 66), Enum.Material.Metal), CFrame.new(-0.32, -0.95, 0.42), anchorForPreview)
	elseif wName == "WarpPad" then
		-- Teleport base pad + twin emitter prongs + hovering cyan/purple portal ring!
		weldTo(pivot, makePart(model, "PadBase", Vector3.new(2.0, 0.34, 1.55), primaryCol or Color3.fromRGB(48, 42, 76), Enum.Material.Metal), CFrame.new(0.35, -0.35, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "ProngL", Vector3.new(0.24, 1.25, 0.24), Color3.fromRGB(168, 128, 255), Enum.Material.Metal), CFrame.new(-0.38, 0.32, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "ProngR", Vector3.new(0.24, 1.25, 0.24), Color3.fromRGB(168, 128, 255), Enum.Material.Metal), CFrame.new(1.08, 0.32, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "PortalRing", Vector3.new(0.24, 1.48, 1.48), accentCol or Color3.fromRGB(186, 122, 255), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0.35, 0.56, 0) * CFrame.Angles(0, math.rad(90), 0), anchorForPreview)
		weldTo(pivot, makePart(model, "PortalCore", Vector3.new(0.18, 0.92, 0.92), Color3.fromRGB(98, 238, 255), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0.35, 0.56, 0) * CFrame.Angles(0, math.rad(90), 0), anchorForPreview)
	elseif wName == "SkyShell" then
		-- High-angle mortar tube + 3 visible purple split-warheads loaded at the flared mouth!
		weldTo(pivot, makePart(model, "Tube", Vector3.new(3.8, 1.38, 1.38), primaryCol or Color3.fromRGB(92, 62, 152), primaryMat, Enum.PartType.Cylinder), CFrame.new(0.85, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "BasePlate", Vector3.new(0.65, 1.95, 1.65), Color3.fromRGB(48, 42, 68), Enum.Material.Metal), CFrame.new(-0.95, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Muzzle", Vector3.new(0.65, 1.72, 1.72), Color3.fromRGB(44, 34, 66), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(2.8, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Warhead1", Vector3.new(0.62, 0.62, 0.62), accentCol or Color3.fromRGB(255, 214, 72), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(3.25, 0.42, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Warhead2", Vector3.new(0.62, 0.62, 0.62), Color3.fromRGB(192, 128, 255), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(3.25, -0.42, 0.25), anchorForPreview)
		weldTo(pivot, makePart(model, "Warhead3", Vector3.new(0.62, 0.62, 0.62), Color3.fromRGB(192, 128, 255), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(3.25, -0.42, -0.25), anchorForPreview)
		weldTo(pivot, makePart(model, "Grip", Vector3.new(0.45, 0.88, 0.45), Color3.fromRGB(42, 38, 54), Enum.Material.SmoothPlastic), CFrame.new(1.1, -0.88, 0), anchorForPreview)
	elseif wName == "ClusterBomb" then
		-- Dark iron canister strapped with 5 distinct orange/red mini-bomblets!
		weldTo(pivot, makePart(model, "Canister", Vector3.new(1.22, 1.38, 1.22), Color3.fromRGB(48, 52, 62), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "Band", Vector3.new(0.32, 1.48, 1.48), accentCol or Color3.fromRGB(255, 214, 68), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		for i = 0, 4 do
			local a = i * (math.pi * 2 / 5)
			weldTo(pivot, makePart(model, "Mini" .. i, Vector3.new(0.68, 0.68, 0.68), primaryCol or Color3.fromRGB(238, 72, 48), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(math.cos(a) * 0.78, -0.05, math.sin(a) * 0.78), anchorForPreview)
		end
		weldTo(pivot, makePart(model, "Pin", Vector3.new(0.44, 0.44, 0.44), Color3.fromRGB(255, 240, 88), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, 0.92, 0), anchorForPreview)
	elseif wName == "RubberBomb" then
		-- Molotov firebomb: faceted amber bottle, glowing fuel, cream rag/label and layered flame.
		local bottleCol = primaryCol or Color3.fromRGB(190, 94, 34)
		local bottleMat = if applyTint then primaryMat else Enum.Material.Glass
		local flameCol = accentCol or Color3.fromRGB(255, 104, 34)
		local clothCol = if applyTint and primaryCol then primaryCol:Lerp(Color3.fromRGB(244, 228, 192), 0.45) else Color3.fromRGB(244, 228, 192)
		weldTo(pivot, makePart(model, "BottleBase", Vector3.new(0.30, 1.05, 1.05), bottleCol, bottleMat, Enum.PartType.Cylinder), CFrame.new(0, -1.27, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview, if applyTint then nil else 0.16)
		weldTo(pivot, makePart(model, "Bottle", Vector3.new(1.20, 1.25, 1.25), bottleCol, bottleMat, Enum.PartType.Cylinder), CFrame.new(0, -0.64, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview, if applyTint then nil else 0.16)
		weldTo(pivot, makePart(model, "BottleShoulder", Vector3.new(0.98, 0.98, 0.98), bottleCol, bottleMat, Enum.PartType.Ball), CFrame.new(0, -0.06, 0), anchorForPreview, if applyTint then nil else 0.16)
		weldTo(pivot, makePart(model, "BottleNeck", Vector3.new(0.56, 0.44, 0.44), bottleCol, bottleMat, Enum.PartType.Cylinder), CFrame.new(0, 0.34, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview, if applyTint then nil else 0.16)
		weldTo(pivot, makePart(model, "Fuel", Vector3.new(0.95, 0.94, 0.94), accentCol or Color3.fromRGB(255, 136, 34), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0, -0.68, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview, 0.05)
		weldTo(pivot, makePart(model, "Label", Vector3.new(0.42, 1.31, 1.31), clothCol, Enum.Material.Fabric, Enum.PartType.Cylinder), CFrame.new(0, -0.72, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "ClothWrap", Vector3.new(0.22, 0.54, 0.54), clothCol, Enum.Material.Fabric, Enum.PartType.Cylinder), CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "ClothTail", Vector3.new(0.15, 0.86, 0.13), clothCol, Enum.Material.Fabric), CFrame.new(0.52, 0.10, 0) * CFrame.Angles(0, 0, math.rad(-9)), anchorForPreview)
		weldTo(pivot, makePart(model, "Wick", Vector3.new(0.26, 0.22, 0.22), Color3.fromRGB(238, 198, 136), Enum.Material.Fabric, Enum.PartType.Cylinder), CFrame.new(0, 0.72, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "FuseCap", Vector3.new(0.56, 1.02, 0.56), flameCol, Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0.02, 1.04, 0), anchorForPreview, 0.05)
		weldTo(pivot, makePart(model, "FlameCore", Vector3.new(0.30, 0.60, 0.30), Color3.fromRGB(255, 228, 104), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0.01, 1.0, 0.12), anchorForPreview, 0.05)
	elseif wName == "RocketFist" then
		weldTo(pivot, makePart(model, "Sleeve", Vector3.new(1.3, 0.92, 0.92), Color3.fromRGB(58, 62, 74), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0.55, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "JetRing", Vector3.new(0.38, 1.12, 1.12), Color3.fromRGB(255, 198, 52), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0.05, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Glove", Vector3.new(1.85, 1.48, 1.38), primaryCol or Color3.fromRGB(238, 62, 48), primaryMat, Enum.PartType.Ball), CFrame.new(1.95, 0.08, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Thumb", Vector3.new(0.95, 0.72, 0.72), accentCol or Color3.fromRGB(255, 92, 62), primaryMat, Enum.PartType.Ball), CFrame.new(1.72, -0.58, 0.48), anchorForPreview)
		weldTo(pivot, makePart(model, "Wrist", Vector3.new(0.48, 1.18, 1.18), Color3.fromRGB(248, 248, 252), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(1.12, 0, 0), anchorForPreview)
	elseif wName == "Shovel" then
		weldTo(pivot, makePart(model, "Shaft", Vector3.new(3.6, 0.34, 0.34), Color3.fromRGB(168, 118, 68), Enum.Material.Wood, Enum.PartType.Cylinder), CFrame.new(1.75, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "DHandle", Vector3.new(0.36, 0.92, 0.28), Color3.fromRGB(218, 72, 52), Enum.Material.SmoothPlastic), CFrame.new(0.0, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Collar", Vector3.new(0.55, 0.48, 0.48), Color3.fromRGB(62, 72, 86), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(3.55, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Blade", Vector3.new(1.45, 0.16, 1.25), primaryCol or Color3.fromRGB(162, 184, 208), Enum.Material.Metal), CFrame.new(4.35, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Edge", Vector3.new(0.48, 0.18, 0.92), accentCol or Color3.fromRGB(224, 236, 248), Enum.Material.Metal), CFrame.new(4.95, 0, 0), anchorForPreview)
	elseif wName == "TurboChicken" then
		weldTo(pivot, makePart(model, "Body", Vector3.new(1.45, 1.32, 1.18), primaryCol or Color3.fromRGB(250, 248, 240), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(0.25, 0.1, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Head", Vector3.new(0.86, 0.86, 0.82), primaryCol or Color3.fromRGB(250, 248, 240), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(0.95, 0.72, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Comb", Vector3.new(0.52, 0.42, 0.22), Color3.fromRGB(238, 48, 42), Enum.Material.SmoothPlastic), CFrame.new(0.92, 1.18, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Beak", Vector3.new(0.48, 0.3, 0.32), Color3.fromRGB(255, 188, 42), Enum.Material.SmoothPlastic), CFrame.new(1.45, 0.68, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "PackRocket", Vector3.new(1.35, 0.46, 0.46), accentCol or Color3.fromRGB(235, 58, 48), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(-0.08, 0.72, 0.38), anchorForPreview)
		weldTo(pivot, makePart(model, "Flame", Vector3.new(0.45, 0.45, 0.45), Color3.fromRGB(255, 224, 72), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(-0.82, 0.72, 0.38), anchorForPreview)
		weldTo(pivot, makePart(model, "Wing", Vector3.new(0.85, 0.56, 0.22), Color3.fromRGB(232, 226, 214), Enum.Material.SmoothPlastic), CFrame.new(0.2, 0.12, -0.62) * CFrame.Angles(0, 0, math.rad(-14)), anchorForPreview)
	elseif wName == "RubberDuck" then
		weldTo(pivot, makePart(model, "Body", Vector3.new(1.52, 1.05, 1.18), primaryCol or Color3.fromRGB(255, 224, 52), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(0.2, -0.08, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Head", Vector3.new(0.95, 0.92, 0.92), primaryCol or Color3.fromRGB(255, 224, 52), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(0.75, 0.68, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Bill", Vector3.new(0.56, 0.28, 0.52), Color3.fromRGB(255, 128, 36), Enum.Material.SmoothPlastic), CFrame.new(1.28, 0.6, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "EyeL", Vector3.new(0.18, 0.18, 0.18), Color3.fromRGB(20, 22, 28), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(1.05, 0.85, 0.34), anchorForPreview)
		weldTo(pivot, makePart(model, "EyeR", Vector3.new(0.18, 0.18, 0.18), Color3.fromRGB(20, 22, 28), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(1.05, 0.85, -0.34), anchorForPreview)
		weldTo(pivot, makePart(model, "BombBand", Vector3.new(0.26, 1.12, 1.24), accentCol or Color3.fromRGB(238, 52, 48), Enum.Material.Neon), CFrame.new(0.2, 0.02, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Tail", Vector3.new(0.45, 0.45, 0.62), primaryCol or Color3.fromRGB(255, 224, 52), Enum.Material.SmoothPlastic), CFrame.new(-0.58, 0.18, 0) * CFrame.Angles(0, 0, math.rad(35)), anchorForPreview)
	elseif wName == "LandMine" then
		-- Heavy hazard mine disc + 4 pressure prongs + bright blinking sensor dome!
		weldTo(pivot, makePart(model, "Disc", Vector3.new(0.58, 2.05, 2.05), primaryCol or Color3.fromRGB(62, 68, 78), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, -0.05, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "HazardBand", Vector3.new(0.22, 2.18, 2.18), Color3.fromRGB(255, 206, 48), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		for i = 0, 3 do
			local a = i * math.pi * 0.5 + math.pi * 0.25
			weldTo(pivot, makePart(model, "Prong" .. i, Vector3.new(0.24, 0.46, 0.24), Color3.fromRGB(168, 178, 192), Enum.Material.Metal), CFrame.new(math.cos(a) * 0.65, 0.34, math.sin(a) * 0.65) * CFrame.Angles(math.sin(a) * 0.28, 0, -math.cos(a) * 0.28), anchorForPreview)
		end
		weldTo(pivot, makePart(model, "Sensor", Vector3.new(0.82, 0.66, 0.82), accentCol or Color3.fromRGB(255, 48, 42), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, 0.46, 0), anchorForPreview)
	elseif wName == "AirDrop" then
		-- Miniature bombing airplane hovering right above a tactical drop flare!
		weldTo(pivot, makePart(model, "Fuselage", Vector3.new(2.25, 0.58, 0.58), primaryCol or Color3.fromRGB(238, 62, 52), Enum.Material.SmoothPlastic), CFrame.new(0.15, 0.65, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Nose", Vector3.new(0.45, 0.54, 0.54), Color3.fromRGB(255, 214, 72), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(1.32, 0.65, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Wing", Vector3.new(0.72, 0.14, 2.35), Color3.fromRGB(246, 248, 255), Enum.Material.SmoothPlastic), CFrame.new(0.22, 0.72, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Tail", Vector3.new(0.55, 0.62, 0.14), Color3.fromRGB(255, 214, 72), Enum.Material.SmoothPlastic), CFrame.new(-0.85, 0.98, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "DropBombL", Vector3.new(0.45, 0.58, 0.45), Color3.fromRGB(48, 52, 62), Enum.Material.Metal, Enum.PartType.Ball), CFrame.new(-0.22, -0.18, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "DropBombR", Vector3.new(0.45, 0.58, 0.45), accentCol or Color3.fromRGB(255, 118, 42), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0.48, -0.42, 0), anchorForPreview)
	elseif wName == "FireRain" then
		-- Iconic Molotov fire flask with blazing flame tongue!
		weldTo(pivot, makePart(model, "Bottle", Vector3.new(1.24, 1.48, 1.24), primaryCol or Color3.fromRGB(224, 88, 28), Enum.Material.Glass, Enum.PartType.Ball), CFrame.new(0, -0.18, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Fluid", Vector3.new(0.98, 0.88, 0.98), Color3.fromRGB(255, 152, 32), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, -0.32, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Neck", Vector3.new(0.68, 0.46, 0.46), Color3.fromRGB(238, 196, 148), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0, 0.68, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "FlameOuter", Vector3.new(0.75, 1.05, 0.62), Color3.fromRGB(255, 108, 28), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, 1.32, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "FlameCore", Vector3.new(0.42, 0.68, 0.42), accentCol or Color3.fromRGB(255, 242, 112), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, 1.28, 0.14), anchorForPreview)
	elseif wName == "SkipTurn" then
		-- Unmistakable white surrender/skip flag with bold blue forward chevron!
		weldTo(pivot, makePart(model, "FlagPole", Vector3.new(0.18, 2.35, 0.18), Color3.fromRGB(218, 226, 238), Enum.Material.Metal), CFrame.new(-0.35, 0.55, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Flag", Vector3.new(1.65, 1.15, 0.16), primaryCol or Color3.fromRGB(246, 250, 255), Enum.Material.SmoothPlastic), CFrame.new(0.52, 1.05, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "ArrowTop", Vector3.new(0.78, 0.22, 0.22), accentCol or Color3.fromRGB(64, 168, 255), Enum.Material.Neon), CFrame.new(0.55, 1.22, 0) * CFrame.Angles(0, 0, math.rad(-32)), anchorForPreview)
		weldTo(pivot, makePart(model, "ArrowBot", Vector3.new(0.78, 0.22, 0.22), accentCol or Color3.fromRGB(64, 168, 255), Enum.Material.Neon), CFrame.new(0.55, 0.88, 0) * CFrame.Angles(0, 0, math.rad(32)), anchorForPreview)
	elseif wName == "TwinRocket" then
		weldTo(pivot, makePart(model, "BarrelTop", Vector3.new(4.2, 0.78, 0.78), primaryCol or Color3.fromRGB(218, 112, 38), primaryMat, Enum.PartType.Cylinder), CFrame.new(1.0, 0.42, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "BarrelBot", Vector3.new(4.2, 0.78, 0.78), primaryCol or Color3.fromRGB(218, 112, 38), primaryMat, Enum.PartType.Cylinder), CFrame.new(1.0, -0.42, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Clamp", Vector3.new(0.85, 1.65, 0.95), Color3.fromRGB(48, 52, 62), Enum.Material.Metal), CFrame.new(1.4, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "TipTop", Vector3.new(0.72, 0.56, 0.56), accentCol or Color3.fromRGB(255, 224, 72), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(3.22, 0.42, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "TipBot", Vector3.new(0.72, 0.56, 0.56), accentCol or Color3.fromRGB(255, 224, 72), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(3.22, -0.42, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Grip", Vector3.new(0.42, 0.85, 0.44), Color3.fromRGB(38, 42, 52), Enum.Material.SmoothPlastic), CFrame.new(0.25, -1.02, 0), anchorForPreview)
	elseif wName == "DrillShell" then
		-- Stepped steel auger drill cone with gold spiral rings!
		weldTo(pivot, makePart(model, "Body", Vector3.new(2.3, 1.38, 1.38), primaryCol or Color3.fromRGB(238, 188, 52), primaryMat, Enum.PartType.Cylinder), CFrame.new(0.35, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "HazardRing", Vector3.new(0.45, 1.48, 1.48), Color3.fromRGB(32, 34, 42), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0.95, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Auger1", Vector3.new(0.52, 1.28, 1.28), Color3.fromRGB(182, 198, 218), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(1.75, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Auger2", Vector3.new(0.52, 0.98, 0.98), Color3.fromRGB(218, 232, 246), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(2.28, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Auger3", Vector3.new(0.52, 0.68, 0.68), Color3.fromRGB(238, 246, 255), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(2.8, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "AugerTip", Vector3.new(0.65, 0.36, 0.36), accentCol or Color3.fromRGB(255, 242, 118), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(3.25, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Grip", Vector3.new(0.45, 0.85, 0.45), Color3.fromRGB(42, 46, 56), Enum.Material.SmoothPlastic), CFrame.new(0.1, -0.88, 0), anchorForPreview)
	elseif wName == "StickyBomb" then
		-- Dark bomb sphere wrapped in dripping neon-green glue blobs & suction tendrils!
		weldTo(pivot, makePart(model, "Core", Vector3.new(1.32, 1.32, 1.32), Color3.fromRGB(48, 52, 62), Enum.Material.Metal, Enum.PartType.Ball), CFrame.new(0, 0, 0), anchorForPreview)
		for i = 0, 5 do
			local a = i * (math.pi * 2 / 6)
			weldTo(pivot, makePart(model, "Glue" .. i, Vector3.new(0.62, 0.62, 0.62), primaryCol or Color3.fromRGB(138, 242, 52), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(math.cos(a) * 0.62, math.sin(a) * 0.62, (i % 2 == 0 and 0.32 or -0.32)), anchorForPreview)
		end
		weldTo(pivot, makePart(model, "Pin", Vector3.new(0.38, 0.38, 0.38), accentCol or Color3.fromRGB(255, 68, 62), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, 0.88, 0), anchorForPreview)
	elseif wName == "MagnetBomb" then
		-- Classic thick red/blue horseshoe magnet with silver poles & magnetic pull arcs!
		weldTo(pivot, makePart(model, "Arch", Vector3.new(0.75, 0.68, 1.65), primaryCol or Color3.fromRGB(228, 58, 58), Enum.Material.Metal), CFrame.new(0, 0.52, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "LegL", Vector3.new(0.75, 1.25, 0.48), primaryCol or Color3.fromRGB(228, 58, 58), Enum.Material.Metal), CFrame.new(0, -0.22, -0.58), anchorForPreview)
		weldTo(pivot, makePart(model, "LegR", Vector3.new(0.75, 1.25, 0.48), Color3.fromRGB(58, 128, 245), Enum.Material.Metal), CFrame.new(0, -0.22, 0.58), anchorForPreview)
		weldTo(pivot, makePart(model, "PoleL", Vector3.new(0.78, 0.42, 0.52), Color3.fromRGB(238, 244, 255), Enum.Material.Metal), CFrame.new(0, -0.82, -0.58), anchorForPreview)
		weldTo(pivot, makePart(model, "PoleR", Vector3.new(0.78, 0.42, 0.52), Color3.fromRGB(238, 244, 255), Enum.Material.Metal), CFrame.new(0, -0.82, 0.58), anchorForPreview)
		weldTo(pivot, makePart(model, "Arc1", Vector3.new(0.18, 0.18, 0.72), accentCol or Color3.fromRGB(132, 242, 255), Enum.Material.Neon), CFrame.new(0, -0.82, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Arc2", Vector3.new(0.22, 0.22, 0.42), Color3.fromRGB(214, 138, 255), Enum.Material.Neon), CFrame.new(0, -1.08, 0), anchorForPreview)
	elseif wName == "HammerSlam" then
		weldTo(pivot, makePart(model, "Handle", Vector3.new(3.6, 0.38, 0.38), Color3.fromRGB(168, 114, 62), Enum.Material.Wood, Enum.PartType.Cylinder), CFrame.new(1.75, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Grip", Vector3.new(0.95, 0.44, 0.44), Color3.fromRGB(48, 38, 36), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0.45, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Head", Vector3.new(1.25, 2.25, 1.35), primaryCol or Color3.fromRGB(78, 88, 108), Enum.Material.Metal), CFrame.new(3.55, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "BandL", Vector3.new(1.32, 0.36, 1.42), accentCol or Color3.fromRGB(255, 148, 48), Enum.Material.Neon), CFrame.new(3.55, 0.85, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "BandR", Vector3.new(1.32, 0.36, 1.42), accentCol or Color3.fromRGB(255, 148, 48), Enum.Material.Neon), CFrame.new(3.55, -0.85, 0), anchorForPreview)
	elseif wName == "WindFan" then
		-- Iconic 4-blade turbine blower facing forward + bright cyan wind-gust streaks!
		weldTo(pivot, makePart(model, "Handle", Vector3.new(1.35, 0.38, 0.38), Color3.fromRGB(58, 72, 92), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0.15, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Shroud", Vector3.new(0.62, 2.38, 2.38), primaryCol or Color3.fromRGB(64, 186, 245), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(1.05, 0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Hub", Vector3.new(0.75, 0.65, 0.65), Color3.fromRGB(248, 252, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(1.12, 0, 0), anchorForPreview)
		for i = 0, 3 do
			local a = i * (math.pi * 0.5)
			weldTo(pivot, makePart(model, "Blade" .. i, Vector3.new(0.16, 0.46, 1.95), Color3.fromRGB(246, 252, 255), Enum.Material.SmoothPlastic), CFrame.new(1.22, 0, 0) * CFrame.Angles(a, 0, 0), anchorForPreview)
		end
		weldTo(pivot, makePart(model, "Gust1", Vector3.new(1.25, 0.16, 0.16), accentCol or Color3.fromRGB(168, 248, 255), Enum.Material.Neon), CFrame.new(2.25, 0.48, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Gust2", Vector3.new(1.55, 0.16, 0.16), accentCol or Color3.fromRGB(168, 248, 255), Enum.Material.Neon), CFrame.new(2.42, 0.0, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Gust3", Vector3.new(1.15, 0.16, 0.16), accentCol or Color3.fromRGB(168, 248, 255), Enum.Material.Neon), CFrame.new(2.15, -0.48, 0), anchorForPreview)
	elseif wName == "PartyBalloon" then
		-- UFO saucer: metal hull, cyan glass dome, magenta rim lights and a glowing engine underside.
		local hullCol = primaryCol or Color3.fromRGB(64, 142, 164)
		local hullMat = if applyTint then primaryMat else Enum.Material.Metal
		local domeCol = accentCol or Color3.fromRGB(124, 232, 255)
		local lightCol = accentCol or Color3.fromRGB(255, 104, 206)
		local engineCol = accentCol or Color3.fromRGB(128, 244, 255)
		weldTo(pivot, makePart(model, "LowerHull", Vector3.new(0.62, 2.25, 2.25), Color3.fromRGB(46, 56, 74), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, -0.18, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "RimGlow", Vector3.new(0.16, 3.36, 3.36), lightCol, Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview, 0.12)
		weldTo(pivot, makePart(model, "Saucer", Vector3.new(0.56, 3.15, 3.15), hullCol, hullMat, Enum.PartType.Cylinder), CFrame.new(0, 0.22, 0) * CFrame.Angles(0, 0, math.rad(90)), anchorForPreview)
		weldTo(pivot, makePart(model, "Dome", Vector3.new(1.58, 1.38, 1.58), domeCol, Enum.Material.Glass, Enum.PartType.Ball), CFrame.new(0, 0.74, 0), anchorForPreview, 0.22)
		weldTo(pivot, makePart(model, "Engine", Vector3.new(0.72, 0.72, 0.72), engineCol, Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, -0.58, 0), anchorForPreview, 0.06)
		for i = 0, 3 do
			local lx = -1.12 + i * 0.75
			weldTo(pivot, makePart(model, "Light" .. i, Vector3.new(0.28, 0.28, 0.28), if i % 2 == 0 then lightCol else engineCol, Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(lx, 0.08, 1.38), anchorForPreview)
		end
	elseif wName == "BouncyPig" then
		weldTo(pivot, makePart(model, "Body", Vector3.new(1.68, 1.32, 1.32), primaryCol or Color3.fromRGB(255, 152, 188), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(0.2, 0.1, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Snout", Vector3.new(0.45, 0.56, 0.72), Color3.fromRGB(245, 118, 162), Enum.Material.SmoothPlastic), CFrame.new(1.08, 0.05, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "EarL", Vector3.new(0.32, 0.45, 0.25), primaryCol or Color3.fromRGB(255, 152, 188), Enum.Material.SmoothPlastic), CFrame.new(0.55, 0.85, 0.42), anchorForPreview)
		weldTo(pivot, makePart(model, "EarR", Vector3.new(0.32, 0.45, 0.25), primaryCol or Color3.fromRGB(255, 152, 188), Enum.Material.SmoothPlastic), CFrame.new(0.55, 0.85, -0.42), anchorForPreview)
		weldTo(pivot, makePart(model, "Belt", Vector3.new(0.28, 1.38, 1.38), accentCol or Color3.fromRGB(240, 58, 48), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(0.15, 0.1, 0), anchorForPreview)
	elseif wName == "MeteorRain" then
		-- Diagonal flaming meteorite plunging down with blazing comet tail streaks!
		weldTo(pivot, makePart(model, "Rock", Vector3.new(1.48, 1.42, 1.42), Color3.fromRGB(88, 52, 46), Enum.Material.Slate, Enum.PartType.Ball), CFrame.new(0.55, -0.35, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "LavaFace", Vector3.new(1.05, 1.05, 1.05), primaryCol or Color3.fromRGB(255, 92, 32), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0.78, -0.58, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Tail1", Vector3.new(1.95, 0.52, 0.52), Color3.fromRGB(255, 148, 36), Enum.Material.Neon), CFrame.new(-0.28, 0.52, 0) * CFrame.Angles(0, 0, math.rad(-42)), anchorForPreview)
		weldTo(pivot, makePart(model, "Tail2", Vector3.new(1.45, 0.32, 0.32), accentCol or Color3.fromRGB(255, 232, 82), Enum.Material.Neon), CFrame.new(-0.62, 0.88, 0.25) * CFrame.Angles(0, 0, math.rad(-42)), anchorForPreview)
		weldTo(pivot, makePart(model, "MiniMeteor", Vector3.new(0.65, 0.65, 0.65), Color3.fromRGB(255, 118, 36), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(-0.85, 0.15, -0.32), anchorForPreview)
	elseif wName == "IceStorm" then
		-- Swirling storm cloud cap dropping 3 sharp translucent icicles!
		weldTo(pivot, makePart(model, "CloudM", Vector3.new(1.65, 0.78, 0.92), Color3.fromRGB(168, 224, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(0.25, 0.78, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "CloudL", Vector3.new(0.95, 0.62, 0.82), Color3.fromRGB(218, 244, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(-0.42, 0.62, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "CloudR", Vector3.new(0.95, 0.62, 0.82), Color3.fromRGB(132, 206, 248), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(0.88, 0.62, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "IcicleL", Vector3.new(0.32, 1.35, 0.32), primaryCol or Color3.fromRGB(112, 224, 255), Enum.Material.Ice), CFrame.new(-0.32, -0.25, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "IcicleM", Vector3.new(0.38, 1.65, 0.38), accentCol or Color3.fromRGB(224, 250, 255), Enum.Material.Neon), CFrame.new(0.25, -0.45, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "IcicleR", Vector3.new(0.32, 1.25, 0.32), primaryCol or Color3.fromRGB(112, 224, 255), Enum.Material.Ice), CFrame.new(0.82, -0.18, 0), anchorForPreview)
	elseif wName == "ThunderBolt" then
		-- Dark thundercloud on top firing a bold iconic zigzag golden lightning bolt DOWN!
		weldTo(pivot, makePart(model, "CloudM", Vector3.new(1.72, 0.82, 0.92), Color3.fromRGB(68, 76, 98), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(0.25, 0.88, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "CloudL", Vector3.new(0.95, 0.62, 0.78), Color3.fromRGB(52, 58, 76), Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(-0.42, 0.72, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "BoltTop", Vector3.new(0.42, 1.05, 0.32), primaryCol or Color3.fromRGB(255, 240, 68), Enum.Material.Neon), CFrame.new(0.18, 0.15, 0) * CFrame.Angles(0, 0, math.rad(-26)), anchorForPreview)
		weldTo(pivot, makePart(model, "BoltMid", Vector3.new(0.42, 0.88, 0.32), accentCol or Color3.fromRGB(255, 252, 168), Enum.Material.Neon), CFrame.new(0.28, -0.42, 0) * CFrame.Angles(0, 0, math.rad(34)), anchorForPreview)
		weldTo(pivot, makePart(model, "BoltTip", Vector3.new(0.32, 1.05, 0.28), primaryCol or Color3.fromRGB(255, 240, 68), Enum.Material.Neon), CFrame.new(0.22, -1.02, 0) * CFrame.Angles(0, 0, math.rad(-22)), anchorForPreview)
	elseif wName == "MedCrate" then
		-- Chunky white first-aid case with top carry handle & bold red cross!
		weldTo(pivot, makePart(model, "Box", Vector3.new(1.72, 1.32, 1.35), primaryCol or Color3.fromRGB(246, 250, 252), Enum.Material.SmoothPlastic), CFrame.new(0.25, -0.05, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "Rim", Vector3.new(1.78, 0.24, 1.42), accentCol or Color3.fromRGB(68, 224, 138), Enum.Material.SmoothPlastic), CFrame.new(0.25, 0.48, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "HandleL", Vector3.new(0.2, 0.42, 0.2), Color3.fromRGB(48, 56, 68), Enum.Material.Metal), CFrame.new(-0.18, 0.78, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "HandleR", Vector3.new(0.2, 0.42, 0.2), Color3.fromRGB(48, 56, 68), Enum.Material.Metal), CFrame.new(0.68, 0.78, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "HandleBar", Vector3.new(1.05, 0.2, 0.22), Color3.fromRGB(238, 56, 52), Enum.Material.SmoothPlastic), CFrame.new(0.25, 0.96, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "CrossV", Vector3.new(0.32, 0.88, 1.42), Color3.fromRGB(238, 56, 52), Enum.Material.SmoothPlastic), CFrame.new(0.25, -0.08, 0), anchorForPreview)
		weldTo(pivot, makePart(model, "CrossH", Vector3.new(0.88, 0.32, 1.42), Color3.fromRGB(238, 56, 52), Enum.Material.SmoothPlastic), CFrame.new(0.25, -0.08, 0), anchorForPreview)
	end

	WeaponModels.applySkinSilhouettes(model, pivot, skinDef, anchorForPreview, false, wName)
end

-- Ideal framing metadata for clean diagonal 3D thumbnails inside ArsenalPanel ViewportFrames
WeaponModels.PreviewMeta = {
	Bazooka = { center = Vector3.new(1.2, 0.0, 0), dist = 7.4, tilt = CFrame.Angles(math.rad(-14), math.rad(-18), math.rad(28)) },
	HomingRocket = { center = Vector3.new(1.2, 0.08, 0), dist = 7.6, tilt = CFrame.Angles(math.rad(-14), math.rad(-18), math.rad(28)) },
	SkyShell = { center = Vector3.new(1.25, 0.0, 0), dist = 7.2, tilt = CFrame.Angles(math.rad(-12), math.rad(-18), math.rad(34)) },
	Grenade = { center = Vector3.new(0.05, 0.2, 0), dist = 4.0, tilt = CFrame.Angles(math.rad(-12), math.rad(-22), math.rad(14)) },
	ClusterBomb = { center = Vector3.new(0.0, 0.18, 0), dist = 4.3, tilt = CFrame.Angles(math.rad(-16), math.rad(-24), math.rad(12)) },
	RubberBomb = { center = Vector3.new(0.06, 0.0, 0), dist = 5.9, tilt = CFrame.Angles(math.rad(-12), math.rad(-22), math.rad(10)) },
	Bat = { center = Vector3.new(2.4, 0.0, 0), dist = 7.6, tilt = CFrame.Angles(math.rad(-10), math.rad(-14), math.rad(38)) },
	RocketFist = { center = Vector3.new(1.35, 0.0, 0), dist = 5.6, tilt = CFrame.Angles(math.rad(-10), math.rad(-20), math.rad(22)) },
	Shovel = { center = Vector3.new(2.55, 0.0, 0), dist = 8.4, tilt = CFrame.Angles(math.rad(-14), math.rad(-16), math.rad(34)) },
	TurboChicken = { center = Vector3.new(0.32, 0.45, 0), dist = 4.8, tilt = CFrame.Angles(math.rad(-10), math.rad(-22), math.rad(10)) },
	RubberDuck = { center = Vector3.new(0.32, 0.28, 0), dist = 4.4, tilt = CFrame.Angles(math.rad(-12), math.rad(-24), math.rad(6)) },
	LandMine = { center = Vector3.new(0.0, 0.08, 0), dist = 4.4, tilt = CFrame.Angles(math.rad(38), math.rad(-18), math.rad(6)) },
	AirDrop = { center = Vector3.new(0.25, 0.28, 0), dist = 5.4, tilt = CFrame.Angles(math.rad(-14), math.rad(-24), math.rad(12)) },
	FireRain = { center = Vector3.new(0.0, 0.32, 0), dist = 4.9, tilt = CFrame.Angles(math.rad(-10), math.rad(-18), math.rad(14)) },
	Grapple = { center = Vector3.new(1.25, 0.0, 0), dist = 5.4, tilt = CFrame.Angles(math.rad(-12), math.rad(-18), math.rad(22)) },
	JetBooster = { center = Vector3.new(-0.32, 0.08, 0), dist = 4.7, tilt = CFrame.Angles(math.rad(-12), math.rad(-58), math.rad(8)) },
	WarpPad = { center = Vector3.new(0.35, 0.25, 0), dist = 4.8, tilt = CFrame.Angles(math.rad(-16), math.rad(-24), math.rad(6)) },
	SkipTurn = { center = Vector3.new(0.35, 0.65, 0), dist = 5.2, tilt = CFrame.Angles(math.rad(-10), math.rad(-22), math.rad(8)) },
	TwinRocket = { center = Vector3.new(1.25, 0.0, 0), dist = 7.4, tilt = CFrame.Angles(math.rad(-14), math.rad(-18), math.rad(28)) },
	DrillShell = { center = Vector3.new(1.35, 0.0, 0), dist = 7.2, tilt = CFrame.Angles(math.rad(-14), math.rad(-18), math.rad(26)) },
	StickyBomb = { center = Vector3.new(0.0, 0.08, 0), dist = 4.3, tilt = CFrame.Angles(math.rad(-14), math.rad(-18), math.rad(12)) },
	MagnetBomb = { center = Vector3.new(0.0, -0.08, 0), dist = 4.6, tilt = CFrame.Angles(math.rad(-14), math.rad(-42), math.rad(12)) },
	HammerSlam = { center = Vector3.new(2.05, 0.0, 0), dist = 7.4, tilt = CFrame.Angles(math.rad(-12), math.rad(-18), math.rad(34)) },
	WindFan = { center = Vector3.new(1.25, 0.0, 0), dist = 6.2, tilt = CFrame.Angles(math.rad(-12), math.rad(-28), math.rad(12)) },
	PartyBalloon = { center = Vector3.new(0.0, 0.25, 0), dist = 7.6, tilt = CFrame.Angles(math.rad(-16), math.rad(-20), math.rad(8)) },
	BouncyPig = { center = Vector3.new(0.28, 0.18, 0), dist = 4.4, tilt = CFrame.Angles(math.rad(-12), math.rad(-24), math.rad(8)) },
	MeteorRain = { center = Vector3.new(0.05, 0.12, 0), dist = 5.4, tilt = CFrame.Angles(math.rad(-8), math.rad(-16), math.rad(6)) },
	IceStorm = { center = Vector3.new(0.25, 0.18, 0), dist = 5.2, tilt = CFrame.Angles(math.rad(-8), math.rad(-16), math.rad(4)) },
	ThunderBolt = { center = Vector3.new(0.22, -0.05, 0), dist = 5.6, tilt = CFrame.Angles(math.rad(-8), math.rad(-16), math.rad(4)) },
	MedCrate = { center = Vector3.new(0.25, 0.18, 0), dist = 4.8, tilt = CFrame.Angles(math.rad(-16), math.rad(-26), math.rad(8)) },
}

return WeaponModels
