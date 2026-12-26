local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
local fireRemote = remotes:WaitForChild(Config.REMOTE_FIRE) :: RemoteEvent
local resetRemote = remotes:WaitForChild(Config.REMOTE_RESET) :: RemoteEvent
local explosionFXRemote = remotes:WaitForChild(Config.REMOTE_EXPLOSION_FX) :: RemoteEvent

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
local shakeIntensity = 0
local camFocus = Vector3.new(0, 12, Config.PLANE_Z)

-- Build clean minimal HUD
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BoomSquadHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.Parent = playerGui

local titlePill = Instance.new("TextLabel")
titlePill.AnchorPoint = Vector2.new(0.5, 0)
titlePill.Position = UDim2.new(0.5, 0, 0, 16)
titlePill.Size = UDim2.new(0, 360, 0, 36)
titlePill.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
titlePill.BackgroundTransparency = 0.25
titlePill.TextColor3 = Color3.fromRGB(255, 230, 110)
titlePill.Font = Enum.Font.FredokaOne
titlePill.TextSize = 20
titlePill.Text = Config.GAME_TITLE
titlePill.Parent = screenGui
local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 12)
titleCorner.Parent = titlePill

local hintLabel = Instance.new("TextLabel")
hintLabel.AnchorPoint = Vector2.new(0.5, 0)
hintLabel.Position = UDim2.new(0.5, 0, 0, 56)
hintLabel.Size = UDim2.new(0, 420, 0, 22)
hintLabel.BackgroundTransparency = 1
hintLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
hintLabel.TextStrokeTransparency = 0.45
hintLabel.Font = Enum.Font.GothamBold
hintLabel.TextSize = 13
hintLabel.Text = "A/D เดิน · Space กระโดด · เล็งเมาส์แล้วคลิกค้างชาร์จยิง (Phase 1 Prototype)"
hintLabel.Parent = screenGui

local resetButton = Instance.new("TextButton")
resetButton.AnchorPoint = Vector2.new(1, 0)
resetButton.Position = UDim2.new(1, -18, 0, 16)
resetButton.Size = UDim2.new(0, 128, 0, 38)
resetButton.BackgroundColor3 = Color3.fromRGB(230, 82, 62)
resetButton.TextColor3 = Color3.fromRGB(255, 255, 255)
resetButton.Font = Enum.Font.GothamBold
resetButton.TextSize = 15
resetButton.Text = "รีเซ็ตเกาะ"
resetButton.AutoButtonColor = true
resetButton.Parent = screenGui
local resetCorner = Instance.new("UICorner")
resetCorner.CornerRadius = UDim.new(0, 10)
resetCorner.Parent = resetButton

resetButton.Activated:Connect(function()
	resetRemote:FireServer()
end)

-- Bottom power bar + mobile fire button
local barBg = Instance.new("Frame")
barBg.AnchorPoint = Vector2.new(0.5, 1)
barBg.Position = UDim2.new(0.5, 0, 1, -26)
barBg.Size = UDim2.new(0, 240, 0, 18)
barBg.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
barBg.BackgroundTransparency = 0.2
barBg.Parent = screenGui
local barBgCorner = Instance.new("UICorner")
barBgCorner.CornerRadius = UDim.new(1, 0)
barBgCorner.Parent = barBg

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(255, 190, 50)
barFill.BorderSizePixel = 0
barFill.Parent = barBg
local barFillCorner = Instance.new("UICorner")
barFillCorner.CornerRadius = UDim.new(1, 0)
barFillCorner.Parent = barFill

local fireBtn = Instance.new("TextButton")
fireBtn.AnchorPoint = Vector2.new(1, 1)
fireBtn.Position = UDim2.new(1, -22, 1, -22)
fireBtn.Size = UDim2.new(0, 112, 0, 52)
fireBtn.BackgroundColor3 = Color3.fromRGB(255, 128, 35)
fireBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
fireBtn.Font = Enum.Font.FredokaOne
fireBtn.TextSize = 22
fireBtn.Text = "บึ้ม!"
fireBtn.Visible = UserInputService.TouchEnabled
fireBtn.Parent = screenGui
local fireCorner = Instance.new("UICorner")
fireCorner.CornerRadius = UDim.new(0, 14)
fireCorner.Parent = fireBtn

-- Aim arc preview dots (local only)
local previewFolder = Instance.new("Folder")
previewFolder.Name = "AimPreview"
previewFolder.Parent = workspace

local dots: { BasePart } = {}
for i = 1, Config.BAZOOKA.PREVIEW_DOTS do
	local dot = Instance.new("Part")
	dot.Shape = Enum.PartType.Ball
	local size = math.max(0.35, 0.9 - i * 0.04)
	dot.Size = Vector3.new(size, size, size)
	dot.Material = Enum.Material.Neon
	dot.Color = Color3.fromRGB(255, 235, 110)
	dot.Transparency = math.clamp(0.15 + i * 0.05, 0.15, 0.85)
	dot.Anchored = true
	dot.CanCollide = false
	dot.CanQuery = false
	dot.Parent = previewFolder
	table.insert(dots, dot)
end

local function releaseShot()
	if not isCharging then
		return
	end
	isCharging = false
	local powerToSend = math.max(Config.BAZOOKA.MIN_POWER, chargePower)
	fireRemote:FireServer(aimDir, powerToSend)
	chargePower = 0
	barFill.Size = UDim2.new(0, 0, 1, 0)
end

-- Desktop input: hold Left Mouse Button to charge, release to fire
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

-- Mobile button charge & release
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

explosionFXRemote.OnClientEvent:Connect(function(_pos: Vector3, radius: number)
	shakeIntensity = math.max(shakeIntensity, math.clamp(radius * 0.12, 0.8, 2.2))
end)

local function updateAimFromScreenPos(screenPos: Vector2, hrpPos: Vector3)
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	if math.abs(ray.Direction.Z) < 0.0001 then
		return
	end
	local t = (Config.PLANE_Z - ray.Origin.Z) / ray.Direction.Z
	local worldPoint = ray.Origin + ray.Direction * t
	local origin = Vector3.new(hrpPos.X, hrpPos.Y + 1.5, Config.PLANE_Z)
	local delta = Vector2.new(worldPoint.X - origin.X, worldPoint.Y - origin.Y)
	if delta.Magnitude > 0.5 then
		aimDir = delta.Unit
	end
end

local function updateAimFromPointer(hrpPos: Vector3)
	updateAimFromScreenPos(UserInputService:GetMouseLocation(), hrpPos)
end

-- Allow touch drag anywhere outside UI buttons to aim on mobile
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

RunService.RenderStepped:Connect(function(dt)
	camera.CameraType = Enum.CameraType.Scriptable

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	if hrp then
		local targetFocus = Vector3.new(hrp.Position.X, math.max(hrp.Position.Y, -6) + Config.CAMERA_OFFSET_Y, Config.PLANE_Z)
		camFocus = camFocus:Lerp(targetFocus, math.clamp(dt * 6, 0, 1))

		if not UserInputService.TouchEnabled then
			updateAimFromPointer(hrp.Position)
		end

		if isCharging then
			chargePower = math.min(1, chargePower + Config.BAZOOKA.CHARGE_RATE * dt)
			barFill.Size = UDim2.new(chargePower, 0, 1, 0)
			barFill.BackgroundColor3 = Color3.fromRGB(255, math.floor(220 - chargePower * 150), 40)
		end

		-- Draw predicted arc
		local cfg = Config.BAZOOKA
		local displayPower = if isCharging then chargePower else 0.5
		local speed = cfg.MIN_SPEED + (cfg.MAX_SPEED - cfg.MIN_SPEED) * displayPower
		local startPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 1.5, Config.PLANE_Z) + Vector3.new(aimDir.X, aimDir.Y, 0) * 3.5
		local vx = aimDir.X * speed
		local vy = aimDir.Y * speed
		for i, dot in dots do
			local t = i * cfg.PREVIEW_STEP
			local px = startPos.X + vx * t
			local py = startPos.Y + vy * t - 0.5 * cfg.GRAVITY * t * t
			dot.Position = Vector3.new(px, py, Config.PLANE_Z)
			dot.Color = if isCharging then Color3.fromRGB(255, 110, 50) else Color3.fromRGB(255, 235, 110)
		end
	end

	-- Apply brief camera shake on explosion
	local shakeOffset = Vector3.zero
	if shakeIntensity > 0.02 then
		shakeOffset = Vector3.new(
			(math.random() - 0.5) * 2 * shakeIntensity,
			(math.random() - 0.5) * 2 * shakeIntensity,
			0
		)
		shakeIntensity = math.max(0, shakeIntensity - dt * 6)
	end

	local camPos = Vector3.new(camFocus.X, camFocus.Y, Config.PLANE_Z + Config.CAMERA_Z) + shakeOffset
	camera.CFrame = CFrame.lookAt(camPos, camFocus + shakeOffset)
end)
