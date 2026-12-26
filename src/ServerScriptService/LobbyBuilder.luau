-- Builds a bright, charming low-poly Roblox village-market Lobby matching the uploaded reference style:
-- • Smooth sunlit meadow grass + flat gray cobblestone stepping paths over sandy dirt
-- • Red/Yellow striped WEAPONS stall (with blocky shopkeeper NPC, cash register, glowing weapon racks, crates & barrels)
-- • Blue/Yellow striped SKINS / OUTFITS stall (with blocky mannequins on wooden pedestals)
-- • Cozy wooden CHANGING ROOM booth (cream curtain, striped woven rug & standing mirror)
-- • Arena Warp Gate (Solo 2/4/8 & Team 2v2/3v3/4v4) & timber-framed Rank Leaderboard Billboard
-- (Strictly Lobby-only file; never modifies any non-Lobby script.)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local LobbyConfig = require(ReplicatedStorage.Shared.LobbyConfig)
local UITheme = require(ReplicatedStorage.Shared.UITheme)

local LobbyBuilder = {}

local ORIGIN = LobbyConfig.LOBBY_ORIGIN
local lobbyFolder: Folder? = nil
local leaderboardRowsFrame: Frame? = nil
local podiumStatuesFolder: Folder? = nil
local podiumSlots: { { Rank: number, TopCF: CFrame, Accent: Color3, Label: string } } = {}
local podiumUpdateVersion = 0
local PODIUM_OFFSET = Vector3.new(76, 0, 28)
local queueLabels: { [string]: { TextLabel } } = {}
local spawnCF: CFrame = CFrame.new(ORIGIN + Vector3.new(0, 5.2, 56), ORIGIN + Vector3.new(0, 5.2, -90))
local zonePads: { [string]: BasePart } = {}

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

-- True independent-axis ellipsoid helper (Roblox PartType.Ball ALWAYS forces min(X,Y,Z) sphere!)
local function makeEllipsoid(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, canCollide: boolean?, transparency: number?): Part
	local p = makePart(parent, name, size, cf, color, mat or Enum.Material.SmoothPlastic, Enum.PartType.Block, canCollide, transparency)
	local sm = Instance.new("SpecialMesh")
	sm.MeshType = Enum.MeshType.Sphere
	sm.Parent = p
	return p
end

local function makeWedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = mat or Enum.Material.SmoothPlastic
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.Parent = parent
	return w
end

local function getModelWorldBounds(model: Model): (Vector3, Vector3)
	local cf, sz = model:GetBoundingBox()
	local hx, hy, hz = sz.X * 0.5, sz.Y * 0.5, sz.Z * 0.5
	local minX, maxX = math.huge, -math.huge
	local minY, maxY = math.huge, -math.huge
	local minZ, maxZ = math.huge, -math.huge
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, szSign in { -1, 1 } do
				local wp = cf:PointToWorldSpace(Vector3.new(sx * hx, sy * hy, szSign * hz))
				if wp.X < minX then minX = wp.X end
				if wp.X > maxX then maxX = wp.X end
				if wp.Y < minY then minY = wp.Y end
				if wp.Y > maxY then maxY = wp.Y end
				if wp.Z < minZ then minZ = wp.Z end
				if wp.Z > maxZ then maxZ = wp.Z end
			end
		end
	end
	return Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ)
end

-- Cozy carved wooden signboard with bright cream lettering (zero harsh neon boxes!)
local function makeSignBoard(parent: Instance, cf: CFrame, size: Vector3, bgColor: Color3, borderColor: Color3, title: string, subtitle: string?)
	makePart(parent, "SignTrim", size + Vector3.new(0.65, 0.65, -0.15), cf, Color3.fromRGB(98, 64, 36), Enum.Material.Wood, Enum.PartType.Block, false)
	makePart(parent, "SignCap", Vector3.new(size.X + 1.1, 0.44, size.Z + 0.32), cf * CFrame.new(0, size.Y * 0.5 + 0.3, 0), Color3.fromRGB(132, 88, 50), Enum.Material.Wood, Enum.PartType.Block, false)
	local board = makePart(parent, "SignBoard", size, cf, bgColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)

	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 34
		sg.LightInfluence = 0.08
		sg.Parent = board

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = bgColor
		bg.BorderSizePixel = 0
		bg.Parent = sg
		UITheme.addCorner(bg, UDim.new(0, 12))
		UITheme.addStroke(bg, borderColor, 5, 0.1)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		titleLbl.Position = if subtitle then UDim2.fromScale(0.5, 0.36) else UDim2.fromScale(0.5, 0.5)
		titleLbl.Size = UDim2.new(0.92, 0, if subtitle then 0.52 else 0.78, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = UITheme.Fonts.Display
		titleLbl.TextScaled = true
		titleLbl.TextColor3 = Color3.fromRGB(255, 248, 224)
		titleLbl.TextStrokeColor3 = Color3.fromRGB(36, 22, 12)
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
			sub.TextColor3 = Color3.fromRGB(242, 232, 212)
			sub.TextStrokeColor3 = Color3.fromRGB(36, 22, 12)
			sub.TextStrokeTransparency = 0.2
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
	prompt.MaxActivationDistance = 15
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

-- ==========================================================
-- Charming Low-Poly Props (Bunting Flags, Hanging Lanterns, Crates, Barrels, Flowers)
-- ==========================================================
local BUNTING_COLORS = {
	Color3.fromRGB(228, 72, 62),
	Color3.fromRGB(250, 206, 68),
	Color3.fromRGB(68, 152, 224),
	Color3.fromRGB(82, 194, 108),
}

local function buildBuntingRow(parent: Instance, baseCF: CFrame, spanWidth: number, y: number, z: number)
	-- Thin rope
	makePart(parent, "Rope", Vector3.new(spanWidth, 0.12, 0.12), baseCF * CFrame.new(0, y, z), Color3.fromRGB(88, 62, 38), Enum.Material.Wood, Enum.PartType.Block, false)
	local count = math.max(5, math.floor(spanWidth / 1.55))
	for i = 1, count do
		local t = (i - 0.5) / count - 0.5
		local x = t * (spanWidth - 0.8)
		local sag = -math.cos(t * math.pi) * 0.45
		local col = BUNTING_COLORS[((i - 1) % #BUNTING_COLORS) + 1]
		-- Upside-down triangular pennant
		makeWedge(parent, "Flag" .. i, Vector3.new(0.14, 1.15, 0.95), baseCF * CFrame.new(x, y - 0.55 + sag, z) * CFrame.Angles(0, math.rad(90), math.rad(180)), col)
	end
end

local function buildHangingLantern(parent: Instance, cf: CFrame)
	makePart(parent, "LanternChain", Vector3.new(0.12, 1.1, 0.12), cf * CFrame.new(0, 0.9, 0), Color3.fromRGB(58, 54, 52), Enum.Material.Metal, Enum.PartType.Block, false)
	makePart(parent, "LanternTop", Vector3.new(1.05, 0.25, 1.05), cf * CFrame.new(0, 0.42, 0), Color3.fromRGB(64, 58, 54), Enum.Material.Metal, Enum.PartType.Block, false)
	local glow = makePart(parent, "LanternGlass", Vector3.new(0.76, 0.88, 0.76), cf * CFrame.new(0, -0.05, 0), Color3.fromRGB(255, 208, 112), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(parent, "LanternBot", Vector3.new(0.95, 0.2, 0.95), cf * CFrame.new(0, -0.55, 0), Color3.fromRGB(64, 58, 54), Enum.Material.Metal, Enum.PartType.Block, false)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 206, 128)
	light.Brightness = 0.55
	light.Range = 12
	light.Parent = glow
end

local function buildWoodenCrate(parent: Instance, cf: CFrame, size: number)
	makePart(parent, "CrateBody", Vector3.new(size, size, size), cf, Color3.fromRGB(162, 114, 66), Enum.Material.WoodPlanks)
	-- Cross framing trim
	makePart(parent, "CrateRimTop", Vector3.new(size + 0.14, 0.22, size + 0.14), cf * CFrame.new(0, size * 0.42, 0), Color3.fromRGB(122, 82, 46), Enum.Material.Wood, Enum.PartType.Block, false)
	makePart(parent, "CrateRimBot", Vector3.new(size + 0.14, 0.22, size + 0.14), cf * CFrame.new(0, -size * 0.42, 0), Color3.fromRGB(122, 82, 46), Enum.Material.Wood, Enum.PartType.Block, false)
end

local function buildBarrel(parent: Instance, pos: Vector3, scale: number)
	local cf = CFrame.new(pos + Vector3.new(0, 1.45 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90))
	makePart(parent, "BarrelBody", Vector3.new(2.9 * scale, 2.2 * scale, 2.2 * scale), cf, Color3.fromRGB(136, 92, 52), Enum.Material.Wood, Enum.PartType.Cylinder)
	makePart(parent, "HoopTop", Vector3.new(0.24 * scale, 2.34 * scale, 2.34 * scale), cf * CFrame.new(0.85 * scale, 0, 0), Color3.fromRGB(68, 66, 68), Enum.Material.Metal, Enum.PartType.Cylinder, false)
	makePart(parent, "HoopBot", Vector3.new(0.24 * scale, 2.34 * scale, 2.34 * scale), cf * CFrame.new(-0.85 * scale, 0, 0), Color3.fromRGB(68, 66, 68), Enum.Material.Metal, Enum.PartType.Cylinder, false)
end

-- Cute blocky Roblox shopkeeper / mannequin helper
local function buildBlockyFigure(parent: Instance, baseCF: CFrame, shirtCol: Color3, pantsCol: Color3, skinCol: Color3, hasSmile: boolean?, hatKind: string?)
	local fig = Instance.new("Model")
	fig.Name = "DisplayFigure"
	fig.Parent = parent

	-- Legs
	makePart(fig, "LegL", Vector3.new(0.92, 1.85, 0.92), baseCF * CFrame.new(-0.5, 0.95, 0), pantsCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(fig, "LegR", Vector3.new(0.92, 1.85, 0.92), baseCF * CFrame.new(0.5, 0.95, 0), pantsCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	-- Torso
	makePart(fig, "Torso", Vector3.new(2.0, 2.0, 1.0), baseCF * CFrame.new(0, 2.88, 0), shirtCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	-- Arms
	makePart(fig, "ArmL", Vector3.new(0.88, 1.88, 0.88), baseCF * CFrame.new(-1.46, 2.9, 0), shirtCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(fig, "ArmR", Vector3.new(0.88, 1.88, 0.88), baseCF * CFrame.new(1.46, 2.9, 0), skinCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	-- Head
	local headCF = baseCF * CFrame.new(0, 4.55, 0)
	makePart(fig, "Head", Vector3.new(1.22, 1.22, 1.22), headCF, skinCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	if hasSmile then
		makePart(fig, "EyeL", Vector3.new(0.18, 0.24, 0.08), headCF * CFrame.new(-0.26, 0.12, 0.62), Color3.fromRGB(28, 22, 18), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(fig, "EyeR", Vector3.new(0.18, 0.24, 0.08), headCF * CFrame.new(0.26, 0.12, 0.62), Color3.fromRGB(28, 22, 18), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(fig, "Smile", Vector3.new(0.42, 0.12, 0.08), headCF * CFrame.new(0, -0.22, 0.62), Color3.fromRGB(28, 22, 18), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end

	-- Optional cute low-poly hat matching the artwork mannequins!
	if hatKind == "crown" then
		makePart(fig, "Crown", Vector3.new(1.32, 0.56, 1.32), headCF * CFrame.new(0, 0.82, 0), Color3.fromRGB(255, 206, 52), Enum.Material.Metal, Enum.PartType.Block, false)
		makePart(fig, "Gem", Vector3.new(0.28, 0.28, 0.18), headCF * CFrame.new(0, 0.84, 0.66), Color3.fromRGB(238, 62, 68), Enum.Material.Neon, Enum.PartType.Ball, false)
	elseif hatKind == "wizard" then
		makePart(fig, "Brim", Vector3.new(2.2, 0.22, 2.2), headCF * CFrame.new(0, 0.66, 0), Color3.fromRGB(108, 66, 192), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(fig, "Cone1", Vector3.new(1.2, 0.85, 1.2), headCF * CFrame.new(0, 1.12, 0), Color3.fromRGB(122, 76, 208), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(fig, "Cone2", Vector3.new(0.7, 0.65, 0.7), headCF * CFrame.new(0, 1.78, -0.1), Color3.fromRGB(134, 88, 220), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	elseif hatKind == "knight" then
		makePart(fig, "Helm", Vector3.new(1.42, 1.28, 1.42), headCF * CFrame.new(0, 0.15, 0), Color3.fromRGB(168, 174, 184), Enum.Material.Metal, Enum.PartType.Block, false)
		makePart(fig, "Visor", Vector3.new(1.0, 0.22, 0.18), headCF * CFrame.new(0, 0.08, 0.72), Color3.fromRGB(38, 42, 52), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end
	return fig
end

-- Swaps Grass -> Ground strictly inside existing solid voxels WITHOUT changing occupancy (keeps Terrain 100% laser-flat!)
local function paintFlatGround(center: Vector3, halfX: number, halfZ: number)
	local terrain = workspace.Terrain
	local minX = math.floor((center.X - halfX) / 4) * 4
	local maxX = math.ceil((center.X + halfX) / 4) * 4
	local minZ = math.floor((center.Z - halfZ) / 4) * 4
	local maxZ = math.ceil((center.Z + halfZ) / 4) * 4
	local region = Region3.new(Vector3.new(minX, ORIGIN.Y - 4, minZ), Vector3.new(maxX, ORIGIN.Y, maxZ))
	local ok, mats, occs = pcall(function()
		return terrain:ReadVoxels(region, 4)
	end)
	if not ok then
		return
	end
	local sz = mats.Size
	local changed = false
	for x = 1, sz.X do
		for y = 1, sz.Y do
			for z = 1, sz.Z do
				if occs[x][y][z] > 0.05 and mats[x][y][z] == Enum.Material.Grass then
					mats[x][y][z] = Enum.Material.Ground
					changed = true
				end
			end
		end
	end
	if changed then
		terrain:WriteVoxels(region, 4, mats, occs)
	end
end

-- Clears 3D Grass cleanly in an exact circle WITHOUT altering Terrain height!
local function paintFlatGroundCircle(center: Vector3, radius: number)
	local terrain = workspace.Terrain
	local minX = math.floor((center.X - radius) / 4) * 4
	local maxX = math.ceil((center.X + radius) / 4) * 4
	local minZ = math.floor((center.Z - radius) / 4) * 4
	local maxZ = math.ceil((center.Z + radius) / 4) * 4
	local region = Region3.new(Vector3.new(minX, ORIGIN.Y - 4, minZ), Vector3.new(maxX, ORIGIN.Y, maxZ))
	local ok, mats, occs = pcall(function()
		return terrain:ReadVoxels(region, 4)
	end)
	if not ok then
		return
	end
	local sz = mats.Size
	local rSq = radius * radius
	local changed = false
	for x = 1, sz.X do
		local wx = minX + (x - 0.5) * 4
		for z = 1, sz.Z do
			local wz = minZ + (z - 0.5) * 4
			local dx = wx - center.X
			local dz = wz - center.Z
			if (dx * dx + dz * dz) <= rSq then
				for y = 1, sz.Y do
					if occs[x][y][z] > 0.05 and mats[x][y][z] == Enum.Material.Grass then
						mats[x][y][z] = Enum.Material.Ground
						changed = true
					end
				end
			end
		end
	end
	if changed then
		terrain:WriteVoxels(region, 4, mats, occs)
	end
end

-- Clears 3D Grass cleanly under any rotated building/deck WITHOUT altering Terrain height!
local function paintFlatGroundOBB(cf: CFrame, halfX: number, halfZ: number)
	local terrain = workspace.Terrain
	local boundR = math.sqrt(halfX * halfX + halfZ * halfZ) + 2
	local minX = math.floor((cf.Position.X - boundR) / 4) * 4
	local maxX = math.ceil((cf.Position.X + boundR) / 4) * 4
	local minZ = math.floor((cf.Position.Z - boundR) / 4) * 4
	local maxZ = math.ceil((cf.Position.Z + boundR) / 4) * 4
	local region = Region3.new(Vector3.new(minX, ORIGIN.Y - 4, minZ), Vector3.new(maxX, ORIGIN.Y, maxZ))
	local ok, mats, occs = pcall(function()
		return terrain:ReadVoxels(region, 4)
	end)
	if not ok then
		return
	end
	local sz = mats.Size
	local changed = false
	for x = 1, sz.X do
		local wx = minX + (x - 0.5) * 4
		for z = 1, sz.Z do
			local wz = minZ + (z - 0.5) * 4
			local lp = cf:PointToObjectSpace(Vector3.new(wx, cf.Position.Y, wz))
			if math.abs(lp.X) <= halfX and math.abs(lp.Z) <= halfZ then
				for y = 1, sz.Y do
					if occs[x][y][z] > 0.05 and mats[x][y][z] == Enum.Material.Grass then
						mats[x][y][z] = Enum.Material.Ground
						changed = true
					end
				end
			end
		end
	end
	if changed then
		terrain:WriteVoxels(region, 4, mats, occs)
	end
end

local function paintWindingDirtPath(pStart: Vector3, pEnd: Vector3, width: number, swayAmp: number, swayFreq: number)
	local delta = pEnd - pStart
	local flatDelta = Vector3.new(delta.X, 0, delta.Z)
	local length = flatDelta.Magnitude
	if length < 1 then
		return
	end
	local forward = flatDelta.Unit
	local right = Vector3.new(-forward.Z, 0, forward.X)

	local stepLen = 3.2
	local steps = math.max(3, math.floor(length / stepLen))
	for s = 0, steps do
		local t = s / steps
		local envelope = math.sin(t * math.pi)
		local lateral = math.sin(t * math.pi * swayFreq) * swayAmp * envelope
		local center = pStart + flatDelta * t + right * lateral

		-- Paint Terrain smoothly from Grass -> Ground with generous clean border so zero 3D grass clutters walkways!
		paintFlatGroundCircle(center, width * 0.5 + 3.8)
	end
end

local function paintDirtCourtyard(center: Vector3, radius: number)
	-- Paint Terrain underneath smoothly to Ground with extra clean margin
	paintFlatGroundCircle(center, radius + 6.0)
end

-- ==========================================================
-- Bright Playful Cartoon Park Palette & Reusable Helpers (zero temple/shrine vibes!)
-- ==========================================================
local ROYAL_WOOD = Color3.fromRGB(168, 118, 72)        -- warm honey-oak wood
local ROYAL_DARK_WOOD = Color3.fromRGB(48, 62, 96)     -- crisp cartoon slate-navy
local ROYAL_BURGUNDY = Color3.fromRGB(238, 88, 78)     -- pop coral-red
local ROYAL_NAVY = Color3.fromRGB(62, 168, 248)        -- sunny sky-blue
local ROYAL_GOLD = Color3.fromRGB(250, 206, 62)        -- playful toy yellow-gold
local ROYAL_GOLD_BRIGHT = Color3.fromRGB(255, 228, 92) -- bright lemon-gold
local ROYAL_MARBLE = Color3.fromRGB(246, 244, 238)     -- crisp cream-white
local ROYAL_CARPET = Color3.fromRGB(244, 108, 98)      -- cheerful coral runner
local CARTOON_LAVENDER = Color3.fromRGB(168, 112, 244) -- pastel purple for VIP Wardrobe

local function buildMarbleColumn(parent: Instance, baseCF: CFrame, height: number, radius: number)
	local d = radius * 2
	-- Stepped plinth base
	makePart(parent, "ColPlinth", Vector3.new(d * 1.45, 0.85, d * 1.45), baseCF * CFrame.new(0, 0.42, 0), ROYAL_MARBLE, Enum.Material.SmoothPlastic)
	makePart(parent, "ColBaseGold", Vector3.new(d * 1.28, 0.36, d * 1.28), baseCF * CFrame.new(0, 1.0, 0), ROYAL_GOLD, Enum.Material.Metal, Enum.PartType.Block, false)
	-- Tall veined white marble cylinder shaft
	local shaftH = math.max(1, height - 2.6)
	local shaft = makePart(parent, "ColShaft", Vector3.new(shaftH, d * 0.94, d * 0.94), baseCF * CFrame.new(0, 1.15 + shaftH * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), ROYAL_MARBLE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	shaft.CastShadow = true
	-- Decorative gold capital ring + flared cap
	makePart(parent, "ColNeck", Vector3.new(0.28, d * 1.18, d * 1.18), baseCF * CFrame.new(0, height - 1.35, 0) * CFrame.Angles(0, 0, math.rad(90)), ROYAL_GOLD_BRIGHT, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	makePart(parent, "ColCapGold", Vector3.new(d * 1.36, 0.65, d * 1.36), baseCF * CFrame.new(0, height - 0.88, 0), ROYAL_GOLD, Enum.Material.Metal, Enum.PartType.Block, false)
	makePart(parent, "ColAbacus", Vector3.new(d * 1.52, 0.48, d * 1.52), baseCF * CFrame.new(0, height - 0.28, 0), ROYAL_MARBLE, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
end

local function buildRoyalCrown(parent: Instance, cf: CFrame, scale: number)
	local m = Instance.new("Model")
	m.Name = "RoyalCrown"
	m.Parent = parent
	-- Wide gold headband
	local band = makePart(m, "Band", Vector3.new(0.82 * scale, 2.8 * scale, 2.8 * scale), cf * CFrame.new(0, 0.42 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)), ROYAL_GOLD_BRIGHT, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	band.CastShadow = false
	-- Velvet inner dome
	makeEllipsoid(m, "Velvet", Vector3.new(2.25 * scale, 1.55 * scale, 2.25 * scale), cf * CFrame.new(0, 0.92 * scale, 0), ROYAL_BURGUNDY, Enum.Material.Fabric, false)
	-- 5 gleaming crown points with ruby/gold tips
	for i = 1, 5 do
		local ang = (i / 5) * math.pi * 2
		local px = math.cos(ang) * 1.18 * scale
		local pz = math.sin(ang) * 1.18 * scale
		makePart(m, "Spike" .. i, Vector3.new(0.46 * scale, 1.15 * scale, 0.46 * scale), cf * CFrame.new(px, 1.28 * scale, pz) * CFrame.Angles(0, -ang, 0), ROYAL_GOLD_BRIGHT, Enum.Material.Metal, Enum.PartType.Block, false)
		makeEllipsoid(m, "Orb" .. i, Vector3.new(0.48 * scale, 0.48 * scale, 0.48 * scale), cf * CFrame.new(px, 1.98 * scale, pz), ROYAL_GOLD, Enum.Material.Metal, false)
	end
	makeEllipsoid(m, "TopGem", Vector3.new(0.62 * scale, 0.62 * scale, 0.62 * scale), cf * CFrame.new(0, 1.95 * scale, 0), Color3.fromRGB(242, 62, 68), Enum.Material.Neon, false)
end

local function buildRoyalLantern(parent: Instance, cf: CFrame)
	makePart(parent, "LChain", Vector3.new(0.14, 1.2, 0.14), cf * CFrame.new(0, 1.0, 0), ROYAL_GOLD, Enum.Material.Metal, Enum.PartType.Block, false)
	makePart(parent, "LTop", Vector3.new(1.18, 0.28, 1.18), cf * CFrame.new(0, 0.45, 0), ROYAL_GOLD, Enum.Material.Metal, Enum.PartType.Block, false)
	local glow = makePart(parent, "LGlass", Vector3.new(0.84, 1.02, 0.84), cf * CFrame.new(0, -0.1, 0), Color3.fromRGB(255, 224, 138), Enum.Material.Neon, Enum.PartType.Block, false)
	glow.CastShadow = false
	makePart(parent, "LBot", Vector3.new(1.06, 0.24, 1.06), cf * CFrame.new(0, -0.68, 0), ROYAL_GOLD, Enum.Material.Metal, Enum.PartType.Block, false)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 212, 132)
	light.Brightness = 0.65
	light.Range = 13
	light.Parent = glow
end

local function buildMiniChandelier(parent: Instance, cf: CFrame, scale: number)
	makePart(parent, "ChanChain", Vector3.new(0.14 * scale, 1.8 * scale, 0.14 * scale), cf * CFrame.new(0, 1.1 * scale, 0), ROYAL_GOLD, Enum.Material.Metal, Enum.PartType.Block, false)
	local core = makeEllipsoid(parent, "ChanCore", Vector3.new(0.75 * scale, 0.85 * scale, 0.75 * scale), cf, ROYAL_GOLD_BRIGHT, Enum.Material.Metal, false)
	for i = 1, 4 do
		local ang = (i / 4) * math.pi * 2
		local ax = math.cos(ang) * 1.15 * scale
		local az = math.sin(ang) * 1.15 * scale
		makePart(parent, "ChanArm" .. i, Vector3.new(0.16 * scale, 0.16 * scale, 1.25 * scale), cf * CFrame.Angles(0, -ang, 0) * CFrame.new(0, -0.15 * scale, 0.6 * scale), ROYAL_GOLD, Enum.Material.Metal, Enum.PartType.Block, false)
		local bulb = makeEllipsoid(parent, "ChanBulb" .. i, Vector3.new(0.42 * scale, 0.52 * scale, 0.42 * scale), cf * CFrame.new(ax, 0.16 * scale, az), Color3.fromRGB(255, 240, 178), Enum.Material.Neon, false)
		bulb.CastShadow = false
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 224, 152)
	light.Brightness = 0.75
	light.Range = 14
	light.Parent = core
end

local function buildFireBrazier(parent: Instance, baseCF: CFrame)
	-- Cute cartoon glowing globe lamp bollard (friendly park style — replaces temple fire bowls!)
	makePart(parent, "LampBase", Vector3.new(3.2, 0.7, 3.2), baseCF * CFrame.new(0, 0.35, 0), ROYAL_MARBLE, Enum.Material.SmoothPlastic)
	makePart(parent, "LampTrimBot", Vector3.new(3.5, 0.32, 3.5), baseCF * CFrame.new(0, 0.78, 0), ROYAL_NAVY, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(parent, "LampPost", Vector3.new(1.8, 3.2, 1.8), baseCF * CFrame.new(0, 2.45, 0), ROYAL_MARBLE, Enum.Material.SmoothPlastic)
	makePart(parent, "LampCollar", Vector3.new(2.3, 0.38, 2.3), baseCF * CFrame.new(0, 4.15, 0), ROYAL_GOLD, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	local globe = makeEllipsoid(parent, "LampGlobe", Vector3.new(2.1, 2.1, 2.1), baseCF * CFrame.new(0, 5.25, 0), Color3.fromRGB(255, 242, 158), Enum.Material.Neon, false)
	globe.CastShadow = false
	makePart(parent, "LampCap", Vector3.new(0.28, 1.65, 1.65), baseCF * CFrame.new(0, 6.32, 0) * CFrame.Angles(0, 0, math.rad(90)), ROYAL_NAVY, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 232, 156)
	light.Brightness = 0.75
	light.Range = 14
	light.Parent = globe
end

local function buildStanchionRope(parent: Instance, p1: Vector3, p2: Vector3)
	for i, pt in { p1, p2 } do
		makePart(parent, "StanBase" .. i, Vector3.new(0.22, 1.1, 1.1), CFrame.new(pt + Vector3.new(0, 0.11, 0)) * CFrame.Angles(0, 0, math.rad(90)), ROYAL_GOLD, Enum.Material.Metal, Enum.PartType.Cylinder, false)
		makePart(parent, "StanPost" .. i, Vector3.new(3.0, 0.24, 0.24), CFrame.new(pt + Vector3.new(0, 1.65, 0)) * CFrame.Angles(0, 0, math.rad(90)), ROYAL_GOLD_BRIGHT, Enum.Material.Metal, Enum.PartType.Cylinder, false)
		makeEllipsoid(parent, "StanBall" .. i, Vector3.new(0.48, 0.48, 0.48), CFrame.new(pt + Vector3.new(0, 3.22, 0)), ROYAL_GOLD_BRIGHT, Enum.Material.Metal, false)
	end
	local topA = p1 + Vector3.new(0, 2.75, 0)
	local topB = p2 + Vector3.new(0, 2.75, 0)
	local segs = 6
	for i = 0, segs - 1 do
		local t0 = i / segs
		local t1 = (i + 1) / segs
		local a = topA:Lerp(topB, t0) - Vector3.new(0, math.sin(t0 * math.pi) * 0.65, 0)
		local b = topA:Lerp(topB, t1) - Vector3.new(0, math.sin(t1 * math.pi) * 0.65, 0)
		local mid = (a + b) * 0.5
		local len = (b - a).Magnitude
		if len > 0.05 then
			local seg = makePart(parent, "VelvetRope" .. i, Vector3.new(0.22, 0.22, len + 0.08), CFrame.lookAt(mid, b), ROYAL_CARPET, Enum.Material.Fabric, Enum.PartType.Block, false)
			seg.CastShadow = false
		end
	end
end

local function buildVelvetCarpet(parent: Instance, cf: CFrame, width: number, length: number)
	local rug = makePart(parent, "RedCarpet", Vector3.new(width, 0.14, length), cf, ROYAL_CARPET, Enum.Material.Fabric, Enum.PartType.Block, false)
	rug.CastShadow = false
	for _, s in { -1, 1 } do
		local edge = makePart(parent, "CarpetGold" .. s, Vector3.new(0.28, 0.16, length), cf * CFrame.new(s * (width * 0.5 - 0.14), 0.01, 0), ROYAL_GOLD_BRIGHT, Enum.Material.Metal, Enum.PartType.Block, false)
		edge.CastShadow = false
	end
end

local function buildRoyalValance(parent: Instance, baseCF: CFrame, spanW: number, y: number, z: number, color: Color3)
	local count = math.max(3, math.floor(spanW / 4.2))
	local segW = spanW / count
	for i = 1, count do
		local x = -spanW * 0.5 + (i - 0.5) * segW
		makeEllipsoid(parent, "Drape" .. i, Vector3.new(segW * 1.06, 2.2, 0.72), baseCF * CFrame.new(x, y, z), color, Enum.Material.Fabric, false)
		makeEllipsoid(parent, "DrapeTrim" .. i, Vector3.new(segW * 1.08, 0.34, 0.76), baseCF * CFrame.new(x, y - 0.92, z), ROYAL_GOLD_BRIGHT, Enum.Material.Metal, false)
	end
end

-- Clean floating simulator-style golden title hovering above shops/landmarks (transparent bg, crisp dark outline!)
local function makeFloatingTitle(parent: Instance, worldPos: Vector3, text: string, textColor: Color3?, widthStuds: number?, heightStuds: number?)
	local anchor = makePart(parent, "FloatingTitleAnchor", Vector3.new(0.4, 0.4, 0.4), CFrame.new(worldPos), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false

	local bgui = Instance.new("BillboardGui")
	bgui.Name = "FloatingTitleGui"
	bgui.Size = UDim2.fromScale(widthStuds or 16, heightStuds or 4.2)
	bgui.AlwaysOnTop = false
	bgui.MaxDistance = 280
	bgui.LightInfluence = 0
	bgui.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Display
	lbl.TextScaled = true
	lbl.TextColor3 = textColor or Color3.fromRGB(255, 224, 52)
	lbl.TextStrokeColor3 = Color3.fromRGB(22, 12, 6)
	lbl.TextStrokeTransparency = 0
	lbl.Text = text
	lbl.Parent = bgui
	return anchor
end

-- Glowing hollow circular interaction Aura Ring with rising sparkles at every [E] spot!
local function buildAuraPad(parent: Instance, name: string, cf: CFrame, radius: number, color: Color3): Part
	-- Clear 3D grass generously around every glowing Aura Ring so rings look crisp & spotless!
	paintFlatGroundCircle(cf.Position, radius + 4.8)

	local auraModel = Instance.new("Model")
	auraModel.Name = name .. "_Aura"
	auraModel.Parent = parent

	-- Soft translucent inner floor glow (lets grass/carpet show cleanly underneath!)
	local disc = makePart(
		auraModel,
		name,
		Vector3.new(0.10, radius * 1.92, radius * 1.92),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		color,
		Enum.Material.Neon,
		Enum.PartType.Cylinder,
		false,
		0.72
	)
	disc.CanQuery = false
	disc.CanTouch = false
	disc.CastShadow = false

	-- Crisp hollow bright outer Neon ring (20 segments)
	local segs = 20
	local chord = (2 * radius * math.sin(math.pi / segs)) + 0.16
	for i = 0, segs - 1 do
		local a1 = (i / segs) * math.pi * 2
		local a2 = ((i + 1) / segs) * math.pi * 2
		local mid = (a1 + a2) * 0.5
		local segPos = (cf * CFrame.new(math.cos(mid) * radius, 0.08, math.sin(mid) * radius)).Position
		local centerWorld = (cf * CFrame.new(0, 0.08, 0)).Position
		local seg = makePart(
			auraModel,
			"RingSeg" .. i,
			Vector3.new(chord, 0.18, 0.34),
			CFrame.lookAt(segPos, centerWorld),
			color,
			Enum.Material.Neon,
			Enum.PartType.Block,
			false,
			0.12
		)
		seg.CanQuery = false
		seg.CanTouch = false
		seg.CastShadow = false
	end

	-- Gentle upward-floating aura particles around the ring
	local emitterHost = makePart(auraModel, "AuraFX", Vector3.new(radius * 1.5, 0.2, radius * 1.5), cf * CFrame.new(0, 0.15, 0), color, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	emitterHost.CanQuery = false
	emitterHost.CanTouch = false
	emitterHost.CastShadow = false

	local em = Instance.new("ParticleEmitter")
	em.Name = "AuraSparkles"
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new(color, Color3.fromRGB(255, 250, 224))
	em.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.25, 0.36),
		NumberSequenceKeypoint.new(0.8, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	em.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.1),
		NumberSequenceKeypoint.new(0.8, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	em.LightEmission = 1
	em.Rate = 12
	em.Lifetime = NumberRange.new(1.1, 1.9)
	em.Speed = NumberRange.new(1.8, 3.2)
	em.EmissionDirection = Enum.NormalId.Top
	em.SpreadAngle = Vector2.new(18, 18)
	em.Parent = emitterHost

	return disc
end

-- Ornate mahogany & gold royal signboard (zero neon clutter, super crisp readability!)
local function buildRoyalSign(parent: Instance, cf: CFrame, size: Vector3, title: string, subtitle: string?, accentColor: Color3?)
	local border = accentColor or ROYAL_GOLD_BRIGHT
	makePart(parent, "RSignGoldFrame", size + Vector3.new(0.75, 0.75, -0.1), cf, ROYAL_GOLD, Enum.Material.Metal, Enum.PartType.Block, false)
	makePart(parent, "RSignCap", Vector3.new(size.X + 1.1, 0.42, size.Z + 0.35), cf * CFrame.new(0, size.Y * 0.5 + 0.36, 0), ROYAL_GOLD_BRIGHT, Enum.Material.Metal, Enum.PartType.Block, false)
	local board = makePart(parent, "RSignBoard", size, cf, ROYAL_DARK_WOOD, Enum.Material.Wood, Enum.PartType.Block, false)
	local subLabels: { TextLabel } = {}

	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.LightInfluence = 0.05
		sg.Parent = board

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = ROYAL_DARK_WOOD
		bg.BorderSizePixel = 0
		bg.Parent = sg
		UITheme.addCorner(bg, UDim.new(0, 10))
		UITheme.addStroke(bg, border, 5, 0.05)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		titleLbl.Position = if subtitle then UDim2.fromScale(0.5, 0.38) else UDim2.fromScale(0.5, 0.5)
		titleLbl.Size = UDim2.new(0.92, 0, if subtitle then 0.50 else 0.76, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = UITheme.Fonts.Display
		titleLbl.TextScaled = true
		titleLbl.TextColor3 = ROYAL_GOLD_BRIGHT
		titleLbl.TextStrokeColor3 = Color3.fromRGB(28, 12, 8)
		titleLbl.TextStrokeTransparency = 0.08
		titleLbl.Text = title
		titleLbl.Parent = bg

		if subtitle then
			local sub = Instance.new("TextLabel")
			sub.AnchorPoint = Vector2.new(0.5, 0.5)
			sub.Position = UDim2.fromScale(0.5, 0.76)
			sub.Size = UDim2.new(0.92, 0, 0.30, 0)
			sub.BackgroundTransparency = 1
			sub.Font = UITheme.Fonts.Body
			sub.TextScaled = true
			sub.TextColor3 = Color3.fromRGB(252, 238, 212)
			sub.TextStrokeColor3 = Color3.fromRGB(28, 12, 8)
			sub.TextStrokeTransparency = 0.15
			sub.Text = subtitle
			sub.Parent = bg
			table.insert(subLabels, sub)
		end
	end
	return board, subLabels
end

-- ==========================================================
-- Fresh Cartoon Boom Squad Shops (distinct silhouettes — zero temple style!)
-- ==========================================================
local function buildStringBulbRow(parent: Instance, baseCF: CFrame, spanW: number, y: number, z: number, colA: Color3, colB: Color3)
	makePart(parent, "BulbWire", Vector3.new(spanW, 0.12, 0.12), baseCF * CFrame.new(0, y + 0.18, z), Color3.fromRGB(52, 62, 78), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	local count = math.max(5, math.floor(spanW / 2.6))
	for i = 1, count do
		local x = -spanW * 0.5 + ((i - 0.5) / count) * spanW
		local b = makeEllipsoid(parent, "Bulb" .. i, Vector3.new(0.68, 0.68, 0.68), baseCF * CFrame.new(x, y - 0.16, z), if i % 2 == 0 then colA else colB, Enum.Material.Neon, false)
		b.CastShadow = false
	end
end

local function buildCartoonBombTopper(parent: Instance, cf: CFrame, scale: number)
	local body = makeEllipsoid(parent, "BombBall", Vector3.new(4.2, 4.2, 4.2) * scale, cf * CFrame.new(0, 2.1 * scale, 0), Color3.fromRGB(48, 56, 72), Enum.Material.SmoothPlastic, false)
	body.CastShadow = true
	makeEllipsoid(parent, "BombShine", Vector3.new(1.1, 0.7, 0.5) * scale, cf * CFrame.new(-0.9 * scale, 3.0 * scale, 1.55 * scale) * CFrame.Angles(0, 0, math.rad(28)), Color3.fromRGB(168, 184, 212), Enum.Material.SmoothPlastic, false)
	makePart(parent, "BombNeck", Vector3.new(1.3, 0.75, 1.3) * scale, cf * CFrame.new(0, 4.25 * scale, 0), Color3.fromRGB(250, 206, 62), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(parent, "BombFuse", Vector3.new(0.32, 1.2, 0.32) * scale, cf * CFrame.new(0.35 * scale, 5.0 * scale, 0) * CFrame.Angles(0, 0, math.rad(-26)), Color3.fromRGB(218, 178, 118), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	local spark = makeEllipsoid(parent, "BombSpark", Vector3.new(0.95, 0.95, 0.95) * scale, cf * CFrame.new(0.75 * scale, 5.55 * scale, 0), Color3.fromRGB(255, 152, 42), Enum.Material.Neon, false)
	spark.CastShadow = false
end

local function buildCartoonRocketTower(parent: Instance, baseCF: CFrame, accentCol: Color3)
	-- Vibrant cartoon Torpedo / Missile Launch Tower flanking the Arena Portal (zero spacecraft porthole!)
	local slate = Color3.fromRGB(48, 60, 88)
	local sun = Color3.fromRGB(255, 212, 58)
	local cream = Color3.fromRGB(246, 248, 252)
	local coreGlow = if accentCol.R > accentCol.B then Color3.fromRGB(255, 168, 52) else Color3.fromRGB(72, 238, 255)

	-- Stepped launch cradle base with hazard collar
	makePart(parent, "MsBase", Vector3.new(5.4, 1.15, 5.4), baseCF * CFrame.new(0, 0.58, 0), slate, Enum.Material.SmoothPlastic)
	makePart(parent, "MsBaseTrim", Vector3.new(4.9, 0.34, 4.9), baseCF * CFrame.new(0, 1.28, 0), sun, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)

	-- Glowing torpedo thruster shroud & nozzle tucked under the tail
	makePart(parent, "MsNozzle", Vector3.new(1.3, 2.8, 2.8), baseCF * CFrame.new(0, 2.0, 0) * CFrame.Angles(0, 0, math.rad(90)), slate, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	local exhaust = makePart(parent, "MsThrusterGlow", Vector3.new(0.45, 2.2, 2.2), baseCF * CFrame.new(0, 1.48, 0) * CFrame.Angles(0, 0, math.rad(90)), coreGlow, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	exhaust.CastShadow = false

	-- Tapered torpedo tail collar
	makeEllipsoid(parent, "MsTailTaper", Vector3.new(4.1, 4.4, 4.1), baseCF * CFrame.new(0, 3.8, 0), slate, Enum.Material.SmoothPlastic, false)

	-- Main sleek glossy missile/torpedo fuselage (vivid body color + crisp cream center stripe!)
	local body = makePart(parent, "MsBody", Vector3.new(10.6, 4.2, 4.2), baseCF * CFrame.new(0, 9.2, 0) * CFrame.Angles(0, 0, math.rad(90)), accentCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	body.CastShadow = true
	makePart(parent, "MsBandWhite", Vector3.new(2.8, 4.32, 4.32), baseCF * CFrame.new(0, 9.0, 0) * CFrame.Angles(0, 0, math.rad(90)), cream, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(parent, "MsBandSunHi", Vector3.new(0.9, 4.38, 4.38), baseCF * CFrame.new(0, 12.2, 0) * CFrame.Angles(0, 0, math.rad(90)), sun, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(parent, "MsBandSlateHi", Vector3.new(0.55, 4.4, 4.4), baseCF * CFrame.new(0, 11.5, 0) * CFrame.Angles(0, 0, math.rad(90)), slate, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(parent, "MsBandSunLo", Vector3.new(0.85, 4.38, 4.38), baseCF * CFrame.new(0, 5.4, 0) * CFrame.Angles(0, 0, math.rad(90)), sun, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)

	-- Cartoon metal rivet ring around the warhead collar
	for ri = 0, 7 do
		local ang = (ri / 8) * math.pi * 2
		local rx = math.cos(ang) * 2.18
		local rz = math.sin(ang) * 2.18
		makeEllipsoid(parent, "MsRivet" .. ri, Vector3.new(0.36, 0.36, 0.36), baseCF * CFrame.new(rx, 13.4, rz), cream, Enum.Material.Metal, false)
	end

	-- Vertical neon charge strip on the front (replaces retro spaceship porthole!)
	makePart(parent, "MsStripBack", Vector3.new(0.75, 4.4, 0.24), baseCF * CFrame.new(0, 9.0, 2.08), slate, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	local led = makePart(parent, "MsStripLED", Vector3.new(0.36, 3.6, 0.22), baseCF * CFrame.new(0, 9.0, 2.18), coreGlow, Enum.Material.Neon, Enum.PartType.Block, false)
	led.CastShadow = false

	-- Rounded blunt torpedo warhead nosecone + painted yellow cap + sensor button tip!
	makeEllipsoid(parent, "MsWarhead", Vector3.new(4.2, 5.2, 4.2), baseCF * CFrame.new(0, 14.5, 0), accentCol, Enum.Material.SmoothPlastic, false)
	makeEllipsoid(parent, "MsTipCap", Vector3.new(2.85, 2.5, 2.85), baseCF * CFrame.new(0, 16.3, 0), sun, Enum.Material.SmoothPlastic, false)
	makePart(parent, "MsTipRing", Vector3.new(0.32, 1.5, 1.5), baseCF * CFrame.new(0, 17.35, 0) * CFrame.Angles(0, 0, math.rad(90)), slate, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	local tipLed = makeEllipsoid(parent, "MsTipLED", Vector3.new(0.95, 0.65, 0.95), baseCF * CFrame.new(0, 17.65, 0), coreGlow, Enum.Material.Neon, false)
	tipLed.CastShadow = false

	-- 4 chunky diagonal missile/torpedo stabilizer fins with crisp yellow edge trim + tail shroud ring!
	for fi = 0, 3 do
		local ang = math.rad(45 + fi * 90)
		local finCF = baseCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, 3.9, 2.4) * CFrame.Angles(math.rad(-14), 0, 0)
		makePart(parent, "MsFin" .. fi, Vector3.new(0.55, 4.0, 2.2), finCF, accentCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(parent, "MsFinTrim" .. fi, Vector3.new(0.62, 0.45, 2.35), finCF * CFrame.new(0, 1.75, 0), sun, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end
	makePart(parent, "MsFinRing", Vector3.new(0.42, 5.4, 5.4), baseCF * CFrame.new(0, 3.1, 0) * CFrame.Angles(0, 0, math.rad(90)), slate, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
end

-- Shared Boom Squad Launch-Base Helpers (unifies every shop, board, pod & gate with the main Warp Gate!)
local LAUNCH_SLATE = Color3.fromRGB(48, 60, 88)
local LAUNCH_SUN = Color3.fromRGB(255, 212, 58)
local LAUNCH_CREAM = Color3.fromRGB(246, 248, 252)
local LAUNCH_SCREEN = Color3.fromRGB(28, 38, 62)

local function buildHazardStrip(parent: Instance, stripCF: CFrame, count: number, spacing: number, tileW: number, tileD: number)
	local half = (count - 1) * 0.5
	for i = 0, count - 1 do
		local x = (i - half) * spacing
		makePart(
			parent,
			"HazTile" .. i,
			Vector3.new(tileW, 0.14, tileD),
			stripCF * CFrame.new(x, 0, 0),
			if i % 2 == 0 then LAUNCH_SUN else LAUNCH_SLATE,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Block,
			false
		)
	end
end

local function buildLaunchBeacon(parent: Instance, cf: CFrame, accentCol: Color3, scale: number)
	makePart(parent, "BeaconBase", Vector3.new(0.55, 2.1, 2.1) * scale, cf * CFrame.new(0, 0.28 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	local dome = makeEllipsoid(parent, "BeaconDome", Vector3.new(1.5, 1.65, 1.5) * scale, cf * CFrame.new(0, 1.05 * scale, 0), accentCol, Enum.Material.Neon, false)
	dome.CastShadow = false
end

local function buildMiniTorpedoPost(parent: Instance, baseCF: CFrame, accentCol: Color3, scale: number)
	local mini = Instance.new("Model")
	mini.Name = "MiniTorpedo"
	mini.Parent = parent
	buildCartoonRocketTower(mini, CFrame.new(), accentCol)
	mini.WorldPivot = CFrame.new(0, 0, 0)
	pcall(function()
		mini:ScaleTo(scale)
	end)
	mini:PivotTo(baseCF)
end

-- Oversized Cartoon Boom Squad Grenade Monument (used on Rank Leaderboard!)
local function buildGiantGrenadePost(parent: Instance, baseCF: CFrame, accentCol: Color3, scale: number)
	local g = Instance.new("Model")
	g.Name = "GiantGrenadeMonument"
	g.Parent = parent
	local coreGlow = if accentCol.R > accentCol.B then Color3.fromRGB(255, 168, 52) else Color3.fromRGB(72, 238, 255)

	-- Stepped launch pedestal + cradle socket
	makePart(g, "GrBase", Vector3.new(4.8, 1.15, 4.8), CFrame.new(0, 0.58, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(g, "GrBaseTrim", Vector3.new(4.3, 0.34, 4.3), CFrame.new(0, 1.28, 0), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(g, "GrColumn", Vector3.new(2.2, 2.8, 2.2), CFrame.new(0, 2.55, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	local collarGlow = makePart(g, "GrGlowRing", Vector3.new(0.32, 3.2, 3.2), CFrame.new(0, 3.65, 0) * CFrame.Angles(0, 0, math.rad(90)), coreGlow, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	collarGlow.CastShadow = false

	-- Glossy oval segmented grenade body
	local bodyCenter = Vector3.new(0, 6.9, 0)
	local shell = makeEllipsoid(g, "GrBody", Vector3.new(4.6, 5.8, 4.6), CFrame.new(bodyCenter), accentCol, Enum.Material.SmoothPlastic, false)
	shell.CastShadow = true
	makePart(g, "GrBandMid", Vector3.new(0.62, 4.78, 4.78), CFrame.new(bodyCenter) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(g, "GrBandLo", Vector3.new(0.45, 4.15, 4.15), CFrame.new(bodyCenter + Vector3.new(0, -1.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(g, "GrBandHi", Vector3.new(0.45, 4.15, 4.15), CFrame.new(bodyCenter + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	-- Glowing equatorial indicator dots around the grenade band
	for di = 0, 5 do
		local ang = (di / 6) * math.pi * 2
		local dot = makeEllipsoid(g, "GrDot" .. di, Vector3.new(0.55, 0.55, 0.55), CFrame.new(bodyCenter + Vector3.new(math.cos(ang) * 2.38, 0, math.sin(ang) * 2.38)), coreGlow, Enum.Material.Neon, false)
		dot.CastShadow = false
	end

	-- Heavy armored fuse neck + safety lever spoon + big cartoon golden pull-pin ring!
	makePart(g, "GrNeck", Vector3.new(1.3, 1.9, 1.9), CFrame.new(0, 10.1, 0) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(g, "GrCap", Vector3.new(0.75, 2.35, 2.35), CFrame.new(0, 10.95, 0) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_CREAM, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	local fuseGlow = makeEllipsoid(g, "GrFuseTip", Vector3.new(1.05, 0.72, 1.05), CFrame.new(0, 11.45, 0), coreGlow, Enum.Material.Neon, false)
	fuseGlow.CastShadow = false
	-- Lever spoon curving along right side
	makePart(g, "GrSpoonTop", Vector3.new(1.4, 0.36, 0.75), CFrame.new(1.25, 10.85, 0) * CFrame.Angles(0, 0, math.rad(-20)), LAUNCH_CREAM, Enum.Material.Metal, Enum.PartType.Block, false)
	makePart(g, "GrSpoonArm", Vector3.new(0.36, 3.8, 0.72), CFrame.new(2.55, 8.75, 0) * CFrame.Angles(0, 0, math.rad(14)), LAUNCH_CREAM, Enum.Material.Metal, Enum.PartType.Block, false)
	-- Chunky golden pull-pin ring on opposite side
	makePart(g, "GrPinRod", Vector3.new(0.95, 0.24, 0.24), CFrame.new(-1.15, 10.45, 0), LAUNCH_SUN, Enum.Material.Metal, Enum.PartType.Block, false)
	makePart(g, "GrPinRing", Vector3.new(0.28, 1.85, 1.85), CFrame.new(-2.15, 10.25, 0) * CFrame.Angles(0, math.rad(90), 0), LAUNCH_SUN, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	makePart(g, "GrPinHole", Vector3.new(0.34, 1.05, 1.05), CFrame.new(-2.15, 10.25, 0) * CFrame.Angles(0, math.rad(90), 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)

	g.WorldPivot = CFrame.new(0, 0, 0)
	pcall(function()
		g:ScaleTo(scale)
	end)
	g:PivotTo(baseCF)
end

-- Oversized Cartoon Boom Squad Slugger Bat Monument (used on Champion Podium!)
local function buildGiantBatPost(parent: Instance, baseCF: CFrame, accentCol: Color3, scale: number, sideSign: number)
	local b = Instance.new("Model")
	b.Name = "GiantBatMonument"
	b.Parent = parent
	local coreGlow = if accentCol.R > accentCol.B then Color3.fromRGB(255, 168, 52) else Color3.fromRGB(72, 238, 255)

	-- Stepped launch pedestal + angled socket
	makePart(b, "BatBase", Vector3.new(4.6, 1.15, 4.6), CFrame.new(0, 0.58, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(b, "BatBaseTrim", Vector3.new(4.1, 0.34, 4.1), CFrame.new(0, 1.28, 0), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	local glowPad = makePart(b, "BatGlowPad", Vector3.new(0.28, 3.0, 3.0), CFrame.new(0, 1.56, 0) * CFrame.Angles(0, 0, math.rad(90)), coreGlow, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	glowPad.CastShadow = false

	-- Heroic slightly-tilted upright Slugger Bat!
	local batCF = CFrame.new(0, 1.75, 0) * CFrame.Angles(0, 0, math.rad(sideSign * -10))
	-- Pommel knob & striped grip handle
	makeEllipsoid(b, "BatKnob", Vector3.new(1.75, 0.9, 1.75), batCF * CFrame.new(0, 0.45, 0), LAUNCH_SUN, Enum.Material.SmoothPlastic, false)
	makePart(b, "BatGrip", Vector3.new(4.0, 1.15, 1.15), batCF * CFrame.new(0, 2.55, 0) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	for gi = 0, 2 do
		makePart(b, "BatTape" .. gi, Vector3.new(0.32, 1.26, 1.26), batCF * CFrame.new(0, 1.45 + gi * 1.05, 0) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	end
	-- Tapered neck transitioning into thick glossy power barrel!
	makeEllipsoid(b, "BatTaper", Vector3.new(2.2, 4.2, 2.2), batCF * CFrame.new(0, 5.4, 0), LAUNCH_CREAM, Enum.Material.SmoothPlastic, false)
	local barrel = makePart(b, "BatBarrel", Vector3.new(7.2, 2.85, 2.85), batCF * CFrame.new(0, 9.6, 0) * CFrame.Angles(0, 0, math.rad(90)), accentCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	barrel.CastShadow = true
	makePart(b, "BatStripe", Vector3.new(1.3, 2.98, 2.98), batCF * CFrame.new(0, 8.8, 0) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_CREAM, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(b, "BatBandSun", Vector3.new(0.65, 3.04, 3.04), batCF * CFrame.new(0, 11.4, 0) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	local neonBand = makePart(b, "BatNeonBand", Vector3.new(0.45, 3.12, 3.12), batCF * CFrame.new(0, 10.6, 0) * CFrame.Angles(0, 0, math.rad(90)), coreGlow, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	neonBand.CastShadow = false
	-- Smooth rounded barrel end dome + bright golden cap star dot!
	makeEllipsoid(b, "BatEndDome", Vector3.new(2.85, 2.2, 2.85), batCF * CFrame.new(0, 13.2, 0), accentCol, Enum.Material.SmoothPlastic, false)
	local endCap = makeEllipsoid(b, "BatEndCap", Vector3.new(1.2, 0.72, 1.2), batCF * CFrame.new(0, 14.25, 0), LAUNCH_SUN, Enum.Material.Neon, false)
	endCap.CastShadow = false

	b.WorldPivot = CFrame.new(0, 0, 0)
	pcall(function()
		b:ScaleTo(scale)
	end)
	b:PivotTo(baseCF)
end

-- Crisp console header plate mirroring the main Warp Gate's "BOOM SQUAD • PLAY" & SOLO/TEAM monitors!
local function buildLaunchHeaderPlate(parent: Instance, cf: CFrame, size: Vector3, text: string, accentCol: Color3)
	makePart(parent, "HPlateFrame", size + Vector3.new(0.5, 0.5, 0), cf, accentCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	local plate = makePart(parent, "HPlateScreen", size + Vector3.new(0, 0, 0.08), cf, LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.LightInfluence = 0.04
		sg.Parent = plate
		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = LAUNCH_SCREEN
		bg.BorderSizePixel = 0
		bg.Parent = sg
		UITheme.addCorner(bg, UDim.new(0, 10))
		UITheme.addStroke(bg, LAUNCH_SUN, 4, 0.06)
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(0.92, 0.84)
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Position = UDim2.fromScale(0.5, 0.5)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Display
		lbl.TextScaled = true
		lbl.TextColor3 = LAUNCH_SUN
		lbl.TextStrokeColor3 = Color3.fromRGB(16, 20, 34)
		lbl.TextStrokeTransparency = 0.05
		lbl.Text = text
		lbl.Parent = bg
	end
end

-- Playful Missile-Launch Arcade Mode Console Sign matching the Arena Warp Gate theme!
local function buildLaunchModeKiosk(parent: Instance, sCF: CFrame, id: string, title: string, badgeTag: string, modesLine: string, initialSub: string, accentCol: Color3): { TextLabel }
	local slate = Color3.fromRGB(48, 60, 88)
	local sun = Color3.fromRGB(255, 212, 58)
	local cream = Color3.fromRGB(246, 248, 252)

	-- Stepped launch console base with hazard tiles matching the main gate dais!
	makePart(parent, "KBase_" .. id, Vector3.new(9.6, 0.65, 3.0), sCF * CFrame.new(0, 0.32, 0), slate, Enum.Material.SmoothPlastic)
	makePart(parent, "KBaseRim_" .. id, Vector3.new(10.0, 0.2, 3.3), sCF * CFrame.new(0, 0.68, 0), accentCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	for i = -2, 2 do
		makePart(parent, "KHaz_" .. id .. i, Vector3.new(1.3, 0.14, 0.72), sCF * CFrame.new(i * 1.85, 0.70, 1.15), if i % 2 == 0 then sun else slate, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end

	-- Twin armored struts sitting strictly BELOW the screen so zero text is ever blocked!
	for _, s in { -1, 1 } do
		makePart(parent, "KStrut_" .. id .. s, Vector3.new(1.15, 2.55, 1.15), sCF * CFrame.new(s * 3.8, 1.92, -0.08), slate, Enum.Material.SmoothPlastic)
		makePart(parent, "KStrutRing_" .. id .. s, Vector3.new(1.38, 0.38, 1.38), sCF * CFrame.new(s * 3.8, 1.75, -0.08), sun, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end

	-- Beveled arcade monitor housing + glowing neon side bumper rails!
	makePart(parent, "KFrame_" .. id, Vector3.new(11.4, 5.1, 1.15), sCF * CFrame.new(0, 5.55, 0), accentCol, Enum.Material.SmoothPlastic)
	makePart(parent, "KTopVisor_" .. id, Vector3.new(12.0, 0.62, 1.48), sCF * CFrame.new(0, 8.22, 0.08), slate, Enum.Material.SmoothPlastic)
	makePart(parent, "KTopStripe_" .. id, Vector3.new(11.2, 0.28, 1.56), sCF * CFrame.new(0, 8.58, 0.08), sun, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(parent, "KBotLip_" .. id, Vector3.new(11.8, 0.45, 1.36), sCF * CFrame.new(0, 2.95, 0.04), slate, Enum.Material.SmoothPlastic)
	for _, s in { -1, 1 } do
		local rail = makePart(parent, "KRail_" .. id .. s, Vector3.new(0.32, 4.1, 0.36), sCF * CFrame.new(s * 5.75, 5.55, 0.42), accentCol, Enum.Material.Neon, Enum.PartType.Block, false)
		rail.CastShadow = false
		local dot = makeEllipsoid(parent, "KDot_" .. id .. s, Vector3.new(0.55, 0.55, 0.55), sCF * CFrame.new(s * 4.4, 8.78, 0.12), sun, Enum.Material.Neon, false)
		dot.CastShadow = false
	end

	-- Cute mini glowing torpedo-beacon dome topper tying it straight to the main Launch Gate!
	makePart(parent, "KBeaconBase_" .. id, Vector3.new(0.55, 2.1, 2.1), sCF * CFrame.new(0, 8.72, 0) * CFrame.Angles(0, 0, math.rad(90)), slate, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	local beacon = makeEllipsoid(parent, "KBeacon_" .. id, Vector3.new(1.5, 1.65, 1.5), sCF * CFrame.new(0, 9.5, 0), accentCol, Enum.Material.Neon, false)
	beacon.CastShadow = false

	-- Crisp dark-navy screen plate with bright playful GUI on both Front & Back faces
	local screen = makePart(parent, "KScreen_" .. id, Vector3.new(10.4, 4.3, 1.24), sCF * CFrame.new(0, 5.55, 0), slate, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	local subLabels: { TextLabel } = {}

	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 38
		sg.LightInfluence = 0.04
		sg.Parent = screen

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(28, 38, 62)
		bg.BorderSizePixel = 0
		bg.Parent = sg
		UITheme.addCorner(bg, UDim.new(0, 12))
		UITheme.addStroke(bg, accentCol, 5, 0.04)

		-- Colored top strip pill ("SOLO" / "TEAM")
		local pill = Instance.new("Frame")
		pill.AnchorPoint = Vector2.new(0.5, 0)
		pill.Position = UDim2.fromScale(0.5, 0.06)
		pill.Size = UDim2.fromScale(0.36, 0.19)
		pill.BackgroundColor3 = accentCol
		pill.BorderSizePixel = 0
		pill.Parent = bg
		UITheme.addCorner(pill, UDim.new(1, 0))

		local pillTxt = Instance.new("TextLabel")
		pillTxt.Size = UDim2.fromScale(1, 1)
		pillTxt.BackgroundTransparency = 1
		pillTxt.Font = UITheme.Fonts.Display
		pillTxt.TextScaled = true
		pillTxt.TextColor3 = cream
		pillTxt.TextStrokeColor3 = Color3.fromRGB(18, 24, 38)
		pillTxt.TextStrokeTransparency = 0.12
		pillTxt.Text = badgeTag
		pillTxt.Parent = pill

		-- Big bold Thai title ("แบบเดี่ยว" / "แบบกลุ่ม")
		local titleLbl = Instance.new("TextLabel")
		titleLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		titleLbl.Position = UDim2.fromScale(0.5, 0.44)
		titleLbl.Size = UDim2.fromScale(0.9, 0.34)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = UITheme.Fonts.Display
		titleLbl.TextScaled = true
		titleLbl.TextColor3 = sun
		titleLbl.TextStrokeColor3 = Color3.fromRGB(16, 20, 34)
		titleLbl.TextStrokeTransparency = 0.05
		titleLbl.Text = title
		titleLbl.Parent = bg

		-- Clean bottom live queue pill
		local qPill = Instance.new("Frame")
		qPill.AnchorPoint = Vector2.new(0.5, 1)
		qPill.Position = UDim2.fromScale(0.5, 0.93)
		qPill.Size = UDim2.fromScale(0.90, 0.28)
		qPill.BackgroundColor3 = Color3.fromRGB(40, 52, 82)
		qPill.BorderSizePixel = 0
		qPill.Parent = bg
		UITheme.addCorner(qPill, UDim.new(0, 10))
		UITheme.addStroke(qPill, sun, 2.5, 0.2)

		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.fromScale(0.94, 0.88)
		sub.AnchorPoint = Vector2.new(0.5, 0.5)
		sub.Position = UDim2.fromScale(0.5, 0.5)
		sub.BackgroundTransparency = 1
		sub.Font = UITheme.Fonts.Body
		sub.TextScaled = true
		sub.TextColor3 = cream
		sub.TextStrokeColor3 = Color3.fromRGB(14, 18, 28)
		sub.TextStrokeTransparency = 0.15
		sub.Text = initialSub
		sub.Parent = qPill
		table.insert(subLabels, sub)
	end

	return subLabels
end

local function buildMarketStall(parent: Instance, center: Vector3, yawDeg: number, zoneId: string, title: string, stripeA: Color3, stripeB: Color3, padColor: Color3)
	local isWeapon = (zoneId == "WeaponShop")
	local stall = Instance.new("Model")
	stall.Name = zoneId .. "Stall"
	stall.Parent = parent
	local baseCF = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local bodyCol = LAUNCH_SLATE
	local accentCol = if isWeapon then Color3.fromRGB(246, 98, 52) else Color3.fromRGB(58, 172, 252)
	local trimCol = LAUNCH_SUN
	local deckCol = if isWeapon then Color3.fromRGB(64, 74, 102) else Color3.fromRGB(68, 84, 118)
	local railGlow = if isWeapon then Color3.fromRGB(255, 168, 52) else Color3.fromRGB(72, 238, 255)
	local badgeText = if isWeapon then "Weapons Shop" else "BOOM • SKINS"

	-- Clear 3D grass generously around shop deck, side props & front Aura Ring apron
	paintFlatGroundOBB(baseCF * CFrame.new(if isWeapon then -2.0 else 0, 0, 2.8), if isWeapon then 21.5 else 18.5, 16.0)

	-- Stepped slate-navy launchpad deck matching the Arena Warp Gate + hazard tiles!
	makePart(stall, "Deck", Vector3.new(22.4, 0.72, 14.4), baseCF * CFrame.new(0, 0.36, 0), deckCol, Enum.Material.SmoothPlastic)
	makePart(stall, "DeckTrim", Vector3.new(23.0, 0.24, 15.0), baseCF * CFrame.new(0, 0.76, 0), accentCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	buildHazardStrip(stall, baseCF * CFrame.new(0, 0.80, 6.4), 7, 3.0, 1.9, 1.35)

	-- Armored Launch-Hangar walls matching the main gate's crisp cartoon palette!
	makePart(stall, "BackWall", Vector3.new(20.6, 10.6, 1.0), baseCF * CFrame.new(0, 6.0, -5.6), bodyCol, Enum.Material.SmoothPlastic)
	if not isWeapon then
		-- Bright cyan launch-bay showcase panel behind mannequins
		makePart(stall, "ShowcaseBackdrop", Vector3.new(18.6, 8.2, 0.28), baseCF * CFrame.new(0, 5.6, -5.0), Color3.fromRGB(196, 234, 255), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	else
		makePart(stall, "ArmoryBacking", Vector3.new(18.6, 8.2, 0.26), baseCF * CFrame.new(0, 5.6, -5.0), LAUNCH_SCREEN, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end
	for _, s in { -1, 1 } do
		makePart(stall, "SideWall" .. s, Vector3.new(1.1, 10.6, 11.4), baseCF * CFrame.new(s * 9.8, 6.0, -0.2), bodyCol, Enum.Material.SmoothPlastic)
		makePart(stall, "CornerPillar" .. s, Vector3.new(1.5, 10.8, 1.6), baseCF * CFrame.new(s * 9.9, 6.0, 5.1), accentCol, Enum.Material.SmoothPlastic)
		makePart(stall, "PillarBand" .. s, Vector3.new(1.75, 0.8, 1.85), baseCF * CFrame.new(s * 9.9, 8.6, 5.1), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(stall, "SideAccent" .. s, Vector3.new(1.22, 1.0, 10.6), baseCF * CFrame.new(s * 9.8, 9.6, -0.2), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		-- Glowing vertical neon side bumper rails matching the SOLO/TEAM consoles!
		local rail = makePart(stall, "FrontRail" .. s, Vector3.new(0.36, 7.2, 0.36), baseCF * CFrame.new(s * 10.65, 5.1, 5.25), railGlow, Enum.Material.Neon, Enum.PartType.Block, false)
		rail.CastShadow = false
	end

	-- Launch-Hangar visor roof + yellow hazard lip + matching console header plate!
	makePart(stall, "RoofBox", Vector3.new(22.6, 2.8, 13.2), baseCF * CFrame.new(0, 12.6, -0.2), accentCol, Enum.Material.SmoothPlastic)
	makePart(stall, "RoofBot", Vector3.new(23.2, 0.65, 13.8), baseCF * CFrame.new(0, 11.0, -0.2), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(stall, "RoofCap", Vector3.new(23.4, 0.68, 14.0), baseCF * CFrame.new(0, 14.1, -0.2), trimCol, Enum.Material.SmoothPlastic)
	buildLaunchHeaderPlate(stall, baseCF * CFrame.new(0, 12.6, 6.55), Vector3.new(13.2, 2.15, 0.45), badgeText, accentCol)

	local stripes = 7
	local totalW = 22.0
	local sW = totalW / stripes
	for i = 0, stripes - 1 do
		local xOff = -totalW * 0.5 + (i + 0.5) * sW
		makePart(stall, "Awning" .. i, Vector3.new(sW + 0.04, 0.52, 5.8), baseCF * CFrame.new(xOff, 10.1, 6.6) * CFrame.Angles(math.rad(-20), 0, 0), if i % 2 == 0 then stripeA else stripeB, Enum.Material.SmoothPlastic)
	end

	-- Playful glowing string-bulb row tucked cleanly under the awning!
	buildStringBulbRow(stall, baseCF, 19.6, 8.8, 8.9, LAUNCH_SUN, railGlow)

	-- Twin launch beacons flanking the center rooftop mascot!
	for _, s in { -1, 1 } do
		buildLaunchBeacon(stall, baseCF * CFrame.new(s * 8.4, 14.4, 2.2), if isWeapon then railGlow else Color3.fromRGB(255, 142, 196), 0.78)
	end
	if isWeapon then
		buildCartoonBombTopper(stall, baseCF * CFrame.new(0, 14.3, 0.4), 0.96)
	else
		local gem = makePart(stall, "BoutiqueGem", Vector3.new(3.0, 3.0, 3.0), baseCF * CFrame.new(0, 16.5, 0.2) * CFrame.Angles(math.rad(35), math.rad(45), math.rad(25)), Color3.fromRGB(255, 148, 196), Enum.Material.Neon, Enum.PartType.Block, false)
		gem.CastShadow = false
	end

	-- Clean floating simulator title right above the roof mascot
	makeFloatingTitle(stall, (baseCF * CFrame.new(0, 22.2, 1.5)).Position, title, Color3.fromRGB(255, 228, 62), 16.5, 4.4)

	-- Glowing circular Aura Ring & ProximityPrompt [E] right in front of the shop!
	local pad = buildAuraPad(stall, zoneId .. "Pad", baseCF * CFrame.new(0, 0.08, 11.4), 4.2, padColor)
	zonePads[zoneId] = pad

	local anchor = makePart(stall, zoneId .. "PromptAnchor", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.2, 11.4), padColor, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	attachZonePrompt(anchor, zoneId, title, "กด [E] เพื่อเปิด")
	return stall, baseCF
end

local function populateWeaponStall(stall: Model, baseCF: CFrame)
	-- Bright orange-yellow serving counter + cheerful shopkeeper wearing Boom helmet!
	makePart(stall, "Counter", Vector3.new(9.2, 3.2, 2.9), baseCF * CFrame.new(4.2, 2.35, 3.2), Color3.fromRGB(255, 152, 42), Enum.Material.SmoothPlastic)
	makePart(stall, "CounterStripe", Vector3.new(9.35, 0.55, 3.05), baseCF * CFrame.new(4.2, 1.45, 3.2), Color3.fromRGB(48, 56, 72), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(stall, "CounterTop", Vector3.new(9.8, 0.45, 3.4), baseCF * CFrame.new(4.2, 4.05, 3.2), Color3.fromRGB(246, 248, 252), Enum.Material.SmoothPlastic)
	buildBlockyFigure(stall, baseCF * CFrame.new(3.2, 0.75, 0.0), Color3.fromRGB(242, 108, 48), Color3.fromRGB(54, 64, 86), Color3.fromRGB(252, 214, 138), true, "knight")
	-- Cute cash register + gold coins
	makePart(stall, "RegBase", Vector3.new(1.8, 1.0, 1.4), baseCF * CFrame.new(6.8, 4.72, 3.2), Color3.fromRGB(62, 168, 248), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(stall, "RegTop", Vector3.new(1.4, 0.9, 0.8), baseCF * CFrame.new(6.8, 5.42, 2.9), Color3.fromRGB(255, 228, 72), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	for i = 0, 2 do
		makePart(stall, "Coin" .. i, Vector3.new(0.28, 0.85, 0.85), baseCF * CFrame.new(1.8 + i * 0.9, 4.4, 3.5) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 214, 52), Enum.Material.Neon, Enum.PartType.Cylinder, false)
	end

	-- Pegboard rack holding glowing Boom Squad weapons!
	makePart(stall, "PegBoard", Vector3.new(11.0, 5.8, 0.35), baseCF * CFrame.new(-3.2, 6.2, -4.8), Color3.fromRGB(44, 52, 68), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(stall, "PegTrim", Vector3.new(11.5, 0.32, 0.42), baseCF * CFrame.new(-3.2, 9.15, -4.8), Color3.fromRGB(255, 198, 48), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(stall, "WallBazooka1", Vector3.new(5.6, 1.1, 1.1), baseCF * CFrame.new(-4.0, 7.6, -4.3), Color3.fromRGB(92, 168, 68), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(stall, "WallBazookaTip", Vector3.new(1.1, 0.9, 0.9), baseCF * CFrame.new(-1.0, 7.6, -4.3), Color3.fromRGB(255, 92, 48), Enum.Material.Neon, Enum.PartType.Ball, false)
	makePart(stall, "WallNeonRocket", Vector3.new(5.2, 0.95, 0.95), baseCF * CFrame.new(3.8, 7.4, -4.3), Color3.fromRGB(72, 228, 255), Enum.Material.Neon, Enum.PartType.Cylinder, false)
	makePart(stall, "WallGrenade1", Vector3.new(1.7, 1.9, 1.7), baseCF * CFrame.new(-5.8, 4.9, -4.2), Color3.fromRGB(196, 112, 255), Enum.Material.Neon, Enum.PartType.Ball, false)
	makePart(stall, "WallGrenade2", Vector3.new(1.7, 1.9, 1.7), baseCF * CFrame.new(-2.8, 4.9, -4.2), Color3.fromRGB(255, 152, 48), Enum.Material.Neon, Enum.PartType.Ball, false)

	-- Exterior weapon rack + ammo crates + hazard drum barrel!
	makePart(stall, "RackBar", Vector3.new(4.8, 0.38, 0.38), baseCF * CFrame.new(-11.4, 3.0, 5.6) * CFrame.Angles(0, math.rad(-32), 0), Color3.fromRGB(255, 168, 42), Enum.Material.SmoothPlastic)
	makePart(stall, "RackLegL", Vector3.new(0.45, 4.2, 0.45), baseCF * CFrame.new(-13.1, 2.1, 4.5), Color3.fromRGB(52, 62, 82), Enum.Material.SmoothPlastic)
	makePart(stall, "RackLegR", Vector3.new(0.45, 4.2, 0.45), baseCF * CFrame.new(-9.7, 2.1, 6.7), Color3.fromRGB(52, 62, 82), Enum.Material.SmoothPlastic)
	makePart(stall, "RackBatCyan", Vector3.new(4.8, 0.72, 0.72), baseCF * CFrame.new(-12.3, 3.0, 5.1) * CFrame.Angles(0, 0, math.rad(78)), Color3.fromRGB(78, 232, 255), Enum.Material.Neon, Enum.PartType.Cylinder, false)
	makePart(stall, "RackBatFire", Vector3.new(4.8, 0.72, 0.72), baseCF * CFrame.new(-11.3, 3.0, 5.7) * CFrame.Angles(0, 0, math.rad(82)), Color3.fromRGB(255, 128, 42), Enum.Material.Neon, Enum.PartType.Cylinder, false)
	makePart(stall, "RackBatGold", Vector3.new(4.8, 0.72, 0.72), baseCF * CFrame.new(-10.3, 3.0, 6.3) * CFrame.Angles(0, 0, math.rad(76)), Color3.fromRGB(255, 224, 58), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)

	buildWoodenCrate(stall, baseCF * CFrame.new(-13.4, 1.35, -0.5) * CFrame.Angles(0, math.rad(14), 0), 2.7)
	buildWoodenCrate(stall, baseCF * CFrame.new(-13.6, 3.6, -0.5) * CFrame.Angles(0, math.rad(-8), 0), 2.1)
	buildBarrel(stall, (baseCF * CFrame.new(-14.8, 0, 2.4)).Position, 1.0)
end

local function populateSkinStall(stall: Model, baseCF: CFrame)
	-- 4 Stepped cheerful pastel display cubes with colorful blocky mannequins!
	local outfits = {
		{ X = -6.4, Z = 1.8, Ped = Color3.fromRGB(255, 212, 118), Shirt = Color3.fromRGB(246, 198, 56), Pants = Color3.fromRGB(168, 122, 42), Skin = Color3.fromRGB(252, 246, 236), Hat = "knight" },
		{ X = -2.1, Z = 2.8, Ped = Color3.fromRGB(214, 192, 255), Shirt = Color3.fromRGB(142, 86, 232), Pants = Color3.fromRGB(78, 48, 142), Skin = Color3.fromRGB(252, 246, 236), Hat = "wizard" },
		{ X = 2.1, Z = 1.8, Ped = Color3.fromRGB(178, 234, 255), Shirt = Color3.fromRGB(62, 168, 248), Pants = Color3.fromRGB(48, 82, 134), Skin = Color3.fromRGB(252, 246, 236), Hat = nil },
		{ X = 6.4, Z = 2.8, Ped = Color3.fromRGB(255, 192, 212), Shirt = Color3.fromRGB(244, 92, 112), Pants = Color3.fromRGB(78, 42, 54), Skin = Color3.fromRGB(252, 246, 236), Hat = "crown" },
	}
	for i, o in outfits do
		makePart(stall, "Ped" .. i, Vector3.new(3.0, 1.15, 3.0), baseCF * CFrame.new(o.X, 1.32, o.Z), o.Ped, Enum.Material.SmoothPlastic)
		makePart(stall, "PedTop" .. i, Vector3.new(3.25, 0.24, 3.25), baseCF * CFrame.new(o.X, 1.98, o.Z), Color3.fromRGB(252, 254, 255), Enum.Material.SmoothPlastic)
		buildBlockyFigure(stall, baseCF * CFrame.new(o.X, 2.1, o.Z), o.Shirt, o.Pants, o.Skin, true, o.Hat)
	end
end

-- ==========================================================
-- Pastel Cartoon Styling Pod / Photobooth VIP Changing Room
-- ==========================================================
local function buildChangingRoom(parent: Instance, center: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = "WardrobeCabin"
	m.Parent = parent
	local baseCF = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local podPurple = Color3.fromRGB(168, 118, 248)
	local podMint = Color3.fromRGB(72, 224, 212)
	local podCream = LAUNCH_CREAM

	-- Clear 3D grass generously around ENLARGED Wardrobe pod, welcome mat, mirror & Aura Ring
	paintFlatGroundOBB(baseCF * CFrame.new(1.5, 0, 3.8), 21.0, 20.0)

	-- Stepped slate-navy launchpad pod deck matching the main Warp Gate + hazard tiles!
	makePart(m, "Floor", Vector3.new(13.8, 0.72, 10.6), baseCF * CFrame.new(0, 0.36, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(m, "FloorRim", Vector3.new(14.3, 0.24, 11.1), baseCF * CFrame.new(0, 0.76, 0), podPurple, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	buildHazardStrip(m, baseCF * CFrame.new(0, 0.80, 4.75), 5, 2.5, 1.5, 1.0)

	makePart(m, "BackWall", Vector3.new(12.2, 10.0, 0.9), baseCF * CFrame.new(0, 5.75, -4.4), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(m, "BackAccent", Vector3.new(10.6, 8.2, 0.25), baseCF * CFrame.new(0, 5.75, -3.88), podCream, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	for _, s in { -1, 1 } do
		makePart(m, "Wall" .. s, Vector3.new(0.95, 10.0, 9.0), baseCF * CFrame.new(s * 5.8, 5.75, -0.2), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
		makePart(m, "DoorFrame" .. s, Vector3.new(1.6, 9.9, 1.45), baseCF * CFrame.new(s * 5.6, 5.7, 4.4), podPurple, Enum.Material.SmoothPlastic)
		makePart(m, "DoorCollar" .. s, Vector3.new(1.85, 0.75, 1.7), baseCF * CFrame.new(s * 5.6, 8.2, 4.4), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		-- Glowing cyan-mint vertical bumper rail matching the SOLO/TEAM consoles!
		local strip = makePart(m, "GlowStrip" .. s, Vector3.new(0.32, 7.2, 0.32), baseCF * CFrame.new(s * 6.55, 5.2, 4.75), podMint, Enum.Material.Neon, Enum.PartType.Block, false)
		strip.CastShadow = false
	end

	-- Armored visor roof cap + yellow trim + console header plate + beacon dome!
	makePart(m, "RoofBase", Vector3.new(14.0, 2.3, 11.4), baseCF * CFrame.new(0, 11.9, 0.0), podPurple, Enum.Material.SmoothPlastic)
	makePart(m, "RoofBot", Vector3.new(14.6, 0.58, 12.0), baseCF * CFrame.new(0, 10.6, 0.0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(m, "RoofCap", Vector3.new(14.6, 0.62, 12.0), baseCF * CFrame.new(0, 13.2, 0.0), LAUNCH_SUN, Enum.Material.SmoothPlastic)
	buildLaunchHeaderPlate(m, baseCF * CFrame.new(0, 11.9, 5.8), Vector3.new(9.8, 1.85, 0.42), "ห้องแต่งตัว", podMint)
	buildLaunchBeacon(m, baseCF * CFrame.new(0, 13.5, 0.4), podMint, 0.96)
	buildStringBulbRow(m, baseCF, 10.8, 10.0, 5.5, LAUNCH_SUN, podMint)

	-- Cheerful pastel striped welcome mat out front
	local matCols = { Color3.fromRGB(255, 184, 214), Color3.fromRGB(250, 248, 255), Color3.fromRGB(142, 234, 220), Color3.fromRGB(250, 248, 255), Color3.fromRGB(214, 186, 255) }
	for i, c in matCols do
		makePart(m, "Mat" .. i, Vector3.new(6.8, 0.12, 1.25), baseCF * CFrame.new(0, 0.08, 5.8 + (i - 1) * 1.25), c, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end

	-- Cute stool + Hollywood-bulb standing mirror outside right!
	makePart(m, "VanityStool", Vector3.new(1.8, 1.5, 1.8), baseCF * CFrame.new(-3.0, 1.5, -1.2), Color3.fromRGB(255, 152, 198), Enum.Material.SmoothPlastic)
	local mirrorCF = baseCF * CFrame.new(8.6, 4.6, 3.4) * CFrame.Angles(math.rad(-8), math.rad(-26), 0)
	makePart(m, "MirrorFrame", Vector3.new(4.2, 8.0, 0.55), mirrorCF, podCream, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(m, "MirrorGlass", Vector3.new(3.2, 7.0, 0.25), mirrorCF * CFrame.new(0, 0, 0.2), Color3.fromRGB(196, 236, 255), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	for _, bx in { -1.85, 1.85 } do
		for _, by in { -2.8, 0, 2.8 } do
			makeEllipsoid(m, "MBulb", Vector3.new(0.45, 0.45, 0.45), mirrorCF * CFrame.new(bx, by, 0.34), Color3.fromRGB(255, 246, 178), Enum.Material.Neon, false)
		end
	end

	makeFloatingTitle(m, (baseCF * CFrame.new(0, 18.0, 1.2)).Position, "ห้องแต่งตัว VIP", Color3.fromRGB(255, 228, 62), 16.5, 4.4)

	local pad = buildAuraPad(m, "WardrobePad", baseCF * CFrame.new(0, 0.08, 9.2), 3.8, Color3.fromRGB(196, 124, 255))
	zonePads.Wardrobe = pad

	local anchor = makePart(m, "WardrobePrompt", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.2, 9.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	attachZonePrompt(anchor, "Wardrobe", "ห้องแต่งตัว VIP", "กด [E] เพื่อแต่งตัว")

	-- Scale VIP Wardrobe ~35% larger and seat flush onto the meadow!
	pcall(function()
		m:ScaleTo(1.35)
	end)
	local minB = getModelWorldBounds(m)
	local dy = center.Y - minB.Y
	if math.abs(dy) > 0.01 then
		m:PivotTo(m:GetPivot() + Vector3.new(0, dy, 0))
	end
	paintFlatGroundCircle(pad.Position, 9.0)
end

-- ==========================================================
-- Cartoon Rocket-Launch Arena Portal Gate (BOOM SQUAD • PLAY)
-- ==========================================================
local function buildArenaWarpGate(parent: Instance, center: Vector3)
	local gate = Instance.new("Model")
	gate.Name = "ArenaWarpGate"
	gate.Parent = parent

	local slate = Color3.fromRGB(52, 64, 92)
	local sky = Color3.fromRGB(58, 172, 252)
	local coral = Color3.fromRGB(246, 92, 78)
	local sun = Color3.fromRGB(255, 212, 58)

	-- Clear 3D grass generously around BIGGER Warp Gate launchpad, torpedo towers & mode console aprons!
	paintFlatGroundOBB(CFrame.new(center + Vector3.new(0, 0, 1.5)), 31.5, 16.5)
	paintFlatGroundOBB(CFrame.new(center + Vector3.new(-24.0, 0, 10.4)) * CFrame.Angles(0, math.rad(12), 0), 11.5, 9.0)
	paintFlatGroundOBB(CFrame.new(center + Vector3.new(24.0, 0, 10.4)) * CFrame.Angles(0, math.rad(-12), 0), 11.5, 9.0)

	-- Stepped arcade launchpad deck with bold yellow/slate hazard accent strips!
	makePart(gate, "DaisLower", Vector3.new(34, 0.65, 16), CFrame.new(center + Vector3.new(0, 0.32, -1.0)), slate, Enum.Material.SmoothPlastic)
	makePart(gate, "DaisUpper", Vector3.new(28, 0.58, 12), CFrame.new(center + Vector3.new(0, 0.92, -1.8)), Color3.fromRGB(246, 248, 252), Enum.Material.SmoothPlastic)
	for i = -3, 3 do
		makePart(gate, "Haz" .. i, Vector3.new(2.2, 0.14, 1.8), CFrame.new(center + Vector3.new(i * 4.2, 0.70, 5.8)), if i % 2 == 0 then sun else slate, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end

	-- Flanking chunky Cartoon Mini-Rocket Towers!
	for _, s in { -1, 1 } do
		buildCartoonRocketTower(gate, CFrame.new(center + Vector3.new(s * 14.8, 0, -2.0)), if s == -1 then sky else coral)
		-- Curved-feel bright gantry struts linking rocket towers to top launch arch
		makePart(gate, "Strut" .. s, Vector3.new(2.6, 17.6, 3.2), CFrame.new(center + Vector3.new(s * 10.6, 9.8, -3.2)), sky, Enum.Material.SmoothPlastic)
		makePart(gate, "StrutTrim" .. s, Vector3.new(3.0, 1.1, 3.6), CFrame.new(center + Vector3.new(s * 10.6, 14.6, -3.2)), sun, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end

	-- Chunky bright sky-blue & yellow top gantry beam + cute bomb emblem!
	makePart(gate, "HeaderBeam", Vector3.new(26.8, 5.2, 4.4), CFrame.new(center + Vector3.new(0, 19.6, -3.0)), sky, Enum.Material.SmoothPlastic)
	makePart(gate, "HeaderStripe", Vector3.new(27.8, 0.85, 4.9), CFrame.new(center + Vector3.new(0, 22.3, -3.0)), sun, Enum.Material.SmoothPlastic)
	makePart(gate, "HeaderBot", Vector3.new(27.4, 0.7, 4.7), CFrame.new(center + Vector3.new(0, 16.9, -3.0)), slate, Enum.Material.SmoothPlastic)
	buildRoyalSign(gate, CFrame.new(center + Vector3.new(0, 19.6, -0.5)), Vector3.new(21.4, 3.6, 0.6), "BOOM SQUAD • PLAY", nil, sun)
	buildCartoonBombTopper(gate, CFrame.new(center + Vector3.new(0, 22.6, -3.0)), 0.92)
	makeFloatingTitle(gate, center + Vector3.new(0, 31.4, -1.6), "เข้าสนามรบ • PLAY", Color3.fromRGB(255, 228, 62), 22, 5.2)

	-- Rectangular doorway portal backdrop + keep ALL smooth 3D fantasy vortex Beams, pearls & particles inside!
	local pCenter = center + Vector3.new(0, 9.0, -3.2)
	local pCenterCF = CFrame.new(pCenter)

	-- 1) Rectangular deep midnight-indigo doorway backdrop (fills frame edge-to-edge!)
	local deepBack = makePart(gate, "PortalDeepBack", Vector3.new(18.6, 15.8, 0.35), CFrame.new(center + Vector3.new(0, 9.0, -3.75)), Color3.fromRGB(10, 22, 78), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 0.04)
	deepBack.CastShadow = false

	-- 2) Rectangular translucent ocean-blue energy curtain (lets curved Beams & stardust shine through!)
	local innerLens = makePart(gate, "PortalGlow", Vector3.new(18.6, 15.8, 0.45), pCenterCF, Color3.fromRGB(32, 148, 255), Enum.Material.Neon, Enum.PartType.Block, false, 0.56)
	innerLens.CastShadow = false

	local portalFXFolder = Instance.new("Folder")
	portalFXFolder.Name = "FantasyPortalFX"
	portalFXFolder.Parent = gate

	-- 4) Six silky-smooth CURVED 3D glowing Beam ribbons spiraling inward (zero sharp edges!)
	local ribbonModel = Instance.new("Model")
	ribbonModel.Name = "PortalRibbons"
	ribbonModel:SetAttribute("CX", pCenter.X)
	ribbonModel:SetAttribute("CY", pCenter.Y)
	ribbonModel:SetAttribute("CZ", pCenter.Z + 0.15)
	ribbonModel:SetAttribute("SpinSpeed", 0.68)
	ribbonModel.Parent = portalFXFolder

	local rHost = makePart(ribbonModel, "RibbonHost", Vector3.new(0.4, 0.4, 0.4), CFrame.new(pCenter.X, pCenter.Y, pCenter.Z + 0.15), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	rHost.CanQuery = false
	rHost.CastShadow = false

	local ribbonCols = {
		{ Color3.fromRGB(72, 238, 255), Color3.fromRGB(168, 112, 255) },
		{ Color3.fromRGB(118, 252, 224), Color3.fromRGB(52, 168, 255) },
		{ Color3.fromRGB(255, 226, 118), Color3.fromRGB(196, 118, 255) },
	}
	for ri = 0, 5 do
		local ang = (ri / 6) * math.pi * 2
		local nextAng = ang + math.pi * 0.62
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(math.cos(ang) * 7.2, math.sin(ang) * 6.2, -0.35)
		a0.Parent = rHost

		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(math.cos(nextAng) * 1.9, math.sin(nextAng) * 1.7, 0.65)
		a1.Parent = rHost

		local colPair = ribbonCols[(ri % #ribbonCols) + 1]
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Segments = 24
		beam.CurveSize0 = 4.6
		beam.CurveSize1 = -3.2
		beam.Width0 = 0.25
		beam.Width1 = 1.65
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		beam.TextureSpeed = 1.8 + (ri % 3) * 0.45
		beam.TextureLength = 2.0
		beam.Color = ColorSequence.new(colPair[1], colPair[2])
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.95),
			NumberSequenceKeypoint.new(0.25, 0.12),
			NumberSequenceKeypoint.new(0.75, 0.18),
			NumberSequenceKeypoint.new(1, 0.92),
		})
		beam.Parent = rHost
	end
	ribbonModel.WorldPivot = rHost.CFrame

	local portalLight = Instance.new("PointLight")
	portalLight.Color = Color3.fromRGB(88, 212, 255)
	portalLight.Brightness = 2.0
	portalLight.Range = 24
	portalLight.Parent = innerLens

	-- Layer A: Cosmic cyan -> violet -> golden starlight sparkles drifting outward!
	local swirl = Instance.new("ParticleEmitter")
	swirl.Name = "CosmicSparkles"
	swirl.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	swirl.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(132, 246, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(196, 132, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 232, 132)),
	})
	swirl.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.28, 0.72),
		NumberSequenceKeypoint.new(0.8, 0.34),
		NumberSequenceKeypoint.new(1, 0),
	})
	swirl.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.08),
		NumberSequenceKeypoint.new(0.85, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	swirl.LightEmission = 1
	swirl.Rate = 34
	swirl.Lifetime = NumberRange.new(1.5, 2.6)
	swirl.Speed = NumberRange.new(1.4, 3.6)
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.Parent = innerLens

	-- Layer B: Soft ethereal blue-violet portal mist swirling gently inside the arch!
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "PortalMist"
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(58, 212, 255)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(142, 102, 248)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(32, 108, 232)),
	})
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.8),
		NumberSequenceKeypoint.new(0.5, 4.2),
		NumberSequenceKeypoint.new(1, 5.6),
	})
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.LightEmission = 0.85
	mist.Rate = 10
	mist.Lifetime = NumberRange.new(1.8, 2.8)
	mist.Speed = NumberRange.new(0.8, 2.0)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.Parent = innerLens

	-- Flanking Missile-Launch Arcade Mode Consoles matching the main portal's exact palette & style!
	local modeSpecs = {
		{ Id = "solo", ZoneId = "PlaySolo", SignOff = Vector3.new(-20.4, 0, 8.8), SignYaw = 12, Color = Color3.fromRGB(68, 178, 255), Tag = "SOLO", Title = "แบบเดี่ยว", Sub = "2/4/8 • ในคิว 0 คน" },
		{ Id = "team", ZoneId = "PlayTeam", SignOff = Vector3.new(20.4, 0, 8.8), SignYaw = -12, Color = Color3.fromRGB(255, 128, 48), Tag = "TEAM", Title = "แบบกลุ่ม", Sub = "2v2/3v3/4v4 • ในคิว 0 คน" },
	}
	for _, spec in modeSpecs do
		local sCF = CFrame.new(center + spec.SignOff) * CFrame.Angles(0, math.rad(spec.SignYaw), 0)
		local subLabels = buildLaunchModeKiosk(gate, sCF, spec.Id, spec.Title, spec.Tag, spec.Sub, spec.Sub, spec.Color)
		queueLabels[spec.Id] = subLabels

		local pad = buildAuraPad(gate, "ModePad_" .. spec.Id, sCF * CFrame.new(0, 0.08, 4.8), 4.0, spec.Color)
		zonePads["Mode_" .. spec.Id] = pad

		local anchor = makePart(gate, "ModePrompt_" .. spec.Id, Vector3.new(1, 1, 1), sCF * CFrame.new(0, 3.2, 4.8), spec.Color, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
		attachZonePrompt(anchor, spec.ZoneId, spec.Title, "เลือกขนาดห้อง")
	end

	-- Make the main Arena Warp Gate ~18% grander while keeping base seated flush on the meadow!
	pcall(function()
		gate:ScaleTo(1.18)
	end)
	local minB = getModelWorldBounds(gate)
	local dy = center.Y - minB.Y
	if math.abs(dy) > 0.01 then
		gate:PivotTo(gate:GetPivot() + Vector3.new(0, dy, 0))
	end
	-- Keep spinning Beam ribbon pivot synced dead-center AND clear grass under the scaled Aura Rings!
	local scaledRibbon = portalFXFolder:FindFirstChild("PortalRibbons")
	local scaledHost = scaledRibbon and scaledRibbon:FindFirstChild("RibbonHost") :: BasePart?
	if scaledRibbon and scaledHost then
		scaledRibbon:SetAttribute("CX", scaledHost.Position.X)
		scaledRibbon:SetAttribute("CY", scaledHost.Position.Y)
		scaledRibbon:SetAttribute("CZ", scaledHost.Position.Z)
		scaledRibbon.WorldPivot = scaledHost.CFrame
	end
	for _, id in { "solo", "team" } do
		local p = zonePads["Mode_" .. id]
		if p then
			paintFlatGroundCircle(p.Position, 8.5)
		end
	end
end

-- ==========================================================
-- Emerald Practice Solo Warp Gate (Right beside Main Warp Gate!)
-- ==========================================================
local function buildPracticeWarpGate(parent: Instance, center: Vector3, yawDeg: number)
	local gate = Instance.new("Model")
	gate.Name = "PracticeWarpGate"
	gate.Parent = parent
	local baseCF = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local slate = Color3.fromRGB(46, 62, 74)
	local mint = Color3.fromRGB(48, 214, 152)
	local lime = Color3.fromRGB(168, 252, 118)
	local sun = Color3.fromRGB(255, 224, 72)

	-- Clear 3D grass generously around Practice gate, deck & front Aura Ring
	paintFlatGroundOBB(baseCF * CFrame.new(0, 0, 2.8), 16.0, 14.5)

	-- Clean compact torpedo-launch arcade deck matching the main Arena Warp Gate!
	makePart(gate, "PracDeck", Vector3.new(18.6, 0.65, 10.6), baseCF * CFrame.new(0, 0.32, 0), slate, Enum.Material.SmoothPlastic)
	makePart(gate, "PracTrim", Vector3.new(19.2, 0.24, 11.2), baseCF * CFrame.new(0, 0.68, 0), mint, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	buildHazardStrip(gate, baseCF * CFrame.new(0, 0.72, 4.4), 5, 3.2, 1.8, 1.2)

	-- Flanking mini emerald Torpedo Towers + gantry struts mirroring the main portal!
	for _, s in { -1, 1 } do
		buildMiniTorpedoPost(gate, baseCF * CFrame.new(s * 10.6, 0, -1.2), if s == -1 then mint else Color3.fromRGB(138, 232, 82), 0.76)
		makePart(gate, "PPost" .. s, Vector3.new(2.0, 13.6, 2.4), baseCF * CFrame.new(s * 6.8, 7.4, -1.2), mint, Enum.Material.SmoothPlastic)
		makePart(gate, "PCollar" .. s, Vector3.new(2.35, 0.9, 2.75), baseCF * CFrame.new(s * 6.8, 10.8, -1.2), sun, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		local rail = makePart(gate, "PRail" .. s, Vector3.new(0.32, 10.2, 0.32), baseCF * CFrame.new(s * 8.0, 6.8, -0.2), lime, Enum.Material.Neon, Enum.PartType.Block, false)
		rail.CastShadow = false
	end
	makePart(gate, "PHeader", Vector3.new(17.8, 3.8, 3.2), baseCF * CFrame.new(0, 14.8, -1.2), mint, Enum.Material.SmoothPlastic)
	makePart(gate, "PHeaderBot", Vector3.new(18.4, 0.58, 3.6), baseCF * CFrame.new(0, 12.8, -1.2), slate, Enum.Material.SmoothPlastic)
	makePart(gate, "PHeaderTop", Vector3.new(18.6, 0.62, 3.6), baseCF * CFrame.new(0, 16.9, -1.2), sun, Enum.Material.SmoothPlastic)
	buildLaunchHeaderPlate(gate, baseCF * CFrame.new(0, 14.8, 0.55), Vector3.new(13.6, 2.55, 0.45), "ฝึกซ้อม • SOLO", mint)
	buildLaunchBeacon(gate, baseCF * CFrame.new(0, 17.2, -1.2), lime, 0.92)

	-- Rectangular deep emerald-teal doorway + translucent mint glow + 4 curved green-gold Beam spirals!
	local pCF = baseCF * CFrame.new(0, 6.9, -1.2)
	makePart(gate, "PracDeepBack", Vector3.new(11.6, 11.8, 0.35), baseCF * CFrame.new(0, 6.9, -1.55), Color3.fromRGB(10, 56, 46), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 0.04)
	local pGlow = makePart(gate, "PracGlow", Vector3.new(11.6, 11.8, 0.45), pCF, Color3.fromRGB(48, 224, 152), Enum.Material.Neon, Enum.PartType.Block, false, 0.52)
	pGlow.CastShadow = false

	local rHost = makePart(gate, "PracRibbonHost", Vector3.new(0.4, 0.4, 0.4), pCF * CFrame.new(0, 0, 0.25), mint, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	rHost.CanQuery = false
	for ri = 0, 3 do
		local ang = (ri / 4) * math.pi * 2
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(math.cos(ang) * 4.8, math.sin(ang) * 4.8, -0.2)
		a0.Parent = rHost
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(math.cos(ang + math.pi * 0.65) * 1.2, math.sin(ang + math.pi * 0.65) * 1.2, 0.5)
		a1.Parent = rHost
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Segments = 20
		beam.CurveSize0 = 3.2
		beam.CurveSize1 = -2.4
		beam.Width0 = 0.2
		beam.Width1 = 1.25
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		beam.TextureSpeed = 2.0
		beam.Color = ColorSequence.new(lime, mint)
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.95), NumberSequenceKeypoint.new(0.3, 0.15), NumberSequenceKeypoint.new(0.8, 0.2), NumberSequenceKeypoint.new(1, 0.92) })
		beam.Parent = rHost
	end

	local em = Instance.new("ParticleEmitter")
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new(lime, mint)
	em.Size = NumberSequence.new(0.55, 0.05)
	em.LightEmission = 1
	em.Rate = 20
	em.Lifetime = NumberRange.new(1.2, 2.0)
	em.Speed = NumberRange.new(1.2, 2.8)
	em.SpreadAngle = Vector2.new(180, 180)
	em.Parent = pGlow

	makeFloatingTitle(gate, (baseCF * CFrame.new(0, 21.6, 0.4)).Position, "ห้องฝึกซ้อม (SOLO)", Color3.fromRGB(132, 255, 178), 16.5, 4.4)
	local pad = buildAuraPad(gate, "PracticePad", baseCF * CFrame.new(0, 0.08, 7.6), 4.0, Color3.fromRGB(68, 232, 162))
	zonePads.PracticeSolo = pad

	local anchor = makePart(gate, "PracticePromptAnchor", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.2, 7.6), mint, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	attachZonePrompt(anchor, "PracticeSolo", "ห้องฝึกซ้อม (SOLO)", "กด [E] เพื่อลงสนามซ้อมทันที")
end

-- ==========================================================
-- Boom Squad Lucky Spin Wheel (Left of Main Warp Gate — mirrors Practice Gate!)
-- ==========================================================
local function buildLuckyWheel(parent: Instance, center: Vector3, yawDeg: number)
	local model = Instance.new("Model")
	model.Name = "LuckyWheel"
	model.Parent = parent
	local baseCF = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local pink = Color3.fromRGB(246, 86, 148)
	local cyan = Color3.fromRGB(68, 224, 255)
	local wheelY = 9.4
	local wheelR = 7.0
	local wheelCenterCF = baseCF * CFrame.new(0, wheelY, -0.4)

	-- Clear 3D grass generously under Wheel stand, base & front Aura Ring!
	paintFlatGroundOBB(baseCF * CFrame.new(0, 0, 2.8), 16.5, 15.0)

	-- Stepped slate-navy launchpad deck matching the main Arena Warp Gate + hazard tiles!
	makePart(model, "WDeck", Vector3.new(18.8, 0.72, 10.6), baseCF * CFrame.new(0, 0.36, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(model, "WTrim", Vector3.new(19.4, 0.24, 11.2), baseCF * CFrame.new(0, 0.76, 0), pink, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	buildHazardStrip(model, baseCF * CFrame.new(0, 0.80, 4.4), 5, 3.2, 1.8, 1.2)

	-- Twin armored A-frame launch legs cradling the wheel axle!
	for _, s in { -1, 1 } do
		makePart(model, "WLegF" .. s, Vector3.new(1.8, 10.4, 1.9), baseCF * CFrame.new(s * 7.8, 5.4, 0.8) * CFrame.Angles(math.rad(-14), 0, math.rad(s * 8)), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
		makePart(model, "WLegB" .. s, Vector3.new(1.8, 10.4, 1.9), baseCF * CFrame.new(s * 7.8, 5.4, -2.0) * CFrame.Angles(math.rad(14), 0, math.rad(s * 8)), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
		makePart(model, "WCollar" .. s, Vector3.new(2.4, 0.85, 2.6), baseCF * CFrame.new(s * 7.2, 9.4, -0.4), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		local rail = makePart(model, "WRail" .. s, Vector3.new(0.32, 7.6, 0.32), baseCF * CFrame.new(s * 8.6, 4.6, 1.2), cyan, Enum.Material.Neon, Enum.PartType.Block, false)
		rail.CastShadow = false
		buildLaunchBeacon(model, baseCF * CFrame.new(s * 7.8, 1.0, 3.6), if s == -1 then cyan else pink, 0.72)
	end
	-- Top crossbar bracket holding the winning pointer arrow at 12 o'clock!
	makePart(model, "WTopArch", Vector3.new(6.8, 1.15, 2.4), baseCF * CFrame.new(0, wheelY + wheelR + 1.05, -0.4), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(model, "WTopStripe", Vector3.new(7.2, 0.32, 2.7), baseCF * CFrame.new(0, wheelY + wheelR + 1.68, -0.4), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	buildLaunchBeacon(model, baseCF * CFrame.new(0, wheelY + wheelR + 1.85, -0.4), LAUNCH_SUN, 0.82)

	-- Crisp red/gold downward pointer arrow marking 12 o'clock winning slice!
	makePart(model, "PointerBase", Vector3.new(1.8, 1.2, 0.9), baseCF * CFrame.new(0, wheelY + wheelR + 0.45, 0.85), Color3.fromRGB(246, 58, 68), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(model, "PointerTip", Vector3.new(1.35, 1.35, 0.88), baseCF * CFrame.new(0, wheelY + wheelR - 0.12, 0.85) * CFrame.Angles(0, 0, math.rad(45)), LAUNCH_SUN, Enum.Material.Neon, Enum.PartType.Block, false)

	-- Giant rotating Wheel Model (NO PrimaryPart! WorldPivot dead-center so client spins it smoothly around axle!)
	local spinModel = Instance.new("Model")
	spinModel.Name = "SpinningWheel"
	spinModel.Parent = model

	local rim = makePart(spinModel, "WheelRim", Vector3.new(1.25, wheelR * 2 + 0.9, wheelR * 2 + 0.9), wheelCenterCF * CFrame.Angles(0, math.rad(90), 0), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	rim.CastShadow = true
	local disc = makePart(spinModel, "WheelDisc", Vector3.new(1.42, wheelR * 2, wheelR * 2), wheelCenterCF * CFrame.Angles(0, math.rad(90), 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	disc.CastShadow = false

	local prizes = LobbyConfig.WHEEL_PRIZES
	local count = #prizes
	-- 8 alternating radial divider spokes + 16 glowing carnival rim bulbs!
	for i = 0, count - 1 do
		local ang = (i / count) * math.pi * 2
		local spoke = makePart(spinModel, "Spoke" .. i, Vector3.new(0.24, wheelR * 2 - 0.1, 1.56), wheelCenterCF * CFrame.Angles(0, 0, ang), LAUNCH_CREAM, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		spoke.CastShadow = false
	end
	for bi = 0, 15 do
		local ang = (bi / 16) * math.pi * 2
		local bx = math.cos(ang) * (wheelR + 0.25)
		local by = math.sin(ang) * (wheelR + 0.25)
		local bulb = makeEllipsoid(spinModel, "Bulb" .. bi, Vector3.new(0.62, 0.62, 0.62), wheelCenterCF * CFrame.new(bx, by, 0.72), if bi % 2 == 0 then LAUNCH_SUN else cyan, Enum.Material.Neon, false)
		bulb.CastShadow = false
	end
	-- Chunky center SPIN hub button
	local hubRing = makePart(spinModel, "HubRing", Vector3.new(1.75, 3.0, 3.0), wheelCenterCF * CFrame.Angles(0, math.rad(90), 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	hubRing.CastShadow = false
	local hubBtn = makePart(spinModel, "HubBtn", Vector3.new(1.92, 2.25, 2.25), wheelCenterCF * CFrame.Angles(0, math.rad(90), 0), pink, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	hubBtn.CastShadow = false

	-- Crisp 8-slice colorful SurfaceGui wheel face on BOTH front & back circular ends!
	for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sg.CanvasSize = Vector2.new(512, 512)
		sg.LightInfluence = 0.08
		sg.Parent = disc

		local circle = Instance.new("Frame")
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.Size = UDim2.fromOffset(496, 496)
		circle.BackgroundColor3 = LAUNCH_SLATE
		circle.BorderSizePixel = 0
		circle.ClipsDescendants = true
		circle.Parent = sg
		UITheme.addCorner(circle, UDim.new(0.5, 0))

		for i, prize in prizes do
			local angDeg = (i - 1) * (360 / count)
			local rad = math.rad(angDeg - 90)
			local patch = Instance.new("Frame")
			patch.AnchorPoint = Vector2.new(0.5, 0.5)
			patch.Position = UDim2.fromScale(0.5 + math.cos(rad) * 0.30, 0.5 + math.sin(rad) * 0.30)
			patch.Size = UDim2.fromOffset(146, 118)
			patch.Rotation = angDeg
			patch.BackgroundColor3 = prize.Color
			patch.BorderSizePixel = 0
			patch.Parent = circle
			UITheme.addCorner(patch, UDim.new(0, 18))
			UITheme.addStroke(patch, LAUNCH_CREAM, 4, 0.1)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(0.92, 0.58)
			lbl.AnchorPoint = Vector2.new(0.5, 0.5)
			lbl.Position = UDim2.fromScale(0.5, 0.5)
			lbl.BackgroundTransparency = 1
			lbl.Font = UITheme.Fonts.Display
			lbl.TextScaled = true
			lbl.TextColor3 = LAUNCH_CREAM
			lbl.TextStrokeColor3 = Color3.fromRGB(20, 18, 26)
			lbl.TextStrokeTransparency = 0
			lbl.Text = prize.Label
			lbl.Parent = patch
		end
	end

	-- Save center axle WorldPivot so LobbyClient spins effortlessly around its true center!
	spinModel.WorldPivot = wheelCenterCF

	makeFloatingTitle(model, (baseCF * CFrame.new(0, 21.8, 0.6)).Position, "วงล้อนำโชค", Color3.fromRGB(255, 224, 52), 16.5, 4.4)
	local pad = buildAuraPad(model, "LuckyWheelPad", baseCF * CFrame.new(0, 0.08, 7.6), 4.0, pink)
	zonePads.LuckyWheel = pad

	local anchor = makePart(model, "LuckyWheelPromptAnchor", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.2, 7.6), pink, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	attachZonePrompt(anchor, "LuckyWheel", "วงล้อนำโชค", "กด [E] เพื่อหมุนวงล้อ")
end

-- ==========================================================
-- Modern Esports Jumbotron Scoreboard (ตารางจัดอันดับ)
-- ==========================================================
local function buildJumboLeaderboard(parent: Instance, center: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = "RankLeaderboardBillboard"
	m.Parent = parent
	local baseCF = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local slate = Color3.fromRGB(48, 60, 88)
	local sky = Color3.fromRGB(62, 168, 248)
	local sun = Color3.fromRGB(255, 212, 58)

	-- Clear 3D grass generously around Leaderboard truss base, flanking lamps & Aura Ring!
	paintFlatGroundOBB(baseCF * CFrame.new(0, 0, 2.6), 23.5, 13.5)

	-- Stepped launchpad base with alternating hazard tiles + twin Giant Boom Squad Grenades!
	makePart(m, "BasePad", Vector3.new(28.0, 0.8, 8.6), baseCF * CFrame.new(0, 0.4, 0.2), slate, Enum.Material.SmoothPlastic)
	makePart(m, "BaseStripe", Vector3.new(28.6, 0.26, 9.0), baseCF * CFrame.new(0, 0.82, 0.2), sky, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	buildHazardStrip(m, baseCF * CFrame.new(0, 0.86, 3.55), 7, 3.6, 2.2, 1.35)
	for _, s in { -1, 1 } do
		makePart(m, "TrussLeg" .. s, Vector3.new(2.2, 18.8, 2.4), baseCF * CFrame.new(s * 11.4, 9.6, -0.4), slate, Enum.Material.SmoothPlastic)
		makePart(m, "TrussCollar" .. s, Vector3.new(2.6, 0.9, 2.8), baseCF * CFrame.new(s * 11.4, 15.6, -0.4), sun, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(m, "TrussBrace" .. s, Vector3.new(1.4, 8.6, 1.4), baseCF * CFrame.new(s * 11.4, 4.2, -3.2) * CFrame.Angles(math.rad(-26), 0, 0), sky, Enum.Material.SmoothPlastic)
		buildGiantGrenadePost(m, baseCF * CFrame.new(s * 16.8, 0, 0.4), if s == -1 then sky else Color3.fromRGB(246, 92, 78), 0.95)
		local rail = makePart(m, "TVRail" .. s, Vector3.new(0.42, 16.0, 0.42), baseCF * CFrame.new(s * 13.85, 13.0, 0.95), Color3.fromRGB(72, 238, 255), Enum.Material.Neon, Enum.PartType.Block, false)
		rail.CastShadow = false
	end

	-- Armored Launch-Control Jumbotron bezel matching the SOLO/TEAM monitors!
	makePart(m, "TVBezel", Vector3.new(27.2, 18.4, 2.0), baseCF * CFrame.new(0, 13.0, 0.0), sky, Enum.Material.SmoothPlastic)
	makePart(m, "TVTrim", Vector3.new(28.2, 0.9, 2.5), baseCF * CFrame.new(0, 22.4, 0.0), sun, Enum.Material.SmoothPlastic)
	makePart(m, "TVBotTrim", Vector3.new(28.2, 0.9, 2.5), baseCF * CFrame.new(0, 3.6, 0.0), slate, Enum.Material.SmoothPlastic)
	local screen = makePart(m, "Screen", Vector3.new(24.6, 16.0, 0.55), baseCF * CFrame.new(0, 13.0, 0.88), LAUNCH_SCREEN, Enum.Material.SmoothPlastic)

	-- Twin glowing launch beacons flanking the sculpted Golden Trophy Cup & Victory Coin!
	for _, s in { -1, 1 } do
		buildLaunchBeacon(m, baseCF * CFrame.new(s * 9.8, 22.8, 0.0), if s == -1 then Color3.fromRGB(72, 238, 255) else Color3.fromRGB(255, 152, 52), 0.86)
	end
	local goldRich = Color3.fromRGB(255, 196, 36)
	local goldBright = Color3.fromRGB(255, 226, 78)
	local goldDark = Color3.fromRGB(196, 128, 18)
	-- Stepped navy & gold trophy pedestal
	makePart(m, "TrophyBase", Vector3.new(4.8, 0.85, 3.0), baseCF * CFrame.new(0, 23.25, 0.0), slate, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(m, "TrophyBaseTrim", Vector3.new(5.1, 0.28, 3.3), baseCF * CFrame.new(0, 23.75, 0.0), goldBright, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(m, "TrophyFoot", Vector3.new(0.65, 2.8, 2.8), baseCF * CFrame.new(0, 24.15, 0.0) * CFrame.Angles(0, 0, math.rad(90)), goldDark, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	makePart(m, "TrophyStem", Vector3.new(1.5, 1.3, 1.3), baseCF * CFrame.new(0, 25.15, 0.0) * CFrame.Angles(0, 0, math.rad(90)), goldRich, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	makePart(m, "TrophyCollar", Vector3.new(0.38, 2.0, 2.0), baseCF * CFrame.new(0, 25.65, 0.0) * CFrame.Angles(0, 0, math.rad(90)), goldBright, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	-- Flared open Trophy Cup bowl (rich shaded gold + recessed dark rim — crystal-clear silhouette!)
	makeEllipsoid(m, "TrophyBowlLo", Vector3.new(4.2, 3.4, 3.8), baseCF * CFrame.new(0, 27.2, 0.0), goldRich, Enum.Material.SmoothPlastic, false)
	makePart(m, "TrophyRim", Vector3.new(1.3, 4.4, 4.4), baseCF * CFrame.new(0, 28.45, 0.0) * CFrame.Angles(0, 0, math.rad(90)), goldBright, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(m, "TrophyInside", Vector3.new(0.28, 3.55, 3.55), baseCF * CFrame.new(0, 29.02, 0.0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(118, 72, 16), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	-- Classic curved trophy side handles on Left & Right
	for _, s in { -1, 1 } do
		makePart(m, "TrophyHTop" .. s, Vector3.new(1.55, 0.48, 0.52), baseCF * CFrame.new(s * 2.55, 28.55, 0.0), goldBright, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(m, "TrophyHSide" .. s, Vector3.new(0.48, 2.15, 0.52), baseCF * CFrame.new(s * 3.15, 27.65, 0.0) * CFrame.Angles(0, 0, math.rad(s * 14)), goldRich, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(m, "TrophyHBot" .. s, Vector3.new(1.45, 0.46, 0.52), baseCF * CFrame.new(s * 2.35, 26.65, 0.0) * CFrame.Angles(0, 0, math.rad(s * -24)), goldDark, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end
	-- Giant gleaming Victory Coin rising out of the Trophy Cup ("C" / Coin prize!)
	local coinCF = baseCF * CFrame.new(0, 30.8, 0.0) * CFrame.Angles(0, math.rad(90), 0)
	local coinRim = makePart(m, "VictoryCoinRim", Vector3.new(0.72, 3.4, 3.4), coinCF, goldBright, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	local coinFace = makePart(m, "VictoryCoinFace", Vector3.new(0.80, 2.8, 2.8), coinCF, goldRich, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
		local csg = Instance.new("SurfaceGui")
		csg.Face = face
		csg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		csg.PixelsPerStud = 36
		csg.LightInfluence = 0.05
		csg.Parent = coinFace
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Display
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(255, 248, 200)
		lbl.TextStrokeColor3 = Color3.fromRGB(118, 66, 8)
		lbl.TextStrokeTransparency = 0
		lbl.Text = "C"
		lbl.Parent = csg
	end
	-- Flanking mini victory coin stacks resting beside the trophy pedestal!
	for _, s in { -1, 1 } do
		for ci = 0, 2 do
			makePart(m, "CoinStack" .. s .. ci, Vector3.new(0.32, 1.45, 1.45), baseCF * CFrame.new(s * 3.8, 23.02 + ci * 0.34, 0.2 + (ci % 2) * 0.14) * CFrame.Angles(0, 0, math.rad(90)), if ci % 2 == 0 then goldBright else goldRich, Enum.Material.Metal, Enum.PartType.Cylinder, false)
		end
	end
	-- Gentle golden victory sparkles drifting off the trophy & coin
	local tSpark = Instance.new("ParticleEmitter")
	tSpark.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	tSpark.Color = ColorSequence.new(goldBright, Color3.fromRGB(255, 250, 224))
	tSpark.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.3, 0.65), NumberSequenceKeypoint.new(1, 0) })
	tSpark.LightEmission = 1
	tSpark.Rate = 10
	tSpark.Lifetime = NumberRange.new(1.0, 1.8)
	tSpark.Speed = NumberRange.new(1.2, 2.8)
	tSpark.SpreadAngle = Vector2.new(180, 180)
	tSpark.Parent = coinRim

	makeFloatingTitle(m, (baseCF * CFrame.new(0, 35.6, 0.6)).Position, "ตารางจัดอันดับ", Color3.fromRGB(255, 228, 62), 18.5, 4.8)
	local lbPad = buildAuraPad(m, "LeaderboardPad", baseCF * CFrame.new(0, 0.08, 8.8), 4.2, Color3.fromRGB(255, 212, 68))
	zonePads.Leaderboard = lbPad
	local lbAnchor = makePart(m, "LeaderboardPromptAnchor", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.2, 8.8), ROYAL_GOLD_BRIGHT, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	attachZonePrompt(lbAnchor, "Leaderboard", "ตารางจัดอันดับ", "เปิดบอร์ดเต็มจอ")

	local sg = Instance.new("SurfaceGui")
	sg.Name = "RankSurfaceGui"
	sg.Face = Enum.NormalId.Back
	sg.CanvasSize = Vector2.new(960, 620)
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.LightInfluence = 0.05
	sg.Parent = screen

	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = LAUNCH_SCREEN
	root.BorderSizePixel = 0
	root.Parent = sg
	UITheme.addStroke(root, sun, 8, 0.06)

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 86)
	header.BackgroundColor3 = sky
	header.BorderSizePixel = 0
	header.Parent = root

	local headerTitle = Instance.new("TextLabel")
	headerTitle.Size = UDim2.new(1, -24, 1, 0)
	headerTitle.Position = UDim2.fromOffset(12, 0)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Font = UITheme.Fonts.Display
	headerTitle.TextSize = 50
	headerTitle.TextColor3 = Color3.fromRGB(255, 250, 224)
	headerTitle.TextStrokeColor3 = Color3.fromRGB(22, 32, 54)
	headerTitle.TextStrokeTransparency = 0.08
	headerTitle.Text = "ตารางจัดอันดับ"
	headerTitle.Parent = header

	local colBar = Instance.new("Frame")
	colBar.Position = UDim2.fromOffset(16, 98)
	colBar.Size = UDim2.new(1, -32, 0, 42)
	colBar.BackgroundColor3 = Color3.fromRGB(64, 82, 122)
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
		lbl.TextColor3 = Color3.fromRGB(252, 246, 228)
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

-- ==========================================================
-- Wooden Perimeter Fence & Subtle Pollen Atmosphere
-- ==========================================================
local function buildWoodenFence(parent: Instance, baseOrigin: Vector3)
	local segments = 52
	local r = 130
	for i = 1, segments do
		local a1 = (i / segments) * math.pi * 2
		local a2 = ((i + 1) / segments) * math.pi * 2
		local mid = (a1 + a2) * 0.5
		local p1 = baseOrigin + Vector3.new(math.cos(a1) * r, 0, math.sin(a1) * r)
		local pMid = baseOrigin + Vector3.new(math.cos(mid) * r, 0, math.sin(mid) * r)
		local segLen = (2 * r * math.sin(math.pi / segments))
		local segCF = CFrame.lookAt(pMid + Vector3.new(0, 2.0, 0), baseOrigin + Vector3.new(0, 2.0, 0))
		makePart(parent, "FencePost" .. i, Vector3.new(1.05, 4.2, 1.05), CFrame.new(p1 + Vector3.new(0, 2.1, 0)), Color3.fromRGB(118, 80, 48), Enum.Material.Wood)
		makePart(parent, "RailTop" .. i, Vector3.new(segLen, 0.42, 0.36), segCF * CFrame.new(0, 1.05, 0), Color3.fromRGB(148, 104, 62), Enum.Material.Wood)
		makePart(parent, "RailBot" .. i, Vector3.new(segLen, 0.38, 0.34), segCF * CFrame.new(0, -0.35, 0), Color3.fromRGB(142, 98, 58), Enum.Material.Wood)
		-- Invisible tall safety barrier so players never slip under or jump off the meadow edge!
		local barrier = makePart(parent, "EdgeBarrier" .. i, Vector3.new(segLen + 0.6, 36, 1.2), segCF * CFrame.new(0, 16, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, true, 1)
		barrier.CanQuery = false
		barrier.CanTouch = false
		barrier.CastShadow = false
	end
end

-- ==========================================================
-- Dreamy Pastel Wildflower Clusters (grounded accurately on Terrain Grass!)
-- ==========================================================
local PASTEL_FLOWER_COLORS = {
	Color3.fromRGB(255, 192, 212), -- pastel sakura pink
	Color3.fromRGB(214, 192, 255), -- pastel lavender
	Color3.fromRGB(255, 238, 172), -- pastel butter yellow
	Color3.fromRGB(186, 224, 255), -- pastel sky blue
	Color3.fromRGB(255, 212, 184), -- pastel peach
	Color3.fromRGB(255, 248, 236), -- soft cream white
}

local function buildPastelBlossom(parent: Instance, groundPos: Vector3, petalCol: Color3, scale: number, yaw: number, tilt: number)
	local stemH = 1.55 * scale
	local baseCF = CFrame.new(groundPos) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0)

	local stem = makePart(parent, "Stem", Vector3.new(0.14 * scale, stemH + 0.25, 0.14 * scale), baseCF * CFrame.new(0, (stemH - 0.25) * 0.5, 0), Color3.fromRGB(108, 174, 86), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	stem.CanQuery = false
	stem.CastShadow = false

	local headCF = baseCF * CFrame.new(0, stemH, 0)
	local petals = 5
	for i = 1, petals do
		local ang = (i / petals) * math.pi * 2
		local p = makeEllipsoid(
			parent,
			"Petal",
			Vector3.new(0.46 * scale, 0.22 * scale, 0.54 * scale),
			headCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, 0.34 * scale) * CFrame.Angles(math.rad(-14), 0, 0),
			petalCol,
			Enum.Material.SmoothPlastic,
			false
		)
		p.CanQuery = false
		p.CastShadow = false
	end

	-- Soft honey-gold center (gentle contrast even on butter-yellow petals)
	local centerCol = if petalCol.G > 0.90 and petalCol.B < 0.72 then Color3.fromRGB(246, 186, 122) else Color3.fromRGB(255, 224, 128)
	local center = makeEllipsoid(parent, "Center", Vector3.new(0.40 * scale, 0.28 * scale, 0.40 * scale), headCF * CFrame.new(0, 0.08 * scale, 0), centerCol, Enum.Material.SmoothPlastic, false)
	center.CanQuery = false
	center.CastShadow = false
end

local function buildPastelFlowers(parent: Instance, baseOrigin: Vector3): number
	local flowerFolder = Instance.new("Folder")
	flowerFolder.Name = "PastelFlowers"
	flowerFolder.Parent = parent

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain }

	local zPlay = LobbyConfig.ZONES.Play.Offset
	local zPrac = LobbyConfig.ZONES.Practice.Offset
	local zWheel = LobbyConfig.ZONES.LuckyWheel.Offset
	local zWeap = LobbyConfig.ZONES.WeaponShop.Offset
	local zWard = LobbyConfig.ZONES.Wardrobe.Offset
	local zLead = LobbyConfig.ZONES.Leaderboard.Offset

	local clearZones = {
		{ Pos = Vector2.new(zPlay.X, zPlay.Z), R = 28 },
		{ Pos = Vector2.new(zPrac.X, zPrac.Z), R = 16 },
		{ Pos = Vector2.new(zWheel.X, zWheel.Z), R = 18 },
		{ Pos = Vector2.new(zWeap.X, zWeap.Z), R = 25 },
		{ Pos = Vector2.new(zWard.X, zWard.Z), R = 22 },
		{ Pos = Vector2.new(zLead.X, zLead.Z), R = 18 },
		{ Pos = Vector2.new(PODIUM_OFFSET.X, PODIUM_OFFSET.Z), R = 20 },
	}

	local function isFlowerSpotOk(lx: number, lz: number): boolean
		local v = Vector2.new(lx, lz)
		if v.Magnitude > 122 or v.Magnitude < 18 then
			return false
		end
		for _, z in clearZones do
			if (v - z.Pos).Magnitude < z.R then
				return false
			end
		end
		return true
	end

	local rng = makeRng(909)
	local totalBlossoms = 0
	local clusters = 0
	local attempts = 0

	while clusters < 36 and attempts < 240 do
		attempts += 1
		local ang = rng(0, math.pi * 2)
		local rad = rng(22, 120)
		local lx = math.cos(ang) * rad
		local lz = math.sin(ang) * rad
		if isFlowerSpotOk(lx, lz) then
			local wx = baseOrigin.X + lx
			local wz = baseOrigin.Z + lz
			local hit = workspace:Raycast(Vector3.new(wx, ORIGIN.Y + 24, wz), Vector3.new(0, -48, 0), rp)
			-- Bloom strictly on Grass (never in the middle of dirt walkways!)
			if hit and hit.Material == Enum.Material.Grass then
				clusters += 1
				local col = PASTEL_FLOWER_COLORS[math.floor(rng(1, #PASTEL_FLOWER_COLORS + 0.999))]
				local countInCluster = math.floor(rng(2, 3.99))
				for i = 1, countInCluster do
					local offAng = rng(0, math.pi * 2)
					local offDist = if i == 1 then 0 else rng(1.0, 2.5)
					local bx = wx + math.cos(offAng) * offDist
					local bz = wz + math.sin(offAng) * offDist
					local bHit = workspace:Raycast(Vector3.new(bx, ORIGIN.Y + 24, bz), Vector3.new(0, -48, 0), rp)
					if bHit and bHit.Material == Enum.Material.Grass then
						buildPastelBlossom(
							flowerFolder,
							bHit.Position,
							col,
							rng(0.88, 1.28),
							rng(0, math.pi * 2),
							math.rad(rng(-10, 10))
						)
						totalBlossoms += 1
					end
				end
			end
		end
	end
	return totalBlossoms
end

-- Delicate glowing pollen motes & fluttering white lights drifting over the meadow!
local function buildMeadowAtmosphereFX(parent: Instance, baseOrigin: Vector3)
	local spots = {
		Vector3.new(0, 3.2, 48),
		Vector3.new(0, 3.2, -12),
		Vector3.new(-60, 3.2, -10),
		Vector3.new(60, 3.2, -10),
		Vector3.new(-40, 3.2, 38),
		Vector3.new(40, 3.2, 38),
		Vector3.new(-42, 3.2, -48),
		Vector3.new(42, 3.2, -48),
	}
	for i, off in spots do
		local host = makePart(parent, "PollenFX" .. i, Vector3.new(36, 4.5, 36), CFrame.new(baseOrigin + off), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)

		local motes = Instance.new("ParticleEmitter")
		motes.Name = "GoldenPollen"
		motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		motes.Color = ColorSequence.new(Color3.fromRGB(255, 248, 192), Color3.fromRGB(255, 255, 255))
		motes.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.34),
			NumberSequenceKeypoint.new(0.8, 0.24),
			NumberSequenceKeypoint.new(1, 0),
		})
		motes.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.15),
			NumberSequenceKeypoint.new(0.85, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		motes.LightEmission = 0.85
		motes.Rate = 8
		motes.Lifetime = NumberRange.new(3.0, 5.2)
		motes.Speed = NumberRange.new(0.6, 1.8)
		motes.SpreadAngle = Vector2.new(180, 35)
		motes.Acceleration = Vector3.new(0.4, 0.25, 0.2)
		motes.Parent = host
	end
end

-- Shared path definitions connecting every zone cleanly from the center plaza
local LOBBY_PATHS = {
	{ Start = Vector3.new(0, 0, 54), End = Vector3.new(0, 0, -82), Width = 14.5, SwayAmp = 4.6, SwayFreq = 2, Seed = 111 },     -- Spawn -> Main Warp Gate
	{ Start = Vector3.new(10, 0, -24), End = Vector3.new(60, 0, -64), Width = 9.5, SwayAmp = 2.6, SwayFreq = 1.0, Seed = 777 }, -- Plaza -> Practice Solo Gate
	{ Start = Vector3.new(-10, 0, -24), End = Vector3.new(-60, 0, -64), Width = 9.5, SwayAmp = -2.6, SwayFreq = 1.0, Seed = 888 }, -- Plaza -> Lucky Wheel (Left of Gate)
	{ Start = Vector3.new(-12, 0, -12), End = Vector3.new(-68, 0, -18), Width = 11.5, SwayAmp = 2.6, SwayFreq = 1.2, Seed = 333 }, -- Plaza -> Enlarged Weapon Shop (Left)
	{ Start = Vector3.new(-12, 0, 18), End = Vector3.new(-62, 0, 28), Width = 11.5, SwayAmp = -2.4, SwayFreq = 1.0, Seed = 555 },  -- Plaza -> Enlarged Wardrobe (Left)
	{ Start = Vector3.new(12, 0, -12), End = Vector3.new(72, 0, -20), Width = 10.0, SwayAmp = 3.0, SwayFreq = 1.2, Seed = 444 },   -- Plaza -> Leaderboard (Right)
	{ Start = Vector3.new(12, 0, 16), End = Vector3.new(66, 0, 26), Width = 10.0, SwayAmp = -2.8, SwayFreq = 1.2, Seed = 666 },    -- Plaza -> Champion Podium (Right)
}

-- ==========================================================
-- Automatic Template Tree Arranger (reads Workspace.LobbyTemplates)
-- ==========================================================
local function findFolderCaseInsensitive(parent: Instance, names: { string }): Folder?
	for _, child in parent:GetChildren() do
		if child:IsA("Folder") then
			local lower = string.lower(child.Name)
			for _, target in names do
				if lower == target then
					return child
				end
			end
		end
	end
	return nil
end

local function getLobbyTemplatesFolder(): Folder?
	local names = { "lobbytemplates", "lobbytemplate", "treetemplates", "trees" }
	for _, container in { workspace, ServerStorage, ReplicatedStorage } do
		local found = findFolderCaseInsensitive(container, names)
		if found then
			return found
		end
	end
	-- Also check if user accidentally nested LobbyTemplates inside LobbyMap
	local existingMap = workspace:FindFirstChild("LobbyMap")
	if existingMap then
		local nested = findFolderCaseInsensitive(existingMap, names)
		if nested then
			return nested
		end
	end
	return nil
end

local function collectTemplatesRecursive(folder: Instance, outList: { Instance })
	for _, child in folder:GetChildren() do
		if child:IsA("Folder") then
			collectTemplatesRecursive(child, outList)
		elseif child:IsA("Model") or child:IsA("BasePart") then
			table.insert(outList, child)
		end
	end
end

local function distToSegment2D(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local lenSq = ab.X * ab.X + ab.Y * ab.Y
	if lenSq < 1e-4 then
		return (p - a).Magnitude
	end
	local t = math.clamp(((p.X - a.X) * ab.X + (p.Y - a.Y) * ab.Y) / lenSq, 0, 1)
	local proj = a + ab * t
	return (p - proj).Magnitude
end

local function isTreeSpotClear(localPos: Vector2, extraPad: number, placed: { Vector2 }): boolean
	-- Keep strictly inside expanded wooden fence ring (r = 130)
	if localPos.Magnitude > 120 then
		return false
	end

	local zPlay = LobbyConfig.ZONES.Play.Offset
	local zPrac = LobbyConfig.ZONES.Practice.Offset
	local zWheel = LobbyConfig.ZONES.LuckyWheel.Offset
	local zWeap = LobbyConfig.ZONES.WeaponShop.Offset
	local zWard = LobbyConfig.ZONES.Wardrobe.Offset
	local zLead = LobbyConfig.ZONES.Leaderboard.Offset

	-- Keep clear of all booths, spawn, courtyards, enlarged main gate, practice gate, lucky wheel, leaderboard & podium
	local noGoZones = {
		{ Pos = Vector2.new(0, -10), R = 26 },                            -- Center courtyard
		{ Pos = Vector2.new(0, 56), R = 22 },                             -- Spawn point
		{ Pos = Vector2.new(zPlay.X, zPlay.Z), R = 38 },                  -- Enlarged Main Warp Gate (PLAY)
		{ Pos = Vector2.new(zPlay.X - 24, zPlay.Z + 10.5), R = 20 },      -- Solo sign & aura pad
		{ Pos = Vector2.new(zPlay.X + 24, zPlay.Z + 10.5), R = 20 },      -- Team sign & aura pad
		{ Pos = Vector2.new(zPrac.X, zPrac.Z), R = 24 },                  -- Practice Solo Warp Gate
		{ Pos = Vector2.new(zWheel.X, zWheel.Z), R = 24 },                -- Lucky Spin Wheel (Left of Gate)
		{ Pos = Vector2.new(zWeap.X, zWeap.Z), R = 32 },                  -- Enlarged Weapon Shop (Left)
		{ Pos = Vector2.new(zWard.X, zWard.Z), R = 28 },                  -- Enlarged VIP Wardrobe (Left)
		{ Pos = Vector2.new(zLead.X, zLead.Z), R = 26 },                  -- Leaderboard (Right)
		{ Pos = Vector2.new(PODIUM_OFFSET.X, PODIUM_OFFSET.Z), R = 25 },  -- Champion Podium (Right)
	}
	for _, z in noGoZones do
		if (localPos - z.Pos).Magnitude < (z.R + extraPad) then
			return false
		end
	end

	-- Keep Spawn -> Gate (including both flanking mode signs!) and Plaza -> Leaderboard sightlines wide open
	if distToSegment2D(localPos, Vector2.new(0, 58), Vector2.new(zPlay.X, zPlay.Z)) < (16.5 + extraPad) then
		return false
	end
	if distToSegment2D(localPos, Vector2.new(0, -10), Vector2.new(zPlay.X - 24, zPlay.Z + 10.5)) < (13.0 + extraPad) then
		return false
	end
	if distToSegment2D(localPos, Vector2.new(0, -10), Vector2.new(zPlay.X + 24, zPlay.Z + 10.5)) < (13.0 + extraPad) then
		return false
	end
	if distToSegment2D(localPos, Vector2.new(0, 8), Vector2.new(zLead.X, zLead.Z)) < (10.5 + extraPad) then
		return false
	end
	if distToSegment2D(localPos, Vector2.new(0, -10), Vector2.new(zWeap.X, zWeap.Z)) < (14.5 + extraPad) then
		return false
	end
	if distToSegment2D(localPos, Vector2.new(0, 12), Vector2.new(zWard.X, zWard.Z)) < (13.5 + extraPad) then
		return false
	end

	-- Sample every winding path curve directly from LOBBY_PATHS
	for _, pDef in LOBBY_PATHS do
		local delta = pDef.End - pDef.Start
		local flat = Vector3.new(delta.X, 0, delta.Z)
		if flat.Magnitude >= 1 then
			local fwd = flat.Unit
			local right = Vector3.new(-fwd.Z, 0, fwd.X)
			local samples = math.max(8, math.floor(flat.Magnitude / 3.0))
			for s = 0, samples do
				local t = s / samples
				local env = math.sin(t * math.pi)
				local lat = math.sin(t * math.pi * pDef.SwayFreq) * pDef.SwayAmp * env
				local pt3 = pDef.Start + flat * t + right * lat
				if (localPos - Vector2.new(pt3.X, pt3.Z)).Magnitude < (pDef.Width * 0.5 + 5.5 + extraPad) then
					return false
				end
			end
		end
	end

	-- Keep generous spacing between trees so the meadow feels airy, not cluttered
	for _, prev in placed do
		if (localPos - prev).Magnitude < 26 then
			return false
		end
	end

	return true
end

local APPLE_COLORS = {
	Color3.fromRGB(228, 46, 42),
	Color3.fromRGB(242, 62, 48),
	Color3.fromRGB(214, 38, 38),
}

local function attachApplesToTree(model: Model, rng: (number, number) -> number): number
	local minB, maxB = getModelWorldBounds(model)
	local h = maxB.Y - minB.Y
	local rx = (maxB.X - minB.X) * 0.5
	local rz = (maxB.Z - minB.Z) * 0.5
	local maxR = math.max(rx, rz)
	if h < 10 or maxR < 2.2 then
		return 0
	end

	local cx = (minB.X + maxB.X) * 0.5
	local cz = (minB.Z + maxB.Z) * 0.5

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { model }

	local appleGroup = Instance.new("Model")
	appleGroup.Name = "TreeApples"
	appleGroup.Parent = model

	local count = math.floor(rng(4, 6.99))
	local startAng = rng(0, math.pi * 2)
	local placed = 0

	for i = 1, count do
		local ang = startAng + (i / count) * math.pi * 2 + rng(-0.28, 0.28)
		local yFrac = rng(0.54, 0.80)
		local y = minB.Y + h * yFrac
		local fromPos = Vector3.new(cx + math.cos(ang) * (maxR + 3.0), y, cz + math.sin(ang) * (maxR + 3.0))
		local toTarget = Vector3.new(cx, y, cz)
		local hit = workspace:Raycast(fromPos, toTarget - fromPos, rp)
		if hit and hit.Instance and hit.Instance:IsA("BasePart") then
			local part = hit.Instance
			local lname = string.lower(part.Name)
			local isTrunkName = string.find(lname, "trunk") or string.find(lname, "wood") or string.find(lname, "log") or string.find(lname, "bark")
			local c = part.Color
			local isBrownTrunk = (c.R > c.G * 1.25 and c.B < c.G * 0.85)
			if not isTrunkName and not isBrownTrunk then
				local s = rng(0.9, 1.18)
				local applePos = hit.Position + hit.Normal * (s * 0.26)
				local col = APPLE_COLORS[math.floor(rng(1, #APPLE_COLORS + 0.999))]
				local body = makeEllipsoid(appleGroup, "Apple" .. i, Vector3.new(s, s * 0.92, s), CFrame.new(applePos), col, Enum.Material.SmoothPlastic, false)
				body.CastShadow = false
				local stem = makePart(appleGroup, "Stem" .. i, Vector3.new(0.12 * s, 0.34 * s, 0.12 * s), CFrame.new(applePos + Vector3.new(0, s * 0.50, 0)) * CFrame.Angles(math.rad(14), ang, 0), Color3.fromRGB(98, 62, 34), Enum.Material.Wood, Enum.PartType.Block, false)
				stem.CastShadow = false
				local leaf = makeEllipsoid(appleGroup, "Leaf" .. i, Vector3.new(0.38 * s, 0.14 * s, 0.22 * s), CFrame.new(applePos + Vector3.new(math.cos(ang) * 0.20 * s, s * 0.58, math.sin(ang) * 0.20 * s)) * CFrame.Angles(0, -ang, math.rad(18)), Color3.fromRGB(88, 178, 56), Enum.Material.SmoothPlastic, false)
				leaf.CastShadow = false
				placed += 1
			end
		end
	end

	if placed == 0 then
		appleGroup:Destroy()
	end
	return placed
end

local function cloneAndPlaceTree(template: Instance, targetPos: Vector3, desiredHeight: number, yawRad: number, parent: Instance): Model?
	local cloneObj = template:Clone()
	local model: Model
	if cloneObj:IsA("Model") then
		model = cloneObj
	elseif cloneObj:IsA("BasePart") then
		model = Instance.new("Model")
		model.Name = cloneObj.Name
		cloneObj.Parent = model
		model.PrimaryPart = cloneObj
	else
		cloneObj:Destroy()
		return
	end

	-- Safety: disable stray scripts & anchor all parts so Toolbox trees stay solid and safe
	for _, desc in model:GetDescendants() do
		if desc:IsA("Script") or desc:IsA("LocalScript") then
			desc.Disabled = true
		elseif desc:IsA("BasePart") then
			desc.Anchored = true
		end
	end

	model.Parent = parent

	-- Scale proportionally to natural park height (14..22 studs)
	local minB, maxB = getModelWorldBounds(model)
	local rawH = maxB.Y - minB.Y
	if rawH > 0.5 then
		local factor = math.clamp(desiredHeight / rawH, 0.15, 6.0)
		pcall(function()
			model:ScaleTo(model:GetScale() * factor)
		end)
	end

	-- Rotate randomly around Y, then ground the lowest world corner cleanly onto Y=120.0
	local pivot = model:GetPivot()
	model:PivotTo(CFrame.new(pivot.Position) * CFrame.Angles(0, yawRad, 0) * (pivot - pivot.Position))

	minB, maxB = getModelWorldBounds(model)
	local cx = (minB.X + maxB.X) * 0.5
	local cz = (minB.Z + maxB.Z) * 0.5
	local delta = Vector3.new(targetPos.X - cx, (targetPos.Y - 0.15) - minB.Y, targetPos.Z - cz)
	model:PivotTo(model:GetPivot() + delta)
	return model
end

local function dropFallenApples(treeWorldPos: Vector3, fallenFolder: Folder, rng: (number, number) -> number): number
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain }

	local count = math.floor(rng(2, 3.99))
	local startAng = rng(0, math.pi * 2)
	local dropped = 0
	for i = 1, count do
		local ang = startAng + (i / count) * math.pi * 2 + rng(-0.35, 0.35)
		local dist = rng(4.2, 8.2)
		local wx = treeWorldPos.X + math.cos(ang) * dist
		local wz = treeWorldPos.Z + math.sin(ang) * dist
		local hit = workspace:Raycast(Vector3.new(wx, ORIGIN.Y + 24, wz), Vector3.new(0, -48, 0), rp)
		local gy = if hit then hit.Position.Y else (ORIGIN.Y + 2.0)

		local s = rng(1.0, 1.24)
		local col = APPLE_COLORS[math.floor(rng(1, #APPLE_COLORS + 0.999))]
		local tilt = CFrame.Angles(math.rad(rng(-18, 18)), rng(0, math.pi * 2), math.rad(rng(-18, 18)))
		local appleCF = CFrame.new(wx, gy + s * 0.42, wz) * tilt

		local appleModel = Instance.new("Model")
		appleModel.Name = "FallenApple"
		appleModel:SetAttribute("BaseY", gy)
		appleModel.Parent = fallenFolder

		local body = makeEllipsoid(appleModel, "Body", Vector3.new(s, s * 0.90, s), appleCF, col, Enum.Material.SmoothPlastic, false)
		body.CanQuery = false
		body.CastShadow = true
		appleModel.PrimaryPart = body

		local stem = makePart(appleModel, "Stem", Vector3.new(0.12 * s, 0.34 * s, 0.12 * s), appleCF * CFrame.new(0, s * 0.50, 0) * CFrame.Angles(math.rad(14), 0, 0), Color3.fromRGB(98, 62, 34), Enum.Material.Wood, Enum.PartType.Block, false)
		stem.CanQuery = false
		stem.CastShadow = false
		local leaf = makeEllipsoid(appleModel, "Leaf", Vector3.new(0.38 * s, 0.14 * s, 0.22 * s), appleCF * CFrame.new(0.20 * s, s * 0.56, 0) * CFrame.Angles(0, 0, math.rad(18)), Color3.fromRGB(88, 178, 56), Enum.Material.SmoothPlastic, false)
		leaf.CanQuery = false
		leaf.CastShadow = false
		dropped += 1
	end
	return dropped
end

local function arrangeTemplateTrees(parent: Instance, baseOrigin: Vector3)
	local tplFolder = getLobbyTemplatesFolder()
	if not tplFolder then
		warn("[BoomSquad] LobbyTemplates folder NOT found in Workspace (or ServerStorage/ReplicatedStorage). Put tree Models inside Workspace.LobbyTemplates!")
		return 0
	end

	local templates: { Instance } = {}
	collectTemplatesRecursive(tplFolder, templates)
	if #templates == 0 then
		warn(string.format("[BoomSquad] Found folder '%s' but it has 0 Model/BasePart tree templates inside!", tplFolder:GetFullName()))
		return 0
	end
	local templateNames = {}
	for _, tpl in templates do
		table.insert(templateNames, tpl.Name)
	end
	print(string.format("[BoomSquad] Found %d tree template(s) in %s: %s", #templates, tplFolder:GetFullName(), table.concat(templateNames, ", ")))

	-- During live Play mode, tuck the template folder into ServerStorage so originals don't sit on the map
	if RunService:IsRunning() and tplFolder.Parent ~= ServerStorage then
		tplFolder.Parent = ServerStorage
	end

	local treeGroup = Instance.new("Folder")
	treeGroup.Name = "ArrangedTrees"
	treeGroup.Parent = parent

	local fallenFolder = Instance.new("Folder")
	fallenFolder.Name = "FallenApples"
	fallenFolder.Parent = parent

	-- Airy outer-ring park layout across the expanded radius-130 meadow!
	local candidates = {
		-- North rim framing Arena Warp Gate
		Vector2.new(-42, -104),
		Vector2.new(36, -108),
		Vector2.new(88, -76),
		-- NW meadow (between Gate & Skin Shop)
		Vector2.new(-74, -82),
		Vector2.new(-106, -46),
		Vector2.new(-54, -46),
		-- West & SW framing (around Enlarged Weapon Shop & Wardrobe)
		Vector2.new(-110, 22),
		Vector2.new(-100, 62),
		Vector2.new(-68, 96),
		-- South rim framing (behind Spawn)
		Vector2.new(-26, 110),
		Vector2.new(26, 110),
		Vector2.new(66, 98),
		-- SE & East framing (around Weapon Shop & south lawn)
		Vector2.new(100, 62),
		Vector2.new(110, 22),
		Vector2.new(52, 26),
		Vector2.new(108, -42),
		Vector2.new(96, -70),
		-- Inner gentle accent pockets (kept clear of both mode signs!)
		Vector2.new(-62, -52),
		Vector2.new(28, -46),
	}

	local rng = makeRng(777)
	local placed: { Vector2 } = {}
	local totalApples = 0
	local totalFallen = 0
	for _, pt in candidates do
		if isTreeSpotClear(pt, 0, placed) then
			table.insert(placed, pt)
			local tpl = templates[((#placed - 1) % #templates) + 1]
			local targetH = rng(14.5, 20.5)
			local yaw = rng(0, math.pi * 2)
			local worldPos = baseOrigin + Vector3.new(pt.X, 0, pt.Y)
			local treeModel = cloneAndPlaceTree(tpl, worldPos, targetH, yaw, treeGroup)
			-- Add cute red apples on ~half of the trees AND drop 2-3 ripe fallen apples underneath!
			if treeModel and (#placed % 2 == 1) then
				local onTree = attachApplesToTree(treeModel, rng)
				totalApples += onTree
				if onTree > 0 then
					totalFallen += dropFallenApples(worldPos, fallenFolder, rng)
				end
			end
		end
	end
	if totalApples > 0 then
		print(string.format("[BoomSquad] Placed %d apples on trees + %d fallen apples underneath!", totalApples, totalFallen))
	end
	return #placed
end

-- ==========================================================
-- Sports-Style Royal 1-2-3 Champion Monument Podium (Left of Arena Warp Gate!)
-- Automatically renders the Top 1, 2, 3 ranked players as commemorative statues.
-- ==========================================================
local function buildChampionPodium(parent: Instance, center: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = "ChampionPodium"
	m.Parent = parent
	local baseCF = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)

	-- Clear 3D grass generously around circular stadium winner stage & flanking lamps!
	paintFlatGroundCircle(baseCF.Position, 23.5)

	-- Circular Boom Squad Launchpad stage matching the Arena Warp Gate (slate-navy, cyan rim, yellow hazard dashes)!
	makePart(m, "StageBase", Vector3.new(0.85, 29.4, 29.4), baseCF * CFrame.new(0, 0.42, 0) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	makePart(m, "StageDeck", Vector3.new(0.62, 25.6, 25.6), baseCF * CFrame.new(0, 1.08, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(62, 76, 108), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	makePart(m, "StageRim", Vector3.new(0.24, 26.4, 26.4), baseCF * CFrame.new(0, 0.96, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(68, 224, 255), Enum.Material.Neon, Enum.PartType.Cylinder, false, 0.22)
	for hi = 0, 15 do
		local ang = (hi / 16) * math.pi * 2
		local px = math.cos(ang) * 13.7
		local pz = math.sin(ang) * 13.7
		makePart(m, "StageHaz" .. hi, Vector3.new(2.0, 0.16, 1.3), baseCF * CFrame.new(px, 0.90, pz) * CFrame.Angles(0, -ang + math.pi * 0.5, 0), if hi % 2 == 0 then LAUNCH_SUN else LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end

	-- Twin Giant Boom Squad Slugger Bats flanking the Champion Stage (sky-blue & coral-red!)
	for _, s in { -1, 1 } do
		buildGiantBatPost(m, baseCF * CFrame.new(s * 16.4, 0, 0.2), if s == -1 then Color3.fromRGB(58, 172, 252) else Color3.fromRGB(246, 92, 78), 0.95, s)
	end

	-- Floating golden simulator title
	makeFloatingTitle(m, (baseCF * CFrame.new(0, 21.8, -0.6)).Position, "หอเกียรติยศ", Color3.fromRGB(255, 224, 52), 18, 4.8)

	-- 3 Classic Medal Podium blocks: #1 Gold (ทอง), #2 Silver (เงิน), #3 Copper/Bronze (ทองแดง)!
	local defs = {
		{ Rank = 1, X = 0.0, W = 6.6, H = 7.4, BodyCol = Color3.fromRGB(238, 184, 34), Accent = Color3.fromRGB(255, 224, 92), Label = "1", Badge = "1st" },
		{ Rank = 2, X = -7.2, W = 5.8, H = 5.2, BodyCol = Color3.fromRGB(178, 188, 202), Accent = Color3.fromRGB(236, 242, 252), Label = "2", Badge = "2nd" },
		{ Rank = 3, X = 7.2, W = 5.8, H = 3.8, BodyCol = Color3.fromRGB(186, 106, 54), Accent = Color3.fromRGB(238, 162, 104), Label = "3", Badge = "3rd" },
	}

	table.clear(podiumSlots)
	for _, d in defs do
		local colCF = baseCF * CFrame.new(d.X, 1.4, -0.4)
		makePart(m, "PedBase_" .. d.Rank, Vector3.new(d.W + 0.7, 0.55, 6.5), colCF * CFrame.new(0, 0.28, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
		makePart(m, "PedBody_" .. d.Rank, Vector3.new(d.W, d.H, 5.8), colCF * CFrame.new(0, d.H * 0.5, 0), d.BodyCol, Enum.Material.SmoothPlastic)
		makePart(m, "PedCap_" .. d.Rank, Vector3.new(d.W + 0.6, 0.52, 6.4), colCF * CFrame.new(0, d.H + 0.24, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
		makePart(m, "PedStrip_" .. d.Rank, Vector3.new(d.W + 0.24, 0.34, 6.08), colCF * CFrame.new(0, d.H - 0.32, 0), d.Accent, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		for _, rs in { -1, 1 } do
			local rail = makePart(m, "PedRail_" .. d.Rank .. rs, Vector3.new(0.28, d.H - 1.0, 0.28), colCF * CFrame.new(rs * (d.W * 0.5 + 0.14), d.H * 0.5, 2.95), d.Accent, Enum.Material.Neon, Enum.PartType.Block, false)
			rail.CastShadow = false
		end

		-- Crisp giant rank number monitor plaque on front face
		local plaque = makePart(m, "RankPlaque_" .. d.Rank, Vector3.new(3.2, 3.2, 0.25), colCF * CFrame.new(0, math.min(d.H * 0.54, 4.0), 3.0), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.LightInfluence = 0.05
		sg.Parent = plaque

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = LAUNCH_SCREEN
		bg.BorderSizePixel = 0
		bg.Parent = sg
		UITheme.addCorner(bg, UDim.new(0, 12))
		UITheme.addStroke(bg, d.Accent, 6, 0.05)

		local num = Instance.new("TextLabel")
		num.Size = UDim2.fromScale(1, 1)
		num.BackgroundTransparency = 1
		num.Font = UITheme.Fonts.Display
		num.TextScaled = true
		num.TextColor3 = d.Accent
		num.TextStrokeColor3 = Color3.fromRGB(24, 12, 6)
		num.TextStrokeTransparency = 0.08
		num.Text = d.Label
		num.Parent = bg

		-- MYTHIC LEGENDARY AURA for the #1 Champion Monument!
		if d.Rank == 1 then
			local topCF = colCF * CFrame.new(0, d.H + 0.45, 0)
			local auraGroup = Instance.new("Model")
			auraGroup.Name = "ChampionMythicAura"
			auraGroup.Parent = m

			-- 1) Bright glowing pedestal floor aura ring (20 crisp gold segments)
			local ringR = 4.2
			local segs = 20
			local chord = (2 * ringR * math.sin(math.pi / segs)) + 0.14
			for si = 0, segs - 1 do
				local a1 = (si / segs) * math.pi * 2
				local a2 = ((si + 1) / segs) * math.pi * 2
				local mid = (a1 + a2) * 0.5
				local sPos = (topCF * CFrame.new(math.cos(mid) * ringR, 0.14, math.sin(mid) * ringR)).Position
				local seg = makePart(auraGroup, "PedAuraSeg" .. si, Vector3.new(chord, 0.22, 0.34), CFrame.lookAt(sPos, (topCF * CFrame.new(0, 0.14, 0)).Position), Color3.fromRGB(255, 224, 68), Enum.Material.Neon, Enum.PartType.Block, false, 0.08)
				seg.CanQuery = false
				seg.CastShadow = false
			end

			-- 2) Gentle warm spotlight illuminating the #1 champion without washing out Gold/Silver/Copper blocks!
			local lightHost = makePart(auraGroup, "ChampLightHost", Vector3.new(0.5, 0.5, 0.5), topCF * CFrame.new(0, 4.5, 0), ROYAL_GOLD_BRIGHT, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
			lightHost.CanQuery = false
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 228, 132)
			pl.Brightness = 1.05
			pl.Range = 16
			pl.Parent = lightHost

			-- 5) Multi-layer EPIC particle emitters (stardust pillar + radiant flare + celebration sparks!)
			local sparkHost = makePart(auraGroup, "ChampSparkHost", Vector3.new(6.2, 0.4, 6.2), topCF * CFrame.new(0, 0.3, 0), ROYAL_GOLD_BRIGHT, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
			sparkHost.CanQuery = false

			-- Layer A: Dense rising golden stardust
			local stardust = Instance.new("ParticleEmitter")
			stardust.Name = "GoldenStardust"
			stardust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			stardust.Color = ColorSequence.new(Color3.fromRGB(255, 212, 58), Color3.fromRGB(255, 255, 240))
			stardust.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(0.25, 0.72),
				NumberSequenceKeypoint.new(0.75, 0.46),
				NumberSequenceKeypoint.new(1, 0),
			})
			stardust.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0.05),
				NumberSequenceKeypoint.new(0.8, 0.25),
				NumberSequenceKeypoint.new(1, 1),
			})
			stardust.LightEmission = 1
			stardust.Rate = 34
			stardust.Lifetime = NumberRange.new(1.8, 3.0)
			stardust.Speed = NumberRange.new(3.2, 6.2)
			stardust.EmissionDirection = Enum.NormalId.Top
			stardust.SpreadAngle = Vector2.new(22, 22)
			stardust.Parent = sparkHost

			-- Layer B: Radiant shimmering burst sparks swirling outward
			local flares = Instance.new("ParticleEmitter")
			flares.Name = "ChampionFlares"
			flares.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			flares.Color = ColorSequence.new(Color3.fromRGB(255, 190, 42), Color3.fromRGB(255, 246, 178))
			flares.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(0.3, 1.05),
				NumberSequenceKeypoint.new(1, 0),
			})
			flares.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.2, 0.18),
				NumberSequenceKeypoint.new(1, 1),
			})
			flares.LightEmission = 1
			flares.Rate = 18
			flares.Lifetime = NumberRange.new(1.1, 1.9)
			flares.Speed = NumberRange.new(2.0, 5.2)
			flares.Acceleration = Vector3.new(0, 4.0, 0)
			flares.SpreadAngle = Vector2.new(180, 48)
			flares.Parent = sparkHost

			-- Layer C: Soft pulsing heavenly glow halo centered behind the champion
			local haloGlow = Instance.new("ParticleEmitter")
			haloGlow.Name = "HeavenlyGlow"
			haloGlow.Texture = "rbxasset://textures/particles/smoke_main.dds"
			haloGlow.Color = ColorSequence.new(Color3.fromRGB(255, 232, 128), Color3.fromRGB(255, 196, 62))
			haloGlow.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.8),
				NumberSequenceKeypoint.new(0.5, 4.2),
				NumberSequenceKeypoint.new(1, 6.0),
			})
			haloGlow.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.80),
				NumberSequenceKeypoint.new(1, 1),
			})
			haloGlow.LightEmission = 0.9
			haloGlow.Rate = 7
			haloGlow.Lifetime = NumberRange.new(1.6, 2.4)
			haloGlow.Speed = NumberRange.new(1.4, 2.6)
			haloGlow.EmissionDirection = Enum.NormalId.Top
			haloGlow.SpreadAngle = Vector2.new(18, 18)
			haloGlow.Parent = sparkHost
		end

		table.insert(podiumSlots, {
			Rank = d.Rank,
			TopCF = colCF * CFrame.new(0, d.H + 0.45, 0),
			Accent = d.Accent,
			Label = d.Badge,
		})
	end

	local statuesFolder = Instance.new("Folder")
	statuesFolder.Name = "ChampionStatues"
	statuesFolder.Parent = m
	podiumStatuesFolder = statuesFolder
end

local function attachStatueNameplate(parent: Instance, worldPos: Vector3, badge: string, entry: any, accent: Color3)
	local anchor = makePart(parent, "StatueLabelAnchor", Vector3.new(0.4, 0.4, 0.4), CFrame.new(worldPos), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	anchor.CanQuery = false
	anchor.CastShadow = false

	local bgui = Instance.new("BillboardGui")
	bgui.Size = UDim2.fromScale(9.5, 3.0)
	bgui.AlwaysOnTop = false
	bgui.MaxDistance = 160
	bgui.LightInfluence = 0
	bgui.Parent = anchor

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.fromScale(1, 0.56)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = UITheme.Fonts.Display
	nameLbl.TextScaled = true
	nameLbl.TextColor3 = accent
	nameLbl.TextStrokeColor3 = Color3.fromRGB(20, 10, 6)
	nameLbl.TextStrokeTransparency = 0
	local displayName = if entry.IsBot then (entry.Name .. " [AI]") else entry.Name
	nameLbl.Text = badge .. " • " .. displayName
	nameLbl.Parent = bgui

	local subLbl = Instance.new("TextLabel")
	subLbl.Position = UDim2.fromScale(0, 0.54)
	subLbl.Size = UDim2.fromScale(1, 0.44)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = UITheme.Fonts.Body
	subLbl.TextScaled = true
	subLbl.TextColor3 = Color3.fromRGB(252, 244, 224)
	subLbl.TextStrokeColor3 = Color3.fromRGB(20, 10, 6)
	subLbl.TextStrokeTransparency = 0.08
	subLbl.Text = string.format("%d RP • ชนะ %d", entry.RankPoints or 0, entry.Wins or 0)
	subLbl.Parent = bgui
end

local function updatePodiumStatues(entries: { any })
	local folder = podiumStatuesFolder
	if not folder or #podiumSlots == 0 then
		return
	end

	podiumUpdateVersion += 1
	local myVer = podiumUpdateVersion
	folder:ClearAllChildren()

	for _, slot in podiumSlots do
		local entry = entries[slot.Rank]
		if entry then
			local slotModel = Instance.new("Model")
			slotModel.Name = "Monument_" .. slot.Rank
			slotModel.Parent = folder

			local statueBuilt = false
			-- Attempt REAL Roblox Avatar monument for real online players (non-blocking async)!
			if (not entry.IsBot) and entry.UserId and entry.UserId > 0 and RunService:IsRunning() then
				statueBuilt = true
				task.spawn(function()
					local ok, rig = pcall(function()
						return Players:CreateHumanoidModelFromUserId(entry.UserId)
					end)
					if myVer ~= podiumUpdateVersion or not slotModel.Parent then
						if rig then rig:Destroy() end
						return
					end
					if ok and rig then
						rig.Name = "AvatarStatue_" .. slot.Rank
						for _, d in rig:GetDescendants() do
							if d:IsA("Script") or d:IsA("LocalScript") then
								d.Disabled = true
							elseif d:IsA("BasePart") then
								d.Anchored = true
								d.CanCollide = false
								d.CanQuery = false
								d.CanTouch = false
							end
						end
						local hum = rig:FindFirstChildOfClass("Humanoid")
						if hum then
							hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
						end
						rig.Parent = slotModel
						pcall(function()
							rig:ScaleTo(rig:GetScale() * 1.28)
						end)
						-- Orient facing +Z (out toward the plaza) and stand cleanly on top of the podium!
						local piv = rig:GetPivot()
						rig:PivotTo(slot.TopCF * CFrame.Angles(0, math.rad(180), 0) * (piv - piv.Position))
						local minB, maxB = getModelWorldBounds(rig)
						local cx = (minB.X + maxB.X) * 0.5
						local cz = (minB.Z + maxB.Z) * 0.5
						local dy = slot.TopCF.Position.Y - minB.Y
						rig:PivotTo(rig:GetPivot() + Vector3.new(slot.TopCF.Position.X - cx, dy, slot.TopCF.Position.Z - cz))
						local headTopY = maxB.Y + dy
						if slot.Rank == 1 then
							buildRoyalCrown(slotModel, CFrame.new(slot.TopCF.Position.X, headTopY + 0.15, slot.TopCF.Position.Z), 0.72)
						end
						attachStatueNameplate(slotModel, Vector3.new(slot.TopCF.Position.X, headTopY + 3.0, slot.TopCF.Position.Z), slot.Label, entry, slot.Accent)
					else
						-- Fallback stylized monument statue if avatar API fails
						local shirt = if slot.Rank == 1 then ROYAL_GOLD_BRIGHT elseif slot.Rank == 2 then Color3.fromRGB(186, 204, 224) else Color3.fromRGB(196, 128, 78)
						local pants = if slot.Rank == 1 then Color3.fromRGB(162, 118, 36) elseif slot.Rank == 2 then Color3.fromRGB(108, 122, 142) else Color3.fromRGB(118, 72, 42)
						local skin = if slot.Rank == 1 then Color3.fromRGB(255, 224, 122) elseif slot.Rank == 2 then Color3.fromRGB(224, 232, 244) else Color3.fromRGB(226, 168, 122)
						local hat = if slot.Rank == 1 then "crown" elseif slot.Rank == 2 then "knight" else nil
						buildBlockyFigure(slotModel, slot.TopCF, shirt, pants, skin, true, hat)
						attachStatueNameplate(slotModel, (slot.TopCF * CFrame.new(0, 8.6, 0)).Position, slot.Label, entry, slot.Accent)
					end
				end)
			end

			if not statueBuilt then
				-- Stylized commemorative monument statue (Gold #1 / Silver #2 / Bronze #3)
				local shirt = if slot.Rank == 1 then ROYAL_GOLD_BRIGHT elseif slot.Rank == 2 then Color3.fromRGB(186, 204, 224) else Color3.fromRGB(196, 128, 78)
				local pants = if slot.Rank == 1 then Color3.fromRGB(162, 118, 36) elseif slot.Rank == 2 then Color3.fromRGB(108, 122, 142) else Color3.fromRGB(118, 72, 42)
				local skin = if slot.Rank == 1 then Color3.fromRGB(255, 224, 122) elseif slot.Rank == 2 then Color3.fromRGB(224, 232, 244) else Color3.fromRGB(226, 168, 122)
				local hat = if slot.Rank == 1 then "crown" elseif slot.Rank == 2 then "knight" else nil
				local fig = buildBlockyFigure(slotModel, slot.TopCF, shirt, pants, skin, true, hat)
				pcall(function()
					fig:ScaleTo(1.22)
				end)
				local minB, maxB = getModelWorldBounds(fig)
				local dy = slot.TopCF.Position.Y - minB.Y
				fig:PivotTo(fig:GetPivot() + Vector3.new(0, dy, 0))
				attachStatueNameplate(slotModel, Vector3.new(slot.TopCF.Position.X, maxB.Y + dy + 2.4, slot.TopCF.Position.Z), slot.Label, entry, slot.Accent)
			end
		end
	end
end

function LobbyBuilder.build()
	-- Rescue any LobbyTemplates folder if user accidentally nested it inside LobbyMap before wiping old copies
	for _, wsChild in workspace:GetChildren() do
		if wsChild.Name == "LobbyMap" then
			local nested = findFolderCaseInsensitive(wsChild, { "lobbytemplates", "lobbytemplate", "treetemplates", "trees" })
			if nested then
				nested.Parent = workspace
			end
			wsChild:Destroy()
		end
	end
	lobbyFolder = nil
	table.clear(zonePads)
	table.clear(queueLabels)

	local folder = Instance.new("Folder")
	folder.Name = "LobbyMap"
	folder.Parent = workspace
	lobbyFolder = folder

	-- Build REAL Roblox Terrain Grass meadow (560+ studs away from Battle Island at Z=0!)
	-- Flipping Workspace.Terrain.Decoration = true in Studio makes lush 3D waving grass grow everywhere!
	local terrain = workspace.Terrain
	pcall(function()
		terrain.Decoration = true
	end)
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(102, 146, 56))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(142, 114, 78))

	-- Clear any previous Lobby Terrain block cleanly before refilling
	terrain:FillCylinder(CFrame.new(ORIGIN.X, ORIGIN.Y - 4, ORIGIN.Z), 12, 152, Enum.Material.Air)
	-- Solid flat-topped Grass meadow disc aligned precisely to 4-stud voxel grid
	terrain:FillCylinder(CFrame.new(ORIGIN.X, ORIGIN.Y - 4, ORIGIN.Z), 8, 146, Enum.Material.Grass)

	-- Paint smooth organic dirt courtyards & winding paths directly on Terrain (zero old plastic floors!)
	paintDirtCourtyard(ORIGIN + Vector3.new(0, 0, -10), 20)
	paintDirtCourtyard(ORIGIN + Vector3.new(0, 0, 56), 16)
	for _, pDef in LOBBY_PATHS do
		paintWindingDirtPath(ORIGIN + pDef.Start, ORIGIN + pDef.End, pDef.Width, pDef.SwayAmp, pDef.SwayFreq)
	end

	-- Slice any stray terrain voxels above Y=120.0 so the meadow stays laser-flat
	terrain:FillCylinder(CFrame.new(ORIGIN.X, ORIGIN.Y + 6.5, ORIGIN.Z), 12.0, 152, Enum.Material.Air)

	-- Measure the ACTUAL rendered Terrain surface Y (smooth voxels sit ~2 studs above ORIGIN.Y!)
	local surfRay = RaycastParams.new()
	surfRay.FilterType = Enum.RaycastFilterType.Include
	surfRay.FilterDescendantsInstances = { terrain }
	local surfHit = workspace:Raycast(Vector3.new(ORIGIN.X, ORIGIN.Y + 24, ORIGIN.Z), Vector3.new(0, -48, 0), surfRay)
	local surfaceY = if surfHit then surfHit.Position.Y else (ORIGIN.Y + 2.0)
	local baseOrigin = Vector3.new(ORIGIN.X, surfaceY, ORIGIN.Z)

	-- Thin invisible safety floor tucked just below the rendered grass surface (zero visible floor clutter!)
	local safetyFloor = makePart(folder, "LobbySafetyFloor", Vector3.new(1.0, 290, 290), CFrame.new(baseOrigin + Vector3.new(0, -0.55, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, true, 1)
	safetyFloor.CanQuery = false
	safetyFloor.CanTouch = false
	safetyFloor.CastShadow = false

	-- Center (North): Main Match Arena Warp Gate (enlarged ~18%!)
	buildArenaWarpGate(folder, baseOrigin + LobbyConfig.ZONES.Play.Offset)

	-- Right beside Main Gate (shifted further right): Emerald Practice Solo Warp Gate!
	buildPracticeWarpGate(folder, baseOrigin + LobbyConfig.ZONES.Practice.Offset, -36)

	-- Left beside Main Gate (mirrors Practice Gate): Interactive Boom Squad Lucky Spin Wheel!
	buildLuckyWheel(folder, baseOrigin + LobbyConfig.ZONES.LuckyWheel.Offset, 36)

	-- LEFT SIDE: Enlarged Weapon Shop & VIP Wardrobe cleanly balancing the Right Side (Skin Shop removed!)
	local weaponPos = baseOrigin + LobbyConfig.ZONES.WeaponShop.Offset
	local weaponStall, weaponCF = buildMarketStall(
		folder,
		weaponPos,
		76,
		"WeaponShop",
		"ร้านค้าอาวุธ",
		ROYAL_BURGUNDY,
		ROYAL_GOLD_BRIGHT,
		Color3.fromRGB(255, 172, 68)
	)
	populateWeaponStall(weaponStall, weaponCF)
	-- Scale Weapon Shop ~30% larger, seat flush onto the meadow, and clear 3D grass under its enlarged deck & Aura Ring!
	pcall(function()
		weaponStall:ScaleTo(1.30)
	end)
	local wMinB = getModelWorldBounds(weaponStall)
	local wDy = weaponPos.Y - wMinB.Y
	if math.abs(wDy) > 0.01 then
		weaponStall:PivotTo(weaponStall:GetPivot() + Vector3.new(0, wDy, 0))
	end
	paintFlatGroundOBB(weaponCF * CFrame.new(-2.6, 0, 3.6), 27.5, 20.5)
	if zonePads.WeaponShop then
		paintFlatGroundCircle(zonePads.WeaponShop.Position, 9.2)
	end

	buildChangingRoom(folder, baseOrigin + LobbyConfig.ZONES.Wardrobe.Offset, 108)

	-- RIGHT SIDE: Rank Leaderboard Billboard & Champion 1-2-3 Monument Podium together!
	buildJumboLeaderboard(folder, baseOrigin + LobbyConfig.ZONES.Leaderboard.Offset, -76)

	buildChampionPodium(folder, baseOrigin + PODIUM_OFFSET, -112)
	updatePodiumStatues(LobbyConfig.MOCK_LEADERBOARD)

	-- Automatically clone & arrange custom Toolbox trees from Workspace.LobbyTemplates (never blocking paths/shops/spawn/board!)
	local treeCount = arrangeTemplateTrees(folder, baseOrigin)
	local flowerCount = buildPastelFlowers(folder, baseOrigin)
	buildWoodenFence(folder, baseOrigin)
	buildMeadowAtmosphereFX(folder, baseOrigin)

	spawnCF = CFrame.new(baseOrigin + Vector3.new(0, 3.2, 56), baseOrigin + Vector3.new(0, 3.2, -90))
	print(string.format("[BoomSquad] LobbyMap built: %d children (%d trees, %d pastel flowers, surfaceY=%.2f) at %s", #folder:GetChildren(), treeCount, flowerCount, surfaceY, tostring(baseOrigin)))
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

	local soloText = if soloCd
		then string.format("2/4/8 • รอ %d คน (%ds)", soloTotal, soloCd)
		else string.format("2/4/8 • ในคิว %d คน", soloTotal)
	for _, lbl in (queueLabels.solo or {}) do
		lbl.Text = soloText
	end

	local teamText = if teamCd
		then string.format("2v2/3v3/4v4 • รอ %d คน (%ds)", teamTotal, teamCd)
		else string.format("2v2/3v3/4v4 • ในคิว %d คน", teamTotal)
	for _, lbl in (queueLabels.team or {}) do
		lbl.Text = teamText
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
			then Color3.fromRGB(196, 146, 22)   -- Gold (สีทอง)
			elseif i == 2 then Color3.fromRGB(132, 144, 162) -- Silver (สีเงิน)
			elseif i == 3 then Color3.fromRGB(154, 86, 42)   -- Copper/Bronze (สีทองแดง)
			else Color3.fromRGB(62, 82, 122)
		row.BorderSizePixel = 0
		row.Parent = rows
		UITheme.addCorner(row, UITheme.Radii.Small)
		if i <= 3 then
			UITheme.addStroke(row, if i == 1 then Color3.fromRGB(255, 224, 92) elseif i == 2 then Color3.fromRGB(234, 242, 252) else Color3.fromRGB(238, 162, 104), 2.5, 0.12)
		end

		local function addCell(text: string, x: number, w: number, color: Color3, align: Enum.TextXAlignment?, size: number?)
			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromScale(x, 0)
			lbl.Size = UDim2.fromScale(w, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = UITheme.Fonts.Display
			lbl.TextSize = size or 26
			lbl.TextColor3 = color
			lbl.TextStrokeColor3 = Color3.fromRGB(18, 20, 28)
			lbl.TextStrokeTransparency = 0.25
			lbl.TextXAlignment = align or Enum.TextXAlignment.Center
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.Text = text
			lbl.Parent = row
		end

		local rankBadge = if i == 1 then "1st" elseif i == 2 then "2nd" elseif i == 3 then "3rd" else ("#" .. tostring(i))
		local badgeColor = if i == 1
			then Color3.fromRGB(255, 236, 128)
			elseif i == 2 then Color3.fromRGB(242, 248, 255)
			elseif i == 3 then Color3.fromRGB(255, 202, 152)
			else UITheme.Colors.TextPrimary
		addCell(rankBadge, 0.02, 0.08, badgeColor, Enum.TextXAlignment.Center, 26)
		local displayName = if e.IsBot then (e.Name .. " [AI]") else e.Name
		addCell(displayName, 0.11, 0.34, if e.IsBot then Color3.fromRGB(242, 232, 214) else Color3.fromRGB(168, 248, 178), Enum.TextXAlignment.Left, 26)
		addCell(e.RankThai or "บรอนซ์", 0.46, 0.18, e.RankColor or UITheme.Colors.TextPrimary, Enum.TextXAlignment.Center, 24)
		addCell(tostring(e.RankPoints or 0), 0.65, 0.13, UITheme.Colors.AccentGold, Enum.TextXAlignment.Center, 26)
		addCell(tostring(e.Wins or 0), 0.79, 0.09, UITheme.Colors.TextPrimary, Enum.TextXAlignment.Center, 25)
		addCell(tostring(e.Coins or 0), 0.89, 0.10, Color3.fromRGB(255, 224, 118), Enum.TextXAlignment.Center, 24)
	end

	-- Mirror Top 1-2-3 live onto the Olympic monument podium!
	updatePodiumStatues(entries)
end

return LobbyBuilder
