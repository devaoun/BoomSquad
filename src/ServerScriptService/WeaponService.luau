local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local TerrainService = require(script.Parent.TerrainService)

local WeaponService = {}

local lastFireTime: { [number]: number } = {}
local explosionFXRemote: RemoteEvent? = nil
local rocketStateRemote: RemoteEvent? = nil
local activeRocketId = 0

function WeaponService.init(fxRemote: RemoteEvent, stateRemote: RemoteEvent)
	explosionFXRemote = fxRemote
	rocketStateRemote = stateRemote
end

local function makePart(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function weldTo(root: BasePart, part: BasePart, offset: CFrame)
	part.CFrame = root.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

-- Attach a chunky cartoon Bazooka tube onto a player's Avatar (aimed with a Motor6D so client/server can tilt it!)
function WeaponService.attachBazooka(character: Model)
	local existing = character:FindFirstChild("BoomBazooka")
	if existing then
		existing:Destroy()
	end
	local hrp = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not hrp then
		return
	end

	local model = Instance.new("Model")
	model.Name = "BoomBazooka"
	model.Parent = character

	-- Invisible pivot resting right above the crawling Avatar's back
	local offsetY = Config.MOVEMENT.BAZOOKA_OFFSET_Y
	local pivot = makePart(model, "Pivot", Vector3.new(0.4, 0.4, 0.4), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	pivot.Transparency = 1
	pivot.CFrame = hrp.CFrame * CFrame.new(0, offsetY, 1.35)
	model.PrimaryPart = pivot

	-- Motor6D connects pivot to HumanoidRootPart so we can rotate cleanly in world XY plane
	local motor = Instance.new("Motor6D")
	motor.Name = "AimMotor"
	motor.Part0 = hrp
	motor.Part1 = pivot
	motor.C0 = CFrame.new(0, offsetY, 1.35)
	motor.C1 = CFrame.new()
	motor.Parent = pivot

	-- Olive green cartoon barrel (aligned along +X in local space!)
	local barrel = makePart(model, "Barrel", Vector3.new(4.6, 1.05, 1.05), Color3.fromRGB(82, 114, 58), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	weldTo(pivot, barrel, CFrame.new(1.1, 0, 0))

	-- Bright yellow caution stripe
	local stripe = makePart(model, "Stripe", Vector3.new(0.65, 1.16, 1.16), Color3.fromRGB(250, 210, 48), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	weldTo(pivot, stripe, CFrame.new(2.3, 0, 0))

	-- Flared dark muzzle ring (+X end)
	local muzzle = makePart(model, "Muzzle", Vector3.new(0.7, 1.48, 1.48), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, Enum.PartType.Cylinder)
	weldTo(pivot, muzzle, CFrame.new(3.35, 0, 0))

	-- Dark rear exhaust ring (-X end)
	local rear = makePart(model, "Rear", Vector3.new(0.55, 1.3, 1.3), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, Enum.PartType.Cylinder)
	weldTo(pivot, rear, CFrame.new(-1.15, 0, 0))

	-- Small red rocket tip peeking out of the muzzle!
	local peek = makePart(model, "RocketTip", Vector3.new(0.95, 0.72, 0.72), Color3.fromRGB(232, 56, 48), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	weldTo(pivot, peek, CFrame.new(3.65, 0, 0))

	-- Sight scope stub on top
	local sight = makePart(model, "Sight", Vector3.new(1.2, 0.45, 0.45), Color3.fromRGB(44, 48, 54), Enum.Material.Metal)
	weldTo(pivot, sight, CFrame.new(0.9, 0.72, 0))
end

-- Update character's Bazooka aim rotation in world 2.5D XY plane (never flips when Avatar turns!)
function WeaponService.updateAim(player: Player, aimDir: Vector2)
	if typeof(aimDir) ~= "Vector2" or aimDir.Magnitude < 0.01 then
		return
	end
	if aimDir.X ~= aimDir.X or aimDir.Y ~= aimDir.Y then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local model = char and char:FindFirstChild("BoomBazooka")
	local pivot = model and model:FindFirstChild("Pivot")
	local motor = pivot and pivot:FindFirstChild("AimMotor") :: Motor6D?
	if motor and hrp then
		local dir = aimDir.Unit
		local angle = math.atan2(dir.Y, dir.X)
		local worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z + 1.35)
		local targetWorld = CFrame.new(worldPos) * CFrame.Angles(0, 0, angle)
		motor.C0 = hrp.CFrame:ToObjectSpace(targetWorld)
		motor.C1 = CFrame.new()
	end
end

-- Build iconic chunky cartoon rocket (oriented so +X = nose forward!)
local function createRocketModel(position: Vector3, velocity: Vector3): Model
	local rocket = Instance.new("Model")
	rocket.Name = "BazookaRocket"
	rocket.Parent = workspace

	-- Root cylinder pointing along +X (nose)
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Cylinder
	body.Size = Vector3.new(2.8, 1.15, 1.15)
	body.Color = Color3.fromRGB(242, 244, 248)
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Parent = rocket
	rocket.PrimaryPart = body

	local function addRocketPiece(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType, offset: CFrame): Part
		local p = makePart(rocket, name, size, color, material, shape)
		p.Anchored = false
		weldTo(body, p, offset)
		return p
	end

	-- Bold red center racing band (classic cartoon rocket readability)
	addRocketPiece("Band", Vector3.new(0.75, 1.22, 1.22), Color3.fromRGB(228, 48, 44), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, CFrame.new(0.25, 0, 0))

	-- Chunky red warhead nose cone (rounded cartoon cone illusion)
	local nose = addRocketPiece("Nose", Vector3.new(1.55, 1.16, 1.16), Color3.fromRGB(235, 52, 42), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(1.4, 0, 0))
	local noseTip = addRocketPiece("NoseTip", Vector3.new(0.75, 0.56, 0.56), Color3.fromRGB(255, 224, 92), Enum.Material.Neon, Enum.PartType.Ball, CFrame.new(2.05, 0, 0))
	nose.Transparency = 0
	noseTip.Transparency = 0

	-- 4 cartoon red tail fins
	local finColor = Color3.fromRGB(215, 42, 40)
	addRocketPiece("FinTop", Vector3.new(1.15, 1.15, 0.22), finColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, CFrame.new(-1.15, 0.72, 0) * CFrame.Angles(0, 0, math.rad(-22)))
	addRocketPiece("FinBot", Vector3.new(1.15, 1.15, 0.22), finColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, CFrame.new(-1.15, -0.72, 0) * CFrame.Angles(0, 0, math.rad(22)))
	addRocketPiece("FinFront", Vector3.new(1.15, 0.22, 1.15), finColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, CFrame.new(-1.15, 0, 0.72) * CFrame.Angles(0, math.rad(22), 0))
	addRocketPiece("FinBack", Vector3.new(1.15, 0.22, 1.15), finColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, CFrame.new(-1.15, 0, -0.72) * CFrame.Angles(0, math.rad(-22), 0))

	-- Glowing exhaust nozzle at tail (-X)
	local nozzle = addRocketPiece("Nozzle", Vector3.new(0.65, 0.85, 0.85), Color3.fromRGB(255, 185, 45), Enum.Material.Neon, Enum.PartType.Ball, CFrame.new(-1.62, 0, 0))

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 175, 60)
	light.Brightness = 3.5
	light.Range = 18
	light.Parent = nozzle

	-- Iconic thick puffy white cartoon smoke trail (classic Worms!)
	local smokeAtt = Instance.new("Attachment")
	smokeAtt.Position = Vector3.new(-1.75, 0, 0)
	smokeAtt.Parent = body

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "WormsSmoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(215, 224, 232))
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.3),
		NumberSequenceKeypoint.new(0.35, 2.8),
		NumberSequenceKeypoint.new(1, 4.4),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.65, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(1.1, 1.7)
	smoke.Rate = 52
	smoke.Speed = NumberRange.new(2, 6)
	smoke.SpreadAngle = Vector2.new(24, 24)
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.EmissionDirection = Enum.NormalId.Left
	smoke.Drag = 2.5
	smoke.Acceleration = Vector3.new((ReplicatedStorage:GetAttribute("Wind") or 0) * 0.45, 2.5, 0)
	smoke.Parent = smokeAtt

	-- Bright orange exhaust flame puffs
	local flame = Instance.new("ParticleEmitter")
	flame.Name = "ExhaustFlame"
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 245, 140)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 128, 30)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 40, 20)),
	})
	flame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.25),
		NumberSequenceKeypoint.new(1, 0.25),
	})
	flame.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	flame.LightEmission = 0.85
	flame.Lifetime = NumberRange.new(0.12, 0.22)
	flame.Rate = 60
	flame.Speed = NumberRange.new(6, 12)
	flame.SpreadAngle = Vector2.new(14, 14)
	flame.EmissionDirection = Enum.NormalId.Left
	flame.Parent = smokeAtt

	local angle = math.atan2(velocity.Y, velocity.X)
	rocket:PivotTo(CFrame.new(position) * CFrame.Angles(0, 0, angle))
	return rocket
end

local function detonate(hitPos: Vector3, shooter: Player?)
	local cfg = Config.BAZOOKA
	local explosionPos = Vector3.new(hitPos.X, hitPos.Y, Config.PLANE_Z)

	-- Carve scorched crater in terrain & blast nearby trees/signs
	TerrainService.carveCrater(explosionPos, cfg.BLAST_RADIUS)

	-- Apply damage & knockback to all nearby players and collect popup hits
	local damageHits = {}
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
			local falloff = math.clamp(1 - (dist / cfg.DAMAGE_RADIUS), 0.18, 1)
			local damage = math.floor(cfg.MAX_DAMAGE * falloff + 0.5)
			humanoid:TakeDamage(damage)

			local pushDir = if dist > 0.1 then delta.Unit else Vector3.new(0, 1, 0)
			local launch = (pushDir + Vector3.new(0, 0.72, 0)).Unit * (cfg.MAX_KNOCKBACK * falloff)
			hrp.AssemblyLinearVelocity = Vector3.new(
				hrp.AssemblyLinearVelocity.X * 0.22 + launch.X,
				math.max(hrp.AssemblyLinearVelocity.Y * 0.18, 0) + launch.Y,
				0
			)

			table.insert(damageHits, {
				pos = hrp.Position + Vector3.new(0, 3.2, 0),
				amount = damage,
				userId = player.UserId,
			})
		end
	end

	-- Tell clients to render big juicy cartoon explosion FX + damage popups + camera shake!
	if explosionFXRemote then
		explosionFXRemote:FireAllClients(explosionPos, cfg.BLAST_RADIUS, shooter and shooter.UserId or 0, damageHits)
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
	WeaponService.updateAim(player, dir2D)

	local speed = cfg.MIN_SPEED + (cfg.MAX_SPEED - cfg.MIN_SPEED) * clampedPower
	local pos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z) + Vector3.new(dir2D.X, dir2D.Y, 0) * 4.4
	local vel = Vector3.new(dir2D.X * speed, dir2D.Y * speed, 0)
	local windAccel = if Config.WIND.ENABLED then (ReplicatedStorage:GetAttribute("Wind") or 0) else 0

	activeRocketId += 1
	local myRocketId = activeRocketId
	local rocket = createRocketModel(pos, vel)

	-- Notify clients so camera smoothly follows the rocket in flight!
	if rocketStateRemote then
		rocketStateRemote:FireAllClients("launch", myRocketId, pos, rocket)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, rocket }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local selfHitEnabled = false
	local elapsed = 0
	local conn: RBXScriptConnection? = nil
	local function stop(finalPos: Vector3)
		if conn then
			conn:Disconnect()
			conn = nil
		end
		-- Let smoke linger smoothly for 1.5s before removing rocket model
		for _, desc in rocket:GetDescendants() do
			if desc:IsA("ParticleEmitter") or desc:IsA("PointLight") then
				desc.Enabled = false
			elseif desc:IsA("BasePart") then
				desc.Transparency = 1
			end
		end
		if rocketStateRemote then
			rocketStateRemote:FireAllClients("explode", myRocketId, finalPos)
		end
		task.delay(1.8, function()
			if rocket.Parent then
				rocket:Destroy()
			end
		end)
	end

	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		-- Only enable self-hit once the rocket has cleared the shooter (no invisible head-clips!)
		if not selfHitEnabled and elapsed > 0.55 then
			local curHrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not curHrp or (pos - curHrp.Position).Magnitude > 7.5 then
				selfHitEnabled = true
				rayParams.FilterDescendantsInstances = { rocket }
			end
		end

		vel = Vector3.new(vel.X + windAccel * dt, vel.Y - cfg.GRAVITY * dt, 0)
		local step = vel * dt
		local hit = workspace:Raycast(pos, step, rayParams)
		if hit then
			local hitPos = hit.Position
			print("[BoomSquad] Rocket hit:", hit.Instance:GetFullName(), hitPos)
			stop(hitPos)
			detonate(hitPos, player)
			return
		end

		pos += step
		local angle = math.atan2(vel.Y, vel.X)
		rocket:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, angle))

		if pos.Y <= Config.WATER_TOP_Y or math.abs(pos.X) > 220 or elapsed >= cfg.MAX_LIFETIME then
			stop(pos)
			detonate(pos, player)
		end
	end)
end

Players.PlayerRemoving:Connect(function(player)
	lastFireTime[player.UserId] = nil
end)

return WeaponService
