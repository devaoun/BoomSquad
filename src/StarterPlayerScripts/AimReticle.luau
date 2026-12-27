-- Purpose-matched World-Space Aiming Reticles for all 30 Boom Squad weapons!
-- Zero bloom, hollow see-through vector BillboardGuis + exact-width world-space drop/reach guides.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UITheme = require(Shared:WaitForChild("UITheme"))
local WeaponMeshData = require(Shared:WaitForChild("WeaponMeshData"))

local AimReticle = {}

export type UpdateCtx = {
	weapon: string,
	mode: string,
	now: number,
	hrpPos: Vector3,
	shoulderPos: Vector3,
	aimDir: Vector2,
	mouseWorldPos: Vector3,
	isWarpClear: boolean,
	homingLocked: boolean,
	homingTargetPos: Vector2?,
	isCharging: boolean,
	chargePower: number,
	aimAssistEnabled: boolean,
	shooterChar: Model?,
	terrainRayParams: RaycastParams,
}

type ProjSpec = {
	originYOff: number,
	spawnDist: number,
	minSpeed: number,
	maxSpeed: number,
	minPower: number,
	accelY: number,
	radius: number,
	speedScale: number?,
	minVy: number?,
	maxVy: number?,
	fixedSignSpawn: boolean?,
	signSpawnY: number?,
}

-- 1:1 mirror of WeaponService.luau launch physics (with ZERO wind!)
local PROJECTILE_SPECS: { [string]: ProjSpec } = {
	Bazooka = {
		originYOff = Config.MOVEMENT.BAZOOKA_OFFSET_Y,
		spawnDist = 4.4,
		minSpeed = Config.BAZOOKA.MIN_SPEED,
		maxSpeed = Config.BAZOOKA.MAX_SPEED,
		minPower = Config.BAZOOKA.MIN_POWER,
		accelY = -Config.BAZOOKA.GRAVITY,
		radius = Config.BAZOOKA.PROJECTILE_RADIUS,
	},
	HomingRocket = {
		originYOff = Config.MOVEMENT.BAZOOKA_OFFSET_Y,
		spawnDist = 4.5,
		minSpeed = Config.HOMING_ROCKET.MIN_SPEED,
		maxSpeed = Config.HOMING_ROCKET.MAX_SPEED,
		minPower = Config.HOMING_ROCKET.MIN_POWER,
		accelY = -Config.HOMING_ROCKET.GRAVITY,
		radius = Config.HOMING_ROCKET.PROJECTILE_RADIUS,
	},
	SkyShell = {
		originYOff = Config.MOVEMENT.BAZOOKA_OFFSET_Y,
		spawnDist = 4.2,
		minSpeed = Config.SKYSHELL.MIN_SPEED,
		maxSpeed = Config.SKYSHELL.MAX_SPEED,
		minPower = Config.SKYSHELL.MIN_POWER,
		accelY = -Config.SKYSHELL.GRAVITY,
		radius = Config.SKYSHELL.PROJECTILE_RADIUS,
	},
	TwinRocket = {
		originYOff = Config.TWIN_ROCKET.ORIGIN_Y_OFF,
		spawnDist = 4.4,
		minSpeed = Config.TWIN_ROCKET.MIN_SPEED,
		maxSpeed = Config.TWIN_ROCKET.MAX_SPEED,
		minPower = Config.TWIN_ROCKET.MIN_POWER,
		accelY = -Config.TWIN_ROCKET.GRAVITY,
		radius = Config.TWIN_ROCKET.PROJECTILE_RADIUS,
	},
	DrillShell = {
		originYOff = Config.MOVEMENT.BAZOOKA_OFFSET_Y,
		spawnDist = 4.4,
		minSpeed = Config.DRILL_SHELL.MIN_SPEED,
		maxSpeed = Config.DRILL_SHELL.MAX_SPEED,
		minPower = Config.DRILL_SHELL.MIN_POWER,
		accelY = -Config.DRILL_SHELL.GRAVITY,
		radius = Config.DRILL_SHELL.PROJECTILE_RADIUS,
	},
	Grenade = {
		originYOff = 0.8,
		spawnDist = 3.6,
		minSpeed = Config.GRENADE.MIN_SPEED,
		maxSpeed = Config.GRENADE.MAX_SPEED,
		minPower = Config.GRENADE.MIN_POWER,
		accelY = -Config.GRENADE.GRAVITY,
		radius = Config.GRENADE.PROJECTILE_RADIUS,
	},
	ClusterBomb = {
		originYOff = 0.8,
		spawnDist = 3.6,
		minSpeed = Config.CLUSTER_BOMB.MIN_SPEED,
		maxSpeed = Config.CLUSTER_BOMB.MAX_SPEED,
		minPower = Config.CLUSTER_BOMB.MIN_POWER,
		accelY = -Config.CLUSTER_BOMB.GRAVITY,
		radius = Config.CLUSTER_BOMB.PROJECTILE_RADIUS,
	},
	RubberBomb = {
		originYOff = 0.8,
		spawnDist = 3.6,
		minSpeed = Config.RUBBER_BOMB.MIN_SPEED,
		maxSpeed = Config.RUBBER_BOMB.MAX_SPEED,
		minPower = Config.RUBBER_BOMB.MIN_POWER,
		accelY = -Config.RUBBER_BOMB.GRAVITY,
		radius = Config.RUBBER_BOMB.PROJECTILE_RADIUS,
	},
	StickyBomb = {
		originYOff = 0.8,
		spawnDist = 3.6,
		minSpeed = Config.STICKY_BOMB.MIN_SPEED,
		maxSpeed = Config.STICKY_BOMB.MAX_SPEED,
		minPower = Config.STICKY_BOMB.MIN_POWER,
		accelY = -Config.STICKY_BOMB.GRAVITY,
		radius = Config.STICKY_BOMB.PROJECTILE_RADIUS,
	},
	MagnetBomb = {
		originYOff = 0.8,
		spawnDist = 3.6,
		minSpeed = Config.MAGNET_BOMB.MIN_SPEED,
		maxSpeed = Config.MAGNET_BOMB.MAX_SPEED,
		minPower = Config.MAGNET_BOMB.MIN_POWER,
		accelY = -Config.MAGNET_BOMB.GRAVITY,
		radius = Config.MAGNET_BOMB.PROJECTILE_RADIUS,
	},
	RubberDuck = {
		originYOff = 0.8,
		spawnDist = 3.1,
		minSpeed = Config.RUBBER_DUCK.MIN_SPEED,
		maxSpeed = Config.RUBBER_DUCK.MAX_SPEED,
		minPower = Config.RUBBER_DUCK.MIN_POWER,
		accelY = -Config.RUBBER_DUCK.GRAVITY,
		radius = Config.RUBBER_DUCK.PROJECTILE_RADIUS,
		speedScale = 0.72,
		minVy = 16,
		fixedSignSpawn = true,
		signSpawnY = 0.25,
	},
	PartyBalloon = {
		originYOff = 1.4,
		spawnDist = 3.4,
		minSpeed = Config.PARTY_BALLOON.MIN_SPEED,
		maxSpeed = Config.PARTY_BALLOON.MAX_SPEED,
		minPower = Config.PARTY_BALLOON.MIN_POWER,
		accelY = Config.PARTY_BALLOON.FLOAT_ACCEL,
		radius = Config.PARTY_BALLOON.PROJECTILE_RADIUS,
		maxVy = 24,
	},
	BouncyPig = {
		originYOff = 1.2,
		spawnDist = 3.2,
		minSpeed = Config.BOUNCY_PIG.MIN_SPEED,
		maxSpeed = Config.BOUNCY_PIG.MAX_SPEED,
		minPower = Config.BOUNCY_PIG.MIN_POWER,
		accelY = -Config.BOUNCY_PIG.GRAVITY,
		radius = Config.BOUNCY_PIG.PROJECTILE_RADIUS,
		speedScale = 0.72,
		minVy = 20,
		fixedSignSpawn = true,
		signSpawnY = 0,
	},
}

local function makeFXPart(parent: Instance, size: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType, transparency: number): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = transparency
	p.Parent = parent
	return p
end

local function makeStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function makeCorner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function makeBar(parent: Instance, size: UDim2, pos: UDim2, rot: number, color: Color3, strokeCol: Color3?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = pos
	f.Size = size
	f.Rotation = rot
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	makeCorner(f, UDim.new(1, 0))
	if strokeCol then
		makeStroke(f, strokeCol, 1.1, 0.25)
	end
	return f
end

-- Helper: crisp vector chevron (pointing down by default, rotate container for left/right/aim!)
local function makeChevron(parent: Instance, pos: UDim2, sizePx: number, thickPx: number, color: Color3, rotDeg: number): Frame
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = pos
	holder.Size = UDim2.fromOffset(sizePx, sizePx)
	holder.BackgroundTransparency = 1
	holder.Rotation = rotDeg
	holder.Parent = parent
	local half = sizePx * 0.62
	local dark = Color3.fromRGB(16, 20, 26)
	makeBar(holder, UDim2.fromOffset(half, thickPx), UDim2.new(0.5, -sizePx * 0.20, 0.5, 0), 45, color, dark)
	makeBar(holder, UDim2.fromOffset(half, thickPx), UDim2.new(0.5, sizePx * 0.20, 0.5, 0), -45, color, dark)
	return holder
end

local function colorAllBars(root: Instance, col: Color3)
	for _, d in root:GetDescendants() do
		if d:IsA("Frame") and d.BackgroundTransparency < 0.99 then
			d.BackgroundColor3 = col
		elseif d:IsA("UIStroke") and d.Color ~= Color3.fromRGB(16, 20, 26) then
			d.Color = col
		end
	end
end

local SKY_SPECS: { [string]: { spreadX: number, count: number, startY: number, isPinpoint: boolean?, hasPlaneArrow: boolean?, slantX: number? } } = {
	AirDrop = {
		spreadX = (Config.AIR_DROP.BOMB_COUNT - 1) * Config.AIR_DROP.DROP_SPACING,
		count = Config.AIR_DROP.BOMB_COUNT,
		startY = Config.AIR_DROP.PLANE_Y,
		hasPlaneArrow = true,
	},
	FireRain = {
		spreadX = Config.FIRE_RAIN.SPREAD_X,
		count = Config.FIRE_RAIN.FLAME_COUNT,
		startY = Config.FIRE_RAIN.START_Y,
	},
	MeteorRain = {
		spreadX = Config.METEOR_RAIN.SPREAD_X,
		count = Config.METEOR_RAIN.COUNT,
		startY = Config.METEOR_RAIN.START_Y,
		slantX = -20,
	},
	IceStorm = {
		spreadX = Config.ICE_STORM.SPREAD_X,
		count = Config.ICE_STORM.COUNT,
		startY = Config.ICE_STORM.START_Y,
	},
	ThunderBolt = {
		spreadX = Config.THUNDER_BOLT.DAMAGE_RADIUS * 1.4,
		count = 1,
		startY = 92,
		isPinpoint = true,
	},
}

local function getMeleeReach(weapon: string): number
	if weapon == "Bat" then return Config.BAT.RANGE
	elseif weapon == "RocketFist" then return Config.ROCKET_FIST.RANGE
	elseif weapon == "Shovel" then return Config.SHOVEL.RANGE
	elseif weapon == "HammerSlam" then return Config.HAMMER_SLAM.RANGE
	elseif weapon == "WindFan" then return Config.WIND_FAN.RANGE
	end
	return 10
end

function AimReticle.create(fxFolder: Folder)
	local dark = Color3.fromRGB(16, 20, 26)
	local defaultRed = Color3.fromRGB(220, 42, 38)

	-- Main hollow see-through BillboardGui reticle anchor
	local anchor = makeFXPart(fxFolder, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
	anchor.Name = "WormsCrosshairAnchor"

	local gui = Instance.new("BillboardGui")
	gui.Name = "WormsCrosshair"
	gui.Size = UDim2.fromOffset(68, 68)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = anchor

	-- 1) Standard hollow circular ring (used by launcher / throw / homing / melee / grapple)
	local ringBack = Instance.new("Frame")
	ringBack.AnchorPoint = Vector2.new(0.5, 0.5)
	ringBack.Position = UDim2.fromScale(0.5, 0.5)
	ringBack.Size = UDim2.fromOffset(32, 32)
	ringBack.BackgroundTransparency = 1
	ringBack.Parent = gui
	makeCorner(ringBack, UDim.new(1, 0))
	makeStroke(ringBack, dark, 4.6, 0.25)

	local ringOuter = Instance.new("Frame")
	ringOuter.AnchorPoint = Vector2.new(0.5, 0.5)
	ringOuter.Position = UDim2.fromScale(0.5, 0.5)
	ringOuter.Size = UDim2.fromOffset(32, 32)
	ringOuter.BackgroundTransparency = 1
	ringOuter.Parent = gui
	makeCorner(ringOuter, UDim.new(1, 0))
	local ringStroke = makeStroke(ringOuter, defaultRed, 2.5, 0.05)

	local centerDot = Instance.new("Frame")
	centerDot.AnchorPoint = Vector2.new(0.5, 0.5)
	centerDot.Position = UDim2.fromScale(0.5, 0.5)
	centerDot.Size = UDim2.fromOffset(4, 4)
	centerDot.BackgroundColor3 = defaultRed
	centerDot.BackgroundTransparency = 0.08
	centerDot.BorderSizePixel = 0
	centerDot.Parent = gui
	makeCorner(centerDot, UDim.new(1, 0))
	makeStroke(centerDot, dark, 1.0, 0.3)

	-- Launcher / Throw tick group
	local tickGroup = Instance.new("Frame")
	tickGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	tickGroup.Position = UDim2.fromScale(0.5, 0.5)
	tickGroup.Size = UDim2.fromOffset(48, 48)
	tickGroup.BackgroundTransparency = 1
	tickGroup.Parent = gui
	local ticks: { Frame } = {}
	for _, spec in {
		{ UDim2.new(0.5, 0, 0, 3), UDim2.fromOffset(3, 8) },
		{ UDim2.new(0.5, 0, 1, -3), UDim2.fromOffset(3, 8) },
		{ UDim2.new(0, 3, 0.5, 0), UDim2.fromOffset(8, 3) },
		{ UDim2.new(1, -3, 0.5, 0), UDim2.fromOffset(8, 3) },
	} do
		local tk = Instance.new("Frame")
		tk.AnchorPoint = Vector2.new(0.5, 0.5)
		tk.Position = spec[1]
		tk.Size = spec[2]
		tk.BackgroundColor3 = defaultRed
		tk.BorderSizePixel = 0
		tk.Parent = tickGroup
		makeStroke(tk, dark, 1.1, 0.25)
		table.insert(ticks, tk)
	end

	-- Homing magnetic corner brackets ([ ])
	local bracketGroup = Instance.new("Frame")
	bracketGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	bracketGroup.Position = UDim2.fromScale(0.5, 0.5)
	bracketGroup.Size = UDim2.fromOffset(42, 42)
	bracketGroup.BackgroundTransparency = 1
	bracketGroup.Visible = false
	bracketGroup.Parent = gui
	for _, cSpec in {
		{ 0, 0, 1, 1 },
		{ 1, 0, -1, 1 },
		{ 0, 1, 1, -1 },
		{ 1, 1, -1, -1 },
	} do
		local cx = if cSpec[1] == 0 then 5 else 37
		local cy = if cSpec[2] == 0 then 5 else 37
		makeBar(bracketGroup, UDim2.fromOffset(10, 3), UDim2.fromOffset(cx, cy - cSpec[4] * 3), 0, Color3.fromRGB(72, 224, 255), dark)
		makeBar(bracketGroup, UDim2.fromOffset(3, 10), UDim2.fromOffset(cx - cSpec[3] * 3, cy), 0, Color3.fromRGB(72, 224, 255), dark)
	end

	-- Sky-drop downward chevron beacon (pure vector!)
	local skyMarker = Instance.new("Frame")
	skyMarker.AnchorPoint = Vector2.new(0.5, 0.5)
	skyMarker.Position = UDim2.fromScale(0.5, 0.5)
	skyMarker.Size = UDim2.fromOffset(58, 62)
	skyMarker.BackgroundTransparency = 1
	skyMarker.Visible = false
	skyMarker.Parent = gui
	local skyChevTop = makeChevron(skyMarker, UDim2.new(0.5, 0, 0.24, 0), 22, 4, Color3.fromRGB(255, 118, 42), 0)
	local skyChevBot = makeChevron(skyMarker, UDim2.new(0.5, 0, 0.54, 0), 16, 3.5, Color3.fromRGB(255, 118, 42), 0)
	local skyLandBar = makeBar(skyMarker, UDim2.fromOffset(36, 4), UDim2.new(0.5, 0, 0.84, 0), 0, Color3.fromRGB(255, 118, 42), dark)

	-- Directional / Melee / Remote / Deploy / Self icon container
	local iconGroup = Instance.new("Frame")
	iconGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	iconGroup.Position = UDim2.fromScale(0.5, 0.5)
	iconGroup.Size = UDim2.fromOffset(56, 56)
	iconGroup.BackgroundTransparency = 1
	iconGroup.Visible = false
	iconGroup.Parent = gui

	local windGroup = Instance.new("Frame")
	windGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	windGroup.Position = UDim2.fromScale(0.5, 0.5)
	windGroup.Size = UDim2.fromOffset(56, 56)
	windGroup.BackgroundTransparency = 1
	windGroup.Visible = false
	windGroup.Parent = iconGroup
	makeChevron(windGroup, UDim2.new(0.30, 0, 0.5, 0), 14, 3, Color3.fromRGB(122, 232, 255), -90)
	makeChevron(windGroup, UDim2.new(0.54, 0, 0.5, 0), 14, 3, Color3.fromRGB(122, 232, 255), -90)
	makeChevron(windGroup, UDim2.new(0.78, 0, 0.5, 0), 14, 3, Color3.fromRGB(122, 232, 255), -90)

	local arrowGroup = Instance.new("Frame")
	arrowGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	arrowGroup.Position = UDim2.fromScale(0.5, 0.5)
	arrowGroup.Size = UDim2.fromOffset(56, 56)
	arrowGroup.BackgroundTransparency = 1
	arrowGroup.Visible = false
	arrowGroup.Parent = iconGroup
	makeBar(arrowGroup, UDim2.fromOffset(22, 4), UDim2.new(0.42, 0, 0.5, 0), 0, Color3.fromRGB(255, 206, 68), dark)
	makeChevron(arrowGroup, UDim2.new(0.68, 0, 0.5, 0), 16, 4, Color3.fromRGB(255, 206, 68), -90)

	local digGroup = Instance.new("Frame")
	digGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	digGroup.Position = UDim2.fromScale(0.5, 0.5)
	digGroup.Size = UDim2.fromOffset(52, 52)
	digGroup.BackgroundTransparency = 1
	digGroup.Visible = false
	digGroup.Parent = iconGroup
	makeChevron(digGroup, UDim2.new(0.5, 0, 0.36, 0), 18, 3.5, Color3.fromRGB(142, 198, 238), 0)
	makeBar(digGroup, UDim2.fromOffset(26, 4), UDim2.new(0.5, 0, 0.72, 0), 0, Color3.fromRGB(142, 198, 238), dark)

	local batGroup = Instance.new("Frame")
	batGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	batGroup.Position = UDim2.fromScale(0.5, 0.5)
	batGroup.Size = UDim2.fromOffset(48, 48)
	batGroup.BackgroundTransparency = 1
	batGroup.Visible = false
	batGroup.Parent = iconGroup
	makeBar(batGroup, UDim2.fromOffset(24, 5), UDim2.new(0.5, 0, 0.5, 0), -42, Color3.fromRGB(236, 176, 58), dark)

	local warpGroup = Instance.new("Frame")
	warpGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	warpGroup.Position = UDim2.fromScale(0.5, 0.5)
	warpGroup.Size = UDim2.fromOffset(48, 48)
	warpGroup.BackgroundTransparency = 1
	warpGroup.Visible = false
	warpGroup.Parent = iconGroup
	local warpInner = Instance.new("Frame")
	warpInner.AnchorPoint = Vector2.new(0.5, 0.5)
	warpInner.Position = UDim2.fromScale(0.5, 0.5)
	warpInner.Size = UDim2.fromOffset(18, 18)
	warpInner.Rotation = 45
	warpInner.BackgroundTransparency = 1
	warpInner.Parent = warpGroup
	local warpInnerStroke = makeStroke(warpInner, Color3.fromRGB(178, 128, 255), 2.4, 0.05)

	local healGroup = Instance.new("Frame")
	healGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	healGroup.Position = UDim2.fromScale(0.5, 0.5)
	healGroup.Size = UDim2.fromOffset(48, 48)
	healGroup.BackgroundTransparency = 1
	healGroup.Visible = false
	healGroup.Parent = iconGroup
	makeBar(healGroup, UDim2.fromOffset(22, 6), UDim2.fromScale(0.5, 0.5), 0, Color3.fromRGB(78, 232, 148), dark)
	makeBar(healGroup, UDim2.fromOffset(6, 22), UDim2.fromScale(0.5, 0.5), 0, Color3.fromRGB(78, 232, 148), dark)

	local skipGroup = Instance.new("Frame")
	skipGroup.AnchorPoint = Vector2.new(0.5, 0.5)
	skipGroup.Position = UDim2.fromScale(0.5, 0.5)
	skipGroup.Size = UDim2.fromOffset(48, 48)
	skipGroup.BackgroundTransparency = 1
	skipGroup.Visible = false
	skipGroup.Parent = iconGroup
	makeChevron(skipGroup, UDim2.new(0.38, 0, 0.5, 0), 15, 3.5, Color3.fromRGB(198, 214, 238), -90)
	makeChevron(skipGroup, UDim2.new(0.64, 0, 0.5, 0), 15, 3.5, Color3.fromRGB(198, 214, 238), -90)

	-- World-space Sky-Drop Guide Parts (vertical laser beam + exact spread bracket + drop tick marks)
	local skyBeam = makeFXPart(fxFolder, Vector3.new(0.65, 80, 0.25), Color3.fromRGB(255, 118, 42), Enum.Material.Neon, Enum.PartType.Block, 1)
	skyBeam.Name = "SkyGuideBeam"
	local skySpanBar = makeFXPart(fxFolder, Vector3.new(34, 0.55, 0.25), Color3.fromRGB(255, 118, 42), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
	skySpanBar.Name = "SkySpanBar"
	local skyCapL = makeFXPart(fxFolder, Vector3.new(0.55, 3.6, 0.25), Color3.fromRGB(255, 118, 42), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
	local skyCapR = makeFXPart(fxFolder, Vector3.new(0.55, 3.6, 0.25), Color3.fromRGB(255, 118, 42), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
	local skyDropTicks: { Part } = {}
	for _ = 1, 7 do
		local t = makeFXPart(fxFolder, Vector3.new(0.45, 2.2, 0.25), Color3.fromRGB(255, 224, 128), Enum.Material.Neon, Enum.PartType.Block, 1)
		table.insert(skyDropTicks, t)
	end
	local skyArrowL = makeFXPart(fxFolder, Vector3.new(4.2, 0.85, 0.25), Color3.fromRGB(255, 118, 42), Enum.Material.Neon, Enum.PartType.Block, 1)
	local skyArrowR = makeFXPart(fxFolder, Vector3.new(4.2, 0.85, 0.25), Color3.fromRGB(255, 118, 42), Enum.Material.Neon, Enum.PartType.Block, 1)

	-- Sculpted 3D Blender sky-drop target beacon mesh (lazily cloned once WeaponMeshes are ready!)
	local targetBeaconModel: Model? = nil
	local function ensureTargetBeacon(): Model?
		if targetBeaconModel and targetBeaconModel.Parent then
			return targetBeaconModel
		end
		local bm = WeaponMeshData.cloneAsset("Ret_TargetBeacon", fxFolder, 2.35, true, false)
		if bm then
			for _, d in bm:GetDescendants() do
				if d:IsA("BasePart") then d.CastShadow = false end
			end
			targetBeaconModel = bm
		end
		return targetBeaconModel
	end
	local function setBeaconVisible(vis: boolean, pos: Vector3?, col: Color3?, rotY: number?)
		local bm = if vis then ensureTargetBeacon() else targetBeaconModel
		if not bm then return end
		if vis and pos then
			bm:PivotTo(CFrame.new(pos) * CFrame.Angles(0, rotY or 0, 0))
			for _, d in bm:GetDescendants() do
				if d:IsA("MeshPart") then
					d.Transparency = 0.08
					if col and d.Name:find("_Primary") then d.Color = col
					elseif col and d.Name:find("_Accent") then d.Color = col:Lerp(Color3.new(1, 1, 1), 0.35) end
				end
			end
		else
			for _, d in bm:GetDescendants() do
				if d:IsA("MeshPart") then d.Transparency = 1 end
			end
		end
	end

	-- Sparse Grapple sightline dots (6 crisp segments)
	local grappleDots: { Part } = {}
	for _ = 1, 6 do
		local d = makeFXPart(fxFolder, Vector3.new(0.55, 0.55, 0.25), Color3.fromRGB(84, 214, 186), Enum.Material.Neon, Enum.PartType.Ball, 1)
		table.insert(grappleDots, d)
	end

	-- World-space HammerSlam / ThunderBolt blast zone preview (soft matte disc, zero glare!)
	local blastRing = makeFXPart(fxFolder, Vector3.new(0.25, 16, 16), Color3.fromRGB(255, 188, 72), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, 1)
	blastRing.Name = "BlastZonePreview"

	-- ==========================================================
	-- Aim Assist Trajectory Arrow Pool (soft cartoon translucent blinking triangles, zero-wind!)
	-- ==========================================================
	local aaCfg = Config.AIM_ASSIST
	local assistFolder = Instance.new("Folder")
	assistFolder.Name = "AimAssistArrows"
	assistFolder.Parent = fxFolder

	local function makeWedge(parent: Instance, color: Color3): WedgePart
		local w = Instance.new("WedgePart")
		w.Size = Vector3.new(0.16, 0.9, 1.9)
		w.Color = color
		w.Material = Enum.Material.SmoothPlastic
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.CastShadow = false
		w.Transparency = 1
		w.Parent = parent
		return w
	end

	type TriArrow = {
		top: WedgePart,
		bot: WedgePart,
	}
	local assistArrows: { TriArrow } = {}
	for _ = 1, aaCfg.MAX_ARROWS do
		table.insert(assistArrows, {
			top = makeWedge(assistFolder, Color3.fromRGB(255, 246, 178)),
			bot = makeWedge(assistFolder, Color3.fromRGB(255, 246, 178)),
		})
	end

	-- Soft friendly circular target marker pool (up to 6 for SkyShell split / ClusterBomb fan / TwinRocket!)
	local maxMarkers = aaCfg.MAX_MARKERS or 6
	type TargetMarker = { outer: Part, inner: Part }
	local assistMarkers: { TargetMarker } = {}
	for _ = 1, maxMarkers do
		table.insert(assistMarkers, {
			outer = makeFXPart(assistFolder, Vector3.new(0.16, 4.0, 4.0), Color3.fromRGB(255, 168, 92), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, 1),
			inner = makeFXPart(assistFolder, Vector3.new(0.20, 1.6, 1.6), Color3.fromRGB(255, 250, 210), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, 1),
		})
	end

	-- Exact symmetrical right-handed WedgePart basis pointing along local +X (flat in XY plane!)
	local TRI_TOP_ROT = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, 1), Vector3.new(0, 1, 0), Vector3.new(-1, 0, 0))
	local TRI_BOT_ROT = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.new(0, -1, 0), Vector3.new(-1, 0, 0))

	-- Reused Spherecast params (hits BoomIsland, solid PineTrees/Boulders, and BoomBots; ignores shooter & FX!)
	local aaRayParams = RaycastParams.new()
	aaRayParams.FilterType = Enum.RaycastFilterType.Exclude
	aaRayParams.IgnoreWater = true
	aaRayParams.RespectCanCollide = true

	local function hideAimAssist()
		for _, a in assistArrows do
			a.top.Transparency = 1
			a.bot.Transparency = 1
		end
		for _, m in assistMarkers do
			m.outer.Transparency = 1
			m.inner.Transparency = 1
		end
	end

	local function placeTriangle(a: TriArrow, pos: Vector3, angleRad: number, col: Color3, transp: number, scale: number)
		local lenX = 1.92 * scale
		local halfH = 0.92 * scale
		local thickZ = 0.16
		local baseCF = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, 0, angleRad)

		a.top.Size = Vector3.new(thickZ, halfH, lenX)
		a.bot.Size = Vector3.new(thickZ, halfH, lenX)
		a.top.CFrame = baseCF * CFrame.new(0, halfH * 0.5, 0) * TRI_TOP_ROT
		a.bot.CFrame = baseCF * CFrame.new(0, -halfH * 0.5, 0) * TRI_BOT_ROT
		a.top.Color = col
		a.bot.Color = col
		a.top.Transparency = transp
		a.bot.Transparency = transp
	end

	local function placeMarker(m: TargetMarker, pos: Vector3, col: Color3, scale: number, now: number, phaseOff: number, transpAdd: number?)
		local slowPulse = 0.5 + 0.5 * math.sin(now * 2.4 + phaseOff)
		local ringScale = scale * (0.94 + slowPulse * 0.14)
		local tAdd = transpAdd or 0
		m.outer.Size = Vector3.new(0.16, 4.0 * ringScale, 4.0 * ringScale)
		m.outer.CFrame = CFrame.new(pos.X, pos.Y, pos.Z) * CFrame.Angles(0, math.rad(90), 0)
		m.outer.Color = col
		m.outer.Transparency = math.clamp(0.46 + (1 - slowPulse) * 0.20 + tAdd, 0.30, 0.88)

		m.inner.Size = Vector3.new(0.20, 1.5 * ringScale, 1.5 * ringScale)
		m.inner.CFrame = CFrame.new(pos.X, pos.Y, pos.Z + 0.03) * CFrame.Angles(0, math.rad(90), 0)
		m.inner.Color = Color3.fromRGB(255, 252, 226)
		m.inner.Transparency = math.clamp(0.36 + (1 - slowPulse) * 0.18 + tAdd, 0.24, 0.85)
	end

	type SimResult = {
		xs: { number },
		ys: { number },
		angs: { number },
		dists: { number },
		arcDist: number,
		endPos: Vector3,
		endVel: Vector3,
		impactPos: Vector3?,
		impactIsWater: boolean,
		splitAtApex: boolean,
		hitGround: boolean,
	}

	local function simulateBallistic(
		startPos: Vector3,
		startVel: Vector3,
		accelY: number,
		radius: number,
		maxTime: number,
		maxVy: number?,
		checkApexSplit: boolean?,
		homingTarget: Vector2?,
		homingCfg: any?,
		bounceOpts: { restitution: number, friction: number, settleVn: number?, settleVt: number?, minVn: number?, maxBounces: number, fuseTime: number? }?
	): SimResult
		local dt = aaCfg.STEP_DT
		local totalTime = if bounceOpts and bounceOpts.fuseTime then math.min(maxTime, bounceOpts.fuseTime) else maxTime
		local maxSteps = math.floor(totalTime / dt)
		local pos = startPos
		local vel = startVel
		local arcDist = 0
		local elapsed = 0
		local bounces = 0
		local settled = false

		local xs: { number } = { pos.X }
		local ys: { number } = { pos.Y }
		local angs: { number } = { math.atan2(vel.Y, vel.X) }
		local dists: { number } = { 0 }

		local impactPos: Vector3? = nil
		local impactIsWater = false
		local splitAtApex = false
		local hitGround = false

		for _ = 1, maxSteps do
			elapsed += dt
			if settled then
				break
			end

			local nextVy = vel.Y + accelY * dt
			if maxVy then nextVy = math.min(maxVy, nextVy) end
			vel = Vector3.new(vel.X, nextVy, 0)

			-- Exact HomingRocket steering after BOOST_DELAY
			if homingTarget and homingCfg and elapsed >= homingCfg.BOOST_DELAY then
				local toTarget = Vector3.new(homingTarget.X - pos.X, homingTarget.Y - pos.Y, 0)
				if toTarget.Magnitude <= homingCfg.ARRIVE_RADIUS then
					impactPos = Vector3.new(pos.X, pos.Y, Config.PLANE_Z)
					hitGround = true
					break
				end
				if toTarget.Magnitude > 0.1 and vel.Magnitude > 0.1 then
					local curAng = math.atan2(vel.Y, vel.X)
					local tgtAng = math.atan2(toTarget.Y, toTarget.X)
					local diff = math.atan2(math.sin(tgtAng - curAng), math.cos(tgtAng - curAng))
					local maxStep = homingCfg.TURN_RATE * dt
					local newAng = curAng + math.clamp(diff, -maxStep, maxStep)
					vel = Vector3.new(math.cos(newAng), math.sin(newAng), 0) * homingCfg.CRUISE_SPEED
				end
			end

			local step = vel * dt
			local stepLen = step.Magnitude
			if stepLen < 0.001 then break end

			local hit = workspace:Spherecast(pos, radius, step, aaRayParams)
			if hit then
				local hp = Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z)
				arcDist += Vector2.new(hp.X - pos.X, hp.Y - pos.Y).Magnitude
				table.insert(xs, hp.X)
				table.insert(ys, hp.Y)
				table.insert(angs, math.atan2(vel.Y, vel.X))
				table.insert(dists, arcDist)

				if bounceOpts and bounces < bounceOpts.maxBounces then
					local n = Vector3.new(hit.Normal.X, hit.Normal.Y, 0)
					if n.Magnitude > 0.01 then
						n = n.Unit
						local ref = vel - 2 * vel:Dot(n) * n
						local tang = Vector3.new(-n.Y, n.X, 0)
						local vt = ref:Dot(tang) * bounceOpts.friction
						local vnRaw = math.max(0, ref:Dot(n)) * bounceOpts.restitution
						local vn = if bounceOpts.minVn then math.max(bounceOpts.minVn, math.abs(ref:Dot(n)) * bounceOpts.restitution) else vnRaw
						pos = hp + n * (radius + 0.08)
						bounces += 1
						if (not bounceOpts.minVn) and bounceOpts.settleVn and bounceOpts.settleVt and vn < bounceOpts.settleVn and math.abs(vt) < bounceOpts.settleVt then
							vel = Vector3.zero
							settled = true
							impactPos = pos
							hitGround = true
							break
						else
							vel = tang * vt + n * vn
							continue
						end
					end
				end

				pos = hp
				impactPos = hp
				hitGround = true
				break
			end

			local prevPos = pos
			pos = pos + step
			arcDist += stepLen

			if pos.Y <= Config.WATER_TOP_Y and prevPos.Y > Config.WATER_TOP_Y then
				local frac = (prevPos.Y - Config.WATER_TOP_Y) / math.max(0.001, prevPos.Y - pos.Y)
				local wx = prevPos.X + (pos.X - prevPos.X) * frac
				local wp = Vector3.new(wx, Config.WATER_TOP_Y, Config.PLANE_Z)
				arcDist += Vector2.new(wp.X - prevPos.X, wp.Y - prevPos.Y).Magnitude - stepLen
				table.insert(xs, wx)
				table.insert(ys, Config.WATER_TOP_Y)
				table.insert(angs, math.atan2(vel.Y, vel.X))
				table.insert(dists, arcDist)
				pos = wp
				impactPos = wp
				impactIsWater = true
				break
			end

			if pos.Y > 150 or math.abs(pos.X) > Config.OCEAN_HALF_X then
				break
			end

			table.insert(xs, pos.X)
			table.insert(ys, pos.Y)
			table.insert(angs, math.atan2(vel.Y, vel.X))
			table.insert(dists, arcDist)

			-- Exact SkyShell apex split trigger!
			if checkApexSplit and elapsed >= 0.35 and vel.Y <= 2.0 then
				splitAtApex = true
				impactPos = pos
				break
			end
		end

		if bounceOpts and bounceOpts.fuseTime and not impactPos then
			impactPos = pos
		end

		return {
			xs = xs,
			ys = ys,
			angs = angs,
			dists = dists,
			arcDist = arcDist,
			endPos = pos,
			endVel = vel,
			impactPos = impactPos,
			impactIsWater = impactIsWater,
			splitAtApex = splitAtApex,
			hitGround = hitGround,
		}
	end

	local function updateAimAssist(ctx: UpdateCtx, chPos: Vector3, baseCol: Color3)
		hideAimAssist()
		if not ctx.aimAssistEnabled or not ctx.isCharging then
			return
		end
		local spec = PROJECTILE_SPECS[ctx.weapon]
		if not spec then
			return
		end

		local excludeList: { Instance } = { fxFolder }
		if ctx.shooterChar then
			table.insert(excludeList, ctx.shooterChar)
		end
		aaRayParams.FilterDescendantsInstances = excludeList

		local dir = ctx.aimDir
		if dir.Magnitude < 0.01 then return end
		dir = dir.Unit
		local origin = Vector3.new(ctx.hrpPos.X, ctx.hrpPos.Y + spec.originYOff, Config.PLANE_Z)
		local pwr = math.clamp(ctx.chargePower, spec.minPower, 1)
		local speed = spec.minSpeed + (spec.maxSpeed - spec.minSpeed) * pwr
		local zFX = Config.PLANE_Z + aaCfg.Z_OFFSET
		local softCol = baseCol:Lerp(Color3.fromRGB(255, 248, 200), 0.62)
		local waterCol = Color3.fromRGB(118, 222, 255)
		local hitCol = baseCol:Lerp(Color3.fromRGB(255, 168, 92), 0.50)

		local triUsed = 0
		local markerUsed = 0

		local function emitChain(sim: SimResult, skipDist: number, maxBudget: number, colTint: Color3, scaleMul: number, transpAdd: number, phaseShift: number, trimEnd: number?)
			local n = #sim.xs
			if n < 2 or maxBudget <= 0 then return end
			local endDist = sim.arcDist - (trimEnd or (if sim.impactPos then 2.6 else 0.5))
			local span = endDist - skipDist
			if span < 0.4 then return end
			local spacing = math.max(aaCfg.ARROW_SPACING * (0.86 + 0.14 * scaleMul), span / maxBudget)
			local targetD = skipDist
			local localIdx = 0
			local sIdx = 2
			while targetD <= endDist and localIdx < maxBudget and triUsed < aaCfg.MAX_ARROWS do
				while sIdx < n and sim.dists[sIdx] < targetD do
					sIdx += 1
				end
				local d0 = sim.dists[sIdx - 1]
				local d1 = sim.dists[sIdx]
				local frac = if d1 > d0 then math.clamp((targetD - d0) / (d1 - d0), 0, 1) else 1
				local apX = sim.xs[sIdx - 1] + (sim.xs[sIdx] - sim.xs[sIdx - 1]) * frac
				local apY = sim.ys[sIdx - 1] + (sim.ys[sIdx] - sim.ys[sIdx - 1]) * frac
				local ang = sim.angs[sIdx]

				localIdx += 1
				triUsed += 1
				local blink = 0.5 + 0.5 * math.sin(ctx.now * 2.1 - localIdx * 0.34 - phaseShift)
				local col = colTint:Lerp(Color3.fromRGB(255, 255, 240), blink * 0.38)
				local transp = math.clamp(0.46 + (1 - blink) * 0.24 + (localIdx / math.max(1, maxBudget)) * 0.08 + transpAdd, 0.40, 0.84)
				local scArrow = (0.94 + blink * 0.08) * scaleMul
				placeTriangle(assistArrows[triUsed], Vector3.new(apX, apY, zFX), ang, col, transp, scArrow)
				targetD += spacing
			end
		end

		local function emitMarker(pos3: Vector3, colTint: Color3, scale: number, phaseOff: number, transpAdd: number?)
			if markerUsed >= maxMarkers then return end
			markerUsed += 1
			placeMarker(assistMarkers[markerUsed], Vector3.new(pos3.X, pos3.Y, zFX + 0.06), colTint, scale, ctx.now, phaseOff, transpAdd)
		end

		local function resolveMuzzle(spawnDir: Vector2): (Vector3, RaycastResult?)
			local hit = workspace:Spherecast(origin, math.max(0.35, spec.radius * 0.85), Vector3.new(spawnDir.X, spawnDir.Y, 0) * spec.spawnDist, ctx.terrainRayParams)
			if hit then
				return Vector3.new(hit.Position.X + hit.Normal.X * (spec.radius + 0.08), hit.Position.Y + hit.Normal.Y * (spec.radius + 0.08), Config.PLANE_Z), hit
			end
			return origin + Vector3.new(spawnDir.X, spawnDir.Y, 0) * spec.spawnDist, nil
		end

		local wName = ctx.weapon
		if wName == "TwinRocket" then
			-- Draw BOTH exact converging/crossing rocket arcs (1:1 mirror of WeaponService!)
			local cfg = Config.TWIN_ROCKET
			local baseAng = math.atan2(dir.Y, dir.X)
			local perp = Vector2.new(-dir.Y, dir.X)
			local budgetEach = math.floor(aaCfg.MAX_ARROWS / 2)
			for idx, side in { -1, 1 } do
				local ang = baseAng - side * math.rad(cfg.CONVERGE_DEG)
				local d2 = Vector2.new(math.cos(ang), math.sin(ang))
				local sideHit = workspace:Spherecast(origin, math.max(0.35, spec.radius * 0.85), Vector3.new(perp.X * side, perp.Y * side, 0) * cfg.OFFSET_PERP, ctx.terrainRayParams)
				local sideBase = if sideHit
					then Vector3.new(sideHit.Position.X + sideHit.Normal.X * (spec.radius + 0.08), sideHit.Position.Y + sideHit.Normal.Y * (spec.radius + 0.08), Config.PLANE_Z)
					else origin + Vector3.new(perp.X * side, perp.Y * side, 0) * cfg.OFFSET_PERP
				local mHit = workspace:Spherecast(sideBase, math.max(0.35, spec.radius * 0.85), Vector3.new(d2.X, d2.Y, 0) * spec.spawnDist, ctx.terrainRayParams)
				local startPos = if mHit
					then Vector3.new(mHit.Position.X + mHit.Normal.X * (spec.radius + 0.08), mHit.Position.Y + mHit.Normal.Y * (spec.radius + 0.08), Config.PLANE_Z)
					else sideBase + Vector3.new(d2.X, d2.Y, 0) * spec.spawnDist
				if mHit then
					emitMarker(mHit.Position, hitCol, 0.85, idx * 1.2)
				else
					local sim = simulateBallistic(startPos, Vector3.new(d2.X * speed, d2.Y * speed, 0), spec.accelY, spec.radius, aaCfg.MAX_SIM_TIME, nil, false, nil, nil, nil)
					local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.25
					emitChain(sim, skipD, budgetEach, softCol, 0.88, 0.02, (idx - 1) * 0.4)
					if sim.impactPos then
						emitMarker(sim.impactPos, if sim.impactIsWater then waterCol else hitCol, 0.88, idx * 0.9)
					end
				end
			end
		elseif wName == "SkyShell" then
			-- Main launch arc -> Apex Split Marker -> 3 Exact Diving Mortar Branches!
			local startPos, mHit = resolveMuzzle(dir)
			local splitPos: Vector3
			local splitVel: Vector3
			if mHit then
				splitPos = mHit.Position
				splitVel = Vector3.zero
			else
				local mainSim = simulateBallistic(startPos, Vector3.new(dir.X * speed, dir.Y * speed, 0), spec.accelY, spec.radius, aaCfg.MAX_SIM_TIME, nil, true, nil, nil, nil)
				local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
				emitChain(mainSim, skipD, 16, softCol, 0.96, 0, 0, 1.2)
				splitPos = mainSim.endPos
				splitVel = mainSim.endVel
				emitMarker(splitPos, Color3.fromRGB(204, 152, 255), 0.72, 0.5, 0.1)
			end
			local subCol = Color3.fromRGB(218, 178, 255)
			local subG = spec.accelY * 1.15
			local offsets = { -16, 0, 16 }
			for idx, vxOff in offsets do
				local sStart = splitPos + Vector3.new(vxOff * 0.08, -0.5, 0)
				local sVel = if mHit then Vector3.new(vxOff, 18, 0) else Vector3.new(splitVel.X * 0.25 + vxOff, -26, 0)
				local subSim = simulateBallistic(sStart, sVel, subG, spec.radius, 3.2, nil, false, nil, nil, nil)
				emitChain(subSim, 1.8, 12, subCol, 0.78, 0.08, 0.8 + idx * 0.25)
				if subSim.impactPos then
					emitMarker(subSim.impactPos, if subSim.impactIsWater then waterCol else Color3.fromRGB(196, 128, 255), 0.76, idx * 0.7)
				end
			end
		elseif wName == "ClusterBomb" then
			-- Throw + Bounce to Fuse -> Burst Marker -> 5 Exact Radial Bomblet Fan Arcs!
			local cfg = Config.CLUSTER_BOMB
			local startPos, mHit = resolveMuzzle(dir)
			local initVel = Vector3.new(dir.X * speed, dir.Y * speed, 0)
			if mHit then
				initVel = Vector3.new(initVel.X * 0.3, math.max(8, math.abs(initVel.Y) * cfg.BOUNCE_RESTITUTION * 0.4), 0)
			end
			local mainSim = simulateBallistic(startPos, initVel, spec.accelY, spec.radius, cfg.FUSE_SECONDS, nil, false, nil, nil, {
				restitution = cfg.BOUNCE_RESTITUTION,
				friction = cfg.BOUNCE_FRICTION,
				settleVn = cfg.SETTLE_VN,
				settleVt = cfg.SETTLE_VT,
				maxBounces = 3,
				fuseTime = cfg.FUSE_SECONDS,
			})
			local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
			emitChain(mainSim, skipD, 16, softCol, 0.96, 0, 0, 1.4)
			local burstPos = mainSim.endPos
			emitMarker(burstPos, hitCol, 0.92, 0.2)
			if not mainSim.impactIsWater then
				local fanCol = Color3.fromRGB(255, 206, 118)
				for i = 1, cfg.CLUSTER_COUNT do
					local frac = (i - 1) / (cfg.CLUSTER_COUNT - 1)
					local ang = math.rad(48 + frac * 84)
					local spd = 28 + (i % 2) * 8
					local subSim = simulateBallistic(burstPos + Vector3.new(0, 1.2, 0), Vector3.new(math.cos(ang) * spd, math.sin(ang) * spd, 0), -cfg.GRAVITY * 0.9, spec.radius * 0.7, 2.2, nil, false, nil, nil, nil)
					emitChain(subSim, 2.0, 8, fanCol, 0.70, 0.10, 0.7 + i * 0.2)
					if subSim.impactPos then
						emitMarker(subSim.impactPos, if subSim.impactIsWater then waterCol else Color3.fromRGB(255, 168, 72), 0.62, i * 0.5, 0.08)
					end
				end
			end
		elseif wName == "DrillShell" then
			-- Flight arc -> Terrain Entry dot -> Straight Underground Drill Line -> Final Explosion Circle!
			local cfg = Config.DRILL_SHELL
			local startPos, mHit = resolveMuzzle(dir)
			local entryPos: Vector3
			local drillDir: Vector3
			if mHit then
				entryPos = mHit.Position
				drillDir = Vector3.new(dir.X, dir.Y, 0).Unit
			else
				local flightSim = simulateBallistic(startPos, Vector3.new(dir.X * speed, dir.Y * speed, 0), spec.accelY, spec.radius, aaCfg.MAX_SIM_TIME, nil, false, nil, nil, nil)
				local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
				emitChain(flightSim, skipD, 24, softCol, 0.96, 0, 0, 1.2)
				if not flightSim.hitGround then
					if flightSim.impactPos then
						emitMarker(flightSim.impactPos, waterCol, 0.95, 0)
					end
					return
				end
				entryPos = flightSim.endPos
				drillDir = if flightSim.endVel.Magnitude > 0.1 then flightSim.endVel.Unit else Vector3.new(dir.X, dir.Y, 0).Unit
			end
			emitMarker(entryPos, Color3.fromRGB(255, 224, 128), 0.58, 0.4, 0.12)
			local drillLen = 26 * cfg.DRILL_DURATION
			local drillEnd = entryPos + drillDir * drillLen
			local dAng = math.atan2(drillDir.Y, drillDir.X)
			local drillSim: SimResult = {
				xs = { entryPos.X, drillEnd.X },
				ys = { entryPos.Y, drillEnd.Y },
				angs = { dAng, dAng },
				dists = { 0, drillLen },
				arcDist = drillLen,
				endPos = drillEnd,
				endVel = drillDir * 26,
				impactPos = drillEnd,
				impactIsWater = drillEnd.Y <= Config.WATER_TOP_Y,
				splitAtApex = false,
				hitGround = true,
			}
			emitChain(drillSim, 2.2, 6, Color3.fromRGB(255, 198, 76), 0.80, 0.04, 1.0, 1.8)
			emitMarker(drillEnd, hitCol, 1.02, 0.8)
		elseif wName == "RubberBomb" then
			-- Multi-bounce super bouncy preview (up to 4 rebounds or 4.0s fuse!)
			local cfg = Config.RUBBER_BOMB
			local startPos, mHit = resolveMuzzle(dir)
			local initVel = Vector3.new(dir.X * speed, dir.Y * speed, 0)
			if mHit then
				initVel = Vector3.new(initVel.X * 0.3, math.max(12, math.abs(initVel.Y) * cfg.BOUNCE_RESTITUTION * 0.45), 0)
			end
			local sim = simulateBallistic(startPos, initVel, spec.accelY, spec.radius, cfg.FUSE_SECONDS, nil, false, nil, nil, {
				restitution = cfg.BOUNCE_RESTITUTION,
				friction = cfg.BOUNCE_FRICTION,
				minVn = 18,
				maxBounces = 4,
				fuseTime = cfg.FUSE_SECONDS,
			})
			local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
			emitChain(sim, skipD, 38, softCol, 0.92, 0.02, 0)
			if sim.impactPos then
				emitMarker(sim.impactPos, if sim.impactIsWater then waterCol else hitCol, 0.96, 0)
			end
		elseif wName == "Grenade" or wName == "MagnetBomb" then
			-- Accurate throw + bounce preview to settle or fuse!
			local cfg = if wName == "Grenade" then Config.GRENADE else Config.MAGNET_BOMB
			local startPos, mHit = resolveMuzzle(dir)
			local initVel = Vector3.new(dir.X * speed, dir.Y * speed, 0)
			if mHit then
				initVel = Vector3.new(initVel.X * 0.3, math.max(8, math.abs(initVel.Y) * cfg.BOUNCE_RESTITUTION * 0.45), 0)
			end
			local sim = simulateBallistic(startPos, initVel, spec.accelY, spec.radius, cfg.FUSE_SECONDS, nil, false, nil, nil, {
				restitution = cfg.BOUNCE_RESTITUTION,
				friction = if wName == "Grenade" then Config.GRENADE.BOUNCE_FRICTION else 0.72,
				settleVn = if wName == "Grenade" then Config.GRENADE.SETTLE_VN else 10,
				settleVt = if wName == "Grenade" then Config.GRENADE.SETTLE_VT else 8,
				maxBounces = 3,
				fuseTime = cfg.FUSE_SECONDS,
			})
			local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
			emitChain(sim, skipD, 28, softCol, 0.94, 0, 0)
			if sim.impactPos then
				emitMarker(sim.impactPos, if sim.impactIsWater then waterCol else hitCol, 0.96, 0)
			end
		elseif wName == "HomingRocket" then
			-- Exact 0.45s launch arc, then bends smoothly into locked target!
			local startPos, mHit = resolveMuzzle(dir)
			if mHit then
				emitMarker(mHit.Position, hitCol, 0.95, 0)
			else
				local sim = simulateBallistic(startPos, Vector3.new(dir.X * speed, dir.Y * speed, 0), spec.accelY, spec.radius, aaCfg.MAX_SIM_TIME, nil, false, ctx.homingTargetPos, Config.HOMING_ROCKET, nil)
				emitChain(sim, 2.5, 28, Color3.fromRGB(168, 236, 255), 0.94, 0, 0)
				if sim.impactPos then
					emitMarker(sim.impactPos, if sim.impactIsWater then waterCol else Color3.fromRGB(118, 224, 255), 0.94, 0)
				end
			end
		else
			-- Single clean trajectory: Bazooka, StickyBomb, RubberDuck, PartyBalloon, BouncyPig
			local spawnDir = if spec.fixedSignSpawn
				then Vector2.new(if dir.X >= 0 then 1 else -1, spec.signSpawnY or 0).Unit
				else dir
			local startPos, mHit = resolveMuzzle(spawnDir)
			if mHit then
				emitMarker(mHit.Position, hitCol, 0.95, 0)
			else
				local sc = spec.speedScale or 1
				local vy = dir.Y * speed * sc
				if spec.minVy then vy = math.max(spec.minVy, vy) end
				local sim = simulateBallistic(startPos, Vector3.new(dir.X * speed * sc, vy, 0), spec.accelY, spec.radius, aaCfg.MAX_SIM_TIME, spec.maxVy, false, nil, nil, nil)
				local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
				emitChain(sim, skipD, 30, softCol, 0.96, 0, 0)
				if sim.impactPos then
					emitMarker(sim.impactPos, if sim.impactIsWater then waterCol else hitCol, 0.98, 0)
				end
			end
		end
	end

	local function hideWorldGuides()
		skyBeam.Transparency = 1
		skySpanBar.Transparency = 1
		skyCapL.Transparency = 1
		skyCapR.Transparency = 1
		skyArrowL.Transparency = 1
		skyArrowR.Transparency = 1
		for _, t in skyDropTicks do t.Transparency = 1 end
		for _, d in grappleDots do d.Transparency = 1 end
		blastRing.Transparency = 1
		setBeaconVisible(false)
		hideAimAssist()
	end

	local function hide()
		gui.Enabled = false
		hideWorldGuides()
	end

	local function update(ctx: UpdateCtx)
		local weapon = ctx.weapon
		local mode = ctx.mode
		local now = ctx.now
		local wm = UITheme.WeaponsMeta[weapon]
		local col = if wm then wm.Color else defaultRed

		hideWorldGuides()

		if mode == "jet" then
			gui.Enabled = false
			return
		end

		-- Reset sub-layers
		ringBack.Visible = false
		ringOuter.Visible = false
		centerDot.Visible = false
		tickGroup.Visible = false
		bracketGroup.Visible = false
		skyMarker.Visible = false
		iconGroup.Visible = false
		windGroup.Visible = false
		arrowGroup.Visible = false
		digGroup.Visible = false
		batGroup.Visible = false
		warpGroup.Visible = false
		healGroup.Visible = false
		skipGroup.Visible = false

		gui.Enabled = true
		local chPos = ctx.shoulderPos + Vector3.new(ctx.aimDir.X, ctx.aimDir.Y, 0) * Config.BAZOOKA.AIM_CROSSHAIR_DIST
		local aimDeg = math.deg(math.atan2(ctx.aimDir.Y, ctx.aimDir.X))

		if mode == "sky" then
			local spec = SKY_SPECS[weapon] or SKY_SPECS.AirDrop
			local tx = math.clamp(ctx.mouseWorldPos.X, -Config.AIR_DROP.MAX_X, Config.AIR_DROP.MAX_X)
			local rayHit = workspace:Raycast(Vector3.new(tx, spec.startY, Config.PLANE_Z), Vector3.new(0, -(spec.startY - Config.WATER_TOP_Y + 4), 0), ctx.terrainRayParams)
			local groundY = if rayHit then rayHit.Position.Y else Config.WATER_TOP_Y
			local zFX = Config.PLANE_Z + 4.4

			-- Vertical sky guide beam (pinpoint for ThunderBolt, subtle strip for wide drops)
			local slant = spec.slantX or 0
			local pTop = Vector3.new(tx + slant, spec.startY, zFX)
			local pBot = Vector3.new(tx, groundY, zFX)
			local delta = pBot - pTop
			local beamLen = delta.Magnitude
			local beamWidth = if spec.isPinpoint then 0.95 else 0.55
			local pulse = 0.5 + 0.5 * math.sin(now * 6)
			skyBeam.Size = Vector3.new(beamWidth, beamLen, 0.2)
			skyBeam.Color = col
			skyBeam.Transparency = (if spec.isPinpoint then 0.30 else 0.50) - pulse * 0.12
			skyBeam.CFrame = CFrame.new((pTop + pBot) * 0.5) * CFrame.Angles(0, 0, math.atan2(delta.Y, delta.X) + math.pi * 0.5)

			-- Exact-width horizontal landing spread bracket (in front of island face!)
			local barY = groundY + 1.4
			local w = spec.spreadX
			skySpanBar.Size = Vector3.new(w, if spec.isPinpoint then 0.45 else 0.65, 0.22)
			skySpanBar.Color = col
			skySpanBar.Transparency = 0.22
			skySpanBar.CFrame = CFrame.new(tx, barY, zFX)
			skyCapL.Size = Vector3.new(0.6, 3.8, 0.22)
			skyCapL.Color = col
			skyCapL.Transparency = 0.18
			skyCapL.CFrame = CFrame.new(tx - w * 0.5, barY + 0.9, zFX)
			skyCapR.Size = Vector3.new(0.6, 3.8, 0.22)
			skyCapR.Color = col
			skyCapR.Transparency = 0.18
			skyCapR.CFrame = CFrame.new(tx + w * 0.5, barY + 0.9, zFX)

			-- Crisp sculpted 3D Blender target beacon (fallback to primitive chevrons while loading!)
			local arrowY = barY + 8.5 + math.sin(now * 6) * 0.85
			local beaconM = ensureTargetBeacon()
			if beaconM then
				setBeaconVisible(true, Vector3.new(tx, barY + 2.6 + math.sin(now * 5.2) * 0.75, zFX + 0.15), col, now * 1.4)
				skyArrowL.Transparency = 1
				skyArrowR.Transparency = 1
			else
				skyArrowL.Color = col
				skyArrowR.Color = col
				skyArrowL.Transparency = 0.1
				skyArrowR.Transparency = 0.1
				skyArrowL.CFrame = CFrame.new(tx - 1.35, arrowY, zFX + 0.1) * CFrame.Angles(0, 0, -math.rad(42))
				skyArrowR.CFrame = CFrame.new(tx + 1.35, arrowY, zFX + 0.1) * CFrame.Angles(0, 0, math.rad(42))
			end

			-- Exact drop positions ticks
			if spec.count > 1 then
				for i = 1, spec.count do
					local t = skyDropTicks[i]
					if t then
						local frac = (i - 1) / (spec.count - 1)
						local ox = tx + (frac - 0.5) * w
						t.Color = if weapon == "FireRain" then Color3.fromRGB(255, 210, 72)
							elseif weapon == "IceStorm" then Color3.fromRGB(185, 244, 255)
							else Color3.fromRGB(255, 232, 138)
						t.Size = Vector3.new(0.55, 2.4, 0.25)
						t.Transparency = 0.18
						t.CFrame = CFrame.new(ox, barY + 1.9 + (if spec.hasPlaneArrow then (i - 1) * 0.15 else 0), zFX + 0.05)
					end
				end
			else
				-- ThunderBolt pinpoint blast zone ring!
				blastRing.Size = Vector3.new(0.22, Config.THUNDER_BOLT.DAMAGE_RADIUS * 2, Config.THUNDER_BOLT.DAMAGE_RADIUS * 2)
				blastRing.Color = col
				blastRing.Transparency = 0.80 + pulse * 0.06
				blastRing.CFrame = CFrame.new(tx, groundY, zFX - 0.2) * CFrame.Angles(0, math.rad(90), 0)
			end

			-- Downward chevron sky target marker floating gently above landing zone
			chPos = Vector3.new(tx, arrowY + 2.2, zFX + 0.2)
			skyMarker.Visible = true
			colorAllBars(skyChevTop, col)
			colorAllBars(skyChevBot, col)
			skyLandBar.BackgroundColor3 = col
		elseif mode == "melee" then
			local reach = getMeleeReach(weapon)
			local dirY = if weapon == "Shovel" then ctx.aimDir.Y else math.max(-0.2, ctx.aimDir.Y)
			local mDir = Vector3.new(ctx.aimDir.X, dirY, 0).Unit
			chPos = Vector3.new(ctx.hrpPos.X, ctx.hrpPos.Y, Config.PLANE_Z + 1.5) + mDir * reach
			ringBack.Visible = true
			ringOuter.Visible = true
			ringOuter.Size = UDim2.fromOffset(36, 36)
			ringBack.Size = UDim2.fromOffset(36, 36)
			ringStroke.Color = col
			iconGroup.Visible = true
			if weapon == "Bat" then
				batGroup.Visible = true
				batGroup.Rotation = if ctx.aimDir.X >= 0 then 0 else 180
				colorAllBars(batGroup, col)
			elseif weapon == "RocketFist" then
				arrowGroup.Visible = true
				arrowGroup.Rotation = -aimDeg
				colorAllBars(arrowGroup, col)
			elseif weapon == "Shovel" then
				digGroup.Visible = true
				colorAllBars(digGroup, col)
			elseif weapon == "HammerSlam" then
				digGroup.Visible = true
				colorAllBars(digGroup, col)
				blastRing.Size = Vector3.new(0.22, Config.HAMMER_SLAM.DIG_RADIUS * 2, Config.HAMMER_SLAM.DIG_RADIUS * 2)
				blastRing.Color = col
				blastRing.Transparency = 0.80
				blastRing.CFrame = CFrame.new(chPos.X, chPos.Y, Config.PLANE_Z + 4.2) * CFrame.Angles(0, math.rad(90), 0)
			elseif weapon == "WindFan" then
				windGroup.Visible = true
				windGroup.Rotation = -aimDeg
				colorAllBars(windGroup, col)
			end
		elseif mode == "deploy" then
			local signX = if ctx.aimDir.X >= 0 then 1 else -1
			local dropX = ctx.hrpPos.X + signX * 4.5
			local hit = workspace:Raycast(Vector3.new(dropX, ctx.hrpPos.Y + 4, Config.PLANE_Z), Vector3.new(0, -18, 0), ctx.terrainRayParams)
			local gy = if hit then hit.Position.Y + 1.5 else ctx.hrpPos.Y
			chPos = Vector3.new(dropX, gy + math.sin(now * 5) * 0.35, Config.PLANE_Z + 1.8)
			skyMarker.Visible = true
			colorAllBars(skyChevTop, col)
			colorAllBars(skyChevBot, col)
			skyLandBar.BackgroundColor3 = col
		elseif mode == "remote" then
			chPos = ctx.shoulderPos + Vector3.new(ctx.aimDir.X, ctx.aimDir.Y, 0) * 9.5
			iconGroup.Visible = true
			arrowGroup.Visible = true
			arrowGroup.Rotation = -aimDeg
			colorAllBars(arrowGroup, col)
		elseif mode == "grapple" then
			local origin = Vector3.new(ctx.hrpPos.X, ctx.hrpPos.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z)
			local hit = workspace:Raycast(origin, Vector3.new(ctx.aimDir.X, ctx.aimDir.Y, 0) * Config.GRAPPLE.MAX_RANGE, ctx.terrainRayParams)
			local gCol = if hit then Color3.fromRGB(72, 240, 198) else Color3.fromRGB(224, 72, 72)
			local endPos = if hit then Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z + 1.5) else ctx.shoulderPos + Vector3.new(ctx.aimDir.X, ctx.aimDir.Y, 0) * 18
			chPos = endPos
			ringBack.Visible = true
			ringOuter.Visible = true
			ringOuter.Size = UDim2.fromOffset(30, 30)
			ringBack.Size = UDim2.fromOffset(30, 30)
			ringStroke.Color = gCol
			centerDot.Visible = true
			centerDot.BackgroundColor3 = gCol
			local segVec = endPos - ctx.shoulderPos
			for i, d in grappleDots do
				local frac = i / (#grappleDots + 1)
				local dp = ctx.shoulderPos + segVec * frac
				d.Position = Vector3.new(dp.X, dp.Y, Config.PLANE_Z + 4.2)
				d.Color = gCol
				d.Transparency = if hit then 0.35 else 0.65
			end
		elseif mode == "warp" then
			chPos = Vector3.new(ctx.mouseWorldPos.X, ctx.mouseWorldPos.Y, Config.PLANE_Z + 1.8)
			local wCol = if ctx.isWarpClear then Color3.fromRGB(178, 128, 255) else Color3.fromRGB(240, 62, 62)
			ringBack.Visible = true
			ringOuter.Visible = true
			ringOuter.Size = UDim2.fromOffset(36, 36)
			ringBack.Size = UDim2.fromOffset(36, 36)
			ringStroke.Color = wCol
			iconGroup.Visible = true
			warpGroup.Visible = true
			warpInnerStroke.Color = wCol
			warpInner.Rotation = (now * 75) % 360
		elseif mode == "self" then
			chPos = Vector3.new(ctx.hrpPos.X, ctx.hrpPos.Y + 4.4 + math.sin(now * 4) * 0.25, Config.PLANE_Z + 1.8)
			ringBack.Visible = true
			ringOuter.Visible = true
			ringOuter.Size = UDim2.fromOffset(38, 38)
			ringBack.Size = UDim2.fromOffset(38, 38)
			ringStroke.Color = col
			iconGroup.Visible = true
			if weapon == "MedCrate" then
				healGroup.Visible = true
				colorAllBars(healGroup, col)
			else
				skipGroup.Visible = true
				colorAllBars(skipGroup, col)
			end
		elseif mode == "homing" then
			if ctx.homingLocked then
				gui.Enabled = false
				updateAimAssist(ctx, chPos, Color3.fromRGB(72, 224, 255))
				return
			end
			chPos = Vector3.new(ctx.mouseWorldPos.X, ctx.mouseWorldPos.Y, Config.PLANE_Z + 1.5)
			local hCol = Color3.fromRGB(72, 224, 255)
			ringBack.Visible = true
			ringOuter.Visible = true
			ringOuter.Size = UDim2.fromOffset(26, 26)
			ringBack.Size = UDim2.fromOffset(26, 26)
			ringStroke.Color = hCol
			centerDot.Visible = true
			centerDot.BackgroundColor3 = hCol
			bracketGroup.Visible = true
			colorAllBars(bracketGroup, hCol)
		elseif mode == "throw" then
			ringBack.Visible = true
			ringOuter.Visible = true
			ringOuter.Size = UDim2.fromOffset(30, 30)
			ringBack.Size = UDim2.fromOffset(30, 30)
			ringStroke.Color = col
			centerDot.Visible = true
			centerDot.BackgroundColor3 = col
			tickGroup.Visible = true
			tickGroup.Rotation = 45
			for _, tk in ticks do tk.BackgroundColor3 = col end
		else -- "launcher"
			ringBack.Visible = true
			ringOuter.Visible = true
			ringOuter.Size = UDim2.fromOffset(32, 32)
			ringBack.Size = UDim2.fromOffset(32, 32)
			ringStroke.Color = col
			centerDot.Visible = true
			centerDot.BackgroundColor3 = col
			tickGroup.Visible = true
			tickGroup.Rotation = (now * 55) % 360
			for _, tk in ticks do tk.BackgroundColor3 = col end
		end

		anchor.Position = chPos
		updateAimAssist(ctx, chPos, col)
	end

	return {
		update = update,
		hide = hide,
	}
end

return AimReticle
