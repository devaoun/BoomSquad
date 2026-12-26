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
	BAZOOKA_OFFSET_Y = 0.55,
}

-- Hold-to-Charge Forward Jump (high, compact classic Worms arc!)
Config.JUMP_CHARGE = {
	CHARGE_RATE = 1.25,
	MIN_POWER = 0.2,
	MIN_VX = 8,
	MAX_VX = 22,
	MIN_VY = 38,
	MAX_VY = 78,
	COOLDOWN = 0.25,
	PREVIEW_DOTS = 11,
	PREVIEW_STEP = 0.07,
}

-- Weapons & Mobility Gadgets
Config.QUICK_WEAPONS = { "Bazooka", "Grenade", "Bat" }
Config.WEAPONS = { "Bazooka", "Grenade", "Bat", "Grapple", "JetBooster", "WarpPad" }

-- ==========================================================
-- Centralized Weapon & Gadget Stats (single source of truth; no endTurn logic yet)
-- Categories: "ranged" | "melee" | "utility"
-- ==========================================================
Config.WEAPON_STATS = {
	-- Ranged & Explosive
	Bazooka = {
		category = "ranged",
		damage = 40,
		damageRadius = 16,
		craterRadius = 11,
		knockback = 78,
		windFactor = 1.0,
		fuse = 0,
		bounce = 0,
		gravity = 64,
		cooldown = 0.75,
	},
	HomingRocket = {
		category = "ranged",
		damage = 38,
		damageRadius = 14,
		craterRadius = 10,
		knockback = 72,
		windFactor = 0.25,
		fuse = 0,
		bounce = 0,
	},
	SkyShell = {
		category = "ranged",
		damage = 45,
		damageRadius = 18,
		craterRadius = 13,
		knockback = 80,
		windFactor = 0.4,
		fuse = 0,
		bounce = 0,
	},
	Grenade = {
		category = "ranged",
		damage = 46,
		damageRadius = 17.5,
		craterRadius = 12,
		knockback = 84,
		windFactor = 0.0,
		fuse = 3.0,
		bounce = 0.30,
		gravity = 88,
		cooldown = 0.85,
	},
	ClusterBomb = {
		category = "ranged",
		damage = 55,
		damageRadius = 22,
		craterRadius = 15,
		knockback = 75,
		windFactor = 0.0,
		fuse = 3.0,
		bounce = 0.35,
	},
	RubberBomb = {
		category = "ranged",
		damage = 36,
		damageRadius = 14,
		craterRadius = 9,
		knockback = 70,
		windFactor = 0.0,
		fuse = 4.0,
		bounce = 0.85,
	},
	TurboChicken = {
		category = "ranged",
		damage = 52,
		damageRadius = 18,
		craterRadius = 14,
		knockback = 95,
		windFactor = 0.0,
		fuse = 0,
		bounce = 0,
	},
	RubberDuck = {
		category = "ranged",
		damage = 48,
		damageRadius = 17,
		craterRadius = 12,
		knockback = 88,
		windFactor = 0.0,
		fuse = 5.0,
		bounce = 0.45,
	},
	LandMine = {
		category = "ranged",
		damage = 42,
		damageRadius = 14,
		craterRadius = 10,
		knockback = 76,
		windFactor = 0.0,
		fuse = 2.0,
		bounce = 0.05,
	},
	AirDrop = {
		category = "ranged",
		damage = 60,
		damageRadius = 24,
		craterRadius = 16,
		knockback = 82,
		windFactor = 0.6,
		fuse = 0,
		bounce = 0,
	},
	FireRain = {
		category = "ranged",
		damage = 50,
		damageRadius = 20,
		craterRadius = 8,
		knockback = 42,
		windFactor = 0.5,
		fuse = 0,
		bounce = 0,
	},

	-- Melee
	Bat = {
		category = "melee",
		damage = 22,
		reach = 11.5,
		knockback = 98,
		upBias = 0.52,
		windup = 0.20,
		digRadius = 0,
		cooldown = 0.65,
	},
	RocketFist = {
		category = "melee",
		damage = 30,
		reach = 9.0,
		knockback = 108,
		upBias = 0.72,
		windup = 0.14,
		digRadius = 0,
		cooldown = 0.7,
	},
	Shovel = {
		category = "melee",
		damage = 14,
		reach = 8.0,
		knockback = 35,
		upBias = 0.25,
		windup = 0.12,
		digRadius = 5.5,
		cooldown = 0.5,
	},

	-- Utility / Mobility
	Grapple = {
		category = "utility",
		maxRange = 68,
		fuel = 0,
		speed = 58,
		reelSpeed = 24,
		launchBoost = 1.15,
		launchUp = 28,
		cooldown = 0.25,
	},
	JetBooster = {
		category = "utility",
		maxRange = 82,
		fuel = 3.2,
		speed = 28,
		thrustVx = 24,
		cooldown = 0.0,
	},
	WarpPad = {
		category = "utility",
		maxRange = 112,
		fuel = 0,
		speed = 100, -- instant
		instant = true,
		cooldown = 0.9,
	},
	SkipTurn = {
		category = "utility",
		maxRange = 0,
		fuel = 0,
		speed = 0,
		cooldown = 0,
	},
}

Config.GRAPPLE = {
	MAX_RANGE = Config.WEAPON_STATS.Grapple.maxRange,
	MIN_LENGTH = 5,
	MAX_LENGTH = Config.WEAPON_STATS.Grapple.maxRange,
	REEL_SPEED = Config.WEAPON_STATS.Grapple.reelSpeed,
	SWING_ACCEL = Config.WEAPON_STATS.Grapple.speed,
	LAUNCH_BOOST = Config.WEAPON_STATS.Grapple.launchBoost,
	LAUNCH_UP = Config.WEAPON_STATS.Grapple.launchUp,
	COOLDOWN = Config.WEAPON_STATS.Grapple.cooldown,
}

Config.JETBOOSTER = {
	MAX_FUEL = Config.WEAPON_STATS.JetBooster.fuel,
	REFILL_RATE = 0.85,
	THRUST_VY = Config.WEAPON_STATS.JetBooster.speed,
	THRUST_VX = Config.WEAPON_STATS.JetBooster.thrustVx,
	MAX_HEIGHT = Config.WEAPON_STATS.JetBooster.maxRange,
}

Config.WARPPAD = {
	MAX_X = Config.WEAPON_STATS.WarpPad.maxRange,
	MAX_Y = 78,
	COOLDOWN = Config.WEAPON_STATS.WarpPad.cooldown,
}

Config.BAZOOKA = {
	MIN_SPEED = 24,
	MAX_SPEED = 116,
	GRAVITY = Config.WEAPON_STATS.Bazooka.gravity,
	PROJECTILE_RADIUS = 0.72, -- used by Spherecast (no tunneling!)
	BLAST_RADIUS = Config.WEAPON_STATS.Bazooka.craterRadius,
	SCORCH_THICKNESS = 2.8,
	DAMAGE_RADIUS = Config.WEAPON_STATS.Bazooka.damageRadius,
	MAX_DAMAGE = Config.WEAPON_STATS.Bazooka.damage,
	MAX_KNOCKBACK = Config.WEAPON_STATS.Bazooka.knockback,
	WIND_FACTOR = Config.WEAPON_STATS.Bazooka.windFactor,
	CHARGE_RATE = 1.0,
	MIN_POWER = 0.14,
	COOLDOWN = Config.WEAPON_STATS.Bazooka.cooldown,
	MAX_LIFETIME = 8,
	RESET_COOLDOWN = 2.0,
	AIM_CROSSHAIR_DIST = 11.5,
	PREVIEW_DOTS = 6,
}

Config.GRENADE = {
	MIN_SPEED = 20,
	MAX_SPEED = 88,
	GRAVITY = Config.WEAPON_STATS.Grenade.gravity,
	PROJECTILE_RADIUS = 0.75,
	FUSE_SECONDS = Config.WEAPON_STATS.Grenade.fuse,
	BOUNCE_RESTITUTION = Config.WEAPON_STATS.Grenade.bounce,
	BOUNCE_FRICTION = 0.74,    -- kills extra forward slide so it settles like a "sitter"
	SETTLE_VN = 12,            -- vertical speed threshold to stop bouncing
	SETTLE_VT = 9,             -- horizontal speed threshold to stop rolling completely
	BLAST_RADIUS = Config.WEAPON_STATS.Grenade.craterRadius,
	SCORCH_THICKNESS = 3.0,
	DAMAGE_RADIUS = Config.WEAPON_STATS.Grenade.damageRadius,
	MAX_DAMAGE = Config.WEAPON_STATS.Grenade.damage,
	MAX_KNOCKBACK = Config.WEAPON_STATS.Grenade.knockback,
	WIND_FACTOR = Config.WEAPON_STATS.Grenade.windFactor,
	CHARGE_RATE = 1.05,
	MIN_POWER = 0.16,
	COOLDOWN = Config.WEAPON_STATS.Grenade.cooldown,
}

Config.BAT = {
	RANGE = Config.WEAPON_STATS.Bat.reach,
	DAMAGE = Config.WEAPON_STATS.Bat.damage,
	KNOCKBACK_SPEED = Config.WEAPON_STATS.Bat.knockback,
	UP_BIAS = Config.WEAPON_STATS.Bat.upBias,
	WINDUP = Config.WEAPON_STATS.Bat.windup,
	COOLDOWN = Config.WEAPON_STATS.Bat.cooldown,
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
Config.REMOTE_UTILITY = "UseUtility"

return Config
