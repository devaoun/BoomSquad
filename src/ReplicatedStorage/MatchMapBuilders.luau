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
	rotBox: (self: MatchCtx, name: string, cx: number, cy: number, w: number, h: number, degZ: number, color: Color3, mat: Enum.Material, refl: number?) -> Part,
	rampR: (self: MatchCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?) -> WedgePart,
	rampL: (self: MatchCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?) -> WedgePart,
	disc: (self: MatchCtx, name: string, cx: number, cy: number, dia: number, color: Color3, mat: Enum.Material, refl: number?, depth: number?) -> Part,
	arch: (self: MatchCtx, name: string, cx: number, baseY: number, outerDia: number, innerDia: number, color: Color3, mat: Enum.Material) -> (),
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

	function ctx:rotBox(name: string, cx: number, cy: number, w: number, h: number, degZ: number, color: Color3, mat: Enum.Material, refl: number?): Part
		local p = Instance.new("Part")
		p.Size = Vector3.new(math.max(0.4, w), math.max(0.4, h), D)
		p.CFrame = CFrame.new(cx, cy, Z) * CFrame.Angles(0, 0, math.rad(degZ))
		stampSolid(p, name, color, mat, self.isPreview, refl)
		p.Parent = self.parent
		return p
	end

	-- Smooth slope UP from left (x0, y0) to right (x1, y1): `/`
	function ctx:rampR(name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?): WedgePart
		local w = math.max(0.4, x1 - x0)
		local h = math.max(0.4, y1 - y0)
		local wp = Instance.new("WedgePart")
		wp.Size = Vector3.new(D, h, w)
		wp.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z) * CFrame.Angles(0, math.rad(90), 0)
		stampSolid(wp, name, color, mat, self.isPreview, refl)
		wp.Parent = self.parent
		return wp
	end

	-- Smooth slope UP from right (x1, y0) to left (x0, y1): `\`
	function ctx:rampL(name: string, x0: number, x1: number, y0: number, y1: number, color: Color3, mat: Enum.Material, refl: number?): WedgePart
		local w = math.max(0.4, x1 - x0)
		local h = math.max(0.4, y1 - y0)
		local wp = Instance.new("WedgePart")
		wp.Size = Vector3.new(D, h, w)
		wp.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z) * CFrame.Angles(0, math.rad(-90), 0)
		stampSolid(wp, name, color, mat, self.isPreview, refl)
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

local BUILDERS: { [string]: (MatchCtx) -> () } = {
	match_kitchen_feast = buildKitchenFeast,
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
		wall.Size = Vector3.new(360, 100, 4)
		wall.CFrame = CFrame.new(0, 38, -32)
		wall.Color = Color3.fromRGB(234, 230, 222)
		wall.Material = Enum.Material.SmoothPlastic
		wall.Anchored = true
		wall.Parent = model

		local cab = Instance.new("Part")
		cab.Size = Vector3.new(360, 44, 4)
		cab.CFrame = CFrame.new(0, -34, -32)
		cab.Color = Color3.fromRGB(78, 66, 56)
		cab.Material = Enum.Material.SmoothPlastic
		cab.Anchored = true
		cab.Parent = model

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
	end
end

return MatchMapBuilders
