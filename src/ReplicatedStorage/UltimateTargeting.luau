-- Shared ultimate targeting math for BOTH the server and the aim reticle.
-- Every shot is solved to land on a deterministic slot around tx (in the XY plane),
-- compensating for wind and the weapon's fixed launch velocity. This replaces the old
-- reticle that showed spawn X while the projectiles drifted somewhere else.
local Config = require(script.Parent.Config)
local ProjectilePhysics = require(script.Parent.ProjectilePhysics)

local UltimateTargeting = {}

export type Probe = (from: Vector3, delta: Vector3, radius: number) -> Vector3?

export type ShotPlan = {
	index: number,
	slotX: number,
	startPos: Vector3,
	startVel: Vector3,
	accel: Vector3,
	landingPos: Vector3,
	isWater: boolean,
	flightTime: number,
}

export type Plan = {
	weapon: string,
	tx: number,
	spreadX: number,
	shots: { ShotPlan },
}

local Z = Config.PLANE_Z
local WATER_Y = Config.WATER_TOP_Y

local function groundInfo(x: number, fromY: number, probe: Probe): (number, boolean)
	local hit = probe(
		Vector3.new(x, fromY, Z),
		Vector3.new(0, -(fromY - WATER_Y + 4), 0),
		0
	)
	if hit then
		return hit.Y, false
	end
	return WATER_Y, true
end

-- Solve y(startY + vy*t - 0.5*g*t^2) = landingY for the positive time root.
local function fallTime(startY: number, landingY: number, vy: number, gravity: number): number
	local drop = math.max(0.05, startY - landingY)
	local root = math.sqrt(math.max(0, vy * vy + 2 * gravity * drop))
	return math.max(0.05, (vy + root) / gravity)
end

local function pathPos(startPos: Vector3, startVel: Vector3, accel: Vector3, t: number): Vector3
	return Vector3.new(
		startPos.X + startVel.X * t + 0.5 * accel.X * t * t,
		startPos.Y + startVel.Y * t + 0.5 * accel.Y * t * t,
		Z
	)
end

-- Check the predicted parabola against the actual terrain profile so hills,
-- floating islands and water stop a shot where the server's physics will stop it.
local function simulateImpact(
	startPos: Vector3,
	startVel: Vector3,
	accel: Vector3,
	targetTime: number,
	probe: Probe,
	clearance: number
): (Vector3, boolean, number)
	local function surfaceAt(x: number): (number, boolean)
		return groundInfo(x, startPos.Y, probe)
	end

	local function isHit(t: number): (boolean, Vector3)
		local p = pathPos(startPos, startVel, accel, t)
		local surfaceY, water = surfaceAt(p.X)
		if water then
			return p.Y <= WATER_Y, p
		end
		return p.Y <= surfaceY + clearance, p
	end

	local steps = 24
	local prevT = 0
	for i = 1, steps do
		local t = targetTime * (i / steps)
		local hit, p = isHit(t)
		if hit then
			local lo, hi = prevT, t
			for _ = 1, 5 do
				local mid = (lo + hi) * 0.5
				if isHit(mid) then
					hi = mid
				else
					lo = mid
				end
			end
			local hitPos = pathPos(startPos, startVel, accel, hi)
			local surfaceY, water = surfaceAt(hitPos.X)
			return Vector3.new(hitPos.X, if water then WATER_Y else surfaceY, Z), water, hi
		end
		prevT = t
	end

	local endPos = pathPos(startPos, startVel, accel, targetTime)
	local endSurface, endWater = surfaceAt(endPos.X)
	return Vector3.new(endPos.X, if endWater then WATER_Y else endSurface, Z), endWater, targetTime
end

function UltimateTargeting.plan(weapon: string, tx: number, windRaw: number, probe: Probe): Plan
	local wind = if Config.WIND.ENABLED then windRaw else 0
	local count = 1
	local spreadX = 0

	if weapon == "AirDrop" then
		count = Config.AIR_DROP.BOMB_COUNT
		spreadX = (count - 1) * Config.AIR_DROP.DROP_SPACING
	elseif weapon == "FireRain" then
		count = Config.FIRE_RAIN.FLAME_COUNT
		spreadX = Config.FIRE_RAIN.SPREAD_X
	elseif weapon == "MeteorRain" then
		count = Config.METEOR_RAIN.COUNT
		spreadX = Config.METEOR_RAIN.SPREAD_X
	elseif weapon == "IceStorm" then
		count = Config.ICE_STORM.COUNT
		spreadX = Config.ICE_STORM.SPREAD_X
	elseif weapon ~= "ThunderBolt" then
		return { weapon = weapon, tx = tx, spreadX = 0, shots = {} }
	end

	local shots: { ShotPlan } = {}
	for i = 1, count do
		local frac = if count > 1 then (i - 1) / (count - 1) else 0.5
		local slotX = tx + (frac - 0.5) * spreadX
		local startPos: Vector3
		local startVel: Vector3
		local accel: Vector3
		local landingPos: Vector3
		local isWater = false
		local flightTime = 0

		if weapon == "AirDrop" then
			local cfg = Config.AIR_DROP
			local startY = cfg.PLANE_Y - 2.2
			local gy, water = groundInfo(slotX, cfg.PLANE_Y, probe)
			local t = fallTime(startY, math.min(gy, startY - 1), -14, cfg.GRAVITY)
			local vx = wind * cfg.WIND_FACTOR * 0.45
			startPos = Vector3.new(slotX - vx * t, startY, Z)
			startVel = Vector3.new(vx, -14, 0)
			accel = Vector3.new(0, -cfg.GRAVITY, 0)
			landingPos, isWater, flightTime = simulateImpact(startPos, startVel, accel, t, probe, ProjectilePhysics.SUB_RADIUS)
		elseif weapon == "FireRain" then
			local cfg = Config.FIRE_RAIN
			local gy, water = groundInfo(slotX, cfg.START_Y, probe)
			local gx = wind * cfg.WIND_FACTOR
			local t = fallTime(cfg.START_Y, math.min(gy, cfg.START_Y - 1), -30, cfg.GRAVITY)
			startPos = Vector3.new(slotX - 0.5 * gx * t * t, cfg.START_Y, Z)
			startVel = Vector3.new(0, -30, 0)
			accel = Vector3.new(gx, -cfg.GRAVITY, 0)
			landingPos, isWater, flightTime = simulateImpact(startPos, startVel, accel, t, probe, 0)
		elseif weapon == "MeteorRain" then
			local cfg = Config.METEOR_RAIN
			local gy, water = groundInfo(slotX, cfg.START_Y, probe)
			local t = fallTime(cfg.START_Y, math.min(gy, cfg.START_Y - 1), -32, cfg.GRAVITY)
			local slantX = cfg.SLANT_X or 4
			local vx = slantX / math.max(0.05, t)
			startPos = Vector3.new(slotX - slantX, cfg.START_Y, Z)
			startVel = Vector3.new(vx, -32, 0)
			accel = Vector3.new(0, -cfg.GRAVITY, 0)
			landingPos, isWater, flightTime = simulateImpact(startPos, startVel, accel, t, probe, ProjectilePhysics.SUB_RADIUS)
		elseif weapon == "IceStorm" then
			local cfg = Config.ICE_STORM
			local gy, water = groundInfo(slotX, cfg.START_Y, probe)
			local t = fallTime(cfg.START_Y, math.min(gy, cfg.START_Y - 1), -34, cfg.GRAVITY)
			startPos = Vector3.new(slotX, cfg.START_Y, Z)
			startVel = Vector3.new(0, -34, 0)
			accel = Vector3.new(0, -cfg.GRAVITY, 0)
			landingPos, isWater, flightTime = simulateImpact(startPos, startVel, accel, t, probe, ProjectilePhysics.SUB_RADIUS)
		else -- ThunderBolt
			local hit = probe(Vector3.new(tx, 112, Z), Vector3.new(0, -158, 0), 0)
			startPos = Vector3.new(tx, 112, Z)
			startVel = Vector3.zero
			accel = Vector3.zero
			flightTime = 1.85
			if hit then
				landingPos = Vector3.new(hit.X, hit.Y, Z)
				isWater = false
			else
				landingPos = Vector3.new(tx, WATER_Y, Z)
				isWater = true
			end
		end

		shots[i] = {
			index = i,
			slotX = slotX,
			startPos = startPos,
			startVel = startVel,
			accel = accel,
			landingPos = landingPos,
			isWater = isWater,
			flightTime = flightTime,
		}
	end

	return {
		weapon = weapon,
		tx = tx,
		spreadX = spreadX,
		shots = shots,
	}
end

return UltimateTargeting
