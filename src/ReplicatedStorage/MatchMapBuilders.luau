-- Real Worm-Scale Match Map Builders (~300 studs wide, 100% flush Z=0 CSG-carvable primitives + unmistakable silhouettes!).
-- Every landmark uses true curved cylinders/arches + front-face cross-section details (seeds, calyx leaves,
-- concentric onion rings, shaker glass & holes, scored baguette crust, avocado pit, plump garlic cloves)
-- marked IsBarrelDeco=true so nearby explosions automatically blast surface decals cleanly!

local CollectionService = game:GetService("CollectionService")
local GeometryService = game:GetService("GeometryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MossySurfaceStyle = require(ReplicatedStorage.Shared.MossySurfaceStyle)

local MatchMapBuilders = {}

local Z = Config.PLANE_Z
local D = Config.ISLAND_THICKNESS_Z

type MatchCtx = {
	parent: Instance,
	isPreview: boolean,
	box: (self: MatchCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?) -> Part,
	chunks: (self: MatchCtx, prefix: string, x0: number, x1: number, y0: number, y1: number, colors: { Color3 }, mat: Enum.Material, chunkW: number?, refl: number?) -> (),
	rotBox: (self: MatchCtx, name: string, cx: number, cy: number, w: number, h: number, degZ: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?) -> Part,
	rampR: (self: MatchCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?) -> WedgePart,
	rampL: (self: MatchCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?) -> WedgePart,
	disc: (self: MatchCtx, name: string, cx: number, cy: number, dia: number, color: Color3, mat: Enum.Material, refl: number?, depth: number?) -> Part,
	arch: (self: MatchCtx, name: string, cx: number, baseY: number, outerDia: number, innerDia: number, color: Color3, mat: Enum.Material) -> (),
	ring: (self: MatchCtx, name: string, cx: number, cy: number, outerDia: number, innerDia: number, color: Color3, mat: Enum.Material, refl: number?) -> (),
	decoDisc: (self: MatchCtx, name: string, cx: number, cy: number, dia: number, color: Color3, mat: Enum.Material, zOff: number?, transp: number?) -> Part,
	decoBox: (self: MatchCtx, name: string, cx: number, cy: number, w: number, h: number, degZ: number, color: Color3, mat: Enum.Material, zOff: number?, transp: number?) -> Part,
}

local function stampSolid(part: BasePart, name: string, color: Color3, mat: Enum.Material, isPreview: boolean, refl: number?, transp: number?)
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

local function stampDeco(part: BasePart, name: string, color: Color3, mat: Enum.Material, transp: number?)
	part.Name = name
	part.Color = color
	part.Material = mat
	part.Transparency = transp or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	-- TerrainService.blastProps automatically destroys IsBarrelDeco parts when explosions hit nearby!
	part:SetAttribute("IsBarrelDeco", true)
	CollectionService:AddTag(part, "BoomBarrelDeco")
end

local function createCtx(parent: Instance, isPreview: boolean): MatchCtx
	local ctx = {} :: any
	ctx.parent = parent
	ctx.isPreview = isPreview

	function ctx:box(name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?): Part
		local w = math.max(0.4, x1 - x0)
		local h = math.max(0.4, y1 - y0)
		local p = Instance.new("Part")
		p.Size = Vector3.new(w, h, D)
		p.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z)
		stampSolid(p, name, color, mat, self.isPreview, refl, transp)
		p.Parent = self.parent
		return p
	end

	function ctx:chunks(prefix: string, x0: number, x1: number, y0: number, y1: number, colors: { Color3 }, mat: Enum.Material, chunkW: number?, refl: number?)
		local step = if self.isPreview then math.max(36, (chunkW or 18) * 2) else (chunkW or 18)
		if self.isPreview and #colors == 1 then
			self:box(prefix, x0, x1, y0, y1, colors[1], mat, refl)
			return
		end
		local x = x0
		local idx = 1
		while x < x1 - 0.05 do
			local w = math.min(step, x1 - x)
			local col = colors[((idx - 1) % #colors) + 1]
			self:box(prefix .. "_" .. idx, x, x + w, y0, y1, col, mat, refl)
			x += w
			idx += 1
		end
	end

	function ctx:rotBox(name: string, cx: number, cy: number, w: number, h: number, degZ: number, color: Color3, mat: Enum.Material, refl: number?, transp: number?): Part
		local p = Instance.new("Part")
		p.Size = Vector3.new(math.max(0.4, w), math.max(0.4, h), D)
		p.CFrame = CFrame.new(cx, cy, Z) * CFrame.Angles(0, 0, math.rad(degZ))
		stampSolid(p, name, color, mat, self.isPreview, refl, transp)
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
		stampSolid(wp, name, color, mat, self.isPreview, refl, transp)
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
		stampSolid(wp, name, color, mat, self.isPreview, refl, transp)
		wp.Parent = self.parent
		return wp
	end

	function ctx:disc(name: string, cx: number, cy: number, dia: number, color: Color3, mat: Enum.Material, refl: number?, depth: number?): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(depth or D, dia, dia)
		p.CFrame = CFrame.new(cx, cy, Z) * CFrame.Angles(0, math.rad(90), 0)
		stampSolid(p, name, color, mat, self.isPreview, refl)
		p.Parent = self.parent
		return p
	end

	-- True semicircular CSG-carved arch (smooth round outer curve + real round crawl/shoot tunnel underneath!)
	function ctx:arch(name: string, cx: number, baseY: number, outerDia: number, innerDia: number, color: Color3, mat: Enum.Material)
		local rOut = outerDia * 0.5
		local rIn = innerDia * 0.5
		if self.isPreview then
			-- Lightweight radial segments for UI ViewportFrame
			local segs = 7
			local thick = rOut - rIn
			local midR = (rOut + rIn) * 0.5
			for i = 0, segs - 1 do
				local a0 = math.pi * (i / segs)
				local a1 = math.pi * ((i + 1) / segs)
				local am = (a0 + a1) * 0.5
				local chord = 2 * midR * math.sin((a1 - a0) * 0.5) + 0.8
				self:rotBox(
					name .. "_Seg" .. i,
					cx + math.cos(am) * midR,
					baseY + math.sin(am) * midR,
					chord,
					thick,
					math.deg(am) - 90,
					color,
					mat
				)
			end
			return
		end

		local outer = Instance.new("Part")
		outer.Shape = Enum.PartType.Cylinder
		outer.Size = Vector3.new(D, outerDia, outerDia)
		outer.CFrame = CFrame.new(cx, baseY, Z) * CFrame.Angles(0, math.rad(90), 0)
		stampSolid(outer, name, color, mat, false)

		local cutHole = Instance.new("Part")
		cutHole.Shape = Enum.PartType.Cylinder
		cutHole.Size = Vector3.new(D + 4, innerDia, innerDia)
		cutHole.CFrame = CFrame.new(cx, baseY, Z) * CFrame.Angles(0, math.rad(90), 0)
		cutHole.Color = color
		cutHole.Material = mat
		cutHole.Anchored = true

		local cutBot = Instance.new("Part")
		cutBot.Size = Vector3.new(outerDia + 4, rOut + 2, D + 4)
		cutBot.CFrame = CFrame.new(cx, baseY - (rOut + 2) * 0.5, Z)
		cutBot.Color = color
		cutBot.Material = mat
		cutBot.Anchored = true

		local ok, res = pcall(function()
			return GeometryService:SubtractAsync(outer, { cutHole, cutBot }, {
				CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
				RenderFidelity = Enum.RenderFidelity.Automatic,
				SplitApart = true,
			})
		end)
		cutHole:Destroy()
		cutBot:Destroy()
		if ok and res and #res > 0 then
			outer:Destroy()
			for idx, piece in res do
				stampSolid(piece, name .. "_" .. idx, color, mat, false)
				piece.UsePartColor = true
				piece.Parent = self.parent
			end
		else
			outer:Destroy()
			-- Fallback radial arch segments if CSG ever unavailable
			local segs = 8
			local thick = rOut - rIn
			local midR = (rOut + rIn) * 0.5
			for i = 0, segs - 1 do
				local a0 = math.pi * (i / segs)
				local a1 = math.pi * ((i + 1) / segs)
				local am = (a0 + a1) * 0.5
				local chord = 2 * midR * math.sin((a1 - a0) * 0.5) + 0.9
				self:rotBox(name .. "_Seg" .. i, cx + math.cos(am) * midR, baseY + math.sin(am) * midR, chord, thick, math.deg(am) - 90, color, mat)
			end
		end
	end

	-- True 360-degree CSG-carved hollow ring (e.g., giant upright Donut with a real shoot-through center hole!)
	function ctx:ring(name: string, cx: number, cy: number, outerDia: number, innerDia: number, color: Color3, mat: Enum.Material, refl: number?)
		local rOut = outerDia * 0.5
		local rIn = innerDia * 0.5
		local function buildRadialRing(segs: number)
			local thick = rOut - rIn
			local midR = (rOut + rIn) * 0.5
			for i = 0, segs - 1 do
				local a0 = (math.pi * 2) * (i / segs)
				local a1 = (math.pi * 2) * ((i + 1) / segs)
				local am = (a0 + a1) * 0.5
				local chord = 2 * midR * math.sin((a1 - a0) * 0.5) + 0.85
				self:rotBox(
					name .. "_Seg" .. i,
					cx + math.cos(am) * midR,
					cy + math.sin(am) * midR,
					chord,
					thick,
					math.deg(am) - 90,
					color,
					mat,
					refl
				)
			end
		end

		if self.isPreview then
			buildRadialRing(12)
			return
		end

		local outer = Instance.new("Part")
		outer.Shape = Enum.PartType.Cylinder
		outer.Size = Vector3.new(D, outerDia, outerDia)
		outer.CFrame = CFrame.new(cx, cy, Z) * CFrame.Angles(0, math.rad(90), 0)
		stampSolid(outer, name, color, mat, false, refl)

		local cutHole = Instance.new("Part")
		cutHole.Shape = Enum.PartType.Cylinder
		cutHole.Size = Vector3.new(D + 4, innerDia, innerDia)
		cutHole.CFrame = CFrame.new(cx, cy, Z) * CFrame.Angles(0, math.rad(90), 0)
		cutHole.Color = color
		cutHole.Material = mat
		cutHole.Anchored = true

		local ok, res = pcall(function()
			return GeometryService:SubtractAsync(outer, { cutHole }, {
				CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
				RenderFidelity = Enum.RenderFidelity.Automatic,
				SplitApart = true,
			})
		end)
		cutHole:Destroy()
		if ok and res and #res > 0 then
			outer:Destroy()
			for idx, piece in res do
				stampSolid(piece, name .. "_" .. idx, color, mat, false, refl)
				piece.UsePartColor = true
				piece.Parent = self.parent
			end
		else
			outer:Destroy()
			buildRadialRing(14)
		end
	end

	-- Front-face cross-section decorative disc (auto-destroyed by nearby explosions!)
	function ctx:decoDisc(name: string, cx: number, cy: number, dia: number, color: Color3, mat: Enum.Material, zOff: number?, transp: number?): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.28, dia, dia)
		p.CFrame = CFrame.new(cx, cy, Z + D * 0.5 + (zOff or 0.06)) * CFrame.Angles(0, math.rad(90), 0)
		stampDeco(p, name, color, mat, transp)
		p.Parent = self.parent
		return p
	end

	function ctx:decoBox(name: string, cx: number, cy: number, w: number, h: number, degZ: number, color: Color3, mat: Enum.Material, zOff: number?, transp: number?): Part
		local p = Instance.new("Part")
		p.Size = Vector3.new(w, h, 0.28)
		p.CFrame = CFrame.new(cx, cy, Z + D * 0.5 + (zOff or 0.06)) * CFrame.Angles(0, 0, math.rad(degZ))
		stampDeco(p, name, color, mat, transp)
		p.Parent = self.parent
		return p
	end

	return ctx
end

-- Helper: stamp crisp sliced-tomato wheel detail (skin rim, juicy pulp, locule pockets & golden seeds!)
local function addTomatoSliceFace(ctx: MatchCtx, prefix: string, cx: number, cy: number, dia: number, withStem: boolean)
	local skinRed = Color3.fromRGB(214, 34, 28)
	local fleshRed = Color3.fromRGB(238, 76, 58)
	local corePink = Color3.fromRGB(248, 138, 114)
	local loculeDark = Color3.fromRGB(168, 28, 24)
	local seedGold = Color3.fromRGB(252, 222, 104)
	local stemGreen = Color3.fromRGB(58, 146, 44)

	ctx:decoDisc(prefix .. "_Skin", cx, cy, dia, skinRed, Enum.Material.SmoothPlastic, 0.04)
	ctx:decoDisc(prefix .. "_Flesh", cx, cy, dia * 0.86, fleshRed, Enum.Material.SmoothPlastic, 0.08)
	-- 4 juicy seed chambers around center pith!
	local chamberR = dia * 0.25
	local chamberDia = dia * 0.26
	for i = 0, 3 do
		local ang = math.rad(45 + i * 90)
		local lx = cx + math.cos(ang) * chamberR
		local ly = cy + math.sin(ang) * chamberR
		ctx:decoDisc(prefix .. "_Loc" .. i, lx, ly, chamberDia, loculeDark, Enum.Material.SmoothPlastic, 0.12)
		-- Tiny bright golden tomato seeds inside each chamber!
		for s = -1, 1, 2 do
			local sa = ang + s * 0.42
			ctx:decoDisc(prefix .. "_Seed" .. i .. "_" .. s, cx + math.cos(sa) * (chamberR * 1.02), cy + math.sin(sa) * (chamberR * 1.02), dia * 0.065, seedGold, Enum.Material.SmoothPlastic, 0.16)
		end
	end
	ctx:decoDisc(prefix .. "_Core", cx, cy, dia * 0.22, corePink, Enum.Material.SmoothPlastic, 0.14)
	-- Unmistakable green tomato calyx leaves & stem crown on top!
	if withStem then
		local topY = cy + dia * 0.48
		ctx:decoBox(prefix .. "_Stem", cx, topY + 1.8, 1.5, 4.0, -6, stemGreen, Enum.Material.Grass, 0.12)
		ctx:decoBox(prefix .. "_LeafL", cx - 2.6, topY + 0.3, 5.0, 1.2, 18, stemGreen, Enum.Material.Grass, 0.12)
		ctx:decoBox(prefix .. "_LeafR", cx + 2.6, topY + 0.3, 5.0, 1.2, -18, stemGreen, Enum.Material.Grass, 0.12)
		ctx:decoBox(prefix .. "_LeafM", cx, topY + 0.5, 3.4, 1.1, 0, Color3.fromRGB(74, 168, 54), Enum.Material.Grass, 0.15)
	end
end

-- ==========================================================
-- MATCH MAP #1: BUTCHER BLOCK FEAST (โต๊ะครัวเศษอาหาร · 300 studs, Solid-Floor, No Water)
-- Unmistakable sculpted silhouettes:
--   Base:   Checkerboard end-grain oak/walnut Butcher Block (26 studs thick -> 2-3 big shots to dig through!)
--   Left:   Cutting board with hanging hole + Round Juicy Tomatoes (green stem & golden seeds!) + Curved Concentric Red-Onion Ring Arch
--   Center: Frosted-glass Salt ("S") & Pepper ("P") Shakers with perforated steel dome caps + Curved Wooden Spoon
--   Right:  Rounded Golden French Baguette Tunnel (scored diagonal slashes!) + Curved Avocado Half & Glossy Seed + Plump Ivory Garlic Bulb
-- ==========================================================
local function buildKitchenFeast(ctx: MatchCtx)
	local oakDark = Color3.fromRGB(116, 76, 44)
	local oakMid = Color3.fromRGB(158, 108, 66)
	local oakWarm = Color3.fromRGB(188, 136, 84)
	local oakLight = Color3.fromRGB(212, 166, 110)
	local oakCream = Color3.fromRGB(226, 186, 132)

	-- ----------------------------------------------------------
	-- 1) END-GRAIN BUTCHER BLOCK TABLETOP (X = -150 .. +150, Y = -22 .. +4)
	-- Checkerboard end-grain wood blocks so the base unmistakably reads as a real kitchen butcher block!
	-- ----------------------------------------------------------
	ctx:chunks("Board_Bot", -150, 150, -22, -14, { oakDark, oakMid }, Enum.Material.Wood, 15)
	ctx:chunks("Board_Row1", -150, 150, -14, -7, { oakWarm, oakDark, oakLight, oakMid }, Enum.Material.Wood, 12)
	ctx:chunks("Board_Row2", -150, 150, -7, 0, { oakLight, oakMid, oakDark, oakWarm }, Enum.Material.Wood, 12)
	ctx:chunks("Board_Top", -150, 150, 0, 4.0, { oakCream, oakLight, oakWarm }, Enum.Material.Wood, 15)

	-- ----------------------------------------------------------
	-- 2) LEFT SIDE (X = -148 .. -24)
	--    A) Tilted Wooden Prep Cutting Board with Hanging Thumb-Hole
	--    B) Plump Round Whole Tomato + 2 Sliced Tomato Wheels (green calyx leaves & golden seed chambers!)
	--    C) True Semicircular Concentric Red-Onion Ring Arch Tunnel!
	-- ----------------------------------------------------------
	-- A) Tilted Wooden Prep Board (-149 .. -101, gentle 27-deg walkable slope up to Y = 21!)
	ctx:box("L_PrepPillar", -149, -135, 4, 21, oakLight, Enum.Material.Wood)
	ctx:rampL("L_PrepSlope", -135, -101, 4, 21, oakCream, Enum.Material.Wood)
	-- Dark recessed hanging thumb-hole strictly inside solid pillar face (no floating strips!)
	if not ctx.isPreview then
		ctx:decoDisc("L_PrepHoleRim", -142, 15.5, 5.4, oakDark, Enum.Material.Wood, 0.04)
		ctx:decoDisc("L_PrepHoleVoid", -142, 15.5, 3.6, Color3.fromRGB(58, 42, 30), Enum.Material.Slate, 0.08)
	end

	-- B) Plump Round Ripe Tomatoes (-102 .. -58) — TRUE round cylinders + continuous <=33-deg climb wedges!
	local tomRed = Color3.fromRGB(214, 36, 30)
	local tomBright = Color3.fromRGB(234, 58, 44)
	ctx:disc("L_TomWheel1", -95, 9.5, 13.0, tomBright, Enum.Material.SmoothPlastic, 0.14)
	ctx:disc("L_TomMain", -80, 12.2, 18.6, tomRed, Enum.Material.SmoothPlastic, 0.18)
	ctx:disc("L_TomWheel2", -65, 9.0, 12.0, tomBright, Enum.Material.SmoothPlastic, 0.14)
	-- Smooth full-height climb ramps tucked inside the tomato silhouettes so worms crawl right over the summit!
	ctx:rampR("L_TomClimbL", -104, -81, 4, 19.5, tomRed, Enum.Material.SmoothPlastic)
	ctx:rampL("L_TomClimbR", -79, -56, 4, 19.5, tomRed, Enum.Material.SmoothPlastic)
	if not ctx.isPreview then
		addTomatoSliceFace(ctx, "L_TomFace1", -95, 9.5, 12.5, false)
		addTomatoSliceFace(ctx, "L_TomFaceMain", -80, 12.2, 18.0, true)
		addTomatoSliceFace(ctx, "L_TomFace2", -65, 9.0, 11.5, false)
	end

	-- C) True Curved Concentric Red-Onion Ring Arch (-56 .. -20, open circular tunnel X = -47..-29, Y = 4..13!)
	local onionPurple = Color3.fromRGB(136, 34, 84)
	local onionMagenta = Color3.fromRGB(184, 72, 128)
	local onionWhite = Color3.fromRGB(246, 236, 242)
	ctx:arch("L_OnionArch", -38, 4, 36, 18, onionPurple, Enum.Material.SmoothPlastic)
	-- Gentle <=34-deg climb ramps stopping outside the tunnel mouth (-47..-29 stays 100% open!)
	ctx:rampR("L_OnionToeL", -66, -49, 4, 15.5, onionPurple, Enum.Material.SmoothPlastic)
	ctx:rampL("L_OnionToeR", -27, -14, 4, 12.8, onionPurple, Enum.Material.SmoothPlastic)
	-- Crisp alternating purple & pearly-white concentric onion ring bands on front face!
	if not ctx.isPreview then
		for rIdx, spec in {
			{ r = 16.8, col = onionWhite },
			{ r = 15.2, col = onionMagenta },
			{ r = 13.6, col = onionWhite },
			{ r = 12.0, col = onionPurple },
			{ r = 10.4, col = onionWhite },
		} do
			local segs = 10
			for i = 0, segs - 1 do
				local am = math.pi * ((i + 0.5) / segs)
				local chord = 2 * spec.r * math.sin(math.pi / (2 * segs)) + 0.35
				ctx:decoBox(
					"L_OnRing_" .. rIdx .. "_" .. i,
					-38 + math.cos(am) * spec.r,
					4 + math.sin(am) * spec.r,
					chord,
					1.15,
					math.deg(am) - 90,
					spec.col,
					Enum.Material.SmoothPlastic,
					0.04 + rIdx * 0.015
				)
			end
		end
	end

	-- ----------------------------------------------------------
	-- 3) CENTER DIVIDER (X = -15 .. +36): Clear Glass Salt & Pepper Shakers + Curved Wooden Spoon
	-- ----------------------------------------------------------
	local glassTint = Color3.fromRGB(224, 236, 242)
	local saltFill = Color3.fromRGB(250, 250, 248)
	local pepperFill = Color3.fromRGB(62, 54, 48)
	local steelBright = Color3.fromRGB(204, 212, 220)
	local steelDark = Color3.fromRGB(88, 94, 102)
	local spoonWood = Color3.fromRGB(196, 142, 82)

	-- Salt Shaker (-16 .. -2): Glass body + bright white salt inside + perforated chrome dome cap + "S" badge!
	ctx:box("C_SaltFoot", -16, -2, 4, 7, steelBright, Enum.Material.Metal, 0.25)
	ctx:box("C_SaltSalt", -15, -3, 7, 25, saltFill, Enum.Material.Salt)
	ctx:box("C_SaltGlassTop", -15, -3, 25, 31, glassTint, Enum.Material.Glass, 0.22, 0.28)
	ctx:box("C_SaltNeck", -14, -4, 31, 34, steelBright, Enum.Material.Metal, 0.38)
	ctx:disc("C_SaltDome", -9, 34.5, 10.2, steelBright, Enum.Material.Metal, 0.42)

	-- Pepper Shaker (+2 .. +16): Glass body + dark coarse peppercorn fill + perforated chrome dome cap + "P" badge!
	ctx:box("C_PepFoot", 2, 16, 4, 7, steelBright, Enum.Material.Metal, 0.25)
	ctx:box("C_PepFill", 3, 15, 7, 24, pepperFill, Enum.Material.Slate)
	ctx:box("C_PepGlassTop", 3, 15, 24, 31, glassTint, Enum.Material.Glass, 0.22, 0.28)
	ctx:box("C_PepNeck", 4, 14, 31, 34, steelBright, Enum.Material.Metal, 0.38)
	ctx:disc("C_PepDome", 9, 34.5, 10.2, steelBright, Enum.Material.Metal, 0.42)

	if not ctx.isPreview then
		-- Shaker cap holes + glass ribs + "S" / "P" band details!
		for _, hx in { -11.5, -9.0, -6.5 } do
			ctx:decoDisc("C_SaltHole_" .. hx, hx, 37.2, 1.1, steelDark, Enum.Material.Metal, 0.08)
		end
		for _, hx in { 6.5, 9.0, 11.5 } do
			ctx:decoDisc("C_PepHole_" .. hx, hx, 37.2, 1.1, steelDark, Enum.Material.Metal, 0.08)
		end
		for _, rx in { -12.5, -9.0, -5.5 } do
			ctx:decoBox("C_SaltRib_" .. rx, rx, 18.5, 0.7, 21, 0, glassTint, Enum.Material.Glass, 0.05, 0.45)
		end
		for _, rx in { 5.5, 9.0, 12.5 } do
			ctx:decoBox("C_PepRib_" .. rx, rx, 18.5, 0.7, 21, 0, glassTint, Enum.Material.Glass, 0.05, 0.45)
		end
		-- Peppercorn specks inside pepper shaker
		for i, pt in { { 6, 12 }, { 11, 15 }, { 8, 19 }, { 12, 10 }, { 7, 22 } } do
			ctx:decoDisc("C_PepGrain_" .. i, pt[1], pt[2], 1.3, Color3.fromRGB(32, 28, 24), Enum.Material.Slate, 0.07)
		end
	end

	-- Curved Wooden Cooking Spoon leaning against Pepper Shaker (gentle 31-deg climbable ramp X = 16 .. 44!)
	ctx:rampL("C_SpoonSlope", 16, 44, 4, 21, spoonWood, Enum.Material.Wood)
	ctx:disc("C_SpoonBowl", 38, 6.2, 8.8, oakWarm, Enum.Material.Wood)
	if not ctx.isPreview then
		ctx:decoDisc("C_SpoonScoop", 38, 6.5, 6.0, oakDark, Enum.Material.Wood, 0.06)
	end

	-- ----------------------------------------------------------
	-- 4) RIGHT SIDE (X = +36 .. +149)
	--    A) Rounded Crusty French Baguette Loaf Tunnel (curved top + scored slashes + airy crumb holes!)
	--    B) Curved Avocado Half with Dark Pebbly Skin & Round Glossy Brown Seed!
	--    C) Plump Curved Ivory Garlic Bulb & Cloves with Dry Stem!
	-- ----------------------------------------------------------
	-- A) French Baguette Loaf Tunnel (X = +43 .. +85; open rounded arch tunnel X = +53..+75, Y = 4..15!)
	local crustGold = Color3.fromRGB(198, 132, 54)
	local crustToast = Color3.fromRGB(154, 92, 36)
	local slashCream = Color3.fromRGB(242, 208, 132)
	local crumbSoft = Color3.fromRGB(248, 234, 194)

	-- True curved baguette arch + gentle <=33-deg climbable loaf ends outside tunnel mouth!
	ctx:arch("R_BaguetteArch", 64, 4, 42, 22, crustGold, Enum.Material.Sandstone)
	ctx:rampR("R_BagEndL", 31, 50, 4, 16.5, crustToast, Enum.Material.Sandstone)
	ctx:rampL("R_BagEndR", 78, 97, 4, 16.5, crustToast, Enum.Material.Sandstone)
	if not ctx.isPreview then
		-- Inner soft baked bread crumb band + airy bread holes + 3 diagonal golden-cream baker slashes on top!
		for i = 0, 7 do
			local am = math.pi * ((i + 0.5) / 8)
			ctx:decoBox("R_BagCrumb_" .. i, 64 + math.cos(am) * 14.2, 4 + math.sin(am) * 14.2, 5.6, 4.0, math.deg(am) - 90, crumbSoft, Enum.Material.Sandstone, 0.04)
		end
		for i, hole in { { 47, 8, 2.2 }, { 49, 12, 1.6 }, { 64, 19.5, 2.4 }, { 79, 11, 2.0 }, { 81, 7.5, 1.7 } } do
			ctx:decoDisc("R_BreadPore_" .. i, hole[1], hole[2], hole[3], Color3.fromRGB(214, 188, 138), Enum.Material.Sandstone, 0.09)
		end
		for i, sx in { 54, 64, 74 } do
			ctx:decoBox("R_BagSlash_" .. i, sx, 22.4, 6.6, 2.0, 24, slashCream, Enum.Material.Sandstone, 0.08)
		end
	end

	-- B) Halved Avocado & Round Glossy Seed (X = +92 .. +126)
	local avoSkin = Color3.fromRGB(44, 68, 32)
	local avoGreen = Color3.fromRGB(142, 188, 64)
	local avoCream = Color3.fromRGB(216, 232, 124)
	local pitBrown = Color3.fromRGB(116, 62, 34)
	local pitShine = Color3.fromRGB(164, 102, 64)

	-- Rounded avocado body cradle + glossy round seed mound + gentle <=33-deg climb ramps!
	ctx:disc("R_AvoLeftLobe", 99, 9.2, 13.5, avoSkin, Enum.Material.Slate)
	ctx:disc("R_AvoRightLobe", 117, 9.2, 13.5, avoSkin, Enum.Material.Slate)
	ctx:box("R_AvoCenter", 99, 117, 4, 13.2, avoGreen, Enum.Material.SmoothPlastic)
	ctx:disc("R_AvoSeed", 108, 13.0, 11.4, pitBrown, Enum.Material.Wood, 0.24)
	ctx:rampR("R_AvoClimbL", 85, 100, 4, 14.0, avoSkin, Enum.Material.Slate)
	ctx:rampL("R_AvoClimbR", 116, 131, 4, 14.0, avoSkin, Enum.Material.Slate)
	if not ctx.isPreview then
		ctx:decoDisc("R_AvoFleshL", 99, 9.5, 11.0, avoGreen, Enum.Material.SmoothPlastic, 0.05)
		ctx:decoDisc("R_AvoFleshR", 117, 9.5, 11.0, avoGreen, Enum.Material.SmoothPlastic, 0.05)
		ctx:decoBox("R_AvoCreamBand", 108, 9.5, 18, 8.2, 0, avoCream, Enum.Material.SmoothPlastic, 0.08)
		ctx:decoDisc("R_AvoSeedFace", 108, 13.0, 10.8, pitBrown, Enum.Material.SmoothPlastic, 0.12)
		ctx:decoDisc("R_AvoSeedHilite", 106, 14.8, 3.2, pitShine, Enum.Material.SmoothPlastic, 0.16)
	end

	-- C) Plump Curved Ivory Garlic Bulb & Cloves (X = +122 .. +149, gentle 32-deg climb to flat summit Y = 20!)
	local garlicWhite = Color3.fromRGB(246, 240, 228)
	local garlicBlush = Color3.fromRGB(224, 206, 196)
	local garlicRoot = Color3.fromRGB(168, 142, 108)

	ctx:disc("R_Clove1", 128, 8.0, 9.6, garlicWhite, Enum.Material.SmoothPlastic)
	ctx:disc("R_Clove2", 135, 11.2, 12.6, garlicBlush, Enum.Material.SmoothPlastic)
	ctx:disc("R_GarlicBulbL", 141, 13.5, 14.5, garlicWhite, Enum.Material.SmoothPlastic)
	ctx:disc("R_GarlicBulbR", 145, 13.8, 14.0, garlicBlush, Enum.Material.SmoothPlastic)
	ctx:box("R_GarlicBase", 138, 149, 4, 20.5, garlicWhite, Enum.Material.SmoothPlastic)
	ctx:rampR("R_GarlicClimb", 114, 139, 4, 20.5, garlicWhite, Enum.Material.SmoothPlastic)
	if not ctx.isPreview then
		ctx:decoBox("R_GarlicStem", 143.5, 23.2, 2.0, 5.5, 8, garlicRoot, Enum.Material.Wood, 0.08)
		ctx:decoBox("R_GarlicSeam1", 139, 13.5, 0.8, 11.5, -10, garlicRoot, Enum.Material.Sandstone, 0.10)
		ctx:decoBox("R_GarlicSeam2", 144, 13.5, 0.8, 11.5, 8, garlicRoot, Enum.Material.Sandstone, 0.10)
	end
end

-- ==========================================================
-- MATCH MAP #2: MOSSY STUMP & RAIN TRENCH (ตอไม้โพรงยักษ์ & ร่องน้ำหินมอส · 300 studs, Gap Arena, Has Water)
-- Concept D (Voxel Cube Craft):
--   Left Bank (-150..-34):   Stratified Voxel Stone/Ore/Dirt/Grass + Giant Cubic Red-Spotted Toadstool + Terracotta Pot Arch Tunnel
--   Center Trench (-34..+34): Two clear rainwater trenches (Y = -22) divided by a Mossy-Cobblestone Stepping Pillar (-12..+12)
--   Right Bank (+34..+150):  Solid-backed Oak Plank Ramp + Giant Hollow Oak Tree Stump Fortress (square log rings & mossy crown) + Voxel Spiral Snail Shell
-- ==========================================================
local function buildMossyStumpTrench(ctx: MatchCtx)
	local grassBright = Color3.fromRGB(96, 176, 64)
	local grassMoss = Color3.fromRGB(78, 152, 54)
	local mossDark = Color3.fromRGB(64, 126, 46)
	local dirtA = Color3.fromRGB(138, 96, 58)
	local dirtB = Color3.fromRGB(122, 84, 50)
	local stoneA = Color3.fromRGB(124, 128, 132)
	local stoneB = Color3.fromRGB(104, 108, 114)
	local bedrockA = Color3.fromRGB(82, 86, 92)
	local coalCol = Color3.fromRGB(42, 44, 48)
	local ironCol = Color3.fromRGB(214, 178, 146)
	local emeraldCol = Color3.fromRGB(68, 214, 124)

	-- Helper: stamp crisp voxel pixel-ore clusters strictly inside stone blocks (auto-cleared on blast!)
	local function addVoxelOreCluster(prefix: string, cx: number, cy: number, oreColor: Color3)
		if ctx.isPreview then
			return
		end
		for i, off in { { -1.1, 0.8 }, { 0.6, 1.1 }, { -0.3, -0.7 }, { 1.2, -0.4 } } do
			ctx:decoBox(prefix .. "_" .. i, cx + off[1], cy + off[2], 1.35, 1.35, 0, oreColor, Enum.Material.SmoothPlastic, 0.05)
		end
	end

	-- Helper: stamp square concentric voxel cut-log end-grain rings on front face!
	local function addVoxelLogEnd(prefix: string, cx: number, cy: number, size: number)
		local bark = Color3.fromRGB(88, 60, 34)
		local sapLight = Color3.fromRGB(214, 178, 116)
		local ringMid = Color3.fromRGB(168, 126, 72)
		local heartDark = Color3.fromRGB(124, 86, 46)
		ctx:decoBox(prefix .. "_Bark", cx, cy, size, size, 0, bark, Enum.Material.Wood, 0.04)
		if not ctx.isPreview then
			ctx:decoBox(prefix .. "_Sap", cx, cy, size * 0.80, size * 0.80, 0, sapLight, Enum.Material.WoodPlanks, 0.07)
			ctx:decoBox(prefix .. "_Ring", cx, cy, size * 0.54, size * 0.54, 0, ringMid, Enum.Material.Wood, 0.10)
			ctx:decoBox(prefix .. "_Core", cx, cy, size * 0.26, size * 0.26, 0, heartDark, Enum.Material.Wood, 0.13)
		end
	end

	-- ----------------------------------------------------------
	-- 1) LEFT VOXEL BANK (X = -150 .. -34)
	--    Stratified Bedrock/Cobblestone (-24..-11), Dirt (-11..top-3), Grass Voxel Turf (top 3 studs)
	--    Shoreline (-56..-34) is Y = +2 (24 studs above Y=-22 water -> 2-3 shots dig straight to water!)
	-- ----------------------------------------------------------
	-- Deep stone & bedrock foundation across entire Left Bank (-150 .. -34)
	ctx:chunks("L_Bedrock", -150, -34, -25, -17, { bedrockA, stoneB }, Enum.Material.Slate, 14)
	ctx:chunks("L_Stone", -150, -34, -17, -10, { stoneA, stoneB, stoneA, bedrockA }, Enum.Material.Cobblestone, 12)

	-- Tier 1A: Inner Grassy Voxel Shore (-56 .. -34, Y = -10 .. +2)
	ctx:chunks("L_ShoreDirt", -56, -34, -10, -1, { dirtA, dirtB }, Enum.Material.Ground, 11)
	ctx:chunks("L_ShoreGrass", -56, -34, -1, 2, { grassBright, grassMoss }, Enum.Material.Grass, 11)
	-- Gentle 26.5-deg walkable grass slope up to Y = +6 mid plateau (-56 .. -48)
	ctx:rampL("L_ShoreClimb", -56, -48, 2, 6, grassBright, Enum.Material.Grass)

	-- Tier 1B: Mid Terracotta-Pot Plateau (-108 .. -56, Y = -10 .. +6)
	ctx:chunks("L_MidDirt", -108, -56, -10, 3, { dirtB, dirtA }, Enum.Material.Ground, 13)
	ctx:chunks("L_MidGrass", -108, -56, 3, 6, { grassBright, grassMoss }, Enum.Material.Grass, 13)
	-- Gentle 28-deg walkable grass/dirt slope up to Y = +13 Mushroom Hill (-121 .. -108)
	ctx:chunks("L_HillFill", -121, -108, -10, 6, { dirtA, dirtB }, Enum.Material.Ground, 13)
	ctx:rampL("L_HillClimb", -121, -108, 6, 13, grassMoss, Enum.Material.Grass)

	-- Tier 1C: Far-Left Mushroom Hill (-150 .. -121, Y = -10 .. +13)
	ctx:chunks("L_HighDirt", -150, -121, -10, 10, { dirtA, dirtB }, Enum.Material.Ground, 14)
	ctx:chunks("L_HighGrass", -150, -121, 10, 13, { grassBright, grassMoss }, Enum.Material.Grass, 14)

	if not ctx.isPreview then
		-- Crisp front-face voxel grass overhang teeth & underground ore veins (strictly inside solid faces!)
		for gx = -146, -124, 8 do
			ctx:decoBox("L_GrassLipH_" .. gx, gx, 9.4, 4.0, 1.3, 0, grassBright, Enum.Material.Grass, 0.04)
		end
		for gx = -104, -60, 8 do
			ctx:decoBox("L_GrassLipM_" .. gx, gx, 2.4, 4.0, 1.2, 0, grassMoss, Enum.Material.Grass, 0.04)
		end
		addVoxelOreCluster("L_Coal1", -138, -15, coalCol)
		addVoxelOreCluster("L_Iron1", -106, -18, ironCol)
		addVoxelOreCluster("L_Coal2", -76, -14, coalCol)
		addVoxelOreCluster("L_Emer1", -48, -18, emeraldCol)
	end

	-- Landmark L1: Giant Voxel Red-Spotted Toadstool Mushroom (-146 .. -118, grounded at Y = +13)
	local shroomRed = Color3.fromRGB(212, 46, 38)
	local shroomDark = Color3.fromRGB(178, 34, 28)
	local shroomStem = Color3.fromRGB(236, 228, 212)
	local shroomGill = Color3.fromRGB(216, 202, 176)
	local shroomSpot = Color3.fromRGB(250, 248, 242)

	ctx:box("L_MushStem", -136, -128, 13, 25, shroomStem, Enum.Material.SmoothPlastic)
	ctx:box("L_MushGills", -142, -122, 24, 26, shroomGill, Enum.Material.WoodPlanks)
	ctx:chunks("L_MushCap1", -146, -118, 26, 31, { shroomRed, shroomDark }, Enum.Material.SmoothPlastic, 14)
	ctx:chunks("L_MushCap2", -143, -121, 31, 35, { shroomRed }, Enum.Material.SmoothPlastic, 11)
	ctx:box("L_MushCrown", -139, -125, 35, 38, shroomRed, Enum.Material.SmoothPlastic)
	if not ctx.isPreview then
		-- Crisp square white pixel spots strictly inside the red voxel cap faces!
		for i, sp in {
			{ -142, 28.5, 2.6, 2.4 },
			{ -133, 29.2, 3.0, 2.8 },
			{ -122, 28.2, 2.4, 2.4 },
			{ -138, 33.0, 2.6, 2.4 },
			{ -126, 32.8, 2.8, 2.4 },
			{ -132, 36.4, 3.0, 2.0 },
		} do
			ctx:decoBox("L_MushSpot_" .. i, sp[1], sp[2], sp[3], sp[4], 0, shroomSpot, Enum.Material.SmoothPlastic, 0.06)
		end
	end

	-- Landmark L2: Buried Voxel Terracotta Clay-Pot Arch Tunnel (-102 .. -58, open tunnel X = -90..-70, Y = 6..17.5!)
	local clayMain = Color3.fromRGB(196, 104, 62)
	local clayDark = Color3.fromRGB(164, 82, 46)
	local clayRim = Color3.fromRGB(214, 122, 76)

	-- Solid terracotta side walls (-100..-90 and -70..-60) leaving 20x11.5 crawl/shoot tunnel open!
	ctx:box("L_PotWallL", -100, -90, 6, 18, clayDark, Enum.Material.Sandstone)
	ctx:box("L_PotWallR", -70, -60, 6, 18, clayMain, Enum.Material.Sandstone)
	-- Stepped cubic terracotta arch roof above Y = 17.5 (chunked for clean CSG blasts!)
	ctx:chunks("L_PotArch1", -98, -62, 17.5, 22.5, { clayMain, clayRim }, Enum.Material.Sandstone, 12)
	ctx:chunks("L_PotArch2", -93, -67, 22.5, 26.5, { clayRim, clayMain }, Enum.Material.Sandstone, 13)
	ctx:box("L_PotCrown", -88, -72, 26.5, 28.5, clayRim, Enum.Material.Sandstone)
	-- Walkable <=31-deg climb ramps flanking OUTSIDE the tunnel mouth (-90..-70 stays 100% open!)
	ctx:rampR("L_PotClimbL", -117, -91, 6, 21.5, clayDark, Enum.Material.Sandstone)
	ctx:rampL("L_PotClimbR", -69, -45, 6, 20.5, clayMain, Enum.Material.Sandstone)
	ctx:rampR("L_PotTopClimbL", -98, -86, 21.5, 28.5, clayMain, Enum.Material.Sandstone)
	ctx:rampL("L_PotTopClimbR", -74, -60, 20.5, 28.5, clayMain, Enum.Material.Sandstone)
	if not ctx.isPreview then
		-- Terracotta pot rim collar & voxel block bevel lines on front face!
		ctx:decoBox("L_PotRimCollarL", -63.5, 12.0, 4.5, 11.2, 0, clayRim, Enum.Material.Sandstone, 0.05)
		ctx:decoBox("L_PotRimCollarTop", -76.0, 20.0, 24.0, 3.6, 0, clayRim, Enum.Material.Sandstone, 0.05)
		ctx:decoBox("L_PotVoxelSeam1", -80.0, 24.5, 18.0, 0.9, 0, clayDark, Enum.Material.Sandstone, 0.08)
		ctx:decoBox("L_PotVoxelSeam2", -95.0, 13.0, 8.0, 0.9, 0, clayMain, Enum.Material.Sandstone, 0.08)
	end

	-- ----------------------------------------------------------
	-- 2) CENTRAL RAINWATER CANYON & MOSSY-COBBLESTONE STEPPING PILLAR (X = -34 .. +34)
	--    Solid bedrock & brown dirt basin underneath (-25..-14.5), holding TWO localized clear-blue
	--    rainwater trenches (-34..-12 and +12..+34, water surface Y = 0.0) split by the Mossy Pillar (-12..+12)!
	-- ----------------------------------------------------------
	ctx:chunks("C_BasinBedrock", -34, 34, -25, -19, { bedrockA, stoneB }, Enum.Material.Slate, 14)
	ctx:chunks("C_BasinDirt", -34, 34, -19, -14.5, { dirtA, dirtB }, Enum.Material.Ground, 14)
	-- Stepped submerged cobblestone ledges inside Left & Right water trenches (visible through clear water!)
	ctx:box("C_SubStepL1", -34, -29.5, -14.5, -5.5, stoneA, Enum.Material.Cobblestone)
	ctx:box("C_SubStepL2", -29.5, -25.5, -14.5, -10.0, stoneB, Enum.Material.Cobblestone)
	ctx:box("C_SubStepLP", -15.5, -12, -14.5, -9.5, mossDark, Enum.Material.Cobblestone)
	ctx:box("C_SubStepRP", 12, 15.5, -14.5, -9.5, mossDark, Enum.Material.Cobblestone)
	ctx:box("C_SubStepR2", 25.5, 29.5, -14.5, -10.0, stoneB, Enum.Material.Cobblestone)
	ctx:box("C_SubStepR1", 29.5, 34, -14.5, -5.5, stoneA, Enum.Material.Cobblestone)

	-- Central Mossy-Cobblestone Stepping Pillar (-12 .. +12, rising from basin floor -14.5 up to Y = +2.0)
	ctx:chunks("C_PillarBase", -12, 12, -14.5, -7, { stoneB, mossDark, stoneA }, Enum.Material.Cobblestone, 8)
	ctx:chunks("C_PillarMid", -12, 12, -7, -1.5, { stoneA, mossDark, stoneB }, Enum.Material.Cobblestone, 8)
	ctx:chunks("C_PillarCap", -12, 12, -1.5, 2.0, { stoneA, grassMoss, stoneA }, Enum.Material.Cobblestone, 8)
	if not ctx.isPreview then
		for i, mp in {
			{ -7.5, -0.2, 5.2, 2.4, grassMoss },
			{ 2.5, -4.5, 6.0, 3.0, mossDark },
			{ 7.2, -0.4, 4.8, 2.2, grassBright },
			{ -3.0, -9.5, 5.5, 2.8, mossDark },
			{ 5.5, -14.5, 5.0, 2.6, grassMoss },
		} do
			ctx:decoBox("C_MossVine_" .. i, mp[1], mp[2], mp[3], mp[4], 0, mp[5], Enum.Material.LeafyGrass, 0.05)
		end
	end

	-- ----------------------------------------------------------
	-- 3) RIGHT VOXEL BANK (X = +34 .. +150)
	--    A) Solid-backed Oak Wood-Plank Slab Ramp (+34 .. +64) rising smoothly from water shore Y=+2 up to Stump!
	--    B) Giant Hollow Oak Tree Stump Fortress (+58 .. +112, open chamber X=+72..+96, Y=6..18.5 + mossy sniper crown!)
	--    C) Far-Right Voxel Fibonacci-Spiral Snail Shell (+122 .. +148 on Y=+11 grassy terrace!)
	-- ----------------------------------------------------------
	local barkDark = Color3.fromRGB(92, 62, 34)
	local barkMid = Color3.fromRGB(122, 84, 48)
	local plankWarm = Color3.fromRGB(178, 136, 78)
	local plankDark = Color3.fromRGB(148, 108, 58)

	-- Deep stone & dirt foundation across entire Right Bank (+34 .. +150)
	ctx:chunks("R_Bedrock", 34, 150, -25, -17, { bedrockA, stoneB }, Enum.Material.Slate, 14)
	ctx:chunks("R_Stone", 34, 150, -17, -10, { stoneB, stoneA, bedrockA, stoneA }, Enum.Material.Cobblestone, 12)

	-- Tier 3A: Inner Shore & Solid-Backed Wooden Slab Ramp (+34 .. +58)
	ctx:chunks("R_ShoreDirt", 34, 58, -10, -1, { dirtA, dirtB }, Enum.Material.Ground, 12)
	ctx:chunks("R_ShoreGrass", 34, 44, -1, 2, { grassBright, grassMoss }, Enum.Material.Grass, 10)
	ctx:chunks("R_RampBackFill", 44, 58, -1, 6, { dirtB, barkDark }, Enum.Material.Ground, 14)
	-- Continuous 29.5-deg walkable oak-plank ramp from shore (X=37, Y=2) up to Stump West Buttress (X=69, Y=20)!
	ctx:rampR("R_PlankStairSlope", 37, 69, 2, 20, plankWarm, Enum.Material.WoodPlanks)

	-- Tier 3B: Hollow Oak Stump Floor (+58 .. +112, Y = -10 .. +6, topped with warm oak wood planks!)
	ctx:chunks("R_StumpDirt", 58, 112, -10, 3, { dirtA, dirtB }, Enum.Material.Ground, 13)
	ctx:chunks("R_StumpFloor", 58, 112, 3, 6, { plankWarm, plankDark }, Enum.Material.WoodPlanks, 13)

	-- Tier 3C: Far-Right Snail Terrace (+112 .. +150, Y = -10 .. +11)
	ctx:chunks("R_TerraceDirt", 112, 150, -10, 8, { dirtB, dirtA }, Enum.Material.Ground, 13)
	ctx:rampR("R_TerraceClimb", 104, 114, 6, 11, grassMoss, Enum.Material.Grass)
	ctx:chunks("R_TerraceGrass", 114, 150, 8, 11, { grassBright, grassMoss }, Enum.Material.Grass, 12)

	if not ctx.isPreview then
		for gx = 118, 146, 8 do
			ctx:decoBox("R_GrassLip_" .. gx, gx, 7.4, 4.0, 1.3, 0, grassBright, Enum.Material.Grass, 0.04)
		end
		-- Crisp horizontal plank slab seams strictly inside the R_PlankStairSlope triangle!
		for i = 1, 5 do
			local sx = 43 + i * 4.4
			local sy = 2 + (sx - 37) * (18 / 32) - 1.2
			ctx:decoBox("R_SlabSeam_" .. i, sx, sy, 4.2, 1.1, 0, plankDark, Enum.Material.WoodPlanks, 0.05)
		end
		addVoxelOreCluster("R_Coal1", 50, -15, coalCol)
		addVoxelOreCluster("R_Emer1", 84, -18, emeraldCol)
		addVoxelOreCluster("R_Iron1", 116, -14, ironCol)
		addVoxelOreCluster("R_Coal2", 140, -18, coalCol)
	end

	-- Landmark R1: Giant Hollow Oak Tree Stump Fortress (+58 .. +110)
	-- Open walkable inner chamber: X = +72 .. +96, Y = +6 .. +18.5 (24 studs wide, 12.5 studs tall!)
	ctx:chunks("R_StumpWallL", 58, 72, 6, 20, { barkDark, barkMid }, Enum.Material.Wood, 7)
	ctx:chunks("R_StumpWallR", 96, 110, 6, 20, { barkMid, barkDark }, Enum.Material.Wood, 7)
	-- Thick mossy oak-bark overhead bridge & playable sniper saddle (Y = +18.5 .. +26.5)
	ctx:chunks("R_StumpBridge", 62, 106, 18.5, 23.5, { barkMid, grassMoss, barkDark }, Enum.Material.Wood, 11)
	ctx:chunks("R_StumpSaddle", 68, 98, 23.5, 26.5, { grassMoss, barkMid, grassMoss }, Enum.Material.LeafyGrass, 10)
	-- Walkable <=33-deg broken-stump crown peaks on left & right shoulders (worms crawl smoothly over BOTH peaks!)
	ctx:rampR("R_StumpWestTopClimb", 49, 70, 18.0, 31.0, grassMoss, Enum.Material.LeafyGrass)
	ctx:rampL("R_StumpSpireSlopeL", 70, 79, 26.5, 31.0, barkDark, Enum.Material.Wood)
	ctx:rampR("R_StumpSpireSlopeR", 87, 96, 26.5, 30.5, barkDark, Enum.Material.Wood)
	ctx:rampL("R_StumpEastClimb1", 96, 124, 11.0, 30.5, barkDark, Enum.Material.Wood)

	-- Unmistakable Voxel Cut-Log Square Concentric End-Grain Blocks & Moss Patches on Stump Front Face!
	addVoxelLogEnd("R_LogEndCenter", 84, 21.4, 5.4)
	addVoxelLogEnd("R_LogEndUpper", 84, 25.8, 4.4)
	addVoxelLogEnd("R_LogEndRootL", 65, 11.5, 5.0)
	if not ctx.isPreview then
		for i, mp in {
			{ 68, 22.0, 6.0, 4.2, grassMoss },
			{ 99, 22.4, 6.2, 4.5, grassBright },
			{ 102, 14.5, 5.4, 4.0, mossDark },
		} do
			ctx:decoBox("R_StumpPatch_" .. i, mp[1], mp[2], mp[3], mp[4], 0, mp[5], Enum.Material.LeafyGrass, 0.05)
		end
	end

	-- Landmark R2: Voxel Fibonacci-Spiral Snail Shell (+123 .. +148, grounded on Y = +11 terrace — empty shell, no face!)
	local shellCream = Color3.fromRGB(238, 224, 192)
	local shellTan = Color3.fromRGB(206, 178, 134)
	local shellBrown = Color3.fromRGB(156, 120, 78)
	local shellDark = Color3.fromRGB(118, 86, 52)

	ctx:box("R_SnailBase", 123, 148, 11, 16, shellTan, Enum.Material.Sandstone)
	ctx:chunks("R_SnailMid", 124, 148, 16, 24, { shellCream, shellTan }, Enum.Material.Sandstone, 12)
	ctx:box("R_SnailTop", 128, 145, 24, 28.5, shellCream, Enum.Material.Sandstone)
	-- Walkable <=31-deg voxel shell ramps on left flank so worms crawl up to the Y = 28.5 Snail Crown!
	ctx:rampR("R_SnailClimb1", 114, 128, 11, 19.5, shellTan, Enum.Material.Sandstone)
	ctx:rampR("R_SnailClimb2", 119, 131, 19.5, 27.0, shellCream, Enum.Material.Sandstone)
	if not ctx.isPreview then
		-- Crisp blocky pixel-art Fibonacci spiral coil strictly inside the Snail Shell front face!
		ctx:decoBox("R_SpiralOuterT", 136.5, 25.6, 13.0, 2.2, 0, shellBrown, Enum.Material.Sandstone, 0.05)
		ctx:decoBox("R_SpiralOuterR", 144.2, 19.8, 2.4, 11.0, 0, shellBrown, Enum.Material.Sandstone, 0.05)
		ctx:decoBox("R_SpiralOuterB", 136.5, 13.8, 13.5, 2.2, 0, shellBrown, Enum.Material.Sandstone, 0.05)
		ctx:decoBox("R_SpiralOuterL", 128.5, 18.8, 2.4, 8.6, 0, shellBrown, Enum.Material.Sandstone, 0.05)
		ctx:decoBox("R_SpiralMidT", 135.2, 22.0, 8.4, 2.0, 0, shellDark, Enum.Material.Sandstone, 0.08)
		ctx:decoBox("R_SpiralMidR", 139.8, 19.0, 2.0, 6.2, 0, shellDark, Enum.Material.Sandstone, 0.08)
		ctx:decoBox("R_SpiralMidB", 136.2, 16.8, 6.4, 2.0, 0, shellDark, Enum.Material.Sandstone, 0.08)
		ctx:decoBox("R_SpiralCore", 135.2, 19.4, 3.0, 3.0, 0, shellDark, Enum.Material.Wood, 0.11)
	end
end

-- ==========================================================
-- MATCH MAP #3: SWEET BAKERY & BERRY JAM BRIDGE (ปิกนิกขนมหวาน & สะพานช็อกโกแลต · 300 studs, Destructible Bridge + Localized Jam Pit)
-- Concept C (Candy & Bakery):
--   Left Bank (-150..-34):   Crispy Wafer Sandwich Deck & Secret Under-Wafer Tunnel + Swirled Cherry Cupcake + Macaron Stack
--   Center Gap (-34..+34):   Destructible 6-Square Milk-Chocolate Bar Bridge spanning over a localized Glossy Ruby-Berry Jam Basin (Y = -8.5)
--   Right Bank (+34..+150):  4-Layer Dark Chocolate Fudge Cake + Giant Hollow Shoot-Through Pink Donut Ring + Translucent Orange Jelly Ramp + Pastel Marshmallow Cubes
-- ==========================================================
local function buildBakeryPicnic(ctx: MatchCtx)
	local waferGold = Color3.fromRGB(224, 182, 118)
	local waferToast = Color3.fromRGB(196, 152, 92)
	local waferPocket = Color3.fromRGB(172, 128, 72)
	local vanillaCream = Color3.fromRGB(250, 242, 224)

	-- Helper: stamp crisp diagonal diamond waffle-wafer pockets strictly inside a wafer block face!
	local function addWaffleGrid(prefix: string, x0: number, x1: number, y0: number, y1: number)
		if ctx.isPreview then
			return
		end
		local idx = 1
		local y = y0 + 2.6
		local row = 0
		while y <= y1 - 2.4 do
			local xStart = x0 + 2.8 + (row % 2) * 2.2
			local x = xStart
			while x <= x1 - 2.6 do
				ctx:decoBox(prefix .. "_Wf_" .. idx, x, y, 2.1, 2.1, 45, waferPocket, Enum.Material.Sandstone, 0.04)
				idx += 1
				x += 4.4
			end
			row += 1
			y += 3.6
		end
	end

	-- Helper: plump French Macaron — 1 SINGLE clean non-overlapping solid CSG block per macaron
	-- + crisp front-face meringue shell caps, cream filling & ruffled pied feet (zero overlapping CSG slivers!)
	local function addMacaron(prefix: string, x0: number, x1: number, y0: number, shellCol: Color3, piedCol: Color3)
		local y1 = y0 + 5.4
		local cx = (x0 + x1) * 0.5
		local w = x1 - x0
		ctx:box(prefix .. "_Solid", x0, x1, y0, y1, shellCol, Enum.Material.SmoothPlastic)
		if not ctx.isPreview then
			-- Rounded left/right meringue shell bulbs + white buttercream center band + ruffled pied feet on front face!
			ctx:decoBox(prefix .. "_CreamFace", cx, y0 + 2.65, w - 0.6, 1.35, 0, vanillaCream, Enum.Material.SmoothPlastic, 0.05)
			ctx:decoDisc(prefix .. "_BotCapL", x0 + 1.1, y0 + 1.05, 2.0, shellCol, Enum.Material.SmoothPlastic, 0.04)
			ctx:decoDisc(prefix .. "_BotCapR", x1 - 1.1, y0 + 1.05, 2.0, shellCol, Enum.Material.SmoothPlastic, 0.04)
			ctx:decoDisc(prefix .. "_TopCapL", x0 + 1.1, y0 + 4.30, 2.1, shellCol, Enum.Material.SmoothPlastic, 0.04)
			ctx:decoDisc(prefix .. "_TopCapR", x1 - 1.1, y0 + 4.30, 2.1, shellCol, Enum.Material.SmoothPlastic, 0.04)
			for px = x0 + 2.0, x1 - 2.0, 2.6 do
				ctx:decoDisc(prefix .. "_Pied_" .. math.floor(px), px, y0 + 2.0, 1.15, piedCol, Enum.Material.Sandstone, 0.07)
			end
		end
	end

	-- ----------------------------------------------------------
	-- 1) LEFT WAFER SANDWICH BANK (X = -150 .. -34)
	--    Architectural Waffle Pillars (-150..-108 and -84..-34) framing an open Secret Wafer Underpass (-108..-84, Y = -21..-6),
	--    crowned by a multi-layer Wafer & Vanilla-Cream Sandwich Deck (-150..-34, Y = -6..+4)!
	-- ----------------------------------------------------------
	ctx:chunks("L_WaferFloor", -150, -34, -25.5, -21.0, { waferToast, waferGold }, Enum.Material.Sandstone, 16)
	ctx:chunks("L_WaferPillarL", -150, -108, -21.0, -6.0, { waferGold, waferToast }, Enum.Material.Sandstone, 14)
	ctx:chunks("L_WaferPillarR", -84, -34, -21.0, -6.0, { waferGold, waferToast }, Enum.Material.Sandstone, 14)
	addWaffleGrid("L_PillarGridL", -150, -108, -21.0, -6.0)
	addWaffleGrid("L_PillarGridR", -84, -34, -21.0, -6.0)

	-- Horizontal Wafer & Vanilla-Cream Sandwich Deck (-150 .. -34, Y = -6.0 .. +4.0)
	ctx:chunks("L_DeckWafer1", -150, -34, -6.0, -3.4, { waferToast, waferGold }, Enum.Material.Sandstone, 14)
	ctx:chunks("L_DeckCream1", -150, -34, -3.4, -1.6, { vanillaCream }, Enum.Material.SmoothPlastic, 16)
	ctx:chunks("L_DeckWafer2", -150, -34, -1.6, 0.8, { waferGold, waferToast }, Enum.Material.Sandstone, 14)
	ctx:chunks("L_DeckCream2", -150, -34, 0.8, 2.2, { vanillaCream }, Enum.Material.SmoothPlastic, 16)
	ctx:chunks("L_DeckWaferTop", -150, -34, 2.2, 4.0, { waferGold, waferToast }, Enum.Material.Sandstone, 14)

	-- Landmark L1: Far-Left Crispy Waffle Cube (-150 .. -122, Y = +4 .. +21)
	ctx:chunks("L_WaferCube", -150, -122, 4.0, 21.0, { waferGold, waferToast }, Enum.Material.Sandstone, 14)
	addWaffleGrid("L_CubeGrid", -150, -122, 4.0, 21.0)

	-- Landmark L2: Giant Pastel-Pink Swirled Strawberry Cupcake & Glossy Cherry (-122 .. -86, Y = +4 .. +41)
	local linerPaper = Color3.fromRGB(198, 164, 126)
	local muffinGold = Color3.fromRGB(218, 162, 96)
	local icingPink = Color3.fromRGB(252, 178, 204)
	local icingShade = Color3.fromRGB(242, 148, 180)
	local cherryRed = Color3.fromRGB(214, 28, 54)

	ctx:chunks("L_CupLiner", -119, -89, 4.0, 17.5, { linerPaper }, Enum.Material.SmoothPlastic, 15)
	ctx:chunks("L_CupMuffin", -121, -87, 17.5, 21.0, { muffinGold, waferGold }, Enum.Material.Sandstone, 17)
	-- 3 curved buttercream frosting tiers
	ctx:chunks("L_IcingT1", -120, -88, 21.0, 26.5, { icingPink, icingShade }, Enum.Material.SmoothPlastic, 16)
	ctx:disc("L_IcingCurl1L", -119, 23.8, 5.6, icingPink, Enum.Material.SmoothPlastic)
	ctx:disc("L_IcingCurl1R", -89, 23.8, 5.6, icingShade, Enum.Material.SmoothPlastic)
	ctx:chunks("L_IcingT2", -115, -93, 26.5, 31.8, { icingShade, icingPink }, Enum.Material.SmoothPlastic, 11)
	ctx:disc("L_IcingCurl2L", -114, 29.1, 5.2, icingShade, Enum.Material.SmoothPlastic)
	ctx:disc("L_IcingCurl2R", -94, 29.1, 5.2, icingPink, Enum.Material.SmoothPlastic)
	ctx:box("L_IcingT3", -110, -98, 31.8, 36.8, icingPink, Enum.Material.SmoothPlastic)
	-- Plump glossy red Cherry crowning the cupcake (zero protruding frosting wedges!)
	ctx:disc("L_CupCherry", -101, 39.2, 6.2, cherryRed, Enum.Material.SmoothPlastic, 0.28)

	if not ctx.isPreview then
		-- Diagonal buttercream swirl creases & rainbow sprinkles strictly inside frosting face!
		ctx:decoBox("L_Swirl1", -104, 24.0, 24.0, 1.4, 8, icingShade, Enum.Material.SmoothPlastic, 0.05)
		ctx:decoBox("L_Swirl2", -104, 29.2, 18.0, 1.3, 10, icingPink, Enum.Material.SmoothPlastic, 0.06)
		local spPalette = {
			Color3.fromRGB(98, 216, 246),
			Color3.fromRGB(252, 218, 76),
			Color3.fromRGB(142, 232, 168),
			Color3.fromRGB(255, 252, 248),
			Color3.fromRGB(196, 148, 252),
		}
		for i, sp in {
			{ -114, 23.2, 24 }, { -106, 25.0, -18 }, { -96, 23.5, 32 },
			{ -110, 28.5, -26 }, { -101, 30.2, 15 }, { -95, 28.2, -12 },
			{ -105, 34.0, 22 }, { -100, 34.6, -20 },
		} do
			ctx:decoBox("L_CupSprinkle_" .. i, sp[1], sp[2], 2.1, 0.65, sp[3], spPalette[((i - 1) % #spPalette) + 1], Enum.Material.SmoothPlastic, 0.09)
		end
		ctx:decoDisc("L_CherryShine", -102.4, 40.4, 1.8, Color3.fromRGB(255, 216, 224), Enum.Material.SmoothPlastic, 0.08)
		ctx:decoBox("L_CherryStem", -98.8, 43.2, 0.9, 4.8, -28, Color3.fromRGB(118, 42, 46), Enum.Material.Wood, 0.06)
	end

	-- Landmark L4: Stacked Pastel French Macarons (-83 .. -41, Y = +4 .. +20.2)
	-- Clean non-overlapping 3-column stepped macaron blocks + non-overlapping 28-deg step wedges!
	local macLavender = Color3.fromRGB(196, 164, 224)
	local macLavPied = Color3.fromRGB(174, 140, 204)
	local macMint = Color3.fromRGB(154, 218, 204)
	local macMintPied = Color3.fromRGB(128, 196, 180)

	-- Column 1 (-83 .. -68): 3 stacked macarons (Y = 4.0 -> 9.4 -> 14.8 -> 20.2)
	addMacaron("L_MacBotL", -83, -68, 4.0, macMint, macMintPied)
	addMacaron("L_MacMidL", -83, -68, 9.4, macLavender, macLavPied)
	addMacaron("L_MacTopL", -83, -68, 14.8, macMint, macMintPied)
	-- Column 2 (-68 .. -54): 2 stacked macarons (Y = 4.0 -> 9.4 -> 14.8)
	addMacaron("L_MacBotM", -68, -54, 4.0, macLavender, macLavPied)
	addMacaron("L_MacMidM", -68, -54, 9.4, macMint, macMintPied)
	-- Column 3 (-54 .. -41): 1 macaron (Y = 4.0 -> 9.4, pure clean macarons with zero overlapping triangles!)
	addMacaron("L_MacBotR", -54, -41, 4.0, macLavender, macLavPied)

	-- ----------------------------------------------------------
	-- 2) CENTER: DESTRUCTIBLE 6-SQUARE MILK-CHOCOLATE BAR BRIDGE & BERRY-JAM BASIN (X = -34 .. +34)
	--    Shoot 1-2 rockets to blast individual chocolate squares and drop rivals into the ruby-berry jam pit!
	-- ----------------------------------------------------------
	local milkChoco = Color3.fromRGB(126, 76, 46)
	local milkChocoPip = Color3.fromRGB(146, 90, 56)
	local milkChocoHi = Color3.fromRGB(168, 108, 70)
	local darkBasin = Color3.fromRGB(92, 54, 34)

	-- Solid pastry/fudge basin floor underneath the localized Berry Jam pool (Y = -25.5 .. -22.5)
	ctx:chunks("C_JamBasinFloor", -34, 34, -25.5, -22.5, { waferToast, darkBasin }, Enum.Material.Sandstone, 14)

	-- Gentle 17-deg approach bevels at left (-42..-35) & right (+35..+42) bridge ends
	ctx:rampR("C_BridgeApproachL", -42, -35, 4.0, 6.2, milkChoco, Enum.Material.SmoothPlastic)
	ctx:rampL("C_BridgeApproachR", 35, 42, 4.0, 6.2, milkChoco, Enum.Material.SmoothPlastic)
	ctx:box("C_BridgeAnchorL", -38, -36, 3.0, 6.2, milkChoco, Enum.Material.SmoothPlastic)
	ctx:box("C_BridgeAnchorR", 36, 38, 3.0, 6.2, milkChoco, Enum.Material.SmoothPlastic)

	-- 6 Individually Destructible Molded Milk-Chocolate Bar Squares (-36 .. +36)
	for i = 0, 5 do
		local sx0 = -36 + i * 12
		local sx1 = sx0 + 12
		ctx:box("C_ChocoSq_" .. i, sx0, sx1, 3.0, 6.2, milkChoco, Enum.Material.SmoothPlastic, 0.08)
		-- Molded beveled chocolate square pip on top (walkable with zero snag!)
		ctx:rampR("C_ChocoPipL_" .. i, sx0 + 0.8, sx0 + 2.4, 6.2, 7.5, milkChocoPip, Enum.Material.SmoothPlastic, 0.08)
		ctx:box("C_ChocoPipM_" .. i, sx0 + 2.4, sx1 - 2.4, 6.2, 7.5, milkChocoPip, Enum.Material.SmoothPlastic, 0.08)
		ctx:rampL("C_ChocoPipR_" .. i, sx1 - 2.4, sx1 - 0.8, 6.2, 7.5, milkChocoPip, Enum.Material.SmoothPlastic, 0.08)
		if not ctx.isPreview then
			ctx:decoBox("C_ChocoBevel_" .. i, (sx0 + sx1) * 0.5, 6.8, 7.2, 0.9, 0, milkChocoHi, Enum.Material.SmoothPlastic, 0.05)
			ctx:decoBox("C_ChocoGroove_" .. i, sx0 + 6.0, 4.6, 9.8, 1.8, 0, milkChocoPip, Enum.Material.SmoothPlastic, 0.04)
		end
	end

	-- ----------------------------------------------------------
	-- 3) RIGHT BANK: 4-LAYER CHOCOLATE FUDGE CAKE, SHOOT-THROUGH PINK DONUT RING,
	--    TRANSLUCENT ORANGE JELLY RAMP & PASTEL MARSHMALLOW CUBES (X = +34 .. +150)
	-- ----------------------------------------------------------
	local spongeDark = Color3.fromRGB(96, 56, 36)
	local spongeWarm = Color3.fromRGB(112, 66, 42)
	local fudgeGanache = Color3.fromRGB(58, 32, 20)
	local fudgeGloss = Color3.fromRGB(74, 42, 26)

	-- 4-Layer Rich Chocolate Sponge & Fudge Ganache Cake Base (+34 .. +150, Y = -25.5 .. +4.0)
	ctx:chunks("R_CakeSponge1", 34, 150, -25.5, -19.0, { spongeDark, spongeWarm }, Enum.Material.Sandstone, 14.5)
	ctx:chunks("R_CakeFudge1", 34, 150, -19.0, -16.5, { fudgeGanache }, Enum.Material.SmoothPlastic, 16, 0.12)
	ctx:chunks("R_CakeSponge2", 34, 150, -16.5, -10.0, { spongeWarm, spongeDark }, Enum.Material.Sandstone, 14.5)
	ctx:chunks("R_CakeFudge2", 34, 150, -10.0, -7.5, { fudgeGanache }, Enum.Material.SmoothPlastic, 16, 0.12)
	ctx:chunks("R_CakeSponge3", 34, 150, -7.5, -1.0, { spongeDark, spongeWarm }, Enum.Material.Sandstone, 14.5)
	ctx:chunks("R_CakeFudge3", 34, 150, -1.0, 1.2, { fudgeGanache }, Enum.Material.SmoothPlastic, 16, 0.12)
	ctx:chunks("R_CakeTopGanache", 34, 150, 1.2, 4.0, { fudgeGloss, fudgeGanache }, Enum.Material.SmoothPlastic, 14.5, 0.16)

	if not ctx.isPreview then
		-- Wavy chocolate ganache drips along the front cross-section!
		for dx = 40, 144, 10.4 do
			ctx:decoDisc("R_FudgeDripT_" .. math.floor(dx), dx, 1.2, 3.4, fudgeGanache, Enum.Material.SmoothPlastic, 0.04)
			ctx:decoDisc("R_FudgeDripM_" .. math.floor(dx), dx + 4.2, -7.6, 3.0, fudgeGanache, Enum.Material.SmoothPlastic, 0.04)
			ctx:decoDisc("R_FudgeDripB_" .. math.floor(dx), dx + 1.8, -16.6, 3.2, fudgeGanache, Enum.Material.SmoothPlastic, 0.04)
		end
	end

	-- Landmark R1: Giant Full-Ring Pink-Frosted Donut (cx = +68, cy = +21.0, outerDia = 34, innerDia = 13!)
	-- Real 13-stud open circular hole right through the middle (X = 61.5..74.5, Y = 14.5..27.5) for trick-shots!
	local donutDough = Color3.fromRGB(228, 178, 112)
	local donutGlaze = Color3.fromRGB(252, 166, 196)
	local donutGlazeHi = Color3.fromRGB(255, 194, 216)

	ctx:ring("R_DonutRing", 68, 21.0, 34.0, 13.0, donutDough, Enum.Material.Sandstone)
	-- Gentle dark-fudge toe wedge at bottom-left base; keep the Donut ring & hole 100% clean with zero floating wedges!
	ctx:rampR("R_DonutToeL", 40, 56, 4.0, 13.2, fudgeGloss, Enum.Material.SmoothPlastic, 0.14)

	if not ctx.isPreview then
		-- Glossy pastel-pink strawberry icing ring + wavy outer drips around the golden donut!
		local segs = 16
		local midR = 11.4
		for i = 0, segs - 1 do
			local am = (math.pi * 2) * ((i + 0.5) / segs)
			local chord = 2 * midR * math.sin(math.pi / segs) + 0.9
			local gx = 68 + math.cos(am) * midR
			local gy = 21.0 + math.sin(am) * midR
			ctx:decoBox("R_DonutGlaze_" .. i, gx, gy, chord, 7.6, math.deg(am) - 90, donutGlaze, Enum.Material.SmoothPlastic, 0.05)
			if i % 2 == 0 then
				ctx:decoDisc("R_DonutScallop_" .. i, 68 + math.cos(am) * 14.2, 21.0 + math.sin(am) * 14.2, 4.2, donutGlaze, Enum.Material.SmoothPlastic, 0.06)
			end
		end
		ctx:decoDisc("R_DonutHilite1", 60, 29.5, 3.2, donutGlazeHi, Enum.Material.SmoothPlastic, 0.09)
		ctx:decoDisc("R_DonutHilite2", 75, 29.0, 2.8, donutGlazeHi, Enum.Material.SmoothPlastic, 0.09)
	end

	-- Landmark R2: Translucent Tangerine-Orange Jelly Gummy Bar Ramp (+76 .. +120, gentle 24.4-deg walkable slope Y = 4 -> 24!)
	local orangeJelly = Color3.fromRGB(246, 132, 24)
	local orangeJellyGlow = Color3.fromRGB(255, 178, 68)
	ctx:rotBox("R_OrangeJellyBody", 98, 12.6, 44, 6.8, 24.4, orangeJelly, Enum.Material.Glass, 0.24, 0.20)
	ctx:rampR("R_OrangeJellyRamp", 75, 119, 4.0, 24.0, orangeJelly, Enum.Material.Glass, 0.24, 0.20)
	if not ctx.isPreview then
		for i = 0, 3 do
			local t = (i + 0.5) / 4
			local ox = 80 + t * 36
			local oy = 6.2 + t * 16.2
			ctx:decoBox("R_OrangeGummySeg_" .. i, ox, oy, 7.4, 3.8, 24.4, orangeJellyGlow, Enum.Material.Glass, 0.05, 0.34)
		end
	end

	-- Landmark R3: Stacked Powdery Pastel Marshmallow / Sugar Cubes (+104 .. +150, Y = +4 .. +28)
	local mWhite = Color3.fromRGB(248, 244, 240)
	local mPink = Color3.fromRGB(248, 214, 224)
	local mBlue = Color3.fromRGB(214, 232, 246)
	local mLilac = Color3.fromRGB(226, 214, 244)
	local mPeach = Color3.fromRGB(250, 224, 206)

	ctx:chunks("R_MarshRow1", 104, 150, 4.0, 12.0, { mPeach, mBlue, mWhite, mPink, mLilac }, Enum.Material.SmoothPlastic, 9.2)
	ctx:chunks("R_MarshRow2", 113, 150, 12.0, 20.0, { mLilac, mPeach, mWhite, mBlue }, Enum.Material.SmoothPlastic, 9.2)
	ctx:chunks("R_MarshRow3", 123, 150, 20.0, 28.0, { mPink, mWhite, mPeach }, Enum.Material.SmoothPlastic, 9.0)
	-- Smooth 21.8-deg climb from top of Orange Jelly Ramp (X=118, Y=24) onto the Y = 28 Marshmallow Summit!
	ctx:rampR("R_MarshSummitClimb", 116, 126, 24.0, 28.0, mPink, Enum.Material.SmoothPlastic)
end

-- ==========================================================
-- MATCH MAP #4: STEAMPUNK BRASS SINK DRAIN & COPPER U-TRAP (ปากท่อซิงค์ทองเหลือง & อุโมงค์ท่อใต้อ่าง · 300 studs)
-- Concept D (Steampunk Brass & Copper Pipework):
--   Left Bank (-150..-36):   Riveted Iron/Brass Counter Tower + Walk-Through Cutaway Copper T-Joint Pipe Tunnel + 27.4° Copper Pipe & Wrench Ramp
--   Center Sump (-36..+36):  Cutaway Brass Sink Strainer & Twin U-Trap Soapy Sump Channels divided by a Flanged Red-Wheel Brass Valve Pedestal
--   Right Bank (+36..+150):  27.5° Copper Drain Pipe Ramp + Semicircular Cutaway Copper Pipe/Kettle Arch + Brass Boiler & Pressure-Gauge Fortress
-- ==========================================================
local function buildSteampunkSink(ctx: MatchCtx)
	local ironDark = Color3.fromRGB(48, 56, 62)
	local ironSlate = Color3.fromRGB(64, 74, 80)
	local verdigris = Color3.fromRGB(62, 114, 104)
	local copperBright = Color3.fromRGB(204, 120, 74)
	local copperMid = Color3.fromRGB(172, 96, 56)
	local copperDark = Color3.fromRGB(118, 64, 38)
	local brassBright = Color3.fromRGB(220, 178, 88)
	local brassMid = Color3.fromRGB(184, 144, 66)
	local brassDark = Color3.fromRGB(134, 100, 44)
	local valveRed = Color3.fromRGB(182, 46, 38)
	local gaugeCream = Color3.fromRGB(244, 236, 214)
	local amberGlow = Color3.fromRGB(255, 210, 112)

	-- Helper: stamp a crisp vintage brass pressure gauge strictly inside a solid host face!
	local function addPressureGauge(prefix: string, cx: number, cy: number, dia: number, needleDeg: number)
		if ctx.isPreview then
			return
		end
		ctx:decoDisc(prefix .. "_Rim", cx, cy, dia, brassBright, Enum.Material.Metal, 0.05)
		ctx:decoDisc(prefix .. "_Dial", cx, cy, dia * 0.76, gaugeCream, Enum.Material.SmoothPlastic, 0.09)
		ctx:decoBox(prefix .. "_Danger", cx + dia * 0.17, cy + dia * 0.12, dia * 0.24, dia * 0.08, -36, valveRed, Enum.Material.SmoothPlastic, 0.12)
		local rad = math.rad(needleDeg)
		local nLen = dia * 0.30
		ctx:decoBox(
			prefix .. "_Needle",
			cx + math.cos(rad) * (nLen * 0.36),
			cy + math.sin(rad) * (nLen * 0.36),
			nLen,
			math.max(0.45, dia * 0.07),
			needleDeg,
			Color3.fromRGB(36, 32, 28),
			Enum.Material.Metal,
			0.14
		)
		ctx:decoDisc(prefix .. "_Hub", cx, cy, dia * 0.15, brassDark, Enum.Material.Metal, 0.16)
	end

	-- Helper: stamp a recessed warm amber bulkhead indicator lamp strictly inside a solid host face!
	local function addBulkheadLamp(prefix: string, cx: number, cy: number, w: number, h: number)
		if ctx.isPreview then
			return
		end
		ctx:decoBox(prefix .. "_Bezel", cx, cy, w + 1.2, h + 1.1, 0, brassBright, Enum.Material.Metal, 0.05)
		ctx:decoBox(prefix .. "_Lens", cx, cy, w, h, 0, amberGlow, Enum.Material.Neon, 0.09)
	end

	-- ----------------------------------------------------------
	-- 1) LEFT BANK: RIVETED IRON/BRASS BULKHEAD, WALK-THROUGH COPPER T-JOINT PIPE TUNNEL
	--    & ANGLED COPPER PIPE / WRENCH RAMP (X = -150 .. -36)
	--    29 studs thick (Y = -25 .. +4) -> 2-3 big explosions dig straight through to the under-sink abyss!
	-- ----------------------------------------------------------
	ctx:chunks("L_SubBronze", -150, -36, -25.0, -15.0, { copperDark, brassDark, verdigris }, Enum.Material.CorrodedMetal, 14.25)
	ctx:chunks("L_MidIron", -150, -36, -15.0, -3.0, { ironDark, copperMid, ironSlate }, Enum.Material.Metal, 14.25, 0.14)
	ctx:chunks("L_TopDeck", -150, -36, -3.0, 4.0, { ironSlate, brassMid }, Enum.Material.Metal, 14.25, 0.20)

	addBulkheadLamp("L_DeckLamp", -54, 0.4, 4.4, 2.0)

	-- Landmark L1: Far-Left Riveted Dark-Iron & Brass Sink Counter Tower (-150 .. -126, Y = +4 .. +26.5)
	ctx:chunks("L_TowerBody", -150, -126, 4.0, 22.5, { ironDark, ironSlate }, Enum.Material.Metal, 12, 0.16)
	ctx:box("L_TowerBrassCap", -150, -124, 22.5, 26.5, brassBright, Enum.Material.Metal, 0.32)
	if not ctx.isPreview then
		ctx:decoBox("L_TowerSeamV", -138, 13.2, 1.1, 16.5, 0, ironSlate, Enum.Material.Metal, 0.05)
		ctx:decoBox("L_TowerSeamH", -138, 13.2, 21.0, 1.0, 0, ironSlate, Enum.Material.Metal, 0.05)
		for _, ry in { 6.5, 10.8, 15.6, 19.8 } do
			ctx:decoDisc("L_RivL_" .. math.floor(ry), -147.2, ry, 1.15, brassBright, Enum.Material.Metal, 0.08)
			ctx:decoDisc("L_RivR_" .. math.floor(ry), -128.8, ry, 1.15, brassBright, Enum.Material.Metal, 0.08)
		end
	end

	-- Landmark L2: Cutaway Horizontal Copper T-Joint Pipe Tunnel (-112 .. -74)
	-- Open courtyards at -126..-112 and -74..-62 let worms crawl straight through X = -112..-74 (Y = 6.8..18.8, 12 studs tall!)
	-- AND climb/jump onto the flanged T-branch summit (Y = 30.5)!
	ctx:chunks("L_TPipeBot", -112, -74, 4.0, 6.8, { copperMid, copperBright }, Enum.Material.Metal, 13, 0.24)
	ctx:box("L_TPipeCollarL", -113, -109, 18.8, 24.8, brassMid, Enum.Material.Metal, 0.28)
	ctx:chunks("L_TPipeTop", -109, -77, 18.8, 23.2, { copperBright, copperMid }, Enum.Material.Metal, 11, 0.28)
	ctx:box("L_TPipeCollarR", -77, -73, 18.8, 24.8, brassMid, Enum.Material.Metal, 0.28)
	-- Vertical T-Joint Riser & Wide Walkable Top Flange (-107 .. -79, Y = 23.2 .. 30.5)
	ctx:chunks("L_TRiserNeck", -103, -83, 23.2, 28.0, { copperMid, copperBright }, Enum.Material.Metal, 10, 0.26)
	ctx:chunks("L_TRiserFlange", -107, -79, 28.0, 30.5, { brassBright, copperBright }, Enum.Material.Metal, 14, 0.32)
	if not ctx.isPreview then
		--Segmented copper highlights & flange bolts so blasting one side only clears that side!
		for idx, hx in { -103, -93, -83 } do
			ctx:decoBox("L_TPipeHiTop_" .. idx, hx, 21.0, 9.0, 1.5, 0, copperBright, Enum.Material.Metal, 0.05)
			ctx:decoBox("L_TPipeHiBot_" .. idx, hx, 5.4, 9.5, 1.1, 0, copperDark, Enum.Material.Metal, 0.05)
		end
		for _, bx in { -103, -97, -93, -89, -83 } do
			ctx:decoDisc("L_TFlangeBolt_" .. bx, bx, 29.2, 1.25, brassDark, Enum.Material.Metal, 0.08)
		end
	end

	-- Landmark L3: Angled Copper Pipe & Brass Pipe-Wrench Ramp (-62 .. -36, gentle 27.4-deg walkable slope Y = 4.0 -> 17.5!)
	ctx:rampL("L_CopperPipeRamp", -62, -36, 4.0, 17.5, copperBright, Enum.Material.Metal, 0.26)
	if not ctx.isPreview then
		-- Heavy brass adjustable wrench detail strictly inside the upper-left solid ramp triangle!
		ctx:decoBox("L_WrenchHandle", -54.0, 8.8, 9.5, 1.4, -27.4, brassMid, Enum.Material.Metal, 0.09)
		ctx:decoBox("L_WrenchJaw", -58.6, 11.2, 3.0, 2.6, -27.4, brassBright, Enum.Material.Metal, 0.11)
	end

	-- ----------------------------------------------------------
	-- 2) CENTER SUMP: CUTAWAY BRASS SINK STRAINER, TWIN U-TRAP SOAPY WATER CHANNELS
	--    & RED-WHEEL BRASS VALVE PEDESTAL (X = -36 .. +36)
	--    Two localized U-Trap WaterZones: (-33..-9) and (+9..+33), surface Y = -2.5, floor Y = -15.5!
	-- ----------------------------------------------------------
	-- Heavy Brass U-Trap Sump Floor (-36 .. +36, Y = -25.5 .. -15.5)
	ctx:chunks("C_UTrapFoundation", -36, 36, -25.5, -19.5, { ironDark, brassDark }, Enum.Material.Metal, 12, 0.16)
	ctx:chunks("C_UTrapBrassFloor", -36, 36, -19.5, -15.5, { brassMid, brassBright }, Enum.Material.Metal, 12, 0.28)

	-- Left & Right Brass Sink Strainer Rim Walls (-36..-33 and +33..+36, zero overlap with counter bulkheads!)
	ctx:box("C_BasinRimL", -36, -33, -15.5, 6.2, brassBright, Enum.Material.Metal, 0.34)
	ctx:box("C_BasinRimR", 33, 36, -15.5, 6.2, brassBright, Enum.Material.Metal, 0.34)

	-- Submerged U-bend curved brass fillets inside the Left (-33..-9) and Right (+9..+33) sump channels (visible through emerald water!)
	ctx:rampL("C_UBendCurveLL", -33, -27, -15.5, -9.5, brassMid, Enum.Material.Metal, 0.24)
	ctx:rampR("C_UBendCurveLR", -15, -9, -15.5, -9.5, brassMid, Enum.Material.Metal, 0.24)
	ctx:rampL("C_UBendCurveRL", 9, 15, -15.5, -9.5, brassMid, Enum.Material.Metal, 0.24)
	ctx:rampR("C_UBendCurveRR", 27, 33, -15.5, -9.5, brassMid, Enum.Material.Metal, 0.24)

	-- Central Flanged Brass Strainer Column & Red Cast-Iron Valve Handwheel Perch (-9 .. +9, topped by -13.5..+13.5 wheel at Y = 17.8!)
	ctx:chunks("C_ValvePillar", -9, 9, -15.5, 4.5, { brassDark, brassMid }, Enum.Material.Metal, 9, 0.24)
	ctx:box("C_ValveFlange", -11.5, 11.5, 4.5, 7.6, brassBright, Enum.Material.Metal, 0.34)
	ctx:box("C_ValveStem", -5.2, 5.2, 7.6, 14.5, brassMid, Enum.Material.Metal, 0.28)
	ctx:box("C_ValveWheel", -13.5, 13.5, 14.5, 17.8, valveRed, Enum.Material.Metal, 0.20)
	if not ctx.isPreview then
		-- Crisp red handwheel grip notches, brass center nut & drain strainer slots strictly inside solid faces!
		for _, wx in { -10.5, -5.2, 5.2, 10.5 } do
			ctx:decoDisc("C_WheelGrip_" .. math.floor(wx), wx, 16.15, 2.2, Color3.fromRGB(132, 28, 24), Enum.Material.Metal, 0.06)
		end
		ctx:decoDisc("C_WheelCapNut", 0, 16.15, 2.6, brassBright, Enum.Material.Metal, 0.09)
		for _, sx in { -8.5, -4.2, 0, 4.2, 8.5 } do
			ctx:decoDisc("C_FlangeBolt_" .. math.floor(sx), sx, 6.05, 1.2, brassDark, Enum.Material.Metal, 0.06)
		end
		-- Under-center drain pipe continuation strictly inside C_UTrapFoundation (-7..+7, Y = -25..-16)
		ctx:decoBox("C_CenterDrainPipe", 0, -20.5, 9.5, 8.2, 0, copperDark, Enum.Material.Metal, 0.05)
	end

	-- ----------------------------------------------------------
	-- 3) RIGHT BANK: 27.5° COPPER DRAIN RAMP, SEMICIRCULAR CUTAWAY COPPER ARCH CHAMBER
	--    & BRASS BOILER / PRESSURE-GAUGE FORTRESS (X = +36 .. +150)
	-- ----------------------------------------------------------
	ctx:chunks("R_SubBronze", 36, 150, -25.0, -15.0, { brassDark, verdigris, copperDark }, Enum.Material.CorrodedMetal, 14.25)
	ctx:chunks("R_MidIron", 36, 150, -15.0, -3.0, { ironDark, copperMid, ironSlate }, Enum.Material.Metal, 14.25, 0.14)
	ctx:chunks("R_TopDeck", 36, 150, -3.0, 4.0, { brassMid, ironSlate }, Enum.Material.Metal, 14.25, 0.20)

	-- Landmark R1: Right Angled Copper Drain Pipe Ramp (+36 .. +64, gentle 27.5-deg walkable slope Y = 4.0 -> 18.6!)
	ctx:rampR("R_CopperPipeRamp", 36, 64, 4.0, 18.6, copperBright, Enum.Material.Metal, 0.26)

	-- Landmark R2: Cutaway Semicircular Hammered-Copper Pipe / Kettle Arch (+72 .. +114, open tunnel X = +81..+105, Y = 4..16!)
	ctx:arch("R_CopperArch", 93, 4.0, 42.0, 24.0, copperMid, Enum.Material.Metal)
	if not ctx.isPreview then
		-- Bolted brass base flange collars strictly inside the left (+72..+81) & right (+105..+114) arch legs!
		ctx:decoBox("R_ArchFootL", 76.5, 5.2, 8.6, 2.2, 0, brassBright, Enum.Material.Metal, 0.06)
		ctx:decoBox("R_ArchFootR", 109.5, 5.2, 8.6, 2.2, 0, brassBright, Enum.Material.Metal, 0.06)
		local segs = 9
		local midR = 16.5
		for i = 0, segs - 1 do
			local am = math.pi * ((i + 0.5) / segs)
			local chord = 2 * midR * math.sin(math.pi / (2 * segs)) + 0.35
			local rx = 93 + math.cos(am) * midR
			local ry = 4.0 + math.sin(am) * midR
			ctx:decoBox("R_ArchBand_" .. i, rx, ry, chord, 2.4, math.deg(am) - 90, copperBright, Enum.Material.Metal, 0.05)
			ctx:decoDisc("R_ArchRivet_" .. i, rx, ry, 1.35, brassBright, Enum.Material.Metal, 0.09)
		end
	end

	-- Landmark R3: Far-Right Brass Counter Pedestal, Domed Boiler Tank & Vintage Pressure Gauges (+116 .. +150)
	ctx:chunks("R_PedestalBody", 118, 150, 4.0, 21.0, { ironDark, copperMid }, Enum.Material.Metal, 16, 0.18)
	ctx:chunks("R_PedestalCap", 116, 150, 21.0, 24.5, { brassBright, brassMid }, Enum.Material.Metal, 17, 0.32)
	-- Cylindrical Brass Pressure Boiler set at +125..+147 (leaving a flat 9-stud firing step at +116..+125, Y = 24.5!)
	ctx:chunks("R_BoilerTank", 125, 147, 24.5, 34.2, { brassMid, brassBright }, Enum.Material.Metal, 11, 0.30)
	ctx:box("R_BoilerRim", 124, 148, 34.2, 36.5, brassBright, Enum.Material.Metal, 0.34)
	ctx:box("R_BoilerCrown", 129, 143, 36.5, 39.0, brassBright, Enum.Material.Metal, 0.34)
	if not ctx.isPreview then
		addBulkheadLamp("R_TowerLamp", 124.5, 17.2, 4.2, 2.0)
		addPressureGauge("R_GaugeLow", 138.0, 12.2, 8.6, 42)
		addPressureGauge("R_GaugeHigh", 136.0, 30.2, 6.8, 128)
		for _, bx in { 127, 132, 136, 140, 145 } do
			ctx:decoDisc("R_BoilerRiv_" .. bx, bx, 35.3, 1.15, brassDark, Enum.Material.Metal, 0.08)
		end
	end
end

local BUILDERS: { [string]: (MatchCtx) -> () } = {
	match_kitchen_feast = buildKitchenFeast,
	match_mossy_stump_trench = buildMossyStumpTrench,
	match_bakery_picnic = buildBakeryPicnic,
	match_steampunk_sink = buildSteampunkSink,
}

function MatchMapBuilders.has(mapId: string?): boolean
	return mapId ~= nil and BUILDERS[mapId] ~= nil
end

function MatchMapBuilders.build(parent: Instance, mapId: string, isPreview: boolean?): boolean
	local fn = BUILDERS[mapId]
	if not fn then
		return false
	end
	local ctx = createCtx(parent, isPreview == true)
	fn(ctx)
	return true
end

function MatchMapBuilders.populatePreviewBackdrop(model: Model, mapDef: any)
	local id = mapDef.id
	if id == "match_kitchen_feast" then
		local wall = Instance.new("Part")
		wall.Size = Vector3.new(620, 160, 4)
		wall.CFrame = CFrame.new(0, 68, -32)
		wall.Color = Color3.fromRGB(234, 230, 222)
		wall.Material = Enum.Material.SmoothPlastic
		wall.Anchored = true
		wall.Parent = model

		local cab = Instance.new("Part")
		cab.Size = Vector3.new(620, 100, 4)
		cab.CFrame = CFrame.new(0, -62, -32)
		cab.Color = Color3.fromRGB(78, 66, 56)
		cab.Material = Enum.Material.SmoothPlastic
		cab.Anchored = true
		cab.Parent = model

		local counter = Instance.new("Part")
		counter.Size = Vector3.new(620, 8, 5)
		counter.CFrame = CFrame.new(0, -8, -30)
		counter.Color = Color3.fromRGB(196, 162, 120)
		counter.Material = Enum.Material.Wood
		counter.Anchored = true
		counter.Parent = model

		local faucet = Instance.new("Part")
		faucet.Size = Vector3.new(8, 40, 4)
		faucet.CFrame = CFrame.new(98, 24, -28)
		faucet.Color = Color3.fromRGB(168, 176, 184)
		faucet.Material = Enum.Material.Metal
		faucet.Anchored = true
		faucet.Parent = model

		local spout = Instance.new("Part")
		spout.Size = Vector3.new(22, 7, 4)
		spout.CFrame = CFrame.new(90, 42, -28)
		spout.Color = Color3.fromRGB(168, 176, 184)
		spout.Material = Enum.Material.Metal
		spout.Anchored = true
		spout.Parent = model
	elseif id == "match_mossy_stump_trench" then
		-- Crisp post-rain blue sky, backyard boxwood hedge, wooden fence & blocky voxel clouds for UI Preview Card!
		local sky = Instance.new("Part")
		sky.Size = Vector3.new(640, 220, 4)
		sky.CFrame = CFrame.new(0, 74, -38)
		sky.Color = Color3.fromRGB(196, 226, 248)
		sky.Material = Enum.Material.SmoothPlastic
		sky.Anchored = true
		sky.Parent = model

		local lawn = Instance.new("Part")
		lawn.Size = Vector3.new(640, 66, 4)
		lawn.CFrame = CFrame.new(0, -34, -36)
		lawn.Color = Color3.fromRGB(122, 172, 92)
		lawn.Material = Enum.Material.Grass
		lawn.Anchored = true
		lawn.Parent = model

		local hedge = Instance.new("Part")
		hedge.Size = Vector3.new(280, 26, 5)
		hedge.CFrame = CFrame.new(-140, 8, -33)
		hedge.Color = Color3.fromRGB(86, 138, 68)
		hedge.Material = Enum.Material.LeafyGrass
		hedge.Anchored = true
		hedge.Parent = model

		local fence = Instance.new("Part")
		fence.Size = Vector3.new(300, 24, 4)
		fence.CFrame = CFrame.new(150, 7, -33)
		fence.Color = Color3.fromRGB(178, 152, 122)
		fence.Material = Enum.Material.WoodPlanks
		fence.Anchored = true
		fence.Parent = model

		for _, cl in { { -102, 54, 42 }, { 6, 62, 54 }, { 108, 52, 44 } } do
			local c1 = Instance.new("Part")
			c1.Size = Vector3.new(cl[3], 8, 4)
			c1.CFrame = CFrame.new(cl[1], cl[2], -30)
			c1.Color = Color3.fromRGB(248, 252, 255)
			c1.Material = Enum.Material.SmoothPlastic
			c1.Anchored = true
			c1.Parent = model

			local c2 = Instance.new("Part")
			c2.Size = Vector3.new(cl[3] * 0.56, 7, 4)
			c2.CFrame = CFrame.new(cl[1] - 3, cl[2] + 7, -30)
			c2.Color = Color3.fromRGB(248, 252, 255)
			c2.Material = Enum.Material.SmoothPlastic
			c2.Anchored = true
			c2.Parent = model
		end
	elseif id == "match_bakery_picnic" then
		-- Sunny Pastel Bakery Window, Cream Counter & Stepped Pink Clouds for 3D UI Preview Card!
		local sky = Instance.new("Part")
		sky.Size = Vector3.new(640, 220, 4)
		sky.CFrame = CFrame.new(0, 76, -38)
		sky.Color = Color3.fromRGB(214, 236, 250)
		sky.Material = Enum.Material.SmoothPlastic
		sky.Anchored = true
		sky.Parent = model

		local cab = Instance.new("Part")
		cab.Size = Vector3.new(640, 96, 4)
		cab.CFrame = CFrame.new(0, -56, -35)
		cab.Color = Color3.fromRGB(232, 222, 208)
		cab.Material = Enum.Material.SmoothPlastic
		cab.Anchored = true
		cab.Parent = model

		local counter = Instance.new("Part")
		counter.Size = Vector3.new(640, 8, 5)
		counter.CFrame = CFrame.new(0, -6, -33)
		counter.Color = Color3.fromRGB(238, 214, 182)
		counter.Material = Enum.Material.Wood
		counter.Anchored = true
		counter.Parent = model

		for _, wx in { -185, 185 } do
			local pillar = Instance.new("Part")
			pillar.Size = Vector3.new(90, 220, 5)
			pillar.CFrame = CFrame.new(wx, 76, -34)
			pillar.Color = Color3.fromRGB(244, 232, 216)
			pillar.Material = Enum.Material.SmoothPlastic
			pillar.Anchored = true
			pillar.Parent = model
		end

		for _, cl in { { -92, 58, 46 }, { 0, 46, 32 }, { 96, 56, 46 } } do
			local c1 = Instance.new("Part")
			c1.Size = Vector3.new(cl[3], 7, 4)
			c1.CFrame = CFrame.new(cl[1], cl[2], -30)
			c1.Color = Color3.fromRGB(252, 234, 238)
			c1.Material = Enum.Material.SmoothPlastic
			c1.Anchored = true
			c1.Parent = model

			local c2 = Instance.new("Part")
			c2.Size = Vector3.new(cl[3] * 0.54, 7, 4)
			c2.CFrame = CFrame.new(cl[1], cl[2] + 6.5, -30)
			c2.Color = Color3.fromRGB(252, 234, 238)
			c2.Material = Enum.Material.SmoothPlastic
			c2.Anchored = true
			c2.Parent = model
		end
	elseif id == "match_steampunk_sink" then
		-- Warm Brick & Cream-Tile Steampunk Kitchen Plumbing Backdrop for 3D UI Preview Card!
		local brick = Instance.new("Part")
		brick.Size = Vector3.new(640, 180, 4)
		brick.CFrame = CFrame.new(0, 114, -38)
		brick.Color = Color3.fromRGB(132, 84, 62)
		brick.Material = Enum.Material.Brick
		brick.Anchored = true
		brick.Parent = model

		local tiles = Instance.new("Part")
		tiles.Size = Vector3.new(640, 72, 4)
		tiles.CFrame = CFrame.new(0, 26, -36)
		tiles.Color = Color3.fromRGB(224, 210, 184)
		tiles.Material = Enum.Material.SmoothPlastic
		tiles.Anchored = true
		tiles.Parent = model

		local underCab = Instance.new("Part")
		underCab.Size = Vector3.new(640, 100, 4)
		underCab.CFrame = CFrame.new(0, -58, -36)
		underCab.Color = Color3.fromRGB(58, 42, 32)
		underCab.Material = Enum.Material.Wood
		underCab.Anchored = true
		underCab.Parent = model

		local sinkApron = Instance.new("Part")
		sinkApron.Size = Vector3.new(108, 28, 6)
		sinkApron.CFrame = CFrame.new(0, 10, -31)
		sinkApron.Color = Color3.fromRGB(236, 232, 222)
		sinkApron.Material = Enum.Material.SmoothPlastic
		sinkApron.Anchored = true
		sinkApron.Parent = model

		local faucet = Instance.new("Part")
		faucet.Size = Vector3.new(7, 34, 5)
		faucet.CFrame = CFrame.new(0, 38, -31)
		faucet.Color = Color3.fromRGB(204, 162, 78)
		faucet.Material = Enum.Material.Metal
		faucet.Anchored = true
		faucet.Parent = model
	end
end

return MatchMapBuilders
