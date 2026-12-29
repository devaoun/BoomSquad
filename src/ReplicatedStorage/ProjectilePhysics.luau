-- Single source of truth for Boom Squad 2.5D projectile physics.
-- Shared by BOTH WeaponService (authoritative server) and AimReticle (client guide)
-- so trajectories, bounces, fuses, homing ramps, and splits match to the pixel on fixed 60 Hz steps!
local Config = require(script.Parent.Config)

local ProjectilePhysics = {}

ProjectilePhysics.FIXED_DT = 1 / 60
ProjectilePhysics.MAX_STEPS_PER_FRAME = 8

-- Sub-munition constants (shared by SkyShell & ClusterBomb)
ProjectilePhysics.SUB_RADIUS = 0.56
ProjectilePhysics.SUB_BOUNCE_RESTITUTION = 0.48
ProjectilePhysics.SUB_MAX_BOUNCES = 2
ProjectilePhysics.DRILL_SPEED = 26

export type BounceKind = "grenade" | "cluster" | "rubber" | "magnet" | "sub" | "duck" | "pig"

export type ProjSpec = {
	name: string,
	originYOff: number,
	spawnDist: number,
	minSpeed: number,
	maxSpeed: number,
	minPower: number,
	accelY: number,
	radius: number,
	windFactor: number,
	speedScaleX: number?,
	speedScaleY: number?,
	minVy: number?,
	maxVy: number?,
	fixedSignSpawn: boolean?,
	signSpawnY: number?,
	fuseTime: number?,
	maxLifetime: number?,
	bounceKind: BounceKind?,
}

local SPECS: { [string]: ProjSpec } = {
	Bazooka = {
		name = "Bazooka",
		originYOff = Config.MOVEMENT.BAZOOKA_OFFSET_Y,
		spawnDist = 4.4,
		minSpeed = Config.BAZOOKA.MIN_SPEED,
		maxSpeed = Config.BAZOOKA.MAX_SPEED,
		minPower = Config.BAZOOKA.MIN_POWER,
		accelY = -Config.BAZOOKA.GRAVITY,
		radius = Config.BAZOOKA.PROJECTILE_RADIUS,
		windFactor = Config.BAZOOKA.WIND_FACTOR,
		maxLifetime = Config.BAZOOKA.MAX_LIFETIME,
	},
	HomingRocket = {
		name = "HomingRocket",
		originYOff = Config.MOVEMENT.BAZOOKA_OFFSET_Y,
		spawnDist = 4.5,
		minSpeed = Config.HOMING_ROCKET.MIN_SPEED,
		maxSpeed = Config.HOMING_ROCKET.MAX_SPEED,
		minPower = Config.HOMING_ROCKET.MIN_POWER,
		accelY = -Config.HOMING_ROCKET.GRAVITY,
		radius = Config.HOMING_ROCKET.PROJECTILE_RADIUS,
		windFactor = Config.HOMING_ROCKET.WIND_FACTOR,
		maxLifetime = Config.HOMING_ROCKET.MAX_LIFETIME,
	},
	SkyShell = {
		name = "SkyShell",
		originYOff = Config.MOVEMENT.BAZOOKA_OFFSET_Y,
		spawnDist = 4.2,
		minSpeed = Config.SKYSHELL.MIN_SPEED,
		maxSpeed = Config.SKYSHELL.MAX_SPEED,
		minPower = Config.SKYSHELL.MIN_POWER,
		accelY = -Config.SKYSHELL.GRAVITY,
		radius = Config.SKYSHELL.PROJECTILE_RADIUS,
		windFactor = Config.SKYSHELL.WIND_FACTOR,
		maxLifetime = Config.SKYSHELL.MAX_LIFETIME,
	},
	TwinRocket = {
		name = "TwinRocket",
		originYOff = Config.TWIN_ROCKET.ORIGIN_Y_OFF,
		spawnDist = 4.4,
		minSpeed = Config.TWIN_ROCKET.MIN_SPEED,
		maxSpeed = Config.TWIN_ROCKET.MAX_SPEED,
		minPower = Config.TWIN_ROCKET.MIN_POWER,
		accelY = -Config.TWIN_ROCKET.GRAVITY,
		radius = Config.TWIN_ROCKET.PROJECTILE_RADIUS,
		windFactor = Config.TWIN_ROCKET.WIND_FACTOR,
		maxLifetime = Config.TWIN_ROCKET.MAX_LIFETIME,
	},
	DrillShell = {
		name = "DrillShell",
		originYOff = Config.MOVEMENT.BAZOOKA_OFFSET_Y,
		spawnDist = 4.4,
		minSpeed = Config.DRILL_SHELL.MIN_SPEED,
		maxSpeed = Config.DRILL_SHELL.MAX_SPEED,
		minPower = Config.DRILL_SHELL.MIN_POWER,
		accelY = -Config.DRILL_SHELL.GRAVITY,
		radius = Config.DRILL_SHELL.PROJECTILE_RADIUS,
		windFactor = Config.DRILL_SHELL.WIND_FACTOR,
		maxLifetime = Config.DRILL_SHELL.MAX_LIFETIME,
	},
	Grenade = {
		name = "Grenade",
		originYOff = 0.8,
		spawnDist = 3.6,
		minSpeed = Config.GRENADE.MIN_SPEED,
		maxSpeed = Config.GRENADE.MAX_SPEED,
		minPower = Config.GRENADE.MIN_POWER,
		accelY = -Config.GRENADE.GRAVITY,
		radius = Config.GRENADE.PROJECTILE_RADIUS,
		windFactor = Config.GRENADE.WIND_FACTOR,
		fuseTime = Config.GRENADE.FUSE_SECONDS,
		bounceKind = "grenade",
	},
	ClusterBomb = {
		name = "ClusterBomb",
		originYOff = 0.8,
		spawnDist = 3.6,
		minSpeed = Config.CLUSTER_BOMB.MIN_SPEED,
		maxSpeed = Config.CLUSTER_BOMB.MAX_SPEED,
		minPower = Config.CLUSTER_BOMB.MIN_POWER,
		accelY = -Config.CLUSTER_BOMB.GRAVITY,
		radius = Config.CLUSTER_BOMB.PROJECTILE_RADIUS,
		windFactor = 0,
		fuseTime = Config.CLUSTER_BOMB.FUSE_SECONDS,
		bounceKind = "cluster",
	},
	RubberBomb = {
		name = "RubberBomb",
		originYOff = 0.8,
		spawnDist = 3.6,
		minSpeed = Config.RUBBER_BOMB.MIN_SPEED,
		maxSpeed = Config.RUBBER_BOMB.MAX_SPEED,
		minPower = Config.RUBBER_BOMB.MIN_POWER,
		accelY = -Config.RUBBER_BOMB.GRAVITY,
		radius = Config.RUBBER_BOMB.PROJECTILE_RADIUS,
		windFactor = 0,
		fuseTime = Config.RUBBER_BOMB.FUSE_SECONDS,
	},
	StickyBomb = {
		name = "StickyBomb",
		originYOff = 0.8,
		spawnDist = 3.6,
		minSpeed = Config.STICKY_BOMB.MIN_SPEED,
		maxSpeed = Config.STICKY_BOMB.MAX_SPEED,
		minPower = Config.STICKY_BOMB.MIN_POWER,
		accelY = -Config.STICKY_BOMB.GRAVITY,
		radius = Config.STICKY_BOMB.PROJECTILE_RADIUS,
		windFactor = 0,
		fuseTime = Config.STICKY_BOMB.FUSE_SECONDS,
	},
	MagnetBomb = {
		name = "MagnetBomb",
		originYOff = 0.8,
		spawnDist = 3.6,
		minSpeed = Config.MAGNET_BOMB.MIN_SPEED,
		maxSpeed = Config.MAGNET_BOMB.MAX_SPEED,
		minPower = Config.MAGNET_BOMB.MIN_POWER,
		accelY = -Config.MAGNET_BOMB.GRAVITY,
		radius = Config.MAGNET_BOMB.PROJECTILE_RADIUS,
		windFactor = 0,
		fuseTime = Config.MAGNET_BOMB.FUSE_SECONDS,
		bounceKind = "magnet",
	},
	RubberDuck = {
		name = "RubberDuck",
		originYOff = 0.8,
		spawnDist = 3.1,
		minSpeed = Config.RUBBER_DUCK.MIN_SPEED,
		maxSpeed = Config.RUBBER_DUCK.MAX_SPEED,
		minPower = Config.RUBBER_DUCK.MIN_POWER,
		accelY = -Config.RUBBER_DUCK.GRAVITY,
		radius = Config.RUBBER_DUCK.PROJECTILE_RADIUS,
		windFactor = 0,
		speedScaleX = 0.72,
		speedScaleY = 0.72,
		minVy = 16,
		fixedSignSpawn = true,
		signSpawnY = 0.25,
		fuseTime = Config.RUBBER_DUCK.FUSE_SECONDS,
		bounceKind = "duck",
	},
	PartyBalloon = {
		name = "PartyBalloon",
		originYOff = 1.4,
		spawnDist = 3.4,
		minSpeed = Config.PARTY_BALLOON.MIN_SPEED,
		maxSpeed = Config.PARTY_BALLOON.MAX_SPEED,
		minPower = Config.PARTY_BALLOON.MIN_POWER,
		accelY = Config.PARTY_BALLOON.FLOAT_ACCEL,
		radius = Config.PARTY_BALLOON.PROJECTILE_RADIUS,
		windFactor = Config.PARTY_BALLOON.DRIFT_WIND,
		speedScaleX = 0.90,
		speedScaleY = 0.55,
		minVy = 10,
		maxVy = 28,
		fuseTime = Config.PARTY_BALLOON.FUSE_SECONDS,
	},
	BouncyPig = {
		name = "BouncyPig",
		originYOff = 1.2,
		spawnDist = 3.2,
		minSpeed = Config.BOUNCY_PIG.MIN_SPEED,
		maxSpeed = Config.BOUNCY_PIG.MAX_SPEED,
		minPower = Config.BOUNCY_PIG.MIN_POWER,
		accelY = -Config.BOUNCY_PIG.GRAVITY,
		radius = Config.BOUNCY_PIG.PROJECTILE_RADIUS,
		windFactor = 0,
		speedScaleX = 0.72,
		speedScaleY = 0.72,
		minVy = 20,
		fixedSignSpawn = true,
		signSpawnY = 0,
		fuseTime = Config.BOUNCY_PIG.FUSE_SECONDS,
		bounceKind = "pig",
	},
}

ProjectilePhysics.SPECS = SPECS

function ProjectilePhysics.getSpec(weaponName: string): ProjSpec?
	return SPECS[weaponName]
end

function ProjectilePhysics.getLaunchSpeed(spec: ProjSpec, power: number): number
	local pwr = math.clamp(power, spec.minPower, 1)
	return spec.minSpeed + (spec.maxSpeed - spec.minSpeed) * pwr
end

function ProjectilePhysics.computeInitialVelocity(spec: ProjSpec, dir2D: Vector2, power: number): Vector3
	local d = if dir2D.Magnitude > 0.001 then dir2D.Unit else Vector2.new(1, 0)
	local speed = ProjectilePhysics.getLaunchSpeed(spec, power)
	local sx = spec.speedScaleX or 1
	local sy = spec.speedScaleY or 1
	local vx = d.X * speed * sx
	local vy = d.Y * speed * sy
	if spec.minVy then
		vy = math.max(spec.minVy, vy)
	end
	return Vector3.new(vx, vy, 0)
end

function ProjectilePhysics.getSpawnDir(spec: ProjSpec, dir2D: Vector2): Vector2
	local d = if dir2D.Magnitude > 0.001 then dir2D.Unit else Vector2.new(1, 0)
	if spec.fixedSignSpawn then
		local sign = if d.X >= 0 then 1 else -1
		return Vector2.new(sign, spec.signSpawnY or 0).Unit
	end
	return d
end

function ProjectilePhysics.computeMuzzleHitVelocity(kind: BounceKind, vel: Vector3): Vector3
	if kind == "grenade" then
		return Vector3.new(vel.X * 0.3, math.max(8, math.abs(vel.Y) * Config.GRENADE.BOUNCE_RESTITUTION * 0.4), 0)
	elseif kind == "cluster" then
		return Vector3.new(vel.X * 0.3, math.max(8, math.abs(vel.Y) * Config.CLUSTER_BOMB.BOUNCE_RESTITUTION * 0.4), 0)
	elseif kind == "rubber" then
		return Vector3.new(vel.X * 0.3, math.max(12, math.abs(vel.Y) * Config.RUBBER_BOMB.BOUNCE_RESTITUTION * 0.45), 0)
	end
	return vel
end

-- Exact shared homing steering ramp (identical on Server & Client!)
function ProjectilePhysics.stepHomingVelocity(
	vel: Vector3,
	pos: Vector3,
	targetPos: Vector3,
	dt: number,
	windAccel: number,
	cfg: any
): Vector3
	local toTarget = Vector3.new(targetPos.X - pos.X, targetPos.Y - pos.Y, 0)
	local curAngle = math.atan2(vel.Y, vel.X)
	local desiredAngle = math.atan2(toTarget.Y, toTarget.X)
	local diff = (desiredAngle - curAngle + math.pi) % (math.pi * 2) - math.pi
	local maxTurn = cfg.TURN_RATE * dt
	local newAngle = curAngle + math.clamp(diff, -maxTurn, maxTurn)
	local curSpeed = math.min(cfg.CRUISE_SPEED, math.max(vel.Magnitude, cfg.CRUISE_SPEED * 0.85) + 42 * dt)
	return Vector3.new(math.cos(newAngle) * curSpeed + windAccel * dt * 0.5, math.sin(newAngle) * curSpeed, 0)
end

-- Exact shared bounce/slide/settle resolver (zero drift between server & guide!)
function ProjectilePhysics.resolveBounce(
	kind: BounceKind,
	vel: Vector3,
	hitNormal: Vector3,
	hitPos: Vector3,
	radius: number,
	walkDir: number?,
	hopReady: boolean?
): (Vector3, Vector3, boolean, number, boolean, boolean)
	-- returns: newPos, newVel, settled, newWalkDir, consumedHop, didBounce
	local n = Vector3.new(hitNormal.X, hitNormal.Y, 0)
	local wDir = walkDir or 1
	if n.Magnitude <= 0.01 then
		return Vector3.new(hitPos.X, hitPos.Y, Config.PLANE_Z), vel, false, wDir, false, false
	end
	n = n.Unit
	local hp = Vector3.new(hitPos.X, hitPos.Y, Config.PLANE_Z)

	if kind == "grenade" then
		local cfg = Config.GRENADE
		local dot = vel:Dot(n)
		if dot >= 0 then
			return hp + n * (radius + 0.08), vel, false, wDir, false, false
		end
		local reflected = vel - 2 * dot * n
		local tangent = Vector3.new(-n.Y, n.X, 0)
		local vt = reflected:Dot(tangent) * cfg.BOUNCE_FRICTION
		local vn = math.max(0, reflected:Dot(n)) * cfg.BOUNCE_RESTITUTION
		local np = hp + n * (radius + 0.08)
		if vn < cfg.SETTLE_VN and math.abs(vt) < cfg.SETTLE_VT then
			return np, Vector3.zero, true, wDir, false, false
		elseif vn < cfg.SETTLE_VN and n.Y > 0.45 then
			if math.abs(vt) < cfg.SETTLE_VT then
				return np, Vector3.zero, true, wDir, false, false
			end
			return np, tangent * vt, false, wDir, false, false
		end
		return np, tangent * vt + n * vn, false, wDir, false, (vn > 12)
	elseif kind == "cluster" then
		local cfg = Config.CLUSTER_BOMB
		local ref = vel - 2 * vel:Dot(n) * n
		local tangent = Vector3.new(-n.Y, n.X, 0)
		local vt = ref:Dot(tangent) * cfg.BOUNCE_FRICTION
		local vn = math.max(0, ref:Dot(n)) * cfg.BOUNCE_RESTITUTION
		local np = hp + n * (radius + 0.08)
		if vn < cfg.SETTLE_VN and math.abs(vt) < cfg.SETTLE_VT then
			return np, Vector3.zero, true, wDir, false, false
		end
		return np, tangent * vt + n * vn, false, wDir, false, (vn > 12)
	elseif kind == "rubber" then
		local cfg = Config.RUBBER_BOMB
		local ref = vel - 2 * vel:Dot(n) * n
		local tangent = Vector3.new(-n.Y, n.X, 0)
		local np = hp + n * (radius + 0.1)
		local nv = tangent * (ref:Dot(tangent) * cfg.BOUNCE_FRICTION) + n * math.max(18, math.abs(ref:Dot(n)) * cfg.BOUNCE_RESTITUTION)
		return np, nv, false, wDir, false, true
	elseif kind == "magnet" then
		local cfg = Config.MAGNET_BOMB
		local nv = (vel - 2 * vel:Dot(n) * n) * cfg.BOUNCE_RESTITUTION
		local np = hp + n * (radius + 0.08)
		if nv.Magnitude < 10 then
			return np, Vector3.zero, true, wDir, false, false
		end
		return np, nv, false, wDir, false, true
	elseif kind == "sub" then
		local np = hp + n * (radius + 0.06)
		local nv = (vel - 2 * vel:Dot(n) * n) * ProjectilePhysics.SUB_BOUNCE_RESTITUTION
		return np, nv, false, wDir, false, true
	elseif kind == "duck" then
		local cfg = Config.RUBBER_DUCK
		local np = hp + n * (radius + 0.08)
		if n.Y < 0.45 then
			wDir = -wDir
			return np, Vector3.new(wDir * cfg.WADDLE_SPEED, 12, 0), false, wDir, false, true
		end
		local hop = if hopReady then cfg.HOP_VY else 6
		return np, Vector3.new(wDir * cfg.WADDLE_SPEED, hop, 0), false, wDir, hopReady == true, true
	elseif kind == "pig" then
		local cfg = Config.BOUNCY_PIG
		local np = hp + n * (radius + 0.08)
		if n.Y < 0.45 then
			wDir = -wDir
		end
		return np, Vector3.new(wDir * cfg.RUN_SPEED, cfg.HOP_VY, 0), false, wDir, false, true
	end

	return hp, vel, true, wDir, false, false
end

-- Exact shared muzzle spawn check (identical filter semantics for both server & client!)
-- Guards against prone belly-crawl origins starting slightly embedded inside a slope/step,
-- which would otherwise make Roblox Spherecast ignore that block and tunnel through it.
function ProjectilePhysics.resolveSpawnPos(
	origin: Vector3,
	dir2D: Vector2,
	dist: number,
	radius: number,
	rayParams: RaycastParams
): (Vector3, RaycastResult?)
	local d = Vector3.new(dir2D.X, dir2D.Y, 0)
	local rCast = math.max(0.35, radius * 0.85)
	local effOrigin = origin

	-- Vertical guard from worm's elevated core down to muzzle origin: if origin is buried inside a block/slope,
	-- lift effOrigin right above that surface before casting outward!
	local guardStart = origin + Vector3.new(0, 1.45, 0)
	local guardHit = workspace:Raycast(guardStart, Vector3.new(0, -(1.45 + rCast * 0.5), 0), rayParams)
	if guardHit and guardHit.Position.Y >= origin.Y - rCast * 0.45 then
		if dir2D.Y < -0.15 then
			-- Aiming directly downward into the block our chest is resting on -> immediate point-blank hit!
			local gn = Vector3.new(guardHit.Normal.X, guardHit.Normal.Y, 0)
			local gnUnit = if gn.Magnitude > 0.01 then gn.Unit else Vector3.new(0, 1, 0)
			local safePos = Vector3.new(guardHit.Position.X, guardHit.Position.Y, Config.PLANE_Z) + gnUnit * (radius + 0.16)
			return safePos, guardHit
		end
		effOrigin = Vector3.new(origin.X, guardHit.Position.Y + rCast + 0.08, Config.PLANE_Z)
	end

	local sphereHit = workspace:Spherecast(effOrigin, rCast, d * dist, rayParams)
	-- Companion 0-radius center Raycast catches walls within [0.01 .. rCast] studs of effOrigin
	-- where Roblox's Spherecast would otherwise start overlapping the wall and ignore it!
	local rayHit = workspace:Raycast(effOrigin, d * dist, rayParams)
	local hit: RaycastResult? = sphereHit
	if rayHit and (not sphereHit or rayHit.Distance < sphereHit.Distance) then
		hit = rayHit
	end
	if hit then
		local n = Vector3.new(hit.Normal.X, hit.Normal.Y, 0)
		local nUnit = if n.Magnitude > 0.01 then n.Unit else -d.Unit
		local safePos = Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z) + nUnit * (radius + 0.16)
		return safePos, hit
	end
	return effOrigin + d * dist, nil
end

-- Shared TwinRocket launch offsets & directions (index 1 => side -1, index 2 => side +1)
function ProjectilePhysics.getTwinRocketBranch(origin: Vector3, dir2D: Vector2, side: number, rayParams: RaycastParams): (Vector3, Vector2, RaycastResult?)
	local cfg = Config.TWIN_ROCKET
	local baseAng = math.atan2(dir2D.Y, dir2D.X)
	local perp = Vector2.new(-dir2D.Y, dir2D.X)
	local ang = baseAng - side * math.rad(cfg.CONVERGE_DEG or 2.0)
	local d2 = Vector2.new(math.cos(ang), math.sin(ang))
	local sideBase, sideHit = ProjectilePhysics.resolveSpawnPos(origin, perp * side, cfg.OFFSET_PERP or 1.8, cfg.PROJECTILE_RADIUS, rayParams)
	if sideHit then
		sideBase = Vector3.new(sideBase.X, sideBase.Y, Config.PLANE_Z)
	end
	local startPos, muzzleHit = ProjectilePhysics.resolveSpawnPos(sideBase, d2, 4.4, cfg.PROJECTILE_RADIUS, rayParams)
	return startPos, d2, muzzleHit
end

-- Fixed-timestep accumulator runner (eliminates frame-rate drift on Server Heartbeat!)
function ProjectilePhysics.runFixedStep(accumRef: { t: number }, dt: number, stepFn: (number) -> boolean): boolean
	-- Returns true if stepFn returned true (stop/disconnected)
	accumRef.t = math.min(accumRef.t + math.min(dt, 0.1), ProjectilePhysics.FIXED_DT * ProjectilePhysics.MAX_STEPS_PER_FRAME)
	local fdt = ProjectilePhysics.FIXED_DT
	local steps = 0
	while accumRef.t >= fdt and steps < ProjectilePhysics.MAX_STEPS_PER_FRAME do
		accumRef.t -= fdt
		steps += 1
		if stepFn(fdt) then
			return true
		end
	end
	return false
end

return ProjectilePhysics
