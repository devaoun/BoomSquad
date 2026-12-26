local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local TerrainService = require(script.Parent.TerrainService)

local WeaponService = {}

local lastFireTime: { [number]: number } = {}
local lastWarpTime: { [number]: number } = {}
local equippedWeapon: { [number]: string } = {}
local terrainQueryParams = RaycastParams.new()
terrainQueryParams.FilterType = Enum.RaycastFilterType.Include
terrainQueryParams.FilterDescendantsInstances = { workspace.Terrain }
terrainQueryParams.IgnoreWater = true
terrainQueryParams.RespectCanCollide = true
local explosionFXRemote: RemoteEvent? = nil
local feedbackFXRemote: RemoteEvent? = nil
local rocketStateRemote: RemoteEvent? = nil
local activeProjectileId = 0

local validWeapons: { [string]: boolean } = {}
for _, w in Config.WEAPONS do
	validWeapons[w] = true
end

function WeaponService.init(fxRemote: RemoteEvent, fbRemote: RemoteEvent, stateRemote: RemoteEvent)
	explosionFXRemote = fxRemote
	feedbackFXRemote = fbRemote
	rocketStateRemote = stateRemote
end

function WeaponService.getEquipped(player: Player): string
	return equippedWeapon[player.UserId] or "Bazooka"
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

-- Attach visible cartoon weapon model matching player's currently equipped weapon & weapon skin!
function WeaponService.attachWeapon(character: Model, weaponName: string?, skinDef: any?)
	local existing = character:FindFirstChild("BoomWeapon")
	if existing then
		existing:Destroy()
	end
	local hrp = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not hrp or not character.Parent then
		return
	end

	local wName = weaponName or "Bazooka"
	local offsetY = Config.MOVEMENT.BAZOOKA_OFFSET_Y
	local applyTint = skinDef and (skinDef.WeaponType == "All" or skinDef.WeaponType == wName)
	local primaryCol = if applyTint and skinDef.Primary then skinDef.Primary else nil
	local accentCol = if applyTint and skinDef.Accent then skinDef.Accent else nil
	local accentMat = if applyTint and skinDef.Material == "Neon" then Enum.Material.Neon
		elseif applyTint and skinDef.Material == "Metal" then Enum.Material.Metal
		else Enum.Material.SmoothPlastic

	local model = Instance.new("Model")
	model.Name = "BoomWeapon"
	model:SetAttribute("WeaponName", wName)
	model.Parent = character

	local pivot = makePart(model, "Pivot", Vector3.new(0.4, 0.4, 0.4), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	pivot.Transparency = 1
	pivot.CFrame = hrp.CFrame * CFrame.new(0, offsetY, 1.05)
	model.PrimaryPart = pivot

	local motor = Instance.new("Motor6D")
	motor.Name = "AimMotor"
	motor.Part0 = hrp
	motor.Part1 = pivot
	motor.C0 = CFrame.new(0, offsetY, 1.05)
	motor.C1 = CFrame.new()
	motor.Parent = pivot

	if wName == "Bazooka" then
		weldTo(pivot, makePart(model, "Barrel", Vector3.new(4.6, 1.05, 1.05), primaryCol or Color3.fromRGB(82, 114, 58), if applyTint and skinDef.Material == "Metal" then Enum.Material.Metal else Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(1.1, 0, 0))
		weldTo(pivot, makePart(model, "Stripe", Vector3.new(0.65, 1.16, 1.16), accentCol or Color3.fromRGB(250, 210, 48), accentMat, Enum.PartType.Cylinder), CFrame.new(2.3, 0, 0))
		weldTo(pivot, makePart(model, "Muzzle", Vector3.new(0.7, 1.48, 1.48), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(3.35, 0, 0))
		weldTo(pivot, makePart(model, "Rear", Vector3.new(0.55, 1.3, 1.3), Color3.fromRGB(48, 52, 58), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(-1.15, 0, 0))
		weldTo(pivot, makePart(model, "RearGrip", Vector3.new(0.45, 0.95, 0.45), Color3.fromRGB(42, 46, 52), Enum.Material.SmoothPlastic), CFrame.new(0.2, -0.78, 0) * CFrame.Angles(0, 0, math.rad(-14)))
		weldTo(pivot, makePart(model, "FrontGrip", Vector3.new(0.4, 0.85, 0.42), Color3.fromRGB(42, 46, 52), Enum.Material.SmoothPlastic), CFrame.new(2.05, -0.72, 0) * CFrame.Angles(0, 0, math.rad(12)))
		weldTo(pivot, makePart(model, "RocketTip", Vector3.new(0.95, 0.72, 0.72), accentCol or Color3.fromRGB(232, 56, 48), if applyTint and skinDef.Material == "Neon" then Enum.Material.Neon else Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(3.65, 0, 0))
		weldTo(pivot, makePart(model, "Sight", Vector3.new(1.2, 0.45, 0.45), Color3.fromRGB(44, 48, 54), Enum.Material.Metal), CFrame.new(0.9, 0.72, 0))
	elseif wName == "Grenade" then
		weldTo(pivot, makePart(model, "Body", Vector3.new(1.45, 1.75, 1.45), primaryCol or Color3.fromRGB(78, 128, 62), if applyTint and skinDef.Material == "Metal" then Enum.Material.Metal else Enum.Material.SmoothPlastic, Enum.PartType.Ball), CFrame.new(0, 0, 0))
		weldTo(pivot, makePart(model, "Band", Vector3.new(1.52, 0.4, 1.52), accentCol or Color3.fromRGB(250, 210, 48), accentMat, Enum.PartType.Cylinder), CFrame.Angles(0, 0, math.rad(90)))
		weldTo(pivot, makePart(model, "Pin", Vector3.new(0.42, 0.42, 0.42), Color3.fromRGB(235, 58, 48), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(0, 1.0, 0))
	elseif wName == "Bat" then
		-- Knob starts right at pivot (0,0,0) so the bat pivots cleanly from the player's hands!
		weldTo(pivot, makePart(model, "Knob", Vector3.new(0.24, 0.66, 0.66), Color3.fromRGB(40, 30, 24), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0.05, 0, 0))
		weldTo(pivot, makePart(model, "Handle", Vector3.new(1.5, 0.44, 0.44), Color3.fromRGB(58, 42, 34), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0.82, 0, 0))
		weldTo(pivot, makePart(model, "Club", Vector3.new(3.5, 0.96, 0.96), primaryCol or Color3.fromRGB(224, 174, 88), if applyTint and skinDef.Material == "Metal" then Enum.Material.Metal else Enum.Material.Wood, Enum.PartType.Cylinder), CFrame.new(3.05, 0, 0))
		weldTo(pivot, makePart(model, "Tip", Vector3.new(0.62, 1.02, 1.02), accentCol or Color3.fromRGB(235, 62, 52), accentMat, Enum.PartType.Cylinder), CFrame.new(4.65, 0, 0))
	elseif wName == "Grapple" then
		weldTo(pivot, makePart(model, "Body", Vector3.new(1.65, 0.65, 0.62), primaryCol or Color3.fromRGB(58, 72, 86), Enum.Material.Metal), CFrame.new(0.55, 0, 0))
		weldTo(pivot, makePart(model, "Spool", Vector3.new(0.75, 0.72, 0.72), Color3.fromRGB(235, 198, 92), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder), CFrame.new(0.3, 0.25, 0) * CFrame.Angles(0, math.rad(90), 0))
		weldTo(pivot, makePart(model, "HookHead", Vector3.new(0.68, 0.92, 0.26), accentCol or Color3.fromRGB(84, 214, 186), Enum.Material.Neon), CFrame.new(1.55, 0, 0) * CFrame.Angles(0, 0, math.rad(45)))
		weldTo(pivot, makePart(model, "Grip", Vector3.new(0.38, 0.78, 0.4), Color3.fromRGB(36, 40, 48), Enum.Material.SmoothPlastic), CFrame.new(0.1, -0.52, 0) * CFrame.Angles(0, 0, math.rad(-14)))
	elseif wName == "JetBooster" then
		weldTo(pivot, makePart(model, "TankL", Vector3.new(0.72, 1.95, 0.72), primaryCol or Color3.fromRGB(218, 226, 238), Enum.Material.Metal), CFrame.new(-0.32, 0.1, -0.42))
		weldTo(pivot, makePart(model, "TankR", Vector3.new(0.72, 1.95, 0.72), primaryCol or Color3.fromRGB(218, 226, 238), Enum.Material.Metal), CFrame.new(-0.32, 0.1, 0.42))
		weldTo(pivot, makePart(model, "Band", Vector3.new(0.84, 0.42, 1.56), accentCol or Color3.fromRGB(64, 178, 255), accentMat), CFrame.new(-0.32, 0.52, 0))
		weldTo(pivot, makePart(model, "NozzleL", Vector3.new(0.54, 0.48, 0.54), Color3.fromRGB(52, 56, 66), Enum.Material.Metal), CFrame.new(-0.32, -0.95, -0.42))
		weldTo(pivot, makePart(model, "NozzleR", Vector3.new(0.54, 0.48, 0.54), Color3.fromRGB(52, 56, 66), Enum.Material.Metal), CFrame.new(-0.32, -0.95, 0.42))
	elseif wName == "WarpPad" then
		weldTo(pivot, makePart(model, "Remote", Vector3.new(1.15, 0.42, 0.78), primaryCol or Color3.fromRGB(48, 42, 72), Enum.Material.Metal), CFrame.new(0.85, 0, 0))
		weldTo(pivot, makePart(model, "Core", Vector3.new(0.62, 0.56, 0.62), accentCol or Color3.fromRGB(178, 128, 255), Enum.Material.Neon, Enum.PartType.Ball), CFrame.new(1.05, 0.28, 0))
		weldTo(pivot, makePart(model, "Antenna", Vector3.new(0.14, 0.72, 0.14), Color3.fromRGB(220, 228, 240), Enum.Material.Metal), CFrame.new(0.45, 0.52, 0))
	end
	print(string.format("[BoomSquad] Weapon attached: %s (%d parts)", wName, #model:GetChildren()))
end

function WeaponService.selectWeapon(player: Player, weaponName: string, skinDef: any?)
	if typeof(weaponName) ~= "string" or not validWeapons[weaponName] then
		return
	end
	equippedWeapon[player.UserId] = weaponName
	player:SetAttribute("Weapon", weaponName)
	if player:GetAttribute("GameState") == "Match" and player.Character then
		WeaponService.attachWeapon(player.Character, weaponName, skinDef)
	end
end

-- Update character's weapon rotation in world 2.5D XY plane (never flips when Avatar turns!)
function WeaponService.updateAim(player: Player, aimDir: Vector2)
	if typeof(aimDir) ~= "Vector2" or aimDir.Magnitude < 0.01 then
		return
	end
	if aimDir.X ~= aimDir.X or aimDir.Y ~= aimDir.Y then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local model = char and char:FindFirstChild("BoomWeapon")
	local pivot = model and model:FindFirstChild("Pivot")
	local motor = pivot and pivot:FindFirstChild("AimMotor") :: Motor6D?
	if motor and hrp then
		local dir = aimDir.Unit
		local wName = model:GetAttribute("WeaponName") or "Bazooka"
		local sign = if dir.X >= 0 then 1 else -1
		local angle = math.atan2(dir.Y, dir.X)
		local worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z + 1.05)

		if wName == "Grenade" then
			local holdAng = if sign >= 0 then math.rad(118) else math.rad(62)
			worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.4, Config.PLANE_Z + 1.05) + Vector3.new(math.cos(holdAng), math.sin(holdAng), 0) * 2.15
			angle = if sign >= 0 then math.rad(18) else math.rad(-18)
		elseif wName == "Bat" then
			worldPos = Vector3.new(hrp.Position.X + sign * 0.25, hrp.Position.Y + 0.72, Config.PLANE_Z + 1.05)
			angle = if sign >= 0 then math.rad(118) else math.rad(62)
		elseif wName == "JetBooster" then
			worldPos = Vector3.new(hrp.Position.X - sign * 0.95, hrp.Position.Y + 0.65, Config.PLANE_Z + 0.2)
			angle = if sign >= 0 then math.rad(-14) else math.rad(14)
		elseif wName == "WarpPad" then
			worldPos = Vector3.new(hrp.Position.X + sign * 0.65, hrp.Position.Y + 0.35, Config.PLANE_Z + 1.0)
			angle = if sign >= 0 then math.rad(12) else math.rad(-12)
		end

		local targetWorld = CFrame.new(worldPos) * CFrame.Angles(0, 0, angle)
		motor.C0 = hrp.CFrame:ToObjectSpace(targetWorld)
		motor.C1 = CFrame.new()
	end
end

local function createRocketModel(position: Vector3, velocity: Vector3): Model
	local rocket = Instance.new("Model")
	rocket.Name = "BazookaRocket"
	rocket.Parent = workspace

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

	local function addPiece(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType, offset: CFrame): Part
		local p = makePart(rocket, name, size, color, material, shape)
		weldTo(body, p, offset)
		return p
	end

	addPiece("Band", Vector3.new(0.75, 1.22, 1.22), Color3.fromRGB(228, 48, 44), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, CFrame.new(0.25, 0, 0))
	addPiece("Nose", Vector3.new(1.55, 1.16, 1.16), Color3.fromRGB(235, 52, 42), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(1.4, 0, 0))
	addPiece("NoseTip", Vector3.new(0.75, 0.56, 0.56), Color3.fromRGB(255, 224, 92), Enum.Material.Neon, Enum.PartType.Ball, CFrame.new(2.05, 0, 0))

	local finColor = Color3.fromRGB(215, 42, 40)
	addPiece("FinTop", Vector3.new(1.15, 1.15, 0.22), finColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, CFrame.new(-1.15, 0.72, 0) * CFrame.Angles(0, 0, math.rad(-22)))
	addPiece("FinBot", Vector3.new(1.15, 1.15, 0.22), finColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, CFrame.new(-1.15, -0.72, 0) * CFrame.Angles(0, 0, math.rad(22)))
	addPiece("FinFront", Vector3.new(1.15, 0.22, 1.15), finColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, CFrame.new(-1.15, 0, 0.72) * CFrame.Angles(0, math.rad(22), 0))
	addPiece("FinBack", Vector3.new(1.15, 0.22, 1.15), finColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, CFrame.new(-1.15, 0, -0.72) * CFrame.Angles(0, math.rad(-22), 0))

	local nozzle = addPiece("Nozzle", Vector3.new(0.65, 0.85, 0.85), Color3.fromRGB(255, 185, 45), Enum.Material.Neon, Enum.PartType.Ball, CFrame.new(-1.62, 0, 0))
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 175, 60)
	light.Brightness = 3.5
	light.Range = 18
	light.Parent = nozzle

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
		NumberSequenceKeypoint.new(1, 4.6),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.65, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(1.15, 1.75)
	smoke.Rate = 56
	smoke.Speed = NumberRange.new(2, 6)
	smoke.SpreadAngle = Vector2.new(24, 24)
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.EmissionDirection = Enum.NormalId.Left
	smoke.Drag = 2.5
	smoke.Acceleration = Vector3.new((ReplicatedStorage:GetAttribute("Wind") or 0) * 0.45, 2.5, 0)
	smoke.Parent = smokeAtt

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
	flame.Rate = 62
	flame.Speed = NumberRange.new(6, 12)
	flame.SpreadAngle = Vector2.new(14, 14)
	flame.EmissionDirection = Enum.NormalId.Left
	flame.Parent = smokeAtt

	rocket:PivotTo(CFrame.new(position) * CFrame.Angles(0, 0, math.atan2(velocity.Y, velocity.X)))
	return rocket
end

local function createGrenadeModel(position: Vector3): (Model, TextLabel, Part)
	local grenade = Instance.new("Model")
	grenade.Name = "BoomGrenade"
	grenade.Parent = workspace

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(1.85, 2.15, 1.85)
	body.Color = Color3.fromRGB(72, 134, 62)
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Parent = grenade
	grenade.PrimaryPart = body

	local band = makePart(grenade, "Band", Vector3.new(0.45, 1.98, 1.98), Color3.fromRGB(250, 210, 48), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	weldTo(body, band, CFrame.Angles(0, 0, math.rad(90)))

	local beacon = makePart(grenade, "Beacon", Vector3.new(0.65, 0.65, 0.65), Color3.fromRGB(255, 62, 52), Enum.Material.Neon, Enum.PartType.Ball)
	weldTo(body, beacon, CFrame.new(0, 1.2, 0))

	local bGui = Instance.new("BillboardGui")
	bGui.Size = UDim2.new(0, 76, 0, 48)
	bGui.StudsOffset = Vector3.new(0, 2.7, 0)
	bGui.AlwaysOnTop = true
	bGui.Parent = body

	local timerLabel = Instance.new("TextLabel")
	timerLabel.Size = UDim2.new(1, 0, 1, 0)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Font = Enum.Font.SourceSansBold
	timerLabel.TextSize = 36
	timerLabel.TextColor3 = Color3.fromRGB(255, 240, 96)
	timerLabel.TextStrokeColor3 = Color3.fromRGB(10, 10, 14)
	timerLabel.TextStrokeTransparency = 0
	timerLabel.Text = "3"
	timerLabel.Parent = bGui

	grenade:PivotTo(CFrame.new(position))
	return grenade, timerLabel, beacon
end

local function detonate(hitPos: Vector3, cfg: any, shooter: Player?, isWater: boolean)
	local explosionPos = Vector3.new(hitPos.X, hitPos.Y, Config.PLANE_Z)
	local damageHits = {}

	if not isWater then
		TerrainService.carveCrater(explosionPos, cfg.BLAST_RADIUS, cfg.SCORCH_THICKNESS)
	end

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
			if not isWater then
				humanoid:TakeDamage(damage)
			end
			local pushDir = if dist > 0.1 then delta.Unit else Vector3.new(0, 1, 0)
			local launch = (pushDir + Vector3.new(0, 0.72, 0)).Unit * (cfg.MAX_KNOCKBACK * falloff)
			hrp.AssemblyLinearVelocity = Vector3.new(
				hrp.AssemblyLinearVelocity.X * 0.22 + launch.X,
				math.max(hrp.AssemblyLinearVelocity.Y * 0.18, 0) + launch.Y,
				0
			)
			if not isWater then
				table.insert(damageHits, {
					pos = hrp.Position + Vector3.new(0, 3.2, 0),
					amount = damage,
					userId = player.UserId,
				})
			end
		end
	end

	if explosionFXRemote then
		explosionFXRemote:FireAllClients(explosionPos, cfg.BLAST_RADIUS, shooter and shooter.UserId or 0, damageHits, isWater)
	end
end

local function fadeProjectile(proj: Model, id: number, finalPos: Vector3)
	for _, desc in proj:GetDescendants() do
		if desc:IsA("ParticleEmitter") or desc:IsA("PointLight") or desc:IsA("BillboardGui") then
			desc.Enabled = false
		elseif desc:IsA("BasePart") then
			desc.Transparency = 1
		end
	end
	if rocketStateRemote then
		rocketStateRemote:FireAllClients("explode", id, finalPos)
	end
	task.delay(1.8, function()
		if proj.Parent then
			proj:Destroy()
		end
	end)
end

local function fireBazooka(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.BAZOOKA
	local speed = cfg.MIN_SPEED + (cfg.MAX_SPEED - cfg.MIN_SPEED) * clampedPower
	local muzzlePos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z) + Vector3.new(dir2D.X, dir2D.Y, 0) * 4.4
	local vel = Vector3.new(dir2D.X * speed, dir2D.Y * speed, 0)
	local windAccel = if Config.WIND.ENABLED then (ReplicatedStorage:GetAttribute("Wind") or 0) else 0

	activeProjectileId += 1
	local myId = activeProjectileId
	local rocket = createRocketModel(muzzlePos, vel)

	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("backblast", muzzlePos, Vector3.new(dir2D.X, dir2D.Y, 0))
	end
	if rocketStateRemote then
		rocketStateRemote:FireAllClients("launch", myId, muzzlePos, rocket)
	end

	-- Swept Spherecast prevents tunneling through thin grass lips & torsos (per roblox-physics)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, rocket }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local pos = muzzlePos
	local selfHitEnabled = false
	local elapsed = 0
	local conn: RBXScriptConnection? = nil

	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if not selfHitEnabled and elapsed > 0.55 then
			local curHrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not curHrp or (pos - curHrp.Position).Magnitude > 7.5 then
				selfHitEnabled = true
				rayParams.FilterDescendantsInstances = { rocket }
			end
		end

		vel = Vector3.new(vel.X + windAccel * dt, vel.Y - cfg.GRAVITY * dt, 0)
		local step = vel * dt
		local hit = workspace:Spherecast(pos, cfg.PROJECTILE_RADIUS, step, rayParams)
		if hit then
			if conn then conn:Disconnect() end
			fadeProjectile(rocket, myId, hit.Position)
			detonate(hit.Position, cfg, player, false)
			return
		end

		pos += step
		rocket:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, math.atan2(vel.Y, vel.X)))

		if pos.Y <= Config.WATER_TOP_Y then
			if conn then conn:Disconnect() end
			local wp = Vector3.new(pos.X, Config.WATER_TOP_Y, Config.PLANE_Z)
			fadeProjectile(rocket, myId, wp)
			detonate(wp, cfg, player, true)
		elseif math.abs(pos.X) > 220 or elapsed >= cfg.MAX_LIFETIME then
			if conn then conn:Disconnect() end
			fadeProjectile(rocket, myId, pos)
			detonate(pos, cfg, player, false)
		end
	end)
end

local function fireGrenade(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.GRENADE
	local speed = cfg.MIN_SPEED + (cfg.MAX_SPEED - cfg.MIN_SPEED) * clampedPower
	local startPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.8, Config.PLANE_Z) + Vector3.new(dir2D.X, dir2D.Y, 0) * 3.6
	local vel = Vector3.new(dir2D.X * speed, dir2D.Y * speed, 0)

	activeProjectileId += 1
	local myId = activeProjectileId
	local grenade, timerLabel, beacon = createGrenadeModel(startPos)

	if rocketStateRemote then
		rocketStateRemote:FireAllClients("launch", myId, startPos, grenade)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, grenade }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local pos = startPos
	local spin = 0
	local elapsed = 0
	local settled = false
	local lastBounceTime = 0
	local conn: RBXScriptConnection? = nil

	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		local remaining = math.max(0, cfg.FUSE_SECONDS - elapsed)
		timerLabel.Text = tostring(math.max(1, math.ceil(remaining)))
		local blink = math.sin(elapsed * (8 + (cfg.FUSE_SECONDS - remaining) * 10)) > 0
		beacon.Color = if blink then Color3.fromRGB(255, 240, 110) else Color3.fromRGB(240, 46, 38)
		timerLabel.TextColor3 = if remaining < 1.1 then Color3.fromRGB(255, 92, 68) else Color3.fromRGB(255, 240, 96)

		if remaining <= 0 then
			if conn then conn:Disconnect() end
			fadeProjectile(grenade, myId, pos)
			detonate(pos, cfg, player, false)
			return
		end

		if not settled then
			vel = Vector3.new(vel.X, vel.Y - cfg.GRAVITY * dt, 0)
			local step = vel * dt
			local hit = workspace:Spherecast(pos, cfg.PROJECTILE_RADIUS, step, rayParams)
			if hit then
				local n = Vector3.new(hit.Normal.X, hit.Normal.Y, 0)
				if n.Magnitude > 0.01 then
					n = n.Unit
					local dot = vel:Dot(n)
					if dot < 0 then
						local reflected = vel - 2 * dot * n
						local tangent = Vector3.new(-n.Y, n.X, 0)
						local vt = reflected:Dot(tangent) * cfg.BOUNCE_FRICTION
						local vn = math.max(0, reflected:Dot(n)) * cfg.BOUNCE_RESTITUTION
						pos = Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z) + n * (cfg.PROJECTILE_RADIUS + 0.08)

						-- Classic Worms "sitter": stops dead once vertical bounce & slide die out
						if vn < cfg.SETTLE_VN and math.abs(vt) < cfg.SETTLE_VT then
							vel = Vector3.zero
							settled = true
						elseif vn < cfg.SETTLE_VN and n.Y > 0.45 then
							-- Small gentle slide along grass instead of endless rubber bouncing
							vel = tangent * vt
							if math.abs(vt) < cfg.SETTLE_VT then
								vel = Vector3.zero
								settled = true
							end
						else
							vel = tangent * vt + n * vn
							if os.clock() - lastBounceTime > 0.16 and vn > 12 then
								lastBounceTime = os.clock()
								if feedbackFXRemote then
									feedbackFXRemote:FireAllClients("bounce", pos)
								end
							end
						end
					end
				end
			else
				pos += step
			end

			spin += vel.X * dt * 0.22
			grenade:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, spin))
		end

		if pos.Y <= Config.WATER_TOP_Y then
			if conn then conn:Disconnect() end
			local wp = Vector3.new(pos.X, Config.WATER_TOP_Y, Config.PLANE_Z)
			fadeProjectile(grenade, myId, wp)
			detonate(wp, cfg, player, true)
		end
	end)
end

local function swingBat(player: Player, char: Model, hrp: BasePart, dir2D: Vector2)
	local cfg = Config.BAT
	local aim = Vector3.new(dir2D.X, math.max(-0.2, dir2D.Y), 0).Unit
	local center0 = Vector3.new(hrp.Position.X, hrp.Position.Y, Config.PLANE_Z) + aim * (cfg.RANGE * 0.55)

	-- Start wind-up animation immediately on all clients
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("bat_swing", center0, aim)
	end

	-- Apply hit check right on the crack/contact frame (driven by Config.BAT.WINDUP!)
	task.delay(cfg.WINDUP, function()
		if not char.Parent or not hrp.Parent then
			return
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return
		end
		local center = Vector3.new(hrp.Position.X, hrp.Position.Y, Config.PLANE_Z) + aim * (cfg.RANGE * 0.55)

		-- Overlap check deduplicated by Model (per roblox-physics)
		local overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Exclude
		overlapParams.FilterDescendantsInstances = { char }
		overlapParams.MaxParts = 48

		local seen: { [Model]: boolean } = {}
		local damageHits = {}
		for _, part in workspace:GetPartBoundsInBox(CFrame.new(center), Vector3.new(cfg.RANGE, 7.5, 10), overlapParams) do
			local model = part:FindFirstAncestorOfClass("Model")
			if model and not seen[model] then
				seen[model] = true
				local humanoid = model:FindFirstChildOfClass("Humanoid")
				local targetHrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
				if humanoid and targetHrp and humanoid.Health > 0 then
					humanoid:TakeDamage(cfg.DAMAGE)
					local launchDir = Vector3.new(aim.X, math.max(cfg.UP_BIAS, aim.Y + 0.35), 0).Unit
					targetHrp.AssemblyLinearVelocity = launchDir * cfg.KNOCKBACK_SPEED
					local targetPlayer = Players:GetPlayerFromCharacter(model)
					table.insert(damageHits, {
						pos = targetHrp.Position + Vector3.new(0, 3.4, 0),
						amount = cfg.DAMAGE,
						label = "โฮมรัน!",
						userId = targetPlayer and targetPlayer.UserId or 0,
					})
				end
			end
		end

		if #damageHits > 0 and feedbackFXRemote then
			feedbackFXRemote:FireAllClients("bat_hit", center, damageHits)
		end
	end)
end

function WeaponService.fire(player: Player, aimDir: Vector2, power: number)
	if player:GetAttribute("GameState") ~= "Match" then
		return
	end
	if typeof(aimDir) ~= "Vector2" or typeof(power) ~= "number" then
		return
	end
	if aimDir.Magnitude < 0.01 or aimDir.X ~= aimDir.X or aimDir.Y ~= aimDir.Y then
		return
	end
	if power ~= power then
		return
	end

	local wName = WeaponService.getEquipped(player)
	local cfg = if wName == "Grenade" then Config.GRENADE elseif wName == "Bat" then Config.BAT else Config.BAZOOKA
	local now = os.clock()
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

	local dir2D = aimDir.Unit
	WeaponService.updateAim(player, dir2D)

	if wName == "Bat" then
		swingBat(player, char, hrp, dir2D)
	elseif wName == "Grenade" then
		fireGrenade(player, char, hrp, dir2D, math.clamp(power, Config.GRENADE.MIN_POWER, 1))
	else
		fireBazooka(player, char, hrp, dir2D, math.clamp(power, Config.BAZOOKA.MIN_POWER, 1))
	end
end

-- Terrain voxel clearance check so WarpPad never teleports players inside solid rock/dirt
local function isTerrainSpotClear(worldPos: Vector3): boolean
	local voxelSize = 4
	local minV = Vector3.new(
		math.floor((worldPos.X - 2) / voxelSize) * voxelSize,
		math.floor((worldPos.Y - 2) / voxelSize) * voxelSize,
		math.floor((Config.PLANE_Z - 2) / voxelSize) * voxelSize
	)
	local maxV = minV + Vector3.new(voxelSize * 2, voxelSize * 2, voxelSize * 2)
	local region = Region3.new(minV, maxV):ExpandToGrid(voxelSize)
	local ok, mats, occs = pcall(function()
		return workspace.Terrain:ReadVoxels(region, voxelSize)
	end)
	if not ok then
		return false
	end
	local size = mats.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				if mats[x][y][z] ~= Enum.Material.Air and mats[x][y][z] ~= Enum.Material.Water and occs[x][y][z] > 0.35 then
					return false
				end
			end
		end
	end
	return true
end

function WeaponService.useUtility(player: Player, action: string, payload: any)
	if player:GetAttribute("GameState") ~= "Match" or typeof(action) ~= "string" then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hrp or not humanoid or humanoid.Health <= 0 then
		return
	end

	local wName = WeaponService.getEquipped(player)
	if action == "grapple_fire" and wName == "Grapple" then
		if typeof(payload) ~= "Vector2" or payload.Magnitude < 0.01 or payload.X ~= payload.X or payload.Y ~= payload.Y then
			return
		end
		local dir = payload.Unit
		local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z)
		local hit = workspace:Raycast(origin, Vector3.new(dir.X, dir.Y, 0) * Config.GRAPPLE.MAX_RANGE, terrainQueryParams)
		if hit and feedbackFXRemote then
			local hookPos = Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z)
			feedbackFXRemote:FireAllClients("grapple_attach", player.UserId, hookPos)
		elseif feedbackFXRemote then
			feedbackFXRemote:FireClient(player, "grapple_miss", origin + Vector3.new(dir.X, dir.Y, 0) * 14)
		end
	elseif action == "grapple_release" then
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("grapple_release", player.UserId)
		end
	elseif action == "jet_state" then
		local active = (payload == true and wName == "JetBooster")
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("jet_state", player.UserId, active)
		end
	elseif action == "warp" and wName == "WarpPad" then
		local now = os.clock()
		if now - (lastWarpTime[player.UserId] or 0) < Config.WARPPAD.COOLDOWN then
			return
		end
		if typeof(payload) ~= "Vector2" or payload.X ~= payload.X or payload.Y ~= payload.Y then
			return
		end
		local target = Vector3.new(payload.X, payload.Y, Config.PLANE_Z)
		if math.abs(target.X) > Config.WARPPAD.MAX_X or target.Y <= Config.WATER_TOP_Y + 3 or target.Y > Config.WARPPAD.MAX_Y then
			return
		end
		if not isTerrainSpotClear(target) then
			if feedbackFXRemote then
				feedbackFXRemote:FireClient(player, "warp_blocked", target)
			end
			return
		end
		lastWarpTime[player.UserId] = now
		local oldPos = hrp.Position
		hrp.CFrame = CFrame.new(target) * hrp.CFrame.Rotation
		hrp.AssemblyLinearVelocity = Vector3.zero
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("warp_fx", oldPos, target)
		end
	end
end

Players.PlayerRemoving:Connect(function(player)
	lastFireTime[player.UserId] = nil
	lastWarpTime[player.UserId] = nil
	equippedWeapon[player.UserId] = nil
end)

return WeaponService
