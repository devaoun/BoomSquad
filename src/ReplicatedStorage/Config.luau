local Config = {}

Config.GAME_TITLE = "Boom Squad: มิตรภาพจบตรงนี้"

-- Dev Mode: unlock ALL weapon skins, character skins, hats, auras & explosion skins free for testing!
-- Set to false before public release to re-enable coin/Robux prices.
Config.DEV_UNLOCK_ALL = true

-- Current map label (practice room while developing / solo testing)
Config.MAP_LABEL = "ห้องซ้อม"

-- Aim Assist / Trajectory Guide (purchasable later; enabled by default for testing!)
-- Draws directional guide arrows from crosshair to zero-wind landing spot while charging projectile weapons.
Config.AIM_ASSIST = {
	ENABLED_BY_DEFAULT = true,
	STEP_DT = 1 / 60,
	MAX_SIM_TIME = 4.5,
	MAX_ARROWS = 76,
	MAX_MARKERS = 8,
	ARROW_SPACING = 5.0,
	Z_OFFSET = 4.55,
	PRICE_COINS = 1500,
	PRICE_ROBUX = 79,
}

-- Burn Status Effect (applied ONLY by incendiary weapons & their burning craters!)
Config.BURN_STATUS = {
	TICK_INTERVAL = 0.5,
	DEFAULT_DPS = 6,
	DEFAULT_DURATION = 3.5,
	CRATER_RADIUS_PAD = 2.4,
	RIM_TOUCH_RADIUS = 3.6,
}

-- Frozen Status Effect (IceStorm only). Any damage after being frozen breaks it immediately.
-- TODO(turn-system): At the start of a frozen participant's turn, call
-- WeaponService.consumeFrozenTurn(participant); when it returns true, skip their action and
-- advance to the next turn. The status is intentionally not locking free-roam controls yet.
Config.FREEZE_STATUS = {
	DEFAULT_SKIP_TURNS = 1,
}

-- Temporary blocky fallback visual attached to real character bones (set true only if Avatar meshes return HTTP 403)
Config.USE_FALLBACK_AVATAR = false

-- 2.5D Diorama Plane & Camera (Low FOV = crisp flat Worms-style side view!)
Config.PLANE_Z = 0
Config.CAMERA_FOV = 34
Config.CAMERA_Z = 134
Config.CAMERA_MIN_Z = 72
Config.CAMERA_MAX_Z = 240
Config.CAMERA_OFFSET_Y = 6
Config.CAMERA_ROCKET_HOLD = 0.85

-- Island & Water Bounds (World studs; 10 = uniform flush Lego brick depth at Z=0!)
Config.ISLAND_HALF_WIDTH = 122
Config.ISLAND_THICKNESS_Z = 10
Config.WATER_TOP_Y = -22
Config.WATER_DEATH_Y = -21.5
Config.SPAWN_Y = 28

-- Snapshot region in world studs (used by CopyRegion / PasteRegion)
Config.RESET_REGION_MIN = Vector3.new(-180, -56, -32)
Config.RESET_REGION_MAX = Vector3.new(180, 72, 32)

-- Water ocean slab
Config.OCEAN_HALF_X = 420
Config.OCEAN_HALF_Z = 200
Config.OCEAN_BOTTOM_Y = -42

-- Classic Worms Wind (affects Bazooka horizontally + drifting clouds/specks)
Config.WIND = {
	ENABLED = true,
	MAX_ACCEL = 22, -- studs/s^2
	ALLOW_PRACTICE_CONTROL = true, -- allows manual wind adjustment in practice room
	LEVEL_ACCELS = {
		[0] = 0,
		[1] = 4.0,
		[2] = 9.5,
		[3] = 15.0,
		[4] = 21.0,
	},
}

-- Belly-Crawl Inchworm Movement (Avatar lies chest-flat on the ground & army-crawls!)
Config.MOVEMENT = {
	BASE_WALK_SPEED = 3.8,
	COIL_SPEED = 1.4,
	SURGE_SPEED = 7.6,
	CYCLE_HZ = 2.6,
	JUMP_POWER = 0, -- replaced by hold-to-charge forward leap
	BELLY_Y_OFFSET = -2.38, -- fallback offset (dynamically computed per-avatar from HipHeight so chest touches grass!)
	ARCH_Y_AMP = 0.14,
	IDLE_PITCH_DEG = 85,
	CRAWL_PITCH_AMP_DEG = 3,
	HEAD_LIFT_DEG = 66,
	SQUISH_ANIM_SPEED = 0.12,
	BAZOOKA_OFFSET_Y = -1.35, -- lowered cleanly to match chest-on-ground prone posture
}

-- Hold-to-Charge Forward Jump (high, compact classic Worms arc!)
Config.JUMP_CHARGE = {
	CHARGE_RATE = 0.62,
	MIN_POWER = 0.2,
	MIN_VX = 8,
	MAX_VX = 22,
	MIN_VY = 38,
	MAX_VY = 78,
	COOLDOWN = 0.25,
	PREVIEW_DOTS = 11,
	PREVIEW_STEP = 0.07,
}

-- Centralized Aiming Mode per weapon (single source of truth for Client reticle & firing input!)
-- Modes: "launcher" | "homing" | "throw" | "melee" | "sky" | "deploy" | "remote" | "grapple" | "jet" | "warp" | "self"
Config.WEAPON_AIM_MODE = {
	-- F1 เครื่องยิง
	Bazooka = "launcher",
	HomingRocket = "homing",
	SkyShell = "launcher",
	TwinRocket = "launcher",
	DrillShell = "launcher",
	-- F2 ระเบิดขว้าง
	Grenade = "throw",
	ClusterBomb = "throw",
	RubberBomb = "throw",
	StickyBomb = "throw",
	MagnetBomb = "throw",
	-- F3 ประชิด
	Bat = "melee",
	RocketFist = "melee",
	Shovel = "melee",
	HammerSlam = "melee",
	WindFan = "melee",
	-- F4 ป่วนฮา
	TurboChicken = "remote",
	RubberDuck = "throw",
	LandMine = "deploy",
	PartyBalloon = "throw",
	BouncyPig = "throw",
	-- F5 อัลติ (all instant click sky-drops!)
	AirDrop = "sky",
	FireRain = "sky",
	MeteorRain = "sky",
	IceStorm = "sky",
	ThunderBolt = "sky",
	-- F6 อุปกรณ์
	Grapple = "grapple",
	JetBooster = "jet",
	WarpPad = "warp",
	SkipTurn = "self",
	MedCrate = "self",
}

-- Weapons & Mobility Gadgets (all 30/30 Arsenal slots filled!)
Config.QUICK_WEAPONS = { "Bazooka", "Grenade", "Bat" }
Config.WEAPONS = {
	"Bazooka", "HomingRocket", "SkyShell", "TwinRocket", "DrillShell",
	"Grenade", "ClusterBomb", "RubberBomb", "StickyBomb", "MagnetBomb",
	"Bat", "RocketFist", "Shovel", "HammerSlam", "WindFan",
	"TurboChicken", "RubberDuck", "LandMine", "PartyBalloon", "BouncyPig",
	"AirDrop", "FireRain", "MeteorRain", "IceStorm", "ThunderBolt",
	"Grapple", "JetBooster", "WarpPad", "SkipTurn", "MedCrate",
}

-- ==========================================================
-- Centralized Weapon & Gadget Stats (single source of truth; no endTurn logic yet)
-- Categories: "ranged" | "melee" | "utility"
-- ==========================================================
Config.WEAPON_STATS = {
	-- Ranged & Explosive
	Bazooka = {
		category = "ranged",
		damage = 40,
		damageRadius = 14.5,
		craterRadius = 7.8,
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
		damageRadius = 13.0,
		craterRadius = 6.8,
		knockback = 72,
		windFactor = 0.25,
		fuse = 0,
		bounce = 0,
		gravity = 32,
		cooldown = 0.9,
	},
	SkyShell = {
		category = "ranged",
		damage = 45,
		damageRadius = 14.5,
		craterRadius = 5.6,
		knockback = 80,
		windFactor = 0.4,
		fuse = 0,
		bounce = 0,
		gravity = 72,
		cooldown = 1.0,
	},
	Grenade = {
		category = "ranged",
		damage = 46,
		damageRadius = 15.5,
		craterRadius = 8.4,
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
		damageRadius = 16.5,
		craterRadius = 7.0,
		knockback = 75,
		windFactor = 0.0,
		fuse = 3.0,
		bounce = 0.35,
		gravity = 88,
		cooldown = 1.0,
	},
	RubberBomb = {
		category = "ranged",
		damage = 36,
		damageRadius = 12.5,
		craterRadius = 6.0,
		knockback = 70,
		windFactor = 0.0,
		fuse = 3.6,
		bounce = 0,
		gravity = 84,
		cooldown = 0.95,
		burn = true,
		burnDps = 6,
		burnCraterDuration = 4.0,
		burnStatusDuration = 2.5,
		burnStatusDps = 4,
	},
	TurboChicken = {
		category = "ranged",
		damage = 52,
		damageRadius = 17.5,
		craterRadius = 9.6,
		knockback = 95,
		windFactor = 0.0,
		fuse = 4.5,
		bounce = 0,
		cooldown = 1.2,
	},
	RubberDuck = {
		category = "ranged",
		damage = 48,
		damageRadius = 15.5,
		craterRadius = 8.6,
		knockback = 88,
		windFactor = 0.0,
		fuse = 5.0,
		bounce = 0.45,
		gravity = 76,
		cooldown = 1.1,
	},
	LandMine = {
		category = "ranged",
		damage = 38,
		damageRadius = 13.5,
		craterRadius = 6.8,
		knockback = 76,
		windFactor = 0.0,
		fuse = 3.0,
		bounce = 0.05,
		cooldown = 0.8,
	},
	AirDrop = {
		category = "ranged",
		damage = 60,
		damageRadius = 17.5,
		craterRadius = 6.8,
		knockback = 82,
		windFactor = 0.6,
		fuse = 0,
		bounce = 0,
		cooldown = 1.8,
	},
	FireRain = {
		category = "ranged",
		damage = 50,
		damageRadius = 14.0,
		craterRadius = 4.8,
		knockback = 42,
		windFactor = 0.5,
		fuse = 2.4,
		bounce = 0.2,
		gravity = 84,
		cooldown = 1.2,
		burn = true,
		burnDps = 10,
		burnCraterDuration = 6.5,
		burnStatusDuration = 4.0,
		burnStatusDps = 6,
	},
	TwinRocket = {
		category = "ranged",
		damage = 44,
		damageRadius = 13.0,
		craterRadius = 6.0,
		knockback = 72,
		windFactor = 0.8,
		fuse = 0,
		bounce = 0,
		gravity = 64,
		cooldown = 0.95,
	},
	DrillShell = {
		category = "ranged",
		damage = 42,
		damageRadius = 15.5,
		craterRadius = 8.8,
		knockback = 68,
		windFactor = 0.2,
		fuse = 0,
		bounce = 0,
		gravity = 56,
		cooldown = 1.0,
	},
	StickyBomb = {
		category = "ranged",
		damage = 46,
		damageRadius = 15.0,
		craterRadius = 8.2,
		knockback = 78,
		windFactor = 0.0,
		fuse = 2.2,
		bounce = 0,
		gravity = 82,
		cooldown = 0.85,
	},
	MagnetBomb = {
		category = "ranged",
		damage = 40,
		damageRadius = 15.0,
		craterRadius = 6.6,
		knockback = 64,
		windFactor = 0.0,
		fuse = 2.8,
		bounce = 0.22,
		gravity = 82,
		cooldown = 1.0,
	},
	PartyBalloon = {
		category = "ranged",
		damage = 30,
		damageRadius = 0,
		craterRadius = 0,
		knockback = 40,
		windFactor = 1.0,
		fuse = 4.0,
		bounce = 0,
		gravity = 24,
		cooldown = 0.95,
	},
	BouncyPig = {
		category = "ranged",
		damage = 48,
		damageRadius = 15.5,
		craterRadius = 8.6,
		knockback = 86,
		windFactor = 0.0,
		fuse = 4.2,
		bounce = 0.65,
		gravity = 76,
		cooldown = 1.1,
	},
	MeteorRain = {
		category = "ranged",
		damage = 58,
		damageRadius = 16.5,
		craterRadius = 7.4,
		knockback = 84,
		windFactor = 0.3,
		fuse = 0,
		bounce = 0,
		cooldown = 1.8,
		burn = true,
		burnDps = 8,
		burnCraterDuration = 5.5,
		burnStatusDuration = 3.5,
		burnStatusDps = 5,
	},
	IceStorm = {
		category = "ranged",
		damage = 32,
		damageRadius = 15,
		craterRadius = 3.4,
		knockback = 72,
		windFactor = 0.4,
		fuse = 0,
		bounce = 0,
		cooldown = 1.4,
	},
	ThunderBolt = {
		category = "ranged",
		damage = 54,
		damageRadius = 16.5,
		craterRadius = 9.4,
		knockback = 92,
		windFactor = 0.0,
		fuse = 0,
		bounce = 0,
		cooldown = 1.2,
		burn = true,
		burnDps = 6,
		burnCraterDuration = 4.0,
		burnStatusDuration = 2.5,
		burnStatusDps = 4,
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
		digRadius = 4.8,
		cooldown = 0.5,
	},
	HammerSlam = {
		category = "melee",
		damage = 36,
		reach = 10.5,
		knockback = 84,
		upBias = 0.62,
		windup = 0.22,
		digRadius = 6.4,
		cooldown = 0.85,
	},
	WindFan = {
		category = "melee",
		damage = 0,
		reach = 16.0,
		knockback = 115,
		upBias = 0.42,
		windup = 0.08,
		digRadius = 0,
		cooldown = 0.7,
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
		maxRange = 136,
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
		cooldown = 0.5,
	},
	MedCrate = {
		category = "utility",
		maxRange = 0,
		fuel = 0,
		speed = 100,
		instant = true,
		healAmount = 30,
		cooldown = 1.5,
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
	CHARGE_RATE = 0.42,
	MIN_POWER = 0.14,
	COOLDOWN = Config.WEAPON_STATS.Bazooka.cooldown,
	MAX_LIFETIME = 8,
	RESET_COOLDOWN = 2.0,
	AIM_CROSSHAIR_DIST = 11.5,
	PREVIEW_DOTS = 6,
}

Config.HOMING_ROCKET = {
	MIN_SPEED = 28,
	MAX_SPEED = 86,
	CRUISE_SPEED = 74,
	GRAVITY = Config.WEAPON_STATS.HomingRocket.gravity,
	PROJECTILE_RADIUS = 0.72,
	BOOST_DELAY = 0.45,        -- arcs out cleanly before seeker ignites!
	TURN_RATE = 4.8,           -- rad/s homing steering agility
	ARRIVE_RADIUS = 3.2,
	BLAST_RADIUS = Config.WEAPON_STATS.HomingRocket.craterRadius,
	SCORCH_THICKNESS = 2.6,
	DAMAGE_RADIUS = Config.WEAPON_STATS.HomingRocket.damageRadius,
	MAX_DAMAGE = Config.WEAPON_STATS.HomingRocket.damage,
	MAX_KNOCKBACK = Config.WEAPON_STATS.HomingRocket.knockback,
	WIND_FACTOR = Config.WEAPON_STATS.HomingRocket.windFactor,
	CHARGE_RATE = 0.46,
	MIN_POWER = 0.22,
	COOLDOWN = Config.WEAPON_STATS.HomingRocket.cooldown,
	MAX_LIFETIME = 6.5,
	LOCK_MAX_X = 176,
	LOCK_MIN_Y = -26,
	LOCK_MAX_Y = 92,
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
	CHARGE_RATE = 0.42,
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

Config.SKYSHELL = {
	MIN_SPEED = 36,
	MAX_SPEED = 112,
	GRAVITY = Config.WEAPON_STATS.SkyShell.gravity,
	PROJECTILE_RADIUS = 0.72,
	SPLIT_COUNT = 3,
	BLAST_RADIUS = Config.WEAPON_STATS.SkyShell.craterRadius,
	SCORCH_THICKNESS = 1.8,
	DAMAGE_RADIUS = 11.0,
	MAX_DAMAGE = 24,
	MAX_KNOCKBACK = 62,
	WIND_FACTOR = Config.WEAPON_STATS.SkyShell.windFactor,
	CHARGE_RATE = 0.42,
	MIN_POWER = 0.22,
	COOLDOWN = Config.WEAPON_STATS.SkyShell.cooldown,
	MAX_LIFETIME = 7.5,
}

Config.CLUSTER_BOMB = {
	MIN_SPEED = 20,
	MAX_SPEED = 86,
	GRAVITY = Config.WEAPON_STATS.ClusterBomb.gravity,
	PROJECTILE_RADIUS = 0.78,
	FUSE_SECONDS = Config.WEAPON_STATS.ClusterBomb.fuse,
	BOUNCE_RESTITUTION = Config.WEAPON_STATS.ClusterBomb.bounce,
	BOUNCE_FRICTION = 0.76,
	SETTLE_VN = 12,
	SETTLE_VT = 9,
	BLAST_RADIUS = Config.WEAPON_STATS.ClusterBomb.craterRadius,
	SCORCH_THICKNESS = 2.0,
	DAMAGE_RADIUS = 13.0,
	MAX_DAMAGE = 26,
	MAX_KNOCKBACK = 62,
	CLUSTER_COUNT = 5,
	MINI_BLAST_RADIUS = 4.6,
	MINI_DAMAGE_RADIUS = 9.5,
	MINI_MAX_DAMAGE = 18,
	MINI_MAX_KNOCKBACK = 52,
	CHARGE_RATE = 0.42,
	MIN_POWER = 0.16,
	COOLDOWN = Config.WEAPON_STATS.ClusterBomb.cooldown,
}

Config.RUBBER_BOMB = {
	MIN_SPEED = 24,
	MAX_SPEED = 94,
	GRAVITY = Config.WEAPON_STATS.RubberBomb.gravity,
	PROJECTILE_RADIUS = 0.80,
	FUSE_SECONDS = Config.WEAPON_STATS.RubberBomb.fuse,
	BOUNCE_RESTITUTION = Config.WEAPON_STATS.RubberBomb.bounce,
	BOUNCE_FRICTION = 0.84,
	SETTLE_VN = 6,
	SETTLE_VT = 4,
	BLAST_RADIUS = Config.WEAPON_STATS.RubberBomb.craterRadius,
	SCORCH_THICKNESS = 2.4,
	DAMAGE_RADIUS = Config.WEAPON_STATS.RubberBomb.damageRadius,
	MAX_DAMAGE = Config.WEAPON_STATS.RubberBomb.damage,
	MAX_KNOCKBACK = Config.WEAPON_STATS.RubberBomb.knockback,
	CHARGE_RATE = 0.42,
	MIN_POWER = 0.18,
	COOLDOWN = Config.WEAPON_STATS.RubberBomb.cooldown,
	BURN_CRATER = Config.WEAPON_STATS.RubberBomb.burn == true,
	BURN_CRATER_DPS = Config.WEAPON_STATS.RubberBomb.burnDps or 6,
	BURN_CRATER_DURATION = Config.WEAPON_STATS.RubberBomb.burnCraterDuration or 4.0,
	BURN_STATUS_DURATION = Config.WEAPON_STATS.RubberBomb.burnStatusDuration or 2.5,
	BURN_STATUS_DPS = Config.WEAPON_STATS.RubberBomb.burnStatusDps or 4,
}

Config.ROCKET_FIST = {
	RANGE = Config.WEAPON_STATS.RocketFist.reach,
	DAMAGE = Config.WEAPON_STATS.RocketFist.damage,
	KNOCKBACK_SPEED = Config.WEAPON_STATS.RocketFist.knockback,
	UP_BIAS = Config.WEAPON_STATS.RocketFist.upBias,
	WINDUP = Config.WEAPON_STATS.RocketFist.windup,
	SELF_HOP_VY = 24,
	COOLDOWN = Config.WEAPON_STATS.RocketFist.cooldown,
}

Config.SHOVEL = {
	RANGE = Config.WEAPON_STATS.Shovel.reach,
	DIG_RADIUS = Config.WEAPON_STATS.Shovel.digRadius,
	SCORCH_THICKNESS = 1.2,
	DAMAGE = Config.WEAPON_STATS.Shovel.damage,
	KNOCKBACK_SPEED = Config.WEAPON_STATS.Shovel.knockback,
	UP_BIAS = Config.WEAPON_STATS.Shovel.upBias,
	WINDUP = Config.WEAPON_STATS.Shovel.windup,
	COOLDOWN = Config.WEAPON_STATS.Shovel.cooldown,
}

Config.TURBO_CHICKEN = {
	SPEED = 42,
	TURN_RATE = 5.4,
	PROJECTILE_RADIUS = 0.95,
	MAX_LIFETIME = Config.WEAPON_STATS.TurboChicken.fuse,
	BLAST_RADIUS = Config.WEAPON_STATS.TurboChicken.craterRadius,
	SCORCH_THICKNESS = 3.0,
	DAMAGE_RADIUS = Config.WEAPON_STATS.TurboChicken.damageRadius,
	MAX_DAMAGE = Config.WEAPON_STATS.TurboChicken.damage,
	MAX_KNOCKBACK = Config.WEAPON_STATS.TurboChicken.knockback,
	COOLDOWN = Config.WEAPON_STATS.TurboChicken.cooldown,
}

Config.RUBBER_DUCK = {
	MIN_SPEED = 18,
	MAX_SPEED = 56,
	GRAVITY = Config.WEAPON_STATS.RubberDuck.gravity,
	WADDLE_SPEED = 18,
	HOP_VY = 22,
	PROJECTILE_RADIUS = 0.88,
	FUSE_SECONDS = Config.WEAPON_STATS.RubberDuck.fuse,
	BOUNCE_RESTITUTION = Config.WEAPON_STATS.RubberDuck.bounce,
	BLAST_RADIUS = Config.WEAPON_STATS.RubberDuck.craterRadius,
	SCORCH_THICKNESS = 2.8,
	DAMAGE_RADIUS = Config.WEAPON_STATS.RubberDuck.damageRadius,
	MAX_DAMAGE = Config.WEAPON_STATS.RubberDuck.damage,
	MAX_KNOCKBACK = Config.WEAPON_STATS.RubberDuck.knockback,
	CHARGE_RATE = 0.48,
	MIN_POWER = 0.16,
	COOLDOWN = Config.WEAPON_STATS.RubberDuck.cooldown,
}

Config.AIR_DROP = {
	PLANE_Y = 76,
	PLANE_SPEED = 54,
	BOMB_COUNT = 5,
	DROP_SPACING = 8.5,
	GRAVITY = 68,
	PROJECTILE_RADIUS = 0.72,
	BLAST_RADIUS = Config.WEAPON_STATS.AirDrop.craterRadius,
	SCORCH_THICKNESS = 2.0,
	DAMAGE_RADIUS = 13.0,
	MAX_DAMAGE = 26,
	MAX_KNOCKBACK = 62,
	WIND_FACTOR = Config.WEAPON_STATS.AirDrop.windFactor,
	COOLDOWN = Config.WEAPON_STATS.AirDrop.cooldown,
	MAX_X = 136,
	DETONATE_ON_FIRST_HIT = true,
	TERRAIN_ONLY = true,
}

Config.FIRE_RAIN = {
	FLAME_COUNT = 7,
	SPREAD_X = 36,
	START_Y = 84,
	GRAVITY = 56,
	MAX_X = 136,
	BURN_DURATION = 5.5,
	BURN_TICK = 0.55,
	BURN_DAMAGE = 5,
	BURN_RADIUS = 5.0,
	BLAST_RADIUS = Config.WEAPON_STATS.FireRain.craterRadius,
	SCORCH_THICKNESS = 1.6,
	DAMAGE_RADIUS = 9.5,
	MAX_DAMAGE = 18,
	MAX_KNOCKBACK = 34,
	WIND_FACTOR = Config.WEAPON_STATS.FireRain.windFactor,
	COOLDOWN = Config.WEAPON_STATS.FireRain.cooldown,
	BURN_CRATER = true,
	BURN_CRATER_DPS = Config.WEAPON_STATS.FireRain.burnDps,
	BURN_CRATER_DURATION = Config.WEAPON_STATS.FireRain.burnCraterDuration,
	BURN_STATUS_DURATION = Config.WEAPON_STATS.FireRain.burnStatusDuration,
	BURN_STATUS_DPS = Config.WEAPON_STATS.FireRain.burnStatusDps,
}

Config.SKIP_TURN = {
	COOLDOWN = 0.5,
}

Config.TWIN_ROCKET = {
	MIN_SPEED = 28,
	MAX_SPEED = 112,
	GRAVITY = 64,
	PROJECTILE_RADIUS = 0.68,
	BLAST_RADIUS = Config.WEAPON_STATS.TwinRocket.craterRadius,
	SCORCH_THICKNESS = 1.8,
	DAMAGE_RADIUS = 11.5,
	MAX_DAMAGE = 24,
	MAX_KNOCKBACK = 62,
	WIND_FACTOR = 0.8,
	SPREAD_DEG = 5.5,
	ORIGIN_Y_OFF = 0.2,    -- chest/shoulder center so lower rocket clears grass cleanly
	OFFSET_PERP = 1.8,     -- lateral gap (3.6 studs apart at launch)
	CONVERGE_DEG = 2.0,    -- inward angle so both rockets CROSS at ~56 studs downrange!
	CHARGE_RATE = 0.42,
	MIN_POWER = 0.18,
	COOLDOWN = 0.95,
	MAX_LIFETIME = 7.5,
}

Config.DRILL_SHELL = {
	MIN_SPEED = 30,
	MAX_SPEED = 104,
	GRAVITY = 56,
	PROJECTILE_RADIUS = 0.72,
	DRILL_DURATION = 0.68,
	DRILL_RADIUS = 3.6,
	BLAST_RADIUS = Config.WEAPON_STATS.DrillShell.craterRadius,
	SCORCH_THICKNESS = 2.2,
	DAMAGE_RADIUS = Config.WEAPON_STATS.DrillShell.damageRadius,
	MAX_DAMAGE = 42,
	MAX_KNOCKBACK = 68,
	WIND_FACTOR = 0.2,
	CHARGE_RATE = 0.42,
	MIN_POWER = 0.2,
	COOLDOWN = 1.0,
	MAX_LIFETIME = 7.5,
}

Config.STICKY_BOMB = {
	MIN_SPEED = 22,
	MAX_SPEED = 88,
	GRAVITY = 82,
	PROJECTILE_RADIUS = 0.75,
	FUSE_SECONDS = 2.2,
	BLAST_RADIUS = Config.WEAPON_STATS.StickyBomb.craterRadius,
	SCORCH_THICKNESS = 2.2,
	DAMAGE_RADIUS = Config.WEAPON_STATS.StickyBomb.damageRadius,
	MAX_DAMAGE = 46,
	MAX_KNOCKBACK = 78,
	CHARGE_RATE = 0.42,
	MIN_POWER = 0.16,
	COOLDOWN = 0.85,
}

Config.MAGNET_BOMB = {
	MIN_SPEED = 22,
	MAX_SPEED = 84,
	GRAVITY = 82,
	PROJECTILE_RADIUS = 0.78,
	FUSE_SECONDS = 2.8,
	PULL_RADIUS = 28,
	PULL_SPEED = 42,
	BOUNCE_RESTITUTION = 0.22,
	BLAST_RADIUS = Config.WEAPON_STATS.MagnetBomb.craterRadius,
	SCORCH_THICKNESS = 2.0,
	DAMAGE_RADIUS = Config.WEAPON_STATS.MagnetBomb.damageRadius,
	MAX_DAMAGE = 40,
	MAX_KNOCKBACK = 64,
	CHARGE_RATE = 0.42,
	MIN_POWER = 0.16,
	COOLDOWN = 1.0,
}

Config.HAMMER_SLAM = {
	RANGE = 10.5,
	DIG_RADIUS = Config.WEAPON_STATS.HammerSlam.digRadius,
	SCORCH_THICKNESS = 1.8,
	DAMAGE = 36,
	KNOCKBACK_SPEED = 84,
	UP_BIAS = 0.62,
	WINDUP = 0.22,
	COOLDOWN = 0.85,
}

Config.WIND_FAN = {
	RANGE = 16.0,
	KNOCKBACK_SPEED = 115,
	UP_BIAS = 0.42,
	WINDUP = 0.08,
	COOLDOWN = 0.7,
	CONE_HALF_WIDTH = 2.4, -- half-width at the attacker; grows with distance
	CONE_GROWTH = 0.40,
	KNOCKBACK_GRACE = 0.28, -- seconds the victim's own movement code must not overwrite the push
}

Config.PARTY_BALLOON = {
	MIN_SPEED = 18,
	MAX_SPEED = 52,
	-- UFO glides forward on a low, wind-sensitive arc instead of floating into the sky.
	FLOAT_ACCEL = -14,
	DRIFT_WIND = 1.25,
	PROJECTILE_RADIUS = 1.05,
	FUSE_SECONDS = 4.0,
	-- When the flight ends, the UFO hovers above the drop zone before opening its hatch.
	HOVER_HEIGHT = 15.0,
	HOVER_TIME = 0.45,
	HOVER_HOLD = 0.22,
	-- The gang falls from the hovering UFO; each alien only attacks people near its own landing spot.
	ALIEN_COUNT = 3,
	ALIEN_DAMAGE = 10,       -- 3 x 10 = 30 total if every punch lands
	ALIEN_KNOCKBACK = 40,
	ALIEN_SPEED = 24,
	ALIEN_LIFETIME = 2.2,
	ALIEN_ATTACK_RADIUS = 2.4,
	ALIEN_AGGRO_RADIUS = 9.0,
	ALIEN_SPREAD = 3.2,
	ALIEN_DROP_OFFSET = 1.4,
	ALIEN_FALL_ACCEL = 70,
	ALIEN_LAND_HEIGHT = 0.9,
	ALIEN_IDLE_LIFETIME = 0.7,
	CHARGE_RATE = 0.46,
	MIN_POWER = 0.2,
	COOLDOWN = 0.95,
}

Config.BOUNCY_PIG = {
	MIN_SPEED = 20,
	MAX_SPEED = 54,
	GRAVITY = 76,
	RUN_SPEED = 26,
	HOP_VY = 32,
	PROJECTILE_RADIUS = 0.95,
	FUSE_SECONDS = 4.2,
	BLAST_RADIUS = Config.WEAPON_STATS.BouncyPig.craterRadius,
	SCORCH_THICKNESS = 2.2,
	DAMAGE_RADIUS = Config.WEAPON_STATS.BouncyPig.damageRadius,
	MAX_DAMAGE = 48,
	MAX_KNOCKBACK = 86,
	CHARGE_RATE = 0.48,
	MIN_POWER = 0.16,
	COOLDOWN = 1.1,
}

Config.METEOR_RAIN = {
	COUNT = 6,
	SPREAD_X = 48,
	START_Y = 92,
	SLANT_X = 4.0,
	GRAVITY = 52,
	BLAST_RADIUS = Config.WEAPON_STATS.MeteorRain.craterRadius,
	SCORCH_THICKNESS = 2.0,
	DAMAGE_RADIUS = 13.5,
	MAX_DAMAGE = 26,
	MAX_KNOCKBACK = 64,
	COOLDOWN = 1.8,
	MAX_X = 136,
	BURN_CRATER = true,
	BURN_CRATER_DPS = Config.WEAPON_STATS.MeteorRain.burnDps,
	BURN_CRATER_DURATION = Config.WEAPON_STATS.MeteorRain.burnCraterDuration,
	BURN_STATUS_DURATION = Config.WEAPON_STATS.MeteorRain.burnStatusDuration,
	BURN_STATUS_DPS = Config.WEAPON_STATS.MeteorRain.burnStatusDps,
	DETONATE_ON_FIRST_HIT = true,
	TERRAIN_ONLY = true,
}

Config.ICE_STORM = {
	COUNT = 6,
	SPREAD_X = 44,
	START_Y = 82,
	GRAVITY = 48,
	BLAST_RADIUS = Config.WEAPON_STATS.IceStorm.craterRadius,
	SCORCH_THICKNESS = 1.0,
	DAMAGE_RADIUS = 11,
	MAX_DAMAGE = 14,
	MAX_KNOCKBACK = 56,
	COOLDOWN = 1.4,
	MAX_X = 136,
	NO_SMOKE = true,
	FX_STYLE = "ice",
	FREEZE_ON_DAMAGE = true,
	FREEZE_SKIP_TURNS = Config.FREEZE_STATUS.DEFAULT_SKIP_TURNS,
	DETONATE_ON_FIRST_HIT = true,
	TERRAIN_ONLY = true,
}

Config.THUNDER_BOLT = {
	BLAST_RADIUS = Config.WEAPON_STATS.ThunderBolt.craterRadius,
	SCORCH_THICKNESS = 2.4,
	DAMAGE_RADIUS = Config.WEAPON_STATS.ThunderBolt.damageRadius,
	MAX_DAMAGE = 54,
	MAX_KNOCKBACK = 92,
	COOLDOWN = 1.2,
	MAX_X = 136,
	BURN_CRATER = true,
	BURN_CRATER_DPS = Config.WEAPON_STATS.ThunderBolt.burnDps,
	BURN_CRATER_DURATION = Config.WEAPON_STATS.ThunderBolt.burnCraterDuration,
	BURN_STATUS_DURATION = Config.WEAPON_STATS.ThunderBolt.burnStatusDuration,
	BURN_STATUS_DPS = Config.WEAPON_STATS.ThunderBolt.burnStatusDps,
}

Config.MED_CRATE = {
	HEAL_AMOUNT = 30,
	COOLDOWN = 1.5,
}

Config.LANDMINE = {
	MAX_DAMAGE = Config.WEAPON_STATS.LandMine.damage,
	DAMAGE_RADIUS = Config.WEAPON_STATS.LandMine.damageRadius,
	BLAST_RADIUS = Config.WEAPON_STATS.LandMine.craterRadius,
	SCORCH_THICKNESS = 2.6,
	MAX_KNOCKBACK = Config.WEAPON_STATS.LandMine.knockback,
	FUSE_SECONDS = Config.WEAPON_STATS.LandMine.fuse,
	TRIGGER_RADIUS = 5.0,
	SPAWN_XS = { -93, -58, 4, 54, 90 },
}

Config.BOTS = {
	MAX_HEALTH = 100,
	RESPAWN_DELAY = 0,
	SPAWNS = {
		{ name = "บอทสไนเปอร์ซ้าย #1", x = -102, startY = 48, color = Color3.fromRGB(238, 86, 72) },
		{ name = "บอทเป้าซ้อม #2", x = -20, startY = 40, color = Color3.fromRGB(246, 152, 56) },
		{ name = "บอทสายยืนนิ่ง #3", x = 24, startY = 40, color = Color3.fromRGB(68, 174, 248) },
		{ name = "บอทเกาะลอย #4", x = 59, startY = 48, color = Color3.fromRGB(58, 206, 138) },
		{ name = "บอทพร้อมปลิว #5", x = 104, startY = 52, color = Color3.fromRGB(168, 108, 246) },
	},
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
Config.REMOTE_SET_WIND = "SetWind"
Config.REMOTE_SET_MAP = "SetMap"
Config.REMOTE_TERRAIN2D_CARVE = "Terrain2DCarve"
Config.REMOTE_TERRAIN2D_SYNC = "Terrain2DGetCraters"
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
