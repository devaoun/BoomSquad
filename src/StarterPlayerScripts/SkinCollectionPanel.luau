-- Clean 2-Tab Valorant-style Skin Collection Panel (Weapon Sets w/ 6 Hero Weapons per row + Separate Gravestones!)
-- Extracted from BoomClient to stay cleanly under Luau's 200-local register limit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UITheme = require(Shared:WaitForChild("UITheme"))
local LobbyConfig = require(Shared:WaitForChild("LobbyConfig"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local LoadingSkeleton = require(Shared:WaitForChild("LoadingSkeleton"))

local SkinCollectionPanel = {}

-- Pull camera back comfortably so even wide Legendary skin wings/rings never clip mini-cards!
local HERO_CAM_SPECS: { [string]: { pos: Vector3, look: Vector3, rot: CFrame } } = {
	Bazooka = {
		pos = Vector3.new(1.0, 0.9, 11.4),
		look = Vector3.new(1.0, 0.1, 0),
		rot = CFrame.Angles(math.rad(-10), math.rad(-20), math.rad(24)),
	},
	Grenade = {
		pos = Vector3.new(0, 0.6, 6.2),
		look = Vector3.new(0, 0.1, 0),
		rot = CFrame.Angles(math.rad(-8), math.rad(-18), 0),
	},
	Bat = {
		pos = Vector3.new(1.5, 0.5, 10.6),
		look = Vector3.new(1.5, 0.1, 0),
		rot = CFrame.Angles(math.rad(-8), math.rad(-16), math.rad(34)),
	},
	TurboChicken = {
		pos = Vector3.new(0, 0.8, 7.6),
		look = Vector3.new(0, 0.25, 0),
		rot = CFrame.Angles(math.rad(-8), math.rad(-22), 0),
	},
	AirDrop = {
		pos = Vector3.new(0, 1.0, 7.4),
		look = Vector3.new(0, 0.25, 0),
		rot = CFrame.Angles(math.rad(-10), math.rad(-24), 0),
	},
	Grapple = {
		pos = Vector3.new(0.8, 0.6, 8.8),
		look = Vector3.new(0.8, 0.05, 0),
		rot = CFrame.Angles(math.rad(-8), math.rad(-20), math.rad(16)),
	},
}

local function buildWeaponMiniViewport(parent: Instance, wName: string, skinItem: any, tierColor: Color3, order: number, pendingQueue: { () -> () })
	local wm = UITheme.WeaponsMeta[wName]
	local cell = Instance.new("Frame")
	cell.Name = "Hero_" .. wName
	cell.LayoutOrder = order
	cell.Size = UDim2.new(1 / 6, -4, 1, 0)
	cell.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	cell.BorderSizePixel = 0
	cell.Parent = parent
	UITheme.addCorner(cell, UDim.new(0, 6))
	UITheme.addStroke(cell, tierColor, 1.0, 0.55)

	local vp = Instance.new("ViewportFrame")
	vp.Position = UDim2.fromOffset(1, 1)
	vp.Size = UDim2.new(1, -2, 1, -16)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(185, 195, 218)
	vp.LightColor = Color3.fromRGB(255, 248, 232)
	vp.LightDirection = Vector3.new(-0.8, -1.0, -1.2)
	vp.Parent = cell

	-- Show shimmer skeleton until this specific card's 3D Blender mesh finishes populating!
	local skelOv = LoadingSkeleton.addTileOverlay(vp, 5)

	local lbl = Instance.new("TextLabel")
	lbl.AnchorPoint = Vector2.new(0.5, 1)
	lbl.Position = UDim2.new(0.5, 0, 1, -1)
	lbl.Size = UDim2.new(1, -2, 0, 14)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Body
	lbl.TextSize = 10
	lbl.TextColor3 = UITheme.Colors.TextMuted
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Text = if wm then wm.Label else wName
	lbl.Parent = cell

	table.insert(pendingQueue, function()
		if not vp.Parent then return end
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
		local spec = HERO_CAM_SPECS[wName] or HERO_CAM_SPECS.Bazooka
		piv.CFrame = spec.rot
		piv.Parent = mdl
		mdl.PrimaryPart = piv

		WeaponModels.buildGeometry(mdl, piv, wName, skinItem, true)
		cam.CFrame = CFrame.lookAt(spec.pos, spec.look)
		mdl.Parent = vp
		LoadingSkeleton.clearTileOverlay(skelOv)
	end)
end

local function buildGraveViewport(parent: Instance, graveItem: any, tierColor: Color3, pendingQueue: { () -> () })
	local vp = Instance.new("ViewportFrame")
	vp.Name = "GraveThumb3D"
	vp.Position = UDim2.fromOffset(10, 6)
	vp.Size = UDim2.fromOffset(62, 62)
	vp.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(190, 200, 222)
	vp.LightColor = Color3.fromRGB(255, 248, 232)
	vp.LightDirection = Vector3.new(-0.8, -1.0, -1.2)
	vp.Parent = parent
	UITheme.addCorner(vp, UDim.new(0, 8))
	UITheme.addStroke(vp, tierColor, 1.4, 0.3)

	local skelOv = LoadingSkeleton.addTileOverlay(vp, 7)

	table.insert(pendingQueue, function()
		if not vp.Parent then return end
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
		piv.CFrame = CFrame.Angles(0, math.rad(-18), 0)
		piv.Parent = mdl
		mdl.PrimaryPart = piv
		WeaponModels.buildGravestone(mdl, piv, graveItem.Id, true)
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.5, 9.6), Vector3.new(0, 0.55, 0))
		mdl.Parent = vp
		LoadingSkeleton.clearTileOverlay(skelOv)
	end)
end

function SkinCollectionPanel.create(deps: {
	parent: Instance,
	player: Player,
	shopActionRemote: RemoteEvent,
	onOpenShowcase: (mode: string, itemId: string?) -> (),
	onClose: () -> (),
	onRefreshProfile: () -> (),
})
	local panel = Instance.new("Frame")
	panel.Name = "SkinDrawer"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.52)
	panel.Size = UDim2.new(0.94, 0, 0.84, 0)
	panel.BackgroundColor3 = Color3.fromRGB(15, 20, 30)
	panel.BackgroundTransparency = 0.02
	panel.Visible = false
	panel.ZIndex = 30
	panel.Parent = deps.parent
	UITheme.addCorner(panel, UITheme.Radii.Large)
	UITheme.addStroke(panel, Color3.fromRGB(245, 214, 118), 2.2, 0.14)
	do
		local sc = Instance.new("UISizeConstraint")
		sc.MaxSize = Vector2.new(880, 560)
		sc.MinSize = Vector2.new(360, 320)
		sc.Parent = panel
	end

	local hdr = Instance.new("TextLabel")
	hdr.Position = UDim2.fromOffset(16, 10)
	hdr.Size = UDim2.new(1, -160, 0, 24)
	hdr.BackgroundTransparency = 1
	hdr.Font = UITheme.Fonts.Display
	hdr.TextSize = 20
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.TextColor3 = Color3.fromRGB(250, 224, 138)
	hdr.Text = "คอลเลกชันสกิน · ห้องซ้อม"
	hdr.Parent = panel

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseSkinDrawerBtn"
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -14, 0, 10)
	closeBtn.Size = UDim2.fromOffset(124, 30)
	closeBtn.BackgroundColor3 = Color3.fromRGB(48, 58, 84)
	closeBtn.Font = UITheme.Fonts.Display
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = UITheme.Colors.TextPrimary
	closeBtn.Text = "◀ กลับคลังอาวุธ"
	closeBtn.Parent = panel
	UITheme.addCorner(closeBtn, UITheme.Radii.Small)
	UITheme.addStroke(closeBtn, Color3.fromRGB(245, 230, 196), 1.4, 0.3)

	local subHdr = Instance.new("TextLabel")
	subHdr.Position = UDim2.fromOffset(16, 34)
	subHdr.Size = UDim2.new(1, -160, 0, 16)
	subHdr.BackgroundTransparency = 1
	subHdr.Font = UITheme.Fonts.Body
	subHdr.TextSize = 11
	subHdr.TextXAlignment = Enum.TextXAlignment.Left
	subHdr.TextColor3 = Color3.fromRGB(132, 238, 186)
	subHdr.Text = if Config.DEV_UNLOCK_ALL
		then "สกินอาวุธรวมเอฟเฟ็คระเบิด & Finisher ในตัว · หลุมศพซื้อแยก (ใส่ฟรีในห้องซ้อม!)"
		else "สกินอาวุธรวมเอฟเฟ็คระเบิด & Finisher ในตัว · หลุมศพซื้อแยก"
	subHdr.Parent = panel

	-- 2 Clean Tabs: อาวุธ (10) | หลุมศพ (6)
	local tabRow = Instance.new("Frame")
	tabRow.Position = UDim2.fromOffset(14, 54)
	tabRow.Size = UDim2.new(1, -28, 0, 32)
	tabRow.BackgroundTransparency = 1
	tabRow.Parent = panel

	local weaponTabBtn = Instance.new("TextButton")
	weaponTabBtn.Name = "Tab_Weapon"
	weaponTabBtn.Size = UDim2.new(0.49, 0, 1, 0)
	weaponTabBtn.BackgroundColor3 = Color3.fromRGB(245, 149, 91)
	weaponTabBtn.Font = UITheme.Fonts.Display
	weaponTabBtn.TextSize = 14
	weaponTabBtn.TextColor3 = UITheme.Colors.TextPrimary
	weaponTabBtn.Text = string.format("อาวุธ + ระเบิด + Finisher (%d)", #LobbyConfig.WEAPON_SHOP_CATALOG)
	weaponTabBtn.Parent = tabRow
	UITheme.addCorner(weaponTabBtn, UITheme.Radii.Small)

	local graveTabBtn = Instance.new("TextButton")
	graveTabBtn.Name = "Tab_Gravestone"
	graveTabBtn.Position = UDim2.new(0.51, 0, 0, 0)
	graveTabBtn.Size = UDim2.new(0.49, 0, 1, 0)
	graveTabBtn.BackgroundColor3 = UITheme.Colors.SurfaceSoft
	graveTabBtn.Font = UITheme.Fonts.Display
	graveTabBtn.TextSize = 14
	graveTabBtn.TextColor3 = UITheme.Colors.TextPrimary
	graveTabBtn.Text = string.format("หลุมศพ (%d)", #LobbyConfig.GRAVESTONE_CATALOG)
	graveTabBtn.Parent = tabRow
	UITheme.addCorner(graveTabBtn, UITheme.Radii.Small)

	-- Tier Filter Chip Row (ทั้งหมด / ธรรมดา / หายาก / ขั้นเทพ / ตำนาน)
	local filterRow = Instance.new("Frame")
	filterRow.Name = "TierFilterRow"
	filterRow.Position = UDim2.fromOffset(14, 92)
	filterRow.Size = UDim2.new(1, -28, 0, 26)
	filterRow.BackgroundTransparency = 1
	filterRow.Parent = panel

	local filterLayout = Instance.new("UIListLayout")
	filterLayout.FillDirection = Enum.FillDirection.Horizontal
	filterLayout.SortOrder = Enum.SortOrder.LayoutOrder
	filterLayout.Padding = UDim.new(0, 6)
	filterLayout.Parent = filterRow

	local filterBtns: { [string]: TextButton } = {}
	local filterSpecs = {
		{ key = "all", label = "ทั้งหมด", color = Color3.fromRGB(235, 214, 138) },
		{ key = "common", label = "• ธรรมดา", color = LobbyConfig.SKIN_TIERS.common.Color },
		{ key = "rare", label = "◆ หายาก", color = LobbyConfig.SKIN_TIERS.rare.Color },
		{ key = "epic", label = "▲ ขั้นเทพ", color = LobbyConfig.SKIN_TIERS.epic.Color },
		{ key = "legend", label = "★ ตำนาน", color = LobbyConfig.SKIN_TIERS.legend.Color },
	}
	for idx, fs in filterSpecs do
		local b = Instance.new("TextButton")
		b.Name = "Filter_" .. fs.key
		b.LayoutOrder = idx
		b.Size = UDim2.new(0, 88, 1, 0)
		b.BackgroundColor3 = if fs.key == "all" then fs.color else Color3.fromRGB(26, 33, 48)
		b.Font = UITheme.Fonts.Display
		b.TextSize = 12
		b.TextColor3 = if fs.key == "all" then Color3.fromRGB(16, 20, 28) else fs.color
		b.Text = fs.label
		b.Parent = filterRow
		UITheme.addCorner(b, UITheme.Radii.Pill)
		UITheme.addStroke(b, fs.color, 1.2, 0.35)
		filterBtns[fs.key] = b
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "SkinListScroll"
	scroll.Position = UDim2.fromOffset(12, 124)
	scroll.Size = UDim2.new(1, -24, 1, -178)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.Parent = panel

	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 7)
	listLayout.Parent = scroll

	local showcaseBtn = Instance.new("TextButton")
	showcaseBtn.Name = "FinisherPreviewBtn"
	showcaseBtn.AnchorPoint = Vector2.new(0.5, 1)
	showcaseBtn.Position = UDim2.new(0.5, 0, 1, -10)
	showcaseBtn.Size = UDim2.new(1, -24, 0, 36)
	showcaseBtn.BackgroundColor3 = Color3.fromRGB(238, 128, 36)
	showcaseBtn.Font = UITheme.Fonts.Display
	showcaseBtn.TextSize = 15
	showcaseBtn.TextColor3 = Color3.fromRGB(255, 250, 236)
	showcaseBtn.Text = "เปิดหน้าต่างโชว์ Finisher & 3D"
	showcaseBtn.Parent = panel
	UITheme.addCorner(showcaseBtn, UITheme.Radii.Small)
	UITheme.addStroke(showcaseBtn, Color3.fromRGB(255, 232, 138), 1.8, 0.1)

	local currentTab = "weapon"
	local currentFilter = "all"
	local cachedProfile: any = nil
	local renderToken = 0
	local waitingReady = false

	local function clearScroll()
		renderToken += 1
		for _, c in scroll:GetChildren() do
			if c:IsA("GuiObject") then c:Destroy() end
		end
	end

	local function render()
		clearScroll()
		local myToken = renderToken

		weaponTabBtn.BackgroundColor3 = if currentTab == "weapon" then Color3.fromRGB(245, 149, 91) else UITheme.Colors.SurfaceSoft
		graveTabBtn.BackgroundColor3 = if currentTab == "gravestone" then Color3.fromRGB(0, 178, 156) else UITheme.Colors.SurfaceSoft

		for _, fs in filterSpecs do
			local fb = filterBtns[fs.key]
			local active = (currentFilter == fs.key)
			fb.BackgroundColor3 = if active then fs.color else Color3.fromRGB(26, 33, 48)
			fb.TextColor3 = if active then Color3.fromRGB(16, 20, 28) else fs.color
		end

		-- GATE DISPLAY: Show full animated Skeleton while 3D models & UV textures are still loading!
		if not LoadingSkeleton.areAssetsReady() then
			LoadingSkeleton.buildSkinPanelSkeleton(scroll, currentTab)
			if not waitingReady then
				waitingReady = true
				local c1, c2
				local function checkReady()
					if LoadingSkeleton.areAssetsReady() then
						waitingReady = false
						if c1 then c1:Disconnect() end
						if c2 then c2:Disconnect() end
						if panel.Visible then render() end
					end
				end
				c1 = ReplicatedStorage:GetAttributeChangedSignal("WeaponMeshesReady"):Connect(checkReady)
				c2 = ReplicatedStorage:GetAttributeChangedSignal("SkinMeshesReady"):Connect(checkReady)
			end
			return
		end

		local pendingViewports: { () -> () } = {}

		local list = if currentTab == "weapon" then LobbyConfig.WEAPON_SHOP_CATALOG else LobbyConfig.GRAVESTONE_CATALOG
		local ownedMap = if cachedProfile then (
			if currentTab == "weapon" then cachedProfile.OwnedWeapons else cachedProfile.OwnedGravestones
		) else nil
		local equippedId = if currentTab == "weapon"
			then (deps.player:GetAttribute("EquippedWeaponSkin") or "w_classic")
			else (deps.player:GetAttribute("EquippedGravestoneSkin") or "grave_classic")

		local layoutIdx = 0
		for _, tierKey in LobbyConfig.SKIN_TIER_ORDER do
			if currentFilter ~= "all" and currentFilter ~= tierKey then
				continue
			end
			local tierDef = LobbyConfig.SKIN_TIERS[tierKey]
			local bucket = {}
			for _, item in list do
				if LobbyConfig.getTierInfo(item).Key == tierKey then
					table.insert(bucket, item)
				end
			end
			if #bucket == 0 then continue end

			layoutIdx += 1
			local grpHdr = Instance.new("Frame")
			grpHdr.Name = "TierHeader_" .. tierKey
			grpHdr.LayoutOrder = layoutIdx
			grpHdr.Size = UDim2.new(1, -6, 0, 22)
			grpHdr.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
			grpHdr.BorderSizePixel = 0
			grpHdr.Parent = scroll
			UITheme.addCorner(grpHdr, UDim.new(0, 5))

			local dot = Instance.new("Frame")
			dot.Position = UDim2.fromOffset(8, 6)
			dot.Size = UDim2.fromOffset(10, 10)
			dot.BackgroundColor3 = tierDef.Color
			dot.BorderSizePixel = 0
			dot.Parent = grpHdr
			UITheme.addCorner(dot, UITheme.Radii.Pill)

			local grpLbl = Instance.new("TextLabel")
			grpLbl.Position = UDim2.fromOffset(24, 0)
			grpLbl.Size = UDim2.new(1, -30, 1, 0)
			grpLbl.BackgroundTransparency = 1
			grpLbl.Font = UITheme.Fonts.Display
			grpLbl.TextSize = 12
			grpLbl.TextXAlignment = Enum.TextXAlignment.Left
			grpLbl.TextColor3 = tierDef.Color
			grpLbl.Text = string.format("%s · %s (%d)", tierDef.Thai, tierDef.Eng, #bucket)
			grpLbl.Parent = grpHdr

			for _, item in bucket do
				layoutIdx += 1
				local isEq = (equippedId == item.Id)
				local isOwned = Config.DEV_UNLOCK_ALL or (item.Price == 0) or (ownedMap and ownedMap[item.Id] == true)
				local rowH = if currentTab == "weapon" then 92 else 74

				local row = Instance.new("Frame")
				row.Name = "Skin_" .. item.Id
				row.LayoutOrder = layoutIdx
				row.Size = UDim2.new(1, -6, 0, rowH)
				row.BackgroundColor3 = if isEq then Color3.fromRGB(38, 44, 68) else Color3.fromRGB(21, 27, 40)
				row.BorderSizePixel = 0
				row.Parent = scroll
				UITheme.addCorner(row, UITheme.Radii.Small)
				UITheme.addStroke(row, if isEq then UITheme.Colors.AccentGold else tierDef.Color, if isEq then 2.0 else 1.2, if isEq then 0.05 else 0.45)

				local stripe = Instance.new("Frame")
				stripe.Size = UDim2.new(0, 4, 1, -12)
				stripe.Position = UDim2.fromOffset(3, 6)
				stripe.BackgroundColor3 = tierDef.Color
				stripe.BorderSizePixel = 0
				stripe.Parent = row
				UITheme.addCorner(stripe, UDim.new(0, 2))

				-- Click anywhere on card (left of preview button) to equip/buy
				local hitBtn = Instance.new("TextButton")
				hitBtn.Name = "EquipBtn"
				hitBtn.Size = UDim2.new(1, -56, 1, 0)
				hitBtn.BackgroundTransparency = 1
				hitBtn.Text = ""
				hitBtn.ZIndex = 4
				hitBtn.Parent = row

				local rbxPrice = item.RobuxPrice or 0

				if currentTab == "weapon" then
					-- LEFT INFO COLUMN
					local nameLbl = Instance.new("TextLabel")
					nameLbl.Position = UDim2.fromOffset(14, 8)
					nameLbl.Size = UDim2.fromOffset(172, 20)
					nameLbl.BackgroundTransparency = 1
					nameLbl.Font = UITheme.Fonts.Display
					nameLbl.TextSize = 15
					nameLbl.TextXAlignment = Enum.TextXAlignment.Left
					nameLbl.TextColor3 = UITheme.Colors.TextPrimary
					nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
					nameLbl.Text = item.Name
					nameLbl.Parent = row

					local themeLbl = Instance.new("TextLabel")
					themeLbl.Position = UDim2.fromOffset(14, 27)
					themeLbl.Size = UDim2.fromOffset(172, 16)
					themeLbl.BackgroundTransparency = 1
					themeLbl.Font = UITheme.Fonts.Body
					themeLbl.TextSize = 10
					themeLbl.TextXAlignment = Enum.TextXAlignment.Left
					themeLbl.TextColor3 = tierDef.Color
					themeLbl.TextTruncate = Enum.TextTruncate.AtEnd
					themeLbl.Text = if item.Story then item.Story else (item.FinisherName or item.ThemeName or tierDef.Thai)
					themeLbl.Parent = row

					local statusLbl = Instance.new("TextLabel")
					statusLbl.Position = UDim2.fromOffset(14, 44)
					statusLbl.Size = UDim2.fromOffset(118, 16)
					statusLbl.BackgroundTransparency = 1
					statusLbl.Font = UITheme.Fonts.Display
					statusLbl.TextSize = 11
					statusLbl.TextXAlignment = Enum.TextXAlignment.Left
					statusLbl.TextColor3 = if isEq then UITheme.Colors.AccentLime elseif isOwned then UITheme.Colors.AccentBlue else UITheme.Colors.AccentGold
					statusLbl.Text = if isEq then "✓ กำลังใส่อยู่" elseif isOwned then "คลิกเพื่อสวมใส่" else string.format("%d Coins", item.Price)
					statusLbl.Parent = row

					local rbxPill = Instance.new("TextLabel")
					rbxPill.Position = UDim2.fromOffset(14, 63)
					rbxPill.Size = UDim2.fromOffset(62, 20)
					rbxPill.BackgroundColor3 = if rbxPrice <= 0 then Color3.fromRGB(36, 46, 62)
						elseif rbxPrice >= 450 then Color3.fromRGB(98, 62, 18)
						else Color3.fromRGB(24, 68, 48)
					rbxPill.Font = UITheme.Fonts.Display
					rbxPill.TextSize = 11
					rbxPill.TextColor3 = if rbxPrice <= 0 then Color3.fromRGB(198, 214, 232)
						elseif rbxPrice >= 450 then Color3.fromRGB(255, 226, 108)
						else Color3.fromRGB(108, 255, 162)
					rbxPill.Text = if rbxPrice <= 0 then "ฟรี" else string.format("R$ %d", rbxPrice)
					rbxPill.Parent = row
					UITheme.addCorner(rbxPill, UITheme.Radii.Small)

					-- Matched explosion swatch chip
					local expId = LobbyConfig.SKIN_EXPLOSION_MAP[item.Id] or "exp_classic"
					local expDef = LobbyConfig.findById(LobbyConfig.EXPLOSION_CATALOG, expId)
					if expDef then
						local expBadge = Instance.new("TextLabel")
						expBadge.Position = UDim2.fromOffset(82, 63)
						expBadge.Size = UDim2.fromOffset(96, 20)
						expBadge.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
						expBadge.Font = UITheme.Fonts.Body
						expBadge.TextSize = 10
						expBadge.TextColor3 = expDef.Ring
						expBadge.Text = "รวมบึ้ม: " .. expDef.Name
						expBadge.TextTruncate = Enum.TextTruncate.AtEnd
						expBadge.Parent = row
						UITheme.addCorner(expBadge, UITheme.Radii.Small)
					end

					-- CENTER 6-HERO WEAPON STRIP (1st column of F1-F6!)
					local strip = Instance.new("Frame")
					strip.Name = "HeroStrip"
					strip.Position = UDim2.fromOffset(190, 8)
					strip.Size = UDim2.new(1, -248, 1, -16)
					strip.BackgroundTransparency = 1
					strip.Parent = row

					local sl = Instance.new("UIListLayout")
					sl.FillDirection = Enum.FillDirection.Horizontal
					sl.SortOrder = Enum.SortOrder.LayoutOrder
					sl.Padding = UDim.new(0, 5)
					sl.Parent = strip

					for hIdx, wName in LobbyConfig.HERO_SHOWCASE_WEAPONS do
						buildWeaponMiniViewport(strip, wName, item, tierDef.Color, hIdx, pendingViewports)
					end
				else
					-- GRAVESTONE FULL-WIDTH ROW
					buildGraveViewport(row, item, tierDef.Color, pendingViewports)

					local nameLbl = Instance.new("TextLabel")
					nameLbl.Position = UDim2.fromOffset(84, 10)
					nameLbl.Size = UDim2.new(1, -210, 0, 22)
					nameLbl.BackgroundTransparency = 1
					nameLbl.Font = UITheme.Fonts.Display
					nameLbl.TextSize = 16
					nameLbl.TextXAlignment = Enum.TextXAlignment.Left
					nameLbl.TextColor3 = UITheme.Colors.TextPrimary
					nameLbl.Text = item.Name
					nameLbl.Parent = row

					local descLbl = Instance.new("TextLabel")
					descLbl.Position = UDim2.fromOffset(84, 32)
					descLbl.Size = UDim2.new(1, -210, 0, 18)
					descLbl.BackgroundTransparency = 1
					descLbl.Font = UITheme.Fonts.Body
					descLbl.TextSize = 12
					descLbl.TextXAlignment = Enum.TextXAlignment.Left
					descLbl.TextColor3 = UITheme.Colors.TextMuted
					descLbl.TextTruncate = Enum.TextTruncate.AtEnd
					descLbl.Text = item.Desc or ""
					descLbl.Parent = row

					local statusLbl = Instance.new("TextLabel")
					statusLbl.Position = UDim2.fromOffset(84, 51)
					statusLbl.Size = UDim2.new(1, -210, 0, 16)
					statusLbl.BackgroundTransparency = 1
					statusLbl.Font = UITheme.Fonts.Display
					statusLbl.TextSize = 11
					statusLbl.TextXAlignment = Enum.TextXAlignment.Left
					statusLbl.TextColor3 = if isEq then UITheme.Colors.AccentLime elseif isOwned then UITheme.Colors.AccentBlue else UITheme.Colors.AccentGold
					statusLbl.Text = if isEq then "✓ กำลังใส่อยู่" elseif isOwned then "คลิกเพื่อสวมใส่" else string.format("%d Coins", item.Price)
					statusLbl.Parent = row

					local rbxPill = Instance.new("TextLabel")
					rbxPill.AnchorPoint = Vector2.new(1, 0.5)
					rbxPill.Position = UDim2.new(1, -56, 0.5, 0)
					rbxPill.Size = UDim2.fromOffset(58, 26)
					rbxPill.BackgroundColor3 = if rbxPrice <= 0 then Color3.fromRGB(36, 46, 62) else Color3.fromRGB(24, 68, 48)
					rbxPill.Font = UITheme.Fonts.Display
					rbxPill.TextSize = 12
					rbxPill.TextColor3 = if rbxPrice <= 0 then Color3.fromRGB(198, 214, 232) else Color3.fromRGB(108, 255, 162)
					rbxPill.Text = if rbxPrice <= 0 then "ฟรี" else string.format("R$ %d", rbxPrice)
					rbxPill.Parent = row
					UITheme.addCorner(rbxPill, UITheme.Radii.Small)
				end

				-- Dedicated Preview Modal Button
				local viewBtn = Instance.new("TextButton")
				viewBtn.Name = "PreviewBtn"
				viewBtn.AnchorPoint = Vector2.new(1, 0.5)
				viewBtn.Position = UDim2.new(1, -8, 0.5, 0)
				viewBtn.Size = UDim2.fromOffset(42, rowH - 24)
				viewBtn.BackgroundColor3 = Color3.fromRGB(48, 56, 82)
				viewBtn.Font = UITheme.Fonts.Display
				viewBtn.TextSize = 13
				viewBtn.TextColor3 = Color3.fromRGB(255, 244, 198)
				viewBtn.Text = "ดู"
				viewBtn.ZIndex = 5
				viewBtn.Parent = row
				UITheme.addCorner(viewBtn, UITheme.Radii.Small)
				UITheme.addStroke(viewBtn, tierDef.Color, 1.2, 0.3)

				hitBtn.Activated:Connect(function()
					deps.shopActionRemote:FireServer(currentTab, item.Id)
					if currentTab == "weapon" then
						-- Auto-equip bundled explosion FX so weapon & explosion stay one unified skin!
						local matchedExp = LobbyConfig.SKIN_EXPLOSION_MAP[item.Id]
						if matchedExp then
							deps.shopActionRemote:FireServer("explosion", matchedExp)
						end
					end
				end)
				viewBtn.Activated:Connect(function()
					local mode = if currentTab == "weapon" then "finisher" else "gravestone"
					deps.onOpenShowcase(mode, item.Id)
				end)
			end
		end

		-- Frame-budgeted async 3D viewport builder (3 cards/frame -> ZERO UI freeze!)
		if #pendingViewports > 0 then
			task.spawn(function()
				for i, buildFn in pendingViewports do
					if renderToken ~= myToken or not panel.Visible then
						return
					end
					buildFn()
					if i % 3 == 0 then
						task.wait()
					end
				end
			end)
		end
	end

	weaponTabBtn.Activated:Connect(function()
		currentTab = "weapon"
		render()
	end)
	graveTabBtn.Activated:Connect(function()
		currentTab = "gravestone"
		render()
	end)
	for key, btn in filterBtns do
		btn.Activated:Connect(function()
			currentFilter = key
			render()
		end)
	end
	closeBtn.Activated:Connect(function()
		panel.Visible = false
		clearScroll()
		deps.onClose()
	end)
	showcaseBtn.Activated:Connect(function()
		local mode = if currentTab == "gravestone" then "gravestone" else "finisher"
		local eqId = if currentTab == "gravestone"
			then tostring(deps.player:GetAttribute("EquippedGravestoneSkin") or "grave_classic")
			else tostring(deps.player:GetAttribute("EquippedWeaponSkin") or "w_classic")
		deps.onOpenShowcase(mode, eqId)
	end)

	return {
		panel = panel,
		setProfile = function(profile: any)
			cachedProfile = profile
			if panel.Visible then render() end
		end,
		isVisible = function(): boolean
			return panel.Visible
		end,
		setVisible = function(vis: boolean)
			panel.Visible = vis
			if vis then
				deps.onRefreshProfile()
				render()
			else
				clearScroll()
			end
		end,
		refreshIfVisible = function()
			if panel.Visible then render() end
		end,
	}
end

return SkinCollectionPanel
