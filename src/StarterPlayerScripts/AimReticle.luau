-- Purpose-matched World-Space Aiming Reticles for all 30 Boom Squad weapons!
-- Zero bloom, hollow see-through vector BillboardGuis + exact-width world-space drop/reach guides.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MapRegistry = require(Shared:WaitForChild("MapRegistry"))
local ProjectilePhysics = require(Shared:WaitForChild("ProjectilePhysics"))
local UltimateTargeting = require(Shared:WaitForChild("UltimateTargeting"))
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

-- Single source of truth: launch specs live in ProjectilePhysics.luau (1:1 with WeaponService!)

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

local DARK_STROKE_COL = Color3.fromRGB(16, 20, 26)
local barTintCache = setmetatable({}, { __mode = "k" }) :: any

local function colorAllBars(root: Instance, col: Color3)
	local rec = barTintCache[root]
	if not rec then
		local frames: { Frame } = {}
		local strokes: { UIStroke } = {}
		for _, d in root:GetDescendants() do
			if d:IsA("Frame") and d.BackgroundTransparency < 0.99 then
				table.insert(frames, d)
			elseif d:IsA("UIStroke") and d.Color ~= DARK_STROKE_COL then
				table.insert(strokes, d)
			end
		end
		rec = { lastCol = nil :: Color3?, frames = frames, strokes = strokes }
		barTintCache[root] = rec
	end
	if rec.lastCol == col then
		return
	end
	rec.lastCol = col
	for _, f in rec.frames do
		f.BackgroundColor3 = col
	end
	for _, s in rec.strokes do
		s.Color = col
	end
end

local SKY_SPECS: { [string]: { startY: number, maxX: number, isPinpoint: boolean? } } = {
	AirDrop = {
		startY = Config.AIR_DROP.PLANE_Y,
		maxX = Config.AIR_DROP.MAX_X,
	},
	FireRain = {
		startY = Config.FIRE_RAIN.START_Y,
		maxX = Config.FIRE_RAIN.MAX_X,
	},
	MeteorRain = {
		startY = Config.METEOR_RAIN.START_Y,
		maxX = Config.METEOR_RAIN.MAX_X,
	},
	IceStorm = {
		startY = Config.ICE_STORM.START_Y,
		maxX = Config.ICE_STORM.MAX_X,
	},
	ThunderBolt = {
		startY = 112,
		maxX = Config.THUNDER_BOLT.MAX_X,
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
		topOut: WedgePart,
		botOut: WedgePart,
	}
	local assistArrows: { TriArrow } = {}
	local outlineCol = Color3.fromRGB(16, 18, 24)
	for _ = 1, aaCfg.MAX_ARROWS do
		table.insert(assistArrows, {
			top = makeWedge(assistFolder, Color3.fromRGB(255, 198, 36)),
			bot = makeWedge(assistFolder, Color3.fromRGB(255, 198, 36)),
			topOut = makeWedge(assistFolder, outlineCol),
			botOut = makeWedge(assistFolder, outlineCol),
		})
	end

	-- High-contrast circular target marker pool with dark outline ring!
	local maxMarkers = math.max(aaCfg.MAX_MARKERS or 6, 9)
	type TargetMarker = { ringOut: Part, outer: Part, inner: Part }
	local assistMarkers: { TargetMarker } = {}
	for _ = 1, maxMarkers do
		table.insert(assistMarkers, {
			ringOut = makeFXPart(assistFolder, Vector3.new(0.14, 4.9, 4.9), outlineCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, 1),
			outer = makeFXPart(assistFolder, Vector3.new(0.18, 4.2, 4.2), Color3.fromRGB(255, 108, 38), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, 1),
			inner = makeFXPart(assistFolder, Vector3.new(0.22, 1.7, 1.7), Color3.fromRGB(255, 250, 210), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, 1),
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

	-- Perspective parallax compensation: keeps arrows & landing rings on top of BoomIsland (Z=zFX)
	-- while appearing at the EXACT screen-space pixel of the true Z=0 impact point at EVERY camera zoom!
	local function compensateParallax(posXY: Vector3, zFX: number): (Vector3, number)
		local cam = workspace.CurrentCamera
		if not cam then
			return Vector3.new(posXY.X, posXY.Y, zFX), 1
		end
		local camP = cam.CFrame.Position
		local denom = math.max(1, camP.Z - Config.PLANE_Z)
		local ratio = math.clamp((camP.Z - zFX) / denom, 0.25, 1.0)
		return Vector3.new(camP.X + (posXY.X - camP.X) * ratio, camP.Y + (posXY.Y - camP.Y) * ratio, zFX), ratio
	end

	local shownTriCount = 0
	local shownMarkerCount = 0
	local beaconWasVisible = false
	local worldGuidesDirty = true

	local function hideAimAssist()
		if shownTriCount > 0 then
			for i = 1, shownTriCount do
				local a = assistArrows[i]
				a.top.Transparency = 1
				a.bot.Transparency = 1
				a.topOut.Transparency = 1
				a.botOut.Transparency = 1
			end
			shownTriCount = 0
		end
		if shownMarkerCount > 0 then
			for i = 1, shownMarkerCount do
				local m = assistMarkers[i]
				m.ringOut.Transparency = 1
				m.outer.Transparency = 1
				m.inner.Transparency = 1
			end
			shownMarkerCount = 0
		end
	end

	local function placeTriangle(a: TriArrow, pos: Vector3, angleRad: number, col: Color3, transp: number, scale: number)
		local drawPos, ratio = compensateParallax(pos, pos.Z)
		local s = scale * ratio
		local lenX = 2.75 * s
		local halfH = 1.36 * s
		local thickZ = 0.22
		local baseCF = CFrame.new(drawPos.X, drawPos.Y, drawPos.Z) * CFrame.Angles(0, 0, angleRad)

		-- Crisp dark backing silhouette so bright arrows pop on white kitchen tiles, oak wood & sky!
		local outLenX = lenX * 1.28
		local outHalfH = halfH * 1.34
		local outCF = CFrame.new(drawPos.X, drawPos.Y, drawPos.Z - 0.08) * CFrame.Angles(0, 0, angleRad)
		a.topOut.Size = Vector3.new(thickZ, outHalfH, outLenX)
		a.botOut.Size = Vector3.new(thickZ, outHalfH, outLenX)
		a.topOut.CFrame = outCF * CFrame.new(0, outHalfH * 0.5, 0) * TRI_TOP_ROT
		a.botOut.CFrame = outCF * CFrame.new(0, -outHalfH * 0.5, 0) * TRI_BOT_ROT
		a.topOut.Transparency = math.clamp(transp + 0.06, 0.08, 0.45)
		a.botOut.Transparency = math.clamp(transp + 0.06, 0.08, 0.45)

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
		local drawPos, ratio = compensateParallax(pos, pos.Z)
		local slowPulse = 0.5 + 0.5 * math.sin(now * 2.8 + phaseOff)
		local ringScale = scale * ratio * (0.94 + slowPulse * 0.14)
		local tAdd = transpAdd or 0
		m.ringOut.Size = Vector3.new(0.16, 4.9 * ringScale, 4.9 * ringScale)
		m.ringOut.CFrame = CFrame.new(drawPos.X, drawPos.Y, drawPos.Z - 0.05) * CFrame.Angles(0, math.rad(90), 0)
		m.ringOut.Transparency = math.clamp(0.14 + tAdd, 0.10, 0.55)

		m.outer.Size = Vector3.new(0.20, 4.15 * ringScale, 4.15 * ringScale)
		m.outer.CFrame = CFrame.new(drawPos.X, drawPos.Y, drawPos.Z) * CFrame.Angles(0, math.rad(90), 0)
		m.outer.Color = col
		m.outer.Transparency = math.clamp(0.08 + (1 - slowPulse) * 0.12 + tAdd, 0.05, 0.45)

		m.inner.Size = Vector3.new(0.24, 1.65 * ringScale, 1.65 * ringScale)
		m.inner.CFrame = CFrame.new(drawPos.X, drawPos.Y, drawPos.Z + 0.04) * CFrame.Angles(0, math.rad(90), 0)
		m.inner.Color = Color3.fromRGB(255, 248, 178)
		m.inner.Transparency = math.clamp(0.05 + (1 - slowPulse) * 0.10 + tAdd, 0.02, 0.40)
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
		firstLandPos: Vector3?,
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
		bounceKind: ProjectilePhysics.BounceKind?,
		opts: { maxBounces: number?, airFuse: number?, walkDir: number?, fuseStopsAtEnd: boolean? }?
	): SimResult
		local dt = ProjectilePhysics.FIXED_DT
		local maxSteps = math.floor(maxTime / dt + 0.0001)
		local pos = startPos
		local vel = startVel
		local arcDist = 0
		local elapsed = 0
		local hopTimer = 0
		local bounces = 0
		local settled = false
		local walkDir = (opts and opts.walkDir) or 1
		local maxBounces = opts and opts.maxBounces
		local airFuse = opts and opts.airFuse
		local fuseStopsAtEnd = opts and opts.fuseStopsAtEnd == true

		local xs: { number } = { pos.X }
		local ys: { number } = { pos.Y }
		local angs: { number } = { math.atan2(vel.Y, vel.X) }
		local dists: { number } = { 0 }

		local impactPos: Vector3? = nil
		local firstLandPos: Vector3? = nil
		local impactIsWater = false
		local splitAtApex = false
		local hitGround = false
		local targetPos3 = if homingTarget then Vector3.new(homingTarget.X, homingTarget.Y, Config.PLANE_Z) else nil

		for _ = 1, maxSteps do
			elapsed += dt
			hopTimer += dt
			if settled then
				break
			end

			-- Exact HomingRocket steering & speed ramp after BOOST_DELAY
			if targetPos3 and homingCfg and elapsed >= homingCfg.BOOST_DELAY then
				if (targetPos3 - pos).Magnitude <= homingCfg.ARRIVE_RADIUS then
					impactPos = Vector3.new(pos.X, pos.Y, Config.PLANE_Z)
					hitGround = true
					break
				end
				vel = ProjectilePhysics.stepHomingVelocity(vel, pos, targetPos3, dt, 0, homingCfg)
			else
				local nextVy = vel.Y + accelY * dt
				if maxVy then nextVy = math.min(maxVy, nextVy) end
				vel = Vector3.new(vel.X, nextVy, 0)
			end

			local step = vel * dt
			local stepLen = step.Magnitude
			if stepLen < 0.0005 then
				continue
			end

			local hit = workspace:Spherecast(pos, radius, step, aaRayParams)
			if hit then
				local hp = Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z)
				if not firstLandPos then
					firstLandPos = hp
				end
				arcDist += Vector2.new(hp.X - pos.X, hp.Y - pos.Y).Magnitude
				table.insert(xs, hp.X)
				table.insert(ys, hp.Y)
				table.insert(angs, math.atan2(vel.Y, vel.X))
				table.insert(dists, arcDist)

				if bounceKind then
					bounces += 1
					if bounceKind == "sub" and ((maxBounces and bounces >= maxBounces) or (airFuse and elapsed >= airFuse)) then
						pos = hp
						impactPos = hp
						hitGround = true
						break
					end
					local np, nv, isSettled, newWalkDir, consumedHop = ProjectilePhysics.resolveBounce(
						bounceKind, vel, hit.Normal, hit.Position, radius, walkDir, hopTimer > 0.35
					)
					pos, vel, settled, walkDir = np, nv, isSettled, newWalkDir
					if consumedHop then hopTimer = 0 end
					if settled then
						impactPos = pos
						hitGround = true
						break
					end
					continue
				end

				pos = hp
				impactPos = hp
				hitGround = true
				break
			end

			local prevPos = pos
			pos = pos + step
			arcDist += stepLen

			local activeMapDef = MapRegistry.get(ReplicatedStorage:GetAttribute("CurrentMapId"))
			local waterY = MapRegistry.getWaterSurfaceYAt(activeMapDef, pos.X)
			if waterY ~= nil and pos.Y <= waterY and prevPos.Y > waterY then
				local frac = (prevPos.Y - waterY) / math.max(0.001, prevPos.Y - pos.Y)
				local wx = prevPos.X + (pos.X - prevPos.X) * frac
				local wp = Vector3.new(wx, waterY, Config.PLANE_Z)
				arcDist += Vector2.new(wp.X - prevPos.X, wp.Y - prevPos.Y).Magnitude - stepLen
				table.insert(xs, wx)
				table.insert(ys, waterY)
				table.insert(angs, math.atan2(vel.Y, vel.X))
				table.insert(dists, arcDist)
				pos = wp
				impactPos = wp
				impactIsWater = true
				break
			elseif waterY == nil and pos.Y <= -48 then
				break
			end

			if pos.Y > 220 or math.abs(pos.X) > Config.OCEAN_HALF_X then
				if fuseStopsAtEnd then
					impactPos = pos
				end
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

		if (bounceKind or fuseStopsAtEnd) and not impactPos then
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
			firstLandPos = firstLandPos,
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
		local spec = ProjectilePhysics.getSpec(ctx.weapon)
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
		local zFX = Config.PLANE_Z + aaCfg.Z_OFFSET
		local softCol = baseCol:Lerp(Color3.fromRGB(255, 198, 36), 0.72)
		local waterCol = Color3.fromRGB(48, 198, 255)
		local hitCol = Color3.fromRGB(255, 92, 32)

		local triUsed = 0
		local markerUsed = 0

		local function emitChain(sim: SimResult, skipDist: number, maxBudget: number, colTint: Color3, scaleMul: number, transpAdd: number, phaseShift: number, trimEnd: number?)
			local n = #sim.xs
			if n < 2 or maxBudget <= 0 then return end
			local endDist = sim.arcDist - (trimEnd or (if sim.impactPos then 1.6 else 0.4))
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
				local blink = 0.5 + 0.5 * math.sin(ctx.now * 3.2 - localIdx * 0.34 - phaseShift)
				local col = colTint:Lerp(Color3.fromRGB(255, 242, 108), blink * 0.42)
				local transp = math.clamp(0.05 + (1 - blink) * 0.14 + (localIdx / math.max(1, maxBudget)) * 0.06 + transpAdd, 0.04, 0.32)
				local scArrow = (0.98 + blink * 0.12) * scaleMul
				if triUsed > shownTriCount then
					shownTriCount = triUsed
				end
				placeTriangle(assistArrows[triUsed], Vector3.new(apX, apY, zFX), ang, col, transp, scArrow)
				targetD += spacing
			end
		end

		local function emitMarker(pos3: Vector3, colTint: Color3, scale: number, phaseOff: number, transpAdd: number?)
			if markerUsed >= maxMarkers then return end
			markerUsed += 1
			if markerUsed > shownMarkerCount then
				shownMarkerCount = markerUsed
			end
			placeMarker(assistMarkers[markerUsed], Vector3.new(pos3.X, pos3.Y, zFX + 0.06), colTint, scale, ctx.now, phaseOff, transpAdd)
		end

		local function resolveMuzzle(spawnDir: Vector2): (Vector3, RaycastResult?)
			return ProjectilePhysics.resolveSpawnPos(origin, spawnDir, spec.spawnDist, spec.radius, ctx.terrainRayParams)
		end

		local wName = ctx.weapon
		if wName == "TwinRocket" then
			local speed = ProjectilePhysics.getLaunchSpeed(spec, pwr)
			local budgetEach = math.floor(aaCfg.MAX_ARROWS / 2)
			for idx, side in { -1, 1 } do
				local startPos, d2, mHit = ProjectilePhysics.getTwinRocketBranch(origin, dir, side, ctx.terrainRayParams)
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
			local initVel = ProjectilePhysics.computeInitialVelocity(spec, dir, pwr)
			local startPos, mHit = resolveMuzzle(dir)
			local splitPos: Vector3
			local splitVel: Vector3
			if mHit then
				splitPos = mHit.Position
				splitVel = Vector3.zero
			else
				local mainSim = simulateBallistic(startPos, initVel, spec.accelY, spec.radius, aaCfg.MAX_SIM_TIME, nil, true, nil, nil, nil)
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
				local sStart = if mHit then splitPos + Vector3.new(vxOff * 0.04, 0.4, 0) else splitPos + Vector3.new(vxOff * 0.08, -0.5, 0)
				local sVel = if mHit then Vector3.new(vxOff, 18, 0) else Vector3.new(splitVel.X * 0.25 + vxOff, -26, 0)
				local subSim = simulateBallistic(sStart, sVel, subG, ProjectilePhysics.SUB_RADIUS, 3.8, nil, false, nil, nil, "sub", {
					maxBounces = ProjectilePhysics.SUB_MAX_BOUNCES,
					airFuse = 3.8 * 0.65,
				})
				emitChain(subSim, 1.8, 16, subCol, 0.78, 0.08, 0.8 + idx * 0.25)
				if subSim.impactPos then
					emitMarker(subSim.impactPos, if subSim.impactIsWater then waterCol else Color3.fromRGB(196, 128, 255), 0.76, idx * 0.7)
				end
			end
		elseif wName == "ClusterBomb" then
			local cfg = Config.CLUSTER_BOMB
			local startPos, mHit = resolveMuzzle(dir)
			local initVel = ProjectilePhysics.computeInitialVelocity(spec, dir, pwr)
			if mHit then
				initVel = ProjectilePhysics.computeMuzzleHitVelocity("cluster", initVel)
			end
			local mainSim = simulateBallistic(startPos, initVel, spec.accelY, spec.radius, cfg.FUSE_SECONDS, nil, false, nil, nil, "cluster", {
				fuseStopsAtEnd = true,
			})
			local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
			emitChain(mainSim, skipD, 20, softCol, 0.96, 0, 0, 1.4)
			local burstPos = mainSim.endPos
			emitMarker(burstPos, hitCol, 0.92, 0.2)
			if not mainSim.impactIsWater then
				local fanCol = Color3.fromRGB(255, 206, 118)
				for i = 1, cfg.CLUSTER_COUNT do
					local frac = (i - 1) / (cfg.CLUSTER_COUNT - 1)
					local ang = math.rad(48 + frac * 84)
					local spd = 28 + (i % 2) * 8
					local subSim = simulateBallistic(burstPos + Vector3.new(0, 1.2, 0), Vector3.new(math.cos(ang) * spd, math.sin(ang) * spd, 0), -cfg.GRAVITY * 0.9, ProjectilePhysics.SUB_RADIUS, 2.8, nil, false, nil, nil, "sub", {
						maxBounces = ProjectilePhysics.SUB_MAX_BOUNCES,
						airFuse = 2.8 * 0.65,
					})
					emitChain(subSim, 2.0, 10, fanCol, 0.70, 0.10, 0.7 + i * 0.2)
					if subSim.impactPos then
						emitMarker(subSim.impactPos, if subSim.impactIsWater then waterCol else Color3.fromRGB(255, 168, 72), 0.62, i * 0.5, 0.08)
					end
				end
			end
		elseif wName == "DrillShell" then
			local cfg = Config.DRILL_SHELL
			local startPos, mHit = resolveMuzzle(dir)
			local initVel = ProjectilePhysics.computeInitialVelocity(spec, dir, pwr)
			local entryPos: Vector3
			local drillDir: Vector3
			if mHit then
				entryPos = Vector3.new(mHit.Position.X, mHit.Position.Y, Config.PLANE_Z)
				drillDir = initVel.Unit
			else
				local flightSim = simulateBallistic(startPos, initVel, spec.accelY, spec.radius, aaCfg.MAX_SIM_TIME, nil, false, nil, nil, nil)
				local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
				emitChain(flightSim, skipD, 26, softCol, 0.96, 0, 0, 1.2)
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
			local drillLen = ProjectilePhysics.DRILL_SPEED * cfg.DRILL_DURATION
			local drillEnd = entryPos + drillDir * drillLen
			local dAng = math.atan2(drillDir.Y, drillDir.X)
			local drillSim: SimResult = {
				xs = { entryPos.X, drillEnd.X },
				ys = { entryPos.Y, drillEnd.Y },
				angs = { dAng, dAng },
				dists = { 0, drillLen },
				arcDist = drillLen,
				endPos = drillEnd,
				endVel = drillDir * ProjectilePhysics.DRILL_SPEED,
				impactPos = drillEnd,
				firstLandPos = entryPos,
				impactIsWater = drillEnd.Y <= Config.WATER_TOP_Y,
				splitAtApex = false,
				hitGround = true,
			}
			emitChain(drillSim, 2.2, 6, Color3.fromRGB(255, 198, 76), 0.80, 0.04, 1.0, 1.6)
			emitMarker(drillEnd, hitCol, 1.02, 0.8)
		elseif wName == "RubberBomb" or wName == "Grenade" or wName == "MagnetBomb" then
			local bKind = spec.bounceKind :: ProjectilePhysics.BounceKind
			local startPos, mHit = resolveMuzzle(dir)
			local initVel = ProjectilePhysics.computeInitialVelocity(spec, dir, pwr)
			if mHit then
				initVel = ProjectilePhysics.computeMuzzleHitVelocity(bKind, initVel)
			end
			local fuseT = spec.fuseTime or aaCfg.MAX_SIM_TIME
			local sim = simulateBallistic(startPos, initVel, spec.accelY, spec.radius, fuseT, nil, false, nil, nil, bKind, {
				fuseStopsAtEnd = true,
			})
			local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
			local arrowBudget = if wName == "RubberBomb" then 54 else 32
			emitChain(sim, skipD, arrowBudget, softCol, 0.92, 0.01, 0)
			if sim.impactPos then
				emitMarker(sim.impactPos, if sim.impactIsWater then waterCol else hitCol, 0.96, 0)
			end
		elseif wName == "RubberDuck" or wName == "BouncyPig" then
			local bKind = spec.bounceKind :: ProjectilePhysics.BounceKind
			local sign = if dir.X >= 0 then 1 else -1
			local startPos = resolveMuzzle(ProjectilePhysics.getSpawnDir(spec, dir))
			local initVel = ProjectilePhysics.computeInitialVelocity(spec, dir, pwr)
			local fuseT = spec.fuseTime or aaCfg.MAX_SIM_TIME
			local sim = simulateBallistic(startPos, initVel, spec.accelY, spec.radius, fuseT, nil, false, nil, nil, bKind, {
				walkDir = sign,
				fuseStopsAtEnd = true,
			})
			local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
			emitChain(sim, skipD, 42, softCol, 0.88, 0.02, 0)
			if sim.firstLandPos and (sim.firstLandPos - (sim.impactPos or sim.firstLandPos)).Magnitude > 6 then
				emitMarker(sim.firstLandPos, Color3.fromRGB(255, 224, 128), 0.56, 0.4, 0.14)
			end
			if sim.impactPos then
				emitMarker(sim.impactPos, if sim.impactIsWater then waterCol else hitCol, 0.96, 0)
			end
		elseif wName == "HomingRocket" then
			local startPos, mHit = resolveMuzzle(dir)
			if mHit then
				emitMarker(mHit.Position, hitCol, 0.95, 0)
			else
				local initVel = ProjectilePhysics.computeInitialVelocity(spec, dir, pwr)
				local sim = simulateBallistic(startPos, initVel, spec.accelY, spec.radius, Config.HOMING_ROCKET.MAX_LIFETIME, nil, false, ctx.homingTargetPos, Config.HOMING_ROCKET, nil)
				emitChain(sim, 2.5, 32, Color3.fromRGB(168, 236, 255), 0.94, 0, 0)
				if sim.impactPos then
					emitMarker(sim.impactPos, if sim.impactIsWater then waterCol else Color3.fromRGB(118, 224, 255), 0.94, 0)
				end
			end
		else
			-- Bazooka, StickyBomb, PartyBalloon (all exact via ProjectilePhysics!)
			local spawnDir = ProjectilePhysics.getSpawnDir(spec, dir)
			local startPos, mHit = resolveMuzzle(spawnDir)
			if mHit then
				emitMarker(mHit.Position, hitCol, 0.95, 0)
			else
				local initVel = ProjectilePhysics.computeInitialVelocity(spec, dir, pwr)
				local maxT = spec.fuseTime or aaCfg.MAX_SIM_TIME
				local fuseStops = spec.fuseTime ~= nil
				local sim = simulateBallistic(startPos, initVel, spec.accelY, spec.radius, maxT, spec.maxVy, false, nil, nil, nil, {
					fuseStopsAtEnd = fuseStops,
				})
				local skipD = Vector2.new(chPos.X - startPos.X, chPos.Y - startPos.Y).Magnitude + 0.35
				emitChain(sim, skipD, 34, softCol, 0.96, 0, 0)
				if sim.impactPos then
					emitMarker(sim.impactPos, if sim.impactIsWater then waterCol else hitCol, 0.98, 0)
				end
			end
		end
	end

	local function hideWorldGuides()
		if worldGuidesDirty then
			worldGuidesDirty = false
			skyBeam.Transparency = 1
			skySpanBar.Transparency = 1
			skyCapL.Transparency = 1
			skyCapR.Transparency = 1
			skyArrowL.Transparency = 1
			skyArrowR.Transparency = 1
			for _, t in skyDropTicks do t.Transparency = 1 end
			for _, d in grappleDots do d.Transparency = 1 end
			blastRing.Transparency = 1
		end
		if beaconWasVisible then
			beaconWasVisible = false
			setBeaconVisible(false)
		end
		hideAimAssist()
	end

	local function hide()
		gui.Enabled = false
		hideWorldGuides()
	end

	local skyPlanCache = { key = "", expiresAt = 0, plan = nil }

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
			worldGuidesDirty = true
			local spec = SKY_SPECS[weapon] or SKY_SPECS.AirDrop
			local tx = math.clamp(ctx.mouseWorldPos.X, -spec.maxX, spec.maxX)
			local zFX = Config.PLANE_Z + 4.4
			local pulse = 0.5 + 0.5 * math.sin(now * 6)

			local function skyProbe(from: Vector3, delta: Vector3, radius: number): Vector3?
				if radius > 0.05 then
					local hit = workspace:Spherecast(from, radius, delta, ctx.terrainRayParams)
					return if hit then hit.Position else nil
				end
				local hit = workspace:Raycast(from, delta, ctx.terrainRayParams)
				return if hit then hit.Position else nil
			end

			-- Shared with WeaponService: every shot is solved to land on its exact slot.
			-- Cache for ~8 frames because the terrain-profile sampling costs several raycasts.
			local windNow = ReplicatedStorage:GetAttribute("Wind") or 0
			local planKey = string.format("%s|%.2f|%.2f", weapon, tx, windNow)
			if planKey ~= skyPlanCache.key or now >= skyPlanCache.expiresAt then
				skyPlanCache.key = planKey
				skyPlanCache.expiresAt = now + 0.12
				skyPlanCache.plan = UltimateTargeting.plan(weapon, tx, windNow, skyProbe)
			end
			local plan = skyPlanCache.plan

			-- Aim anchor marks where the mouse points; landing ticks/rings below are the
			-- real predicted positions after wind compensation and per-shot launch offsets.
			local anchorHit = workspace:Raycast(
				Vector3.new(tx, spec.startY, Config.PLANE_Z),
				Vector3.new(0, -(spec.startY - Config.WATER_TOP_Y + 4), 0),
				ctx.terrainRayParams
			)
			local anchorY = if anchorHit then anchorHit.Position.Y else Config.WATER_TOP_Y
			local barY = anchorY + 1.4
			local pTop = Vector3.new(tx, spec.startY, zFX)
			local pBot = Vector3.new(tx, anchorY, zFX)
			local delta = pBot - pTop
			skyBeam.Size = Vector3.new(if spec.isPinpoint then 0.95 else 0.55, math.max(1, delta.Magnitude), 0.2)
			skyBeam.Color = col
			skyBeam.Transparency = (if spec.isPinpoint then 0.30 else 0.50) - pulse * 0.12
			skyBeam.CFrame = CFrame.new((pTop + pBot) * 0.5) * CFrame.Angles(0, 0, math.atan2(delta.Y, delta.X) + math.pi * 0.5)

			-- Crisp sculpted 3D Blender target beacon (fallback to primitive chevrons while loading!)
			local arrowY = barY + 8.5 + math.sin(now * 6) * 0.85
			local beaconM = ensureTargetBeacon()
			if beaconM then
				beaconWasVisible = true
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

			if spec.isPinpoint then
				local shot = plan.shots[1]
				local lp = if shot then shot.landingPos else Vector3.new(tx, anchorY, Config.PLANE_Z)
				blastRing.Size = Vector3.new(0.22, Config.THUNDER_BOLT.DAMAGE_RADIUS * 2, Config.THUNDER_BOLT.DAMAGE_RADIUS * 2)
				blastRing.Color = col
				blastRing.Transparency = 0.80 + pulse * 0.06
				blastRing.CFrame = CFrame.new(lp.X, lp.Y, zFX - 0.2) * CFrame.Angles(0, math.rad(90), 0)
			else
				for i, shot in ipairs(plan.shots) do
					local lp = shot.landingPos
					local tick = skyDropTicks[i]
					if tick then
						local tickCol = if shot.isWater then Color3.fromRGB(118, 222, 255)
							elseif weapon == "FireRain" then Color3.fromRGB(255, 210, 72)
							elseif weapon == "IceStorm" then Color3.fromRGB(185, 244, 255)
							else col
						tick.Color = tickCol
						tick.Transparency = 0.18
						tick.Size = Vector3.new(0.5, 2.0, 0.23)
						tick.CFrame = CFrame.new(lp.X, lp.Y + 1.55, zFX + 0.05)
					end
					local marker = assistMarkers[i]
					if marker then
						if i > shownMarkerCount then
							shownMarkerCount = i
						end
						local mCol = if shot.isWater then Color3.fromRGB(118, 222, 255)
							elseif weapon == "FireRain" then Color3.fromRGB(255, 190, 92)
							elseif weapon == "IceStorm" then Color3.fromRGB(168, 240, 255)
							elseif weapon == "MeteorRain" then Color3.fromRGB(255, 142, 86)
							else Color3.fromRGB(255, 168, 112)
						placeMarker(marker, Vector3.new(lp.X, lp.Y, zFX + 0.04), mCol, 0.66, now, i * 0.55, if shot.isWater then 0.16 else 0.02)
					end
				end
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
				worldGuidesDirty = true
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
			worldGuidesDirty = true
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
		if mode ~= "sky" then
			updateAimAssist(ctx, chPos, col)
		end
	end

	return {
		update = update,
		hide = hide,
	}
end

return AimReticle
