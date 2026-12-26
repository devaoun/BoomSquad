local Config = {}

Config.GAME_TITLE = "Boom Squad: มิตรภาพจบตรงนี้"

-- 2.5D Gameplay Plane
Config.PLANE_Z = 0
Config.CAMERA_Z = 62
Config.CAMERA_OFFSET_Y = 5

-- Island & Water Bounds (World studs)
Config.ISLAND_HALF_WIDTH = 68
Config.ISLAND_THICKNESS_Z = 18
Config.WATER_TOP_Y = -20
Config.WATER_DEATH_Y = -19.5
Config.SPAWN_Y = 26

-- Snapshot region in world studs (used by CopyRegion / PasteRegion)
Config.RESET_REGION_MIN = Vector3.new(-120, -52, -32)
Config.RESET_REGION_MAX = Vector3.new(120, 64, 32)

-- Water ocean slab
Config.OCEAN_HALF_X = 280
Config.OCEAN_HALF_Z = 160
Config.OCEAN_BOTTOM_Y = -36

-- Weapon: Bazooka (Phase 1 Prototype)
Config.BAZOOKA = {
	MIN_SPEED = 28,
	MAX_SPEED = 115,
	GRAVITY = 68,
	BLAST_RADIUS = 10,
	DAMAGE_RADIUS = 14,
	MAX_DAMAGE = 38,
	MAX_KNOCKBACK = 72,
	CHARGE_RATE = 1.05, -- full charge in ~0.95s
	MIN_POWER = 0.15,
	COOLDOWN = 0.65,
	MAX_LIFETIME = 7,
	RESET_COOLDOWN = 2.0,
	PREVIEW_DOTS = 14,
	PREVIEW_STEP = 0.08,
}

-- Remote names
Config.REMOTES_FOLDER = "Remotes"
Config.REMOTE_FIRE = "FireWeapon"
Config.REMOTE_RESET = "ResetIsland"
Config.REMOTE_EXPLOSION_FX = "ExplosionFX"

return Config
