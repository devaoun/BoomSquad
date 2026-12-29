-- 10 Non-Lego Visual Style Showcase Maps for Boom Squad (Server destructible CSG + Client 3D UI preview!).
-- Each map demonstrates a completely distinct visual/art direction (ZERO Lego studs, smooth surfaces,
-- style-authentic native PBR/stylized materials, custom silhouettes) while strictly preserving:
--   1) Worm-Scale perspective (giant roots, origami craft desk, voxel blocks, PC motherboard, comic backyard,
--      clay garden, freezer ice tray, pocket-watch gears, candy box).
--   2) 100% Flush Single-Layer Z-Plane: every part sits strictly within Z = [-5.00, +5.00] (D = 10 studs).
--   3) 100% Climbable & Destructible: smooth ramps, <= 2.0-stud steps, flush Y = 4 bridges, and 100% solid
--      CSG-carvable primitives (Block, Z-rotated Block, Z-axis Cylinder, WedgePart).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MossySurfaceStyle = require(ReplicatedStorage.Shared.MossySurfaceStyle)

local StyleMapBuilders = {}

local Z = Config.PLANE_Z
local D = Config.ISLAND_THICKNESS_Z

type StyleCtx = {
	parent: Instance,
	isPreview: boolean,
	box: (self: StyleCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?) -> Part,
	chunks: (self: StyleCtx, prefix: string, x0: number, x1: number, y0: number, y1: number, colors: { Color3 }, mat: Enum.Material, chunkW: number?, refl: number?, transp: number?) -> (),
	rotBox: (self: StyleCtx, name: string, cx: number, cy: number, w: number, h: number, degZ: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?) -> Part,
	rampR: (self: StyleCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?) -> WedgePart,
	rampL: (self: StyleCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?) -> WedgePart,
	rotWedge: (self: StyleCtx, name: string, cx: number, cy: number, w: number, h: number, degZ: number, flipX: boolean, color: Color3, mat: Enum.Material, refl: number?, transp: number?) -> WedgePart,
	disc: (self: StyleCtx, name: string, cx: number, cy: number, dia: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?) -> Part,
	stairsR: (self: StyleCtx, prefix: string, x0: number, stepW: number, yBot: number, yStartTop: number, count: number, stepH: number, colors: { Color3 }, mat: Enum.Material, refl: number?) -> (),
	stairsL: (self: StyleCtx, prefix: string, xRight: number, stepW: number, yBot: number, yStartTop: number, count: number, stepH: number, colors: { Color3 }, mat: Enum.Material, refl: number?) -> (),
	bridge: (self: StyleCtx, prefix: string, x0: number, x1: number, yTop: number, thick: number, colors: { Color3 }, mat: Enum.Material, segW: number?, refl: number?) -> (),
	strataBase: (self: StyleCtx, prefix: string, x0: number, x1: number, layers: { { y0: number, y1: number, cols: { Color3 }, mat: Enum.Material, refl: number? } }, holeX0: number?, holeX1: number?, holeY0: number?, holeY1: number?) -> (),
}

local function stampSmooth(part: BasePart, name: string, color: Color3, mat: Enum.Material, isPreview: boolean, refl: number?, transp: number?)
	part.Name = name
	part.Color = color
	part.Material = mat
	part.Reflectance = refl or 0
	part.Transparency = transp or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.LeftSurface = Enum.SurfaceType.Smooth
	part.RightSurface = Enum.SurfaceType.Smooth
	part.FrontSurface = Enum.SurfaceType.Smooth
	part.BackSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = not isPreview
	part.CanQuery = not isPreview
	part.CanTouch = false
	part.CastShadow = not isPreview
	if not isPreview then
		part:SetAttribute("KeepCustomSurface", true)
		part:SetAttribute(MossySurfaceStyle.Attribute, "Soil")
	end
end

local function createCtx(parent: Instance, isPreview: boolean): StyleCtx
	local ctx = {} :: any
	ctx.parent = parent
	ctx.isPreview = isPreview

	function ctx:box(name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?): Part
		local w = math.max(0.3, x1 - x0)
		local h = math.max(0.3, y1 - y0)
		local p = Instance.new("Part")
		p.Size = Vector3.new(w, h, D)
		p.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z)
		stampSmooth(p, name, color, mat, self.isPreview, refl, transp)
		p.Parent = self.parent
		return p
	end

	function ctx:chunks(prefix: string, x0: number, x1: number, y0: number, y1: number, colors: { Color3 }, mat: Enum.Material, chunkW: number?, refl: number?, transp: number?)
		local step = if self.isPreview then math.max(24, (chunkW or 14) * 2) else (chunkW or 14)
		if self.isPreview and #colors == 1 then
			self:box(prefix, x0, x1, y0, y1, colors[1], mat, refl, transp)
			return
		end
		local x = x0
		local idx = 1
		while x < x1 - 0.05 do
			local w = math.min(step, x1 - x)
			local col = colors[((idx - 1) % #colors) + 1]
			self:box(prefix .. "_" .. idx, x, x + w, y0, y1, col, mat, refl, transp)
			x += w
			idx += 1
		end
	end

	-- Z-rotated box: stays 100% flush within World Z = [-D/2, +D/2]!
	function ctx:rotBox(name: string, cx: number, cy: number, w: number, h: number, degZ: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?): Part
		local p = Instance.new("Part")
		p.Size = Vector3.new(math.max(0.3, w), math.max(0.3, h), D)
		p.CFrame = CFrame.new(cx, cy, Z) * CFrame.Angles(0, 0, math.rad(degZ))
		stampSmooth(p, name, color, mat, self.isPreview, refl, transp)
		p.Parent = self.parent
		return p
	end

	-- Smooth slope UP from left (x0, y0) to right (x1, y1): `/`
	function ctx:rampR(name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?): WedgePart
		local w = math.max(0.4, x1 - x0)
		local h = math.max(0.4, y1 - y0)
		local wp = Instance.new("WedgePart")
		wp.Size = Vector3.new(D, h, w)
		wp.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z) * CFrame.Angles(0, math.rad(90), 0)
		stampSmooth(wp, name, color, mat, self.isPreview, refl, transp)
		wp.Parent = self.parent
		return wp
	end

	-- Smooth slope UP from right (x1, y0) to left (x0, y1): `\`
	function ctx:rampL(name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?): WedgePart
		local w = math.max(0.4, x1 - x0)
		local h = math.max(0.4, y1 - y0)
		local wp = Instance.new("WedgePart")
		wp.Size = Vector3.new(D, h, w)
		wp.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z) * CFrame.Angles(0, math.rad(-90), 0)
		stampSmooth(wp, name, color, mat, self.isPreview, refl, transp)
		wp.Parent = self.parent
		return wp
	end

	-- Arbitrary Z-angle triangular facet: local X still maps to World Z = [-D/2, +D/2]!
	function ctx:rotWedge(name: string, cx: number, cy: number, w: number, h: number, degZ: number, flipX: boolean, color: Color3, mat: Enum.Material, refl: number?, transp: number?): WedgePart
		local wp = Instance.new("WedgePart")
		wp.Size = Vector3.new(D, math.max(0.4, h), math.max(0.4, w))
		wp.CFrame = CFrame.new(cx, cy, Z) * CFrame.Angles(0, 0, math.rad(degZ)) * CFrame.Angles(0, math.rad(if flipX then -90 else 90), 0)
		stampSmooth(wp, name, color, mat, self.isPreview, refl, transp)
		wp.Parent = self.parent
		return wp
	end

	-- Z-axis cylinder disc: circular silhouette in XY, flat flush faces at Z = ±D/2!
	function ctx:disc(name: string, cx: number, cy: number, dia: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(D, dia, dia)
		p.CFrame = CFrame.new(cx, cy, Z) * CFrame.Angles(0, math.rad(90), 0)
		stampSmooth(p, name, color, mat, self.isPreview, refl, transp)
		p.Parent = self.parent
		return p
	end

	function ctx:stairsR(prefix: string, x0: number, stepW: number, yBot: number, yStartTop: number, count: number, stepH: number, colors: { Color3 }, mat: Enum.Material, refl: number?)
		for i = 1, count do
			local sx0 = x0 + (i - 1) * stepW
			local syTop = yStartTop + (i - 1) * stepH
			local col = colors[((i - 1) % #colors) + 1]
			self:box(prefix .. "_S" .. i, sx0, sx0 + stepW, yBot, syTop, col, mat, refl)
		end
	end

	function ctx:stairsL(prefix: string, xRight: number, stepW: number, yBot: number, yStartTop: number, count: number, stepH: number, colors: { Color3 }, mat: Enum.Material, refl: number?)
		for i = 1, count do
			local sx1 = xRight - (i - 1) * stepW
			local syTop = yStartTop + (i - 1) * stepH
			local col = colors[((i - 1) % #colors) + 1]
			self:box(prefix .. "_S" .. i, sx1 - stepW, sx1, yBot, syTop, col, mat, refl)
		end
	end

	function ctx:bridge(prefix: string, x0: number, x1: number, yTop: number, thick: number, colors: { Color3 }, mat: Enum.Material, segW: number?, refl: number?)
		self:chunks(prefix, x0, x1, yTop - thick, yTop, colors, mat, segW or 4, refl)
	end

	function ctx:strataBase(prefix: string, x0: number, x1: number, layers: { { y0: number, y1: number, cols: { Color3 }, mat: Enum.Material, refl: number? } }, holeX0: number?, holeX1: number?, holeY0: number?, holeY1: number?)
		for idx, l in layers do
			if holeX0 and holeX1 and holeY0 and holeY1 and l.y1 > holeY0 and l.y0 < holeY1 then
				if holeX0 > x0 + 0.4 then
					self:chunks(prefix .. "_L" .. idx .. "A", x0, holeX0, l.y0, l.y1, l.cols, l.mat, 14, l.refl)
				end
				if x1 > holeX1 + 0.4 then
					self:chunks(prefix .. "_L" .. idx .. "B", holeX1, x1, l.y0, l.y1, l.cols, l.mat, 14, l.refl)
				end
			else
				self:chunks(prefix .. "_L" .. idx, x0, x1, l.y0, l.y1, l.cols, l.mat, 14, l.refl)
			end
		end
	end

	return ctx
end

-- ==========================================================
-- STYLE 1 (#11): REALISTIC NATURE PBR (สไตล์สมจริงธรรมชาติ)
-- Rich PBR Mud, Basalt, Slate, LeafyGrass & Wood with curved river boulders & gnarled roots!
-- ==========================================================
local function buildRealisticPBR(ctx: StyleCtx)
	local basalt = Color3.fromRGB(72, 76, 80)
	local slate = Color3.fromRGB(102, 106, 104)
	local mud = Color3.fromRGB(84, 62, 46)
	local soil = Color3.fromRGB(108, 82, 58)
	local moss = Color3.fromRGB(78, 126, 62)
	local mossLight = Color3.fromRGB(96, 144, 72)
	local rootDark = Color3.fromRGB(92, 64, 42)
	local rootMid = Color3.fromRGB(122, 88, 58)
	local birch = Color3.fromRGB(206, 198, 180)
	local shroomCap = Color3.fromRGB(148, 88, 54)
	local shroomStem = Color3.fromRGB(214, 202, 178)

	local baseLayers = {
		{ y0 = -22, y1 = -13, cols = { basalt, slate }, mat = Enum.Material.Basalt },
		{ y0 = -13, y1 = -4, cols = { mud }, mat = Enum.Material.Mud },
		{ y0 = -4, y1 = 1.8, cols = { soil }, mat = Enum.Material.Ground },
		{ y0 = 1.8, y1 = 4, cols = { moss, mossLight }, mat = Enum.Material.LeafyGrass },
	}

	-- Left Island: Riverbank + Rounded Boulder Shoulders + Gnarled Root Arch & Forest Mushroom Grotto
	ctx:strataBase("L_Bank", -110, -38, baseLayers, -82, -68, -12, -4)
	ctx:disc("L_BoulderEdge", -104, -10, 18, slate, Enum.Material.Slate)
	-- Smooth mossy root slope climbing right->left (-42 to -66: Y=4->13, -66 to -84: Y=13->20)
	ctx:rampL("L_RootSlope1", -66, -42, 4, 13, moss, Enum.Material.LeafyGrass)
	ctx:box("L_RootFill1", -70, -66, 4, 13, rootMid, Enum.Material.Wood)
	-- Open crawl-through root hollow (-86..-70, Y=4..12 open!)
	ctx:box("L_RootPillarL", -104, -86, 4, 14, rootDark, Enum.Material.Wood)
	ctx:chunks("L_RootArch", -104, -66, 13, 18, { rootMid, rootDark }, Enum.Material.Wood, 13)
	ctx:rampL("L_RootSlope2", -84, -66, 13, 21, mossLight, Enum.Material.LeafyGrass)
	ctx:chunks("L_RootCrown", -104, -84, 18, 22, { moss, mossLight }, Enum.Material.LeafyGrass, 10)
	-- Wild brown forest mushroom growing from the mossy root crown
	ctx:box("L_ShroomStem", -98, -91, 22, 27, shroomStem, Enum.Material.Wood)
	ctx:rampR("L_ShroomCapL", -104, -95, 27, 31, shroomCap, Enum.Material.Ground)
	ctx:rampL("L_ShroomCapR", -95, -86, 27, 31, shroomCap, Enum.Material.Ground)

	-- Fallen Birch-Bark Bridge (flush at Y = 4!)
	ctx:box("BridgeL_Heart", -38, -26, 1.4, 3.0, rootMid, Enum.Material.Wood)
	ctx:box("BridgeL_Bark", -38, -26, 3.0, 4.0, birch, Enum.Material.WoodPlanks)

	-- Center Island: Rounded Mossy River-Boulder Hill (overlapping Z-discs + climbable mossy wedges!)
	ctx:strataBase("C_Bank", -26, 26, baseLayers)
	ctx:rampR("C_MossSlopeL", -24, -10, 4, 13, moss, Enum.Material.LeafyGrass)
	ctx:rampL("C_MossSlopeR", 10, 24, 4, 13, moss, Enum.Material.LeafyGrass)
	ctx:chunks("C_BoulderCore", -10, 10, 4, 15, { slate, basalt }, Enum.Material.Slate, 10)
	ctx:disc("C_BoulderDiscL", -7, 10, 14, slate, Enum.Material.Slate)
	ctx:disc("C_BoulderDiscR", 7, 10, 14, basalt, Enum.Material.Basalt)
	ctx:rampR("C_SummitSlopeL", -12, -5, 13, 18, mossLight, Enum.Material.LeafyGrass)
	ctx:rampL("C_SummitSlopeR", 5, 12, 13, 18, mossLight, Enum.Material.LeafyGrass)
	ctx:box("C_SummitMoss", -5, 5, 13, 18.5, moss, Enum.Material.LeafyGrass)

	-- Mossy Driftwood Bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.2, { rootMid, rootDark }, Enum.Material.Wood, 6)

	-- Right Island: Creek Pebble Bank + Mossy Slope up to Fallen Giant Pine Cone & Slate Cliff
	ctx:strataBase("R_Bank", 38, 110, baseLayers)
	ctx:disc("R_RiverStone", 104, -9, 17, basalt, Enum.Material.Basalt)
	ctx:rampR("R_CreekRamp1", 42, 66, 4, 14, mossLight, Enum.Material.LeafyGrass)
	ctx:chunks("R_SlateMid", 66, 106, 4, 14, { slate, soil }, Enum.Material.Slate, 14)
	ctx:rampR("R_CreekRamp2", 68, 86, 14, 22, moss, Enum.Material.LeafyGrass)
	ctx:chunks("R_SlateTop", 86, 106, 14, 22, { slate }, Enum.Material.Slate, 10)
	-- Angled woody pine-cone scales resting on top of the right cliff!
	for i = 0, 2 do
		ctx:rotBox("R_ConeScale_" .. i, 92 + i * 4.2, 23.5 + i * 1.2, 6.5, 4.2, -16, if i % 2 == 0 then rootDark else rootMid, Enum.Material.Wood)
	end
end

-- ==========================================================
-- STYLE 2 (#12): STYLIZED LOW-POLY (สไตล์โลว์โพลี)
-- Faceted triangular & angular geometric polygons in crisp matte indie colors!
-- ==========================================================
local function buildLowPolyStylized(ctx: StyleCtx)
	local polyGrassA = Color3.fromRGB(84, 206, 132)
	local polyGrassB = Color3.fromRGB(62, 182, 118)
	local polyRockA = Color3.fromRGB(228, 136, 98)
	local polyRockB = Color3.fromRGB(196, 104, 78)
	local polyRockC = Color3.fromRGB(154, 78, 68)
	local honeyA = Color3.fromRGB(252, 198, 68)
	local honeyB = Color3.fromRGB(234, 162, 42)
	local crystalA = Color3.fromRGB(98, 214, 236)
	local crystalB = Color3.fromRGB(246, 112, 152)
	local leafBridge = Color3.fromRGB(108, 220, 156)
	local M = Enum.Material.SmoothPlastic

	local polyBase = {
		{ y0 = -22, y1 = -13, cols = { polyRockC, polyRockB }, mat = M },
		{ y0 = -13, y1 = -3, cols = { polyRockB, polyRockA }, mat = M },
		{ y0 = -3, y1 = 2, cols = { polyRockA, polyRockB }, mat = M },
		{ y0 = 2, y1 = 4, cols = { polyGrassA, polyGrassB }, mat = M },
	}

	-- Left Island: Faceted Polygon Cliff + Climbable Low-Poly Honeycomb Spire!
	ctx:strataBase("L_Poly", -110, -38, polyBase)
	ctx:rotWedge("L_FacetBevel", -104, -8, 12, 16, 12, true, polyRockC, M)
	-- Faceted 2.0-stud geometric steps & ramps rising right -> left
	ctx:rampL("L_HoneyRamp1", -62, -42, 4, 12, honeyA, M)
	ctx:box("L_HoneyMid", -72, -62, 4, 12, honeyB, M)
	-- Hollow angular honeycomb tunnel (-86..-72, Y=4..12 open!)
	ctx:box("L_HoneyWallL", -102, -86, 4, 13, honeyB, M)
	ctx:chunks("L_HoneyTier2", -102, -66, 12, 18, { honeyA, honeyB }, M, 12)
	ctx:rampL("L_HoneyRamp2", -80, -64, 12, 20, honeyA, M)
	ctx:box("L_HoneyCrown", -98, -80, 18, 24, honeyA, M)
	ctx:rampR("L_HoneyPeakL", -102, -91, 24, 29, honeyB, M)
	ctx:rampL("L_HoneyPeakR", -91, -80, 24, 29, honeyA, M)

	-- Folded Low-Poly Leaf Bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { leafBridge, polyGrassB }, M, 6)

	-- Center Island: Symmetric Faceted Low-Poly Crystal Lotus Peak!
	ctx:strataBase("C_Poly", -26, 26, polyBase)
	ctx:rampR("C_FacetL1", -24, -10, 4, 13, polyGrassA, M)
	ctx:rampL("C_FacetR1", 10, 24, 4, 13, polyGrassB, M)
	ctx:box("C_FacetCore", -10, 10, 4, 14, crystalA, M)
	ctx:rampR("C_LotusL", -10, -2, 14, 20, crystalB, M)
	ctx:rampL("C_LotusR", 2, 10, 14, 20, crystalB, M)
	ctx:box("C_LotusTip", -3, 3, 14, 21, honeyA, M)

	-- Right Folded Low-Poly Leaf Bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.0, { polyGrassB, leafBridge }, M, 6)

	-- Right Island: Dual-Slope Faceted Polygon Mesa & Angular Origami Acorn/Crystal Spire
	ctx:strataBase("R_Poly", 38, 110, polyBase)
	ctx:rampR("R_PolySlope1", 42, 64, 4, 13, polyGrassA, M)
	ctx:chunks("R_PolyMid", 64, 106, 4, 13, { polyRockA, polyRockB }, M, 14)
	ctx:rampR("R_PolySlope2", 66, 86, 13, 21, polyGrassB, M)
	ctx:chunks("R_PolyTop", 86, 106, 13, 22, { crystalA, polyGrassA }, M, 10)
	-- Faceted low-poly crystal shards angled cleanly from the summit!
	ctx:rotBox("R_Shard1", 93, 24, 6, 10, -18, crystalA, M)
	ctx:rotBox("R_Shard2", 100, 25, 6, 12, 14, crystalB, M)
end

-- ==========================================================
-- STYLE 3 (#13): VOXEL CUBE CRAFT (สไตล์ว็อกเซลบล็อกเหลี่ยม)
-- Strict 4x4 textured cubic voxels (Grass, Ground, Cobblestone, WoodPlanks, Ore — ZERO Lego studs!)
-- ==========================================================
local function buildVoxelCraft(ctx: StyleCtx)
	local grassCol = Color3.fromRGB(92, 178, 66)
	local dirtCol = Color3.fromRGB(134, 94, 58)
	local cobbleA = Color3.fromRGB(122, 126, 130)
	local cobbleB = Color3.fromRGB(104, 108, 114)
	local diamondOre = Color3.fromRGB(82, 226, 232)
	local goldOre = Color3.fromRGB(246, 202, 56)
	local plankA = Color3.fromRGB(178, 136, 78)
	local plankB = Color3.fromRGB(154, 114, 62)
	local shroomRed = Color3.fromRGB(206, 54, 48)
	local shroomWhite = Color3.fromRGB(242, 238, 226)
	local brickCol = Color3.fromRGB(168, 82, 66)

	local function voxelGrid(prefix: string, x0: number, x1: number, holeX0: number?, holeX1: number?)
		local step = if ctx.isPreview then 8 else 4
		local x = x0
		local c = 1
		while x < x1 - 0.1 do
			local nx = math.min(x1, x + step)
			-- Cobblestone bottom rows (-22..-6) with occasional ore voxels!
			local oreCol = if c % 5 == 0 then diamondOre elseif c % 3 == 0 then goldOre else cobbleA
			ctx:box(prefix .. "_Bed_" .. c, x, nx, -22, -14, cobbleB, Enum.Material.Cobblestone)
			ctx:box(prefix .. "_Stone_" .. c, x, nx, -14, -6, oreCol, if oreCol == cobbleA then Enum.Material.Cobblestone else Enum.Material.Foil)
			-- Dirt middle (-6..0) with optional mine-shaft hole
			local inHole = holeX0 ~= nil and holeX1 ~= nil and nx > holeX0 and x < holeX1
			if not inHole then
				ctx:box(prefix .. "_Dirt_" .. c, x, nx, -6, 0, dirtCol, Enum.Material.Ground)
			end
			-- Grass voxel top block (0..4)
			ctx:box(prefix .. "_Grass_" .. c, x, nx, 0, 4, grassCol, Enum.Material.Grass)
			x = nx
			c += 1
		end
	end

	-- Left Island (-108..-40): Voxel Mine Shaft + Half-Slab Stairs + Giant Voxel Toadstool
	voxelGrid("L_Vox", -108, -40, -84, -68)
	ctx:stairsL("L_SlabStairs", -44, 4.0, 4, 6, 5, 2.0, { plankA, plankB }, Enum.Material.WoodPlanks)
	-- Open cobblestone bunker (-92..-80, Y=4..12 open!)
	ctx:box("L_BunkR", -80, -64, 4, 14, cobbleA, Enum.Material.Cobblestone)
	ctx:box("L_BunkL", -104, -92, 4, 14, cobbleB, Enum.Material.Cobblestone)
	ctx:box("L_RoofStep", -68, -64, 14, 16, plankA, Enum.Material.WoodPlanks)
	ctx:chunks("L_BunkRoof", -104, -68, 14, 18, { plankA, plankB }, Enum.Material.WoodPlanks, 8)
	-- Voxel Mushroom on roof
	ctx:box("L_VoxStem", -92, -84, 18, 24, shroomWhite, Enum.Material.SmoothPlastic)
	ctx:chunks("L_VoxCap", -100, -76, 24, 28, { shroomRed, shroomWhite, shroomRed }, Enum.Material.SmoothPlastic, 8)

	-- Voxel Wood-Slab Bridge (-40..-24, flush at Y = 4!)
	ctx:bridge("BridgeL", -40, -24, 4, 2.0, { plankA, plankB }, Enum.Material.WoodPlanks, 4)

	-- Center Island (-24..24): Stepped Voxel Slab Pyramid
	voxelGrid("C_Vox", -24, 24)
	ctx:chunks("C_Step1", -20, 20, 4, 6, { grassCol }, Enum.Material.Grass, 8)
	ctx:chunks("C_Step2", -16, 16, 6, 8, { dirtCol }, Enum.Material.Ground, 8)
	ctx:chunks("C_Step3", -12, 12, 8, 10, { grassCol }, Enum.Material.Grass, 8)
	ctx:chunks("C_Step4", -8, 8, 10, 12, { plankA }, Enum.Material.WoodPlanks, 8)
	ctx:box("C_Step5", -4, 4, 12, 14, goldOre, Enum.Material.Foil, 0.18)

	-- Right Voxel Wood-Slab Bridge (24..40, flush at Y = 4!)
	ctx:bridge("BridgeR", 24, 40, 4, 2.0, { plankB, plankA }, Enum.Material.WoodPlanks, 4)

	-- Right Island (40..108): Voxel Slab Stairs + Giant Voxel Crafting Bench & Brick Furnace!
	voxelGrid("R_Vox", 40, 108)
	ctx:stairsR("R_SlabStairs", 44, 4.0, 4, 6, 6, 2.0, { cobbleA, plankA }, Enum.Material.WoodPlanks)
	ctx:chunks("R_CraftBody", 68, 88, 4, 16, { plankA, plankB }, Enum.Material.WoodPlanks, 10)
	ctx:chunks("R_CraftTop", 68, 88, 16, 18, { dirtCol, plankA }, Enum.Material.Wood, 5)
	ctx:chunks("R_Furnace", 88, 104, 4, 22, { brickCol, cobbleB }, Enum.Material.Brick, 8)
end

-- ==========================================================
-- STYLE 4 (#14): CYBERPUNK NEON PCB (สไตล์นีออนไซเบอร์)
-- Dark anodized Metal/Basalt motherboard, copper heatsink steps & glowing Neon circuit traces!
-- ==========================================================
local function buildNeonCyberpunk(ctx: StyleCtx)
	local pcbDark = Color3.fromRGB(22, 34, 38)
	local carbon = Color3.fromRGB(32, 36, 46)
	local gunmetal = Color3.fromRGB(58, 66, 82)
	local copper = Color3.fromRGB(198, 114, 62)
	local neonCyan = Color3.fromRGB(36, 238, 255)
	local neonMag = Color3.fromRGB(255, 56, 198)
	local neonLime = Color3.fromRGB(118, 255, 92)

	local pcbLayers = {
		{ y0 = -22, y1 = -13, cols = { carbon }, mat = Enum.Material.Basalt },
		{ y0 = -13, y1 = -4, cols = { pcbDark }, mat = Enum.Material.Metal, refl = 0.12 },
		{ y0 = -4, y1 = -2.2, cols = { neonCyan, gunmetal }, mat = Enum.Material.Neon },
		{ y0 = -2.2, y1 = 2.2, cols = { pcbDark, carbon }, mat = Enum.Material.Basalt },
		{ y0 = 2.2, y1 = 4, cols = { gunmetal }, mat = Enum.Material.DiamondPlate, refl = 0.15 },
	}

	-- Left Island: PCB Motherboard + RGB RAM/Copper Heatsink Stairs + CPU Tower!
	ctx:strataBase("L_PCB", -110, -38, pcbLayers)
	ctx:stairsL("L_HeatsinkSteps", -42, 4.5, 4, 6, 7, 2.0, { copper, gunmetal }, Enum.Material.Metal, 0.20)
	-- Hollow CPU Socket Chamber (-94..-80, Y=4..12 open!)
	ctx:box("L_SocL", -106, -94, 4, 18, carbon, Enum.Material.Metal, 0.18)
	ctx:box("L_SocR", -80, -73.5, 4, 18, carbon, Enum.Material.Metal, 0.18)
	ctx:box("L_CpuDie", -106, -73.5, 18, 20, gunmetal, Enum.Material.DiamondPlate, 0.22)
	ctx:box("L_CpuNeon", -103, -77, 20, 22, neonCyan, Enum.Material.Neon)
	ctx:box("L_CpuCap", -100, -80, 22, 24, carbon, Enum.Material.Metal, 0.25)

	-- Glowing Cyan Ribbon-Bus Bridge (flush at Y = 4!)
	ctx:box("BridgeL_Bus", -38, -26, 1.8, 3.2, neonCyan, Enum.Material.Neon)
	ctx:box("BridgeL_Top", -38, -26, 3.2, 4.0, gunmetal, Enum.Material.DiamondPlate, 0.18)

	-- Center Island: Giant IC Microchip Overpass with Neon Tunnel!
	ctx:strataBase("C_PCB", -26, 26, pcbLayers)
	ctx:rampR("C_PinRampL", -24, -12, 4, 13, gunmetal, Enum.Material.Metal, 0.22)
	ctx:rampL("C_PinRampR", 12, 24, 4, 13, gunmetal, Enum.Material.Metal, 0.22)
	-- Hollow glowing tunnel (-7..7, Y=4..11 open!)
	ctx:box("C_ChipLegL", -12, -7, 4, 13, carbon, Enum.Material.Metal)
	ctx:box("C_ChipLegR", 7, 12, 4, 13, carbon, Enum.Material.Metal)
	ctx:box("C_ChipNeon", -13, 13, 13, 14.5, neonMag, Enum.Material.Neon)
	ctx:chunks("C_ChipTop", -14, 14, 14.5, 18, { carbon, gunmetal }, Enum.Material.DiamondPlate, 14, 0.20)

	-- Glowing Magenta Ribbon-Bus Bridge (flush at Y = 4!)
	ctx:box("BridgeR_Bus", 26, 38, 1.8, 3.2, neonMag, Enum.Material.Neon)
	ctx:box("BridgeR_Top", 26, 38, 3.2, 4.0, gunmetal, Enum.Material.DiamondPlate, 0.18)

	-- Right Island: Angled GPU Shroud Ramp + Twin Neon Capacitor Towers!
	ctx:strataBase("R_PCB", 38, 110, pcbLayers)
	ctx:rampR("R_GpuRamp1", 42, 64, 4, 13, gunmetal, Enum.Material.DiamondPlate, 0.18)
	ctx:chunks("R_GpuMid", 64, 106, 4, 13, { carbon, copper }, Enum.Material.Metal, 14, 0.18)
	ctx:box("R_GpuNeonStrip", 64, 86, 11.5, 13, neonLime, Enum.Material.Neon)
	ctx:rampR("R_GpuRamp2", 66, 86, 13, 21, copper, Enum.Material.Metal, 0.22)
	ctx:box("R_CapBase", 86, 106, 13, 21, carbon, Enum.Material.Metal, 0.20)
	-- Capacitor tower steps on summit
	ctx:box("R_Cap1", 88, 96, 21, 26, gunmetal, Enum.Material.Metal, 0.25)
	ctx:box("R_Cap1Ring", 89, 95, 26, 27.5, neonCyan, Enum.Material.Neon)
	ctx:box("R_Cap2", 97, 105, 21, 29, gunmetal, Enum.Material.Metal, 0.25)
	ctx:box("R_Cap2Ring", 98, 104, 29, 30.5, neonMag, Enum.Material.Neon)
end

-- ==========================================================
-- STYLE 5 (#15): 2D CARTOON CEL-SHADE (สไตล์การ์ตูนตัดเส้น)
-- Bold flat comic-book colors framed by solid dark ink-black outline borders!
-- ==========================================================
local function buildCelCartoon(ctx: StyleCtx)
	local ink = Color3.fromRGB(24, 18, 26)
	local celGrass = Color3.fromRGB(98, 224, 72)
	local celDirt = Color3.fromRGB(218, 142, 68)
	local celDirtSub = Color3.fromRGB(186, 112, 48)
	local bowlRed = Color3.fromRGB(244, 68, 64)
	local boneWhite = Color3.fromRGB(252, 248, 236)
	local cheeseYel = Color3.fromRGB(255, 214, 48)
	local bootBlue = Color3.fromRGB(68, 156, 246)
	local M = Enum.Material.SmoothPlastic

	local function celBox(name: string, x0: number, x1: number, y0: number, y1: number, fillCol: Color3, borderT: number?)
		local t = borderT or 1.1
		if ctx.isPreview then
			ctx:box(name .. "_Ink", x0, x1, y0, y1, ink, M)
			if (x1 - x0) > t * 2.4 and (y1 - y0) > t * 2.4 then
				ctx:box(name .. "_Fill", x0 + t, x1 - t, y0 + t, y1 - t, fillCol, M)
			end
			return
		end
		ctx:chunks(name .. "_BotInk", x0, x1, y0, y0 + t, { ink }, M, 16)
		ctx:chunks(name .. "_TopInk", x0, x1, y1 - t, y1, { ink }, M, 16)
		ctx:box(name .. "_LInk", x0, x0 + t, y0 + t, y1 - t, ink, M)
		ctx:box(name .. "_RInk", x1 - t, x1, y0 + t, y1 - t, ink, M)
		if (x1 - x0) > t * 2.2 and (y1 - y0) > t * 2.2 then
			ctx:chunks(name .. "_Fill", x0 + t, x1 - t, y0 + t, y1 - t, { fillCol }, M, 14)
		end
	end

	-- Left Island: Ink-Outlined Turf & Dirt + Bone Ramp + Cartoon Red Dog-Bowl!
	celBox("L_CelDirt", -110, -38, -22, 0.5, celDirt, 1.2)
	celBox("L_CelGrass", -110, -38, 0.5, 4.0, celGrass, 0.85)
	ctx:rampL("L_BoneRamp", -64, -42, 4, 14, boneWhite, M)
	-- Hollow cartoon dog bowl (-90..-78, Y=4..12 open!)
	celBox("L_BowlR", -78, -64, 4, 15, bowlRed, 1.0)
	celBox("L_BowlL", -104, -90, 4, 15, bowlRed, 1.0)
	celBox("L_BowlRim", -106, -64, 15, 22, bowlRed, 1.1)
	celBox("L_BoneCrown", -98, -74, 22, 26, boneWhite, 0.85)

	-- Ink-Outlined Cartoon Bone Bridge (flush at Y = 4!)
	ctx:box("BridgeL_Ink", -38, -26, 1.6, 2.5, ink, M)
	ctx:box("BridgeL_Fill", -38, -26, 2.5, 4.0, boneWhite, M)

	-- Center Island: Ink-Outlined Stepped Comic Cheese Pyramid!
	celBox("C_CelDirt", -26, 26, -22, 0.5, celDirtSub, 1.2)
	celBox("C_CelGrass", -26, 26, 0.5, 4.0, celGrass, 0.85)
	celBox("C_Cheese1", -19, 19, 4, 9, cheeseYel, 0.9)
	ctx:rampR("C_StepL1", -25, -19, 4, 9, cheeseYel, M)
	ctx:rampL("C_StepR1", 19, 25, 4, 9, cheeseYel, M)
	celBox("C_Cheese2", -11, 11, 9, 14, cheeseYel, 0.9)
	ctx:rampR("C_StepL2", -18, -11, 9, 14, cheeseYel, M)
	ctx:rampL("C_StepR2", 11, 18, 9, 14, cheeseYel, M)
	celBox("C_Cheese3", -5, 5, 14, 18.5, bowlRed, 0.9)
	ctx:rampR("C_StepL3", -11, -5, 14, 18.5, bowlRed, M)
	ctx:rampL("C_StepR3", 5, 11, 14, 18.5, bowlRed, M)

	-- Right Ink-Outlined Bridge (flush at Y = 4!)
	ctx:box("BridgeR_Ink", 26, 38, 1.6, 2.5, ink, M)
	ctx:box("BridgeR_Fill", 26, 38, 2.5, 4.0, cheeseYel, M)

	-- Right Island: Ink-Outlined Cartoon Rain-Boot & Comic Slope!
	celBox("R_CelDirt", 38, 110, -22, 0.5, celDirt, 1.2)
	celBox("R_CelGrass", 38, 110, 0.5, 4.0, celGrass, 0.85)
	ctx:rampR("R_BootToeRamp", 42, 66, 4, 14, bootBlue, M)
	celBox("R_BootFoot", 66, 104, 4, 14, bootBlue, 1.0)
	ctx:rampR("R_BootInstep", 68, 84, 14, 22, bootBlue, M)
	celBox("R_BootShaft", 84, 104, 14, 27, bootBlue, 1.1)
	celBox("R_BootCuff", 82, 106, 27, 30.5, cheeseYel, 0.85)
end

-- ==========================================================
-- STYLE 6 (#16): PAPERCRAFT & ORIGAMI (สไตล์กระดาษพับ)
-- Corrugated kraft cardboard, masking-tape bridges, sticky-note stairs & folded origami!
-- ==========================================================
local function buildPapercraftOrigami(ctx: StyleCtx)
	local kraftLight = Color3.fromRGB(204, 164, 116)
	local kraftDark = Color3.fromRGB(156, 116, 74)
	local paperCream = Color3.fromRGB(248, 242, 226)
	local origCoral = Color3.fromRGB(244, 132, 118)
	local origMint = Color3.fromRGB(142, 218, 188)
	local origSky = Color3.fromRGB(142, 198, 242)
	local origYellow = Color3.fromRGB(250, 224, 128)
	local tapeCol = Color3.fromRGB(238, 224, 178)

	local cardboardBase = {
		{ y0 = -22, y1 = -14, cols = { kraftDark }, mat = Enum.Material.Sandstone },
		{ y0 = -14, y1 = -7, cols = { kraftLight, kraftDark }, mat = Enum.Material.Fabric },
		{ y0 = -7, y1 = 1.6, cols = { kraftDark }, mat = Enum.Material.Sandstone },
		{ y0 = 1.6, y1 = 4, cols = { kraftLight }, mat = Enum.Material.SmoothPlastic },
	}

	-- Left Island: Corrugated Cardboard Box + Pastel Sticky-Note Stairs + Origami Paper Boat!
	ctx:strataBase("L_Card", -110, -38, cardboardBase)
	ctx:stairsL("L_StickyNotes", -42, 4.5, 4, 6, 7, 2.0, { origYellow, origCoral, origMint, origSky }, Enum.Material.SmoothPlastic)
	-- Cut-out cardboard arch (-92..-78, Y=4..12 open!)
	ctx:box("L_BoxWallL", -105, -92, 4, 18, kraftLight, Enum.Material.Sandstone)
	ctx:box("L_BoxWallR", -78, -73.5, 4, 18, kraftDark, Enum.Material.Sandstone)
	ctx:chunks("L_BoxTop", -105, -73.5, 18, 20, { kraftLight }, Enum.Material.SmoothPlastic, 12)
	-- Folded Origami Paper Boat on top!
	ctx:rampR("L_BoatHullL", -104, -96, 20, 25, paperCream, Enum.Material.SmoothPlastic)
	ctx:box("L_BoatMid", -96, -82, 20, 25, paperCream, Enum.Material.SmoothPlastic)
	ctx:rampL("L_BoatHullR", -82, -74, 20, 25, paperCream, Enum.Material.SmoothPlastic)
	ctx:rampR("L_BoatSailL", -95, -89, 25, 31, origCoral, Enum.Material.SmoothPlastic)
	ctx:rampL("L_BoatSailR", -89, -83, 25, 31, paperCream, Enum.Material.SmoothPlastic)

	-- Masking-Tape Strip Bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 1.8, { tapeCol }, Enum.Material.Fabric, 6)

	-- Center Island: Folded Origami Paper Crane / Tent Ridge!
	ctx:strataBase("C_Card", -26, 26, cardboardBase)
	ctx:rampR("C_FoldWingL", -24, -8, 4, 14, origMint, Enum.Material.SmoothPlastic)
	ctx:rampL("C_FoldWingR", 8, 24, 4, 14, origSky, Enum.Material.SmoothPlastic)
	ctx:box("C_FoldSpine", -8, 8, 4, 15, paperCream, Enum.Material.SmoothPlastic)
	ctx:rampR("C_CranePeakL", -8, 0, 15, 20, origCoral, Enum.Material.SmoothPlastic)
	ctx:rampL("C_CranePeakR", 0, 8, 15, 20, origYellow, Enum.Material.SmoothPlastic)

	-- Right Masking-Tape Bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 1.8, { tapeCol }, Enum.Material.Fabric, 6)

	-- Right Island: Accordion-Folded Pastel Paper Ramp + Cardboard Craft Roll Tube!
	ctx:strataBase("R_Card", 38, 110, cardboardBase)
	ctx:rampR("R_FoldRamp1", 42, 62, 4, 12, origYellow, Enum.Material.SmoothPlastic)
	ctx:chunks("R_FoldMid", 62, 106, 4, 12, { origCoral, paperCream }, Enum.Material.SmoothPlastic, 14)
	ctx:rampR("R_FoldRamp2", 64, 84, 12, 20, origMint, Enum.Material.SmoothPlastic)
	ctx:chunks("R_RollTube", 84, 106, 12, 23, { kraftLight, kraftDark }, Enum.Material.Sandstone, 11)
	ctx:disc("R_RollEnd", 96, 21, 12, kraftLight, Enum.Material.Sandstone)
end

-- ==========================================================
-- STYLE 7 (#17): CLAYMATION STOP-MOTION (สไตล์ดินน้ำมันปั้น)
-- Soft hand-rolled plasticine curves built from overlapping Z-cylinders & matte Sand/Clay!
-- ==========================================================
local function buildClayStopMotion(ctx: StyleCtx)
	local clayTerra = Color3.fromRGB(208, 116, 84)
	local clayOchre = Color3.fromRGB(232, 176, 96)
	local claySage = Color3.fromRGB(116, 182, 118)
	local clayMint = Color3.fromRGB(146, 206, 158)
	local clayBerry = Color3.fromRGB(214, 92, 124)
	local clayCream = Color3.fromRGB(246, 232, 206)
	local clayPlum = Color3.fromRGB(148, 88, 142)

	local clayBase = {
		{ y0 = -22, y1 = -13, cols = { clayPlum, clayTerra }, mat = Enum.Material.Sand },
		{ y0 = -13, y1 = -4, cols = { clayTerra }, mat = Enum.Material.SmoothPlastic },
		{ y0 = -4, y1 = 1.6, cols = { clayOchre }, mat = Enum.Material.Sand },
		{ y0 = 1.6, y1 = 4, cols = { claySage, clayMint }, mat = Enum.Material.SmoothPlastic },
	}

	-- Left Island: Rolled Clay Coils + Sculpted Rounded Clay Teapot House!
	ctx:strataBase("L_Clay", -110, -38, clayBase)
	ctx:disc("L_ClayShoulder", -104, -6, 15, clayTerra, Enum.Material.SmoothPlastic)
	ctx:stairsL("L_ClayCoils", -42, 4.5, 4, 5.8, 7, 1.9, { clayOchre, clayCream, clayBerry }, Enum.Material.SmoothPlastic)
	-- Hollow sculpted clay teapot cave (-92..-78, Y=4..12 open!)
	ctx:box("L_PotL", -104, -92, 4, 16, clayBerry, Enum.Material.SmoothPlastic)
	ctx:box("L_PotR", -78, -73.5, 4, 16, clayBerry, Enum.Material.SmoothPlastic)
	ctx:chunks("L_PotShoulder", -104, -73.5, 16, 19.2, { clayBerry, clayCream }, Enum.Material.SmoothPlastic, 11)
	ctx:disc("L_PotDome", -89, 18.5, 18, clayBerry, Enum.Material.SmoothPlastic)
	ctx:disc("L_PotKnob", -89, 28.5, 5.5, clayOchre, Enum.Material.SmoothPlastic)

	-- Rolled Clay Noodle Bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.2, { clayOchre, clayBerry, clayMint }, Enum.Material.SmoothPlastic, 3)

	-- Center Island: Rolled Clay Snail-Swirl Dome (smooth slopes wrapping rounded Z-discs!)
	ctx:strataBase("C_Clay", -26, 26, clayBase)
	ctx:rampR("C_ClayRampL", -24, -10, 4, 13, claySage, Enum.Material.SmoothPlastic)
	ctx:rampL("C_ClayRampR", 10, 24, 4, 13, claySage, Enum.Material.SmoothPlastic)
	ctx:box("C_SwirlBase", -10, 10, 4, 14, clayCream, Enum.Material.SmoothPlastic)
	ctx:disc("C_SwirlOuter", 0, 12, 18, clayOchre, Enum.Material.SmoothPlastic)
	ctx:disc("C_SwirlInner", 0, 13, 11, clayBerry, Enum.Material.SmoothPlastic)
	ctx:rampR("C_CapSlopeL", -11, -4, 13, 21.2, clayOchre, Enum.Material.SmoothPlastic)
	ctx:rampL("C_CapSlopeR", 4, 11, 13, 21.2, clayOchre, Enum.Material.SmoothPlastic)

	-- Right Rolled Clay Noodle Bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.2, { clayMint, clayOchre, clayBerry }, Enum.Material.SmoothPlastic, 3)

	-- Right Island: Squishy Clay Slope + Sculpted Clay Berry Tart!
	ctx:strataBase("R_Clay", 38, 110, clayBase)
	ctx:disc("R_ClayEnd", 104, -6, 15, clayTerra, Enum.Material.SmoothPlastic)
	ctx:rampR("R_ClaySlope1", 42, 64, 4, 13, clayMint, Enum.Material.SmoothPlastic)
	ctx:chunks("R_ClayMid", 64, 106, 4, 13, { clayOchre, clayCream }, Enum.Material.Sand, 14)
	ctx:rampR("R_ClaySlope2", 66, 84, 13, 20, clayCream, Enum.Material.SmoothPlastic)
	ctx:chunks("R_TartCrust", 84, 106, 13, 21, { clayOchre }, Enum.Material.Sand, 11)
	-- Rounded clay berries sitting snugly in the tart!
	ctx:disc("R_Berry1", 90, 21, 7.5, clayBerry, Enum.Material.SmoothPlastic)
	ctx:disc("R_Berry2", 97, 22, 8.5, clayPlum, Enum.Material.SmoothPlastic)
	ctx:disc("R_Berry3", 103, 21, 7.0, clayBerry, Enum.Material.SmoothPlastic)
end

-- ==========================================================
-- STYLE 8 (#18): TRANSLUCENT ICE & CRYSTAL (สไตล์คริสตัลน้ำแข็ง)
-- Refractive Ice & Glacier spires, crisp opaque Snow caps, frozen popsicle ramps!
-- ==========================================================
local function buildCrystalIce(ctx: StyleCtx)
	local deepGlacier = Color3.fromRGB(68, 132, 186)
	local midIce = Color3.fromRGB(128, 204, 244)
	local crystalCyan = Color3.fromRGB(174, 236, 255)
	local crystalRose = Color3.fromRGB(218, 162, 248)
	local snowCol = Color3.fromRGB(244, 250, 255)
	local frostNeon = Color3.fromRGB(142, 242, 255)
	local stickWood = Color3.fromRGB(218, 182, 126)

	local iceBase = {
		{ y0 = -22, y1 = -13, cols = { deepGlacier }, mat = Enum.Material.Glacier, refl = 0.14 },
		{ y0 = -13, y1 = -3, cols = { midIce, deepGlacier }, mat = Enum.Material.Ice, refl = 0.18 },
		{ y0 = -3, y1 = 1.8, cols = { crystalCyan }, mat = Enum.Material.Glacier, refl = 0.16 },
		{ y0 = 1.8, y1 = 4, cols = { snowCol }, mat = Enum.Material.Snow },
	}

	-- Left Island: Translucent Ice-Cube Arch + Crystal Steps + Angled Frost Spires!
	ctx:strataBase("L_Ice", -110, -38, iceBase)
	ctx:stairsL("L_FrostSteps", -42, 4.5, 4, 6, 7, 2.0, { crystalCyan, snowCol }, Enum.Material.Ice, 0.18)
	-- Hollow translucent Ice Cube (-92..-78, Y=4..12 open!)
	ctx:box("L_CubeL", -104, -92, 4, 18, midIce, Enum.Material.Ice, 0.22, 0.14)
	ctx:box("L_CubeR", -78, -73.5, 4, 18, midIce, Enum.Material.Ice, 0.22, 0.14)
	ctx:box("L_CubeTop", -104, -73.5, 18, 20, crystalCyan, Enum.Material.Ice, 0.22, 0.12)
	ctx:box("L_SnowCap", -104, -76.5, 20, 22, snowCol, Enum.Material.Snow)
	ctx:rotBox("L_CrystalSpire1", -98, 25, 6, 11, -14, crystalCyan, Enum.Material.Ice, 0.25, 0.15)
	ctx:rotBox("L_CrystalSpire2", -90, 26, 6, 13, 10, crystalRose, Enum.Material.Ice, 0.25, 0.15)

	-- Frozen Popsicle-Stick Bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { stickWood }, Enum.Material.Wood, 6)

	-- Center Island: Frosted Sorbet Scoop & Glowing Frost Core!
	ctx:strataBase("C_Ice", -26, 26, iceBase)
	ctx:rampR("C_SnowSlopeL", -24, -10, 4, 13, snowCol, Enum.Material.Snow)
	ctx:rampL("C_SnowSlopeR", 10, 24, 4, 13, snowCol, Enum.Material.Snow)
	ctx:box("C_FrostCore", -10, 10, 4, 14, frostNeon, Enum.Material.Neon)
	ctx:disc("C_SorbetScoop", 0, 13, 18, crystalRose, Enum.Material.Ice, 0.18, 0.10)
	ctx:rampR("C_IceCrownL", -10, -3, 13, 22, snowCol, Enum.Material.Snow)
	ctx:rampL("C_IceCrownR", 3, 10, 13, 22, snowCol, Enum.Material.Snow)

	-- Right Popsicle-Stick Bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.0, { stickWood }, Enum.Material.Wood, 6)

	-- Right Island: Translucent Berry/Cyan Popsicle Ramp & Snow Shelf!
	ctx:strataBase("R_Ice", 38, 110, iceBase)
	ctx:rampR("R_PopRamp1", 42, 64, 4, 13, crystalCyan, Enum.Material.Ice, 0.20, 0.12)
	ctx:chunks("R_PopMid", 64, 106, 4, 13, { midIce, crystalRose }, Enum.Material.Glacier, 14, 0.16)
	ctx:rampR("R_PopRamp2", 66, 86, 13, 21, crystalRose, Enum.Material.Ice, 0.20, 0.12)
	ctx:box("R_FreezerShelf", 86, 106, 13, 21, deepGlacier, Enum.Material.Glacier, 0.16)
	ctx:box("R_ShelfSnow", 86, 106, 21, 24, snowCol, Enum.Material.Snow)
end

-- ==========================================================
-- STYLE 9 (#19): STEAMPUNK CLOCKWORK (สไตล์สตีมพัลก์ฟันเฟือง)
-- Brass cogwheels, copper pipes, rusted iron plates, dark walnut watch-case & furnace glow!
-- ==========================================================
local function buildSteampunkBrass(ctx: StyleCtx)
	local walnut = Color3.fromRGB(82, 52, 34)
	local rustIron = Color3.fromRGB(96, 74, 62)
	local darkSteel = Color3.fromRGB(62, 66, 72)
	local brass = Color3.fromRGB(218, 174, 72)
	local brassBright = Color3.fromRGB(242, 204, 102)
	local copper = Color3.fromRGB(196, 108, 64)
	local amberGlow = Color3.fromRGB(255, 168, 48)

	local clockBase = {
		{ y0 = -22, y1 = -13, cols = { walnut }, mat = Enum.Material.Wood },
		{ y0 = -13, y1 = -4, cols = { rustIron }, mat = Enum.Material.CorrodedMetal },
		{ y0 = -4, y1 = 1.8, cols = { darkSteel, copper }, mat = Enum.Material.Metal, refl = 0.18 },
		{ y0 = 1.8, y1 = 4, cols = { brass, darkSteel }, mat = Enum.Material.DiamondPlate, refl = 0.20 },
	}

	-- Left Island: Brass Gear-Tooth Steps + Copper Boiler Furnace & Chimney!
	ctx:strataBase("L_Clock", -110, -38, clockBase)
	ctx:stairsL("L_GearSteps", -42, 4.5, 4, 6, 7, 2.0, { brass, copper }, Enum.Material.Metal, 0.24)
	-- Hollow Boiler Arch (-92..-78, Y=4..12 open!)
	ctx:box("L_BoilerL", -105, -92, 4, 18, copper, Enum.Material.Metal, 0.22)
	ctx:box("L_BoilerR", -78, -73.5, 4, 18, copper, Enum.Material.Metal, 0.22)
	ctx:chunks("L_BoilerTop", -105, -73.5, 18, 20, { copper, darkSteel }, Enum.Material.DiamondPlate, 11, 0.18)
	ctx:disc("L_GiantCog", -92, 17, 16, brassBright, Enum.Material.Metal, 0.26)
	ctx:box("L_CogWalk", -102, -78, 20, 22, brass, Enum.Material.DiamondPlate, 0.22)
	ctx:box("L_SteamStack", -103, -97, 22, 29, darkSteel, Enum.Material.CorrodedMetal)
	ctx:box("L_StackRim", -104, -96, 29, 31, brassBright, Enum.Material.Metal, 0.26)

	-- Riveted Copper Pipe Bridge (flush at Y = 4!)
	ctx:box("BridgeL_Pipe", -38, -26, 1.5, 3.1, copper, Enum.Material.Metal, 0.22)
	ctx:box("BridgeL_Plate", -38, -26, 3.1, 4.0, brass, Enum.Material.DiamondPlate, 0.20)

	-- Center Island: Watch Escapement Balance-Wheel Hub!
	ctx:strataBase("C_Clock", -26, 26, clockBase)
	ctx:rampR("C_SteelRampL", -24, -10, 4, 13, darkSteel, Enum.Material.DiamondPlate, 0.18)
	ctx:rampL("C_SteelRampR", 10, 24, 4, 13, darkSteel, Enum.Material.DiamondPlate, 0.18)
	ctx:box("C_HubPillar", -10, 10, 4, 14, rustIron, Enum.Material.CorrodedMetal)
	ctx:disc("C_BalanceWheel", 0, 12, 18, brass, Enum.Material.Metal, 0.26)
	ctx:disc("C_GaugeGlow", 0, 12, 7, amberGlow, Enum.Material.Neon)
	ctx:rampR("C_HubCapL", -11, -5, 13, 19.5, brassBright, Enum.Material.Metal, 0.24)
	ctx:rampL("C_HubCapR", 5, 11, 13, 19.5, brassBright, Enum.Material.Metal, 0.24)
	ctx:box("C_HubDeck", -5, 5, 18, 21.2, brassBright, Enum.Material.DiamondPlate, 0.24)

	-- Right Copper Pipe Bridge (flush at Y = 4!)
	ctx:box("BridgeR_Pipe", 26, 38, 1.5, 3.1, copper, Enum.Material.Metal, 0.22)
	ctx:box("BridgeR_Plate", 26, 38, 3.1, 4.0, brass, Enum.Material.DiamondPlate, 0.20)

	-- Right Island: Coiled Brass Mainspring Ramp & Pocket-Watch Winding Crown!
	ctx:strataBase("R_Clock", 38, 110, clockBase)
	ctx:rampR("R_SpringRamp1", 42, 64, 4, 13, brass, Enum.Material.Metal, 0.24)
	ctx:chunks("R_SpringMid", 64, 106, 4, 13, { rustIron, copper }, Enum.Material.CorrodedMetal, 14)
	ctx:rampR("R_SpringRamp2", 66, 86, 13, 21, copper, Enum.Material.Metal, 0.22)
	ctx:chunks("R_CrownBase", 86, 106, 13, 22, { darkSteel, brass }, Enum.Material.DiamondPlate, 10, 0.20)
	ctx:chunks("R_WatchCrown", 89, 105, 22, 28, { brassBright, copper }, Enum.Material.Metal, 4, 0.26)
end

-- ==========================================================
-- STYLE 10 (#20): SWEET CANDY & JELLY (สไตล์ขนมหวานเจลลี่)
-- Wafer Brick grid, sugar-dusted Salt/Sand marshmallow, chocolate bridges & glossy translucent Jelly!
-- ==========================================================
local function buildCandyPastel(ctx: StyleCtx)
	local waferGold = Color3.fromRGB(234, 186, 118)
	local waferCream = Color3.fromRGB(252, 238, 212)
	local frostPink = Color3.fromRGB(252, 138, 178)
	local frostMint = Color3.fromRGB(132, 236, 204)
	local chocoDark = Color3.fromRGB(92, 52, 36)
	local chocoMilk = Color3.fromRGB(128, 76, 52)
	local jellyLime = Color3.fromRGB(136, 242, 102)
	local jellyMango = Color3.fromRGB(255, 178, 58)
	local jellyBerry = Color3.fromRGB(250, 88, 148)
	local cherryRed = Color3.fromRGB(232, 42, 68)

	local waferBase = {
		{ y0 = -22, y1 = -13, cols = { chocoDark }, mat = Enum.Material.SmoothPlastic },
		{ y0 = -13, y1 = -5, cols = { waferGold }, mat = Enum.Material.Brick },
		{ y0 = -5, y1 = -1.5, cols = { waferCream }, mat = Enum.Material.Salt },
		{ y0 = -1.5, y1 = 1.8, cols = { waferGold }, mat = Enum.Material.Brick },
		{ y0 = 1.8, y1 = 4, cols = { frostPink, frostMint }, mat = Enum.Material.Sand },
	}

	-- Left Island: Marshmallow Macaron Stairs + Glazed Strawberry Donut Arch!
	ctx:strataBase("L_Candy", -110, -38, waferBase)
	ctx:stairsL("L_MacaronSteps", -42, 4.5, 4, 6, 7, 2.0, { frostMint, waferCream, frostPink, jellyMango }, Enum.Material.Salt)
	-- Hollow Glazed Donut Arch (-93..-79, Y=4..12 open!)
	ctx:box("L_DonutL", -105, -93, 4, 18, waferGold, Enum.Material.Sand)
	ctx:box("L_DonutR", -79, -73.5, 4, 18, waferGold, Enum.Material.Sand)
	ctx:chunks("L_DonutDough", -105, -73.5, 18, 20, { waferGold }, Enum.Material.Sand, 11)
	ctx:chunks("L_DonutGlaze", -106, -77, 20, 22, { frostPink, jellyBerry }, Enum.Material.SmoothPlastic, 11, 0.18)

	-- Milk-Chocolate Bar Bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.2, { chocoMilk, chocoDark }, Enum.Material.SmoothPlastic, 3, 0.08)

	-- Center Island: Whipped-Cream Cupcake Swirl & Glossy Cherry!
	ctx:strataBase("C_Candy", -26, 26, waferBase)
	ctx:rampR("C_SugarRampL", -24, -10, 4, 13, frostPink, Enum.Material.Salt)
	ctx:rampL("C_SugarRampR", 10, 24, 4, 13, frostMint, Enum.Material.Salt)
	ctx:box("C_CreamCore", -10, 10, 4, 15, waferCream, Enum.Material.Salt)
	ctx:disc("C_CreamSwirlL", -5, 14, 12, waferCream, Enum.Material.Salt)
	ctx:disc("C_CreamSwirlR", 5, 14, 12, waferCream, Enum.Material.Salt)
	ctx:disc("C_CreamTop", 0, 17, 11, frostPink, Enum.Material.SmoothPlastic, 0.16)
	ctx:disc("C_Cherry", 0, 23, 6.5, cherryRed, Enum.Material.SmoothPlastic, 0.25)

	-- Right Milk-Chocolate Bar Bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.2, { chocoDark, chocoMilk }, Enum.Material.SmoothPlastic, 3, 0.08)

	-- Right Island: Glossy Translucent Gummy-Jelly Ramp & Wafer Lollipop Peak!
	ctx:strataBase("R_Candy", 38, 110, waferBase)
	ctx:rampR("R_JellyRamp1", 42, 64, 4, 13, jellyLime, Enum.Material.SmoothPlastic, 0.22, 0.10)
	ctx:chunks("R_WaferMid", 64, 106, 4, 13, { waferGold, waferCream }, Enum.Material.Brick, 14)
	ctx:rampR("R_JellyRamp2", 66, 86, 13, 21, jellyMango, Enum.Material.SmoothPlastic, 0.22, 0.10)
	ctx:chunks("R_CandyTop", 86, 106, 13, 22, { frostMint, frostPink }, Enum.Material.Salt, 10)
	-- Giant Peppermint Lollipop Disc embedded on right summit!
	ctx:box("R_LolliStick", 95, 98, 22, 26, waferCream, Enum.Material.SmoothPlastic)
	ctx:disc("R_LolliSwirl", 96.5, 30, 11, jellyBerry, Enum.Material.SmoothPlastic, 0.20)
	ctx:disc("R_LolliCore", 96.5, 30, 5.5, waferCream, Enum.Material.SmoothPlastic, 0.12)
end

local BUILDERS: { [string]: (StyleCtx) -> () } = {
	style_realistic_pbr = buildRealisticPBR,
	style_lowpoly_stylized = buildLowPolyStylized,
	style_voxel_craft = buildVoxelCraft,
	style_neon_cyberpunk = buildNeonCyberpunk,
	style_cel_cartoon = buildCelCartoon,
	style_papercraft_origami = buildPapercraftOrigami,
	style_clay_stopmotion = buildClayStopMotion,
	style_crystal_ice = buildCrystalIce,
	style_steampunk_brass = buildSteampunkBrass,
	style_candy_pastel = buildCandyPastel,
}

function StyleMapBuilders.has(mapId: string?): boolean
	return mapId ~= nil and BUILDERS[mapId] ~= nil
end

function StyleMapBuilders.build(parent: Instance, mapId: string, isPreview: boolean?): boolean
	local fn = BUILDERS[mapId]
	if not fn then
		return false
	end
	local ctx = createCtx(parent, isPreview == true)
	fn(ctx)
	return true
end

-- Style-tailored preview sky accents for ViewportFrame cards so every style reads instantly!
function StyleMapBuilders.populatePreviewBackdrop(model: Model, mapDef: any)
	local id = mapDef.id
	local function addSkyPart(size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Shape = shape or Enum.PartType.Block
		p.Size = size
		p.CFrame = cf
		p.Color = col
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.Parent = model
	end

	if id == "style_neon_cyberpunk" then
		for _, nx in { -74, 0, 74 } do
			addSkyPart(Vector3.new(34, 1.8, 3), CFrame.new(nx, 31, -26), mapDef.accent, Enum.Material.Neon)
		end
	elseif id == "style_lowpoly_stylized" then
		for _, cx in { -68, 6, 72 } do
			local wp = Instance.new("WedgePart")
			wp.Size = Vector3.new(4, 8, 22)
			wp.CFrame = CFrame.new(cx, 31, -26) * CFrame.Angles(0, math.rad(90), 0)
			wp.Color = Color3.fromRGB(250, 252, 255)
			wp.Material = Enum.Material.SmoothPlastic
			wp.Anchored = true
			wp.Parent = model
		end
	elseif id == "style_steampunk_brass" then
		for _, gx in { -68, 72 } do
			addSkyPart(Vector3.new(4, 18, 18), CFrame.new(gx, 30, -28) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(186, 142, 62), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	else
		local cloudCol = if id == "style_candy_pastel" then Color3.fromRGB(255, 236, 246)
			elseif id == "style_papercraft_origami" then Color3.fromRGB(248, 242, 228)
			else Color3.fromRGB(246, 250, 255)
		local shape = if id == "style_voxel_craft" then Enum.PartType.Block else Enum.PartType.Cylinder
		for _, c in { { -68, 30 }, { 4, 34 }, { 72, 29 } } do
			if shape == Enum.PartType.Cylinder then
				addSkyPart(Vector3.new(4, 12, 12), CFrame.new(c[1], c[2], -26) * CFrame.Angles(0, math.rad(90), 0), cloudCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
				addSkyPart(Vector3.new(4, 9, 9), CFrame.new(c[1] + 7, c[2] - 1, -26) * CFrame.Angles(0, math.rad(90), 0), cloudCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			else
				addSkyPart(Vector3.new(24, 6, 4), CFrame.new(c[1], c[2], -26), cloudCol, Enum.Material.SmoothPlastic)
			end
		end
	end
end

return StyleMapBuilders
