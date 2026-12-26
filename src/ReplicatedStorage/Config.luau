local Config = {}

Config.GAME_TITLE = "Boom Squad: มิตรภาพจบตรงนี้"

-- Temporary blocky fallback visual attached to real character bones (set true only if Avatar meshes return HTTP 403)
Config.USE_FALLBACK_AVATAR = false

-- 2.5D Diorama Plane & Camera (Low FOV = crisp flat Worms-style side view!)
Config.PLANE_Z = 0
Config.CAMERA_FOV = 34
Config.CAMERA_Z = 128
Config.CAMERA_MIN_Z = 72
Config.CAMERA_MAX_Z = 185
Config.CAMERA_OFFSET_Y = 6
Config.CAMERA_ROCKET_HOLD = 0.85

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

-- Belly-Crawl Inchworm Movement (Avatar lies flat & crawls slowly like a worm!)
Config.MOVEMENT = {
	BASE_WALK_SPEED = 3.6,
	COIL_SPEED = 0.8,
	SURGE_SPEED = 7.8,
	CYCLE_HZ = 2.4,
	JUMP_POWER = 0, -- replaced by hold-to-charge forward leap
	BELLY_Y_OFFSET = -0.82,
	ARCH_Y_AMP = 0.55,
	IDLE_PITCH_DEG = 74,
	CRAWL_PITCH_AMP_DEG = 14,
	HEAD_LIFT_DEG = 64,
	SQUISH_ANIM_SPEED = 0.28,
	BAZOOKA_OFFSET_Y = 0.45,
}

-- Hold-to-Charge Forward Jump (compact classic Worms hop/leap!)
Config.JUMP_CHARGE = {
	CHARGE_RATE = 1.25,
	MIN_POWER = 0.2,
	MIN_VX = 8,
	MAX_VX = 28,
	MIN_VY = 24,
	MAX_VY = 52,
	COOLDOWN = 0.25,
	PREVIEW_DOTS = 9,
	PREVIEW_STEP = 0.06,
}

-- Weapons (All 3 MVP weapons!)
Config.WEAPONS = { "Bazooka", "Grenade", "Bat" }

Config.BAZOOKA = {
	MIN_SPEED = 24,
	MAX_SPEED = 116,
	GRAVITY = 64,
	PROJECTILE_RADIUS = 0.72, -- used by Spherecast (no tunneling!)
	BLAST_RADIUS = 11,
	SCORCH_THICKNESS = 2.8,
	DAMAGE_RADIUS = 16,
	MAX_DAMAGE = 40,
	MAX_KNOCKBACK = 78,
	CHARGE_RATE = 1.0,
	MIN_POWER = 0.14,
	COOLDOWN = 0.75,
	MAX_LIFETIME = 8,
	RESET_COOLDOWN = 2.0,
	AIM_CROSSHAIR_DIST = 11.5,
	PREVIEW_DOTS = 6,
}

Config.GRENADE = {
	MIN_SPEED = 20,
	MAX_SPEED = 88,
	GRAVITY = 88,             -- snappier, weighty classic Worms arc (less floaty)
	PROJECTILE_RADIUS = 0.75,
	FUSE_SECONDS = 3.0,
	BOUNCE_RESTITUTION = 0.30, -- loses 70% vertical speed per bounce (classic Worms MIN/low bounce!)
	BOUNCE_FRICTION = 0.74,    -- kills extra forward slide so it settles like a "sitter"
	SETTLE_VN = 12,            -- vertical speed threshold to stop bouncing
	SETTLE_VT = 9,             -- horizontal speed threshold to stop rolling completely
	BLAST_RADIUS = 12,
	SCORCH_THICKNESS = 3.0,
	DAMAGE_RADIUS = 17.5,
	MAX_DAMAGE = 46,
	MAX_KNOCKBACK = 84,
	CHARGE_RATE = 1.05,
	MIN_POWER = 0.16,
	COOLDOWN = 0.85,
}

Config.BAT = {
	RANGE = 11.5,
	DAMAGE = 22,
	KNOCKBACK_SPEED = 98,
	UP_BIAS = 0.52,
	COOLDOWN = 0.65,
}

-- Game Feel (trauma-based shake tiers from game-feel skill)
Config.FEEDBACK = {
	SHAKE_DECAY = 1.65,
	MAX_OFFSET = 3.8,
	MAX_ROLL_DEG = 2.2,
	TIER_TRAUMA = {
		small = 0.16,
		medium = 0.42,
		large = 0.88,
	},
}

-- Remote names
Config.REMOTES_FOLDER = "Remotes"
Config.REMOTE_FIRE = "FireWeapon"
Config.REMOTE_SELECT_WEAPON = "SelectWeapon"
Config.REMOTE_RESET = "ResetIsland"
Config.REMOTE_EXPLOSION_FX = "ExplosionFX"
Config.REMOTE_FEEDBACK_FX = "FeedbackFX"
Config.REMOTE_ROCKET_STATE = "RocketState"
Config.REMOTE_AIM_UPDATE = "AimUpdate"
Config.REMOTE_GET_LOBBY_DATA = "GetLobbyData"
Config.REMOTE_LOBBY_UPDATED = "LobbyDataUpdated"
Config.REMOTE_SHOP_ACTION = "ShopAction"
Config.REMOTE_QUEUE_ACTION = "QueueAction"
Config.REMOTE_OPEN_ZONE = "OpenLobbyZone"

return Config
