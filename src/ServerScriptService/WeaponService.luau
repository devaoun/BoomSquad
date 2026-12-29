local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MapRegistry = require(ReplicatedStorage.Shared.MapRegistry)
local ProjectilePhysics = require(ReplicatedStorage.Shared.ProjectilePhysics)
local UltimateTargeting = require(ReplicatedStorage.Shared.UltimateTargeting)
local WeaponModels = require(ReplicatedStorage.Shared.WeaponModels)
local WeaponMeshData = require(ReplicatedStorage.Shared.WeaponMeshData)
local SkinRuntime = require(ReplicatedStorage.Shared.Skins.SkinRuntime)
local TerrainService = require(script.Parent.TerrainService)

local WeaponService = {}

local lastFireTime: { [number]: number } = {}
local lastWarpTime: { [number]: number } = {}
local equippedWeapon: { [number]: string } = {}
local terrainQueryParams = RaycastParams.new()
terrainQueryParams.FilterType = Enum.RaycastFilterType.Include
terrainQueryParams.FilterDescendantsInstances = { TerrainService.getIslandFolder() }
terrainQueryParams.IgnoreWater = true
terrainQueryParams.RespectCanCollide = true

-- Terrain-only probe shared with UltimateTargeting so client previews and server plans
-- use the same surface heights. Projectile collision still resolves against the full world.
local function ultimateProbe(from: Vector3, delta: Vector3, radius: number): Vector3?
	if radius > 0.05 then
		local hit = workspace:Spherecast(from, radius, delta, terrainQueryParams)
		return if hit then hit.Position else nil
	end
	local hit = workspace:Raycast(from, delta, terrainQueryParams)
	return if hit then hit.Position else nil
end

-- Resolves localized waterZones (e.g. central trench at Y=0), global ocean (Y=-22), or dry abyss (Y=-48).
local function checkBottomOrWater(pos: Vector3): (boolean, number, boolean)
	local mapDef = TerrainService.getCurrentMap()
	local waterY = MapRegistry.getWaterSurfaceYAt(mapDef, pos.X)
	if waterY ~= nil then
		local wz = MapRegistry.getWaterZoneAt(mapDef, pos.X)
		if wz then
			if pos.Y <= wz.topY and pos.Y >= wz.bottomY - 2.5 then
				return true, wz.topY, true
			end
			if pos.Y <= -48 then
				return true, -48, false
			end
			return false, wz.topY, false
		end
		if pos.Y <= waterY then
			return true, waterY, true
		end
		return false, waterY, false
	end
	if pos.Y <= -48 then
		return true, -48, false
	end
	return false, -48, false
end

local explosionFXRemote: RemoteEvent? = nil
local feedbackFXRemote: RemoteEvent? = nil
local rocketStateRemote: RemoteEvent? = nil
local explosionHook: ((Vector3, number, string?) -> ())? = nil
local placeMineHook: ((Vector3, number?, any?) -> ())? = nil
local getSkinFn: ((Player) -> any)? = nil
local killHook: ((Model, Player?, Vector3, string) -> ())? = nil
local activeProjectileId = 0
local activeControllables: { [number]: { kind: string, detonate: () -> (), steer: ((Vector2) -> ())? } } = {}

type BurningCrater = {
	center: Vector3,
	radius: number,
	rimPoints: { Vector3 },
	expiresAt: number,
	dps: number,
	statusDuration: number,
	statusDps: number,
	shooter: Player?,
}

type BurnState = {
	expiresAt: number,
	dps: number,
	shooter: Player?,
}

type FreezeState = {
	lastHealth: number,
	healthConn: RBXScriptConnection?,
	ancestryConn: RBXScriptConnection?,
}

local activeBurningCraters: { BurningCrater } = {}
local activeBurns: { [Model]: BurnState } = {}
local activeFreezes: { [Model]: FreezeState } = {}
local burnLoopStarted = false
local burnTickAccum = 0

local function clearBurnVisualState(model: Model)
	activeBurns[model] = nil
	if model.Parent then
		model:SetAttribute("IsBurning", false)
		model:SetAttribute("BurnTimeLeft", 0)
	end
end

local function applyBurnStatus(model: Model, duration: number?, dps: number?, shooter: Player?)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not hrp or hum.Health <= 0 then return end
	if hrp.Position.Y <= Config.WATER_TOP_Y + 0.8 then return end

	local dur = math.max(1.0, duration or Config.BURN_STATUS.DEFAULT_DURATION)
	local d = math.max(1, dps or Config.BURN_STATUS.DEFAULT_DPS)
	local now = os.clock()
	local existing = activeBurns[model]
	if existing then
		existing.expiresAt = math.max(existing.expiresAt, now + dur)
		existing.dps = math.max(existing.dps, d)
		if shooter then existing.shooter = shooter end
	else
		activeBurns[model] = {
			expiresAt = now + dur,
			dps = d,
			shooter = shooter,
		}
	end
	model:SetAttribute("IsBurning", true)
	model:SetAttribute("BurnTimeLeft", math.ceil(activeBurns[model].expiresAt - now))
end

local function clearFreezeStatus(model: Model)
	local st = activeFreezes[model]
	if st then
		activeFreezes[model] = nil
		if st.healthConn then st.healthConn:Disconnect() end
		if st.ancestryConn then st.ancestryConn:Disconnect() end
	end
	if model.Parent then
		if model:GetAttribute("IsFrozen") == true then
			model:SetAttribute("IsFrozen", false)
		end
		if (model:GetAttribute("FrozenSkipTurns") or 0) ~= 0 then
			model:SetAttribute("FrozenSkipTurns", 0)
		end
	end
end

local function clearAllFreezeStatuses()
	local models = {}
	for model in activeFreezes do
		table.insert(models, model)
	end
	for _, model in ipairs(models) do
		clearFreezeStatus(model)
	end
end

local function applyFreezeStatus(model: Model, skipTurns: number?, shooter: Player?)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not hrp or hum.Health <= 0 then
		clearFreezeStatus(model)
		return
	end
	if hrp.Position.Y <= Config.WATER_TOP_Y + 0.8 then
		clearFreezeStatus(model)
		return
	end

	local turns = math.max(1, math.floor(skipTurns or Config.FREEZE_STATUS.DEFAULT_SKIP_TURNS))
	local existing = activeFreezes[model]
	if existing then
		-- Refresh the damage baseline whether this is a new post-damage freeze
		-- or the same frozen target was re-applied by another ice hit.
		existing.lastHealth = hum.Health
	else
		local state: FreezeState = { lastHealth = hum.Health }
		activeFreezes[model] = state
		state.healthConn = hum.HealthChanged:Connect(function(newHealth: number)
			local previousHealth = state.lastHealth
			state.lastHealth = newHealth
			if activeFreezes[model] == state and newHealth < previousHealth - 0.001 then
				clearFreezeStatus(model)
			end
		end)
		state.ancestryConn = model.AncestryChanged:Connect(function()
			if activeFreezes[model] == state and not model:IsDescendantOf(workspace) then
				clearFreezeStatus(model)
			end
		end)
	end

	model:SetAttribute("FrozenSkipTurns", turns)
	model:SetAttribute("IsFrozen", true)
	model:SetAttribute("FrozenByUserId", if shooter then shooter.UserId else 0)
end

local livingTargetCache = setmetatable({}, { __mode = "k" }) :: any
local function getTargetPair(m: Model): (BasePart?, Humanoid?)
	local rec = livingTargetCache[m]
	if not rec or not rec.hrp.Parent or not rec.hum.Parent then
		local hrp = m:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = m:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum then
			return nil, nil
		end
		rec = { hrp = hrp, hum = hum }
		livingTargetCache[m] = rec
	end
	return rec.hrp, rec.hum
end

local function forEachLivingTarget(fn: (Model, BasePart, Humanoid) -> ())
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("GameState") == "Match" and p.Character then
			local hrp, hum = getTargetPair(p.Character)
			if hrp and hum and hum.Health > 0 then
				fn(p.Character, hrp, hum)
			end
		end
	end
	local bf = workspace:FindFirstChild("BoomBots")
	if bf then
		for _, b in bf:GetChildren() do
			if b:IsA("Model") then
				local hrp, hum = getTargetPair(b)
				if hrp and hum and hum.Health > 0 then
					fn(b, hrp, hum)
				end
			end
		end
	end
end

function WeaponService.clearActiveHazards()
	table.clear(activeBurningCraters)
	for m in activeBurns do
		clearBurnVisualState(m)
	end
	clearAllFreezeStatuses()
	local alienFolder = workspace:FindFirstChild("BoomAlienGang")
	if alienFolder then
		alienFolder:ClearAllChildren()
	end
end

function WeaponService.isFrozen(target: Instance): boolean
	local model: Model? = if target:IsA("Player") then (target :: Player).Character else (target :: Model)
	return model ~= nil and model:GetAttribute("IsFrozen") == true
end

-- For the future turn system: call at the start of a participant's turn.
-- Returns true when this participant must skip the turn. Their remaining skip
-- count is consumed (and the freeze clears on the final skipped turn).
function WeaponService.consumeFrozenTurn(target: Instance): boolean
	local model: Model? = if target:IsA("Player") then (target :: Player).Character else (target :: Model)
	if not model or model:GetAttribute("IsFrozen") ~= true then
		return false
	end
	local remaining = math.max(1, math.floor(model:GetAttribute("FrozenSkipTurns") or 1))
	if remaining <= 1 then
		clearFreezeStatus(model)
	else
		model:SetAttribute("FrozenSkipTurns", remaining - 1)
	end
	return true
end

local fireKillFinisher: (Model, Player?, Vector3) -> ()
local function ensureBurnLoop()
	if burnLoopStarted then return end
	burnLoopStarted = true
	RunService.Heartbeat:Connect(function(dt)
		if #activeBurningCraters == 0 and next(activeBurns) == nil then
			burnTickAccum = 0
			return
		end
		burnTickAccum += dt
		local interval = Config.BURN_STATUS.TICK_INTERVAL
		if burnTickAccum < interval then return end
		burnTickAccum -= interval
		local now = os.clock()

		-- 1) Active burning craters deal HP/sec to anyone standing in/near the lit rim & ignite them!
		for i = #activeBurningCraters, 1, -1 do
			local cr = activeBurningCraters[i]
			if now >= cr.expiresAt then
				table.remove(activeBurningCraters, i)
				continue
			end
			forEachLivingTarget(function(model, hrp, hum)
				if hrp.Position.Y <= Config.WATER_TOP_Y + 0.8 then return end
				local p2 = Vector2.new(hrp.Position.X, hrp.Position.Y)
				local hitCrater = (p2 - Vector2.new(cr.center.X, cr.center.Y)).Magnitude <= cr.radius + Config.BURN_STATUS.CRATER_RADIUS_PAD
				if not hitCrater then
					for _, rp in cr.rimPoints do
						if (p2 - Vector2.new(rp.X, rp.Y)).Magnitude <= Config.BURN_STATUS.RIM_TOUCH_RADIUS then
							hitCrater = true
							break
						end
					end
				end
				if hitCrater then
					local tickDmg = math.max(1, math.floor(cr.dps * interval + 0.5))
					hum:TakeDamage(tickDmg)
					applyBurnStatus(model, cr.statusDuration, cr.statusDps, cr.shooter)
					if feedbackFXRemote then
						feedbackFXRemote:FireAllClients("fire_tick", hrp.Position + Vector3.new(0, 2.9, 0), tickDmg, "crater")
					end
					if hum.Health <= 0 then
						fireKillFinisher(model, cr.shooter, hrp.Position)
					end
				end
			end)
		end

		-- 2) Active Burning DoT status ticks HP/sec even after leaving the crater!
		for model, st in activeBurns do
			local hum = model.Parent and model:FindFirstChildOfClass("Humanoid")
			local hrp = model.Parent and model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not hum or not hrp or hum.Health <= 0 or now >= st.expiresAt or hrp.Position.Y <= Config.WATER_TOP_Y + 0.8 then
				clearBurnVisualState(model)
				continue
			end
			local tickDmg = math.max(1, math.floor(st.dps * interval + 0.5))
			hum:TakeDamage(tickDmg)
			model:SetAttribute("BurnTimeLeft", math.max(1, math.ceil(st.expiresAt - now)))
			if feedbackFXRemote then
				feedbackFXRemote:FireAllClients("fire_tick", hrp.Position + Vector3.new(0, 3.2, 0), tickDmg, "burn")
			end
			if hum.Health <= 0 then
				fireKillFinisher(model, st.shooter, hrp.Position)
				clearBurnVisualState(model)
			end
		end
	end)
end

function WeaponService.setExplosionHook(fn: (Vector3, number, string?) -> ())
	explosionHook = fn
end

function WeaponService.setPlaceMineHook(fn: (Vector3, number?, any?) -> ())
	placeMineHook = fn
end

function WeaponService.setSkinProvider(fn: (Player) -> any)
	getSkinFn = fn
end

function WeaponService.setKillHook(fn: (Model, Player?, Vector3, string) -> ())
	killHook = fn
end

local function getVictimDisplayName(model: Model): string
	local plr = Players:GetPlayerFromCharacter(model)
	if plr then
		return plr.DisplayName
	end
	local tag = model:FindFirstChild("WormsTag", true)
	local lbl = tag and tag:FindFirstChildOfClass("TextLabel")
	if lbl and lbl.Text ~= "" then
		return lbl.Text
	end
	return model.Name
end

fireKillFinisher = function(victimModel: Model, killer: Player?, deathPos: Vector3)
	local victimName = getVictimDisplayName(victimModel)
	local finisherSkin = (killer and killer:GetAttribute("EquippedWeaponSkin")) or "w_classic"
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("finisher", Vector3.new(deathPos.X, deathPos.Y, Config.PLANE_Z), tostring(finisherSkin), victimName, killer and killer.UserId or 0)
	end
	if killHook then
		killHook(victimModel, killer, Vector3.new(deathPos.X, deathPos.Y, Config.PLANE_Z), victimName)
	end
end

local function getPlayerSkin(player: Player): any
	return if getSkinFn then getSkinFn(player) else nil
end

local function countBaseParts(model: Model): number
	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

-- Mark a projectile for silky-smooth 60-240 FPS client-side dead-reckoning (eliminates ~20Hz Anchored PivotTo stutter!)
local function initProjNet(model: Model, pos: Vector3, vel: Vector3, accel: Vector3, opts: { faceVel: boolean?, spinRate: number?, yaw: number?, waddle: number?, baseRotZ: number? }?)
	model:SetAttribute("ProjPartCount", countBaseParts(model))
	model:SetAttribute("ProjPos", pos)
	model:SetAttribute("ProjVel", vel)
	model:SetAttribute("ProjAccel", accel)
	model:SetAttribute("ProjFaceVel", if opts and opts.faceVel then true else false)
	model:SetAttribute("ProjSpinRate", (opts and opts.spinRate) or 0)
	model:SetAttribute("ProjYaw", (opts and opts.yaw) or 0)
	model:SetAttribute("ProjWaddle", (opts and opts.waddle) or 0)
	model:SetAttribute("ProjBaseRotZ", (opts and opts.baseRotZ) or 0)
	model:SetAttribute("ProjT", workspace:GetServerTimeNow())
	model:SetAttribute("ProjActive", true)
	model:SetAttribute("IsBoomProj", true)
end

local function syncProjNet(model: Model, pos: Vector3, vel: Vector3, accel: Vector3?, yaw: number?)
	model:SetAttribute("ProjPos", pos)
	model:SetAttribute("ProjVel", vel)
	if accel ~= nil then
		model:SetAttribute("ProjAccel", accel)
	end
	if yaw ~= nil then
		model:SetAttribute("ProjYaw", yaw)
	end
	model:SetAttribute("ProjT", workspace:GetServerTimeNow())
end

local validWeapons: { [string]: boolean } = {}
for _, w in Config.WEAPONS do
	validWeapons[w] = true
end

function WeaponService.init(fxRemote: RemoteEvent, fbRemote: RemoteEvent, stateRemote: RemoteEvent)
	explosionFXRemote = fxRemote
	feedbackFXRemote = fbRemote
	rocketStateRemote = stateRemote
	ensureBurnLoop()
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

	WeaponModels.buildGeometry(model, pivot, wName, skinDef, false)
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

		if wName == "Grenade" or wName == "ClusterBomb" or wName == "RubberBomb" or wName == "FireRain" or wName == "StickyBomb" or wName == "MagnetBomb" or wName == "PartyBalloon" then
			local holdAng = if sign >= 0 then math.rad(118) else math.rad(62)
			worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.4, Config.PLANE_Z + 1.05) + Vector3.new(math.cos(holdAng), math.sin(holdAng), 0) * 2.15
			angle = if sign >= 0 then math.rad(18) else math.rad(-18)
		elseif wName == "Bat" or wName == "Shovel" or wName == "HammerSlam" then
			worldPos = Vector3.new(hrp.Position.X + sign * 0.25, hrp.Position.Y + 0.72, Config.PLANE_Z + 1.05)
			angle = if sign >= 0 then math.rad(118) else math.rad(62)
		elseif wName == "RocketFist" or wName == "WindFan" then
			worldPos = Vector3.new(hrp.Position.X + sign * 0.6, hrp.Position.Y + 0.5, Config.PLANE_Z + 1.05)
			angle = math.atan2(dir.Y, dir.X)
		elseif wName == "JetBooster" then
			worldPos = Vector3.new(hrp.Position.X - sign * 0.95, hrp.Position.Y + 0.65, Config.PLANE_Z + 0.2)
			angle = if sign >= 0 then math.rad(-14) else math.rad(14)
		elseif wName == "WarpPad" or wName == "AirDrop" or wName == "SkipTurn" or wName == "ThunderBolt" or wName == "MeteorRain" or wName == "IceStorm" or wName == "MedCrate" then
			worldPos = Vector3.new(hrp.Position.X + sign * 0.65, hrp.Position.Y + 0.35, Config.PLANE_Z + 1.0)
			angle = if sign >= 0 then math.rad(12) else math.rad(-12)
		elseif wName == "TurboChicken" or wName == "RubberDuck" or wName == "LandMine" or wName == "BouncyPig" then
			worldPos = Vector3.new(hrp.Position.X + sign * 1.15, hrp.Position.Y + 0.35, Config.PLANE_Z + 1.05)
			angle = if sign >= 0 then 0 else math.pi
		end

		local targetWorld = CFrame.new(worldPos) * CFrame.Angles(0, 0, angle)
		motor.C0 = hrp.CFrame:ToObjectSpace(targetWorld)
		motor.C1 = CFrame.new()
	end
end

local function attachCountdownBillboard(target: BasePart, initText: string, textColor: Color3?, offsetY: number?): TextLabel
	local bGui = Instance.new("BillboardGui")
	bGui.Name = "ProjCountdown"
	bGui.Size = UDim2.new(0, 76, 0, 48)
	bGui.StudsOffset = Vector3.zero
	bGui.StudsOffsetWorldSpace = Vector3.new(0, offsetY or 2.8, 0)
	bGui.AlwaysOnTop = true
	bGui.Parent = target

	local timerLabel = Instance.new("TextLabel")
	timerLabel.Name = "TimerLabel"
	timerLabel.Size = UDim2.new(1, 0, 1, 0)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Font = Enum.Font.SourceSansBold
	timerLabel.TextSize = 34
	timerLabel.TextColor3 = textColor or Color3.fromRGB(255, 240, 96)
	timerLabel.TextStrokeColor3 = Color3.fromRGB(10, 10, 14)
	timerLabel.TextStrokeTransparency = 0
	timerLabel.Text = initText
	timerLabel.Parent = bGui
	return timerLabel
end

local function attachExhaustFX(body: BasePart, offset: Vector3, isHoming: boolean?, skinDef: any?)
	local applyTint, _, accentCol = WeaponModels.getSkinStyle(skinDef, nil)
	local smokeAtt = Instance.new("Attachment")
	smokeAtt.Position = offset
	smokeAtt.Parent = body

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "WormsSmoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = if applyTint and accentCol
		then ColorSequence.new(accentCol:Lerp(Color3.new(1, 1, 1), 0.45), Color3.fromRGB(215, 224, 232))
		else ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(215, 224, 232))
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
	flame.Color = if applyTint and accentCol
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 252, 220)),
			ColorSequenceKeypoint.new(0.45, accentCol),
			ColorSequenceKeypoint.new(1, skinDef.Primary or Color3.fromRGB(160, 40, 20)),
		})
		elseif isHoming then ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 252, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(64, 198, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(36, 98, 232)),
		})
		else ColorSequence.new({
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

	-- Style B: hot embers shed behind every rocket exhaust
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "ExhaustEmbers"
	embers.Texture = "rbxasset://textures/particles/fire_main.dds"
	embers.Color = if applyTint and accentCol
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 252, 232)),
			ColorSequenceKeypoint.new(0.45, accentCol),
			ColorSequenceKeypoint.new(1, accentCol:Lerp(Color3.fromRGB(160, 60, 20), 0.45)),
		})
		elseif isHoming then ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(236, 252, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(96, 226, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(48, 112, 236)),
		})
		else ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 188)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 154, 62)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 70, 24)),
		})
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.56),
		NumberSequenceKeypoint.new(1, 0.07),
	})
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.04),
		NumberSequenceKeypoint.new(0.55, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
	embers.LightEmission = 1
	embers.Lifetime = NumberRange.new(0.32, 0.72)
	embers.Rate = 28
	embers.Speed = NumberRange.new(8, 19)
	embers.SpreadAngle = Vector2.new(26, 26)
	embers.EmissionDirection = Enum.NormalId.Left
	embers.Drag = 1.8
	embers.Acceleration = Vector3.new((ReplicatedStorage:GetAttribute("Wind") or 0) * 0.3, -8, 0)
	embers.Parent = smokeAtt
end

local function createRocketModel(position: Vector3, velocity: Vector3, isHoming: boolean?, skinDef: any?): Model
	local applyTint, primaryCol, accentCol, primaryMat, accentMat, trimCol = WeaponModels.getSkinStyle(skinDef, nil)
	local rocket = Instance.new("Model")
	rocket.Name = if isHoming then "HomingRocket" else "BazookaRocket"

	local meshAssetName = if isHoming then "Proj_HomingRocket" else "Proj_BazookaRocket"
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(0.4, 0.4, 0.4)
	body.Transparency = 1
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Parent = rocket
	rocket.PrimaryPart = body

	local usedMesh = SkinRuntime.tryBuildProjectile(rocket, body, skinDef and skinDef.Id, 1.32)
	if not usedMesh then
		usedMesh = WeaponMeshData.attachToPivot(rocket, body, meshAssetName, 1.32, false, true)
		if usedMesh then
			WeaponMeshData.applyPaletteAndSkin(rocket, meshAssetName, skinDef, applyTint, primaryCol, accentCol, primaryMat, accentMat, trimCol)
		end
	end
	if not usedMesh then
		body.Transparency = 0
		body.Shape = Enum.PartType.Cylinder
		body.Size = Vector3.new(2.8, 1.15, 1.15)
		body.Color = primaryCol or Color3.fromRGB(242, 244, 248)
		body.Material = primaryMat

		local function addPiece(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType, offset: CFrame): Part
			local p = makePart(rocket, name, size, color, material, shape)
			weldTo(body, p, offset)
			return p
		end

		local finColor = if applyTint and primaryCol then primaryCol
			elseif isHoming then Color3.fromRGB(38, 108, 220)
			else Color3.fromRGB(215, 42, 40)
		local bandCol = if applyTint and accentCol then accentCol
			elseif isHoming then Color3.fromRGB(48, 132, 248)
			else Color3.fromRGB(228, 48, 44)
		local tipCol = if applyTint and accentCol then accentCol
			elseif isHoming then Color3.fromRGB(96, 242, 255)
			else Color3.fromRGB(255, 224, 92)
		addPiece("Band", Vector3.new(0.75, 1.22, 1.22), bandCol, accentMat, Enum.PartType.Cylinder, CFrame.new(0.25, 0, 0))
		addPiece("Nose", Vector3.new(1.55, 1.16, 1.16), if applyTint and accentCol then accentCol elseif isHoming then Color3.fromRGB(58, 152, 255) else Color3.fromRGB(235, 52, 42), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(1.4, 0, 0))
		addPiece("NoseTip", Vector3.new(0.75, 0.56, 0.56), tipCol, Enum.Material.Neon, Enum.PartType.Ball, CFrame.new(2.05, 0, 0))

		addPiece("FinTop", Vector3.new(1.15, 1.15, 0.22), finColor, primaryMat, Enum.PartType.Block, CFrame.new(-1.15, 0.72, 0) * CFrame.Angles(0, 0, math.rad(-22)))
		addPiece("FinBot", Vector3.new(1.15, 1.15, 0.22), finColor, primaryMat, Enum.PartType.Block, CFrame.new(-1.15, -0.72, 0) * CFrame.Angles(0, 0, math.rad(22)))
		addPiece("FinFront", Vector3.new(1.15, 0.22, 1.15), finColor, primaryMat, Enum.PartType.Block, CFrame.new(-1.15, 0, 0.72) * CFrame.Angles(0, math.rad(22), 0))
		addPiece("FinBack", Vector3.new(1.15, 0.22, 1.15), finColor, primaryMat, Enum.PartType.Block, CFrame.new(-1.15, 0, -0.72) * CFrame.Angles(0, math.rad(-22), 0))
	end

	local light = Instance.new("PointLight")
	light.Color = if applyTint and accentCol then accentCol elseif isHoming then Color3.fromRGB(96, 228, 255) else Color3.fromRGB(255, 175, 60)
	light.Brightness = 3.2
	light.Range = 18
	light.Parent = body

	-- Instant always-visible neon tracer core (guarantees the very first shot is clearly visible even mid-stream!)
	local tracer = Instance.new("Part")
	tracer.Name = "TracerCore"
	tracer.Shape = Enum.PartType.Ball
	tracer.Size = Vector3.new(0.92, 0.92, 0.92)
	tracer.Color = if applyTint and accentCol then accentCol elseif isHoming then Color3.fromRGB(96, 242, 255) else Color3.fromRGB(255, 224, 96)
	tracer.Material = Enum.Material.Neon
	tracer.Transparency = 0.25
	tracer.Anchored = false
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.Massless = true
	tracer.CastShadow = false
	tracer.CFrame = body.CFrame
	tracer.Parent = rocket
	local tw = Instance.new("WeldConstraint")
	tw.Part0 = body
	tw.Part1 = tracer
	tw.Parent = tracer

	-- Exact same 3D shape-changing skin attachments as the player's held weapon!
	WeaponModels.applySkinSilhouettes(rocket, body, skinDef, false, false, nil)
	attachExhaustFX(body, Vector3.new(-2.1, 0, 0), isHoming, skinDef)

	rocket:PivotTo(CFrame.new(position) * CFrame.Angles(0, 0, math.atan2(velocity.Y, velocity.X)))
	return rocket
end

-- Style B flight trail shared by every thrown/remote/deployed projectile model.
local function attachThrownFlightFX(pivot: BasePart, wName: string, skinDef: any?)
	local applyTint, _, accentCol = WeaponModels.getSkinStyle(skinDef, wName)
	local trailColor = Color3.fromRGB(226, 214, 194)
	if applyTint and accentCol then
		trailColor = accentCol
	elseif wName == "RubberBomb" then
		trailColor = Color3.fromRGB(255, 142, 54)
	elseif wName == "PartyBalloon" then
		trailColor = Color3.fromRGB(124, 234, 255)
	elseif wName == "StickyBomb" then
		trailColor = Color3.fromRGB(150, 244, 78)
	elseif wName == "MagnetBomb" then
		trailColor = Color3.fromRGB(202, 122, 255)
	elseif wName == "RubberDuck" then
		trailColor = Color3.fromRGB(255, 224, 96)
	elseif wName == "BouncyPig" then
		trailColor = Color3.fromRGB(255, 156, 196)
	elseif wName == "ClusterBomb" then
		trailColor = Color3.fromRGB(255, 156, 72)
	elseif wName == "SkyShell" then
		trailColor = Color3.fromRGB(188, 138, 255)
	elseif wName == "DrillShell" then
		trailColor = Color3.fromRGB(238, 198, 88)
	end

	local attach = Instance.new("Attachment")
	attach.Name = "FlightTrailAttach"
	attach.Position = if wName == "PartyBalloon" then Vector3.new(0, -0.7, 0) else Vector3.new(0, 0.15, 0)
	attach.Parent = pivot

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "CinematicTrailSmoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, trailColor:Lerp(Color3.new(1, 1, 1), 0.35)),
		ColorSequenceKeypoint.new(0.5, trailColor),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(116, 112, 108)),
	})
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.65),
		NumberSequenceKeypoint.new(0.4, 1.55),
		NumberSequenceKeypoint.new(1, 2.85),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.6, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(0.45, 1.0)
	smoke.Rate = if wName == "PartyBalloon" then 16 else 22
	smoke.Speed = NumberRange.new(0.5, 2.4)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Drag = 1.8
	smoke.RotSpeed = NumberRange.new(-35, 35)
	smoke.LightEmission = 0.06
	smoke.Parent = attach

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "CinematicTrailEmbers"
	embers.Texture = "rbxasset://textures/particles/fire_main.dds"
	embers.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 252, 228)),
		ColorSequenceKeypoint.new(0.5, trailColor),
		ColorSequenceKeypoint.new(1, trailColor:Lerp(Color3.fromRGB(120, 44, 24), 0.45)),
	})
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.42),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.04),
		NumberSequenceKeypoint.new(0.6, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	embers.LightEmission = 1
	embers.Lifetime = NumberRange.new(0.28, 0.62)
	embers.Rate = if wName == "PartyBalloon" then 20 else 14
	embers.Speed = NumberRange.new(0.8, 4.2)
	embers.SpreadAngle = Vector2.new(70, 180)
	embers.Drag = 1.4
	embers.Parent = attach

	if wName == "PartyBalloon" then
		local light = Instance.new("PointLight")
		light.Name = "UFOTrailLight"
		light.Color = trailColor
		light.Brightness = 2.6
		light.Range = 12
		light.Parent = pivot
	end
end

-- Build a thrown/deployed projectile directly from WeaponModels.buildGeometry so it is 100% IDENTICAL to the held weapon & skin!
local function createSkinnedProjModel(name: string, wName: string, skinDef: any?, position: Vector3, scale: number?, withCountdown: boolean?, initCount: string?): (Model, TextLabel?, Part?)
	local proj = Instance.new("Model")
	proj.Name = name

	local pivot = Instance.new("Part")
	pivot.Name = "Body"
	pivot.Size = Vector3.new(0.4, 0.4, 0.4)
	pivot.Transparency = 1
	pivot.Anchored = true
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.CFrame = CFrame.new(0, 0, 0)
	pivot.Parent = proj
	proj.PrimaryPart = pivot

	WeaponModels.buildGeometry(proj, pivot, wName, skinDef, false)
	if scale and math.abs(scale - 1) > 0.01 then
		proj:ScaleTo(scale)
	end
	attachThrownFlightFX(pivot, wName, skinDef)

	local beacon: Part? = nil
	local timerLabel: TextLabel? = nil
	if withCountdown then
		beacon = (proj:FindFirstChild("Pin") or proj:FindFirstChild("FuseCap") or proj:FindFirstChild("Sensor") or proj:FindFirstChild("BombBand")) :: Part?
		if not beacon then
			local b = makePart(proj, "Beacon", Vector3.new(0.55, 0.55, 0.55), Color3.fromRGB(255, 62, 52), Enum.Material.Neon, Enum.PartType.Ball)
			weldTo(pivot, b, CFrame.new(0, 1.35 * (scale or 1), 0))
			beacon = b
		end
		timerLabel = attachCountdownBillboard(pivot, initCount or "3", Color3.fromRGB(255, 240, 96), 2.8)
	end

	proj:PivotTo(CFrame.new(position))
	return proj, timerLabel, beacon
end

local function createGrenadeModel(position: Vector3, wName: string?, skinDef: any?, scale: number?, initCount: string?): (Model, TextLabel, Part)
	local m, lbl, bcn = createSkinnedProjModel("BoomGrenade", wName or "Grenade", skinDef, position, scale or 1.24, true, initCount or "3")
	return m, lbl :: TextLabel, bcn :: Part
end

local function applyBlastToModel(char: Model, explosionPos: Vector3, cfg: any, isWater: boolean, userId: number?, damageHits: { any }, shooter: Player?)
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid or humanoid.Health <= 0 then
		return
	end
	local delta = Vector3.new(hrp.Position.X - explosionPos.X, hrp.Position.Y - explosionPos.Y, 0)
	local dist = delta.Magnitude
	if dist <= cfg.DAMAGE_RADIUS then
		local falloff = math.clamp(1 - (dist / cfg.DAMAGE_RADIUS), 0.18, 1)
		local damage = math.floor(cfg.MAX_DAMAGE * falloff + 0.5)
		local wasAlive = humanoid.Health > 0
		if not isWater then
			humanoid:TakeDamage(damage)
			if cfg.BURN_CRATER then
				applyBurnStatus(char, cfg.BURN_STATUS_DURATION, cfg.BURN_STATUS_DPS, shooter)
			end
			if cfg.FREEZE_ON_DAMAGE == true and humanoid.Health > 0 then
				applyFreezeStatus(char, cfg.FREEZE_SKIP_TURNS, shooter)
			end
		end
		-- Classic cartoon-artillery ~30° projectile arc: strong LEFT/RIGHT send + noticeable low lift (g=196.2)
		local signX = if math.abs(delta.X) > 0.25 then math.sign(delta.X) else (
			if shooter and shooter.Character and shooter.Character:FindFirstChild("HumanoidRootPart") and hrp.Position.X >= (shooter.Character:FindFirstChild("HumanoidRootPart") :: BasePart).Position.X then 1 else -1
		)
		local launchSpeed = cfg.MAX_KNOCKBACK * falloff
		local launchX = signX * (launchSpeed * 0.90)
		local launchY = math.clamp(launchSpeed * 0.56, 26, 48)
		hrp.AssemblyLinearVelocity = Vector3.new(
			hrp.AssemblyLinearVelocity.X * 0.15 + launchX,
			math.max(hrp.AssemblyLinearVelocity.Y * 0.10, 0) + launchY,
			0
		)
		if not isWater then
			table.insert(damageHits, {
				pos = hrp.Position + Vector3.new(0, 3.2, 0),
				amount = damage,
				userId = userId or 0,
			})
			if wasAlive and humanoid.Health <= 0 then
				fireKillFinisher(char, shooter, hrp.Position)
			end
		end
	end
end

local function detonate(hitPos: Vector3, cfg: any, shooter: Player?, isWater: boolean)
	local explosionPos = Vector3.new(hitPos.X, hitPos.Y, Config.PLANE_Z)
	local damageHits = {}

	-- 1) Apply damage, knockback & fire client explosion FX IMMEDIATELY on the exact impact frame (0ms delay!)
	-- so multi-projectile salvos or CSG crater carving never delay visual detonation!
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("GameState") ~= "Match" then
			continue
		end
		local char = player.Character
		if char then
			applyBlastToModel(char, explosionPos, cfg, isWater, player.UserId, damageHits, shooter)
		end
	end

	local botsFolder = workspace:FindFirstChild("BoomBots")
	if botsFolder then
		for _, bot in botsFolder:GetChildren() do
			if bot:IsA("Model") then
				applyBlastToModel(bot, explosionPos, cfg, isWater, 0, damageHits, shooter)
			end
		end
	end

	if explosionHook and not isWater then
		explosionHook(explosionPos, cfg.BLAST_RADIUS, cfg.FX_STYLE)
	end

	if explosionFXRemote then
		local expSkinId = (shooter and shooter:GetAttribute("EquippedExplosionSkin")) or "exp_classic"
		explosionFXRemote:FireAllClients(explosionPos, cfg.BLAST_RADIUS, shooter and shooter.UserId or 0, damageHits, isWater, expSkinId, cfg.FX_STYLE)
	end

	-- 2) Carve 3D CSG crater right after firing instant blast feedback!
	if not isWater then
		local fireOpts = {
			burning = (cfg.BURN_CRATER == true),
			burnDuration = cfg.BURN_CRATER_DURATION or 5.5,
			noSmoke = (cfg.NO_SMOKE == true),
		}
		local rimPoints = TerrainService.carveCrater(explosionPos, cfg.BLAST_RADIUS, cfg.SCORCH_THICKNESS, false, fireOpts)
		if cfg.BURN_CRATER == true and #rimPoints > 0 then
			table.insert(activeBurningCraters, {
				center = explosionPos,
				radius = cfg.BLAST_RADIUS,
				rimPoints = rimPoints,
				expiresAt = os.clock() + (cfg.BURN_CRATER_DURATION or 5.5),
				dps = cfg.BURN_CRATER_DPS or Config.BURN_STATUS.DEFAULT_DPS,
				statusDuration = cfg.BURN_STATUS_DURATION or Config.BURN_STATUS.DEFAULT_DURATION,
				statusDps = cfg.BURN_STATUS_DPS or Config.BURN_STATUS.DEFAULT_DPS,
				shooter = shooter,
			})
		end
	end
end

function WeaponService.detonateAt(hitPos: Vector3, cfg: any, shooter: Player?, isWater: boolean)
	detonate(hitPos, cfg, shooter, isWater)
end

local function fadeProjectile(proj: Model, id: number, finalPos: Vector3)
	proj:SetAttribute("ProjFinalPos", finalPos)
	proj:SetAttribute("ProjActive", false)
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

local function resolveSpawnPos(origin: Vector3, dir2D: Vector2, dist: number, radius: number): (Vector3, RaycastResult?)
	return ProjectilePhysics.resolveSpawnPos(origin, dir2D, dist, radius, terrainQueryParams)
end

local function fireBazooka(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.BAZOOKA
	local spec = ProjectilePhysics.getSpec("Bazooka") :: ProjectilePhysics.ProjSpec
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local muzzlePos, muzzleHit = resolveSpawnPos(origin, dir2D, spec.spawnDist, spec.radius)
	if muzzleHit then
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("backblast", muzzlePos, Vector3.new(dir2D.X, dir2D.Y, 0))
		end
		detonate(muzzleHit.Position, cfg, player, false)
		return
	end
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)
	local windAccel = if Config.WIND.ENABLED then (ReplicatedStorage:GetAttribute("Wind") or 0) * spec.windFactor else 0
	local accel = Vector3.new(windAccel, spec.accelY, 0)

	activeProjectileId += 1
	local myId = activeProjectileId
	local rocket = createRocketModel(muzzlePos, vel, false, getPlayerSkin(player))
	initProjNet(rocket, muzzlePos, vel, accel, { faceVel = true })
	rocket.Parent = workspace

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
	local lastSyncT = 0
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil

	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			if not selfHitEnabled and elapsed > 0.55 then
				local curHrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not curHrp or (pos - curHrp.Position).Magnitude > 7.5 then
					selfHitEnabled = true
					rayParams.FilterDescendantsInstances = { rocket }
				end
			end

			vel = Vector3.new(vel.X + windAccel * dt, vel.Y + spec.accelY * dt, 0)
			local step = vel * dt
			local hit = workspace:Spherecast(pos, spec.radius, step, rayParams)
			if hit then
				if conn then conn:Disconnect() end
				fadeProjectile(rocket, myId, hit.Position)
				detonate(hit.Position, cfg, player, false)
				return true
			end

			pos += step
			local hitBot, botY, isW = checkBottomOrWater(pos)
			if hitBot then
				if conn then conn:Disconnect() end
				local wp = Vector3.new(pos.X, botY, Config.PLANE_Z)
				fadeProjectile(rocket, myId, wp)
				detonate(wp, cfg, player, isW)
				return true
			elseif math.abs(pos.X) > 220 or elapsed >= cfg.MAX_LIFETIME then
				if conn then conn:Disconnect() end
				fadeProjectile(rocket, myId, pos)
				detonate(pos, cfg, player, false)
				return true
			end
			return false
		end)
		if not stopped then
			rocket:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, math.atan2(vel.Y, vel.X)))
			if elapsed - lastSyncT >= 0.22 then
				lastSyncT = elapsed
				syncProjNet(rocket, pos, vel, accel)
			end
		end
	end)
end

local function fireGrenade(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.GRENADE
	local spec = ProjectilePhysics.getSpec("Grenade") :: ProjectilePhysics.ProjSpec
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local startPos, spawnHit = resolveSpawnPos(origin, dir2D, spec.spawnDist, spec.radius)
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)
	if spawnHit then
		vel = ProjectilePhysics.computeMuzzleHitVelocity("grenade", vel)
	end

	activeProjectileId += 1
	local myId = activeProjectileId
	local grenade, timerLabel, beacon = createGrenadeModel(startPos, "Grenade", getPlayerSkin(player), 1.24, "3")
	initProjNet(grenade, startPos, vel, Vector3.new(0, spec.accelY, 0), { spinRate = 0.22 })
	grenade.Parent = workspace

	if rocketStateRemote then
		rocketStateRemote:FireAllClients("launch", myId, startPos, grenade)
	end
	if spawnHit and feedbackFXRemote then
		feedbackFXRemote:FireAllClients("bounce", startPos)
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
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil

	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			if elapsed >= cfg.FUSE_SECONDS then
				if conn then conn:Disconnect() end
				fadeProjectile(grenade, myId, pos)
				detonate(pos, cfg, player, false)
				return true
			end

			if not settled then
				vel = Vector3.new(vel.X, vel.Y + spec.accelY * dt, 0)
				local step = vel * dt
				local hit = workspace:Spherecast(pos, spec.radius, step, rayParams)
				if hit then
					local np, nv, isSettled, _, _, didBounce = ProjectilePhysics.resolveBounce("grenade", vel, hit.Normal, hit.Position, spec.radius)
					pos, vel, settled = np, nv, isSettled
					if settled then
						syncProjNet(grenade, pos, Vector3.zero, Vector3.zero)
					else
						syncProjNet(grenade, pos, vel, Vector3.new(0, spec.accelY, 0))
						if didBounce and os.clock() - lastBounceTime > 0.16 then
							lastBounceTime = os.clock()
							if feedbackFXRemote then
								feedbackFXRemote:FireAllClients("bounce", pos)
							end
						end
					end
				else
					pos += step
				end
				spin += vel.X * dt * 0.22
			end

			local hitBot, botY, isW = checkBottomOrWater(pos)
			if hitBot then
				if conn then conn:Disconnect() end
				local wp = Vector3.new(pos.X, botY, Config.PLANE_Z)
				fadeProjectile(grenade, myId, wp)
				detonate(wp, cfg, player, isW)
				return true
			end
			return false
		end)
		if not stopped then
			local remaining = math.max(0, cfg.FUSE_SECONDS - elapsed)
			timerLabel.Text = tostring(math.max(1, math.ceil(remaining)))
			local blink = math.sin(elapsed * (8 + (cfg.FUSE_SECONDS - remaining) * 10)) > 0
			beacon.Color = if blink then Color3.fromRGB(255, 240, 110) else Color3.fromRGB(240, 46, 38)
			timerLabel.TextColor3 = if remaining < 1.1 then Color3.fromRGB(255, 92, 68) else Color3.fromRGB(255, 240, 96)
			if not settled then
				grenade:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, spin))
			end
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
					if humanoid.Health <= 0 then
						fireKillFinisher(model, player, targetHrp.Position)
					end
					local bx = if math.abs(aim.X) > 0.15 then math.sign(aim.X) else 1
					local launchDir = Vector3.new(bx, math.clamp(aim.Y * 0.28 + 0.36, 0.30, 0.52), 0).Unit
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

local function fireHomingRocket(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number, lockedTarget2D: Vector2?)
	local cfg = Config.HOMING_ROCKET
	local spec = ProjectilePhysics.getSpec("HomingRocket") :: ProjectilePhysics.ProjSpec
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local muzzlePos, muzzleHit = resolveSpawnPos(origin, dir2D, spec.spawnDist, spec.radius)
	if muzzleHit then
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("backblast", muzzlePos, Vector3.new(dir2D.X, dir2D.Y, 0))
		end
		detonate(muzzleHit.Position, cfg, player, false)
		return
	end
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)
	local windAccel = (if Config.WIND.ENABLED then (ReplicatedStorage:GetAttribute("Wind") or 0) else 0) * spec.windFactor

	local targetPos: Vector3? = nil
	if typeof(lockedTarget2D) == "Vector2" and lockedTarget2D.X == lockedTarget2D.X and lockedTarget2D.Y == lockedTarget2D.Y then
		local tx = math.clamp(lockedTarget2D.X, -cfg.LOCK_MAX_X, cfg.LOCK_MAX_X)
		local ty = math.clamp(lockedTarget2D.Y, cfg.LOCK_MIN_Y, cfg.LOCK_MAX_Y)
		targetPos = Vector3.new(tx, ty, Config.PLANE_Z)
	end

	activeProjectileId += 1
	local myId = activeProjectileId
	local rocket = createRocketModel(muzzlePos, vel, true, getPlayerSkin(player))
	initProjNet(rocket, muzzlePos, vel, Vector3.new(windAccel, spec.accelY, 0), { faceVel = true })
	rocket.Parent = workspace

	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("backblast", muzzlePos, Vector3.new(dir2D.X, dir2D.Y, 0))
	end
	if rocketStateRemote then
		rocketStateRemote:FireAllClients("launch", myId, muzzlePos, rocket)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, rocket }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local pos = muzzlePos
	local selfHitEnabled = false
	local elapsed = 0
	local seekerActive = false
	local lastSyncT = 0
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil

	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			if not selfHitEnabled and elapsed > 0.55 then
				local curHrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not curHrp or (pos - curHrp.Position).Magnitude > 7.5 then
					selfHitEnabled = true
					rayParams.FilterDescendantsInstances = { rocket }
				end
			end

			if targetPos and elapsed >= cfg.BOOST_DELAY then
				if not seekerActive then
					seekerActive = true
					local body = rocket.PrimaryPart
					local flame = body and body:FindFirstChild("ExhaustFlame", true) :: ParticleEmitter?
					if flame then
						flame.Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 252, 255)),
							ColorSequenceKeypoint.new(0.5, Color3.fromRGB(64, 198, 255)),
							ColorSequenceKeypoint.new(1, Color3.fromRGB(36, 98, 232)),
						})
					end
				end
				if (targetPos - pos).Magnitude <= cfg.ARRIVE_RADIUS then
					if conn then conn:Disconnect() end
					fadeProjectile(rocket, myId, pos)
					detonate(pos, cfg, player, false)
					return true
				end
				vel = ProjectilePhysics.stepHomingVelocity(vel, pos, targetPos, dt, windAccel, cfg)
			else
				vel = Vector3.new(vel.X + windAccel * dt, vel.Y + spec.accelY * dt, 0)
			end

			local step = vel * dt
			local hit = workspace:Spherecast(pos, spec.radius, step, rayParams)
			if hit then
				if conn then conn:Disconnect() end
				fadeProjectile(rocket, myId, hit.Position)
				detonate(hit.Position, cfg, player, false)
				return true
			end

			pos += step
			local hitBot, botY, isW = checkBottomOrWater(pos)
			if hitBot then
				if conn then conn:Disconnect() end
				local wp = Vector3.new(pos.X, botY, Config.PLANE_Z)
				fadeProjectile(rocket, myId, wp)
				detonate(wp, cfg, player, isW)
				return true
			elseif math.abs(pos.X) > 220 or elapsed >= cfg.MAX_LIFETIME then
				if conn then conn:Disconnect() end
				fadeProjectile(rocket, myId, pos)
				detonate(pos, cfg, player, false)
				return true
			end
			return false
		end)
		if not stopped then
			rocket:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, math.atan2(vel.Y, vel.X)))
			if seekerActive and elapsed - lastSyncT >= 0.06 then
				lastSyncT = elapsed
				syncProjNet(rocket, pos, vel, Vector3.zero)
			end
		end
	end)
end

-- ==========================================================
-- 11 New Arsenal Weapons (SkyShell, ClusterBomb, RubberBomb, RocketFist, Shovel,
-- TurboChicken, RubberDuck, LandMine, AirDrop, FireRain, SkipTurn)
-- ==========================================================
local function makeSimpleOrb(name: string, radius: number, color: Color3, material: Enum.Material?, position: Vector3): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = workspace
	local b = Instance.new("Part")
	b.Name = "Body"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.new(radius * 2, radius * 2, radius * 2)
	b.Color = color
	b.Material = material or Enum.Material.SmoothPlastic
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.Position = position
	b.Parent = m
	m.PrimaryPart = b
	return m
end

local function attachSubPart(m: Model, root: BasePart, name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?, offset: CFrame?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = transparency or 0
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = root.CFrame * (offset or CFrame.new())
	p.Parent = m
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	return p
end

-- Build real unmistakable 3D objects for sky-drops & sub-munitions instead of generic glowing balls!
-- Local +X axis is the "nose" direction so alignToVel aims them nose-first cleanly!
local function makeSubMunitionModel(visualKind: string, startPos: Vector3, fallbackColor: Color3, skinDef: any?): (Model, boolean, number)
	local applyTint, primaryCol, accentCol = WeaponModels.getSkinStyle(skinDef, nil)
	local m = Instance.new("Model")
	m.Name = "SubMunition"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.8, 0.8, 0.8)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new(startPos)
	root.Parent = m
	m.PrimaryPart = root

	local alignToVel = false
	local lightBright = 0.0
	local SUB_MESH_MAP = {
		icicle  = { name = "Proj_Icicle",  scale = 1.25, align = true,  light = 0.65 },
		meteor  = { name = "Proj_Meteor",  scale = 1.48, align = true,  light = 1.6  },
		airbomb = { name = "Proj_AirBomb", scale = 1.32, align = true,  light = 0.0  },
		mortar  = { name = "Proj_Mortar",  scale = 1.25, align = true,  light = 0.0  },
		bomblet = { name = "Proj_Bomblet", scale = 1.15, align = false, light = 0.0  },
	}
	local sm = SUB_MESH_MAP[visualKind]
	local usedSubMesh = sm ~= nil and WeaponMeshData.attachToPivot(m, root, sm.name, sm.scale, false, true)
	if usedSubMesh and sm then
		WeaponMeshData.applyPaletteAndSkin(m, sm.name, skinDef, applyTint, primaryCol, accentCol, nil, nil, nil)
		alignToVel = sm.align
		lightBright = sm.light
		if visualKind == "icicle" then
			local mist = Instance.new("ParticleEmitter")
			mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
			mist.Color = ColorSequence.new(Color3.fromRGB(224, 248, 255), Color3.fromRGB(142, 214, 248))
			mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(1, 0.16) })
			mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
			mist.Lifetime = NumberRange.new(0.25, 0.45)
			mist.Rate = 16
			mist.Speed = NumberRange.new(0.4, 1.5)
			mist.Parent = root
		elseif visualKind == "meteor" then
			local lavaCol = if applyTint and accentCol then accentCol else Color3.fromRGB(255, 108, 32)
			local fire = Instance.new("ParticleEmitter")
			fire.Texture = "rbxasset://textures/particles/fire_main.dds"
			fire.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 242, 138)),
				ColorSequenceKeypoint.new(0.45, lavaCol),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(82, 42, 32)),
			})
			fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.75), NumberSequenceKeypoint.new(1, 0.42) })
			fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.10), NumberSequenceKeypoint.new(1, 1) })
			fire.Lifetime = NumberRange.new(0.26, 0.48)
			fire.Rate = 32
			fire.Speed = NumberRange.new(1, 4)
			fire.LightEmission = 0.75
			fire.Parent = root
		end
	elseif visualKind == "icicle" then
		-- Real jagged 3D Icicle / Hailstone Spear (nose pointing along +X!)
		local iceCol = Color3.fromRGB(162, 232, 255)
		local frostCol = Color3.fromRGB(234, 250, 255)
		attachSubPart(m, root, "IceBase", Vector3.new(1.1, 0.96, 0.96), iceCol, Enum.Material.Ice, Enum.PartType.Cylinder, CFrame.new(-0.95, 0, 0), 0.14)
		attachSubPart(m, root, "IceMid", Vector3.new(1.25, 0.72, 0.72), iceCol, Enum.Material.Ice, Enum.PartType.Cylinder, CFrame.new(0.05, 0, 0), 0.12)
		attachSubPart(m, root, "IceTip", Vector3.new(1.15, 0.38, 0.38), frostCol, Enum.Material.Ice, Enum.PartType.Cylinder, CFrame.new(1.05, 0, 0), 0.08)
		attachSubPart(m, root, "IcePoint", Vector3.new(0.55, 0.22, 0.22), frostCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(1.58, 0, 0), 0.05)
		attachSubPart(m, root, "ShardL", Vector3.new(0.92, 0.24, 0.24), frostCol, Enum.Material.Ice, Enum.PartType.Block, CFrame.new(-0.62, 0.42, 0.2) * CFrame.Angles(0, 0, math.rad(-24)), 0.18)
		attachSubPart(m, root, "ShardR", Vector3.new(0.84, 0.22, 0.22), iceCol, Enum.Material.Ice, Enum.PartType.Block, CFrame.new(-0.55, -0.38, -0.18) * CFrame.Angles(0, 0, math.rad(22)), 0.18)
		-- Crisp frost mist trail (NO blinding neon ball!)
		local mist = Instance.new("ParticleEmitter")
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.Color = ColorSequence.new(Color3.fromRGB(224, 248, 255), Color3.fromRGB(142, 214, 248))
		mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.65), NumberSequenceKeypoint.new(1, 0.15) })
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		mist.Lifetime = NumberRange.new(0.25, 0.45)
		mist.Rate = 16
		mist.Speed = NumberRange.new(0.4, 1.5)
		mist.Parent = root
		alignToVel = true
		lightBright = 0.65
	elseif visualKind == "meteor" then
		-- Real chunky 3D Volcanic Meteorite Boulder with glowing magma cracks & fire tail!
		local rockCol = Color3.fromRGB(68, 52, 48)
		local rockDark = Color3.fromRGB(48, 36, 34)
		local lavaCol = if applyTint and accentCol then accentCol else Color3.fromRGB(255, 108, 32)
		attachSubPart(m, root, "CoreRock", Vector3.new(2.1, 1.9, 1.85), rockCol, Enum.Material.Slate, Enum.PartType.Ball, CFrame.new(0, 0, 0))
		attachSubPart(m, root, "BumpA", Vector3.new(1.3, 1.15, 1.2), rockDark, Enum.Material.Slate, Enum.PartType.Block, CFrame.new(-0.65, 0.45, 0.35) * CFrame.Angles(0.5, 0.4, 0.3))
		attachSubPart(m, root, "BumpB", Vector3.new(1.15, 1.1, 1.05), rockDark, Enum.Material.Slate, Enum.PartType.Block, CFrame.new(-0.55, -0.45, -0.3) * CFrame.Angles(-0.4, 0.2, 0.6))
		attachSubPart(m, root, "MagmaFace", Vector3.new(1.38, 1.25, 1.25), lavaCol, Enum.Material.Neon, Enum.PartType.Ball, CFrame.new(0.52, 0, 0))
		attachSubPart(m, root, "MagmaCrack", Vector3.new(1.4, 0.32, 1.85), lavaCol, Enum.Material.Neon, Enum.PartType.Block, CFrame.new(0.05, 0.12, 0) * CFrame.Angles(0.25, 0, 0.45))
		local fire = Instance.new("ParticleEmitter")
		fire.Texture = "rbxasset://textures/particles/fire_main.dds"
		fire.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 242, 138)),
			ColorSequenceKeypoint.new(0.45, lavaCol),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(82, 42, 32)),
		})
		fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.4) })
		fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
		fire.Lifetime = NumberRange.new(0.25, 0.48)
		fire.Rate = 30
		fire.Speed = NumberRange.new(1, 4)
		fire.LightEmission = 0.75
		fire.Parent = root
		alignToVel = true
		lightBright = 1.6
	elseif visualKind == "airbomb" then
		-- Classic 3D Iron Aerial Bomb with red nose band & yellow crossed stabilizer fins!
		local bodyCol = if applyTint and primaryCol then primaryCol else Color3.fromRGB(48, 54, 62)
		local finCol = if applyTint and accentCol then accentCol else Color3.fromRGB(250, 206, 56)
		attachSubPart(m, root, "Body", Vector3.new(2.0, 1.18, 1.18), bodyCol, Enum.Material.Metal, Enum.PartType.Cylinder, CFrame.new(0.15, 0, 0))
		attachSubPart(m, root, "Nose", Vector3.new(0.95, 1.05, 1.05), bodyCol, Enum.Material.Metal, Enum.PartType.Ball, CFrame.new(1.02, 0, 0))
		attachSubPart(m, root, "Stripe", Vector3.new(0.32, 1.24, 1.24), Color3.fromRGB(235, 58, 48), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, CFrame.new(0.68, 0, 0))
		attachSubPart(m, root, "TailCone", Vector3.new(0.75, 0.65, 0.65), bodyCol, Enum.Material.Metal, Enum.PartType.Cylinder, CFrame.new(-0.98, 0, 0))
		attachSubPart(m, root, "FinV", Vector3.new(0.72, 1.48, 0.14), finCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, CFrame.new(-1.12, 0, 0))
		attachSubPart(m, root, "FinH", Vector3.new(0.72, 0.14, 1.48), finCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, CFrame.new(-1.12, 0, 0))
		alignToVel = true
	elseif visualKind == "mortar" then
		-- Real 3D Mini Mortar Warhead (SkyShell split projectiles!)
		local bodyCol = if applyTint and primaryCol then primaryCol else Color3.fromRGB(108, 72, 178)
		local trimCol = if applyTint and accentCol then accentCol else Color3.fromRGB(255, 214, 72)
		attachSubPart(m, root, "Shell", Vector3.new(1.65, 0.88, 0.88), bodyCol, Enum.Material.Metal, Enum.PartType.Cylinder, CFrame.new(0.05, 0, 0))
		attachSubPart(m, root, "Nose", Vector3.new(0.75, 0.82, 0.82), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(0.85, 0, 0))
		attachSubPart(m, root, "Band", Vector3.new(0.24, 0.96, 0.96), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, CFrame.new(0.28, 0, 0))
		attachSubPart(m, root, "FinV", Vector3.new(0.55, 1.18, 0.12), Color3.fromRGB(48, 42, 68), Enum.Material.Metal, Enum.PartType.Block, CFrame.new(-0.82, 0, 0))
		attachSubPart(m, root, "FinH", Vector3.new(0.55, 0.12, 1.18), Color3.fromRGB(48, 42, 68), Enum.Material.Metal, Enum.PartType.Block, CFrame.new(-0.82, 0, 0))
		alignToVel = true
	elseif visualKind == "bomblet" then
		-- Real 3D Mini Frag Bomblet (ClusterBomb sub-munitions!)
		local bodyCol = if applyTint and primaryCol then primaryCol else Color3.fromRGB(68, 74, 82)
		local bandCol = if applyTint and accentCol then accentCol else Color3.fromRGB(255, 148, 42)
		attachSubPart(m, root, "Body", Vector3.new(1.05, 1.05, 1.05), bodyCol, Enum.Material.Metal, Enum.PartType.Ball, CFrame.new(0, 0, 0))
		attachSubPart(m, root, "Band", Vector3.new(0.22, 1.14, 1.14), bandCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
		attachSubPart(m, root, "Cap", Vector3.new(0.32, 0.36, 0.36), Color3.fromRGB(44, 48, 56), Enum.Material.Metal, Enum.PartType.Cylinder, CFrame.new(0, 0.56, 0) * CFrame.Angles(0, 0, math.rad(90)))
		attachSubPart(m, root, "Pin", Vector3.new(0.22, 0.22, 0.22), Color3.fromRGB(255, 62, 48), Enum.Material.Neon, Enum.PartType.Ball, CFrame.new(0.18, 0.68, 0))
	else
		local useCol = if applyTint and primaryCol then primaryCol else fallbackColor
		attachSubPart(m, root, "Orb", Vector3.new(1.1, 1.1, 1.1), useCol, Enum.Material.Metal, Enum.PartType.Ball, CFrame.new(0, 0, 0))
	end

	if lightBright > 0 then
		local light = Instance.new("PointLight")
		light.Color = if visualKind == "icicle" then Color3.fromRGB(162, 232, 255) elseif applyTint and accentCol then accentCol else fallbackColor
		light.Brightness = lightBright
		light.Range = 9
		light.Shadows = false
		light.Parent = root
	end

	return m, alignToVel, lightBright
end

local function spawnBouncingSubMunition(startPos: Vector3, startVel: Vector3, color: Color3, cfg: any, shooter: Player, maxLife: number, gravity: number, skinDef: any?, visualKind: string?)
	local kind = visualKind or "bomblet"
	local orb, alignToVel = makeSubMunitionModel(kind, startPos, color, skinDef)
	local initCF = if alignToVel and startVel.Magnitude > 0.1
		then CFrame.new(startPos) * CFrame.Angles(0, 0, math.atan2(startVel.Y, startVel.X))
		else CFrame.new(startPos)
	orb:PivotTo(initCF)
	initProjNet(orb, startPos, startVel, Vector3.new(0, -gravity, 0), { faceVel = alignToVel, spinRate = if alignToVel then 0 else 4.0 })
	orb.Parent = workspace

	local rayParams: RaycastParams
	if cfg.TERRAIN_ONLY == true then
		-- Sky strikes pass through decorative props/characters and land on the island surface
		-- that the shared UltimateTargeting preview probes.
		rayParams = terrainQueryParams
	else
		rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		rayParams.FilterDescendantsInstances = { orb }
		rayParams.IgnoreWater = true
		rayParams.RespectCanCollide = true
	end

	local pos = startPos
	local vel = startVel
	local elapsed = 0
	local bounces = 0
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			vel = Vector3.new(vel.X, vel.Y - gravity * dt, 0)
			local step = vel * dt
			local hit = workspace:Spherecast(pos, ProjectilePhysics.SUB_RADIUS, step, rayParams)
			if hit then
				bounces += 1
				if cfg.DETONATE_ON_FIRST_HIT == true or bounces >= ProjectilePhysics.SUB_MAX_BOUNCES or elapsed >= maxLife * 0.65 then
					if conn then conn:Disconnect() end
					orb:SetAttribute("ProjActive", false)
					orb:Destroy()
					detonate(hit.Position, cfg, shooter, false)
					return true
				end
				local np, nv = ProjectilePhysics.resolveBounce("sub", vel, hit.Normal, hit.Position, ProjectilePhysics.SUB_RADIUS)
				pos, vel = np, nv
				syncProjNet(orb, pos, vel, Vector3.new(0, -gravity, 0))
			else
				pos += step
			end
			local hitBot, botY, isW = checkBottomOrWater(pos)
			if hitBot then
				if conn then conn:Disconnect() end
				orb:SetAttribute("ProjActive", false)
				orb:Destroy()
				detonate(Vector3.new(pos.X, botY, Config.PLANE_Z), cfg, shooter, isW)
				return true
			elseif elapsed >= maxLife then
				if conn then conn:Disconnect() end
				orb:SetAttribute("ProjActive", false)
				orb:Destroy()
				detonate(pos, cfg, shooter, false)
				return true
			end
			return false
		end)
		if not stopped then
			if alignToVel and vel.Magnitude > 0.2 then
				orb:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, math.atan2(vel.Y, vel.X)))
			else
				orb:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, elapsed * 4.0))
			end
		end
	end)
end

local function fireSkyShell(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.SKYSHELL
	local spec = ProjectilePhysics.getSpec("SkyShell") :: ProjectilePhysics.ProjSpec
	local skinDef = getPlayerSkin(player)
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local muzzlePos, muzzleHit = resolveSpawnPos(origin, dir2D, spec.spawnDist, spec.radius)
	if muzzleHit then
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("backblast", muzzlePos, Vector3.new(dir2D.X, dir2D.Y, 0))
		end
		for _, vxOff in { -16, 0, 16 } do
			spawnBouncingSubMunition(muzzlePos + Vector3.new(vxOff * 0.04, 0.4, 0), Vector3.new(vxOff, 18, 0), Color3.fromRGB(188, 128, 255), cfg, player, 3.8, cfg.GRAVITY * 1.15, skinDef, "mortar")
		end
		return
	end
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)
	local windAccel = (if Config.WIND.ENABLED then (ReplicatedStorage:GetAttribute("Wind") or 0) else 0) * spec.windFactor

	activeProjectileId += 1
	local myId = activeProjectileId
	local shell = createSkinnedProjModel("SkyShellProj", "SkyShell", skinDef, muzzlePos, 0.85, false)
	initProjNet(shell, muzzlePos, vel, Vector3.new(windAccel, spec.accelY, 0), { faceVel = true })
	shell.Parent = workspace

	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("backblast", muzzlePos, Vector3.new(dir2D.X, dir2D.Y, 0))
	end
	if rocketStateRemote then
		rocketStateRemote:FireAllClients("launch", myId, muzzlePos, shell)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, shell }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local pos = muzzlePos
	local elapsed = 0
	local lastSyncT = 0
	local split = false
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil

	local function doSplit(splitPos: Vector3)
		if split then return end
		split = true
		if conn then conn:Disconnect() end
		fadeProjectile(shell, myId, splitPos)
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("bounce", splitPos)
		end
		local offsets = { -16, 0, 16 }
		for _, vxOff in offsets do
			spawnBouncingSubMunition(splitPos + Vector3.new(vxOff * 0.08, -0.5, 0), Vector3.new(vel.X * 0.25 + vxOff, -26, 0), Color3.fromRGB(188, 128, 255), cfg, player, 3.8, cfg.GRAVITY * 1.15, skinDef, "mortar")
		end
	end

	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			vel = Vector3.new(vel.X + windAccel * dt, vel.Y + spec.accelY * dt, 0)
			local step = vel * dt
			local hit = workspace:Spherecast(pos, spec.radius, step, rayParams)
			if hit then
				doSplit(hit.Position)
				return true
			end
			pos += step
			-- Split automatically near apex for classic sky-shell diving bomblets!
			if elapsed >= 0.35 and vel.Y <= 2.0 then
				doSplit(pos)
				return true
			end
			local hitBot, botY, isW = checkBottomOrWater(pos)
			if hitBot then
				if conn then conn:Disconnect() end
				local wp = Vector3.new(pos.X, botY, Config.PLANE_Z)
				fadeProjectile(shell, myId, wp)
				detonate(wp, cfg, player, isW)
				return true
			elseif elapsed >= cfg.MAX_LIFETIME then
				doSplit(pos)
				return true
			end
			return false
		end)
		if not stopped then
			shell:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, math.atan2(vel.Y, vel.X)))
			if elapsed - lastSyncT >= 0.22 then
				lastSyncT = elapsed
				syncProjNet(shell, pos, vel, Vector3.new(windAccel, spec.accelY, 0))
			end
		end
	end)
end

local function fireClusterBomb(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.CLUSTER_BOMB
	local spec = ProjectilePhysics.getSpec("ClusterBomb") :: ProjectilePhysics.ProjSpec
	local skinDef = getPlayerSkin(player)
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local startPos, spawnHit = resolveSpawnPos(origin, dir2D, spec.spawnDist, spec.radius)
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)
	if spawnHit then
		vel = ProjectilePhysics.computeMuzzleHitVelocity("cluster", vel)
	end

	activeProjectileId += 1
	local myId = activeProjectileId
	local bomb, timerLabel, beacon = createGrenadeModel(startPos, "ClusterBomb", skinDef, 1.18, "3")
	bomb.Name = "ClusterBombProj"
	initProjNet(bomb, startPos, vel, Vector3.new(0, spec.accelY, 0), { spinRate = 0.25 })
	bomb.Parent = workspace

	if rocketStateRemote then
		rocketStateRemote:FireAllClients("launch", myId, startPos, bomb)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, bomb }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local miniCfg = {
		BLAST_RADIUS = cfg.MINI_BLAST_RADIUS,
		SCORCH_THICKNESS = 2.0,
		DAMAGE_RADIUS = cfg.MINI_DAMAGE_RADIUS,
		MAX_DAMAGE = cfg.MINI_MAX_DAMAGE,
		MAX_KNOCKBACK = cfg.MINI_MAX_KNOCKBACK,
	}

	local pos = startPos
	local elapsed = 0
	local settled = false
	local spin = 0
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			if elapsed >= cfg.FUSE_SECONDS then
				if conn then conn:Disconnect() end
				fadeProjectile(bomb, myId, pos)
				detonate(pos, cfg, player, false)
				for i = 1, cfg.CLUSTER_COUNT do
					local frac = (i - 1) / (cfg.CLUSTER_COUNT - 1)
					local ang = math.rad(48 + frac * 84) -- fan straight upward/sideways
					local spd = 28 + (i % 2) * 8
					spawnBouncingSubMunition(pos + Vector3.new(0, 1.2, 0), Vector3.new(math.cos(ang) * spd, math.sin(ang) * spd, 0), Color3.fromRGB(255, 168, 42), miniCfg, player, 2.8, cfg.GRAVITY * 0.9, skinDef, "bomblet")
				end
				return true
			end
			if not settled then
				vel = Vector3.new(vel.X, vel.Y + spec.accelY * dt, 0)
				local step = vel * dt
				local hit = workspace:Spherecast(pos, spec.radius, step, rayParams)
				if hit then
					local np, nv, isSettled = ProjectilePhysics.resolveBounce("cluster", vel, hit.Normal, hit.Position, spec.radius)
					pos, vel, settled = np, nv, isSettled
					if settled then
						syncProjNet(bomb, pos, Vector3.zero, Vector3.zero)
					else
						syncProjNet(bomb, pos, vel, Vector3.new(0, spec.accelY, 0))
					end
				else
					pos += step
				end
				spin += vel.X * dt * 0.25
			end
			local hitBot, botY, isW = checkBottomOrWater(pos)
			if hitBot then
				if conn then conn:Disconnect() end
				local wp = Vector3.new(pos.X, botY, Config.PLANE_Z)
				fadeProjectile(bomb, myId, wp)
				detonate(wp, cfg, player, isW)
				return true
			end
			return false
		end)
		if not stopped then
			local remaining = math.max(0, cfg.FUSE_SECONDS - elapsed)
			timerLabel.Text = tostring(math.max(1, math.ceil(remaining)))
			beacon.Color = if math.sin(elapsed * 16) > 0 then Color3.fromRGB(255, 224, 72) else Color3.fromRGB(255, 62, 42)
			if not settled then
				bomb:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, spin))
			end
		end
	end)
end

local function fireRubberBomb(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.RUBBER_BOMB
	local spec = ProjectilePhysics.getSpec("RubberBomb") :: ProjectilePhysics.ProjSpec
	local skinDef = getPlayerSkin(player)
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local startPos, spawnHit = resolveSpawnPos(origin, dir2D, spec.spawnDist, spec.radius)
	if spawnHit then
		-- A glass bottle breaks immediately if the throw starts against terrain.
		detonate(spawnHit.Position, cfg, player, false)
		return
	end
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)

	activeProjectileId += 1
	local myId = activeProjectileId
	-- No fuse timer: this is a glass Molotov, not a timed grenade.
	local bomb = createSkinnedProjModel("RubberBombProj", "RubberBomb", skinDef, startPos, 1.2, false)
	bomb.Name = "RubberBombProj"
	initProjNet(bomb, startPos, vel, Vector3.new(0, spec.accelY, 0), { spinRate = 0.55 })
	bomb.Parent = workspace

	if rocketStateRemote then
		rocketStateRemote:FireAllClients("launch", myId, startPos, bomb)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, bomb }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local pos = startPos
	local elapsed = 0
	local spin = 0
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			vel = Vector3.new(vel.X, vel.Y + spec.accelY * dt, 0)
			local step = vel * dt
			local hit = workspace:Spherecast(pos, spec.radius, step, rayParams)
			if hit then
				if conn then
					conn:Disconnect()
					conn = nil
				end
				local hp = Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z)
				fadeProjectile(bomb, myId, hp)
				detonate(hp, cfg, player, false)
				return true
			end
			pos += step
			spin += vel.X * dt * 0.8
			local hitBotRB, botYRB, isWRB = checkBottomOrWater(pos)
			if hitBotRB then
				if conn then
					conn:Disconnect()
					conn = nil
				end
				local wp = Vector3.new(pos.X, botYRB, Config.PLANE_Z)
				fadeProjectile(bomb, myId, wp)
				detonate(wp, cfg, player, isWRB)
				return true
			end
			-- Safety fuse only for throws that never touch terrain or water.
			if elapsed >= cfg.FUSE_SECONDS then
				if conn then
					conn:Disconnect()
					conn = nil
				end
				fadeProjectile(bomb, myId, pos)
				detonate(pos, cfg, player, false)
				return true
			end
			return false
		end)
		if not stopped then
			bomb:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, spin))
		end
	end)
end

local function swingRocketFist(player: Player, char: Model, hrp: BasePart, dir2D: Vector2)
	local cfg = Config.ROCKET_FIST
	local aim = Vector3.new(dir2D.X, math.max(0.15, dir2D.Y), 0).Unit
	local center0 = Vector3.new(hrp.Position.X, hrp.Position.Y, Config.PLANE_Z) + aim * (cfg.RANGE * 0.55)
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("rocket_fist_fx", center0, aim)
	end
	task.delay(cfg.WINDUP, function()
		if not char.Parent or not hrp.Parent then return end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return end
		local v = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(v.X + aim.X * 14, math.max(v.Y, cfg.SELF_HOP_VY), 0)
		local center = Vector3.new(hrp.Position.X, hrp.Position.Y, Config.PLANE_Z) + aim * (cfg.RANGE * 0.55)
		local overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Exclude
		overlapParams.FilterDescendantsInstances = { char }
		overlapParams.MaxParts = 48
		local seen: { [Model]: boolean } = {}
		local damageHits = {}
		for _, part in workspace:GetPartBoundsInBox(CFrame.new(center), Vector3.new(cfg.RANGE, 8.2, 10), overlapParams) do
			local model = part:FindFirstAncestorOfClass("Model")
			if model and not seen[model] then
				seen[model] = true
				local thum = model:FindFirstChildOfClass("Humanoid")
				local thrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
				if thum and thrp and thum.Health > 0 then
					thum:TakeDamage(cfg.DAMAGE)
					if thum.Health <= 0 then
						fireKillFinisher(model, player, thrp.Position)
					end
					local rx = if math.abs(aim.X) > 0.15 then math.sign(aim.X) else 1
					local launchDir = Vector3.new(rx, 0.42, 0).Unit
					thrp.AssemblyLinearVelocity = launchDir * cfg.KNOCKBACK_SPEED
					local tp = Players:GetPlayerFromCharacter(model)
					table.insert(damageHits, {
						pos = thrp.Position + Vector3.new(0, 3.6, 0),
						amount = cfg.DAMAGE,
						label = "หมัดจรวด!",
						userId = tp and tp.UserId or 0,
					})
				end
			end
		end
		if #damageHits > 0 and feedbackFXRemote then
			feedbackFXRemote:FireAllClients("bat_hit", center, damageHits)
		end
	end)
end

local function swingShovel(player: Player, char: Model, hrp: BasePart, dir2D: Vector2)
	local cfg = Config.SHOVEL
	local aim = Vector3.new(dir2D.X, dir2D.Y, 0).Unit
	local digPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.3, Config.PLANE_Z) + aim * (cfg.RANGE * 0.65)
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("shovel_dig", digPos, aim)
	end
	task.delay(cfg.WINDUP, function()
		if not char.Parent or not hrp.Parent then return end
		TerrainService.carveCrater(digPos, cfg.DIG_RADIUS, cfg.SCORCH_THICKNESS)
		local overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Exclude
		overlapParams.FilterDescendantsInstances = { char }
		overlapParams.MaxParts = 32
		local seen: { [Model]: boolean } = {}
		local damageHits = {}
		for _, part in workspace:GetPartBoundsInBox(CFrame.new(digPos), Vector3.new(cfg.RANGE, 6.5, 10), overlapParams) do
			local model = part:FindFirstAncestorOfClass("Model")
			if model and not seen[model] then
				seen[model] = true
				local thum = model:FindFirstChildOfClass("Humanoid")
				local thrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
				if thum and thrp and thum.Health > 0 then
					thum:TakeDamage(cfg.DAMAGE)
					if thum.Health <= 0 then
						fireKillFinisher(model, player, thrp.Position)
					end
					local sx = if math.abs(aim.X) > 0.15 then math.sign(aim.X) else 1
					thrp.AssemblyLinearVelocity = Vector3.new(sx, 0.36, 0).Unit * cfg.KNOCKBACK_SPEED
					local tp = Players:GetPlayerFromCharacter(model)
					table.insert(damageHits, {
						pos = thrp.Position + Vector3.new(0, 3.0, 0),
						amount = cfg.DAMAGE,
						label = "ขุด!",
						userId = tp and tp.UserId or 0,
					})
				end
			end
		end
		if #damageHits > 0 and feedbackFXRemote then
			feedbackFXRemote:FireAllClients("bat_hit", digPos, damageHits)
		end
	end)
end

local function fireTurboChicken(player: Player, char: Model, hrp: BasePart, dir2D: Vector2)
	local cfg = Config.TURBO_CHICKEN
	local skinDef = getPlayerSkin(player)
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + 1.0, Config.PLANE_Z)
	local startPos, spawnHit = resolveSpawnPos(origin, dir2D, 3.8, cfg.PROJECTILE_RADIUS)
	if spawnHit then
		detonate(spawnHit.Position, cfg, player, false)
		return
	end
	local vel = Vector3.new(dir2D.X, dir2D.Y, 0) * cfg.SPEED
	local steerDir = dir2D

	local chicken = createSkinnedProjModel("TurboChickenProj", "TurboChicken", skinDef, startPos, 1.28, false)
	initProjNet(chicken, startPos, vel, Vector3.zero, { faceVel = true })
	chicken.Parent = workspace

	activeProjectileId += 1
	local myId = activeProjectileId
	if rocketStateRemote then
		rocketStateRemote:FireAllClients("launch", myId, startPos, chicken)
	end
	if feedbackFXRemote then
		feedbackFXRemote:FireClient(player, "chicken_launch")
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, chicken }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local pos = startPos
	local elapsed = 0
	local lastSyncT = 0
	local finished = false
	local conn: RBXScriptConnection? = nil

	local function finish(finalPos: Vector3, isWater: boolean)
		if finished then return end
		finished = true
		if conn then conn:Disconnect() end
		if activeControllables[player.UserId] and activeControllables[player.UserId].kind == "chicken" then
			activeControllables[player.UserId] = nil
		end
		if feedbackFXRemote then
			feedbackFXRemote:FireClient(player, "chicken_done")
		end
		fadeProjectile(chicken, myId, finalPos)
		detonate(finalPos, cfg, player, isWater)
	end

	activeControllables[player.UserId] = {
		kind = "chicken",
		detonate = function()
			finish(pos, false)
		end,
		steer = function(d: Vector2)
			if d.Magnitude > 0.1 then
				steerDir = d.Unit
			end
		end,
	}

	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed > 0.45 then
			rayParams.FilterDescendantsInstances = { chicken }
		end
		local curAng = math.atan2(vel.Y, vel.X)
		local targetAng = math.atan2(steerDir.Y, steerDir.X)
		local diff = (targetAng - curAng + math.pi) % (math.pi * 2) - math.pi
		local newAng = curAng + math.clamp(diff, -cfg.TURN_RATE * dt, cfg.TURN_RATE * dt)
		vel = Vector3.new(math.cos(newAng), math.sin(newAng), 0) * cfg.SPEED
		local step = vel * dt
		local hit = workspace:Spherecast(pos, cfg.PROJECTILE_RADIUS, step, rayParams)
		if hit then
			finish(hit.Position, false)
			return
		end
		pos += step
		chicken:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, newAng))
		if elapsed - lastSyncT >= 0.06 then
			lastSyncT = elapsed
			syncProjNet(chicken, pos, vel, Vector3.zero)
		end
		local hitBotTC, botYTC, isWTC = checkBottomOrWater(pos)
		if hitBotTC then
			finish(Vector3.new(pos.X, botYTC, Config.PLANE_Z), isWTC)
		elseif elapsed >= cfg.MAX_LIFETIME or math.abs(pos.X) > 210 then
			finish(pos, false)
		end
	end)
end

local function fireRubberDuck(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.RUBBER_DUCK
	local spec = ProjectilePhysics.getSpec("RubberDuck") :: ProjectilePhysics.ProjSpec
	local skinDef = getPlayerSkin(player)
	local sign = if dir2D.X >= 0 then 1 else -1
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local startPos = resolveSpawnPos(origin, ProjectilePhysics.getSpawnDir(spec, dir2D), spec.spawnDist, spec.radius)
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)

	local duck, timerLabel = createSkinnedProjModel("RubberDuckProj", "RubberDuck", skinDef, startPos, 1.24, true, "5")
	initProjNet(duck, startPos, vel, Vector3.new(0, spec.accelY, 0), { yaw = if sign >= 0 then 0 else math.pi, waddle = math.rad(10) })
	duck.Parent = workspace

	activeProjectileId += 1
	local myId = activeProjectileId
	if rocketStateRemote then
		rocketStateRemote:FireAllClients("launch", myId, startPos, duck)
	end
	if feedbackFXRemote then
		feedbackFXRemote:FireClient(player, "duck_launch")
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char, duck }
	rayParams.IgnoreWater = true
	rayParams.RespectCanCollide = true

	local pos = startPos
	local elapsed = 0
	local walkDir = sign
	local finished = false
	local hopTimer = 0
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil

	local function finish(finalPos: Vector3, isWater: boolean)
		if finished then return end
		finished = true
		if conn then conn:Disconnect() end
		if activeControllables[player.UserId] and activeControllables[player.UserId].kind == "duck" then
			activeControllables[player.UserId] = nil
		end
		if feedbackFXRemote then
			feedbackFXRemote:FireClient(player, "duck_done")
		end
		fadeProjectile(duck, myId, finalPos)
		detonate(finalPos, cfg, player, isWater)
	end

	activeControllables[player.UserId] = {
		kind = "duck",
		detonate = function()
			finish(pos, false)
		end,
	}

	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			hopTimer += dt
			if elapsed >= cfg.FUSE_SECONDS then
				finish(pos, false)
				return true
			end
			vel = Vector3.new(vel.X, vel.Y + spec.accelY * dt, 0)
			local step = vel * dt
			local hit = workspace:Spherecast(pos, spec.radius, step, rayParams)
			if hit then
				local np, nv, _, nw, consumedHop = ProjectilePhysics.resolveBounce("duck", vel, hit.Normal, hit.Position, spec.radius, walkDir, hopTimer > 0.35)
				pos, vel, walkDir = np, nv, nw
				if consumedHop then hopTimer = 0 end
				syncProjNet(duck, pos, vel, Vector3.new(0, spec.accelY, 0), if walkDir >= 0 then 0 else math.pi)
			else
				pos += step
			end
			local hitBotRD, botYRD, isWRD = checkBottomOrWater(pos)
			if hitBotRD then
				finish(Vector3.new(pos.X, botYRD, Config.PLANE_Z), isWRD)
				return true
			end
			return false
		end)
		if not stopped then
			local rem = math.max(0, cfg.FUSE_SECONDS - elapsed)
			if timerLabel then
				timerLabel.Text = tostring(math.max(1, math.ceil(rem)))
			end
			local yaw = if walkDir >= 0 then 0 else math.pi
			local waddle = math.sin(elapsed * 14) * math.rad(10)
			duck:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw, waddle))
		end
	end)
end

local function placeLandMine(player: Player, char: Model, hrp: BasePart, dir2D: Vector2)
	local sign = if dir2D.X >= 0 then 1 else -1
	local dropPos = resolveSpawnPos(Vector3.new(hrp.Position.X, hrp.Position.Y + 1.4, Config.PLANE_Z), Vector2.new(sign, 0), 4.5, 0.9)
	if placeMineHook then
		placeMineHook(dropPos, 1.4, getPlayerSkin(player))
	end
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("mine_placed", dropPos)
	end
end

local function callAirDrop(player: Player, target2D: Vector2?)
	local cfg = Config.AIR_DROP
	local skinDef = getPlayerSkin(player)
	local applyTint, primaryCol, accentCol, primaryMat, accentMat = WeaponModels.getSkinStyle(skinDef, nil)
	local tx = if target2D and target2D.X == target2D.X then math.clamp(target2D.X, -cfg.MAX_X, cfg.MAX_X) else 0
	local plan = UltimateTargeting.plan("AirDrop", tx, ReplicatedStorage:GetAttribute("Wind") or 0, ultimateProbe)
	local shots = plan.shots
	local firstReleaseX, lastReleaseX = math.huge, -math.huge
	for _, shot in ipairs(shots) do
		firstReleaseX = math.min(firstReleaseX, shot.startPos.X)
		lastReleaseX = math.max(lastReleaseX, shot.startPos.X)
	end

	-- Stylized Blender Heavy Bomber Plane flying left -> right across upper sky (tinted & skinned!)
	local plane = Instance.new("Model")
	plane.Name = "AirDropPlane"
	local fus = Instance.new("Part")
	fus.Name = "Fuselage"
	fus.Size = Vector3.new(0.5, 0.5, 0.5)
	fus.Transparency = 1
	fus.Anchored = true
	fus.CanCollide = false
	fus.CanQuery = false
	fus.CanTouch = false
	fus.Parent = plane
	plane.PrimaryPart = fus
	local usedPlaneMesh = WeaponMeshData.attachToPivot(plane, fus, "Prop_BomberPlane", 2.95, false, true)
	if usedPlaneMesh then
		WeaponMeshData.applyPaletteAndSkin(plane, "Prop_BomberPlane", skinDef, applyTint, primaryCol, accentCol, primaryMat, accentMat, nil)
	else
		fus.Transparency = 0
		fus.Size = Vector3.new(13.5, 3.2, 3.2)
		fus.Color = primaryCol or Color3.fromRGB(228, 56, 48)
		fus.Material = primaryMat
		weldTo(fus, makePart(plane, "Nose", Vector3.new(2.8, 3.0, 3.0), accentCol or Color3.fromRGB(250, 214, 72), accentMat, Enum.PartType.Ball), CFrame.new(6.8, 0, 0))
		weldTo(fus, makePart(plane, "PropDisc", Vector3.new(0.35, 5.2, 5.2), Color3.fromRGB(238, 246, 255), Enum.Material.Neon, Enum.PartType.Cylinder), CFrame.new(8.2, 0, 0), 0.52)
		weldTo(fus, makePart(plane, "Cockpit", Vector3.new(3.6, 1.5, 2.2), Color3.fromRGB(96, 206, 255), Enum.Material.Glass, Enum.PartType.Block), CFrame.new(2.8, 1.7, 0), 0.25)
		weldTo(fus, makePart(plane, "Wing", Vector3.new(4.2, 0.55, 14.5), Color3.fromRGB(242, 246, 255), Enum.Material.SmoothPlastic), CFrame.new(0.4, 0.15, 0))
		weldTo(fus, makePart(plane, "BombPodL", Vector3.new(3.4, 1.1, 1.1), Color3.fromRGB(48, 52, 62), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0.4, -1.65, 2.8))
		weldTo(fus, makePart(plane, "BombPodR", Vector3.new(3.4, 1.1, 1.1), Color3.fromRGB(48, 52, 62), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0.4, -1.65, -2.8))
		weldTo(fus, makePart(plane, "Tail", Vector3.new(2.8, 3.6, 0.5), accentCol or Color3.fromRGB(250, 214, 72), accentMat), CFrame.new(-5.8, 1.8, 0))
		local tailLight = makePart(plane, "Beacon", Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(255, 62, 52), Enum.Material.Neon, Enum.PartType.Ball)
		weldTo(fus, tailLight, CFrame.new(-6.6, 3.4, 0))
	end
	local trailAtt = Instance.new("Attachment")
	trailAtt.Position = Vector3.new(-8.2, 0, 0)
	trailAtt.Parent = fus
	local contrail = Instance.new("ParticleEmitter")
	contrail.Texture = "rbxasset://textures/particles/smoke_main.dds"
	contrail.Color = ColorSequence.new(Color3.fromRGB(248, 250, 255))
	contrail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3.8) })
	contrail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	contrail.Lifetime = NumberRange.new(0.65, 1.1)
	contrail.Rate = 28
	contrail.Speed = NumberRange.new(1, 3)
	contrail.Parent = trailAtt
	if applyTint then
		WeaponModels.applySkinSilhouettes(plane, fus, skinDef, false, true, nil)
	end

	local startX = math.min(-150, firstReleaseX - 8)
	local endX = math.max(185, lastReleaseX + 50)
	local x = startX
	local startPlanePos = Vector3.new(startX, cfg.PLANE_Y, Config.PLANE_Z)
	plane:PivotTo(CFrame.new(startPlanePos))
	initProjNet(plane, startPlanePos, Vector3.new(cfg.PLANE_SPEED, 0, 0), Vector3.zero)
	plane.Parent = workspace

	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("ult_airdrop", Vector3.new(tx, 10, Config.PLANE_Z), plane)
	end

	local dropped: { [number]: boolean } = {}
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(dt)
		x += cfg.PLANE_SPEED * dt
		plane:PivotTo(CFrame.new(x, cfg.PLANE_Y, Config.PLANE_Z))
		for _, shot in ipairs(shots) do
			if not dropped[shot.index] and x >= shot.startPos.X then
				dropped[shot.index] = true
				spawnBouncingSubMunition(shot.startPos, shot.startVel, Color3.fromRGB(255, 82, 52), cfg, player, 5.2, cfg.GRAVITY, skinDef, "airbomb")
			end
		end
		if x >= endX then
			if conn then conn:Disconnect() end
			plane:SetAttribute("ProjActive", false)
			plane:Destroy()
		end
	end)
end

local function spawnFirePool(startPos: Vector3, startVel: Vector3, shooter: Player, skinDef: any?, detonateOnLand: boolean?, windAccel: number?)
	local cfg = Config.FIRE_RAIN
	local applyTint, primaryCol, accentCol = WeaponModels.getSkinStyle(skinDef, nil)
	local coreCol = if applyTint and accentCol then accentCol else Color3.fromRGB(255, 138, 32)
	local gx = windAccel or 0
	local grav = cfg.GRAVITY or 64
	-- Real sculpted cracked lava/ember rock crust instead of plain floating ball!
	local pool = Instance.new("Model")
	pool.Name = "FirePool"
	local pRoot = Instance.new("Part")
	pRoot.Name = "Root"
	pRoot.Size = Vector3.new(0.4, 0.4, 0.4)
	pRoot.Transparency = 1
	pRoot.Anchored = true
	pRoot.CanCollide = false
	pRoot.CanQuery = false
	pRoot.CanTouch = false
	pRoot.CFrame = CFrame.new(startPos)
	pRoot.Parent = pool
	pool.PrimaryPart = pRoot
	if WeaponMeshData.attachToPivot(pool, pRoot, "Proj_FirePool", 1.18, false, false) then
		WeaponMeshData.applyPaletteAndSkin(pool, "Proj_FirePool", skinDef, applyTint, primaryCol, accentCol, nil, nil, nil)
	else
		pRoot.Transparency = 0
		pRoot.Shape = Enum.PartType.Cylinder
		pRoot.Size = Vector3.new(0.45, 1.9, 1.5)
		pRoot.Color = Color3.fromRGB(58, 34, 24)
		pRoot.Material = Enum.Material.Slate
		pRoot.CFrame = CFrame.new(startPos) * CFrame.Angles(0, 0, math.rad(90))
		attachSubPart(pool, pRoot, "MoltenGlow", Vector3.new(0.28, 1.25, 1.05), coreCol, Enum.Material.Neon, Enum.PartType.Cylinder, CFrame.new(0.14, 0, 0), 0.1)
	end
	local light = Instance.new("PointLight")
	light.Color = coreCol
	light.Brightness = 1.6
	light.Range = 12
	light.Parent = pRoot

	local flame = Instance.new("ParticleEmitter")
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.Color = if applyTint and accentCol
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 252, 220)),
			ColorSequenceKeypoint.new(0.5, accentCol),
			ColorSequenceKeypoint.new(1, primaryCol or Color3.fromRGB(168, 32, 18)),
		})
		else ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 120)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 118, 28)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 32, 18)),
		})
	flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0.35) })
	flame.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	flame.Lifetime = NumberRange.new(0.28, 0.55)
	flame.Rate = 28
	flame.Speed = NumberRange.new(2, 6)
	flame.LightEmission = 0.8
	flame.Parent = pool.PrimaryPart
	initProjNet(pool, startPos, startVel, Vector3.new(gx, -grav, 0))
	pool.Parent = workspace

	local pos = startPos
	local vel = startVel
	local grounded = false
	local burnTime = 0
	local tickAccum = 0
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(dt)
		if not grounded then
			vel = Vector3.new(vel.X + gx * dt, vel.Y - grav * dt, 0)
			local step = vel * dt
			local hit = workspace:Raycast(pos, step, terrainQueryParams)
			if hit then
				grounded = true
				pos = Vector3.new(hit.Position.X, hit.Position.Y + 0.35, Config.PLANE_Z)
				pool:PivotTo(CFrame.new(pos))
				syncProjNet(pool, pos, Vector3.zero, Vector3.zero)
				if detonateOnLand then
					detonate(Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z), cfg, shooter, false)
				end
			else
				pos += step
				pool:PivotTo(CFrame.new(pos))
			end
			local hitBotFP = checkBottomOrWater(pos)
			if hitBotFP then
				if conn then conn:Disconnect() end
				pool:SetAttribute("ProjActive", false)
				pool:Destroy()
				return
			end
		else
			burnTime += dt
			tickAccum += dt
			if tickAccum >= cfg.BURN_TICK then
				tickAccum = 0
				-- Tick damage against nearby Match players & practice bots
				local function checkModel(m: Model)
					local hrp = m:FindFirstChild("HumanoidRootPart") :: BasePart?
					local hum = m:FindFirstChildOfClass("Humanoid")
					if hrp and hum and hum.Health > 0 then
						if Vector2.new(hrp.Position.X - pos.X, hrp.Position.Y - pos.Y).Magnitude <= cfg.BURN_RADIUS then
							hum:TakeDamage(cfg.BURN_DAMAGE)
							applyBurnStatus(m, cfg.BURN_STATUS_DURATION, cfg.BURN_STATUS_DPS, shooter)
							if hum.Health <= 0 then
								fireKillFinisher(m, shooter, hrp.Position)
							end
							if feedbackFXRemote then
								feedbackFXRemote:FireAllClients("fire_tick", hrp.Position + Vector3.new(0, 2.8, 0), cfg.BURN_DAMAGE, "burn")
							end
						end
					end
				end
				for _, p in Players:GetPlayers() do
					if p:GetAttribute("GameState") == "Match" and p.Character then
						checkModel(p.Character)
					end
				end
				local bf = workspace:FindFirstChild("BoomBots")
				if bf then
					for _, b in bf:GetChildren() do
						if b:IsA("Model") then checkModel(b) end
					end
				end
			end
			if burnTime >= cfg.BURN_DURATION then
				if conn then conn:Disconnect() end
				flame.Enabled = false
				light.Enabled = false
				pool:SetAttribute("ProjActive", false)
				pool:Destroy()
			end
		end
	end)
end

local function callFireRain(player: Player, target2D: Vector2?)
	local cfg = Config.FIRE_RAIN
	local skinDef = getPlayerSkin(player)
	local tx = if target2D and target2D.X == target2D.X then math.clamp(target2D.X, -cfg.MAX_X, cfg.MAX_X) else 0
	local plan = UltimateTargeting.plan("FireRain", tx, ReplicatedStorage:GetAttribute("Wind") or 0, ultimateProbe)

	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("ult_firerain", tx, cfg.SPREAD_X)
	end

	task.delay(0.75, function()
		for i = 1, cfg.FLAME_COUNT do
			task.delay((i - 1) * 0.18, function()
				local shot = plan.shots[i]
				if not shot then return end
				local craterDrop = (i == 2 or i == 4 or i == 6)
				spawnFirePool(shot.startPos, shot.startVel, player, skinDef, craterDrop, shot.accel.X)
			end)
		end
	end)
end

local function useSkipTurn(player: Player, hrp: BasePart)
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("skip_turn", hrp.Position + Vector3.new(0, 3.8, 0))
	end
end

-- ==========================================================
-- 12 Additional Arsenal Weapons (fills all 30/30 grid slots!)
-- ==========================================================
local function fireTwinRocket(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.TWIN_ROCKET
	local spec = ProjectilePhysics.getSpec("TwinRocket") :: ProjectilePhysics.ProjSpec
	local skinDef = getPlayerSkin(player)
	local speed = ProjectilePhysics.getLaunchSpeed(spec, clampedPower)
	local windAccel = (if Config.WIND.ENABLED then (ReplicatedStorage:GetAttribute("Wind") or 0) else 0) * spec.windFactor
	local muzzleBase = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("backblast", muzzleBase + Vector3.new(dir2D.X, dir2D.Y, 0) * 4.2, Vector3.new(dir2D.X, dir2D.Y, 0))
	end
	for idx, side in { -1, 1 } do
		local pos, d2, muzzleHit = ProjectilePhysics.getTwinRocketBranch(muzzleBase, dir2D, side, terrainQueryParams)
		if muzzleHit then
			detonate(muzzleHit.Position, cfg, player, false)
			continue
		end
		local vel = Vector3.new(d2.X * speed, d2.Y * speed, 0)
		activeProjectileId += 1
		local myId = activeProjectileId
		local rocket = createRocketModel(pos, vel, false, skinDef)
		rocket.Name = "TwinRocketProj"
		initProjNet(rocket, pos, vel, Vector3.new(windAccel, spec.accelY, 0), { faceVel = true })
		rocket.Parent = workspace
		if idx == 1 and rocketStateRemote then
			rocketStateRemote:FireAllClients("launch", myId, pos, rocket)
		end
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = { char, rocket }
		rp.IgnoreWater = true
		rp.RespectCanCollide = true
		local elapsed = 0
		local lastSyncT = 0
		local accum = { t = 0 }
		local conn: RBXScriptConnection? = nil
		conn = RunService.Heartbeat:Connect(function(frameDt)
			local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
				elapsed += dt
				if elapsed > 0.5 then rp.FilterDescendantsInstances = { rocket } end
				vel = Vector3.new(vel.X + windAccel * dt, vel.Y + spec.accelY * dt, 0)
				local step = vel * dt
				local hit = workspace:Spherecast(pos, spec.radius, step, rp)
				if hit then
					if conn then conn:Disconnect() end
					fadeProjectile(rocket, myId, hit.Position)
					detonate(hit.Position, cfg, player, false)
					return true
				end
				pos += step
				if pos.Y <= Config.WATER_TOP_Y then
					if conn then conn:Disconnect() end
					local wp = Vector3.new(pos.X, Config.WATER_TOP_Y, Config.PLANE_Z)
					fadeProjectile(rocket, myId, wp)
					detonate(wp, cfg, player, true)
					return true
				elseif math.abs(pos.X) > 220 or elapsed >= cfg.MAX_LIFETIME then
					if conn then conn:Disconnect() end
					fadeProjectile(rocket, myId, pos)
					detonate(pos, cfg, player, false)
					return true
				end
				return false
			end)
			if not stopped then
				rocket:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, math.atan2(vel.Y, vel.X)))
				if elapsed - lastSyncT >= 0.22 then
					lastSyncT = elapsed
					syncProjNet(rocket, pos, vel, Vector3.new(windAccel, spec.accelY, 0))
				end
			end
		end)
	end
end

local function fireDrillShell(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.DRILL_SHELL
	local spec = ProjectilePhysics.getSpec("DrillShell") :: ProjectilePhysics.ProjSpec
	local skinDef = getPlayerSkin(player)
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local pos, muzzleHit = resolveSpawnPos(origin, dir2D, spec.spawnDist, spec.radius)
	if muzzleHit then
		pos = Vector3.new(muzzleHit.Position.X, muzzleHit.Position.Y, Config.PLANE_Z)
	end
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)
	local windAccel = (if Config.WIND.ENABLED then (ReplicatedStorage:GetAttribute("Wind") or 0) else 0) * spec.windFactor
	local drill = createSkinnedProjModel("DrillShellProj", "DrillShell", skinDef, pos, 0.92, false)
	initProjNet(drill, pos, vel, Vector3.new(windAccel, spec.accelY, 0), { faceVel = true })
	drill.Parent = workspace
	activeProjectileId += 1
	local myId = activeProjectileId
	if rocketStateRemote then rocketStateRemote:FireAllClients("launch", myId, pos, drill) end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { char, drill }
	rp.IgnoreWater = true
	rp.RespectCanCollide = true
	local elapsed = 0
	local drilling = false
	local drillLeft = cfg.DRILL_DURATION
	local drillDir = vel.Unit
	local carveAccum = 0
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			if not drilling then
				vel = Vector3.new(vel.X + windAccel * dt, vel.Y + spec.accelY * dt, 0)
				local step = vel * dt
				local hit = workspace:Spherecast(pos, spec.radius, step, rp)
				if hit then
					drilling = true
					drillDir = if vel.Magnitude > 0.1 then vel.Unit else Vector3.new(dir2D.X, dir2D.Y, 0)
					pos = Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z)
					syncProjNet(drill, pos, drillDir * ProjectilePhysics.DRILL_SPEED, Vector3.zero)
					if feedbackFXRemote then feedbackFXRemote:FireAllClients("shovel_dig", pos, drillDir) end
				else
					pos += step
				end
			else
				drillLeft -= dt
				carveAccum += dt
				pos += drillDir * (ProjectilePhysics.DRILL_SPEED * dt)
				if carveAccum >= 0.1 then
					carveAccum = 0
					TerrainService.carveCrater(pos, cfg.DRILL_RADIUS, 1.2)
				end
				if drillLeft <= 0 then
					if conn then conn:Disconnect() end
					fadeProjectile(drill, myId, pos)
					detonate(pos, cfg, player, false)
					return true
				end
			end
			local hitBotDS, botYDS, isWDS = checkBottomOrWater(pos)
			if hitBotDS then
				if conn then conn:Disconnect() end
				local wp = Vector3.new(pos.X, botYDS, Config.PLANE_Z)
				fadeProjectile(drill, myId, wp)
				detonate(wp, cfg, player, isWDS)
				return true
			elseif elapsed >= cfg.MAX_LIFETIME then
				if conn then conn:Disconnect() end
				fadeProjectile(drill, myId, pos)
				detonate(pos, cfg, player, false)
				return true
			end
			return false
		end)
		if not stopped then
			drill:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, math.atan2(drillDir.Y, drillDir.X)))
		end
	end)
end

local function fireStickyBomb(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.STICKY_BOMB
	local spec = ProjectilePhysics.getSpec("StickyBomb") :: ProjectilePhysics.ProjSpec
	local skinDef = getPlayerSkin(player)
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local pos, spawnHit = resolveSpawnPos(origin, dir2D, spec.spawnDist, spec.radius)
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)
	local bomb, timerLabel, beacon = createGrenadeModel(pos, "StickyBomb", skinDef, 1.2, "3")
	bomb.Name = "StickyBombProj"
	initProjNet(bomb, pos, if spawnHit then Vector3.zero else vel, if spawnHit then Vector3.zero else Vector3.new(0, spec.accelY, 0), { spinRate = 0.2 })
	bomb.Parent = workspace
	activeProjectileId += 1
	local myId = activeProjectileId
	if rocketStateRemote then rocketStateRemote:FireAllClients("launch", myId, pos, bomb) end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { char, bomb }
	rp.IgnoreWater = true
	rp.RespectCanCollide = true
	local elapsed = 0
	local stuckPart: BasePart? = nil
	local stuckOffset = Vector3.zero
	local stuck = (spawnHit ~= nil)
	local accum = { t = 0 }
	if stuck and feedbackFXRemote then
		feedbackFXRemote:FireAllClients("bounce", pos)
	end
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			if elapsed >= cfg.FUSE_SECONDS then
				if conn then conn:Disconnect() end
				fadeProjectile(bomb, myId, pos)
				detonate(pos, cfg, player, false)
				return true
			end
			if not stuck then
				vel = Vector3.new(vel.X, vel.Y + spec.accelY * dt, 0)
				local step = vel * dt
				local hit = workspace:Spherecast(pos, spec.radius, step, rp)
				if hit then
					stuck = true
					pos = Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z)
					if hit.Instance and hit.Instance:IsA("BasePart") and not hit.Instance:IsDescendantOf(TerrainService.getIslandFolder()) then
						stuckPart = hit.Instance
						stuckOffset = hit.Instance.CFrame:PointToObjectSpace(pos)
					end
					syncProjNet(bomb, pos, Vector3.zero, Vector3.zero)
					if feedbackFXRemote then feedbackFXRemote:FireAllClients("bounce", pos) end
				else
					pos += step
				end
			elseif stuckPart and stuckPart.Parent then
				local wp = stuckPart.CFrame:PointToWorldSpace(stuckOffset)
				pos = Vector3.new(wp.X, wp.Y, Config.PLANE_Z)
				syncProjNet(bomb, pos, Vector3.zero, Vector3.zero)
			end
			local hitBot, botY, isW = checkBottomOrWater(pos)
			if hitBot then
				if conn then conn:Disconnect() end
				local wp = Vector3.new(pos.X, botY, Config.PLANE_Z)
				fadeProjectile(bomb, myId, wp)
				detonate(wp, cfg, player, isW)
				return true
			end
			return false
		end)
		if not stopped then
			local rem = math.max(0, cfg.FUSE_SECONDS - elapsed)
			timerLabel.Text = tostring(math.max(1, math.ceil(rem)))
			beacon.Color = if math.sin(elapsed * 20) > 0 then Color3.fromRGB(255, 250, 120) else Color3.fromRGB(128, 255, 62)
			bomb:PivotTo(CFrame.new(pos))
		end
	end)
end

local function fireMagnetBomb(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.MAGNET_BOMB
	local spec = ProjectilePhysics.getSpec("MagnetBomb") :: ProjectilePhysics.ProjSpec
	local skinDef = getPlayerSkin(player)
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local pos = resolveSpawnPos(origin, dir2D, spec.spawnDist, spec.radius)
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)
	local bomb, timerLabel, beacon = createGrenadeModel(pos, "MagnetBomb", skinDef, 1.18, "3")
	bomb.Name = "MagnetBombProj"
	initProjNet(bomb, pos, vel, Vector3.new(0, spec.accelY, 0), { spinRate = 0.16 })
	bomb.Parent = workspace
	activeProjectileId += 1
	local myId = activeProjectileId
	if rocketStateRemote then rocketStateRemote:FireAllClients("launch", myId, pos, bomb) end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { char, bomb }
	rp.IgnoreWater = true
	rp.RespectCanCollide = true
	local elapsed = 0
	local settled = false
	local pulseAccum = 0
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			pulseAccum += dt
			if elapsed >= cfg.FUSE_SECONDS then
				if conn then conn:Disconnect() end
				fadeProjectile(bomb, myId, pos)
				detonate(pos, cfg, player, false)
				return true
			end
			if not settled then
				vel = Vector3.new(vel.X, vel.Y + spec.accelY * dt, 0)
				local step = vel * dt
				local hit = workspace:Spherecast(pos, spec.radius, step, rp)
				if hit then
					local np, nv, isSettled = ProjectilePhysics.resolveBounce("magnet", vel, hit.Normal, hit.Position, spec.radius)
					pos, vel, settled = np, nv, isSettled
					if settled then
						syncProjNet(bomb, pos, Vector3.zero, Vector3.zero)
					else
						syncProjNet(bomb, pos, vel, Vector3.new(0, spec.accelY, 0))
					end
				else
					pos += step
				end
			end
			local bf = workspace:FindFirstChild("BoomBots")
			if bf then
				for _, b in bf:GetChildren() do
					if b:IsA("Model") then
						local th = b:FindFirstChild("HumanoidRootPart") :: BasePart?
						local thum = b:FindFirstChildOfClass("Humanoid")
						if th and thum and thum.Health > 0 then
							local delta = Vector3.new(pos.X - th.Position.X, pos.Y - th.Position.Y, 0)
							if delta.Magnitude > 2.5 and delta.Magnitude <= cfg.PULL_RADIUS then
								th.AssemblyLinearVelocity += delta.Unit * (cfg.PULL_SPEED * dt * 2.2)
							end
						end
					end
				end
			end
			local hitBot, botY, isW = checkBottomOrWater(pos)
			if hitBot then
				if conn then conn:Disconnect() end
				local wp = Vector3.new(pos.X, botY, Config.PLANE_Z)
				fadeProjectile(bomb, myId, wp)
				detonate(wp, cfg, player, isW)
				return true
			end
			return false
		end)
		if not stopped then
			local rem = math.max(0, cfg.FUSE_SECONDS - elapsed)
			timerLabel.Text = tostring(math.max(1, math.ceil(rem)))
			beacon.Color = if math.sin(elapsed * 16) > 0 then Color3.fromRGB(98, 232, 255) else Color3.fromRGB(198, 92, 255)
			if pulseAccum >= 0.45 then
				pulseAccum = 0
				if feedbackFXRemote then feedbackFXRemote:FireAllClients("magnet_pull", pos) end
			end
			bomb:PivotTo(CFrame.new(pos))
		end
	end)
end

local function swingHammerSlam(player: Player, char: Model, hrp: BasePart, dir2D: Vector2)
	local cfg = Config.HAMMER_SLAM
	local sign = if dir2D.X >= 0 then 1 else -1
	local slamPos = Vector3.new(hrp.Position.X + sign * (cfg.RANGE * 0.65), hrp.Position.Y - 1.2, Config.PLANE_Z)
	if feedbackFXRemote then feedbackFXRemote:FireAllClients("hammer_fx", slamPos) end
	task.delay(cfg.WINDUP, function()
		if not char.Parent or not hrp.Parent then return end
		TerrainService.carveCrater(slamPos, cfg.DIG_RADIUS, cfg.SCORCH_THICKNESS)
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Exclude
		op.FilterDescendantsInstances = { char }
		op.MaxParts = 48
		local seen: { [Model]: boolean } = {}
		local hits = {}
		for _, part in workspace:GetPartBoundsInBox(CFrame.new(slamPos), Vector3.new(cfg.RANGE * 1.4, 9.5, 10), op) do
			local model = part:FindFirstAncestorOfClass("Model")
			if model and not seen[model] then
				seen[model] = true
				local thum = model:FindFirstChildOfClass("Humanoid")
				local thrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
				if thum and thrp and thum.Health > 0 then
					thum:TakeDamage(cfg.DAMAGE)
					if thum.Health <= 0 then
						fireKillFinisher(model, player, thrp.Position)
					end
					local pushX = if thrp.Position.X >= slamPos.X then 1 else -1
					thrp.AssemblyLinearVelocity = Vector3.new(pushX, 0.40, 0).Unit * cfg.KNOCKBACK_SPEED
					local tp = Players:GetPlayerFromCharacter(model)
					table.insert(hits, { pos = thrp.Position + Vector3.new(0, 3.4, 0), amount = cfg.DAMAGE, label = "ปัง!", userId = tp and tp.UserId or 0 })
				end
			end
		end
		if #hits > 0 and feedbackFXRemote then
			feedbackFXRemote:FireAllClients("bat_hit", slamPos, hits)
		end
	end)
end

local function isInsideWindFanCone(origin2: Vector2, aim2: Vector2, target2: Vector2, cfg: any): boolean
	local rel = target2 - origin2
	local along = rel.X * aim2.X + rel.Y * aim2.Y
	if along < -1.5 or along > cfg.RANGE + 1.2 then
		return false
	end
	local lateral = math.abs(rel.X * aim2.Y - rel.Y * aim2.X)
	local halfWidth = (cfg.CONE_HALF_WIDTH or 2.4) + math.max(0, along) * (cfg.CONE_GROWTH or 0.40)
	return lateral <= halfWidth
end

local function useWindFan(player: Player, char: Model, hrp: BasePart, dir2D: Vector2)
	local cfg = Config.WIND_FAN
	local aim2 = if dir2D.Magnitude > 0.01 then dir2D.Unit else Vector2.new(1, 0)
	-- Allow aiming down at lower terrain too; the old code clamped aim.Y to >= 0.05.
	local aim = Vector3.new(aim2.X, aim2.Y, 0)
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y, Config.PLANE_Z)
	local center = origin + aim * (cfg.RANGE * 0.55)
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("wind_gust", center, aim, player.UserId)
	end
	local origin2 = Vector2.new(origin.X, origin.Y)
	local knockUntil = workspace:GetServerTimeNow() + (cfg.KNOCKBACK_GRACE or 0.28)
	forEachLivingTarget(function(model, thrp, _thum)
		if model == char then
			return
		end
		local target2 = Vector2.new(thrp.Position.X, thrp.Position.Y)
		if not isInsideWindFanCone(origin2, aim2, target2, cfg) then
			return
		end
		local wx = if math.abs(aim2.X) > 0.15 then math.sign(aim2.X) else 1
		thrp.AssemblyLinearVelocity = Vector3.new(
			wx,
			math.clamp(aim2.Y * 0.28 + 0.22, 0.20, 0.42),
			0
		).Unit * cfg.KNOCKBACK_SPEED
		thrp:SetAttribute("BoomKnockUntil", knockUntil)
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("wind_hit", thrp.Position + Vector3.new(0, 2.6, 0), aim)
		end
	end)
end

-- ==========================================================
-- UFO payload: drops a temporary gang of alien boxers
-- ==========================================================
local function buildAlienMinion(startPos: Vector3): (Model, Part)
	local model = Instance.new("Model")
	model.Name = "AlienMinion"
	local root = makePart(model, "Root", Vector3.new(0.4, 0.4, 0.4), Color3.fromRGB(110, 240, 120), Enum.Material.SmoothPlastic)
	root.Transparency = 1
	root.Anchored = true
	root.CFrame = CFrame.new(startPos)
	model.PrimaryPart = root

	local green = Color3.fromRGB(92, 224, 104)
	local lightGreen = Color3.fromRGB(160, 248, 132)
	local darkGreen = Color3.fromRGB(46, 160, 84)
	local glove = Color3.fromRGB(198, 92, 255)
	local white = Color3.fromRGB(246, 252, 244)
	local dark = Color3.fromRGB(20, 26, 24)

	local function part(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?, offset: CFrame)
		local p = makePart(model, name, size, color, material, shape)
		p.Anchored = true
		weldTo(root, p, offset)
		return p
	end

	part("Body", Vector3.new(1.06, 1.2, 1.06), green, Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(0, 0.12, 0))
	part("Belly", Vector3.new(0.72, 0.66, 0.7), lightGreen, Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(0, -0.22, 0.26))
	for side = -1, 1, 2 do
		part("Eye" .. tostring(side), Vector3.new(0.3, 0.34, 0.2), white, Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(0.3 * side, 0.34, 0.45))
		part("Pupil" .. tostring(side), Vector3.new(0.14, 0.2, 0.1), dark, Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(0.29 * side, 0.35, 0.56))
		part("Arm" .. tostring(side), Vector3.new(0.62, 0.22, 0.22), green, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, CFrame.new(0.52 * side, 0.08, 0.05))
		part("Glove" .. tostring(side), Vector3.new(0.5, 0.5, 0.5), glove, Enum.Material.Neon, Enum.PartType.Ball, CFrame.new(0.9 * side, 0.08, 0.12))
		part("Foot" .. tostring(side), Vector3.new(0.4, 0.3, 0.48), darkGreen, Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(0.3 * side, -0.66, 0.05))
		part("Stalk" .. tostring(side), Vector3.new(0.46, 0.065, 0.065), green, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, CFrame.new(0.22 * side, 0.84, 0) * CFrame.Angles(0, 0, math.rad(22 * side)))
		part("AntennaTip" .. tostring(side), Vector3.new(0.17, 0.17, 0.17), glove, Enum.Material.Neon, Enum.PartType.Ball, CFrame.new(0.42 * side, 1.0, 0))
	end
	return model, root
end

local function pickNearestLivingTarget(origin: Vector3, excludeModel: Model?, maxRadius: number?): (Model?, BasePart?, Humanoid?)
	local bestModel: Model? = nil
	local bestHrp: BasePart? = nil
	local bestHum: Humanoid? = nil
	local bestDist = math.huge
	forEachLivingTarget(function(model, hrp, hum)
		if excludeModel and model == excludeModel then
			return
		end
		if hrp.Position.Y <= Config.WATER_TOP_Y + 1.5 then
			return
		end
		local d = Vector2.new(hrp.Position.X - origin.X, hrp.Position.Y - origin.Y).Magnitude
		if d < bestDist and (maxRadius == nil or d <= maxRadius) then
			bestDist = d
			bestModel = model
			bestHrp = hrp
			bestHum = hum
		end
	end)
	return bestModel, bestHrp, bestHum
end

local function spawnAlienGang(hoverPos: Vector3, shooter: Player, excludeModel: Model, cfg: any)
	local folder = workspace:FindFirstChild("BoomAlienGang")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "BoomAlienGang"
		folder.Parent = workspace
	end
	local safePos = Vector3.new(hoverPos.X, hoverPos.Y, Config.PLANE_Z)
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("ufo_drop", safePos)
	end

	local count = math.max(1, cfg.ALIEN_COUNT or 3)
	for i = 1, count do
		local frac = i - (count + 1) / 2
		local spawnPos = Vector3.new(
			safePos.X + frac * (cfg.ALIEN_SPREAD or 3.2),
			safePos.Y - (cfg.ALIEN_DROP_OFFSET or 1.4),
			Config.PLANE_Z
		)
		local groundHit = workspace:Raycast(
			Vector3.new(spawnPos.X, math.max(spawnPos.Y, 140), Config.PLANE_Z),
			Vector3.new(0, -420, 0),
			terrainQueryParams
		)
		local groundY: number? = if groundHit then groundHit.Position.Y else nil
		if groundY and groundY > Config.WATER_TOP_Y + 0.5 then
			local landPos = Vector3.new(spawnPos.X, groundY + (cfg.ALIEN_LAND_HEIGHT or 0.9), Config.PLANE_Z)
			local model, _root = buildAlienMinion(spawnPos)
			model.Parent = folder

			task.spawn(function()
				local pos = spawnPos
				local conn: RBXScriptConnection? = nil
				local function poof(atPos: Vector3?)
					if conn then
						conn:Disconnect()
						conn = nil
					end
					if model.Parent then
						if feedbackFXRemote then
							feedbackFXRemote:FireAllClients("alien_poof", atPos or pos)
						end
						model:Destroy()
					end
				end

				-- Drop from the hovering UFO like a free-falling brawler.
				local fallDist = math.max(0.1, spawnPos.Y - landPos.Y)
				local fallTime = math.clamp(math.sqrt(2 * fallDist / (cfg.ALIEN_FALL_ACCEL or 70)), 0.22, 1.15)
				local fallStart = os.clock()
				while model.Parent do
					local a = math.clamp((os.clock() - fallStart) / fallTime, 0, 1)
					local cur = spawnPos:Lerp(landPos, a * a)
					model:PivotTo(CFrame.new(cur) * CFrame.Angles(0, 0, math.sin(a * 11) * 0.24 * (1 - a)))
					if a >= 1 then break end
					RunService.Heartbeat:Wait()
				end
				if not model.Parent then return end

				pos = landPos
				model:PivotTo(CFrame.new(pos))
				if feedbackFXRemote then
					feedbackFXRemote:FireAllClients("alien_land", Vector3.new(pos.X, groundY, Config.PLANE_Z))
				end
				task.wait(0.12)
				if not model.Parent then return end

				-- Attack phase: only people near this alien's own landing spot are valid targets.
				local elapsed = 0
				local retarget = 0
				local idle = 0
				local targetModel: Model? = nil
				local targetHrp: BasePart? = nil
				local targetHum: Humanoid? = nil
				conn = RunService.Heartbeat:Connect(function(dt)
					if not model.Parent then
						if conn then
							conn:Disconnect()
							conn = nil
						end
						return
					end
					elapsed += dt
					if elapsed >= (cfg.ALIEN_LIFETIME or 2.2) then
						poof()
						return
					end
					retarget -= dt
					if not targetModel or not targetHrp or not targetHum or targetHum.Health <= 0 or not targetModel.Parent or retarget <= 0 then
						targetModel, targetHrp, targetHum = pickNearestLivingTarget(landPos, excludeModel, cfg.ALIEN_AGGRO_RADIUS or 9.0)
						retarget = 0.15
					end
					if not targetModel or not targetHrp or not targetHum or targetHum.Health <= 0 then
						idle += dt
						if idle >= (cfg.ALIEN_IDLE_LIFETIME or 0.7) then
							poof()
							return
						end
						model:PivotTo(CFrame.new(pos + Vector3.new(0, math.sin(elapsed * 10) * 0.1, 0)))
						return
					end
					idle = 0
					local delta = Vector2.new(targetHrp.Position.X - pos.X, targetHrp.Position.Y - pos.Y)
					local dist = delta.Magnitude
					if dist <= (cfg.ALIEN_ATTACK_RADIUS or 2.4) then
						if conn then
							conn:Disconnect()
							conn = nil
						end
						local dir = if dist > 0.05 then delta / dist else Vector2.new(1, 0)
						local dmg = cfg.ALIEN_DAMAGE or 10
						local wasAlive = targetHum.Health > 0
						targetHum:TakeDamage(dmg)
						local kb = cfg.ALIEN_KNOCKBACK or 40
						targetHrp.AssemblyLinearVelocity = Vector3.new(
							targetHrp.AssemblyLinearVelocity.X * 0.15 + dir.X * kb * 0.85,
							math.max(targetHrp.AssemblyLinearVelocity.Y * 0.1, 0) + math.clamp(kb * 0.5, 18, 30),
							0
						)
						if feedbackFXRemote then
							feedbackFXRemote:FireAllClients("alien_punch", targetHrp.Position + Vector3.new(0, 2.6, 0), dmg, Vector3.new(dir.X, dir.Y, 0))
						end
						if wasAlive and targetHum.Health <= 0 then
							fireKillFinisher(targetModel, shooter, targetHrp.Position)
						end
						model:PivotTo(CFrame.new(pos + Vector3.new(dir.X * 0.8, dir.Y * 0.8, 0)))
						task.delay(0.14, function()
							poof()
						end)
						return
					end
					local dir = delta / math.max(dist, 0.01)
					local stepDist = math.min(dist, (cfg.ALIEN_SPEED or 24) * dt)
					pos = Vector3.new(pos.X + dir.X * stepDist, pos.Y + dir.Y * stepDist, Config.PLANE_Z)
					local flick = math.sin(elapsed * 16)
					model:PivotTo(
						CFrame.new(pos + Vector3.new(0, math.abs(flick) * 0.18, 0))
							* CFrame.Angles(0, 0, math.clamp(dir.Y * 0.25, -0.3, 0.3) + flick * 0.06)
					)
				end)
			end)
		elseif feedbackFXRemote then
			feedbackFXRemote:FireAllClients("splash", Vector3.new(spawnPos.X, Config.WATER_TOP_Y, Config.PLANE_Z))
		end
	end
end

local function firePartyBalloon(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.PARTY_BALLOON
	local spec = ProjectilePhysics.getSpec("PartyBalloon") :: ProjectilePhysics.ProjSpec
	local skinDef = getPlayerSkin(player)
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local pos = resolveSpawnPos(origin, dir2D, spec.spawnDist, spec.radius)
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)
	local windAccel = (if Config.WIND.ENABLED then (ReplicatedStorage:GetAttribute("Wind") or 0) else 0) * spec.windFactor
	local balloon = createSkinnedProjModel("PartyBalloonProj", "PartyBalloon", skinDef, pos, 1.12, false)
	initProjNet(balloon, pos, vel, Vector3.new(windAccel, spec.accelY, 0), { waddle = 0.16 })
	balloon.Parent = workspace
	if feedbackFXRemote then feedbackFXRemote:FireAllClients("ufo_launch", pos, vel) end
	activeProjectileId += 1
	local myId = activeProjectileId
	if rocketStateRemote then rocketStateRemote:FireAllClients("launch", myId, pos, balloon) end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { char, balloon }
	rp.IgnoreWater = true
	rp.RespectCanCollide = true
	local elapsed = 0
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			vel = Vector3.new(vel.X + windAccel * dt, math.min(spec.maxVy or 24, vel.Y + spec.accelY * dt), 0)
			local step = vel * dt
			local hit = workspace:Spherecast(pos, spec.radius, step, rp)
			if hit or elapsed >= cfg.FUSE_SECONDS then
				if conn then conn:Disconnect() end
				local p = if hit then hit.Position else pos
				local dropX = p.X
				local groundHit = workspace:Raycast(
					Vector3.new(dropX, math.max(p.Y, 140), Config.PLANE_Z),
					Vector3.new(0, -420, 0),
					terrainQueryParams
				)
				if not groundHit or groundHit.Position.Y <= Config.WATER_TOP_Y + 0.5 then
					local wp = Vector3.new(dropX, Config.WATER_TOP_Y, Config.PLANE_Z)
					fadeProjectile(balloon, myId, wp)
					if feedbackFXRemote then
						feedbackFXRemote:FireAllClients("splash", wp)
					end
					return true
				end
				local hoverPos = Vector3.new(dropX, groundHit.Position.Y + (cfg.HOVER_HEIGHT or 15.0), Config.PLANE_Z)
				local fromPos = Vector3.new(p.X, p.Y, Config.PLANE_Z)
				task.spawn(function()
					-- 1) Rise/hold in mid-air above the landing zone
					local hoverTime = math.max(0.01, cfg.HOVER_TIME or 0.45)
					local tHover = os.clock()
					while balloon.Parent do
						local a = math.clamp((os.clock() - tHover) / hoverTime, 0, 1)
						local e = 1 - (1 - a) ^ 3
						local cur = fromPos:Lerp(hoverPos, e)
						balloon:PivotTo(CFrame.new(cur) * CFrame.Angles(0, 0, math.sin(a * math.pi * 4) * 0.06 * (1 - a)))
						syncProjNet(balloon, cur, Vector3.zero, Vector3.zero)
						if a >= 1 then break end
						RunService.Heartbeat:Wait()
					end
					if not balloon.Parent then return end
					task.wait(cfg.HOVER_HOLD or 0.22)
					if not balloon.Parent then return end

					-- 2) Open the hatch and drop the alien gang from the air
					spawnAlienGang(hoverPos, player, char, cfg)
					task.wait(0.25)
					if not balloon.Parent then return end

					-- 3) Fly away upward and vanish
					local flyTime = 0.3
					local tFly = os.clock()
					local exitPos = hoverPos + Vector3.new(0, 12, 0)
					while balloon.Parent do
						local a = math.clamp((os.clock() - tFly) / flyTime, 0, 1)
						local cur = hoverPos:Lerp(exitPos, a * a)
						balloon:PivotTo(CFrame.new(cur) * CFrame.Angles(0, 0, math.sin(a * math.pi * 2) * 0.08))
						syncProjNet(balloon, cur, Vector3.new(0, 20, 0), Vector3.zero)
						if a >= 1 then break end
						RunService.Heartbeat:Wait()
					end
					if balloon.Parent then
						fadeProjectile(balloon, myId, exitPos)
					end
				end)
				return true
			end
			pos += step
			local hitBotPB, botYPB, isWPB = checkBottomOrWater(pos)
			if hitBotPB then
				if conn then conn:Disconnect() end
				local wp = Vector3.new(pos.X, botYPB, Config.PLANE_Z)
				fadeProjectile(balloon, myId, wp)
				if isWPB and feedbackFXRemote then
					feedbackFXRemote:FireAllClients("splash", wp)
				end
				return true
			end
			return false
		end)
		if not stopped then
			balloon:PivotTo(CFrame.new(pos) * CFrame.Angles(0, 0, math.sin(elapsed * 5) * 0.16))
		end
	end)
end

local function fireBouncyPig(player: Player, char: Model, hrp: BasePart, dir2D: Vector2, clampedPower: number)
	local cfg = Config.BOUNCY_PIG
	local spec = ProjectilePhysics.getSpec("BouncyPig") :: ProjectilePhysics.ProjSpec
	local skinDef = getPlayerSkin(player)
	local sign = if dir2D.X >= 0 then 1 else -1
	local origin = Vector3.new(hrp.Position.X, hrp.Position.Y + spec.originYOff, Config.PLANE_Z)
	local pos = resolveSpawnPos(origin, ProjectilePhysics.getSpawnDir(spec, dir2D), spec.spawnDist, spec.radius)
	local vel = ProjectilePhysics.computeInitialVelocity(spec, dir2D, clampedPower)
	local pig = createSkinnedProjModel("BouncyPigProj", "BouncyPig", skinDef, pos, 1.22, false)
	initProjNet(pig, pos, vel, Vector3.new(0, spec.accelY, 0), { yaw = if sign >= 0 then 0 else math.pi, waddle = 0.25 })
	pig.Parent = workspace
	activeProjectileId += 1
	local myId = activeProjectileId
	if rocketStateRemote then rocketStateRemote:FireAllClients("launch", myId, pos, pig) end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { char, pig }
	rp.IgnoreWater = true
	rp.RespectCanCollide = true
	local elapsed = 0
	local runDir = sign
	local accum = { t = 0 }
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(frameDt)
		local stopped = ProjectilePhysics.runFixedStep(accum, frameDt, function(dt)
			elapsed += dt
			if elapsed >= cfg.FUSE_SECONDS then
				if conn then conn:Disconnect() end
				fadeProjectile(pig, myId, pos)
				detonate(pos, cfg, player, false)
				return true
			end
			vel = Vector3.new(vel.X, vel.Y + spec.accelY * dt, 0)
			local step = vel * dt
			local hit = workspace:Spherecast(pos, spec.radius, step, rp)
			if hit then
				local np, nv, _, nw = ProjectilePhysics.resolveBounce("pig", vel, hit.Normal, hit.Position, spec.radius, runDir)
				pos, vel, runDir = np, nv, nw
				syncProjNet(pig, pos, vel, Vector3.new(0, spec.accelY, 0), if runDir >= 0 then 0 else math.pi)
				if feedbackFXRemote then feedbackFXRemote:FireAllClients("bounce", pos) end
			else
				pos += step
			end
			local hitBotBP, botYBP, isWBP = checkBottomOrWater(pos)
			if hitBotBP then
				if conn then conn:Disconnect() end
				local wp = Vector3.new(pos.X, botYBP, Config.PLANE_Z)
				fadeProjectile(pig, myId, wp)
				detonate(wp, cfg, player, isWBP)
				return true
			end
			return false
		end)
		if not stopped then
			pig:PivotTo(CFrame.new(pos) * CFrame.Angles(0, if runDir >= 0 then 0 else math.pi, math.sin(elapsed * 16) * 0.25))
		end
	end)
end

local function callMeteorRain(player: Player, target2D: Vector2?)
	local cfg = Config.METEOR_RAIN
	local skinDef = getPlayerSkin(player)
	local tx = if target2D and target2D.X == target2D.X then math.clamp(target2D.X, -cfg.MAX_X, cfg.MAX_X) else 0
	local plan = UltimateTargeting.plan("MeteorRain", tx, ReplicatedStorage:GetAttribute("Wind") or 0, ultimateProbe)
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("ult_meteor", tx, cfg.SPREAD_X)
	end
	task.delay(0.95, function()
		for i = 1, cfg.COUNT do
			task.delay((i - 1) * 0.26, function()
				local shot = plan.shots[i]
				if not shot then return end
				spawnBouncingSubMunition(shot.startPos, shot.startVel, Color3.fromRGB(255, 96, 36), cfg, player, 4.8, cfg.GRAVITY, skinDef, "meteor")
			end)
		end
	end)
end

local function callIceStorm(player: Player, target2D: Vector2?)
	local cfg = Config.ICE_STORM
	local skinDef = getPlayerSkin(player)
	local tx = if target2D and target2D.X == target2D.X then math.clamp(target2D.X, -cfg.MAX_X, cfg.MAX_X) else 0
	local plan = UltimateTargeting.plan("IceStorm", tx, ReplicatedStorage:GetAttribute("Wind") or 0, ultimateProbe)
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("ult_icestorm", tx, cfg.SPREAD_X)
	end
	task.delay(0.80, function()
		for i = 1, cfg.COUNT do
			task.delay((i - 1) * 0.22, function()
				local shot = plan.shots[i]
				if not shot then return end
				spawnBouncingSubMunition(shot.startPos, shot.startVel, Color3.fromRGB(112, 224, 255), cfg, player, 4.4, cfg.GRAVITY, skinDef, "icicle")
			end)
		end
	end)
end

local function callThunderBolt(player: Player, target2D: Vector2?)
	local cfg = Config.THUNDER_BOLT
	local tx = if target2D and target2D.X == target2D.X then math.clamp(target2D.X, -cfg.MAX_X, cfg.MAX_X) else 0
	local plan = UltimateTargeting.plan("ThunderBolt", tx, ReplicatedStorage:GetAttribute("Wind") or 0, ultimateProbe)
	local shot = plan.shots[1]
	local strikePos = if shot then shot.landingPos else Vector3.new(tx, Config.WATER_TOP_Y, Config.PLANE_Z)
	local strikeIsWater = if shot then shot.isWater else false
	local chargeDur = 1.85
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("ult_thunder_charge", strikePos, chargeDur)
	end
	task.delay(chargeDur, function()
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("ult_thunder_impact", strikePos)
		end
		detonate(strikePos, cfg, player, strikeIsWater)
	end)
end

local function useMedCrate(player: Player, char: Model, hrp: BasePart)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	local before = hum.Health
	hum.Health = math.min(hum.MaxHealth, hum.Health + Config.MED_CRATE.HEAL_AMOUNT)
	local gained = math.floor(hum.Health - before + 0.5)
	if feedbackFXRemote then
		feedbackFXRemote:FireAllClients("heal_fx", hrp.Position + Vector3.new(0, 2.8, 0), if gained > 0 then gained else Config.MED_CRATE.HEAL_AMOUNT)
	end
end

function WeaponService.fire(player: Player, aimDir: Vector2, power: number, extra: any?)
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

	-- Allow instant second-click remote detonation for live TurboChicken / RubberDuck!
	local active = activeControllables[player.UserId]
	if active then
		active.detonate()
		return
	end

	local wName = WeaponService.getEquipped(player)
	local statCfg = Config.WEAPON_STATS[wName]
	local cooldown = (statCfg and statCfg.cooldown) or Config.BAZOOKA.COOLDOWN
	local now = os.clock()
	if now - (lastFireTime[player.UserId] or 0) < cooldown then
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

	if wName == "Bazooka" or wName == "HomingRocket" or wName == "SkyShell" or wName == "TwinRocket" or wName == "DrillShell" then
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("launcher_recoil", hrp.Position, Vector3.new(dir2D.X, dir2D.Y, 0))
		end
	elseif wName == "AirDrop" or wName == "FireRain" or wName == "MeteorRain" or wName == "IceStorm" or wName == "ThunderBolt" or wName == "SkipTurn" or wName == "MedCrate" then
		if feedbackFXRemote then
			feedbackFXRemote:FireAllClients("remote_raise", hrp.Position, wName)
		end
	end

	if wName == "Bat" then
		swingBat(player, char, hrp, dir2D)
	elseif wName == "RocketFist" then
		swingRocketFist(player, char, hrp, dir2D)
	elseif wName == "Shovel" then
		swingShovel(player, char, hrp, dir2D)
	elseif wName == "Grenade" then
		fireGrenade(player, char, hrp, dir2D, math.clamp(power, Config.GRENADE.MIN_POWER, 1))
	elseif wName == "ClusterBomb" then
		fireClusterBomb(player, char, hrp, dir2D, math.clamp(power, Config.CLUSTER_BOMB.MIN_POWER, 1))
	elseif wName == "RubberBomb" then
		fireRubberBomb(player, char, hrp, dir2D, math.clamp(power, Config.RUBBER_BOMB.MIN_POWER, 1))
	elseif wName == "SkyShell" then
		fireSkyShell(player, char, hrp, dir2D, math.clamp(power, Config.SKYSHELL.MIN_POWER, 1))
	elseif wName == "HomingRocket" then
		local target2D = if typeof(extra) == "Vector2" then extra else nil
		fireHomingRocket(player, char, hrp, dir2D, math.clamp(power, Config.HOMING_ROCKET.MIN_POWER, 1), target2D)
	elseif wName == "TurboChicken" then
		fireTurboChicken(player, char, hrp, dir2D)
	elseif wName == "RubberDuck" then
		fireRubberDuck(player, char, hrp, dir2D, math.clamp(power, Config.RUBBER_DUCK.MIN_POWER, 1))
	elseif wName == "LandMine" then
		placeLandMine(player, char, hrp, dir2D)
	elseif wName == "AirDrop" then
		local target2D = if typeof(extra) == "Vector2" then extra else nil
		callAirDrop(player, target2D)
	elseif wName == "FireRain" then
		local target2D = if typeof(extra) == "Vector2" then extra else nil
		callFireRain(player, target2D)
	elseif wName == "SkipTurn" then
		useSkipTurn(player, hrp)
	elseif wName == "TwinRocket" then
		fireTwinRocket(player, char, hrp, dir2D, math.clamp(power, Config.TWIN_ROCKET.MIN_POWER, 1))
	elseif wName == "DrillShell" then
		fireDrillShell(player, char, hrp, dir2D, math.clamp(power, Config.DRILL_SHELL.MIN_POWER, 1))
	elseif wName == "StickyBomb" then
		fireStickyBomb(player, char, hrp, dir2D, math.clamp(power, Config.STICKY_BOMB.MIN_POWER, 1))
	elseif wName == "MagnetBomb" then
		fireMagnetBomb(player, char, hrp, dir2D, math.clamp(power, Config.MAGNET_BOMB.MIN_POWER, 1))
	elseif wName == "HammerSlam" then
		swingHammerSlam(player, char, hrp, dir2D)
	elseif wName == "WindFan" then
		useWindFan(player, char, hrp, dir2D)
	elseif wName == "PartyBalloon" then
		firePartyBalloon(player, char, hrp, dir2D, math.clamp(power, Config.PARTY_BALLOON.MIN_POWER, 1))
	elseif wName == "BouncyPig" then
		fireBouncyPig(player, char, hrp, dir2D, math.clamp(power, Config.BOUNCY_PIG.MIN_POWER, 1))
	elseif wName == "MeteorRain" then
		local target2D = if typeof(extra) == "Vector2" then extra else nil
		callMeteorRain(player, target2D)
	elseif wName == "IceStorm" then
		local target2D = if typeof(extra) == "Vector2" then extra else nil
		callIceStorm(player, target2D)
	elseif wName == "ThunderBolt" then
		local target2D = if typeof(extra) == "Vector2" then extra else nil
		callThunderBolt(player, target2D)
	elseif wName == "MedCrate" then
		useMedCrate(player, char, hrp)
	else
		fireBazooka(player, char, hrp, dir2D, math.clamp(power, Config.BAZOOKA.MIN_POWER, 1))
	end
end

-- Exact CSG geometry clearance check so WarpPad works cleanly inside circular craters!
local function isTerrainSpotClear(worldPos: Vector3): boolean
	local probe = Instance.new("Part")
	probe.Size = Vector3.new(2.6, 3.6, 5.0)
	probe.CFrame = CFrame.new(worldPos.X, worldPos.Y, Config.PLANE_Z)
	probe.Anchored = true
	probe.CanCollide = false
	probe.CanQuery = false
	probe.Transparency = 1
	probe.Parent = workspace

	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { TerrainService.getIslandFolder() }
	op.MaxParts = 4
	local ok, hits = pcall(function()
		return workspace:GetPartsInPart(probe, op)
	end)
	probe:Destroy()
	return ok and #hits == 0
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
	elseif action == "steer_chicken" then
		local active = activeControllables[player.UserId]
		if active and active.kind == "chicken" and active.steer and typeof(payload) == "Vector2" and payload.X == payload.X and payload.Y == payload.Y then
			active.steer(payload)
		end
	elseif action == "detonate_active" then
		local active = activeControllables[player.UserId]
		if active then
			active.detonate()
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
	activeControllables[player.UserId] = nil
	if player.Character then
		clearFreezeStatus(player.Character)
	end
end)

return WeaponService
