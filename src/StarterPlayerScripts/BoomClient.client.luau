local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
local fireRemote = remotes:WaitForChild(Config.REMOTE_FIRE) :: RemoteEvent
local resetRemote = remotes:WaitForChild(Config.REMOTE_RESET) :: RemoteEvent
local explosionFXRemote = remotes:WaitForChild(Config.REMOTE_EXPLOSION_FX) :: RemoteEvent
local rocketStateRemote = remotes:WaitForChild(Config.REMOTE_ROCKET_STATE) :: RemoteEvent
local aimUpdateRemote = remotes:WaitForChild(Config.REMOTE_AIM_UPDATE) :: RemoteEvent

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local playerGui = player:WaitForChild("PlayerGui")

-- Disable W/S depth movement so players stay cleanly on the 2.5D X/Y axis
ContextActionService:BindAction("BoomBlockDepth", function()
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.W, Enum.KeyCode.S, Enum.KeyCode.Up, Enum.KeyCode.Down)

-- State
local aimDir = Vector2.new(1, 0.45).Unit
local isCharging = false
local chargePower = 0
local isJumpCharging = false
local jumpCharge = 0
local lastJumpTime = 0
local facingDir = 1 -- +1 = right (+X), -1 = left (-X)
local leapActive = false
local leapVx = 0
local leapStartTime = 0
local leapLastY = 0
local shakeIntensity = 0
local camFocus = Vector3.new(0, 12, Config.PLANE_Z)
local targetCamZ = Config.CAMERA_Z
local currentCamZ = Config.CAMERA_Z
local lastAimSend = 0

-- Rocket follow camera state
local trackedRocket: Model? = nil
local trackedRocketId = 0
local holdPos: Vector3? = nil
local holdUntil = 0

-- Local FX container
local fxFolder = Instance.new("Folder")
fxFolder.Name = "BoomLocalFX"
fxFolder.Parent = workspace

-- ==========================================================
-- HUD (Classic Worms-inspired clean cartoon HUD)
-- ==========================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BoomSquadHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

-- Compact title badge top-left
local titlePill = Instance.new("TextLabel")
titlePill.Position = UDim2.new(0, 16, 0, 14)
titlePill.Size = UDim2.new(0, 270, 0, 34)
titlePill.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
titlePill.BackgroundTransparency = 0.22
titlePill.TextColor3 = Color3.fromRGB(255, 232, 92)
titlePill.Font = Enum.Font.FredokaOne
titlePill.TextSize = 17
titlePill.Text = Config.GAME_TITLE
titlePill.Parent = screenGui
local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 10)
titleCorner.Parent = titlePill
local titleStroke = Instance.new("UIStroke")
titleStroke.Color = Color3.fromRGB(255, 210, 68)
titleStroke.Thickness = 1.5
titleStroke.Transparency = 0.4
titleStroke.Parent = titlePill

-- Iconic Worms-style Wind Bar (top-center!)
local windFrame = Instance.new("Frame")
windFrame.AnchorPoint = Vector2.new(0.5, 0)
windFrame.Position = UDim2.new(0.5, 0, 0, 14)
windFrame.Size = UDim2.new(0, 224, 0, 44)
windFrame.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
windFrame.BackgroundTransparency = 0.2
windFrame.Parent = screenGui
local wfCorner = Instance.new("UICorner")
wfCorner.CornerRadius = UDim.new(0, 10)
wfCorner.Parent = windFrame
local wfStroke = Instance.new("UIStroke")
wfStroke.Color = Color3.fromRGB(220, 236, 255)
wfStroke.Thickness = 1.5
wfStroke.Transparency = 0.45
wfStroke.Parent = windFrame

local windLabel = Instance.new("TextLabel")
windLabel.Size = UDim2.new(1, 0, 0, 18)
windLabel.Position = UDim2.new(0, 0, 0, 2)
windLabel.BackgroundTransparency = 1
windLabel.Font = Enum.Font.GothamBold
windLabel.TextSize = 12
windLabel.TextColor3 = Color3.fromRGB(235, 244, 255)
windLabel.Text = "WIND 0.0"
windLabel.Parent = windFrame

local windTrack = Instance.new("Frame")
windTrack.AnchorPoint = Vector2.new(0.5, 0)
windTrack.Position = UDim2.new(0.5, 0, 0, 22)
windTrack.Size = UDim2.new(0, 196, 0, 14)
windTrack.BackgroundColor3 = Color3.fromRGB(36, 44, 62)
windTrack.BorderSizePixel = 0
windTrack.Parent = windFrame
local wtCorner = Instance.new("UICorner")
wtCorner.CornerRadius = UDim.new(1, 0)
wtCorner.Parent = windTrack

local windDivider = Instance.new("Frame")
windDivider.AnchorPoint = Vector2.new(0.5, 0.5)
windDivider.Position = UDim2.new(0.5, 0, 0.5, 0)
windDivider.Size = UDim2.new(0, 2, 1, 2)
windDivider.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
windDivider.BorderSizePixel = 0
windDivider.ZIndex = 3
windDivider.Parent = windTrack

local windLeftFill = Instance.new("Frame")
windLeftFill.AnchorPoint = Vector2.new(1, 0)
windLeftFill.Position = UDim2.new(0.5, 0, 0, 1)
windLeftFill.Size = UDim2.new(0, 0, 1, -2)
windLeftFill.BackgroundColor3 = Color3.fromRGB(68, 178, 255)
windLeftFill.BorderSizePixel = 0
windLeftFill.Parent = windTrack
local wlCorner = Instance.new("UICorner")
wlCorner.CornerRadius = UDim.new(1, 0)
wlCorner.Parent = windLeftFill

local windRightFill = Instance.new("Frame")
windRightFill.AnchorPoint = Vector2.new(0, 0)
windRightFill.Position = UDim2.new(0.5, 0, 0, 1)
windRightFill.Size = UDim2.new(0, 0, 1, -2)
windRightFill.BackgroundColor3 = Color3.fromRGB(255, 92, 68)
windRightFill.BorderSizePixel = 0
windRightFill.Parent = windTrack
local wrCorner = Instance.new("UICorner")
wrCorner.CornerRadius = UDim.new(1, 0)
wrCorner.Parent = windRightFill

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
		windLabel.Text = "ลมอ่อน 0.0"
	end
end

ReplicatedStorage:GetAttributeChangedSignal("Wind"):Connect(refreshWindUI)
refreshWindUI()

-- Reset button top-right
local resetButton = Instance.new("TextButton")
resetButton.AnchorPoint = Vector2.new(1, 0)
resetButton.Position = UDim2.new(1, -16, 0, 14)
resetButton.Size = UDim2.new(0, 128, 0, 36)
resetButton.BackgroundColor3 = Color3.fromRGB(228, 76, 56)
resetButton.TextColor3 = Color3.fromRGB(255, 255, 255)
resetButton.Font = Enum.Font.GothamBold
resetButton.TextSize = 14
resetButton.Text = "รีเซ็ตเกาะ + ลม"
resetButton.Parent = screenGui
local resetCorner = Instance.new("UICorner")
resetCorner.CornerRadius = UDim.new(0, 10)
resetCorner.Parent = resetButton
resetButton.Activated:Connect(function()
	resetRemote:FireServer()
end)

-- Bottom hint
local hintLabel = Instance.new("TextLabel")
hintLabel.AnchorPoint = Vector2.new(0.5, 1)
hintLabel.Position = UDim2.new(0.5, 0, 1, -10)
hintLabel.Size = UDim2.new(0, 480, 0, 20)
hintLabel.BackgroundTransparency = 1
hintLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
hintLabel.TextStrokeColor3 = Color3.fromRGB(16, 20, 30)
hintLabel.TextStrokeTransparency = 0.25
hintLabel.Font = Enum.Font.GothamBold
hintLabel.TextSize = 12
hintLabel.Text = "A/D คลาน · Space ค้างชาร์จโดดไปข้างหน้า · Scroll ซูม · คลิกซ้ายค้างยิง"
hintLabel.Parent = screenGui

-- Compact numeric power bar bottom-center (backup to the world-space Worms power wedge!)
local barBg = Instance.new("Frame")
barBg.AnchorPoint = Vector2.new(0.5, 1)
barBg.Position = UDim2.new(0.5, 0, 1, -34)
barBg.Size = UDim2.new(0, 210, 0, 16)
barBg.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
barBg.BackgroundTransparency = 0.22
barBg.Parent = screenGui
local barBgCorner = Instance.new("UICorner")
barBgCorner.CornerRadius = UDim.new(1, 0)
barBgCorner.Parent = barBg
local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(255, 210, 50)
barFill.BorderSizePixel = 0
barFill.Parent = barBg
local barFillCorner = Instance.new("UICorner")
barFillCorner.CornerRadius = UDim.new(1, 0)
barFillCorner.Parent = barFill

local barLabel = Instance.new("TextLabel")
barLabel.AnchorPoint = Vector2.new(0.5, 1)
barLabel.Position = UDim2.new(0.5, 0, 0, -2)
barLabel.Size = UDim2.new(0, 180, 0, 16)
barLabel.BackgroundTransparency = 1
barLabel.Font = Enum.Font.GothamBold
barLabel.TextSize = 11
barLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
barLabel.TextStrokeColor3 = Color3.fromRGB(16, 20, 30)
barLabel.TextStrokeTransparency = 0.25
barLabel.Text = ""
barLabel.Parent = barBg

local fireBtn = Instance.new("TextButton")
fireBtn.AnchorPoint = Vector2.new(1, 1)
fireBtn.Position = UDim2.new(1, -22, 1, -24)
fireBtn.Size = UDim2.new(0, 112, 0, 54)
fireBtn.BackgroundColor3 = Color3.fromRGB(255, 116, 32)
fireBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
fireBtn.Font = Enum.Font.FredokaOne
fireBtn.TextSize = 24
fireBtn.Text = "บึ้ม!"
fireBtn.Visible = UserInputService.TouchEnabled
fireBtn.Parent = screenGui
local fireCorner = Instance.new("UICorner")
fireCorner.CornerRadius = UDim.new(0, 14)
fireCorner.Parent = fireBtn

local jumpBtn = Instance.new("TextButton")
jumpBtn.AnchorPoint = Vector2.new(1, 1)
jumpBtn.Position = UDim2.new(1, -144, 1, -24)
jumpBtn.Size = UDim2.new(0, 92, 0, 54)
jumpBtn.BackgroundColor3 = Color3.fromRGB(48, 198, 152)
jumpBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
jumpBtn.Font = Enum.Font.FredokaOne
jumpBtn.TextSize = 22
jumpBtn.Text = "โดด"
jumpBtn.Visible = UserInputService.TouchEnabled
jumpBtn.Parent = screenGui
local jumpCorner = Instance.new("UICorner")
jumpCorner.CornerRadius = UDim.new(0, 14)
jumpCorner.Parent = jumpBtn

-- ==========================================================
-- Classic Worms Orbiting Bullseye Crosshair + Power Wedge
-- ==========================================================
local crosshairModel = Instance.new("Model")
crosshairModel.Name = "WormsCrosshair"
crosshairModel.Parent = fxFolder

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

local crossRingWhite = makeFXPart(crosshairModel, Vector3.new(0.18, 3.4, 3.4), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
local crossRingRed = makeFXPart(crosshairModel, Vector3.new(0.22, 2.65, 2.65), Color3.fromRGB(240, 42, 42), Enum.Material.Neon, Enum.PartType.Cylinder)
local crossCenter = makeFXPart(crosshairModel, Vector3.new(0.26, 1.4, 1.4), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
local crossDotRed = makeFXPart(crosshairModel, Vector3.new(0.30, 0.72, 0.72), Color3.fromRGB(240, 42, 42), Enum.Material.Neon, Enum.PartType.Cylinder)

-- 4 radiating crosshair ticks
local crossTicks = {}
for _ = 1, 4 do
	table.insert(crossTicks, makeFXPart(crosshairModel, Vector3.new(1.15, 0.34, 0.34), Color3.fromRGB(245, 48, 48), Enum.Material.Neon))
end

-- Short subtle directional aim dots from barrel
local shortDots = {}
for i = 1, Config.BAZOOKA.PREVIEW_DOTS do
	local sz = math.max(0.35, 0.72 - i * 0.05)
	table.insert(shortDots, makeFXPart(fxFolder, Vector3.new(sz, sz, sz), Color3.fromRGB(255, 250, 210), Enum.Material.Neon, Enum.PartType.Ball, 0.2 + i * 0.1))
end

-- Cyan/lime dotted jump preview arc while holding Space!
local jumpDots = {}
for i = 1, Config.JUMP_CHARGE.PREVIEW_DOTS do
	local sz = math.max(0.38, 0.86 - i * 0.045)
	local col = Color3.fromRGB(72, 248, 178):Lerp(Color3.fromRGB(160, 255, 255), i / Config.JUMP_CHARGE.PREVIEW_DOTS)
	table.insert(jumpDots, makeFXPart(fxFolder, Vector3.new(sz, sz, sz), col, Enum.Material.Neon, Enum.PartType.Ball, 1))
end

-- Classic Worms growing segmented power bar straight out of the barrel while charging!
local chargeSegs = {}
local NUM_SEGS = 12
for i = 1, NUM_SEGS do
	local t = i / NUM_SEGS
	local width = 0.75 + t * 1.45
	local col = if t < 0.45
		then Color3.fromRGB(92, 238, 86):Lerp(Color3.fromRGB(255, 224, 48), t / 0.45)
		else Color3.fromRGB(255, 224, 48):Lerp(Color3.fromRGB(255, 44, 34), (t - 0.45) / 0.55)
	local seg = makeFXPart(fxFolder, Vector3.new(0.72, width, 0.35), col, Enum.Material.Neon, Enum.PartType.Block, 1)
	table.insert(chargeSegs, seg)
end

-- Subtle ambient wind specks drifting across the 2.5D view so players FEEL the wind!
local windSpecks = {}
for _ = 1, 22 do
	local sp = makeFXPart(
		fxFolder,
		Vector3.new(1.6, 0.16, 0.16),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.Neon,
		Enum.PartType.Block,
		0.55
	)
	sp.Position = Vector3.new(math.random(-120, 120), math.random(-16, 48), Config.PLANE_Z + math.random(6, 12))
	table.insert(windSpecks, sp)
end

-- ==========================================================
-- Multi-layered Cartoon Explosion FX & Floating Damage Popups
-- ==========================================================
local function spawnFloatingPopup(worldPos: Vector3, text: string, color: Color3)
	local anchor = makeFXPart(fxFolder, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
	anchor.Position = worldPos

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 120, 0, 50)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(16, 12, 16)
	label.TextStrokeTransparency = 0
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 30
	label.Parent = gui

	local endPos = worldPos + Vector3.new(math.random(-3, 3), 9, 0)
	TweenService:Create(anchor, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = endPos }):Play()
	TweenService:Create(label, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.2, function()
		anchor:Destroy()
	end)
end

local function spawnCartoonExplosion(pos: Vector3, radius: number, damageHits: any)
	-- 1) Blinding white-yellow cartoon flash core
	local core = makeFXPart(fxFolder, Vector3.new(2, 2, 2), Color3.fromRGB(255, 250, 190), Enum.Material.Neon, Enum.PartType.Ball, 0)
	core.Position = pos + Vector3.new(0, 0, 1.5)
	TweenService:Create(core, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 2.1, radius * 2.1, radius * 1.4),
		Color = Color3.fromRGB(255, 118, 28),
		Transparency = 1,
	}):Play()
	task.delay(0.32, function()
		core:Destroy()
	end)

	-- 2) Crisp expanding orange shockwave ring (oriented facing the 2.5D camera!)
	local ring = makeFXPart(fxFolder, Vector3.new(0.55, 2, 2), Color3.fromRGB(255, 210, 72), Enum.Material.Neon, Enum.PartType.Cylinder, 0.1)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.2)) * CFrame.Angles(0, math.rad(90), 0)
	TweenService:Create(ring, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, radius * 3.1, radius * 3.1),
		Transparency = 1,
	}):Play()
	task.delay(0.46, function()
		ring:Destroy()
	end)

	-- 3) Billowing dark-gray cartoon smoke puffs burst
	for i = 1, 10 do
		local ang = (i / 10) * math.pi * 2 + (math.random() - 0.5) * 0.4
		local puff = makeFXPart(
			fxFolder,
			Vector3.new(3.5, 3.5, 3.5),
			if i % 2 == 0 then Color3.fromRGB(68, 68, 72) else Color3.fromRGB(118, 118, 124),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball,
			0.1
		)
		puff.Position = pos + Vector3.new(math.cos(ang) * 2, math.sin(ang) * 2, 1.8)
		local targetSize = math.random(9, 14)
		local targetPos = pos + Vector3.new(math.cos(ang) * (radius * 1.15), math.sin(ang) * (radius * 1.15) + 4, 2.2)
		TweenService:Create(puff, TweenInfo.new(0.75 + math.random() * 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = targetPos,
			Size = Vector3.new(targetSize, targetSize, targetSize),
			Transparency = 1,
		}):Play()
		task.delay(1.2, function()
			puff:Destroy()
		end)
	end

	-- 4) Flying cartoon dirt/rock/grass debris chunks with gravity!
	local debrisColors = {
		Color3.fromRGB(118, 78, 46),
		Color3.fromRGB(92, 96, 104),
		Color3.fromRGB(68, 178, 66),
		Color3.fromRGB(255, 168, 48),
	}
	for i = 1, 14 do
		local sz = math.random(10, 22) * 0.1
		local chunk = makeFXPart(fxFolder, Vector3.new(sz, sz, sz), debrisColors[(i % #debrisColors) + 1], Enum.Material.SmoothPlastic)
		chunk.Position = pos + Vector3.new((math.random() - 0.5) * 4, (math.random() - 0.5) * 4, 1.2)
		chunk.Anchored = false
		chunk.CanCollide = false
		local ang = math.random() * math.pi * 1.1 - math.pi * 0.05
		local spd = math.random(28, 62)
		chunk.AssemblyLinearVelocity = Vector3.new(math.cos(ang) * spd * (if math.random() < 0.5 then -1 else 1), math.sin(ang) * spd + 14, (math.random() - 0.5) * 8)
		chunk.AssemblyAngularVelocity = Vector3.new(math.random(-12, 12), math.random(-12, 12), math.random(-12, 12))
		task.delay(1.1, function()
			chunk:Destroy()
		end)
	end

	-- 5) Classic Worms floating damage numbers!
	if type(damageHits) == "table" then
		for _, hit in damageHits do
			if hit and hit.pos and hit.amount then
				spawnFloatingPopup(hit.pos, string.format("-%d!", hit.amount), Color3.fromRGB(255, 72, 62))
			end
		end
	end

	-- Comic callout on big blasts
	spawnFloatingPopup(pos + Vector3.new(0, radius * 0.65, 2), "บึ้ม!", Color3.fromRGB(255, 232, 82))
end

explosionFXRemote.OnClientEvent:Connect(function(pos: Vector3, radius: number, _shooterId: number, damageHits: any)
	shakeIntensity = math.max(shakeIntensity, math.clamp(radius * 0.22, 1.4, 3.4))
	spawnCartoonExplosion(pos, radius, damageHits)
end)

rocketStateRemote.OnClientEvent:Connect(function(state: string, rocketId: number, pos: Vector3, rocketModel: Model?)
	if state == "launch" and rocketModel then
		trackedRocketId = rocketId
		trackedRocket = rocketModel
		holdPos = nil
	elseif state == "explode" and rocketId == trackedRocketId then
		trackedRocket = nil
		holdPos = pos
		holdUntil = os.clock() + Config.CAMERA_ROCKET_HOLD
	end
end)

-- ==========================================================
-- Input & Aiming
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
	if not humanoid or not hrp or humanoid.Health <= 0 then
		return
	end
	if humanoid.FloorMaterial == Enum.Material.Air then
		return
	end
	isJumpCharging = true
	jumpCharge = Config.JUMP_CHARGE.MIN_POWER
	-- Stop horizontal movement immediately!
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
		barFill.Size = UDim2.new(0, 0, 1, 0)
		barLabel.Text = ""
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

	-- Orient Avatar toward facing direction and launch cleanly along exact parabola!
	hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + Vector3.new(facingDir, 0, 0))
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	hrp.AssemblyLinearVelocity = Vector3.new(vx, vy, 0)
	leapActive = true
	leapVx = vx
	leapStartTime = os.clock()
	leapLastY = vy
end

-- Keep horizontal velocity EXACT during a charge leap so Roblox Humanoid air-braking can't ruin the arc!
local leapRayParams = RaycastParams.new()
leapRayParams.FilterType = Enum.RaycastFilterType.Include
leapRayParams.FilterDescendantsInstances = { workspace.Terrain }
leapRayParams.IgnoreWater = true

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

	-- Stop tracking when we land back on terrain
	if elapsed > 0.16 and humanoid.FloorMaterial ~= Enum.Material.Air then
		leapActive = false
		return
	end
	-- Stop if hit by a blast knockback
	if elapsed > 0.08 and (vel.Y > leapLastY + 14 or (math.abs(vel.X - leapVx) > 28 and math.abs(vel.X) > 2)) then
		leapActive = false
		return
	end
	-- Stop if colliding straight into a cliff/wall ahead
	local wallHit = workspace:Raycast(hrp.Position, Vector3.new(facingDir * 2.2, 0, 0), leapRayParams)
	if wallHit then
		leapActive = false
		return
	end

	-- Preserve exact horizontal leap speed (prevents Humanoid air-controller damping!)
	hrp.AssemblyLinearVelocity = Vector3.new(leapVx, vel.Y, 0)
	leapLastY = vel.Y
end)

-- Override Space to become hold-to-charge forward jump (sinks default vertical Jump)
ContextActionService:BindAction("BoomChargeJump", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		beginJumpCharge()
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		releaseJumpCharge()
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.Space)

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

local function releaseShot()
	if not isCharging then
		return
	end
	isCharging = false
	local powerToSend = math.max(Config.BAZOOKA.MIN_POWER, chargePower)
	fireRemote:FireServer(aimDir, powerToSend)
	chargePower = 0
	if not isJumpCharging then
		barFill.Size = UDim2.new(0, 0, 1, 0)
		barLabel.Text = ""
	end
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		isCharging = true
		chargePower = Config.BAZOOKA.MIN_POWER
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		releaseShot()
	end
end)

-- Scroll wheel zoom (tight close-up <-> full-island tactical overview!)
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
		isCharging = true
		chargePower = Config.BAZOOKA.MIN_POWER
	end
end)
fireBtn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		releaseShot()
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

-- Instant client-side bazooka rotation (mirrors WeaponService world-space C0 math)
local function applyLocalBazookaAim(char: Model, hrp: BasePart)
	local model = char:FindFirstChild("BoomBazooka")
	local pivot = model and model:FindFirstChild("Pivot")
	local motor = pivot and pivot:FindFirstChild("AimMotor") :: Motor6D?
	if motor then
		local angle = math.atan2(aimDir.Y, aimDir.X)
		local worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z + 1.35)
		motor.C0 = hrp.CFrame:ToObjectSpace(CFrame.new(worldPos) * CFrame.Angles(0, 0, angle))
		motor.C1 = CFrame.new()
	end
end

-- ==========================================================
-- Belly-Crawl Inchworm Movement (Motor6D + AnimationConstraint!)
-- ==========================================================
type RigJoint = {
	inst: Instance,
	kind: string, -- "Motor6D" | "AnimationConstraint"
	baseCF: CFrame,
}

type WormAnimState = {
	phase: number,
	root: RigJoint?,
	neck: RigJoint?,
	airTime: number,
	logged: boolean,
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
	else
		local att = (j.inst :: AnimationConstraint).Attachment0
		return if att then att.CFrame else j.baseCF
	end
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

local function findRootJoint(char: Model): RigJoint?
	local lower = char:FindFirstChild("LowerTorso")
	if lower then
		local r = wrapJoint(lower:FindFirstChild("Root"))
		if r then
			return r
		end
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp then
		local r = wrapJoint(hrp:FindFirstChild("RootJoint"))
		if r then
			return r
		end
	end
	for _, desc in char:GetDescendants() do
		if (desc.Name == "Root" or desc.Name == "RootJoint") and (desc:IsA("Motor6D") or desc:IsA("AnimationConstraint")) then
			return wrapJoint(desc)
		end
	end
	return nil
end

local function findNeckJoint(char: Model): RigJoint?
	local head = char:FindFirstChild("Head")
	if head then
		local n = wrapJoint(head:FindFirstChild("Neck"))
		if n then
			return n
		end
	end
	local torso = char:FindFirstChild("Torso")
	if torso then
		local n = wrapJoint(torso:FindFirstChild("Neck"))
		if n then
			return n
		end
	end
	for _, desc in char:GetDescendants() do
		if desc.Name == "Neck" and (desc:IsA("Motor6D") or desc:IsA("AnimationConstraint")) then
			return wrapJoint(desc)
		end
	end
	return nil
end

local function updateWormMovement(dt: number)
	local mv = Config.MOVEMENT
	local idlePitchRad = math.rad(mv.IDLE_PITCH_DEG)
	local ampPitchRad = math.rad(mv.CRAWL_PITCH_AMP_DEG)
	local headLiftRad = math.rad(mv.HEAD_LIFT_DEG)

	for _, p in Players:GetPlayers() do
		local char = p.Character
		if not char or not char.Parent then
			continue
		end
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not hrp or humanoid.Health <= 0 then
			continue
		end

		local state = wormStates[char]
		if not state then
			state = {
				phase = 0,
				root = findRootJoint(char),
				neck = findNeckJoint(char),
				airTime = 0,
				logged = false,
			}
			wormStates[char] = state
		else
			if not state.root then
				state.root = findRootJoint(char)
			end
			if not state.neck then
				state.neck = findNeckJoint(char)
			end
		end

		if p == player and not state.logged and state.root then
			state.logged = true
			print("[BoomSquad] Worm rig ready -> root=" .. state.root.kind .. ":" .. state.root.inst:GetFullName())
		end

		local moveMag = humanoid.MoveDirection.Magnitude
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		if grounded then
			state.airTime = 0
		else
			state.airTime += dt
		end

		-- Track facing direction from movement when NOT charging jump
		if p == player and not isJumpCharging then
			if humanoid.MoveDirection.X > 0.1 then
				facingDir = 1
			elseif humanoid.MoveDirection.X < -0.1 then
				facingDir = -1
			end
		end

		local localJumpCharging = (p == player and isJumpCharging)
		local isCrawling = (not localJumpCharging) and moveMag > 0.1 and state.airTime < 0.35

		if localJumpCharging then
			-- Stop dead in place and coil up like a loaded spring!
			state.phase = 0
			humanoid.WalkSpeed = 0
			local v = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)

			if state.root then
				local shiver = math.sin(os.clock() * 48) * 0.08 * jumpCharge
				local yOff = mv.BELLY_Y_OFFSET - 0.16 + jumpCharge * 0.34
				local pitch = -math.rad(idlePitchRad * 180 / math.pi + 8 + jumpCharge * 8)
				local targetCF = CFrame.new(shiver, yOff, 0.25 * jumpCharge) * CFrame.Angles(pitch, 0, 0) * state.root.baseCF
				setJointCF(state.root, getJointCF(state.root):Lerp(targetCF, math.clamp(dt * 18, 0, 1)))
			end
			if state.neck then
				local targetNeck = CFrame.Angles(headLiftRad + math.rad(12 * jumpCharge), 0, 0) * state.neck.baseCF
				setJointCF(state.neck, getJointCF(state.neck):Lerp(targetNeck, math.clamp(dt * 16, 0, 1)))
			end
		elseif isCrawling then
			state.phase = (state.phase + dt * mv.CYCLE_HZ * math.pi * 2) % (math.pi * 2)
			local s = math.sin(state.phase)
			local arch = (s + 1) * 0.5

			if p == player then
				local push = 1 - arch
				humanoid.WalkSpeed = mv.COIL_SPEED + (mv.SURGE_SPEED - mv.COIL_SPEED) * (push ^ 1.25)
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
				local targetCF = CFrame.new(0, yOff, zScoot) * CFrame.Angles(pitch, 0, 0) * state.root.baseCF
				setJointCF(state.root, getJointCF(state.root):Lerp(targetCF, math.clamp(dt * 18, 0, 1)))
			end

			if state.neck then
				local nod = math.rad(s * 10)
				local targetNeck = CFrame.Angles(headLiftRad + nod, 0, 0) * state.neck.baseCF
				setJointCF(state.neck, getJointCF(state.neck):Lerp(targetNeck, math.clamp(dt * 14, 0, 1)))
			end
		else
			state.phase = 0
			if p == player then
				humanoid.WalkSpeed = mv.BASE_WALK_SPEED
			end
			if state.root then
				local targetPitch = if state.airTime > 0.35 then -math.rad(32) else -idlePitchRad
				local targetY = if state.airTime > 0.35 then -0.5 else mv.BELLY_Y_OFFSET
				local targetCF = CFrame.new(0, targetY, 0) * CFrame.Angles(targetPitch, 0, 0) * state.root.baseCF
				setJointCF(state.root, getJointCF(state.root):Lerp(targetCF, math.clamp(dt * 10, 0, 1)))
			end
			if state.neck then
				local targetLift = if state.airTime > 0.35 then math.rad(20) else headLiftRad
				local targetNeck = CFrame.Angles(targetLift, 0, 0) * state.neck.baseCF
				setJointCF(state.neck, getJointCF(state.neck):Lerp(targetNeck, math.clamp(dt * 10, 0, 1)))
			end
		end
	end

	for char in wormStates do
		if not char.Parent then
			wormStates[char] = nil
		end
	end
end

-- ==========================================================
-- Main Render Loop
-- ==========================================================
RunService.RenderStepped:Connect(function(dt)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Config.CAMERA_FOV
	updateWormMovement(dt)

	local now = os.clock()
	local wind = ReplicatedStorage:GetAttribute("Wind") or 0

	-- Animate drifting background clouds & ambient wind specks!
	local backdrop = workspace:FindFirstChild("WormsBackdrop")
	if backdrop then
		local driftSpeed = if math.abs(wind) > 0.2 then wind * 0.45 else 2.2
		for _, child in backdrop:GetChildren() do
			if child.Name == "Cloud" and child:IsA("Model") then
				local p = child:GetPivot()
				local nx = p.Position.X + driftSpeed * dt
				if nx > 210 then
					nx = -210
				elseif nx < -210 then
					nx = 210
				end
				child:PivotTo(CFrame.new(nx, p.Position.Y, p.Position.Z))
			end
		end
	end
	for _, sp in windSpecks do
		local p = sp.Position
		local speed = wind * 1.4
		local nx = p.X + speed * dt
		if nx > 125 then
			nx = -125
		elseif nx < -125 then
			nx = 125
		end
		sp.Position = Vector3.new(nx, p.Y, p.Z)
		sp.Transparency = if math.abs(wind) > 0.8 then 0.5 else 0.92
		sp.Size = Vector3.new(math.clamp(math.abs(wind) * 0.22, 0.8, 3.6), 0.14, 0.14)
	end

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	-- Determine camera target: active rocket > explosion crater hold > player Avatar
	local desiredFocus = camFocus
	local desiredZ = targetCamZ

	if trackedRocket and trackedRocket.Parent and trackedRocket.PrimaryPart then
		local rp = trackedRocket.PrimaryPart.Position
		desiredFocus = Vector3.new(rp.X, math.max(rp.Y, -8), Config.PLANE_Z)
		desiredZ = math.clamp(targetCamZ * 0.92, Config.CAMERA_MIN_Z + 12, 132)
	elseif holdPos and now < holdUntil then
		desiredFocus = Vector3.new(holdPos.X, math.max(holdPos.Y, -8), Config.PLANE_Z)
	elseif hrp then
		desiredFocus = Vector3.new(hrp.Position.X, math.max(hrp.Position.Y, -8) + Config.CAMERA_OFFSET_Y, Config.PLANE_Z)
	end

	local lerpRate = if trackedRocket then 7.5 else 4.5
	camFocus = camFocus:Lerp(desiredFocus, math.clamp(dt * lerpRate, 0, 1))
	currentCamZ = currentCamZ + (desiredZ - currentCamZ) * math.clamp(dt * 4, 0, 1)

	if hrp and char then
		if not UserInputService.TouchEnabled then
			updateAimFromScreenPos(UserInputService:GetMouseLocation(), hrp.Position)
		end

		applyLocalBazookaAim(char, hrp)
		if now - lastAimSend > 0.1 then
			lastAimSend = now
			aimUpdateRemote:FireServer(aimDir)
		end

		if isJumpCharging then
			jumpCharge = math.min(1, jumpCharge + Config.JUMP_CHARGE.CHARGE_RATE * dt)
			barFill.Size = UDim2.new(jumpCharge, 0, 1, 0)
			barFill.BackgroundColor3 = Color3.fromRGB(56, 238, 168):Lerp(Color3.fromRGB(165, 255, 110), jumpCharge)
			barLabel.Text = string.format("แรงโดด %d%%", math.floor(jumpCharge * 100 + 0.5))

			-- Draw exact parabolic forward leap preview arc (clipped cleanly at terrain impact!)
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
					local pt = Vector3.new(
						hrp.Position.X + vx * t,
						hrp.Position.Y + vy * t - 0.5 * g * t * t,
						Config.PLANE_Z
					)
					local segHit = workspace:Raycast(prevPt, pt - prevPt, leapRayParams)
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
				chargePower = math.min(1, chargePower + Config.BAZOOKA.CHARGE_RATE * dt)
				barFill.Size = UDim2.new(chargePower, 0, 1, 0)
				barFill.BackgroundColor3 = Color3.fromRGB(255, math.floor(220 - chargePower * 165), 40)
				barLabel.Text = string.format("แรงยิง %d%%", math.floor(chargePower * 100 + 0.5))
			end
		end

		local shoulderPos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z + 1.5)
		local aimAngle = math.atan2(aimDir.Y, aimDir.X)

		-- Position classic Worms orbiting bullseye crosshair
		local chPos = shoulderPos + Vector3.new(aimDir.X, aimDir.Y, 0) * Config.BAZOOKA.AIM_CROSSHAIR_DIST
		local spin = now * 1.6
		crossRingWhite.CFrame = CFrame.new(chPos) * CFrame.Angles(0, math.rad(90), 0)
		crossRingRed.CFrame = CFrame.new(chPos + Vector3.new(0, 0, 0.06)) * CFrame.Angles(0, math.rad(90), 0)
		crossCenter.CFrame = CFrame.new(chPos + Vector3.new(0, 0, 0.12)) * CFrame.Angles(0, math.rad(90), 0)
		crossDotRed.CFrame = CFrame.new(chPos + Vector3.new(0, 0, 0.18)) * CFrame.Angles(0, math.rad(90), 0)
		for i, tick in crossTicks do
			local a = spin + (i - 1) * (math.pi * 0.5)
			local tp = chPos + Vector3.new(math.cos(a) * 2.05, math.sin(a) * 2.05, 0.15)
			tick.CFrame = CFrame.new(tp) * CFrame.Angles(0, 0, a)
		end

		-- Draw short subtle barrel preview dots (only when not charging)
		for i, dot in shortDots do
			if isCharging then
				dot.Transparency = 1
			else
				local d = 4.6 + i * 1.8
				dot.Position = shoulderPos + Vector3.new(aimDir.X, aimDir.Y, 0) * d
				dot.Transparency = 0.2 + i * 0.11
			end
		end

		-- Classic Worms expanding color-graded charge wedge straight out of the barrel!
		for i, seg in chargeSegs do
			local threshold = i / NUM_SEGS
			if isCharging and chargePower >= threshold - (1 / NUM_SEGS) then
				local d = 4.2 + i * 0.92
				seg.CFrame = CFrame.new(shoulderPos + Vector3.new(aimDir.X, aimDir.Y, 0.2) * d) * CFrame.Angles(0, 0, aimAngle)
				seg.Transparency = 0.06
			else
				seg.Transparency = 1
			end
		end
	end

	-- Crisp explosion screen shake
	local shakeOffset = Vector3.zero
	if shakeIntensity > 0.02 then
		shakeOffset = Vector3.new(
			(math.random() - 0.5) * 2 * shakeIntensity,
			(math.random() - 0.5) * 2 * shakeIntensity,
			0
		)
		shakeIntensity = math.max(0, shakeIntensity - dt * 8)
	end

	local camPos = Vector3.new(camFocus.X, camFocus.Y, Config.PLANE_Z + currentCamZ) + shakeOffset
	camera.CFrame = CFrame.lookAt(camPos, camFocus + shakeOffset)
end)
