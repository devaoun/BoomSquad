local GeometryService = game:GetService("GeometryService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MossySurfaceStyle = require(ReplicatedStorage.Shared.MossySurfaceStyle)
local WeaponMeshData = require(ReplicatedStorage.Shared.WeaponMeshData)

local TerrainService = {}
local envUpgradeHooked = false

local terrain = workspace.Terrain
local islandFolder: Folder? = nil
local savedIslandTemplate: Folder? = nil
local backdropFolder: Folder? = nil
local propsFolder: Folder? = nil
local mossFolder: Folder? = nil
local craterFXFolder: Folder? = nil
local carvingInProgress = false

-- Ensure persistent workspace folders exist (never destroyed on reset so RaycastParams stay valid!)
local function ensureFolder(name: string): Folder
	local f = workspace:FindFirstChild(name) :: Folder?
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = workspace
	end
	return f
end

function TerrainService.getIslandFolder(): Folder
	if not islandFolder or not islandFolder.Parent then
		islandFolder = ensureFolder("BoomIsland")
	end
	return islandFolder
end

local function fillBox(center: Vector3, size: Vector3, material: Enum.Material)
	terrain:FillBlock(CFrame.new(center), size, material)
end

-- Sculpt a vivid, bright daylight sky + restrained bloom + punchy cartoon color grading (per game-visuals)
local function setupAtmosphereAndSky()
	local preset = MossySurfaceStyle.Lighting
	for _, child in Lighting:GetChildren() do
		if child.Name == "BoomSky" or child.Name == "BoomAtmosphere" or child.Name == "BoomColorGrade" or child.Name == "BoomBloom" then
			child:Destroy()
		end
	end

	local sky = Instance.new("Sky")
	sky.Name = "BoomSky"
	sky.CelestialBodiesShown = false
	sky.StarCount = 0
	sky.Parent = Lighting

	local atmo = Instance.new("Atmosphere")
	atmo.Name = "BoomAtmosphere"
	atmo.Density = preset.Atmosphere.Density
	atmo.Offset = preset.Atmosphere.Offset
	atmo.Color = preset.Atmosphere.Color
	atmo.Decay = preset.Atmosphere.Decay
	atmo.Glare = preset.Atmosphere.Glare
	atmo.Haze = preset.Atmosphere.Haze
	atmo.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BoomColorGrade"
	cc.Brightness = preset.ColorGrade.Brightness
	cc.Contrast = preset.ColorGrade.Contrast
	cc.Saturation = preset.ColorGrade.Saturation
	cc.TintColor = preset.ColorGrade.TintColor
	cc.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "BoomBloom"
	bloom.Intensity = preset.Bloom.Intensity
	bloom.Size = preset.Bloom.Size
	bloom.Threshold = preset.Bloom.Threshold
	bloom.Parent = Lighting
end

local function makeDecorPart(parent: Instance, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function makeEllipsePart(parent: Instance, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material, transparency: number?): Part
	local p = makeDecorPart(parent, size, pos, color, material, Enum.PartType.Block, transparency)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function buildCartoonCloud(parent: Instance, center: Vector3, scale: number, driftFactor: number)
	local cloud, _ = WeaponMeshData.cloneAsset("Env_Cloud", nil, 5.2 * scale, true, false)
	if cloud then
		cloud.Name = "Cloud"
		cloud:SetAttribute("DriftFactor", driftFactor)
		for _, d in cloud:GetDescendants() do
			if d:IsA("BasePart") then d.CastShadow = false end
		end
		MossySurfaceStyle.styleModel(cloud, "cloud")
		cloud:PivotTo(CFrame.new(center))
		cloud.Parent = parent
		return
	end
	local cloudM = Instance.new("Model")
	cloudM.Name = "Cloud"
	cloudM:SetAttribute("DriftFactor", driftFactor)
	cloudM.Parent = parent

	local col = MossySurfaceStyle.Palette.Cloud
	local shade = MossySurfaceStyle.Palette.CloudShade
	local puffs = {
		{ Vector3.new(0, 0, 0), Vector3.new(20, 8, 6) * scale, col },
		{ Vector3.new(-7.5 * scale, -0.5 * scale, 0), Vector3.new(12, 6.5, 5.5) * scale, col },
		{ Vector3.new(7.5 * scale, -0.6 * scale, 0), Vector3.new(12.5, 6, 5.5) * scale, col },
		{ Vector3.new(-2.5 * scale, 2.8 * scale, 0), Vector3.new(10.5, 6.5, 5.5) * scale, col },
		{ Vector3.new(3.2 * scale, 2.3 * scale, 0), Vector3.new(9.5, 5.8, 5.2) * scale, col },
		{ Vector3.new(0, -2.1 * scale, 0.2), Vector3.new(21, 3.2, 5.8) * scale, shade },
	}
	for _, info in puffs do
		makeEllipsePart(cloudM, info[2], center + info[1], info[3], Enum.Material.SmoothPlastic)
	end
end

local function buildBackdrop()
	if backdropFolder then
		backdropFolder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "WormsBackdrop"
	folder.Parent = workspace
	backdropFolder = folder

	makeEllipsePart(folder, Vector3.new(34, 34, 2), Vector3.new(-132, 74, -182), Color3.fromRGB(255, 242, 165), Enum.Material.Neon, 0.55)
	makeEllipsePart(folder, Vector3.new(18, 18, 2), Vector3.new(-132, 74, -180), Color3.fromRGB(255, 250, 205), Enum.Material.Neon, 0.12)

	local frontZ = Config.ISLAND_THICKNESS_Z * 0.5 + 1.2
	local foam = makeDecorPart(
		folder,
		Vector3.new(Config.OCEAN_HALF_X * 2, 1.15, 2.2),
		Vector3.new(0, Config.WATER_TOP_Y + 0.2, frontZ),
		Color3.fromRGB(232, 252, 255),
		Enum.Material.Neon,
		Enum.PartType.Block,
		0.14
	)
	foam.Name = "FoamWave"
	makeDecorPart(
		folder,
		Vector3.new(Config.OCEAN_HALF_X * 2, 18, 2.0),
		Vector3.new(0, Config.WATER_TOP_Y - 9, frontZ + 0.2),
		Color3.fromRGB(28, 172, 224),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Block,
		0.3
	)

	local farColor = Color3.fromRGB(99, 136, 151)
	local midColor = Color3.fromRGB(84, 120, 114)
	local midGrass = Color3.fromRGB(99, 139, 113)

	local farIslands = {
		{ Vector3.new(-245, -24, -155), Vector3.new(125, 46, 18), farColor, false },
		{ Vector3.new(-105, -26, -176), Vector3.new(145, 52, 18), farColor, false },
		{ Vector3.new(35, -25, -170), Vector3.new(140, 48, 18), farColor, false },
		{ Vector3.new(195, -22, -156), Vector3.new(135, 54, 18), farColor, false },
		{ Vector3.new(-250, -22, -110), Vector3.new(82, 36, 16), midColor, true },
		{ Vector3.new(240, -22, -110), Vector3.new(84, 38, 16), midColor, true },
		{ Vector3.new(-18, -26, -112), Vector3.new(96, 32, 16), midColor, true },
	}
	for idx, info in farIslands do
		local p, s, c = info[1], info[2], info[3]
		local meshScale = math.max(10, s.X / 5.2)
		local islMesh = WeaponMeshData.cloneAsset("Env_FarIsland", nil, meshScale, true, false)
		if islMesh then
			islMesh.Name = "FarIsland_" .. idx
			for _, d in islMesh:GetDescendants() do
				if d:IsA("BasePart") then
					d.CastShadow = false
					if d.Name:find("_Primary") then d.Color = c end
				end
			end
			islMesh:PivotTo(CFrame.new(p + Vector3.new(0, 12, 0)) * CFrame.Angles(0, math.rad((idx % 2 == 0) and 180 or 0), 0))
			islMesh.Parent = folder
		else
			makeEllipsePart(folder, s, p, c, Enum.Material.Fabric)
			if info[4] then
				makeEllipsePart(folder, Vector3.new(s.X * 0.72, 6, s.Z * 0.9), p + Vector3.new(0, s.Y * 0.36, 0), midGrass, Enum.Material.Fabric)
			end
		end
	end

	local cloudSpots = {
		{ Vector3.new(-205, 48, -94), 1.45, 1.25 },
		{ Vector3.new(-118, 66, -122), 1.75, 0.72 },
		{ Vector3.new(-28, 56, -92), 1.4, 1.15 },
		{ Vector3.new(64, 68, -118), 1.65, 0.8 },
		{ Vector3.new(152, 46, -96), 1.35, 1.1 },
		{ Vector3.new(212, 36, -118), 1.25, 0.88 },
		{ Vector3.new(-158, 28, -138), 1.1, 0.58 },
		{ Vector3.new(108, 24, -130), 1.15, 0.68 },
	}
	for _, info in cloudSpots do
		buildCartoonCloud(folder, info[1], info[2], info[3])
	end
end

local function buildOcean()
	-- Keep sparkling Roblox Water terrain strictly for the ocean!
	local topY = Config.WATER_TOP_Y
	local bottomY = Config.OCEAN_BOTTOM_Y
	local height = topY - bottomY
	local centerY = (topY + bottomY) * 0.5
	fillBox(
		Vector3.new(0, centerY, 0),
		Vector3.new(Config.OCEAN_HALF_X * 2, height, Config.OCEAN_HALF_Z * 2),
		Enum.Material.Water
	)
end

-- Smooth wide side-view terrain profile inspired by classic cartoon artillery dioramas (240 studs!)
local function islandTopY(x: number): number
	local base = 10
	local leftPeak = 13 * math.exp(-((x + 92) / 22) ^ 2)
	local midLeft = 7 * math.exp(-((x + 38) / 18) ^ 2)
	local centerPlateau = 8 * math.exp(-((x - 0) / 16) ^ 2)
	local midRight = 6.5 * math.exp(-((x - 44) / 18) ^ 2)
	local rightPeak = 15 * math.exp(-((x - 94) / 22) ^ 2)
	local ripple = math.sin(x * 0.12) * 2.0 + math.cos(x * 0.07) * 1.5
	return base + leftPeak + midLeft + centerPlateau + midRight + rightPeak + ripple
end

local function islandBottomY(x: number): number
	local edgeT = math.clamp(math.abs(x) / 120, 0, 1)
	local curve = -20 + (edgeT ^ 2.2) * 25
	local stalactites = math.sin(x * 0.22) * 3.0 - math.abs(math.cos(x * 0.15)) * 2.2
	return curve + stalactites
end

-- Build a clean CSG slab part ready for exact smooth circular crater carving!
local function configureIslandPart(part: BasePart, name: string, color: Color3, material: Enum.Material)
	part.Name = name
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = true
	part.CanQuery = true
	part.CanTouch = false
	part.CastShadow = true
end

-- Build a smooth sloped trapezoid column between x0 and x1 so hills flow cleanly with zero voxel stair-steps!
local function makeStripParts(x0: number, x1: number, top0: number, top1: number, bot0: number, bot1: number, depthZ: number, color: Color3, material: Enum.Material, outList: { BasePart })
	local width = x1 - x0
	local cx = (x0 + x1) * 0.5
	local minTop = math.min(top0, top1)
	local maxBot = math.max(bot0, bot1)

	-- Center solid rectangle
	local rectTop = minTop
	local rectBot = maxBot
	if rectTop > rectBot + 0.15 then
		local p = Instance.new("Part")
		p.Size = Vector3.new(width + 0.15, rectTop - rectBot, depthZ)
		p.CFrame = CFrame.new(cx, (rectTop + rectBot) * 0.5, Config.PLANE_Z)
		configureIslandPart(p, "Strip", color, material)
		table.insert(outList, p)
	end

	-- Top smooth Wedge ramp (Roblox WedgePart slopes high on +Z -> low on -Z, so +90° yaw puts high end on +X!)
	local dTop = math.abs(top1 - top0)
	if dTop > 0.12 then
		local w = Instance.new("WedgePart")
		w.Size = Vector3.new(depthZ, dTop, width + 0.15)
		local yaw = if top1 >= top0 then math.rad(90) else math.rad(-90)
		w.CFrame = CFrame.new(cx, minTop + dTop * 0.5, Config.PLANE_Z) * CFrame.Angles(0, yaw, 0)
		configureIslandPart(w, "TopWedge", color, material)
		table.insert(outList, w)
	end

	-- Bottom smooth Wedge ramp
	local dBot = math.abs(bot1 - bot0)
	if dBot > 0.12 then
		local w = Instance.new("WedgePart")
		w.Size = Vector3.new(depthZ, dBot, width + 0.15)
		local yaw = if bot1 >= bot0 then math.rad(-90) else math.rad(90)
		w.CFrame = CFrame.new(cx, maxBot - dBot * 0.5, Config.PLANE_Z) * CFrame.Angles(0, yaw, math.rad(180))
		configureIslandPart(w, "BotWedge", color, material)
		table.insert(outList, w)
	end
end

local function unionChunk(parts: { BasePart }, name: string, color: Color3, material: Enum.Material, parent: Folder): BasePart?
	if #parts == 0 then
		return nil
	end
	if #parts == 1 then
		local p = parts[1]
		configureIslandPart(p, name, color, material)
		p.Parent = parent
		return p
	end
	local main = parts[1]
	local rest = {}
	for i = 2, #parts do
		table.insert(rest, parts[i])
	end
	local ok, res = pcall(function()
		return GeometryService:UnionAsync(main, rest, {
			CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
			RenderFidelity = Enum.RenderFidelity.Precise,
			SplitApart = false,
		})
	end)
	for _, p in parts do
		p:Destroy()
	end
	if ok and res and res[1] then
		local u = res[1] :: BasePart
		configureIslandPart(u, name, color, material)
		u.Parent = parent
		return u
	end
	return nil
end

local function buildIslandGeometry()
	local targetFolder = TerrainService.getIslandFolder()
	targetFolder:ClearAllChildren()

	local depthZ = Config.ISLAND_THICKNESS_Z
	local rockCol = Color3.fromRGB(142, 126, 98)   -- Warm sandstone rock matching classic cartoon look!
	local dirtCol = Color3.fromRGB(162, 126, 78)   -- Rich warm painted earth
	local grassCol = Color3.fromRGB(82, 186, 68)   -- Vivid readable green grass lip

	-- 10 vertical slices (240 studs wide!) so every CSG crater subtraction stays ultra-fast (~8-15 ms)!
	local sliceBounds = {
		{ -120, -96 }, { -96, -72 }, { -72, -48 }, { -48, -24 }, { -24, 0 },
		{ 0, 24 }, { 24, 48 }, { 48, 72 }, { 72, 96 }, { 96, 120 },
	}
	local stepX = 6

	for sIdx, bounds in sliceBounds do
		local rockParts: { BasePart } = {}
		local grassParts: { BasePart } = {}
		for x = bounds[1], bounds[2] - stepX, stepX do
			local x1 = math.min(bounds[2], x + stepX)
			local t0, t1 = islandTopY(x), islandTopY(x1)
			local b0, b1 = islandBottomY(x), islandBottomY(x1)
			if math.max(t0, t1) > math.min(b0, b1) + 2.5 then
				makeStripParts(x, x1, t0 - 2.6, t1 - 2.6, b0, b1, depthZ, rockCol, Enum.Material.Sandstone, rockParts)
				makeStripParts(x, x1, t0 + 0.1, t1 + 0.1, t0 - 2.9, t1 - 2.9, depthZ + 0.7, grassCol, Enum.Material.Grass, grassParts)
			end
		end
		local rockPart = unionChunk(rockParts, "IslandRock_" .. sIdx, rockCol, Enum.Material.Sandstone, targetFolder)
		if rockPart then
			rockPart:SetAttribute(MossySurfaceStyle.Attribute, "Soil")
		end
		local grassPart = unionChunk(grassParts, "IslandGrass_" .. sIdx, grassCol, Enum.Material.Grass, targetFolder)
		if grassPart then
			grassPart:SetAttribute(MossySurfaceStyle.Attribute, "Turf")
		end
	end

	-- Three smooth floating rounded islets across the wider training arena for vertical trick shots!
	local islets = {
		{ name = "IsletL", x = -62, y = 32, rx = 10.5, ry = 5.0 },
		{ name = "IsletM", x = 0, y = 38, rx = 9.5, ry = 4.6 },
		{ name = "IsletR", x = 62, y = 33, rx = 10.5, ry = 5.2 },
	}
	for _, isl in islets do
		local rParts: { BasePart } = {}
		local gParts: { BasePart } = {}
		local dxStep = 4
		for dx = -isl.rx, isl.rx - dxStep, dxStep do
			local x0, x1 = isl.x + dx, isl.x + dx + dxStep
			local f0 = math.clamp(1 - (dx / isl.rx) ^ 2, 0, 1)
			local f1 = math.clamp(1 - ((dx + dxStep) / isl.rx) ^ 2, 0, 1)
			local h0, h1 = math.sqrt(f0) * isl.ry, math.sqrt(f1) * isl.ry
			if math.max(h0, h1) > 0.8 then
				makeStripParts(x0, x1, isl.y + h0 * 0.15, isl.y + h1 * 0.15, isl.y - h0 * 1.25, isl.y - h1 * 1.25, depthZ - 0.6, dirtCol, Enum.Material.Ground, rParts)
				makeStripParts(x0, x1, isl.y + h0 * 0.72 + 1.2, isl.y + h1 * 0.72 + 1.2, isl.y + h0 * 0.05, isl.y + h1 * 0.05, depthZ + 0.2, grassCol, Enum.Material.Grass, gParts)
			end
		end
		local isletRock = unionChunk(rParts, isl.name .. "_Rock", dirtCol, Enum.Material.Ground, targetFolder)
		if isletRock then
			isletRock:SetAttribute(MossySurfaceStyle.Attribute, "Rock")
		end
		local isletGrass = unionChunk(gParts, isl.name .. "_Grass", grassCol, Enum.Material.Grass, targetFolder)
		if isletGrass then
			isletGrass:SetAttribute(MossySurfaceStyle.Attribute, "Turf")
		end
	end

	-- Carve crisp circular starting tunnels/arches underneath the center & side hills!
	TerrainService.carveCrater(Vector3.new(0, -1.5, Config.PLANE_Z), 9.0, 2.0, true)
	TerrainService.carveCrater(Vector3.new(-62, -1.5, Config.PLANE_Z), 5.8, 2.0, true)
	TerrainService.carveCrater(Vector3.new(62, -1.0, Config.PLANE_Z), 6.2, 2.0, true)
	MossySurfaceStyle.applyTerrainFolder(targetFolder)

	-- Save clean pristine template copy for instant <2ms island resets!
	if savedIslandTemplate then
		savedIslandTemplate:Destroy()
	end
	savedIslandTemplate = targetFolder:Clone()
	savedIslandTemplate.Name = "SavedBoomIslandTemplate"
end

-- Reused raycast params targeting the destructible CSG island folder
local surfaceRayParams = RaycastParams.new()
surfaceRayParams.FilterType = Enum.RaycastFilterType.Include
surfaceRayParams.IgnoreWater = true

local function findSurfaceY(x: number, startY: number?): number?
	surfaceRayParams.FilterDescendantsInstances = { TerrainService.getIslandFolder() }
	local hit = workspace:Raycast(Vector3.new(x, startY or 60, Config.PLANE_Z), Vector3.new(0, -85, 0), surfaceRayParams)
	return hit and hit.Position.Y or nil
end

local function makePropPart(model: Model, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Parent = model
	return p
end

local function makeSolidCollider(model: Model, name: string, size: Vector3, cframe: CFrame): Part
	local col = Instance.new("Part")
	col.Name = name
	col.Size = size
	col.CFrame = cframe
	col.Transparency = 1
	col.Anchored = true
	col.CanCollide = true
	col.CanQuery = true
	col.CanTouch = false
	col.CastShadow = false
	col.Parent = model
	return col
end

local function prepVisualOnly(model: Model, castShadow: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = castShadow
		end
	end
end

local function groundModelAt(model: Model, x: number, groundY: number, z: number, sink: number, rot: CFrame?)
	local baseRot = rot or CFrame.identity
	model:PivotTo(CFrame.new(x, groundY, z) * baseRot)
	local cf, sz = model:GetBoundingBox()
	local bottomY = cf.Position.Y - sz.Y * 0.5
	local dy = groundY - bottomY - sink
	model:PivotTo(CFrame.new(x, groundY + dy, z) * baseRot)
	return model:GetBoundingBox()
end

local function addPineTree(folder: Folder, x: number, startY: number?, scale: number)
	local groundY = findSurfaceY(x, startY)
	if not groundY then return end
	local mesh = WeaponMeshData.cloneAsset("Env_PineTree", nil, 2.05 * scale, true, false)
	if mesh then
		mesh.Name = "PineTree"
		MossySurfaceStyle.styleModel(mesh, "tree")
		prepVisualOnly(mesh, true)
		groundModelAt(mesh, x, groundY, Config.PLANE_Z, 0.35 * scale)
		-- Crisp solid hitboxes matching visible trunk & pine tiers (players bump/stand, projectiles explode!)
		makeSolidCollider(mesh, "TrunkCollider", Vector3.new(1.85 * scale, 5.1 * scale, 5.2), CFrame.new(x, groundY + 2.35 * scale, Config.PLANE_Z))
		makeSolidCollider(mesh, "CanopyLowCollider", Vector3.new(3.9 * scale, 2.2 * scale, 5.0), CFrame.new(x, groundY + 4.35 * scale, Config.PLANE_Z))
		makeSolidCollider(mesh, "CanopyTopCollider", Vector3.new(2.3 * scale, 2.0 * scale, 4.8), CFrame.new(x, groundY + 6.1 * scale, Config.PLANE_Z))
		mesh.Parent = folder
		return
	end
	local model = Instance.new("Model")
	model.Name = "PineTree"
	model.Parent = folder
	local trunkH = 3.2 * scale
	makePropPart(model, Vector3.new(trunkH, 1.05 * scale, 1.05 * scale), CFrame.new(x, groundY + trunkH * 0.5 - 0.3, Config.PLANE_Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(190, 160, 128), Enum.Material.Wood, Enum.PartType.Cylinder)
	local foliageColors = { Color3.fromRGB(196, 220, 185), Color3.fromRGB(210, 230, 195), Color3.fromRGB(226, 240, 212) }
	for i, c in foliageColors do
		local w = (4.6 - i * 1.15) * scale
		local yOff = groundY + trunkH + i * 1.45 * scale - 0.4
		makePropPart(model, Vector3.new(w, 2.3 * scale, w * 0.72), CFrame.new(x, yOff, Config.PLANE_Z), c, Enum.Material.LeafyGrass, Enum.PartType.Ball)
	end
	makeSolidCollider(model, "TrunkCollider", Vector3.new(1.5 * scale, trunkH, 5.0), CFrame.new(x, groundY + trunkH * 0.5 - 0.2, Config.PLANE_Z))
	makeSolidCollider(model, "CanopyCollider", Vector3.new(3.8 * scale, 3.6 * scale, 4.8), CFrame.new(x, groundY + trunkH + 1.4 * scale, Config.PLANE_Z))
end

local function addBoulder(folder: Folder, x: number, startY: number?, scale: number)
	local groundY = findSurfaceY(x, startY)
	if not groundY then return end
	local mesh = WeaponMeshData.cloneAsset("Env_Boulder", nil, 1.48 * scale, true, false)
	if mesh then
		mesh.Name = "Boulder"
		MossySurfaceStyle.styleModel(mesh, "boulder")
		prepVisualOnly(mesh, true)
		local _, sz = groundModelAt(mesh, x, groundY, Config.PLANE_Z, 0.28 * scale, CFrame.Angles(0, math.rad(math.random(-22, 22)), 0))
		makeSolidCollider(mesh, "RockCollider", Vector3.new(sz.X * 0.88, sz.Y * 0.90, 5.0), CFrame.new(x, groundY + sz.Y * 0.40 - 0.12, Config.PLANE_Z))
		mesh.Parent = folder
		return
	end
	local model = Instance.new("Model")
	model.Name = "Boulder"
	model.Parent = folder
	makePropPart(model, Vector3.new(2.8 * scale, 2.0 * scale, 2.2 * scale), CFrame.new(x, groundY + 0.4 * scale, Config.PLANE_Z) * CFrame.Angles(0, 0, math.rad(math.random(-12, 12))), Color3.fromRGB(196, 208, 198), Enum.Material.Rock, Enum.PartType.Ball)
	makeSolidCollider(model, "RockCollider", Vector3.new(2.5 * scale, 1.8 * scale, 5.0), CFrame.new(x, groundY + 0.65 * scale, Config.PLANE_Z))
end

local function addFlowerCluster(folder: Folder, x: number, startY: number?)
	local groundY = findSurfaceY(x, startY)
	if not groundY then return end
	local mesh = WeaponMeshData.cloneAsset("Env_Flowers", nil, 1.65, true, false)
	if mesh then
		mesh.Name = "Flowers"
		MossySurfaceStyle.styleModel(mesh, "flowers")
		prepVisualOnly(mesh, false)
		groundModelAt(mesh, x, groundY, Config.PLANE_Z + 2.35, 0.15)
		mesh.Parent = folder
		return
	end
	local model = Instance.new("Model")
	model.Name = "Flowers"
	model.Parent = folder
	local petalColors = { MossySurfaceStyle.Palette.FlowerRose, MossySurfaceStyle.Palette.FlowerCream, MossySurfaceStyle.Palette.FlowerAmber }
	for i = -1, 1 do
		local fx = x + i * 1.1
		makePropPart(model, Vector3.new(0.18, 1.0, 0.18), CFrame.new(fx, groundY + 0.35, Config.PLANE_Z + 2.35), Color3.fromRGB(188, 208, 168), Enum.Material.Grass)
		makePropPart(model, Vector3.new(0.75, 0.75, 0.75), CFrame.new(fx, groundY + 0.95, Config.PLANE_Z + 2.35), petalColors[((i + 1) % #petalColors) + 1], Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
end

local function addWoodenSign(folder: Folder, x: number, startY: number?)
	local groundY = findSurfaceY(x, startY)
	if not groundY then return end
	local mesh = WeaponMeshData.cloneAsset("Env_DangerSign", nil, 1.62, true, false)
	if mesh then
		mesh.Name = "DangerSign"
		MossySurfaceStyle.styleModel(mesh, "sign")
		prepVisualOnly(mesh, false)
		groundModelAt(mesh, x, groundY, Config.PLANE_Z + 2.45, 0.25)
		mesh.Parent = folder
		return
	end
	local model = Instance.new("Model")
	model.Name = "DangerSign"
	model.Parent = folder
	makePropPart(model, Vector3.new(0.42, 3.2, 0.42), CFrame.new(x, groundY + 1.3, Config.PLANE_Z + 2.45), MossySurfaceStyle.Palette.SignDark, Enum.Material.Wood)
	makePropPart(model, Vector3.new(2.8, 1.65, 0.36), CFrame.new(x, groundY + 2.75, Config.PLANE_Z + 2.45) * CFrame.Angles(0, 0, math.rad(-5)), MossySurfaceStyle.Palette.SignWood, Enum.Material.Wood)
	makePropPart(model, Vector3.new(0.4, 0.95, 0.45), CFrame.new(x - 0.5, groundY + 2.8, Config.PLANE_Z + 2.49) * CFrame.Angles(0, 0, math.rad(18)), MossySurfaceStyle.Palette.SignAccent, Enum.Material.SmoothPlastic)
	makePropPart(model, Vector3.new(0.4, 0.95, 0.45), CFrame.new(x + 0.5, groundY + 2.8, Config.PLANE_Z + 2.49) * CFrame.Angles(0, 0, math.rad(-18)), MossySurfaceStyle.Palette.SignAccent, Enum.Material.SmoothPlastic)
end

local function buildProps()
	if propsFolder then
		propsFolder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "WormsProps"
	folder.Parent = workspace
	propsFolder = folder

	-- Ground solid PineTrees (spaced cleanly away from spawns, bots & mines!)
	addPineTree(folder, -112, 48, 1.12)
	addPineTree(folder, -72, 26, 0.95)
	addPineTree(folder, -8, 26, 0.90)
	addPineTree(folder, 112, 52, 1.15)
	-- Scenic solid PineTrees perched on the 3 floating islets
	addPineTree(folder, -62, 48, 0.82)
	addPineTree(folder, 0, 52, 0.78)
	addPineTree(folder, 67, 48, 0.80)

	-- Waist-high solid Boulder cover on the combat plane
	addBoulder(folder, -31, 40, 1.38)
	addBoulder(folder, 34, 40, 1.48)
	addBoulder(folder, 95, 50, 1.40)

	-- Foreground decorative flowers & warning signs (clearly in front at Z=+2.35/+2.45, non-blocking)
	addFlowerCluster(folder, -92, 48)
	addFlowerCluster(folder, -54, 24)
	addFlowerCluster(folder, -15, 40)
	addFlowerCluster(folder, 18, 40)
	addFlowerCluster(folder, 50, 40)
	addFlowerCluster(folder, 77, 44)
	addFlowerCluster(folder, 108, 52)
	addWoodenSign(folder, -38, 40)
	addWoodenSign(folder, 60, 26)
end

local function makeMossDetailPart(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = "MossPatch"
	p.Size = size
	p.CFrame = cframe
	p.Shape = Enum.PartType.Ball
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- Surface-only moss detail for Style 4. All pieces are visual-only so they never affect
-- collision, aiming, bot navigation, or terrain raycasts. Deterministic seed keeps resets stable.
local function buildMossDetails()
	if mossFolder then
		mossFolder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "BoomMossDetails"
	folder.Parent = workspace
	mossFolder = folder

	local rng = Random.new(90417)
	local depthFront = Config.ISLAND_THICKNESS_Z * 0.5
	local topTints = {
		Color3.fromRGB(196, 222, 184),
		Color3.fromRGB(212, 232, 198),
		Color3.fromRGB(228, 240, 214),
	}
	local mossTints = {
		Color3.fromRGB(148, 180, 118),
		Color3.fromRGB(170, 198, 134),
		Color3.fromRGB(188, 210, 150),
	}

	-- Low moss mounds tucked along the turf/front edge.
	for i = 1, 18 do
		local x = -113 + (i - 0.5) * (226 / 18) + rng:NextNumber(-2, 2)
		local y = findSurfaceY(x, 80)
		if y then
			local sx = rng:NextNumber(2.8, 5.2)
			local sy = rng:NextNumber(0.14, 0.26)
			local sz = rng:NextNumber(0.7, 1.4)
			makeMossDetailPart(
				folder,
				Vector3.new(sx, sy, sz),
				CFrame.new(x, y + sy * 0.10, depthFront + 0.1) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0),
				topTints[rng:NextInteger(1, #topTints)],
				Enum.Material.LeafyGrass
			)
		end
	end

	-- Small moss colonies clinging to the cut soil face.
	for _ = 1, 34 do
		local x = rng:NextNumber(-113, 113)
		local y = findSurfaceY(x, 80)
		if y then
			local drop = rng:NextNumber(0.55, 1.9)
			local sy = rng:NextNumber(0.35, 0.85)
			local sx = rng:NextNumber(0.55, 1.55)
			makeMossDetailPart(
				folder,
				Vector3.new(sx, sy, 0.12),
				CFrame.new(x, y - drop, depthFront + 0.16) * CFrame.Angles(0, 0, rng:NextNumber(-0.5, 0.5)),
				mossTints[rng:NextInteger(1, #mossTints)],
				Enum.Material.Grass
			)
		end
	end

	-- Moss caps parented to boulders so blastProps removes them together with the boulder.
	if propsFolder then
		for _, model in ipairs(propsFolder:GetChildren()) do
			if model:IsA("Model") and model:FindFirstChild("RockCollider") then
				local cf, sz = model:GetBoundingBox()
				for j = 1, 3 do
					local sx = rng:NextNumber(0.45, 0.95) * math.clamp(sz.X / 3.4, 0.7, 1.5)
					local sy = rng:NextNumber(0.16, 0.30)
					local ox = rng:NextNumber(-0.30, 0.30) * sz.X
					local oz = sz.Z * 0.30
					makeMossDetailPart(
						model,
						Vector3.new(sx * 2.0, sy, sx * 1.05),
						CFrame.new(cf.Position.X + ox, cf.Position.Y + sz.Y * 0.5 - 0.10 - j * 0.04, cf.Position.Z + oz) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0),
						topTints[rng:NextInteger(1, #topTints)],
						Enum.Material.LeafyGrass
					)
				end
			end
		end
	end
end

function TerrainService.buildIsland()
	setupAtmosphereAndSky()
	terrain:Clear()
	buildOcean()
	craterFXFolder = ensureFolder("BoomCraterFX")
	craterFXFolder:ClearAllChildren()
	buildIslandGeometry()
	buildBackdrop()
	buildProps()
	buildMossDetails()
	-- Auto-upgrade fallback backdrop/props to Blender meshes as soon as WeaponMeshPreloader finishes!
	if not ReplicatedStorage:GetAttribute("WeaponMeshesReady") and not envUpgradeHooked then
		envUpgradeHooked = true
		task.spawn(function()
			local conn: RBXScriptConnection? = nil
			conn = ReplicatedStorage:GetAttributeChangedSignal("WeaponMeshesReady"):Connect(function()
				if ReplicatedStorage:GetAttribute("WeaponMeshesReady") then
					if conn then conn:Disconnect() end
					buildBackdrop()
					buildProps()
					buildMossDetails()
				end
			end)
		end)
	end
end

function TerrainService.resetIsland()
	-- Never replace/reset the CSG folder while a SubtractAsync operation is still in flight.
	while carvingInProgress do task.wait() end
	if craterFXFolder then
		craterFXFolder:ClearAllChildren()
	end
	local targetFolder = TerrainService.getIslandFolder()
	targetFolder:ClearAllChildren()
	if savedIslandTemplate then
		for _, child in savedIslandTemplate:GetChildren() do
			child:Clone().Parent = targetFolder
		end
	else
		TerrainService.buildIsland()
		return
	end
	MossySurfaceStyle.applyTerrainFolder(targetFolder)
	buildProps()
	buildMossDetails()
end

-- Break/remove decorative & destructible props caught inside an explosion (uses exact 2D bounding box distance!)
function TerrainService.blastProps(center: Vector3, radius: number)
	if propsFolder then
		for _, prop in propsFolder:GetChildren() do
			if prop:IsA("Model") then
				local cf, sz = prop:GetBoundingBox()
				local dx = math.max(0, math.abs(center.X - cf.Position.X) - sz.X * 0.5)
				local dy = math.max(0, math.abs(center.Y - cf.Position.Y) - sz.Y * 0.5)
				if math.sqrt(dx * dx + dy * dy) <= radius + 1.2 then
					prop:Destroy()
				end
			end
		end
	end
	if mossFolder then
		for _, patch in mossFolder:GetChildren() do
			if patch:IsA("BasePart") then
				local p = patch.Position
				local dx = p.X - center.X
				local dy = p.Y - center.Y
				if math.sqrt(dx * dx + dy * dy) <= radius + 3.2 then
					patch:Destroy()
				end
			end
		end
	end
end

-- Spawn glowing orange-yellow flames & wispy smoke along the freshly cut circular crater edge
-- ONLY incendiary weapons (burning == true) produce persistent flames; regular explosions produce brief ash smoke only!
local function spawnCraterEdgeFX(center: Vector3, _r: number, edgePoints: { Vector3 }, burning: boolean, duration: number)
	if #edgePoints == 0 then return end
	local folder = craterFXFolder or ensureFolder("BoomCraterFX")
	craterFXFolder = folder

	local fxModel = Instance.new("Model")
	fxModel.Name = if burning then "BurningCraterFX" else "CraterSmokeFX"
	fxModel.Parent = folder

	for idx, pt in edgePoints do
		local node = Instance.new("Part")
		node.Size = Vector3.new(0.8, 0.8, 0.8)
		node.Position = pt + Vector3.new(0, 0, Config.ISLAND_THICKNESS_Z * 0.5 + 0.25)
		node.Transparency = 1
		node.Anchored = true
		node.CanCollide = false
		node.CanQuery = false
		node.CanTouch = false
		node.Parent = fxModel

		if burning then
			local embers = Instance.new("ParticleEmitter")
			embers.Texture = "rbxasset://textures/particles/fire_main.dds"
			embers.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 248, 148)),
				ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 128, 28)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 36, 12)),
			})
			embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.3), NumberSequenceKeypoint.new(1, 0.35) })
			embers.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.04), NumberSequenceKeypoint.new(1, 1) })
			embers.LightEmission = 0.95
			embers.Lifetime = NumberRange.new(0.55, 1.15)
			embers.Rate = 20
			embers.Speed = NumberRange.new(2.0, 5.2)
			embers.SpreadAngle = Vector2.new(28, 28)
			embers.Acceleration = Vector3.new(0, 7.5, 0)
			embers.Parent = node

			if idx % 2 == 1 then
				local glow = Instance.new("PointLight")
				glow.Color = Color3.fromRGB(255, 132, 36)
				glow.Brightness = 2.6
				glow.Range = 14
				glow.Shadows = false
				glow.Parent = node
			end
		end

		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = if burning
			then ColorSequence.new(Color3.fromRGB(78, 66, 62), Color3.fromRGB(148, 148, 154))
			else ColorSequence.new(Color3.fromRGB(122, 126, 132), Color3.fromRGB(196, 202, 210))
		smoke.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if burning then 1.5 else 1.2),
			NumberSequenceKeypoint.new(1, if burning then 4.0 else 3.0),
		})
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if burning then 0.38 else 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		smoke.Lifetime = NumberRange.new(1.0, if burning then 2.1 else 1.6)
		smoke.Rate = if burning then 9 else 5
		smoke.Speed = NumberRange.new(1.2, 2.8)
		smoke.SpreadAngle = Vector2.new(24, 24)
		smoke.Acceleration = Vector3.new(0, 4.4, 0)
		smoke.Parent = node
	end

	task.delay(duration, function()
		if not fxModel.Parent then return end
		for _, d in fxModel:GetDescendants() do
			if d:IsA("ParticleEmitter") or d:IsA("PointLight") then
				d.Enabled = false
			end
		end
		task.delay(2.0, function()
			if fxModel.Parent then
				fxModel:Destroy()
			end
		end)
	end)
end

-- Try the precise CSG options first, then retry with engine defaults if the precise pass
-- fails (GeometryService occasionally rejects a previously-carved non-manifold union).
local function subtractChunk(part: BasePart, cutter: Part): (boolean, { BasePart }?)
	local optionSets = {
		{
			CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
			RenderFidelity = Enum.RenderFidelity.Precise,
			SplitApart = false,
		},
		{
			CollisionFidelity = Enum.CollisionFidelity.Default,
			RenderFidelity = Enum.RenderFidelity.Automatic,
			SplitApart = false,
		},
	}
	local lastError: any = nil
	for _, options in ipairs(optionSets) do
		if not part.Parent then
			break
		end
		local ok, res = pcall(function()
			return GeometryService:SubtractAsync(part, { cutter }, options)
		end)
		if ok and res then
			return true, res :: { BasePart }
		end
		lastError = if ok then "SubtractAsync returned nil" else res
		-- Give the geometry worker a tick before the lighter fallback attempt.
		task.wait()
	end
	return false, lastError
end

-- Internal implementation. All public calls are serialized by TerrainService.carveCrater
-- so overlapping salvos can never edit the same UnionOperation at the same time.
local function carveCraterUnlocked(position: Vector3, radius: number, _scorchThickness: number?, silent: boolean?, fireOpts: { burning: boolean?, burnDuration: number?, noSmoke: boolean? }?): { Vector3 }
	local targetFolder = TerrainService.getIslandFolder()
	local r = math.max(2.2, radius)
	local center = Vector3.new(position.X, position.Y, Config.PLANE_Z)
	local sliceDepth = Config.ISLAND_THICKNESS_Z + 18

	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { targetFolder }
	op.MaxParts = 64

	-- Find every island chunk overlapping this circle's diameter
	local hits = workspace:GetPartBoundsInBox(CFrame.new(center), Vector3.new(r * 2 + 1, r * 2 + 1, sliceDepth), op)
	if #hits == 0 then
		TerrainService.blastProps(center, r)
		return {}
	end

	local cutter = Instance.new("Part")
	cutter.Shape = Enum.PartType.Cylinder
	cutter.Size = Vector3.new(sliceDepth, r * 2, r * 2)
	cutter.CFrame = CFrame.new(center) * CFrame.Angles(0, math.rad(90), 0)
	cutter.Color = if fireOpts and fireOpts.noSmoke then Color3.fromRGB(142, 186, 212) else Color3.fromRGB(48, 36, 28)
	cutter.Material = if fireOpts and fireOpts.noSmoke then Enum.Material.Ice else Enum.Material.Slate
	cutter.Anchored = true
	cutter.CanCollide = false
	cutter.CanQuery = false

	local carvedAny = false
	for _, part in hits do
		if part:IsA("BasePart") and part.Parent == targetFolder then
			local surfaceKind = part:GetAttribute(MossySurfaceStyle.Attribute)
			if surfaceKind ~= "Turf" and surfaceKind ~= "Soil" and surfaceKind ~= "Rock" then
				if string.find(part.Name, "Grass", 1, true) then
					surfaceKind = "Turf"
				elseif string.find(part.Name, "Islet", 1, true) then
					surfaceKind = "Rock"
				else
					surfaceKind = "Soil"
				end
			end
			local ok, res = subtractChunk(part, cutter)
			if ok then
				carvedAny = true
				part:Destroy()
				for _, newPart in res or {} do
					local np = newPart
					np.Anchored = true
					np.CanCollide = true
					np.CanQuery = true
					np.CanTouch = false
					np.CastShadow = true
					np.Parent = targetFolder
					np:SetAttribute(MossySurfaceStyle.Attribute, surfaceKind)
					MossySurfaceStyle.applyTerrainPart(np, surfaceKind)
				end
			else
				warn(string.format("[TerrainService] Subtract failed for %s at %s: %s", part.Name, tostring(center), tostring(res)))
			end
		end
	end

	cutter:Destroy()

	-- Raycast outward from hole center to place flames/smoke EXACTLY on the carved circular rim!
	local edgePoints: { Vector3 } = {}
	if not silent then
		local rimRayParams = RaycastParams.new()
		rimRayParams.FilterType = Enum.RaycastFilterType.Include
		rimRayParams.FilterDescendantsInstances = { targetFolder }
		rimRayParams.IgnoreWater = true
		for i = 0, 15 do
			local a = i * (math.pi * 2 / 16)
			local dir = Vector3.new(math.cos(a), math.sin(a), 0)
			local rh = workspace:Raycast(center, dir * (r + 1.6), rimRayParams)
			if rh then
				table.insert(edgePoints, rh.Position)
				if #edgePoints >= 7 then break end
			end
		end
		local isBurning = (fireOpts ~= nil and fireOpts.burning == true)
		local noSmoke = (fireOpts ~= nil and fireOpts.noSmoke == true)
		if not noSmoke then
			local dur = if isBurning then ((fireOpts and fireOpts.burnDuration) or 5.5) else 2.0
			spawnCraterEdgeFX(center, r, edgePoints, isBurning, dur)
		end
	end
	TerrainService.blastProps(center, r)
	return edgePoints
end

-- Public serialized entry point. Returns empty rim data if the engine rejects the cut,
-- but no partial/overwritten CSG operation can silently destroy another salvo's crater.
function TerrainService.carveCrater(position: Vector3, radius: number, scorchThickness: number?, silent: boolean?, fireOpts: { burning: boolean?, burnDuration: number?, noSmoke: boolean? }?): { Vector3 }
	if position.X ~= position.X or position.Y ~= position.Y or position.Z ~= position.Z or radius ~= radius then
		return {}
	end
	while carvingInProgress do
		task.wait()
	end
	carvingInProgress = true
	local ok, result = pcall(carveCraterUnlocked, position, radius, scorchThickness, silent, fireOpts)
	carvingInProgress = false
	if not ok then
		warn(string.format("[TerrainService] carveCrater failed at %s (r=%.1f): %s", tostring(position), radius, tostring(result)))
		return {}
	end
	return result or {}
end

return TerrainService
