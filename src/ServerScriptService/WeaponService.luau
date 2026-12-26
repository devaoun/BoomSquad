local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local TerrainService = require(script.Parent.TerrainService)

local WeaponService = {}

local lastFireTime: { [number]: number } = {}
local explosionFXRemote: RemoteEvent? = nil

function WeaponService.init(fxRemote: RemoteEvent)
	explosionFXRemote = fxRemote
end

local function createRocketVisual(position: Vector3): BasePart
	local rocket = Instance.new("Part")
	rocket.Name = "BazookaRocket"
	rocket.Shape = Enum.PartType.Ball
	rocket.Size = Vector3.new(1.5, 1.5, 1.5)
	rocket.Color = Color3.fromRGB(255, 110, 40)
	rocket.Material = Enum.Material.Neon
	rocket.Anchored = true
	rocket.CanCollide = false
	rocket.CanQuery = false
	rocket.Position = position
	rocket.Parent = workspace

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 150, 60)
	light.Brightness = 3
	light.Range = 14
	light.Parent = rocket

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.5, 0)
	a0.Parent = rocket
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.5, 0)
	a1.Parent = rocket

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.35
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(220, 60, 20))
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = rocket

	return rocket
end

local function detonate(hitPos: Vector3, shooter: Player?)
	local cfg = Config.BAZOOKA
	local explosionPos = Vector3.new(hitPos.X, hitPos.Y, Config.PLANE_Z)

	-- Visual explosion only (damage & knockback handled explicitly below)
	local explosion = Instance.new("Explosion")
	explosion.Position = explosionPos
	explosion.BlastRadius = cfg.BLAST_RADIUS
	explosion.BlastPressure = 0
	explosion.DestroyJointRadiusPercent = 0
	explosion.ExplosionType = Enum.ExplosionType.NoCraters
	explosion.Parent = workspace

	-- Carve real hole in the floating island
	TerrainService.carveCrater(explosionPos, cfg.BLAST_RADIUS)

	-- Apply damage & knockback to all nearby players
	for _, player in Players:GetPlayers() do
		local char = player.Character
		if not char then
			continue
		end
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if not hrp or not humanoid or humanoid.Health <= 0 then
			continue
		end

		local delta = Vector3.new(hrp.Position.X - explosionPos.X, hrp.Position.Y - explosionPos.Y, 0)
		local dist = delta.Magnitude
		if dist <= cfg.DAMAGE_RADIUS then
			local falloff = math.clamp(1 - (dist / cfg.DAMAGE_RADIUS), 0.15, 1)
			local damage = cfg.MAX_DAMAGE * falloff
			humanoid:TakeDamage(damage)

			local pushDir = if dist > 0.1 then delta.Unit else Vector3.new(0, 1, 0)
			-- Give knockback a slight upward pop so players fly hilariously
			local launch = (pushDir + Vector3.new(0, 0.65, 0)).Unit * (cfg.MAX_KNOCKBACK * falloff)
			hrp.AssemblyLinearVelocity = Vector3.new(
				hrp.AssemblyLinearVelocity.X * 0.25 + launch.X,
				math.max(hrp.AssemblyLinearVelocity.Y * 0.2, 0) + launch.Y,
				0
			)
		end
	end

	if explosionFXRemote then
		explosionFXRemote:FireAllClients(explosionPos, cfg.BLAST_RADIUS, shooter and shooter.UserId or 0)
	end
end

function WeaponService.fireBazooka(player: Player, aimDir: Vector2, power: number)
	if typeof(aimDir) ~= "Vector2" or typeof(power) ~= "number" then
		return
	end
	if aimDir.Magnitude < 0.01 or aimDir.X ~= aimDir.X or aimDir.Y ~= aimDir.Y then
		return
	end
	if power ~= power then
		return
	end

	local now = os.clock()
	local cfg = Config.BAZOOKA
	if now - (lastFireTime[player.UserId] or 0) < cfg.COOLDOWN then
		return
	end
	lastFireTime[player.UserId] = now

	local char = player.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid or humanoid.Health <= 0 then
		return
	end

	local clampedPower = math.clamp(power, cfg.MIN_POWER, 1)
	local dir2D = aimDir.Unit
	local speed = cfg.MIN_SPEED + (cfg.MAX_SPEED - cfg.MIN_SPEED) * clampedPower

	local pos = Vector3.new(hrp.Position.X, hrp.Position.Y + 1.5, Config.PLANE_Z) + Vector3.new(dir2D.X, dir2D.Y, 0) * 3.5
	local vel = Vector3.new(dir2D.X * speed, dir2D.Y * speed, 0)

	local rocket = createRocketVisual(pos)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, rocket }
	rayParams.IgnoreWater = true

	local elapsed = 0
	local conn: RBXScriptConnection? = nil
	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
		rocket:Destroy()
	end

	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		-- After brief grace period, allow self-hit so bad shots are hilarious
		if elapsed > 0.25 and rayParams.FilterDescendantsInstances[1] == char then
			rayParams.FilterDescendantsInstances = { rocket }
		end

		vel = Vector3.new(vel.X, vel.Y - cfg.GRAVITY * dt, 0)
		local step = vel * dt
		local hit = workspace:Raycast(pos, step, rayParams)
		if hit then
			local hitPos = hit.Position
			stop()
			detonate(hitPos, player)
			return
		end

		pos += step
		rocket.Position = pos

		if pos.Y <= Config.WATER_TOP_Y or elapsed >= cfg.MAX_LIFETIME then
			local finalPos = pos
			stop()
			detonate(finalPos, player)
		end
	end)
end

Players.PlayerRemoving:Connect(function(player)
	lastFireTime[player.UserId] = nil
end)

return WeaponService
