-- Builds an expansive, sunlit Grass Meadow Park Lobby with Flagstone Walkways & Natural Mountain Vista
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyConfig = require(ReplicatedStorage.Shared.LobbyConfig)
local UITheme = require(ReplicatedStorage.Shared.UITheme)

local LobbyBuilder = {}

local ORIGIN = LobbyConfig.LOBBY_ORIGIN
local lobbyFolder: Folder? = nil
local leaderboardRowsFrame: Frame? = nil
local queueLabels: { [string]: TextLabel } = {}
local spawnCF: CFrame = CFrame.new(ORIGIN + Vector3.new(0, 4.2, 40), ORIGIN + Vector3.new(0, 4.2, -64))
local zonePads: { [string]: BasePart } = {}

-- Deterministic PRNG so the flagstone paths & trees look organic and consistent every run
local function makeRng(seed: number)
	local s = seed
	return function(minVal: number, maxVal: number): number
		s = (s * 1664525 + 1013904223) % 4294967296
		local t = s / 4294967296
		return minVal + (maxVal - minVal) * t
	end
end

local function makePart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?, canCollide: boolean?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = if canCollide == nil then true else canCollide
	p.CanQuery = p.CanCollide
	p.CanTouch = p.CanCollide
	p.CastShadow = (transparency == nil or transparency < 0.3) and mat ~= Enum.Material.Neon
	p.Parent = parent
	return p
end

local function makeSignBoard(parent: Instance, cf: CFrame, size: Vector3, bgColor: Color3, borderColor: Color3, title: string, subtitle: string?)
	local board = makePart(parent, "SignBoard", size, cf, bgColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)

	local frame = Instance.new("SelectionBox")
	frame.Adornee = board
	frame.Color3 = borderColor
	frame.LineThickness = 0.08
	frame.SurfaceTransparency = 1
	frame.Parent = board

	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 34
		sg.LightInfluence = 0.05
		sg.Parent = board

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = bgColor
		bg.BorderSizePixel = 0
		bg.Parent = sg
		UITheme.addStroke(bg, borderColor, 6, 0.05)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		titleLbl.Position = if subtitle then UDim2.fromScale(0.5, 0.36) else UDim2.fromScale(0.5, 0.5)
		titleLbl.Size = UDim2.new(0.92, 0, if subtitle then 0.52 else 0.78, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = UITheme.Fonts.Display
		titleLbl.TextScaled = true
		titleLbl.TextColor3 = Color3.fromRGB(255, 250, 228)
		titleLbl.TextStrokeColor3 = Color3.fromRGB(10, 14, 24)
		titleLbl.TextStrokeTransparency = 0.1
		titleLbl.Text = title
		titleLbl.Parent = bg

		if subtitle then
			local sub = Instance.new("TextLabel")
			sub.AnchorPoint = Vector2.new(0.5, 0.5)
			sub.Position = UDim2.fromScale(0.5, 0.76)
			sub.Size = UDim2.new(0.88, 0, 0.32, 0)
			sub.BackgroundTransparency = 1
			sub.Font = UITheme.Fonts.Body
			sub.TextScaled = true
			sub.TextColor3 = Color3.fromRGB(218, 232, 252)
			sub.TextStrokeColor3 = Color3.fromRGB(10, 14, 24)
			sub.TextStrokeTransparency = 0.25
			sub.Text = subtitle
			sub.Parent = bg
		end
	end

	return board
end

local function attachZonePrompt(part: BasePart, zoneId: string, objectText: string, actionText: string)
	part:SetAttribute("ZoneId", zoneId)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "LobbyZonePrompt"
	prompt.ObjectText = objectText
	prompt.ActionText = actionText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 14
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

-- ==========================================================
-- Flagstone Cobblestone Path Builder (matches uploaded photo!)
-- Pale warm-gray irregular flat stone slabs over dark soil gaps
-- ==========================================================
local STONE_COLORS = {
	Color3.fromRGB(204, 199, 196),
	Color3.fromRGB(190, 186, 184),
	Color3.fromRGB(214, 209, 204),
	Color3.fromRGB(178, 174, 174),
	Color3.fromRGB(198, 192, 186),
}

local function buildFlagstonePath(parent: Instance, pStart: Vector3, pEnd: Vector3, width: number, seed: number)
	local rng = makeRng(seed)
	local pathModel = Instance.new("Model")
	pathModel.Name = "FlagstonePath"
	pathModel.Parent = parent

	local delta = pEnd - pStart
	local flatDelta = Vector3.new(delta.X, 0, delta.Z)
	local length = flatDelta.Magnitude
	if length < 1 then
		return
	end
	local center = (pStart + pEnd) * 0.5
	local lookCF = CFrame.lookAt(center, pEnd)

	-- Continuous earthy soil mortar bed (smooth collision so avatars never snag on cracks!)
	makePart(
		pathModel,
		"SoilBed",
		Vector3.new(width + 0.5, 0.24, length + 1.2),
		lookCF * CFrame.new(0, 0.04, 0),
		Color3.fromRGB(88, 70, 54),
		Enum.Material.Ground,
		Enum.PartType.Block,
		true
	)

	-- Lay staggered organic rows of pale gray-beige flat stone slabs with visible soil gaps
	local zCursor = -length * 0.5 + 1.2
	local rowIdx = 0
	while zCursor < length * 0.5 - 0.8 do
		rowIdx += 1
		local rowLen = rng(2.5, 3.8)
		local xCursor = -width * 0.5 + 0.35
		while xCursor < width * 0.5 - 0.5 do
			local slabW = math.min(rng(2.2, 4.1), (width * 0.5 - 0.25) - xCursor)
			if slabW < 1.2 then
				break
			end
			local gap = rng(0.32, 0.52)
			local slabD = math.max(1.6, rowLen - rng(0.28, 0.5))
			local cx = xCursor + slabW * 0.5
			local cz = zCursor + rowLen * 0.5 + rng(-0.22, 0.22)
			local yaw = math.rad(rng(-9, 9))
			local col = STONE_COLORS[math.floor(rng(1, #STONE_COLORS + 0.999))]
			local mat = if rowIdx % 2 == 0 then Enum.Material.Slate else Enum.Material.Limestone

			-- Flat slightly raised stone slab (CanCollide=false so walking glides smoothly over SoilBed)
			local slab = makePart(
				pathModel,
				"Stone",
				Vector3.new(slabW, 0.22, slabD),
				lookCF * CFrame.new(cx, 0.14, cz) * CFrame.Angles(0, yaw, 0),
				col,
				mat,
				Enum.PartType.Block,
				false
			)
			slab.CastShadow = false
			xCursor += slabW + gap
		end
		zCursor += rowLen + rng(0.18, 0.36)
	end
end

local function buildFlagstoneCircle(parent: Instance, center: Vector3, radius: number, seed: number)
	local rng = makeRng(seed)
	local m = Instance.new("Model")
	m.Name = "FlagstoneCourtyard"
	m.Parent = parent

	-- Earthy dark soil base disc
	makePart(
		m,
		"SoilDisc",
		Vector3.new(0.24, radius * 2 + 0.8, radius * 2 + 0.8),
		CFrame.new(center + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(88, 70, 54),
		Enum.Material.Ground,
		Enum.PartType.Cylinder,
		true
	)

	-- Concentric organic flat flagstone rings
	local r = 2.6
	-- Center keystone
	local core = makePart(
		m,
		"CenterStone",
		Vector3.new(0.22, 4.4, 4.4),
		CFrame.new(center + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		STONE_COLORS[1],
		Enum.Material.Limestone,
		Enum.PartType.Cylinder,
		false
	)
	core.CastShadow = false

	while r < radius - 1.4 do
		local ringStep = rng(2.8, 3.8)
		local circumference = 2 * math.pi * r
		local count = math.max(5, math.floor(circumference / rng(3.4, 4.2)))
		for i = 1, count do
			local ang = ((i - 1) / count) * math.pi * 2 + rng(-0.08, 0.08)
			local px = math.cos(ang) * r
			local pz = math.sin(ang) * r
			local slabW = math.max(2.0, (circumference / count) - rng(0.36, 0.6))
			local slabD = math.max(1.8, ringStep - rng(0.36, 0.55))
			local col = STONE_COLORS[math.floor(rng(1, #STONE_COLORS + 0.999))]
			local cf = CFrame.lookAt(center + Vector3.new(px, 0.15, pz), center + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, math.rad(rng(-6, 6)), 0)
			local slab = makePart(m, "RingStone", Vector3.new(slabW, 0.22, slabD), cf, col, Enum.Material.Slate, Enum.PartType.Block, false)
			slab.CastShadow = false
		end
		r += ringStep
	end
end

-- ==========================================================
-- Natural Park Props (Trees, Bushes, Rocks, Flowers, Wood Lanterns)
-- ==========================================================
local function buildLeafyTree(parent: Instance, pos: Vector3, scale: number, tintVariant: number)
	local tree = Instance.new("Model")
	tree.Name = "ParkTree"
	tree.Parent = parent

	local greens = {
		{ Color3.fromRGB(58, 148, 56), Color3.fromRGB(78, 178, 66), Color3.fromRGB(108, 206, 78) },
		{ Color3.fromRGB(48, 134, 62), Color3.fromRGB(68, 162, 74), Color3.fromRGB(96, 192, 92) },
		{ Color3.fromRGB(82, 156, 48), Color3.fromRGB(116, 186, 58), Color3.fromRGB(148, 212, 76) },
	}
	local pal = greens[(tintVariant % #greens) + 1]
	local trunkH = 6.2 * scale
	makePart(tree, "Trunk", Vector3.new(1.7 * scale, trunkH, 1.7 * scale), CFrame.new(pos + Vector3.new(0, trunkH * 0.5, 0)), Color3.fromRGB(116, 78, 48), Enum.Material.Wood)
	makePart(tree, "Canopy1", Vector3.new(8.2 * scale, 6.2 * scale, 8.2 * scale), CFrame.new(pos + Vector3.new(0, trunkH + 1.8 * scale, 0)), pal[1], Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
	makePart(tree, "Canopy2", Vector3.new(6.2 * scale, 5.2 * scale, 6.0 * scale), CFrame.new(pos + Vector3.new(2.0 * scale, trunkH + 3.2 * scale, 1.2 * scale)), pal[2], Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
	makePart(tree, "Canopy3", Vector3.new(5.4 * scale, 4.6 * scale, 5.4 * scale), CFrame.new(pos + Vector3.new(-1.8 * scale, trunkH + 3.8 * scale, -1.0 * scale)), pal[3], Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
end

local function buildPineTree(parent: Instance, pos: Vector3, scale: number)
	local tree = Instance.new("Model")
	tree.Name = "PineTree"
	tree.Parent = parent

	local trunkH = 4.6 * scale
	makePart(tree, "Trunk", Vector3.new(1.4 * scale, trunkH, 1.4 * scale), CFrame.new(pos + Vector3.new(0, trunkH * 0.5, 0)), Color3.fromRGB(108, 72, 44), Enum.Material.Wood)
	makePart(tree, "Cone1", Vector3.new(7.4 * scale, 5.0 * scale, 7.4 * scale), CFrame.new(pos + Vector3.new(0, trunkH + 1.4 * scale, 0)), Color3.fromRGB(44, 122, 62), Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
	makePart(tree, "Cone2", Vector3.new(5.6 * scale, 4.4 * scale, 5.6 * scale), CFrame.new(pos + Vector3.new(0, trunkH + 4.4 * scale, 0)), Color3.fromRGB(54, 146, 68), Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
	makePart(tree, "Cone3", Vector3.new(3.6 * scale, 3.8 * scale, 3.6 * scale), CFrame.new(pos + Vector3.new(0, trunkH + 7.2 * scale, 0)), Color3.fromRGB(76, 174, 82), Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
end

local function buildBushAndFlowers(parent: Instance, pos: Vector3, flowerColor: Color3, scale: number)
	local m = Instance.new("Model")
	m.Name = "GardenCluster"
	m.Parent = parent
	makePart(m, "BushA", Vector3.new(3.4 * scale, 2.2 * scale, 3.2 * scale), CFrame.new(pos + Vector3.new(0, 0.9 * scale, 0)), Color3.fromRGB(64, 158, 62), Enum.Material.Grass, Enum.PartType.Ball, false)
	makePart(m, "BushB", Vector3.new(2.4 * scale, 1.8 * scale, 2.4 * scale), CFrame.new(pos + Vector3.new(1.4 * scale, 0.7 * scale, 0.6 * scale)), Color3.fromRGB(82, 178, 72), Enum.Material.Grass, Enum.PartType.Ball, false)
	for i = 1, 4 do
		local ang = (i / 4) * math.pi * 2 + 0.3
		makePart(m, "Flower" .. i, Vector3.new(0.7, 0.7, 0.7), CFrame.new(pos + Vector3.new(math.cos(ang) * 1.9 * scale, 1.25 * scale, math.sin(ang) * 1.7 * scale)), flowerColor, Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
	end
end

local function buildBoulder(parent: Instance, pos: Vector3, scale: number)
	local b = makePart(parent, "GardenBoulder", Vector3.new(4.2 * scale, 2.4 * scale, 3.6 * scale), CFrame.new(pos + Vector3.new(0, 0.8 * scale, 0)) * CFrame.Angles(0, math.rad(pos.X * 13), 0), Color3.fromRGB(148, 146, 144), Enum.Material.Slate, Enum.PartType.Ball, true)
	b.CastShadow = true
end

local function buildWoodLantern(parent: Instance, pos: Vector3)
	local m = Instance.new("Model")
	m.Name = "GardenLantern"
	m.Parent = parent
	makePart(m, "StoneBase", Vector3.new(1.5, 0.6, 1.5), CFrame.new(pos + Vector3.new(0, 0.3, 0)), Color3.fromRGB(168, 164, 160), Enum.Material.Slate)
	makePart(m, "Post", Vector3.new(0.55, 8.2, 0.55), CFrame.new(pos + Vector3.new(0, 4.4, 0)), Color3.fromRGB(118, 82, 50), Enum.Material.Wood)
	makePart(m, "Cap", Vector3.new(2.0, 0.45, 2.0), CFrame.new(pos + Vector3.new(0, 9.2, 0)), Color3.fromRGB(88, 60, 38), Enum.Material.Wood)
	local bulb = makePart(m, "LanternGlow", Vector3.new(1.25, 1.35, 1.25), CFrame.new(pos + Vector3.new(0, 8.35, 0)), Color3.fromRGB(255, 236, 164), Enum.Material.Neon, Enum.PartType.Ball, false)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 224, 152)
	light.Brightness = 1.25
	light.Range = 24
	light.Parent = bulb
end

local function buildParkBench(parent: Instance, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = "ParkBench"
	m.Parent = parent
	makePart(m, "Seat", Vector3.new(6.8, 0.45, 2.0), cf * CFrame.new(0, 1.3, 0), Color3.fromRGB(158, 108, 62), Enum.Material.Wood)
	makePart(m, "Back", Vector3.new(6.8, 1.45, 0.4), cf * CFrame.new(0, 2.4, 0.8), Color3.fromRGB(142, 94, 52), Enum.Material.Wood)
	makePart(m, "LegL", Vector3.new(0.45, 1.3, 1.8), cf * CFrame.new(-2.6, 0.65, 0), Color3.fromRGB(62, 66, 72), Enum.Material.Metal)
	makePart(m, "LegR", Vector3.new(0.45, 1.3, 1.8), cf * CFrame.new(2.6, 0.65, 0), Color3.fromRGB(62, 66, 72), Enum.Material.Metal)
end

-- ==========================================================
-- Interactive Booths & Landmarks (all 6 modes, shops, wardrobe, leaderboard)
-- ==========================================================
local function buildModernKiosk(parent: Instance, center: Vector3, yawDeg: number, zoneId: string, title: string, subtitle: string, accentA: Color3, accentB: Color3, padColor: Color3)
	local stall = Instance.new("Model")
	stall.Name = zoneId .. "Kiosk"
	stall.Parent = parent
	local baseCF = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)

	makePart(stall, "Deck", Vector3.new(19, 0.8, 12), baseCF * CFrame.new(0, 0.4, 0), Color3.fromRGB(138, 96, 58), Enum.Material.WoodPlanks)
	makePart(stall, "EdgeTrim", Vector3.new(19.4, 0.22, 12.4), baseCF * CFrame.new(0, 0.82, 0), padColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(stall, "Counter", Vector3.new(15, 3.2, 2.8), baseCF * CFrame.new(0, 2.4, 2.6), Color3.fromRGB(168, 118, 72), Enum.Material.Wood)
	makePart(stall, "CounterTop", Vector3.new(15.6, 0.42, 3.3), baseCF * CFrame.new(0, 4.1, 2.6), Color3.fromRGB(246, 240, 228), Enum.Material.SmoothPlastic)
	makePart(stall, "BackWall", Vector3.new(16.6, 8.8, 0.9), baseCF * CFrame.new(0, 5.2, -4.5), Color3.fromRGB(242, 234, 218), Enum.Material.WoodPlanks)
	for _, px in { -7.6, 7.6 } do
		makePart(stall, "PillarF", Vector3.new(0.85, 8.8, 0.85), baseCF * CFrame.new(px, 5.2, 3.6), Color3.fromRGB(108, 74, 42), Enum.Material.Wood)
		makePart(stall, "PillarB", Vector3.new(0.85, 8.8, 0.85), baseCF * CFrame.new(px, 5.2, -4.4), Color3.fromRGB(108, 74, 42), Enum.Material.Wood)
	end
	for i = 0, 5 do
		local xOff = -6.5 + i * 2.6
		local col = if i % 2 == 0 then accentA else accentB
		makePart(stall, "Canopy" .. i, Vector3.new(2.65, 0.52, 11.4), baseCF * CFrame.new(xOff, 9.9, -0.2) * CFrame.Angles(math.rad(-10), 0, 0), col, Enum.Material.SmoothPlastic)
	end

	makeSignBoard(stall, baseCF * CFrame.new(0, 12.6, 3.2), Vector3.new(14.0, 3.3, 0.65), UITheme.Colors.Surface, padColor, title, subtitle)

	local ring = makePart(stall, zoneId .. "PadBase", Vector3.new(0.32, 9.2, 9.2), baseCF * CFrame.new(0, 0.14, 8.8) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(88, 70, 54), Enum.Material.Ground, Enum.PartType.Cylinder, true)
	ring.CastShadow = false
	local pad = makePart(stall, zoneId .. "Pad", Vector3.new(0.36, 8.0, 8.0), baseCF * CFrame.new(0, 0.18, 8.8) * CFrame.Angles(0, 0, math.rad(90)), padColor, Enum.Material.Neon, Enum.PartType.Cylinder, false, 0.32)
	zonePads[zoneId] = pad

	local anchor = makePart(stall, zoneId .. "PromptAnchor", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.6, 6.2), padColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	attachZonePrompt(anchor, zoneId, title, subtitle)
	return stall, baseCF
end

local function buildSkinShowcase(stall: Model, baseCF: CFrame)
	local colors = {
		Color3.fromRGB(238, 72, 62),
		Color3.fromRGB(84, 212, 255),
		Color3.fromRGB(168, 82, 255),
		Color3.fromRGB(255, 204, 52),
	}
	for i, c in colors do
		local x = -5.1 + (i - 1) * 3.4
		makePart(stall, "Ped" .. i, Vector3.new(1.8, 0.5, 1.8), baseCF * CFrame.new(x, 4.55, 2.6), Color3.fromRGB(68, 62, 58), Enum.Material.Slate, Enum.PartType.Block, false)
		makePart(stall, "Case" .. i, Vector3.new(2.1, 3.2, 2.1), baseCF * CFrame.new(x, 6.1, 2.6), Color3.fromRGB(205, 232, 255), Enum.Material.Glass, Enum.PartType.Block, false, 0.72)
		makePart(stall, "Torso" .. i, Vector3.new(1.15, 1.25, 0.72), baseCF * CFrame.new(x, 5.45, 2.6), c, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(stall, "Head" .. i, Vector3.new(0.88, 0.88, 0.88), baseCF * CFrame.new(x, 6.55, 2.6), Color3.fromRGB(255, 224, 128), Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
	end
end

local function buildWeaponShowcase(stall: Model, baseCF: CFrame)
	makePart(stall, "ShowBazooka", Vector3.new(4.4, 1.0, 1.0), baseCF * CFrame.new(-3.8, 5.3, 2.6), Color3.fromRGB(68, 92, 56), Enum.Material.Metal, Enum.PartType.Cylinder, false)
	makePart(stall, "ShowBazookaTip", Vector3.new(0.9, 0.72, 0.72), baseCF * CFrame.new(-1.4, 5.3, 2.6), Color3.fromRGB(255, 92, 38), Enum.Material.Neon, Enum.PartType.Ball, false)
	makePart(stall, "ShowGrenade", Vector3.new(1.65, 1.9, 1.65), baseCF * CFrame.new(0.6, 5.3, 2.6), Color3.fromRGB(72, 224, 255), Enum.Material.Neon, Enum.PartType.Ball, false)
	makePart(stall, "ShowBat", Vector3.new(4.2, 0.85, 0.85), baseCF * CFrame.new(4.6, 5.5, 2.6) * CFrame.Angles(0, 0, math.rad(28)), Color3.fromRGB(255, 206, 54), Enum.Material.Metal, Enum.PartType.Cylinder, false)
	makePart(stall, "WallBar", Vector3.new(13, 0.35, 0.4), baseCF * CFrame.new(0, 6.6, -3.8), Color3.fromRGB(72, 62, 52), Enum.Material.Wood, Enum.PartType.Block, false)
	makePart(stall, "WallRocket", Vector3.new(7.4, 1.35, 1.35), baseCF * CFrame.new(0, 6.95, -3.6), Color3.fromRGB(255, 134, 42), Enum.Material.Neon, Enum.PartType.Cylinder, false)
end

local function buildWardrobeLounge(parent: Instance, center: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = "WardrobeLounge"
	m.Parent = parent
	local baseCF = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)

	makePart(m, "Floor", Vector3.new(17, 0.65, 13), baseCF * CFrame.new(0, 0.32, 0), Color3.fromRGB(162, 118, 76), Enum.Material.WoodPlanks)
	makePart(m, "MirrorFrame", Vector3.new(11.4, 9.8, 0.9), baseCF * CFrame.new(0, 5.4, -3.8), Color3.fromRGB(142, 82, 242), Enum.Material.SmoothPlastic)
	makePart(m, "MirrorGlass", Vector3.new(9.6, 8.2, 0.45), baseCF * CFrame.new(0, 5.4, -3.45), Color3.fromRGB(214, 240, 255), Enum.Material.Neon, Enum.PartType.Block, false)
	for i = 0, 4 do
		local y = 2.0 + i * 1.7
		makePart(m, "BulbL" .. i, Vector3.new(0.42, 0.42, 0.42), baseCF * CFrame.new(-5.25, y, -3.2), Color3.fromRGB(255, 244, 186), Enum.Material.Neon, Enum.PartType.Ball, false)
		makePart(m, "BulbR" .. i, Vector3.new(0.42, 0.42, 0.42), baseCF * CFrame.new(5.25, y, -3.2), Color3.fromRGB(255, 244, 186), Enum.Material.Neon, Enum.PartType.Ball, false)
	end
	makePart(m, "ColL", Vector3.new(1.0, 8.6, 1.0), baseCF * CFrame.new(-6.6, 4.6, 2.4), Color3.fromRGB(246, 242, 232), Enum.Material.Wood)
	makePart(m, "ColR", Vector3.new(1.0, 8.6, 1.0), baseCF * CFrame.new(6.6, 4.6, 2.4), Color3.fromRGB(246, 242, 232), Enum.Material.Wood)
	makePart(m, "Roof", Vector3.new(15.2, 0.72, 9.2), baseCF * CFrame.new(0, 9.1, -0.5), Color3.fromRGB(112, 62, 214), Enum.Material.SmoothPlastic)
	makeSignBoard(m, baseCF * CFrame.new(0, 11.8, 3.0), Vector3.new(13.0, 3.1, 0.65), UITheme.Colors.Surface, Color3.fromRGB(186, 108, 255), "ห้องแต่งตัว VIP", "เปลี่ยนสกิน · หมวก · ออร่า")

	local pad = makePart(m, "WardrobePad", Vector3.new(0.32, 8.0, 8.0), baseCF * CFrame.new(0, 0.72, 2.2) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(186, 108, 255), Enum.Material.Neon, Enum.PartType.Cylinder, false, 0.32)
	zonePads.Wardrobe = pad

	local anchor = makePart(m, "WardrobePrompt", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.6, 2.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	attachZonePrompt(anchor, "Wardrobe", "ห้องแต่งตัว VIP", "เปิดตู้เสื้อผ้า")
end

local function buildArenaWarpGate(parent: Instance, center: Vector3)
	local gate = Instance.new("Model")
	gate.Name = "ArenaWarpGate"
	gate.Parent = parent

	-- Natural carved stone dais blending seamlessly with the flagstone path
	makePart(gate, "Dais", Vector3.new(36, 1.0, 18), CFrame.new(center + Vector3.new(0, 0.5, 0)), Color3.fromRGB(168, 164, 158), Enum.Material.Cobblestone)
	makePart(gate, "StoneTrim", Vector3.new(36.8, 0.3, 18.8), CFrame.new(center + Vector3.new(0, 1.05, 0)), Color3.fromRGB(204, 196, 184), Enum.Material.Limestone)

	for _, px in { -12.5, 12.5 } do
		makePart(gate, "Tower", Vector3.new(3.6, 19.0, 3.6), CFrame.new(center + Vector3.new(px, 10.0, -3.5)), Color3.fromRGB(122, 84, 52), Enum.Material.Wood)
		makePart(gate, "Stripe", Vector3.new(3.9, 0.65, 3.9), CFrame.new(center + Vector3.new(px, 14.2, -3.5)), UITheme.Colors.AccentGold, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(gate, "Cap", Vector3.new(4.6, 1.5, 4.6), CFrame.new(center + Vector3.new(px, 19.6, -3.5)), UITheme.Colors.AccentGold, Enum.Material.SmoothPlastic)
		makePart(gate, "Beacon", Vector3.new(1.8, 1.8, 1.8), CFrame.new(center + Vector3.new(px, 21.3, -3.5)), Color3.fromRGB(255, 224, 96), Enum.Material.Neon, Enum.PartType.Ball, false)
	end

	makePart(gate, "HeaderBeam", Vector3.new(29.0, 2.4, 3.8), CFrame.new(center + Vector3.new(0, 18.8, -3.5)), Color3.fromRGB(92, 62, 38), Enum.Material.Wood)
	makePart(gate, "PortalGlow", Vector3.new(21.4, 15.8, 0.5), CFrame.new(center + Vector3.new(0, 9.6, -3.5)), Color3.fromRGB(72, 206, 255), Enum.Material.Neon, Enum.PartType.Block, false, 0.52)

	makeSignBoard(gate, CFrame.new(center + Vector3.new(0, 22.8, -1.8)), Vector3.new(28.0, 5.4, 0.9), UITheme.Colors.Surface, UITheme.Colors.AccentGold, "BOOM SQUAD • PLAY", "1 ห้องสูงสุด 8 คน • เดี่ยว 2 / 4 / 8 คน  |  ทีม 2vs2 / 3vs3 / 4vs4")

	local modeSpecs = {
		{ Id = "solo", ZoneId = "PlaySolo", Offset = Vector3.new(-8.6, 1.32, 3.6), Color = Color3.fromRGB(58, 174, 255), Label = "แบบเดี่ยว\nห้อง 2 / 4 / 8 คน" },
		{ Id = "team", ZoneId = "PlayTeam", Offset = Vector3.new(8.6, 1.32, 3.6), Color = Color3.fromRGB(255, 134, 42), Label = "แบบทีม\n2vs2 / 3vs3 / 4vs4" },
	}
	for _, spec in modeSpecs do
		local base = makePart(gate, "ModeBase_" .. spec.Id, Vector3.new(0.32, 11.4, 11.4), CFrame.new(center + spec.Offset + Vector3.new(0, -0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(72, 64, 58), Enum.Material.Slate, Enum.PartType.Cylinder, true)
		base.CastShadow = false
		local pad = makePart(gate, "ModePad_" .. spec.Id, Vector3.new(0.4, 10.2, 10.2), CFrame.new(center + spec.Offset) * CFrame.Angles(0, 0, math.rad(90)), spec.Color, Enum.Material.Neon, Enum.PartType.Cylinder, false, 0.24)
		zonePads["Mode_" .. spec.Id] = pad

		local bGui = Instance.new("BillboardGui")
		bGui.Size = UDim2.fromOffset(204, 72)
		bGui.StudsOffset = Vector3.new(0, 4.8, 0)
		bGui.AlwaysOnTop = false
		bGui.MaxDistance = 150
		bGui.Parent = pad

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = UITheme.Colors.Surface
		lbl.BackgroundTransparency = 0.1
		lbl.Font = UITheme.Fonts.Display
		lbl.TextSize = 21
		lbl.TextColor3 = Color3.fromRGB(255, 252, 232)
		lbl.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
		lbl.TextStrokeTransparency = 0.15
		lbl.Text = spec.Label
		lbl.Parent = bGui
		UITheme.addCorner(lbl, UITheme.Radii.Medium)
		UITheme.addStroke(lbl, spec.Color, 2.5, 0.12)
		queueLabels[spec.Id] = lbl

		local anchor = makePart(gate, "ModePrompt_" .. spec.Id, Vector3.new(1, 1, 1), CFrame.new(center + spec.Offset + Vector3.new(0, 2.6, 0)), spec.Color, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
		attachZonePrompt(anchor, spec.ZoneId, if spec.Id == "solo" then "โหมดเดี่ยว" else "โหมดทีม", "เลือกขนาดห้อง")
	end
end

local function buildJumboLeaderboard(parent: Instance, center: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = "RankLeaderboardBillboard"
	m.Parent = parent
	local baseCF = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)

	makePart(m, "Podium1", Vector3.new(4.4, 2.9, 4.4), baseCF * CFrame.new(0, 1.45, 5.0), Color3.fromRGB(255, 206, 56), Enum.Material.SmoothPlastic)
	makePart(m, "Podium2", Vector3.new(4.2, 2.1, 4.2), baseCF * CFrame.new(-4.7, 1.05, 5.0), Color3.fromRGB(205, 218, 235), Enum.Material.SmoothPlastic)
	makePart(m, "Podium3", Vector3.new(4.2, 1.4, 4.2), baseCF * CFrame.new(4.7, 0.7, 5.0), Color3.fromRGB(208, 138, 86), Enum.Material.SmoothPlastic)
	makePart(m, "TrophyStem", Vector3.new(0.85, 1.4, 0.85), baseCF * CFrame.new(0, 3.6, 5.0), Color3.fromRGB(255, 212, 68), Enum.Material.Metal, Enum.PartType.Block, false)
	makePart(m, "TrophyCup", Vector3.new(2.2, 2.2, 2.2), baseCF * CFrame.new(0, 5.0, 5.0), Color3.fromRGB(255, 224, 78), Enum.Material.Neon, Enum.PartType.Ball, false)

	makePart(m, "PostL", Vector3.new(1.8, 20.5, 1.8), baseCF * CFrame.new(-11.4, 10.2, 0), Color3.fromRGB(108, 72, 42), Enum.Material.Wood)
	makePart(m, "PostR", Vector3.new(1.8, 20.5, 1.8), baseCF * CFrame.new(11.4, 10.2, 0), Color3.fromRGB(108, 72, 42), Enum.Material.Wood)
	makePart(m, "TopRoof", Vector3.new(26.4, 0.9, 2.6), baseCF * CFrame.new(0, 21.0, 0), UITheme.Colors.AccentGold, Enum.Material.SmoothPlastic)

	makePart(m, "Cabinet", Vector3.new(24.6, 16.0, 1.4), baseCF * CFrame.new(0, 12.8, 0), Color3.fromRGB(78, 56, 38), Enum.Material.Wood)
	local screen = makePart(m, "Screen", Vector3.new(23.2, 14.6, 0.6), baseCF * CFrame.new(0, 12.8, 0.65), UITheme.Colors.Surface, Enum.Material.SmoothPlastic)
	attachZonePrompt(screen, "Leaderboard", "อันดับแร้งค์", "เปิดบอร์ดเต็มจอ")

	local sg = Instance.new("SurfaceGui")
	sg.Name = "RankSurfaceGui"
	sg.Face = Enum.NormalId.Back
	sg.CanvasSize = Vector2.new(960, 620)
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.LightInfluence = 0
	sg.Parent = screen

	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = UITheme.Colors.Surface
	root.BorderSizePixel = 0
	root.Parent = sg

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 86)
	header.BackgroundColor3 = Color3.fromRGB(28, 40, 68)
	header.BorderSizePixel = 0
	header.Parent = root

	local headerTitle = Instance.new("TextLabel")
	headerTitle.Size = UDim2.new(1, -24, 1, 0)
	headerTitle.Position = UDim2.fromOffset(12, 0)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Font = UITheme.Fonts.Display
	headerTitle.TextSize = 46
	headerTitle.TextColor3 = UITheme.Colors.AccentGold
	headerTitle.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	headerTitle.TextStrokeTransparency = 0.2
	headerTitle.Text = "อันดับแร้งค์ BOOM SQUAD"
	headerTitle.Parent = header

	local colBar = Instance.new("Frame")
	colBar.Position = UDim2.fromOffset(16, 98)
	colBar.Size = UDim2.new(1, -32, 0, 42)
	colBar.BackgroundColor3 = UITheme.Colors.SurfaceSoft
	colBar.BorderSizePixel = 0
	colBar.Parent = root
	UITheme.addCorner(colBar, UITheme.Radii.Small)

	local cols = {
		{ "#", 0.02, 0.08, Enum.TextXAlignment.Center },
		{ "ผู้เล่น", 0.11, 0.34, Enum.TextXAlignment.Left },
		{ "แร้งค์", 0.46, 0.18, Enum.TextXAlignment.Center },
		{ "แต้ม RP", 0.65, 0.13, Enum.TextXAlignment.Center },
		{ "ชนะ", 0.79, 0.09, Enum.TextXAlignment.Center },
		{ "Coins", 0.89, 0.10, Enum.TextXAlignment.Center },
	}
	for _, c in cols do
		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromScale(c[2], 0)
		lbl.Size = UDim2.fromScale(c[3], 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Display
		lbl.TextSize = 24
		lbl.TextColor3 = UITheme.Colors.TextMuted
		lbl.TextXAlignment = c[4]
		lbl.Text = c[1]
		lbl.Parent = colBar
	end

	local rowsFrame = Instance.new("Frame")
	rowsFrame.Name = "Rows"
	rowsFrame.Position = UDim2.fromOffset(16, 148)
	rowsFrame.Size = UDim2.new(1, -32, 1, -162)
	rowsFrame.BackgroundTransparency = 1
	rowsFrame.Parent = root

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = rowsFrame

	leaderboardRowsFrame = rowsFrame
end

local function buildWoodenFence(parent: Instance)
	local segments = 40
	local r = 95
	for i = 1, segments do
		local a1 = (i / segments) * math.pi * 2
		local a2 = ((i + 1) / segments) * math.pi * 2
		local mid = (a1 + a2) * 0.5
		local p1 = ORIGIN + Vector3.new(math.cos(a1) * r, 0, math.sin(a1) * r)
		local pMid = ORIGIN + Vector3.new(math.cos(mid) * r, 0, math.sin(mid) * r)
		local segLen = (2 * r * math.sin(math.pi / segments))
		local segCF = CFrame.lookAt(pMid + Vector3.new(0, 2.0, 0), ORIGIN + Vector3.new(0, 2.0, 0))

		makePart(parent, "FencePost" .. i, Vector3.new(1.05, 4.2, 1.05), CFrame.new(p1 + Vector3.new(0, 2.1, 0)), Color3.fromRGB(118, 82, 50), Enum.Material.Wood)
		makePart(parent, "RailTop" .. i, Vector3.new(segLen, 0.42, 0.36), segCF * CFrame.new(0, 1.05, 0), Color3.fromRGB(148, 106, 66), Enum.Material.Wood)
		makePart(parent, "RailBot" .. i, Vector3.new(segLen, 0.38, 0.34), segCF * CFrame.new(0, -0.35, 0), Color3.fromRGB(142, 98, 60), Enum.Material.Wood)
	end
end

local function buildNatureVista(parent: Instance)
	-- Broad sunlit green valley floor & shimmering distant lake
	makePart(parent, "ValleyFloor", Vector3.new(10, 760, 760), CFrame.new(ORIGIN + Vector3.new(0, -24, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(86, 174, 78), Enum.Material.Grass, Enum.PartType.Cylinder, false)
	makePart(parent, "DistantLake", Vector3.new(2, 220, 150), CFrame.new(ORIGIN + Vector3.new(-195, -18.5, -145)) * CFrame.Angles(0, math.rad(25), 0), Color3.fromRGB(78, 192, 232), Enum.Material.SmoothPlastic, Enum.PartType.Ball, false, 0.12)

	-- Rolling green meadow hills around the entire 360° horizon
	local hills = {
		{ Vector3.new(-150, -18, -148), Vector3.new(125, 58, 92), Color3.fromRGB(82, 168, 72) },
		{ Vector3.new(-20, -16, -182), Vector3.new(165, 68, 108), Color3.fromRGB(74, 158, 68) },
		{ Vector3.new(138, -18, -155), Vector3.new(138, 62, 98), Color3.fromRGB(86, 172, 74) },
		{ Vector3.new(192, -16, -18), Vector3.new(128, 56, 134), Color3.fromRGB(78, 162, 70) },
		{ Vector3.new(-198, -16, 12), Vector3.new(132, 54, 138), Color3.fromRGB(82, 166, 72) },
		{ Vector3.new(-142, -18, 158), Vector3.new(136, 56, 104), Color3.fromRGB(76, 160, 68) },
		{ Vector3.new(16, -16, 184), Vector3.new(172, 64, 110), Color3.fromRGB(82, 168, 72) },
		{ Vector3.new(152, -18, 148), Vector3.new(130, 58, 98), Color3.fromRGB(74, 156, 68) },
	}
	for i, h in hills do
		makePart(parent, "Hill" .. i, h[2], CFrame.new(ORIGIN + h[1]), h[3], Enum.Material.Grass, Enum.PartType.Ball, false)
	end

	-- Tall layered distant mountain peaks fading gently into sky haze
	local peaks = {
		{ Vector3.new(-240, 26, -240), Vector3.new(175, 138, 140), Color3.fromRGB(108, 158, 138) },
		{ Vector3.new(-60, 38, -285), Vector3.new(210, 162, 150), Color3.fromRGB(102, 152, 142) },
		{ Vector3.new(145, 32, -268), Vector3.new(195, 148, 145), Color3.fromRGB(112, 162, 144) },
		{ Vector3.new(285, 22, -65), Vector3.new(165, 128, 175), Color3.fromRGB(106, 156, 138) },
		{ Vector3.new(-292, 24, 52), Vector3.new(170, 130, 182), Color3.fromRGB(110, 158, 140) },
		{ Vector3.new(225, 20, 232), Vector3.new(180, 124, 150), Color3.fromRGB(104, 154, 138) },
		{ Vector3.new(-195, 22, 250), Vector3.new(185, 128, 150), Color3.fromRGB(108, 158, 142) },
	}
	for i, pk in peaks do
		makePart(parent, "Mountain" .. i, pk[2], CFrame.new(ORIGIN + pk[1]), pk[3], Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
	end

	-- Drifting puffy sunlit clouds framing the nature sky
	local clouds = {
		{ Vector3.new(-145, 72, -165), 1.6 },
		{ Vector3.new(-25, 86, -195), 1.9 },
		{ Vector3.new(128, 76, -172), 1.7 },
		{ Vector3.new(198, 66, 32), 1.45 },
		{ Vector3.new(-192, 62, 48), 1.4 },
		{ Vector3.new(38, 82, 195), 1.6 },
	}
	for i, c in clouds do
		local cp = ORIGIN + c[1]
		local sc = c[2]
		makePart(parent, "CloudA" .. i, Vector3.new(32 * sc, 12 * sc, 14 * sc), CFrame.new(cp), Color3.fromRGB(252, 253, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
		makePart(parent, "CloudB" .. i, Vector3.new(20 * sc, 11 * sc, 12 * sc), CFrame.new(cp + Vector3.new(-12 * sc, 3 * sc, 0)), Color3.fromRGB(252, 253, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
		makePart(parent, "CloudC" .. i, Vector3.new(22 * sc, 10 * sc, 12 * sc), CFrame.new(cp + Vector3.new(12 * sc, 2.5 * sc, 0)), Color3.fromRGB(252, 253, 255), Enum.Material.SmoothPlastic, Enum.PartType.Ball, false)
	end
end

function LobbyBuilder.build()
	if lobbyFolder then
		lobbyFolder:Destroy()
	end
	table.clear(zonePads)
	table.clear(queueLabels)

	local folder = Instance.new("Folder")
	folder.Name = "LobbyMap"
	folder.Parent = workspace
	lobbyFolder = folder

	-- Lush sunlit grass meadow island (208 studs diameter!)
	makePart(folder, "MeadowBase", Vector3.new(10, 212, 212), CFrame.new(ORIGIN + Vector3.new(0, -5.0, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(92, 184, 78), Enum.Material.Grass, Enum.PartType.Cylinder)
	makePart(folder, "MeadowSoilEdge", Vector3.new(8, 206, 206), CFrame.new(ORIGIN + Vector3.new(0, -10.0, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(118, 92, 66), Enum.Material.Ground, Enum.PartType.Cylinder)
	makePart(folder, "MeadowRockBase", Vector3.new(26, 178, 178), CFrame.new(ORIGIN + Vector3.new(0, -19.5, 0)), Color3.fromRGB(112, 108, 102), Enum.Material.Rock, Enum.PartType.Ball)

	-- Central Flagstone Hub & Spawn Courtyard (exact flagstone photo aesthetic!)
	buildFlagstoneCircle(folder, ORIGIN + Vector3.new(0, 0, -8), 16, 101)
	buildFlagstoneCircle(folder, ORIGIN + Vector3.new(0, 0, 40), 12.5, 202)

	-- Flagstone walkways branching across the grass lawn to every interactive station!
	buildFlagstonePath(folder, ORIGIN + Vector3.new(0, 0, 40), ORIGIN + Vector3.new(0, 0, -56), 14, 11)
	buildFlagstonePath(folder, ORIGIN + Vector3.new(0, 0, -8), ORIGIN + Vector3.new(-56, 0, -8), 10, 22)
	buildFlagstonePath(folder, ORIGIN + Vector3.new(0, 0, -8), ORIGIN + Vector3.new(56, 0, -8), 10, 33)
	buildFlagstonePath(folder, ORIGIN + Vector3.new(8, 0, -14), ORIGIN + Vector3.new(42, 0, -39), 9.5, 44)
	buildFlagstonePath(folder, ORIGIN + Vector3.new(-6, 0, 26), ORIGIN + Vector3.new(-40, 0, 41), 9.0, 55)
	buildFlagstonePath(folder, ORIGIN + Vector3.new(6, 0, 26), ORIGIN + Vector3.new(40, 0, 41), 9.0, 66)

	-- Interactive Zones
	buildArenaWarpGate(folder, ORIGIN + LobbyConfig.ZONES.Play.Offset)

	local skinStall, skinCF = buildModernKiosk(
		folder,
		ORIGIN + LobbyConfig.ZONES.SkinShop.Offset,
		82,
		"SkinShop",
		"ร้านค้าสกิน",
		"เลือกชุดสุดเท่",
		Color3.fromRGB(242, 78, 124),
		Color3.fromRGB(255, 250, 248),
		Color3.fromRGB(255, 96, 148)
	)
	buildSkinShowcase(skinStall, skinCF)

	local weaponStall, weaponCF = buildModernKiosk(
		folder,
		ORIGIN + LobbyConfig.ZONES.WeaponShop.Offset,
		-82,
		"WeaponShop",
		"ร้านค้าอาวุธ",
		"คลังอาวุธ & สกิน",
		Color3.fromRGB(255, 126, 36),
		Color3.fromRGB(58, 62, 72),
		Color3.fromRGB(255, 142, 46)
	)
	buildWeaponShowcase(weaponStall, weaponCF)

	buildWardrobeLounge(folder, ORIGIN + LobbyConfig.ZONES.Wardrobe.Offset, 138)
	buildJumboLeaderboard(folder, ORIGIN + LobbyConfig.ZONES.Leaderboard.Offset, -38)

	-- Cozy Garden Picnic / Lounge Corner (South-East)
	local loungeCF = CFrame.new(ORIGIN + Vector3.new(46, 0, 44)) * CFrame.Angles(0, math.rad(-135), 0)
	makePart(folder, "LoungeDeck", Vector3.new(18, 0.5, 13), loungeCF * CFrame.new(0, 0.25, 0), Color3.fromRGB(168, 124, 78), Enum.Material.WoodPlanks)
	makePart(folder, "CoffeeTable", Vector3.new(5.4, 1.3, 3.0), loungeCF * CFrame.new(0, 0.9, 0), Color3.fromRGB(232, 224, 210), Enum.Material.Wood)
	buildParkBench(folder, loungeCF * CFrame.new(0, 0.35, -4.4) * CFrame.Angles(0, math.rad(180), 0))
	buildParkBench(folder, loungeCF * CFrame.new(0, 0.35, 4.4))

	-- Natural trees framing the outer meadow (sightlines from Spawn to all booths stay wide open!)
	local leafySpots = {
		{ Vector3.new(-32, 0, -56), 1.35, 0 },
		{ Vector3.new(26, 0, -76), 1.25, 2 },
		{ Vector3.new(-78, 0, -34), 1.4, 1 },
		{ Vector3.new(80, 0, -36), 1.3, 0 },
		{ Vector3.new(-82, 0, 24), 1.35, 2 },
		{ Vector3.new(82, 0, 22), 1.25, 1 },
		{ Vector3.new(-22, 0, 72), 1.3, 0 },
		{ Vector3.new(24, 0, 74), 1.38, 2 },
		{ Vector3.new(-62, 0, -64), 1.2, 1 },
		{ Vector3.new(72, 0, 58), 1.25, 0 },
		{ Vector3.new(-70, 0, 56), 1.22, 2 },
	}
	for _, t in leafySpots do
		buildLeafyTree(folder, ORIGIN + t[1], t[2], t[3])
	end

	local pineSpots = {
		{ Vector3.new(-46, 0, -72), 1.3 },
		{ Vector3.new(44, 0, -74), 1.25 },
		{ Vector3.new(-86, 0, -6), 1.2 },
		{ Vector3.new(86, 0, -6), 1.22 },
		{ Vector3.new(-54, 0, 72), 1.3 },
		{ Vector3.new(54, 0, 72), 1.28 },
		{ Vector3.new(0, 0, 82), 1.2 },
	}
	for _, pt in pineSpots do
		buildPineTree(folder, ORIGIN + pt[1], pt[2])
	end

	-- Bushes, wildflowers & garden boulders lining the lawns along walkways
	local flowerClusters = {
		{ Vector3.new(-14, 0, 14), Color3.fromRGB(255, 232, 92), 1.0 },
		{ Vector3.new(14, 0, 14), Color3.fromRGB(255, 132, 162), 1.05 },
		{ Vector3.new(-24, 0, -24), Color3.fromRGB(192, 136, 255), 1.1 },
		{ Vector3.new(26, 0, -22), Color3.fromRGB(255, 255, 255), 0.95 },
		{ Vector3.new(-44, 0, 12), Color3.fromRGB(255, 168, 72), 1.0 },
		{ Vector3.new(44, 0, 12), Color3.fromRGB(255, 224, 88), 1.05 },
		{ Vector3.new(-18, 0, -44), Color3.fromRGB(255, 128, 152), 1.0 },
		{ Vector3.new(18, 0, -44), Color3.fromRGB(122, 224, 255), 0.95 },
		{ Vector3.new(-28, 0, 52), Color3.fromRGB(255, 255, 255), 1.0 },
		{ Vector3.new(28, 0, 54), Color3.fromRGB(255, 158, 76), 1.05 },
	}
	for _, fc in flowerClusters do
		buildBushAndFlowers(folder, ORIGIN + fc[1], fc[2], fc[3])
	end

	local boulders = {
		{ Vector3.new(-34, 0, -34), 1.1 },
		{ Vector3.new(68, 0, 26), 1.25 },
		{ Vector3.new(-68, 0, 28), 1.15 },
		{ Vector3.new(34, 0, -64), 1.2 },
		{ Vector3.new(-34, 0, 62), 1.1 },
	}
	for _, bd in boulders do
		buildBoulder(folder, ORIGIN + bd[1], bd[2])
	end

	-- Warm wooden garden lanterns lining the flagstone paths
	local lampSpots = {
		Vector3.new(-11, 0, 28),
		Vector3.new(11, 0, 28),
		Vector3.new(-11, 0, -28),
		Vector3.new(11, 0, -28),
		Vector3.new(-36, 0, -16),
		Vector3.new(36, 0, -16),
		Vector3.new(-24, 0, 32),
		Vector3.new(24, 0, 32),
	}
	for _, pos in lampSpots do
		buildWoodLantern(folder, ORIGIN + pos)
	end

	buildWoodenFence(folder)
	buildNatureVista(folder)

	spawnCF = CFrame.new(ORIGIN + Vector3.new(0, 4.2, 40), ORIGIN + Vector3.new(0, 4.2, -64))
	print(string.format("[BoomSquad] LobbyMap built: %d children at %s", #folder:GetChildren(), tostring(ORIGIN)))
end

function LobbyBuilder.getSpawnCFrame(): CFrame
	return spawnCF
end

function LobbyBuilder.getZonePads(): { [string]: BasePart }
	return zonePads
end

function LobbyBuilder.getLobbyFolder(): Folder?
	return lobbyFolder
end

function LobbyBuilder.updateQueueDisplay(counts: { [string]: number }, countdowns: { [string]: number? })
	local soloTotal = (counts.solo_2 or 0) + (counts.solo_4 or 0) + (counts.solo_8 or 0)
	local teamTotal = (counts.team_2v2 or 0) + (counts.team_3v3 or 0) + (counts.team_4v4 or 0)
	local soloCd = countdowns.solo_2 or countdowns.solo_4 or countdowns.solo_8
	local teamCd = countdowns.team_2v2 or countdowns.team_3v3 or countdowns.team_4v4

	local ls = queueLabels.solo
	if ls then
		ls.Text = if soloCd
			then string.format("แบบเดี่ยว • รอ %d คน\nเริ่มใน %ds", soloTotal, soloCd)
			else string.format("แบบเดี่ยว (2/4/8)\nในคิว %d คน", soloTotal)
	end
	local lt = queueLabels.team
	if lt then
		lt.Text = if teamCd
			then string.format("แบบทีม • รอ %d คน\nเริ่มใน %ds", teamTotal, teamCd)
			else string.format("แบบทีม (2v2/3v3/4v4)\nในคิว %d คน", teamTotal)
	end
end

function LobbyBuilder.updateLeaderboard(entries: { any })
	local rows = leaderboardRowsFrame
	if not rows then
		return
	end
	for _, child in rows:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local maxShow = math.min(7, #entries)
	for i = 1, maxShow do
		local e = entries[i]
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.new(1, 0, 0, 56)
		row.BackgroundColor3 = if i == 1
			then Color3.fromRGB(68, 56, 26)
			elseif i == 2 then Color3.fromRGB(48, 56, 72)
			elseif i == 3 then Color3.fromRGB(64, 46, 36)
			else Color3.fromRGB(28, 36, 52)
		row.BorderSizePixel = 0
		row.Parent = rows
		UITheme.addCorner(row, UITheme.Radii.Small)
		if i <= 3 then
			UITheme.addStroke(row, if i == 1 then UITheme.Colors.AccentGold elseif i == 2 then Color3.fromRGB(210, 224, 240) else Color3.fromRGB(218, 148, 92), 2.2, 0.2)
		end

		local function addCell(text: string, x: number, w: number, color: Color3, align: Enum.TextXAlignment?, size: number?)
			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromScale(x, 0)
			lbl.Size = UDim2.fromScale(w, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = UITheme.Fonts.Display
			lbl.TextSize = size or 26
			lbl.TextColor3 = color
			lbl.TextXAlignment = align or Enum.TextXAlignment.Center
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Text = text
			lbl.Parent = row
		end

		local rankBadge = if i == 1 then "1st" elseif i == 2 then "2nd" elseif i == 3 then "3rd" else ("#" .. tostring(i))
		addCell(rankBadge, 0.02, 0.08, if i == 1 then UITheme.Colors.AccentGold else UITheme.Colors.TextPrimary, Enum.TextXAlignment.Center, 26)
		local displayName = if e.IsBot then (e.Name .. " [AI]") else e.Name
		addCell(displayName, 0.11, 0.34, if e.IsBot then Color3.fromRGB(218, 228, 245) else Color3.fromRGB(162, 248, 198), Enum.TextXAlignment.Left, 26)
		addCell(e.RankThai or "บรอนซ์", 0.46, 0.18, e.RankColor or UITheme.Colors.TextPrimary, Enum.TextXAlignment.Center, 24)
		addCell(tostring(e.RankPoints or 0), 0.65, 0.13, UITheme.Colors.AccentGold, Enum.TextXAlignment.Center, 26)
		addCell(tostring(e.Wins or 0), 0.79, 0.09, UITheme.Colors.TextPrimary, Enum.TextXAlignment.Center, 25)
		addCell(tostring(e.Coins or 0), 0.89, 0.10, Color3.fromRGB(255, 224, 118), Enum.TextXAlignment.Center, 24)
	end
end

return LobbyBuilder
