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
local batSwingTimers: { [number]: number } = {} -- userId -> os.clock() end time of swing whip animation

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
weaponBar.Size = UDim2.fromOffset(424, 54)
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
weaponList.Padding = UDim.new(0, 8)
weaponList.Parent = weaponBar

local hintBg = Instance.new("Frame")
hintBg.Name = "KeyHintsPill"
hintBg.AnchorPoint = Vector2.new(0.5, 1)
hintBg.Position = UDim2.fromScale(0.5, 1)
hintBg.Size = UDim2.fromOffset(556, 26)
hintBg.BackgroundColor3 = UITheme.Colors.Surface
hintBg.BackgroundTransparency = 0.25
hintBg.Parent = bottomDock
UITheme.addCorner(hintBg, UITheme.Radii.Small)

local hintLabel = Instance.new("TextLabel")
hintLabel.Name = "KeyHints"
hintLabel.Size = UDim2.fromScale(1, 1)
hintLabel.BackgroundTransparency = 1
hintLabel.Font = UITheme.Fonts.Body
hintLabel.TextSize = 16
hintLabel.TextColor3 = UITheme.Colors.TextPrimary
hintLabel.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
hintLabel.TextStrokeTransparency = 0.25
hintLabel.Text = "A/D คลาน · Space ค้างโดด · 1/2/3 อาวุธ · Scroll ซูม · คลิกค้างยิง"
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

local function refreshWeaponUI()
	local meta = UITheme.WeaponsMeta[currentWeapon]
	if meta then
		fireBtn.Text = meta.Short
		fireBtn.BackgroundColor3 = meta.Color
	end
	for _, wName in Config.WEAPONS do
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
end

local function selectWeapon(wName: string)
	if currentWeapon == wName or not UITheme.WeaponsMeta[wName] then
		return
	end
	currentWeapon = wName
	isCharging = false
	chargePower = 0
	barBg.Visible = false
	chargeLabel.Text = ""
	addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.4)
	selectWeaponRemote:FireServer(wName)
	refreshWeaponUI()
end

for _, wName in Config.WEAPONS do
	local wm = UITheme.WeaponsMeta[wName]
	local btn = Instance.new("TextButton")
	btn.Name = wName .. "Btn"
	btn.Size = UDim2.fromOffset(130, 44)
	btn.BackgroundColor3 = UITheme.Colors.SurfaceElevated
	btn.Font = UITheme.Fonts.Body
	btn.TextSize = 19
	btn.TextColor3 = UITheme.Colors.TextPrimary
	btn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	btn.TextStrokeTransparency = 0.2
	btn.Text = string.format("[%s] %s", wm.Key, wm.Label)
	btn.AutoButtonColor = false
	btn.Parent = weaponBar
	UITheme.addCorner(btn, UITheme.Radii.Small)
	UITheme.addStroke(btn, UITheme.Colors.Stroke, 1.5, 0.72)
	btn.Activated:Connect(function()
		selectWeapon(wName)
	end)
	weaponButtons[wName] = btn
end
refreshWeaponUI()

-- Responsive composition + PreferredInput awareness (per roblox-ui skill!)
local function applyResponsiveLayout()
	local narrow = hudRoot.AbsoluteSize.X < UITheme.Breakpoints.NarrowWidth
	titleBadge.Visible = not narrow
	windWidget.Size = if narrow then UDim2.fromOffset(200, 50) else UDim2.fromOffset(248, 54)
	weaponBar.Size = if narrow then UDim2.fromOffset(338, 48) else UDim2.fromOffset(424, 54)
	for _, wName in Config.WEAPONS do
		local btn = weaponButtons[wName]
		if btn then
			btn.Size = if narrow then UDim2.fromOffset(102, 38) else UDim2.fromOffset(130, 44)
			btn.TextSize = if narrow then 16 else 19
		end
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
crosshairGui.Size = UDim2.fromOffset(42, 42)
crosshairGui.AlwaysOnTop = true
crosshairGui.LightInfluence = 0
crosshairGui.Parent = crosshairAnchor

local chContainer = Instance.new("Frame")
chContainer.AnchorPoint = Vector2.new(0.5, 0.5)
chContainer.Position = UDim2.fromScale(0.5, 0.5)
chContainer.Size = UDim2.fromOffset(30, 30)
chContainer.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
chContainer.BorderSizePixel = 0
chContainer.Parent = crosshairGui
UITheme.addCorner(chContainer, UITheme.Radii.Pill)
UITheme.addStroke(chContainer, Color3.fromRGB(20, 24, 30), 2.2, 0.1)

local chOuterRing = Instance.new("Frame")
chOuterRing.AnchorPoint = Vector2.new(0.5, 0.5)
chOuterRing.Position = UDim2.fromScale(0.5, 0.5)
chOuterRing.Size = UDim2.fromOffset(22, 22)
chOuterRing.BackgroundColor3 = Color3.fromRGB(218, 38, 36)
chOuterRing.BorderSizePixel = 0
chOuterRing.Parent = chContainer
UITheme.addCorner(chOuterRing, UITheme.Radii.Pill)

local chInnerWhite = Instance.new("Frame")
chInnerWhite.AnchorPoint = Vector2.new(0.5, 0.5)
chInnerWhite.Position = UDim2.fromScale(0.5, 0.5)
chInnerWhite.Size = UDim2.fromOffset(12, 12)
chInnerWhite.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
chInnerWhite.BorderSizePixel = 0
chInnerWhite.Parent = chOuterRing
UITheme.addCorner(chInnerWhite, UITheme.Radii.Pill)

local chCenterDot = Instance.new("Frame")
chCenterDot.AnchorPoint = Vector2.new(0.5, 0.5)
chCenterDot.Position = UDim2.fromScale(0.5, 0.5)
chCenterDot.Size = UDim2.fromOffset(6, 6)
chCenterDot.BackgroundColor3 = Color3.fromRGB(218, 38, 36)
chCenterDot.BorderSizePixel = 0
chCenterDot.Parent = chInnerWhite
UITheme.addCorner(chCenterDot, UITheme.Radii.Pill)

local chTickGroup = Instance.new("Frame")
chTickGroup.AnchorPoint = Vector2.new(0.5, 0.5)
chTickGroup.Position = UDim2.fromScale(0.5, 0.5)
chTickGroup.Size = UDim2.fromOffset(42, 42)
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
	tk.BackgroundColor3 = Color3.fromRGB(218, 38, 36)
	tk.BorderSizePixel = 0
	tk.Parent = chTickGroup
	UITheme.addStroke(tk, Color3.fromRGB(20, 24, 30), 1.2, 0.25)
	table.insert(chTicks, tk)
end

-- Matte short aim dots (strictly capped BEFORE the crosshair edge!)
local NUM_AIM_DOTS = 4
local shortDots = {}
for i = 1, NUM_AIM_DOTS do
	local sz = math.max(0.42, 0.68 - i * 0.06)
	table.insert(shortDots, makeFXPart(fxFolder, Vector3.new(sz, sz, sz), Color3.fromRGB(245, 240, 200), Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.15))
end

local jumpDots = {}
for i = 1, Config.JUMP_CHARGE.PREVIEW_DOTS do
	local sz = math.max(0.42, 0.82 - i * 0.04)
	local col = Color3.fromRGB(34, 198, 146):Lerp(Color3.fromRGB(92, 224, 210), i / Config.JUMP_CHARGE.PREVIEW_DOTS)
	table.insert(jumpDots, makeFXPart(fxFolder, Vector3.new(sz, sz, sz), col, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 1))
end

local batArcIndicator = makeFXPart(fxFolder, Vector3.new(Config.BAT.RANGE, 0.5, 0.5), UITheme.Colors.AccentGold, Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)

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
		if nearestUserId ~= 0 then
			batSwingTimers[nearestUserId] = os.clock() + 0.28
		end
		local slash = makeFXPart(fxFolder, Vector3.new(10, 4.5, 0.4), Color3.fromRGB(255, 245, 165), Enum.Material.Neon, Enum.PartType.Block, 0.15)
		slash.CFrame = CFrame.new(a + Vector3.new(0, 0, 2.0)) * CFrame.Angles(0, 0, math.atan2(b.Y, b.X))
		TweenService:Create(slash, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(14, 0.8, 0.2),
			Transparency = 1,
		}):Play()
		task.delay(0.24, function()
			slash:Destroy()
		end)
	elseif kind == "bat_hit" and typeof(a) == "Vector3" and type(b) == "table" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.large * 0.85)
		for _, hit in b do
			if hit and hit.pos then
				spawnFloatingPopup(hit.pos, hit.label or "โฮมรัน!", UITheme.Colors.AccentGold, 30)
				spawnFloatingPopup(hit.pos + Vector3.new(0, 2.2, 0), string.format("-%d", hit.amount or 0), Color3.fromRGB(255, 82, 68), 24)
			end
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

RunService.PreSimulation:Connect(function()
	if not leapActive then
		return
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 then
		leapActive = false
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
	if currentWeapon == "Bat" then
		fireRemote:FireServer(aimDir, 1)
		return
	end
	isCharging = true
	chargePower = if currentWeapon == "Grenade" then Config.GRENADE.MIN_POWER else Config.BAZOOKA.MIN_POWER
end

local function releaseShot()
	if not isCharging then
		return
	end
	isCharging = false
	local minP = if currentWeapon == "Grenade" then Config.GRENADE.MIN_POWER else Config.BAZOOKA.MIN_POWER
	fireRemote:FireServer(aimDir, math.max(minP, chargePower))
	chargePower = 0
	if not isJumpCharging then
		barBg.Visible = false
		barFill.Size = UDim2.fromScale(0, 1)
		chargeLabel.Text = ""
	end
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or not isInMatch() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		beginFireCharge()
	elseif input.KeyCode == Enum.KeyCode.One then
		selectWeapon("Bazooka")
	elseif input.KeyCode == Enum.KeyCode.Two then
		selectWeapon("Grenade")
	elseif input.KeyCode == Enum.KeyCode.Three then
		selectWeapon("Bat")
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
		local angle = math.atan2(aimDir.Y, aimDir.X)

		-- Dynamic weapon motion for Grenade wind-up & Bat swing!
		local extraZ = 0
		if wName == "Grenade" and isCharging then
			local sign = if aimDir.X >= 0 then 1 else -1
			extraZ = sign * math.rad(chargePower * 38)
		elseif wName == "Bat" then
			local swingRem = (batSwingTimers[player.UserId] or 0) - os.clock()
			if swingRem > 0 then
				local t = 1 - math.clamp(swingRem / 0.28, 0, 1)
				local sign = if aimDir.X >= 0 then -1 else 1
				extraZ = sign * math.sin(t * math.pi) * math.rad(105)
			end
		end

		local worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z + 1.35)
		motor.C0 = hrp.CFrame:ToObjectSpace(CFrame.new(worldPos) * CFrame.Angles(0, 0, angle + extraZ))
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
	rightShoulder: RigJoint?,
	leftShoulder: RigJoint?,
	rightElbow: RigJoint?,
	leftElbow: RigJoint?,
	shadow: Part?,
	airTime: number,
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

-- Distinct expressive weapon-holding arm poses via Transform (NEVER mutates RigAttachment / WrapDeformer!)
local function applyWeaponArmPose(p: Player, char: Model, state: WormAnimState)
	local weaponModel = char:FindFirstChild("BoomWeapon")
	local wName = (weaponModel and weaponModel:GetAttribute("WeaponName")) or (p:GetAttribute("Weapon")) or "Bazooka"

	local aimTilt = if p == player then math.clamp(aimDir.Y, -0.7, 0.9) * math.rad(35) else 0
	local isLocalCharging = (p == player and isCharging)
	local chargeAmt = if isLocalCharging then chargePower else 0
	local swingRem = (batSwingTimers[p.UserId] or 0) - os.clock()
	local isSwinging = swingRem > 0

	local rShoulderRot = CFrame.new()
	local lShoulderRot = CFrame.new()
	local rElbowRot = CFrame.new()
	local lElbowRot = CFrame.new()

	if wName == "Bazooka" then
		-- Bold shoulder-mounted aim: right hand grips handle, left arm braces barrel forward!
		rShoulderRot = CFrame.Angles(math.rad(126) + aimTilt, math.rad(-16), math.rad(16))
		lShoulderRot = CFrame.Angles(math.rad(152) + aimTilt, math.rad(32), math.rad(-22))
		rElbowRot = CFrame.Angles(math.rad(56), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(68), 0, 0)
	elseif wName == "Grenade" then
		-- High cocked wind-up pose (pulls back further as you charge!)
		local windup = math.rad(chargeAmt * 52)
		rShoulderRot = CFrame.Angles(math.rad(72) - windup, math.rad(-26), math.rad(28))
		lShoulderRot = CFrame.Angles(math.rad(145) + aimTilt, math.rad(18), math.rad(-14))
		rElbowRot = CFrame.Angles(math.rad(78) + math.rad(chargeAmt * 24), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(22), 0, 0)
	elseif wName == "Bat" then
		-- Slugger stance: both arms raised high, snapping violently forward on swing!
		if isSwinging then
			local t = 1 - math.clamp(swingRem / 0.28, 0, 1)
			local whip = math.sin(t * math.pi)
			rShoulderRot = CFrame.Angles(math.rad(162), math.rad(48 * whip), math.rad(-32 * whip))
			lShoulderRot = CFrame.Angles(math.rad(155), math.rad(58 * whip), math.rad(-22 * whip))
			rElbowRot = CFrame.Angles(math.rad(16), 0, 0)
			lElbowRot = CFrame.Angles(math.rad(20), 0, 0)
		else
			rShoulderRot = CFrame.Angles(math.rad(96), math.rad(-38), math.rad(42))
			lShoulderRot = CFrame.Angles(math.rad(110), math.rad(42), math.rad(26))
			rElbowRot = CFrame.Angles(math.rad(62), 0, 0)
			lElbowRot = CFrame.Angles(math.rad(68), 0, 0)
		end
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
				rightShoulder = findRightShoulder(char),
				leftShoulder = findLeftShoulder(char),
				rightElbow = findRightElbow(char),
				leftElbow = findLeftElbow(char),
				shadow = shadow,
				airTime = 0,
			}
			wormStates[char] = state
			if p == player then
				task.delay(1.0, function()
					if char.Parent and hrp.Parent then
						local fb = char:FindFirstChild("FallbackVisual")
						local wp = char:FindFirstChild("BoomWeapon")
						local head = char:FindFirstChild("Head") :: BasePart?
						local ut = char:FindFirstChild("UpperTorso") :: BasePart?
						print(string.format("[BoomSquad] 1s Check: hrp=%s head=%s ut=%s fb=%s wp=%s cam=%s",
							tostring(hrp.Position),
							head and tostring(head.Position) or "nil",
							ut and tostring(ut.Position) or "nil",
							fb and tostring(#fb:GetChildren()) or "nil",
							wp and tostring(#wp:GetChildren()) or "nil",
							tostring(camera.CFrame.Position)
						))
					end
				end)
			end
		else
			if not state.root then state.root = findRootJoint(char) end
			if not state.neck then state.neck = findNeckJoint(char) end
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

		if localJumpCharging then
			state.phase = 0
			humanoid.WalkSpeed = 0
			local v = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
			if state.root then
				local shiver = math.sin(os.clock() * 48) * 0.08 * jumpCharge
				local yOff = mv.BELLY_Y_OFFSET - 0.16 + jumpCharge * 0.34
				local pitch = -math.rad(mv.IDLE_PITCH_DEG + 8 + jumpCharge * 8)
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
			if state.root then
				local targetPitch = if state.airTime > 0.35 then -math.rad(32) else -idlePitchRad
				local targetY = if state.airTime > 0.35 then -0.5 else mv.BELLY_Y_OFFSET
				setJointCF(state.root, getJointCF(state.root):Lerp(CFrame.new(0, targetY, 0) * CFrame.Angles(targetPitch, 0, 0) * state.root.baseCF, math.clamp(dt * 10, 0, 1)))
			end
			if state.neck then
				local targetLift = if state.airTime > 0.35 then math.rad(20) else headLiftRad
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
		batArcIndicator.Transparency = 1
		if wasInMatch then
			wasInMatch = false
			isCharging = false
			isJumpCharging = false
			leapActive = false
			for _, dot in shortDots do dot.Transparency = 1 end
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

		-- Crosshair (crisp non-blooming BillboardGui; hidden for Bat)
		local isBat = (currentWeapon == "Bat")
		local crosshairDist = Config.BAZOOKA.AIM_CROSSHAIR_DIST
		local chPos = shoulderPos + Vector3.new(aimDir.X, aimDir.Y, 0) * crosshairDist
		local ringColor = if currentWeapon == "Grenade" then Color3.fromRGB(48, 178, 66) else Color3.fromRGB(220, 42, 38)

		crosshairGui.Enabled = not isBat
		if isBat then
			local bAim = Vector3.new(aimDir.X, math.max(-0.2, aimDir.Y), 0).Unit
			batArcIndicator.CFrame = CFrame.new(shoulderPos + bAim * (Config.BAT.RANGE * 0.5)) * CFrame.Angles(0, 0, math.atan2(bAim.Y, bAim.X))
			batArcIndicator.Transparency = 0.35
		else
			batArcIndicator.Transparency = 1
			crosshairAnchor.Position = chPos
			chOuterRing.BackgroundColor3 = ringColor
			chCenterDot.BackgroundColor3 = ringColor
			for _, tk in chTicks do
				tk.BackgroundColor3 = ringColor
			end
			chTickGroup.Rotation = (now * 55) % 360
		end

		-- Aim dots strictly stay between barrel muzzle (4.8) and BEFORE crosshair edge (crosshairDist - 2.6)!
		local startDotD = 4.6
		local endDotD = math.max(startDotD + 1, crosshairDist - 2.8)
		for i, dot in shortDots do
			if isCharging or isBat then
				dot.Transparency = 1
			else
				local frac = (i - 1) / math.max(1, #shortDots - 1)
				local d = startDotD + (endDotD - startDotD) * frac
				dot.Position = shoulderPos + Vector3.new(aimDir.X, aimDir.Y, 0) * d
				dot.Color = if currentWeapon == "Grenade" then Color3.fromRGB(58, 188, 78) else Color3.fromRGB(240, 232, 185)
				dot.Transparency = 0.1 + frac * 0.25
			end
		end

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
