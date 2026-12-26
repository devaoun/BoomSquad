local Config = {}

Config.GAME_TITLE = "Boom Squad: มิตรภาพจบตรงนี้"

-- 2.5D Diorama Plane & Camera (Low FOV = crisp flat Worms-style side view!)
Config.PLANE_Z = 0
Config.CAMERA_FOV = 34
Config.CAMERA_Z = 128
Config.CAMERA_MIN_Z = 72
Config.CAMERA_MAX_Z = 185
Config.CAMERA_OFFSET_Y = 6
Config.CAMERA_ROCKET_HOLD = 0.75

-- Belly-Crawl Inchworm Movement (Avatar lies flat & crawls slowly like a worm!)
Config.MOVEMENT = {
	BASE_WALK_SPEED = 3.6,
	COIL_SPEED = 0.8,         -- brief pause while arching/coiling
	SURGE_SPEED = 7.8,        -- short belly-scoot push forward
	CYCLE_HZ = 2.4,           -- ~2.4 crawls per second
	JUMP_POWER = 0,           -- disabled; replaced by hold-to-charge forward leap!
	BELLY_Y_OFFSET = -1.55,   -- drops torso flat onto the grass
	ARCH_Y_AMP = 0.52,        -- caterpillar back-arch lift while crawling
	IDLE_PITCH_DEG = 76,      -- resting belly-down tilt (0 = upright, 90 = flat)
	CRAWL_PITCH_AMP_DEG = 14, -- squirm tilt wave while crawling
	HEAD_LIFT_DEG = 64,       -- crane head up so Avatar looks ahead while crawling!
	SQUISH_ANIM_SPEED = 0.28, -- slow goofy paddling limbs
	BAZOOKA_OFFSET_Y = 0.05,  -- sits snugly on crawling Avatar's back
}

-- Hold-to-Charge Forward Jump (stops instantly while charging, leaps in facing direction!)
Config.JUMP_CHARGE = {
	CHARGE_RATE = 1.15, -- full charge in ~0.87s
	MIN_POWER = 0.18,
	MIN_VX = 14,
	MAX_VX = 48,
	MIN_VY = 30,
	MAX_VY = 72,
	COOLDOWN = 0.25,
	PREVIEW_DOTS = 10,
	PREVIEW_STEP = 0.075,
}

-- Island & Water Bounds (World studs)
Config.ISLAND_HALF_WIDTH = 74
Config.ISLAND_THICKNESS_Z = 16
Config.WATER_TOP_Y = -22
Config.WATER_DEATH_Y = -21.5
Config.SPAWN_Y = 28

-- Snapshot region in world studs (used by CopyRegion / PasteRegion)
Config.RESET_REGION_MIN = Vector3.new(-128, -56, -32)
Config.RESET_REGION_MAX = Vector3.new(128, 72, 32)

-- Water ocean slab
Config.OCEAN_HALF_X = 320
Config.OCEAN_HALF_Z = 180
Config.OCEAN_BOTTOM_Y = -42

-- Classic Worms Wind (affects Bazooka horizontally + drifting clouds/specks)
Config.WIND = {
	ENABLED = true,
	MAX_ACCEL = 22, -- studs/s^2
}

-- Weapon: Bazooka (Classic Worms-inspired arcade rocket)
Config.BAZOOKA = {
	MIN_SPEED = 24,
	MAX_SPEED = 116,
	GRAVITY = 64,
	BLAST_RADIUS = 11,
	SCORCH_THICKNESS = 2.8,
	DAMAGE_RADIUS = 16,
	MAX_DAMAGE = 40,
	MAX_KNOCKBACK = 76,
	CHARGE_RATE = 1.0, -- full charge in ~1.0s
	MIN_POWER = 0.14,
	COOLDOWN = 0.75,
	MAX_LIFETIME = 8,
	RESET_COOLDOWN = 2.0,
	AIM_CROSSHAIR_DIST = 11.5,
	PREVIEW_DOTS = 6,
	PREVIEW_STEP = 0.065,
}

-- Remote names
Config.REMOTES_FOLDER = "Remotes"
Config.REMOTE_FIRE = "FireWeapon"
Config.REMOTE_RESET = "ResetIsland"
Config.REMOTE_EXPLOSION_FX = "ExplosionFX"
Config.REMOTE_ROCKET_STATE = "RocketState"
Config.REMOTE_AIM_UPDATE = "AimUpdate"

return Config
