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
local WeaponModels = require(ReplicatedStorage.Shared.WeaponModels)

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

-- Reusable cool color-matched showcase aura (soft PointLight + skin sparkles + optional subtle mist!)
local function attachShowcaseSkinAura(host: BasePart, primaryCol: Color3, accentCol: Color3, isHero: boolean?, quietMode: boolean?)
	if host:FindFirstChild("ShowcaseSkinAuraLight") or host:FindFirstChild("ShowcaseSkinSparkles") then
		return
	end
	if not quietMode or isHero then
		local pl = Instance.new("PointLight")
		pl.Name = "ShowcaseSkinAuraLight"
		pl.Color = accentCol
		pl.Brightness = if quietMode then 0.55 elseif isHero then 1.5 else 0.78
		pl.Range = if quietMode then 7.0 elseif isHero then 14 else 7.5
		pl.Parent = host
	end

	local spark = Instance.new("ParticleEmitter")
	spark.Name = "ShowcaseSkinSparkles"
	spark.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	spark.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, accentCol),
		ColorSequenceKeypoint.new(0.55, primaryCol),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
	})
	spark.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.04),
		NumberSequenceKeypoint.new(0.28, if quietMode then (if isHero then 0.24 else 0.16) elseif isHero then 0.56 else 0.30),
		NumberSequenceKeypoint.new(0.75, if quietMode then 0.10 elseif isHero then 0.28 else 0.16),
		NumberSequenceKeypoint.new(1, 0),
	})
	spark.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, if quietMode then 0.35 else 0.08),
		NumberSequenceKeypoint.new(0.82, if quietMode then 0.55 else 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	spark.LightEmission = if quietMode then 0.65 else 1
	spark.Rate = if quietMode then (if isHero then 5 else 2.5) elseif isHero then 14 else 6
	spark.Lifetime = NumberRange.new(if isHero then 1.0 else 0.75, if isHero then 1.6 else 1.2)
	spark.Speed = NumberRange.new(if quietMode then 0.4 elseif isHero then 1.4 else 0.7, if quietMode then 1.1 elseif isHero then 3.2 else 1.6)
	spark.EmissionDirection = Enum.NormalId.Top
	spark.SpreadAngle = Vector2.new(if isHero then 42 else 180, if isHero then 42 else 180)
	spark.Parent = host

	if isHero and not quietMode then
		local mist = Instance.new("ParticleEmitter")
		mist.Name = "ShowcaseSkinMist"
		mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
		mist.Color = ColorSequence.new(accentCol, primaryCol)
		mist.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(0.5, 2.1),
			NumberSequenceKeypoint.new(1, 3.2),
		})
		mist.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.32, 0.82),
			NumberSequenceKeypoint.new(1, 1),
		})
		mist.LightEmission = 0.9
		mist.Rate = 4
		mist.Lifetime = NumberRange.new(1.3, 2.1)
		mist.Speed = NumberRange.new(0.7, 1.5)
		mist.SpreadAngle = Vector2.new(180, 180)
		mist.Parent = host
	end
end

-- Oversized Cartoon Boom Squad Grenade Monument dressed in a REAL in-game weapon skin!
local function buildGiantGrenadePost(parent: Instance, baseCF: CFrame, skinId: string, scale: number)
	local skin = LobbyConfig.findById(LobbyConfig.WEAPON_SHOP_CATALOG, skinId)
	local primaryCol = if skin then skin.Primary else Color3.fromRGB(56, 66, 92)
	local accentCol = if skin then skin.Accent else Color3.fromRGB(72, 238, 255)
	local trimCol = if skin and skin.Trim then skin.Trim else LAUNCH_SLATE

	local g = Instance.new("Model")
	g.Name = "GiantGrenadeMonument_" .. skinId
	g.Parent = parent

	-- Stepped launch pedestal + cradle socket dressed in the skin's accent!
	makePart(g, "GrBase", Vector3.new(4.8, 1.15, 4.8), CFrame.new(0, 0.58, 0), trimCol, Enum.Material.SmoothPlastic)
	makePart(g, "GrBaseTrim", Vector3.new(4.3, 0.34, 4.3), CFrame.new(0, 1.28, 0), accentCol, Enum.Material.Neon, Enum.PartType.Block, false)
	makePart(g, "GrColumn", Vector3.new(2.2, 2.8, 2.2), CFrame.new(0, 2.55, 0), trimCol, Enum.Material.SmoothPlastic)
	local collarGlow = makePart(g, "GrGlowRing", Vector3.new(0.32, 3.2, 3.2), CFrame.new(0, 3.65, 0) * CFrame.Angles(0, 0, math.rad(90)), accentCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	collarGlow.CastShadow = false

	-- Glossy oval segmented grenade body dressed in real skin colors
	local bodyCenter = Vector3.new(0, 6.9, 0)
	local shell = makeEllipsoid(g, "GrBody", Vector3.new(4.6, 5.8, 4.6), CFrame.new(bodyCenter), primaryCol, Enum.Material.SmoothPlastic, false)
	shell.CastShadow = true
	makePart(g, "GrBandMid", Vector3.new(0.62, 4.78, 4.78), CFrame.new(bodyCenter) * CFrame.Angles(0, 0, math.rad(90)), accentCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	makePart(g, "GrBandLo", Vector3.new(0.45, 4.15, 4.15), CFrame.new(bodyCenter + Vector3.new(0, -1.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(g, "GrBandHi", Vector3.new(0.45, 4.15, 4.15), CFrame.new(bodyCenter + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	-- Glowing equatorial indicator dots around the grenade band
	for di = 0, 5 do
		local ang = (di / 6) * math.pi * 2
		local dot = makeEllipsoid(g, "GrDot" .. di, Vector3.new(0.55, 0.55, 0.55), CFrame.new(bodyCenter + Vector3.new(math.cos(ang) * 2.38, 0, math.sin(ang) * 2.38)), accentCol, Enum.Material.Neon, false)
		dot.CastShadow = false
	end

	-- Heavy armored fuse neck + safety lever spoon + big glowing pull-pin ring!
	makePart(g, "GrNeck", Vector3.new(1.3, 1.9, 1.9), CFrame.new(0, 10.1, 0) * CFrame.Angles(0, 0, math.rad(90)), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(g, "GrCap", Vector3.new(0.75, 2.35, 2.35), CFrame.new(0, 10.95, 0) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_CREAM, Enum.Material.Metal, Enum.PartType.Cylinder, false)
	local fuseGlow = makeEllipsoid(g, "GrFuseTip", Vector3.new(1.05, 0.72, 1.05), CFrame.new(0, 11.45, 0), accentCol, Enum.Material.Neon, false)
	fuseGlow.CastShadow = false
	makePart(g, "GrSpoonTop", Vector3.new(1.4, 0.36, 0.75), CFrame.new(1.25, 10.85, 0) * CFrame.Angles(0, 0, math.rad(-20)), LAUNCH_CREAM, Enum.Material.Metal, Enum.PartType.Block, false)
	makePart(g, "GrSpoonArm", Vector3.new(0.36, 3.8, 0.72), CFrame.new(2.55, 8.75, 0) * CFrame.Angles(0, 0, math.rad(14)), LAUNCH_CREAM, Enum.Material.Metal, Enum.PartType.Block, false)
	makePart(g, "GrPinRod", Vector3.new(0.95, 0.24, 0.24), CFrame.new(-1.15, 10.45, 0), accentCol, Enum.Material.Metal, Enum.PartType.Block, false)
	makePart(g, "GrPinRing", Vector3.new(0.28, 1.85, 1.85), CFrame.new(-2.15, 10.25, 0) * CFrame.Angles(0, math.rad(90), 0), accentCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	makePart(g, "GrPinHole", Vector3.new(0.34, 1.05, 1.05), CFrame.new(-2.15, 10.25, 0) * CFrame.Angles(0, math.rad(90), 0), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)

	g.WorldPivot = CFrame.new(0, 0, 0)
	pcall(function()
		g:ScaleTo(scale)
	end)
	g:PivotTo(baseCF)
	attachShowcaseSkinAura(shell, primaryCol, accentCol, true)

	if skin then
		makeFloatingTitle(parent, (baseCF * CFrame.new(0, 14.5 * scale, 0.4)).Position, string.format("%s • %d C", skin.Name, skin.Price or 0), accentCol, 10.8, 2.3)
	end
end

-- Oversized Cartoon Boom Squad Slugger Bat Monument dressed in a REAL in-game weapon skin!
local function buildGiantBatPost(parent: Instance, baseCF: CFrame, skinId: string, scale: number, sideSign: number)
	local skin = LobbyConfig.findById(LobbyConfig.WEAPON_SHOP_CATALOG, skinId)
	local primaryCol = if skin then skin.Primary else Color3.fromRGB(58, 172, 252)
	local accentCol = if skin then skin.Accent else Color3.fromRGB(224, 248, 255)
	local trimCol = if skin and skin.Trim then skin.Trim else LAUNCH_SLATE

	local b = Instance.new("Model")
	b.Name = "GiantBatMonument_" .. skinId
	b.Parent = parent

	-- Stepped launch pedestal + angled socket
	makePart(b, "BatBase", Vector3.new(4.6, 1.15, 4.6), CFrame.new(0, 0.58, 0), trimCol, Enum.Material.SmoothPlastic)
	makePart(b, "BatBaseTrim", Vector3.new(4.1, 0.34, 4.1), CFrame.new(0, 1.28, 0), accentCol, Enum.Material.Neon, Enum.PartType.Block, false)
	local glowPad = makePart(b, "BatGlowPad", Vector3.new(0.28, 3.0, 3.0), CFrame.new(0, 1.56, 0) * CFrame.Angles(0, 0, math.rad(90)), accentCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	glowPad.CastShadow = false

	-- Heroic slightly-tilted upright Slugger Bat dressed in real skin colors!
	local batCF = CFrame.new(0, 1.75, 0) * CFrame.Angles(0, 0, math.rad(sideSign * -10))
	makeEllipsoid(b, "BatKnob", Vector3.new(1.75, 0.9, 1.75), batCF * CFrame.new(0, 0.45, 0), accentCol, Enum.Material.Neon, false)
	makePart(b, "BatGrip", Vector3.new(4.0, 1.15, 1.15), batCF * CFrame.new(0, 2.55, 0) * CFrame.Angles(0, 0, math.rad(90)), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	for gi = 0, 2 do
		makePart(b, "BatTape" .. gi, Vector3.new(0.32, 1.26, 1.26), batCF * CFrame.new(0, 1.45 + gi * 1.05, 0) * CFrame.Angles(0, 0, math.rad(90)), accentCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	end
	makeEllipsoid(b, "BatTaper", Vector3.new(2.2, 4.2, 2.2), batCF * CFrame.new(0, 5.4, 0), trimCol, Enum.Material.SmoothPlastic, false)
	local barrel = makePart(b, "BatBarrel", Vector3.new(7.2, 2.85, 2.85), batCF * CFrame.new(0, 9.6, 0) * CFrame.Angles(0, 0, math.rad(90)), primaryCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	barrel.CastShadow = true
	makePart(b, "BatStripe", Vector3.new(1.3, 2.98, 2.98), batCF * CFrame.new(0, 8.8, 0) * CFrame.Angles(0, 0, math.rad(90)), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(b, "BatBandAccent", Vector3.new(0.65, 3.04, 3.04), batCF * CFrame.new(0, 11.4, 0) * CFrame.Angles(0, 0, math.rad(90)), accentCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	local neonBand = makePart(b, "BatNeonBand", Vector3.new(0.45, 3.12, 3.12), batCF * CFrame.new(0, 10.6, 0) * CFrame.Angles(0, 0, math.rad(90)), accentCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	neonBand.CastShadow = false
	makeEllipsoid(b, "BatEndDome", Vector3.new(2.85, 2.2, 2.85), batCF * CFrame.new(0, 13.2, 0), primaryCol, Enum.Material.SmoothPlastic, false)
	local endCap = makeEllipsoid(b, "BatEndCap", Vector3.new(1.2, 0.72, 1.2), batCF * CFrame.new(0, 14.25, 0), accentCol, Enum.Material.Neon, false)
	endCap.CastShadow = false

	b.WorldPivot = CFrame.new(0, 0, 0)
	pcall(function()
		b:ScaleTo(scale)
	end)
	b:PivotTo(baseCF)
	attachShowcaseSkinAura(barrel, primaryCol, accentCol, true)

	if skin then
		makeFloatingTitle(parent, (baseCF * CFrame.new(sideSign * 2.2, 17.5 * scale, 0.4)).Position, string.format("%s • %d C", skin.Name, skin.Price or 0), accentCol, 10.8, 2.3)
	end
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

-- Shared single smooth continuous glowing aura ring (SurfaceGui + UIStroke + rotating UIGradient — zero overlap!)
local function buildShopAuraRing(parent: Instance, hostName: string, centerCF: CFrame, hostSize: number, gradColors: ColorSequence)
	local host = makePart(parent, hostName, Vector3.new(hostSize, 0.08, hostSize), centerCF, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false

	local sg = Instance.new("SurfaceGui")
	sg.Name = "ShopAuraGui"
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(512, 512)
	sg.LightInfluence = 0
	sg.Brightness = 1.6
	sg.Parent = host

	local halo = Instance.new("Frame")
	halo.Name = "AuraHalo"
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.Size = UDim2.fromOffset(428, 428)
	halo.BackgroundTransparency = 1
	halo.Parent = sg
	UITheme.addCorner(halo, UDim.new(0.5, 0))
	local hStroke = UITheme.addStroke(halo, Color3.new(1, 1, 1), 32, 0.56)
	local hGrad = Instance.new("UIGradient")
	hGrad.Name = "AuraGradHalo"
	hGrad.Color = gradColors
	hGrad.Rotation = 0
	hGrad.Parent = hStroke

	local core = Instance.new("Frame")
	core.Name = "AuraCore"
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromOffset(440, 440)
	core.BackgroundTransparency = 1
	core.Parent = sg
	UITheme.addCorner(core, UDim.new(0.5, 0))
	local cStroke = UITheme.addStroke(core, Color3.new(1, 1, 1), 12, 0.0)
	local cGrad = Instance.new("UIGradient")
	cGrad.Name = "AuraGradCore"
	cGrad.Color = gradColors
	cGrad.Rotation = 0
	cGrad.Parent = cStroke
	return host
end

-- Pending Lobby weapon displays waiting for WeaponMeshesReady & SkinMeshesReady so they show real Blender Skin v2 GLBs!
local pendingWeaponDisplays: { any } = {}

-- Spawns a REAL in-game 3D skinned weapon using WeaponModels.buildGeometry + subtle shop-friendly aura!
local function buildRealWeaponDisplay(parent: Instance, targetCF: CFrame, weaponId: string, skinId: string, scale: number, isHero: boolean?, skipQueue: boolean?): Model
	local skin = LobbyConfig.findById(LobbyConfig.WEAPON_SHOP_CATALOG, skinId) or LobbyConfig.WEAPON_SHOP_CATALOG[1]
	local wm = Instance.new("Model")
	wm.Name = "ShowcaseWeapon_" .. weaponId .. "_" .. skinId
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
	wm.Parent = parent

	pcall(function()
		WeaponModels.buildGeometry(wm, piv, weaponId, skin, true)
	end)
	for _, d in wm:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = true
		end
	end
	wm.WorldPivot = CFrame.new()
	pcall(function()
		wm:ScaleTo(scale)
	end)
	wm:PivotTo(targetCF)
	attachShowcaseSkinAura(piv, skin.Primary or Color3.fromRGB(255, 212, 68), skin.Accent or Color3.fromRGB(255, 238, 128), isHero == true, true)
	if not skipQueue and not (ReplicatedStorage:GetAttribute("WeaponMeshesReady") == true and ReplicatedStorage:GetAttribute("SkinMeshesReady") == true) then
		table.insert(pendingWeaponDisplays, {
			parent = parent,
			weaponId = weaponId,
			skinId = skinId,
			scale = scale,
			isHero = isHero,
			model = wm,
			pivot = piv,
		})
	end
	return wm
end

-- War-base stacked khaki sandbag barricade prop
local function buildSandbagWall(parent: Instance, baseCF: CFrame, cols: number, rows: number)
	local bagCols = { Color3.fromRGB(168, 148, 108), Color3.fromRGB(152, 134, 96), Color3.fromRGB(182, 162, 118) }
	for r = 0, rows - 1 do
		local count = cols - (r % 2)
		for c = 0, count - 1 do
			local x = (c - (count - 1) * 0.5) * 2.15
			local y = 0.45 + r * 0.78
			local col = bagCols[((r + c) % #bagCols) + 1]
			makeEllipsoid(parent, "Sandbag_" .. r .. "_" .. c, Vector3.new(2.35, 0.96, 1.35), baseCF * CFrame.new(x, y, 0), col, Enum.Material.Fabric, true)
		end
	end
end

local function populateWeaponStall(stall: Model, baseCF: CFrame)
	-- Bright tactical armory counter + cheerful Boom soldier shopkeeper (shifted right so center pegboard stays clear!)
	makePart(stall, "Counter", Vector3.new(8.6, 3.0, 2.8), baseCF * CFrame.new(4.5, 2.25, 3.2), Color3.fromRGB(242, 138, 38), Enum.Material.SmoothPlastic)
	makePart(stall, "CounterStripe", Vector3.new(8.75, 0.50, 2.95), baseCF * CFrame.new(4.5, 1.40, 3.2), Color3.fromRGB(48, 56, 72), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(stall, "CounterTop", Vector3.new(9.2, 0.40, 3.2), baseCF * CFrame.new(4.5, 3.90, 3.2), Color3.fromRGB(214, 220, 230), Enum.Material.SmoothPlastic)
	buildBlockyFigure(stall, baseCF * CFrame.new(5.1, 0.75, 0.3), Color3.fromRGB(242, 108, 48), Color3.fromRGB(54, 64, 86), Color3.fromRGB(252, 214, 138), true, "knight")
	-- Cute cash register + gold coins + live Skin v2 Grenade display seated cleanly on the counter!
	makePart(stall, "RegBase", Vector3.new(1.7, 0.95, 1.3), baseCF * CFrame.new(7.2, 4.55, 3.2), Color3.fromRGB(62, 168, 248), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(stall, "RegTop", Vector3.new(1.35, 0.85, 0.75), baseCF * CFrame.new(7.2, 5.25, 2.9), Color3.fromRGB(255, 222, 68), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	for i = 0, 2 do
		makePart(stall, "Coin" .. i, Vector3.new(0.24, 0.72, 0.72), baseCF * CFrame.new(3.5 + i * 0.85, 4.22, 3.5) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 200, 48), Enum.Material.Metal, Enum.PartType.Cylinder, false)
	end
	buildRealWeaponDisplay(stall, baseCF * CFrame.new(1.5, 4.95, 3.2) * CFrame.Angles(0, math.rad(-22), 0), "Grenade", "dino_fossil", 0.78, true)

	-- High-contrast Tactical Armory Pegboard Wall showcasing 6 REAL in-game Skin v2 weapons!
	makePart(stall, "PegBoard", Vector3.new(17.6, 7.8, 0.38), baseCF * CFrame.new(0, 5.85, -4.75), Color3.fromRGB(28, 34, 50), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(stall, "PegTrimTop", Vector3.new(18.0, 0.34, 0.46), baseCF * CFrame.new(0, 9.80, -4.75), Color3.fromRGB(242, 186, 48), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(stall, "PegTrimBot", Vector3.new(18.0, 0.28, 0.46), baseCF * CFrame.new(0, 1.88, -4.75), Color3.fromRGB(238, 118, 42), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	local ledTop = makePart(stall, "PegLEDTop", Vector3.new(17.0, 0.16, 0.22), baseCF * CFrame.new(0, 9.48, -4.48), Color3.fromRGB(255, 224, 142), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	ledTop.CastShadow = false

	-- Clean 2x3 Armory Wall Grid (spacious horizontal spacing, lower row lifted above counter top!)
	local wallShows = {
		-- Upper Row: 3 hero silhouettes cleanly below string bulbs
		{ X = -5.8, Y = 7.55, Wep = "Bazooka", Skin = "dino_fossil", Scale = 0.72, Yaw = 0, Roll = 6 },
		{ X = 0.0, Y = 7.55, Wep = "Grenade", Skin = "cyber_arcade", Scale = 0.96, Yaw = -12, Roll = 0 },
		{ X = 5.8, Y = 7.55, Wep = "Bat", Skin = "kitsune_shrine", Scale = 0.72, Yaw = 0, Roll = -10 },
		-- Lower Row: raised cleanly above Counter & Hero Pedestal
		{ X = -5.8, Y = 4.95, Wep = "AirDrop", Skin = "steam_clockwork", Scale = 0.76, Yaw = -14, Roll = 0 },
		{ X = 0.0, Y = 5.20, Wep = "HomingRocket", Skin = "deep_kraken", Scale = 0.70, Yaw = 0, Roll = 6 },
		{ X = 5.8, Y = 5.00, Wep = "ClusterBomb", Skin = "pharaoh_dune", Scale = 0.80, Yaw = 14, Roll = 0 },
	}
	for i, ws in wallShows do
		makePart(stall, "PegMount" .. i, Vector3.new(3.8, 0.18, 0.85), baseCF * CFrame.new(ws.X, ws.Y - 1.08, -4.25), Color3.fromRGB(62, 72, 98), Enum.Material.Metal, Enum.PartType.Block, false)
		buildRealWeaponDisplay(
			stall,
			baseCF * CFrame.new(ws.X, ws.Y, -3.72) * CFrame.Angles(0, math.rad(ws.Yaw), math.rad(ws.Roll)),
			ws.Wep,
			ws.Skin,
			ws.Scale
		)
	end

	-- Hero front-left showcase pedestal (sleeker height + clean cyan trim + angled Starlight Mecha Bazooka floating clear above!)
	makePart(stall, "HeroPedBase", Vector3.new(4.2, 1.8, 2.8), baseCF * CFrame.new(-5.1, 1.65, 3.2), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(stall, "HeroPedGlow", Vector3.new(4.4, 0.18, 3.0), baseCF * CFrame.new(-5.1, 2.64, 3.2), Color3.fromRGB(78, 212, 238), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(stall, "HeroPedNeon", Vector3.new(4.48, 0.10, 3.08), baseCF * CFrame.new(-5.1, 2.52, 3.2), Color3.fromRGB(86, 240, 255), Enum.Material.Neon, Enum.PartType.Block, false)
	buildRealWeaponDisplay(stall, baseCF * CFrame.new(-5.1, 4.15, 3.2) * CFrame.Angles(0, math.rad(-20), math.rad(12)), "Bazooka", "cosmic_mecha", 0.84, true)

	-- Balanced warm armory lighting (eliminates blinding yellow/white bloom blowout so Skin v2 textures stay crisp!)
	local armoryLightHost = makePart(stall, "ArmoryLightHost", Vector3.new(0.4, 0.4, 0.4), baseCF * CFrame.new(0, 7.6, 0.5), Color3.fromRGB(255, 198, 128), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	armoryLightHost.CanQuery = false
	local al = Instance.new("PointLight")
	al.Color = Color3.fromRGB(255, 224, 178)
	al.Brightness = 0.85
	al.Range = 24
	al.Parent = armoryLightHost

	local emberHost = makePart(stall, "ArmoryEmberFX", Vector3.new(16, 2.5, 8), baseCF * CFrame.new(0, 2.4, 3.5), Color3.fromRGB(255, 152, 42), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	emberHost.CanQuery = false
	local em = Instance.new("ParticleEmitter")
	em.Name = "ArmoryEmbers"
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new(Color3.fromRGB(255, 212, 68), Color3.fromRGB(255, 92, 42))
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.06), NumberSequenceKeypoint.new(0.3, 0.26), NumberSequenceKeypoint.new(1, 0) })
	em.LightEmission = 0.75
	em.Rate = 7
	em.Lifetime = NumberRange.new(1.2, 2.1)
	em.Speed = NumberRange.new(1.0, 2.4)
	em.EmissionDirection = Enum.NormalId.Top
	em.SpreadAngle = Vector2.new(24, 24)
	em.Parent = emberHost

	-- EXTERIOR WAR-ZONE FLANKS (pushed generously outside walls & pillars — zero clipping!)
	-- Left flank: Tactical sandbags + aligned weapon A-rack with proportioned Bats & Clockwork Bazooka
	buildSandbagWall(stall, baseCF * CFrame.new(-14.6, 0, 6.6) * CFrame.Angles(0, math.rad(22), 0), 3, 2)
	local rackCF = baseCF * CFrame.new(-15.4, 0, 2.4) * CFrame.Angles(0, math.rad(-22), 0)
	makePart(stall, "RackBase", Vector3.new(6.0, 0.45, 2.0), rackCF * CFrame.new(0, 0.22, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(stall, "RackBar", Vector3.new(5.6, 0.34, 0.34), rackCF * CFrame.new(0, 2.75, 0), Color3.fromRGB(242, 162, 42), Enum.Material.SmoothPlastic)
	makePart(stall, "RackLegL", Vector3.new(0.45, 3.4, 0.45), rackCF * CFrame.new(-2.55, 1.7, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(stall, "RackLegR", Vector3.new(0.45, 3.4, 0.45), rackCF * CFrame.new(2.55, 1.7, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	buildRealWeaponDisplay(stall, rackCF * CFrame.new(-1.75, 3.75, 0.2) * CFrame.Angles(0, 0, math.rad(82)), "Bat", "kitsune_shrine", 0.78)
	buildRealWeaponDisplay(stall, rackCF * CFrame.new(-0.15, 3.75, 0.2) * CFrame.Angles(0, 0, math.rad(88)), "Bat", "deep_kraken", 0.78)
	-- Stand Clockwork Brass Bazooka upright clearly separated from the left pillar!
	buildRealWeaponDisplay(stall, rackCF * CFrame.new(1.55, 3.85, 0.25) * CFrame.Angles(math.rad(-8), math.rad(-78), math.rad(76)), "Bazooka", "steam_clockwork", 0.66, true)

	buildWoodenCrate(stall, baseCF * CFrame.new(-15.0, 1.35, -2.8) * CFrame.Angles(0, math.rad(14), 0), 2.7)
	buildWoodenCrate(stall, baseCF * CFrame.new(-15.2, 3.6, -2.8) * CFrame.Angles(0, math.rad(-8), 0), 2.1)
	buildBarrel(stall, (baseCF * CFrame.new(-17.4, 0, -0.4)).Position, 1.0)
	-- Red explosive war hazard barrel!
	local expBarrel = makePart(stall, "HazardDrum", Vector3.new(3.0, 2.2, 2.2), baseCF * CFrame.new(-13.4, 1.5, -5.8) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(224, 52, 42), Enum.Material.Metal, Enum.PartType.Cylinder)
	expBarrel.CastShadow = true
	makePart(stall, "HazardBand", Vector3.new(0.65, 2.32, 2.32), baseCF * CFrame.new(-13.4, 1.5, -5.8) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)

	-- Right flank: Sandbag barricade + Standing Artillery Rocket showcase (clearly outside right pillar!)
	buildSandbagWall(stall, baseCF * CFrame.new(14.6, 0, 6.6) * CFrame.Angles(0, math.rad(-22), 0), 3, 2)
	makePart(stall, "ArtilleryPed", Vector3.new(3.8, 1.2, 3.8), baseCF * CFrame.new(15.2, 0.6, 1.6), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(stall, "ArtilleryGlow", Vector3.new(4.0, 0.20, 4.0), baseCF * CFrame.new(15.2, 1.26, 1.6), Color3.fromRGB(245, 128, 46), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	buildRealWeaponDisplay(stall, baseCF * CFrame.new(15.2, 3.65, 1.6) * CFrame.Angles(math.rad(-8), math.rad(-32), math.rad(74)), "HomingRocket", "dino_fossil", 0.88, true)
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
	makePart(m, "BackAccent", Vector3.new(10.6, 8.2, 0.25), baseCF * CFrame.new(0, 5.75, -3.88), Color3.fromRGB(246, 236, 255), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	-- Bright VIP studio light bars framing the interior backdrop!
	for _, bx in { -4.6, 4.6 } do
		local bar = makePart(m, "StudioBar" .. bx, Vector3.new(0.28, 7.2, 0.26), baseCF * CFrame.new(bx, 5.7, -3.68), if bx < 0 then Color3.fromRGB(255, 138, 212) else podMint, Enum.Material.Neon, Enum.PartType.Block, false)
		bar.CastShadow = false
	end
	-- Interior VIP dressing curtain tucked neatly on the left side + glowing runway carpet inside!
	makePart(m, "CurtainL", Vector3.new(2.2, 8.4, 0.48), baseCF * CFrame.new(-3.8, 5.2, 2.6), Color3.fromRGB(224, 108, 198), Enum.Material.Fabric, Enum.PartType.Block, false)
	makePart(m, "RunwayStrip", Vector3.new(4.2, 0.12, 7.6), baseCF * CFrame.new(0, 0.78, 0.2), Color3.fromRGB(255, 184, 224), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	-- Center interior VIP showcase mannequin wearing Knight Hero outfit!
	makePart(m, "InPed", Vector3.new(2.8, 0.85, 2.8), baseCF * CFrame.new(0, 1.18, -1.6), Color3.fromRGB(255, 218, 242), Enum.Material.SmoothPlastic)
	makePart(m, "InPedGlow", Vector3.new(3.0, 0.20, 3.0), baseCF * CFrame.new(0, 1.66, -1.6), podMint, Enum.Material.Neon, Enum.PartType.Block, false)
	buildBlockyFigure(m, baseCF * CFrame.new(0, 1.78, -1.6), Color3.fromRGB(255, 206, 62), Color3.fromRGB(68, 82, 118), Color3.fromRGB(252, 224, 192), true, "crown")

	-- Twin exterior glamorous fashion pedestals flanking the entrance (clean clearance from wall!)
	local extOutfits = {
		{ X = -9.4, Z = 2.8, Ped = Color3.fromRGB(255, 186, 224), Glow = Color3.fromRGB(255, 118, 198), Shirt = Color3.fromRGB(244, 92, 138), Pants = Color3.fromRGB(78, 42, 68), Hat = "crown" },
		{ X = -9.2, Z = -2.2, Ped = Color3.fromRGB(196, 234, 255), Glow = podMint, Shirt = Color3.fromRGB(132, 82, 242), Pants = Color3.fromRGB(58, 42, 108), Hat = "wizard" },
	}
	for i, eo in extOutfits do
		makePart(m, "ExtPed" .. i, Vector3.new(3.2, 1.15, 3.2), baseCF * CFrame.new(eo.X, 0.58, eo.Z), eo.Ped, Enum.Material.SmoothPlastic)
		makePart(m, "ExtPedGlow" .. i, Vector3.new(3.45, 0.24, 3.45), baseCF * CFrame.new(eo.X, 1.24, eo.Z), eo.Glow, Enum.Material.Neon, Enum.PartType.Block, false)
		buildBlockyFigure(m, baseCF * CFrame.new(eo.X, 1.38, eo.Z) * CFrame.Angles(0, math.rad(16), 0), eo.Shirt, eo.Pants, Color3.fromRGB(252, 244, 236), true, eo.Hat)
	end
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
	for _, s in { -1, 1 } do
		buildLaunchBeacon(m, baseCF * CFrame.new(s * 5.2, 13.5, 1.2), if s == -1 then Color3.fromRGB(255, 128, 212) else podMint, 0.72)
	end
	local topStar = makePart(m, "VIPStarGem", Vector3.new(2.2, 2.2, 2.2), baseCF * CFrame.new(0, 15.2, 0.2) * CFrame.Angles(math.rad(35), math.rad(45), math.rad(25)), Color3.fromRGB(255, 132, 214), Enum.Material.Neon, Enum.PartType.Block, false)
	topStar.CastShadow = false
	buildStringBulbRow(m, baseCF, 10.8, 10.0, 5.5, LAUNCH_SUN, podMint)

	-- Soft glamorous pink/cyan studio lighting + rising pastel sparkles inside the pod!
	local studLightHost = makePart(m, "StudioLightHost", Vector3.new(0.4, 0.4, 0.4), baseCF * CFrame.new(0, 7.6, 1.0), Color3.fromRGB(255, 188, 232), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	studLightHost.CanQuery = false
	local sl = Instance.new("PointLight")
	sl.Color = Color3.fromRGB(255, 208, 242)
	sl.Brightness = 1.9
	sl.Range = 24
	sl.Parent = studLightHost

	local glamEm = Instance.new("ParticleEmitter")
	glamEm.Name = "WardrobeSparkles"
	glamEm.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	glamEm.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 148, 224)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 242, 168)),
		ColorSequenceKeypoint.new(1, podMint),
	})
	glamEm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.3, 0.56), NumberSequenceKeypoint.new(1, 0) })
	glamEm.LightEmission = 1
	glamEm.Rate = 18
	glamEm.Lifetime = NumberRange.new(1.3, 2.2)
	glamEm.Speed = NumberRange.new(1.2, 2.8)
	glamEm.EmissionDirection = Enum.NormalId.Top
	glamEm.SpreadAngle = Vector2.new(30, 30)
	glamEm.Parent = studLightHost

	-- Cute stool + grounded Hollywood-bulb standing mirror outside right!
	makePart(m, "VanityStool", Vector3.new(1.8, 1.5, 1.8), baseCF * CFrame.new(-3.0, 1.5, -1.2), Color3.fromRGB(255, 152, 198), Enum.Material.SmoothPlastic)
	local mirrorCF = baseCF * CFrame.new(9.6, 0, 2.6) * CFrame.Angles(0, math.rad(-22), 0)
	makePart(m, "MirrorStand", Vector3.new(4.8, 0.65, 2.6), mirrorCF * CFrame.new(0, 0.32, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(m, "MirrorStandGlow", Vector3.new(5.0, 0.20, 2.8), mirrorCF * CFrame.new(0, 0.72, 0), Color3.fromRGB(255, 138, 212), Enum.Material.Neon, Enum.PartType.Block, false)
	local mBodyCF = mirrorCF * CFrame.new(0, 4.75, 0) * CFrame.Angles(math.rad(-6), 0, 0)
	makePart(m, "MirrorFrame", Vector3.new(4.2, 7.8, 0.55), mBodyCF, podCream, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(m, "MirrorGlass", Vector3.new(3.2, 6.8, 0.25), mBodyCF * CFrame.new(0, 0, 0.2), Color3.fromRGB(196, 236, 255), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	for _, bx in { -1.85, 1.85 } do
		for _, by in { -2.6, 0, 2.6 } do
			makeEllipsoid(m, "MBulb", Vector3.new(0.45, 0.45, 0.45), mBodyCF * CFrame.new(bx, by, 0.34), Color3.fromRGB(255, 246, 178), Enum.Material.Neon, false)
		end
	end

	makeFloatingTitle(m, (baseCF * CFrame.new(0, 18.8, 1.2)).Position, "ห้องแต่งตัว VIP", Color3.fromRGB(255, 228, 62), 16.5, 4.4)

	local pad = buildAuraPad(m, "WardrobePad", baseCF * CFrame.new(0, 0.08, 10.6), 3.8, Color3.fromRGB(196, 124, 255))
	zonePads.Wardrobe = pad

	local anchor = makePart(m, "WardrobePrompt", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.2, 10.6), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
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
	paintFlatGroundCircle((baseCF * CFrame.new(0, 0, 2.0)).Position, 24.5)
	-- Smooth single flowing Glam Runway Aura Ring surrounding enlarged Wardrobe + mannequins + mirror + [E] pad!
	buildShopAuraRing(
		m,
		"WardrobeAuraRing",
		baseCF * CFrame.new(0, 0.14, 2.0),
		43.0,
		ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 118, 198)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(178, 102, 255)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(68, 224, 255)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(108, 246, 198)),
			ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 118, 198)),
		})
	)
end

-- ==========================================================
-- Showcase Legendary Weapon Skin Torpedo Towers (Top 2 Most Expensive Skins in LobbyConfig!)
-- ==========================================================
local function buildGalaxySkinTorpedo(parent: Instance, baseCF: CFrame)
	-- Flagship Skin v2: cosmic_mecha ("อัศวินอวกาศ" • 1,580 C / 599 R$)
	local skin = LobbyConfig.findById(LobbyConfig.WEAPON_SHOP_CATALOG, "cosmic_mecha")
	local voidCol = if skin and skin.Primary then skin.Primary else Color3.fromRGB(234, 242, 255)
	local cyanCol = if skin and skin.Accent then skin.Accent else Color3.fromRGB(86, 240, 255)
	local violetCol = if skin and skin.Trim then skin.Trim else Color3.fromRGB(255, 72, 214)
	local slate = Color3.fromRGB(34, 42, 74)
	local titleText = if skin then string.format("★ %s • %d C", skin.Name, skin.Price or 0) else "★ อัศวินอวกาศ • 1,580 C"

	makePart(parent, "GxBase", Vector3.new(5.4, 1.15, 5.4), baseCF * CFrame.new(0, 0.58, 0), slate, Enum.Material.SmoothPlastic)
	makePart(parent, "GxBaseTrim", Vector3.new(4.9, 0.34, 4.9), baseCF * CFrame.new(0, 1.28, 0), cyanCol, Enum.Material.Neon, Enum.PartType.Block, false)
	makeEllipsoid(parent, "GxTailTaper", Vector3.new(4.1, 4.2, 4.1), baseCF * CFrame.new(0, 3.8, 0), slate, Enum.Material.SmoothPlastic, false)

	local body = makePart(parent, "GxBody", Vector3.new(10.8, 4.2, 4.2), baseCF * CFrame.new(0, 9.2, 0) * CFrame.Angles(0, 0, math.rad(90)), voidCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	body.CastShadow = true
	makePart(parent, "GxBandCyan", Vector3.new(1.1, 4.42, 4.42), baseCF * CFrame.new(0, 12.2, 0) * CFrame.Angles(0, 0, math.rad(90)), cyanCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	makePart(parent, "GxBandViolet", Vector3.new(1.0, 4.42, 4.42), baseCF * CFrame.new(0, 6.0, 0) * CFrame.Angles(0, 0, math.rad(90)), violetCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	local led = makePart(parent, "GxStripLED", Vector3.new(0.45, 4.2, 0.28), baseCF * CFrame.new(0, 9.1, 2.12), cyanCol, Enum.Material.Neon, Enum.PartType.Block, false)
	led.CastShadow = false

	-- Signature Galaxy Warhead + Orbiting Planetary Rings (8 segments) + Twin Floating Moons!
	makeEllipsoid(parent, "GxWarhead", Vector3.new(4.2, 5.2, 4.2), baseCF * CFrame.new(0, 14.5, 0), violetCol, Enum.Material.SmoothPlastic, false)
	local starTip = makeEllipsoid(parent, "GxTip", Vector3.new(1.6, 1.8, 1.6), baseCF * CFrame.new(0, 17.2, 0), cyanCol, Enum.Material.Neon, false)
	starTip.CastShadow = false

	local ringTilt = baseCF * CFrame.new(0, 9.8, 0) * CFrame.Angles(math.rad(18), 0, math.rad(-20))
	for si = 0, 7 do
		local ang = (si / 8) * math.pi * 2
		local rSeg = makePart(parent, "GxRing" .. si, Vector3.new(2.7, 0.28, 0.42), ringTilt * CFrame.new(math.cos(ang) * 3.55, 0, math.sin(ang) * 3.55) * CFrame.Angles(0, -ang + math.pi * 0.5, 0), if si % 2 == 0 then cyanCol else violetCol, Enum.Material.Neon, Enum.PartType.Block, false, 0.14)
		rSeg.CastShadow = false
	end
	for _, s in { -1, 1 } do
		local moon = makeEllipsoid(parent, "GxMoon" .. s, Vector3.new(1.15, 1.15, 1.15), baseCF * CFrame.new(s * 3.85, 13.8 + s * 0.8, 1.1), if s == -1 then cyanCol else Color3.fromRGB(224, 200, 255), Enum.Material.Neon, false)
		moon.CastShadow = false
	end
	-- Stabilizer fins
	for fi = 0, 3 do
		local ang = math.rad(45 + fi * 90)
		local finCF = baseCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, 3.9, 2.4) * CFrame.Angles(math.rad(-14), 0, 0)
		makePart(parent, "GxFin" .. fi, Vector3.new(0.55, 4.0, 2.2), finCF, voidCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(parent, "GxFinTrim" .. fi, Vector3.new(0.62, 0.45, 2.35), finCF * CFrame.new(0, 1.75, 0), cyanCol, Enum.Material.Neon, Enum.PartType.Block, false)
	end
	-- Subtle starlight sparkles rising off the Galaxy skin showcase
	local gxEm = Instance.new("ParticleEmitter")
	gxEm.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	gxEm.Color = ColorSequence.new(cyanCol, violetCol)
	gxEm.Size = NumberSequence.new(0.42, 0.05)
	gxEm.LightEmission = 1
	gxEm.Rate = 10
	gxEm.Lifetime = NumberRange.new(1.0, 1.8)
	gxEm.Speed = NumberRange.new(1.0, 2.2)
	gxEm.SpreadAngle = Vector2.new(180, 180)
	gxEm.Parent = starTip

	-- Subtle cosmic aura lighting & mist complementing Galaxy starlight sparkles!
	attachShowcaseSkinAura(body, voidCol, cyanCol, true)

	makeFloatingTitle(parent, (baseCF * CFrame.new(-2.8, 24.0, 0.8)).Position, titleText, cyanCol, 12.2, 2.7)
end

local function buildChampionSkinTorpedo(parent: Instance, baseCF: CFrame)
	-- Flagship Skin v2: pharaoh_dune ("ฟาโรห์สุริยะ" • 1,380 C / 499 R$)
	local skin = LobbyConfig.findById(LobbyConfig.WEAPON_SHOP_CATALOG, "pharaoh_dune")
	local goldCol = if skin and skin.Accent then skin.Accent else Color3.fromRGB(255, 212, 68)
	local goldLight = Color3.fromRGB(255, 238, 128)
	local rubyCol = if skin and skin.Trim then skin.Trim else Color3.fromRGB(28, 188, 174)
	local slate = if skin and skin.Primary then skin.Primary else Color3.fromRGB(20, 66, 174)
	local titleText = if skin then string.format("★ %s • %d C", skin.Name, skin.Price or 0) else "★ ฟาโรห์สุริยะ • 1,380 C"

	makePart(parent, "ChBase", Vector3.new(5.4, 1.15, 5.4), baseCF * CFrame.new(0, 0.58, 0), slate, Enum.Material.SmoothPlastic)
	makePart(parent, "ChBaseTrim", Vector3.new(4.9, 0.34, 4.9), baseCF * CFrame.new(0, 1.28, 0), goldLight, Enum.Material.Neon, Enum.PartType.Block, false)
	makeEllipsoid(parent, "ChTailTaper", Vector3.new(4.1, 4.2, 4.1), baseCF * CFrame.new(0, 3.8, 0), slate, Enum.Material.SmoothPlastic, false)

	local body = makePart(parent, "ChBody", Vector3.new(10.8, 4.2, 4.2), baseCF * CFrame.new(0, 9.2, 0) * CFrame.Angles(0, 0, math.rad(90)), goldCol, Enum.Material.Metal, Enum.PartType.Cylinder)
	body.CastShadow = true
	makePart(parent, "ChBandRubyHi", Vector3.new(1.1, 4.42, 4.42), baseCF * CFrame.new(0, 12.2, 0) * CFrame.Angles(0, 0, math.rad(90)), rubyCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	makePart(parent, "ChBandGoldMid", Vector3.new(1.5, 4.38, 4.38), baseCF * CFrame.new(0, 9.0, 0) * CFrame.Angles(0, 0, math.rad(90)), goldLight, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(parent, "ChBandRubyLo", Vector3.new(0.95, 4.42, 4.42), baseCF * CFrame.new(0, 5.6, 0) * CFrame.Angles(0, 0, math.rad(90)), rubyCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	local led = makePart(parent, "ChStripLED", Vector3.new(0.45, 4.2, 0.28), baseCF * CFrame.new(0, 9.1, 2.12), rubyCol, Enum.Material.Neon, Enum.PartType.Block, false)
	led.CastShadow = false

	-- Signature Golden Angel Wings + Twin Ruby Side Gems + Crown Halo!
	for _, s in { -1, 1 } do
		for wi = 0, 2 do
			local wLen = 3.8 - wi * 0.7
			local wY = 11.4 - wi * 1.45
			local wAng = math.rad(s * (26 - wi * 10))
			makePart(parent, "ChWing" .. s .. wi, Vector3.new(wLen, 0.85, 0.42), baseCF * CFrame.new(s * (2.6 + wLen * 0.34), wY, -0.3) * CFrame.Angles(0, 0, wAng), if wi == 0 then goldLight else goldCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		end
		local gem = makeEllipsoid(parent, "ChRuby" .. s, Vector3.new(1.0, 1.3, 0.9), baseCF * CFrame.new(s * 2.55, 13.4, 1.1), rubyCol, Enum.Material.Neon, false)
		gem.CastShadow = false
	end

	makeEllipsoid(parent, "ChWarhead", Vector3.new(4.2, 5.2, 4.2), baseCF * CFrame.new(0, 14.5, 0), goldCol, Enum.Material.Metal, false)
	local crownTip = makeEllipsoid(parent, "ChCrownRuby", Vector3.new(1.5, 1.6, 1.5), baseCF * CFrame.new(0, 17.2, 0), rubyCol, Enum.Material.Neon, false)
	crownTip.CastShadow = false
	-- Sacred floating golden halo ring around crown!
	for hi = 0, 7 do
		local ang = (hi / 8) * math.pi * 2
		local hSeg = makePart(parent, "ChHalo" .. hi, Vector3.new(1.65, 0.24, 0.32), baseCF * CFrame.new(math.cos(ang) * 2.15, 17.45, math.sin(ang) * 2.15) * CFrame.Angles(0, -ang + math.pi * 0.5, 0), goldLight, Enum.Material.Neon, Enum.PartType.Block, false)
		hSeg.CastShadow = false
	end
	-- Stabilizer fins
	for fi = 0, 3 do
		local ang = math.rad(45 + fi * 90)
		local finCF = baseCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, 3.9, 2.4) * CFrame.Angles(math.rad(-14), 0, 0)
		makePart(parent, "ChFin" .. fi, Vector3.new(0.55, 4.0, 2.2), finCF, goldCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(parent, "ChFinTrim" .. fi, Vector3.new(0.62, 0.45, 2.35), finCF * CFrame.new(0, 1.75, 0), rubyCol, Enum.Material.Neon, Enum.PartType.Block, false)
	end
	-- Subtle golden sparkle aura rising off Champion Legacy showcase!
	local chEm = Instance.new("ParticleEmitter")
	chEm.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	chEm.Color = ColorSequence.new(goldLight, rubyCol)
	chEm.Size = NumberSequence.new(0.45, 0.05)
	chEm.LightEmission = 1
	chEm.Rate = 12
	chEm.Lifetime = NumberRange.new(1.0, 1.8)
	chEm.Speed = NumberRange.new(1.0, 2.4)
	chEm.SpreadAngle = Vector2.new(180, 180)
	chEm.Parent = crownTip

	-- Sacred royal golden & ruby aura matching the #1 most expensive skin!
	attachShowcaseSkinAura(body, goldCol, rubyCol, true)

	makeFloatingTitle(parent, (baseCF * CFrame.new(2.8, 24.0, 0.8)).Position, titleText, goldLight, 12.2, 2.7)
end

-- ==========================================================
-- Fiery Orange Main Arena Portal Gate (BOOM SQUAD • PLAY)
-- ==========================================================
local function buildArenaWarpGate(parent: Instance, center: Vector3)
	local gate = Instance.new("Model")
	gate.Name = "ArenaWarpGate"
	gate.Parent = parent

	local slate = Color3.fromRGB(52, 64, 92)
	local orange = Color3.fromRGB(246, 118, 34)
	local amber = Color3.fromRGB(255, 186, 58)
	local sun = Color3.fromRGB(255, 224, 72)

	-- Clear 3D grass generously around BIGGER Warp Gate launchpad, skin showcase torpedoes & mode console aprons!
	paintFlatGroundOBB(CFrame.new(center + Vector3.new(0, 0, 1.5)), 31.5, 16.5)
	paintFlatGroundOBB(CFrame.new(center + Vector3.new(-24.0, 0, 10.4)) * CFrame.Angles(0, math.rad(12), 0), 11.5, 9.0)
	paintFlatGroundOBB(CFrame.new(center + Vector3.new(24.0, 0, 10.4)) * CFrame.Angles(0, math.rad(-12), 0), 11.5, 9.0)

	-- Stepped arcade launchpad deck with bold yellow/slate hazard accent strips!
	makePart(gate, "DaisLower", Vector3.new(34, 0.65, 16), CFrame.new(center + Vector3.new(0, 0.32, -1.0)), slate, Enum.Material.SmoothPlastic)
	makePart(gate, "DaisUpper", Vector3.new(28, 0.58, 12), CFrame.new(center + Vector3.new(0, 0.92, -1.8)), Color3.fromRGB(246, 248, 252), Enum.Material.SmoothPlastic)
	for i = -3, 3 do
		makePart(gate, "Haz" .. i, Vector3.new(2.2, 0.14, 1.8), CFrame.new(center + Vector3.new(i * 4.2, 0.70, 5.8)), if i % 2 == 0 then sun else slate, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end

	-- Flanking flagship Season 1 Skin v2 packs (cosmic_mecha & pharaoh_dune) showcased as giant torpedoes!
	buildGalaxySkinTorpedo(gate, CFrame.new(center + Vector3.new(-15.2, 0, -2.0)))
	buildChampionSkinTorpedo(gate, CFrame.new(center + Vector3.new(15.2, 0, -2.0)))

	for _, s in { -1, 1 } do
		makePart(gate, "Strut" .. s, Vector3.new(2.6, 17.6, 3.2), CFrame.new(center + Vector3.new(s * 10.6, 9.8, -3.2)), orange, Enum.Material.SmoothPlastic)
		makePart(gate, "StrutTrim" .. s, Vector3.new(3.0, 1.1, 3.6), CFrame.new(center + Vector3.new(s * 10.6, 14.6, -3.2)), sun, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	end

	-- Chunky fiery orange & yellow top gantry beam + cute bomb emblem!
	makePart(gate, "HeaderBeam", Vector3.new(26.8, 5.2, 4.4), CFrame.new(center + Vector3.new(0, 19.6, -3.0)), orange, Enum.Material.SmoothPlastic)
	makePart(gate, "HeaderStripe", Vector3.new(27.8, 0.85, 4.9), CFrame.new(center + Vector3.new(0, 22.3, -3.0)), sun, Enum.Material.SmoothPlastic)
	makePart(gate, "HeaderBot", Vector3.new(27.4, 0.7, 4.7), CFrame.new(center + Vector3.new(0, 16.9, -3.0)), slate, Enum.Material.SmoothPlastic)
	buildRoyalSign(gate, CFrame.new(center + Vector3.new(0, 19.6, -0.5)), Vector3.new(21.4, 3.6, 0.6), "BOOM SQUAD • PLAY", nil, sun)
	buildCartoonBombTopper(gate, CFrame.new(center + Vector3.new(0, 22.6, -3.0)), 0.92)
	makeFloatingTitle(gate, center + Vector3.new(0, 31.4, -1.6), "เข้าสนามรบ • PLAY", Color3.fromRGB(255, 214, 92), 22, 5.2)

	-- Rectangular fiery-amber doorway backdrop + translucent blazing orange curtain + 6 glowing Beam ribbons!
	local pCenter = center + Vector3.new(0, 9.0, -3.2)
	local pCenterCF = CFrame.new(pCenter)

	local deepBack = makePart(gate, "PortalDeepBack", Vector3.new(18.6, 15.8, 0.35), CFrame.new(center + Vector3.new(0, 9.0, -3.75)), Color3.fromRGB(64, 18, 6), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 0.04)
	deepBack.CastShadow = false

	local innerLens = makePart(gate, "PortalGlow", Vector3.new(18.6, 15.8, 0.45), pCenterCF, Color3.fromRGB(255, 118, 28), Enum.Material.Neon, Enum.PartType.Block, false, 0.56)
	innerLens.CastShadow = false

	local portalFXFolder = Instance.new("Folder")
	portalFXFolder.Name = "FantasyPortalFX"
	portalFXFolder.Parent = gate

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
		{ Color3.fromRGB(255, 244, 178), Color3.fromRGB(255, 112, 24) },
		{ Color3.fromRGB(255, 198, 62), Color3.fromRGB(246, 68, 42) },
		{ Color3.fromRGB(255, 252, 224), Color3.fromRGB(255, 148, 36) },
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
			NumberSequenceKeypoint.new(0.25, 0.08),
			NumberSequenceKeypoint.new(0.75, 0.14),
			NumberSequenceKeypoint.new(1, 0.90),
		})
		beam.Parent = rHost
	end
	ribbonModel.WorldPivot = rHost.CFrame

	local portalLight = Instance.new("PointLight")
	portalLight.Color = Color3.fromRGB(255, 156, 56)
	portalLight.Brightness = 2.0
	portalLight.Range = 26
	portalLight.Parent = innerLens

	-- Layer A: Blazing white-gold -> orange ember sparkles (speeds up & intensifies on hover / proximity!)
	local swirl = Instance.new("ParticleEmitter")
	swirl.Name = "CosmicSparkles"
	swirl.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	swirl.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 250, 214)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 178, 52)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(246, 78, 24)),
	})
	swirl.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.28, 0.72),
		NumberSequenceKeypoint.new(0.8, 0.34),
		NumberSequenceKeypoint.new(1, 0),
	})
	swirl.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.06),
		NumberSequenceKeypoint.new(0.85, 0.22),
		NumberSequenceKeypoint.new(1, 1),
	})
	swirl.LightEmission = 1
	swirl.Rate = 34
	swirl.Lifetime = NumberRange.new(1.5, 2.6)
	swirl.Speed = NumberRange.new(1.6, 3.6)
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.Parent = innerLens

	-- Layer B: Soft glowing amber-orange portal mist swirling inside the doorway!
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "PortalMist"
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 168)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 138, 36)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(218, 56, 18)),
	})
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.6),
		NumberSequenceKeypoint.new(0.5, 3.8),
		NumberSequenceKeypoint.new(1, 5.2),
	})
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	mist.LightEmission = 0.9
	mist.Rate = 12
	mist.Lifetime = NumberRange.new(1.7, 2.7)
	mist.Speed = NumberRange.new(0.8, 2.2)
	mist.SpreadAngle = Vector2.new(180, 180)
	mist.Parent = innerLens

	-- Flanking Missile-Launch Arcade Mode Consoles matching the main portal's exact palette & style!
	local modeSpecs = {
		{ Id = "solo", ZoneId = "PlaySolo", SignOff = Vector3.new(-20.4, 0, 8.8), SignYaw = 12, Color = Color3.fromRGB(68, 178, 255), Tag = "SOLO", Title = "แบบเดี่ยว", Sub = "2/4/8 • ในคิว 0 คน" },
		{ Id = "team", ZoneId = "PlayTeam", SignOff = Vector3.new(20.4, 0, 8.8), SignYaw = -12, Color = Color3.fromRGB(46, 214, 138), Tag = "TEAM", Title = "แบบกลุ่ม", Sub = "2v2/3v3/4v4 • ในคิว 0 คน" },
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
	-- Keep spinning Beam ribbon pivot synced dead-center AFTER ScaleTo(1.18)!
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
-- Electric Blue Practice Solo Warp Gate (Right beside Main Warp Gate!)
-- ==========================================================
local function buildPracticeWarpGate(parent: Instance, center: Vector3, yawDeg: number)
	local gate = Instance.new("Model")
	gate.Name = "PracticeWarpGate"
	gate.Parent = parent
	local baseCF = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg), 0)

	local slate = Color3.fromRGB(48, 60, 88)
	local sky = Color3.fromRGB(58, 172, 252)
	local ice = Color3.fromRGB(118, 234, 255)
	local sun = Color3.fromRGB(255, 224, 72)

	-- Clear 3D grass generously around Practice gate, deck & front Aura Ring
	paintFlatGroundOBB(baseCF * CFrame.new(0, 0, 2.8), 16.0, 14.5)

	-- Clean compact torpedo-launch arcade deck matching the main Arena Warp Gate!
	makePart(gate, "PracDeck", Vector3.new(18.6, 0.65, 10.6), baseCF * CFrame.new(0, 0.32, 0), slate, Enum.Material.SmoothPlastic)
	makePart(gate, "PracTrim", Vector3.new(19.2, 0.24, 11.2), baseCF * CFrame.new(0, 0.68, 0), sky, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	buildHazardStrip(gate, baseCF * CFrame.new(0, 0.72, 4.4), 5, 3.2, 1.8, 1.2)

-- Compact real-skin showcase torpedo used on Practice Gate (mirrors main gate's legendary showcases!)
local function buildSkinMiniTorpedo(parent: Instance, baseCF: CFrame, skinId: string, scale: number)
	local skin = LobbyConfig.findById(LobbyConfig.WEAPON_SHOP_CATALOG, skinId)
	local primaryCol = if skin then skin.Primary else Color3.fromRGB(58, 172, 252)
	local accentCol = if skin then skin.Accent else Color3.fromRGB(224, 248, 255)
	local trimCol = if skin and skin.Trim then skin.Trim else LAUNCH_SLATE

	local mini = Instance.new("Model")
	mini.Name = "SkinMiniTorpedo_" .. skinId
	mini.Parent = parent

	makePart(mini, "SMBase", Vector3.new(5.4, 1.15, 5.4), CFrame.new(0, 0.58, 0), trimCol, Enum.Material.SmoothPlastic)
	makePart(mini, "SMBaseTrim", Vector3.new(4.9, 0.34, 4.9), CFrame.new(0, 1.28, 0), accentCol, Enum.Material.Neon, Enum.PartType.Block, false)
	makeEllipsoid(mini, "SMTailTaper", Vector3.new(4.1, 4.2, 4.1), CFrame.new(0, 3.8, 0), trimCol, Enum.Material.SmoothPlastic, false)
	local body = makePart(mini, "SMBody", Vector3.new(10.8, 4.2, 4.2), CFrame.new(0, 9.2, 0) * CFrame.Angles(0, 0, math.rad(90)), primaryCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	body.CastShadow = true
	makePart(mini, "SMBandHi", Vector3.new(1.1, 4.42, 4.42), CFrame.new(0, 12.2, 0) * CFrame.Angles(0, 0, math.rad(90)), accentCol, Enum.Material.Neon, Enum.PartType.Cylinder, false)
	makePart(mini, "SMBandLo", Vector3.new(0.95, 4.42, 4.42), CFrame.new(0, 5.8, 0) * CFrame.Angles(0, 0, math.rad(90)), trimCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	local led = makePart(mini, "SMStripLED", Vector3.new(0.45, 4.0, 0.28), CFrame.new(0, 9.1, 2.12), accentCol, Enum.Material.Neon, Enum.PartType.Block, false)
	led.CastShadow = false
	makeEllipsoid(mini, "SMWarhead", Vector3.new(4.2, 5.2, 4.2), CFrame.new(0, 14.5, 0), trimCol, Enum.Material.SmoothPlastic, false)
	local tip = makeEllipsoid(mini, "SMTip", Vector3.new(1.45, 1.55, 1.45), CFrame.new(0, 17.2, 0), accentCol, Enum.Material.Neon, false)
	tip.CastShadow = false
	for fi = 0, 3 do
		local ang = math.rad(45 + fi * 90)
		local finCF = CFrame.Angles(0, ang, 0) * CFrame.new(0, 3.9, 2.4) * CFrame.Angles(math.rad(-14), 0, 0)
		makePart(mini, "SMFin" .. fi, Vector3.new(0.55, 4.0, 2.2), finCF, primaryCol, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		makePart(mini, "SMFinTrim" .. fi, Vector3.new(0.62, 0.45, 2.35), finCF * CFrame.new(0, 1.75, 0), accentCol, Enum.Material.Neon, Enum.PartType.Block, false)
	end

	mini.WorldPivot = CFrame.new(0, 0, 0)
	pcall(function()
		mini:ScaleTo(scale)
	end)
	mini:PivotTo(baseCF)
	attachShowcaseSkinAura(body, primaryCol, accentCol, true)

	if skin then
		makeFloatingTitle(parent, (baseCF * CFrame.new(0, 20.8 * scale, 0.5)).Position, string.format("%s • %d C", skin.Name, skin.Price or 0), accentCol, 10.6, 2.2)
	end
end

-- Flanking mini Sugar Rush Bakery & Abyssal Kraken Skin v2 Torpedo Towers + gantry struts!
	for _, s in { -1, 1 } do
		buildSkinMiniTorpedo(gate, baseCF * CFrame.new(s * 10.6, 0, -1.2), if s == -1 then "candy_pop" else "deep_kraken", 0.76)
		makePart(gate, "PPost" .. s, Vector3.new(2.0, 13.6, 2.4), baseCF * CFrame.new(s * 6.8, 7.4, -1.2), sky, Enum.Material.SmoothPlastic)
		makePart(gate, "PCollar" .. s, Vector3.new(2.35, 0.9, 2.75), baseCF * CFrame.new(s * 6.8, 10.8, -1.2), sun, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		local rail = makePart(gate, "PRail" .. s, Vector3.new(0.32, 10.2, 0.32), baseCF * CFrame.new(s * 8.0, 6.8, -0.2), ice, Enum.Material.Neon, Enum.PartType.Block, false)
		rail.CastShadow = false
	end
	makePart(gate, "PHeader", Vector3.new(17.8, 3.8, 3.2), baseCF * CFrame.new(0, 14.8, -1.2), sky, Enum.Material.SmoothPlastic)
	makePart(gate, "PHeaderBot", Vector3.new(18.4, 0.58, 3.6), baseCF * CFrame.new(0, 12.8, -1.2), slate, Enum.Material.SmoothPlastic)
	makePart(gate, "PHeaderTop", Vector3.new(18.6, 0.62, 3.6), baseCF * CFrame.new(0, 16.9, -1.2), sun, Enum.Material.SmoothPlastic)
	buildLaunchHeaderPlate(gate, baseCF * CFrame.new(0, 14.8, 0.55), Vector3.new(13.6, 2.55, 0.45), "ฝึกซ้อม • SOLO", sky)
	buildLaunchBeacon(gate, baseCF * CFrame.new(0, 17.2, -1.2), ice, 0.92)

	-- Deep midnight-indigo doorway backdrop + ocean-blue curtain + 6 animated cyan/white Beam ribbons + mist!
	local pCF = baseCF * CFrame.new(0, 6.9, -1.2)
	local deepBack = makePart(gate, "PracDeepBack", Vector3.new(11.6, 11.8, 0.35), baseCF * CFrame.new(0, 6.9, -1.55), Color3.fromRGB(10, 22, 78), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 0.04)
	deepBack.CastShadow = false
	local pGlow = makePart(gate, "PracGlow", Vector3.new(11.6, 11.8, 0.45), pCF, Color3.fromRGB(32, 148, 255), Enum.Material.Neon, Enum.PartType.Block, false, 0.56)
	pGlow.CastShadow = false

	local pLight = Instance.new("PointLight")
	pLight.Color = Color3.fromRGB(88, 212, 255)
	pLight.Brightness = 2.0
	pLight.Range = 22
	pLight.Parent = pGlow

	local pracRibbonModel = Instance.new("Model")
	pracRibbonModel.Name = "PracRibbons"
	pracRibbonModel.Parent = gate

	local rHostCF = pCF * CFrame.new(0, 0, 0.25)
	local rHost = makePart(pracRibbonModel, "PracRibbonHost", Vector3.new(0.4, 0.4, 0.4), rHostCF, sky, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	rHost.CanQuery = false
	rHost.CastShadow = false

	local pracRibbonCols = {
		{ Color3.fromRGB(238, 250, 255), Color3.fromRGB(58, 172, 252) },
		{ Color3.fromRGB(118, 242, 255), Color3.fromRGB(142, 108, 252) },
		{ Color3.fromRGB(245, 252, 255), Color3.fromRGB(52, 148, 255) },
	}
	for ri = 0, 5 do
		local ang = (ri / 6) * math.pi * 2
		local nextAng = ang + math.pi * 0.62
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(math.cos(ang) * 5.0, math.sin(ang) * 4.8, -0.25)
		a0.Parent = rHost
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(math.cos(nextAng) * 1.3, math.sin(nextAng) * 1.2, 0.55)
		a1.Parent = rHost
		local pair = pracRibbonCols[(ri % #pracRibbonCols) + 1]
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Segments = 24
		beam.CurveSize0 = 4.2
		beam.CurveSize1 = -2.8
		beam.Width0 = 0.25
		beam.Width1 = 1.6
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		beam.TextureSpeed = 2.0 + (ri % 3) * 0.45
		beam.TextureLength = 2.0
		beam.Color = ColorSequence.new(pair[1], pair[2])
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.94),
			NumberSequenceKeypoint.new(0.25, 0.08),
			NumberSequenceKeypoint.new(0.75, 0.14),
			NumberSequenceKeypoint.new(1, 0.90),
		})
		beam.Parent = rHost
	end
	pracRibbonModel.WorldPivot = rHostCF

	-- Layer A: Crisp white -> electric blue starlight sparkles!
	local em = Instance.new("ParticleEmitter")
	em.Name = "PracSparkles"
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(245, 252, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(108, 224, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(48, 138, 255)),
	})
	em.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.3, 0.72),
		NumberSequenceKeypoint.new(0.8, 0.34),
		NumberSequenceKeypoint.new(1, 0),
	})
	em.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.06),
		NumberSequenceKeypoint.new(0.85, 0.22),
		NumberSequenceKeypoint.new(1, 1),
	})
	em.LightEmission = 1
	em.Rate = 34
	em.Lifetime = NumberRange.new(1.4, 2.4)
	em.Speed = NumberRange.new(1.6, 3.6)
	em.SpreadAngle = Vector2.new(180, 180)
	em.Parent = pGlow

	-- Layer B: Soft ethereal sky-blue/white portal mist swirling inside the doorway!
	local pmist = Instance.new("ParticleEmitter")
	pmist.Name = "PracMist"
	pmist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	pmist.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(235, 248, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(92, 206, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(36, 128, 252)),
	})
	pmist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(0.5, 3.2),
		NumberSequenceKeypoint.new(1, 4.6),
	})
	pmist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	pmist.LightEmission = 0.9
	pmist.Rate = 12
	pmist.Lifetime = NumberRange.new(1.6, 2.5)
	pmist.Speed = NumberRange.new(0.8, 2.2)
	pmist.SpreadAngle = Vector2.new(180, 180)
	pmist.Parent = pGlow

	makeFloatingTitle(gate, (baseCF * CFrame.new(0, 21.6, 0.4)).Position, "ห้องฝึกซ้อม (SOLO)", Color3.fromRGB(255, 224, 62), 16.5, 4.4)
	local pad = buildAuraPad(gate, "PracticePad", baseCF * CFrame.new(0, 0.08, 7.6), 4.0, Color3.fromRGB(68, 178, 255))
	zonePads.PracticeSolo = pad

	local anchor = makePart(gate, "PracticePromptAnchor", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.2, 7.6), sky, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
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
	local goldBright = Color3.fromRGB(255, 226, 88)
	local wheelScale = 1.32
	local wheelY = 9.4
	local wheelR = 7.0
	local wheelCenterCF = baseCF * CFrame.new(0, wheelY, -0.4)

	-- Clear 3D grass generously under the ENLARGED Wheel stand, smooth rainbow aura ring & front Aura Pad!
	paintFlatGroundCircle((baseCF * CFrame.new(0, 0, 0.5)).Position, 20.5)

	-- Wrap structural deck + A-frame stand + spinning wheel so ScaleTo(1.32) enlarges everything seamlessly!
	local structModel = Instance.new("Model")
	structModel.Name = "WheelStructure"
	structModel.Parent = model

	-- Stepped slate-navy launchpad deck matching the main Arena Warp Gate + hazard tiles!
	makePart(structModel, "WDeck", Vector3.new(18.8, 0.72, 10.6), baseCF * CFrame.new(0, 0.36, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(structModel, "WTrim", Vector3.new(19.4, 0.24, 11.2), baseCF * CFrame.new(0, 0.76, 0), pink, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	buildHazardStrip(structModel, baseCF * CFrame.new(0, 0.80, 4.4), 5, 3.2, 1.8, 1.2)

	-- Twin armored A-frame launch legs cradling the wheel axle!
	for _, s in { -1, 1 } do
		makePart(structModel, "WLegF" .. s, Vector3.new(1.8, 10.4, 1.9), baseCF * CFrame.new(s * 7.8, 5.4, 0.8) * CFrame.Angles(math.rad(-14), 0, math.rad(s * 8)), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
		makePart(structModel, "WLegB" .. s, Vector3.new(1.8, 10.4, 1.9), baseCF * CFrame.new(s * 7.8, 5.4, -2.0) * CFrame.Angles(math.rad(14), 0, math.rad(s * 8)), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
		makePart(structModel, "WCollar" .. s, Vector3.new(2.4, 0.85, 2.6), baseCF * CFrame.new(s * 7.2, 9.4, -0.4), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		local rail = makePart(structModel, "WRail" .. s, Vector3.new(0.32, 7.6, 0.32), baseCF * CFrame.new(s * 8.6, 4.6, 1.2), cyan, Enum.Material.Neon, Enum.PartType.Block, false)
		rail.CastShadow = false
		buildLaunchBeacon(structModel, baseCF * CFrame.new(s * 7.8, 1.0, 3.6), if s == -1 then cyan else pink, 0.72)
	end
	-- Top crossbar bracket holding the winning pointer arrow at 12 o'clock!
	makePart(structModel, "WTopArch", Vector3.new(6.8, 1.15, 2.4), baseCF * CFrame.new(0, wheelY + wheelR + 1.05, -0.4), LAUNCH_SLATE, Enum.Material.SmoothPlastic)
	makePart(structModel, "WTopStripe", Vector3.new(7.2, 0.32, 2.7), baseCF * CFrame.new(0, wheelY + wheelR + 1.68, -0.4), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	buildLaunchBeacon(structModel, baseCF * CFrame.new(0, wheelY + wheelR + 1.85, -0.4), LAUNCH_SUN, 0.82)

	-- Top 12 o'clock golden teardrop pointer badge with mini cartoon bomb emblem!
	local ptrCF = baseCF * CFrame.new(0, wheelY + wheelR + 0.55, 0.92)
	makePart(structModel, "PointerTip", Vector3.new(1.65, 1.65, 0.55), ptrCF * CFrame.new(0, -0.78, 0) * CFrame.Angles(0, 0, math.rad(45)), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(structModel, "PointerTipBorder", Vector3.new(1.88, 1.88, 0.44), ptrCF * CFrame.new(0, -0.78, -0.02) * CFrame.Angles(0, 0, math.rad(45)), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
	makePart(structModel, "PointerOuter", Vector3.new(0.58, 2.35, 2.35), ptrCF * CFrame.new(0, 0.15, 0.04) * CFrame.Angles(0, math.rad(90), 0), LAUNCH_SUN, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makePart(structModel, "PointerInner", Vector3.new(0.66, 1.72, 1.72), ptrCF * CFrame.new(0, 0.15, 0.06) * CFrame.Angles(0, math.rad(90), 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	makeEllipsoid(structModel, "PointerBomb", Vector3.new(0.82, 0.82, 0.82), ptrCF * CFrame.new(-0.08, 0.04, 0.36), Color3.fromRGB(248, 224, 132), Enum.Material.SmoothPlastic, false)
	local pSpark = makeEllipsoid(structModel, "PointerSpark", Vector3.new(0.36, 0.36, 0.36), ptrCF * CFrame.new(0.34, 0.54, 0.40), Color3.fromRGB(255, 128, 42), Enum.Material.Neon, false)
	pSpark.CastShadow = false

	-- Giant rotating Wheel Model (NO PrimaryPart! WorldPivot dead-center so client spins cleanly around axle!)
	local spinModel = Instance.new("Model")
	spinModel.Name = "SpinningWheel"
	spinModel.Parent = model

	local rim = makePart(spinModel, "WheelRim", Vector3.new(1.22, wheelR * 2 + 1.15, wheelR * 2 + 1.15), wheelCenterCF * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(218, 164, 42), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	rim.CastShadow = true
	local disc = makePart(spinModel, "WheelDisc", Vector3.new(1.38, wheelR * 2, wheelR * 2), wheelCenterCF * CFrame.Angles(0, math.rad(90), 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	disc.CastShadow = false

	-- Build 8 TRUE seamless 3D radial pie wedges keeping ALL original LobbyConfig colors!
	local prizes = LobbyConfig.WHEEL_PRIZES
	local count = #prizes
	local stepDeg = 360 / count
	local halfStepRad = math.rad(stepDeg * 0.5)
	local triR = wheelR - 0.12 -- 6.88 (chords tucked cleanly under outer golden bezel ring!)
	local szLen = triR * math.cos(halfStepRad)
	local syWid = triR * math.sin(halfStepRad)
	local wedgeThick = 1.48 -- Extends ±0.74 past WheelDisc (±0.69) on BOTH front & back! Zero z-fighting!

	for i, prize in prizes do
		local sliceAng = math.rad((i - 1) * stepDeg)
		local rotCF = wheelCenterCF * CFrame.Angles(0, 0, -sliceAng)

		-- Right half (+0°..+22.5°)
		local wR = Instance.new("WedgePart")
		wR.Name = "SliceR_" .. i
		wR.Size = Vector3.new(wedgeThick, syWid, szLen)
		wR.Color = prize.Color
		wR.Material = Enum.Material.SmoothPlastic
		wR.Anchored = true
		wR.CanCollide = false
		wR.CastShadow = false
		wR.CFrame = rotCF * CFrame.fromMatrix(Vector3.new(syWid * 0.5, szLen * 0.5, 0), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(0, 1, 0))
		wR.Parent = spinModel

		-- Left half (-22.5°..0°)
		local wL = Instance.new("WedgePart")
		wL.Name = "SliceL_" .. i
		wL.Size = Vector3.new(wedgeThick, syWid, szLen)
		wL.Color = prize.Color
		wL.Material = Enum.Material.SmoothPlastic
		wL.Anchored = true
		wL.CanCollide = false
		wL.CastShadow = false
		wL.CFrame = rotCF * CFrame.fromMatrix(Vector3.new(-syWid * 0.5, szLen * 0.5, 0), Vector3.new(0, 0, -1), Vector3.new(-1, 0, 0), Vector3.new(0, 1, 0))
		wL.Parent = spinModel

		-- Raised golden divider spoke + outer rivet studs on front & back!
		local spokeAng = math.rad((i - 1) * stepDeg + stepDeg * 0.5)
		local spokeCF = wheelCenterCF * CFrame.Angles(0, 0, -spokeAng)
		local spoke = makePart(spinModel, "Spoke_" .. i, Vector3.new(0.28, triR - 0.1, 1.62), spokeCF * CFrame.new(0, (triR - 0.1) * 0.5, 0), Color3.fromRGB(246, 206, 86), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		spoke.CastShadow = false
		for _, zSign in { -1, 1 } do
			local rivet = makeEllipsoid(spinModel, "Rivet_" .. i .. "_" .. zSign, Vector3.new(0.50, 0.50, 0.36), spokeCF * CFrame.new(0, wheelR - 0.85, zSign * 0.84), Color3.fromRGB(255, 232, 128), Enum.Material.Metal, false)
			rivet.CastShadow = false
		end

		-- Clean radial floating SurfaceGui reward icon + text on BOTH front (+Z) & back (-Z)!
		for _, side in { { Z = 0.82, Face = Enum.NormalId.Back }, { Z = -0.82, Face = Enum.NormalId.Front } } do
			local lblHost = makePart(spinModel, "SliceLbl_" .. i .. "_" .. tostring(side.Z), Vector3.new(3.0, 3.0, 0.08), rotCF * CFrame.new(0, wheelR * 0.58, side.Z), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
			lblHost.CanQuery = false
			lblHost.CastShadow = false

			local sg = Instance.new("SurfaceGui")
			sg.Face = side.Face
			sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			sg.CanvasSize = Vector2.new(180, 180)
			sg.LightInfluence = 0.06
			sg.Parent = lblHost

			if (prize.Coins or 0) > 0 then
				-- Crisp gold coin stack emblem!
				local iconHost = Instance.new("Frame")
				iconHost.AnchorPoint = Vector2.new(0.5, 0)
				iconHost.Position = UDim2.fromScale(0.5, 0.06)
				iconHost.Size = UDim2.fromOffset(72, 62)
				iconHost.BackgroundTransparency = 1
				iconHost.Parent = sg

				local cSpecs = {
					{ 0.34, 0.66, 42, Color3.fromRGB(224, 154, 22) },
					{ 0.64, 0.56, 42, Color3.fromRGB(246, 188, 42) },
					{ 0.46, 0.34, 44, Color3.fromRGB(255, 228, 92) },
				}
				for _, cs in cSpecs do
					local coin = Instance.new("Frame")
					coin.AnchorPoint = Vector2.new(0.5, 0.5)
					coin.Position = UDim2.fromScale(cs[1], cs[2])
					coin.Size = UDim2.fromOffset(cs[3], cs[3])
					coin.BackgroundColor3 = cs[4]
					coin.BorderSizePixel = 0
					coin.Parent = iconHost
					UITheme.addCorner(coin, UDim.new(0.5, 0))
					UITheme.addStroke(coin, Color3.fromRGB(92, 54, 8), 3, 0.1)
				end
				local cSym = Instance.new("TextLabel")
				cSym.AnchorPoint = Vector2.new(0.5, 0.5)
				cSym.Position = UDim2.fromScale(0.46, 0.34)
				cSym.Size = UDim2.fromOffset(30, 30)
				cSym.BackgroundTransparency = 1
				cSym.Font = UITheme.Fonts.Display
				cSym.TextScaled = true
				cSym.TextColor3 = Color3.fromRGB(118, 66, 8)
				cSym.Text = "C"
				cSym.Parent = iconHost
			else
				-- Crisp gold RP shield badge!
				local badge = Instance.new("Frame")
				badge.AnchorPoint = Vector2.new(0.5, 0)
				badge.Position = UDim2.fromScale(0.5, 0.10)
				badge.Size = UDim2.fromOffset(72, 54)
				badge.BackgroundColor3 = Color3.fromRGB(255, 226, 98)
				badge.BorderSizePixel = 0
				badge.Parent = sg
				UITheme.addCorner(badge, UDim.new(0, 12))
				UITheme.addStroke(badge, Color3.fromRGB(92, 56, 10), 4, 0.08)

				local rpTxt = Instance.new("TextLabel")
				rpTxt.Size = UDim2.fromScale(1, 1)
				rpTxt.BackgroundTransparency = 1
				rpTxt.Font = UITheme.Fonts.Display
				rpTxt.TextScaled = true
				rpTxt.TextColor3 = Color3.fromRGB(58, 36, 8)
				rpTxt.Text = "RP"
				rpTxt.Parent = badge
			end

			local lbl = Instance.new("TextLabel")
			lbl.AnchorPoint = Vector2.new(0.5, 0)
			lbl.Position = UDim2.fromScale(0.5, 0.48)
			lbl.Size = UDim2.new(0.96, 0, 0, 62)
			lbl.BackgroundTransparency = 1
			lbl.Font = UITheme.Fonts.Display
			lbl.TextScaled = true
			lbl.TextColor3 = LAUNCH_CREAM
			lbl.TextStrokeColor3 = Color3.fromRGB(16, 18, 28)
			lbl.TextStrokeTransparency = 0
			lbl.Text = prize.Label
			lbl.Parent = sg
		end
	end

	-- Outer golden stepped bezel ring hiding every wedge chord corner seamlessly (24 smooth segments!)
	local bezelSegs = 24
	local bezelR = wheelR - 0.30 -- Covers 6.20..7.20 radially (hides chord midpoint at 6.36 completely!)
	local bezelChord = (2 * bezelR * math.sin(math.pi / bezelSegs)) + 0.24
	for si = 0, bezelSegs - 1 do
		local ang = (si / bezelSegs) * math.pi * 2
		local segCF = wheelCenterCF * CFrame.Angles(0, 0, -ang) * CFrame.new(0, bezelR, 0)
		local seg = makePart(spinModel, "BezelGold_" .. si, Vector3.new(bezelChord, 1.02, 1.72), segCF, Color3.fromRGB(244, 198, 68), Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		seg.CastShadow = false
		local trim = makePart(spinModel, "BezelDark_" .. si, Vector3.new(bezelChord + 0.04, 0.24, 1.76), segCF * CFrame.new(0, -0.44, 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		trim.CastShadow = false
	end

	-- 24 glowing golden marquee carnival bulbs mounted around the golden outer bezel rim!
	for bi = 0, 23 do
		local ang = (bi / 24) * math.pi * 2
		local isMajor = (bi % 6 == 0)
		local bSize = if isMajor then 0.68 else 0.44
		local bx = math.sin(ang) * (wheelR - 0.14)
		local by = math.cos(ang) * (wheelR - 0.14)
		local bulbCol = if isMajor then Color3.fromRGB(255, 248, 196) elseif bi % 2 == 0 then Color3.fromRGB(255, 224, 96) else Color3.fromRGB(255, 186, 56)
		for _, zSign in { -1, 1 } do
			local bulb = makeEllipsoid(spinModel, "Bulb_" .. bi .. "_" .. zSign, Vector3.new(bSize, bSize, 0.34), wheelCenterCF * CFrame.new(bx, by, zSign * 0.90), bulbCol, Enum.Material.Neon, false)
			bulb.CastShadow = false
		end
	end

	-- Double-rimmed Golden Center SPIN / หมุน Medallion Hub!
	local hubRing = makePart(spinModel, "HubRing", Vector3.new(1.78, 3.6, 3.6), wheelCenterCF * CFrame.Angles(0, math.rad(90), 0), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	hubRing.CastShadow = false
	local hubGold = makePart(spinModel, "HubGold", Vector3.new(1.94, 3.1, 3.1), wheelCenterCF * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 218, 86), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	hubGold.CastShadow = false
	local hubInner = makePart(spinModel, "HubInner", Vector3.new(2.02, 2.5, 2.5), wheelCenterCF * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(246, 192, 54), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, false)
	hubInner.CastShadow = false

	for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
		local hsg = Instance.new("SurfaceGui")
		hsg.Face = face
		hsg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		hsg.CanvasSize = Vector2.new(200, 200)
		hsg.LightInfluence = 0.05
		hsg.Parent = hubInner

		local hMain = Instance.new("TextLabel")
		hMain.AnchorPoint = Vector2.new(0.5, 0.5)
		hMain.Position = UDim2.fromScale(0.5, 0.42)
		hMain.Size = UDim2.fromScale(0.84, 0.38)
		hMain.BackgroundTransparency = 1
		hMain.Font = UITheme.Fonts.Display
		hMain.TextScaled = true
		hMain.TextColor3 = Color3.fromRGB(58, 34, 8)
		hMain.Text = "SPIN"
		hMain.Parent = hsg

		local hSub = Instance.new("TextLabel")
		hSub.AnchorPoint = Vector2.new(0.5, 0.5)
		hSub.Position = UDim2.fromScale(0.5, 0.72)
		hSub.Size = UDim2.fromScale(0.76, 0.24)
		hSub.BackgroundTransparency = 1
		hSub.Font = UITheme.Fonts.Body
		hSub.TextScaled = true
		hSub.TextColor3 = Color3.fromRGB(78, 46, 12)
		hSub.Text = "หมุน"
		hSub.Parent = hsg
	end

	-- Save center axle WorldPivot, then enlarge BOTH stand & wheel cleanly by 1.32x seated flush on ground!
	spinModel.WorldPivot = wheelCenterCF
	structModel.WorldPivot = baseCF
	pcall(function()
		structModel:ScaleTo(wheelScale)
		spinModel:ScaleTo(wheelScale)
	end)
	local scaledWheelCenter = baseCF * CFrame.new(0, wheelY * wheelScale, -0.4 * wheelScale)
	spinModel:PivotTo(scaledWheelCenter)
	spinModel.WorldPivot = scaledWheelCenter

	-- Grand multi-layer Lucky Wheel Aura (Stage neon halo + Sunburst light rays + Stardust/Spark/Glow FX!)
	local auraGroup = Instance.new("Model")
	auraGroup.Name = "LuckyWheelAuraFX"
	auraGroup.Parent = model

	-- 1) SINGLE smooth continuous flowing rainbow aura ring wrapping cleanly around BOTH deck & [E] pad (zero overlap!)
	local rainbowHost = makePart(auraGroup, "RainbowAuraRingHost", Vector3.new(36.0, 0.08, 36.0), baseCF * CFrame.new(0, 0.14, 0.5), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	rainbowHost.CanQuery = false
	rainbowHost.CanTouch = false
	rainbowHost.CastShadow = false

	local rsg = Instance.new("SurfaceGui")
	rsg.Name = "RainbowAuraGui"
	rsg.Face = Enum.NormalId.Top
	rsg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	rsg.CanvasSize = Vector2.new(512, 512)
	rsg.LightInfluence = 0
	rsg.Brightness = 1.65
	rsg.Parent = rainbowHost

	local rainbowColors = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 68, 92)),
		ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 168, 42)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 238, 62)),
		ColorSequenceKeypoint.new(0.50, Color3.fromRGB(68, 242, 138)),
		ColorSequenceKeypoint.new(0.67, Color3.fromRGB(58, 198, 255)),
		ColorSequenceKeypoint.new(0.83, Color3.fromRGB(186, 98, 255)),
		ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 68, 92)),
	})

	-- Soft wide outer rainbow glow halo
	local haloRing = Instance.new("Frame")
	haloRing.Name = "RainbowHalo"
	haloRing.AnchorPoint = Vector2.new(0.5, 0.5)
	haloRing.Position = UDim2.fromScale(0.5, 0.5)
	haloRing.Size = UDim2.fromOffset(428, 428)
	haloRing.BackgroundTransparency = 1
	haloRing.Parent = rsg
	UITheme.addCorner(haloRing, UDim.new(0.5, 0))
	local haloStroke = UITheme.addStroke(haloRing, Color3.new(1, 1, 1), 32, 0.58)
	local haloGrad = Instance.new("UIGradient")
	haloGrad.Name = "RainbowGradHalo"
	haloGrad.Color = rainbowColors
	haloGrad.Rotation = 0
	haloGrad.Parent = haloStroke

	-- Crisp vivid flowing rainbow core ring
	local coreRing = Instance.new("Frame")
	coreRing.Name = "RainbowCore"
	coreRing.AnchorPoint = Vector2.new(0.5, 0.5)
	coreRing.Position = UDim2.fromScale(0.5, 0.5)
	coreRing.Size = UDim2.fromOffset(440, 440)
	coreRing.BackgroundTransparency = 1
	coreRing.Parent = rsg
	UITheme.addCorner(coreRing, UDim.new(0.5, 0))
	local coreStroke = UITheme.addStroke(coreRing, Color3.new(1, 1, 1), 12, 0.0)
	local coreGrad = Instance.new("UIGradient")
	coreGrad.Name = "RainbowGradCore"
	coreGrad.Color = rainbowColors
	coreGrad.Rotation = 0
	coreGrad.Parent = coreStroke

	-- 2) Dramatic golden-pink-cyan sunburst light rays radiating softly behind the wheel!
	local sunburstMdl = Instance.new("Model")
	sunburstMdl.Name = "WheelSunburst"
	sunburstMdl.Parent = auraGroup
	local rayHostCF = scaledWheelCenter * CFrame.new(0, 0, -2.0)
	local rayHost = makePart(sunburstMdl, "RayHost", Vector3.new(0.5, 0.5, 0.5), rayHostCF, goldBright, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	rayHost.CanQuery = false
	rayHost.CastShadow = false

	local rayCols = {
		{ goldBright, Color3.fromRGB(255, 196, 62) },
		{ pink, Color3.fromRGB(255, 224, 142) },
		{ cyan, Color3.fromRGB(255, 246, 200) },
	}
	local rayLen = 14.8
	for ri = 0, 7 do
		local ang = (ri / 8) * math.pi * 2
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(math.cos(ang) * 1.4, math.sin(ang) * 1.4, 0)
		a0.Parent = rayHost
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(math.cos(ang) * rayLen, math.sin(ang) * rayLen, 0)
		a1.Parent = rayHost
		local pair = rayCols[(ri % #rayCols) + 1]
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Width0 = 1.6
		beam.Width1 = 5.4
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.Color = ColorSequence.new(pair[1], pair[2])
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.42),
			NumberSequenceKeypoint.new(0.55, 0.68),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = rayHost
	end
	sunburstMdl.WorldPivot = rayHostCF

	-- 3) Warm dual PointLights making the enlarged wheel shine like a true Lobby centerpiece!
	local mainLight = Instance.new("PointLight")
	mainLight.Name = "WheelGlowLight"
	mainLight.Color = Color3.fromRGB(255, 222, 128)
	mainLight.Brightness = 1.85
	mainLight.Range = 28
	mainLight.Parent = rayHost

	local deckLightHost = makePart(auraGroup, "DeckGlowHost", Vector3.new(0.4, 0.4, 0.4), baseCF * CFrame.new(0, 1.6, 5.2), pink, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	deckLightHost.CanQuery = false
	local deckLight = Instance.new("PointLight")
	deckLight.Color = pink
	deckLight.Brightness = 1.05
	deckLight.Range = 18
	deckLight.Parent = deckLightHost

	-- 4) Rich Multi-Layer Particle Emitters (Golden Stardust + Carnival Sparks + Soft Aura Glow)!
	local emitterHost = makePart(auraGroup, "WheelParticleHost", Vector3.new(18, 18, 2.5), scaledWheelCenter * CFrame.new(0, 0, -0.6), goldBright, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	emitterHost.CanQuery = false
	emitterHost.CastShadow = false

	-- Layer A: Rising golden stardust enveloping the wheel
	local stardust = Instance.new("ParticleEmitter")
	stardust.Name = "WheelStardust"
	stardust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	stardust.Color = ColorSequence.new(goldBright, Color3.fromRGB(255, 255, 240))
	stardust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.3, 0.85),
		NumberSequenceKeypoint.new(0.8, 0.48),
		NumberSequenceKeypoint.new(1, 0),
	})
	stardust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.05),
		NumberSequenceKeypoint.new(0.82, 0.22),
		NumberSequenceKeypoint.new(1, 1),
	})
	stardust.LightEmission = 1
	stardust.Rate = 28
	stardust.Lifetime = NumberRange.new(1.6, 2.6)
	stardust.Speed = NumberRange.new(2.0, 4.4)
	stardust.EmissionDirection = Enum.NormalId.Top
	stardust.SpreadAngle = Vector2.new(38, 38)
	stardust.Parent = emitterHost

	-- Layer B: Colorful carnival burst sparks (pink / cyan / gold)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "WheelCarnivalSparks"
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, pink),
		ColorSequenceKeypoint.new(0.5, goldBright),
		ColorSequenceKeypoint.new(1, cyan),
	})
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.28, 0.95),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.12),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparks.LightEmission = 1
	sparks.Rate = 22
	sparks.Lifetime = NumberRange.new(1.0, 1.8)
	sparks.Speed = NumberRange.new(2.4, 5.2)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Parent = emitterHost

	-- Layer C: Soft radiant golden-pink aura mist behind the rim
	local auraMist = Instance.new("ParticleEmitter")
	auraMist.Name = "WheelAuraMist"
	auraMist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	auraMist.Color = ColorSequence.new(goldBright, pink)
	auraMist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.2),
		NumberSequenceKeypoint.new(0.5, 4.8),
		NumberSequenceKeypoint.new(1, 6.8),
	})
	auraMist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.32, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	auraMist.LightEmission = 0.95
	auraMist.Rate = 8
	auraMist.Lifetime = NumberRange.new(1.6, 2.5)
	auraMist.Speed = NumberRange.new(1.0, 2.2)
	auraMist.SpreadAngle = Vector2.new(180, 180)
	auraMist.Parent = emitterHost

	-- Grand enlarged floating title & cleanly spaced front Aura Pad (sits inside the flowing rainbow ring with zero overlap!)
	makeFloatingTitle(model, (baseCF * CFrame.new(0, 28.4, 0.6)).Position, "วงล้อนำโชค", Color3.fromRGB(255, 224, 52), 20.5, 5.2)
	local pad = buildAuraPad(model, "LuckyWheelPad", baseCF * CFrame.new(0, 0.08, 11.0), 3.8, pink)
	zonePads.LuckyWheel = pad

	local anchor = makePart(model, "LuckyWheelPromptAnchor", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.4, 11.0), pink, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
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
		buildGiantGrenadePost(m, baseCF * CFrame.new(s * 16.8, 0, 0.4), if s == -1 then "cyber_arcade" else "dino_fossil", 0.95)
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
		{ Pos = Vector2.new(zWheel.X, zWheel.Z), R = 28 },                -- Enlarged Lucky Spin Wheel (Left of Gate)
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

-- Compute true rotated world-space Y bounds for a BasePart (handles tilted/rotated MeshParts accurately!)
local function getPartWorldYBounds(p: BasePart): (number, number)
	local cf = p.CFrame
	local hx, hy, hz = p.Size.X * 0.5, p.Size.Y * 0.5, p.Size.Z * 0.5
	local minY, maxY = math.huge, -math.huge
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local wy = cf:PointToWorldSpace(Vector3.new(sx * hx, sy * hy, sz * hz)).Y
				if wy < minY then minY = wy end
				if wy > maxY then maxY = wy end
			end
		end
	end
	return minY, maxY
end

-- Filter out broken Toolbox tree templates (bare trunks, trunk poking above canopy, fallen/sideways foliage!)
local function isTreeTemplateHealthy(tpl: Instance): (boolean, string)
	if tpl:IsA("BasePart") then
		return true, "single-part"
	end
	local trunkParts: { BasePart } = {}
	local leafParts: { BasePart } = {}
	local minY, maxY = math.huge, -math.huge
	local trunkMinY, trunkMaxY = math.huge, -math.huge
	local leafMinY, leafMaxY = math.huge, -math.huge
	for _, d in tpl:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.9 then
			local pMinY, pMaxY = getPartWorldYBounds(d)
			if pMinY < minY then minY = pMinY end
			if pMaxY > maxY then maxY = pMaxY end
			local lname = string.lower(d.Name)
			local c = d.Color
			local isTrunkName = string.find(lname, "trunk") or string.find(lname, "wood") or string.find(lname, "bark") or string.find(lname, "log") or string.find(lname, "stem") or string.find(lname, "branch")
			local isLeafName = string.find(lname, "leaf") or string.find(lname, "leaves") or string.find(lname, "foliage") or string.find(lname, "canopy") or string.find(lname, "bush") or string.find(lname, "crown")
			local isBrown = (c.R > c.G * 1.15 and c.B < c.G * 0.90) or isTrunkName ~= nil
			local isGreen = (c.G > c.R * 1.04 and c.G > c.B * 1.04) or isLeafName ~= nil
			if isBrown and not isGreen then
				table.insert(trunkParts, d)
				if pMinY < trunkMinY then trunkMinY = pMinY end
				if pMaxY > trunkMaxY then trunkMaxY = pMaxY end
			elseif isGreen then
				table.insert(leafParts, d)
				if pMinY < leafMinY then leafMinY = pMinY end
				if pMaxY > leafMaxY then leafMaxY = pMaxY end
			end
		end
	end
	local h = maxY - minY
	if h < 0.5 or #trunkParts == 0 then
		return true, string.format("ok (trunks=%d, leaves=%d)", #trunkParts, #leafParts)
	end
	if #leafParts == 0 then
		return false, "no foliage parts"
	end

	local tSum = Vector3.zero
	for _, p in trunkParts do tSum += p.Position end
	local tCenter = tSum / #trunkParts

	local lSum = Vector3.zero
	for _, p in leafParts do lSum += p.Position end
	local lCenter = lSum / #leafParts

	local horizDist = Vector2.new(lCenter.X - tCenter.X, lCenter.Z - tCenter.Z).Magnitude
	local leafMidNorm = (lCenter.Y - minY) / h
	local leafLowNorm = (leafMinY - minY) / h
	local trunkTopNorm = (trunkMaxY - minY) / h
	local leafTopNorm = (leafMaxY - minY) / h
	local offNorm = horizDist / h

	local stats = string.format("h=%.1f trunkTop=%.2f leaf=[%.2f..%.2f,mid=%.2f] off=%.2f", h, trunkTopNorm, leafLowNorm, leafTopNorm, leafMidNorm, offNorm)
	if trunkMaxY > leafMaxY + h * 0.04 then
		return false, "bare trunk pokes above leaves | " .. stats
	end
	if leafMinY < minY + h * 0.14 then
		return false, "leaves slumped near ground | " .. stats
	end
	if lCenter.Y < minY + h * 0.50 then
		return false, "foliage center too low | " .. stats
	end
	if horizDist > h * 0.30 then
		return false, "foliage shifted sideways | " .. stats
	end
	return true, "ok | " .. stats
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

	-- Safety: disable stray scripts, remove broken Toolbox welds & anchor all parts!
	for _, desc in model:GetDescendants() do
		if desc:IsA("Script") or desc:IsA("LocalScript") then
			desc.Disabled = true
		elseif desc:IsA("JointInstance") or desc:IsA("WeldConstraint") then
			desc:Destroy()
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

-- Built-in stylized sunlit meadow fallback trees (used ONLY when Workspace.LobbyTemplates is missing or empty!)
local function buildFallbackTreeTemplates(): { Model }
	local templates: { Model } = {}
	local barkDark = Color3.fromRGB(108, 72, 44)
	local barkWarm = Color3.fromRGB(128, 86, 52)

	-- 1) Rounded Sunlit Oak (multi-puff warm green crown + flared base + branch stubs)
	local oak = Instance.new("Model")
	oak.Name = "FallbackOakTree"
	makePart(oak, "TrunkBase", Vector3.new(2.2, 2.8, 2.8), CFrame.new(0, 1.1, 0) * CFrame.Angles(0, 0, math.rad(90)), barkDark, Enum.Material.Wood, Enum.PartType.Cylinder, true)
	local oakTrunk = makePart(oak, "TrunkMain", Vector3.new(8.2, 1.9, 1.9), CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, math.rad(90)), barkWarm, Enum.Material.Wood, Enum.PartType.Cylinder, true)
	oak.PrimaryPart = oakTrunk
	makePart(oak, "TrunkBranchL", Vector3.new(3.6, 0.95, 0.95), CFrame.new(-1.3, 6.8, 0.3) * CFrame.Angles(0, 0, math.rad(132)), barkDark, Enum.Material.Wood, Enum.PartType.Cylinder, false)
	makePart(oak, "TrunkBranchR", Vector3.new(3.2, 0.9, 0.9), CFrame.new(1.2, 7.2, -0.4) * CFrame.Angles(0, math.rad(25), math.rad(48)), barkDark, Enum.Material.Wood, Enum.PartType.Cylinder, false)
	makeEllipsoid(oak, "CanopyCore", Vector3.new(9.2, 7.2, 9.0), CFrame.new(0, 11.2, 0), Color3.fromRGB(72, 174, 58), Enum.Material.SmoothPlastic, false)
	makeEllipsoid(oak, "CanopyLeft", Vector3.new(6.8, 5.8, 6.6), CFrame.new(-3.2, 9.8, 1.4), Color3.fromRGB(62, 158, 52), Enum.Material.SmoothPlastic, false)
	makeEllipsoid(oak, "CanopyRight", Vector3.new(7.0, 5.8, 6.8), CFrame.new(3.1, 10.2, -1.2), Color3.fromRGB(84, 188, 66), Enum.Material.SmoothPlastic, false)
	makeEllipsoid(oak, "CanopyBack", Vector3.new(6.4, 5.4, 6.2), CFrame.new(-0.8, 10.0, -3.0), Color3.fromRGB(58, 148, 50), Enum.Material.SmoothPlastic, false)
	makeEllipsoid(oak, "CanopyCrown", Vector3.new(6.6, 4.8, 6.4), CFrame.new(0.6, 13.6, 0.8), Color3.fromRGB(108, 206, 78), Enum.Material.SmoothPlastic, false)
	table.insert(templates, oak)

	-- 2) Bright Honey-Lime Meadow Tree (broad cheerful layered canopy)
	local lime = Instance.new("Model")
	lime.Name = "FallbackMeadowTree"
	makePart(lime, "TrunkBase", Vector3.new(2.0, 2.5, 2.5), CFrame.new(0, 1.0, 0) * CFrame.Angles(0, 0, math.rad(90)), barkDark, Enum.Material.Wood, Enum.PartType.Cylinder, true)
	local limeTrunk = makePart(lime, "TrunkMain", Vector3.new(7.6, 1.65, 1.65), CFrame.new(0.15, 4.2, 0) * CFrame.Angles(0, 0, math.rad(86)), barkWarm, Enum.Material.Wood, Enum.PartType.Cylinder, true)
	lime.PrimaryPart = limeTrunk
	makePart(lime, "TrunkBranch", Vector3.new(3.0, 0.85, 0.85), CFrame.new(1.1, 6.5, 0.6) * CFrame.Angles(0, math.rad(-20), math.rad(52)), barkDark, Enum.Material.Wood, Enum.PartType.Cylinder, false)
	makeEllipsoid(lime, "CanopyMain", Vector3.new(8.8, 6.4, 8.4), CFrame.new(0.3, 10.4, 0), Color3.fromRGB(92, 194, 68), Enum.Material.SmoothPlastic, false)
	makeEllipsoid(lime, "CanopyFront", Vector3.new(6.2, 5.0, 5.8), CFrame.new(-2.4, 9.6, 2.2), Color3.fromRGB(116, 212, 82), Enum.Material.SmoothPlastic, false)
	makeEllipsoid(lime, "CanopySide", Vector3.new(6.0, 5.2, 5.8), CFrame.new(3.0, 9.8, -1.6), Color3.fromRGB(76, 178, 58), Enum.Material.SmoothPlastic, false)
	makeEllipsoid(lime, "CanopyTop", Vector3.new(6.0, 4.4, 5.6), CFrame.new(-0.2, 12.8, -0.4), Color3.fromRGB(132, 222, 92), Enum.Material.SmoothPlastic, false)
	table.insert(templates, lime)

	-- 3) Stylized Cartoon Spruce/Pine (4 overlapping tapered foliage tiers)
	local pine = Instance.new("Model")
	pine.Name = "FallbackPineTree"
	makePart(pine, "TrunkBase", Vector3.new(2.0, 2.4, 2.4), CFrame.new(0, 1.0, 0) * CFrame.Angles(0, 0, math.rad(90)), barkDark, Enum.Material.Wood, Enum.PartType.Cylinder, true)
	local pineTrunk = makePart(pine, "TrunkMain", Vector3.new(9.0, 1.65, 1.65), CFrame.new(0, 4.6, 0) * CFrame.Angles(0, 0, math.rad(90)), barkDark, Enum.Material.Wood, Enum.PartType.Cylinder, true)
	pine.PrimaryPart = pineTrunk
	local tiers = {
		{ Y = 6.8, W = 9.4, H = 4.2, Col = Color3.fromRGB(40, 134, 62), Yaw = 0 },
		{ Y = 9.4, W = 7.6, H = 4.0, Col = Color3.fromRGB(52, 154, 70), Yaw = 28 },
		{ Y = 11.8, W = 5.6, H = 3.8, Col = Color3.fromRGB(68, 176, 80), Yaw = 56 },
		{ Y = 14.0, W = 3.6, H = 3.4, Col = Color3.fromRGB(88, 196, 92), Yaw = 14 },
	}
	for ti, tr in tiers do
		makeEllipsoid(pine, "CanopyTier" .. ti, Vector3.new(tr.W, tr.H, tr.W * 0.94), CFrame.new(0, tr.Y, 0) * CFrame.Angles(0, math.rad(tr.Yaw), 0), tr.Col, Enum.Material.SmoothPlastic, false)
	end
	makeEllipsoid(pine, "CanopyTip", Vector3.new(1.8, 2.4, 1.8), CFrame.new(0, 16.0, 0), Color3.fromRGB(108, 212, 102), Enum.Material.SmoothPlastic, false)
	table.insert(templates, pine)

	return templates
end

local function arrangeTemplateTrees(parent: Instance, baseOrigin: Vector3)
	local templates: { Instance } = {}
	local usingFallback = false
	local tplFolder = getLobbyTemplatesFolder()

	if tplFolder then
		collectTemplatesRecursive(tplFolder, templates)
		if #templates > 0 then
			local healthyTemplates: { Instance } = {}
			for _, tpl in templates do
				local ok, reason = isTreeTemplateHealthy(tpl)
				if ok then
					table.insert(healthyTemplates, tpl)
					print(string.format("[BoomSquad] Tree template OK: '%s' (%s)", tpl.Name, reason))
				else
					warn(string.format("[BoomSquad] Skipped broken tree template '%s': %s", tpl.Name, reason))
				end
			end
			if #healthyTemplates > 0 then
				templates = healthyTemplates
			else
				warn("[BoomSquad] WARNING: Every tree template failed health check — keeping originals so map isn't empty.")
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
		end
	end

	if #templates == 0 then
		usingFallback = true
		for _, fb in buildFallbackTreeTemplates() do
			table.insert(templates, fb)
		end
		print(string.format("[BoomSquad] LobbyTemplates not found/empty — using %d built-in stylized meadow fallback trees", #templates))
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
	if usingFallback then
		for _, fb in templates do
			fb:Destroy()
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

	-- Twin Giant Boom Squad Slugger Bats dressed in real skins flanking the Champion Stage!
	for _, s in { -1, 1 } do
		buildGiantBatPost(m, baseCF * CFrame.new(s * 16.4, 0, 0.2), if s == -1 then "xmas_northstar" else "kitsune_shrine", 0.95, s)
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

-- ==========================================================
-- Center Plaza Holographic Rotating Skin Bundle Showcase Pedestal!
-- (Client spawns & spins the real 4-weapon WeaponModels bundle + cycles featured skins + [E] SkinShowcaseModal!)
-- ==========================================================
local function buildCenterSkinShowcase(parent: Instance, center: Vector3)
	local m = Instance.new("Model")
	m.Name = "CenterSkinShowcase"
	m.Parent = parent
	local baseCF = CFrame.new(center)

	local initAccent = Color3.fromRGB(86, 240, 255) -- cosmic_mecha signature plasma cyan
	local initPrimary = Color3.fromRGB(142, 76, 255)

	-- Clear 3D grass generously around the center showcase platform
	paintFlatGroundCircle(center, 15.5)

	-- Sleek low-profile circular beveled hologram pedestal matching the reference mockup!
	local outerRim = makePart(m, "HoloOuterRim", Vector3.new(0.68, 17.6, 17.6), baseCF * CFrame.new(0, 0.34, 0) * CFrame.Angles(0, 0, math.rad(90)), LAUNCH_SLATE, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, true)
	outerRim.CastShadow = true
	makePart(m, "HoloMidStep", Vector3.new(0.62, 14.8, 14.8), baseCF * CFrame.new(0, 0.82, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(54, 66, 94), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, true)
	local neonTrim = makePart(m, "HoloBaseNeon", Vector3.new(0.20, 17.95, 17.95), baseCF * CFrame.new(0, 0.16, 0) * CFrame.Angles(0, 0, math.rad(90)), initAccent, Enum.Material.Neon, Enum.PartType.Cylinder, false, 0.12)
	neonTrim.CastShadow = false

	-- 4 chunky diagonal bumper anchors around the pedestal base (exact mockup silhouette!)
	for ai = 0, 3 do
		local ang = math.rad(45 + ai * 90)
		local anchorCF = baseCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0.56, 8.2)
		makePart(m, "HoloAnchor" .. ai, Vector3.new(2.2, 1.15, 1.9), anchorCF, Color3.fromRGB(36, 44, 64), Enum.Material.SmoothPlastic, Enum.PartType.Block, true)
	end

	-- Crisp concentric glowing hologram projection rings on top (SurfaceGui = zero z-fighting!)
	local topHost = makePart(m, "HoloPadHost", Vector3.new(14.8, 0.08, 14.8), baseCF * CFrame.new(0, 1.16, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	topHost.CanQuery = false
	topHost.CastShadow = false
	local hsg = Instance.new("SurfaceGui")
	hsg.Name = "HoloRingsGui"
	hsg.Face = Enum.NormalId.Top
	hsg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	hsg.CanvasSize = Vector2.new(512, 512)
	hsg.LightInfluence = 0
	hsg.Brightness = 1.85
	hsg.Parent = topHost

	local ringOuter = Instance.new("Frame")
	ringOuter.Name = "RingOuter"
	ringOuter.AnchorPoint = Vector2.new(0.5, 0.5)
	ringOuter.Position = UDim2.fromScale(0.5, 0.5)
	ringOuter.Size = UDim2.fromOffset(420, 420)
	ringOuter.BackgroundTransparency = 1
	ringOuter.Parent = hsg
	UITheme.addCorner(ringOuter, UDim.new(0.5, 0))
	local rOutStroke = UITheme.addStroke(ringOuter, initAccent, 26, 0.0)
	rOutStroke.Name = "RingStroke"

	local ringInner = Instance.new("Frame")
	ringInner.Name = "RingInner"
	ringInner.AnchorPoint = Vector2.new(0.5, 0.5)
	ringInner.Position = UDim2.fromScale(0.5, 0.5)
	ringInner.Size = UDim2.fromOffset(248, 248)
	ringInner.BackgroundColor3 = initAccent
	ringInner.BackgroundTransparency = 0.35
	ringInner.BorderSizePixel = 0
	ringInner.Parent = hsg
	UITheme.addCorner(ringInner, UDim.new(0.5, 0))
	local rInStroke = UITheme.addStroke(ringInner, Color3.new(1, 1, 1), 16, 0.1)
	rInStroke.Name = "RingStroke"

	-- Soft translucent rising hologram light beam cone wrapping the floating skins!
	local beamWall = makePart(m, "HoloBeamWall", Vector3.new(7.4, 13.6, 13.6), baseCF * CFrame.new(0, 4.9, 0) * CFrame.Angles(0, 0, math.rad(90)), initAccent, Enum.Material.Neon, Enum.PartType.Cylinder, false, 0.90)
	beamWall.CanQuery = false
	beamWall.CastShadow = false

	-- Glowing soft upward hologram stardust + central PointLight
	local fxHost = makePart(m, "HoloFXHost", Vector3.new(10.5, 0.4, 10.5), baseCF * CFrame.new(0, 1.35, 0), initAccent, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	fxHost.CanQuery = false
	fxHost.CastShadow = false

	local pl = Instance.new("PointLight")
	pl.Name = "HoloLight"
	pl.Color = initAccent
	pl.Brightness = 1.9
	pl.Range = 22
	pl.Parent = fxHost

	local em = Instance.new("ParticleEmitter")
	em.Name = "HoloSparkles"
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new(initAccent, initPrimary)
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(0.3, 0.44), NumberSequenceKeypoint.new(1, 0) })
	em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.1), NumberSequenceKeypoint.new(1, 1) })
	em.LightEmission = 1
	em.Rate = 18
	em.Lifetime = NumberRange.new(1.4, 2.3)
	em.Speed = NumberRange.new(2.2, 4.2)
	em.EmissionDirection = Enum.NormalId.Top
	em.SpreadAngle = Vector2.new(10, 10)
	em.Parent = fxHost

	-- Clean floating bundle title hovering above the spinning weapons!
	local titleAnchor = makePart(m, "HoloTitleAnchor", Vector3.new(0.4, 0.4, 0.4), baseCF * CFrame.new(0, 11.4, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	titleAnchor.CanQuery = false
	titleAnchor.CastShadow = false
	local bgui = Instance.new("BillboardGui")
	bgui.Name = "HoloTitleGui"
	bgui.Size = UDim2.fromScale(15.5, 3.8)
	bgui.AlwaysOnTop = false
	bgui.MaxDistance = 220
	bgui.LightInfluence = 0
	bgui.Parent = titleAnchor
	local topTag = Instance.new("TextLabel")
	topTag.Name = "PackSub"
	topTag.Size = UDim2.fromScale(1, 0.38)
	topTag.BackgroundTransparency = 1
	topTag.Font = UITheme.Fonts.Body
	topTag.TextScaled = true
	topTag.TextColor3 = initAccent
	topTag.TextStrokeColor3 = Color3.fromRGB(16, 12, 24)
	topTag.TextStrokeTransparency = 0
	topTag.Text = "แพ็กแนะนำ • กด [E] ดู 3D"
	topTag.Parent = bgui
	local mainTag = Instance.new("TextLabel")
	mainTag.Name = "PackTitle"
	mainTag.Position = UDim2.fromScale(0, 0.36)
	mainTag.Size = UDim2.fromScale(1, 0.64)
	mainTag.BackgroundTransparency = 1
	mainTag.Font = UITheme.Fonts.Display
	mainTag.TextScaled = true
	mainTag.TextColor3 = Color3.fromRGB(255, 232, 138)
	mainTag.TextStrokeColor3 = Color3.fromRGB(20, 12, 8)
	mainTag.TextStrokeTransparency = 0
	mainTag.Text = "ดาราจักรไร้สิ้นสุด • 1,150 C"
	mainTag.Parent = bgui

	-- Interactive [E] prompt right on the pedestal (client opens SkinShowcaseModal for active rotating pack!)
	local promptHost = makePart(m, "CenterShowcasePromptAnchor", Vector3.new(1, 1, 1), baseCF * CFrame.new(0, 3.2, 0), initAccent, Enum.Material.SmoothPlastic, Enum.PartType.Block, false, 1)
	promptHost.CanQuery = false
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CenterSkinShowcasePrompt"
	prompt.ObjectText = "แพ็กสกินแนะนำ"
	prompt.ActionText = "กด [E] ดูสกิน 3D / ซื้อ"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 15
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptHost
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
	table.clear(pendingWeaponDisplays)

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

	-- Dead-Center Plaza: Holographic Rotating Skin Bundle Showcase Pedestal!
	buildCenterSkinShowcase(folder, baseOrigin + Vector3.new(0, 0, -10))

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
	paintFlatGroundCircle((weaponCF * CFrame.new(-1.0, 0, 2.8)).Position, 30.5)
	-- Smooth single flowing fiery Armory War Aura Ring surrounding enlarged Weapon Shop + sandbags + weapons + [E] pad!
	buildShopAuraRing(
		weaponStall,
		"WeaponShopAuraRing",
		weaponCF * CFrame.new(-1.0, 0.14, 2.8),
		54.0,
		ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 62, 42)),
			ColorSequenceKeypoint.new(0.28, Color3.fromRGB(255, 136, 36)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 224, 62)),
			ColorSequenceKeypoint.new(0.80, Color3.fromRGB(255, 98, 42)),
			ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 62, 42)),
		})
	)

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
	-- Rebuild weapon displays with real Blender Skin v2 GLB meshes once WeaponMeshPreloader finishes!
	if #pendingWeaponDisplays > 0 then
		local capturedFolder = folder
		local list = table.clone(pendingWeaponDisplays)
		task.spawn(function()
			while not (ReplicatedStorage:GetAttribute("WeaponMeshesReady") == true and ReplicatedStorage:GetAttribute("SkinMeshesReady") == true) do
				if capturedFolder.Parent == nil then
					return
				end
				task.wait(0.25)
			end
			if capturedFolder.Parent == nil then
				return
			end
			local rebuilt = 0
			for _, entry in list do
				if entry.parent and entry.parent.Parent then
					-- Read live post-ScaleTo/ground-seat CFrame & Scale from the existing model pivot before replacing!
					local liveCF = if entry.pivot and entry.pivot.Parent then entry.pivot.CFrame else entry.model:GetPivot()
					local liveScale = entry.scale
					if entry.parent:IsA("Model") then
						liveScale = entry.scale * entry.parent:GetScale()
					end
					if entry.model and entry.model.Parent then
						entry.model:Destroy()
					end
					buildRealWeaponDisplay(entry.parent, liveCF, entry.weaponId, entry.skinId, liveScale, entry.isHero, true)
					rebuilt += 1
				end
			end
			print(string.format("[BoomSquad] Rebuilt %d Lobby Skin v2 weapon displays after preloader finished", rebuilt))
		end)
	end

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
