local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local TerrainService = {}

local terrain = workspace.Terrain
local savedIslandRegion: TerrainRegion? = nil
local savedCorner: Vector3int16? = nil
local backdropFolder: Folder? = nil
local propsFolder: Folder? = nil

local function worldToVoxelMin(v: Vector3): Vector3int16
	return Vector3int16.new(math.floor(v.X / 4), math.floor(v.Y / 4), math.floor(v.Z / 4))
end

local function worldToVoxelMax(v: Vector3): Vector3int16
	return Vector3int16.new(math.ceil(v.X / 4), math.ceil(v.Y / 4), math.ceil(v.Z / 4))
end

local function fillBox(center: Vector3, size: Vector3, material: Enum.Material)
	terrain:FillBlock(CFrame.new(center), size, material)
end

local function fillRoundColumn(x: number, bottomY: number, topY: number, zDepth: number, material: Enum.Material)
	local h = topY - bottomY
	if h <= 0.2 then
		return
	end
	local cy = (bottomY + topY) * 0.5
	fillBox(Vector3.new(x, cy, Config.PLANE_Z), Vector3.new(6.5, h, zDepth), material)
end

-- Sculpt a vivid, bright daylight sky + restrained bloom + punchy cartoon color grading (per game-visuals)
local function setupAtmosphereAndSky()
	for _, child in Lighting:GetChildren() do
		if child.Name == "BoomSky" or child.Name == "BoomAtmosphere" or child.Name == "BoomColorGrade" or child.Name == "BoomBloom" then
			child:Destroy()
		end
	end

	local sky = Instance.new("Sky")
	sky.Name = "BoomSky"
	sky.CelestialBodiesShown = false -- drawn cleanly inside backdrop so it frames the 2.5D diorama
	sky.StarCount = 0
	sky.Parent = Lighting

	local atmo = Instance.new("Atmosphere")
	atmo.Name = "BoomAtmosphere"
	atmo.Density = 0.2
	atmo.Offset = 0.3
	atmo.Color = Color3.fromRGB(168, 224, 255)
	atmo.Decay = Color3.fromRGB(122, 194, 252)
	atmo.Glare = 0.12
	atmo.Haze = 0.5
	atmo.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BoomColorGrade"
	cc.Brightness = 0.02
	cc.Contrast = 0.14
	cc.Saturation = 0.28
	cc.TintColor = Color3.fromRGB(255, 252, 242)
	cc.Parent = Lighting

	-- Restrained Bloom: ONLY bright flashes/sun glow softly; grass stays crisp!
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "BoomBloom"
	bloom.Intensity = 0.42
	bloom.Size = 22
	bloom.Threshold = 1.35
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

local function buildCartoonCloud(parent: Instance, center: Vector3, scale: number, driftFactor: number)
	local cloud = Instance.new("Model")
	cloud.Name = "Cloud"
	cloud:SetAttribute("DriftFactor", driftFactor)
	cloud.Parent = parent

	local col = Color3.fromRGB(250, 252, 255)
	local shade = Color3.fromRGB(216, 232, 248)
	local puffs = {
		{ Vector3.new(0, 0, 0), Vector3.new(18, 8, 8) * scale, col },
		{ Vector3.new(-7 * scale, 1 * scale, 0), Vector3.new(11, 7, 7) * scale, col },
		{ Vector3.new(7 * scale, 0.8 * scale, 0), Vector3.new(12, 6.5, 7) * scale, col },
		{ Vector3.new(-2 * scale, 3.8 * scale, 0), Vector3.new(10, 7, 7) * scale, col },
		{ Vector3.new(3 * scale, 3.2 * scale, 0), Vector3.new(9, 6, 7) * scale, col },
		{ Vector3.new(0, -2.6 * scale, 0.3), Vector3.new(19, 3.5, 7.5) * scale, shade },
	}
	for _, info in puffs do
		makeDecorPart(cloud, info[2], center + info[1], info[3], Enum.Material.SmoothPlastic, Enum.PartType.Ball)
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

	-- Stylized sunlit diorama sun disc with soft halo (upper-left focal anchor)
	makeDecorPart(folder, Vector3.new(36, 36, 2), Vector3.new(-108, 62, -182), Color3.fromRGB(255, 242, 165), Enum.Material.Neon, Enum.PartType.Ball, 0.55)
	makeDecorPart(folder, Vector3.new(20, 20, 2), Vector3.new(-108, 62, -180), Color3.fromRGB(255, 250, 205), Enum.Material.Neon, Enum.PartType.Ball, 0.08)

	-- Vivid turquoise waterline + white cartoon foam edge (tagged FoamWave for gentle shimmer)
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

	-- Quiet 2-layer parallax silhouette islands so foreground pops with unmistakable contrast
	local farColor = Color3.fromRGB(142, 190, 228)
	local midColor = Color3.fromRGB(102, 160, 206)
	local midGrass = Color3.fromRGB(116, 186, 162)

	local farIslands = {
		{ Vector3.new(-155, -8, -150), Vector3.new(95, 36, 16), farColor, false },
		{ Vector3.new(-35, -12, -172), Vector3.new(125, 44, 16), farColor, false },
		{ Vector3.new(120, -6, -154), Vector3.new(112, 46, 16), farColor, false },
		{ Vector3.new(-195, -10, -108), Vector3.new(58, 30, 14), midColor, true },
		{ Vector3.new(175, -10, -108), Vector3.new(64, 34, 14), midColor, true },
		{ Vector3.new(5, -15, -110), Vector3.new(76, 26, 14), midColor, true },
	}
	for _, info in farIslands do
		local p = info[1]
		local s = info[2]
		local c = info[3]
		makeDecorPart(folder, s, p, c, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		if info[4] then
			makeDecorPart(folder, Vector3.new(s.X * 0.72, 4, s.Z * 0.8), p + Vector3.new(0, s.Y * 0.44, 0), midGrass, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		end
	end

	-- Layered cartoon clouds (closer = larger & faster parallax drift!)
	local cloudSpots = {
		{ Vector3.new(-125, 48, -90), 1.4, 1.3 },
		{ Vector3.new(-42, 64, -120), 1.7, 0.75 },
		{ Vector3.new(56, 54, -92), 1.45, 1.2 },
		{ Vector3.new(138, 42, -112), 1.25, 0.9 },
		{ Vector3.new(-86, 28, -135), 1.05, 0.6 },
		{ Vector3.new(94, 24, -126), 1.15, 0.7 },
	}
	for _, info in cloudSpots do
		buildCartoonCloud(folder, info[1], info[2], info[3])
	end
end

local function buildOcean()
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

-- Smooth side-view terrain profile inspired by classic cartoon artillery dioramas
local function islandTopY(x: number): number
	-- Left plateau -> valley dip -> dramatic center hill -> right cliff
	local base = 10
	local leftHill = 10 * math.exp(-((x + 48) / 22) ^ 2)
	local rightCliff = 13 * math.exp(-((x - 48) / 20) ^ 2)
	local midBump = 7 * math.exp(-((x - 0) / 14) ^ 2)
	local ripple = math.sin(x * 0.14) * 2.2 + math.cos(x * 0.08) * 1.6
	return base + leftHill + rightCliff + midBump + ripple
end

local function islandBottomY(x: number): number
	local edgeT = math.clamp(math.abs(x) / 72, 0, 1)
	local curve = -18 + (edgeT ^ 2.1) * 24
	local stalactites = math.sin(x * 0.28) * 3.2 - math.abs(math.cos(x * 0.19)) * 2.4
	return curve + stalactites
end

local function buildIslandGeometry()
	local depthZ = Config.ISLAND_THICKNESS_Z
	local halfZ = depthZ * 0.5

	-- Organic sculpted main island cross-section
	for x = -70, 70, 4 do
		local topY = islandTopY(x)
		local botY = islandBottomY(x)
		if topY > botY + 3 then
			local rockTop = topY - 8.5
			local dirtTop = topY - 3.0
			-- Rock underside & stalactites
			fillRoundColumn(x, botY, math.max(botY + 3, rockTop), depthZ, Enum.Material.Rock)
			-- Warm brown soil cross-section (very readable like painted Worms dirt!)
			fillRoundColumn(x, rockTop - 1, dirtTop, depthZ, Enum.Material.Ground)
			-- Vivid green top grass lip
			fillRoundColumn(x, dirtTop - 0.5, topY, depthZ + 0.8, Enum.Material.Grass)
		end
	end

	-- Carve a dramatic hollow tunnel/arch underneath the center hill!
	terrain:FillBall(Vector3.new(0, -1.5, Config.PLANE_Z), 8.2, Enum.Material.Air)
	terrain:FillBall(Vector3.new(0, -1.5, Config.PLANE_Z + 5), 7.5, Enum.Material.Air)
	terrain:FillBall(Vector3.new(0, -1.5, Config.PLANE_Z - 5), 7.5, Enum.Material.Air)

	-- Classic hanging floating rock islets for vertical trick shots
	local islets = {
		{ x = -28, y = 26, rx = 11, ry = 5.2 },
		{ x = 28, y = 29, rx = 12, ry = 5.5 },
	}
	for _, isl in islets do
		for dx = -isl.rx, isl.rx, 4 do
			local frac = math.clamp(1 - (dx / isl.rx) ^ 2, 0, 1)
			local h = math.sqrt(frac) * isl.ry
			if h > 1.2 then
				fillRoundColumn(isl.x + dx, isl.y - h * 1.4, isl.y - 0.5, depthZ - 2, Enum.Material.Rock)
				fillRoundColumn(isl.x + dx, isl.y - 0.8, isl.y + h * 0.45, depthZ - 1.5, Enum.Material.Ground)
				fillRoundColumn(isl.x + dx, isl.y + h * 0.35, isl.y + h * 0.75 + 1.8, depthZ - 1.0, Enum.Material.Grass)
			end
		end
	end

	-- Smooth front & back slicing planes for ultra-crisp 2.5D side-view silhouette
	local trimSize = Vector3.new(170, 110, 22)
	fillBox(Vector3.new(0, 12, halfZ + 12.2), trimSize, Enum.Material.Air)
	fillBox(Vector3.new(0, 12, -(halfZ + 12.2)), trimSize, Enum.Material.Air)
end

-- Reused terrain query params (per roblox-physics)
local surfaceRayParams = RaycastParams.new()
surfaceRayParams.FilterType = Enum.RaycastFilterType.Include
surfaceRayParams.FilterDescendantsInstances = { terrain }
surfaceRayParams.IgnoreWater = true

local function findSurfaceY(x: number, startY: number?): number?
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

local function addPineTree(folder: Folder, x: number, startY: number?, scale: number)
	local groundY = findSurfaceY(x, startY)
	if not groundY then
		return
	end
	local tree = Instance.new("Model")
	tree.Name = "CartoonTree"
	tree.Parent = folder

	local trunkH = 4.2 * scale
	makePropPart(
		tree,
		Vector3.new(1.5 * scale, trunkH, 1.5 * scale),
		CFrame.new(x, groundY + trunkH * 0.5 - 0.3, -3.5),
		Color3.fromRGB(122, 78, 46),
		Enum.Material.Wood
	)
	local leaves = {
		{ 0.2, 5.2, Color3.fromRGB(46, 152, 62) },
		{ 2.6, 4.2, Color3.fromRGB(62, 178, 72) },
		{ 4.6, 3.0, Color3.fromRGB(88, 206, 86) },
	}
	for _, info in leaves do
		makePropPart(
			tree,
			Vector3.new(info[2] * scale, info[2] * 0.72 * scale, info[2] * scale),
			CFrame.new(x, groundY + trunkH + info[1] * scale, -3.5),
			info[3],
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
	end
end

local function addSignpost(folder: Folder, x: number, angleDeg: number)
	local groundY = findSurfaceY(x, 45)
	if not groundY then
		return
	end
	local sign = Instance.new("Model")
	sign.Name = "DangerSign"
	sign.Parent = folder

	makePropPart(
		sign,
		Vector3.new(0.6, 4.5, 0.6),
		CFrame.new(x, groundY + 1.9, -2.8) * CFrame.Angles(0, 0, math.rad(angleDeg)),
		Color3.fromRGB(130, 86, 48),
		Enum.Material.Wood
	)
	makePropPart(
		sign,
		Vector3.new(3.6, 1.8, 0.45),
		CFrame.new(x, groundY + 3.6, -2.4) * CFrame.Angles(0, 0, math.rad(angleDeg + 4)),
		Color3.fromRGB(245, 200, 56),
		Enum.Material.SmoothPlastic
	)
end

local function addFlowerCluster(folder: Folder, x: number, startY: number?, petalColor: Color3)
	local groundY = findSurfaceY(x, startY)
	if not groundY then
		return
	end
	local m = Instance.new("Model")
	m.Name = "FlowerTuft"
	m.Parent = folder
	for i = -1, 1 do
		local ox = x + i * 0.9
		makePropPart(
			m,
			Vector3.new(0.95, 0.95, 0.95),
			CFrame.new(ox, groundY + 0.35, -2.0 + math.abs(i) * 0.4),
			petalColor,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
	end
end

local function buildProps()
	if propsFolder then
		propsFolder:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "MapProps"
	folder.Parent = workspace
	propsFolder = folder

	addPineTree(folder, -60, 40, 1.1)
	addPineTree(folder, -34, 40, 0.85)
	addPineTree(folder, 58, 45, 1.2)
	addPineTree(folder, 36, 40, 0.9)
	addPineTree(folder, -28, 52, 0.72)
	addPineTree(folder, 28, 56, 0.78)

	addSignpost(folder, -14, 8)
	addSignpost(folder, 15, -7)

	addFlowerCluster(folder, -50, 40, Color3.fromRGB(255, 108, 138))
	addFlowerCluster(folder, -20, 40, Color3.fromRGB(255, 230, 82))
	addFlowerCluster(folder, 8, 40, Color3.fromRGB(255, 255, 255))
	addFlowerCluster(folder, 44, 45, Color3.fromRGB(255, 148, 62))
	addFlowerCluster(folder, -4, 40, Color3.fromRGB(255, 118, 224))
end

function TerrainService.buildIsland()
	setupAtmosphereAndSky()
	terrain:Clear()
	buildOcean()
	buildIslandGeometry()
	buildBackdrop()
	buildProps()

	-- Snapshot the pristine island so we can restore it instantaneously
	local minV = worldToVoxelMin(Config.RESET_REGION_MIN)
	local maxV = worldToVoxelMax(Config.RESET_REGION_MAX)
	local region = Region3int16.new(minV, maxV)
	savedCorner = minV
	savedIslandRegion = terrain:CopyRegion(region)
end

function TerrainService.resetIsland()
	if savedIslandRegion and savedCorner then
		terrain:PasteRegion(savedIslandRegion, savedCorner, true)
	else
		TerrainService.buildIsland()
		return
	end
	buildProps()
end

-- Paint a blackened scorched Basalt crater rim on surviving solid terrain voxels (classic Worms look!)
local function paintScorchRim(center: Vector3, innerRadius: number, outerRadius: number)
	local minX = math.floor((center.X - outerRadius) / 4) * 4
	local minY = math.floor((center.Y - outerRadius) / 4) * 4
	local minZ = math.floor((center.Z - outerRadius) / 4) * 4
	local maxX = math.ceil((center.X + outerRadius) / 4) * 4
	local maxY = math.ceil((center.Y + outerRadius) / 4) * 4
	local maxZ = math.ceil((center.Z + outerRadius) / 4) * 4

	local region = Region3.new(Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ))
	local materials, occupancies = terrain:ReadVoxels(region, 4)
	local size = materials.Size

	local changed = false
	for x = 1, size.X do
		local wx = minX + (x - 0.5) * 4
		for y = 1, size.Y do
			local wy = minY + (y - 0.5) * 4
			for z = 1, size.Z do
				local mat = materials[x][y][z]
				if mat ~= Enum.Material.Air and mat ~= Enum.Material.Water and occupancies[x][y][z] > 0.05 then
					local dx = wx - center.X
					local dy = wy - center.Y
					local dist2D = math.sqrt(dx * dx + dy * dy)
					if dist2D <= outerRadius and dist2D >= innerRadius - 3.5 then
						materials[x][y][z] = Enum.Material.Basalt
						changed = true
					end
				end
			end
		end
	end

	if changed then
		terrain:WriteVoxels(region, 4, materials, occupancies)
	end
end

-- Break/remove decorative props caught inside an explosion
function TerrainService.blastProps(center: Vector3, radius: number)
	if not propsFolder then
		return
	end
	for _, prop in propsFolder:GetChildren() do
		if prop:IsA("Model") then
			local pivot = prop:GetPivot().Position
			local d = Vector2.new(pivot.X - center.X, pivot.Y - center.Y).Magnitude
			if d <= radius + 2 then
				prop:Destroy()
			end
		end
	end
end

function TerrainService.carveCrater(position: Vector3, radius: number, scorchThickness: number?)
	local r = math.max(2.5, radius)
	local scorch = scorchThickness or Config.BAZOOKA.SCORCH_THICKNESS
	local center = Vector3.new(position.X, position.Y, Config.PLANE_Z)

	-- 1) Scorch surrounding solid terrain into dark charred Basalt
	paintScorchRim(center, r, r + scorch)

	-- 2) Punch clean hole straight through the 2.5D island slab
	terrain:FillBall(center, r, Enum.Material.Air)
	if Config.ISLAND_THICKNESS_Z > r * 1.1 then
		local offsetZ = math.min(Config.ISLAND_THICKNESS_Z * 0.36, r * 0.58)
		terrain:FillBall(Vector3.new(center.X, center.Y, Config.PLANE_Z + offsetZ), r * 0.94, Enum.Material.Air)
		terrain:FillBall(Vector3.new(center.X, center.Y, Config.PLANE_Z - offsetZ), r * 0.94, Enum.Material.Air)
	end

	-- 3) Clear blasted trees/flowers/signs
	TerrainService.blastProps(center, r)
end

return TerrainService
