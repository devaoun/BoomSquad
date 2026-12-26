local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local TerrainService = {}

local terrain = workspace.Terrain
local savedIslandRegion: TerrainRegion? = nil
local savedCorner: Vector3int16? = nil

local function worldToVoxelMin(v: Vector3): Vector3int16
	return Vector3int16.new(math.floor(v.X / 4), math.floor(v.Y / 4), math.floor(v.Z / 4))
end

local function worldToVoxelMax(v: Vector3): Vector3int16
	return Vector3int16.new(math.ceil(v.X / 4), math.ceil(v.Y / 4), math.ceil(v.Z / 4))
end

local function fillBox(center: Vector3, size: Vector3, material: Enum.Material)
	terrain:FillBlock(CFrame.new(center), size, material)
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

local function buildIslandGeometry()
	local halfZ = Config.ISLAND_THICKNESS_Z * 0.5
	local depthZ = Config.ISLAND_THICKNESS_Z

	-- Main rocky underside mass
	terrain:FillBall(Vector3.new(-32, -5, 0), 22, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(0, -8, 0), 26, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(34, -5, 0), 22, Enum.Material.Rock)

	-- Wider base slab for fun side-to-side fighting
	fillBox(Vector3.new(0, -2, 0), Vector3.new(126, 12, depthZ), Enum.Material.Rock)
	fillBox(Vector3.new(0, 5, 0), Vector3.new(122, 6, depthZ), Enum.Material.Ground)

	-- Left & right raised ledges (classic artillery hills)
	fillBox(Vector3.new(-44, 12, 0), Vector3.new(32, 10, depthZ), Enum.Material.Ground)
	fillBox(Vector3.new(44, 12, 0), Vector3.new(32, 10, depthZ), Enum.Material.Ground)

	-- Center arch/hill cover
	fillBox(Vector3.new(0, 12, 0), Vector3.new(20, 11, depthZ), Enum.Material.Ground)
	terrain:FillBall(Vector3.new(0, 15, 0), 11, Enum.Material.Rock)

	-- Floating bonus mini-island on the upper-left & upper-right
	fillBox(Vector3.new(-22, 22, 0), Vector3.new(16, 4, depthZ - 2), Enum.Material.Rock)
	fillBox(Vector3.new(-22, 25, 0), Vector3.new(16, 2, depthZ - 2), Enum.Material.Grass)

	fillBox(Vector3.new(24, 24, 0), Vector3.new(16, 4, depthZ - 2), Enum.Material.Rock)
	fillBox(Vector3.new(24, 27, 0), Vector3.new(16, 2, depthZ - 2), Enum.Material.Grass)

	-- Grass caps
	fillBox(Vector3.new(0, 8.5, 0), Vector3.new(122, 2.5, depthZ), Enum.Material.Grass)
	fillBox(Vector3.new(-44, 17.5, 0), Vector3.new(32, 2.5, depthZ), Enum.Material.Grass)
	fillBox(Vector3.new(44, 17.5, 0), Vector3.new(32, 2.5, depthZ), Enum.Material.Grass)
	fillBox(Vector3.new(0, 18.5, 0), Vector3.new(20, 2.5, depthZ), Enum.Material.Grass)

	-- Trim front/back so the island feels crisp in 2.5D
	local trimSize = Vector3.new(150, 90, 20)
	fillBox(Vector3.new(0, 8, halfZ + 12), trimSize, Enum.Material.Air)
	fillBox(Vector3.new(0, 8, -(halfZ + 12)), trimSize, Enum.Material.Air)

	-- Decorative target props (destructible feel via terrain pillars)
	fillBox(Vector3.new(-54, 22, 0), Vector3.new(4, 8, 6), Enum.Material.WoodPlanks)
	fillBox(Vector3.new(54, 22, 0), Vector3.new(4, 8, 6), Enum.Material.WoodPlanks)
end

function TerrainService.buildIsland()
	terrain:Clear()
	buildOcean()
	buildIslandGeometry()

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
	end
end

function TerrainService.carveCrater(position: Vector3, radius: number)
	-- Carve slightly elongated along Z so the hole always cuts cleanly through the 2.5D island slab
	local r = math.max(2, radius)
	terrain:FillBall(Vector3.new(position.X, position.Y, Config.PLANE_Z), r, Enum.Material.Air)
	if Config.ISLAND_THICKNESS_Z > r * 1.4 then
		local offsetZ = math.min(Config.ISLAND_THICKNESS_Z * 0.35, r * 0.55)
		terrain:FillBall(Vector3.new(position.X, position.Y, Config.PLANE_Z + offsetZ), r * 0.9, Enum.Material.Air)
		terrain:FillBall(Vector3.new(position.X, position.Y, Config.PLANE_Z - offsetZ), r * 0.9, Enum.Material.Air)
	end
end

return TerrainService
