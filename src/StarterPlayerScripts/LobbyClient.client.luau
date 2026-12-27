-- Walkable Lobby Client UI: Profile (Name + Coins + Rank), Mode/Play Picker (1v1 / FFA 4-8),
-- Skin Shop, Weapon Shop, Wardrobe, Rank Leaderboard Modal, and ProximityPrompt integration.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LobbyConfig = require(Shared:WaitForChild("LobbyConfig"))
local UITheme = require(Shared:WaitForChild("UITheme"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))

local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
local getLobbyDataRF = remotes:WaitForChild(Config.REMOTE_GET_LOBBY_DATA) :: RemoteFunction
local spinWheelRF = remotes:WaitForChild("SpinLuckyWheel", 10) :: RemoteFunction?
local lobbyUpdatedRE = remotes:WaitForChild(Config.REMOTE_LOBBY_UPDATED) :: RemoteEvent
local shopActionRE = remotes:WaitForChild(Config.REMOTE_SHOP_ACTION) :: RemoteEvent
local queueActionRE = remotes:WaitForChild(Config.REMOTE_QUEUE_ACTION) :: RemoteEvent
local openZoneRE = remotes:WaitForChild(Config.REMOTE_OPEN_ZONE) :: RemoteEvent

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Local cached state (server is always the source of truth)
local profile: any = {
	Coins = LobbyConfig.STARTING_COINS,
	Wins = 0,
	Matches = 0,
	RankPoints = LobbyConfig.STARTING_RP,
	OwnedSkins = { classic = true },
	EquippedSkin = "classic",
	OwnedWeapons = { w_classic = true },
	EquippedWeaponSkin = "w_classic",
	OwnedHats = { none = true },
	EquippedHat = "none",
	OwnedAuras = { none = true },
	EquippedAura = "none",
	OwnedExplosions = { exp_classic = true },
	EquippedExplosionSkin = "exp_classic",
	OwnedGravestones = { grave_classic = true },
	EquippedGravestoneSkin = "grave_classic",
}
local leaderboard: { any } = {}
local queueState: any = { Counts = {}, Countdowns = {}, Names = {} }
local nextFreeSpinAtClock = 0 -- os.clock() timestamp when next free Lucky Wheel spin unlocks
local wheelSpinning = false
local wheelCurrentAngle = 0
local wheelWorldBaseCF: CFrame? = nil
local wheelWorldRef: Model? = nil
local activeModal: string? = nil -- "Play" | "SkinShop" | "WeaponShop" | "Wardrobe" | "Leaderboard" | "LuckyWheel"
local playTab = "solo" -- "solo" | "team"
local wardrobeTab = "skin" -- "skin" | "hat" | "aura" | "weapon"

-- ==========================================================
-- ScreenGui Root (CoreUISafeInsets + ResetOnSpawn = false)
-- ==========================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BoomLobbyHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 10
screenGui.Parent = playerGui

local root = Instance.new("Frame")
root.Name = "Root"
root.Size = UDim2.fromScale(1, 1)
root.BackgroundTransparency = 1
root.Parent = screenGui

-- ==========================================================
-- Top-Left Profile Card (Player Name, Rank, Coins)
-- ==========================================================
local profileCard = Instance.new("Frame")
profileCard.Name = "ProfileCard"
profileCard.Position = UDim2.fromOffset(12, 10)
profileCard.Size = UDim2.fromOffset(296, 76)
profileCard.BackgroundColor3 = UITheme.Colors.Surface
profileCard.BackgroundTransparency = 0.08
profileCard.Parent = root
UITheme.addCorner(profileCard, UITheme.Radii.Medium)
UITheme.addStroke(profileCard, UITheme.Colors.StrokeGold, 1.8, 0.25)

local avatarBadge = Instance.new("Frame")
avatarBadge.Position = UDim2.fromOffset(10, 10)
avatarBadge.Size = UDim2.fromOffset(56, 56)
avatarBadge.BackgroundColor3 = UITheme.Colors.AccentBlue
avatarBadge.BorderSizePixel = 0
avatarBadge.Parent = profileCard
UITheme.addCorner(avatarBadge, UITheme.Radii.Pill)
UITheme.addStroke(avatarBadge, UITheme.Colors.TextPrimary, 2, 0.35)

local avatarInitial = Instance.new("TextLabel")
avatarInitial.Size = UDim2.fromScale(1, 1)
avatarInitial.BackgroundTransparency = 1
avatarInitial.Font = UITheme.Fonts.Display
avatarInitial.TextSize = 28
avatarInitial.TextColor3 = UITheme.Colors.TextPrimary
avatarInitial.Text = string.upper(string.sub(player.DisplayName, 1, 1))
avatarInitial.Parent = avatarBadge

local nameLabel = Instance.new("TextLabel")
nameLabel.Position = UDim2.fromOffset(76, 8)
nameLabel.Size = UDim2.new(1, -86, 0, 26)
nameLabel.BackgroundTransparency = 1
nameLabel.Font = UITheme.Fonts.Display
nameLabel.TextSize = 22
nameLabel.TextXAlignment = Enum.TextXAlignment.Left
nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
nameLabel.TextColor3 = UITheme.Colors.TextPrimary
nameLabel.Text = player.DisplayName
nameLabel.Parent = profileCard

local rankBadge = Instance.new("TextLabel")
rankBadge.Position = UDim2.fromOffset(76, 36)
rankBadge.Size = UDim2.fromOffset(108, 28)
rankBadge.BackgroundColor3 = UITheme.Colors.SurfaceSoft
rankBadge.Font = UITheme.Fonts.Body
rankBadge.TextSize = 15
rankBadge.TextColor3 = UITheme.Colors.AccentGold
rankBadge.Text = "บรอนซ์ • 120 RP"
rankBadge.Parent = profileCard
UITheme.addCorner(rankBadge, UITheme.Radii.Small)

local function addBorderStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = UITheme.addStroke(parent, color, thickness, transparency)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	return s
end

local coinsPill = Instance.new("TextLabel")
coinsPill.Position = UDim2.fromOffset(190, 36)
coinsPill.Size = UDim2.fromOffset(96, 28)
coinsPill.BackgroundColor3 = Color3.fromRGB(58, 46, 18)
coinsPill.Font = UITheme.Fonts.Display
coinsPill.TextSize = 16
coinsPill.TextColor3 = UITheme.Colors.AccentGold
coinsPill.Text = "1,500 ฿"
coinsPill.Parent = profileCard
UITheme.addCorner(coinsPill, UITheme.Radii.Small)
addBorderStroke(coinsPill, UITheme.Colors.AccentGold, 1.3, 0.35)

-- Home Hub Title Banner (top-center, clearly frames the Lobby as the game's main front page!)
local hubBanner = Instance.new("Frame")
hubBanner.Name = "HubTitleBanner"
hubBanner.AnchorPoint = Vector2.new(0.5, 0)
hubBanner.Position = UDim2.new(0.5, 0, 0, 10)
hubBanner.Size = UDim2.fromOffset(338, 52)
hubBanner.BackgroundColor3 = UITheme.Colors.Surface
hubBanner.BackgroundTransparency = 0.08
hubBanner.Parent = root
UITheme.addCorner(hubBanner, UITheme.Radii.Medium)
UITheme.addStroke(hubBanner, UITheme.Colors.StrokeGold, 2.0, 0.2)

local hubBannerTitle = Instance.new("TextLabel")
hubBannerTitle.Size = UDim2.new(1, -16, 0, 28)
hubBannerTitle.Position = UDim2.fromOffset(8, 3)
hubBannerTitle.BackgroundTransparency = 1
hubBannerTitle.Font = UITheme.Fonts.Display
hubBannerTitle.TextSize = 22
hubBannerTitle.TextColor3 = UITheme.Colors.AccentGold
hubBannerTitle.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
hubBannerTitle.TextStrokeTransparency = 0.15
hubBannerTitle.Text = Config.GAME_TITLE
hubBannerTitle.Parent = hubBanner

local hubBannerSub = Instance.new("TextLabel")
hubBannerSub.Size = UDim2.new(1, -16, 0, 18)
hubBannerSub.Position = UDim2.fromOffset(8, 30)
hubBannerSub.BackgroundTransparency = 1
hubBannerSub.Font = UITheme.Fonts.Body
hubBannerSub.TextSize = 14
hubBannerSub.TextColor3 = UITheme.Colors.TextMuted
hubBannerSub.Text = "หน้าหลักล็อบบี้ • เลือกโหมดหรือเดินชมร้านค้า"
hubBannerSub.Parent = hubBanner

-- Top-Right Live Queue Status Pill
local queuePill = Instance.new("Frame")
queuePill.Name = "QueueStatus"
queuePill.AnchorPoint = Vector2.new(1, 0)
queuePill.Position = UDim2.new(1, -12, 0, 10)
queuePill.Size = UDim2.fromOffset(252, 50)
queuePill.BackgroundColor3 = UITheme.Colors.Surface
queuePill.BackgroundTransparency = 0.08
queuePill.Visible = false
queuePill.Parent = root
UITheme.addCorner(queuePill, UITheme.Radii.Medium)
UITheme.addStroke(queuePill, UITheme.Colors.AccentBlue, 2, 0.15)

local queueStatusText = Instance.new("TextLabel")
queueStatusText.Position = UDim2.fromOffset(12, 0)
queueStatusText.Size = UDim2.new(1, -84, 1, 0)
queueStatusText.BackgroundTransparency = 1
queueStatusText.Font = UITheme.Fonts.Display
queueStatusText.TextSize = 17
queueStatusText.TextXAlignment = Enum.TextXAlignment.Left
queueStatusText.TextColor3 = UITheme.Colors.TextPrimary
queueStatusText.Text = "กำลังรอคิว..."
queueStatusText.Parent = queuePill

local leaveQueueBtn = Instance.new("TextButton")
leaveQueueBtn.AnchorPoint = Vector2.new(1, 0.5)
leaveQueueBtn.Position = UDim2.new(1, -8, 0.5, 0)
leaveQueueBtn.Size = UDim2.fromOffset(64, 32)
leaveQueueBtn.BackgroundColor3 = UITheme.Colors.Danger
leaveQueueBtn.Font = UITheme.Fonts.Body
leaveQueueBtn.TextSize = 15
leaveQueueBtn.TextColor3 = UITheme.Colors.TextPrimary
leaveQueueBtn.Text = "ยกเลิก"
leaveQueueBtn.Parent = queuePill
UITheme.addCorner(leaveQueueBtn, UITheme.Radii.Small)
leaveQueueBtn.Activated:Connect(function()
	queueActionRE:FireServer("leave")
end)

-- ==========================================================
-- Toast Banner (top-center feedback)
-- ==========================================================
local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 14)
toast.Size = UDim2.fromOffset(360, 42)
toast.BackgroundColor3 = UITheme.Colors.Surface
toast.BackgroundTransparency = 0.08
toast.Font = UITheme.Fonts.Display
toast.TextSize = 19
toast.TextColor3 = UITheme.Colors.AccentLime
toast.Visible = false
toast.ZIndex = 30
toast.Parent = root
UITheme.addCorner(toast, UITheme.Radii.Medium)
addBorderStroke(toast, UITheme.Colors.AccentLime, 1.8, 0.25)

local toastToken = 0
local function showToast(msg: string, isError: boolean?)
	toastToken += 1
	local myToken = toastToken
	toast.Text = msg
	toast.TextColor3 = if isError then Color3.fromRGB(255, 112, 98) else UITheme.Colors.AccentLime
	toast.Visible = true
	task.delay(2.4, function()
		if toastToken == myToken then
			toast.Visible = false
		end
	end)
end

-- ==========================================================
-- Bottom Lobby Action Dock
-- ==========================================================
local dock = Instance.new("Frame")
dock.Name = "LobbyDock"
dock.AnchorPoint = Vector2.new(0.5, 1)
dock.Position = UDim2.new(0.5, 0, 1, -14)
dock.Size = UDim2.fromOffset(540, 66)
dock.BackgroundColor3 = UITheme.Colors.Surface
dock.BackgroundTransparency = 0.1
dock.Parent = root
UITheme.addCorner(dock, UITheme.Radii.Large)
UITheme.addStroke(dock, UITheme.Colors.Stroke, 1.6, 0.4)
UITheme.addPadding(dock, 8, 8)

local dockList = Instance.new("UIListLayout")
dockList.FillDirection = Enum.FillDirection.Horizontal
dockList.HorizontalAlignment = Enum.HorizontalAlignment.Center
dockList.VerticalAlignment = Enum.VerticalAlignment.Center
dockList.Padding = UDim.new(0, 8)
dockList.Parent = dock

local dockButtons: { [string]: TextButton } = {}
local dockSpecs = {
	{ Id = "Play", Text = "▶ PLAY", Bg = UITheme.Colors.AccentOrange, W = 148, TextSize = 22 },
	{ Id = "WeaponShop", Text = "ร้านอาวุธ", Bg = Color3.fromRGB(218, 128, 42), W = 122, TextSize = 19 },
	{ Id = "Wardrobe", Text = "แต่งตัว", Bg = Color3.fromRGB(134, 78, 224), W = 116, TextSize = 19 },
	{ Id = "Leaderboard", Text = "อันดับ", Bg = Color3.fromRGB(48, 146, 224), W = 114, TextSize = 19 },
}

-- Forward declaration
local openModal: (string?) -> ()

for _, spec in dockSpecs do
	local btn = Instance.new("TextButton")
	btn.Name = spec.Id .. "Btn"
	btn.Size = UDim2.fromOffset(spec.W, 48)
	btn.BackgroundColor3 = spec.Bg
	btn.Font = UITheme.Fonts.Display
	btn.TextSize = spec.TextSize
	btn.TextColor3 = UITheme.Colors.TextPrimary
	btn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	btn.TextStrokeTransparency = 0.25
	btn.Text = spec.Text
	btn.AutoButtonColor = true
	btn.Parent = dock
	UITheme.addCorner(btn, UITheme.Radii.Medium)
	addBorderStroke(btn, UITheme.Colors.TextPrimary, 1.4, 0.72)
	btn.Activated:Connect(function()
		if activeModal == spec.Id then
			openModal(nil)
		else
			openModal(spec.Id)
		end
	end)
	dockButtons[spec.Id] = btn
end

-- Walk hint badge above dock (desktop only)
local walkHint = Instance.new("TextLabel")
walkHint.AnchorPoint = Vector2.new(0.5, 1)
walkHint.Position = UDim2.new(0.5, 0, 1, -86)
walkHint.Size = UDim2.fromOffset(420, 24)
walkHint.BackgroundTransparency = 1
walkHint.Font = UITheme.Fonts.Body
walkHint.TextSize = 16
walkHint.TextColor3 = UITheme.Colors.TextPrimary
walkHint.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
walkHint.TextStrokeTransparency = 0.2
walkHint.Text = "WASD เดินเล่นรอบเกาะ · กด [E] หน้าซุ้มร้าน หรือกดปุ่มด้านล่าง"
walkHint.Parent = root

-- ==========================================================
-- Modal Backdrop & Shell (single-active modal stack!)
-- ==========================================================
local modalOverlay = Instance.new("TextButton")
modalOverlay.Name = "ModalOverlay"
modalOverlay.Size = UDim2.fromScale(1, 1)
modalOverlay.BackgroundColor3 = Color3.fromRGB(8, 12, 22)
modalOverlay.BackgroundTransparency = 0.45
modalOverlay.Text = ""
modalOverlay.AutoButtonColor = false
modalOverlay.Visible = false
modalOverlay.ZIndex = 15
modalOverlay.Parent = root

local modalCard = Instance.new("CanvasGroup")
modalCard.Name = "ModalCard"
modalCard.AnchorPoint = Vector2.new(0.5, 0.5)
modalCard.Position = UDim2.fromScale(0.5, 0.48)
modalCard.Size = UDim2.new(0.86, 0, 0.74, 0)
modalCard.BackgroundColor3 = UITheme.Colors.Surface
modalCard.BorderSizePixel = 0
modalCard.Visible = false
modalCard.ZIndex = 20
modalCard.Parent = root
UITheme.addCorner(modalCard, UITheme.Radii.Large)
UITheme.addStroke(modalCard, UITheme.Colors.StrokeGold, 2.2, 0.2)

local sizeConstraint = Instance.new("UISizeConstraint")
sizeConstraint.MaxSize = Vector2.new(780, 520)
sizeConstraint.MinSize = Vector2.new(320, 320)
sizeConstraint.Parent = modalCard

local modalHeader = Instance.new("Frame")
modalHeader.Size = UDim2.new(1, 0, 0, 58)
modalHeader.BackgroundColor3 = UITheme.Colors.SurfaceElevated
modalHeader.BorderSizePixel = 0
modalHeader.Parent = modalCard

local modalTitle = Instance.new("TextLabel")
modalTitle.Position = UDim2.fromOffset(18, 0)
modalTitle.Size = UDim2.new(1, -180, 1, 0)
modalTitle.BackgroundTransparency = 1
modalTitle.Font = UITheme.Fonts.Display
modalTitle.TextSize = 26
modalTitle.TextXAlignment = Enum.TextXAlignment.Left
modalTitle.TextColor3 = UITheme.Colors.AccentGold
modalTitle.Text = ""
modalTitle.Parent = modalHeader

local modalCoins = Instance.new("TextLabel")
modalCoins.AnchorPoint = Vector2.new(1, 0.5)
modalCoins.Position = UDim2.new(1, -66, 0.5, 0)
modalCoins.Size = UDim2.fromOffset(118, 34)
modalCoins.BackgroundColor3 = Color3.fromRGB(58, 46, 18)
modalCoins.Font = UITheme.Fonts.Display
modalCoins.TextSize = 18
modalCoins.TextColor3 = UITheme.Colors.AccentGold
modalCoins.Text = "1,500 Coins"
modalCoins.Parent = modalHeader
UITheme.addCorner(modalCoins, UITheme.Radii.Small)

local closeBtn = Instance.new("TextButton")
closeBtn.AnchorPoint = Vector2.new(1, 0.5)
closeBtn.Position = UDim2.new(1, -12, 0.5, 0)
closeBtn.Size = UDim2.fromOffset(42, 40)
closeBtn.BackgroundColor3 = UITheme.Colors.Danger
closeBtn.Font = UITheme.Fonts.Display
closeBtn.TextSize = 22
closeBtn.TextColor3 = UITheme.Colors.TextPrimary
closeBtn.Text = "X"
closeBtn.Parent = modalHeader
UITheme.addCorner(closeBtn, UITheme.Radii.Small)

local modalBody = Instance.new("Frame")
modalBody.Position = UDim2.fromOffset(14, 66)
modalBody.Size = UDim2.new(1, -28, 1, -78)
modalBody.BackgroundTransparency = 1
modalBody.Parent = modalCard

local function formatNumber(n: number): string
	local s = tostring(math.floor(n or 0))
	local formatted = s
	while true do
		local count
		formatted, count = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if count == 0 then break end
	end
	return formatted
end

local function refreshProfileHUD()
	local rp = profile.RankPoints or 0
	local rank = LobbyConfig.getRank(rp)
	local coinsStr = formatNumber(profile.Coins or 0)
	rankBadge.Text = string.format("%s • %d RP", rank.Thai, rp)
	rankBadge.TextColor3 = rank.Color
	coinsPill.Text = coinsStr .. " C"
	modalCoins.Text = coinsStr .. " C"

	local skinDef = LobbyConfig.findById(LobbyConfig.SKIN_CATALOG, profile.EquippedSkin)
	if skinDef then
		avatarBadge.BackgroundColor3 = skinDef.Shirt
	end
end

local function refreshQueueHUD()
	local qMode = player:GetAttribute("QueuedMode")
	if typeof(qMode) == "string" and qMode ~= "" then
		local def = LobbyConfig.findById(LobbyConfig.MODES, qMode)
		local count = (queueState.Counts and queueState.Counts[qMode]) or 0
		local cd = queueState.Countdowns and queueState.Countdowns[qMode]
		local maxP = (def and def.MaxPlayers) or LobbyConfig.MAX_ROOM_PLAYERS
		local label = (def and def.ShortName) or qMode
		if cd then
			queueStatusText.Text = string.format("%s (%d/%d) • %ds", label, count, maxP, cd)
		else
			queueStatusText.Text = string.format("%s (%d/%d) รอคน...", label, count, maxP)
		end
		queuePill.Visible = true
	else
		queuePill.Visible = false
	end
end

local function clearModalBody()
	for _, c in modalBody:GetChildren() do
		c:Destroy()
	end
end

-- ==========================================================
-- Renderers for Each Modal View
-- ==========================================================
local function renderCatalogGrid(parent: Frame, category: string, items: { any }, ownedSet: { [string]: boolean }, equippedId: string)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.Parent = parent

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(226, 178)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	local function adjustGrid()
		local w = scroll.AbsoluteSize.X
		local cols = if w < 500 then 2 else 3
		local gap = 12
		local cellW = math.max(146, math.floor((w - gap * (cols + 1)) / cols))
		grid.CellSize = UDim2.fromOffset(cellW, if cols == 2 then 168 else 178)
	end
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(adjustGrid)
	task.defer(adjustGrid)

	local LoadingSkeleton = require(Shared:WaitForChild("LoadingSkeleton"))
	local pendingShopViewports: { () -> () } = {}
	local shopToken = (shared._bsShopTok or 0) + 1
	shared._bsShopTok = shopToken

	for i, item in items do
		local owned = Config.DEV_UNLOCK_ALL or (ownedSet and ownedSet[item.Id] == true)
		local equipped = (equippedId == item.Id)
		local tier = LobbyConfig.getTierInfo(item)

		local card = Instance.new("Frame")
		card.LayoutOrder = i
		card.BackgroundColor3 = UITheme.Colors.SurfaceElevated
		card.BorderSizePixel = 0
		card.Parent = scroll
		UITheme.addCorner(card, UITheme.Radii.Medium)
		UITheme.addStroke(card, if equipped then UITheme.Colors.AccentLime else tier.Color, if equipped then 2.4 else 1.4, if equipped then 0.05 else 0.45)

		-- Swatch or 3D ViewportFrame Preview Area
		local swatch = Instance.new("Frame")
		swatch.Position = UDim2.fromOffset(10, 10)
		swatch.Size = UDim2.new(1, -20, 0, 62)
		swatch.BackgroundColor3 = if (category == "weapon" or category == "explosion" or category == "gravestone")
			then Color3.fromRGB(12, 16, 26)
			else (item.Shirt or item.Primary or item.Color or UITheme.Colors.SurfaceSoft)
		swatch.BorderSizePixel = 0
		swatch.Parent = card
		UITheme.addCorner(swatch, UITheme.Radii.Small)
		UITheme.addStroke(swatch, tier.Color, 1.1, 0.55)

		if category == "weapon" or category == "explosion" or category == "gravestone" then
			local vp = Instance.new("ViewportFrame")
			vp.Size = UDim2.fromScale(1, 1)
			vp.BackgroundTransparency = 1
			vp.Ambient = Color3.fromRGB(182, 194, 218)
			vp.LightColor = Color3.fromRGB(255, 248, 232)
			vp.LightDirection = Vector3.new(-0.9, -1.0, -1.2)
			vp.Parent = swatch

			local skelOv = LoadingSkeleton.addTileOverlay(vp, 5)
			table.insert(pendingShopViewports, function()
				if not vp.Parent or shared._bsShopTok ~= shopToken then return end
				local cam = Instance.new("Camera")
				cam.FieldOfView = 32
				cam.Parent = vp
				vp.CurrentCamera = cam

				local mdl = Instance.new("Model")
				local piv = Instance.new("Part")
				piv.Size = Vector3.new(0.2, 0.2, 0.2)
				piv.Transparency = 1
				piv.Anchored = true
				piv.CanCollide = false
				piv.Parent = mdl
				mdl.PrimaryPart = piv

				if category == "weapon" then
					piv.CFrame = CFrame.Angles(math.rad(-12), math.rad(-22), math.rad(24))
					WeaponModels.buildGeometry(mdl, piv, "Bazooka", item, true)
					cam.CFrame = CFrame.lookAt(Vector3.new(1.0, 0.9, 9.8), Vector3.new(1.0, 0.25, 0))
				elseif category == "explosion" then
					piv.CFrame = CFrame.Angles(math.rad(-8), math.rad(-18), 0)
					WeaponModels.buildExplosionPreview(mdl, piv, item, true)
					cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, 6.2), Vector3.new(0, 0.05, 0))
				else
					piv.CFrame = CFrame.Angles(0, math.rad(-22), 0)
					WeaponModels.buildGravestone(mdl, piv, item.Id, true)
					cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.3, 8.2), Vector3.new(0, 0.45, 0))
				end
				mdl.Parent = vp
				LoadingSkeleton.clearTileOverlay(skelOv)
			end)
		elseif item.Accent or item.Pants then
			local accentBar = Instance.new("Frame")
			accentBar.AnchorPoint = Vector2.new(0, 1)
			accentBar.Position = UDim2.fromScale(0, 1)
			accentBar.Size = UDim2.new(1, 0, 0.34, 0)
			accentBar.BackgroundColor3 = item.Accent or item.Pants
			accentBar.BorderSizePixel = 0
			accentBar.Parent = swatch
			UITheme.addCorner(accentBar, UITheme.Radii.Small)
		end

		local tierBadge = Instance.new("TextLabel")
		tierBadge.AnchorPoint = Vector2.new(1, 0)
		tierBadge.Position = UDim2.new(1, -5, 0, 5)
		tierBadge.Size = UDim2.fromOffset(72, 20)
		tierBadge.BackgroundColor3 = UITheme.Colors.Surface
		tierBadge.BackgroundTransparency = 0.12
		tierBadge.Font = UITheme.Fonts.Display
		tierBadge.TextSize = 11
		tierBadge.TextColor3 = tier.Color
		tierBadge.Text = tier.Symbol .. " " .. tier.Thai
		tierBadge.Parent = swatch
		UITheme.addCorner(tierBadge, UITheme.Radii.Small)

		if item.RobuxPrice ~= nil then
			local rbxBadge = Instance.new("TextLabel")
			rbxBadge.AnchorPoint = Vector2.new(0, 0)
			rbxBadge.Position = UDim2.fromOffset(5, 5)
			rbxBadge.Size = UDim2.fromOffset(54, 20)
			rbxBadge.BackgroundColor3 = if item.RobuxPrice <= 0 then Color3.fromRGB(36, 46, 58)
				elseif item.RobuxPrice >= 450 then Color3.fromRGB(98, 62, 18)
				else Color3.fromRGB(24, 68, 48)
			rbxBadge.Font = UITheme.Fonts.Display
			rbxBadge.TextSize = 11
			rbxBadge.TextColor3 = if item.RobuxPrice <= 0 then Color3.fromRGB(205, 220, 238)
				elseif item.RobuxPrice >= 450 then Color3.fromRGB(255, 226, 108)
				else Color3.fromRGB(118, 255, 168)
			rbxBadge.Text = if item.RobuxPrice <= 0 then "ฟรี" else string.format("R$ %d", item.RobuxPrice)
			rbxBadge.Parent = swatch
			UITheme.addCorner(rbxBadge, UITheme.Radii.Small)
		end

		local itemName = Instance.new("TextLabel")
		itemName.Position = UDim2.fromOffset(10, 74)
		itemName.Size = UDim2.new(1, -20, 0, 26)
		itemName.BackgroundTransparency = 1
		itemName.Font = UITheme.Fonts.Display
		itemName.TextSize = 19
		itemName.TextXAlignment = Enum.TextXAlignment.Left
		itemName.TextTruncate = Enum.TextTruncate.AtEnd
		itemName.TextColor3 = UITheme.Colors.TextPrimary
		itemName.Text = item.Name
		itemName.Parent = card

		local desc = Instance.new("TextLabel")
		desc.Position = UDim2.fromOffset(10, 99)
		desc.Size = UDim2.new(1, -20, 0, 32)
		desc.BackgroundTransparency = 1
		desc.Font = UITheme.Fonts.Body
		desc.TextSize = 14
		desc.TextWrapped = true
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextYAlignment = Enum.TextYAlignment.Top
		desc.TextColor3 = UITheme.Colors.TextMuted
		desc.Text = item.Desc or ""
		desc.Parent = card

		local actionBtn = Instance.new("TextButton")
		actionBtn.AnchorPoint = Vector2.new(0.5, 1)
		actionBtn.Position = UDim2.new(0.5, 0, 1, -10)
		actionBtn.Size = UDim2.new(1, -20, 0, 34)
		actionBtn.Font = UITheme.Fonts.Display
		actionBtn.TextSize = 17
		actionBtn.TextColor3 = UITheme.Colors.TextPrimary
		actionBtn.AutoButtonColor = not equipped
		if equipped then
			actionBtn.Text = "กำลังใส่อยู่"
			actionBtn.BackgroundColor3 = UITheme.Colors.AccentMint
			actionBtn.TextColor3 = UITheme.Colors.Surface
		elseif owned then
			actionBtn.Text = "สวมใส่"
			actionBtn.BackgroundColor3 = UITheme.Colors.AccentBlue
		else
			actionBtn.Text = string.format("ซื้อ %s C", formatNumber(item.Price or 0))
			actionBtn.BackgroundColor3 = UITheme.Colors.AccentOrange
		end
		actionBtn.Parent = card
		UITheme.addCorner(actionBtn, UITheme.Radii.Small)

		actionBtn.Activated:Connect(function()
			if not equipped then
				shopActionRE:FireServer(category, item.Id)
			end
		end)
	end

	-- Gate & stagger 3D shop ViewportFrame builds (3 cards/frame -> ZERO freeze, shimmer until ready!)
	if #pendingShopViewports > 0 then
		local function flushShopViewports()
			if shared._bsShopTok ~= shopToken or not scroll.Parent then return end
			task.spawn(function()
				for idx, fn in pendingShopViewports do
					if shared._bsShopTok ~= shopToken or not scroll.Parent then return end
					fn()
					if idx % 3 == 0 then task.wait() end
				end
			end)
		end
		if LoadingSkeleton.areAssetsReady() then
			flushShopViewports()
		else
			local c1, c2
			local function onReady()
				if LoadingSkeleton.areAssetsReady() then
					if c1 then c1:Disconnect() end
					if c2 then c2:Disconnect() end
					flushShopViewports()
				end
			end
			c1 = ReplicatedStorage:GetAttributeChangedSignal("WeaponMeshesReady"):Connect(onReady)
			c2 = ReplicatedStorage:GetAttributeChangedSignal("SkinMeshesReady"):Connect(onReady)
			scroll.Destroying:Once(function()
				if c1 then c1:Disconnect() end
				if c2 then c2:Disconnect() end
			end)
		end
	end
end

local function renderPlayModal()
	modalTitle.Text = "เลือกโหมดห้อง (สูงสุด 8 คน/ห้อง)"
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = modalBody

	-- Category tabs: แบบเดี่ยว (2 / 4 / 8 คน) & แบบทีม (2vs2 / 3vs3 / 4vs4)
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, 0, 0, 44)
	tabBar.BackgroundTransparency = 1
	tabBar.Parent = modalBody

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.Padding = UDim.new(0, 10)
	tabLayout.Parent = tabBar

	local modeTabs = {
		{ Id = "solo", Label = "แบบเดี่ยว (2 / 4 / 8 คน)", Color = Color3.fromRGB(58, 174, 255) },
		{ Id = "team", Label = "แบบทีม (2vs2 / 3vs3 / 4vs4)", Color = Color3.fromRGB(255, 126, 42) },
	}
	for _, t in modeTabs do
		local selected = (playTab == t.Id)
		local tb = Instance.new("TextButton")
		tb.Size = UDim2.new(0.48, 0, 0, 40)
		tb.BackgroundColor3 = if selected then t.Color else UITheme.Colors.SurfaceSoft
		tb.Font = UITheme.Fonts.Display
		tb.TextSize = 18
		tb.TextColor3 = UITheme.Colors.TextPrimary
		tb.Text = t.Label
		tb.Parent = tabBar
		UITheme.addCorner(tb, UITheme.Radii.Small)
		addBorderStroke(tb, if selected then UITheme.Colors.TextPrimary else UITheme.Colors.Stroke, if selected then 1.8 else 1.0, if selected then 0.15 else 0.72)
		tb.Activated:Connect(function()
			playTab = t.Id
			openModal("Play")
		end)
	end

	-- 3 Mode Cards for the selected category
	local modeRow = Instance.new("Frame")
	modeRow.Size = UDim2.new(1, 0, 0, 268)
	modeRow.BackgroundTransparency = 1
	modeRow.Parent = modalBody

	local rowList = Instance.new("UIListLayout")
	rowList.FillDirection = Enum.FillDirection.Horizontal
	rowList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowList.VerticalAlignment = Enum.VerticalAlignment.Center
	rowList.Padding = UDim.new(0, 10)
	rowList.Parent = modeRow

	local myQueue = player:GetAttribute("QueuedMode")
	for _, m in LobbyConfig.MODES do
		if m.Category ~= playTab then
			continue
		end
		local count = (queueState.Counts and queueState.Counts[m.Id]) or 0
		local cd = queueState.Countdowns and queueState.Countdowns[m.Id]
		local isQueued = (myQueue == m.Id)

		local card = Instance.new("Frame")
		card.Size = UDim2.new(0.32, 0, 1, 0)
		card.BackgroundColor3 = UITheme.Colors.SurfaceElevated
		card.BorderSizePixel = 0
		card.Parent = modeRow
		UITheme.addCorner(card, UITheme.Radii.Large)
		UITheme.addStroke(card, m.Color, if isQueued then 3 else 1.8, if isQueued then 0 else 0.35)

		local bar = Instance.new("Frame")
		bar.Size = UDim2.new(1, 0, 0, 9)
		bar.BackgroundColor3 = m.Color
		bar.BorderSizePixel = 0
		bar.Parent = card
		UITheme.addCorner(bar, UITheme.Radii.Small)

		local capBadge = Instance.new("TextLabel")
		capBadge.AnchorPoint = Vector2.new(0.5, 0)
		capBadge.Position = UDim2.new(0.5, 0, 0, 18)
		capBadge.Size = UDim2.fromOffset(102, 24)
		capBadge.BackgroundColor3 = UITheme.Colors.SurfaceSoft
		capBadge.Font = UITheme.Fonts.Body
		capBadge.TextSize = 14
		capBadge.TextColor3 = m.Color
		capBadge.Text = string.format("สูงสุด %d คน", m.MaxPlayers)
		capBadge.Parent = card
		UITheme.addCorner(capBadge, UITheme.Radii.Pill)

		local mTitle = Instance.new("TextLabel")
		mTitle.Position = UDim2.fromOffset(10, 48)
		mTitle.Size = UDim2.new(1, -20, 0, 34)
		mTitle.BackgroundTransparency = 1
		mTitle.Font = UITheme.Fonts.Display
		mTitle.TextSize = 26
		mTitle.TextColor3 = UITheme.Colors.TextPrimary
		mTitle.Text = m.Name
		mTitle.Parent = card

		local mDesc = Instance.new("TextLabel")
		mDesc.Position = UDim2.fromOffset(12, 84)
		mDesc.Size = UDim2.new(1, -24, 0, 42)
		mDesc.BackgroundTransparency = 1
		mDesc.Font = UITheme.Fonts.Body
		mDesc.TextSize = 15
		mDesc.TextWrapped = true
		mDesc.TextColor3 = UITheme.Colors.TextMuted
		mDesc.Text = m.Description
		mDesc.Parent = card

		local mStats = Instance.new("TextLabel")
		mStats.Position = UDim2.fromOffset(12, 132)
		mStats.Size = UDim2.new(1, -24, 0, 56)
		mStats.BackgroundColor3 = UITheme.Colors.SurfaceSoft
		mStats.Font = UITheme.Fonts.Display
		mStats.TextSize = 16
		mStats.TextColor3 = UITheme.Colors.AccentGold
		mStats.Text = if cd
			then string.format("ในคิว: %d / %d คน\nเริ่มเกมใน %d วิ!", count, m.MaxPlayers, cd)
			else string.format("ในคิว: %d / %d คน\n+%d C  •  +%d RP", count, m.MaxPlayers, m.RewardCoins, m.RewardRP)
		mStats.Parent = card
		UITheme.addCorner(mStats, UITheme.Radii.Small)

		local joinBtn = Instance.new("TextButton")
		joinBtn.AnchorPoint = Vector2.new(0.5, 1)
		joinBtn.Position = UDim2.new(0.5, 0, 1, -16)
		joinBtn.Size = UDim2.new(1, -24, 0, 46)
		joinBtn.BackgroundColor3 = if isQueued then UITheme.Colors.Danger else m.Color
		joinBtn.Font = UITheme.Fonts.Display
		joinBtn.TextSize = 19
		joinBtn.TextColor3 = UITheme.Colors.TextPrimary
		joinBtn.Text = if isQueued then "ออกจากคิว" else "เข้าคิว"
		joinBtn.Parent = card
		UITheme.addCorner(joinBtn, UITheme.Radii.Medium)
		joinBtn.Activated:Connect(function()
			queueActionRE:FireServer("join", m.Id)
		end)
	end

	-- Instant Solo Practice Entry (so testing solo in Studio drops straight into the 2.5D island!)
	local soloCard = Instance.new("Frame")
	soloCard.Size = UDim2.new(1, 0, 0, 74)
	soloCard.BackgroundColor3 = UITheme.Colors.SurfaceElevated
	soloCard.BorderSizePixel = 0
	soloCard.Parent = modalBody
	UITheme.addCorner(soloCard, UITheme.Radii.Medium)
	UITheme.addStroke(soloCard, UITheme.Colors.AccentMint, 1.8, 0.35)

	local soloTxt = Instance.new("TextLabel")
	soloTxt.Position = UDim2.fromOffset(18, 10)
	soloTxt.Size = UDim2.new(1, -220, 1, -20)
	soloTxt.BackgroundTransparency = 1
	soloTxt.Font = UITheme.Fonts.Display
	soloTxt.TextSize = 18
	soloTxt.TextXAlignment = Enum.TextXAlignment.Left
	soloTxt.TextWrapped = true
	soloTxt.TextColor3 = UITheme.Colors.TextPrimary
	soloTxt.Text = "อยากลองยิงเกาะระเบิดเลยไหม?\nกดลงสนามทันทีเพื่อซ้อมอาวุธได้ตลอด"
	soloTxt.Parent = soloCard

	local soloBtn = Instance.new("TextButton")
	soloBtn.AnchorPoint = Vector2.new(1, 0.5)
	soloBtn.Position = UDim2.new(1, -16, 0.5, 0)
	soloBtn.Size = UDim2.fromOffset(184, 48)
	soloBtn.BackgroundColor3 = UITheme.Colors.AccentMint
	soloBtn.Font = UITheme.Fonts.Display
	soloBtn.TextSize = 19
	soloBtn.TextColor3 = UITheme.Colors.Surface
	soloBtn.Text = "ลงสนามทันที (Solo)"
	soloBtn.Parent = soloCard
	UITheme.addCorner(soloBtn, UITheme.Radii.Medium)
	soloBtn.Activated:Connect(function()
		openModal(nil)
		queueActionRE:FireServer("solo", "Solo")
	end)
end

local function renderWardrobeModal()
	modalTitle.Text = "ห้องแต่งตัว"

	local tabRow = Instance.new("Frame")
	tabRow.Size = UDim2.new(1, 0, 0, 42)
	tabRow.BackgroundTransparency = 1
	tabRow.Parent = modalBody

	local tabList = Instance.new("UIListLayout")
	tabList.FillDirection = Enum.FillDirection.Horizontal
	tabList.Padding = UDim.new(0, 8)
	tabList.Parent = tabRow

	local tabs = {
		{ Id = "skin", Label = "ตัวละคร" },
		{ Id = "hat", Label = "หมวก" },
		{ Id = "aura", Label = "ออร่า" },
		{ Id = "weapon", Label = "อาวุธ" },
		{ Id = "explosion", Label = "ระเบิด" },
		{ Id = "gravestone", Label = "หลุมศพ" },
	}
	for _, t in tabs do
		local selected = (wardrobeTab == t.Id)
		local tb = Instance.new("TextButton")
		tb.Size = UDim2.fromOffset(112, 38)
		tb.BackgroundColor3 = if selected then Color3.fromRGB(134, 78, 224) else UITheme.Colors.SurfaceSoft
		tb.Font = UITheme.Fonts.Display
		tb.TextSize = 16
		tb.TextColor3 = UITheme.Colors.TextPrimary
		tb.Text = t.Label
		tb.Parent = tabRow
		UITheme.addCorner(tb, UITheme.Radii.Small)
		tb.Activated:Connect(function()
			wardrobeTab = t.Id
			openModal("Wardrobe")
		end)
	end

	local gridHolder = Instance.new("Frame")
	gridHolder.Position = UDim2.fromOffset(0, 50)
	gridHolder.Size = UDim2.new(1, 0, 1, -50)
	gridHolder.BackgroundTransparency = 1
	gridHolder.Parent = modalBody

	if wardrobeTab == "hat" then
		renderCatalogGrid(gridHolder, "hat", LobbyConfig.HAT_CATALOG, profile.OwnedHats, profile.EquippedHat)
	elseif wardrobeTab == "aura" then
		renderCatalogGrid(gridHolder, "aura", LobbyConfig.AURA_CATALOG, profile.OwnedAuras, profile.EquippedAura)
	elseif wardrobeTab == "weapon" then
		renderCatalogGrid(gridHolder, "weapon", LobbyConfig.WEAPON_SHOP_CATALOG, profile.OwnedWeapons, profile.EquippedWeaponSkin)
	elseif wardrobeTab == "explosion" then
		renderCatalogGrid(gridHolder, "explosion", LobbyConfig.EXPLOSION_CATALOG, profile.OwnedExplosions, profile.EquippedExplosionSkin)
	elseif wardrobeTab == "gravestone" then
		renderCatalogGrid(gridHolder, "gravestone", LobbyConfig.GRAVESTONE_CATALOG, profile.OwnedGravestones, profile.EquippedGravestoneSkin)
	else
		renderCatalogGrid(gridHolder, "skin", LobbyConfig.SKIN_CATALOG, profile.OwnedSkins, profile.EquippedSkin)
	end
end

local function renderLeaderboardModal()
	modalTitle.Text = "อันดับแร้งค์ผู้เล่น BOOM SQUAD"

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 36)
	header.BackgroundColor3 = UITheme.Colors.SurfaceSoft
	header.BorderSizePixel = 0
	header.Parent = modalBody
	UITheme.addCorner(header, UITheme.Radii.Small)

	local cols = {
		{ "#", 0.02, 0.08, Enum.TextXAlignment.Center },
		{ "ชื่อผู้เล่น", 0.11, 0.35, Enum.TextXAlignment.Left },
		{ "แร้งค์", 0.47, 0.18, Enum.TextXAlignment.Center },
		{ "RP", 0.66, 0.12, Enum.TextXAlignment.Center },
		{ "ชนะ", 0.79, 0.09, Enum.TextXAlignment.Center },
		{ "Coins", 0.89, 0.10, Enum.TextXAlignment.Center },
	}
	for _, c in cols do
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromScale(c[2], 0)
		lbl.Size = UDim2.fromScale(c[3], 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Display
		lbl.TextSize = 17
		lbl.TextColor3 = UITheme.Colors.TextMuted
		lbl.TextXAlignment = c[4]
		lbl.Text = c[1]
		lbl.Parent = header
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(0, 44)
	scroll.Size = UDim2.new(1, 0, 1, -44)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.Parent = modalBody

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroll

	if #leaderboard == 0 then
		require(Shared:WaitForChild("LoadingSkeleton")).buildListSkeleton(scroll, 6)
		return
	end

	for i, e in leaderboard do
		local isMe = (not e.IsBot and e.UserId == player.UserId)
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -6, 0, 46)
		row.BackgroundColor3 = if isMe
			then Color3.fromRGB(34, 62, 54)
			elseif i == 1 then Color3.fromRGB(168, 126, 22)  -- Gold (สีทอง)
			elseif i == 2 then Color3.fromRGB(116, 128, 146) -- Silver (สีเงิน)
			elseif i == 3 then Color3.fromRGB(136, 76, 38)   -- Copper/Bronze (สีทองแดง)
			else UITheme.Colors.SurfaceElevated
		row.BorderSizePixel = 0
		row.Parent = scroll
		UITheme.addCorner(row, UITheme.Radii.Small)
		if isMe or i <= 3 then
			local strokeCol = if isMe
				then UITheme.Colors.AccentMint
				elseif i == 1 then Color3.fromRGB(255, 224, 92)
				elseif i == 2 then Color3.fromRGB(234, 242, 252)
				else Color3.fromRGB(238, 162, 104)
			UITheme.addStroke(row, strokeCol, 1.8, 0.2)
		end

		local function addCell(text: string, x: number, w: number, color: Color3, align: Enum.TextXAlignment?)
			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromScale(x, 0)
			lbl.Size = UDim2.fromScale(w, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = UITheme.Fonts.Display
			lbl.TextSize = 18
			lbl.TextColor3 = color
			lbl.TextStrokeColor3 = Color3.fromRGB(18, 20, 28)
			lbl.TextStrokeTransparency = 0.25
			lbl.TextXAlignment = align or Enum.TextXAlignment.Center
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Text = text
			lbl.Parent = row
		end

		local rankCol = if i == 1
			then Color3.fromRGB(255, 236, 128)
			elseif i == 2 then Color3.fromRGB(242, 248, 255)
			elseif i == 3 then Color3.fromRGB(255, 202, 152)
			else UITheme.Colors.TextPrimary
		addCell(if i == 1 then "1st" elseif i == 2 then "2nd" elseif i == 3 then "3rd" else ("#" .. i), 0.02, 0.08, rankCol)
		addCell(if e.IsBot then (e.Name .. " [AI]") elseif isMe then (e.Name .. " (คุณ)") else e.Name, 0.11, 0.35, if isMe then UITheme.Colors.AccentMint else UITheme.Colors.TextPrimary, Enum.TextXAlignment.Left)
		addCell(e.RankThai or "บรอนซ์", 0.47, 0.18, e.RankColor or UITheme.Colors.TextPrimary)
		addCell(tostring(e.RankPoints or 0), 0.66, 0.12, UITheme.Colors.AccentGold)
		addCell(tostring(e.Wins or 0), 0.79, 0.09, UITheme.Colors.TextPrimary)
		addCell(formatNumber(e.Coins or 0), 0.89, 0.10, Color3.fromRGB(255, 224, 118))
	end
end

local function renderLuckyWheelModal()
	modalTitle.Text = "วงล้อนำโชค • สุ่มของรางวัล"

	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = modalBody

	local prizes = LobbyConfig.WHEEL_PRIZES
	local count = #prizes
	local stepDeg = 360 / count

	-- Left: Big colorful 2D spinning wheel!
	local wheelBox = Instance.new("Frame")
	wheelBox.AnchorPoint = Vector2.new(0, 0.5)
	wheelBox.Position = UDim2.new(0.04, 0, 0.5, 0)
	wheelBox.Size = UDim2.fromOffset(332, 332)
	wheelBox.BackgroundTransparency = 1
	wheelBox.Parent = holder

	local outerRim = Instance.new("Frame")
	outerRim.Size = UDim2.fromScale(1, 1)
	outerRim.BackgroundColor3 = Color3.fromRGB(255, 212, 58)
	outerRim.BorderSizePixel = 0
	outerRim.Parent = wheelBox
	UITheme.addCorner(outerRim, UDim.new(0.5, 0))
	UITheme.addStroke(outerRim, Color3.fromRGB(48, 60, 88), 6, 0)

	local wheelDisc = Instance.new("Frame")
	wheelDisc.AnchorPoint = Vector2.new(0.5, 0.5)
	wheelDisc.Position = UDim2.fromScale(0.5, 0.5)
	wheelDisc.Size = UDim2.fromOffset(304, 304)
	wheelDisc.BackgroundColor3 = Color3.fromRGB(36, 46, 72)
	wheelDisc.BorderSizePixel = 0
	wheelDisc.ClipsDescendants = true
	wheelDisc.Rotation = wheelCurrentAngle
	wheelDisc.Parent = wheelBox
	UITheme.addCorner(wheelDisc, UDim.new(0.5, 0))

	for i, prize in prizes do
		local angDeg = (i - 1) * stepDeg
		local rad = math.rad(angDeg - 90)
		local patch = Instance.new("Frame")
		patch.AnchorPoint = Vector2.new(0.5, 0.5)
		patch.Position = UDim2.fromScale(0.5 + math.cos(rad) * 0.31, 0.5 + math.sin(rad) * 0.31)
		patch.Size = UDim2.fromOffset(88, 70)
		patch.Rotation = angDeg
		patch.BackgroundColor3 = prize.Color
		patch.BorderSizePixel = 0
		patch.Parent = wheelDisc
		UITheme.addCorner(patch, UDim.new(0, 12))
		UITheme.addStroke(patch, Color3.fromRGB(246, 248, 252), 2.5, 0.1)

		local lbl = Instance.new("TextLabel")
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Position = UDim2.fromScale(0.5, 0.5)
		lbl.Size = UDim2.fromScale(0.92, 0.62)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Display
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.TextStrokeColor3 = Color3.fromRGB(18, 18, 26)
		lbl.TextStrokeTransparency = 0
		lbl.Text = prize.Label
		lbl.Parent = patch
	end

	local hub = Instance.new("Frame")
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	hub.Size = UDim2.fromOffset(66, 66)
	hub.BackgroundColor3 = Color3.fromRGB(246, 86, 148)
	hub.BorderSizePixel = 0
	hub.ZIndex = 4
	hub.Parent = wheelBox
	UITheme.addCorner(hub, UDim.new(0.5, 0))
	UITheme.addStroke(hub, Color3.fromRGB(255, 212, 58), 4, 0)

	local hubTxt = Instance.new("TextLabel")
	hubTxt.Size = UDim2.fromScale(1, 1)
	hubTxt.BackgroundTransparency = 1
	hubTxt.Font = UITheme.Fonts.Display
	hubTxt.TextSize = 18
	hubTxt.TextColor3 = Color3.new(1, 1, 1)
	hubTxt.Text = "SPIN"
	hubTxt.Parent = hub

	-- Fixed red/gold pointer at 12 o'clock
	local ptr = Instance.new("Frame")
	ptr.AnchorPoint = Vector2.new(0.5, 0.5)
	ptr.Position = UDim2.new(0.5, 0, 0, 6)
	ptr.Size = UDim2.fromOffset(28, 28)
	ptr.Rotation = 45
	ptr.BackgroundColor3 = Color3.fromRGB(246, 58, 68)
	ptr.BorderSizePixel = 0
	ptr.ZIndex = 6
	ptr.Parent = wheelBox
	UITheme.addStroke(ptr, Color3.fromRGB(255, 224, 72), 3, 0)

	-- Right: Info panel, prize result banner & spin button!
	local info = Instance.new("Frame")
	info.AnchorPoint = Vector2.new(1, 0.5)
	info.Position = UDim2.new(0.97, 0, 0.5, 0)
	info.Size = UDim2.new(0.46, 0, 0.88, 0)
	info.BackgroundColor3 = UITheme.Colors.SurfaceElevated
	info.BorderSizePixel = 0
	info.Parent = holder
	UITheme.addCorner(info, UITheme.Radii.Medium)
	UITheme.addStroke(info, Color3.fromRGB(246, 86, 148), 2, 0.25)

	local infoTitle = Instance.new("TextLabel")
	infoTitle.Position = UDim2.fromOffset(16, 16)
	infoTitle.Size = UDim2.new(1, -32, 0, 34)
	infoTitle.BackgroundTransparency = 1
	infoTitle.Font = UITheme.Fonts.Display
	infoTitle.TextSize = 24
	infoTitle.TextColor3 = UITheme.Colors.AccentGold
	infoTitle.Text = "รางวัลสูงสุด 1,000 C!"
	infoTitle.Parent = info

	local prizeListLbl = Instance.new("TextLabel")
	prizeListLbl.Position = UDim2.fromOffset(16, 56)
	prizeListLbl.Size = UDim2.new(1, -32, 0, 128)
	prizeListLbl.BackgroundColor3 = UITheme.Colors.SurfaceSoft
	prizeListLbl.Font = UITheme.Fonts.Body
	prizeListLbl.TextSize = 16
	prizeListLbl.TextColor3 = UITheme.Colors.TextPrimary
	prizeListLbl.TextWrapped = true
	prizeListLbl.Text = "• เหรียญ: 50 / 100 / 150 / 300 / 500 C\n• แจ็คพอต: 1,000 Coins!\n• แต้มแร้งค์: +20 RP / +50 RP\n\nหมุนฟรีทุก 30 นาที · หรือใช้ 150 C/ครั้ง"
	prizeListLbl.Parent = info
	UITheme.addCorner(prizeListLbl, UITheme.Radii.Small)

	local resultBanner = Instance.new("TextLabel")
	resultBanner.Position = UDim2.fromOffset(16, 198)
	resultBanner.Size = UDim2.new(1, -32, 0, 48)
	resultBanner.BackgroundColor3 = Color3.fromRGB(36, 46, 72)
	resultBanner.Font = UITheme.Fonts.Display
	resultBanner.TextSize = 20
	resultBanner.TextColor3 = UITheme.Colors.AccentLime
	resultBanner.Text = "พร้อมหมุนลุ้นรางวัล!"
	resultBanner.Parent = info
	UITheme.addCorner(resultBanner, UITheme.Radii.Small)

	local spinBtn = Instance.new("TextButton")
	spinBtn.AnchorPoint = Vector2.new(0.5, 1)
	spinBtn.Position = UDim2.new(0.5, 0, 1, -24)
	spinBtn.Size = UDim2.new(1, -32, 0, 56)
	spinBtn.Font = UITheme.Fonts.Display
	spinBtn.TextSize = 22
	spinBtn.TextColor3 = Color3.new(1, 1, 1)
	spinBtn.Parent = info
	UITheme.addCorner(spinBtn, UITheme.Radii.Medium)

	local cooldownLbl = Instance.new("TextLabel")
	cooldownLbl.AnchorPoint = Vector2.new(0.5, 1)
	cooldownLbl.Position = UDim2.new(0.5, 0, 1, -4)
	cooldownLbl.Size = UDim2.new(1, -32, 0, 18)
	cooldownLbl.BackgroundTransparency = 1
	cooldownLbl.Font = UITheme.Fonts.Body
	cooldownLbl.TextSize = 13
	cooldownLbl.TextColor3 = UITheme.Colors.TextMuted
	cooldownLbl.Text = ""
	cooldownLbl.Parent = info

	local function refreshSpinBtn()
		local rem = math.max(0, math.ceil(nextFreeSpinAtClock - os.clock()))
		if wheelSpinning then
			spinBtn.BackgroundColor3 = Color3.fromRGB(96, 102, 118)
			spinBtn.Text = "กำลังหมุน..."
			spinBtn.Active = false
		elseif rem <= 0 then
			spinBtn.BackgroundColor3 = Color3.fromRGB(48, 196, 128)
			spinBtn.Text = "หมุนฟรีเลย!"
			spinBtn.Active = true
			cooldownLbl.Text = "สิทธิ์หมุนฟรีพร้อมใช้"
		else
			spinBtn.BackgroundColor3 = Color3.fromRGB(238, 148, 36)
			spinBtn.Text = string.format("หมุนสุ่ม (%d Coins)", LobbyConfig.WHEEL_SPIN_COST)
			spinBtn.Active = true
			cooldownLbl.Text = string.format("หมุนฟรีอีกครั้งใน %02d:%02d", math.floor(rem / 60), rem % 60)
		end
	end
	refreshSpinBtn()

	task.spawn(function()
		while activeModal == "LuckyWheel" and spinBtn.Parent do
			task.wait(0.5)
			if not wheelSpinning then
				refreshSpinBtn()
			end
		end
	end)

	spinBtn.Activated:Connect(function()
		if wheelSpinning or not spinWheelRF then
			return
		end
		wheelSpinning = true
		resultBanner.Text = "กำลังเสี่ยงดวง..."
		resultBanner.TextColor3 = UITheme.Colors.AccentGold
		refreshSpinBtn()

		local ok, res = pcall(function()
			return spinWheelRF:InvokeServer()
		end)
		if not ok or type(res) ~= "table" or not res.Ok then
			wheelSpinning = false
			local msg = (type(res) == "table" and res.Message) or "หมุนไม่สำเร็จ กรุณาลองใหม่"
			resultBanner.Text = msg
			resultBanner.TextColor3 = Color3.fromRGB(255, 112, 98)
			showToast(msg, true)
			refreshSpinBtn()
			return
		end

		if type(res.NextFreeIn) == "number" then
			nextFreeSpinAtClock = os.clock() + res.NextFreeIn
		end

		-- Compute exact final wheel rotation so winning slice stops dead-center under 12 o'clock pointer!
		local idx = res.Index or 1
		local sliceAngle = (idx - 1) * stepDeg
		local targetMod = (360 - sliceAngle) % 360
		local curMod = wheelCurrentAngle % 360
		local delta = (targetMod - curMod) % 360
		local finalAngle = wheelCurrentAngle + 360 * 5 + delta

		local tw = TweenService:Create(wheelDisc, TweenInfo.new(3.2, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), { Rotation = finalAngle })
		tw:Play()
		tw.Completed:Wait()

		wheelCurrentAngle = finalAngle % 360
		wheelSpinning = false
		if type(res.Profile) == "table" then
			profile = res.Profile
			refreshProfileHUD()
		end
		local msg = res.Message or "ได้รับรางวัลแล้ว!"
		if resultBanner.Parent then
			resultBanner.Text = "🎉 " .. msg
			resultBanner.TextColor3 = UITheme.Colors.AccentLime
			refreshSpinBtn()
		end
		showToast("วงล้อนำโชค: " .. msg, false)
	end)
end

local modalTween: Tween? = nil
openModal = function(modalId: string?)
	activeModal = modalId
	if modalTween then
		modalTween:Cancel()
		modalTween = nil
	end

	if not modalId then
		modalOverlay.Visible = false
		if GuiService.ReducedMotionEnabled then
			modalCard.GroupTransparency = 1
			modalCard.Visible = false
			return
		end
		local tw = TweenService:Create(modalCard, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 1 })
		modalTween = tw
		tw.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed and activeModal == nil then
				modalCard.Visible = false
			end
		end)
		tw:Play()
		return
	end

	clearModalBody()
	if modalId == "Play" then
		renderPlayModal()
	elseif modalId == "SkinShop" then
		modalTitle.Text = "ร้านค้าสกินตัวละคร"
		renderCatalogGrid(modalBody, "skin", LobbyConfig.SKIN_CATALOG, profile.OwnedSkins, profile.EquippedSkin)
	elseif modalId == "WeaponShop" then
		modalTitle.Text = "ร้านค้าอาวุธ & สกินอาวุธ"
		renderCatalogGrid(modalBody, "weapon", LobbyConfig.WEAPON_SHOP_CATALOG, profile.OwnedWeapons, profile.EquippedWeaponSkin)
	elseif modalId == "Wardrobe" then
		renderWardrobeModal()
	elseif modalId == "Leaderboard" then
		renderLeaderboardModal()
	elseif modalId == "LuckyWheel" then
		renderLuckyWheelModal()
	end

	modalOverlay.Visible = true
	modalCard.Visible = true
	if GuiService.ReducedMotionEnabled then
		modalCard.GroupTransparency = 0
	else
		modalCard.GroupTransparency = 1
		local tw = TweenService:Create(modalCard, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { GroupTransparency = 0 })
		modalTween = tw
		tw:Play()
	end
end

closeBtn.Activated:Connect(function()
	openModal(nil)
end)
modalOverlay.Activated:Connect(function()
	openModal(nil)
end)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not gameProcessed and input.KeyCode == Enum.KeyCode.Escape and activeModal then
		openModal(nil)
	end
end)

-- ==========================================================
-- Responsive & GameState Visibility Switching
-- ==========================================================
local function applyResponsive()
	local narrow = root.AbsoluteSize.X < UITheme.Breakpoints.NarrowWidth
	dock.Size = if narrow then UDim2.new(1, -18, 0, 56) else UDim2.fromOffset(666, 66)
	local widths = if narrow then { Play = 92, SkinShop = 68, WeaponShop = 68, Wardrobe = 62, Leaderboard = 58 } else { Play = 148, SkinShop = 118, WeaponShop = 118, Wardrobe = 112, Leaderboard = 110 }
	for id, btn in dockButtons do
		btn.Size = UDim2.fromOffset(widths[id] or 96, if narrow then 42 else 48)
		btn.TextSize = if narrow then 14 else (if id == "Play" then 22 else 19)
	end
	walkHint.Visible = (not narrow) and (UserInputService.PreferredInput ~= Enum.PreferredInput.Touch)
	profileCard.Size = if narrow then UDim2.fromOffset(236, 68) else UDim2.fromOffset(296, 76)
	hubBanner.Visible = false -- Keep center skyline wide open so BOOM SQUAD • PLAY gate shines!
end

-- Golden-hour cinematic lighting mood for the Lobby Meadow (automatically restores Match defaults!)
local function ensureSunRays(): SunRaysEffect
	local sr = Lighting:FindFirstChild("BoomLobbySunRays") :: SunRaysEffect?
	if not sr then
		sr = Instance.new("SunRaysEffect")
		sr.Name = "BoomLobbySunRays"
		sr.Parent = Lighting
	end
	return sr
end

local function applyLightingMood(inLobby: boolean)
	local atmo = Lighting:FindFirstChild("BoomAtmosphere") :: Atmosphere?
	local cc = Lighting:FindFirstChild("BoomColorGrade") :: ColorCorrectionEffect?
	local bloom = Lighting:FindFirstChild("BoomBloom") :: BloomEffect?
	local sunRays = ensureSunRays()
	if inLobby then
		Lighting.ClockTime = 17.08
		Lighting.GeographicLatitude = 22
		Lighting.Brightness = 2.85
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.28
		Lighting.ColorShift_Top = Color3.fromRGB(255, 212, 146)
		Lighting.ColorShift_Bottom = Color3.fromRGB(36, 52, 44)
		Lighting.Ambient = Color3.fromRGB(48, 62, 54)
		Lighting.OutdoorAmbient = Color3.fromRGB(76, 98, 82)
		if atmo then
			atmo.Color = Color3.fromRGB(246, 212, 168)
			atmo.Decay = Color3.fromRGB(142, 168, 178)
			atmo.Glare = 0.25
			atmo.Haze = 0.85
			atmo.Density = 0.26
		end
		if cc then
			cc.TintColor = Color3.fromRGB(255, 242, 216)
			cc.Saturation = 0.14
			cc.Contrast = 0.18
			cc.Brightness = -0.02
		end
		if bloom then
			bloom.Intensity = 0.22
			bloom.Size = 20
			bloom.Threshold = 1.45
		end
		sunRays.Enabled = true
		sunRays.Intensity = 0.14
		sunRays.Spread = 0.55
	else
		Lighting.ClockTime = 14.0
		Lighting.Brightness = 2.4
		Lighting.ShadowSoftness = 0.35
		Lighting.ColorShift_Top = Color3.new(0, 0, 0)
		Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
		Lighting.Ambient = Color3.fromRGB(107, 122, 143)
		Lighting.OutdoorAmbient = Color3.fromRGB(148, 173, 204)
		if atmo then
			atmo.Color = Color3.fromRGB(168, 224, 255)
			atmo.Decay = Color3.fromRGB(122, 194, 252)
			atmo.Glare = 0.12
			atmo.Haze = 0.5
			atmo.Density = 0.2
		end
		if cc then
			cc.TintColor = Color3.fromRGB(255, 252, 242)
			cc.Saturation = 0.28
			cc.Contrast = 0.14
			cc.Brightness = 0.02
		end
		if bloom then
			bloom.Intensity = 0.42
			bloom.Size = 22
			bloom.Threshold = 1.35
		end
		sunRays.Enabled = false
	end
end

local function applyGameState()
	local inLobby = (player:GetAttribute("GameState") ~= "Match")
	screenGui.Enabled = inLobby
	applyLightingMood(inLobby)
	if not inLobby then
		openModal(nil)
	else
		refreshProfileHUD()
		refreshQueueHUD()
	end
end

root:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyResponsive)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyResponsive)
player:GetAttributeChangedSignal("GameState"):Connect(applyGameState)
player:GetAttributeChangedSignal("QueuedMode"):Connect(function()
	refreshQueueHUD()
	if activeModal == "Play" then
		openModal("Play")
	end
end)

-- ==========================================================
-- Network Listeners & Initial Sync
-- ==========================================================
lobbyUpdatedRE.OnClientEvent:Connect(function(kind: string, payload: any, msg: any, ok: any)
	if kind == "profile" and type(payload) == "table" then
		profile = payload
		refreshProfileHUD()
		if activeModal == "SkinShop" or activeModal == "WeaponShop" or activeModal == "Wardrobe" then
			openModal(activeModal)
		end
		if typeof(msg) == "string" and msg ~= "" then
			showToast(msg, ok == false)
		end
	elseif kind == "queues" and type(payload) == "table" then
		queueState = payload
		refreshQueueHUD()
		if activeModal == "Play" then
			openModal("Play")
		end
	elseif kind == "leaderboard" and type(payload) == "table" then
		leaderboard = payload
		if activeModal == "Leaderboard" then
			openModal("Leaderboard")
		end
	elseif kind == "toast" and typeof(payload) == "string" then
		showToast(payload, false)
	end
end)

openZoneRE.OnClientEvent:Connect(function(zoneId: any)
	if player:GetAttribute("GameState") == "Lobby" and typeof(zoneId) == "string" then
		if zoneId == "PlaySolo" then
			playTab = "solo"
			openModal("Play")
		elseif zoneId == "PlayTeam" then
			playTab = "team"
			openModal("Play")
		else
			openModal(zoneId)
		end
	end
end)

task.spawn(function()
	local ok, data = pcall(function()
		return getLobbyDataRF:InvokeServer()
	end)
	if ok and type(data) == "table" then
		if type(data.Profile) == "table" then profile = data.Profile end
		if type(data.Leaderboard) == "table" then leaderboard = data.Leaderboard end
		if type(data.Queues) == "table" then queueState = data.Queues end
		if type(data.NextFreeSpinIn) == "number" then
			nextFreeSpinAtClock = os.clock() + data.NextFreeSpinIn
		end
	end
	refreshProfileHUD()
	refreshQueueHUD()
end)

-- ==========================================================
-- Ambient Roaming Boom Squad Critters (Lobby-only, 60fps client-side inchworm animation!)
-- Original cartoon mascots inspired by playful boom-game energy, holding real Boom Squad weapons.
-- ==========================================================
local critterFolder: Folder? = nil

local function makeCritterPart(parent: Instance, name: string, size: Vector3, color: Color3, mat: Enum.Material?, ellipsoid: boolean?, castShadow: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = castShadow == true
	if ellipsoid then
		local sm = Instance.new("SpecialMesh")
		sm.MeshType = Enum.MeshType.Sphere
		sm.Parent = p
	end
	p.Parent = parent
	return p
end

local function buildWeaponProp(parent: Instance, weaponId: string): { { Part: Part, Offset: CFrame } }
	local parts: { { Part: Part, Offset: CFrame } } = {}
	local function add(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material?, ellipsoid: boolean?)
		local p = makeCritterPart(parent, name, size, color, mat, ellipsoid, false)
		table.insert(parts, { Part = p, Offset = offset })
		return p
	end

	if weaponId == "Bazooka" then
		-- Chunky Boom Squad bazooka held on the right side
		add("BazTube", Vector3.new(0.72, 0.72, 2.5), CFrame.new(0, 0, -0.25), Color3.fromRGB(82, 122, 58), Enum.Material.SmoothPlastic, true)
		add("BazMuzzle", Vector3.new(0.84, 0.84, 0.36), CFrame.new(0, 0, -1.38), Color3.fromRGB(250, 198, 52), Enum.Material.Metal, true)
		add("BazRear", Vector3.new(0.80, 0.80, 0.34), CFrame.new(0, 0, 0.92), Color3.fromRGB(62, 72, 52), Enum.Material.Metal, true)
		add("BazTip", Vector3.new(0.50, 0.50, 0.60), CFrame.new(0, 0, -1.62), Color3.fromRGB(242, 78, 44), Enum.Material.Neon, true)
		add("BazGrip", Vector3.new(0.28, 0.62, 0.32), CFrame.new(0, -0.45, 0.0) * CFrame.Angles(math.rad(-16), 0, 0), Color3.fromRGB(64, 48, 36), Enum.Material.Wood, false)
	elseif weaponId == "Grenade" then
		-- Faceted chunky green grenade + pale-blue spoon + metal pull ring
		add("GrenBody", Vector3.new(1.02, 1.18, 1.02), CFrame.new(0, 0, 0), Color3.fromRGB(88, 168, 54), Enum.Material.SmoothPlastic, true)
		add("GrenBelt", Vector3.new(1.10, 0.22, 1.10), CFrame.new(0, 0.04, 0), Color3.fromRGB(68, 134, 42), Enum.Material.SmoothPlastic, true)
		add("GrenNeck", Vector3.new(0.46, 0.34, 0.46), CFrame.new(0, 0.62, 0), Color3.fromRGB(62, 118, 38), Enum.Material.Metal, true)
		add("GrenSpoon", Vector3.new(0.22, 0.84, 0.16), CFrame.new(-0.36, 0.30, -0.18) * CFrame.Angles(0, 0, math.rad(22)), Color3.fromRGB(142, 206, 232), Enum.Material.Metal, false)
		add("GrenRing", Vector3.new(0.48, 0.48, 0.14), CFrame.new(0.22, 0.66, -0.26), Color3.fromRGB(192, 224, 240), Enum.Material.Metal, true)
	elseif weaponId == "Bat" then
		-- Warm wooden/gold baseball bat angled cheekily upward
		add("BatHandle", Vector3.new(0.28, 0.90, 0.28), CFrame.new(0, 0.0, 0) * CFrame.Angles(math.rad(-22), 0, math.rad(-14)), Color3.fromRGB(242, 238, 226), Enum.Material.SmoothPlastic, true)
		add("BatShaft", Vector3.new(0.44, 1.95, 0.44), CFrame.new(0.22, 0.95, -0.36) * CFrame.Angles(math.rad(-22), 0, math.rad(-14)), Color3.fromRGB(214, 148, 66), Enum.Material.Wood, true)
		add("BatBand", Vector3.new(0.50, 0.22, 0.50), CFrame.new(0.38, 1.55, -0.58) * CFrame.Angles(math.rad(-22), 0, math.rad(-14)), Color3.fromRGB(255, 206, 52), Enum.Material.Metal, true)
	elseif weaponId == "Grapple" then
		-- Compact hook-launcher with bright cyan claw
		add("GrapBody", Vector3.new(0.56, 0.58, 1.55), CFrame.new(0, 0, -0.15), Color3.fromRGB(82, 92, 108), Enum.Material.Metal, false)
		add("GrapTip", Vector3.new(0.76, 0.24, 0.62), CFrame.new(0, 0, -1.02), Color3.fromRGB(78, 232, 255), Enum.Material.Neon, false)
		add("GrapProng", Vector3.new(0.24, 0.72, 0.55), CFrame.new(0, 0, -1.06), Color3.fromRGB(78, 232, 255), Enum.Material.Neon, false)
	elseif weaponId == "JetBooster" then
		-- Twin playful mini booster canisters
		add("JetL", Vector3.new(0.46, 1.15, 0.46), CFrame.new(-0.28, 0.1, 0), Color3.fromRGB(242, 122, 42), Enum.Material.Metal, true)
		add("JetR", Vector3.new(0.46, 1.15, 0.46), CFrame.new(0.28, 0.1, 0), Color3.fromRGB(242, 122, 42), Enum.Material.Metal, true)
		add("JetGlowL", Vector3.new(0.34, 0.42, 0.34), CFrame.new(-0.28, -0.58, 0), Color3.fromRGB(92, 232, 255), Enum.Material.Neon, true)
		add("JetGlowR", Vector3.new(0.34, 0.42, 0.34), CFrame.new(0.28, -0.58, 0), Color3.fromRGB(92, 232, 255), Enum.Material.Neon, true)
	else -- WarpPad
		-- Floating glowing mini warp disc
		add("WarpRing", Vector3.new(1.18, 0.22, 1.18), CFrame.new(0, 0.2, -0.2), Color3.fromRGB(68, 224, 255), Enum.Material.Neon, true)
		add("WarpCore", Vector3.new(0.66, 0.30, 0.66), CFrame.new(0, 0.24, -0.2), Color3.fromRGB(255, 226, 98), Enum.Material.Neon, true)
	end
	return parts
end

local function initLobbyCritters()
	if critterFolder then
		critterFolder:Destroy()
		critterFolder = nil
	end

	local origin = LobbyConfig.LOBBY_ORIGIN
	local folder = Instance.new("Folder")
	folder.Name = "LobbyCritters"
	folder.Parent = workspace
	critterFolder = folder

	local zPlay = LobbyConfig.ZONES.Play.Offset
	local zPrac = LobbyConfig.ZONES.Practice.Offset
	local zWheel = LobbyConfig.ZONES.LuckyWheel.Offset
	local zWeap = LobbyConfig.ZONES.WeaponShop.Offset
	local zWard = LobbyConfig.ZONES.Wardrobe.Offset
	local zLead = LobbyConfig.ZONES.Leaderboard.Offset

	-- Generous exclusion circles covering EVERY enlarged building, console, torpedo, grenade, bat, mirror, crate & barrel!
	local noGoBooths = {
		{ Pos = Vector2.new(zPlay.X, zPlay.Z), R = 34 },           -- Enlarged Main Warp Gate + torpedoes
		{ Pos = Vector2.new(zPlay.X - 24, zPlay.Z + 11), R = 16 }, -- SOLO Mode Console + Aura Ring
		{ Pos = Vector2.new(zPlay.X + 24, zPlay.Z + 11), R = 16 }, -- TEAM Mode Console + Aura Ring
		{ Pos = Vector2.new(zPrac.X, zPrac.Z), R = 22 },           -- Practice Solo Gate + mini torpedoes
		{ Pos = Vector2.new(zWheel.X, zWheel.Z), R = 22 },         -- Lucky Spin Wheel + stand
		{ Pos = Vector2.new(zWeap.X, zWeap.Z), R = 31 },           -- Enlarged Weapon Shop + crates/barrel/rack
		{ Pos = Vector2.new(zWard.X, zWard.Z), R = 26 },           -- Enlarged Wardrobe + Hollywood mirror
		{ Pos = Vector2.new(zLead.X, zLead.Z), R = 26 },           -- Leaderboard + twin Giant Grenades
		{ Pos = Vector2.new(76, 28), R = 26 },                     -- Champion Podium + twin Giant Bats
	}
	local treeObstacles: { { Pos: Vector2, R: number } } = {}
	local trackedTrees: { [Model]: boolean } = {}

	local function isFreeSpot(v: Vector2, extraMargin: number?): boolean
		local pad = extraMargin or 0
		if v.Magnitude > (112 - pad) then
			return false
		end
		for _, z in noGoBooths do
			if (v - z.Pos).Magnitude < (z.R + pad) then
				return false
			end
		end
		for _, tr in treeObstacles do
			if (v - tr.Pos).Magnitude < (tr.R + pad) then
				return false
			end
		end
		return true
	end

	-- 10 cheeky critters with 6 UNMISTAKABLE cartoon emotional faces (all starting strictly in open meadow!)
	local specs = {
		{ Weapon = "Bazooka", Color = Color3.fromRGB(252, 186, 152), Start = Vector2.new(-32, 26), FaceMood = "angry" },      -- W-SW
		{ Weapon = "Grenade", Color = Color3.fromRGB(255, 168, 178), Start = Vector2.new(34, 24), FaceMood = "happy" },       -- E-SE
		{ Weapon = "Bat", Color = Color3.fromRGB(255, 204, 138), Start = Vector2.new(-46, -42), FaceMood = "smug" },          -- NW
		{ Weapon = "Grapple", Color = Color3.fromRGB(248, 176, 146), Start = Vector2.new(38, -32), FaceMood = "surprised" },  -- NE
		{ Weapon = "JetBooster", Color = Color3.fromRGB(252, 198, 166), Start = Vector2.new(18, 86), FaceMood = "excited" },  -- S-E
		{ Weapon = "WarpPad", Color = Color3.fromRGB(244, 162, 168), Start = Vector2.new(-24, 88), FaceMood = "sleepy" },     -- S-W
		{ Weapon = "Bazooka", Color = Color3.fromRGB(255, 212, 158), Start = Vector2.new(52, 72), FaceMood = "smug" },        -- Open SE meadow
		{ Weapon = "Grenade", Color = Color3.fromRGB(250, 178, 156), Start = Vector2.new(-52, 74), FaceMood = "surprised" },  -- Open SW meadow
		{ Weapon = "Bat", Color = Color3.fromRGB(252, 190, 172), Start = Vector2.new(-48, -6), FaceMood = "angry" },          -- Open W plaza
		{ Weapon = "Grapple", Color = Color3.fromRGB(255, 198, 148), Start = Vector2.new(44, 4), FaceMood = "excited" },      -- Open E plaza
	}

	local rng = Random.new(2026)
	local critters: { any } = {}

	for idx, sp in specs do
		local m = Instance.new("Model")
		m.Name = "Critter_" .. sp.Weapon .. "_" .. idx
		m.Parent = folder

		local skin = sp.Color
		local belly = Color3.new(math.min(1, skin.R + 0.08), math.min(1, skin.G + 0.08), math.min(1, skin.B + 0.06))
		local browCol = Color3.fromRGB(56, 34, 24)
		local scale = rng:NextNumber(0.96, 1.14)

		-- Plump upright torso + head column (tall enough to peek clearly above 3D grass!)
		local head = makeCritterPart(m, "Head", Vector3.new(1.85, 2.55, 1.68) * scale, skin, Enum.Material.SmoothPlastic, true, true)
		local bellySeg = makeCritterPart(m, "Belly", Vector3.new(1.82, 1.48, 1.72) * scale, belly, Enum.Material.SmoothPlastic, true, true)
		local tailMid = makeCritterPart(m, "TailMid", Vector3.new(1.52, 1.24, 1.56) * scale, skin, Enum.Material.SmoothPlastic, true, true)
		local tailEnd = makeCritterPart(m, "TailEnd", Vector3.new(1.22, 1.02, 1.38) * scale, belly, Enum.Material.SmoothPlastic, true, false)

		local mood = sp.FaceMood

		-- Crisp vector cartoon SurfaceGui face filling the full round head cleanly (zero protrusion or crowding!)
		local facePlate = makeCritterPart(m, "FacePlate", Vector3.new(1.78, 2.34, 0.04) * scale, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, false)
		facePlate.Transparency = 1

		local fsg = Instance.new("SurfaceGui")
		fsg.Name = "CritterFaceGui"
		fsg.Face = Enum.NormalId.Front
		fsg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		fsg.CanvasSize = Vector2.new(260, 320)
		fsg.LightInfluence = 1
		fsg.Brightness = 1
		fsg.Parent = facePlate

		local fRoot = Instance.new("Frame")
		fRoot.Size = UDim2.fromScale(1, 1)
		fRoot.BackgroundTransparency = 1
		fRoot.Parent = fsg

		local function addUiCorner(parent: Instance, r: UDim)
			local c = Instance.new("UICorner")
			c.CornerRadius = r
			c.Parent = parent
		end
		local function addUiStroke(parent: Instance, col: Color3, thick: number)
			local st = Instance.new("UIStroke")
			st.Color = col
			st.Thickness = thick
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Parent = parent
		end

		local inkCol = Color3.fromRGB(34, 18, 16)
		local browHex = if mood == "angry" then Color3.fromRGB(122, 22, 22) else browCol

		-- Helper: single clean eye with optional flat clipped eyelid & custom pupil
		local function buildEye(cx: number, cy: number, eyeW: number, eyeH: number, isLeft: boolean)
			local eye = Instance.new("Frame")
			eye.AnchorPoint = Vector2.new(0.5, 0.5)
			eye.Position = UDim2.fromScale(cx, cy)
			eye.Size = UDim2.fromOffset(eyeW, eyeH)
			eye.BackgroundColor3 = Color3.fromRGB(254, 255, 255)
			eye.BorderSizePixel = 0
			eye.ClipsDescendants = true
			eye.Parent = fRoot
			addUiCorner(eye, UDim.new(0.5, 0))
			addUiStroke(eye, inkCol, 5)

			if mood == "excited" then
				-- Sparkling golden star pupil!
				local star = Instance.new("TextLabel")
				star.AnchorPoint = Vector2.new(0.5, 0.5)
				star.Position = UDim2.fromScale(0.5, 0.52)
				star.Size = UDim2.fromOffset(eyeW * 0.92, eyeH * 0.78)
				star.BackgroundTransparency = 1
				star.Font = Enum.Font.GothamBlack
				star.TextScaled = true
				star.TextColor3 = Color3.fromRGB(255, 192, 28)
				star.TextStrokeColor3 = inkCol
				star.TextStrokeTransparency = 0
				star.Text = "★"
				star.Parent = eye
			else
				local pupW = if mood == "surprised" then 18 elseif mood == "angry" then 30 else 36
				local pupH = if mood == "surprised" then 22 elseif mood == "angry" then 34 else 42
				local pup = Instance.new("Frame")
				pup.AnchorPoint = Vector2.new(0.5, 0.5)
				pup.Position = UDim2.fromScale(0.5, if mood == "sleepy" then 0.68 else 0.54)
				pup.Size = UDim2.fromOffset(pupW, pupH)
				pup.BackgroundColor3 = if mood == "angry" then Color3.fromRGB(168, 18, 18) else inkCol
				pup.BorderSizePixel = 0
				pup.Parent = eye
				addUiCorner(pup, UDim.new(0.5, 0))

				local shine = Instance.new("Frame")
				shine.Position = UDim2.fromScale(0.18, 0.16)
				shine.Size = UDim2.fromOffset(math.max(8, pupW * 0.34), math.max(8, pupH * 0.30))
				shine.BackgroundColor3 = Color3.new(1, 1, 1)
				shine.BorderSizePixel = 0
				shine.Parent = pup
				addUiCorner(shine, UDim.new(0.5, 0))
			end

			-- Razor-sharp flat clipped eyelids inside the eye boundary (ZERO protruding 3D sausage!)
			if mood == "angry" then
				local lid = Instance.new("Frame")
				lid.AnchorPoint = Vector2.new(0.5, 0.5)
				lid.Position = UDim2.fromScale(0.5, 0.08)
				lid.Size = UDim2.fromOffset(eyeW * 1.4, eyeH * 0.52)
				lid.Rotation = if isLeft then 22 else -22
				lid.BackgroundColor3 = skin
				lid.BorderSizePixel = 0
				lid.Parent = eye
				addUiStroke(lid, inkCol, 4)
			elseif mood == "smug" then
				local lid = Instance.new("Frame")
				lid.AnchorPoint = Vector2.new(0.5, 0)
				lid.Position = UDim2.fromScale(0.5, -0.02)
				lid.Size = UDim2.fromOffset(eyeW * 1.15, eyeH * 0.40)
				lid.BackgroundColor3 = skin
				lid.BorderSizePixel = 0
				lid.Parent = eye
				addUiStroke(lid, inkCol, 4)
			elseif mood == "sleepy" then
				local lid = Instance.new("Frame")
				lid.AnchorPoint = Vector2.new(0.5, 0)
				lid.Position = UDim2.fromScale(0.5, -0.02)
				lid.Size = UDim2.fromOffset(eyeW * 1.15, eyeH * 0.56)
				lid.BackgroundColor3 = skin
				lid.BorderSizePixel = 0
				lid.Parent = eye
				addUiStroke(lid, inkCol, 4)
			end
		end

		local ew = if mood == "surprised" then 96 elseif mood == "excited" then 92 else 88
		local eh = if mood == "surprised" then 118 elseif mood == "excited" then 112 elseif mood == "sleepy" then 94 else 106
		buildEye(0.28, 0.41, ew, eh, true)
		buildEye(0.72, 0.41, ew, eh, false)

		-- Single crisp pair of eyebrows cleanly above the eyes (NEVER double-stacked!)
		local function buildBrow(cx: number, cy: number, bw: number, bh: number, rot: number)
			local br = Instance.new("Frame")
			br.AnchorPoint = Vector2.new(0.5, 0.5)
			br.Position = UDim2.fromScale(cx, cy)
			br.Size = UDim2.fromOffset(bw, bh)
			br.Rotation = rot
			br.BackgroundColor3 = browHex
			br.BorderSizePixel = 0
			br.Parent = fRoot
			addUiCorner(br, UDim.new(0.5, 0))
		end
		if mood == "angry" then
			buildBrow(0.27, 0.18, 92, 22, 22)
			buildBrow(0.73, 0.18, 92, 22, -22)
		elseif mood == "surprised" then
			buildBrow(0.26, 0.12, 82, 16, -18)
			buildBrow(0.74, 0.12, 82, 16, 18)
		elseif mood == "smug" then
			buildBrow(0.27, 0.19, 88, 19, 18)
			buildBrow(0.73, 0.12, 84, 17, -14)
		elseif mood == "sleepy" then
			buildBrow(0.27, 0.21, 78, 15, -16)
			buildBrow(0.73, 0.21, 78, 15, 16)
		elseif mood == "excited" then
			buildBrow(0.26, 0.14, 82, 17, -14)
			buildBrow(0.74, 0.14, 82, 17, 14)
		else -- "happy"
			buildBrow(0.27, 0.16, 80, 16, -10)
			buildBrow(0.73, 0.16, 80, 16, 10)
		end

		-- Rosy pastel blush cheeks for Happy & Excited!
		if mood == "happy" or mood == "excited" then
			for _, bx in { 0.12, 0.88 } do
				local blush = Instance.new("Frame")
				blush.AnchorPoint = Vector2.new(0.5, 0.5)
				blush.Position = UDim2.fromScale(bx, 0.60)
				blush.Size = UDim2.fromOffset(48, 26)
				blush.BackgroundColor3 = Color3.fromRGB(255, 108, 136)
				blush.BackgroundTransparency = 0.2
				blush.BorderSizePixel = 0
				blush.Parent = fRoot
				addUiCorner(blush, UDim.new(0.5, 0))
			end
		end

		-- Crystal-clear vector cartoon mouth tailored uniquely per mood!
		local mouthHolder = Instance.new("Frame")
		mouthHolder.Name = "MouthHolder"
		mouthHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		mouthHolder.Position = UDim2.fromScale(0.5, 0.76)
		mouthHolder.Size = UDim2.fromOffset(178, 98)
		mouthHolder.BackgroundTransparency = 1
		mouthHolder.Parent = fRoot

		if mood == "happy" or mood == "excited" then
			-- Classic crisp D-shaped open happy/laughing smile with white teeth & pink tongue!
			local mw = if mood == "excited" then 156 else 140
			local mh = if mood == "excited" then 84 else 70
			local clip = Instance.new("Frame")
			clip.AnchorPoint = Vector2.new(0.5, 0.5)
			clip.Position = UDim2.fromScale(0.5, 0.5)
			clip.Size = UDim2.fromOffset(mw, mh)
			clip.BackgroundTransparency = 1
			clip.ClipsDescendants = true
			clip.Parent = mouthHolder

			local bowl = Instance.new("Frame")
			bowl.AnchorPoint = Vector2.new(0.5, 1)
			bowl.Position = UDim2.fromScale(0.5, 0.96)
			bowl.Size = UDim2.fromOffset(mw - 4, mh * 1.75)
			bowl.BackgroundColor3 = Color3.fromRGB(132, 24, 34)
			bowl.BorderSizePixel = 0
			bowl.ClipsDescendants = true
			bowl.Parent = clip
			addUiCorner(bowl, UDim.new(0.5, 0))
			addUiStroke(bowl, inkCol, 5)

			-- Flat crisp white upper tooth bar
			local teeth = Instance.new("Frame")
			teeth.AnchorPoint = Vector2.new(0.5, 0)
			teeth.Position = UDim2.fromScale(0.5, 0.44)
			teeth.Size = UDim2.fromScale(0.95, 0.16)
			teeth.BackgroundColor3 = Color3.fromRGB(252, 252, 250)
			teeth.BorderSizePixel = 0
			teeth.Parent = bowl

			-- Cute rounded pink tongue inside bottom
			local tongue = Instance.new("Frame")
			tongue.AnchorPoint = Vector2.new(0.5, 1)
			tongue.Position = UDim2.fromScale(0.5, 1.04)
			tongue.Size = UDim2.fromOffset(mw * 0.62, mh * 0.58)
			tongue.BackgroundColor3 = Color3.fromRGB(255, 114, 142)
			tongue.BorderSizePixel = 0
			tongue.Parent = bowl
			addUiCorner(tongue, UDim.new(0.5, 0))

			-- Crisp black upper lip outline across the clipped top edge of the D-smile!
			local topLip = Instance.new("Frame")
			topLip.AnchorPoint = Vector2.new(0.5, 0)
			topLip.Position = UDim2.fromScale(0.5, 0)
			topLip.Size = UDim2.new(0.96, 0, 0, 5)
			topLip.BackgroundColor3 = inkCol
			topLip.BorderSizePixel = 0
			topLip.ZIndex = 3
			topLip.Parent = clip
			addUiCorner(topLip, UDim.new(0.5, 0))
		elseif mood == "angry" then
			-- Unmistakable downturned frown arch + clenched grit bar!
			local clip = Instance.new("Frame")
			clip.AnchorPoint = Vector2.new(0.5, 0.5)
			clip.Position = UDim2.fromScale(0.5, 0.54)
			clip.Size = UDim2.fromOffset(136, 60)
			clip.BackgroundTransparency = 1
			clip.ClipsDescendants = true
			clip.Parent = mouthHolder

			local frown = Instance.new("Frame")
			frown.AnchorPoint = Vector2.new(0.5, 0)
			frown.Position = UDim2.fromScale(0.5, 0.08)
			frown.Size = UDim2.fromOffset(128, 110)
			frown.BackgroundColor3 = Color3.fromRGB(132, 24, 32)
			frown.BorderSizePixel = 0
			frown.ClipsDescendants = true
			frown.Parent = clip
			addUiCorner(frown, UDim.new(0.5, 0))
			addUiStroke(frown, inkCol, 5)

			-- Sharp clenched teeth line across the frown
			local grit = Instance.new("Frame")
			grit.AnchorPoint = Vector2.new(0.5, 0.5)
			grit.Position = UDim2.fromScale(0.5, 0.24)
			grit.Size = UDim2.fromScale(0.88, 0.16)
			grit.BackgroundColor3 = Color3.fromRGB(252, 250, 244)
			grit.BorderSizePixel = 0
			grit.Parent = frown

			-- Crisp black lower outline closing the downturned frown cleanly!
			local botLip = Instance.new("Frame")
			botLip.AnchorPoint = Vector2.new(0.5, 1)
			botLip.Position = UDim2.fromScale(0.5, 1)
			botLip.Size = UDim2.new(0.94, 0, 0, 5)
			botLip.BackgroundColor3 = inkCol
			botLip.BorderSizePixel = 0
			botLip.ZIndex = 3
			botLip.Parent = clip
			addUiCorner(botLip, UDim.new(0.5, 0))
		elseif mood == "surprised" then
			-- Crisp tall hollow "O" shock mouth!
			local o = Instance.new("Frame")
			o.AnchorPoint = Vector2.new(0.5, 0.5)
			o.Position = UDim2.fromScale(0.5, 0.5)
			o.Size = UDim2.fromOffset(74, 88)
			o.BackgroundColor3 = Color3.fromRGB(118, 22, 32)
			o.BorderSizePixel = 0
			o.Parent = mouthHolder
			addUiCorner(o, UDim.new(0.5, 0))
			addUiStroke(o, inkCol, 5)
		elseif mood == "smug" then
			-- Cheeky slanted cartoon smirk line with corner curl!
			local smirk = Instance.new("Frame")
			smirk.AnchorPoint = Vector2.new(0.5, 0.5)
			smirk.Position = UDim2.fromScale(0.56, 0.46)
			smirk.Size = UDim2.fromOffset(108, 15)
			smirk.Rotation = -14
			smirk.BackgroundColor3 = inkCol
			smirk.BorderSizePixel = 0
			smirk.Parent = mouthHolder
			addUiCorner(smirk, UDim.new(0.5, 0))

			local dimple = Instance.new("Frame")
			dimple.AnchorPoint = Vector2.new(0.5, 0.5)
			dimple.Position = UDim2.fromScale(0.86, 0.32)
			dimple.Size = UDim2.fromOffset(28, 12)
			dimple.Rotation = 38
			dimple.BackgroundColor3 = inkCol
			dimple.BorderSizePixel = 0
			dimple.Parent = mouthHolder
			addUiCorner(dimple, UDim.new(0.5, 0))
		else -- "sleepy"
			-- Tiny relaxed round yawny "o" mouth!
			local yawn = Instance.new("Frame")
			yawn.AnchorPoint = Vector2.new(0.5, 0.5)
			yawn.Position = UDim2.fromScale(0.5, 0.48)
			yawn.Size = UDim2.fromOffset(50, 40)
			yawn.BackgroundColor3 = Color3.fromRGB(122, 36, 44)
			yawn.BorderSizePixel = 0
			yawn.Parent = mouthHolder
			addUiCorner(yawn, UDim.new(0.5, 0))
			addUiStroke(yawn, inkCol, 4)
		end

		-- Instant-read 3D cartoon emotion icon prop on the temple! (Anger mark / Sweat drop / Sleep bubble!)
		local moodIconA: BasePart? = nil
		local moodIconB: BasePart? = nil
		if mood == "angry" then
			moodIconA = makeCritterPart(m, "AngerA", Vector3.new(0.68, 0.18, 0.22) * scale, Color3.fromRGB(255, 58, 48), Enum.Material.Neon, true, false)
			moodIconB = makeCritterPart(m, "AngerB", Vector3.new(0.18, 0.68, 0.22) * scale, Color3.fromRGB(255, 58, 48), Enum.Material.Neon, true, false)
		elseif mood == "surprised" then
			moodIconA = makeCritterPart(m, "SweatDrop", Vector3.new(0.38, 0.68, 0.32) * scale, Color3.fromRGB(88, 212, 255), Enum.Material.Neon, true, false)
		elseif mood == "sleepy" then
			moodIconA = makeCritterPart(m, "SleepBubble", Vector3.new(0.56, 0.56, 0.56) * scale, Color3.fromRGB(168, 228, 255), Enum.Material.SmoothPlastic, true, false)
			moodIconA.Transparency = 0.25
		end

		-- Cute chunky nub hands
		local handL = makeCritterPart(m, "HandL", Vector3.new(0.56, 0.56, 0.60) * scale, skin, Enum.Material.SmoothPlastic, true, false)
		local handR = makeCritterPart(m, "HandR", Vector3.new(0.56, 0.56, 0.60) * scale, skin, Enum.Material.SmoothPlastic, true, false)

		local weaponParts = buildWeaponProp(m, sp.Weapon)

		local function pickTarget(): Vector2
			for _ = 1, 24 do
				local ang = rng:NextNumber(0, math.pi * 2)
				local rad = rng:NextNumber(16, 114)
				local cand = Vector2.new(math.cos(ang) * rad, math.sin(ang) * rad)
				if isFreeSpot(cand) then
					return cand
				end
			end
			return Vector2.new(0, 14)
		end

		table.insert(critters, {
			Pos = sp.Start,
			Target = pickTarget(),
			TargetApple = nil,
			EatingTimer = 0,
			PickTarget = pickTarget,
			Yaw = rng:NextNumber(0, math.pi * 2),
			Phase = rng:NextNumber(0, math.pi * 2),
			Speed = rng:NextNumber(4.4, 6.2),
			CycleHz = rng:NextNumber(2.0, 2.6),
			PauseTimer = rng:NextNumber(0.2, 1.2),
			FaceMood = mood,
			Scale = scale,
			Head = head,
			Belly = bellySeg,
			TailMid = tailMid,
			TailEnd = tailEnd,
			FacePlate = facePlate,
			MouthHolder = mouthHolder,
			MoodIconA = moodIconA,
			MoodIconB = moodIconB,
			HandL = handL,
			HandR = handR,
			WeaponParts = weaponParts,
		})
	end

	local groundRayParams = RaycastParams.new()
	groundRayParams.FilterType = Enum.RaycastFilterType.Include
	groundRayParams.FilterDescendantsInstances = { workspace.Terrain }

	local function getGroundY(worldX: number, worldZ: number): number
		local hit = workspace:Raycast(Vector3.new(worldX, origin.Y + 24, worldZ), Vector3.new(0, -48, 0), groundRayParams)
		if hit then
			return hit.Position.Y
		end
		return origin.Y + 2.0
	end

	-- Track fallen apples placed under apple trees so critters crawl over & munch them!
	type AppleEntry = {
		Model: Model,
		Pos2D: Vector2,
		RespawnTimer: number,
		ClaimedBy: any?,
		EatProgress: number,
		Parts: { BasePart },
		BaseScale: number,
	}
	local appleEntries: { AppleEntry } = {}
	local trackedAppleModels: { [Model]: boolean } = {}
	local scanCooldown = 0

	local function refreshFallenApples()
		local lobbyMap = workspace:FindFirstChild("LobbyMap")
		-- Dynamically register EVERY tree trunk so critters steer around trees too!
		local treeFolder = lobbyMap and lobbyMap:FindFirstChild("ArrangedTrees")
		if treeFolder then
			for _, child in treeFolder:GetChildren() do
				if child:IsA("Model") and not trackedTrees[child] then
					trackedTrees[child] = true
					local cf = child:GetBoundingBox()
					table.insert(treeObstacles, {
						Pos = Vector2.new(cf.Position.X - origin.X, cf.Position.Z - origin.Z),
						R = 3.8,
					})
				end
			end
		end
		local appleFolder = lobbyMap and lobbyMap:FindFirstChild("FallenApples")
		if not appleFolder then
			return
		end
		for _, child in appleFolder:GetChildren() do
			if child:IsA("Model") and not trackedAppleModels[child] then
				local pp = child.PrimaryPart or child:FindFirstChildWhichIsA("BasePart")
				if pp then
					trackedAppleModels[child] = true
					local parts: { BasePart } = {}
					for _, d in child:GetDescendants() do
						if d:IsA("BasePart") then
							table.insert(parts, d)
						end
					end
					table.insert(appleEntries, {
						Model = child,
						Pos2D = Vector2.new(pp.Position.X - origin.X, pp.Position.Z - origin.Z),
						RespawnTimer = 0,
						ClaimedBy = nil,
						EatProgress = 0,
						Parts = parts,
						BaseScale = child:GetScale(),
					})
				end
			end
		end
	end

	local function findAvailableApple(fromPos: Vector2): AppleEntry?
		local candidates: { AppleEntry } = {}
		for _, a in appleEntries do
			if a.Model.Parent and a.RespawnTimer <= 0 and a.ClaimedBy == nil then
				table.insert(candidates, a)
			end
		end
		if #candidates == 0 then
			return nil
		end
		-- Sort-lite: prefer closer apples with slight randomness so worms spread across all trees
		table.sort(candidates, function(a, b)
			return (a.Pos2D - fromPos).Magnitude < (b.Pos2D - fromPos).Magnitude
		end)
		local pickIdx = math.min(#candidates, rng:NextInteger(1, math.min(3, #candidates)))
		return candidates[pickIdx]
	end

	local function setAppleVisible(a: AppleEntry, visible: boolean)
		for _, p in a.Parts do
			p.Transparency = if visible then 0 else 1
		end
	end

	local function spawnEatPopFX(pos: Vector3)
		local host = Instance.new("Part")
		host.Anchored = true
		host.CanCollide = false
		host.CanQuery = false
		host.CanTouch = false
		host.Transparency = 1
		host.Size = Vector3.new(0.4, 0.4, 0.4)
		host.Position = pos
		host.Parent = folder

		local em = Instance.new("ParticleEmitter")
		em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		em.Color = ColorSequence.new(Color3.fromRGB(255, 118, 92), Color3.fromRGB(255, 242, 198))
		em.Size = NumberSequence.new(0.32, 0.05)
		em.Lifetime = NumberRange.new(0.35, 0.6)
		em.Speed = NumberRange.new(3.5, 6.5)
		em.SpreadAngle = Vector2.new(180, 180)
		em.Rate = 0
		em.Parent = host
		em:Emit(10)
		task.delay(0.8, function()
			host:Destroy()
		end)
	end

	RunService.Heartbeat:Connect(function(dt: number)
		local inLobby = (player:GetAttribute("GameState") ~= "Match")
		if folder.Parent ~= (if inLobby then workspace else nil) then
			folder.Parent = if inLobby then workspace else nil
		end
		if not inLobby then
			return
		end

		local clampedDt = math.min(dt, 0.05)

		-- Cached LobbyMap / Portal / LuckyWheel references (ZERO per-frame FindFirstChild overhead!)
		local cachedLM = shared._bsLobbyMapRef
		if not cachedLM or not cachedLM.Parent then
			cachedLM = workspace:FindFirstChild("LobbyMap")
			shared._bsLobbyMapRef = cachedLM
			shared._bsPortalRibbonsRef = nil
			shared._bsSpinWheelRef = nil
		end

		local mdl = shared._bsPortalRibbonsRef
		if cachedLM and (not mdl or not mdl.Parent) then
			local gateModel = cachedLM:FindFirstChild("ArenaWarpGate")
			local pfx = gateModel and gateModel:FindFirstChild("FantasyPortalFX")
			mdl = pfx and pfx:FindFirstChild("PortalRibbons")
			shared._bsPortalRibbonsRef = mdl
		end
		if mdl and mdl:IsA("Model") then
			local cx = mdl:GetAttribute("CX")
			local cy = mdl:GetAttribute("CY")
			local cz = mdl:GetAttribute("CZ")
			local sp = mdl:GetAttribute("SpinSpeed")
			if cx and cy and cz and sp then
				mdl:PivotTo(CFrame.new(cx, cy, cz) * CFrame.Angles(0, 0, os.clock() * sp))
			end
		end

		local spinMdl = shared._bsSpinWheelRef
		if cachedLM and (not spinMdl or not spinMdl.Parent) then
			local wheelParent = cachedLM:FindFirstChild("LuckyWheel")
			spinMdl = wheelParent and wheelParent:FindFirstChild("SpinningWheel")
			shared._bsSpinWheelRef = spinMdl
		end
		if spinMdl and spinMdl:IsA("Model") then
			if wheelWorldRef ~= spinMdl then
				wheelWorldRef = spinMdl
				wheelWorldBaseCF = spinMdl.WorldPivot
			end
			if wheelWorldBaseCF then
				local speed = if wheelSpinning then 5.2 else 0.45
				spinMdl:PivotTo(wheelWorldBaseCF * CFrame.Angles(0, 0, os.clock() * speed))
			end
		end

		-- Periodically discover FallenApples replicated by LobbyBuilder
		scanCooldown -= clampedDt
		if scanCooldown <= 0 then
			scanCooldown = 1.5
			refreshFallenApples()
		end

		-- Tick apple respawn timers
		for i = #appleEntries, 1, -1 do
			local a = appleEntries[i]
			if not a.Model.Parent then
				trackedAppleModels[a.Model] = nil
				table.remove(appleEntries, i)
			elseif a.RespawnTimer > 0 then
				a.RespawnTimer -= clampedDt
				if a.RespawnTimer <= 0 then
					a.EatProgress = 0
					a.ClaimedBy = nil
					pcall(function()
						a.Model:ScaleTo(a.BaseScale)
					end)
					setAppleVisible(a, true)
				end
			end
		end

		for _, c in critters do
			local sc = c.Scale
			local moving = true
			local eating = false

			if c.EatingTimer > 0 then
				-- Happy nom-nom eating animation right in front of the fallen apple!
				eating = true
				moving = false
				c.EatingTimer -= clampedDt
				c.Phase += clampedDt * 15.0
				local ap: AppleEntry? = c.TargetApple
				if ap and ap.Model.Parent then
					local toAp = ap.Pos2D - c.Pos
					if toAp.Magnitude > 0.1 then
						c.Yaw = math.atan2(-toAp.X, -toAp.Y)
					end
					ap.EatProgress = math.min(1, ap.EatProgress + clampedDt / 2.2)
					local shrink = math.max(0.18, 1 - ap.EatProgress * 0.85)
					pcall(function()
						ap.Model:ScaleTo(ap.BaseScale * shrink)
					end)
				end
				if c.EatingTimer <= 0 then
					if ap and ap.Model.Parent then
						setAppleVisible(ap, false)
						local pp = ap.Model.PrimaryPart
						if pp then
							spawnEatPopFX(pp.Position + Vector3.new(0, 0.4, 0))
						end
						ap.RespawnTimer = rng:NextNumber(9.0, 14.0)
						ap.ClaimedBy = nil
					end
					c.TargetApple = nil
					c.PauseTimer = rng:NextNumber(0.5, 1.2)
				end
			elseif c.PauseTimer > 0 then
				c.PauseTimer -= clampedDt
				moving = false
				-- Cute look-around wiggle while pausing
				c.Yaw += math.sin(c.Phase * 0.7) * clampedDt * 0.9
				c.Phase += clampedDt * 3.0
				if c.PauseTimer <= 0 then
					-- 75% chance to go hunt a fallen apple under a tree!
					local ap = if rng:NextNumber(0, 1) < 0.75 then findAvailableApple(c.Pos) else nil
					if ap then
						ap.ClaimedBy = c
						c.TargetApple = ap
						c.Target = ap.Pos2D
					else
						c.TargetApple = nil
						c.Target = c.PickTarget()
					end
				end
			else
				local toGoal = c.Target - c.Pos
				local dist = toGoal.Magnitude
				local reachDist = if c.TargetApple then 2.35 else 2.2
				if dist < reachDist then
					if c.TargetApple and c.TargetApple.Model.Parent and c.TargetApple.RespawnTimer <= 0 then
						c.EatingTimer = 2.2
						eating = true
						moving = false
					else
						c.TargetApple = nil
						c.Target = c.PickTarget()
						c.PauseTimer = rng:NextNumber(0.9, 2.2)
						moving = false
					end
				else
					local desiredYaw = math.atan2(-toGoal.X, -toGoal.Y)
					-- Shortest-angle smooth turn
					local diff = ((desiredYaw - c.Yaw + math.pi) % (math.pi * 2)) - math.pi
					c.Yaw += diff * math.min(1, clampedDt * 4.5)

					c.Phase += clampedDt * c.CycleHz * math.pi * 2
					-- Inchworm surge-and-coil forward speed!
					local surge = 0.35 + 0.65 * math.max(0, math.sin(c.Phase))
					-- Check both next head position AND lookahead bumper so worms & weapons never clip props or trees!
					local dir = toGoal.Unit
					local nextPos = c.Pos + dir * (c.Speed * surge * clampedDt)
					local bumperPos = nextPos + dir * 2.0
					if isFreeSpot(nextPos, 0.8) and isFreeSpot(bumperPos, 0.0) then
						c.Pos = nextPos
					else
						if c.TargetApple then
							c.TargetApple.ClaimedBy = nil
							c.TargetApple = nil
						end
						c.Target = c.PickTarget()
						c.PauseTimer = 0.25
					end
				end
			end

			local arch = if moving then math.max(0, -math.sin(c.Phase)) else 0
			local bob = if eating then math.abs(math.sin(c.Phase)) * 0.16 elseif moving then math.sin(c.Phase) * 0.22 else math.sin(c.Phase) * 0.08
			local stretch = if moving then (0.35 * math.sin(c.Phase)) else 0
			local nod = if eating then math.rad(16 + math.sin(c.Phase) * 14) elseif moving then math.rad(math.sin(c.Phase) * 10) else math.rad(math.sin(c.Phase * 0.8) * 6)
			local browBounce = if eating then math.abs(math.sin(c.Phase)) * 0.12 elseif moving then math.abs(math.sin(c.Phase)) * 0.08 else math.sin(c.Phase) * 0.04

			local worldX = origin.X + c.Pos.X
			local worldZ = origin.Z + c.Pos.Y
			local groundY = getGroundY(worldX, worldZ)
			local baseCF = CFrame.new(worldX, groundY, worldZ) * CFrame.Angles(0, c.Yaw, 0)

			-- Segmented inchworm body trailing behind head (+Z is behind, -Z is forward!)
			local headCF = baseCF * CFrame.new(0, (2.28 + bob) * sc, -0.35 * sc - stretch * 0.25) * CFrame.Angles(nod, 0, 0)
			c.Head.CFrame = headCF

			c.Belly.CFrame = baseCF * CFrame.new(0, (0.80 + arch * 0.55) * sc, 0.32 * sc + stretch * 0.15)
			c.TailMid.CFrame = baseCF * CFrame.new(0, (0.66 + arch * 0.82) * sc, (1.35 - stretch * 0.35) * sc)
			c.TailEnd.CFrame = baseCF * CFrame.new(0, (0.54 + arch * 0.28) * sc, (2.18 - stretch * 0.65) * sc)

			-- Position razor-sharp vector SurfaceGui face flush right across the front of the head!
			local fm = c.FaceMood
			c.FacePlate.CFrame = headCF * CFrame.new(0, 0.04 * sc, -0.855 * sc)
			if eating then
				local chompScale = 0.82 + math.abs(math.sin(c.Phase)) * 0.30
				c.MouthHolder.Size = UDim2.fromOffset(178, math.floor(98 * chompScale))
			else
				c.MouthHolder.Size = UDim2.fromOffset(178, 98)
			end
			if c.MoodIconA then
				if fm == "angry" and c.MoodIconB then
					local pulse = 1 + math.sin(c.Phase * 1.6) * 0.10
					local icCF = headCF * CFrame.new(0.95 * sc, 1.05 * sc, -0.35 * sc) * CFrame.Angles(0, 0, math.rad(18))
					c.MoodIconA.CFrame = icCF
					c.MoodIconB.CFrame = icCF
					c.MoodIconA.Size = Vector3.new(0.68, 0.18, 0.22) * sc * pulse
					c.MoodIconB.Size = Vector3.new(0.18, 0.68, 0.22) * sc * pulse
				elseif fm == "surprised" then
					c.MoodIconA.CFrame = headCF * CFrame.new(-0.98 * sc, 0.72 * sc + math.sin(c.Phase) * 0.08 * sc, -0.35 * sc)
				elseif fm == "sleepy" then
					local puff = 0.85 + math.abs(math.sin(c.Phase * 0.6)) * 0.45
					c.MoodIconA.Size = Vector3.new(0.50, 0.50, 0.50) * sc * puff
					c.MoodIconA.CFrame = headCF * CFrame.new(0.45 * sc, -0.45 * sc, -1.05 * sc)
				end
			end

			-- Cute nub hands holding weapon on the right side
			local wepBob = math.sin(c.Phase + 0.8) * 0.14
			c.HandL.CFrame = headCF * CFrame.new(-1.05 * sc, -0.58 * sc + wepBob * 0.5, -0.45 * sc)
			local handRCF = headCF * CFrame.new(1.12 * sc, (-0.42 + wepBob) * sc, -0.65 * sc) * CFrame.Angles(math.rad(6 * math.sin(c.Phase)), 0, 0)
			c.HandR.CFrame = handRCF

			for _, wp in c.WeaponParts do
				wp.Part.CFrame = handRCF * wp.Offset
			end
		end
	end)
end

applyResponsive()
applyGameState()
initLobbyCritters()

-- Ensure camera & character visibility stay healthy on Lobby spawn (+ concise 1s diagnostic log)
local function checkLobbyCharacter(char: Model)
	task.delay(1.0, function()
		if not char.Parent or player:GetAttribute("GameState") == "Match" then
			return
		end
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local head = char:FindFirstChild("Head") :: BasePart?
		local fb = char:FindFirstChild("FallbackVisual")
		local vis = fb and fb:FindFirstChild("UpperTorso_Vis") :: BasePart?
		local cam = workspace.CurrentCamera
		if fb then
			for _, desc in fb:GetDescendants() do
				if desc:IsA("BasePart") then
					desc.LocalTransparencyModifier = 0
				end
			end
		end
		print(string.format(
			"[BoomSquad] Lobby 1s Check: hrp=%s head=%s(t=%.2f) fb=%s vis=%s(t=%.2f,ltm=%.2f) cam=%s",
			hrp and tostring(hrp.Position) or "nil",
			head and tostring(head.Position) or "nil",
			head and head.Transparency or -1,
			fb and tostring(#fb:GetChildren()) or "nil",
			vis and tostring(vis.Position) or "nil",
			vis and vis.Transparency or -1,
			vis and vis.LocalTransparencyModifier or -1,
			cam and tostring(cam.CFrame.Position) or "nil"
		))
	end)
end

player.CharacterAdded:Connect(checkLobbyCharacter)
if player.Character then
	checkLobbyCharacter(player.Character)
end
