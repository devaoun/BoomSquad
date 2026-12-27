-- Reusable Zero-Lag Shimmer Skeleton Loading System (Boom Squad)
-- Single centralized Heartbeat drives ALL active shimmer bars; automatically idles at 0 cost when none exist!
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local ContentProvider = game:GetService("ContentProvider")

local UITheme = require(script.Parent:WaitForChild("UITheme"))

local LoadingSkeleton = {}

local shimmerGradients: { UIGradient } = {}
local shimmerConn: RBXScriptConnection? = nil

local function ensureShimmerLoop()
	if shimmerConn or not RunService:IsClient() then return end
	if GuiService.ReducedMotionEnabled then return end
	shimmerConn = RunService.Heartbeat:Connect(function()
		local n = #shimmerGradients
		if n == 0 then
			if shimmerConn then
				shimmerConn:Disconnect()
				shimmerConn = nil
			end
			return
		end
		local now = os.clock()
		local sweep = ((now * 1.15) % 1.8) - 0.9 -- smooth -0.9 .. +0.9 sweep
		local i = n
		while i >= 1 do
			local g = shimmerGradients[i]
			if not g or not g.Parent then
				table.remove(shimmerGradients, i)
			else
				g.Offset = Vector2.new(sweep, 0)
			end
			i -= 1
		end
	end)
end

-- Check if BOTH default 3D weapon meshes and Skin System v2 meshes have finished preloading
function LoadingSkeleton.areAssetsReady(): boolean
	return (ReplicatedStorage:GetAttribute("WeaponMeshesReady") == true)
		and (ReplicatedStorage:GetAttribute("SkinMeshesReady") == true)
end

function LoadingSkeleton.getLoadStatus(): (number, number, number, string)
	local prog = tonumber(ReplicatedStorage:GetAttribute("LoadProgress")) or 0
	local loaded = tonumber(ReplicatedStorage:GetAttribute("LoadLoaded")) or 0
	local total = tonumber(ReplicatedStorage:GetAttribute("LoadTotal")) or 157
	local stage = tostring(ReplicatedStorage:GetAttribute("LoadStage") or "weapons")
	return math.clamp(prog, 0, 1), loaded, total, stage
end

-- Attach a crisp animated shimmer highlight to any placeholder Frame
-- NOTE: BackgroundColor3 MUST be pure white (1,1,1) because Roblox multiplies BackgroundColor3 * UIGradient.Color!
function LoadingSkeleton.addShimmer(parent: GuiObject, baseColor: Color3?, highlightColor: Color3?): Frame
	local base = baseColor or Color3.fromRGB(36, 48, 72)
	local hi = highlightColor or Color3.fromRGB(82, 106, 148)
	parent.BackgroundColor3 = Color3.new(1, 1, 1)
	parent.BackgroundTransparency = 0
	parent.BorderSizePixel = 0

	local grad = Instance.new("UIGradient")
	grad.Name = "SkeletonShimmer"
	grad.Rotation = 18
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, base),
		ColorSequenceKeypoint.new(0.38, base),
		ColorSequenceKeypoint.new(0.50, hi),
		ColorSequenceKeypoint.new(0.62, base),
		ColorSequenceKeypoint.new(1, base),
	})
	grad.Parent = parent
	table.insert(shimmerGradients, grad)
	ensureShimmerLoop()
	return parent :: Frame
end

-- Add a lightweight shimmer overlay inside an individual card/ViewportFrame tile (removed cleanly once ready!)
function LoadingSkeleton.addTileOverlay(parent: GuiObject, cornerPx: number?): Frame
	local ov = Instance.new("Frame")
	ov.Name = "TileSkeletonOverlay"
	ov.Size = UDim2.fromScale(1, 1)
	ov.ZIndex = parent.ZIndex + 10
	ov.Parent = parent
	if cornerPx and cornerPx > 0 then
		UITheme.addCorner(ov, UDim.new(0, cornerPx))
	end
	LoadingSkeleton.addShimmer(ov, Color3.fromRGB(24, 30, 44), Color3.fromRGB(54, 68, 96))
	return ov
end

-- Smoothly fade and destroy a shimmer overlay once real 3D content is ready
function LoadingSkeleton.clearTileOverlay(ov: Frame?)
	if not ov or not ov.Parent then return end
	if GuiService.ReducedMotionEnabled then
		ov:Destroy()
		return
	end
	TweenService:Create(ov, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
	task.delay(0.2, function()
		if ov.Parent then ov:Destroy() end
	end)
end

-- Build a clean wireframe Skeleton inside SkinCollectionPanel ScrollingFrame while loading!
function LoadingSkeleton.buildSkinPanelSkeleton(scroll: Instance, mode: string): Frame
	local root = Instance.new("Frame")
	root.Name = "PanelSkeletonRoot"
	root.Size = UDim2.new(1, -6, 0, mode == "weapon" and 440 or 380)
	root.BackgroundTransparency = 1
	root.LayoutOrder = 1
	root.Parent = scroll

	local ll = Instance.new("UIListLayout")
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Padding = UDim.new(0, 8)
	ll.Parent = root

	-- Live progress banner at top of skeleton
	local banner = Instance.new("Frame")
	banner.LayoutOrder = 1
	banner.Size = UDim2.new(1, 0, 0, 52)
	banner.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
	banner.BorderSizePixel = 0
	banner.Parent = root
	UITheme.addCorner(banner, UDim.new(0, 8))
	UITheme.addStroke(banner, Color3.fromRGB(92, 198, 255), 1.2, 0.35)

	local txt = Instance.new("TextLabel")
	txt.Position = UDim2.fromOffset(14, 7)
	txt.Size = UDim2.new(1, -28, 0, 18)
	txt.BackgroundTransparency = 1
	txt.Font = UITheme.Fonts.Display
	txt.TextSize = 13
	txt.TextXAlignment = Enum.TextXAlignment.Left
	txt.TextColor3 = Color3.fromRGB(226, 240, 255)
	txt.Text = "กำลังโหลดโมเดล 3D และลวดลายสกิน..."
	txt.Parent = banner

	local barBg = Instance.new("Frame")
	barBg.Position = UDim2.fromOffset(14, 30)
	barBg.Size = UDim2.new(1, -28, 0, 10)
	barBg.BackgroundColor3 = Color3.fromRGB(12, 16, 26)
	barBg.BorderSizePixel = 0
	barBg.Parent = banner
	UITheme.addCorner(barBg, UITheme.Radii.Pill)

	local barFill = Instance.new("Frame")
	barFill.Name = "ProgressFill"
	barFill.Size = UDim2.new(0.08, 0, 1, 0)
	barFill.BackgroundColor3 = Color3.fromRGB(82, 224, 255)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBg
	UITheme.addCorner(barFill, UITheme.Radii.Pill)

	local function refreshBar()
		if not banner.Parent then return end
		local prog, loaded, total, stage = LoadingSkeleton.getLoadStatus()
		local stageTh = if stage == "weapons" then "กำลังโหลดอาวุธและแผนที่"
			elseif stage == "skins" then "กำลังโหลดสกิน 3D & UV"
			else "พร้อมแล้ว!"
		txt.Text = string.format("%s... %d / %d (%d%%)", stageTh, loaded, total, math.floor(prog * 100))
		TweenService:Create(barFill, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.new(math.max(0.04, prog), 0, 1, 0),
		}):Play()
	end
	refreshBar()
	local c1 = ReplicatedStorage:GetAttributeChangedSignal("LoadProgress"):Connect(refreshBar)
	local c2 = ReplicatedStorage:GetAttributeChangedSignal("LoadStage"):Connect(refreshBar)
	root.Destroying:Once(function()
		c1:Disconnect()
		c2:Disconnect()
	end)

	-- 4 Skeleton Row placeholders matching real row geometry!
	for r = 1, 4 do
		local rowH = if mode == "weapon" then 92 else 74
		local row = Instance.new("Frame")
		row.LayoutOrder = r + 1
		row.Size = UDim2.new(1, 0, 0, rowH)
		row.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
		row.BorderSizePixel = 0
		row.Parent = root
		UITheme.addCorner(row, UITheme.Radii.Small)

		local titleBar = Instance.new("Frame")
		titleBar.Position = UDim2.fromOffset(14, 12)
		titleBar.Size = UDim2.fromOffset(130, 16)
		titleBar.Parent = row
		UITheme.addCorner(titleBar, UDim.new(0, 4))
		LoadingSkeleton.addShimmer(titleBar)

		local subBar = Instance.new("Frame")
		subBar.Position = UDim2.fromOffset(14, 34)
		subBar.Size = UDim2.fromOffset(158, 12)
		subBar.Parent = row
		UITheme.addCorner(subBar, UDim.new(0, 4))
		LoadingSkeleton.addShimmer(subBar)

		local pillBar = Instance.new("Frame")
		pillBar.Position = UDim2.fromOffset(14, 58)
		pillBar.Size = UDim2.fromOffset(72, 18)
		pillBar.Parent = row
		UITheme.addCorner(pillBar, UDim.new(0, 6))
		LoadingSkeleton.addShimmer(pillBar)

		if mode == "weapon" then
			local strip = Instance.new("Frame")
			strip.Position = UDim2.fromOffset(190, 8)
			strip.Size = UDim2.new(1, -248, 1, -16)
			strip.BackgroundTransparency = 1
			strip.Parent = row
			local sl = Instance.new("UIListLayout")
			sl.FillDirection = Enum.FillDirection.Horizontal
			sl.Padding = UDim.new(0, 5)
			sl.Parent = strip
			for _ = 1, 6 do
				local card = Instance.new("Frame")
				card.Size = UDim2.new(1 / 6, -4, 1, 0)
				card.Parent = strip
				UITheme.addCorner(card, UDim.new(0, 6))
				LoadingSkeleton.addShimmer(card, Color3.fromRGB(24, 30, 46), Color3.fromRGB(48, 62, 92))
			end
		end
	end

	return root
end

-- Reusable wireframe skeleton for table/list modals (Leaderboard, Rooms, etc.)
function LoadingSkeleton.buildListSkeleton(parent: Instance, rowCount: number?): Frame
	local count = rowCount or 6
	local root = Instance.new("Frame")
	root.Name = "ListSkeletonRoot"
	root.Size = UDim2.new(1, 0, 0, count * 46)
	root.BackgroundTransparency = 1
	root.Parent = parent

	local ll = Instance.new("UIListLayout")
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Padding = UDim.new(0, 6)
	ll.Parent = root

	for i = 1, count do
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -6, 0, 40)
		row.BackgroundColor3 = Color3.fromRGB(22, 28, 44)
		row.BorderSizePixel = 0
		row.Parent = root
		UITheme.addCorner(row, UDim.new(0, 8))

		local rankBar = Instance.new("Frame")
		rankBar.Position = UDim2.fromOffset(10, 11)
		rankBar.Size = UDim2.fromOffset(26, 18)
		rankBar.Parent = row
		UITheme.addCorner(rankBar, UDim.new(0, 4))
		LoadingSkeleton.addShimmer(rankBar)

		local nameBar = Instance.new("Frame")
		nameBar.Position = UDim2.fromOffset(48, 12)
		nameBar.Size = UDim2.new(0.32, 0, 0, 16)
		nameBar.Parent = row
		UITheme.addCorner(nameBar, UDim.new(0, 4))
		LoadingSkeleton.addShimmer(nameBar)

		local statBar = Instance.new("Frame")
		statBar.AnchorPoint = Vector2.new(1, 0.5)
		statBar.Position = UDim2.new(1, -12, 0.5, 0)
		statBar.Size = UDim2.new(0.28, 0, 0, 16)
		statBar.Parent = row
		UITheme.addCorner(statBar, UDim.new(0, 4))
		LoadingSkeleton.addShimmer(statBar)
	end
	return root
end

-- Client GPU Mesh/Texture warm-up so the VERY FIRST shot fired never renders invisible!
local clientWarmDone = false
function LoadingSkeleton.warmClientMeshes(onProgress: ((done: number, total: number) -> ())?)
	if clientWarmDone or not RunService:IsClient() then return end
	local items: { Instance } = {}
	local wm = ReplicatedStorage:FindFirstChild("WeaponMeshes")
	local sm = ReplicatedStorage:FindFirstChild("SkinMeshes")
	-- Prioritize projectiles & hero weapons first so combat is instant!
	if wm then
		for _, m in wm:GetChildren() do
			if string.sub(m.Name, 1, 5) == "Proj_" or m.Name == "Bazooka" or m.Name == "Grenade" or m.Name == "Bat" then
				for _, d in m:GetChildren() do
					if d:IsA("MeshPart") then table.insert(items, d) end
				end
			end
		end
	end
	if sm then
		for _, m in sm:GetChildren() do
			if string.find(m.Name, "_Rocket", 1, true) or string.find(m.Name, "_Bazooka", 1, true) or string.find(m.Name, "_Grenade", 1, true) then
				for _, d in m:GetChildren() do
					if d:IsA("MeshPart") then table.insert(items, d) end
				end
			end
		end
	end
	local total = #items
	if total == 0 then
		clientWarmDone = true
		return
	end
	local CHUNK = 18
	local done = 0
	for i = 1, total, CHUNK do
		local batch = {}
		for j = i, math.min(i + CHUNK - 1, total) do
			table.insert(batch, items[j])
		end
		pcall(function()
			ContentProvider:PreloadAsync(batch)
		end)
		done += #batch
		if onProgress then onProgress(done, total) end
		task.wait()
	end
	clientWarmDone = true
end

-- Full-screen Branded Boot Loading Skeleton Overlay!
-- Displays while server preloads 3D assets AND while client warms projectile/weapon GPU cache!
function LoadingSkeleton.createBootOverlay(playerGui: PlayerGui)
	if LoadingSkeleton.areAssetsReady() and clientWarmDone then
		return nil
	end
	local existing = playerGui:FindFirstChild("BoomLoadingSkeleton")
	if existing then existing:Destroy() end

	local sg = Instance.new("ScreenGui")
	sg.Name = "BoomLoadingSkeleton"
	sg.ResetOnSpawn = false
	sg.IgnoreGuiInset = true
	sg.DisplayOrder = 100
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Parent = playerGui

	local cg = Instance.new("CanvasGroup")
	cg.Name = "OverlayRoot"
	cg.Size = UDim2.fromScale(1, 1)
	cg.BackgroundColor3 = Color3.fromRGB(11, 16, 26)
	cg.BorderSizePixel = 0
	cg.Parent = sg

	-- Subtle radial-feeling top accent strip
	local center = Instance.new("Frame")
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0.48)
	center.Size = UDim2.new(0.86, 0, 0, 320)
	center.BackgroundTransparency = 1
	center.Parent = cg
	do
		local sc = Instance.new("UISizeConstraint")
		sc.MaxSize = Vector2.new(620, 360)
		sc.Parent = center
	end

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(0, 0)
	title.Size = UDim2.new(1, 0, 0, 46)
	title.BackgroundTransparency = 1
	title.Font = UITheme.Fonts.Display
	title.TextSize = 36
	title.TextColor3 = Color3.fromRGB(255, 224, 98)
	title.Text = "BOOM SQUAD"
	title.Parent = center

	local subtitle = Instance.new("TextLabel")
	subtitle.Position = UDim2.fromOffset(0, 44)
	subtitle.Size = UDim2.new(1, 0, 0, 22)
	subtitle.BackgroundTransparency = 1
	subtitle.Font = UITheme.Fonts.Body
	subtitle.TextSize = 14
	subtitle.TextColor3 = Color3.fromRGB(168, 206, 240)
	subtitle.Text = "มิตรภาพจบตรงนี้ · กำลังเตรียมสนามและอาวุธ 3D"
	subtitle.Parent = center

	-- Skeleton preview grid showing players that cards/weapons are loading!
	local grid = Instance.new("Frame")
	grid.Position = UDim2.fromOffset(0, 86)
	grid.Size = UDim2.new(1, 0, 0, 128)
	grid.BackgroundTransparency = 1
	grid.Parent = center
	local gl = Instance.new("UIListLayout")
	gl.FillDirection = Enum.FillDirection.Horizontal
	gl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gl.Padding = UDim.new(0, 12)
	gl.Parent = grid

	for _ = 1, 4 do
		local card = Instance.new("Frame")
		card.Size = UDim2.new(0.24, -8, 1, 0)
		card.BackgroundColor3 = Color3.fromRGB(18, 24, 38)
		card.BorderSizePixel = 0
		card.Parent = grid
		UITheme.addCorner(card, UDim.new(0, 12))
		UITheme.addStroke(card, Color3.fromRGB(58, 78, 112), 1.2, 0.5)

		local img = Instance.new("Frame")
		img.Position = UDim2.fromOffset(10, 10)
		img.Size = UDim2.new(1, -20, 0, 72)
		img.Parent = card
		UITheme.addCorner(img, UDim.new(0, 8))
		LoadingSkeleton.addShimmer(img)

		local ln1 = Instance.new("Frame")
		ln1.Position = UDim2.fromOffset(10, 92)
		ln1.Size = UDim2.new(0.75, 0, 0, 12)
		ln1.Parent = card
		UITheme.addCorner(ln1, UDim.new(0, 4))
		LoadingSkeleton.addShimmer(ln1)

		local ln2 = Instance.new("Frame")
		ln2.Position = UDim2.fromOffset(10, 109)
		ln2.Size = UDim2.new(0.45, 0, 0, 8)
		ln2.Parent = card
		UITheme.addCorner(ln2, UDim.new(0, 4))
		LoadingSkeleton.addShimmer(ln2)
	end

	-- Progress bar + real live percentage
	local statusLbl = Instance.new("TextLabel")
	statusLbl.Position = UDim2.fromOffset(0, 238)
	statusLbl.Size = UDim2.new(1, 0, 0, 22)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = UITheme.Fonts.Display
	statusLbl.TextSize = 15
	statusLbl.TextColor3 = Color3.fromRGB(235, 246, 255)
	statusLbl.Text = "กำลังโหลดอาวุธ 3D และสกิน... 0%"
	statusLbl.Parent = center

	local barTrack = Instance.new("Frame")
	barTrack.Position = UDim2.fromOffset(0, 268)
	barTrack.Size = UDim2.new(1, 0, 0, 16)
	barTrack.BackgroundColor3 = Color3.fromRGB(22, 30, 46)
	barTrack.BorderSizePixel = 0
	barTrack.Parent = center
	UITheme.addCorner(barTrack, UITheme.Radii.Pill)
	UITheme.addStroke(barTrack, Color3.fromRGB(72, 112, 162), 1.4, 0.35)

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.new(0.04, 0, 1, 0)
	barFill.BackgroundColor3 = Color3.fromRGB(255, 206, 62)
	barFill.BorderSizePixel = 0
	barFill.Parent = barTrack
	UITheme.addCorner(barFill, UITheme.Radii.Pill)

	local tip = Instance.new("TextLabel")
	tip.Position = UDim2.fromOffset(0, 294)
	tip.Size = UDim2.new(1, 0, 0, 18)
	tip.BackgroundTransparency = 1
	tip.Font = UITheme.Fonts.Body
	tip.TextSize = 12
	tip.TextColor3 = Color3.fromRGB(132, 156, 186)
	tip.Text = "ทิป: กดเลือกสกินเพื่อดู Finisher 4 องก์ และเอฟเฟคบึ้มเฉพาะตัว!"
	tip.Parent = center

	local dismissed = false
	local warming = false
	local conns: { RBXScriptConnection } = {}
	local function dismiss()
		if dismissed then return end
		dismissed = true
		for _, c in conns do c:Disconnect() end
		table.clear(conns)
		statusLbl.Text = "โหลดเสร็จเรียบร้อย! พร้อมระเบิด!"
		TweenService:Create(barFill, TweenInfo.new(0.15), { Size = UDim2.new(1, 0, 1, 0) }):Play()
		task.delay(0.12, function()
			if not sg.Parent then return end
			if GuiService.ReducedMotionEnabled then
				sg:Destroy()
				return
			end
			local tw = TweenService:Create(cg, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				GroupTransparency = 1,
			})
			tw.Completed:Once(function()
				if sg.Parent then sg:Destroy() end
			end)
			tw:Play()
		end)
	end

	local function refresh()
		if dismissed or warming then return end
		if LoadingSkeleton.areAssetsReady() then
			-- Stage 2: Client GPU warm-up for projectiles & hero weapons (prevents invisible first shot!)
			warming = true
			statusLbl.Text = "กำลังเตรียมกระสุน & อาวุธ 3D พร้อมยิงนัดแรก... 85%"
			TweenService:Create(barFill, TweenInfo.new(0.15), { Size = UDim2.new(0.85, 0, 1, 0) }):Play()
			task.spawn(function()
				LoadingSkeleton.warmClientMeshes(function(d, t)
					if dismissed or not barFill.Parent then return end
					local pct = 0.85 + 0.15 * (d / math.max(1, t))
					statusLbl.Text = string.format("กำลังเตรียมกระสุน & อาวุธ 3D... %d / %d (%d%%)", d, t, math.floor(pct * 100))
					TweenService:Create(barFill, TweenInfo.new(0.1), { Size = UDim2.new(pct, 0, 1, 0) }):Play()
				end)
				dismiss()
			end)
			return
		end
		local prog, loaded, total, stage = LoadingSkeleton.getLoadStatus()
		local scaledProg = prog * 0.84 -- Reserve final 16% for client projectile GPU warm-up!
		local label = if stage == "weapons" then "กำลังโหลดอาวุธและแผนที่ 3D"
			elseif stage == "skins" then "กำลังโหลดสกิน UV & Finisher"
			else "กำลังตรวจสอบความพร้อม"
		statusLbl.Text = string.format("%s... %d / %d (%d%%)", label, loaded, total, math.floor(scaledProg * 100))
		TweenService:Create(barFill, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.new(math.max(0.04, scaledProg), 0, 1, 0),
		}):Play()
	end

	table.insert(conns, ReplicatedStorage:GetAttributeChangedSignal("LoadProgress"):Connect(refresh))
	table.insert(conns, ReplicatedStorage:GetAttributeChangedSignal("LoadStage"):Connect(refresh))
	table.insert(conns, ReplicatedStorage:GetAttributeChangedSignal("WeaponMeshesReady"):Connect(refresh))
	table.insert(conns, ReplicatedStorage:GetAttributeChangedSignal("SkinMeshesReady"):Connect(refresh))
	refresh()

	-- Safety fallback so players are never soft-locked even on bad network
	task.delay(22, dismiss)
	return sg
end

return LoadingSkeleton
