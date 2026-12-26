-- Walkable Lobby Client UI: Profile (Name + Coins + Rank), Mode/Play Picker (1v1 / FFA 4-8),
-- Skin Shop, Weapon Shop, Wardrobe, Rank Leaderboard Modal, and ProximityPrompt integration.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LobbyConfig = require(Shared:WaitForChild("LobbyConfig"))
local UITheme = require(Shared:WaitForChild("UITheme"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))

local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
local getLobbyDataRF = remotes:WaitForChild(Config.REMOTE_GET_LOBBY_DATA) :: RemoteFunction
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
local activeModal: string? = nil -- "Play" | "SkinShop" | "WeaponShop" | "Wardrobe" | "Leaderboard"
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
UITheme.addStroke(coinsPill, UITheme.Colors.AccentGold, 1.3, 0.35)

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
UITheme.addStroke(toast, UITheme.Colors.AccentLime, 1.8, 0.25)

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
dock.Size = UDim2.fromOffset(666, 66)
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
	{ Id = "SkinShop", Text = "ร้านสกิน", Bg = Color3.fromRGB(224, 72, 114), W = 118, TextSize = 19 },
	{ Id = "WeaponShop", Text = "ร้านอาวุธ", Bg = Color3.fromRGB(218, 128, 42), W = 118, TextSize = 19 },
	{ Id = "Wardrobe", Text = "แต่งตัว", Bg = Color3.fromRGB(134, 78, 224), W = 112, TextSize = 19 },
	{ Id = "Leaderboard", Text = "อันดับ", Bg = Color3.fromRGB(48, 146, 224), W = 110, TextSize = 19 },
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
	UITheme.addStroke(btn, UITheme.Colors.TextPrimary, 1.4, 0.72)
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
		UITheme.addStroke(tb, if selected then UITheme.Colors.TextPrimary else UITheme.Colors.Stroke, if selected then 1.8 else 1.0, if selected then 0.15 else 0.72)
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

	for i, e in leaderboard do
		local isMe = (not e.IsBot and e.UserId == player.UserId)
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -6, 0, 46)
		row.BackgroundColor3 = if isMe then Color3.fromRGB(34, 62, 54) elseif i == 1 then Color3.fromRGB(68, 56, 26) else UITheme.Colors.SurfaceElevated
		row.BorderSizePixel = 0
		row.Parent = scroll
		UITheme.addCorner(row, UITheme.Radii.Small)
		if isMe or i <= 3 then
			UITheme.addStroke(row, if isMe then UITheme.Colors.AccentMint else UITheme.Colors.AccentGold, 1.5, 0.3)
		end

		local function addCell(text: string, x: number, w: number, color: Color3, align: Enum.TextXAlignment?)
			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromScale(x, 0)
			lbl.Size = UDim2.fromScale(w, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = UITheme.Fonts.Display
			lbl.TextSize = 18
			lbl.TextColor3 = color
			lbl.TextXAlignment = align or Enum.TextXAlignment.Center
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Text = text
			lbl.Parent = row
		end

		addCell(if i == 1 then "1st" elseif i == 2 then "2nd" elseif i == 3 then "3rd" else ("#" .. i), 0.02, 0.08, if i == 1 then UITheme.Colors.AccentGold else UITheme.Colors.TextPrimary)
		addCell(if e.IsBot then (e.Name .. " [AI]") elseif isMe then (e.Name .. " (คุณ)") else e.Name, 0.11, 0.35, if isMe then UITheme.Colors.AccentMint else UITheme.Colors.TextPrimary, Enum.TextXAlignment.Left)
		addCell(e.RankThai or "บรอนซ์", 0.47, 0.18, e.RankColor or UITheme.Colors.TextPrimary)
		addCell(tostring(e.RankPoints or 0), 0.66, 0.12, UITheme.Colors.AccentGold)
		addCell(tostring(e.Wins or 0), 0.79, 0.09, UITheme.Colors.TextPrimary)
		addCell(formatNumber(e.Coins or 0), 0.89, 0.10, Color3.fromRGB(255, 224, 118))
	end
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
	hubBanner.Visible = (root.AbsoluteSize.X >= 980)
end

-- Client-side lighting mood swap so Lobby (Golden-Hour Festival Hub) feels totally distinct from Battle Stage (Noon Cartoon Sky)!
local function applyLightingMood(inLobby: boolean)
	local atmo = Lighting:FindFirstChild("BoomAtmosphere") :: Atmosphere?
	local cc = Lighting:FindFirstChild("BoomColorGrade") :: ColorCorrectionEffect?
	if inLobby then
		Lighting.ClockTime = 15.6
		Lighting.Brightness = 2.65
		Lighting.Ambient = Color3.fromRGB(124, 140, 128)
		Lighting.OutdoorAmbient = Color3.fromRGB(156, 178, 162)
		if atmo then
			atmo.Color = Color3.fromRGB(186, 228, 246)
			atmo.Decay = Color3.fromRGB(132, 198, 222)
			atmo.Density = 0.22
		end
		if cc then
			cc.TintColor = Color3.fromRGB(255, 252, 240)
			cc.Saturation = 0.24
		end
	else
		Lighting.ClockTime = 14.0
		Lighting.Brightness = 2.4
		Lighting.Ambient = Color3.fromRGB(107, 122, 143)
		Lighting.OutdoorAmbient = Color3.fromRGB(148, 173, 204)
		if atmo then
			atmo.Color = Color3.fromRGB(168, 224, 255)
			atmo.Decay = Color3.fromRGB(122, 194, 252)
			atmo.Density = 0.2
		end
		if cc then
			cc.TintColor = Color3.fromRGB(255, 252, 242)
			cc.Saturation = 0.28
		end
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
	end
	refreshProfileHUD()
	refreshQueueHUD()
end)

applyResponsive()
applyGameState()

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
