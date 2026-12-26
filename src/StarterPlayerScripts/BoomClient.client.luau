local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UITheme = require(Shared:WaitForChild("UITheme"))

local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
local fireRemote = remotes:WaitForChild(Config.REMOTE_FIRE) :: RemoteEvent
local selectWeaponRemote = remotes:WaitForChild(Config.REMOTE_SELECT_WEAPON) :: RemoteEvent
local resetRemote = remotes:WaitForChild(Config.REMOTE_RESET) :: RemoteEvent
local explosionFXRemote = remotes:WaitForChild(Config.REMOTE_EXPLOSION_FX) :: RemoteEvent
local feedbackFXRemote = remotes:WaitForChild(Config.REMOTE_FEEDBACK_FX) :: RemoteEvent
local rocketStateRemote = remotes:WaitForChild(Config.REMOTE_ROCKET_STATE) :: RemoteEvent
local aimUpdateRemote = remotes:WaitForChild(Config.REMOTE_AIM_UPDATE) :: RemoteEvent
local utilityRemote = remotes:WaitForChild(Config.REMOTE_UTILITY) :: RemoteEvent

local queueActionRemote = remotes:WaitForChild(Config.REMOTE_QUEUE_ACTION) :: RemoteEvent

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local playerGui = player:WaitForChild("PlayerGui")

local function isInMatch(): boolean
	return player:GetAttribute("GameState") == "Match"
end

-- Disable W/S depth movement ONLY during Match so players walk freely in 3D inside the Lobby!
ContextActionService:BindAction("BoomBlockDepth", function()
	if not isInMatch() then
		return Enum.ContextActionResult.Pass
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.W, Enum.KeyCode.S, Enum.KeyCode.Up, Enum.KeyCode.Down)

-- State
local currentWeapon = "Bazooka"
local aimDir = Vector2.new(1, 0.45).Unit
local isCharging = false
local chargePower = 0
local isJumpCharging = false
local jumpCharge = 0
local lastJumpTime = 0
local facingDir = 1 -- +1 right, -1 left
local leapActive = false
local leapVx = 0
local leapStartTime = 0
local leapLastY = 0
local camFocus = Vector3.new(0, 12, Config.PLANE_Z)
local targetCamZ = Config.CAMERA_Z
local currentCamZ = Config.CAMERA_Z
local zoomPunch = 0
local lastAimSend = 0
local BAT_SWING_DURATION = 0.56
local batSwingTimers: { [number]: number } = {} -- userId -> os.clock() end time of realistic 4-beat swing
local grenadeThrowTimers: { [number]: number } = {} -- userId -> os.clock() end time of throw follow-through

-- Mobility gadget states (Grapple / JetBooster / WarpPad)
local mouseWorldPos = Vector3.new(0, 20, Config.PLANE_Z)
local grappleHooks: { [number]: { pos: Vector3, length: number, rope: Part, claw: Part } } = {}
local jetActivePlayers: { [number]: boolean } = {}
local jetFuel = Config.JETBOOSTER.MAX_FUEL
local jetActive = false
local jetFxAccum = 0
local lastWarpCheckPos = Vector3.new(9999, 9999, 9999)
local lastWarpClear = true
local lastWarpCheckTime = 0
local localWarpNotice = ""
local localWarpNoticeUntil = 0

-- Realistic 4-beat baseball swing curve: Wind-up -> Explosive Strike -> Follow-through -> Recovery
local function lerpNum(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function sampleBatSwing(userId: number)
	local endTime = batSwingTimers[userId] or 0
	local rem = endTime - os.clock()
	if rem <= 0 then
		return {
			active = false,
			elevDeg = 108,
			yawOutDeg = -18,
			waistDeg = 0,
			armElevDeg = 98,
			elbowDeg = 52,
			handX = 0,
			handY = 0,
		}
	end
	local t = 1 - math.clamp(rem / BAT_SWING_DURATION, 0, 1)
	if t < 0.24 then
		-- Beat 1: Anticipation / Coil wind-up
		local u = 1 - (1 - t / 0.24) ^ 3
		return {
			active = true,
			elevDeg = lerpNum(108, 142, u),
			yawOutDeg = lerpNum(-18, -48, u),
			waistDeg = lerpNum(0, -28, u),
			armElevDeg = lerpNum(98, 128, u),
			elbowDeg = lerpNum(52, 68, u),
			handX = lerpNum(0, -0.45, u),
			handY = lerpNum(0, 0.18, u),
		}
	elseif t < 0.42 then
		-- Beat 2: Explosive crack / whip sweep across the strike zone!
		local u = ((t - 0.24) / 0.18) ^ 1.8
		return {
			active = true,
			elevDeg = lerpNum(142, 0, u),
			yawOutDeg = lerpNum(-48, 28, u),
			waistDeg = lerpNum(-28, 42, u),
			armElevDeg = lerpNum(128, 14, u),
			elbowDeg = lerpNum(68, 10, u),
			handX = lerpNum(-0.45, 0.95, u),
			handY = lerpNum(0.18, -0.14, u),
		}
	elseif t < 0.72 then
		-- Beat 3: Follow-through wraps high over the opposite shoulder
		local u = 1 - (1 - (t - 0.42) / 0.30) ^ 3
		return {
			active = true,
			elevDeg = lerpNum(0, 44, u),
			yawOutDeg = lerpNum(28, 122, u),
			waistDeg = lerpNum(42, 46, u),
			armElevDeg = lerpNum(14, 58, u),
			elbowDeg = lerpNum(10, 44, u),
			handX = lerpNum(0.95, 0.42, u),
			handY = lerpNum(-0.14, 0.28, u),
		}
	else
		-- Beat 4: Smooth recovery back to batter stance
		local raw = (t - 0.72) / 0.28
		local u = raw * raw * (3 - 2 * raw)
		return {
			active = true,
			elevDeg = lerpNum(44, 108, u),
			yawOutDeg = lerpNum(122, -18, u),
			waistDeg = lerpNum(46, 0, u),
			armElevDeg = lerpNum(58, 98, u),
			elbowDeg = lerpNum(44, 52, u),
			handX = lerpNum(0.42, 0, u),
			handY = lerpNum(0.28, 0, u),
		}
	end
end

-- Accessibility: trauma-shake strength & reduce motion (per game-feel & roblox-ui)
local shakeEnabled = not GuiService.ReducedMotionEnabled
local trauma = 0
local shakeTime = 0

-- Rocket/grenade follow camera state
local trackedProjectile: Model? = nil
local trackedProjId = 0
local holdPos: Vector3? = nil
local holdUntil = 0

-- Reusable terrain query params (per roblox-physics)
local terrainRayParams = RaycastParams.new()
terrainRayParams.FilterType = Enum.RaycastFilterType.Include
terrainRayParams.FilterDescendantsInstances = { workspace.Terrain }
terrainRayParams.IgnoreWater = true

-- Local FX container
local fxFolder = Instance.new("Folder")
fxFolder.Name = "BoomLocalFX"
fxFolder.Parent = workspace

-- Helper for non-physical FX parts
local function makeFXPart(parent: Instance, size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.Neon
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- ==========================================================
-- Game Feel: Trauma Shake & Tiered Feedback (per game-feel skill)
-- ==========================================================
local function addTrauma(amount: number)
	if not shakeEnabled or GuiService.ReducedMotionEnabled then
		return
	end
	trauma = math.min(1, trauma + math.max(0, amount))
end

local function spawnDustPuff(pos: Vector3, count: number, color: Color3, spread: number, rise: number)
	for i = 1, count do
		local p = makeFXPart(fxFolder, Vector3.new(1.1, 1.1, 1.1), color, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.2)
		local dirX = ((i / math.max(1, count)) - 0.5) * 2
		p.Position = pos + Vector3.new(dirX * 0.8, 0.2, 1.4)
		local dest = pos + Vector3.new(dirX * spread + (math.random() - 0.5) * 2, rise + math.random() * 2, 1.6)
		local sz = 2.2 + math.random() * 2.0
		TweenService:Create(p, TweenInfo.new(0.45 + math.random() * 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = dest,
			Size = Vector3.new(sz, sz, sz),
			Transparency = 1,
		}):Play()
		task.delay(0.7, function()
			p:Destroy()
		end)
	end
end

local function spawnFloatingPopup(worldPos: Vector3, text: string, color: Color3, fontSize: number?)
	local anchor = makeFXPart(fxFolder, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
	anchor.Position = worldPos

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 190, 0, 62)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(10, 10, 14)
	label.TextStrokeTransparency = 0
	label.Font = UITheme.Fonts.Display
	label.TextSize = fontSize or 38
	label.Parent = gui

	local endPos = worldPos + Vector3.new(math.random(-3, 3), 9.5, 0)
	TweenService:Create(anchor, TweenInfo.new(1.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = endPos }):Play()
	TweenService:Create(label, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.25, function()
		anchor:Destroy()
	end)
end

local function spawnWaterSplash(pos: Vector3)
	addTrauma(Config.FEEDBACK.TIER_TRAUMA.medium)
	-- Tall white foam plume + turquoise droplets
	for i = 1, 12 do
		local sz = 2.0 + math.random() * 2.2
		local col = if i % 2 == 0 then Color3.fromRGB(232, 252, 255) else Color3.fromRGB(64, 198, 245)
		local drop = makeFXPart(fxFolder, Vector3.new(sz, sz, sz), col, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.08)
		drop.Position = pos + Vector3.new((math.random() - 0.5) * 4, 0.5, 1.8)
		local vx = (math.random() - 0.5) * 28
		local vy = 16 + math.random() * 24
		TweenService:Create(drop, TweenInfo.new(0.75 + math.random() * 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = pos + Vector3.new(vx * 0.55, vy * 0.65, 2.2),
			Size = Vector3.new(sz * 1.4, sz * 1.4, sz * 1.4),
			Transparency = 1,
		}):Play()
		task.delay(1.05, function()
			drop:Destroy()
		end)
	end
	spawnFloatingPopup(pos + Vector3.new(0, 8, 2), "ตูม! ตกน้ำ!", Color3.fromRGB(115, 232, 255), 28)
end

local function spawnCartoonExplosion(pos: Vector3, radius: number, damageHits: any, isWater: boolean?)
	if isWater then
		spawnWaterSplash(pos)
		return
	end

	-- Tier: large feedback bundle
	addTrauma(Config.FEEDBACK.TIER_TRAUMA.large)
	if not GuiService.ReducedMotionEnabled and shakeEnabled then
		zoomPunch = math.max(zoomPunch, 7.5)
	end

	-- 1) Flash core (subtle when ReducedMotionEnabled)
	if not GuiService.ReducedMotionEnabled then
		local core = makeFXPart(fxFolder, Vector3.new(2, 2, 2), Color3.fromRGB(255, 252, 198), Enum.Material.Neon, Enum.PartType.Ball, 0)
		core.Position = pos + Vector3.new(0, 0, 1.6)
		TweenService:Create(core, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(radius * 2.2, radius * 2.2, radius * 1.4),
			Color = Color3.fromRGB(255, 118, 28),
			Transparency = 1,
		}):Play()
		task.delay(0.32, function()
			core:Destroy()
		end)
	end

	-- 2) Crisp expanding shockwave ring
	local ring = makeFXPart(fxFolder, Vector3.new(0.55, 2, 2), Color3.fromRGB(255, 214, 72), Enum.Material.Neon, Enum.PartType.Cylinder, 0.1)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.2)) * CFrame.Angles(0, math.rad(90), 0)
	TweenService:Create(ring, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, radius * 3.2, radius * 3.2),
		Transparency = 1,
	}):Play()
	task.delay(0.46, function()
		ring:Destroy()
	end)

	-- 3) Billowing cartoon dark-gray smoke cloud burst
	for i = 1, 12 do
		local ang = (i / 12) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local puff = makeFXPart(
			fxFolder,
			Vector3.new(3.6, 3.6, 3.6),
			if i % 2 == 0 then Color3.fromRGB(64, 66, 72) else Color3.fromRGB(118, 122, 130),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball,
			0.1
		)
		puff.Position = pos + Vector3.new(math.cos(ang) * 2, math.sin(ang) * 2, 1.8)
		local targetSize = math.random(9, 15)
		local targetPos = pos + Vector3.new(math.cos(ang) * (radius * 1.18), math.sin(ang) * (radius * 1.18) + 4.5, 2.2)
		TweenService:Create(puff, TweenInfo.new(0.75 + math.random() * 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = targetPos,
			Size = Vector3.new(targetSize, targetSize, targetSize),
			Transparency = 1,
		}):Play()
		task.delay(1.2, function()
			puff:Destroy()
		end)
	end

	-- 4) Flying cartoon dirt/rock/grass debris chunks
	local debrisColors = {
		Color3.fromRGB(118, 78, 46),
		Color3.fromRGB(92, 96, 104),
		Color3.fromRGB(68, 178, 66),
		Color3.fromRGB(255, 168, 48),
	}
	for i = 1, 16 do
		local sz = math.random(10, 22) * 0.1
		local chunk = makeFXPart(fxFolder, Vector3.new(sz, sz, sz), debrisColors[(i % #debrisColors) + 1], Enum.Material.SmoothPlastic)
		chunk.Position = pos + Vector3.new((math.random() - 0.5) * 4, (math.random() - 0.5) * 4, 1.2)
		chunk.Anchored = false
		local ang = math.random() * math.pi * 1.1 - math.pi * 0.05
		local spd = math.random(28, 66)
		chunk.AssemblyLinearVelocity = Vector3.new(math.cos(ang) * spd * (if math.random() < 0.5 then -1 else 1), math.sin(ang) * spd + 14, (math.random() - 0.5) * 6)
		chunk.AssemblyAngularVelocity = Vector3.new(math.random(-12, 12), math.random(-12, 12), math.random(-12, 12))
		task.delay(1.15, function()
			chunk:Destroy()
		end)
	end

	if type(damageHits) == "table" then
		for _, hit in damageHits do
			if hit and hit.pos and hit.amount then
				spawnFloatingPopup(hit.pos, string.format("-%d!", hit.amount), Color3.fromRGB(255, 72, 62))
			end
		end
	end
	spawnFloatingPopup(pos + Vector3.new(0, radius * 0.65, 2), "บึ้ม!", UITheme.Colors.AccentGold, 32)
end

-- ==========================================================
-- Responsive HUD (CoreUISafeInsets + UITheme + PreferredInput)
-- ==========================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BoomSquadHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local hudRoot = Instance.new("Frame")
hudRoot.Name = "Root"
hudRoot.Size = UDim2.fromScale(1, 1)
hudRoot.BackgroundTransparency = 1
hudRoot.Parent = screenGui

-- TopBar container (flexible layout, zero overlap with Roblox Topbar!)
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 8)
topBar.Size = UDim2.new(1, -24, 0, 48)
topBar.BackgroundTransparency = 1
topBar.Parent = hudRoot

-- Title Badge (left)
local titleBadge = Instance.new("Frame")
titleBadge.Name = "TitleBadge"
titleBadge.AnchorPoint = Vector2.new(0, 0)
titleBadge.Position = UDim2.fromOffset(0, 0)
titleBadge.Size = UDim2.fromOffset(308, 44)
titleBadge.BackgroundColor3 = UITheme.Colors.Surface
titleBadge.BackgroundTransparency = 0.08
titleBadge.Parent = topBar
UITheme.addCorner(titleBadge, UITheme.Radii.Medium)
UITheme.addStroke(titleBadge, UITheme.Colors.StrokeGold, 1.8, 0.3)

local titleText = Instance.new("TextLabel")
titleText.Size = UDim2.fromScale(1, 1)
titleText.BackgroundTransparency = 1
titleText.Font = UITheme.Fonts.Display
titleText.TextSize = 22
titleText.TextColor3 = UITheme.Colors.AccentGold
titleText.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
titleText.TextStrokeTransparency = 0.2
titleText.Text = Config.GAME_TITLE
titleText.Parent = titleBadge

-- Wind Widget (center)
local windWidget = Instance.new("Frame")
windWidget.Name = "WindWidget"
windWidget.AnchorPoint = Vector2.new(0.5, 0)
windWidget.Position = UDim2.new(0.5, 0, 0, 0)
windWidget.Size = UDim2.fromOffset(248, 54)
windWidget.BackgroundColor3 = UITheme.Colors.Surface
windWidget.BackgroundTransparency = 0.08
windWidget.Parent = topBar
UITheme.addCorner(windWidget, UITheme.Radii.Medium)
UITheme.addStroke(windWidget, UITheme.Colors.Stroke, 1.8, 0.35)

local windLabel = Instance.new("TextLabel")
windLabel.Size = UDim2.new(1, 0, 0, 24)
windLabel.Position = UDim2.fromOffset(0, 3)
windLabel.BackgroundTransparency = 1
windLabel.Font = UITheme.Fonts.Body
windLabel.TextSize = 18
windLabel.TextColor3 = UITheme.Colors.TextPrimary
windLabel.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
windLabel.TextStrokeTransparency = 0.2
windLabel.Text = "ลม 0.0"
windLabel.Parent = windWidget

local windTrack = Instance.new("Frame")
windTrack.AnchorPoint = Vector2.new(0.5, 0)
windTrack.Position = UDim2.new(0.5, 0, 0, 30)
windTrack.Size = UDim2.new(1, -24, 0, 15)
windTrack.BackgroundColor3 = UITheme.Colors.SurfaceSoft
windTrack.BorderSizePixel = 0
windTrack.Parent = windWidget
UITheme.addCorner(windTrack, UITheme.Radii.Pill)

local windDivider = Instance.new("Frame")
windDivider.AnchorPoint = Vector2.new(0.5, 0.5)
windDivider.Position = UDim2.fromScale(0.5, 0.5)
windDivider.Size = UDim2.new(0, 2, 1, 2)
windDivider.BackgroundColor3 = UITheme.Colors.TextPrimary
windDivider.BorderSizePixel = 0
windDivider.ZIndex = 3
windDivider.Parent = windTrack

local windLeftFill = Instance.new("Frame")
windLeftFill.AnchorPoint = Vector2.new(1, 0)
windLeftFill.Position = UDim2.new(0.5, 0, 0, 1)
windLeftFill.Size = UDim2.new(0, 0, 1, -2)
windLeftFill.BackgroundColor3 = UITheme.Colors.AccentBlue
windLeftFill.BorderSizePixel = 0
windLeftFill.Parent = windTrack
UITheme.addCorner(windLeftFill, UITheme.Radii.Pill)

local windRightFill = Instance.new("Frame")
windRightFill.AnchorPoint = Vector2.new(0, 0)
windRightFill.Position = UDim2.new(0.5, 0, 0, 1)
windRightFill.Size = UDim2.new(0, 0, 1, -2)
windRightFill.BackgroundColor3 = UITheme.Colors.AccentRed
windRightFill.BorderSizePixel = 0
windRightFill.Parent = windTrack
UITheme.addCorner(windRightFill, UITheme.Radii.Pill)

local function refreshWindUI()
	local w = ReplicatedStorage:GetAttribute("Wind") or 0
	local maxW = math.max(1, Config.WIND.MAX_ACCEL)
	local ratio = math.clamp(math.abs(w) / maxW, 0, 1) * 0.5
	if w < -0.1 then
		windLeftFill.Size = UDim2.new(ratio, 0, 1, -2)
		windRightFill.Size = UDim2.new(0, 0, 1, -2)
		windLabel.Text = string.format("◀ ลม %.1f", math.abs(w))
	elseif w > 0.1 then
		windLeftFill.Size = UDim2.new(0, 0, 1, -2)
		windRightFill.Size = UDim2.new(ratio, 0, 1, -2)
		windLabel.Text = string.format("ลม %.1f ▶", math.abs(w))
	else
		windLeftFill.Size = UDim2.new(0, 0, 1, -2)
		windRightFill.Size = UDim2.new(0, 0, 1, -2)
		windLabel.Text = "ลมสงบ 0.0"
	end
end
ReplicatedStorage:GetAttributeChangedSignal("Wind"):Connect(refreshWindUI)
refreshWindUI()

-- Action Row (right: Motion toggle + Reset Island)
local actionRow = Instance.new("Frame")
actionRow.Name = "ActionRow"
actionRow.AnchorPoint = Vector2.new(1, 0)
actionRow.Position = UDim2.fromScale(1, 0)
actionRow.Size = UDim2.fromOffset(368, 44)
actionRow.BackgroundTransparency = 1
actionRow.Parent = topBar

local actionList = Instance.new("UIListLayout")
actionList.FillDirection = Enum.FillDirection.Horizontal
actionList.HorizontalAlignment = Enum.HorizontalAlignment.Right
actionList.Padding = UDim.new(0, 8)
actionList.Parent = actionRow

local lobbyBackBtn = Instance.new("TextButton")
lobbyBackBtn.Name = "BackToLobbyBtn"
lobbyBackBtn.Size = UDim2.fromOffset(92, 42)
lobbyBackBtn.BackgroundColor3 = UITheme.Colors.AccentBlue
lobbyBackBtn.Font = UITheme.Fonts.Body
lobbyBackBtn.TextSize = 17
lobbyBackBtn.TextColor3 = UITheme.Colors.TextPrimary
lobbyBackBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
lobbyBackBtn.TextStrokeTransparency = 0.25
lobbyBackBtn.Text = "ล็อบบี้"
lobbyBackBtn.AutoButtonColor = true
lobbyBackBtn.Parent = actionRow
UITheme.addCorner(lobbyBackBtn, UITheme.Radii.Small)
lobbyBackBtn.Activated:Connect(function()
	queueActionRemote:FireServer("lobby")
end)

local motionBtn = Instance.new("TextButton")
motionBtn.Name = "MotionToggle"
motionBtn.Size = UDim2.fromOffset(106, 42)
motionBtn.BackgroundColor3 = UITheme.Colors.SurfaceElevated
motionBtn.Font = UITheme.Fonts.Body
motionBtn.TextSize = 17
motionBtn.TextColor3 = UITheme.Colors.TextPrimary
motionBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
motionBtn.TextStrokeTransparency = 0.25
motionBtn.AutoButtonColor = true
motionBtn.Parent = actionRow
UITheme.addCorner(motionBtn, UITheme.Radii.Small)
UITheme.addStroke(motionBtn, UITheme.Colors.Stroke, 1.5, 0.4)

local function refreshMotionBtn()
	if shakeEnabled and not GuiService.ReducedMotionEnabled then
		motionBtn.Text = "สั่น: เปิด"
		motionBtn.BackgroundColor3 = UITheme.Colors.SurfaceElevated
	else
		motionBtn.Text = "สั่น: ปิด"
		motionBtn.BackgroundColor3 = UITheme.Colors.SurfaceSoft
	end
end
motionBtn.Activated:Connect(function()
	shakeEnabled = not shakeEnabled
	if not shakeEnabled then
		trauma = 0
		zoomPunch = 0
	end
	refreshMotionBtn()
end)
refreshMotionBtn()

local resetBtn = Instance.new("TextButton")
resetBtn.Name = "ResetBtn"
resetBtn.Size = UDim2.fromOffset(146, 42)
resetBtn.BackgroundColor3 = UITheme.Colors.Danger
resetBtn.Font = UITheme.Fonts.Body
resetBtn.TextSize = 18
resetBtn.TextColor3 = UITheme.Colors.TextPrimary
resetBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
resetBtn.TextStrokeTransparency = 0.25
resetBtn.Text = "รีเซ็ตเกาะ + ลม"
resetBtn.AutoButtonColor = true
resetBtn.Parent = actionRow
UITheme.addCorner(resetBtn, UITheme.Radii.Small)
resetBtn.Activated:Connect(function()
	resetRemote:FireServer()
end)

-- Bottom Dock: Weapon Bar + Charge Gauge + Contextual Hint
local bottomDock = Instance.new("Frame")
bottomDock.Name = "BottomDock"
bottomDock.AnchorPoint = Vector2.new(0.5, 1)
bottomDock.Position = UDim2.new(0.5, 0, 1, -10)
bottomDock.Size = UDim2.new(0, 580, 0, 138)
bottomDock.BackgroundTransparency = 1
bottomDock.Parent = hudRoot

local chargeLabel = Instance.new("TextLabel")
chargeLabel.Name = "ChargeLabel"
chargeLabel.AnchorPoint = Vector2.new(0.5, 0)
chargeLabel.Position = UDim2.new(0.5, 0, 0, 0)
chargeLabel.Size = UDim2.new(1, 0, 0, 26)
chargeLabel.BackgroundTransparency = 1
chargeLabel.Font = UITheme.Fonts.Body
chargeLabel.TextSize = 22
chargeLabel.TextColor3 = UITheme.Colors.TextPrimary
chargeLabel.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
chargeLabel.TextStrokeTransparency = 0
chargeLabel.Text = ""
chargeLabel.Parent = bottomDock

local barBg = Instance.new("Frame")
barBg.Name = "ChargeTrack"
barBg.AnchorPoint = Vector2.new(0.5, 0)
barBg.Position = UDim2.new(0.5, 0, 0, 28)
barBg.Size = UDim2.fromOffset(252, 16)
barBg.BackgroundColor3 = UITheme.Colors.Surface
barBg.BackgroundTransparency = 0.08
barBg.Visible = false
barBg.Parent = bottomDock
UITheme.addCorner(barBg, UITheme.Radii.Pill)
UITheme.addStroke(barBg, UITheme.Colors.Stroke, 1.5, 0.35)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = UITheme.Colors.AccentGold
barFill.BorderSizePixel = 0
barFill.Parent = barBg
UITheme.addCorner(barFill, UITheme.Radii.Pill)

local weaponBar = Instance.new("Frame")
weaponBar.Name = "WeaponBar"
weaponBar.AnchorPoint = Vector2.new(0.5, 0)
weaponBar.Position = UDim2.new(0.5, 0, 0, 52)
weaponBar.Size = UDim2.fromOffset(524, 54)
weaponBar.BackgroundColor3 = UITheme.Colors.Surface
weaponBar.BackgroundTransparency = 0.08
weaponBar.Parent = bottomDock
UITheme.addCorner(weaponBar, UITheme.Radii.Medium)
UITheme.addStroke(weaponBar, UITheme.Colors.Stroke, 1.6, 0.4)
UITheme.addPadding(weaponBar, 6, 4)

local weaponList = Instance.new("UIListLayout")
weaponList.FillDirection = Enum.FillDirection.Horizontal
weaponList.HorizontalAlignment = Enum.HorizontalAlignment.Center
weaponList.VerticalAlignment = Enum.VerticalAlignment.Center
weaponList.SortOrder = Enum.SortOrder.LayoutOrder
weaponList.Padding = UDim.new(0, 8)
weaponList.Parent = weaponBar

local hintBg = Instance.new("Frame")
hintBg.Name = "KeyHintsPill"
hintBg.AnchorPoint = Vector2.new(0.5, 1)
hintBg.Position = UDim2.fromScale(0.5, 1)
hintBg.Size = UDim2.fromOffset(600, 26)
hintBg.BackgroundColor3 = UITheme.Colors.Surface
hintBg.BackgroundTransparency = 0.25
hintBg.Parent = bottomDock
UITheme.addCorner(hintBg, UITheme.Radii.Small)

local hintLabel = Instance.new("TextLabel")
hintLabel.Name = "KeyHints"
hintLabel.Size = UDim2.fromScale(1, 1)
hintLabel.BackgroundTransparency = 1
hintLabel.Font = UITheme.Fonts.Body
hintLabel.TextSize = 15
hintLabel.TextColor3 = UITheme.Colors.TextPrimary
hintLabel.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
hintLabel.TextStrokeTransparency = 0.25
hintLabel.Text = "A/D คลาน · Space โดด · 1/2/3 อาวุธ · คลิกขวา คลัง/ยกเลิก · Scroll ซูม"
hintLabel.Parent = hintBg

-- Touch-only action buttons (kept clear of default Roblox thumbstick!)
local touchControls = Instance.new("Frame")
touchControls.Name = "TouchControls"
touchControls.AnchorPoint = Vector2.new(1, 1)
touchControls.Position = UDim2.new(1, -12, 1, -20)
touchControls.Size = UDim2.fromOffset(210, 60)
touchControls.BackgroundTransparency = 1
touchControls.Visible = false
touchControls.Parent = hudRoot

local touchList = Instance.new("UIListLayout")
touchList.FillDirection = Enum.FillDirection.Horizontal
touchList.HorizontalAlignment = Enum.HorizontalAlignment.Right
touchList.VerticalAlignment = Enum.VerticalAlignment.Bottom
touchList.Padding = UDim.new(0, 10)
touchList.Parent = touchControls

local jumpBtn = Instance.new("TextButton")
jumpBtn.Name = "JumpBtn"
jumpBtn.Size = UDim2.fromOffset(96, 58)
jumpBtn.BackgroundColor3 = UITheme.Colors.AccentMint
jumpBtn.Font = UITheme.Fonts.Display
jumpBtn.TextSize = 28
jumpBtn.TextColor3 = UITheme.Colors.TextPrimary
jumpBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
jumpBtn.TextStrokeTransparency = 0.2
jumpBtn.Text = "โดด"
jumpBtn.Parent = touchControls
UITheme.addCorner(jumpBtn, UITheme.Radii.Large)

local fireBtn = Instance.new("TextButton")
fireBtn.Name = "FireBtn"
fireBtn.Size = UDim2.fromOffset(116, 58)
fireBtn.BackgroundColor3 = UITheme.Colors.AccentOrange
fireBtn.Font = UITheme.Fonts.Display
fireBtn.TextSize = 28
fireBtn.TextColor3 = UITheme.Colors.TextPrimary
fireBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
fireBtn.TextStrokeTransparency = 0.2
fireBtn.Text = "บึ้ม!"
fireBtn.Parent = touchControls
UITheme.addCorner(fireBtn, UITheme.Radii.Large)

-- Build Weapon Buttons cleanly with active tween pop!
local weaponButtons: { [string]: TextButton } = {}
local activeBtnTweens: { [string]: Tween } = {}
local arsenalSlotButtons: { [string]: TextButton } = {}
local arsenalOpen = false
local setArsenalOpen: (boolean) -> ()

local function refreshWeaponUI()
	local meta = UITheme.WeaponsMeta[currentWeapon]
	if meta then
		fireBtn.Text = meta.Short
		fireBtn.BackgroundColor3 = meta.Color
	end
	for _, wName in Config.QUICK_WEAPONS do
		local btn = weaponButtons[wName]
		local wm = UITheme.WeaponsMeta[wName]
		local selected = (wName == currentWeapon)
		if btn and wm then
			if activeBtnTweens[wName] then
				activeBtnTweens[wName]:Cancel()
			end
			local targetBg = if selected then wm.Color else UITheme.Colors.SurfaceElevated
			local targetStroke = btn:FindFirstChildOfClass("UIStroke")
			if targetStroke then
				targetStroke.Transparency = if selected then 0 else 0.72
				targetStroke.Color = if selected then UITheme.Colors.TextPrimary else UITheme.Colors.Stroke
			end
			if GuiService.ReducedMotionEnabled then
				btn.BackgroundColor3 = targetBg
			else
				local tw = TweenService:Create(btn, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					BackgroundColor3 = targetBg,
				})
				activeBtnTweens[wName] = tw
				tw:Play()
			end
		end
	end
	-- Sync active highlight inside ArsenalPanel grid
	for itemId, slot in arsenalSlotButtons do
		local isSel = (itemId == currentWeapon)
		local st = slot:FindFirstChild("SelStroke") :: UIStroke?
		if st then
			st.Color = if isSel then UITheme.Colors.AccentGold else Color3.fromRGB(48, 56, 72)
			st.Thickness = if isSel then 2.4 else 1
			st.Transparency = if isSel then 0 else 0.15
		end
		if slot:GetAttribute("Unlocked") == true then
			slot.BackgroundColor3 = if isSel then Color3.fromRGB(44, 58, 84) else Color3.fromRGB(14, 18, 28)
		end
	end
end

local function releaseLocalGrapple(launch: boolean)
	local hk = grappleHooks[player.UserId]
	if not hk then
		return
	end
	hk.rope:Destroy()
	hk.claw:Destroy()
	grappleHooks[player.UserId] = nil
	utilityRemote:FireServer("grapple_release")
	if launch then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local v = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(v.X * Config.GRAPPLE.LAUNCH_BOOST, math.max(v.Y, Config.GRAPPLE.LAUNCH_UP), 0)
			spawnDustPuff(hrp.Position, 4, Color3.fromRGB(162, 245, 224), 4.0, 1.5)
		end
	end
end

local function setLocalJetActive(active: boolean)
	if jetActive == active then
		return
	end
	jetActive = active
	jetActivePlayers[player.UserId] = if active then true else nil
	utilityRemote:FireServer("jet_state", active)
end

local function selectWeapon(wName: string)
	if not UITheme.WeaponsMeta[wName] then
		return
	end
	if currentWeapon ~= wName then
		releaseLocalGrapple(false)
		setLocalJetActive(false)
		currentWeapon = wName
		isCharging = false
		chargePower = 0
		barBg.Visible = false
		chargeLabel.Text = ""
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.4)
		selectWeaponRemote:FireServer(wName)
		refreshWeaponUI()
	end
	if arsenalOpen and setArsenalOpen then
		setArsenalOpen(false)
	end
end

for _, wName in Config.QUICK_WEAPONS do
	local wm = UITheme.WeaponsMeta[wName]
	local btn = Instance.new("TextButton")
	btn.Name = wName .. "Btn"
	btn.Size = UDim2.fromOffset(124, 44)
	btn.BackgroundColor3 = UITheme.Colors.SurfaceElevated
	btn.Font = UITheme.Fonts.Body
	btn.TextSize = 18
	btn.TextColor3 = UITheme.Colors.TextPrimary
	btn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	btn.TextStrokeTransparency = 0.2
	btn.Text = string.format("[%s] %s", wm.Key, wm.Label)
	btn.AutoButtonColor = false
	btn.LayoutOrder = tonumber(wm.Key) or 1
	btn.Parent = weaponBar
	UITheme.addCorner(btn, UITheme.Radii.Small)
	UITheme.addStroke(btn, UITheme.Colors.Stroke, 1.5, 0.72)
	btn.Activated:Connect(function()
		selectWeapon(wName)
	end)
	weaponButtons[wName] = btn
end

local arsenalToggleBtn = Instance.new("TextButton")
arsenalToggleBtn.Name = "ArsenalToggleBtn"
arsenalToggleBtn.Size = UDim2.fromOffset(102, 44)
arsenalToggleBtn.BackgroundColor3 = UITheme.Colors.SurfaceSoft
arsenalToggleBtn.Font = UITheme.Fonts.Display
arsenalToggleBtn.TextSize = 18
arsenalToggleBtn.TextColor3 = UITheme.Colors.AccentGold
arsenalToggleBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
arsenalToggleBtn.TextStrokeTransparency = 0.2
arsenalToggleBtn.Text = "คลังอาวุธ"
arsenalToggleBtn.LayoutOrder = 99
arsenalToggleBtn.AutoButtonColor = true
arsenalToggleBtn.Parent = weaponBar
UITheme.addCorner(arsenalToggleBtn, UITheme.Radii.Small)
UITheme.addStroke(arsenalToggleBtn, UITheme.Colors.StrokeGold, 1.6, 0.25)

-- ==========================================================
-- Classic Categorized Item & Weapon Picker (ArsenalPanel - Right Docked)
-- ==========================================================
local arsenalPanel = Instance.new("CanvasGroup")
arsenalPanel.Name = "ArsenalPanel"
arsenalPanel.AnchorPoint = Vector2.new(1, 1)
arsenalPanel.Position = UDim2.new(1, -12, 1, -14)
arsenalPanel.Size = UDim2.fromOffset(296, 418)
arsenalPanel.BackgroundColor3 = Color3.fromRGB(10, 13, 20)
arsenalPanel.BackgroundTransparency = 0.04
arsenalPanel.GroupTransparency = 1
arsenalPanel.Visible = false
arsenalPanel.ZIndex = 20
arsenalPanel.SelectionGroup = true
arsenalPanel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
arsenalPanel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
arsenalPanel.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
arsenalPanel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
arsenalPanel.Parent = hudRoot
UITheme.addCorner(arsenalPanel, UITheme.Radii.Medium)
UITheme.addStroke(arsenalPanel, UITheme.Colors.Stroke, 2, 0.2)

local arsenalHeader = Instance.new("Frame")
arsenalHeader.Name = "Header"
arsenalHeader.Size = UDim2.new(1, 0, 0, 34)
arsenalHeader.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
arsenalHeader.BorderSizePixel = 0
arsenalHeader.Parent = arsenalPanel

local arsenalTitle = Instance.new("TextLabel")
arsenalTitle.Size = UDim2.new(1, -44, 1, 0)
arsenalTitle.Position = UDim2.fromOffset(12, 0)
arsenalTitle.BackgroundTransparency = 1
arsenalTitle.Font = UITheme.Fonts.Display
arsenalTitle.TextSize = 18
arsenalTitle.TextXAlignment = Enum.TextXAlignment.Left
arsenalTitle.TextColor3 = UITheme.Colors.AccentGold
arsenalTitle.Text = "คลังอาวุธ · เลือกไอเทม"
arsenalTitle.Parent = arsenalHeader

local arsenalCloseBtn = Instance.new("TextButton")
arsenalCloseBtn.Name = "CloseBtn"
arsenalCloseBtn.AnchorPoint = Vector2.new(1, 0.5)
arsenalCloseBtn.Position = UDim2.new(1, -6, 0.5, 0)
arsenalCloseBtn.Size = UDim2.fromOffset(26, 26)
arsenalCloseBtn.BackgroundColor3 = UITheme.Colors.SurfaceSoft
arsenalCloseBtn.Font = UITheme.Fonts.Display
arsenalCloseBtn.TextSize = 16
arsenalCloseBtn.TextColor3 = UITheme.Colors.TextPrimary
arsenalCloseBtn.Text = "X"
arsenalCloseBtn.Parent = arsenalHeader
UITheme.addCorner(arsenalCloseBtn, UITheme.Radii.Small)

local arsenalScroll = Instance.new("ScrollingFrame")
arsenalScroll.Name = "CategoryRows"
arsenalScroll.Position = UDim2.fromOffset(6, 38)
arsenalScroll.Size = UDim2.new(1, -12, 1, -128)
arsenalScroll.BackgroundTransparency = 1
arsenalScroll.BorderSizePixel = 0
arsenalScroll.ScrollBarThickness = 4
arsenalScroll.ScrollBarImageColor3 = UITheme.Colors.Stroke
arsenalScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
arsenalScroll.CanvasSize = UDim2.fromOffset(0, 0)
arsenalScroll.Parent = arsenalPanel

local rowsList = Instance.new("UIListLayout")
rowsList.FillDirection = Enum.FillDirection.Vertical
rowsList.SortOrder = Enum.SortOrder.LayoutOrder
rowsList.Padding = UDim.new(0, 2)
rowsList.Parent = arsenalScroll

local arsenalFooter = Instance.new("Frame")
arsenalFooter.Name = "Footer"
arsenalFooter.AnchorPoint = Vector2.new(0, 1)
arsenalFooter.Position = UDim2.fromScale(0, 1)
arsenalFooter.Size = UDim2.new(1, 0, 0, 86)
arsenalFooter.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
arsenalFooter.BorderSizePixel = 0
arsenalFooter.Parent = arsenalPanel

local footerTopLine = Instance.new("Frame")
footerTopLine.Size = UDim2.new(1, 0, 0, 1)
footerTopLine.BackgroundColor3 = UITheme.Colors.Stroke
footerTopLine.BackgroundTransparency = 0.65
footerTopLine.BorderSizePixel = 0
footerTopLine.Parent = arsenalFooter

local arsenalFooterTitle = Instance.new("TextLabel")
arsenalFooterTitle.Position = UDim2.fromOffset(10, 3)
arsenalFooterTitle.Size = UDim2.new(1, -20, 0, 20)
arsenalFooterTitle.BackgroundTransparency = 1
arsenalFooterTitle.Font = UITheme.Fonts.Display
arsenalFooterTitle.TextSize = 17
arsenalFooterTitle.TextXAlignment = Enum.TextXAlignment.Left
arsenalFooterTitle.TextColor3 = UITheme.Colors.TextPrimary
arsenalFooterTitle.Text = "บาซูก้า · ∞"
arsenalFooterTitle.Parent = arsenalFooter

local arsenalFooterDesc = Instance.new("TextLabel")
arsenalFooterDesc.Position = UDim2.fromOffset(10, 22)
arsenalFooterDesc.Size = UDim2.new(1, -20, 0, 16)
arsenalFooterDesc.BackgroundTransparency = 1
arsenalFooterDesc.Font = UITheme.Fonts.Body
arsenalFooterDesc.TextSize = 13
arsenalFooterDesc.TextXAlignment = Enum.TextXAlignment.Left
arsenalFooterDesc.TextColor3 = UITheme.Colors.TextMuted
arsenalFooterDesc.TextTruncate = Enum.TextTruncate.AtEnd
arsenalFooterDesc.Text = "จรวดตามลม ระเบิดหลุมใหญ่"
arsenalFooterDesc.Parent = arsenalFooter

-- 2x2 Mini Stat Bars driven directly by Config.WEAPON_STATS
local statsGrid = Instance.new("Frame")
statsGrid.Name = "StatsGrid"
statsGrid.Position = UDim2.fromOffset(10, 42)
statsGrid.Size = UDim2.new(1, -20, 0, 38)
statsGrid.BackgroundTransparency = 1
statsGrid.Parent = arsenalFooter

local statsLayout = Instance.new("UIGridLayout")
statsLayout.CellSize = UDim2.new(0.5, -5, 0, 16)
statsLayout.CellPadding = UDim2.fromOffset(10, 5)
statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
statsLayout.Parent = statsGrid

local statCells = {}
for idx = 1, 4 do
	local cell = Instance.new("Frame")
	cell.Name = "Stat_" .. idx
	cell.BackgroundTransparency = 1
	cell.LayoutOrder = idx
	cell.Parent = statsGrid

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromOffset(48, 16)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Body
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = UITheme.Colors.TextMuted
	lbl.Text = "-"
	lbl.Parent = cell

	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Position = UDim2.new(0, 46, 0.5, 0)
	track.Size = UDim2.new(1, -80, 0, 6)
	track.BackgroundColor3 = Color3.fromRGB(32, 42, 60)
	track.BorderSizePixel = 0
	track.Parent = cell
	UITheme.addCorner(track, UITheme.Radii.Pill)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = UITheme.Colors.AccentGold
	fill.BorderSizePixel = 0
	fill.Parent = track
	UITheme.addCorner(fill, UITheme.Radii.Pill)

	local val = Instance.new("TextLabel")
	val.AnchorPoint = Vector2.new(1, 0)
	val.Position = UDim2.fromScale(1, 0)
	val.Size = UDim2.fromOffset(32, 16)
	val.BackgroundTransparency = 1
	val.Font = UITheme.Fonts.Display
	val.TextSize = 11
	val.TextXAlignment = Enum.TextXAlignment.Right
	val.TextColor3 = UITheme.Colors.TextPrimary
	val.Text = "-"
	val.Parent = cell

	statCells[idx] = { lbl = lbl, fill = fill, val = val }
end

local function buildStatRows(itemId: string)
	local s = Config.WEAPON_STATS[itemId]
	if not s then
		return {
			{ "ดาเมจ", 0, "-", UITheme.Colors.TextMuted },
			{ "เจาะรู", 0, "-", UITheme.Colors.TextMuted },
			{ "แรงปลิว", 0, "-", UITheme.Colors.TextMuted },
			{ "รับลม", 0, "-", UITheme.Colors.TextMuted },
		}
	end
	if s.category == "ranged" then
		return {
			{ "ดาเมจ", math.clamp((s.damage or 0) / 60, 0, 1), tostring(s.damage or 0), Color3.fromRGB(255, 102, 78) },
			{ "เจาะรู", math.clamp((s.craterRadius or 0) / 18, 0, 1), tostring(s.craterRadius or 0), Color3.fromRGB(255, 198, 68) },
			{ "แรงปลิว", math.clamp((s.knockback or 0) / 110, 0, 1), tostring(s.knockback or 0), Color3.fromRGB(108, 206, 255) },
			{ "รับลม", math.clamp(s.windFactor or 0, 0, 1), string.format("%d%%", math.floor((s.windFactor or 0) * 100 + 0.5)), Color3.fromRGB(122, 232, 192) },
		}
	elseif s.category == "melee" then
		return {
			{ "ดาเมจ", math.clamp((s.damage or 0) / 60, 0, 1), tostring(s.damage or 0), Color3.fromRGB(255, 102, 78) },
			{ "ระยะตี", math.clamp((s.reach or 0) / 16, 0, 1), string.format("%.1f", s.reach or 0), Color3.fromRGB(255, 206, 78) },
			{ "แรงปลิว", math.clamp((s.knockback or 0) / 115, 0, 1), tostring(s.knockback or 0), Color3.fromRGB(108, 206, 255) },
			{ "งัดขึ้น", math.clamp(s.upBias or 0, 0, 1), string.format("%d%%", math.floor((s.upBias or 0) * 100 + 0.5)), Color3.fromRGB(148, 238, 128) },
		}
	else
		return {
			{ "ระยะ", math.clamp((s.maxRange or 0) / 120, 0, 1), if (s.maxRange or 0) > 0 then tostring(s.maxRange) else "-", Color3.fromRGB(168, 132, 255) },
			{ "เชื้อเพลิง", math.clamp((s.fuel or 0) / 4, 0, 1), if (s.fuel or 0) > 0 then string.format("%.1fs", s.fuel) else "∞", Color3.fromRGB(98, 202, 255) },
			{ "ความเร็ว", math.clamp((s.speed or 0) / 100, 0, 1), if s.instant then "ทันที" elseif (s.speed or 0) > 0 then tostring(s.speed) else "-", Color3.fromRGB(84, 214, 186) },
			{ "คูลดาวน์", math.clamp(1 - (s.cooldown or 0) / 1.5, 0.15, 1), string.format("%.1fs", s.cooldown or 0), Color3.fromRGB(255, 204, 88) },
		}
	end
end

local function updateFooter(label: string, ammo: string, desc: string, accent: Color3?, itemId: string?)
	arsenalFooterTitle.Text = string.format("%s · %s", label, ammo)
	arsenalFooterTitle.TextColor3 = accent or UITheme.Colors.TextPrimary
	arsenalFooterDesc.Text = desc
	local rows = buildStatRows(itemId or currentWeapon)
	for idx = 1, 4 do
		local d = rows[idx]
		local c = statCells[idx]
		if d and c then
			c.lbl.Text = d[1]
			c.fill.Size = UDim2.fromScale(d[2], 1)
			c.fill.BackgroundColor3 = d[4]
			c.val.Text = d[3]
		end
	end
end

local function resetFooterToEquipped()
	for _, cat in UITheme.ArsenalCategories do
		for _, item in cat.Items do
			if item.Id == currentWeapon then
				updateFooter(item.Label, item.Ammo, item.Desc, item.Color, item.Id)
				return
			end
		end
	end
end

local SLOTS_PER_ROW = 5
for rowIdx, cat in UITheme.ArsenalCategories do
	local row = Instance.new("Frame")
	row.Name = "Row_" .. cat.Key
	row.Size = UDim2.new(1, -2, 0, 46)
	row.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	row.BorderSizePixel = 0
	row.LayoutOrder = rowIdx
	row.Parent = arsenalScroll

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, 2)
	rowLayout.Parent = row

	local keyCell = Instance.new("Frame")
	keyCell.Name = "KeyCell"
	keyCell.Size = UDim2.fromOffset(44, 44)
	keyCell.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
	keyCell.BorderSizePixel = 0
	keyCell.LayoutOrder = 0
	keyCell.Parent = row
	UITheme.addStroke(keyCell, Color3.fromRGB(48, 56, 72), 1, 0.2)

	local keyLbl = Instance.new("TextLabel")
	keyLbl.Size = UDim2.new(1, 0, 0, 22)
	keyLbl.Position = UDim2.fromOffset(0, 4)
	keyLbl.BackgroundTransparency = 1
	keyLbl.Font = UITheme.Fonts.Display
	keyLbl.TextSize = 15
	keyLbl.TextColor3 = UITheme.Colors.AccentGold
	keyLbl.Text = cat.Key
	keyLbl.Parent = keyCell

	local catLbl = Instance.new("TextLabel")
	catLbl.Size = UDim2.new(1, -2, 0, 14)
	catLbl.Position = UDim2.fromOffset(1, 26)
	catLbl.BackgroundTransparency = 1
	catLbl.Font = UITheme.Fonts.Body
	catLbl.TextSize = 10
	catLbl.TextColor3 = UITheme.Colors.TextMuted
	catLbl.TextTruncate = Enum.TextTruncate.AtEnd
	catLbl.Text = cat.Title
	catLbl.Parent = keyCell

	for slotIdx = 1, SLOTS_PER_ROW do
		local item = cat.Items[slotIdx]
		if item then
			local slot = Instance.new("TextButton")
			slot.Name = "Slot_" .. item.Id
			slot.Size = UDim2.fromOffset(45, 44)
			slot.BackgroundColor3 = if item.Unlocked then Color3.fromRGB(14, 18, 28) else Color3.fromRGB(12, 14, 20)
			slot.BorderSizePixel = 0
			slot.AutoButtonColor = false
			slot.Text = ""
			slot.LayoutOrder = slotIdx
			slot:SetAttribute("Unlocked", item.Unlocked)
			slot:SetAttribute("ItemId", item.Id)
			slot.Parent = row

			local selStroke = UITheme.addStroke(slot, Color3.fromRGB(48, 56, 72), 1, 0.15)
			selStroke.Name = "SelStroke"

			-- Small top accent bar identifying category color
			local accentBar = Instance.new("Frame")
			accentBar.Size = UDim2.new(1, -4, 0, 2)
			accentBar.Position = UDim2.fromOffset(2, 2)
			accentBar.BackgroundColor3 = item.Color
			accentBar.BackgroundTransparency = if item.Unlocked then 0.1 else 0.72
			accentBar.BorderSizePixel = 0
			accentBar.Parent = slot

			local iconLbl = Instance.new("TextLabel")
			iconLbl.Size = UDim2.fromScale(1, 1)
			iconLbl.BackgroundTransparency = 1
			iconLbl.Font = Enum.Font.SourceSansBold
			iconLbl.TextSize = 24
			iconLbl.TextTransparency = if item.Unlocked then 0 else 0.62
			iconLbl.Text = item.Icon
			iconLbl.Parent = slot

			local ammoLbl = Instance.new("TextLabel")
			ammoLbl.AnchorPoint = Vector2.new(1, 1)
			ammoLbl.Position = UDim2.new(1, -3, 1, -1)
			ammoLbl.Size = UDim2.fromOffset(20, 13)
			ammoLbl.BackgroundTransparency = 1
			ammoLbl.Font = UITheme.Fonts.Display
			ammoLbl.TextSize = 11
			ammoLbl.TextXAlignment = Enum.TextXAlignment.Right
			ammoLbl.TextColor3 = if item.Unlocked then UITheme.Colors.TextPrimary else UITheme.Colors.TextMuted
			ammoLbl.TextStrokeColor3 = Color3.fromRGB(8, 10, 14)
			ammoLbl.TextStrokeTransparency = 0.25
			ammoLbl.Text = if item.Unlocked then item.Ammo else "🔒"
			ammoLbl.Parent = slot

			slot.MouseEnter:Connect(function()
				updateFooter(item.Label, if item.Unlocked then item.Ammo else "เร็วๆ นี้", item.Desc, item.Color, item.Id)
				if item.Id ~= currentWeapon then
					selStroke.Color = UITheme.Colors.TextPrimary
					selStroke.Thickness = 1.6
					selStroke.Transparency = 0.1
				end
			end)
			slot.MouseLeave:Connect(function()
				resetFooterToEquipped()
				if item.Id ~= currentWeapon then
					selStroke.Color = Color3.fromRGB(48, 56, 72)
					selStroke.Thickness = 1
					selStroke.Transparency = 0.15
				end
			end)
			slot.Activated:Connect(function()
				if item.Unlocked then
					selectWeapon(item.Id)
				else
					updateFooter(item.Label, "เร็วๆ นี้", "ยังอยู่ในคิวพัฒนา · เลือกช่องที่ปลดล็อกก่อนนะ!", UITheme.Colors.AccentGold, item.Id)
					addTrauma(0.05)
				end
			end)

			arsenalSlotButtons[item.Id] = slot
		else
			-- Crisp empty grid cell matching classic Worms grid density
			local empty = Instance.new("Frame")
			empty.Name = "Empty_" .. slotIdx
			empty.Size = UDim2.fromOffset(45, 44)
			empty.BackgroundColor3 = Color3.fromRGB(10, 12, 18)
			empty.BorderSizePixel = 0
			empty.LayoutOrder = slotIdx
			empty.Parent = row
			UITheme.addStroke(empty, Color3.fromRGB(32, 38, 50), 1, 0.35)
		end
	end
end

local arsenalTween: Tween? = nil
setArsenalOpen = function(open: boolean)
	if arsenalOpen == open then
		return
	end
	arsenalOpen = open
	if arsenalTween then
		arsenalTween:Cancel()
		arsenalTween = nil
	end
	if open then
		isCharging = false
		chargePower = 0
		resetFooterToEquipped()
		arsenalPanel.Visible = true
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad or UserInputService.PreferredInput == Enum.PreferredInput.MicroGamepad then
			task.spawn(function()
				RunService.PreRender:Wait()
				if arsenalOpen then
					GuiService.SelectedObject = arsenalSlotButtons[currentWeapon]
				end
			end)
		end
	else
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(arsenalPanel) then
			GuiService.SelectedObject = nil
		end
	end

	local targetTrans = if open then 0 else 1
	if GuiService.ReducedMotionEnabled then
		arsenalPanel.GroupTransparency = targetTrans
		arsenalPanel.Visible = open
	else
		local tw = TweenService:Create(arsenalPanel, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			GroupTransparency = targetTrans,
		})
		arsenalTween = tw
		tw.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed and not arsenalOpen then
				arsenalPanel.Visible = false
			end
		end)
		tw:Play()
	end
end

arsenalToggleBtn.Activated:Connect(function()
	setArsenalOpen(not arsenalOpen)
end)
arsenalCloseBtn.Activated:Connect(function()
	setArsenalOpen(false)
end)
refreshWeaponUI()

-- Responsive composition + PreferredInput awareness (per roblox-ui skill!)
local function applyResponsiveLayout()
	local narrow = hudRoot.AbsoluteSize.X < UITheme.Breakpoints.NarrowWidth
	titleBadge.Visible = not narrow
	windWidget.Size = if narrow then UDim2.fromOffset(200, 50) else UDim2.fromOffset(248, 54)
	weaponBar.Size = if narrow then UDim2.fromOffset(398, 48) else UDim2.fromOffset(524, 54)
	for _, wName in Config.QUICK_WEAPONS do
		local btn = weaponButtons[wName]
		if btn then
			btn.Size = if narrow then UDim2.fromOffset(92, 38) else UDim2.fromOffset(124, 44)
			btn.TextSize = if narrow then 15 else 18
		end
	end
	arsenalToggleBtn.Size = if narrow then UDim2.fromOffset(82, 38) else UDim2.fromOffset(102, 44)
	arsenalToggleBtn.TextSize = if narrow then 15 else 18
	if narrow then
		arsenalPanel.AnchorPoint = Vector2.new(0.5, 0.5)
		arsenalPanel.Position = UDim2.fromScale(0.5, 0.48)
		arsenalPanel.Size = UDim2.fromOffset(296, math.min(392, math.max(240, hudRoot.AbsoluteSize.Y - 150)))
	else
		arsenalPanel.AnchorPoint = Vector2.new(1, 1)
		arsenalPanel.Position = UDim2.new(1, -12, 1, -14)
		arsenalPanel.Size = UDim2.fromOffset(296, math.min(418, math.max(260, hudRoot.AbsoluteSize.Y - 90)))
	end
end

local function applyInputMode()
	local pref = UserInputService.PreferredInput
	local isTouch = (pref == Enum.PreferredInput.Touch)
	touchControls.Visible = isTouch
	hintBg.Visible = not isTouch
	bottomDock.Position = if isTouch then UDim2.new(0.40, 0, 1, -10) else UDim2.new(0.5, 0, 1, -10)
end

hudRoot:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyResponsiveLayout)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyInputMode)
applyResponsiveLayout()
applyInputMode()

-- ==========================================================
-- World-Space Aiming Reticle (Crisp matte vector BillboardGui - ZERO bloom!)
-- ==========================================================
local crosshairAnchor = makeFXPart(fxFolder, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
crosshairAnchor.Name = "WormsCrosshairAnchor"

local crosshairGui = Instance.new("BillboardGui")
crosshairGui.Name = "WormsCrosshair"
crosshairGui.Size = UDim2.fromOffset(48, 48)
crosshairGui.AlwaysOnTop = true
crosshairGui.LightInfluence = 0
crosshairGui.Parent = crosshairAnchor

-- Hollow see-through reticle (100% transparent center so enemies/terrain stay visible behind it!)
local chContainer = Instance.new("Frame")
chContainer.AnchorPoint = Vector2.new(0.5, 0.5)
chContainer.Position = UDim2.fromScale(0.5, 0.5)
chContainer.Size = UDim2.fromOffset(32, 32)
chContainer.BackgroundTransparency = 1
chContainer.BorderSizePixel = 0
chContainer.Parent = crosshairGui
UITheme.addCorner(chContainer, UITheme.Radii.Pill)
UITheme.addStroke(chContainer, Color3.fromRGB(16, 20, 26), 4.8, 0.25)

local chOuterRing = Instance.new("Frame")
chOuterRing.AnchorPoint = Vector2.new(0.5, 0.5)
chOuterRing.Position = UDim2.fromScale(0.5, 0.5)
chOuterRing.Size = UDim2.fromOffset(32, 32)
chOuterRing.BackgroundTransparency = 1
chOuterRing.BorderSizePixel = 0
chOuterRing.Parent = crosshairGui
UITheme.addCorner(chOuterRing, UITheme.Radii.Pill)
local chOuterStroke = UITheme.addStroke(chOuterRing, Color3.fromRGB(220, 42, 38), 2.5, 0.05)

local chCenterDot = Instance.new("Frame")
chCenterDot.AnchorPoint = Vector2.new(0.5, 0.5)
chCenterDot.Position = UDim2.fromScale(0.5, 0.5)
chCenterDot.Size = UDim2.fromOffset(4, 4)
chCenterDot.BackgroundColor3 = Color3.fromRGB(220, 42, 38)
chCenterDot.BackgroundTransparency = 0.08
chCenterDot.BorderSizePixel = 0
chCenterDot.Parent = crosshairGui
UITheme.addCorner(chCenterDot, UITheme.Radii.Pill)
UITheme.addStroke(chCenterDot, Color3.fromRGB(16, 20, 26), 1.0, 0.3)

local chTickGroup = Instance.new("Frame")
chTickGroup.AnchorPoint = Vector2.new(0.5, 0.5)
chTickGroup.Position = UDim2.fromScale(0.5, 0.5)
chTickGroup.Size = UDim2.fromOffset(48, 48)
chTickGroup.BackgroundTransparency = 1
chTickGroup.Parent = crosshairGui

local chTicks = {}
local tickDirs = {
	{ UDim2.new(0.5, 0, 0, 3), UDim2.fromOffset(3, 8) },
	{ UDim2.new(0.5, 0, 1, -3), UDim2.fromOffset(3, 8) },
	{ UDim2.new(0, 3, 0.5, 0), UDim2.fromOffset(8, 3) },
	{ UDim2.new(1, -3, 0.5, 0), UDim2.fromOffset(8, 3) },
}
for _, spec in tickDirs do
	local tk = Instance.new("Frame")
	tk.AnchorPoint = Vector2.new(0.5, 0.5)
	tk.Position = spec[1]
	tk.Size = spec[2]
	tk.BackgroundColor3 = Color3.fromRGB(220, 42, 38)
	tk.BorderSizePixel = 0
	tk.Parent = chTickGroup
	UITheme.addStroke(tk, Color3.fromRGB(16, 20, 26), 1.2, 0.25)
	table.insert(chTicks, tk)
end

local jumpDots = {}
for i = 1, Config.JUMP_CHARGE.PREVIEW_DOTS do
	local sz = math.max(0.42, 0.82 - i * 0.04)
	local col = Color3.fromRGB(34, 198, 146):Lerp(Color3.fromRGB(92, 224, 210), i / Config.JUMP_CHARGE.PREVIEW_DOTS)
	table.insert(jumpDots, makeFXPart(fxFolder, Vector3.new(sz, sz, sz), col, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 1))
end

local chargeSegs = {}
local NUM_SEGS = 12
for i = 1, NUM_SEGS do
	local t = i / NUM_SEGS
	local width = 0.62 + t * 1.15
	local col = if t < 0.45
		then Color3.fromRGB(72, 208, 68):Lerp(Color3.fromRGB(245, 202, 42), t / 0.45)
		else Color3.fromRGB(245, 202, 42):Lerp(Color3.fromRGB(232, 46, 36), (t - 0.45) / 0.55)
	table.insert(chargeSegs, makeFXPart(fxFolder, Vector3.new(0.4, width, 0.3), col, Enum.Material.SmoothPlastic, Enum.PartType.Block, 1))
end

-- Ambient wind specks drifting across 2.5D plane
local windSpecks = {}
for _ = 1, 22 do
	local sp = makeFXPart(fxFolder, Vector3.new(1.6, 0.16, 0.16), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, Enum.PartType.Block, 0.55)
	sp.Position = Vector3.new(math.random(-120, 120), math.random(-16, 48), Config.PLANE_Z + math.random(6, 12))
	table.insert(windSpecks, sp)
end

-- ==========================================================
-- Network FX Listeners
-- ==========================================================
explosionFXRemote.OnClientEvent:Connect(function(pos: Vector3, radius: number, _shooterId: number, damageHits: any, isWater: boolean?)
	spawnCartoonExplosion(pos, radius, damageHits, isWater)
end)

feedbackFXRemote.OnClientEvent:Connect(function(kind: string, a: any, b: any)
	if kind == "backblast" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small)
		spawnDustPuff(a, 5, Color3.fromRGB(245, 245, 248), 5.5, 2.5)
		spawnDustPuff(a - b * 5.2, 4, Color3.fromRGB(215, 215, 222), 4.5, 2.0)
	elseif kind == "bounce" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.8)
		spawnDustPuff(a, 3, Color3.fromRGB(255, 232, 130), 3.2, 2.2)
	elseif kind == "splash" and typeof(a) == "Vector3" then
		spawnWaterSplash(a)
	elseif kind == "bat_swing" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small)
		-- Trigger arm whip pose on the nearest character swinging the bat
		local nearestUserId = 0
		local bestDist = 18
		for _, p in Players:GetPlayers() do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local d = (hrp.Position - a).Magnitude
				if d < bestDist then
					bestDist = d
					nearestUserId = p.UserId
				end
			end
		end
		if nearestUserId ~= 0 and (batSwingTimers[nearestUserId] or 0) <= os.clock() then
			batSwingTimers[nearestUserId] = os.clock() + BAT_SWING_DURATION
		end
		-- Curved swoosh arc fires right on the crack/impact frame (~0.17s after wind-up)!
		local swingCenter = a
		local swingDir = b
		local signX = if swingDir.X >= 0 then 1 else -1
		task.delay(0.17, function()
			addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.85)
			local baseAng = math.atan2(swingDir.Y, swingDir.X)
			for i = 1, 5 do
				local frac = (i - 1) / 4
				local arcOff = signX * math.rad(48 - frac * 96)
				local segLen = 3.2 - math.abs(frac - 0.5) * 1.4
				local swoosh = makeFXPart(fxFolder, Vector3.new(segLen, 1.35 - frac * 0.45, 0.25), Color3.fromRGB(255, 246, 178), Enum.Material.Neon, Enum.PartType.Block, 0.12 + frac * 0.12)
				local r = 4.2
				local pOff = Vector3.new(math.cos(baseAng + arcOff) * r, math.sin(baseAng + arcOff) * r, 2.1)
				swoosh.CFrame = CFrame.new(swingCenter - swingDir * 2.2 + pOff) * CFrame.Angles(0, 0, baseAng + arcOff + math.pi * 0.5)
				TweenService:Create(swoosh, TweenInfo.new(0.18 + frac * 0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = Vector3.new(segLen * 1.25, 0.18, 0.1),
					Transparency = 1,
				}):Play()
				task.delay(0.26, function()
					swoosh:Destroy()
				end)
			end
		end)
	elseif kind == "bat_hit" and typeof(a) == "Vector3" and type(b) == "table" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.large * 0.85)
		for _, hit in b do
			if hit and hit.pos then
				spawnFloatingPopup(hit.pos, hit.label or "โฮมรัน!", UITheme.Colors.AccentGold, 30)
				spawnFloatingPopup(hit.pos + Vector3.new(0, 2.2, 0), string.format("-%d", hit.amount or 0), Color3.fromRGB(255, 82, 68), 24)
			end
		end
	elseif kind == "grapple_attach" and type(a) == "number" and typeof(b) == "Vector3" then
		local old = grappleHooks[a]
		if old then
			old.rope:Destroy()
			old.claw:Destroy()
		end
		local rope = makeFXPart(fxFolder, Vector3.new(0.24, 0.24, 1), Color3.fromRGB(238, 206, 128), Enum.Material.SmoothPlastic, Enum.PartType.Block, 0.05)
		local claw = makeFXPart(fxFolder, Vector3.new(0.95, 0.95, 0.95), Color3.fromRGB(84, 214, 186), Enum.Material.Metal, Enum.PartType.Ball, 0)
		claw.Position = b + Vector3.new(0, 0, 0.9)
		local targetP = Players:GetPlayerByUserId(a)
		local tHrp = targetP and targetP.Character and targetP.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local initLen = if tHrp then math.clamp((tHrp.Position - b).Magnitude, Config.GRAPPLE.MIN_LENGTH, Config.GRAPPLE.MAX_LENGTH) else 24
		grappleHooks[a] = { pos = b, length = initLen, rope = rope, claw = claw }
		spawnDustPuff(b, 4, Color3.fromRGB(165, 255, 232), 3.6, 1.4)
		if a == player.UserId then
			leapActive = false
			addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.7)
		end
	elseif kind == "grapple_release" and type(a) == "number" then
		local old = grappleHooks[a]
		if old then
			old.rope:Destroy()
			old.claw:Destroy()
			grappleHooks[a] = nil
		end
	elseif kind == "grapple_miss" and typeof(a) == "Vector3" then
		spawnFloatingPopup(a, "ไม่ถึงหิน!", Color3.fromRGB(255, 168, 92), 24)
	elseif kind == "jet_state" and type(a) == "number" then
		jetActivePlayers[a] = if b == true then true else nil
	elseif kind == "warp_blocked" and typeof(a) == "Vector3" then
		localWarpNotice = "จุดนี้ติดพื้น!"
		localWarpNoticeUntil = os.clock() + 1.0
		spawnFloatingPopup(a + Vector3.new(0, 3, 2), "ติดพื้น!", Color3.fromRGB(255, 92, 82), 26)
	elseif kind == "warp_fx" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.medium * 0.75)
		for _, wp in { a, b } do
			local ring = makeFXPart(fxFolder, Vector3.new(0.45, 2, 2), Color3.fromRGB(182, 128, 255), Enum.Material.Neon, Enum.PartType.Cylinder, 0.08)
			ring.CFrame = CFrame.new(wp + Vector3.new(0, 0, 1.8)) * CFrame.Angles(0, math.rad(90), 0)
			TweenService:Create(ring, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.18, 13, 13),
				Transparency = 1,
			}):Play()
			task.delay(0.46, function()
				ring:Destroy()
			end)
			spawnDustPuff(wp, 6, Color3.fromRGB(202, 162, 255), 5.2, 2.2)
		end
	end
end)

rocketStateRemote.OnClientEvent:Connect(function(state: string, projId: number, pos: Vector3, model: Model?)
	if state == "launch" and model then
		trackedProjId = projId
		trackedProjectile = model
		holdPos = nil
	elseif state == "explode" and projId == trackedProjId then
		trackedProjectile = nil
		holdPos = pos
		holdUntil = os.clock() + Config.CAMERA_ROCKET_HOLD
	end
end)

-- ==========================================================
-- Input: Charge Jump (Space), Fire (LMB/Touch), Weapon Keys (1/2/3), Zoom
-- ==========================================================
local function beginJumpCharge()
	if isJumpCharging then
		return
	end
	if os.clock() - lastJumpTime < Config.JUMP_CHARGE.COOLDOWN then
		return
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 or humanoid.FloorMaterial == Enum.Material.Air then
		return
	end
	isJumpCharging = true
	jumpCharge = Config.JUMP_CHARGE.MIN_POWER
	humanoid.WalkSpeed = 0
	local v = hrp.AssemblyLinearVelocity
	hrp.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
end

local function releaseJumpCharge()
	if not isJumpCharging then
		return
	end
	isJumpCharging = false
	local power = math.clamp(jumpCharge, Config.JUMP_CHARGE.MIN_POWER, 1)
	jumpCharge = 0
	lastJumpTime = os.clock()

	for _, dot in jumpDots do
		dot.Transparency = 1
	end
	if not isCharging then
		barBg.Visible = false
		barFill.Size = UDim2.fromScale(0, 1)
		chargeLabel.Text = ""
	end

	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 then
		return
	end

	local cfg = Config.JUMP_CHARGE
	local vx = facingDir * (cfg.MIN_VX + (cfg.MAX_VX - cfg.MIN_VX) * power)
	local vy = cfg.MIN_VY + (cfg.MAX_VY - cfg.MIN_VY) * power

	spawnDustPuff(Vector3.new(hrp.Position.X, hrp.Position.Y - 1.5, Config.PLANE_Z), 5, Color3.fromRGB(224, 214, 186), 4.5, 1.5)
	addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.6)

	-- Strict 2.5D facing angle (front -Z snapped to +X right or -X left, zero 3D spin!)
	local yaw = if facingDir >= 0 then -math.pi * 0.5 else math.pi * 0.5
	hrp.CFrame = CFrame.new(hrp.Position.X, hrp.Position.Y, Config.PLANE_Z) * CFrame.Angles(0, yaw, 0)
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	hrp.AssemblyLinearVelocity = Vector3.new(vx, vy, 0)
	leapActive = true
	leapVx = vx
	leapStartTime = os.clock()
	leapLastY = vy
end

-- Mobility gadget check for local WarpPad preview
local function isLocalWarpSpotClear(worldPos: Vector3): boolean
	if math.abs(worldPos.X) > Config.WARPPAD.MAX_X or worldPos.Y <= Config.WATER_TOP_Y + 3 or worldPos.Y > Config.WARPPAD.MAX_Y then
		return false
	end
	local voxelSize = 4
	local minV = Vector3.new(
		math.floor((worldPos.X - 2) / voxelSize) * voxelSize,
		math.floor((worldPos.Y - 2) / voxelSize) * voxelSize,
		math.floor((Config.PLANE_Z - 2) / voxelSize) * voxelSize
	)
	local region = Region3.new(minV, minV + Vector3.new(voxelSize * 2, voxelSize * 2, voxelSize * 2)):ExpandToGrid(voxelSize)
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

RunService.PreSimulation:Connect(function(dt)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 then
		leapActive = false
		setLocalJetActive(false)
		return
	end

	-- 1) Grapple pendulum rope constraint (single movement owner while hooked!)
	local myHook = grappleHooks[player.UserId]
	if myHook then
		leapActive = false
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		local reelIn = UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
		local reelOut = UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
		if reelIn then
			myHook.length = math.max(Config.GRAPPLE.MIN_LENGTH, myHook.length - Config.GRAPPLE.REEL_SPEED * dt)
		elseif reelOut then
			myHook.length = math.min(Config.GRAPPLE.MAX_LENGTH, myHook.length + Config.GRAPPLE.REEL_SPEED * dt)
		end

		local pos = Vector3.new(hrp.Position.X, hrp.Position.Y, Config.PLANE_Z)
		local delta = pos - myHook.pos
		local dist = delta.Magnitude
		local vel = hrp.AssemblyLinearVelocity
		if dist > 0.01 then
			local radial = delta / dist
			local tangent = Vector3.new(radial.Y, -radial.X, 0) -- perpendicular swing axis
			local moveInput = 0
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveInput += 1 end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveInput -= 1 end
			if moveInput ~= 0 then
				local swingSign = if tangent.X >= 0 then 1 else -1
				vel += tangent * (moveInput * swingSign * Config.GRAPPLE.SWING_ACCEL * dt)
			end
			if dist >= myHook.length then
				local outSpeed = vel:Dot(radial)
				if outSpeed > 0 then
					vel -= radial * outSpeed
				end
				if dist > myHook.length + 0.15 then
					local clampedPos = myHook.pos + radial * myHook.length
					hrp.CFrame = CFrame.new(clampedPos.X, clampedPos.Y, Config.PLANE_Z) * hrp.CFrame.Rotation
				end
			end
		end
		hrp.AssemblyLinearVelocity = Vector3.new(vel.X, vel.Y, 0)
		return
	end

	-- 2) JetBooster flight control & fuel drain/refill
	if jetActive then
		if currentWeapon ~= "JetBooster" or jetFuel <= 0 then
			setLocalJetActive(false)
			if jetFuel <= 0 then
				localWarpNotice = "เชื้อเพลิงหมด!"
				localWarpNoticeUntil = os.clock() + 1.0
			end
		else
			leapActive = false
			jetFuel = math.max(0, jetFuel - dt)
			local moveX = 0
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveX += 1 end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveX -= 1 end
			local vy = if hrp.Position.Y < Config.JETBOOSTER.MAX_HEIGHT then Config.JETBOOSTER.THRUST_VY else 0
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			hrp.AssemblyLinearVelocity = Vector3.new(moveX * Config.JETBOOSTER.THRUST_VX, vy, 0)
			return
		end
	elseif humanoid.FloorMaterial ~= Enum.Material.Air and jetFuel < Config.JETBOOSTER.MAX_FUEL then
		jetFuel = math.min(Config.JETBOOSTER.MAX_FUEL, jetFuel + Config.JETBOOSTER.REFILL_RATE * dt)
	end

	-- 3) Compact forward leap velocity lock
	if not leapActive then
		return
	end

	local elapsed = os.clock() - leapStartTime
	local vel = hrp.AssemblyLinearVelocity
	if elapsed > 0.16 and humanoid.FloorMaterial ~= Enum.Material.Air then
		leapActive = false
		spawnDustPuff(Vector3.new(hrp.Position.X, hrp.Position.Y - 1.5, Config.PLANE_Z), 6, Color3.fromRGB(205, 190, 155), 5.0, 1.6)
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.75)
		return
	end
	if elapsed > 0.08 and (vel.Y > leapLastY + 14 or (math.abs(vel.X - leapVx) > 28 and math.abs(vel.X) > 2)) then
		leapActive = false
		return
	end
	if workspace:Raycast(hrp.Position, Vector3.new(facingDir * 2.2, 0, 0), terrainRayParams) then
		leapActive = false
		return
	end
	hrp.AssemblyLinearVelocity = Vector3.new(leapVx, vel.Y, 0)
	leapLastY = vel.Y
end)

ContextActionService:BindAction("BoomChargeJump", function(_name, inputState)
	if not isInMatch() then
		return Enum.ContextActionResult.Pass
	end
	if grappleHooks[player.UserId] then
		if inputState == Enum.UserInputState.Begin then
			releaseLocalGrapple(true)
		end
		return Enum.ContextActionResult.Sink
	end
	if currentWeapon == "JetBooster" then
		if inputState == Enum.UserInputState.Begin and jetFuel > 0.05 then
			setLocalJetActive(true)
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			setLocalJetActive(false)
		end
		return Enum.ContextActionResult.Sink
	end
	if inputState == Enum.UserInputState.Begin then
		beginJumpCharge()
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		releaseJumpCharge()
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.Space)

local function beginFireCharge()
	if not isInMatch() then
		return
	end
	if currentWeapon == "Grapple" then
		if grappleHooks[player.UserId] then
			releaseLocalGrapple(false)
		else
			utilityRemote:FireServer("grapple_fire", aimDir)
		end
		return
	elseif currentWeapon == "JetBooster" then
		if jetFuel > 0.05 then
			setLocalJetActive(true)
		end
		return
	elseif currentWeapon == "WarpPad" then
		utilityRemote:FireServer("warp", Vector2.new(mouseWorldPos.X, mouseWorldPos.Y))
		return
	elseif currentWeapon == "Bat" then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
			local m = UserInputService:GetMouseLocation()
			local ray = camera:ViewportPointToRay(m.X, m.Y)
			if math.abs(ray.Direction.Z) > 0.0001 then
				local t = (Config.PLANE_Z - ray.Origin.Z) / ray.Direction.Z
				local wp = ray.Origin + ray.Direction * t
				local d = Vector2.new(wp.X - hrp.Position.X, wp.Y - (hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y))
				if d.Magnitude > 0.5 then
					aimDir = d.Unit
				end
			end
		end
		if math.abs(aimDir.X) > 0.05 then
			facingDir = if aimDir.X >= 0 then 1 else -1
		end
		-- Instant zero-latency wind-up start on click!
		if (batSwingTimers[player.UserId] or 0) <= os.clock() then
			batSwingTimers[player.UserId] = os.clock() + BAT_SWING_DURATION
		end
		fireRemote:FireServer(aimDir, 1)
		return
	end
	isCharging = true
	chargePower = if currentWeapon == "Grenade" then Config.GRENADE.MIN_POWER else Config.BAZOOKA.MIN_POWER
end

local function releaseShot()
	if currentWeapon == "JetBooster" then
		setLocalJetActive(false)
		return
	end
	if not isCharging then
		return
	end
	isCharging = false
	local minP = if currentWeapon == "Grenade" then Config.GRENADE.MIN_POWER else Config.BAZOOKA.MIN_POWER
	fireRemote:FireServer(aimDir, math.max(minP, chargePower))
	if currentWeapon == "Grenade" then
		grenadeThrowTimers[player.UserId] = os.clock() + 0.28
	end
	chargePower = 0
	if not isJumpCharging then
		barBg.Visible = false
		barFill.Size = UDim2.fromScale(0, 1)
		chargeLabel.Text = ""
	end
end

local cancelMsgSeq = 0

local function cancelActiveCharge(): boolean
	local didCancel = false
	if grappleHooks[player.UserId] then
		releaseLocalGrapple(false)
		didCancel = true
	end
	if jetActive then
		setLocalJetActive(false)
		didCancel = true
	end
	if not isCharging and not isJumpCharging and not didCancel then
		return false
	end
	isCharging = false
	chargePower = 0
	isJumpCharging = false
	jumpCharge = 0

	for _, dot in jumpDots do
		dot.Transparency = 1
	end
	for _, seg in chargeSegs do
		seg.Transparency = 1
	end
	barBg.Visible = false
	barFill.Size = UDim2.fromScale(0, 1)

	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = Config.MOVEMENT.BASE_WALK_SPEED
	end

	cancelMsgSeq += 1
	local mySeq = cancelMsgSeq
	chargeLabel.TextColor3 = UITheme.Colors.AccentGold
	chargeLabel.Text = "ยกเลิก!"
	task.delay(0.55, function()
		if cancelMsgSeq == mySeq and not isCharging and not isJumpCharging then
			chargeLabel.Text = ""
			chargeLabel.TextColor3 = UITheme.Colors.TextPrimary
		end
	end)
	return true
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not isInMatch() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		-- Priority 1: Right-click cancels active shot/jump charge (never fires or opens Arsenal!)
		if cancelActiveCharge() then
			return
		end
		-- Priority 2: When idle, toggle ArsenalPanel
		if not gameProcessed then
			setArsenalOpen(not arsenalOpen)
		end
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape then
		if cancelActiveCharge() then
			return
		end
		if arsenalOpen then
			setArsenalOpen(false)
		end
		return
	end
	if input.KeyCode == Enum.KeyCode.Tab or input.KeyCode == Enum.KeyCode.B then
		setArsenalOpen(not arsenalOpen)
		return
	end
	if gameProcessed or arsenalOpen then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		chargeLabel.TextColor3 = UITheme.Colors.TextPrimary
		beginFireCharge()
	elseif input.KeyCode == Enum.KeyCode.One then
		selectWeapon("Bazooka")
	elseif input.KeyCode == Enum.KeyCode.Two then
		selectWeapon("Grenade")
	elseif input.KeyCode == Enum.KeyCode.Three then
		selectWeapon("Bat")
	elseif input.KeyCode == Enum.KeyCode.Four then
		selectWeapon("Grapple")
	elseif input.KeyCode == Enum.KeyCode.Five then
		selectWeapon("JetBooster")
	elseif input.KeyCode == Enum.KeyCode.Six then
		selectWeapon("WarpPad")
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		releaseShot()
	end
end)

UserInputService.InputChanged:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		targetCamZ = math.clamp(targetCamZ - input.Position.Z * 10, Config.CAMERA_MIN_Z, Config.CAMERA_MAX_Z)
	end
end)

fireBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		beginFireCharge()
	end
end)
fireBtn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		releaseShot()
	end
end)
jumpBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		beginJumpCharge()
	end
end)
jumpBtn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		releaseJumpCharge()
	end
end)

local function updateAimFromScreenPos(screenPos: Vector2, hrpPos: Vector3)
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	if math.abs(ray.Direction.Z) < 0.0001 then
		return
	end
	local t = (Config.PLANE_Z - ray.Origin.Z) / ray.Direction.Z
	local worldPoint = ray.Origin + ray.Direction * t
	mouseWorldPos = Vector3.new(worldPoint.X, worldPoint.Y, Config.PLANE_Z)
	local origin = Vector3.new(hrpPos.X, hrpPos.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z)
	local delta = Vector2.new(worldPoint.X - origin.X, worldPoint.Y - origin.Y)
	if delta.Magnitude > 0.5 then
		aimDir = delta.Unit
	end
end

UserInputService.TouchMoved:Connect(function(touch, gameProcessed)
	if gameProcessed then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		updateAimFromScreenPos(Vector2.new(touch.Position.X, touch.Position.Y), hrp.Position)
	end
end)

local function applyLocalWeaponAim(char: Model, hrp: BasePart)
	local model = char:FindFirstChild("BoomWeapon")
	local pivot = model and model:FindFirstChild("Pivot")
	local motor = pivot and pivot:FindFirstChild("AimMotor") :: Motor6D?
	if motor then
		local wName = model and model:GetAttribute("WeaponName") or currentWeapon
		local sign = if facingDir >= 0 then 1 else -1
		local angle = math.atan2(aimDir.Y, aimDir.X)
		local worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z + 1.05)

		if wName == "Grenade" then
			local throwRem = (grenadeThrowTimers[player.UserId] or 0) - os.clock()
			if throwRem > 0 then
				local t = 1 - math.clamp(throwRem / 0.28, 0, 1)
				local holdAng = if sign >= 0 then math.rad(145 - t * 135) else math.rad(35 + t * 135)
				worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.45, Config.PLANE_Z + 1.05) + Vector3.new(math.cos(holdAng), math.sin(holdAng), 0) * 2.25
				angle = if sign >= 0 then math.rad(-20) else math.rad(20)
			else
				local windupDeg = if isCharging then chargePower * 38 else 0
				local holdAng = if sign >= 0 then math.rad(118 + windupDeg) else math.rad(62 - windupDeg)
				worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.45, Config.PLANE_Z + 1.05) + Vector3.new(math.cos(holdAng), math.sin(holdAng), 0) * 2.15
				angle = if sign >= 0 then math.rad(18 + windupDeg * 0.5) else math.rad(-18 - windupDeg * 0.5)
			end
		elseif wName == "Grapple" then
		-- Reach arm forward pointing launcher straight along aim/hook line
		local pA = worldArmPitch(elevRad)
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(-14))
		lShoulderRot = CFrame.Angles(pA - math.rad(8), 0, math.rad(16))
		rElbowRot = CFrame.Angles(math.rad(18), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(28), 0, 0)
	elseif wName == "JetBooster" then
		-- Swept-back superhero flight pose while boosting!
		local pA = worldArmPitch(if jetActivePlayers[p.UserId] then math.rad(-42) else math.rad(-15))
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(18))
		lShoulderRot = CFrame.Angles(pA, 0, math.rad(-18))
		rElbowRot = CFrame.Angles(math.rad(24), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(24), 0, 0)
	elseif wName == "WarpPad" then
		-- Holding teleport remote out front at chest height
		local pA = worldArmPitch(math.rad(12))
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(-18))
		lShoulderRot = CFrame.Angles(pA - math.rad(12), 0, math.rad(18))
		rElbowRot = CFrame.Angles(math.rad(48), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(38), 0, 0)
	elseif wName == "Bat" then
			local sw = sampleBatSwing(player.UserId)
			local breathe = if not sw.active then math.sin(os.clock() * 3.0) * 3.5 else 0
			local pitchZ = math.rad(sw.elevDeg + breathe)
			local worldZ = if sign >= 0 then pitchZ else (math.pi - pitchZ)
			local yawOut = math.rad(sw.yawOutDeg)
			-- Tilt swing plane subtly toward mouse elevation at contact!
			local aimBias = if sw.active then math.clamp(math.atan2(aimDir.Y, math.max(0.25, math.abs(aimDir.X))), math.rad(-15), math.rad(35)) * math.max(0, 1 - math.abs(sw.yawOutDeg - 15) / 60) else 0
			worldZ += sign * aimBias
			worldPos = Vector3.new(hrp.Position.X + sign * (0.28 + sw.handX), hrp.Position.Y + 0.62 + sw.handY, Config.PLANE_Z + 1.05)
			motor.C0 = hrp.CFrame:ToObjectSpace(CFrame.new(worldPos) * CFrame.Angles(0, -sign * yawOut, 0) * CFrame.Angles(0, 0, worldZ))
			motor.C1 = CFrame.new()
			return
		elseif wName == "JetBooster" then
			worldPos = Vector3.new(hrp.Position.X - sign * 0.95, hrp.Position.Y + 0.65, Config.PLANE_Z + 0.2)
			angle = if sign >= 0 then math.rad(-14) else math.rad(14)
		elseif wName == "WarpPad" then
			worldPos = Vector3.new(hrp.Position.X + sign * 0.65, hrp.Position.Y + 0.35, Config.PLANE_Z + 1.0)
			angle = if sign >= 0 then math.rad(12) else math.rad(-12)
		end

		motor.C0 = hrp.CFrame:ToObjectSpace(CFrame.new(worldPos) * CFrame.Angles(0, 0, angle))
		motor.C1 = CFrame.new()
	end
end

-- ==========================================================
-- Belly-Crawl Rig (Motor6D + AnimationConstraint) + Ground Contact Shadows
-- ==========================================================
type RigJoint = {
	inst: Instance,
	kind: string,
	baseCF: CFrame,
}

type WormAnimState = {
	phase: number,
	root: RigJoint?,
	neck: RigJoint?,
	waist: RigJoint?,
	rightShoulder: RigJoint?,
	leftShoulder: RigJoint?,
	rightElbow: RigJoint?,
	leftElbow: RigJoint?,
	shadow: Part?,
	airTime: number,
	torsoPitchRad: number,
	weaponHolstered: boolean,
}
local wormStates: { [Model]: WormAnimState } = {}

local function wrapJoint(inst: Instance?): RigJoint?
	if not inst then
		return nil
	end
	if inst:IsA("Motor6D") then
		return { inst = inst, kind = "Motor6D", baseCF = inst.C0 }
	elseif inst:IsA("AnimationConstraint") and inst.Attachment0 then
		return { inst = inst, kind = "AnimationConstraint", baseCF = inst.Attachment0.CFrame }
	end
	return nil
end

local function getJointCF(j: RigJoint): CFrame
	if j.kind == "Motor6D" then
		return (j.inst :: Motor6D).C0
	end
	local att = (j.inst :: AnimationConstraint).Attachment0
	return if att then att.CFrame else j.baseCF
end

local function setJointCF(j: RigJoint, cf: CFrame)
	if j.kind == "Motor6D" then
		(j.inst :: Motor6D).C0 = cf
	else
		local att = (j.inst :: AnimationConstraint).Attachment0
		if att then
			att.CFrame = cf
		end
	end
end

local function findNamedJoint(char: Model, names: { string }, preferredParents: { string }?): RigJoint?
	if preferredParents then
		for _, pName in preferredParents do
			local parent = char:FindFirstChild(pName)
			if parent then
				for _, jName in names do
					local j = wrapJoint(parent:FindFirstChild(jName))
					if j then return j end
				end
			end
		end
	end
	for _, desc in char:GetDescendants() do
		if desc:IsA("Motor6D") or desc:IsA("AnimationConstraint") then
			for _, jName in names do
				if desc.Name == jName then
					return wrapJoint(desc)
				end
			end
		end
	end
	return nil
end

local function findRootJoint(char: Model): RigJoint?
	return findNamedJoint(char, { "Root", "RootJoint" }, { "LowerTorso", "HumanoidRootPart" })
end

local function findNeckJoint(char: Model): RigJoint?
	return findNamedJoint(char, { "Neck" }, { "Head", "Torso" })
end

local function findWaistJoint(char: Model): RigJoint?
	return findNamedJoint(char, { "Waist" }, { "UpperTorso" })
end

local function findRightShoulder(char: Model): RigJoint?
	return findNamedJoint(char, { "RightShoulder", "Right Shoulder" }, { "RightUpperArm", "Torso" })
end

local function findLeftShoulder(char: Model): RigJoint?
	return findNamedJoint(char, { "LeftShoulder", "Left Shoulder" }, { "LeftUpperArm", "Torso" })
end

local function findRightElbow(char: Model): RigJoint?
	return findNamedJoint(char, { "RightElbow" }, { "RightLowerArm" })
end

local function findLeftElbow(char: Model): RigJoint?
	return findNamedJoint(char, { "LeftElbow" }, { "LeftLowerArm" })
end

local function setWeaponHolstered(char: Model, holstered: boolean)
	local weaponModel = char:FindFirstChild("BoomWeapon")
	if not weaponModel then
		return
	end
	if weaponModel:GetAttribute("Holstered") == holstered then
		return
	end
	weaponModel:SetAttribute("Holstered", holstered)
	for _, desc in weaponModel:GetDescendants() do
		if desc:IsA("BasePart") then
			local orig = desc:GetAttribute("OrigTransparency")
			if orig == nil then
				orig = desc.Transparency
				desc:SetAttribute("OrigTransparency", orig)
			end
			desc.Transparency = if holstered then 1 else (orig :: number)
		end
	end
end

-- Distinct expressive weapon-holding arm poses via Transform, compensated for belly-crawl torso pitch!
-- (Never mutates RigAttachment / WrapDeformer!)
local function applyWeaponArmPose(p: Player, char: Model, state: WormAnimState)
	if state.weaponHolstered then
		return
	end
	local weaponModel = char:FindFirstChild("BoomWeapon")
	local wName = (weaponModel and weaponModel:GetAttribute("WeaponName")) or (p:GetAttribute("Weapon")) or "Bazooka"

	-- Compensate for belly-down torso pitch so arms point in exact 2.5D world-space angles!
	local torsoPitch = state.torsoPitchRad
	local elevRad = if p == player then math.atan2(aimDir.Y, math.max(0.15, math.abs(aimDir.X))) else math.rad(15)
	elevRad = math.clamp(elevRad, math.rad(-35), math.rad(82))
	local function worldArmPitch(elevAngle: number): number
		return (math.pi * 0.5) + elevAngle - torsoPitch
	end

	local isLocalCharging = (p == player and isCharging)
	local chargeAmt = if isLocalCharging then chargePower else 0
	local swingRem = (batSwingTimers[p.UserId] or 0) - os.clock()
	local isSwinging = swingRem > 0
	local throwRem = (grenadeThrowTimers[p.UserId] or 0) - os.clock()
	local isThrowing = throwRem > 0

	local rShoulderRot = CFrame.new()
	local lShoulderRot = CFrame.new()
	local rElbowRot = CFrame.new()
	local lElbowRot = CFrame.new()
	local waistRot = CFrame.new()

	if wName == "Bazooka" then
		-- Both arms point straight along aimDir to shoulder-mount & brace the Bazooka!
		local rearP = worldArmPitch(elevRad - math.rad(12))
		local frontP = worldArmPitch(elevRad + math.rad(6))
		rShoulderRot = CFrame.Angles(rearP, 0, math.rad(-22))
		lShoulderRot = CFrame.Angles(frontP, 0, math.rad(28))
		rElbowRot = CFrame.Angles(math.rad(42), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(22), 0, 0)
	elseif wName == "Grenade" then
		-- Camera-facing arm holds Grenade HIGH above/behind head; whips forward on throw!
		local facingRight = if p == player then (facingDir >= 0) else true
		local throwElev = math.rad(118 + chargeAmt * 36)
		local throwElbow = math.rad(54 + chargeAmt * 18)
		if isThrowing then
			local t = 1 - math.clamp(throwRem / 0.28, 0, 1)
			throwElev = math.rad(145 - math.sin(t * math.pi) * 135)
			throwElbow = math.rad(16)
		end
		local throwPitch = worldArmPitch(throwElev)
		local aimOffPitch = worldArmPitch(math.clamp(elevRad, math.rad(-10), math.rad(55)))
		if facingRight then
			rShoulderRot = CFrame.Angles(throwPitch, 0, math.rad(-14))
			rElbowRot = CFrame.Angles(throwElbow, 0, 0)
			lShoulderRot = CFrame.Angles(aimOffPitch, 0, math.rad(18))
			lElbowRot = CFrame.Angles(math.rad(18), 0, 0)
		else
			lShoulderRot = CFrame.Angles(throwPitch, 0, math.rad(14))
			lElbowRot = CFrame.Angles(throwElbow, 0, 0)
			rShoulderRot = CFrame.Angles(aimOffPitch, 0, math.rad(-18))
			rElbowRot = CFrame.Angles(math.rad(18), 0, 0)
		end
	elseif wName == "Grapple" then
		-- Reach arm forward pointing launcher straight along aim/hook line
		local pA = worldArmPitch(elevRad)
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(-14))
		lShoulderRot = CFrame.Angles(pA - math.rad(8), 0, math.rad(16))
		rElbowRot = CFrame.Angles(math.rad(18), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(28), 0, 0)
	elseif wName == "JetBooster" then
		-- Swept-back superhero flight pose while boosting!
		local pA = worldArmPitch(if jetActivePlayers[p.UserId] then math.rad(-42) else math.rad(-15))
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(18))
		lShoulderRot = CFrame.Angles(pA, 0, math.rad(-18))
		rElbowRot = CFrame.Angles(math.rad(24), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(24), 0, 0)
	elseif wName == "WarpPad" then
		-- Holding teleport remote out front at chest height
		local pA = worldArmPitch(math.rad(12))
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(-18))
		lShoulderRot = CFrame.Angles(pA - math.rad(12), 0, math.rad(18))
		rElbowRot = CFrame.Angles(math.rad(48), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(38), 0, 0)
	elseif wName == "Bat" then
		-- Synchronized 4-beat realistic baseball swing: coil waist -> whip arms across -> MLB follow-through!
		local sw = sampleBatSwing(p.UserId)
		local sign = if p == player then (if facingDir >= 0 then 1 else -1) else 1
		local breathe = if not sw.active then math.sin(os.clock() * 3.0) * 3 else 0
		local armP = worldArmPitch(math.rad(sw.armElevDeg + breathe))
		local elb = math.rad(sw.elbowDeg)
		local sideShift = math.rad(sw.waistDeg * 0.45)
		rShoulderRot = CFrame.Angles(armP, 0, math.rad(-26) + sideShift)
		lShoulderRot = CFrame.Angles(armP - math.rad(6), 0, math.rad(26) + sideShift)
		rElbowRot = CFrame.Angles(elb, 0, 0)
		lElbowRot = CFrame.Angles(elb + math.rad(4), 0, 0)
		waistRot = CFrame.Angles(0, -sign * math.rad(sw.waistDeg), 0)
	end

	local function setTransform(j: RigJoint?, rot: CFrame)
		if not j or not j.inst or not j.inst.Parent then
			return
		end
		if j.kind == "Motor6D" then
			(j.inst :: Motor6D).Transform = rot
		elseif j.kind == "AnimationConstraint" then
			(j.inst :: AnimationConstraint).Transform = rot
		end
	end

	setTransform(state.rightShoulder, rShoulderRot)
	setTransform(state.leftShoulder, lShoulderRot)
	setTransform(state.rightElbow, rElbowRot)
	setTransform(state.leftElbow, lElbowRot)
	if state.waist then
		setTransform(state.waist, waistRot)
	end
end

-- Apply limb Transforms right after Animator updates (safe for R15 AnimationConstraint + layered clothing!)
RunService.PreSimulation:Connect(function()
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("GameState") ~= "Match" then
			continue
		end
		local char = p.Character
		local state = char and wormStates[char]
		if char and state then
			applyWeaponArmPose(p, char, state)
		end
	end
end)

local function clearWormState(char: Model)
	local p = Players:GetPlayerFromCharacter(char)
	if p then
		local hk = grappleHooks[p.UserId]
		if hk then
			hk.rope:Destroy()
			hk.claw:Destroy()
			grappleHooks[p.UserId] = nil
		end
		jetActivePlayers[p.UserId] = nil
		if p == player then
			jetActive = false
			jetFuel = Config.JETBOOSTER.MAX_FUEL
		end
	end
	local st = wormStates[char]
	if st then
		if st.shadow then
			st.shadow:Destroy()
		end
		wormStates[char] = nil
	end
end

-- Character-scoped cleanup (per roblox-characters skill)
for _, p in Players:GetPlayers() do
	p.CharacterRemoving:Connect(clearWormState)
end
Players.PlayerAdded:Connect(function(p)
	p.CharacterRemoving:Connect(clearWormState)
end)

local function updateWormMovementAndShadows(dt: number)
	local mv = Config.MOVEMENT
	local idlePitchRad = math.rad(mv.IDLE_PITCH_DEG)
	local ampPitchRad = math.rad(mv.CRAWL_PITCH_AMP_DEG)
	local headLiftRad = math.rad(mv.HEAD_LIFT_DEG)

	for _, p in Players:GetPlayers() do
		local char = p.Character
		if not char or not char.Parent then
			continue
		end
		if p:GetAttribute("GameState") ~= "Match" then
			local existing = wormStates[char]
			if existing then
				if existing.root then setJointCF(existing.root, existing.root.baseCF) end
				if existing.neck then setJointCF(existing.neck, existing.neck.baseCF) end
				clearWormState(char)
			end
			continue
		end
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not hrp or humanoid.Health <= 0 then
			continue
		end

		local state = wormStates[char]
		if not state then
			local shadow = makeFXPart(fxFolder, Vector3.new(0.18, 4.4, 2.8), Color3.fromRGB(16, 22, 18), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, 0.58)
			state = {
				phase = 0,
				root = findRootJoint(char),
				neck = findNeckJoint(char),
				waist = findWaistJoint(char),
				rightShoulder = findRightShoulder(char),
				leftShoulder = findLeftShoulder(char),
				rightElbow = findRightElbow(char),
				leftElbow = findLeftElbow(char),
				shadow = shadow,
				airTime = 0,
				torsoPitchRad = -idlePitchRad,
				weaponHolstered = false,
			}
			wormStates[char] = state
			if p == player then
				task.delay(1.0, function()
					if char.Parent and hrp.Parent then
						local wp = char:FindFirstChild("BoomWeapon")
						local head = char:FindFirstChild("Head") :: BasePart?
						local rHand = char:FindFirstChild("RightHand") :: BasePart?
						local rSh = state.rightShoulder
						local rShInfo = if rSh then (rSh.kind .. (if rSh.kind == "AnimationConstraint" then ":kin=" .. tostring((rSh.inst :: AnimationConstraint).IsKinematic) else "")) else "nil"
						print(string.format("[BoomSquad] 1s Check: hrp=%s head=%s rHand=%s rSh=%s wp=%s pitch=%.0f",
							tostring(hrp.Position),
							head and tostring(head.Position) or "nil",
							rHand and tostring(rHand.Position) or "nil",
							rShInfo,
							wp and tostring(#wp:GetChildren()) or "nil",
							math.deg(state.torsoPitchRad)
						))
					end
				end)
			end
		else
			if not state.root then state.root = findRootJoint(char) end
			if not state.neck then state.neck = findNeckJoint(char) end
			if not state.waist then state.waist = findWaistJoint(char) end
			if not state.rightShoulder then state.rightShoulder = findRightShoulder(char) end
			if not state.leftShoulder then state.leftShoulder = findLeftShoulder(char) end
			if not state.rightElbow then state.rightElbow = findRightElbow(char) end
			if not state.leftElbow then state.leftElbow = findLeftElbow(char) end
		end

		-- Soft contact drop shadow directly beneath every Avatar (readability during jumps!)
		if state.shadow then
			local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -45, 0), terrainRayParams)
			if hit then
				local dist = math.clamp(hrp.Position.Y - hit.Position.Y, 0, 35)
				local shrink = math.clamp(1 - dist / 40, 0.35, 1)
				state.shadow.CFrame = CFrame.new(hit.Position.X, hit.Position.Y + 0.14, Config.PLANE_Z) * CFrame.Angles(0, 0, math.rad(90))
				state.shadow.Size = Vector3.new(0.14, 4.6 * shrink, 2.8 * shrink)
				state.shadow.Transparency = math.clamp(0.54 + dist * 0.012, 0.54, 0.92)
			else
				state.shadow.Transparency = 1
			end
		end

		local moveMag = humanoid.MoveDirection.Magnitude
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		if grounded then
			state.airTime = 0
		else
			state.airTime += dt
		end

		if p == player then
			if not isJumpCharging then
				if humanoid.MoveDirection.X > 0.1 then
					facingDir = 1
				elseif humanoid.MoveDirection.X < -0.1 then
					facingDir = -1
				elseif moveMag < 0.05 then
					-- Flip cleanly to face crosshair side when standing still
					if aimDir.X > 0.2 then
						facingDir = 1
					elseif aimDir.X < -0.2 then
						facingDir = -1
					end
				end
			end

			-- Strict 2.5D instant flip: never spin in 3D toward/away from camera!
			local desiredYaw = if facingDir >= 0 then -math.pi * 0.5 else math.pi * 0.5
			local pos = hrp.Position
			hrp.CFrame = CFrame.new(pos.X, pos.Y, Config.PLANE_Z) * CFrame.Angles(0, desiredYaw, 0)
		end

		local localJumpCharging = (p == player and isJumpCharging)
		local isCrawling = (not localJumpCharging) and moveMag > 0.1 and state.airTime < 0.35
		local isAirborne = (state.airTime > 0.35) or (p == player and leapActive and state.airTime > 0.12)
		local isActiveAttack = (p == player and isCharging)
			or ((batSwingTimers[p.UserId] or 0) > os.clock())
			or ((grenadeThrowTimers[p.UserId] or 0) > os.clock())
			or (grappleHooks[p.UserId] ~= nil)
			or (jetActivePlayers[p.UserId] == true)
		local shouldHolster = (not isActiveAttack) and (isCrawling or localJumpCharging or isAirborne)
		state.weaponHolstered = shouldHolster
		setWeaponHolstered(char, shouldHolster)

		if localJumpCharging then
			state.phase = 0
			humanoid.WalkSpeed = 0
			local v = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
			if state.root then
				local shiver = math.sin(os.clock() * 48) * 0.08 * jumpCharge
				local yOff = mv.BELLY_Y_OFFSET - 0.16 + jumpCharge * 0.34
				local pitch = -math.rad(mv.IDLE_PITCH_DEG + 8 + jumpCharge * 8)
				state.torsoPitchRad = pitch
				local targetCF = CFrame.new(shiver, yOff, 0.25 * jumpCharge) * CFrame.Angles(pitch, 0, 0) * state.root.baseCF
				setJointCF(state.root, getJointCF(state.root):Lerp(targetCF, math.clamp(dt * 18, 0, 1)))
			end
			if state.neck then
				setJointCF(state.neck, getJointCF(state.neck):Lerp(CFrame.Angles(headLiftRad + math.rad(12 * jumpCharge), 0, 0) * state.neck.baseCF, math.clamp(dt * 16, 0, 1)))
			end
		elseif isCrawling then
			state.phase = (state.phase + dt * mv.CYCLE_HZ * math.pi * 2) % (math.pi * 2)
			local s = math.sin(state.phase)
			local arch = (s + 1) * 0.5
			if p == player then
				humanoid.WalkSpeed = mv.COIL_SPEED + (mv.SURGE_SPEED - mv.COIL_SPEED) * ((1 - arch) ^ 1.25)
			end
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if animator then
				for _, track in animator:GetPlayingAnimationTracks() do
					local name = string.lower(track.Name)
					if string.find(name, "walk") or string.find(name, "run") then
						track:AdjustSpeed(mv.SQUISH_ANIM_SPEED)
					end
				end
			end
			if state.root then
				local yOff = mv.BELLY_Y_OFFSET + arch * mv.ARCH_Y_AMP
				local zScoot = -s * 0.38
				local pitch = -(idlePitchRad + s * ampPitchRad)
				state.torsoPitchRad = pitch
				setJointCF(state.root, getJointCF(state.root):Lerp(CFrame.new(0, yOff, zScoot) * CFrame.Angles(pitch, 0, 0) * state.root.baseCF, math.clamp(dt * 18, 0, 1)))
			end
			if state.neck then
				setJointCF(state.neck, getJointCF(state.neck):Lerp(CFrame.Angles(headLiftRad + math.rad(s * 10), 0, 0) * state.neck.baseCF, math.clamp(dt * 14, 0, 1)))
			end
		else
			state.phase = 0
			if p == player then
				humanoid.WalkSpeed = mv.BASE_WALK_SPEED
			end
			local airborne = isAirborne
			if state.root then
				local targetPitch = if airborne then -math.rad(32) else -idlePitchRad
				state.torsoPitchRad = targetPitch
				local targetY = if airborne then -0.5 else mv.BELLY_Y_OFFSET
				setJointCF(state.root, getJointCF(state.root):Lerp(CFrame.new(0, targetY, 0) * CFrame.Angles(targetPitch, 0, 0) * state.root.baseCF, math.clamp(dt * 10, 0, 1)))
			end
			if state.neck then
				local targetLift = if airborne then math.rad(20) else headLiftRad
				setJointCF(state.neck, getJointCF(state.neck):Lerp(CFrame.Angles(targetLift, 0, 0) * state.neck.baseCF, math.clamp(dt * 10, 0, 1)))
			end
		end
	end

	for char in wormStates do
		if not char.Parent then
			clearWormState(char)
		end
	end
end

-- ==========================================================
-- Main Render Loop (auto-switches between 3D Lobby & 2.5D Match!)
-- ==========================================================
local wasInMatch = false
RunService.RenderStepped:Connect(function(dt)
	updateWormMovementAndShadows(dt)

	local inMatch = isInMatch()
	screenGui.Enabled = inMatch
	if not inMatch then
		crosshairGui.Enabled = false
		if arsenalOpen then
			setArsenalOpen(false)
		end
		if wasInMatch then
			wasInMatch = false
			releaseLocalGrapple(false)
			setLocalJetActive(false)
			isCharging = false
			isJumpCharging = false
			leapActive = false
			for _, dot in jumpDots do dot.Transparency = 1 end
			for _, seg in chargeSegs do seg.Transparency = 1 end
			barBg.Visible = false
			chargeLabel.Text = ""
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
			local c = player.Character
			local hum = c and c:FindFirstChildOfClass("Humanoid")
			if hum then
				camera.CameraSubject = hum
			end
		end
		if camera.CameraType ~= Enum.CameraType.Custom then
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
		end
		return
	end
	wasInMatch = true

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Config.CAMERA_FOV

	local now = os.clock()
	local wind = ReplicatedStorage:GetAttribute("Wind") or 0

	-- Parallax clouds & gentle waterline foam shimmer (per game-visuals)
	local backdrop = workspace:FindFirstChild("WormsBackdrop")
	if backdrop then
		local baseDrift = if math.abs(wind) > 0.2 then wind * 0.45 else 2.2
		for _, child in backdrop:GetChildren() do
			if child.Name == "Cloud" and child:IsA("Model") then
				local factor = child:GetAttribute("DriftFactor") or 1
				local p = child:GetPivot()
				local nx = p.Position.X + baseDrift * factor * dt
				if nx > 215 then nx = -215 elseif nx < -215 then nx = 215 end
				child:PivotTo(CFrame.new(nx, p.Position.Y, p.Position.Z))
			elseif child.Name == "FoamWave" and child:IsA("BasePart") then
				child.Position = Vector3.new(0, Config.WATER_TOP_Y + 0.2 + math.sin(now * 2.2) * 0.16, child.Position.Z)
			end
		end
	end

	for _, sp in windSpecks do
		local p = sp.Position
		local nx = p.X + wind * 1.4 * dt
		if nx > 125 then nx = -125 elseif nx < -125 then nx = 125 end
		sp.Position = Vector3.new(nx, p.Y, p.Z)
		sp.Transparency = if math.abs(wind) > 0.8 then 0.52 else 0.92
		sp.Size = Vector3.new(math.clamp(math.abs(wind) * 0.22, 0.8, 3.6), 0.14, 0.14)
	end

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	local desiredFocus = camFocus
	local desiredZ = targetCamZ
	if trackedProjectile and trackedProjectile.Parent and trackedProjectile.PrimaryPart then
		local rp = trackedProjectile.PrimaryPart.Position
		desiredFocus = Vector3.new(rp.X, math.max(rp.Y, -8), Config.PLANE_Z)
		desiredZ = math.clamp(targetCamZ * 0.92, Config.CAMERA_MIN_Z + 12, 132)
	elseif holdPos and now < holdUntil then
		desiredFocus = Vector3.new(holdPos.X, math.max(holdPos.Y, -8), Config.PLANE_Z)
	elseif hrp then
		desiredFocus = Vector3.new(hrp.Position.X, math.max(hrp.Position.Y, -8) + Config.CAMERA_OFFSET_Y, Config.PLANE_Z)
	end

	camFocus = camFocus:Lerp(desiredFocus, math.clamp(dt * (if trackedProjectile then 7.5 else 4.5), 0, 1))
	zoomPunch = math.max(0, zoomPunch - dt * 18)
	currentCamZ = currentCamZ + ((desiredZ - zoomPunch) - currentCamZ) * math.clamp(dt * 4.5, 0, 1)

	if hrp and char then
		if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
			updateAimFromScreenPos(UserInputService:GetMouseLocation(), hrp.Position)
		end
		applyLocalWeaponAim(char, hrp)
		if now - lastAimSend > 0.1 then
			lastAimSend = now
			aimUpdateRemote:FireServer(aimDir)
		end

		if isJumpCharging then
			jumpCharge = math.min(1, jumpCharge + Config.JUMP_CHARGE.CHARGE_RATE * dt)
			barBg.Visible = true
			barFill.Size = UDim2.fromScale(jumpCharge, 1)
			barFill.BackgroundColor3 = UITheme.Colors.AccentMint:Lerp(UITheme.Colors.AccentLime, jumpCharge)
			chargeLabel.Text = string.format("แรงโดด %d%%", math.floor(jumpCharge * 100 + 0.5))

			local jcfg = Config.JUMP_CHARGE
			local power = math.clamp(jumpCharge, jcfg.MIN_POWER, 1)
			local vx = facingDir * (jcfg.MIN_VX + (jcfg.MAX_VX - jcfg.MIN_VX) * power)
			local vy = jcfg.MIN_VY + (jcfg.MAX_VY - jcfg.MIN_VY) * power
			local g = workspace.Gravity
			local prevPt = hrp.Position
			local hitGround = false
			for i, dot in jumpDots do
				if hitGround then
					dot.Transparency = 1
				else
					local t = i * jcfg.PREVIEW_STEP
					local pt = Vector3.new(hrp.Position.X + vx * t, hrp.Position.Y + vy * t - 0.5 * g * t * t, Config.PLANE_Z)
					local segHit = workspace:Raycast(prevPt, pt - prevPt, terrainRayParams)
					if segHit then
						dot.Position = Vector3.new(segHit.Position.X, segHit.Position.Y + 0.6, Config.PLANE_Z + 1.2)
						dot.Transparency = 0.05
						hitGround = true
					else
						dot.Position = Vector3.new(pt.X, pt.Y, Config.PLANE_Z + 1.2)
						dot.Transparency = math.clamp(0.1 + i * 0.06, 0.1, 0.78)
					end
					prevPt = pt
				end
			end
		else
			for _, dot in jumpDots do
				dot.Transparency = 1
			end
			if isCharging then
				local rate = if currentWeapon == "Grenade" then Config.GRENADE.CHARGE_RATE else Config.BAZOOKA.CHARGE_RATE
				chargePower = math.min(1, chargePower + rate * dt)
				barBg.Visible = true
				barFill.Size = UDim2.fromScale(chargePower, 1)
				barFill.BackgroundColor3 = Color3.fromRGB(255, math.floor(220 - chargePower * 165), 40)
				chargeLabel.Text = string.format("แรง%s %d%%", if currentWeapon == "Grenade" then "โยน" else "ยิง", math.floor(chargePower * 100 + 0.5))
			end
		end

		local shoulderPos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z + 1.5)
		local aimAngle = math.atan2(aimDir.Y, aimDir.X)

		-- Render taut Grapple ropes for all active hooks
		for uid, hk in grappleHooks do
			local gp = Players:GetPlayerByUserId(uid)
			local gHrp = gp and gp.Character and gp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if gHrp then
				local pA = Vector3.new(gHrp.Position.X, gHrp.Position.Y + 0.55, Config.PLANE_Z + 1.0)
				local pB = Vector3.new(hk.pos.X, hk.pos.Y, Config.PLANE_Z + 1.0)
				local seg = pB - pA
				local dist = math.max(0.2, seg.Magnitude)
				hk.rope.Size = Vector3.new(0.24, 0.24, dist)
				hk.rope.CFrame = CFrame.lookAt((pA + pB) * 0.5, pB)
				hk.claw.Position = pB
			end
		end

		-- JetBooster flame & smoke trail for all boosting players
		jetFxAccum += dt
		if jetFxAccum > 0.055 then
			jetFxAccum = 0
			for uid in jetActivePlayers do
				local jp = Players:GetPlayerByUserId(uid)
				local jHrp = jp and jp.Character and jp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if jHrp then
					local exhaust = jHrp.Position + Vector3.new(0, -0.8, 0.2)
					local flame = makeFXPart(fxFolder, Vector3.new(0.85, 1.35, 0.85), Color3.fromRGB(255, 168, 48), Enum.Material.Neon, Enum.PartType.Ball, 0.1)
					flame.Position = exhaust
					TweenService:Create(flame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Position = exhaust + Vector3.new((math.random() - 0.5) * 1.4, -3.6, 0),
						Size = Vector3.new(1.8, 1.8, 1.8),
						Color = Color3.fromRGB(228, 72, 36),
						Transparency = 1,
					}):Play()
					task.delay(0.24, function() flame:Destroy() end)
				end
			end
		end

		-- Crosshair (crisp hollow see-through BillboardGui adapting to every weapon & gadget!)
		local isBat = (currentWeapon == "Bat")
		local isGrapple = (currentWeapon == "Grapple")
		local isJet = (currentWeapon == "JetBooster")
		local isWarp = (currentWeapon == "WarpPad")
		local crosshairDist = if isBat then Config.BAT.RANGE else Config.BAZOOKA.AIM_CROSSHAIR_DIST
		local chPos = if isBat
			then Vector3.new(hrp.Position.X, hrp.Position.Y, Config.PLANE_Z + 1.5) + Vector3.new(aimDir.X, math.max(-0.2, aimDir.Y), 0).Unit * crosshairDist
			else shoulderPos + Vector3.new(aimDir.X, aimDir.Y, 0) * crosshairDist
		local ringColor = if currentWeapon == "Grenade"
			then Color3.fromRGB(48, 178, 66)
			elseif isBat then UITheme.WeaponsMeta.Bat.Color
			elseif isGrapple then UITheme.WeaponsMeta.Grapple.Color
			elseif isJet then UITheme.WeaponsMeta.JetBooster.Color
			elseif isWarp then UITheme.WeaponsMeta.WarpPad.Color
			else Color3.fromRGB(220, 42, 38)

		if isGrapple then
			local hit = workspace:Raycast(Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z), Vector3.new(aimDir.X, aimDir.Y, 0) * Config.GRAPPLE.MAX_RANGE, terrainRayParams)
			if hit then
				chPos = Vector3.new(hit.Position.X, hit.Position.Y, Config.PLANE_Z + 1.5)
				ringColor = Color3.fromRGB(72, 240, 198)
			else
				chPos = shoulderPos + Vector3.new(aimDir.X, aimDir.Y, 0) * 18
				ringColor = Color3.fromRGB(210, 72, 72)
			end
		elseif isWarp then
			chPos = Vector3.new(mouseWorldPos.X, mouseWorldPos.Y, Config.PLANE_Z + 1.5)
			if now - lastWarpCheckTime > 0.08 or (mouseWorldPos - lastWarpCheckPos).Magnitude > 1.5 then
				lastWarpCheckPos = mouseWorldPos
				lastWarpCheckTime = now
				lastWarpClear = isLocalWarpSpotClear(mouseWorldPos)
			end
			ringColor = if lastWarpClear then Color3.fromRGB(178, 128, 255) else Color3.fromRGB(240, 62, 62)
		end

		-- JetBooster fuel gauge or brief gadget notice
		if not isJumpCharging and not isCharging then
			if now < localWarpNoticeUntil then
				chargeLabel.TextColor3 = UITheme.Colors.AccentGold
				chargeLabel.Text = localWarpNotice
			elseif isJet or jetFuel < Config.JETBOOSTER.MAX_FUEL - 0.05 then
				local pct = math.clamp(jetFuel / Config.JETBOOSTER.MAX_FUEL, 0, 1)
				barBg.Visible = true
				barFill.Size = UDim2.fromScale(pct, 1)
				barFill.BackgroundColor3 = UITheme.Colors.AccentBlue:Lerp(Color3.fromRGB(255, 88, 62), 1 - pct)
				chargeLabel.TextColor3 = UITheme.Colors.TextPrimary
				chargeLabel.Text = string.format("เชื้อเพลิง %d%%", math.floor(pct * 100 + 0.5))
			elseif grappleHooks[player.UserId] then
				chargeLabel.TextColor3 = UITheme.WeaponsMeta.Grapple.Color
				chargeLabel.Text = "A/D แกว่ง · W/S ดึง-ผ่อน · Space ดีด · คลิกขวา ปล่อย"
				barBg.Visible = false
			elseif barBg.Visible then
				barBg.Visible = false
				chargeLabel.Text = ""
			end
		end

		crosshairGui.Enabled = not isJet
		crosshairAnchor.Position = chPos
		chOuterStroke.Color = ringColor
		chCenterDot.BackgroundColor3 = ringColor
		for _, tk in chTicks do
			tk.BackgroundColor3 = ringColor
		end
		chTickGroup.Rotation = (now * 55) % 360

		-- Power charge wedge capped strictly before crosshair (3.8 .. crosshairDist - 2.4)
		for i, seg in chargeSegs do
			local threshold = i / NUM_SEGS
			if isCharging and not isBat and chargePower >= threshold - (1 / NUM_SEGS) then
				local d = 3.8 + (i / NUM_SEGS) * (crosshairDist - 6.2)
				seg.CFrame = CFrame.new(shoulderPos + Vector3.new(aimDir.X, aimDir.Y, 0.2) * d) * CFrame.Angles(0, 0, aimAngle)
				seg.Transparency = 0.05
			else
				seg.Transparency = 1
			end
		end
	end

	-- Trauma-based decaying screen shake using summed sines + roll (per game-feel skill!)
	local shakeOffset = Vector3.zero
	local shakeRoll = 0
	if trauma > 0.001 then
		trauma = math.max(0, trauma - Config.FEEDBACK.SHAKE_DECAY * dt)
		local shake = trauma * trauma
		shakeTime += dt * 32
		local maxOff = Config.FEEDBACK.MAX_OFFSET
		shakeOffset = Vector3.new(
			math.sin(shakeTime * 1.7) * maxOff * shake,
			math.sin(shakeTime * 2.3) * maxOff * shake,
			0
		)
		shakeRoll = math.rad(Config.FEEDBACK.MAX_ROLL_DEG) * shake * math.sin(shakeTime * 1.1)
	end

	local camPos = Vector3.new(camFocus.X, camFocus.Y, Config.PLANE_Z + currentCamZ) + shakeOffset
	camera.CFrame = CFrame.lookAt(camPos, camFocus + shakeOffset) * CFrame.Angles(0, 0, shakeRoll)
end)
