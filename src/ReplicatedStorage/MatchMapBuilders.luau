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

-- ==========================================================
-- MATCH MAP #5: TWIN HIGH LEGO CITADELS & DEEP DIG CANYON (หุบเขาสองปราสาทตัวต่อเลโก้ · 300 studs, Dig-Only Enclosed Vertical Arena!)
-- Concept B2 (Lego Brick High-Elevation Twin Mountains):
--   Zero Drop Zones / Sealed Borders: Outer left (-156..-150) & right (+150..+156) uncarvable tray walls + high castle keeps prevent side ring-outs!
--   Continuous 3-Strata Carvable Floor (Y = -22..+2): 24 studs thick in the central U-canyon -> ONLY digging through the floor drops rivals into the void!
--   Left High Mountain (-150..-46, up to Y = +71.5):  26.6° Red Lego Roof-Tile Ramps + Semicircular Stone Cave Arch Tunnel + Twin-Tower Blue Lego Citadel!
--   Deep Central Canyon (-46..+46, Floor Y = +2.0):   Thin green/tan dig zones flanking a Yellow-and-Red Clockwork Technic Gear Bunker!
--   Right High Mountain (+46..+150, up to Y = +71.5): 26.6° Yellow Lego Roof-Tile Ramps + Hollow Brown Wooden-Barrel Tunnel + Twin-Tower Red Lego Citadel!
-- ==========================================================
local function buildLegoTwinCitadels(ctx: MatchCtx)
	local darkStone = Color3.fromRGB(96, 102, 110)
	local medStone = Color3.fromRGB(146, 152, 160)
	local paleStone = Color3.fromRGB(184, 190, 198)
	local shadowVoid = Color3.fromRGB(28, 30, 36)
	local tanBrick = Color3.fromRGB(214, 188, 138)
	local darkTan = Color3.fromRGB(178, 150, 104)
	local legoGreen = Color3.fromRGB(48, 168, 68)
	local darkGreen = Color3.fromRGB(36, 138, 54)
	local blueMain = Color3.fromRGB(30, 98, 198)
	local blueDark = Color3.fromRGB(22, 74, 156)
	local redMain = Color3.fromRGB(210, 38, 32)
	local redDark = Color3.fromRGB(166, 26, 22)
	local yellowMain = Color3.fromRGB(246, 200, 32)
	local yellowGold = Color3.fromRGB(224, 174, 22)
	local barrelBrown = Color3.fromRGB(124, 68, 38)
	local barrelDark = Color3.fromRGB(88, 46, 26)
	local barrelHoop = Color3.fromRGB(58, 36, 24)

	-- Helper: carve a true semicircular tunnel mouth out of a flat-topped rectangular Lego cliff block!
	-- Gives a 100% flat horizontal studded roof above the tunnel (zero spandrel air-gaps under upper slopes!)
	local function buildFlatTopTunnelBlock(name: string, x0: number, x1: number, y0: number, y1: number, holeCx: number, holeDia: number, color: Color3)
		local rIn = holeDia * 0.5
		if ctx.isPreview then
			ctx:box(name .. "_L", x0, holeCx - rIn, y0, y1, color, Enum.Material.Plastic, 0.05)
			ctx:box(name .. "_R", holeCx + rIn, x1, y0, y1, color, Enum.Material.Plastic, 0.05)
			ctx:box(name .. "_Top", holeCx - rIn, holeCx + rIn, y0 + rIn, y1, color, Enum.Material.Plastic, 0.05)
			return
		end

		local block = Instance.new("Part")
		block.Size = Vector3.new(x1 - x0, y1 - y0, D)
		block.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z)
		stampSolid(block, name, color, Enum.Material.Plastic, false, 0.05)

		local cutCyl = Instance.new("Part")
		cutCyl.Shape = Enum.PartType.Cylinder
		cutCyl.Size = Vector3.new(D + 4, holeDia, holeDia)
		cutCyl.CFrame = CFrame.new(holeCx, y0, Z) * CFrame.Angles(0, math.rad(90), 0)
		cutCyl.Color = color
		cutCyl.Material = Enum.Material.Plastic
		cutCyl.Anchored = true

		local ok, res = pcall(function()
			return GeometryService:SubtractAsync(block, { cutCyl }, {
				CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
				RenderFidelity = Enum.RenderFidelity.Automatic,
				SplitApart = true,
			})
		end)
		cutCyl:Destroy()
		if ok and res and #res > 0 then
			block:Destroy()
			for idx, piece in res do
				stampSolid(piece, name .. "_" .. idx, color, Enum.Material.Plastic, false, 0.05)
				piece.UsePartColor = true
				piece.Parent = ctx.parent
			end
		else
			block:Destroy()
			ctx:box(name .. "_L", x0, holeCx - rIn, y0, y1, color, Enum.Material.Plastic, 0.05)
			ctx:box(name .. "_R", holeCx + rIn, x1, y0, y1, color, Enum.Material.Plastic, 0.05)
			ctx:box(name .. "_Top", holeCx - rIn, holeCx + rIn, y0 + rIn, y1, color, Enum.Material.Plastic, 0.05)
		end
	end

	-- Helper: build staggered horizontal Lego brick courses so tall mountain cliffs read unmistakably as stacked Lego bricks!
	local function buildLegoBrickCourses(prefix: string, x0: number, x1: number, y0: number, y1: number, courseH: number, brickW: number, palette: { Color3 })
		local y = y0
		local row = 1
		while y < y1 - 0.05 do
			local ny = math.min(y1, y + courseH)
			local stag = (row % 2 == 0)
			local c1 = palette[((row - 1) % #palette) + 1]
			local c2 = palette[(row % #palette) + 1]
			if stag and not ctx.isPreview and (x1 - x0) > brickW * 1.2 then
				local halfW = brickW * 0.5
				ctx:box(prefix .. "_R" .. row .. "_Lead", x0, x0 + halfW, y, ny, c2, Enum.Material.Plastic, 0.04)
				ctx:chunks(prefix .. "_R" .. row, x0 + halfW, x1, y, ny, { c1, c2 }, Enum.Material.Plastic, brickW, 0.04)
			else
				ctx:chunks(prefix .. "_R" .. row, x0, x1, y, ny, { c1, c2 }, Enum.Material.Plastic, brickW, 0.04)
			end
			y = ny
			row += 1
		end
	end

	-- Helper: stamp a crisp recessed Lego medieval arched arrow-slit window strictly inside a solid castle tower face!
	local function addCastleArrowSlit(prefix: string, cx: number, cy: number, w: number, h: number, trimCol: Color3)
		if ctx.isPreview then
			return
		end
		ctx:decoBox(prefix .. "_Frame", cx, cy, w + 1.5, h + 1.4, 0, trimCol, Enum.Material.Plastic, 0.04)
		ctx:decoBox(prefix .. "_Slit", cx, cy - 0.35, w, h - 0.7, 0, shadowVoid, Enum.Material.SmoothPlastic, 0.08)
		ctx:decoDisc(prefix .. "_Arch", cx, cy + (h * 0.5 - 0.7), w, shadowVoid, Enum.Material.SmoothPlastic, 0.08)
	end

	-- Helper: stamp an interlocking 8-tooth Lego Technic Gear Wheel strictly inside the central bunker front face!
	local function addTechnicGear(prefix: string, cx: number, cy: number, dia: number, col: Color3, hubCol: Color3, rotOffset: number)
		if ctx.isPreview then
			ctx:decoDisc(prefix .. "_Simple", cx, cy, dia, col, Enum.Material.Plastic, 0.06)
			return
		end
		for i = 0, 3 do
			ctx:decoBox(prefix .. "_Tooth_" .. i, cx, cy, dia + 1.5, dia * 0.24, rotOffset + i * 45, col, Enum.Material.Plastic, 0.05)
		end
		ctx:decoDisc(prefix .. "_Rim", cx, cy, dia, col, Enum.Material.Plastic, 0.07)
		ctx:decoDisc(prefix .. "_Recess", cx, cy, dia * 0.58, hubCol, Enum.Material.Plastic, 0.09)
		ctx:decoBox(prefix .. "_AxleH", cx, cy, dia * 0.36, 0.85, rotOffset, shadowVoid, Enum.Material.SmoothPlastic, 0.12)
		ctx:decoBox(prefix .. "_AxleV", cx, cy, 0.85, dia * 0.36, rotOffset, shadowVoid, Enum.Material.SmoothPlastic, 0.12)
	end

	-- ----------------------------------------------------------
	-- 0) ENCLOSED OUTER LEGO TRAY BORDER WALLS (X = -156..-150 & +150..+156, Y = -22..+74)
	--    Marked Uncarvable=true so grenades bounce off cleanly and players can NEVER be knocked out the sides!
	-- ----------------------------------------------------------
	local leftGuard = ctx:box("L_TrayRimGuard", -156, -150, -22.0, 74.0, darkStone, Enum.Material.Plastic, 0.06)
	local rightGuard = ctx:box("R_TrayRimGuard", 150, 156, -22.0, 74.0, darkStone, Enum.Material.Plastic, 0.06)
	if not ctx.isPreview then
		leftGuard:SetAttribute("Uncarvable", true)
		rightGuard:SetAttribute("Uncarvable", true)
	end

	-- ----------------------------------------------------------
	-- 1) CONTINUOUS 3-STRATA LEGO BRICK FLOOR SLAB (X = -150 .. +150, Y = -22.0 .. +2.0)
	--    Color-coded 3 brick layers so players visually read how many shots remain to punch through into the void!
	-- ----------------------------------------------------------
	-- Layer 1 (Bottom Stone Foundation: Y = -22.0 .. -14.0)
	ctx:chunks("L_Found1", -150, -46, -22.0, -14.0, { darkStone, medStone }, Enum.Material.Plastic, 14.85, 0.04)
	ctx:chunks("C_Found1", -46, 46, -22.0, -14.0, { darkStone, medStone }, Enum.Material.Plastic, 13.14, 0.04)
	ctx:chunks("R_Found1", 46, 150, -22.0, -14.0, { medStone, darkStone }, Enum.Material.Plastic, 14.85, 0.04)

	-- Layer 2 (Middle Earth/Tan & Stone Strata: Y = -14.0 .. -5.0)
	ctx:chunks("L_Found2", -150, -46, -14.0, -5.0, { medStone, darkStone }, Enum.Material.Plastic, 13.0, 0.04)
	ctx:chunks("C_Found2", -46, 46, -14.0, -5.0, { darkTan, tanBrick }, Enum.Material.Plastic, 13.14, 0.04)
	ctx:chunks("R_Found2", 46, 150, -14.0, -5.0, { darkStone, medStone }, Enum.Material.Plastic, 13.0, 0.04)

	-- Layer 3 (Top Canyon Studded Plates & Mountain Sub-Base: Y = -5.0 .. +2.0)
	ctx:chunks("L_Found3", -150, -46, -5.0, 2.0, { darkStone, legoGreen }, Enum.Material.Plastic, 14.85, 0.05)
	ctx:chunks("C_DigSubL", -46, -20, -5.0, -1.0, { tanBrick, darkTan }, Enum.Material.Plastic, 13.0, 0.05)
	ctx:chunks("C_DigPlateL", -46, -20, -1.0, 2.0, { legoGreen, tanBrick }, Enum.Material.Plastic, 13.0, 0.06)
	ctx:chunks("C_PadSub", -20, 20, -5.0, -1.0, { darkTan, tanBrick }, Enum.Material.Plastic, 13.33, 0.05)
	ctx:chunks("C_PadPlate", -20, 20, -1.0, 2.0, { tanBrick, legoGreen, tanBrick }, Enum.Material.Plastic, 13.33, 0.06)
	ctx:chunks("C_DigSubR", 20, 46, -5.0, -1.0, { darkTan, tanBrick }, Enum.Material.Plastic, 13.0, 0.05)
	ctx:chunks("C_DigPlateR", 20, 46, -1.0, 2.0, { tanBrick, legoGreen }, Enum.Material.Plastic, 13.0, 0.06)
	ctx:chunks("R_Found3", 46, 150, -5.0, 2.0, { legoGreen, darkStone }, Enum.Material.Plastic, 14.85, 0.05)

	-- ----------------------------------------------------------
	-- 2) LEFT HIGH MOUNTAIN & BLUE LEGO CASTLE CITADEL (X = -150 .. -46, Y = +2.0 .. +71.5)
	--    A) 26.6° Lower Red Lego Roof-Tile Slope (-78..-46, Y = +2 -> +18) onto flat Green Terrace (-108..-72, Y = +18)
	--    B) Flat-Topped Grey Stone Cave Tunnel Block (-108..-82, Y = +18..+30.5) + Green Studded Roof (Y = +30.5..+33.0)
	--    C) 26.6° Upper Red Lego Roof-Tile Slope (-112..-90, Y = +33 -> +44) — 100% flush on the Y = +33 roof!
	--    D) Twin-Tower Blue & Grey Lego Citadel (-150..-111, roofs at Y = +57 and Y = +68!)
	-- ----------------------------------------------------------
	-- Lower Mountain Courses (Y = +2.0 .. +18.0)
	buildLegoBrickCourses("L_CliffLow", -150, -108, 2.0, 18.0, 5.33, 14.0, { medStone, darkStone })
	buildLegoBrickCourses("L_CaveSub", -108, -78, 2.0, 15.4, 6.7, 15.0, { darkStone, medStone })
	ctx:chunks("L_CaveTerraceGrass", -108, -78, 15.4, 18.0, { legoGreen, darkGreen }, Enum.Material.Plastic, 15.0, 0.06)
	ctx:rampL("L_LowerRedSlope", -78, -46, 2.0, 18.0, redMain, Enum.Material.Plastic, 0.08)

	-- Mid-to-Upper Mountain Cliff & Flat-Topped Stone Cave Tunnel (Y = +18.0 .. +44.0)
	buildLegoBrickCourses("L_CliffHigh", -150, -112, 18.0, 41.2, 5.8, 12.66, { medStone, darkStone, paleStone })
	ctx:chunks("L_SummitGrass", -150, -112, 41.2, 44.0, { legoGreen, darkGreen }, Enum.Material.Plastic, 12.66, 0.06)
	ctx:box("L_CaveBackPillar", -112, -108, 18.0, 33.0, darkStone, Enum.Material.Plastic, 0.04)
	-- Stone Cave Block (-108..-82, Y = 18.0..30.6) with 15-stud semicircular cave mouth at cx = -95 + flat studded grass roof (Y = 30.6..33.0)!
	buildFlatTopTunnelBlock("L_StoneCaveBlock", -108, -82, 18.0, 30.6, -95, 15.0, paleStone)
	ctx:chunks("L_CaveRoofGrass", -108, -82, 30.6, 33.0, { legoGreen, darkGreen }, Enum.Material.Plastic, 13.0, 0.06)
	-- Upper Red Slope sits 100% flush across Y = 33.0 (-112..-90, zero air gap!)
	ctx:rampL("L_UpperRedSlope", -112, -90, 33.0, 44.0, redMain, Enum.Material.Plastic, 0.08)

	-- Upper Blue Gatehouse Turret (-127..-111, walkable roof Y = +57.0)
	buildLegoBrickCourses("L_GateBody", -126, -112, 44.0, 54.4, 5.2, 7.0, { blueMain, paleStone })
	ctx:box("L_GateDeck", -127, -111, 54.4, 57.0, paleStone, Enum.Material.Plastic, 0.06)
	ctx:box("L_GateMerlonL", -127, -123.5, 57.0, 59.4, blueMain, Enum.Material.Plastic, 0.06)
	ctx:box("L_GateMerlonR", -114.5, -111, 57.0, 59.4, blueMain, Enum.Material.Plastic, 0.06)

	-- Towering Far-Left Blue Main Keep (-150..-128, walkable sniper crown Y = +68.0!)
	buildLegoBrickCourses("L_KeepBody", -150, -129, 44.0, 65.0, 5.25, 10.5, { blueMain, paleStone, blueDark })
	ctx:chunks("L_KeepDeck", -150, -128, 65.0, 68.0, { paleStone, blueMain }, Enum.Material.Plastic, 11.0, 0.06)
	ctx:box("L_KeepMerlonL", -150, -145.5, 68.0, 71.5, blueMain, Enum.Material.Plastic, 0.06)
	ctx:box("L_KeepMerlonR", -132.5, -128, 68.0, 71.5, blueMain, Enum.Material.Plastic, 0.06)

	if not ctx.isPreview then
		addCastleArrowSlit("L_KeepWinTop", -139.5, 60.0, 2.8, 5.2, paleStone)
		addCastleArrowSlit("L_KeepWinBot", -139.5, 49.4, 3.0, 5.4, paleStone)
		addCastleArrowSlit("L_GateWin", -119.0, 49.2, 3.2, 5.6, paleStone)
		-- Masonry keystone ring around the semicircular Stone Cave opening!
		for i = 0, 6 do
			local am = math.pi * ((i + 0.5) / 7)
			ctx:decoBox("L_CaveKey_" .. i, -95 + math.cos(am) * 8.8, 18.0 + math.sin(am) * 8.8, 3.2, 2.0, math.deg(am) - 90, if i % 2 == 0 then medStone else paleStone, Enum.Material.Plastic, 0.05)
		end
		for idx, gp in { { -86, 11.2, 11.0 }, { -122, 26.5, 10.5 }, { -134, 35.5, 11.0 } } do
			ctx:decoBox("L_CliffMossBrick_" .. idx, gp[1], gp[2], gp[3], 2.4, 0, legoGreen, Enum.Material.Plastic, 0.04)
		end
	end

	-- ----------------------------------------------------------
	-- 3) DEEP CENTRAL CANYON: YELLOW & RED CLOCKWORK TECHNIC GEAR BUNKER (X = -20 .. +20, Y = +2.0 .. +18.6)
	--    Flanked by thin 24-stud dig-through trenches (-46..-20 and +20..+46)!
	-- ----------------------------------------------------------
	ctx:chunks("C_BunkBase", -20, 20, 2.0, 4.4, { redMain, redDark }, Enum.Material.Plastic, 13.33, 0.08)
	ctx:chunks("C_BunkBody", -19, 19, 4.4, 13.6, { yellowMain, yellowGold }, Enum.Material.Plastic, 12.66, 0.08)
	ctx:chunks("C_BunkRoof", -20, 20, 13.6, 16.0, { redMain, yellowMain, redMain }, Enum.Material.Plastic, 13.33, 0.08)
	ctx:box("C_TurretL", -15, -7, 16.0, 18.6, yellowMain, Enum.Material.Plastic, 0.08)
	ctx:box("C_TurretR", 7, 15, 16.0, 18.6, yellowMain, Enum.Material.Plastic, 0.08)

	if not ctx.isPreview then
		for _, px in { -16.5, -10.5, 10.5, 16.5 } do
			ctx:decoBox("C_BunkPillar_" .. math.floor(px), px, 9.0, 2.1, 9.0, 0, redMain, Enum.Material.Plastic, 0.04)
		end
		addTechnicGear("C_GearTan", -4.6, 9.0, 6.4, tanBrick, darkTan, 0)
		addTechnicGear("C_GearRed", 3.8, 9.0, 7.0, redMain, redDark, 22.5)
		ctx:decoBox("C_TurretCapL", -11, 17.3, 5.2, 1.1, 0, redMain, Enum.Material.Plastic, 0.05)
		ctx:decoBox("C_TurretCapR", 11, 17.3, 5.2, 1.1, 0, redMain, Enum.Material.Plastic, 0.05)
	end

	-- ----------------------------------------------------------
	-- 4) RIGHT HIGH MOUNTAIN & RED LEGO CASTLE CITADEL (X = +46 .. +150, Y = +2.0 .. +71.5)
	--    A) 26.6° Lower Yellow Lego Roof-Tile Slope (+46..+78, Y = +2 -> +18) onto Tan/Green Terrace (+78..+108, Y = +18)
	--    B) Flat-Topped Reddish-Brown Lego Wooden-Barrel Tunnel Block (+82..+108, Y = +18..+33.0, open 15-stud barrel!)
	--    C) 26.6° Upper Yellow Lego Roof-Tile Slope (+90..+112, Y = +33 -> +44) — 100% flush on Y = +33!
	--    D) Twin-Tower Red & Grey Lego Citadel (+111..+150, roofs at Y = +57 and Y = +68!)
	-- ----------------------------------------------------------
	-- Lower Mountain Courses (Y = +2.0 .. +18.0)
	ctx:rampR("R_LowerYelSlope", 46, 78, 2.0, 18.0, yellowMain, Enum.Material.Plastic, 0.08)
	buildLegoBrickCourses("R_BarrelSub", 78, 108, 2.0, 15.4, 6.7, 15.0, { darkTan, medStone })
	ctx:chunks("R_BarrelTerraceTop", 78, 108, 15.4, 18.0, { tanBrick, legoGreen }, Enum.Material.Plastic, 15.0, 0.06)
	buildLegoBrickCourses("R_CliffLow", 108, 150, 2.0, 18.0, 5.33, 14.0, { darkStone, medStone })

	-- Mid-to-Upper Mountain Cliff & Flat-Topped Hollow Wooden-Barrel Tunnel (Y = +18.0 .. +44.0)
	buildFlatTopTunnelBlock("R_BrownBarrelBlock", 82, 108, 18.0, 30.6, 95, 15.0, barrelBrown)
	ctx:chunks("R_BarrelRoofTan", 82, 108, 30.6, 33.0, { tanBrick, legoGreen }, Enum.Material.Plastic, 13.0, 0.06)
	ctx:box("R_CaveBackPillar", 108, 112, 18.0, 33.0, darkTan, Enum.Material.Plastic, 0.04)
	buildLegoBrickCourses("R_CliffHigh", 112, 150, 18.0, 41.2, 5.8, 12.66, { darkStone, medStone, paleStone })
	ctx:chunks("R_SummitGrass", 112, 150, 41.2, 44.0, { legoGreen, darkGreen }, Enum.Material.Plastic, 12.66, 0.06)
	ctx:rampR("R_UpperYelSlope", 90, 112, 33.0, 44.0, yellowMain, Enum.Material.Plastic, 0.08)

	-- Upper Red Gatehouse Turret (+111..+127, walkable roof Y = +57.0)
	buildLegoBrickCourses("R_GateBody", 112, 126, 44.0, 54.4, 5.2, 7.0, { redMain, paleStone })
	ctx:box("R_GateDeck", 111, 127, 54.4, 57.0, paleStone, Enum.Material.Plastic, 0.06)
	ctx:box("R_GateMerlonL", 111, 114.5, 57.0, 59.4, redMain, Enum.Material.Plastic, 0.06)
	ctx:box("R_GateMerlonR", 123.5, 127, 57.0, 59.4, redMain, Enum.Material.Plastic, 0.06)

	-- Towering Far-Right Red Main Keep (+128..+150, walkable sniper crown Y = +68.0!)
	buildLegoBrickCourses("R_KeepBody", 129, 150, 44.0, 65.0, 5.25, 10.5, { redMain, paleStone, redDark })
	ctx:chunks("R_KeepDeck", 128, 150, 65.0, 68.0, { redMain, paleStone }, Enum.Material.Plastic, 11.0, 0.06)
	ctx:box("R_KeepMerlonL", 128, 132.5, 68.0, 71.5, redMain, Enum.Material.Plastic, 0.06)
	ctx:box("R_KeepMerlonR", 145.5, 150, 68.0, 71.5, redMain, Enum.Material.Plastic, 0.06)

	if not ctx.isPreview then
		addCastleArrowSlit("R_KeepWinTop", 139.5, 60.0, 2.8, 5.2, paleStone)
		addCastleArrowSlit("R_KeepWinBot", 139.5, 49.4, 3.0, 5.4, paleStone)
		addCastleArrowSlit("R_GateWin", 119.0, 49.2, 3.2, 5.6, paleStone)
		-- Curved iron barrel hoop bands & wooden stave seams strictly inside the Brown Barrel face!
		for i = 0, 6 do
			local am = math.pi * ((i + 0.5) / 7)
			local rx = 95 + math.cos(am) * 9.0
			local ry = 18.0 + math.sin(am) * 9.0
			ctx:decoBox("R_BarrelHoop_" .. i, rx, ry, 3.5, 1.3, math.deg(am) - 90, barrelHoop, Enum.Material.Metal, 0.06)
		end
		ctx:decoBox("R_BarrelBandL", 85.2, 24.2, 5.6, 1.2, 0, barrelDark, Enum.Material.Wood, 0.05)
		ctx:decoBox("R_BarrelBandR", 104.8, 24.2, 5.6, 1.2, 0, barrelDark, Enum.Material.Wood, 0.05)
		for idx, gp in { { 86, 11.2, 11.0, tanBrick }, { 122, 26.5, 10.5, tanBrick }, { 134, 35.5, 11.0, legoGreen } } do
			ctx:decoBox("R_CliffTrimBrick_" .. idx, gp[1], gp[2], gp[3], 2.4, 0, gp[4], Enum.Material.Plastic, 0.04)
		end
	end
end

-- ==========================================================
-- M6. GLASS ANT-FARM TERRARIUM & CENTRAL AQUARIUM MOAT (Concept A · Realistic PBR · 300 studs)
-- Enclosed Oak-and-Brass Terrarium Frame (X = -150..+150) + High Twin Stratified Sand-Art Anthills
-- (Left Volcano Crater Y=63.5 + 2-Tier Brood/Queen Chambers; Right Twin-Chimney Peaks Y=65.0 +
-- Hollowed Cork-Bark Tunnel + Acorn Granary Vault) separated by a 70-stud wide open water moat
-- (X = -35..+35, ZERO bridges — impossible to walk/jump across, requires traversal gadgets!).
-- ==========================================================
local function buildAntFarmTerrarium(ctx: MatchCtx)
	local oakFrame = Color3.fromRGB(118, 78, 46)
	local oakDark = Color3.fromRGB(84, 54, 32)
	local brassTrim = Color3.fromRGB(198, 162, 78)
	local brassRivet = Color3.fromRGB(224, 190, 104)

	-- 5-Layer Stratified Ant-Farm Sand Palette (matching Concept A's warm sand-art cross-section!)
	local darkHumus = Color3.fromRGB(88, 58, 38)
	local deepEarth = Color3.fromRGB(106, 72, 48)
	local warmUmber = Color3.fromRGB(144, 98, 66)
	local terracottaRed = Color3.fromRGB(182, 86, 58)
	local terracottaDeep = Color3.fromRGB(158, 72, 48)
	local ochreGold = Color3.fromRGB(198, 138, 84)
	local ochreTan = Color3.fromRGB(210, 160, 108)
	local paleDuneSand = Color3.fromRGB(226, 194, 148)
	local creamSand = Color3.fromRGB(238, 210, 168)
	local aquariumSand = Color3.fromRGB(216, 202, 170)
	local caveShadow = Color3.fromRGB(54, 36, 24)

	-- River-pebble retaining wall & cork-bark tunnel colors
	local pebbleSlate = Color3.fromRGB(122, 124, 120)
	local pebbleLight = Color3.fromRGB(158, 154, 144)
	local pebbleWarm = Color3.fromRGB(144, 128, 110)
	local pebbleDark = Color3.fromRGB(92, 94, 92)
	local corkBark = Color3.fromRGB(112, 80, 54)
	local corkDark = Color3.fromRGB(74, 50, 34)
	local corkLight = Color3.fromRGB(146, 110, 78)

	-- Helper: carve a flat-topped semicircular walk-in tunnel block (zero spandrel gaps under upper slopes!)
	local function buildFlatTopTunnel(name: string, x0: number, x1: number, y0: number, y1: number, holeCx: number, holeDia: number, color: Color3, mat: Enum.Material)
		local rIn = holeDia * 0.5
		if ctx.isPreview then
			ctx:box(name .. "_L", x0, holeCx - rIn, y0, y1, color, mat)
			ctx:box(name .. "_R", holeCx + rIn, x1, y0, y1, color, mat)
			ctx:box(name .. "_Top", holeCx - rIn, holeCx + rIn, y0 + rIn, y1, color, mat)
			return
		end

		local block = Instance.new("Part")
		block.Size = Vector3.new(x1 - x0, y1 - y0, D)
		block.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z)
		stampSolid(block, name, color, mat, false)

		local cutCyl = Instance.new("Part")
		cutCyl.Shape = Enum.PartType.Cylinder
		cutCyl.Size = Vector3.new(D + 4, holeDia, holeDia)
		cutCyl.CFrame = CFrame.new(holeCx, y0, Z) * CFrame.Angles(0, math.rad(90), 0)
		cutCyl.Color = color
		cutCyl.Material = mat
		cutCyl.Anchored = true

		local ok, res = pcall(function()
			return GeometryService:SubtractAsync(block, { cutCyl }, {
				CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
				RenderFidelity = Enum.RenderFidelity.Automatic,
				SplitApart = true,
			})
		end)
		cutCyl:Destroy()
		if ok and res and #res > 0 then
			block:Destroy()
			for idx, piece in res do
				stampSolid(piece, name .. "_" .. idx, color, mat, false)
				piece.UsePartColor = true
				piece.Parent = ctx.parent
			end
		else
			block:Destroy()
			ctx:box(name .. "_L", x0, holeCx - rIn, y0, y1, color, mat)
			ctx:box(name .. "_R", holeCx + rIn, x1, y0, y1, color, mat)
			ctx:box(name .. "_Top", holeCx - rIn, holeCx + rIn, y0 + rIn, y1, color, mat)
		end
	end

	-- Helper: carve a real hollow capsule-oval subterranean ant chamber across a horizontal soil stratum!
	local function buildCarvedStratum(name: string, x0: number, x1: number, y0: number, y1: number, holeCx: number, holeCy: number, spanW: number, holeH: number, color: Color3, mat: Enum.Material)
		local r = holeH * 0.5
		local halfMid = math.max(0.5, (spanW - holeH) * 0.5)
		if ctx.isPreview then
			if y1 <= holeCy - r + 0.2 or y0 >= holeCy + r - 0.2 then
				ctx:box(name, x0, x1, y0, y1, color, mat)
			else
				ctx:box(name .. "_L", x0, holeCx - halfMid - r * 0.85, y0, y1, color, mat)
				ctx:box(name .. "_R", holeCx + halfMid + r * 0.85, x1, y0, y1, color, mat)
			end
			return
		end

		local block = Instance.new("Part")
		block.Size = Vector3.new(x1 - x0, y1 - y0, D)
		block.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z)
		stampSolid(block, name, color, mat, false)

		local cutL = Instance.new("Part")
		cutL.Shape = Enum.PartType.Cylinder
		cutL.Size = Vector3.new(D + 4, holeH, holeH)
		cutL.CFrame = CFrame.new(holeCx - halfMid, holeCy, Z) * CFrame.Angles(0, math.rad(90), 0)
		cutL.Anchored = true

		local cutR = Instance.new("Part")
		cutR.Shape = Enum.PartType.Cylinder
		cutR.Size = Vector3.new(D + 4, holeH, holeH)
		cutR.CFrame = CFrame.new(holeCx + halfMid, holeCy, Z) * CFrame.Angles(0, math.rad(90), 0)
		cutR.Anchored = true

		local cutM = Instance.new("Part")
		cutM.Size = Vector3.new(halfMid * 2, holeH, D + 4)
		cutM.CFrame = CFrame.new(holeCx, holeCy, Z)
		cutM.Anchored = true

		local ok, res = pcall(function()
			return GeometryService:SubtractAsync(block, { cutL, cutR, cutM }, {
				CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
				RenderFidelity = Enum.RenderFidelity.Automatic,
				SplitApart = true,
			})
		end)
		cutL:Destroy()
		cutR:Destroy()
		cutM:Destroy()
		if ok and res and #res > 0 then
			block:Destroy()
			for idx, piece in res do
				stampSolid(piece, name .. "_" .. idx, color, mat, false)
				piece.UsePartColor = true
				piece.Parent = ctx.parent
			end
		else
			block:Destroy()
			ctx:box(name .. "_L", x0, holeCx - halfMid - r, y0, y1, color, mat)
			ctx:box(name .. "_R", holeCx + halfMid + r, x1, y0, y1, color, mat)
		end
	end

	-- Helper: recessed back-wall liner at Z = -4.55 inside underground chambers (gives shadowed cave depth, auto-cleared by blasts!)
	local function addCaveBackLiner(name: string, cx: number, cy: number, w: number, h: number, col: Color3)
		if ctx.isPreview then
			return
		end
		local p = Instance.new("Part")
		p.Size = Vector3.new(w, h, 0.45)
		p.CFrame = CFrame.new(cx, cy, Z - D * 0.5 + 0.35)
		stampDeco(p, name, col, Enum.Material.Sandstone, 0)
		p.Parent = ctx.parent
	end

	-- Helper: permanent non-destructible brass corner plate on the outer oak terrarium frame
	local function addFrameTrim(name: string, cx: number, cy: number, w: number, h: number, col: Color3, mat: Enum.Material, zOff: number, isCyl: boolean?)
		local p = Instance.new("Part")
		if isCyl then
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(0.42, w, w)
			p.CFrame = CFrame.new(cx, cy, Z + D * 0.5 + zOff) * CFrame.Angles(0, math.rad(90), 0)
		else
			p.Size = Vector3.new(w, h, 0.36)
			p.CFrame = CFrame.new(cx, cy, Z + D * 0.5 + zOff)
		end
		p.Name = name
		p.Color = col
		p.Material = mat
		p.Reflectance = if mat == Enum.Material.Metal then 0.24 else 0
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = ctx.parent
	end

	-- ----------------------------------------------------------
	-- 0) ENCLOSED OAK & BRASS ANT-FARM TERRARIUM SIDE POSTS (X = -158..-150 & +150..+158, Y = -22..+74)
	--    Uncarvable=true so outer glass-tank walls never break and players cannot fall off the sides!
	-- ----------------------------------------------------------
	local leftFrame = ctx:box("L_OakFrameGuard", -158, -150, -22.0, 74.0, oakFrame, Enum.Material.Wood, 0.04)
	local rightFrame = ctx:box("R_OakFrameGuard", 150, 158, -22.0, 74.0, oakFrame, Enum.Material.Wood, 0.04)
	if not ctx.isPreview then
		leftFrame:SetAttribute("Uncarvable", true)
		rightFrame:SetAttribute("Uncarvable", true)
		-- Inner dark-oak glass rabbet groove & L-shaped brushed brass corner brackets with dual brass rivets!
		addFrameTrim("L_OakGroove", -150.7, 26.0, 1.2, 95.6, oakDark, Enum.Material.Wood, 0.04)
		addFrameTrim("R_OakGroove", 150.7, 26.0, 1.2, 95.6, oakDark, Enum.Material.Wood, 0.04)
		for _, spec in {
			{ s = -1, x = -154.0, top = true },
			{ s = -1, x = -154.0, top = false },
			{ s = 1, x = 154.0, top = true },
			{ s = 1, x = 154.0, top = false },
		} do
			local cy = if spec.top then 69.5 else -17.5
			local tag = (if spec.s < 0 then "L_" else "R_") .. (if spec.top then "Top" else "Bot")
			addFrameTrim(tag .. "BrassV", spec.x, cy, 7.8, 9.0, brassTrim, Enum.Material.Metal, 0.08)
			addFrameTrim(tag .. "Rivet1", spec.x, cy + 2.2, 1.45, 1.45, brassRivet, Enum.Material.Metal, 0.14, true)
			addFrameTrim(tag .. "Rivet2", spec.x, cy - 2.2, 1.45, 1.45, brassRivet, Enum.Material.Metal, 0.14, true)
		end
	end

	-- ----------------------------------------------------------
	-- 1) DEEP DARK HUMUS FOUNDATION & CENTRAL AQUARIUM SAND BED (Y = -22.0 .. -12.0 / -15.5)
	-- ----------------------------------------------------------
	ctx:chunks("L_HumusBase", -150, -37, -22.0, -12.0, { darkHumus, deepEarth }, Enum.Material.Sandstone, 18.83)
	ctx:box("L_PebbleFoot", -37, -29, -22.0, -15.5, darkHumus, Enum.Material.Sandstone)

	-- Central Water Basin Floor (X = -29 .. +29, below waterZones bottomY = -15.5!)
	ctx:chunks("C_BasinHumus", -29, 29, -22.0, -18.2, { darkHumus, deepEarth }, Enum.Material.Sandstone, 14.5)
	ctx:chunks("C_BasinAquaSand", -29, 29, -18.2, -15.5, { aquariumSand, paleDuneSand }, Enum.Material.Sand, 14.5)

	ctx:box("R_PebbleFoot", 29, 37, -22.0, -15.5, darkHumus, Enum.Material.Sandstone)
	ctx:chunks("R_HumusBase", 37, 150, -22.0, -12.0, { deepEarth, darkHumus }, Enum.Material.Sandstone, 18.83)

	-- ----------------------------------------------------------
	-- 2) CENTRAL RIVER-PEBBLE RETAINING WALLS (X = -37..-29 & +29..+37, Y = -15.5 .. +10.0)
	--    Frames the 58-stud wide uncrossable sky-blue water tank (X = -29..+29, topY = 6.8)!
	-- ----------------------------------------------------------
	ctx:box("L_PebbleWallLow", -37, -29, -15.5, -2.5, pebbleDark, Enum.Material.Slate)
	ctx:box("L_PebbleWallHigh", -37, -29, -2.5, 10.0, pebbleSlate, Enum.Material.Slate)
	ctx:box("R_PebbleWallLow", 29, 37, -15.5, -2.5, pebbleDark, Enum.Material.Slate)
	ctx:box("R_PebbleWallHigh", 29, 37, -2.5, 10.0, pebbleSlate, Enum.Material.Slate)

	if not ctx.isPreview then
		local pebCols = { pebbleLight, pebbleWarm, pebbleSlate, pebbleDark }
		for sideIdx, baseX in { -34.8, 31.2 } do
			local pTag = if sideIdx == 1 then "L_Peb_" else "R_Peb_"
			local row = 1
			local py = -13.6
			while py <= 9.2 do
				local cA = pebCols[((row - 1) % #pebCols) + 1]
				local cB = pebCols[((row + 1) % #pebCols) + 1]
				local stag = if row % 2 == 0 then 0.45 else -0.35
				ctx:decoDisc(pTag .. row .. "A", baseX + stag * 0.4, py, 3.45, cA, Enum.Material.Slate, 0.06)
				ctx:decoDisc(pTag .. row .. "B", baseX + 3.6 - stag * 0.4, py + 0.55, 3.35, cB, Enum.Material.Slate, 0.08)
				py += 3.25
				row += 1
			end
		end
		-- Small submerged river pebbles resting along the pale aquarium sand floor!
		for idx, sp in { { -25.5, 2.8 }, { -21.2, 2.2 }, { -14.0, 1.9 }, { 13.5, 2.0 }, { 20.8, 2.3 }, { 25.4, 2.9 } } do
			ctx:decoDisc("C_FloorPeb_" .. idx, sp[1], -14.8, sp[2], pebbleWarm, Enum.Material.Slate, 0.05)
		end
	end

	-- ----------------------------------------------------------
	-- 3) SUBTERRANEAN STRATIFIED SAND LAYERS (Y = -12.0 .. +10.0)
	--    With REAL CSG-carved Underground Queen Ant Chamber (Left) & Acorn Granary Vault (Right)!
	-- ----------------------------------------------------------
	-- LEFT UNDERGROUND (-150..-37): Queen Ant Chamber carved at cx = -95, cy = -1.5 (spanW = 23, holeH = 12)
	ctx:chunks("L_UmberOut", -150, -114, -12.0, -4.5, { warmUmber, deepEarth }, Enum.Material.Sandstone, 18.0)
	buildCarvedStratum("L_QueenUmber", -114, -76, -12.0, -4.5, -95, -1.5, 23.0, 12.0, warmUmber, Enum.Material.Sandstone)
	ctx:chunks("L_UmberIn", -76, -37, -12.0, -4.5, { warmUmber, deepEarth }, Enum.Material.Sandstone, 19.5)

	ctx:chunks("L_TerraOut", -150, -114, -4.5, 3.5, { terracottaRed, terracottaDeep }, Enum.Material.Sandstone, 18.0)
	buildCarvedStratum("L_QueenTerra", -114, -76, -4.5, 3.5, -95, -1.5, 23.0, 12.0, terracottaRed, Enum.Material.Sandstone)
	ctx:chunks("L_TerraIn", -76, -37, -4.5, 3.5, { terracottaDeep, terracottaRed }, Enum.Material.Sandstone, 19.5)

	ctx:chunks("L_TanOut", -150, -114, 3.5, 10.0, { ochreTan, ochreGold }, Enum.Material.Sand, 18.0)
	buildCarvedStratum("L_QueenTan", -114, -76, 3.5, 10.0, -95, -1.5, 23.0, 12.0, ochreTan, Enum.Material.Sand)
	ctx:chunks("L_TanIn", -76, -37, 3.5, 10.0, { ochreGold, ochreTan }, Enum.Material.Sand, 19.5)

	addCaveBackLiner("L_QueenBackWall", -95, -1.5, 24.0, 12.6, caveShadow)
	if not ctx.isPreview then
		-- Glossy ivory Queen Ant Egg & Larva Clusters nestled on the Queen Chamber floor!
		for idx, eg in {
			{ -101.0, -6.0, 2.5 },
			{ -98.2, -5.8, 2.9 },
			{ -95.0, -6.1, 2.6 },
			{ -92.0, -5.7, 3.0 },
			{ -89.2, -6.2, 2.4 },
			{ -96.6, -4.0, 2.3 },
			{ -93.4, -3.9, 2.4 },
		} do
			ctx:decoDisc("L_QueenEgg_" .. idx, eg[1], eg[2], eg[3], Color3.fromRGB(246, 238, 214), Enum.Material.SmoothPlastic, 0.06)
		end
	end

	-- RIGHT UNDERGROUND (+37..+150): Acorn & Seed Granary Vault carved at cx = +102, cy = -1.5 (spanW = 24, holeH = 12)
	ctx:chunks("R_UmberIn", 37, 82, -12.0, -4.5, { deepEarth, warmUmber }, Enum.Material.Sandstone, 15.0)
	buildCarvedStratum("R_GranaryUmber", 82, 122, -12.0, -4.5, 102, -1.5, 24.0, 12.0, warmUmber, Enum.Material.Sandstone)
	ctx:chunks("R_UmberOut", 122, 150, -12.0, -4.5, { warmUmber, deepEarth }, Enum.Material.Sandstone, 14.0)

	ctx:chunks("R_TerraIn", 37, 82, -4.5, 3.5, { terracottaRed, terracottaDeep }, Enum.Material.Sandstone, 15.0)
	buildCarvedStratum("R_GranaryTerra", 82, 122, -4.5, 3.5, 102, -1.5, 24.0, 12.0, terracottaRed, Enum.Material.Sandstone)
	ctx:chunks("R_TerraOut", 122, 150, -4.5, 3.5, { terracottaDeep, terracottaRed }, Enum.Material.Sandstone, 14.0)

	ctx:chunks("R_TanIn", 37, 82, 3.5, 10.0, { ochreGold, ochreTan }, Enum.Material.Sand, 15.0)
	buildCarvedStratum("R_GranaryTan", 82, 122, 3.5, 10.0, 102, -1.5, 24.0, 12.0, ochreTan, Enum.Material.Sand)
	ctx:chunks("R_TanOut", 122, 150, 3.5, 10.0, { ochreTan, ochreGold }, Enum.Material.Sand, 14.0)

	addCaveBackLiner("R_GranaryBackWall", 102, -1.5, 25.0, 12.6, caveShadow)
	if not ctx.isPreview then
		-- Plump Cross-Section Acorns (chestnut nut + dark oak cupule cap + stem) & Golden Seeds inside the Granary!
		for idx, ac in {
			{ x = 96.2, y = -5.4, s = 1.0, rot = -18 },
			{ x = 101.6, y = -5.1, s = 1.12, rot = 12 },
			{ x = 107.0, y = -5.3, s = 0.98, rot = 24 },
		} do
			ctx:decoDisc("R_AcornNut_" .. idx, ac.x, ac.y, 3.4 * ac.s, Color3.fromRGB(168, 104, 54), Enum.Material.Wood, 0.06)
			ctx:decoBox("R_AcornCap_" .. idx, ac.x, ac.y + 1.35 * ac.s, 3.8 * ac.s, 1.35 * ac.s, ac.rot, Color3.fromRGB(88, 56, 36), Enum.Material.Slate, 0.09)
			ctx:decoBox("R_AcornStem_" .. idx, ac.x, ac.y + 2.25 * ac.s, 0.55, 0.95, ac.rot, corkDark, Enum.Material.Wood, 0.10)
		end
		for idx, sd in { { 92.8, -6.3, 2.2 }, { 99.0, -6.4, 2.0 }, { 104.4, -6.3, 2.1 } } do
			ctx:decoDisc("R_Seed_" .. idx, sd[1], sd[2], sd[3], Color3.fromRGB(228, 198, 134), Enum.Material.SmoothPlastic, 0.07)
		end
	end

	-- ----------------------------------------------------------
	-- 4) LEFT HIGH VOLCANO ANTHILL MOUND (X = -150 .. -39, Y = +10.0 .. +63.5)
	--    A) 14.4° Lower Sand Slope (-72..-39, Y = 10.0 -> 18.5)
	--    B) Walk-in Upper Ant Brood Gallery (-114..-82, Y = 18.5..33.5, 15-stud semicircular chamber!)
	--    C) 26.6° Upper Sand Slope (-110..-82, Y = 33.5 -> 47.5)
	--    D) 32.0° Volcano Cone Slope (-126..-110, Y = 47.5 -> 57.5) & Sunken Volcano Crater Summit (Y = 63.5!)
	-- ----------------------------------------------------------
	ctx:chunks("L_MidOchre", -150, -72, 10.0, 14.5, { ochreGold, terracottaRed }, Enum.Material.Sandstone, 19.5)
	ctx:chunks("L_MidDune", -150, -72, 14.5, 18.5, { paleDuneSand, ochreTan }, Enum.Material.Sand, 19.5)
	ctx:rampL("L_LowerSandSlope", -72, -39, 10.0, 18.5, paleDuneSand, Enum.Material.Sand)

	-- Mid Tier (Y = 18.5 .. 33.5): Solid Outer Core + Walk-In Upper Brood Cave
	ctx:chunks("L_BroodBackLow", -150, -114, 18.5, 26.0, { ochreGold, ochreTan }, Enum.Material.Sandstone, 18.0)
	ctx:chunks("L_BroodBackHigh", -150, -114, 26.0, 33.5, { paleDuneSand, creamSand }, Enum.Material.Sand, 18.0)
	buildFlatTopTunnel("L_BroodCaveBlock", -114, -82, 18.5, 31.0, -98, 15.0, ochreTan, Enum.Material.Sandstone)
	ctx:chunks("L_BroodCaveRoof", -114, -82, 31.0, 33.5, { paleDuneSand, creamSand }, Enum.Material.Sand, 16.0)
	addCaveBackLiner("L_BroodBackLiner", -98, 22.3, 15.2, 7.6, caveShadow)

	-- Upper Shoulder & 26.6° Slope (Y = 33.5 .. 47.5)
	ctx:chunks("L_ShoulderOchre", -150, -110, 33.5, 40.5, { ochreTan, paleDuneSand }, Enum.Material.Sand, 20.0)
	ctx:chunks("L_ShoulderSand", -150, -110, 40.5, 47.5, { paleDuneSand, creamSand }, Enum.Material.Sand, 20.0)
	ctx:rampL("L_UpperSandSlope", -110, -82, 33.5, 47.5, creamSand, Enum.Material.Sand)

	-- Volcano Anthill Crater Crown (Y = 47.5 .. 63.5)
	ctx:box("L_VolcOuterBase", -150, -143, 47.5, 54.5, paleDuneSand, Enum.Material.Sand)
	ctx:rampR("L_VolcOuterFlank", -150, -143, 54.5, 63.5, creamSand, Enum.Material.Sand)
	ctx:box("L_VolcLipOuter", -143, -138, 47.5, 63.5, creamSand, Enum.Material.Sand)
	ctx:box("L_VolcCraterBowl", -138, -130, 47.5, 58.5, paleDuneSand, Enum.Material.Sand)
	ctx:box("L_VolcLipInner", -130, -126, 47.5, 61.5, creamSand, Enum.Material.Sand)
	ctx:rampL("L_VolcInnerSlope", -126, -110, 47.5, 57.5, creamSand, Enum.Material.Sand)

	if not ctx.isPreview then
		for idx, eg in { { -102.5, 19.6, 2.2 }, { -100.2, 19.5, 2.4 }, { -93.8, 19.5, 2.1 } } do
			ctx:decoDisc("L_BroodLarva_" .. idx, eg[1], eg[2], eg[3], Color3.fromRGB(246, 238, 214), Enum.Material.SmoothPlastic, 0.06)
		end
	end

	-- ----------------------------------------------------------
	-- 5) RIGHT HIGH TWIN-CHIMNEY ANTHILL & CORK-BARK TUNNEL (X = +39 .. +150, Y = +10.0 .. +65.0)
	--    A) 14.4° Lower Sand Slope (+39..+72, Y = 10.0 -> 18.5)
	--    B) Walk-in Hollowed Cork-Bark Log Tunnel (+82..+112, Y = 18.5..33.5, 15-stud bark archway!)
	--    C) 26.6° Upper Sand Slope (+82..+110, Y = 33.5 -> 47.5)
	--    D) Twin Ant-Chimney Spires (+120..+131 at Y = 59.5 & +136..+148 at Y = 65.0!)
	-- ----------------------------------------------------------
	ctx:rampR("R_LowerSandSlope", 39, 72, 10.0, 18.5, paleDuneSand, Enum.Material.Sand)
	ctx:chunks("R_MidOchre", 72, 150, 10.0, 14.5, { terracottaRed, ochreGold }, Enum.Material.Sandstone, 19.5)
	ctx:chunks("R_MidDune", 72, 150, 14.5, 18.5, { ochreTan, paleDuneSand }, Enum.Material.Sand, 19.5)

	-- Mid Tier (Y = 18.5 .. 33.5): Walk-In Hollowed Cork-Bark Tunnel + Stratified Right Core
	buildFlatTopTunnel("R_CorkBarkTunnel", 82, 112, 18.5, 31.2, 97, 15.0, corkBark, Enum.Material.Slate)
	ctx:chunks("R_CorkBarkCap", 82, 112, 31.2, 33.5, { corkLight, paleDuneSand }, Enum.Material.Sand, 15.0)
	addCaveBackLiner("R_CorkBackLiner", 97, 22.3, 15.2, 7.6, corkDark)
	ctx:chunks("R_CoreBackLow", 112, 150, 18.5, 26.0, { ochreTan, ochreGold }, Enum.Material.Sandstone, 19.0)
	ctx:chunks("R_CoreBackHigh", 112, 150, 26.0, 33.5, { paleDuneSand, creamSand }, Enum.Material.Sand, 19.0)

	-- Upper Shoulder & 26.6° Slope (Y = 33.5 .. 47.5)
	ctx:rampR("R_UpperSandSlope", 82, 110, 33.5, 47.5, creamSand, Enum.Material.Sand)
	ctx:chunks("R_ShoulderOchre", 110, 150, 33.5, 40.5, { ochreTan, paleDuneSand }, Enum.Material.Sand, 20.0)
	ctx:chunks("R_ShoulderSand", 110, 150, 40.5, 47.5, { paleDuneSand, creamSand }, Enum.Material.Sand, 20.0)

	-- Twin Ant-Chimney Spires (Y = 47.5 .. 65.0)
	ctx:rampR("R_ChimneyApproach", 110, 120, 47.5, 53.5, creamSand, Enum.Material.Sand)
	-- Inner Chimney Spire #1 (+120..+131, Y = 59.5)
	ctx:box("R_Chim1LipL", 120, 123.5, 47.5, 59.5, creamSand, Enum.Material.Sand)
	ctx:box("R_Chim1Bowl", 123.5, 127.5, 47.5, 56.5, paleDuneSand, Enum.Material.Sand)
	ctx:box("R_Chim1LipR", 127.5, 131, 47.5, 59.5, creamSand, Enum.Material.Sand)
	-- Sniper Saddle (+131..+136, Y = 53.5)
	ctx:box("R_ChimSaddle", 131, 136, 47.5, 53.5, paleDuneSand, Enum.Material.Sand)
	-- Outer Tall Chimney Spire #2 (+136..+150, Y = 65.0!)
	ctx:box("R_Chim2LipL", 136, 139.5, 47.5, 65.0, creamSand, Enum.Material.Sand)
	ctx:box("R_Chim2Bowl", 139.5, 144.5, 47.5, 61.0, paleDuneSand, Enum.Material.Sand)
	ctx:box("R_Chim2LipR", 144.5, 148, 47.5, 65.0, creamSand, Enum.Material.Sand)
	ctx:box("R_Chim2Margin", 148, 150, 47.5, 58.5, paleDuneSand, Enum.Material.Sand)

	if not ctx.isPreview then
		-- Gnarled Cork-Bark Arch Rim & Bark Fissures strictly inside R_CorkBarkTunnel (+82..+112, Y = 18.5..31.2)!
		for i = 0, 6 do
			local am = math.pi * ((i + 0.5) / 7)
			local rx = 97 + math.cos(am) * 8.9
			local ry = 18.5 + math.sin(am) * 8.9
			ctx:decoBox("R_CorkSeg_" .. i, rx, ry, 3.6, 1.9, math.deg(am) - 90, if i % 2 == 0 then corkDark else corkLight, Enum.Material.Slate, 0.06)
		end
		ctx:decoBox("R_CorkCrackL", 85.4, 24.5, 4.6, 1.2, 8, corkDark, Enum.Material.Slate, 0.05)
		ctx:decoBox("R_CorkCrackR", 108.6, 24.2, 4.6, 1.2, -10, corkDark, Enum.Material.Slate, 0.05)
	end

	-- ----------------------------------------------------------
	-- 6) GIANT 3D WALKABLE & CSG-DESTRUCTIBLE ANTS (4 Colony Giants: Red Fire-Ants Left vs Dark Carpenter-Ants Right!)
	--    100% non-overlapping D=10 solid CSG segments (StingTip -> Gaster -> Petiole -> Thorax -> Neck -> Head -> Jaws/Cargo)
	--    so players walk/climb smoothly onto their backs as sniper perches & blast cover, and explosions carve real craters!
	-- ----------------------------------------------------------
	local function buildGiantAnt(
		prefix: string,
		originX: number,
		originY: number,
		slopeDeg: number,
		facing: number, -- +1 = facing right, -1 = facing left
		chitinMain: Color3,
		chitinDark: Color3,
		stripeCol: Color3,
		cargoKind: string -- "none" | "sugar" | "acorn"
	)
		local rad = math.rad(slopeDeg)
		local ux, uy = math.cos(rad), math.sin(rad)
		local nx, ny = -math.sin(rad), math.cos(rad)

		local function toWorld(s: number, h: number): (number, number)
			local sf = s * facing
			return originX + ux * sf + nx * h, originY + uy * sf + ny * h
		end

		local function rotAng(extraDeg: number): number
			return slopeDeg + extraDeg * facing
		end

		-- Non-overlapping solid D=10 CSG body segments (all >= +0.05 studs above slope plane for clean 0ms SubtractAsync!)
		-- 1) Tapered rear Gaster tip (2.1-stud climb step from slope onto the plump abdomen)
		do
			local x, y = toWorld(-10.25, 1.25)
			ctx:rotBox(prefix .. "_StingTip", x, y, 1.7, 2.0, rotAng(12), chitinDark, Enum.Material.SmoothPlastic, 0.14)
		end
		-- 2) Plump rounded Gaster (abdomen)
		do
			local x, y = toWorld(-6.10, 3.15)
			ctx:disc(prefix .. "_Gaster", x, y, 6.2, chitinMain, Enum.Material.SmoothPlastic, 0.16)
		end
		-- 3) Narrow Petiole waist node & hind-leg ground support
		do
			local x, y = toWorld(-2.20, 2.20)
			ctx:rotBox(prefix .. "_Petiole", x, y, 1.4, 4.3, rotAng(0), chitinDark, Enum.Material.SmoothPlastic, 0.12)
		end
		-- 4) Arched Thorax (mesosoma)
		do
			local x, y = toWorld(0.70, 2.75)
			ctx:disc(prefix .. "_Thorax", x, y, 4.3, chitinMain, Enum.Material.SmoothPlastic, 0.15)
		end
		-- 5) Prothorax neck & fore-leg ground support
		do
			local x, y = toWorld(3.35, 2.00)
			ctx:rotBox(prefix .. "_Neck", x, y, 0.85, 3.9, rotAng(0), chitinDark, Enum.Material.SmoothPlastic, 0.12)
		end
		-- 6) Armored Head
		do
			local x, y = toWorld(5.90, 3.15)
			ctx:disc(prefix .. "_Head", x, y, 4.2, chitinMain, Enum.Material.SmoothPlastic, 0.16)
		end
		-- 7) Front Battle Mandibles OR Walkable Foraged Cargo Block!
		if cargoKind == "sugar" then
			local x, y = toWorld(10.05, 2.85)
			ctx:rotBox(prefix .. "_SugarCube", x, y, 3.8, 3.8, rotAng(8), Color3.fromRGB(248, 242, 226), Enum.Material.SmoothPlastic, 0.18)
		elseif cargoKind == "acorn" then
			local x, y = toWorld(10.10, 2.95)
			ctx:disc(prefix .. "_AcornCargo", x, y, 4.1, Color3.fromRGB(168, 104, 54), Enum.Material.Wood, 0.08)
		else
			local x, y = toWorld(9.10, 2.55)
			ctx:rotBox(prefix .. "_Mandibles", x, y, 2.0, 1.55, rotAng(10), chitinDark, Enum.Material.SmoothPlastic, 0.18)
		end

		if not ctx.isPreview then
			local eyeBlack = Color3.fromRGB(20, 18, 22)
			local eyeGlint = Color3.fromRGB(250, 246, 236)
			local sheenCol = stripeCol:Lerp(Color3.new(1, 1, 1), 0.25)

			-- Gaster tergite chitin bands & glossy dorsal sheen
			for idx, sb in { { -7.6, 3.25, 0.72, 4.9, 10 }, { -6.1, 3.30, 0.78, 5.5, 4 }, { -4.6, 3.20, 0.72, 4.8, -4 } } do
				local bx, by = toWorld(sb[1], sb[2])
				ctx:decoBox(prefix .. "_Band_" .. idx, bx, by, sb[3], sb[4], rotAng(sb[5]), stripeCol, Enum.Material.SmoothPlastic, 0.06)
			end
			do
				local gx, gy = toWorld(-6.2, 5.05)
				ctx:decoBox(prefix .. "_GasterSheen", gx, gy, 2.5, 0.65, rotAng(-4), sheenCol, Enum.Material.SmoothPlastic, 0.08)
				local tx, ty = toWorld(0.7, 4.15)
				ctx:decoBox(prefix .. "_ThoraxSheen", tx, ty, 1.9, 0.52, rotAng(0), sheenCol, Enum.Material.SmoothPlastic, 0.08)
			end

			-- Compound faceted eye + white glint + serrated mandible pincer detail
			do
				local ex, ey = toWorld(6.55, 3.65)
				ctx:decoDisc(prefix .. "_Eye", ex, ey, 1.45, eyeBlack, Enum.Material.SmoothPlastic, 0.07)
				local hlx, hly = toWorld(6.78, 3.92)
				ctx:decoDisc(prefix .. "_EyeGlint", hlx, hly, 0.42, eyeGlint, Enum.Material.SmoothPlastic, 0.10)
				local mx, my = toWorld(8.35, 2.45)
				ctx:decoBox(prefix .. "_JawPincer", mx, my, 1.85, 0.68, rotAng(16), eyeBlack, Enum.Material.SmoothPlastic, 0.09)
			end

			-- Compact elbowed antenna tucked close to head crown (<= 2.0 studs from Head so crater blasts clear cleanly!)
			do
				local a1x, a1y = toWorld(6.95, 5.10)
				ctx:decoBox(prefix .. "_AntScape", a1x, a1y, 1.65, 0.36, rotAng(54), chitinDark, Enum.Material.SmoothPlastic, 0.08)
				local a2x, a2y = toWorld(8.05, 5.55)
				ctx:decoBox(prefix .. "_AntClub", a2x, a2y, 1.55, 0.34, rotAng(-16), stripeCol, Enum.Material.SmoothPlastic, 0.09)
			end

			-- 3 Jointed Chitin Legs (hind, mid, fore: femur + tibia grounded on slope)
			for idx, lg in {
				{ s1 = -2.4, h1 = 1.95, ang1 = -34, s2 = -3.3, h2 = 0.85, ang2 = 68 },
				{ s1 = 0.6, h1 = 1.85, ang1 = -16, s2 = 0.4, h2 = 0.82, ang2 = 82 },
				{ s1 = 3.4, h1 = 1.85, ang1 = 28, s2 = 4.2, h2 = 0.85, ang2 = 110 },
			} do
				local fx, fy = toWorld(lg.s1, lg.h1)
				ctx:decoBox(prefix .. "_Femur_" .. idx, fx, fy, 2.2, 0.52, rotAng(lg.ang1), chitinDark, Enum.Material.SmoothPlastic, 0.09)
				local tbx, tby = toWorld(lg.s2, lg.h2)
				ctx:decoBox(prefix .. "_Tibia_" .. idx, tbx, tby, 1.85, 0.44, rotAng(lg.ang2), chitinDark, Enum.Material.SmoothPlastic, 0.10)
			end

			-- Cargo cross-section details (sparkling sugar crystal facet OR dark oak acorn cupule cap!)
			if cargoKind == "sugar" then
				local sx, sy = toWorld(10.05, 2.85)
				ctx:decoBox(prefix .. "_SugarFacet", sx, sy, 2.5, 2.5, rotAng(8), Color3.fromRGB(255, 252, 244), Enum.Material.SmoothPlastic, 0.07)
			elseif cargoKind == "acorn" then
				local cx, cy = toWorld(9.35, 3.85)
				ctx:decoBox(prefix .. "_AcornCargoCap", cx, cy, 3.9, 1.35, rotAng(34), Color3.fromRGB(88, 56, 36), Enum.Material.Slate, 0.08)
			end
		end
	end

	-- Colony Palettes: Left = Crimson-Russet Fire Ants; Right = Obsidian-Bronze Carpenter Ants!
	local fireRedMain = Color3.fromRGB(168, 48, 30)
	local fireRedDark = Color3.fromRGB(112, 28, 18)
	local fireAmberBand = Color3.fromRGB(218, 96, 46)

	local carpBlackMain = Color3.fromRGB(54, 42, 38)
	local carpBlackDark = Color3.fromRGB(32, 24, 22)
	local carpBronzeBand = Color3.fromRGB(132, 88, 48)

	-- 1) Left Lower Slope (-72..-39, -14.44°): Giant Red Fire-Ant Soldier guarding the left shore facing the water moat!
	buildGiantAnt("L_AntSoldier", -53.5, 13.74, -14.44, 1, fireRedMain, fireRedDark, fireAmberBand, "none")
	-- 2) Left Upper Slope (-110..-82, -26.57°): Giant Red Fire-Ant Forager climbing UP-LEFT carrying a Giant Sugar Cube!
	buildGiantAnt("L_AntForager", -96.0, 40.50, -26.57, -1, fireRedMain, fireRedDark, fireAmberBand, "sugar")
	-- 3) Right Lower Slope (+39..+72, +14.44°): Giant Black Carpenter-Ant Soldier guarding the right shore facing left!
	buildGiantAnt("R_AntSoldier", 53.5, 13.74, 14.44, -1, carpBlackMain, carpBlackDark, carpBronzeBand, "none")
	-- 4) Right Upper Slope (+82..+110, +26.57°): Giant Black Carpenter-Ant Forager climbing UP-RIGHT hauling a Giant Acorn!
	buildGiantAnt("R_AntForager", 96.0, 40.50, 26.57, 1, carpBlackMain, carpBlackDark, carpBronzeBand, "acorn")
end

local BUILDERS: { [string]: (MatchCtx) -> () } = {
	match_kitchen_feast = buildKitchenFeast,
	match_mossy_stump_trench = buildMossyStumpTrench,
	match_bakery_picnic = buildBakeryPicnic,
	match_steampunk_sink = buildSteampunkSink,
	match_lego_twin_citadels = buildLegoTwinCitadels,
	match_ant_farm_terrarium = buildAntFarmTerrarium,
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
	elseif id == "match_lego_twin_citadels" then
		-- Cozy Indoor Playroom Wall, Toy Bookcases & Dark Under-Table Abyss for 3D UI Preview Card!
		local wall = Instance.new("Part")
		wall.Size = Vector3.new(680, 260, 4)
		wall.CFrame = CFrame.new(0, 108, -40)
		wall.Color = Color3.fromRGB(224, 210, 188)
		wall.Material = Enum.Material.SmoothPlastic
		wall.Anchored = true
		wall.Parent = model

		local voidUnder = Instance.new("Part")
		voidUnder.Size = Vector3.new(680, 110, 4)
		voidUnder.CFrame = CFrame.new(0, -77, -38)
		voidUnder.Color = Color3.fromRGB(26, 20, 16)
		voidUnder.Material = Enum.Material.SmoothPlastic
		voidUnder.Anchored = true
		voidUnder.Parent = model

		for _, sx in { -74, 0, 82 } do
			local shelf = Instance.new("Part")
			shelf.Size = Vector3.new(54, 48, 5)
			shelf.CFrame = CFrame.new(sx, 20, -35)
			shelf.Color = Color3.fromRGB(172, 134, 92)
			shelf.Material = Enum.Material.Wood
			shelf.Anchored = true
			shelf.Parent = model
		end
	elseif id == "match_ant_farm_terrarium" then
		-- Warm Naturalist Study Wall, Bookcase, Study Desk & Brass Lamp for 3D UI Preview Card!
		local wall = Instance.new("Part")
		wall.Size = Vector3.new(680, 260, 4)
		wall.CFrame = CFrame.new(0, 108, -40)
		wall.Color = Color3.fromRGB(168, 156, 136)
		wall.Material = Enum.Material.SmoothPlastic
		wall.Anchored = true
		wall.Parent = model

		local deskUnder = Instance.new("Part")
		deskUnder.Size = Vector3.new(680, 110, 4)
		deskUnder.CFrame = CFrame.new(0, -77, -38)
		deskUnder.Color = Color3.fromRGB(64, 42, 28)
		deskUnder.Material = Enum.Material.Wood
		deskUnder.Anchored = true
		deskUnder.Parent = model

		local bookcase = Instance.new("Part")
		bookcase.Size = Vector3.new(112, 126, 6)
		bookcase.CFrame = CFrame.new(-74, 46, -35)
		bookcase.Color = Color3.fromRGB(98, 66, 42)
		bookcase.Material = Enum.Material.Wood
		bookcase.Anchored = true
		bookcase.Parent = model

		local lampShade = Instance.new("Part")
		lampShade.Size = Vector3.new(16, 12, 6)
		lampShade.CFrame = CFrame.new(28, 38, -34)
		lampShade.Color = Color3.fromRGB(224, 190, 102)
		lampShade.Material = Enum.Material.Metal
		lampShade.Anchored = true
		lampShade.Parent = model
	end
end

return MatchMapBuilders
