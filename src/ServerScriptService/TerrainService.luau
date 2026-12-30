local CollectionService = game:GetService("CollectionService")
local GeometryService = game:GetService("GeometryService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapRegistry = require(ReplicatedStorage.Shared.MapRegistry)
local MossySurfaceStyle = require(ReplicatedStorage.Shared.MossySurfaceStyle)
local MapThemeBuilders = require(script.Parent.MapThemeBuilders)
local MapGeometryBuilders = require(script.Parent.MapGeometryBuilders)

local TerrainService = {}
local envUpgradeHooked = false

local terrain = workspace.Terrain
local islandFolder: Folder? = nil
local savedTemplates: { [string]: Folder } = {}
local backdropFolder: Folder? = nil
local propsFolder: Folder? = nil
local mossFolder: Folder? = nil
local craterFXFolder: Folder? = nil
local carvingInProgress = false
local carveVersion = 0
local currentMapId: string = MapRegistry.DEFAULT_MAP_ID

function TerrainService.getCarveVersion(): number
	return carveVersion
end

function TerrainService.getCurrentMapId(): string
	return currentMapId
end

function TerrainService.getCurrentMap()
	return MapRegistry.get(currentMapId)
end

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

-- Apply active map's Lighting / Atmosphere / ColorGrade / Bloom preset
local function setupAtmosphereAndSky(mapDef: any)
	local preset = mapDef.lighting or MossySurfaceStyle.Lighting
	Lighting.ClockTime = preset.ClockTime
	Lighting.GeographicLatitude = preset.GeographicLatitude
	Lighting.Brightness = preset.Brightness
	Lighting.ShadowSoftness = preset.ShadowSoftness
	Lighting.Ambient = preset.Ambient
	Lighting.OutdoorAmbient = preset.OutdoorAmbient
	Lighting.ColorShift_Top = preset.ColorShiftTop or Color3.new(0, 0, 0)
	Lighting.ColorShift_Bottom = preset.ColorShiftBottom or Color3.new(0, 0, 0)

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

local function applyWaterTheme(mapDef: any)
	terrain.WaterColor = mapDef.waterColor or Color3.fromRGB(48, 164, 206)
	terrain.WaterTransparency = mapDef.waterTransparency or 0.25
	terrain.WaterReflectance = mapDef.waterReflectance or 0.45
end

local function clearWorkspaceFolder(name: string)
	while true do
		local existing = workspace:FindFirstChild(name)
		if not existing then break end
		existing:Destroy()
	end
end

local function buildBackdrop(mapDef: any)
	clearWorkspaceFolder("WormsBackdrop")
	local folder = Instance.new("Folder")
	folder.Name = "WormsBackdrop"
	folder.Parent = workspace
	backdropFolder = folder
	if mapDef.blenderBackdropImage then
		local rect = mapDef.backdropRect
		local bw = (rect and rect.w) or 640
		local bh = (rect and rect.h) or 360
		local by = (rect and rect.y) or 82
		local bz = (rect and rect.z) or -92
		local board = Instance.new("Part")
		board.Name = "BlenderParallaxBackdrop"
		board.Size = Vector3.new(bw, bh, 1)
		board.CFrame = CFrame.new(0, by, bz)
		board.Transparency = 1
		board.Anchored = true
		board.CanCollide = false
		board.CanQuery = false
		board.CanTouch = false
		board.CastShadow = false
		board.Parent = folder

		local sg = Instance.new("SurfaceGui")
		sg.Name = "BackdropGui"
		sg.Face = Enum.NormalId.Back
		sg.LightInfluence = 0
		sg.Brightness = 1.05
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(1600, 900)
		sg.AlwaysOnTop = false
		sg.Parent = board

		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = mapDef.blenderBackdropImage
		img.ScaleType = Enum.ScaleType.Stretch
		img.Parent = sg
		return
	end
	MapThemeBuilders.buildBackdrop(folder, mapDef)
end

local function clearOcean()
	-- Scoped ocean clear: NEVER calls terrain:Clear(), preserving Lobby 3D Grass Terrain at Z=600!
	local topY = Config.WATER_TOP_Y + 4
	local bottomY = Config.OCEAN_BOTTOM_Y - 4
	local height = topY - bottomY
	local centerY = (topY + bottomY) * 0.5
	fillBox(
		Vector3.new(0, centerY, 0),
		Vector3.new(Config.OCEAN_HALF_X * 2 + 16, height, Config.OCEAN_HALF_Z * 2 + 16),
		Enum.Material.Air
	)
	terrain:SetAttribute("HasBoomOcean", false)
end

local function buildOcean(mapDef: any)
	applyWaterTheme(mapDef)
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
	terrain:SetAttribute("HasBoomOcean", true)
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

	local rectTop = minTop
	local rectBot = maxBot
	if rectTop > rectBot + 0.15 then
		local p = Instance.new("Part")
		p.Size = Vector3.new(width + 0.15, rectTop - rectBot, depthZ)
		p.CFrame = CFrame.new(cx, (rectTop + rectBot) * 0.5, Config.PLANE_Z)
		configureIslandPart(p, "Strip", color, material)
		table.insert(outList, p)
	end

	local dTop = math.abs(top1 - top0)
	if dTop > 0.12 then
		local w = Instance.new("WedgePart")
		w.Size = Vector3.new(depthZ, dTop, width + 0.15)
		local yaw = if top1 >= top0 then math.rad(90) else math.rad(-90)
		w.CFrame = CFrame.new(cx, minTop + dTop * 0.5, Config.PLANE_Z) * CFrame.Angles(0, yaw, 0)
		configureIslandPart(w, "TopWedge", color, material)
		table.insert(outList, w)
	end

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
		if u:IsA("UnionOperation") then
			u.UsePartColor = true
		end
		configureIslandPart(u, name, color, material)
		u.Parent = parent
		return u
	end
	return nil
end

local function isDecorativeBlenderPart(part: BasePart): boolean
	local n = string.lower(part.Name)
	-- Keep waterfalls, foam lines, waves, glow bulbs, vines & decorative ropes non-blocking
	if string.find(n, "wf_", 1, true)
		or string.find(n, "foam", 1, true)
		or string.find(n, "wave", 1, true)
		or string.find(n, "glow", 1, true)
		or string.find(n, "lantern", 1, true)
		or string.find(n, "vine", 1, true)
		or string.find(n, "rope", 1, true)
		or string.find(n, "flag", 1, true)
		or string.find(n, "flower", 1, true)
		or string.find(n, "fern", 1, true)
		or string.find(n, "tuft", 1, true)
		or string.find(n, "void", 1, true)
		or string.find(n, "inner", 1, true)
		or string.find(n, "glassdome", 1, true)
	then
		return true
	end
	return false
end

local function cloneBlenderMap(modelName: string, targetFolder: Folder): boolean
	local bm = ServerStorage:FindFirstChild("BlenderMaps")
	if not bm then return false end
	local tpl = bm:FindFirstChild(modelName)
	if not tpl or not tpl:IsA("Model") then return false end
	local inst = tpl:Clone()
	inst.Name = "BlenderDiorama_" .. modelName
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanTouch = false
			d:SetAttribute("IsBlenderMap", true)
			local deco = isDecorativeBlenderPart(d)
			d.CanCollide = not deco
			d.CanQuery = not deco
			d.CastShadow = not deco
		end
	end
	inst.Parent = targetFolder
	return true
end

local function buildIslandGeometry(mapDef: any)
	local targetFolder = TerrainService.getIslandFolder()
	targetFolder:ClearAllChildren()

	-- Real Blender 3D Diorama meshes (if provided)
	if mapDef.blenderModel and cloneBlenderMap(mapDef.blenderModel, targetFolder) then
		return
	end

	-- Fast cached restore if this map was already sculpted once during this server session!
	local cached = savedTemplates[mapDef.id]
	if cached then
		for _, child in cached:GetChildren() do
			child:Clone().Parent = targetFolder
		end
		if not MapGeometryBuilders.hasCustom(mapDef.id) then
			MossySurfaceStyle.applyTerrainFolder(targetFolder, mapDef.surfaces)
		end
		return
	end

	-- Custom multi-structure worm-scale CSG dioramas (completely unique silhouette per map!)
	if MapGeometryBuilders.hasCustom(mapDef.id) then
		MapGeometryBuilders.build(targetFolder, mapDef)
		local snap = targetFolder:Clone()
		snap.Name = "SavedTemplate_" .. mapDef.id
		savedTemplates[mapDef.id] = snap
		return
	end

	local depthZ = Config.ISLAND_THICKNESS_Z
	local ov = mapDef.surfaces
	local rockCol = (ov and ov.Soil and ov.Soil.PartColor) or Color3.fromRGB(142, 126, 98)
	local rockMat = (ov and ov.Soil and ov.Soil.Material) or Enum.Material.Sandstone
	local dirtCol = (ov and ov.Rock and ov.Rock.PartColor) or Color3.fromRGB(162, 126, 78)
	local dirtMat = (ov and ov.Rock and ov.Rock.Material) or Enum.Material.Ground
	local grassCol = (ov and ov.Turf and ov.Turf.PartColor) or Color3.fromRGB(82, 186, 68)
	local grassMat = (ov and ov.Turf and ov.Turf.Material) or Enum.Material.Grass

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
			local t0, t1 = mapDef.topY(x), mapDef.topY(x1)
			local b0, b1 = mapDef.bottomY(x), mapDef.bottomY(x1)
			if math.max(t0, t1) > math.min(b0, b1) + 2.5 then
				makeStripParts(x, x1, t0 - 2.6, t1 - 2.6, b0, b1, depthZ, rockCol, rockMat, rockParts)
				makeStripParts(x, x1, t0 + 0.1, t1 + 0.1, t0 - 2.9, t1 - 2.9, depthZ + 0.7, grassCol, grassMat, grassParts)
			end
		end
		local rockPart = unionChunk(rockParts, "IslandRock_" .. sIdx, rockCol, rockMat, targetFolder)
		if rockPart then
			rockPart:SetAttribute(MossySurfaceStyle.Attribute, "Soil")
		end
		local grassPart = unionChunk(grassParts, "IslandGrass_" .. sIdx, grassCol, grassMat, targetFolder)
		if grassPart then
			grassPart:SetAttribute(MossySurfaceStyle.Attribute, "Turf")
		end
	end

	for _, isl in mapDef.islets do
		local rParts: { BasePart } = {}
		local gParts: { BasePart } = {}
		local dxStep = 4
		local bodyKey = isl.bodySurface or "Rock"
		local topKey = isl.topSurface or "Turf"
		local bOv = ov and ov[bodyKey]
		local tOv = ov and ov[topKey]
		local bCol = (bOv and bOv.PartColor) or dirtCol
		local bMat = (bOv and bOv.Material) or dirtMat
		local tCol = (tOv and tOv.PartColor) or grassCol
		local tMat = (tOv and tOv.Material) or grassMat
		for dx = -isl.rx, isl.rx - dxStep, dxStep do
			local x0, x1 = isl.x + dx, isl.x + dx + dxStep
			local f0 = math.clamp(1 - (dx / isl.rx) ^ 2, 0, 1)
			local f1 = math.clamp(1 - ((dx + dxStep) / isl.rx) ^ 2, 0, 1)
			local h0, h1 = math.sqrt(f0) * isl.ry, math.sqrt(f1) * isl.ry
			if math.max(h0, h1) > 0.8 then
				makeStripParts(x0, x1, isl.y + h0 * 0.15, isl.y + h1 * 0.15, isl.y - h0 * 1.25, isl.y - h1 * 1.25, depthZ - 0.6, bCol, bMat, rParts)
				makeStripParts(x0, x1, isl.y + h0 * 0.72 + 1.2, isl.y + h1 * 0.72 + 1.2, isl.y + h0 * 0.05, isl.y + h1 * 0.05, depthZ + 0.2, tCol, tMat, gParts)
			end
		end
		local isletRock = unionChunk(rParts, isl.name .. "_Rock", bCol, bMat, targetFolder)
		if isletRock then
			isletRock:SetAttribute(MossySurfaceStyle.Attribute, bodyKey)
		end
		local isletGrass = unionChunk(gParts, isl.name .. "_Grass", tCol, tMat, targetFolder)
		if isletGrass then
			isletGrass:SetAttribute(MossySurfaceStyle.Attribute, topKey)
		end
	end

	-- Carve signature tunnels/arches/cheese holes for this map!
	for _, t in mapDef.tunnels do
		TerrainService.carveCrater(Vector3.new(t.x, t.y, Config.PLANE_Z), t.r, 2.0, true)
	end
	MossySurfaceStyle.applyTerrainFolder(targetFolder, mapDef.surfaces)

	-- Save clean pristine template copy for instant <2ms resets and map switches!
	local snap = targetFolder:Clone()
	snap.Name = "SavedTemplate_" .. mapDef.id
	savedTemplates[mapDef.id] = snap
end

-- Reused raycast params targeting the destructible CSG island folder
local surfaceRayParams = RaycastParams.new()
surfaceRayParams.FilterType = Enum.RaycastFilterType.Include
surfaceRayParams.IgnoreWater = true

local function findSurfaceY(x: number, startY: number?): number?
	surfaceRayParams.FilterDescendantsInstances = { TerrainService.getIslandFolder() }
	local sy = startY or 88
	local hit = workspace:Raycast(Vector3.new(x, sy, Config.PLANE_Z), Vector3.new(0, -(sy + 32), 0), surfaceRayParams)
	return hit and hit.Position.Y or nil
end

local function buildProps(mapDef: any)
	clearWorkspaceFolder("WormsProps")
	local folder = Instance.new("Folder")
	folder.Name = "WormsProps"
	folder.Parent = workspace
	propsFolder = folder

	-- Blender dioramas already contain cohesive sculpted props/crates/barrels/landmarks!
	if mapDef.blenderModel then
		return
	end

	for _, spec in mapDef.props do
		local groundY = findSurfaceY(spec.x, spec.startY or 66) or findSurfaceY(spec.x, 78)
		if groundY then
			MapThemeBuilders.buildProp(folder, spec.kind, spec.x, groundY, spec.scale or 1.0, spec.foreground)
		end
	end
end

local function buildMossDetails(mapDef: any)
	clearWorkspaceFolder("BoomMossDetails")
	local folder = Instance.new("Folder")
	folder.Name = "BoomMossDetails"
	folder.Parent = workspace
	mossFolder = folder
	if mapDef.blenderModel then
		return
	end
	MapThemeBuilders.buildSurfaceDetails(folder, propsFolder, mapDef, findSurfaceY)
end

local function publishMapAttributes(mapDef: any)
	local hasGlobalWater = (mapDef.hasWater ~= false)
	local hasZones = (mapDef.waterZones ~= nil and #mapDef.waterZones > 0)
	ReplicatedStorage:SetAttribute("CurrentMapId", mapDef.id)
	ReplicatedStorage:SetAttribute("CurrentMapName", mapDef.name)
	ReplicatedStorage:SetAttribute("CurrentMapShortName", mapDef.shortName)
	ReplicatedStorage:SetAttribute("CurrentMapHasWater", hasGlobalWater)
	ReplicatedStorage:SetAttribute("CurrentMapHasAnyWater", hasGlobalWater or hasZones)
	ReplicatedStorage:SetAttribute("CurrentMapHalfWidth", mapDef.arenaHalfWidth or 0)
end

local function applyMapInternal(mapDef: any, rebuildOcean: boolean)
	-- Always remove any Edit-mode visual preview folder as soon as the live server runs!
	clearWorkspaceFolder("EditMapPreview")
	currentMapId = mapDef.id
	publishMapAttributes(mapDef)
	-- Clear old map props/details immediately so previous map pieces never linger during CSG build
	if propsFolder then
		propsFolder:Destroy()
		propsFolder = nil
	end
	if mossFolder then
		mossFolder:Destroy()
		mossFolder = nil
	end
	setupAtmosphereAndSky(mapDef)
	local showWater = (mapDef.hasWater ~= false)
	if rebuildOcean then
		clearOcean()
		if showWater then
			buildOcean(mapDef)
		end
	elseif showWater then
		-- Rebuild ocean if switching from a waterless map; otherwise just recolor!
		if not terrain:GetAttribute("HasBoomOcean") then
			buildOcean(mapDef)
		else
			applyWaterTheme(mapDef)
		end
	elseif terrain:GetAttribute("HasBoomOcean") then
		clearOcean()
	end
	craterFXFolder = ensureFolder("BoomCraterFX")
	craterFXFolder:ClearAllChildren()
	buildIslandGeometry(mapDef)
	buildBackdrop(mapDef)
	buildProps(mapDef)
	buildMossDetails(mapDef)
	carveVersion += 1
end

function TerrainService.buildIsland(mapId: string?)
	local mapDef = MapRegistry.get(mapId or currentMapId)
	applyMapInternal(mapDef, true)
	-- Auto-upgrade fallback backdrop/props to Blender meshes as soon as WeaponMeshPreloader finishes!
	if not ReplicatedStorage:GetAttribute("WeaponMeshesReady") and not envUpgradeHooked then
		envUpgradeHooked = true
		task.spawn(function()
			local conn: RBXScriptConnection? = nil
			conn = ReplicatedStorage:GetAttributeChangedSignal("WeaponMeshesReady"):Connect(function()
				if ReplicatedStorage:GetAttribute("WeaponMeshesReady") then
					if conn then conn:Disconnect() end
					local activeDef = MapRegistry.get(currentMapId)
					buildBackdrop(activeDef)
					buildProps(activeDef)
					buildMossDetails(activeDef)
				end
			end)
		end)
	end
end

function TerrainService.setMap(mapId: string): boolean
	if not MapRegistry.exists(mapId) then
		return false
	end
	while carvingInProgress do task.wait() end
	local mapDef = MapRegistry.get(mapId)
	applyMapInternal(mapDef, false)
	return true
end

function TerrainService.resetIsland()
	while carvingInProgress do task.wait() end
	local mapDef = MapRegistry.get(currentMapId)
	if craterFXFolder then
		craterFXFolder:ClearAllChildren()
	end
	local targetFolder = TerrainService.getIslandFolder()
	targetFolder:ClearAllChildren()
	local cached = savedTemplates[currentMapId]
	if mapDef.blenderModel and cloneBlenderMap(mapDef.blenderModel, targetFolder) then
		buildProps(mapDef)
		buildMossDetails(mapDef)
		return
	end
	if cached then
		for _, child in cached:GetChildren() do
			child:Clone().Parent = targetFolder
		end
	else
		TerrainService.buildIsland(currentMapId)
		return
	end
	if not MapGeometryBuilders.hasCustom(currentMapId) then
		MossySurfaceStyle.applyTerrainFolder(targetFolder, mapDef.surfaces)
	end
	buildProps(mapDef)
	buildMossDetails(mapDef)
	carveVersion += 1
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
				local pad = math.max(0.65, math.max(patch.Size.X, patch.Size.Y) * 0.48)
				if math.sqrt(dx * dx + dy * dy) <= radius + pad then
					patch:Destroy()
				end
			end
		end
	end
	local island = islandFolder
	if island then
		-- Fast O(K) tagged deco lookup using exact 2D OBB/disc closest-point distance so wide decals never survive floating over craters!
		local edgeLim = radius + 1.8
		local edgeLimSq = edgeLim * edgeLim
		for _, d in CollectionService:GetTagged("BoomBarrelDeco") do
			if d:IsA("BasePart") and d.Parent == island then
				if d:IsA("Part") and d.Shape == Enum.PartType.Cylinder then
					local dx = d.Position.X - center.X
					local dy = d.Position.Y - center.Y
					local discLim = edgeLim + math.max(d.Size.Y, d.Size.Z) * 0.5
					if (dx * dx + dy * dy) <= (discLim * discLim) then
						d:Destroy()
					end
				else
					local rel = d.CFrame:PointToObjectSpace(center)
					local dx = math.max(0, math.abs(rel.X) - d.Size.X * 0.5)
					local dy = math.max(0, math.abs(rel.Y) - d.Size.Y * 0.5)
					if (dx * dx + dy * dy) <= edgeLimSq then
						d:Destroy()
					end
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

local SUBTRACT_OPTION_SETS = {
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

local craterOverlapParams = OverlapParams.new()
craterOverlapParams.FilterType = Enum.RaycastFilterType.Include
craterOverlapParams.MaxParts = 64

local craterRimRayParams = RaycastParams.new()
craterRimRayParams.FilterType = Enum.RaycastFilterType.Include
craterRimRayParams.IgnoreWater = true

-- Try the precise CSG options first, then retry with engine defaults if the precise pass
-- fails (GeometryService occasionally rejects a previously-carved non-manifold union).
local function subtractChunk(part: BasePart, cutter: Part): (boolean, { BasePart }?)
	local lastError: any = nil
	for _, options in ipairs(SUBTRACT_OPTION_SETS) do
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
	local r = math.max(1.8, radius)
	local center = Vector3.new(position.X, position.Y, Config.PLANE_Z)
	local sliceDepth = Config.ISLAND_THICKNESS_Z + 18

	craterOverlapParams.FilterDescendantsInstances = { targetFolder }

	-- Find every island chunk overlapping this circle's diameter
	local hits = workspace:GetPartBoundsInBox(CFrame.new(center), Vector3.new(r * 2 + 1, r * 2 + 1, sliceDepth), craterOverlapParams)
	if #hits == 0 then
		TerrainService.blastProps(center, r)
		return {}
	end

	-- Blender MeshPart dioramas cannot use GeometryService:SubtractAsync; place a crisp charred scorch mark instead!
	local hasBlenderHit = false
	for _, part in hits do
		if part:GetAttribute("IsBlenderMap") == true then
			hasBlenderHit = true
			break
		end
	end
	if hasBlenderHit then
		if not silent and not (fireOpts and fireOpts.noSmoke) then
			local fxFolder = craterFXFolder or ensureFolder("BoomCraterFX")
			craterFXFolder = fxFolder
			local scorch = Instance.new("Part")
			scorch.Name = "BlenderScorchMark"
			scorch.Shape = Enum.PartType.Cylinder
			scorch.Size = Vector3.new(0.4, r * 1.45, r * 1.45)
			scorch.CFrame = CFrame.new(center.X, center.Y, Config.PLANE_Z + 12.2) * CFrame.Angles(0, math.rad(90), 0)
			scorch.Color = Color3.fromRGB(34, 26, 20)
			scorch.Material = Enum.Material.Slate
			scorch.Transparency = 0.28
			scorch.Anchored = true
			scorch.CanCollide = false
			scorch.CanQuery = false
			scorch.CanTouch = false
			scorch.CastShadow = false
			scorch.Parent = fxFolder
			local edgePts = {
				center + Vector3.new(0, r * 0.65, 0),
				center + Vector3.new(-r * 0.55, r * 0.25, 0),
				center + Vector3.new(r * 0.55, r * 0.25, 0),
			}
			local isBurning = (fireOpts ~= nil and fireOpts.burning == true)
			spawnCraterEdgeFX(center, r, edgePts, isBurning, if isBurning then ((fireOpts and fireOpts.burnDuration) or 5.5) else 2.0)
		end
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

	local activeId = ReplicatedStorage:GetAttribute("CurrentMapId")
	local activeDef = MapRegistry.get(if typeof(activeId) == "string" then activeId else currentMapId)
	local carvedAny = false
	for _, part in hits do
		if part:IsA("BasePart") and part.Parent == targetFolder and part:GetAttribute("Uncarvable") ~= true then
			local keepCustom = part:GetAttribute("KeepCustomSurface") == true
			local origColor = part.Color
			local origMat = part.Material
			local origTransp = part.Transparency
			local origRefl = part.Reflectance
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
					if keepCustom then
						np:SetAttribute("KeepCustomSurface", true)
						if np:IsA("UnionOperation") then
							np.UsePartColor = true
						end
						np.Color = origColor
						np.Material = origMat
						np.Transparency = origTransp
						np.Reflectance = origRefl
					else
						MossySurfaceStyle.applyTerrainPart(np, surfaceKind, activeDef.surfaces)
					end
				end
			else
				warn(string.format("[TerrainService] Subtract failed for %s at %s: %s", part.Name, tostring(center), tostring(res)))
			end
		end
	end

	cutter:Destroy()
	if carvedAny then
		carveVersion += 1
	end

	-- Raycast outward from hole center to place flames/smoke EXACTLY on the carved circular rim!
	local edgePoints: { Vector3 } = {}
	if not silent then
		craterRimRayParams.FilterDescendantsInstances = { targetFolder }
		for i = 0, 15 do
			local a = i * (math.pi * 2 / 16)
			local dir = Vector3.new(math.cos(a), math.sin(a), 0)
			local rh = workspace:Raycast(center, dir * (r + 1.6), craterRimRayParams)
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
