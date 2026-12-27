-- Dedicated Valorant-inspired 3D Skin & Finisher Showcase Modal (Popup!)
-- ZERO idle lag: NO continuous RenderStepped auto-spin — drag mouse/touch to orbit camera & scroll to zoom!
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyConfig = require(Shared:WaitForChild("LobbyConfig"))
local UITheme = require(Shared:WaitForChild("UITheme"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local FinisherEffects = require(Shared:WaitForChild("FinisherEffects"))

local SkinShowcaseModal = {}

export type InitOptions = {
	parent: Instance,
	player: Player,
	shopActionRemote: RemoteEvent,
	onOpen: (() -> ())?,
	onClose: (() -> ())?,
	onLiveMapPreview: ((string) -> ())?,
}

function SkinShowcaseModal.create(opts: InitOptions)
	local parent = opts.parent
	local player = opts.player
	local shopActionRemote = opts.shopActionRemote
	local onOpen = opts.onOpen
	local onClose = opts.onClose
	local onLiveMapPreview = opts.onLiveMapPreview

	local showcaseBackdrop = Instance.new("Frame")
	showcaseBackdrop.Name = "ShowcaseBackdrop"
	showcaseBackdrop.Size = UDim2.fromScale(1, 1)
	showcaseBackdrop.BackgroundColor3 = Color3.fromRGB(6, 9, 16)
	showcaseBackdrop.BackgroundTransparency = 0.24
	showcaseBackdrop.BorderSizePixel = 0
	showcaseBackdrop.Active = true
	showcaseBackdrop.Visible = false
	showcaseBackdrop.ZIndex = 58
	showcaseBackdrop.Parent = parent

	local showcaseCard = Instance.new("Frame")
	showcaseCard.Name = "SkinShowcaseModal"
	showcaseCard.AnchorPoint = Vector2.new(0.5, 0.5)
	showcaseCard.Position = UDim2.fromScale(0.5, 0.5)
	showcaseCard.Size = UDim2.new(0.92, 0, 0.86, 0)
	showcaseCard.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	showcaseCard.BorderSizePixel = 0
	showcaseCard.Visible = false
	showcaseCard.Active = true
	showcaseCard.ZIndex = 60
	showcaseCard.SelectionGroup = true
	showcaseCard.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	showcaseCard.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	showcaseCard.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	showcaseCard.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
	showcaseCard.Parent = parent
	UITheme.addCorner(showcaseCard, UITheme.Radii.Large)

	local showcaseStroke = UITheme.addStroke(showcaseCard, Color3.fromRGB(250, 214, 88), 2.4, 0.08)

	local showcaseSizeConstraint = Instance.new("UISizeConstraint")
	showcaseSizeConstraint.MaxSize = Vector2.new(840, 500)
	showcaseSizeConstraint.MinSize = Vector2.new(340, 320)
	showcaseSizeConstraint.Parent = showcaseCard

	local showcaseTopBar = Instance.new("Frame")
	showcaseTopBar.Size = UDim2.new(1, 0, 0, 5)
	showcaseTopBar.BackgroundColor3 = Color3.fromRGB(250, 214, 88)
	showcaseTopBar.BorderSizePixel = 0
	showcaseTopBar.ZIndex = 61
	showcaseTopBar.Parent = showcaseCard
	UITheme.addCorner(showcaseTopBar, UDim.new(0, 4))

	local scTitle = Instance.new("TextLabel")
	scTitle.Position = UDim2.fromOffset(18, 12)
	scTitle.Size = UDim2.new(1, -180, 0, 26)
	scTitle.BackgroundTransparency = 1
	scTitle.Font = UITheme.Fonts.Display
	scTitle.TextSize = 20
	scTitle.TextXAlignment = Enum.TextXAlignment.Left
	scTitle.TextColor3 = Color3.fromRGB(248, 250, 255)
	scTitle.Text = "โชว์สกิน & Finisher 3D"
	scTitle.ZIndex = 61
	scTitle.Parent = showcaseCard

	local scCloseBtn = Instance.new("TextButton")
	scCloseBtn.Name = "ShowcaseCloseBtn"
	scCloseBtn.AnchorPoint = Vector2.new(1, 0)
	scCloseBtn.Position = UDim2.new(1, -12, 0, 10)
	scCloseBtn.Size = UDim2.fromOffset(36, 32)
	scCloseBtn.BackgroundColor3 = Color3.fromRGB(224, 64, 56)
	scCloseBtn.Font = UITheme.Fonts.Display
	scCloseBtn.TextSize = 18
	scCloseBtn.TextColor3 = UITheme.Colors.TextPrimary
	scCloseBtn.Text = "X"
	scCloseBtn.ZIndex = 62
	scCloseBtn.Parent = showcaseCard
	UITheme.addCorner(scCloseBtn, UITheme.Radii.Small)

	-- Mode Tabs
	local scModeRow = Instance.new("Frame")
	scModeRow.Position = UDim2.fromOffset(16, 46)
	scModeRow.Size = UDim2.new(0.62, -16, 0, 30)
	scModeRow.BackgroundTransparency = 1
	scModeRow.ZIndex = 61
	scModeRow.Parent = showcaseCard

	local scModeList = Instance.new("UIListLayout")
	scModeList.FillDirection = Enum.FillDirection.Horizontal
	scModeList.SortOrder = Enum.SortOrder.LayoutOrder
	scModeList.Padding = UDim.new(0, 6)
	scModeList.Parent = scModeRow

	local scModeButtons: { [string]: TextButton } = {}
	for i, md in {
		{ Id = "finisher", Label = "Finisher 3D" },
		{ Id = "weapon", Label = "ส่องอาวุธ (30)" },
		{ Id = "explosion", Label = "ระเบิด 3D" },
		{ Id = "gravestone", Label = "หลุมศพ 3D" },
	} do
		local mb = Instance.new("TextButton")
		mb.Name = "Mode_" .. md.Id
		mb.LayoutOrder = i
		mb.Size = UDim2.new(0.24, -4, 1, 0)
		mb.BackgroundColor3 = Color3.fromRGB(28, 36, 54)
		mb.Font = UITheme.Fonts.Display
		mb.TextSize = 12
		mb.TextColor3 = UITheme.Colors.TextPrimary
		mb.Text = md.Label
		mb.ZIndex = 62
		mb.Parent = scModeRow
		UITheme.addCorner(mb, UITheme.Radii.Small)
		scModeButtons[md.Id] = mb
	end

	-- 3D Arena ViewportFrame
	local scStageWrap = Instance.new("Frame")
	scStageWrap.Name = "StageWrap"
	scStageWrap.Position = UDim2.fromOffset(16, 82)
	scStageWrap.Size = UDim2.new(0.62, -16, 1, -138)
	scStageWrap.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
	scStageWrap.BorderSizePixel = 0
	scStageWrap.ZIndex = 61
	scStageWrap.Parent = showcaseCard
	UITheme.addCorner(scStageWrap, UITheme.Radii.Medium)
	local scStageStroke = UITheme.addStroke(scStageWrap, Color3.fromRGB(92, 118, 168), 1.8, 0.25)

	local scViewport = Instance.new("ViewportFrame")
	scViewport.Name = "ShowcaseViewport"
	scViewport.Size = UDim2.fromScale(1, 1)
	scViewport.BackgroundColor3 = Color3.fromRGB(12, 16, 28)
	scViewport.BorderSizePixel = 0
	scViewport.Ambient = Color3.fromRGB(178, 190, 218)
	scViewport.LightColor = Color3.fromRGB(255, 248, 232)
	scViewport.LightDirection = Vector3.new(-0.9, -1.1, -1.0)
	scViewport.Active = true
	scViewport.ZIndex = 61
	scViewport.Parent = scStageWrap
	UITheme.addCorner(scViewport, UITheme.Radii.Medium)

	local scCamera = Instance.new("Camera")
	scCamera.FieldOfView = 36
	scCamera.Parent = scViewport
	scViewport.CurrentCamera = scCamera

	local scWorld = Instance.new("WorldModel")
	scWorld.Parent = scViewport

	local scStageBanner = Instance.new("TextLabel")
	scStageBanner.Name = "StageBanner"
	scStageBanner.AnchorPoint = Vector2.new(0.5, 0)
	scStageBanner.Position = UDim2.new(0.5, 0, 0, 10)
	scStageBanner.Size = UDim2.fromOffset(270, 28)
	scStageBanner.BackgroundColor3 = Color3.fromRGB(14, 18, 30)
	scStageBanner.BackgroundTransparency = 0.22
	scStageBanner.Font = UITheme.Fonts.Display
	scStageBanner.TextSize = 15
	scStageBanner.TextColor3 = Color3.fromRGB(255, 224, 98)
	scStageBanner.Text = "ตัวอย่าง Finisher"
	scStageBanner.ZIndex = 63
	scStageBanner.Parent = scStageWrap
	UITheme.addCorner(scStageBanner, UITheme.Radii.Pill)
	UITheme.addStroke(scStageBanner, Color3.fromRGB(255, 214, 88), 1.2, 0.35)

	local scDragHint = Instance.new("TextLabel")
	scDragHint.Name = "DragHint"
	scDragHint.AnchorPoint = Vector2.new(0.5, 1)
	scDragHint.Position = UDim2.new(0.5, 0, 1, -8)
	scDragHint.Size = UDim2.fromOffset(240, 20)
	scDragHint.BackgroundColor3 = Color3.fromRGB(12, 16, 28)
	scDragHint.BackgroundTransparency = 0.35
	scDragHint.Font = UITheme.Fonts.Body
	scDragHint.TextSize = 11
	scDragHint.TextColor3 = Color3.fromRGB(196, 210, 232)
	scDragHint.Text = "ลากเมาส์เพื่อหมุนมุม · เลื่อนลูกกลิ้งเพื่อซูม"
	scDragHint.ZIndex = 63
	scDragHint.Parent = scStageWrap
	UITheme.addCorner(scDragHint, UITheme.Radii.Pill)

	-- Grouped F1-F6 Weapon Picker (2 crisp rows matching ArsenalPanel: 6 color-coded group tabs + 5 items!)
	local scWeaponPicker = Instance.new("Frame")
	scWeaponPicker.Name = "GroupedWeaponPicker"
	scWeaponPicker.AnchorPoint = Vector2.new(0.5, 1)
	scWeaponPicker.Position = UDim2.new(0.5, 0, 1, -6)
	scWeaponPicker.Size = UDim2.new(1, -12, 0, 62)
	scWeaponPicker.BackgroundColor3 = Color3.fromRGB(12, 16, 28)
	scWeaponPicker.BackgroundTransparency = 0.12
	scWeaponPicker.BorderSizePixel = 0
	scWeaponPicker.Visible = false
	scWeaponPicker.ZIndex = 63
	scWeaponPicker.Parent = scStageWrap
	UITheme.addCorner(scWeaponPicker, UDim.new(0, 8))
	UITheme.addStroke(scWeaponPicker, Color3.fromRGB(64, 78, 108), 1.2, 0.35)

	local scGroupRow = Instance.new("Frame")
	scGroupRow.Name = "GroupTabsRow"
	scGroupRow.Position = UDim2.fromOffset(5, 5)
	scGroupRow.Size = UDim2.new(1, -10, 0, 24)
	scGroupRow.BackgroundTransparency = 1
	scGroupRow.ZIndex = 64
	scGroupRow.Parent = scWeaponPicker

	local scGroupLayout = Instance.new("UIListLayout")
	scGroupLayout.FillDirection = Enum.FillDirection.Horizontal
	scGroupLayout.SortOrder = Enum.SortOrder.LayoutOrder
	scGroupLayout.Padding = UDim.new(0, 4)
	scGroupLayout.Parent = scGroupRow

	local scItemsRow = Instance.new("Frame")
	scItemsRow.Name = "GroupItemsRow"
	scItemsRow.Position = UDim2.fromOffset(5, 33)
	scItemsRow.Size = UDim2.new(1, -10, 0, 24)
	scItemsRow.BackgroundTransparency = 1
	scItemsRow.ZIndex = 64
	scItemsRow.Parent = scWeaponPicker

	local scItemsLayout = Instance.new("UIListLayout")
	scItemsLayout.FillDirection = Enum.FillDirection.Horizontal
	scItemsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	scItemsLayout.Padding = UDim.new(0, 4)
	scItemsLayout.Parent = scItemsRow

	local groupColors: { [string]: Color3 } = {
		F1 = Color3.fromRGB(238, 118, 42),
		F2 = Color3.fromRGB(76, 178, 72),
		F3 = Color3.fromRGB(224, 162, 42),
		F4 = Color3.fromRGB(232, 92, 152),
		F5 = Color3.fromRGB(224, 68, 56),
		F6 = Color3.fromRGB(58, 178, 214),
	}

	local scInspectWeapon = "Bazooka"
	local scInspectGroup = "F1"
	local scGroupTabBtns: { [string]: TextButton } = {}
	local activeTierColor = Color3.fromRGB(250, 214, 88)
	local runScene: () -> ()

	local function refreshGroupedPicker()
		local selCat = nil
		for _, cat in UITheme.ArsenalCategories do
			local gCol = groupColors[cat.Key] or activeTierColor
			local gb = scGroupTabBtns[cat.Key]
			local isActive = (cat.Key == scInspectGroup)
			if gb then
				gb.BackgroundColor3 = if isActive then gCol else Color3.fromRGB(26, 33, 48)
				gb.TextColor3 = if isActive then Color3.fromRGB(16, 20, 28) else gCol:Lerp(Color3.new(1, 1, 1), 0.35)
			end
			if isActive then
				selCat = cat
			end
		end

		for _, c in scItemsRow:GetChildren() do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		if not selCat then return end
		local gCol = groupColors[selCat.Key] or activeTierColor
		local count = math.max(1, #selCat.Items)
		for idx, item in selCat.Items do
			local isSel = (item.Id == scInspectWeapon)
			local ib = Instance.new("TextButton")
			ib.Name = "Weapon_" .. item.Id
			ib.LayoutOrder = idx
			ib.Size = UDim2.new(1 / count, -4, 1, 0)
			ib.BackgroundColor3 = if isSel then activeTierColor else Color3.fromRGB(28, 36, 54)
			ib.Font = UITheme.Fonts.Display
			ib.TextSize = 11
			ib.TextTruncate = Enum.TextTruncate.AtEnd
			ib.TextColor3 = if isSel then Color3.fromRGB(16, 20, 28) else UITheme.Colors.TextPrimary
			ib.Text = item.Label
			ib.ZIndex = 65
			ib.Parent = scItemsRow
			UITheme.addCorner(ib, UDim.new(0, 5))
			UITheme.addStroke(ib, if isSel then activeTierColor else gCol, if isSel then 1.6 else 1.0, if isSel then 0.05 else 0.55)
			ib.Activated:Connect(function()
				scInspectWeapon = item.Id
				if runScene then runScene() end
			end)
		end
	end

	local catCount = math.max(1, #UITheme.ArsenalCategories)
	for catIdx, cat in UITheme.ArsenalCategories do
		local gCol = groupColors[cat.Key] or activeTierColor
		local gb = Instance.new("TextButton")
		gb.Name = "GroupTab_" .. cat.Key
		gb.LayoutOrder = catIdx
		gb.Size = UDim2.new(1 / catCount, -4, 1, 0)
		gb.BackgroundColor3 = Color3.fromRGB(26, 33, 48)
		gb.Font = UITheme.Fonts.Display
		gb.TextSize = 11
		gb.TextTruncate = Enum.TextTruncate.AtEnd
		gb.TextColor3 = gCol:Lerp(Color3.new(1, 1, 1), 0.35)
		gb.Text = cat.Key .. " " .. cat.Title
		gb.ZIndex = 65
		gb.Parent = scGroupRow
		UITheme.addCorner(gb, UDim.new(0, 5))
		UITheme.addStroke(gb, gCol, 1.0, 0.45)
		scGroupTabBtns[cat.Key] = gb
		gb.Activated:Connect(function()
			scInspectGroup = cat.Key
			refreshGroupedPicker()
		end)
	end

	-- Bottom Stage Controls
	local scControlsRow = Instance.new("Frame")
	scControlsRow.Position = UDim2.new(0, 16, 1, -48)
	scControlsRow.Size = UDim2.new(0.62, -16, 0, 36)
	scControlsRow.BackgroundTransparency = 1
	scControlsRow.ZIndex = 61
	scControlsRow.Parent = showcaseCard

	local scPrevBtn = Instance.new("TextButton")
	scPrevBtn.Size = UDim2.fromOffset(44, 34)
	scPrevBtn.BackgroundColor3 = Color3.fromRGB(36, 46, 68)
	scPrevBtn.Font = UITheme.Fonts.Display
	scPrevBtn.TextSize = 16
	scPrevBtn.TextColor3 = UITheme.Colors.TextPrimary
	scPrevBtn.Text = "◀"
	scPrevBtn.ZIndex = 62
	scPrevBtn.Parent = scControlsRow
	UITheme.addCorner(scPrevBtn, UITheme.Radii.Small)

	local scReplayBtn = Instance.new("TextButton")
	scReplayBtn.Name = "ShowcaseReplayBtn"
	scReplayBtn.Position = UDim2.fromOffset(52, 0)
	scReplayBtn.Size = UDim2.new(1, -104, 0, 34)
	scReplayBtn.BackgroundColor3 = Color3.fromRGB(238, 128, 36)
	scReplayBtn.Font = UITheme.Fonts.Display
	scReplayBtn.TextSize = 15
	scReplayBtn.TextColor3 = Color3.fromRGB(255, 250, 236)
	scReplayBtn.Text = "เล่น Finisher ซ้ำ"
	scReplayBtn.ZIndex = 62
	scReplayBtn.Parent = scControlsRow
	UITheme.addCorner(scReplayBtn, UITheme.Radii.Small)
	UITheme.addStroke(scReplayBtn, Color3.fromRGB(255, 232, 138), 1.4, 0.2)

	local scNextBtn = Instance.new("TextButton")
	scNextBtn.AnchorPoint = Vector2.new(1, 0)
	scNextBtn.Position = UDim2.new(1, 0, 0, 0)
	scNextBtn.Size = UDim2.fromOffset(44, 34)
	scNextBtn.BackgroundColor3 = Color3.fromRGB(36, 46, 68)
	scNextBtn.Font = UITheme.Fonts.Display
	scNextBtn.TextSize = 16
	scNextBtn.TextColor3 = UITheme.Colors.TextPrimary
	scNextBtn.Text = "▶"
	scNextBtn.ZIndex = 62
	scNextBtn.Parent = scControlsRow
	UITheme.addCorner(scNextBtn, UITheme.Radii.Small)

	-- Right Inspector Panel
	local scInfo = Instance.new("Frame")
	scInfo.Position = UDim2.new(0.62, 10, 0, 46)
	scInfo.Size = UDim2.new(0.38, -26, 1, -60)
	scInfo.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
	scInfo.BorderSizePixel = 0
	scInfo.ZIndex = 61
	scInfo.Parent = showcaseCard
	UITheme.addCorner(scInfo, UITheme.Radii.Medium)
	UITheme.addStroke(scInfo, Color3.fromRGB(58, 72, 98), 1.2, 0.35)

	local scTierBadge = Instance.new("TextLabel")
	scTierBadge.Position = UDim2.fromOffset(12, 12)
	scTierBadge.Size = UDim2.new(1, -24, 0, 24)
	scTierBadge.BackgroundColor3 = Color3.fromRGB(34, 42, 62)
	scTierBadge.Font = UITheme.Fonts.Display
	scTierBadge.TextSize = 13
	scTierBadge.TextColor3 = Color3.fromRGB(250, 214, 88)
	scTierBadge.Text = "★ ตำนาน · Ultra"
	scTierBadge.ZIndex = 62
	scTierBadge.Parent = scInfo
	UITheme.addCorner(scTierBadge, UITheme.Radii.Small)

	local scSkinName = Instance.new("TextLabel")
	scSkinName.Position = UDim2.fromOffset(12, 42)
	scSkinName.Size = UDim2.new(1, -24, 0, 28)
	scSkinName.BackgroundTransparency = 1
	scSkinName.Font = UITheme.Fonts.Display
	scSkinName.TextSize = 22
	scSkinName.TextXAlignment = Enum.TextXAlignment.Left
	scSkinName.TextTruncate = Enum.TextTruncate.AtEnd
	scSkinName.TextColor3 = UITheme.Colors.TextPrimary
	scSkinName.Text = ""
	scSkinName.ZIndex = 62
	scSkinName.Parent = scInfo

	local scThemeSub = Instance.new("TextLabel")
	scThemeSub.Position = UDim2.fromOffset(12, 68)
	scThemeSub.Size = UDim2.new(1, -24, 0, 18)
	scThemeSub.BackgroundTransparency = 1
	scThemeSub.Font = UITheme.Fonts.Body
	scThemeSub.TextSize = 13
	scThemeSub.TextXAlignment = Enum.TextXAlignment.Left
	scThemeSub.TextColor3 = Color3.fromRGB(168, 184, 212)
	scThemeSub.Text = ""
	scThemeSub.ZIndex = 62
	scThemeSub.Parent = scInfo

	local scDescBox = Instance.new("TextLabel")
	scDescBox.Position = UDim2.fromOffset(12, 92)
	scDescBox.Size = UDim2.new(1, -24, 0, 56)
	scDescBox.BackgroundColor3 = Color3.fromRGB(15, 20, 32)
	scDescBox.Font = UITheme.Fonts.Body
	scDescBox.TextSize = 13
	scDescBox.TextWrapped = true
	scDescBox.TextXAlignment = Enum.TextXAlignment.Left
	scDescBox.TextYAlignment = Enum.TextYAlignment.Top
	scDescBox.TextColor3 = Color3.fromRGB(224, 232, 246)
	scDescBox.Text = ""
	scDescBox.ZIndex = 62
	scDescBox.Parent = scInfo
	UITheme.addCorner(scDescBox, UITheme.Radii.Small)
	UITheme.addPadding(scDescBox, 8, 6)

	local scLevelTitle = Instance.new("TextLabel")
	scLevelTitle.Position = UDim2.fromOffset(12, 156)
	scLevelTitle.Size = UDim2.new(1, -24, 0, 18)
	scLevelTitle.BackgroundTransparency = 1
	scLevelTitle.Font = UITheme.Fonts.Display
	scLevelTitle.TextSize = 13
	scLevelTitle.TextXAlignment = Enum.TextXAlignment.Left
	scLevelTitle.TextColor3 = Color3.fromRGB(250, 224, 138)
	scLevelTitle.Text = "ระดับเอฟเฟกต์ (Lv.1 → Lv.4)"
	scLevelTitle.ZIndex = 62
	scLevelTitle.Parent = scInfo

	local scLevelHolder = Instance.new("Frame")
	scLevelHolder.Position = UDim2.fromOffset(12, 176)
	scLevelHolder.Size = UDim2.new(1, -24, 0, 88)
	scLevelHolder.BackgroundTransparency = 1
	scLevelHolder.ZIndex = 62
	scLevelHolder.Parent = scInfo

	local scLevelLayout = Instance.new("UIListLayout")
	scLevelLayout.Padding = UDim.new(0, 4)
	scLevelLayout.Parent = scLevelHolder

	local scVariantRow = Instance.new("Frame")
	scVariantRow.Position = UDim2.fromOffset(12, 270)
	scVariantRow.Size = UDim2.new(1, -24, 0, 26)
	scVariantRow.BackgroundTransparency = 1
	scVariantRow.ZIndex = 62
	scVariantRow.Parent = scInfo

	local scPriceLbl = Instance.new("TextLabel")
	scPriceLbl.AnchorPoint = Vector2.new(0, 1)
	scPriceLbl.Position = UDim2.new(0, 12, 1, -92)
	scPriceLbl.Size = UDim2.new(1, -24, 0, 26)
	scPriceLbl.BackgroundColor3 = Color3.fromRGB(22, 58, 42)
	scPriceLbl.Font = UITheme.Fonts.Display
	scPriceLbl.TextSize = 14
	scPriceLbl.TextColor3 = Color3.fromRGB(118, 255, 168)
	scPriceLbl.Text = "ฟรี"
	scPriceLbl.ZIndex = 62
	scPriceLbl.Parent = scInfo
	UITheme.addCorner(scPriceLbl, UITheme.Radii.Small)

	local scEquipBtn = Instance.new("TextButton")
	scEquipBtn.Name = "ShowcaseEquipBtn"
	scEquipBtn.AnchorPoint = Vector2.new(0, 1)
	scEquipBtn.Position = UDim2.new(0, 12, 1, -48)
	scEquipBtn.Size = UDim2.new(1, -24, 0, 36)
	scEquipBtn.BackgroundColor3 = Color3.fromRGB(64, 178, 255)
	scEquipBtn.Font = UITheme.Fonts.Display
	scEquipBtn.TextSize = 16
	scEquipBtn.TextColor3 = UITheme.Colors.TextPrimary
	scEquipBtn.Text = "สวมใส่สกินนี้"
	scEquipBtn.ZIndex = 62
	scEquipBtn.Parent = scInfo
	UITheme.addCorner(scEquipBtn, UITheme.Radii.Small)

	local scLiveMapBtn = Instance.new("TextButton")
	scLiveMapBtn.Name = "ShowcaseLiveMapBtn"
	scLiveMapBtn.AnchorPoint = Vector2.new(0, 1)
	scLiveMapBtn.Position = UDim2.new(0, 12, 1, -10)
	scLiveMapBtn.Size = UDim2.new(1, -24, 0, 30)
	scLiveMapBtn.BackgroundColor3 = Color3.fromRGB(48, 56, 82)
	scLiveMapBtn.Font = UITheme.Fonts.Display
	scLiveMapBtn.TextSize = 13
	scLiveMapBtn.TextColor3 = Color3.fromRGB(245, 232, 196)
	scLiveMapBtn.Text = "ลองยิงโชว์บนแมพจริง"
	scLiveMapBtn.Visible = (onLiveMapPreview ~= nil)
	scLiveMapBtn.ZIndex = 62
	scLiveMapBtn.Parent = scInfo
	UITheme.addCorner(scLiveMapBtn, UITheme.Radii.Small)

	-- Orbit camera state (ZERO auto-spin — updates ONLY while dragging or zooming!)
	local showcaseOpen = false
	local showcaseMode = "finisher"
	local showcaseItemId = "xmas_northstar"
	local showcaseRunToken = 0

	local orbitTarget = Vector3.new(0, 4.0, 0)
	local orbitYaw = 0
	local orbitPitch = math.rad(14)
	local orbitDist = 30
	local orbitMinDist = 5
	local orbitMaxDist = 56
	local isDragging = false
	local lastDragPos = Vector2.zero
	local lastDragEndAt = 0

	local function applyOrbitCamera()
		local cp = math.cos(orbitPitch)
		local offset = Vector3.new(
			math.sin(orbitYaw) * cp * orbitDist,
			math.sin(orbitPitch) * orbitDist,
			math.cos(orbitYaw) * cp * orbitDist
		)
		scCamera.CFrame = CFrame.lookAt(orbitTarget + offset, orbitTarget)
	end

	-- Manual drag-to-orbit (mouse + touch) + scroll zoom right on ViewportFrame!
	scViewport.InputBegan:Connect(function(input: InputObject)
		if not showcaseOpen then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDragging = true
			lastDragPos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if isDragging then
				lastDragEndAt = os.clock()
			end
			isDragging = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if not showcaseOpen then return end
		if isDragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local cur = Vector2.new(input.Position.X, input.Position.Y)
			local delta = cur - lastDragPos
			lastDragPos = cur
			orbitYaw -= delta.X * 0.012
			orbitPitch = math.clamp(orbitPitch + delta.Y * 0.010, math.rad(-25), math.rad(72))
			applyOrbitCamera()
		end
	end)
	scViewport.InputChanged:Connect(function(input: InputObject)
		if not showcaseOpen then return end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			orbitDist = math.clamp(orbitDist - input.Position.Z * 2.2, orbitMinDist, orbitMaxDist)
			applyOrbitCamera()
		end
	end)

	local function getCatalogForMode(mode: string): { any }
		if mode == "explosion" then return LobbyConfig.EXPLOSION_CATALOG
		elseif mode == "gravestone" then return LobbyConfig.GRAVESTONE_CATALOG
		else return LobbyConfig.WEAPON_SHOP_CATALOG end
	end

	local function clearWorld()
		for _, c in scWorld:GetChildren() do
			c:Destroy()
		end
	end

	local function buildArena(accentCol: Color3)
		local floor = Instance.new("Part")
		floor.Size = Vector3.new(64, 1.2, 64)
		floor.Position = Vector3.new(0, -0.6, 0)
		floor.Color = Color3.fromRGB(22, 28, 42)
		floor.Material = Enum.Material.SmoothPlastic
		floor.Anchored = true
		floor.Parent = scWorld

		local ped = Instance.new("Part")
		ped.Shape = Enum.PartType.Cylinder
		ped.Size = Vector3.new(0.65, 11.5, 11.5)
		ped.CFrame = CFrame.new(0, 0.32, 0) * CFrame.Angles(0, 0, math.rad(90))
		ped.Color = Color3.fromRGB(36, 44, 66)
		ped.Material = Enum.Material.Metal
		ped.Anchored = true
		ped.Parent = scWorld

		local rim = Instance.new("Part")
		rim.Shape = Enum.PartType.Cylinder
		rim.Size = Vector3.new(0.28, 12.6, 12.6)
		rim.CFrame = CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, math.rad(90))
		rim.Color = accentCol
		rim.Material = Enum.Material.Neon
		rim.Anchored = true
		rim.Parent = scWorld
	end

	local api = {}

	function api.close()
		if not showcaseOpen then return end
		showcaseOpen = false
		isDragging = false
		showcaseRunToken += 1
		clearWorld()
		showcaseBackdrop.Visible = false
		showcaseCard.Visible = false
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(showcaseCard) then
			GuiService.SelectedObject = nil
		end
		if onClose then onClose() end
	end

	function api.isOpen(): boolean
		return showcaseOpen
	end

	runScene = function()
		showcaseRunToken += 1
		local myTok = showcaseRunToken
		clearWorld()

		-- Gate 3D Showcase behind asset readiness with crisp shimmer skeleton overlay!
		local LoadingSkeleton = require(Shared:WaitForChild("LoadingSkeleton"))
		if not LoadingSkeleton.areAssetsReady() then
			local oldSk = scViewport:FindFirstChild("TileSkeletonOverlay")
			if oldSk then oldSk:Destroy() end
			local skOv = LoadingSkeleton.addTileOverlay(scViewport, 10)
			scDescBox.Text = "กำลังโหลดโมเดล 3D และลวดลายสกิน..."
			local c1, c2
			local function check()
				if showcaseRunToken ~= myTok or not showcaseOpen then
					if c1 then c1:Disconnect() end
					if c2 then c2:Disconnect() end
					return
				end
				if LoadingSkeleton.areAssetsReady() then
					if c1 then c1:Disconnect() end
					if c2 then c2:Disconnect() end
					LoadingSkeleton.clearTileOverlay(skOv)
					runScene()
				end
			end
			c1 = ReplicatedStorage:GetAttributeChangedSignal("WeaponMeshesReady"):Connect(check)
			c2 = ReplicatedStorage:GetAttributeChangedSignal("SkinMeshesReady"):Connect(check)
			return
		end
		local oldSk = scViewport:FindFirstChild("TileSkeletonOverlay")
		if oldSk then oldSk:Destroy() end

		local list = getCatalogForMode(showcaseMode)
		local item = LobbyConfig.findById(list, showcaseItemId) or list[1]
		showcaseItemId = item.Id
		local tier = LobbyConfig.getTierInfo(item)
		local accentCol = item.Accent or item.Ring or tier.Color

		showcaseStroke.Color = tier.Color
		showcaseTopBar.BackgroundColor3 = tier.Color
		scStageStroke.Color = tier.Color
		scTierBadge.Text = string.format("%s %s · %s", tier.Symbol, tier.Thai, tier.Eng)
		scTierBadge.TextColor3 = tier.Color
		scSkinName.Text = item.Name
		scThemeSub.Text = item.ThemeName or (item.WeaponLabel or "")
		scDescBox.Text = if showcaseMode == "finisher" and item.FinisherName
			then (item.FinisherName .. "\n" .. (item.FinisherDesc or item.Desc or ""))
			else (item.Desc or "")

		for mId, mb in scModeButtons do
			mb.BackgroundColor3 = if mId == showcaseMode then tier.Color else Color3.fromRGB(28, 36, 54)
			mb.TextColor3 = if mId == showcaseMode then Color3.fromRGB(16, 20, 30) else UITheme.Colors.TextPrimary
		end
		activeTierColor = tier.Color
		scWeaponPicker.Visible = (showcaseMode == "weapon")
		scDragHint.Position = UDim2.new(0.5, 0, 1, if showcaseMode == "weapon" then -74 else -8)
		if showcaseMode == "weapon" then
			refreshGroupedPicker()
		end

		for _, c in scLevelHolder:GetChildren() do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		local maxLv = item.MaxLevel or (if showcaseMode == "finisher" then 4 else 2)
		local lvLabels = {
			"Lv.1 · สีและวัสดุพื้นฐาน",
			"Lv.2 · ปรับทรง 3 มิติพิเศษ",
			"Lv.3 · เส้นแสง & ออร่าเรืองแสง",
			"Lv.4 · ท่าปิดฉาก Finisher เฉพาะตัว",
		}
		for lv = 1, 4 do
			local unlocked = (lv <= maxLv)
			local row = Instance.new("TextLabel")
			row.Size = UDim2.new(1, 0, 0, 19)
			row.BackgroundColor3 = if unlocked then Color3.fromRGB(28, 38, 56) else Color3.fromRGB(18, 22, 32)
			row.Font = UITheme.Fonts.Body
			row.TextSize = 11
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = if unlocked then tier.Color else Color3.fromRGB(98, 108, 128)
			row.Text = "  " .. (if unlocked then "✓ " else "— ") .. lvLabels[lv]
			row.ZIndex = 62
			row.Parent = scLevelHolder
			UITheme.addCorner(row, UDim.new(0, 4))
		end

		for _, c in scVariantRow:GetChildren() do
			c:Destroy()
		end
		local vl = Instance.new("UIListLayout")
		vl.FillDirection = Enum.FillDirection.Horizontal
		vl.SortOrder = Enum.SortOrder.LayoutOrder
		vl.VerticalAlignment = Enum.VerticalAlignment.Center
		vl.Padding = UDim.new(0, 6)
		vl.Parent = scVariantRow
		local vTag = Instance.new("TextLabel")
		vTag.LayoutOrder = 0
		vTag.Size = UDim2.fromOffset(48, 22)
		vTag.BackgroundTransparency = 1
		vTag.Font = UITheme.Fonts.Body
		vTag.TextSize = 11
		vTag.TextXAlignment = Enum.TextXAlignment.Left
		vTag.TextColor3 = Color3.fromRGB(168, 184, 212)
		vTag.Text = "โทนสี:"
		vTag.ZIndex = 62
		vTag.Parent = scVariantRow
		local swatches = item.Variants or { item.Primary or item.Mid or accentCol, accentCol }
		for vi, col in swatches do
			local dot = Instance.new("Frame")
			dot.LayoutOrder = vi
			dot.Size = UDim2.fromOffset(18, 18)
			dot.BackgroundColor3 = col
			dot.BorderSizePixel = 0
			dot.ZIndex = 62
			dot.Parent = scVariantRow
			UITheme.addCorner(dot, UITheme.Radii.Pill)
			UITheme.addStroke(dot, Color3.fromRGB(240, 244, 255), 1.2, 0.35)
		end

		local rbx = item.RobuxPrice or 0
		scPriceLbl.Text = if rbx <= 0 then "ฟรี (ใช้ได้เลย)" else string.format("R$ %d  ·  %d Coins", rbx, item.Price or 0)
		local cat = if showcaseMode == "explosion" then "explosion" elseif showcaseMode == "gravestone" then "gravestone" else "weapon"
		local eqAttr = if cat == "explosion" then "EquippedExplosionSkin" elseif cat == "gravestone" then "EquippedGravestoneSkin" else "EquippedWeaponSkin"
		local isEq = (tostring(player:GetAttribute(eqAttr) or "") == item.Id)
		scEquipBtn.Text = if isEq then "✓ กำลังสวมใส่อยู่" else "สวมใส่สกินนี้"
		scEquipBtn.BackgroundColor3 = if isEq then Color3.fromRGB(58, 206, 138) else tier.Color
		scEquipBtn.TextColor3 = if isEq then Color3.fromRGB(12, 22, 18) else Color3.fromRGB(16, 20, 30)
		scLiveMapBtn.Visible = (onLiveMapPreview ~= nil and showcaseMode == "finisher")

		scReplayBtn.Text = if showcaseMode == "finisher" then "เล่น Finisher ซ้ำ"
			elseif showcaseMode == "explosion" then "ระเบิดซ้ำอีกครั้ง"
			else "รีเซ็ตมุมกล้อง"

		scViewport.LightColor = Color3.fromRGB(255, 248, 232)
		scViewport.Ambient = Color3.fromRGB(178, 190, 218)
		buildArena(accentCol)

		if showcaseMode == "finisher" then
			scCamera.FieldOfView = 38
			orbitTarget = Vector3.new(0, 6.2, 0)
			orbitYaw = 0
			orbitPitch = math.rad(10)
			orbitDist = 34
			applyOrbitCamera()
			scStageBanner.Text = "ปิดฉาก · " .. (item.FinisherName or "ตัวอย่าง Finisher")
			scStageBanner.TextColor3 = tier.Color

			local dummy = FinisherEffects.spawnDummyTarget(scWorld, Vector3.new(0, 0.65, 0))
			task.delay(0.28, function()
				if not showcaseOpen or showcaseRunToken ~= myTok then return end
				FinisherEffects.playWeaponFinisher(scWorld, Vector3.new(0, 0.65, 0), item.Id, {
					scale = 0.72,
					victimModel = dummy,
					isCancelled = function() return (not showcaseOpen) or (showcaseRunToken ~= myTok) end,
					onImpact = function(flashCol)
						scViewport.LightColor = flashCol
						task.delay(0.22, function()
							if showcaseRunToken == myTok then
								scViewport.LightColor = Color3.fromRGB(255, 248, 232)
							end
						end)
					end,
				})
				task.delay(3.4, function()
					if not showcaseOpen or showcaseRunToken ~= myTok then return end
					if dummy.Parent then dummy:Destroy() end
					local gId = tostring(player:GetAttribute("EquippedGravestoneSkin") or "grave_classic")
					local gm = Instance.new("Model")
					local gPiv = Instance.new("Part")
					gPiv.Size = Vector3.new(0.2, 0.2, 0.2); gPiv.Transparency = 1; gPiv.Anchored = true; gPiv.CanCollide = false
					gPiv.CFrame = CFrame.new(0, -1.8, 0)
					gPiv.Parent = gm; gm.PrimaryPart = gPiv
					WeaponModels.buildGravestone(gm, gPiv, gId, true)
					gm.Parent = scWorld
					for _, p in gm:GetChildren() do
						if p:IsA("BasePart") then
							TweenService:Create(p, TweenInfo.new(0.48, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
								CFrame = p.CFrame + Vector3.new(0, 3.85, 0),
							}):Play()
						end
					end
					scStageBanner.Text = "จบแล้ว · กดเล่นซ้ำได้ด้านล่าง"
				end)
			end)

		elseif showcaseMode == "explosion" then
			scCamera.FieldOfView = 38
			orbitTarget = Vector3.new(0, 3.8, 0)
			orbitYaw = 0
			orbitPitch = math.rad(12)
			orbitDist = 27
			applyOrbitCamera()
			scStageBanner.Text = "ระเบิด · " .. item.Name
			scStageBanner.TextColor3 = accentCol
			FinisherEffects.spawnDummyTarget(scWorld, Vector3.new(0, 0.65, 0))
			task.delay(0.18, function()
				if not showcaseOpen or showcaseRunToken ~= myTok then return end
				FinisherEffects.playExplosionPreview(scWorld, Vector3.new(0, 0.65, 0), item.Id, 0.72)
			end)

		elseif showcaseMode == "gravestone" then
			scCamera.FieldOfView = 34
			orbitTarget = Vector3.new(0, 2.1, 0)
			orbitYaw = math.rad(-22)
			orbitPitch = math.rad(14)
			orbitDist = 13.5
			applyOrbitCamera()
			scStageBanner.Text = "หลุมศพ · " .. item.Name
			scStageBanner.TextColor3 = tier.Color
			local gm = Instance.new("Model")
			local gPiv = Instance.new("Part")
			gPiv.Size = Vector3.new(0.2, 0.2, 0.2); gPiv.Transparency = 1; gPiv.Anchored = true; gPiv.CanCollide = false
			gPiv.CFrame = CFrame.new(0, 2.05, 0)
			gPiv.Parent = gm; gm.PrimaryPart = gPiv
			WeaponModels.buildGravestone(gm, gPiv, item.Id, true)
			gm.Parent = scWorld

		else
			local meta = WeaponModels.PreviewMeta[scInspectWeapon] or WeaponModels.PreviewMeta.Bazooka
			scCamera.FieldOfView = 32
			orbitTarget = Vector3.new(0, 2.5, 0)
			orbitYaw = math.rad(-26)
			orbitPitch = math.rad(14)
			orbitDist = math.max(10.5, meta.dist + 5.6)
			applyOrbitCamera()
			scStageBanner.Text = "ส่องอาวุธ 3D · " .. item.Name
			scStageBanner.TextColor3 = tier.Color

			local wm = Instance.new("Model")
			local wPiv = Instance.new("Part")
			wPiv.Size = Vector3.new(0.2, 0.2, 0.2); wPiv.Transparency = 1; wPiv.Anchored = true; wPiv.CanCollide = false
			wPiv.CFrame = CFrame.new(0, 3.2, 0)
			wPiv.Parent = wm; wm.PrimaryPart = wPiv
			WeaponModels.buildGeometry(wm, wPiv, scInspectWeapon, item, true)
			-- Center geometry cleanly around (0, 3.2, 0) so dragging orbits right around the weapon!
			local centerShift = meta.center
			for _, p in wm:GetChildren() do
				if p:IsA("BasePart") then
					p.CFrame = p.CFrame - centerShift
				end
			end
			wm.Parent = scWorld
		end
	end

	function api.open(mode: string, itemId: string?)
		showcaseMode = mode
		if itemId and itemId ~= "" then
			showcaseItemId = itemId
		elseif mode == "explosion" then
			showcaseItemId = tostring(player:GetAttribute("EquippedExplosionSkin") or "exp_classic")
		elseif mode == "gravestone" then
			showcaseItemId = tostring(player:GetAttribute("EquippedGravestoneSkin") or "grave_classic")
		else
			showcaseItemId = tostring(player:GetAttribute("EquippedWeaponSkin") or "xmas_northstar")
		end
		if not showcaseOpen then
			showcaseOpen = true
			if onOpen then onOpen() end
		end
		showcaseBackdrop.Visible = true
		showcaseCard.Visible = true
		runScene()
	end

	scCloseBtn.Activated:Connect(api.close)
	showcaseBackdrop.InputBegan:Connect(function(input: InputObject)
		if not showcaseOpen or isDragging then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local px, py = input.Position.X, input.Position.Y
			local pos = showcaseCard.AbsolutePosition
			local sz = showcaseCard.AbsoluteSize
			if px < pos.X or px > pos.X + sz.X or py < pos.Y or py > pos.Y + sz.Y then
				api.close()
			end
		end
	end)
	scReplayBtn.Activated:Connect(function()
		runScene()
	end)
	for mId, mb in scModeButtons do
		mb.Activated:Connect(function()
			showcaseMode = mId
			local list = getCatalogForMode(mId)
			if not LobbyConfig.findById(list, showcaseItemId) then
				if mId == "explosion" then
					showcaseItemId = tostring(player:GetAttribute("EquippedExplosionSkin") or "exp_classic")
				elseif mId == "gravestone" then
					showcaseItemId = tostring(player:GetAttribute("EquippedGravestoneSkin") or "grave_classic")
				else
					showcaseItemId = tostring(player:GetAttribute("EquippedWeaponSkin") or "w_classic")
				end
			end
			runScene()
		end)
	end
	scPrevBtn.Activated:Connect(function()
		local list = getCatalogForMode(showcaseMode)
		local idx = 1
		for i, it in list do if it.Id == showcaseItemId then idx = i; break end end
		idx = if idx <= 1 then #list else idx - 1
		showcaseItemId = list[idx].Id
		runScene()
	end)
	scNextBtn.Activated:Connect(function()
		local list = getCatalogForMode(showcaseMode)
		local idx = 1
		for i, it in list do if it.Id == showcaseItemId then idx = i; break end end
		idx = if idx >= #list then 1 else idx + 1
		showcaseItemId = list[idx].Id
		runScene()
	end)
	scEquipBtn.Activated:Connect(function()
		local cat = if showcaseMode == "explosion" then "explosion" elseif showcaseMode == "gravestone" then "gravestone" else "weapon"
		shopActionRemote:FireServer(cat, showcaseItemId)
		task.delay(0.18, function()
			if showcaseOpen then runScene() end
		end)
	end)
	scLiveMapBtn.Activated:Connect(function()
		local skinId = showcaseItemId
		api.close()
		if onLiveMapPreview then
			onLiveMapPreview(skinId)
		end
	end)

	return api
end

return SkinShowcaseModal
