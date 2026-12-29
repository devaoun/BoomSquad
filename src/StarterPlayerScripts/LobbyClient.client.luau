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
local MossySurfaceStyle = require(Shared:WaitForChild("MossySurfaceStyle"))
local MapRegistry = require(Shared:WaitForChild("MapRegistry"))
local UITheme = require(Shared:WaitForChild("UITheme"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local SkinShowcaseModal = require(script.Parent:WaitForChild("SkinShowcaseModal"))

local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
local getLobbyDataRF = remotes:WaitForChild(Config.REMOTE_GET_LOBBY_DATA) :: RemoteFunction
local spinWheelRF = remotes:WaitForChild("SpinLuckyWheel", 10) :: RemoteFunction?
local claimDailyRF = remotes:WaitForChild("ClaimDailyLogin", 10) :: RemoteFunction?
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
local wheelAuraBaseCF: CFrame? = nil
local wheelAuraRef: Model? = nil
local wheelAuraBoost = 0
local wheelSunburstAngle = 0
local wheelRainbowAngle = 0
local shopAuraAngle = 0
local wardAuraAngle = 0
local dailyClaimed = false
local lobbyEffectsEnabled = true
local wheelSessionStartClock = os.clock()
local wheelTotalSpins = 0
local wheelLeftView = "winners" -- "winners" | "rates"
local wheelRecentWins: { { Name: string, Prize: string, Color: Color3, IsMe: boolean? } } = {
	{ Name = "บอสระเบิด99", Prize = "แจ็คพอต 1,000 Coins!", Color = Color3.fromRGB(255, 192, 28) },
	{ Name = "น้องมิลค์สายโยน", Prize = "500 Coins", Color = Color3.fromRGB(68, 224, 248) },
	{ Name = "ป๋าโฮมรัน", Prize = "+50 แต้ม RP", Color = Color3.fromRGB(244, 92, 148) },
	{ Name = "ข้าวปั้นบึ้ม", Prize = "300 Coins", Color = Color3.fromRGB(255, 206, 52) },
}
local portalBoost = 0
local portalRibbonAngle = 0
local portalPulsePhase = 0
local pracBoost = 0
local pracRibbonAngle = 0
local pracWorldBaseCF: CFrame? = nil
local pracWorldRef: Model? = nil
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

local function addBorderStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = UITheme.addStroke(parent, color, thickness, transparency)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	return s
end

-- Forward declaration
local openModal: (string?) -> ()

-- ==========================================================
-- Bottom-Right Compact Profile Card (matches mockup layout!)
-- ==========================================================
local profileCard = Instance.new("Frame")
profileCard.Name = "ProfileCard"
profileCard.AnchorPoint = Vector2.new(1, 1)
profileCard.Position = UDim2.new(1, -14, 1, -14)
profileCard.Size = UDim2.fromOffset(252, 64)
profileCard.BackgroundColor3 = Color3.fromRGB(28, 36, 54)
profileCard.BackgroundTransparency = 0.06
profileCard.Parent = root
UITheme.addCorner(profileCard, UDim.new(0, 16))
UITheme.addStroke(profileCard, Color3.fromRGB(224, 182, 74), 2.2, 0.1)

local avatarBadge = Instance.new("Frame")
avatarBadge.AnchorPoint = Vector2.new(0, 0.5)
avatarBadge.Position = UDim2.new(0, 8, 0.5, 0)
avatarBadge.Size = UDim2.fromOffset(48, 48)
avatarBadge.BackgroundColor3 = UITheme.Colors.AccentBlue
avatarBadge.BorderSizePixel = 0
avatarBadge.Parent = profileCard
UITheme.addCorner(avatarBadge, UDim.new(0, 12))
UITheme.addStroke(avatarBadge, Color3.fromRGB(255, 224, 112), 2, 0.1)

local avatarInitial = Instance.new("TextLabel")
avatarInitial.Size = UDim2.fromScale(1, 1)
avatarInitial.BackgroundTransparency = 1
avatarInitial.Font = UITheme.Fonts.Display
avatarInitial.TextSize = 24
avatarInitial.TextColor3 = UITheme.Colors.TextPrimary
avatarInitial.Text = string.upper(string.sub(player.DisplayName, 1, 1))
avatarInitial.Parent = avatarBadge

local starDot = Instance.new("TextLabel")
starDot.AnchorPoint = Vector2.new(1, 1)
starDot.Position = UDim2.new(1, 4, 1, 4)
starDot.Size = UDim2.fromOffset(18, 18)
starDot.BackgroundColor3 = Color3.fromRGB(246, 192, 42)
starDot.Font = UITheme.Fonts.Display
starDot.TextSize = 12
starDot.TextColor3 = Color3.fromRGB(48, 28, 6)
starDot.Text = "★"
starDot.Parent = avatarBadge
UITheme.addCorner(starDot, UDim.new(0.5, 0))

local nameLabel = Instance.new("TextLabel")
nameLabel.Position = UDim2.fromOffset(66, 9)
nameLabel.Size = UDim2.new(1, -104, 0, 22)
nameLabel.BackgroundTransparency = 1
nameLabel.Font = UITheme.Fonts.Display
nameLabel.TextSize = 17
nameLabel.TextXAlignment = Enum.TextXAlignment.Left
nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
nameLabel.TextColor3 = Color3.fromRGB(255, 244, 212)
nameLabel.Text = player.DisplayName
nameLabel.Parent = profileCard

local rankBadge = Instance.new("TextLabel")
rankBadge.Position = UDim2.fromOffset(66, 33)
rankBadge.Size = UDim2.new(1, -104, 0, 20)
rankBadge.BackgroundTransparency = 1
rankBadge.Font = UITheme.Fonts.Body
rankBadge.TextSize = 13
rankBadge.TextXAlignment = Enum.TextXAlignment.Left
rankBadge.TextColor3 = UITheme.Colors.AccentGold
rankBadge.Text = "แร้งค์: บรอนซ์ ★ 120 RP"
rankBadge.Parent = profileCard

local profileArrowBtn = Instance.new("TextButton")
profileArrowBtn.AnchorPoint = Vector2.new(1, 0.5)
profileArrowBtn.Position = UDim2.new(1, -8, 0.5, 0)
profileArrowBtn.Size = UDim2.fromOffset(26, 26)
profileArrowBtn.BackgroundColor3 = Color3.fromRGB(224, 174, 52)
profileArrowBtn.Font = UITheme.Fonts.Display
profileArrowBtn.TextSize = 16
profileArrowBtn.TextColor3 = Color3.fromRGB(42, 26, 6)
profileArrowBtn.Text = ">"
profileArrowBtn.Parent = profileCard
UITheme.addCorner(profileArrowBtn, UDim.new(0.5, 0))
profileArrowBtn.Activated:Connect(function()
	openModal("Wardrobe")
end)

-- ==========================================================
-- Top-Left Quick Icon Buttons (ตั้งค่า / ล็อกอินรายวัน / เควส)
-- ==========================================================
local topLeftBar = Instance.new("Frame")
topLeftBar.Name = "TopLeftQuickBar"
topLeftBar.Position = UDim2.fromOffset(12, 8)
topLeftBar.Size = UDim2.fromOffset(204, 62)
topLeftBar.BackgroundTransparency = 1
topLeftBar.Parent = root

local topLeftList = Instance.new("UIListLayout")
topLeftList.FillDirection = Enum.FillDirection.Horizontal
topLeftList.Padding = UDim.new(0, 8)
topLeftList.VerticalAlignment = Enum.VerticalAlignment.Center
topLeftList.Parent = topLeftBar

local function makeIconSquareBtn(parent: Instance, name: string, labelTxt: string, bgTop: Color3, bgBot: Color3, borderCol: Color3, iconGlyph: string, sizePx: number, modalTarget: string): (TextButton, Frame)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.fromOffset(sizePx, sizePx)
	btn.BackgroundColor3 = bgTop
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.Parent = parent
	UITheme.addCorner(btn, UDim.new(0, 14))
	addBorderStroke(btn, borderCol, 2.4, 0.05)

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(bgTop, bgBot)
	grad.Parent = btn

	local icon = Instance.new("TextLabel")
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.40)
	icon.Size = UDim2.fromScale(0.76, 0.56)
	icon.BackgroundTransparency = 1
	icon.Font = UITheme.Fonts.Display
	icon.TextScaled = true
	icon.TextColor3 = Color3.fromRGB(255, 248, 224)
	icon.TextStrokeColor3 = Color3.fromRGB(24, 18, 12)
	icon.TextStrokeTransparency = 0.1
	icon.Text = iconGlyph
	icon.Parent = btn

	local lbl = Instance.new("TextLabel")
	lbl.AnchorPoint = Vector2.new(0.5, 1)
	lbl.Position = UDim2.new(0.5, 0, 1, -3)
	lbl.Size = UDim2.new(0.96, 0, 0, if sizePx >= 70 then 18 else 14)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Display
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 248, 228)
	lbl.TextStrokeColor3 = Color3.fromRGB(18, 14, 10)
	lbl.TextStrokeTransparency = 0
	lbl.Text = labelTxt
	lbl.Parent = btn

	local dot = Instance.new("Frame")
	dot.Name = "BadgeDot"
	dot.AnchorPoint = Vector2.new(1, 0)
	dot.Position = UDim2.new(1, 3, 0, -3)
	dot.Size = UDim2.fromOffset(14, 14)
	dot.BackgroundColor3 = Color3.fromRGB(72, 242, 138)
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.Parent = btn
	UITheme.addCorner(dot, UDim.new(0.5, 0))
	addBorderStroke(dot, Color3.fromRGB(20, 42, 28), 1.8, 0)

	btn.Activated:Connect(function()
		if activeModal == modalTarget then
			openModal(nil)
		else
			openModal(modalTarget)
		end
	end)
	return btn, dot
end

local btnSettings = makeIconSquareBtn(topLeftBar, "SettingsBtn", "ตั้งค่า", Color3.fromRGB(116, 78, 48), Color3.fromRGB(68, 46, 28), Color3.fromRGB(232, 186, 86), "⚙", 58, "Settings")
local btnDaily, dailyDot = makeIconSquareBtn(topLeftBar, "DailyBtn", "ล็อกอินรายวัน", Color3.fromRGB(196, 68, 62), Color3.fromRGB(118, 36, 36), Color3.fromRGB(255, 196, 128), "📅", 58, "DailyLogin")
local btnQuests = makeIconSquareBtn(topLeftBar, "QuestsBtn", "เควส", Color3.fromRGB(208, 154, 48), Color3.fromRGB(128, 86, 24), Color3.fromRGB(255, 228, 118), "📜", 58, "Quests")
dailyDot.Visible = true

-- ==========================================================
-- Top-Right Currency Pills (RP / Coins / Wins — real synced data!)
-- ==========================================================
local topRightCurrencies = Instance.new("Frame")
topRightCurrencies.Name = "TopRightCurrencies"
topRightCurrencies.AnchorPoint = Vector2.new(1, 0)
topRightCurrencies.Position = UDim2.new(1, -12, 0, 8)
topRightCurrencies.Size = UDim2.fromOffset(428, 42)
topRightCurrencies.BackgroundTransparency = 1
topRightCurrencies.Parent = root

local curList = Instance.new("UIListLayout")
curList.FillDirection = Enum.FillDirection.Horizontal
curList.HorizontalAlignment = Enum.HorizontalAlignment.Right
curList.VerticalAlignment = Enum.VerticalAlignment.Center
curList.Padding = UDim.new(0, 8)
curList.Parent = topRightCurrencies

local function makeCurrencyPill(name: string, plusCol: Color3, borderCol: Color3, glyph: string, glyphCol: Color3, onPlus: () -> ()): (TextLabel, Frame)
	local pill = Instance.new("Frame")
	pill.Name = name
	pill.Size = UDim2.fromOffset(132, 38)
	pill.BackgroundColor3 = Color3.fromRGB(26, 34, 52)
	pill.BackgroundTransparency = 0.08
	pill.Parent = topRightCurrencies
	UITheme.addCorner(pill, UDim.new(0.5, 0))
	addBorderStroke(pill, borderCol, 2.0, 0.1)

	local plusBtn = Instance.new("TextButton")
	plusBtn.AnchorPoint = Vector2.new(0, 0.5)
	plusBtn.Position = UDim2.new(0, 4, 0.5, 0)
	plusBtn.Size = UDim2.fromOffset(28, 28)
	plusBtn.BackgroundColor3 = plusCol
	plusBtn.Font = UITheme.Fonts.Display
	plusBtn.TextSize = 20
	plusBtn.TextColor3 = Color3.new(1, 1, 1)
	plusBtn.Text = "+"
	plusBtn.Parent = pill
	UITheme.addCorner(plusBtn, UDim.new(0.5, 0))
	plusBtn.Activated:Connect(onPlus)

	local ic = Instance.new("TextLabel")
	ic.AnchorPoint = Vector2.new(0, 0.5)
	ic.Position = UDim2.new(0, 35, 0.5, 0)
	ic.Size = UDim2.fromOffset(24, 24)
	ic.BackgroundColor3 = glyphCol
	ic.Font = UITheme.Fonts.Display
	ic.TextSize = 13
	ic.TextColor3 = Color3.fromRGB(28, 22, 16)
	ic.Text = glyph
	ic.Parent = pill
	UITheme.addCorner(ic, UDim.new(0.5, 0))

	local val = Instance.new("TextLabel")
	val.AnchorPoint = Vector2.new(1, 0.5)
	val.Position = UDim2.new(1, -10, 0.5, 0)
	val.Size = UDim2.new(1, -68, 1, 0)
	val.BackgroundTransparency = 1
	val.Font = UITheme.Fonts.Display
	val.TextSize = 17
	val.TextXAlignment = Enum.TextXAlignment.Right
	val.TextColor3 = Color3.fromRGB(255, 248, 228)
	val.Text = "0"
	val.Parent = pill
	return val, pill
end

local rpValueLbl, rpPill = makeCurrencyPill("RPPill", Color3.fromRGB(58, 174, 252), Color3.fromRGB(82, 212, 255), "RP", Color3.fromRGB(98, 224, 255), function()
	openModal("Leaderboard")
end)
local coinsValueLbl, coinsPill = makeCurrencyPill("CoinsPill", Color3.fromRGB(246, 178, 38), Color3.fromRGB(255, 216, 78), "C", Color3.fromRGB(255, 218, 68), function()
	openModal("LuckyWheel")
end)
local winsValueLbl, winsPill = makeCurrencyPill("WinsPill", Color3.fromRGB(52, 206, 118), Color3.fromRGB(88, 234, 148), "🏆", Color3.fromRGB(118, 242, 158), function()
	openModal("Play")
end)

-- ==========================================================
-- Left-Edge Vertical Menu Stack (ร้านค้า / คลัง / แบทเทิลพาส)
-- ==========================================================
local leftMenu = Instance.new("Frame")
leftMenu.Name = "LeftSideMenu"
leftMenu.AnchorPoint = Vector2.new(0, 0.5)
leftMenu.Position = UDim2.new(0, 12, 0.5, 14)
leftMenu.Size = UDim2.fromOffset(78, 248)
leftMenu.BackgroundTransparency = 1
leftMenu.Parent = root

local leftMenuList = Instance.new("UIListLayout")
leftMenuList.FillDirection = Enum.FillDirection.Vertical
leftMenuList.Padding = UDim.new(0, 10)
leftMenuList.HorizontalAlignment = Enum.HorizontalAlignment.Center
leftMenuList.VerticalAlignment = Enum.VerticalAlignment.Center
leftMenuList.Parent = leftMenu

local sideShopBtn = makeIconSquareBtn(leftMenu, "SideShopBtn", "ร้านค้า", Color3.fromRGB(218, 154, 48), Color3.fromRGB(128, 78, 24), Color3.fromRGB(255, 224, 96), "🏪", 74, "WeaponShop")
local sideBagBtn = makeIconSquareBtn(leftMenu, "SideBagBtn", "คลัง", Color3.fromRGB(56, 178, 98), Color3.fromRGB(28, 98, 56), Color3.fromRGB(118, 242, 158), "🎒", 74, "Wardrobe")
local sidePassBtn = makeIconSquareBtn(leftMenu, "SidePassBtn", "แบทเทิลพาส", Color3.fromRGB(52, 156, 224), Color3.fromRGB(24, 82, 134), Color3.fromRGB(118, 224, 255), "🛡", 74, "BattlePass")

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

-- Top-Right Live Queue Status Pill (positioned cleanly below currency pills!)
local queuePill = Instance.new("Frame")
queuePill.Name = "QueueStatus"
queuePill.AnchorPoint = Vector2.new(1, 0)
queuePill.Position = UDim2.new(1, -12, 0, 56)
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
-- Bottom-Center Sleek PLAY Button (Shop/Inventory/Rank moved cleanly to Left Edge!)
-- ==========================================================
local dock = Instance.new("Frame")
dock.Name = "LobbyDock"
dock.AnchorPoint = Vector2.new(0.5, 1)
dock.Position = UDim2.new(0.5, 0, 1, -14)
dock.Size = UDim2.fromOffset(196, 58)
dock.BackgroundTransparency = 1
dock.Parent = root

local dockButtons: { [string]: TextButton } = {}
local dockSpecs = {
	{ Id = "Play", Text = "▶ PLAY", Bg = UITheme.Colors.AccentOrange, W = 188, TextSize = 24 },
}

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
	local wins = tonumber(profile.Wins) or 0
	rankBadge.Text = string.format("แร้งค์: %s ★ %d RP", rank.Thai, rp)
	rankBadge.TextColor3 = rank.Color
	rpValueLbl.Text = formatNumber(rp)
	coinsValueLbl.Text = coinsStr
	winsValueLbl.Text = formatNumber(wins)
	modalCoins.Text = coinsStr .. " C"
	dailyDot.Visible = not dailyClaimed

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
	modalTitle.Text = "วงล้อนำโชค BOOM SQUAD • LUCKY SPIN"

	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = modalBody

	-- Subtle luxury radial backdrop glow matching reference framing
	local bgGrid = Instance.new("Frame")
	bgGrid.AnchorPoint = Vector2.new(0.5, 0.5)
	bgGrid.Position = UDim2.new(0.5, 0, 0.42, 0)
	bgGrid.Size = UDim2.fromOffset(390, 390)
	bgGrid.BackgroundColor3 = Color3.fromRGB(255, 206, 72)
	bgGrid.BackgroundTransparency = 0.94
	bgGrid.BorderSizePixel = 0
	bgGrid.ZIndex = 0
	bgGrid.Parent = holder
	UITheme.addCorner(bgGrid, UDim.new(0.5, 0))

	local prizes = LobbyConfig.WHEEL_PRIZES
	local count = #prizes
	local stepDeg = 360 / count
	local halfStepRad = math.rad(stepDeg * 0.5)

	local function addWinnerCard(i: number, entry: { Name: string, Prize: string, Color: Color3, IsMe: boolean? }, listParent: Instance)
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0, 62)
		row.BackgroundColor3 = if entry.IsMe or i == 1 then Color3.fromRGB(48, 44, 34) else Color3.fromRGB(34, 44, 68)
		row.BorderSizePixel = 0
		row.Parent = listParent
		UITheme.addCorner(row, UITheme.Radii.Small)
		UITheme.addStroke(row, if entry.IsMe or i == 1 then Color3.fromRGB(246, 206, 86) else Color3.fromRGB(72, 90, 124), if entry.IsMe or i == 1 then 1.8 else 1, 0.25)

		local av = Instance.new("Frame")
		av.AnchorPoint = Vector2.new(0, 0.5)
		av.Position = UDim2.new(0, 8, 0.5, 0)
		av.Size = UDim2.fromOffset(38, 38)
		av.BackgroundColor3 = entry.Color
		av.BorderSizePixel = 0
		av.Parent = row
		UITheme.addCorner(av, UDim.new(0.5, 0))
		UITheme.addStroke(av, Color3.fromRGB(255, 244, 200), 1.6, 0.2)

		local avTxt = Instance.new("TextLabel")
		avTxt.Size = UDim2.fromScale(1, 1)
		avTxt.BackgroundTransparency = 1
		avTxt.Font = UITheme.Fonts.Display
		avTxt.TextSize = 18
		avTxt.TextColor3 = Color3.fromRGB(28, 22, 18)
		avTxt.Text = string.upper(string.sub(entry.Name, 1, 1))
		avTxt.Parent = av

		local nLbl = Instance.new("TextLabel")
		nLbl.Position = UDim2.fromOffset(54, 9)
		nLbl.Size = UDim2.new(1, -60, 0, 22)
		nLbl.BackgroundTransparency = 1
		nLbl.Font = UITheme.Fonts.Display
		nLbl.TextSize = 14
		nLbl.TextXAlignment = Enum.TextXAlignment.Left
		nLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nLbl.TextColor3 = if entry.IsMe then Color3.fromRGB(122, 248, 178) else UITheme.Colors.TextPrimary
		nLbl.Text = entry.Name .. (if entry.IsMe then " (คุณ)" else " ได้รับ")
		nLbl.Parent = row

		local pLbl = Instance.new("TextLabel")
		pLbl.Position = UDim2.fromOffset(54, 31)
		pLbl.Size = UDim2.new(1, -60, 0, 22)
		pLbl.BackgroundTransparency = 1
		pLbl.Font = UITheme.Fonts.Body
		pLbl.TextSize = 13
		pLbl.TextXAlignment = Enum.TextXAlignment.Left
		pLbl.TextTruncate = Enum.TextTruncate.AtEnd
		pLbl.TextColor3 = entry.Color
		pLbl.Text = "[" .. entry.Prize .. "]"
		pLbl.Parent = row
	end

	-- ==========================================================
	-- LEFT PANEL: ประวัติรางวัลล่าสุด / อัตราดรอป (toggleable!)
	-- ==========================================================
	local leftPanel = Instance.new("Frame")
	leftPanel.Name = "RecentWinnersPanel"
	leftPanel.Position = UDim2.fromOffset(2, 12)
	leftPanel.Size = UDim2.fromOffset(232, 424)
	leftPanel.BackgroundColor3 = Color3.fromRGB(24, 32, 52)
	leftPanel.BackgroundTransparency = 0.08
	leftPanel.BorderSizePixel = 0
	leftPanel.ZIndex = 4
	leftPanel.Parent = holder
	UITheme.addCorner(leftPanel, UITheme.Radii.Medium)
	UITheme.addStroke(leftPanel, Color3.fromRGB(218, 178, 72), 2.0, 0.15)

	local leftTitle = Instance.new("TextLabel")
	leftTitle.Position = UDim2.fromOffset(8, 10)
	leftTitle.Size = UDim2.new(1, -16, 0, 24)
	leftTitle.BackgroundTransparency = 1
	leftTitle.Font = UITheme.Fonts.Display
	leftTitle.TextSize = 18
	leftTitle.TextColor3 = Color3.fromRGB(255, 228, 118)
	leftTitle.Text = "ประวัติรางวัลล่าสุด"
	leftTitle.Parent = leftPanel

	local leftSub = Instance.new("TextLabel")
	leftSub.Position = UDim2.fromOffset(8, 33)
	leftSub.Size = UDim2.new(1, -16, 0, 16)
	leftSub.BackgroundTransparency = 1
	leftSub.Font = UITheme.Fonts.Body
	leftSub.TextSize = 12
	leftSub.TextColor3 = Color3.fromRGB(168, 184, 212)
	leftSub.Text = "RECENT WINNERS"
	leftSub.Parent = leftPanel

	local leftLine = Instance.new("Frame")
	leftLine.Position = UDim2.fromOffset(14, 54)
	leftLine.Size = UDim2.new(1, -28, 0, 2)
	leftLine.BackgroundColor3 = Color3.fromRGB(218, 178, 72)
	leftLine.BackgroundTransparency = 0.45
	leftLine.BorderSizePixel = 0
	leftLine.Parent = leftPanel

	local leftScroll = Instance.new("ScrollingFrame")
	leftScroll.Position = UDim2.fromOffset(10, 62)
	leftScroll.Size = UDim2.new(1, -20, 1, -116)
	leftScroll.BackgroundTransparency = 1
	leftScroll.BorderSizePixel = 0
	leftScroll.ScrollBarThickness = 4
	leftScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	leftScroll.CanvasSize = UDim2.fromOffset(0, 0)
	leftScroll.Parent = leftPanel

	local leftList = Instance.new("UIListLayout")
	leftList.Padding = UDim.new(0, 7)
	leftList.SortOrder = Enum.SortOrder.LayoutOrder
	leftList.Parent = leftScroll

	local rateToggleBtn = Instance.new("TextButton")
	rateToggleBtn.AnchorPoint = Vector2.new(0.5, 1)
	rateToggleBtn.Position = UDim2.new(0.5, 0, 1, -10)
	rateToggleBtn.Size = UDim2.new(1, -20, 0, 36)
	rateToggleBtn.BackgroundColor3 = Color3.fromRGB(36, 48, 74)
	rateToggleBtn.Font = UITheme.Fonts.Display
	rateToggleBtn.TextSize = 14
	rateToggleBtn.TextColor3 = Color3.fromRGB(238, 244, 255)
	rateToggleBtn.Text = "ⓘ อัตราดรอป / DROP RATES"
	rateToggleBtn.Parent = leftPanel
	UITheme.addCorner(rateToggleBtn, UITheme.Radii.Small)
	addBorderStroke(rateToggleBtn, Color3.fromRGB(218, 178, 72), 1.4, 0.35)

	local totalWeight = 0
	for _, pz in prizes do
		totalWeight += (pz.Weight or 1)
	end

	local function refreshLeftPanel()
		for _, ch in leftScroll:GetChildren() do
			if ch:IsA("Frame") then ch:Destroy() end
		end
		if wheelLeftView == "rates" then
			leftTitle.Text = "อัตราดรอปจริง"
			leftSub.Text = "DROP RATES"
			rateToggleBtn.Text = "← ดูประวัติรางวัลล่าสุด"
			for i, pz in prizes do
				local pct = ((pz.Weight or 1) / math.max(1, totalWeight)) * 100
				local row = Instance.new("Frame")
				row.LayoutOrder = i
				row.Size = UDim2.new(1, 0, 0, 36)
				row.BackgroundColor3 = Color3.fromRGB(34, 44, 68)
				row.BorderSizePixel = 0
				row.Parent = leftScroll
				UITheme.addCorner(row, UITheme.Radii.Small)

				local dot = Instance.new("Frame")
				dot.AnchorPoint = Vector2.new(0, 0.5)
				dot.Position = UDim2.new(0, 8, 0.5, 0)
				dot.Size = UDim2.fromOffset(14, 14)
				dot.BackgroundColor3 = pz.Color
				dot.BorderSizePixel = 0
				dot.Parent = row
				UITheme.addCorner(dot, UDim.new(0.5, 0))

				local rName = Instance.new("TextLabel")
				rName.Position = UDim2.fromOffset(28, 0)
				rName.Size = UDim2.new(1, -86, 1, 0)
				rName.BackgroundTransparency = 1
				rName.Font = UITheme.Fonts.Body
				rName.TextSize = 13
				rName.TextXAlignment = Enum.TextXAlignment.Left
				rName.TextTruncate = Enum.TextTruncate.AtEnd
				rName.TextColor3 = UITheme.Colors.TextPrimary
				rName.Text = pz.Name
				rName.Parent = row

				local rPct = Instance.new("TextLabel")
				rPct.AnchorPoint = Vector2.new(1, 0.5)
				rPct.Position = UDim2.new(1, -8, 0.5, 0)
				rPct.Size = UDim2.fromOffset(50, 22)
				rPct.BackgroundTransparency = 1
				rPct.Font = UITheme.Fonts.Display
				rPct.TextSize = 14
				rPct.TextXAlignment = Enum.TextXAlignment.Right
				rPct.TextColor3 = pz.Color
				rPct.Text = string.format("%.0f%%", pct)
				rPct.Parent = row
			end
		else
			leftTitle.Text = "ประวัติรางวัลล่าสุด"
			leftSub.Text = "RECENT WINNERS"
			rateToggleBtn.Text = "ⓘ อัตราดรอป / DROP RATES"
			for i, entry in wheelRecentWins do
				if i <= 6 then
					addWinnerCard(i, entry, leftScroll)
				end
			end
		end
	end
	rateToggleBtn.Activated:Connect(function()
		wheelLeftView = if wheelLeftView == "winners" then "rates" else "winners"
		refreshLeftPanel()
	end)
	refreshLeftPanel()

	-- ==========================================================
	-- RIGHT PANEL: ภารกิจรับสิทธิ์หมุน / SPIN PROGRESS (100% live data!)
	-- ==========================================================
	local rightPanel = Instance.new("Frame")
	rightPanel.Name = "SpinMissionsPanel"
	rightPanel.AnchorPoint = Vector2.new(1, 0)
	rightPanel.Position = UDim2.new(1, -2, 0, 12)
	rightPanel.Size = UDim2.fromOffset(232, 424)
	rightPanel.BackgroundColor3 = Color3.fromRGB(24, 32, 52)
	rightPanel.BackgroundTransparency = 0.08
	rightPanel.BorderSizePixel = 0
	rightPanel.ZIndex = 4
	rightPanel.Parent = holder
	UITheme.addCorner(rightPanel, UITheme.Radii.Medium)
	UITheme.addStroke(rightPanel, Color3.fromRGB(218, 178, 72), 2.0, 0.15)

	local rightTitle = Instance.new("TextLabel")
	rightTitle.Position = UDim2.fromOffset(8, 10)
	rightTitle.Size = UDim2.new(1, -16, 0, 24)
	rightTitle.BackgroundTransparency = 1
	rightTitle.Font = UITheme.Fonts.Display
	rightTitle.TextSize = 18
	rightTitle.TextColor3 = Color3.fromRGB(255, 228, 118)
	rightTitle.Text = "ภารกิจรับสิทธิ์หมุน"
	rightTitle.Parent = rightPanel

	local rightSub = Instance.new("TextLabel")
	rightSub.Position = UDim2.fromOffset(8, 33)
	rightSub.Size = UDim2.new(1, -16, 0, 16)
	rightSub.BackgroundTransparency = 1
	rightSub.Font = UITheme.Fonts.Body
	rightSub.TextSize = 12
	rightSub.TextColor3 = Color3.fromRGB(168, 184, 212)
	rightSub.Text = "SPIN PROGRESS"
	rightSub.Parent = rightPanel

	local rightLine = Instance.new("Frame")
	rightLine.Position = UDim2.fromOffset(14, 54)
	rightLine.Size = UDim2.new(1, -28, 0, 2)
	rightLine.BackgroundColor3 = Color3.fromRGB(218, 178, 72)
	rightLine.BackgroundTransparency = 0.45
	rightLine.BorderSizePixel = 0
	rightLine.Parent = rightPanel

	local missionsList = Instance.new("Frame")
	missionsList.Position = UDim2.fromOffset(10, 64)
	missionsList.Size = UDim2.new(1, -20, 1, -76)
	missionsList.BackgroundTransparency = 1
	missionsList.Parent = rightPanel
	local mLayout = Instance.new("UIListLayout")
	mLayout.Padding = UDim.new(0, 10)
	mLayout.SortOrder = Enum.SortOrder.LayoutOrder
	mLayout.Parent = missionsList

	local function buildMissionCard(order: number, titleTxt: string, rightTag: string, barColor: Color3)
		local card = Instance.new("Frame")
		card.LayoutOrder = order
		card.Size = UDim2.new(1, 0, 0, 74)
		card.BackgroundColor3 = Color3.fromRGB(34, 44, 68)
		card.BorderSizePixel = 0
		card.Parent = missionsList
		UITheme.addCorner(card, UITheme.Radii.Small)
		UITheme.addStroke(card, Color3.fromRGB(72, 90, 124), 1, 0.35)

		local tLbl = Instance.new("TextLabel")
		tLbl.Position = UDim2.fromOffset(10, 7)
		tLbl.Size = UDim2.new(1, -76, 0, 20)
		tLbl.BackgroundTransparency = 1
		tLbl.Font = UITheme.Fonts.Display
		tLbl.TextSize = 14
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.TextTruncate = Enum.TextTruncate.AtEnd
		tLbl.TextColor3 = UITheme.Colors.TextPrimary
		tLbl.Text = titleTxt
		tLbl.Parent = card

		local tagLbl = Instance.new("TextLabel")
		tagLbl.AnchorPoint = Vector2.new(1, 0)
		tagLbl.Position = UDim2.new(1, -10, 0, 7)
		tagLbl.Size = UDim2.fromOffset(62, 20)
		tagLbl.BackgroundTransparency = 1
		tagLbl.Font = UITheme.Fonts.Body
		tagLbl.TextSize = 12
		tagLbl.TextXAlignment = Enum.TextXAlignment.Right
		tagLbl.TextColor3 = Color3.fromRGB(255, 224, 98)
		tagLbl.Text = rightTag
		tagLbl.Parent = card

		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(10, 34)
		track.Size = UDim2.new(1, -20, 0, 10)
		track.BackgroundColor3 = Color3.fromRGB(20, 26, 42)
		track.BorderSizePixel = 0
		track.Parent = card
		UITheme.addCorner(track, UDim.new(0.5, 0))

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = barColor
		fill.BorderSizePixel = 0
		fill.Parent = track
		UITheme.addCorner(fill, UDim.new(0.5, 0))

		local statusLbl = Instance.new("TextLabel")
		statusLbl.Position = UDim2.fromOffset(10, 48)
		statusLbl.Size = UDim2.new(1, -20, 0, 18)
		statusLbl.BackgroundTransparency = 1
		statusLbl.Font = UITheme.Fonts.Body
		statusLbl.TextSize = 12
		statusLbl.TextXAlignment = Enum.TextXAlignment.Left
		statusLbl.TextColor3 = Color3.fromRGB(192, 208, 232)
		statusLbl.Text = ""
		statusLbl.Parent = card

		return fill, statusLbl
	end

	local mFreeFill, mFreeLbl = buildMissionCard(1, "สิทธิ์หมุนฟรี", "ฟรี 1x", Color3.fromRGB(68, 232, 162))
	local mTimeFill, mTimeLbl = buildMissionCard(2, "เวลาเล่นรอบนี้", "15 นาที", Color3.fromRGB(255, 212, 68))
	local mWinsFill, mWinsLbl = buildMissionCard(3, "ชนะในเกม", "1 ชัยชนะ", Color3.fromRGB(68, 198, 255))
	local mSpinFill, mSpinLbl = buildMissionCard(4, "สะสมหมุนครบ 10 ครั้ง", "โบนัส", Color3.fromRGB(255, 148, 48))

	local function refreshMissions()
		local rem = math.max(0, math.ceil(nextFreeSpinAtClock - os.clock()))
		local freePct = if rem <= 0 then 1 else math.clamp(1 - rem / LobbyConfig.WHEEL_FREE_COOLDOWN_SEC, 0, 1)
		mFreeFill.Size = UDim2.fromScale(freePct, 1)
		mFreeLbl.Text = if rem <= 0 then "พร้อมหมุนฟรีแล้ว!" else string.format("รออีก %02d:%02d นาที", math.floor(rem / 60), rem % 60)
		mFreeLbl.TextColor3 = if rem <= 0 then Color3.fromRGB(108, 248, 182) else Color3.fromRGB(192, 208, 232)

		local mins = (os.clock() - wheelSessionStartClock) / 60
		mTimeFill.Size = UDim2.fromScale(math.clamp(mins / 15, 0, 1), 1)
		mTimeLbl.Text = string.format("%.0f / 15 นาที", math.min(15, math.floor(mins)))

		local wins = tonumber(profile.Wins) or 0
		mWinsFill.Size = UDim2.fromScale(math.clamp(wins / 1, 0, 1), 1)
		mWinsLbl.Text = if wins >= 1 then string.format("ชนะแล้ว %d ครั้ง!", wins) else "0 / 1 ครั้ง"
		mWinsLbl.TextColor3 = if wins >= 1 then Color3.fromRGB(118, 224, 255) else Color3.fromRGB(192, 208, 232)

		local mod10 = wheelTotalSpins % 10
		mSpinFill.Size = UDim2.fromScale(if wheelTotalSpins > 0 and mod10 == 0 then 1 else (mod10 / 10), 1)
		mSpinLbl.Text = string.format("%d / 10 (รวมหมุน %d ครั้ง)", mod10, wheelTotalSpins)
	end
	refreshMissions()

	-- Centerpiece Wheel Container (326×326 centered cleanly between Left & Right panels!)
	local wheelSize = 326
	local wheelBox = Instance.new("Frame")
	wheelBox.Name = "HeroWheelBox"
	wheelBox.AnchorPoint = Vector2.new(0.5, 0)
	wheelBox.Position = UDim2.new(0.5, 0, 0, 10)
	wheelBox.Size = UDim2.fromOffset(wheelSize, wheelSize)
	wheelBox.BackgroundTransparency = 1
	wheelBox.ZIndex = 2
	wheelBox.Parent = holder

	-- Stepped metallic-gold outer ring bezel (stationary)
	local outerRim = Instance.new("Frame")
	outerRim.Name = "OuterRim"
	outerRim.Size = UDim2.fromScale(1, 1)
	outerRim.BackgroundColor3 = Color3.fromRGB(228, 178, 56)
	outerRim.BorderSizePixel = 0
	outerRim.ZIndex = 2
	outerRim.Parent = wheelBox
	UITheme.addCorner(outerRim, UDim.new(0.5, 0))
	UITheme.addStroke(outerRim, Color3.fromRGB(88, 62, 18), 4, 0)

	local rimGrad = Instance.new("UIGradient")
	rimGrad.Rotation = 90
	rimGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 128)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(214, 158, 42)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 114, 24)),
	})
	rimGrad.Parent = outerRim

	local innerTrack = Instance.new("Frame")
	innerTrack.AnchorPoint = Vector2.new(0.5, 0.5)
	innerTrack.Position = UDim2.fromScale(0.5, 0.5)
	innerTrack.Size = UDim2.fromOffset(wheelSize - 28, wheelSize - 28)
	innerTrack.BackgroundColor3 = Color3.fromRGB(32, 42, 66)
	innerTrack.BorderSizePixel = 0
	innerTrack.ZIndex = 2
	innerTrack.Parent = wheelBox
	UITheme.addCorner(innerTrack, UDim.new(0.5, 0))
	UITheme.addStroke(innerTrack, Color3.fromRGB(255, 218, 92), 3, 0)

	-- Inner spinning pie-wheel surface (exact 8 true 45° radial wedges via ViewportFrame!)
	local discSize = wheelSize - 38 -- 292px
	local discHolder = Instance.new("Frame")
	discHolder.Name = "DiscClip"
	discHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	discHolder.Position = UDim2.fromScale(0.5, 0.5)
	discHolder.Size = UDim2.fromOffset(discSize, discSize)
	discHolder.BackgroundTransparency = 1
	discHolder.ZIndex = 3
	discHolder.Parent = wheelBox

	local vp = Instance.new("ViewportFrame")
	vp.Name = "PieSlicesVP"
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.new(1, 1, 1)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(0, 0, -1)
	vp.ZIndex = 3
	vp.Parent = discHolder

	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local wheelR = 5.0
	local camDist = wheelR / math.tan(math.rad(15))
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, camDist), Vector3.new(0, 0, 0), Vector3.new(0, 1, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam

	local sliceModel = Instance.new("Model")
	sliceModel.Name = "SliceModel"
	sliceModel.Parent = vp

	-- Build 8 mathematically seamless 45° pie wedges keeping ALL original LobbyConfig colors!
	local triR = 5.05 -- Chord midpoint sits safely under inner golden bezel ring (zero gaps or corners!)
	local szLen = triR * math.cos(halfStepRad)
	local syWid = triR * math.sin(halfStepRad)
	local thick = 0.08
	local goldSpokeCol = Color3.fromRGB(246, 204, 86)

	for i, prize in prizes do
		local sliceAng = math.rad((i - 1) * stepDeg)
		local rotCF = CFrame.Angles(0, 0, -sliceAng)

		-- Right half (+0°..+22.5°)
		local wR = Instance.new("WedgePart")
		wR.Size = Vector3.new(thick, syWid, szLen)
		wR.Color = prize.Color
		wR.Material = Enum.Material.Neon
		wR.Anchored = true
		wR.CanCollide = false
		wR.CastShadow = false
		wR.CFrame = rotCF * CFrame.fromMatrix(Vector3.new(syWid * 0.5, szLen * 0.5, 0), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(0, 1, 0))
		wR.Parent = sliceModel

		-- Left half (-22.5°..0°)
		local wL = Instance.new("WedgePart")
		wL.Size = Vector3.new(thick, syWid, szLen)
		wL.Color = prize.Color
		wL.Material = Enum.Material.Neon
		wL.Anchored = true
		wL.CanCollide = false
		wL.CastShadow = false
		wL.CFrame = rotCF * CFrame.fromMatrix(Vector3.new(-syWid * 0.5, szLen * 0.5, 0), Vector3.new(0, 0, -1), Vector3.new(-1, 0, 0), Vector3.new(0, 1, 0))
		wL.Parent = sliceModel

		-- Crisp golden radial spoke line at the border between slices (+22.5°)
		local spokeAng = math.rad((i - 1) * stepDeg + stepDeg * 0.5)
		local spoke = Instance.new("Part")
		spoke.Size = Vector3.new(0.14, triR, 0.14)
		spoke.Color = goldSpokeCol
		spoke.Material = Enum.Material.SmoothPlastic
		spoke.Anchored = true
		spoke.CanCollide = false
		spoke.CastShadow = false
		spoke.CFrame = CFrame.Angles(0, 0, -spokeAng) * CFrame.new(0, triR * 0.5, 0.08)
		spoke.Parent = sliceModel
	end
	sliceModel.WorldPivot = CFrame.new(0, 0, 0)

	-- Outer bezel ring masking wedge chords cleanly (UIStroke expands outward from frame edge!)
	local innerBezelMask = Instance.new("Frame")
	innerBezelMask.AnchorPoint = Vector2.new(0.5, 0.5)
	innerBezelMask.Position = UDim2.fromScale(0.5, 0.5)
	innerBezelMask.Size = UDim2.fromOffset(266, 266)
	innerBezelMask.BackgroundTransparency = 1
	innerBezelMask.ZIndex = 4
	innerBezelMask.Parent = wheelBox
	UITheme.addCorner(innerBezelMask, UDim.new(0.5, 0))
	UITheme.addStroke(innerBezelMask, Color3.fromRGB(246, 206, 88), 16, 0)

	local innerDarkRing = Instance.new("Frame")
	innerDarkRing.AnchorPoint = Vector2.new(0.5, 0.5)
	innerDarkRing.Position = UDim2.fromScale(0.5, 0.5)
	innerDarkRing.Size = UDim2.fromOffset(262, 262)
	innerDarkRing.BackgroundTransparency = 1
	innerDarkRing.ZIndex = 4
	innerDarkRing.Parent = wheelBox
	UITheme.addCorner(innerDarkRing, UDim.new(0.5, 0))
	UITheme.addStroke(innerDarkRing, Color3.fromRGB(36, 46, 72), 2.5, 0.15)

	-- Soft glossy vignette ring inside the slice surface for rich layered depth!
	local shineRing = Instance.new("Frame")
	shineRing.AnchorPoint = Vector2.new(0.5, 0.5)
	shineRing.Position = UDim2.fromScale(0.5, 0.5)
	shineRing.Size = UDim2.fromOffset(discSize - 24, discSize - 24)
	shineRing.BackgroundColor3 = Color3.new(1, 1, 1)
	shineRing.BackgroundTransparency = 0.88
	shineRing.BorderSizePixel = 0
	shineRing.ZIndex = 4
	shineRing.Parent = wheelBox
	UITheme.addCorner(shineRing, UDim.new(0.5, 0))
	local sGrad = Instance.new("UIGradient")
	sGrad.Rotation = 90
	sGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.45, 0.92),
		NumberSequenceKeypoint.new(1, 1),
	})
	sGrad.Parent = shineRing

	-- Rotating 2D overlay layer for crisp icons, reward text & outer spoke rivets!
	local labelsLayer = Instance.new("Frame")
	labelsLayer.Name = "LabelsLayer"
	labelsLayer.AnchorPoint = Vector2.new(0.5, 0.5)
	labelsLayer.Position = UDim2.fromScale(0.5, 0.5)
	labelsLayer.Size = UDim2.fromOffset(discSize, discSize)
	labelsLayer.BackgroundTransparency = 1
	labelsLayer.Rotation = wheelCurrentAngle
	labelsLayer.ZIndex = 5
	labelsLayer.Parent = wheelBox

	for i, prize in prizes do
		local angDeg = (i - 1) * stepDeg
		local rad = math.rad(angDeg - 90)
		-- Place radial item container centered at 65% of radius along each wedge!
		local item = Instance.new("Frame")
		item.AnchorPoint = Vector2.new(0.5, 0.5)
		item.Position = UDim2.fromScale(0.5 + math.cos(rad) * 0.315, 0.5 + math.sin(rad) * 0.315)
		item.Size = UDim2.fromOffset(72, 74)
		item.Rotation = angDeg
		item.BackgroundTransparency = 1
		item.ZIndex = 5
		item.Parent = labelsLayer

		if (prize.Coins or 0) > 0 then
			-- Crisp mini gold coin stack icon!
			local iconHost = Instance.new("Frame")
			iconHost.AnchorPoint = Vector2.new(0.5, 0)
			iconHost.Position = UDim2.fromScale(0.5, 0.04)
			iconHost.Size = UDim2.fromOffset(30, 26)
			iconHost.BackgroundTransparency = 1
			iconHost.ZIndex = 5
			iconHost.Parent = item

			local cSpecs = {
				{ 0.36, 0.66, 18, Color3.fromRGB(224, 154, 22) },
				{ 0.62, 0.58, 18, Color3.fromRGB(246, 188, 42) },
				{ 0.44, 0.34, 19, Color3.fromRGB(255, 228, 92) },
			}
			for _, cs in cSpecs do
				local coin = Instance.new("Frame")
				coin.AnchorPoint = Vector2.new(0.5, 0.5)
				coin.Position = UDim2.fromScale(cs[1], cs[2])
				coin.Size = UDim2.fromOffset(cs[3], cs[3])
				coin.BackgroundColor3 = cs[4]
				coin.BorderSizePixel = 0
				coin.ZIndex = 5
				coin.Parent = iconHost
				UITheme.addCorner(coin, UDim.new(0.5, 0))
				UITheme.addStroke(coin, Color3.fromRGB(92, 54, 8), 1.8, 0.1)
			end
			local cSym = Instance.new("TextLabel")
			cSym.AnchorPoint = Vector2.new(0.5, 0.5)
			cSym.Position = UDim2.fromScale(0.44, 0.34)
			cSym.Size = UDim2.fromOffset(14, 14)
			cSym.BackgroundTransparency = 1
			cSym.Font = UITheme.Fonts.Display
			cSym.TextScaled = true
			cSym.TextColor3 = Color3.fromRGB(118, 66, 8)
			cSym.Text = "C"
			cSym.ZIndex = 6
			cSym.Parent = iconHost
		else
			-- Crisp RP diamond shield emblem!
			local badge = Instance.new("Frame")
			badge.AnchorPoint = Vector2.new(0.5, 0)
			badge.Position = UDim2.fromScale(0.5, 0.06)
			badge.Size = UDim2.fromOffset(30, 24)
			badge.BackgroundColor3 = Color3.fromRGB(255, 226, 98)
			badge.BorderSizePixel = 0
			badge.ZIndex = 5
			badge.Parent = item
			UITheme.addCorner(badge, UDim.new(0, 6))
			UITheme.addStroke(badge, Color3.fromRGB(92, 56, 10), 2, 0.08)
			local rpTxt = Instance.new("TextLabel")
			rpTxt.Size = UDim2.fromScale(1, 1)
			rpTxt.BackgroundTransparency = 1
			rpTxt.Font = UITheme.Fonts.Display
			rpTxt.TextSize = 13
			rpTxt.TextColor3 = Color3.fromRGB(58, 36, 8)
			rpTxt.Text = "RP"
			rpTxt.ZIndex = 6
			rpTxt.Parent = badge
		end

		local lbl = Instance.new("TextLabel")
		lbl.AnchorPoint = Vector2.new(0.5, 0)
		lbl.Position = UDim2.fromScale(0.5, 0.44)
		lbl.Size = UDim2.new(1, 4, 0, 28)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Display
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.TextStrokeColor3 = Color3.fromRGB(16, 18, 28)
		lbl.TextStrokeTransparency = 0
		lbl.Text = prize.Label
		lbl.ZIndex = 6
		lbl.Parent = item

		-- Little shiny gold rivet at the end of every spoke divider!
		local rRad = math.rad(angDeg + stepDeg * 0.5 - 90)
		local rivet = Instance.new("Frame")
		rivet.AnchorPoint = Vector2.new(0.5, 0.5)
		rivet.Position = UDim2.fromScale(0.5 + math.cos(rRad) * 0.458, 0.5 + math.sin(rRad) * 0.458)
		rivet.Size = UDim2.fromOffset(9, 9)
		rivet.BackgroundColor3 = Color3.fromRGB(255, 232, 128)
		rivet.BorderSizePixel = 0
		rivet.ZIndex = 6
		rivet.Parent = labelsLayer
		UITheme.addCorner(rivet, UDim.new(0.5, 0))
		UITheme.addStroke(rivet, Color3.fromRGB(92, 62, 18), 1.4, 0.1)
	end

	-- 24 glowing marquee carnival lights around the stationary outer bezel rim!
	for bi = 0, 23 do
		local ang = math.rad(bi * 15 - 90)
		local isMajor = (bi % 6 == 0)
		local bSize = if isMajor then 11 else 7
		local bulb = Instance.new("Frame")
		bulb.AnchorPoint = Vector2.new(0.5, 0.5)
		bulb.Position = UDim2.fromScale(0.5 + math.cos(ang) * 0.476, 0.5 + math.sin(ang) * 0.476)
		bulb.Size = UDim2.fromOffset(bSize, bSize)
		bulb.BackgroundColor3 = if isMajor then Color3.fromRGB(255, 248, 196) elseif bi % 2 == 0 then Color3.fromRGB(255, 224, 96) else Color3.fromRGB(255, 192, 64)
		bulb.BorderSizePixel = 0
		bulb.ZIndex = 6
		bulb.Parent = wheelBox
		UITheme.addCorner(bulb, UDim.new(0.5, 0))
		if isMajor then
			UITheme.addStroke(bulb, Color3.fromRGB(108, 72, 16), 1.8, 0.1)
		end
	end

	-- Apply initial angle to 3D wedge model too!
	sliceModel:PivotTo(CFrame.Angles(0, 0, -math.rad(wheelCurrentAngle)))

	-- Top 12 o'clock golden pointer medallion with cute mini black bomb icon!
	local ptrWrap = Instance.new("Frame")
	ptrWrap.Name = "BombPointer"
	ptrWrap.AnchorPoint = Vector2.new(0.5, 0)
	ptrWrap.Position = UDim2.new(0.5, 0, 0, -10)
	ptrWrap.Size = UDim2.fromOffset(44, 52)
	ptrWrap.BackgroundTransparency = 1
	ptrWrap.ZIndex = 9
	ptrWrap.Parent = wheelBox

	local ptrTip = Instance.new("Frame")
	ptrTip.AnchorPoint = Vector2.new(0.5, 0.5)
	ptrTip.Position = UDim2.fromScale(0.5, 0.58)
	ptrTip.Size = UDim2.fromOffset(26, 26)
	ptrTip.Rotation = 45
	ptrTip.BackgroundColor3 = Color3.fromRGB(246, 198, 62)
	ptrTip.BorderSizePixel = 0
	ptrTip.ZIndex = 9
	ptrTip.Parent = ptrWrap
	UITheme.addStroke(ptrTip, Color3.fromRGB(72, 48, 14), 2.5, 0)

	local ptrHead = Instance.new("Frame")
	ptrHead.AnchorPoint = Vector2.new(0.5, 0.5)
	ptrHead.Position = UDim2.fromScale(0.5, 0.36)
	ptrHead.Size = UDim2.fromOffset(36, 36)
	ptrHead.BackgroundColor3 = Color3.fromRGB(246, 198, 62)
	ptrHead.BorderSizePixel = 0
	ptrHead.ZIndex = 10
	ptrHead.Parent = ptrWrap
	UITheme.addCorner(ptrHead, UDim.new(0.5, 0))
	UITheme.addStroke(ptrHead, Color3.fromRGB(72, 48, 14), 2.5, 0)

	local ptrInner = Instance.new("Frame")
	ptrInner.AnchorPoint = Vector2.new(0.5, 0.5)
	ptrInner.Position = UDim2.fromScale(0.5, 0.5)
	ptrInner.Size = UDim2.fromOffset(26, 26)
	ptrInner.BackgroundColor3 = Color3.fromRGB(26, 34, 54)
	ptrInner.BorderSizePixel = 0
	ptrInner.ZIndex = 10
	ptrInner.Parent = ptrHead
	UITheme.addCorner(ptrInner, UDim.new(0.5, 0))

	-- Cute mini cartoon bomb silhouette inside the pointer!
	local pBomb = Instance.new("Frame")
	pBomb.AnchorPoint = Vector2.new(0.5, 0.5)
	pBomb.Position = UDim2.fromScale(0.46, 0.58)
	pBomb.Size = UDim2.fromOffset(13, 13)
	pBomb.BackgroundColor3 = Color3.fromRGB(248, 224, 132)
	pBomb.BorderSizePixel = 0
	pBomb.ZIndex = 11
	pBomb.Parent = ptrInner
	UITheme.addCorner(pBomb, UDim.new(0.5, 0))
	local pSpark = Instance.new("Frame")
	pSpark.AnchorPoint = Vector2.new(0.5, 0.5)
	pSpark.Position = UDim2.fromScale(0.72, 0.28)
	pSpark.Size = UDim2.fromOffset(6, 6)
	pSpark.BackgroundColor3 = Color3.fromRGB(255, 118, 42)
	pSpark.BorderSizePixel = 0
	pSpark.ZIndex = 11
	pSpark.Parent = ptrInner
	UITheme.addCorner(pSpark, UDim.new(0.5, 0))

	-- Center Clickable Golden SPIN / หมุน Medallion with upward notch!
	local hubNotch = Instance.new("Frame")
	hubNotch.AnchorPoint = Vector2.new(0.5, 0.5)
	hubNotch.Position = UDim2.new(0.5, 0, 0.5, -42)
	hubNotch.Size = UDim2.fromOffset(22, 22)
	hubNotch.Rotation = 45
	hubNotch.BackgroundColor3 = Color3.fromRGB(255, 218, 86)
	hubNotch.BorderSizePixel = 0
	hubNotch.ZIndex = 7
	hubNotch.Parent = wheelBox
	UITheme.addStroke(hubNotch, Color3.fromRGB(98, 66, 16), 2.5, 0)

	local hubOuter = Instance.new("Frame")
	hubOuter.AnchorPoint = Vector2.new(0.5, 0.5)
	hubOuter.Position = UDim2.fromScale(0.5, 0.5)
	hubOuter.Size = UDim2.fromOffset(92, 92)
	hubOuter.BackgroundColor3 = Color3.fromRGB(218, 164, 42)
	hubOuter.BorderSizePixel = 0
	hubOuter.ZIndex = 8
	hubOuter.Parent = wheelBox
	UITheme.addCorner(hubOuter, UDim.new(0.5, 0))
	UITheme.addStroke(hubOuter, Color3.fromRGB(88, 56, 14), 3, 0)

	local hubBtn = Instance.new("TextButton")
	hubBtn.Name = "HubSpinBtn"
	hubBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	hubBtn.Position = UDim2.fromScale(0.5, 0.5)
	hubBtn.Size = UDim2.fromOffset(78, 78)
	hubBtn.BackgroundColor3 = Color3.fromRGB(255, 216, 86)
	hubBtn.Text = ""
	hubBtn.AutoButtonColor = true
	hubBtn.ZIndex = 9
	hubBtn.Parent = hubOuter
	UITheme.addCorner(hubBtn, UDim.new(0.5, 0))
	UITheme.addStroke(hubBtn, Color3.fromRGB(255, 248, 200), 2.5, 0.15)
	local hubGrad = Instance.new("UIGradient")
	hubGrad.Rotation = 90
	hubGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 238, 138)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(218, 152, 32)),
	})
	hubGrad.Parent = hubBtn

	local hubMainTxt = Instance.new("TextLabel")
	hubMainTxt.AnchorPoint = Vector2.new(0.5, 0.5)
	hubMainTxt.Position = UDim2.fromScale(0.5, 0.40)
	hubMainTxt.Size = UDim2.fromScale(0.92, 0.42)
	hubMainTxt.BackgroundTransparency = 1
	hubMainTxt.Font = UITheme.Fonts.Display
	hubMainTxt.TextScaled = true
	hubMainTxt.TextColor3 = Color3.fromRGB(58, 34, 8)
	hubMainTxt.Text = "SPIN"
	hubMainTxt.ZIndex = 10
	hubMainTxt.Parent = hubBtn

	local hubSubTxt = Instance.new("TextLabel")
	hubSubTxt.AnchorPoint = Vector2.new(0.5, 0.5)
	hubSubTxt.Position = UDim2.fromScale(0.5, 0.72)
	hubSubTxt.Size = UDim2.fromScale(0.84, 0.28)
	hubSubTxt.BackgroundTransparency = 1
	hubSubTxt.Font = UITheme.Fonts.Body
	hubSubTxt.TextScaled = true
	hubSubTxt.TextColor3 = Color3.fromRGB(78, 46, 12)
	hubSubTxt.Text = "หมุน"
	hubSubTxt.ZIndex = 10
	hubSubTxt.Parent = hubBtn

	-- Twin Bottom Centered CTA Pill Buttons (FREE/1X + 5X matching mockup!)
	local btnRow = Instance.new("Frame")
	btnRow.AnchorPoint = Vector2.new(0.5, 0)
	btnRow.Position = UDim2.new(0.5, 0, 0, 354)
	btnRow.Size = UDim2.fromOffset(420, 56)
	btnRow.BackgroundTransparency = 1
	btnRow.ZIndex = 6
	btnRow.Parent = holder

	local spinBtn = Instance.new("TextButton")
	spinBtn.Name = "SpinCTABtn"
	spinBtn.Position = UDim2.fromOffset(0, 0)
	spinBtn.Size = UDim2.fromOffset(204, 54)
	spinBtn.BackgroundColor3 = Color3.fromRGB(36, 48, 74)
	spinBtn.Text = ""
	spinBtn.AutoButtonColor = true
	spinBtn.ZIndex = 6
	spinBtn.Parent = btnRow
	UITheme.addCorner(spinBtn, UDim.new(0, 12))
	local spinStroke = addBorderStroke(spinBtn, Color3.fromRGB(246, 206, 86), 2.2, 0.05)

	local spinTitleLbl = Instance.new("TextLabel")
	spinTitleLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	spinTitleLbl.Position = UDim2.fromScale(0.5, 0.36)
	spinTitleLbl.Size = UDim2.new(0.92, 0, 0.44, 0)
	spinTitleLbl.BackgroundTransparency = 1
	spinTitleLbl.Font = UITheme.Fonts.Display
	spinTitleLbl.TextScaled = true
	spinTitleLbl.TextColor3 = Color3.fromRGB(255, 240, 168)
	spinTitleLbl.Text = "หมุนฟรี 1 ครั้ง / FREE"
	spinTitleLbl.ZIndex = 7
	spinTitleLbl.Parent = spinBtn

	local cooldownLbl = Instance.new("TextLabel")
	cooldownLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	cooldownLbl.Position = UDim2.fromScale(0.5, 0.74)
	cooldownLbl.Size = UDim2.new(0.90, 0, 0.30, 0)
	cooldownLbl.BackgroundTransparency = 1
	cooldownLbl.Font = UITheme.Fonts.Body
	cooldownLbl.TextSize = 13
	cooldownLbl.TextColor3 = Color3.fromRGB(214, 224, 240)
	cooldownLbl.Text = "(พร้อมใช้ 1/1)"
	cooldownLbl.ZIndex = 7
	cooldownLbl.Parent = spinBtn

	local spin5Btn = Instance.new("TextButton")
	spin5Btn.Name = "Spin5XBtn"
	spin5Btn.AnchorPoint = Vector2.new(1, 0)
	spin5Btn.Position = UDim2.fromScale(1, 0)
	spin5Btn.Size = UDim2.fromOffset(204, 54)
	spin5Btn.BackgroundColor3 = Color3.fromRGB(228, 128, 32)
	spin5Btn.Text = ""
	spin5Btn.AutoButtonColor = true
	spin5Btn.ZIndex = 6
	spin5Btn.Parent = btnRow
	UITheme.addCorner(spin5Btn, UDim.new(0, 12))
	local spin5Stroke = addBorderStroke(spin5Btn, Color3.fromRGB(255, 224, 118), 2.2, 0.05)

	local spin5TitleLbl = Instance.new("TextLabel")
	spin5TitleLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	spin5TitleLbl.Position = UDim2.fromScale(0.5, 0.36)
	spin5TitleLbl.Size = UDim2.new(0.92, 0, 0.44, 0)
	spin5TitleLbl.BackgroundTransparency = 1
	spin5TitleLbl.Font = UITheme.Fonts.Display
	spin5TitleLbl.TextScaled = true
	spin5TitleLbl.TextColor3 = Color3.fromRGB(255, 250, 228)
	spin5TitleLbl.Text = "หมุน 5 ครั้ง / SPIN 5X"
	spin5TitleLbl.ZIndex = 7
	spin5TitleLbl.Parent = spin5Btn

	local spin5SubLbl = Instance.new("TextLabel")
	spin5SubLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	spin5SubLbl.Position = UDim2.fromScale(0.5, 0.74)
	spin5SubLbl.Size = UDim2.new(0.90, 0, 0.30, 0)
	spin5SubLbl.BackgroundTransparency = 1
	spin5SubLbl.Font = UITheme.Fonts.Body
	spin5SubLbl.TextSize = 13
	spin5SubLbl.TextColor3 = Color3.fromRGB(255, 238, 188)
	spin5SubLbl.Text = string.format("(%d C)", LobbyConfig.WHEEL_SPIN_COST * 5)
	spin5SubLbl.ZIndex = 7
	spin5SubLbl.Parent = spin5Btn

	local resultBanner = Instance.new("TextLabel")
	resultBanner.AnchorPoint = Vector2.new(0.5, 0)
	resultBanner.Position = UDim2.new(0.5, 0, 0, 414)
	resultBanner.Size = UDim2.fromOffset(440, 24)
	resultBanner.BackgroundTransparency = 1
	resultBanner.Font = UITheme.Fonts.Body
	resultBanner.TextSize = 14
	resultBanner.TextColor3 = Color3.fromRGB(212, 224, 242)
	resultBanner.Text = "รีเซ็ตหมุนฟรีทุก 30 นาที • โอกาสรับแจ็คพอต 1,000 Coins!"
	resultBanner.ZIndex = 6
	resultBanner.Parent = holder

	local function refreshSpinBtn()
		local rem = math.max(0, math.ceil(nextFreeSpinAtClock - os.clock()))
		if wheelSpinning then
			spinBtn.BackgroundColor3 = Color3.fromRGB(58, 66, 86)
			spinStroke.Color = Color3.fromRGB(168, 178, 198)
			spinTitleLbl.TextColor3 = Color3.fromRGB(224, 232, 244)
			spinTitleLbl.Text = "กำลังหมุน..."
			cooldownLbl.Text = "รอลุ้นผลสักครู่!"
			spin5Btn.BackgroundColor3 = Color3.fromRGB(58, 66, 86)
			spin5Stroke.Color = Color3.fromRGB(168, 178, 198)
			spinBtn.Active = false
			spin5Btn.Active = false
			hubBtn.Active = false
		elseif rem <= 0 then
			spinBtn.BackgroundColor3 = Color3.fromRGB(214, 168, 38)
			spinStroke.Color = Color3.fromRGB(255, 240, 152)
			spinTitleLbl.TextColor3 = Color3.fromRGB(48, 28, 6)
			spinTitleLbl.Text = "หมุนฟรี 1 ครั้ง / FREE"
			cooldownLbl.TextColor3 = Color3.fromRGB(68, 42, 10)
			cooldownLbl.Text = "(พร้อมใช้ 1/1)"
			spin5Btn.BackgroundColor3 = Color3.fromRGB(228, 128, 32)
			spin5Stroke.Color = Color3.fromRGB(255, 224, 118)
			spinBtn.Active = true
			spin5Btn.Active = true
			hubBtn.Active = true
		else
			spinBtn.BackgroundColor3 = Color3.fromRGB(52, 62, 86)
			spinStroke.Color = Color3.fromRGB(255, 206, 62)
			spinTitleLbl.TextColor3 = Color3.fromRGB(255, 226, 98)
			spinTitleLbl.Text = string.format("หมุน 1 ครั้ง (%d C)", LobbyConfig.WHEEL_SPIN_COST)
			cooldownLbl.TextColor3 = Color3.fromRGB(204, 218, 238)
			cooldownLbl.Text = string.format("ฟรีอีกครั้งใน %02d:%02d", math.floor(rem / 60), rem % 60)
			spin5Btn.BackgroundColor3 = Color3.fromRGB(228, 128, 32)
			spin5Stroke.Color = Color3.fromRGB(255, 224, 118)
			spinBtn.Active = true
			spin5Btn.Active = true
			hubBtn.Active = true
		end
	end
	refreshSpinBtn()

	task.spawn(function()
		while activeModal == "LuckyWheel" and spinBtn.Parent do
			task.wait(0.5)
			if not wheelSpinning then
				refreshSpinBtn()
			end
			refreshMissions()
		end
	end)

	local function triggerSpin(spinCount: number)
		if wheelSpinning or not spinWheelRF then
			return
		end
		wheelSpinning = true
		resultBanner.Text = if spinCount == 5 then "กำลังหมุนลุ้นรางวัล 5 ครั้ง..." else "กำลังเสี่ยงดวง..."
		resultBanner.TextColor3 = UITheme.Colors.AccentGold
		refreshSpinBtn()

		local ok, res = pcall(function()
			return spinWheelRF:InvokeServer(spinCount)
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

		-- Exact final wheel angle so winning slice lands dead-center under the top bomb pointer!
		local idx = res.Index or 1
		local sliceAngle = (idx - 1) * stepDeg
		local targetMod = (360 - sliceAngle) % 360
		local curMod = wheelCurrentAngle % 360
		local delta = (targetMod - curMod) % 360
		local startAngle = wheelCurrentAngle
		local totalDelta = 360 * (if spinCount == 5 then 6 else 5) + delta
		local duration = if spinCount == 5 then 3.5 else 3.2
		local elapsed = 0
		local lastTick = math.floor((startAngle + stepDeg * 0.5) / stepDeg)

		-- Synchronized 60fps spin for BOTH the 3D ViewportFrame wedges AND 2D icons/labels + subtle pointer twitch!
		while elapsed < duration do
			local dt = RunService.Heartbeat:Wait()
			elapsed = math.min(duration, elapsed + dt)
			local t = elapsed / duration
			local eased = 1 - (1 - t) ^ 3 -- Cubic Out
			local curAng = startAngle + totalDelta * eased
			if labelsLayer.Parent then
				labelsLayer.Rotation = curAng
				sliceModel:PivotTo(CFrame.Angles(0, 0, -math.rad(curAng)))
			end
			local tickIdx = math.floor((curAng + stepDeg * 0.5) / stepDeg)
			if tickIdx ~= lastTick and ptrWrap.Parent then
				lastTick = tickIdx
				ptrWrap.Rotation = -14
			elseif ptrWrap.Parent then
				ptrWrap.Rotation = ptrWrap.Rotation * math.max(0, 1 - dt * 16)
			end
		end
		if ptrWrap.Parent then
			ptrWrap.Rotation = 0
		end

		wheelCurrentAngle = (startAngle + totalDelta) % 360
		if labelsLayer.Parent then
			labelsLayer.Rotation = wheelCurrentAngle
			sliceModel:PivotTo(CFrame.Angles(0, 0, -math.rad(wheelCurrentAngle)))
		end
		wheelSpinning = false
		wheelTotalSpins += (res.Count or 1)
		-- Record live winner entries straight to the top of Recent Winners!
		if type(res.Results) == "table" and #res.Results > 0 then
			for _, r in res.Results do
				if type(r) == "table" and r.Prize then
					table.insert(wheelRecentWins, 1, {
						Name = player.DisplayName,
						Prize = r.Prize.Name or r.Prize.Label or "รางวัล",
						Color = r.Prize.Color or Color3.fromRGB(255, 224, 98),
						IsMe = true,
					})
				end
			end
		elseif type(res.Prize) == "table" then
			table.insert(wheelRecentWins, 1, {
				Name = player.DisplayName,
				Prize = res.Prize.Name or res.Prize.Label or "รางวัล",
				Color = res.Prize.Color or Color3.fromRGB(255, 224, 98),
				IsMe = true,
			})
		end
		while #wheelRecentWins > 8 do
			table.remove(wheelRecentWins)
		end

		if type(res.Profile) == "table" then
			profile = res.Profile
			refreshProfileHUD()
		end
		local msg = res.Message or "ได้รับรางวัลแล้ว!"
		if resultBanner.Parent then
			resultBanner.Text = "🎉 " .. msg
			resultBanner.TextColor3 = UITheme.Colors.AccentLime
			refreshSpinBtn()
			refreshLeftPanel()
			refreshMissions()
		end
		showToast("วงล้อนำโชค: " .. msg, false)
	end

	spinBtn.Activated:Connect(function() triggerSpin(1) end)
	spin5Btn.Activated:Connect(function() triggerSpin(5) end)
	hubBtn.Activated:Connect(function() triggerSpin(1) end)
end

local function renderSettingsModal()
	modalTitle.Text = "ตั้งค่าเกม (Settings)"
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 12)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = modalBody

	local function addSettingRow(titleTxt: string, descTxt: string, btnTxt: string, btnCol: Color3, onClick: () -> (TextButton?))
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 74)
		row.BackgroundColor3 = UITheme.Colors.SurfaceElevated
		row.BorderSizePixel = 0
		row.Parent = modalBody
		UITheme.addCorner(row, UITheme.Radii.Medium)
		UITheme.addStroke(row, Color3.fromRGB(92, 108, 142), 1.4, 0.35)

		local t = Instance.new("TextLabel")
		t.Position = UDim2.fromOffset(18, 12)
		t.Size = UDim2.new(1, -210, 0, 26)
		t.BackgroundTransparency = 1
		t.Font = UITheme.Fonts.Display
		t.TextSize = 20
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextColor3 = UITheme.Colors.TextPrimary
		t.Text = titleTxt
		t.Parent = row

		local d = Instance.new("TextLabel")
		d.Position = UDim2.fromOffset(18, 39)
		d.Size = UDim2.new(1, -210, 0, 22)
		d.BackgroundTransparency = 1
		d.Font = UITheme.Fonts.Body
		d.TextSize = 14
		d.TextXAlignment = Enum.TextXAlignment.Left
		d.TextColor3 = UITheme.Colors.TextMuted
		d.Text = descTxt
		d.Parent = row

		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -16, 0.5, 0)
		b.Size = UDim2.fromOffset(156, 42)
		b.BackgroundColor3 = btnCol
		b.Font = UITheme.Fonts.Display
		b.TextSize = 17
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Text = btnTxt
		b.Parent = row
		UITheme.addCorner(b, UITheme.Radii.Small)
		b.Activated:Connect(function()
			onClick()
		end)
		return b
	end

	local fxBtn: TextButton? = nil
	fxBtn = addSettingRow("เอฟเฟกต์แสง & บรรยากาศล็อบบี้", "เปิด/ปิดลำแสงอาทิตย์ในฉาก Lobby", if lobbyEffectsEnabled then "เปิดอยู่" else "ปิดอยู่", if lobbyEffectsEnabled then Color3.fromRGB(48, 196, 122) else Color3.fromRGB(96, 108, 128), function()
		lobbyEffectsEnabled = not lobbyEffectsEnabled
		local sr = Lighting:FindFirstChild("BoomLobbySunRays") :: SunRaysEffect?
		if sr then sr.Enabled = lobbyEffectsEnabled and (player:GetAttribute("GameState") ~= "Match") end
		if fxBtn then
			fxBtn.Text = if lobbyEffectsEnabled then "เปิดอยู่" else "ปิดอยู่"
			fxBtn.BackgroundColor3 = if lobbyEffectsEnabled then Color3.fromRGB(48, 196, 122) else Color3.fromRGB(96, 108, 128)
		end
		return fxBtn
	end)

	addSettingRow("กลับจุดเกิดกลางล็อบบี้", "ย้ายตัวละครกลับหน้าทางเข้าประตูหลัก", "วาร์ปกลับ", Color3.fromRGB(58, 158, 242), function()
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			hrp.CFrame = CFrame.new(LobbyConfig.LOBBY_ORIGIN + Vector3.new(0, 6, 56))
		end
		openModal(nil)
		showToast("วาร์ปกลับจุดเริ่มต้นแล้ว!", false)
		return nil
	end)

	addSettingRow("ตารางจัดอันดับผู้เล่น", "ดูอันดับ 1-3 และแต้ม RP ทั้งหมด", "เปิดดู", Color3.fromRGB(224, 154, 42), function()
		openModal("Leaderboard")
		return nil
	end)
end

local function renderDailyLoginModal()
	modalTitle.Text = "ล็อกอินรายวัน (Daily Login)"
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 14)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = modalBody

	local desc = Instance.new("TextLabel")
	desc.Size = UDim2.new(1, -24, 0, 28)
	desc.BackgroundTransparency = 1
	desc.Font = UITheme.Fonts.Body
	desc.TextSize = 17
	desc.TextColor3 = Color3.fromRGB(224, 234, 248)
	desc.Text = "เข้าเล่นทุกวันเพื่อรับเหรียญฟรี! รีเซ็ตทุกวันเวลา 00:00 UTC"
	desc.Parent = modalBody

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -16, 0, 180)
	row.BackgroundTransparency = 1
	row.Parent = modalBody
	local rList = Instance.new("UIListLayout")
	rList.FillDirection = Enum.FillDirection.Horizontal
	rList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rList.Padding = UDim.new(0, 10)
	rList.Parent = row

	local rewards = { 150, 200, 250, 300, 400, 500, 1000 }
	for d, amt in rewards do
		local isToday = (d == 1)
		local card = Instance.new("Frame")
		card.Size = UDim2.fromOffset(92, 168)
		card.BackgroundColor3 = if isToday and not dailyClaimed then Color3.fromRGB(68, 52, 24) else UITheme.Colors.SurfaceElevated
		card.BorderSizePixel = 0
		card.Parent = row
		UITheme.addCorner(card, UITheme.Radii.Medium)
		UITheme.addStroke(card, if isToday then Color3.fromRGB(255, 218, 78) else Color3.fromRGB(78, 92, 122), if isToday then 2.4 else 1.2, 0.2)

		local dayLbl = Instance.new("TextLabel")
		dayLbl.Position = UDim2.fromOffset(4, 12)
		dayLbl.Size = UDim2.new(1, -8, 0, 24)
		dayLbl.BackgroundTransparency = 1
		dayLbl.Font = UITheme.Fonts.Display
		dayLbl.TextSize = 16
		dayLbl.TextColor3 = if isToday then Color3.fromRGB(255, 228, 98) else UITheme.Colors.TextMuted
		dayLbl.Text = "วันที่ " .. d
		dayLbl.Parent = card

		local coinIc = Instance.new("TextLabel")
		coinIc.AnchorPoint = Vector2.new(0.5, 0.5)
		coinIc.Position = UDim2.fromScale(0.5, 0.5)
		coinIc.Size = UDim2.fromOffset(48, 48)
		coinIc.BackgroundColor3 = if d == 7 then Color3.fromRGB(255, 192, 32) else Color3.fromRGB(246, 178, 42)
		coinIc.Font = UITheme.Fonts.Display
		coinIc.TextSize = 24
		coinIc.TextColor3 = Color3.fromRGB(58, 34, 8)
		coinIc.Text = "C"
		coinIc.Parent = card
		UITheme.addCorner(coinIc, UDim.new(0.5, 0))

		local amtLbl = Instance.new("TextLabel")
		amtLbl.AnchorPoint = Vector2.new(0.5, 1)
		amtLbl.Position = UDim2.new(0.5, 0, 1, -14)
		amtLbl.Size = UDim2.new(1, -8, 0, 28)
		amtLbl.BackgroundTransparency = 1
		amtLbl.Font = UITheme.Fonts.Display
		amtLbl.TextSize = 16
		amtLbl.TextColor3 = if isToday and dailyClaimed then Color3.fromRGB(108, 246, 172) else Color3.fromRGB(255, 232, 138)
		amtLbl.Text = if isToday and dailyClaimed then "รับแล้ว ✓" else ("+" .. formatNumber(amt) .. " C")
		amtLbl.Parent = card
	end

	local claimBtn = Instance.new("TextButton")
	claimBtn.Size = UDim2.fromOffset(290, 54)
	claimBtn.BackgroundColor3 = if dailyClaimed then Color3.fromRGB(78, 88, 108) else Color3.fromRGB(48, 206, 128)
	claimBtn.Font = UITheme.Fonts.Display
	claimBtn.TextSize = 21
	claimBtn.TextColor3 = Color3.new(1, 1, 1)
	claimBtn.Text = if dailyClaimed then "วันนี้รับรางวัลแล้ว ✓" else "รับรางวัลวันนี้ (+150 C)"
	claimBtn.Active = not dailyClaimed
	claimBtn.Parent = modalBody
	UITheme.addCorner(claimBtn, UITheme.Radii.Medium)

	claimBtn.Activated:Connect(function()
		if dailyClaimed or not claimDailyRF then return end
		local ok, res = pcall(function() return claimDailyRF:InvokeServer() end)
		if ok and type(res) == "table" and res.Ok then
			dailyClaimed = true
			if type(res.Profile) == "table" then profile = res.Profile end
			refreshProfileHUD()
			showToast(res.Message or "รับรางวัล +150 C แล้ว!", false)
			openModal("DailyLogin")
		else
			local msg = (type(res) == "table" and res.Message) or "รับรางวัลไม่สำเร็จ"
			if type(res) == "table" and string.find(msg, "ไปแล้ว") then
				dailyClaimed = true
				refreshProfileHUD()
			end
			showToast(msg, true)
		end
	end)
end

local function renderQuestsModal()
	modalTitle.Text = "เควสประจำรอบ (Quests)"
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 12)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = modalBody

	local mins = math.floor((os.clock() - wheelSessionStartClock) / 60)
	local wins = tonumber(profile.Wins) or 0
	local coins = tonumber(profile.Coins) or 0

	local quests = {
		{ Title = "เวลาเล่นในล็อบบี้ / เกมรอบนี้", Prog = math.min(15, mins), Max = 15, Unit = "นาที", Col = Color3.fromRGB(255, 212, 68), GoText = "เข้าสนาม", Go = "Play" },
		{ Title = "หมุนวงล้อนำโชค", Prog = math.min(5, wheelTotalSpins), Max = 5, Unit = "ครั้ง", Col = Color3.fromRGB(246, 86, 148), GoText = "ไปวงล้อ", Go = "LuckyWheel" },
		{ Title = "ชนะในโหมดใดก็ได้", Prog = math.min(3, wins), Max = 3, Unit = "ชนะ", Col = Color3.fromRGB(68, 212, 255), GoText = "▶ PLAY", Go = "Play" },
		{ Title = "สะสมเหรียญ Coins", Prog = math.min(3000, coins), Max = 3000, Unit = "C", Col = Color3.fromRGB(88, 234, 148), GoText = "ร้านค้า", Go = "WeaponShop" },
	}
	for _, q in quests do
		local card = Instance.new("Frame")
		card.Size = UDim2.new(1, -12, 0, 82)
		card.BackgroundColor3 = UITheme.Colors.SurfaceElevated
		card.BorderSizePixel = 0
		card.Parent = modalBody
		UITheme.addCorner(card, UITheme.Radii.Medium)
		UITheme.addStroke(card, q.Col, 1.5, 0.3)

		local t = Instance.new("TextLabel")
		t.Position = UDim2.fromOffset(18, 12)
		t.Size = UDim2.new(1, -190, 0, 24)
		t.BackgroundTransparency = 1
		t.Font = UITheme.Fonts.Display
		t.TextSize = 19
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextColor3 = UITheme.Colors.TextPrimary
		t.Text = q.Title
		t.Parent = card

		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(18, 46)
		track.Size = UDim2.new(1, -200, 0, 14)
		track.BackgroundColor3 = Color3.fromRGB(20, 26, 42)
		track.BorderSizePixel = 0
		track.Parent = card
		UITheme.addCorner(track, UDim.new(0.5, 0))

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(math.clamp(q.Prog / q.Max, 0, 1), 1)
		fill.BackgroundColor3 = q.Col
		fill.BorderSizePixel = 0
		fill.Parent = track
		UITheme.addCorner(fill, UDim.new(0.5, 0))

		local pTxt = Instance.new("TextLabel")
		pTxt.Position = UDim2.fromOffset(18, 62)
		pTxt.Size = UDim2.new(1, -200, 0, 16)
		pTxt.BackgroundTransparency = 1
		pTxt.Font = UITheme.Fonts.Body
		pTxt.TextSize = 13
		pTxt.TextXAlignment = Enum.TextXAlignment.Left
		pTxt.TextColor3 = q.Col
		pTxt.Text = string.format("%s / %s %s", formatNumber(q.Prog), formatNumber(q.Max), q.Unit)
		pTxt.Parent = card

		local goBtn = Instance.new("TextButton")
		goBtn.AnchorPoint = Vector2.new(1, 0.5)
		goBtn.Position = UDim2.new(1, -16, 0.5, 0)
		goBtn.Size = UDim2.fromOffset(132, 42)
		goBtn.BackgroundColor3 = q.Col
		goBtn.Font = UITheme.Fonts.Display
		goBtn.TextSize = 17
		goBtn.TextColor3 = Color3.fromRGB(24, 20, 16)
		goBtn.Text = q.GoText
		goBtn.Parent = card
		UITheme.addCorner(goBtn, UITheme.Radii.Small)
		goBtn.Activated:Connect(function() openModal(q.Go) end)
	end
end

local function renderBattlePassModal()
	modalTitle.Text = "แบทเทิลพาส & แร้งค์ (Rank Track)"
	local rp = profile.RankPoints or 0
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 10)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = modalBody

	local headerInfo = Instance.new("TextLabel")
	headerInfo.Size = UDim2.new(1, -12, 0, 32)
	headerInfo.BackgroundTransparency = 1
	headerInfo.Font = UITheme.Fonts.Display
	headerInfo.TextSize = 20
	headerInfo.TextColor3 = Color3.fromRGB(255, 224, 98)
	headerInfo.Text = string.format("แต้มแร้งค์ปัจจุบันของคุณ: %d RP • สะสม RP จากแมตช์และวงล้อ!", rp)
	headerInfo.Parent = modalBody

	local ordered = {}
	for i = #LobbyConfig.RANKS, 1, -1 do
		table.insert(ordered, LobbyConfig.RANKS[i])
	end
	for _, tier in ordered do
		local unlocked = (rp >= tier.MinRP)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -12, 0, 56)
		row.BackgroundColor3 = if unlocked then Color3.fromRGB(36, 52, 68) else UITheme.Colors.SurfaceElevated
		row.BorderSizePixel = 0
		row.Parent = modalBody
		UITheme.addCorner(row, UITheme.Radii.Small)
		UITheme.addStroke(row, tier.Color, if unlocked then 2.2 else 1.1, if unlocked then 0.05 else 0.45)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(18, 0)
		nameLbl.Size = UDim2.fromOffset(180, 56)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = UITheme.Fonts.Display
		nameLbl.TextSize = 21
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextColor3 = tier.Color
		nameLbl.Text = tier.Thai .. " (" .. tier.Name .. ")"
		nameLbl.Parent = row

		local reqLbl = Instance.new("TextLabel")
		reqLbl.Position = UDim2.fromOffset(210, 0)
		reqLbl.Size = UDim2.fromOffset(180, 56)
		reqLbl.BackgroundTransparency = 1
		reqLbl.Font = UITheme.Fonts.Body
		reqLbl.TextSize = 17
		reqLbl.TextXAlignment = Enum.TextXAlignment.Left
		reqLbl.TextColor3 = UITheme.Colors.TextPrimary
		reqLbl.Text = string.format("ปลดล็อกที่ %d RP", tier.MinRP)
		reqLbl.Parent = row

		local badge = Instance.new("TextLabel")
		badge.AnchorPoint = Vector2.new(1, 0.5)
		badge.Position = UDim2.new(1, -16, 0.5, 0)
		badge.Size = UDim2.fromOffset(132, 34)
		badge.BackgroundColor3 = if unlocked then Color3.fromRGB(48, 196, 128) else Color3.fromRGB(58, 68, 88)
		badge.Font = UITheme.Fonts.Display
		badge.TextSize = 16
		badge.TextColor3 = Color3.new(1, 1, 1)
		badge.Text = if unlocked then "ปลดล็อกแล้ว ✓" else string.format("ขาด %d RP", tier.MinRP - rp)
		badge.Parent = row
		UITheme.addCorner(badge, UITheme.Radii.Small)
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
	if modalId == "LuckyWheel" then
		modalCard.Size = UDim2.new(0.94, 0, 0.84, 0)
		sizeConstraint.MaxSize = Vector2.new(980, 540)
		modalCard.BackgroundTransparency = 0.08
	else
		modalCard.Size = UDim2.new(0.86, 0, 0.74, 0)
		sizeConstraint.MaxSize = Vector2.new(780, 520)
		modalCard.BackgroundTransparency = 0
	end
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
	elseif modalId == "Settings" then
		renderSettingsModal()
	elseif modalId == "DailyLogin" then
		renderDailyLoginModal()
	elseif modalId == "Quests" then
		renderQuestsModal()
	elseif modalId == "BattlePass" then
		renderBattlePassModal()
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
	dock.Size = if narrow then UDim2.fromOffset(146, 48) else UDim2.fromOffset(196, 58)
	for id, btn in dockButtons do
		btn.Size = if narrow then UDim2.fromOffset(140, 44) else UDim2.fromOffset(188, 52)
		btn.TextSize = if narrow then 19 else 24
	end
	walkHint.Visible = (not narrow) and (UserInputService.PreferredInput ~= Enum.PreferredInput.Touch)
	profileCard.Size = if narrow then UDim2.fromOffset(200, 56) else UDim2.fromOffset(252, 64)
	topLeftBar.Size = if narrow then UDim2.fromOffset(162, 50) else UDim2.fromOffset(204, 62)
	btnSettings.Size = if narrow then UDim2.fromOffset(48, 48) else UDim2.fromOffset(58, 58)
	btnDaily.Size = if narrow then UDim2.fromOffset(48, 48) else UDim2.fromOffset(58, 58)
	btnQuests.Size = if narrow then UDim2.fromOffset(48, 48) else UDim2.fromOffset(58, 58)
	leftMenu.Size = if narrow then UDim2.fromOffset(64, 212) else UDim2.fromOffset(78, 248)
	sideShopBtn.Size = if narrow then UDim2.fromOffset(60, 60) else UDim2.fromOffset(74, 74)
	sideBagBtn.Size = if narrow then UDim2.fromOffset(60, 60) else UDim2.fromOffset(74, 74)
	sidePassBtn.Size = if narrow then UDim2.fromOffset(60, 60) else UDim2.fromOffset(74, 74)
	local pW = if narrow then 100 else 132
	rpPill.Size = UDim2.fromOffset(pW, 38)
	coinsPill.Size = UDim2.fromOffset(pW, 38)
	winsPill.Size = UDim2.fromOffset(pW, 38)
	topRightCurrencies.Size = UDim2.fromOffset(pW * 3 + 20, 42)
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
			bloom.Intensity = 0.18
			bloom.Size = 18
			bloom.Threshold = 1.58
		end
		sunRays.Enabled = true
		sunRays.Intensity = 0.14
		sunRays.Spread = 0.55
	else
		local activeMapId = ReplicatedStorage:GetAttribute("CurrentMapId")
		local activeMap = MapRegistry.get(if typeof(activeMapId) == "string" then activeMapId else nil)
		local preset = (activeMap and activeMap.lighting) or MossySurfaceStyle.Lighting
		Lighting.ClockTime = preset.ClockTime
		Lighting.GeographicLatitude = preset.GeographicLatitude
		Lighting.Brightness = preset.Brightness
		Lighting.ShadowSoftness = preset.ShadowSoftness
		Lighting.ColorShift_Top = preset.ColorShiftTop
		Lighting.ColorShift_Bottom = preset.ColorShiftBottom
		Lighting.Ambient = preset.Ambient
		Lighting.OutdoorAmbient = preset.OutdoorAmbient
		if atmo then
			atmo.Color = preset.Atmosphere.Color
			atmo.Decay = preset.Atmosphere.Decay
			atmo.Glare = preset.Atmosphere.Glare
			atmo.Haze = preset.Atmosphere.Haze
			atmo.Density = preset.Atmosphere.Density
			atmo.Offset = preset.Atmosphere.Offset
		end
		if cc then
			cc.TintColor = preset.ColorGrade.TintColor
			cc.Saturation = preset.ColorGrade.Saturation
			cc.Contrast = preset.ColorGrade.Contrast
			cc.Brightness = preset.ColorGrade.Brightness
		end
		if bloom then
			bloom.Intensity = preset.Bloom.Intensity
			bloom.Size = preset.Bloom.Size
			bloom.Threshold = preset.Bloom.Threshold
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
ReplicatedStorage:GetAttributeChangedSignal("CurrentMapId"):Connect(function()
	if player:GetAttribute("GameState") == "Match" then
		applyLightingMood(false)
	end
end)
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
		if type(data.DailyClaimed) == "boolean" then
			dailyClaimed = data.DailyClaimed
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
		{ Pos = Vector2.new(zWheel.X, zWheel.Z), R = 28 },         -- Enlarged Lucky Spin Wheel + aura stage
		{ Pos = Vector2.new(zWeap.X, zWeap.Z), R = 31 },           -- Enlarged Weapon Shop + crates/barrel/rack
		{ Pos = Vector2.new(zWard.X, zWard.Z), R = 26 },           -- Enlarged Wardrobe + Hollywood mirror
		{ Pos = Vector2.new(zLead.X, zLead.Z), R = 26 },           -- Leaderboard + twin Giant Grenades
		{ Pos = Vector2.new(76, 28), R = 26 },                     -- Champion Podium + twin Giant Bats
		{ Pos = Vector2.new(0, -10), R = 13 },                     -- Center Plaza Hologram Skin Showcase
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

	-- Pool of real Boom Squad weapons & ALL paid skins (re-randomized every 2 minutes!)
	local weaponPool = {
		"Bazooka", "Grenade", "Bat", "Grapple", "JetBooster", "WarpPad",
		"HomingRocket", "ClusterBomb", "RubberDuck", "TurboChicken", "HammerSlam", "ThunderBolt",
	}
	local paidSkins: { any } = {}
	for _, sk in LobbyConfig.WEAPON_SHOP_CATALOG do
		if (sk.Price or 0) > 0 then
			table.insert(paidSkins, sk)
		end
	end
	if #paidSkins == 0 then
		table.insert(paidSkins, LobbyConfig.WEAPON_SHOP_CATALOG[1])
	end

	-- Shared 3D Skin Showcase popup opened when pressing [E] near any worm OR the Center Plaza Showcase!
	local skinShowcase = SkinShowcaseModal.create({
		parent = root,
		player = player,
		shopActionRemote = shopActionRE,
		onOpen = function()
			openModal(nil)
		end,
	})

	-- Featured Central Holographic Rotating Skin Bundle State!
	local holoPacks = {
		{ SkinId = "cosmic_mecha", Label = "แพ็ก อัศวินอวกาศ" },
		{ SkinId = "pharaoh_dune", Label = "แพ็ก ฟาโรห์สุริยะ" },
		{ SkinId = "cyber_arcade", Label = "แพ็ก ตู้เกมเรโทร '89" },
	}
	local holoPackIdx = 1
	local holoCycleTimer = 18
	local holoAngle = 0
	local holoBundleMdl: Model? = nil
	local holoBasePivot: CFrame? = nil
	local holoActiveSkin: any = nil
	local holoPromptHooked: ProximityPrompt? = nil
	local holoBuiltWithMeshes = false
	local crittersBuiltWithMeshes = false

	local function areAllMeshesReady(): boolean
		return ReplicatedStorage:GetAttribute("WeaponMeshesReady") == true and ReplicatedStorage:GetAttribute("SkinMeshesReady") == true
	end

	local function rebuildCenterHoloBundle(showcaseMdl: Model)
		local pack = holoPacks[holoPackIdx]
		local skinDef = LobbyConfig.findById(LobbyConfig.WEAPON_SHOP_CATALOG, pack.SkinId) or LobbyConfig.WEAPON_SHOP_CATALOG[1]
		holoActiveSkin = skinDef
		local accent = skinDef.Accent or Color3.fromRGB(98, 242, 255)
		local primary = skinDef.Primary or Color3.fromRGB(142, 76, 255)

		local basePart = showcaseMdl:FindFirstChild("HoloOuterRim") :: BasePart?
		if not basePart then
			return
		end
		local centerPos = Vector3.new(basePart.Position.X, basePart.Position.Y + 4.9, basePart.Position.Z)
		holoBasePivot = CFrame.new(centerPos)
		holoBuiltWithMeshes = areAllMeshesReady()

		if holoBundleMdl then
			holoBundleMdl:Destroy()
			holoBundleMdl = nil
		end
		local bundle = Instance.new("Model")
		bundle.Name = "HoloBundleSpinner"
		bundle.Parent = showcaseMdl

		-- 4 bespoke Skin System v2 Blender weapons staggered in 2 floating holographic tiers!
		local slots = {
			{ Wep = "Bazooka", Off = CFrame.new(2.5, 1.45, -0.5) * CFrame.Angles(0, math.rad(-14), math.rad(10)), Scale = 0.96 },
			{ Wep = "Bat", Off = CFrame.new(-2.7, 1.35, -0.5) * CFrame.Angles(0, math.rad(16), math.rad(28)), Scale = 0.88 },
			{ Wep = "Grenade", Off = CFrame.new(-2.1, -1.05, 1.35) * CFrame.Angles(0, math.rad(22), math.rad(-8)), Scale = 0.96 },
			{ Wep = "AirDrop", Off = CFrame.new(2.1, -0.95, 1.35) * CFrame.Angles(0, math.rad(-20), math.rad(-8)), Scale = 0.84 },
		}
		for _, sl in slots do
			local wm = Instance.new("Model")
			wm.Name = "HoloWep_" .. sl.Wep
			local piv = Instance.new("Part")
			piv.Name = "Pivot"
			piv.Size = Vector3.new(0.2, 0.2, 0.2)
			piv.Transparency = 1
			piv.Anchored = true
			piv.CanCollide = false
			piv.CanQuery = false
			piv.CanTouch = false
			piv.CFrame = CFrame.new()
			piv.Parent = wm
			wm.PrimaryPart = piv
			wm.Parent = bundle
			pcall(function()
				WeaponModels.buildGeometry(wm, piv, sl.Wep, skinDef, true)
			end)
			for _, d in wm:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.CastShadow = false
				end
			end
			wm.WorldPivot = CFrame.new()
			pcall(function()
				wm:ScaleTo(sl.Scale)
			end)
			wm:PivotTo(CFrame.new(centerPos) * sl.Off)
		end
		bundle.WorldPivot = CFrame.new(centerPos)
		holoBundleMdl = bundle

		-- Retint pedestal neon rim, concentric hologram rings, beam cone, stardust, light & title!
		local trim = showcaseMdl:FindFirstChild("HoloBaseNeon") :: BasePart?
		if trim then trim.Color = accent end
		local beam = showcaseMdl:FindFirstChild("HoloBeamWall") :: BasePart?
		if beam then beam.Color = accent end
		local padHost = showcaseMdl:FindFirstChild("HoloPadHost")
		local hsg = padHost and padHost:FindFirstChild("HoloRingsGui")
		if hsg then
			local ro = hsg:FindFirstChild("RingOuter")
			local ros = ro and ro:FindFirstChild("RingStroke") :: UIStroke?
			if ros then ros.Color = accent end
			local ri = hsg:FindFirstChild("RingInner") :: Frame?
			if ri then ri.BackgroundColor3 = accent end
		end
		local fxHost = showcaseMdl:FindFirstChild("HoloFXHost")
		if fxHost then
			local pl = fxHost:FindFirstChild("HoloLight") :: PointLight?
			if pl then pl.Color = accent end
			local em = fxHost:FindFirstChild("HoloSparkles") :: ParticleEmitter?
			if em then em.Color = ColorSequence.new(accent, primary) end
		end
		local tAnchor = showcaseMdl:FindFirstChild("HoloTitleAnchor")
		local tGui = tAnchor and tAnchor:FindFirstChild("HoloTitleGui")
		if tGui then
			local sub = tGui:FindFirstChild("PackSub") :: TextLabel?
			if sub then sub.TextColor3 = accent end
			local main = tGui:FindFirstChild("PackTitle") :: TextLabel?
			if main then main.Text = string.format("%s • %d C", pack.Label, skinDef.Price or 0) end
		end
		local pHost = showcaseMdl:FindFirstChild("CenterShowcasePromptAnchor")
		local prompt = pHost and pHost:FindFirstChild("CenterSkinShowcasePrompt") :: ProximityPrompt?
		if prompt then
			prompt.ObjectText = pack.Label
			prompt.ActionText = string.format("กด [E] ดูสกิน 3D / ซื้อ %d C", skinDef.Price or 0)
			if holoPromptHooked ~= prompt then
				holoPromptHooked = prompt
				prompt.Triggered:Connect(function(triggerPlayer)
					if triggerPlayer == player and player:GetAttribute("GameState") ~= "Match" and holoActiveSkin then
						skinShowcase.open("weapon", holoActiveSkin.Id)
					end
				end)
			end
		end
	end

	local function buildSkinnedCritterWeapon(parentModel: Model, weaponId: string, skinDef: any): Model
		local wm = Instance.new("Model")
		wm.Name = "HeldWeapon_" .. weaponId
		local piv = Instance.new("Part")
		piv.Name = "Pivot"
		piv.Size = Vector3.new(0.2, 0.2, 0.2)
		piv.Transparency = 1
		piv.Anchored = true
		piv.CanCollide = false
		piv.CanQuery = false
		piv.CanTouch = false
		piv.CFrame = CFrame.new()
		piv.Parent = wm
		wm.PrimaryPart = piv
		wm.Parent = parentModel

		pcall(function()
			WeaponModels.buildGeometry(wm, piv, weaponId, skinDef, true)
		end)
		for _, d in wm:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
			end
		end
		pcall(function()
			wm:ScaleTo(0.56)
		end)
		wm.WorldPivot = piv.CFrame
		return wm
	end

	local function refreshCritterPrompt(c: any)
		local prompt: ProximityPrompt? = c.Prompt
		local skin = c.SkinDef
		if not prompt or not skin then
			return
		end
		local owned = (type(profile.OwnedWeapons) == "table" and profile.OwnedWeapons[skin.Id] == true)
		prompt.ObjectText = string.format("%s (%s)", skin.Name, c.WeaponId)
		prompt.ActionText = if owned
			then "ดูสกิน 3D (มีแล้ว)"
			else string.format("ดูสกิน / ซื้อ %d C", skin.Price or 0)
	end

	local function rebuildCritterWeapon(c: any)
		if c.WeaponModel then
			c.WeaponModel:Destroy()
			c.WeaponModel = nil
		end
		if c.WeaponId and c.SkinDef then
			c.WeaponModel = buildSkinnedCritterWeapon(c.Model, c.WeaponId, c.SkinDef)
			refreshCritterPrompt(c)
		end
	end

	local function assignRandomWeaponAndSkin(c: any, showPop: boolean)
		local wepId = weaponPool[rng:NextInteger(1, #weaponPool)]
		local skinDef = paidSkins[rng:NextInteger(1, #paidSkins)]
		c.WeaponId = wepId
		c.SkinDef = skinDef
		rebuildCritterWeapon(c)
		if showPop and c.Head then
			local emHost = Instance.new("Part")
			emHost.Anchored = true; emHost.CanCollide = false; emHost.CanQuery = false; emHost.Transparency = 1
			emHost.Size = Vector3.new(0.4, 0.4, 0.4)
			emHost.Position = c.Head.Position + Vector3.new(0, 1.2, 0)
			emHost.Parent = folder
			local em = Instance.new("ParticleEmitter")
			em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			em.Color = ColorSequence.new(skinDef.Accent or Color3.fromRGB(255, 224, 92), Color3.new(1, 1, 1))
			em.Size = NumberSequence.new(0.38, 0.05)
			em.Lifetime = NumberRange.new(0.4, 0.7)
			em.Speed = NumberRange.new(2.5, 5.5)
			em.SpreadAngle = Vector2.new(180, 180)
			em.Rate = 0
			em.Parent = emHost
			em:Emit(10)
			task.delay(0.9, function()
				emHost:Destroy()
			end)
		end
	end

	local rerollTimer = 120 -- Re-randomize all worms' held weapons & paid skins every 2 minutes!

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

		-- Interactive [E] prompt on each worm to inspect & buy its held paid skin in 3D SkinShowcaseModal!
		local skinPrompt = Instance.new("ProximityPrompt")
		skinPrompt.Name = "CritterSkinPrompt"
		skinPrompt.KeyboardKeyCode = Enum.KeyCode.E
		skinPrompt.MaxActivationDistance = 12
		skinPrompt.HoldDuration = 0
		skinPrompt.RequiresLineOfSight = false
		skinPrompt.Parent = head

		local critterObj: any = {
			Model = m,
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
			Prompt = skinPrompt,
			WeaponId = sp.Weapon,
			SkinDef = nil,
			WeaponModel = nil,
		}
		assignRandomWeaponAndSkin(critterObj, false)
		skinPrompt.Triggered:Connect(function(triggerPlayer)
			if triggerPlayer == player and player:GetAttribute("GameState") ~= "Match" and critterObj.SkinDef then
				skinShowcase.open("weapon", critterObj.SkinDef.Id)
			end
		end)
		table.insert(critters, critterObj)
	end

	local groundRayParams = RaycastParams.new()
	groundRayParams.FilterType = Enum.RaycastFilterType.Include
	groundRayParams.FilterDescendantsInstances = { workspace.Terrain }

	local cachedFlatGroundY: number? = nil
	local nextGroundProbe = 0
	local function getGroundY(_worldX: number, _worldZ: number): number
		-- Lobby meadow is sliced laser-flat by LobbyBuilder; cache surface Y instead of N raycasts/frame!
		local now = os.clock()
		if not cachedFlatGroundY or now >= nextGroundProbe then
			nextGroundProbe = now + 2.5
			local hit = workspace:Raycast(Vector3.new(origin.X, origin.Y + 24, origin.Z), Vector3.new(0, -48, 0), groundRayParams)
			if hit then
				cachedFlatGroundY = hit.Position.Y
			elseif not cachedFlatGroundY then
				cachedFlatGroundY = origin.Y + 2.0
			end
		end
		return cachedFlatGroundY :: number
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

	-- Pause all 3D Lobby particles, lights, beams & 3D UI while fighting in Match (Lobby is 600 studs behind camera!)
	local lobbySleepCache: { map: Instance?, items: { { inst: any, orig: boolean } } } = { map = nil, items = {} }
	local lobbyCurrentlyAwake = true
	local function setLobbyWorldAwake(awake: boolean)
		if lobbyCurrentlyAwake == awake then
			return
		end
		lobbyCurrentlyAwake = awake
		local lm = workspace:FindFirstChild("LobbyMap")
		if not lm then
			return
		end
		if lobbySleepCache.map ~= lm then
			local list = {}
			for _, d in lm:GetDescendants() do
				if d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("PointLight") or d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
					table.insert(list, { inst = d, orig = (d :: any).Enabled })
				end
			end
			lobbySleepCache.map = lm
			lobbySleepCache.items = list
		end
		for _, rec in lobbySleepCache.items do
			if rec.inst and rec.inst.Parent then
				if not awake then
					rec.orig = rec.inst.Enabled
					rec.inst.Enabled = false
				else
					rec.inst.Enabled = rec.orig
				end
			end
		end
	end

	RunService.Heartbeat:Connect(function(dt: number)
		local inLobby = (player:GetAttribute("GameState") ~= "Match")
		if folder.Parent ~= (if inLobby then workspace else nil) then
			folder.Parent = if inLobby then workspace else nil
		end
		setLobbyWorldAwake(inLobby)
		if not inLobby then
			return
		end

		local clampedDt = math.min(dt, 0.05)

		-- Cached LobbyMap / Portal / Practice / Wheel / Shop / Holo references (ZERO per-frame FindFirstChild!)
		local refs = shared._bsLobbyAnimRefs
		if not refs or not refs.lm or not refs.lm.Parent then
			local lmNew = workspace:FindFirstChild("LobbyMap")
			local gate = lmNew and lmNew:FindFirstChild("ArenaWarpGate")
			local pfx = gate and gate:FindFirstChild("FantasyPortalFX")
			local pGlow = gate and gate:FindFirstChild("PortalGlow") :: BasePart?
			local pracG = lmNew and lmNew:FindFirstChild("PracticeWarpGate")
			local prGlow = pracG and pracG:FindFirstChild("PracGlow") :: BasePart?
			local wParent = lmNew and lmNew:FindFirstChild("LuckyWheel")
			local wAura = wParent and wParent:FindFirstChild("LuckyWheelAuraFX")
			local wSun = wAura and wAura:FindFirstChild("WheelSunburst")
			local wRayHost = wSun and wSun:FindFirstChild("RayHost")
			local wPHost = wAura and wAura:FindFirstChild("WheelParticleHost")
			local rbHost = wAura and wAura:FindFirstChild("RainbowAuraRingHost")
			local rbGui = rbHost and rbHost:FindFirstChild("RainbowAuraGui")
			local rbCore = rbGui and rbGui:FindFirstChild("RainbowCore")
			local rbCoreSt = rbCore and rbCore:FindFirstChildWhichIsA("UIStroke")
			local rbHalo = rbGui and rbGui:FindFirstChild("RainbowHalo")
			local rbHaloSt = rbHalo and rbHalo:FindFirstChildWhichIsA("UIStroke")

			local function resolveRing(mName: string, hName: string)
				local mdl = lmNew and lmNew:FindFirstChild(mName)
				local host = mdl and mdl:FindFirstChild(hName) :: BasePart?
				local gui = host and host:FindFirstChild("ShopAuraGui")
				local core = gui and gui:FindFirstChild("AuraCore")
				local cSt = core and core:FindFirstChildWhichIsA("UIStroke")
				local halo = gui and gui:FindFirstChild("AuraHalo")
				local hSt = halo and halo:FindFirstChildWhichIsA("UIStroke")
				return {
					host = host,
					cGrad = cSt and cSt:FindFirstChild("AuraGradCore") :: UIGradient?,
					hGrad = hSt and hSt:FindFirstChild("AuraGradHalo") :: UIGradient?,
				}
			end
			local cShow = lmNew and lmNew:FindFirstChild("CenterSkinShowcase") :: Model?
			refs = {
				lm = lmNew,
				pfx = pfx,
				portalGlow = pGlow,
				portalRibbons = pfx and pfx:FindFirstChild("PortalRibbons"),
				portalSparkles = pGlow and pGlow:FindFirstChild("CosmicSparkles") :: ParticleEmitter?,
				portalMist = pGlow and pGlow:FindFirstChild("PortalMist") :: ParticleEmitter?,
				portalLight = pGlow and pGlow:FindFirstChildWhichIsA("PointLight"),
				pracGlow = prGlow,
				pracRibbons = pracG and pracG:FindFirstChild("PracRibbons"),
				pracSparks = prGlow and prGlow:FindFirstChild("PracSparkles") :: ParticleEmitter?,
				pracMist = prGlow and prGlow:FindFirstChild("PracMist") :: ParticleEmitter?,
				pracLight = prGlow and prGlow:FindFirstChildWhichIsA("PointLight"),
				spinMdl = wParent and wParent:FindFirstChild("SpinningWheel"),
				wAura = wAura,
				sunburst = wSun,
				wLight = wRayHost and wRayHost:FindFirstChild("WheelGlowLight") :: PointLight?,
				wStardust = wPHost and wPHost:FindFirstChild("WheelStardust") :: ParticleEmitter?,
				wSparks = wPHost and wPHost:FindFirstChild("WheelCarnivalSparks") :: ParticleEmitter?,
				rbGradCore = rbCoreSt and rbCoreSt:FindFirstChild("RainbowGradCore") :: UIGradient?,
				rbGradHalo = rbHaloSt and rbHaloSt:FindFirstChild("RainbowGradHalo") :: UIGradient?,
				shopRing = resolveRing("WeaponShopStall", "WeaponShopAuraRing"),
				wardRing = resolveRing("WardrobeCabin", "WardrobeAuraRing"),
				centerShow = cShow,
				holoBeam = cShow and cShow:FindFirstChild("HoloBeamWall") :: BasePart?,
			}
			shared._bsLobbyAnimRefs = refs
		end
		local lm = refs.lm
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

		-- Reactive 3-layer BOOM SQUAD • PLAY Portal
		local pfx = refs.pfx
		local portalGlow = refs.portalGlow
		if pfx and portalGlow and portalGlow.Parent then
			local targetBoost = 0
			local portalPos = portalGlow.Position

			if hrp then
				local dist = (hrp.Position - portalPos).Magnitude
				if dist < 32 then
					targetBoost = math.max(targetBoost, math.clamp(1 - (dist - 10) / 22, 0, 1))
				end
			end

			local cam = workspace.CurrentCamera
			if cam then
				local screenPt, onScreen = cam:WorldToViewportPoint(portalPos)
				if onScreen and screenPt.Z > 0 then
					local mousePos = UserInputService:GetMouseLocation()
					local pxDist = (Vector2.new(screenPt.X, screenPt.Y) - mousePos).Magnitude
					if pxDist < 260 then
						targetBoost = math.max(targetBoost, math.clamp(1 - (pxDist - 70) / 190, 0, 1))
					end
				end
			end

			portalBoost += (targetBoost - portalBoost) * math.min(1, clampedDt * 4.5)
			portalRibbonAngle += clampedDt * (0.68 + portalBoost * 2.0)
			portalPulsePhase += clampedDt * (3.2 + portalBoost * 5.2)

			local ribbonMdl = refs.portalRibbons
			if ribbonMdl and ribbonMdl:IsA("Model") then
				local cx, cy, cz = ribbonMdl:GetAttribute("CX"), ribbonMdl:GetAttribute("CY"), ribbonMdl:GetAttribute("CZ")
				if cx and cy and cz then
					ribbonMdl:PivotTo(CFrame.new(cx, cy, cz) * CFrame.Angles(0, 0, portalRibbonAngle))
				end
			end

			if refs.portalSparkles then
				refs.portalSparkles.Rate = 32 + portalBoost * 78
				refs.portalSparkles.Speed = NumberRange.new(1.6 + portalBoost * 2.8, 3.6 + portalBoost * 5.4)
			end
			if refs.portalMist then
				refs.portalMist.Rate = 12 + portalBoost * 24
				refs.portalMist.Speed = NumberRange.new(0.8 + portalBoost * 1.8, 2.2 + portalBoost * 3.4)
			end
			if refs.portalLight then
				refs.portalLight.Brightness = 2.0 + math.sin(portalPulsePhase) * 0.35 + portalBoost * 1.9
			end
		end

		-- Reactive fiery orange Practice Solo Gate aura
		local pracGlow = refs.pracGlow
		local pracRibbons = refs.pracRibbons
		if pracGlow and pracGlow.Parent and pracRibbons and pracRibbons:IsA("Model") then
			if pracWorldRef ~= pracRibbons then
				pracWorldRef = pracRibbons
				pracWorldBaseCF = pracRibbons.WorldPivot
			end
			local pTargetBoost = 0
			local pPos = pracGlow.Position
			if hrp then
				local d = (hrp.Position - pPos).Magnitude
				if d < 26 then
					pTargetBoost = math.max(pTargetBoost, math.clamp(1 - (d - 8) / 18, 0, 1))
				end
			end
			local cam = workspace.CurrentCamera
			if cam then
				local sp, onScreen = cam:WorldToViewportPoint(pPos)
				if onScreen and sp.Z > 0 then
					local px = (Vector2.new(sp.X, sp.Y) - UserInputService:GetMouseLocation()).Magnitude
					if px < 220 then
						pTargetBoost = math.max(pTargetBoost, math.clamp(1 - (px - 60) / 160, 0, 1))
					end
				end
			end
			pracBoost += (pTargetBoost - pracBoost) * math.min(1, clampedDt * 4.5)
			pracRibbonAngle += clampedDt * (0.78 + pracBoost * 2.1)
			if pracWorldBaseCF then
				pracRibbons:PivotTo(pracWorldBaseCF * CFrame.Angles(0, 0, pracRibbonAngle))
			end
			if refs.pracSparks then
				refs.pracSparks.Rate = 34 + pracBoost * 72
				refs.pracSparks.Speed = NumberRange.new(1.6 + pracBoost * 2.6, 3.6 + pracBoost * 5.0)
			end
			if refs.pracMist then
				refs.pracMist.Rate = 12 + pracBoost * 22
				refs.pracMist.Speed = NumberRange.new(0.8 + pracBoost * 1.6, 2.2 + pracBoost * 3.0)
			end
			if refs.pracLight then
				refs.pracLight.Brightness = 2.0 + math.sin(pracRibbonAngle * 2.4) * 0.35 + pracBoost * 1.8
			end
		end

		-- Grand animated spin & reactive aura sunburst for the enlarged 3D Lucky Spin Wheel!
		local spinMdl = refs.spinMdl
		if spinMdl and spinMdl.Parent and spinMdl:IsA("Model") then
			if wheelWorldRef ~= spinMdl then
				wheelWorldRef = spinMdl
				wheelWorldBaseCF = spinMdl.WorldPivot
			end
			if wheelWorldBaseCF then
				local speed = if wheelSpinning then 5.2 else 0.45
				spinMdl:PivotTo(wheelWorldBaseCF * CFrame.Angles(0, 0, os.clock() * speed))
			end
		end
		local sunburst = refs.sunburst
		if refs.wAura and sunburst and sunburst.Parent and sunburst:IsA("Model") then
			if wheelAuraRef ~= sunburst then
				wheelAuraRef = sunburst
				wheelAuraBaseCF = sunburst.WorldPivot
			end
			local wTarget = if wheelSpinning then 1 else 0
			if hrp and wheelAuraBaseCF then
				local d = (hrp.Position - wheelAuraBaseCF.Position).Magnitude
				if d < 32 then
					wTarget = math.max(wTarget, math.clamp(1 - (d - 10) / 22, 0, 1))
				end
			end
			wheelAuraBoost += (wTarget - wheelAuraBoost) * math.min(1, clampedDt * 4.0)
			wheelSunburstAngle -= clampedDt * (0.28 + wheelAuraBoost * 1.1)
			if wheelAuraBaseCF then
				sunburst:PivotTo(wheelAuraBaseCF * CFrame.Angles(0, 0, wheelSunburstAngle))
			end
			if refs.wLight then
				refs.wLight.Brightness = 1.85 + math.sin(os.clock() * 3.0) * 0.28 + wheelAuraBoost * 1.35
			end
			if refs.wStardust then refs.wStardust.Rate = 28 + wheelAuraBoost * 36 end
			if refs.wSparks then refs.wSparks.Rate = 22 + wheelAuraBoost * 32 end
			if refs.rbGradCore or refs.rbGradHalo then
				wheelRainbowAngle = (wheelRainbowAngle + clampedDt * (18 + wheelAuraBoost * 28)) % 360
				if refs.rbGradCore then refs.rbGradCore.Rotation = wheelRainbowAngle end
				if refs.rbGradHalo then refs.rbGradHalo.Rotation = (wheelRainbowAngle + 20) % 360 end
			end
		end

		-- Smooth slow flowing War Aura Ring (WeaponShop) & Glam Runway Aura Ring (WardrobeCabin)!
		if lm then
			local function tickCachedRing(ring: any, curAng: number): number
				local host = ring and ring.host
				if not host or not host.Parent then
					return curAng
				end
				local near = if hrp and (hrp.Position - host.Position).Magnitude < 30 then 1 else 0
				local nextAng = (curAng + clampedDt * (16 + near * 24)) % 360
				if ring.cGrad then ring.cGrad.Rotation = nextAng end
				if ring.hGrad then ring.hGrad.Rotation = (nextAng + 22) % 360 end
				return nextAng
			end
			shopAuraAngle = tickCachedRing(refs.shopRing, shopAuraAngle)
			wardAuraAngle = tickCachedRing(refs.wardRing, wardAuraAngle)

			local meshesReadyNow = areAllMeshesReady()
			if meshesReadyNow and not crittersBuiltWithMeshes then
				crittersBuiltWithMeshes = true
				for _, cr in critters do
					rebuildCritterWeapon(cr)
				end
			end

			local centerShow = refs.centerShow
			if centerShow and centerShow.Parent then
				if not holoBundleMdl or holoBundleMdl.Parent ~= centerShow or (meshesReadyNow and not holoBuiltWithMeshes) then
					rebuildCenterHoloBundle(centerShow)
				else
					holoCycleTimer -= clampedDt
					if holoCycleTimer <= 0 then
						holoCycleTimer = 18
						holoPackIdx = (holoPackIdx % #holoPacks) + 1
						rebuildCenterHoloBundle(centerShow)
					end
				end
				if holoBundleMdl and holoBasePivot then
					holoAngle += clampedDt * 0.58
					local bobY = math.sin(os.clock() * 2.1) * 0.42
					holoBundleMdl:PivotTo((holoBasePivot + Vector3.new(0, bobY, 0)) * CFrame.Angles(0, holoAngle, 0))
				end
				if refs.holoBeam then
					refs.holoBeam.Transparency = 0.89 + math.sin(os.clock() * 2.8) * 0.03
				end
			end
		end

		-- Periodically re-randomize every worm's held weapon & paid skin every 2 minutes!
		rerollTimer -= clampedDt
		if rerollTimer <= 0 then
			rerollTimer = 120
			for _, cr in critters do
				assignRandomWeaponAndSkin(cr, true)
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

			if c.WeaponModel then
				c.WeaponModel:PivotTo(handRCF * CFrame.Angles(0, math.rad(-90), 0))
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
