-- Shared 10 Worm-Scale Flush Lego Brick Map Builders (Server destructible arena + Client real 3D UI preview!).
-- Rules enforced on EVERY brick across ALL 10 maps:
--   1) 100% Worm-Scale perspective: giant mushrooms, Swiss cheese, apple core, watermelon, flower pots,
--      pencil bridge, open textbook, beach bucket, rubber ducky, hollow pumpkin, amethyst geode!
--   2) 100% Flush Single-Layer Z-Plane: every playable & landmark brick sits at Z = Config.PLANE_Z (0)
--      with uniform World-Z depth D = Config.ISLAND_THICKNESS_Z (10 studs). Zero floating off-plane decor!
--   3) 100% Climbable & Destructible: bridges sit flush at Y = 4 with island decks, elevated tiers use
--      2.0-stud Lego brick stairs and smooth WedgePart ramps so crawling worms can climb, and every part
--      is CanCollide=true & CanQuery=true so GeometryService:SubtractAsync carves clean circular craters.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MossySurfaceStyle = require(ReplicatedStorage.Shared.MossySurfaceStyle)
local StyleMapBuilders = require(ReplicatedStorage.Shared.StyleMapBuilders)

local LegoMapBuilders = {}

local Z = Config.PLANE_Z
local D = Config.ISLAND_THICKNESS_Z

type BuilderCtx = {
	parent: Instance,
	isPreview: boolean,
	box: (self: BuilderCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3) -> Part,
	row: (self: BuilderCtx, prefix: string, x0: number, x1: number, y0: number, y1: number, colors: { Color3 }, stepW: number?, stagger: boolean?) -> (),
	rampR: (self: BuilderCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3) -> WedgePart,
	rampL: (self: BuilderCtx, name: string, x0: number, x1: number, y0: number, y1: number, color: Color3) -> WedgePart,
	disc: (self: BuilderCtx, name: string, cx: number, cy: number, dia: number, color: Color3) -> Part,
	stairsR: (self: BuilderCtx, prefix: string, x0: number, stepW: number, yBot: number, yStartTop: number, count: number, stepH: number, colors: { Color3 }) -> (),
	stairsL: (self: BuilderCtx, prefix: string, xRight: number, stepW: number, yBot: number, yStartTop: number, count: number, stepH: number, colors: { Color3 }) -> (),
	bridge: (self: BuilderCtx, prefix: string, x0: number, x1: number, yTop: number, thick: number, colors: { Color3 }) -> (),
	islandBase: (self: BuilderCtx, prefix: string, x0: number, x1: number, yTop: number, baseColors: { Color3 }, topColors: { Color3 }, tunnelX0: number?, tunnelX1: number?, tunnelY0: number?, tunnelY1: number?) -> (),
}

local function stampBrick(part: BasePart, name: string, color: Color3, isPreview: boolean)
	part.Name = name
	part.Color = color
	part.Material = Enum.Material.Plastic
	part.TopSurface = Enum.SurfaceType.Studs
	part.BottomSurface = Enum.SurfaceType.Inlet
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

local function createCtx(parent: Instance, isPreview: boolean): BuilderCtx
	local ctx = {} :: any
	ctx.parent = parent
	ctx.isPreview = isPreview

	function ctx:box(name: string, x0: number, x1: number, y0: number, y1: number, color: Color3): Part
		local w = math.max(0.4, x1 - x0)
		local h = math.max(0.4, y1 - y0)
		local p = Instance.new("Part")
		p.Size = Vector3.new(w, h, D)
		p.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z)
		stampBrick(p, name, color, self.isPreview)
		p.Parent = self.parent
		return p
	end

	function ctx:row(prefix: string, x0: number, x1: number, y0: number, y1: number, colors: { Color3 }, stepW: number?, stagger: boolean?)
		local step = if self.isPreview then math.max(18, (stepW or 12) * 2) else (stepW or 12)
		if self.isPreview and #colors == 1 then
			self:box(prefix, x0, x1, y0, y1, colors[1])
			return
		end
		local x = x0
		local idx = 1
		local firstHalf = if stagger and not self.isPreview then step * 0.5 else 0
		while x < x1 - 0.05 do
			local w = if idx == 1 and firstHalf > 0 then math.min(firstHalf, x1 - x) else math.min(step, x1 - x)
			local col = colors[((idx - 1) % #colors) + 1]
			self:box(prefix .. "_" .. idx, x, x + w, y0, y1, col)
			x += w
			idx += 1
		end
	end

	-- Wedge sloping UP from left (x0, y0) to right (x1, y1): `/`
	function ctx:rampR(name: string, x0: number, x1: number, y0: number, y1: number, color: Color3): WedgePart
		local w = math.max(0.5, x1 - x0)
		local h = math.max(0.5, y1 - y0)
		local wp = Instance.new("WedgePart")
		wp.Size = Vector3.new(D, h, w)
		wp.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z) * CFrame.Angles(0, math.rad(90), 0)
		stampBrick(wp, name, color, self.isPreview)
		wp.Parent = self.parent
		return wp
	end

	-- Wedge sloping UP from right (x1, y0) to left (x0, y1): `\`
	function ctx:rampL(name: string, x0: number, x1: number, y0: number, y1: number, color: Color3): WedgePart
		local w = math.max(0.5, x1 - x0)
		local h = math.max(0.5, y1 - y0)
		local wp = Instance.new("WedgePart")
		wp.Size = Vector3.new(D, h, w)
		wp.CFrame = CFrame.new((x0 + x1) * 0.5, (y0 + y1) * 0.5, Z) * CFrame.Angles(0, math.rad(-90), 0)
		stampBrick(wp, name, color, self.isPreview)
		wp.Parent = self.parent
		return wp
	end

	-- Z-axis flush cylinder disc (flat circular faces at Z = -D/2 and +D/2!)
	function ctx:disc(name: string, cx: number, cy: number, dia: number, color: Color3): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(D, dia, dia)
		p.CFrame = CFrame.new(cx, cy, Z) * CFrame.Angles(0, math.rad(90), 0)
		stampBrick(p, name, color, self.isPreview)
		p.Parent = self.parent
		return p
	end

	-- Stepped Lego brick stairs rising left -> right (`2.0`-stud steps so worms crawl straight up!)
	function ctx:stairsR(prefix: string, x0: number, stepW: number, yBot: number, yStartTop: number, count: number, stepH: number, colors: { Color3 })
		for i = 1, count do
			local sx0 = x0 + (i - 1) * stepW
			local syTop = yStartTop + (i - 1) * stepH
			local col = colors[((i - 1) % #colors) + 1]
			self:box(prefix .. "_S" .. i, sx0, sx0 + stepW, yBot, syTop, col)
		end
	end

	-- Stepped Lego brick stairs rising right -> left
	function ctx:stairsL(prefix: string, xRight: number, stepW: number, yBot: number, yStartTop: number, count: number, stepH: number, colors: { Color3 })
		for i = 1, count do
			local sx1 = xRight - (i - 1) * stepW
			local syTop = yStartTop + (i - 1) * stepH
			local col = colors[((i - 1) % #colors) + 1]
			self:box(prefix .. "_S" .. i, sx1 - stepW, sx1, yBot, syTop, col)
		end
	end

	-- Flat flush bridge matching island deck topY to 0.00 studs!
	function ctx:bridge(prefix: string, x0: number, x1: number, yTop: number, thick: number, colors: { Color3 })
		self:row(prefix, x0, x1, yTop - thick, yTop, colors, 3.5, false)
	end

	-- Layered Lego base island from Y = -22 up to yTop, with optional open crawl-through worm tunnel!
	function ctx:islandBase(prefix: string, x0: number, x1: number, yTop: number, baseColors: { Color3 }, topColors: { Color3 }, tunnelX0: number?, tunnelX1: number?, tunnelY0: number?, tunnelY1: number?)
		local yBot = -22
		local topPlateH = 2.0
		local bodyTop = yTop - topPlateH
		local rows = {
			{ yBot, -15 },
			{ -15, -8 },
			{ -8, -2 },
			{ -2, bodyTop },
		}
		for rIdx, r in rows do
			local ry0, ry1 = r[1], r[2]
			if ry1 > ry0 + 0.2 then
				local cA = baseColors[((rIdx - 1) % #baseColors) + 1]
				local cB = baseColors[(rIdx % #baseColors) + 1]
				local stag = (rIdx % 2 == 0)
				if tunnelX0 and tunnelX1 and tunnelY0 and tunnelY1 and ry1 > tunnelY0 and ry0 < tunnelY1 then
					if tunnelX0 > x0 + 0.5 then
						self:row(prefix .. "_R" .. rIdx .. "L", x0, tunnelX0, ry0, ry1, { cA, cB }, 12, stag)
					end
					if x1 > tunnelX1 + 0.5 then
						self:row(prefix .. "_R" .. rIdx .. "R", tunnelX1, x1, ry0, ry1, { cB, cA }, 12, stag)
					end
				else
					self:row(prefix .. "_R" .. rIdx, x0, x1, ry0, ry1, { cA, cB }, 12, stag)
				end
			end
		end
		self:row(prefix .. "_Top", x0, x1, bodyTop, yTop, topColors, 12, false)
	end

	return ctx
end

-- ==========================================================
-- 1. ROTTEN LOG (ขอนไม้ผุ & เห็ดแดงยักษ์)
-- Hollow rotting bark log, giant red white-spotted toadstool, shelf fungi & fallen acorn!
-- ==========================================================
local function buildRottenLog(ctx: BuilderCtx)
	local barkDark = Color3.fromRGB(92, 60, 38)
	local barkMid = Color3.fromRGB(118, 78, 48)
	local heartwood = Color3.fromRGB(152, 108, 66)
	local mossA = Color3.fromRGB(68, 152, 62)
	local mossB = Color3.fromRGB(88, 174, 72)
	local shroomStem = Color3.fromRGB(238, 228, 202)
	local shroomRed = Color3.fromRGB(214, 48, 42)
	local shroomSpot = Color3.fromRGB(248, 246, 238)
	local fungusGold = Color3.fromRGB(224, 168, 58)
	local acornNut = Color3.fromRGB(168, 112, 54)

	-- Left Island: Hollow bark stump tunnel + climbable shelf-fungi stairs up to Giant Red Toadstool!
	ctx:islandBase("L_Log", -110, -38, 4, { barkDark, barkMid, heartwood }, { mossA, mossB }, -88, -70, -15, -2)
	-- Giant Toadstool stem
	ctx:row("L_ShroomStem", -86, -72, 4, 18, { shroomStem }, 7, false)
	-- Climbable shelf-fungus steps on right side of toadstool (Y = 6 -> 18, 2 studs per step!)
	ctx:stairsL("L_FungusStairs", -42, 5.0, 4, 6, 6, 2.0, { fungusGold, barkMid })
	-- Giant Red White-Spotted Mushroom Cap (walkable stepped dome!)
	ctx:row("L_CapLow", -98, -58, 18, 22, { shroomRed, shroomSpot, shroomRed, shroomRed, shroomSpot }, 8, false)
	ctx:row("L_CapMid", -92, -64, 22, 26, { shroomRed, shroomRed, shroomSpot, shroomRed }, 7, false)
	ctx:row("L_CapTop", -85, -71, 26, 28, { shroomRed, shroomSpot }, 7, false)

	-- Left fallen mossy twig bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { barkMid, mossA })

	-- Center Island: Damp heartwood mound with worm tunnel & climbable mossy bark terraces!
	ctx:islandBase("C_Log", -26, 26, 4, { barkMid, heartwood, barkDark }, { mossA, mossB }, -7, 7, -15, -3)
	ctx:rampR("C_SlopeL", -24, -12, 4, 10, mossB)
	ctx:row("C_MidBark", -12, 14, 4, 8, { heartwood, barkMid }, 13, false)
	ctx:row("C_MidMoss", -12, 14, 8, 10, { mossA, mossB }, 13, false)
	ctx:rampL("C_SlopeR", 14, 24, 4, 10, mossB)
	-- Upper shelf mushroom terrace (climbable via 2-stud steps!)
	ctx:stairsR("C_TopSteps", -10, 5.0, 10, 12, 3, 2.0, { fungusGold, mossA })
	ctx:row("C_Crown", 5, 14, 10, 16, { fungusGold }, 9, false)

	-- Right twig bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.0, { barkMid, mossA })

	-- Right Island: Splintered Hollow Log Ramp climbing straight up to a Giant Fallen Acorn!
	ctx:islandBase("R_Log", 38, 110, 4, { barkDark, barkMid, heartwood }, { mossA, mossB })
	ctx:rampR("R_LogRamp1", 42, 60, 4, 12, barkMid)
	ctx:row("R_LogDeck1", 60, 78, 4, 10, { heartwood }, 18, false)
	ctx:row("R_LogMoss1", 60, 78, 10, 12, { mossB, mossA }, 9, false)
	ctx:rampR("R_LogRamp2", 66, 78, 12, 18, barkMid)
	-- Giant Fallen Acorn at right flank!
	ctx:row("R_AcornNut", 78, 96, 4, 20, { acornNut, heartwood }, 9, false)
	ctx:row("R_AcornCap", 96, 105, 4, 22, { barkDark }, 9, false)
	ctx:box("R_AcornStem", 105, 109, 11, 15, barkMid)
end

-- ==========================================================
-- 2. KITCHEN COUNTER (เขียงครัว ชีสรู & แกนแอปเปิล)
-- Butcher-block counter, Giant Swiss Cheese wedge with holes, Bitten Apple Core & Sliced Bread!
-- ==========================================================
local function buildKitchenCounter(ctx: BuilderCtx)
	local woodLight = Color3.fromRGB(214, 172, 118)
	local woodWarm = Color3.fromRGB(178, 132, 84)
	local woodDark = Color3.fromRGB(142, 98, 58)
	local cheeseA = Color3.fromRGB(250, 208, 54)
	local cheeseB = Color3.fromRGB(234, 184, 36)
	local porcelain = Color3.fromRGB(242, 244, 248)
	local saucerRim = Color3.fromRGB(186, 208, 226)
	local appleRed = Color3.fromRGB(218, 44, 42)
	local appleFlesh = Color3.fromRGB(248, 238, 198)
	local appleSeed = Color3.fromRGB(78, 48, 32)
	local crustCol = Color3.fromRGB(176, 112, 52)
	local crumbCol = Color3.fromRGB(242, 222, 174)
	local butterCol = Color3.fromRGB(252, 228, 98)

	-- Left Island: Butcher block + Giant Climbable Swiss Cheese Wedge with real shoot-through holes!
	ctx:islandBase("L_Board", -110, -38, 4, { woodWarm, woodDark }, { woodLight, woodWarm })
	-- Swiss cheese block with 2 open cheese holes + smooth climbable cheese wedge ramp on the right!
	ctx:row("L_CheeseBotL", -104, -90, 4, 12, { cheeseA }, 14, false)
	ctx:row("L_CheeseBotM", -80, -64, 4, 12, { cheeseB }, 16, false)
	-- Open cheese hole #1 at (-90..-80, Y=4..12)!
	ctx:row("L_CheeseMid", -104, -64, 12, 18, { cheeseA, cheeseB }, 13, false)
	-- Open cheese hole #2 at (-94..-84, Y=18..23)!
	ctx:box("L_CheeseTopL", -104, -94, 18, 24, cheeseB)
	ctx:box("L_CheeseTopR", -84, -74, 18, 24, cheeseA)
	ctx:row("L_CheeseCap", -104, -74, 24, 26, { cheeseA }, 15, false)
	-- Smooth fully-supported cheese wedge slopes from Y=4 -> Y=18 -> Y=24 (zero overhang!)
	ctx:rampL("L_CheeseRamp1", -64, -42, 4, 18, cheeseA)
	ctx:rampL("L_CheeseRamp2", -74, -64, 18, 24, cheeseB)

	-- Left wooden chopstick bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { woodLight, woodWarm })

	-- Center Island: Ceramic Saucer + Giant Bitten Red Apple Core (climbable!)
	ctx:islandBase("C_Saucer", -26, 26, 4, { woodDark, woodWarm }, { porcelain, saucerRim })
	-- Bottom red apple base with climbable apple-slice steps
	ctx:stairsR("C_AppleStepsL", -24, 4.5, 4, 6, 2, 2.0, { appleRed, appleFlesh })
	ctx:row("C_AppleBot", -15, 15, 4, 10, { appleRed }, 15, false)
	ctx:stairsL("C_AppleStepsR", 24, 4.5, 4, 6, 2, 2.0, { appleRed, appleFlesh })
	-- Narrower bitten pale-yellow apple core with flush brown seeds!
	ctx:box("C_CoreLow", -9, 9, 10, 14, appleFlesh)
	ctx:box("C_CoreMidL", -8, -2, 14, 18, appleFlesh)
	ctx:box("C_Seed1", -2, 0, 14, 18, appleSeed)
	ctx:box("C_CoreMidM", 0, 2, 14, 18, appleFlesh)
	ctx:box("C_Seed2", 2, 4, 14, 18, appleSeed)
	ctx:box("C_CoreMidR", 4, 8, 14, 18, appleFlesh)
	ctx:box("C_CoreHi", -10, 10, 18, 22, appleFlesh)
	-- Top red apple crown + brown stem + green leaf!
	ctx:row("C_AppleCrown", -16, 16, 22, 27, { appleRed }, 16, false)
	ctx:box("C_AppleStem", -2, 2, 27, 32, woodDark)
	ctx:box("C_AppleLeaf", 2, 9, 29, 32, Color3.fromRGB(72, 178, 68))

	-- Right silver butter-knife bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.0, { Color3.fromRGB(196, 204, 214), Color3.fromRGB(164, 172, 184) })

	-- Right Island: Sliced Crusty Bread Loaf (climbable crumb stairs) & Melting Yellow Butter Pat!
	ctx:islandBase("R_Board", 38, 110, 4, { woodWarm, woodDark }, { woodLight, woodWarm })
	-- Climbable bread slices rising from left (Y=4) to loaf top (Y=20)
	ctx:stairsR("R_BreadSlices", 42, 6.0, 4, 6, 6, 2.0, { crumbCol, crustCol })
	-- Main crusty bread loaf body with oven-arch hollow!
	ctx:box("R_LoafPillarL", 78, 84, 4, 14, crumbCol)
	ctx:box("R_LoafPillarR", 94, 104, 4, 14, crustCol)
	ctx:row("R_LoafBody", 78, 104, 14, 18, { crumbCol }, 13, false)
	ctx:row("R_LoafCrust", 76, 106, 18, 21, { crustCol }, 15, false)
	-- Melting golden butter pat on top of the warm bread!
	ctx:row("R_ButterPat", 82, 98, 21, 24, { butterCol }, 16, false)
end

-- ==========================================================
-- 3. PICNIC BLANKET (ผ้าปูปิกนิก แตงโม & แซนด์วิช)
-- Red/white checkered Lego blanket, Giant Club Sandwich, Watermelon Slice & Frosted Cupcake!
-- ==========================================================
local function buildPicnicBlanket(ctx: BuilderCtx)
	local clothRed = Color3.fromRGB(214, 58, 58)
	local clothWhite = Color3.fromRGB(246, 242, 234)
	local wickerA = Color3.fromRGB(178, 132, 76)
	local wickerB = Color3.fromRGB(148, 104, 56)
	local toastCol = Color3.fromRGB(216, 162, 92)
	local lettuceCol = Color3.fromRGB(86, 192, 74)
	local tomatoCol = Color3.fromRGB(224, 52, 44)
	local cheddarCol = Color3.fromRGB(250, 196, 44)
	local stickCol = Color3.fromRGB(228, 192, 134)
	local rindDark = Color3.fromRGB(44, 138, 58)
	local rindLight = Color3.fromRGB(184, 228, 148)
	local melonRed = Color3.fromRGB(234, 64, 76)
	local seedBlack = Color3.fromRGB(34, 34, 38)
	local cupTan = Color3.fromRGB(214, 174, 122)
	local icingPink = Color3.fromRGB(248, 146, 184)
	local icingLight = Color3.fromRGB(255, 196, 218)

	-- Left Island: Red/white checkered cloth + Giant Climbable Double-Decker Club Sandwich!
	ctx:islandBase("L_Cloth", -110, -38, 4, { wickerA, wickerB }, { clothRed, clothWhite })
	-- Stepped sandwich layers staggered right-to-left so every ingredient forms a 2.5-stud climbable step!
	ctx:row("L_Bread1", -104, -46, 4, 7, { toastCol }, 14, false)
	ctx:row("L_Lettuce", -102, -52, 7, 9.5, { lettuceCol }, 12, false)
	ctx:row("L_Tomato", -100, -58, 9.5, 12, { tomatoCol }, 14, false)
	ctx:row("L_BreadMid", -98, -64, 12, 14.5, { toastCol }, 12, false)
	ctx:row("L_Cheese", -96, -70, 14.5, 17, { cheddarCol }, 13, false)
	ctx:row("L_BreadTop", -96, -74, 17, 20, { toastCol }, 11, false)
	-- Giant cocktail toothpick + green pimento olive on top!
	ctx:box("L_Pick", -86, -84, 20, 29, stickCol)
	ctx:disc("L_Olive", -85, 26, 5.6, Color3.fromRGB(118, 168, 56))

	-- Left popsicle-stick bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { stickCol })

	-- Center Island: Giant Bitten Watermelon Wedge (bite-stepped on both sides to climb!)
	ctx:islandBase("C_Cloth", -26, 26, 4, { wickerB, wickerA }, { clothWhite, clothRed })
	ctx:row("C_RindOuter", -25, 25, 4, 6.5, { rindDark }, 12, false)
	ctx:row("C_RindInner", -23, 23, 6.5, 8.5, { rindLight }, 12, false)
	-- Juicy crimson melon flesh with black seeds embedded flush at Z = 0!
	ctx:row("C_Melon1", -20, 20, 8.5, 12.5, { melonRed, melonRed, seedBlack, melonRed }, 5, false)
	ctx:row("C_Melon2", -15, 15, 12.5, 16.5, { melonRed, seedBlack, melonRed }, 5, false)
	ctx:row("C_Melon3", -10, 10, 16.5, 20.5, { melonRed, melonRed, seedBlack }, 5, false)
	ctx:row("C_MelonPeak", -5, 5, 20.5, 23.5, { melonRed }, 10, false)

	-- Right popsicle-stick bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.0, { stickCol })

	-- Right Island: Giant Frosted Strawberry Cupcake with climbable icing swirls & cherry top!
	ctx:islandBase("R_Cloth", 38, 110, 4, { wickerA, wickerB }, { clothRed, clothWhite })
	ctx:rampR("R_CrumbRamp", 42, 58, 4, 12, cupTan)
	ctx:row("R_CupLow", 58, 100, 4, 10, { cupTan }, 14, false)
	ctx:row("R_CupHi", 56, 102, 10, 14, { cupTan, wickerA }, 9, false)
	-- Swirled pink frosting tiers (2.5-stud climbable steps!)
	ctx:row("R_Icing1", 54, 104, 14, 17, { icingPink, icingLight }, 10, false)
	ctx:row("R_Icing2", 62, 98, 17, 20, { icingLight, icingPink }, 9, false)
	ctx:row("R_Icing3", 70, 92, 20, 23, { icingPink }, 11, false)
	ctx:disc("R_Cherry", 81, 26, 6.4, clothRed)
end

-- ==========================================================
-- 4. GARDEN POTS (กระถางดินเผา พลั่ว & หอยทาก)
-- Tipped Terracotta Flower Pot, Giant Spiral Snail Shell, Garden Trowel Ramp & Sunflower!
-- ==========================================================
local function buildGardenPots(ctx: BuilderCtx)
	local soilDark = Color3.fromRGB(92, 66, 46)
	local soilRich = Color3.fromRGB(118, 84, 58)
	local grassA = Color3.fromRGB(68, 162, 64)
	local grassB = Color3.fromRGB(92, 184, 76)
	local clayA = Color3.fromRGB(196, 104, 64)
	local clayDark = Color3.fromRGB(162, 82, 48)
	local shellGold = Color3.fromRGB(214, 164, 82)
	local shellBrown = Color3.fromRGB(138, 92, 52)
	local steelA = Color3.fromRGB(168, 176, 186)
	local handleWood = Color3.fromRGB(184, 132, 74)
	local petalYellow = Color3.fromRGB(250, 206, 42)

	-- Left Island: Tipped Giant Terracotta Flower Pot spilling climbable compost steps!
	ctx:islandBase("L_Bed", -110, -38, 4, { soilDark, soilRich }, { grassA, grassB })
	-- Spilled compost steps climbing right-to-left up onto the tipped pot!
	ctx:stairsL("L_SpillSoil", -42, 5.0, 4, 6, 5, 2.0, { soilRich, grassA })
	-- Tipped terracotta pot body with hollow pot interior arch!
	ctx:box("L_PotWallL", -104, -94, 4, 18, clayDark)
	ctx:box("L_PotWallR", -76, -67, 4, 18, clayA)
	ctx:row("L_PotRoof", -104, -67, 16, 21, { clayA, clayDark }, 12, false)
	-- Thick terracotta pot collar rim at (-72..-64)
	ctx:box("L_PotRim", -72, -64, 4, 24, clayA)
	-- Bright green seedling sprout growing on top!
	ctx:box("L_SproutStem", -90, -87, 21, 27, grassA)
	ctx:box("L_SproutLeafL", -95, -90, 26, 28, grassB)
	ctx:box("L_SproutLeafR", -87, -82, 27, 29, grassB)

	-- Left wooden plant-label slat bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { handleWood, clayA })

	-- Center Island: Compost Mound + Giant Banded Spiral Snail Shell (climbable!)
	ctx:islandBase("C_Bed", -26, 26, 4, { soilRich, soilDark }, { grassA, grassB })
	ctx:stairsR("C_SnailStepsL", -24, 4.5, 4, 6, 3, 2.0, { soilRich, grassB })
	ctx:stairsL("C_SnailStepsR", 24, 4.5, 4, 6, 3, 2.0, { soilRich, grassB })
	-- Concentric stepped Lego snail shell!
	ctx:row("C_Shell1", -12, 12, 4, 14, { shellBrown, shellGold }, 8, false)
	ctx:row("C_Shell2", -10, 10, 14, 19, { shellGold, shellBrown }, 10, false)
	ctx:row("C_Shell3", -7, 7, 19, 23, { shellBrown }, 14, false)
	ctx:row("C_ShellPeak", -4, 4, 23, 25.5, { shellGold }, 8, false)

	-- Right gap + climb: Giant Garden Trowel Bridge & Ramp!
	ctx:bridge("BridgeR", 26, 38, 4, 2.0, { handleWood })
	ctx:islandBase("R_Bed", 38, 110, 4, { soilDark, soilRich }, { grassA, grassB })
	-- Steel trowel blade forming a smooth climbable ramp right up to the upright flower pot!
	ctx:rampR("R_TrowelBlade", 40, 62, 4, 16, steelA)
	-- Upright Giant Terracotta Pot filled with overflowing mossy soil!
	ctx:row("R_PotBody", 62, 102, 4, 14, { clayDark, clayA }, 13, false)
	ctx:row("R_PotRim", 59, 105, 14, 18, { clayA }, 15, false)
	ctx:row("R_PotSoil", 63, 101, 18, 20.5, { soilRich, grassA }, 12, false)
	-- Sturdy Lego Sunflower rising from the pot!
	ctx:box("R_SunStem", 86, 90, 20.5, 28, grassA)
	ctx:row("R_SunPetals", 80, 96, 28, 31, { petalYellow, shellBrown, petalYellow }, 5.3, false)
end

-- ==========================================================
-- 5. WORKBENCH SHED (โต๊ะช่างไม้ หลอดด้าย & ดินสอยักษ์)
-- Oak workbench, Giant Thread Spool, Sawdust & Steel Hex-Nut Arch, Giant Yellow Pencil Bridge!
-- ==========================================================
local function buildWorkbenchShed(ctx: BuilderCtx)
	local benchA = Color3.fromRGB(178, 136, 88)
	local benchB = Color3.fromRGB(148, 108, 66)
	local pineCol = Color3.fromRGB(222, 186, 128)
	local threadRed = Color3.fromRGB(208, 46, 48)
	local rulerYellow = Color3.fromRGB(246, 202, 44)
	local markBlack = Color3.fromRGB(42, 44, 48)
	local sawdust = Color3.fromRGB(232, 196, 124)
	local steelLight = Color3.fromRGB(168, 174, 184)
	local steelDark = Color3.fromRGB(112, 118, 128)
	local eraserPink = Color3.fromRGB(238, 128, 148)
	local eraserBlue = Color3.fromRGB(78, 138, 204)

	-- Left Island: Pine offcut stairs + Giant Wooden Thread Spool!
	ctx:islandBase("L_Bench", -110, -38, 4, { benchB, benchA }, { pineCol, benchA })
	ctx:stairsL("L_Offcuts", -42, 5.5, 4, 6, 5, 2.0, { pineCol, benchA })
	-- Giant wooden thread spool (bottom flange + wound red thread core + top walkable flange!)
	ctx:row("L_SpoolBot", -104, -69, 4, 8, { benchA }, 17, false)
	ctx:row("L_SpoolThread", -99, -74, 8, 19, { threadRed }, 12, false)
	ctx:row("L_SpoolTop", -104, -69, 19, 23, { benchA, pineCol }, 17, false)

	-- Left Yellow Carpenter Ruler Bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { rulerYellow, rulerYellow, markBlack })

	-- Center Island: Golden Sawdust Slopes + Giant Hollow Steel Hex Nut!
	ctx:islandBase("C_Bench", -26, 26, 4, { benchA, benchB }, { sawdust, pineCol })
	ctx:rampR("C_SawdustL", -25, -13, 4, 12, sawdust)
	ctx:rampL("C_SawdustR", 13, 25, 4, 12, sawdust)
	-- Giant Steel Hex Nut with shoot/crawl-through center bolt hole (-6..+6, Y=8..17)!
	ctx:box("C_NutBot", -13, 13, 4, 8, steelDark)
	ctx:box("C_NutSideL", -15, -6, 8, 18, steelLight)
	ctx:box("C_NutSideR", 6, 15, 8, 18, steelLight)
	ctx:row("C_NutTop", -13, 13, 18, 23, { steelLight, steelDark }, 13, false)

	-- Right Giant Yellow Hexagonal Pencil Bridge (flush at Y = 4! Pink eraser -> ferrule -> yellow body!)
	ctx:box("PencilEraser", 26, 29, 2, 4, eraserPink)
	ctx:box("PencilFerrule", 29, 31, 2, 4, steelLight)
	ctx:box("PencilShaft", 31, 38, 2, 4, rulerYellow)

	-- Right Island: Sharpened pencil tip landing + Giant Pink/Blue Angled Rubber Eraser Ramp!
	ctx:islandBase("R_Bench", 38, 110, 4, { benchB, benchA }, { pineCol, benchA })
	-- Giant two-tone Pink & Blue Rubber Eraser forming a wide smooth climbable ramp!
	ctx:rampR("R_EraserPink", 44, 68, 4, 16, eraserPink)
	ctx:row("R_EraserMid", 68, 86, 4, 16, { eraserPink }, 18, false)
	ctx:rampR("R_EraserBlueRamp", 74, 86, 16, 22, eraserBlue)
	ctx:row("R_EraserBlueTop", 86, 104, 4, 22, { eraserBlue, steelDark }, 18, false)
end

-- ==========================================================
-- 6. STUDY DESK (โต๊ะเขียนหนังสือ สมุดเปิด & คีย์บอร์ด)
-- Stacked Textbooks, Giant Ceramic Mug Arch, Giant Open Book Page Ramps & Tactile Keycaps!
-- ==========================================================
local function buildStudyDesk(ctx: BuilderCtx)
	local deskDark = Color3.fromRGB(116, 82, 56)
	local deskMid = Color3.fromRGB(146, 106, 74)
	local deskTop = Color3.fromRGB(184, 142, 102)
	local bookGreen = Color3.fromRGB(46, 142, 98)
	local bookBlue = Color3.fromRGB(52, 108, 192)
	local bookRed = Color3.fromRGB(198, 56, 62)
	local pageCream = Color3.fromRGB(246, 242, 226)
	local mugTeal = Color3.fromRGB(64, 168, 176)
	local rulerBlue = Color3.fromRGB(112, 192, 242)
	local markerLime = Color3.fromRGB(148, 226, 74)
	local kbCase = Color3.fromRGB(72, 78, 88)
	local keyCream = Color3.fromRGB(234, 230, 216)
	local keyMint = Color3.fromRGB(116, 210, 176)
	local keyEsc = Color3.fromRGB(238, 92, 48)

	-- Left Island: Staircase stack of Giant Hardcover Textbooks + Hollow Handle Mug!
	ctx:islandBase("L_Desk", -110, -38, 4, { deskDark, deskMid }, { deskTop })
	ctx:row("L_Book1", -104, -44, 4, 8, { bookGreen, pageCream, bookGreen }, 20, false)
	ctx:row("L_Book2", -104, -54, 8, 12, { bookBlue, pageCream, bookBlue }, 17, false)
	ctx:row("L_Book3", -104, -64, 12, 16, { bookRed, pageCream }, 20, false)
	-- Giant ceramic mug on top of book stack (with hollow handle arch!)
	ctx:box("L_MugHandle", -74, -68, 16, 25, mugTeal)
	ctx:row("L_MugBody", -100, -78, 16, 29, { mugTeal }, 11, false)
	ctx:box("L_MugHandleTop", -78, -68, 24, 27, mugTeal)

	-- Left plastic ruler bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { rulerBlue })

	-- Center Island: Giant Open Hardcover Book (2 smooth paper-page WedgePart ramps meeting at center spine!)
	ctx:islandBase("C_Desk", -26, 26, 4, { deskMid, deskDark }, { deskTop })
	ctx:row("C_BookCover", -25, 25, 4, 6.5, { bookBlue }, 16, false)
	-- Left page rises from spine (0, Y=6.5) up to left margin (-24, Y=17) & flat lip
	ctx:rampL("C_PageLeft", -20, -1, 6.5, 16.5, pageCream)
	ctx:box("C_PageLipL", -25, -20, 6.5, 16.5, pageCream)
	ctx:box("C_Spine", -1, 1, 6.5, 8.5, bookRed)
	-- Right page rises from spine (0, Y=6.5) up to right margin (+24, Y=17) & flat lip
	ctx:rampR("C_PageRight", 1, 20, 6.5, 16.5, pageCream)
	ctx:box("C_PageLipR", 20, 25, 6.5, 16.5, pageCream)

	-- Right highlighter marker bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.0, { markerLime, kbCase, markerLime })

	-- Right Island: Giant Mechanical Keyboard with stepped climbable Lego Keycaps & orange ESC peak!
	ctx:islandBase("R_Desk", 38, 110, 4, { deskDark, deskMid }, { deskTop })
	ctx:row("R_KbCase1", 42, 106, 4, 8, { kbCase }, 16, false)
	ctx:row("R_KeyRow1", 44, 56, 8, 11, { keyMint }, 12, false)
	ctx:row("R_KbCase2", 56, 106, 8, 12, { kbCase }, 16, false)
	ctx:row("R_KeyRow2", 58, 72, 12, 15, { keyCream }, 7, false)
	ctx:row("R_KbCase3", 72, 106, 12, 16, { kbCase }, 17, false)
	ctx:row("R_KeyRow3", 74, 90, 16, 19, { keyCream, keyMint }, 8, false)
	ctx:box("R_KbCase4", 90, 106, 16, 20, kbCase)
	ctx:box("R_EscKey", 92, 104, 20, 24, keyEsc)
end

-- ==========================================================
-- 7. KIDS SANDBOX (กระบะทราย ปราสาททราย & ถังของเล่น)
-- Molded Sandcastle Gate, Tipped Blue Beach Bucket, Red Toy Shovel Ramp & ABC Toy Blocks!
-- ==========================================================
local function buildKidsSandbox(ctx: BuilderCtx)
	local sandDeep = Color3.fromRGB(204, 164, 98)
	local sandMid = Color3.fromRGB(226, 188, 118)
	local sandBright = Color3.fromRGB(242, 208, 138)
	local woodRim = Color3.fromRGB(168, 116, 68)
	local bucketBlue = Color3.fromRGB(48, 142, 232)
	local bucketRim = Color3.fromRGB(244, 248, 252)
	local shovelRed = Color3.fromRGB(228, 52, 46)
	local toyYellow = Color3.fromRGB(250, 206, 38)
	local toyGreen = Color3.fromRGB(58, 186, 78)

	-- Left Island: Molded Lego Sandcastle with gate arch, sand ramp & battlements!
	ctx:islandBase("L_Sand", -110, -38, 4, { woodRim, sandDeep }, { sandBright, sandMid })
	ctx:rampL("L_DuneRamp", -62, -40, 4, 14, sandMid)
	-- Sandcastle walls with open crawl-through gate arch (-88..-74, Y=4..13)
	ctx:box("L_CastleWallL", -104, -88, 4, 16, sandMid)
	ctx:box("L_CastleWallR", -74, -62, 4, 16, sandMid)
	ctx:row("L_CastleDeck", -104, -62, 14, 18, { sandBright }, 14, false)
	-- Turrets + red toy flag!
	ctx:box("L_TurretL", -104, -92, 18, 25, sandMid)
	ctx:box("L_TurretR", -74, -62, 18, 24, sandMid)
	ctx:box("L_FlagPole", -99, -97, 25, 31, bucketRim)
	ctx:box("L_Flag", -97, -91, 28, 31, shovelRed)

	-- Left green plastic toy-track bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { toyGreen })

	-- Center Island: Tipped Sky-Blue Plastic Beach Bucket with sand slopes & hollow mouth!
	ctx:islandBase("C_Sand", -26, 26, 4, { sandDeep, woodRim }, { sandBright, sandMid })
	ctx:rampR("C_SandL", -25, -14, 4, 12, sandMid)
	ctx:rampL("C_SandR", 14, 25, 4, 12, sandMid)
	-- Hollow tipped blue bucket (open mouth -7..+7, Y=6..15!)
	ctx:box("C_BuckBot", -14, 14, 4, 6.5, bucketBlue)
	ctx:box("C_BuckL", -15, -7, 6.5, 17, bucketBlue)
	ctx:box("C_BuckR", 7, 15, 6.5, 17, bucketRim)
	ctx:row("C_BuckTop", -15, 15, 17, 21.5, { bucketBlue, bucketRim }, 15, false)

	-- Right Bright-Red Toy Shovel Handle Bridge + Angled Scoop Ramp!
	ctx:bridge("BridgeR", 26, 38, 4, 2.0, { shovelRed })
	ctx:islandBase("R_Sand", 38, 110, 4, { woodRim, sandDeep }, { sandBright, sandMid })
	ctx:rampR("R_ShovelScoop", 40, 62, 4, 15, shovelRed)
	-- Giant stacked colorful ABC toy blocks (stepped pyramid!)
	ctx:box("R_BlockBlue", 62, 78, 4, 15, bucketBlue)
	ctx:box("R_BlockYellow", 78, 94, 4, 15, toyYellow)
	ctx:box("R_BlockGreen", 94, 106, 4, 15, toyGreen)
	ctx:box("R_BlockTop1", 70, 86, 15, 22, shovelRed)
	ctx:box("R_BlockTop2", 86, 100, 15, 25, toyYellow)
end

-- ==========================================================
-- 8. BATHROOM SINK (อ่างฟองสบู่ ฟองน้ำ & เป็ดยางยักษ์)
-- Porcelain Tiles, Porous Yellow Sponge, Pink Soap Ramp, Giant Rubber Ducky & Toothbrush Bridges!
-- ==========================================================
local function buildBathroomSink(ctx: BuilderCtx)
	local tileWhite = Color3.fromRGB(236, 244, 248)
	local tileAqua = Color3.fromRGB(168, 218, 232)
	local tileDeep = Color3.fromRGB(116, 176, 198)
	local soapPink = Color3.fromRGB(246, 154, 182)
	local spongeA = Color3.fromRGB(248, 214, 62)
	local spongeB = Color3.fromRGB(230, 188, 40)
	local foamWhite = Color3.fromRGB(250, 252, 255)
	local duckYellow = Color3.fromRGB(252, 212, 34)
	local duckGold = Color3.fromRGB(234, 186, 24)
	local beakOrange = Color3.fromRGB(244, 122, 32)
	local eyeBlack = Color3.fromRGB(32, 36, 42)
	local mintCol = Color3.fromRGB(82, 212, 176)
	local towelLav = Color3.fromRGB(166, 142, 218)

	-- Left Island: Porcelain sink rim + Smooth Pink Soap Bar Ramp + Giant Porous Yellow Bath Sponge!
	ctx:islandBase("L_Tile", -110, -38, 4, { tileDeep, tileAqua }, { tileWhite, tileAqua })
	ctx:rampL("L_SoapRamp", -62, -42, 4, 14, soapPink)
	-- Porous Yellow Sponge with 2 open sponge-pore holes!
	ctx:row("L_SpongeBot", -104, -62, 4, 10, { spongeA, spongeB }, 14, false)
	ctx:box("L_SpongeP1", -104, -94, 10, 17, spongeB)
	ctx:box("L_SpongeP2", -85, -75, 10, 17, spongeA)
	ctx:box("L_SpongeP3", -68, -62, 10, 17, spongeB)
	ctx:row("L_SpongeTop", -104, -62, 17, 22, { spongeA, foamWhite, spongeA }, 14, false)

	-- Left Giant Mint Toothbrush Bridge (mint handle + white/blue bristles flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.2, { mintCol, mintCol, foamWhite, tileAqua })

	-- Center Island: Bubble Foam Base + Giant Classic Yellow Lego Rubber Ducky!
	ctx:islandBase("C_Foam", -26, 26, 4, { tileAqua, tileDeep }, { foamWhite, tileWhite })
	-- Climbable duck tail & back from left, chest & beak on right!
	ctx:stairsR("C_DuckTail", -23, 5.0, 4, 7, 3, 2.5, { foamWhite, duckYellow })
	ctx:row("C_DuckBody", -8, 14, 4, 14, { duckYellow }, 11, false)
	ctx:row("C_DuckWing", -10, 6, 14, 17.5, { duckGold }, 16, false)
	-- Duck head, eye & orange bill!
	ctx:row("C_DuckHead1", 4, 17, 14, 21, { duckYellow }, 13, false)
	ctx:box("C_DuckHeadL", 4, 12, 21, 25, duckYellow)
	ctx:box("C_DuckEye", 12, 14.5, 21, 23.5, eyeBlack)
	ctx:box("C_DuckHeadR", 14.5, 17, 21, 25, duckYellow)
	ctx:row("C_DuckCrown", 6, 16, 25, 27, { duckYellow }, 10, false)
	ctx:box("C_DuckBill", 17, 24, 18, 21.5, beakOrange)

	-- Right Giant Pink Toothbrush Bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.2, { foamWhite, soapPink, soapPink })

	-- Right Island: Squeezed Toothpaste Tube Ramp + Folded Lavender Bath Towel Steps!
	ctx:islandBase("R_Tile", 38, 110, 4, { tileDeep, tileAqua }, { tileWhite, tileAqua })
	ctx:box("R_PasteCap", 41, 46, 4, 8.5, tileDeep)
	ctx:rampR("R_PasteTube", 46, 76, 4, 17, foamWhite)
	ctx:row("R_Towel1", 76, 106, 4, 15, { towelLav, foamWhite }, 15, false)
	ctx:row("R_Towel2", 78, 106, 15, 20, { towelLav }, 14, false)
	ctx:row("R_Towel3", 86, 106, 20, 24, { foamWhite, towelLav }, 10, false)
end

-- ==========================================================
-- 9. VEGETABLE PATCH (แปลงผักยักษ์ ฟักทองโพรง & แครอท)
-- Hollow Carved Orange Pumpkin, Layered Cabbage Leaf Hill & Giant Climbable Orange Carrot!
-- ==========================================================
local function buildVegetablePatch(ctx: BuilderCtx)
	local furrowDark = Color3.fromRGB(86, 60, 40)
	local furrowMid = Color3.fromRGB(112, 78, 52)
	local leafDark = Color3.fromRGB(48, 136, 54)
	local leafMid = Color3.fromRGB(76, 174, 68)
	local leafLime = Color3.fromRGB(132, 210, 88)
	local pumpA = Color3.fromRGB(238, 118, 32)
	local pumpB = Color3.fromRGB(214, 94, 24)
	local crateWood = Color3.fromRGB(172, 128, 76)
	local carrotA = Color3.fromRGB(244, 112, 28)
	local carrotB = Color3.fromRGB(224, 92, 22)

	-- Left Island: Giant Hollow Orange Pumpkin with crawl-through arch & vine steps!
	ctx:islandBase("L_Patch", -110, -38, 4, { furrowDark, furrowMid }, { leafDark, leafMid })
	ctx:stairsL("L_VineSteps", -40, 5.0, 4, 6, 5, 2.2, { leafMid, pumpA })
	-- Hollow pumpkin body (open carved archway -88..-72, Y=4..15!)
	ctx:row("L_PumpL", -104, -88, 4, 17, { pumpB, pumpA }, 8, false)
	ctx:row("L_PumpR", -72, -60, 4, 17, { pumpA, pumpB }, 6, false)
	ctx:row("L_PumpShoulder", -102, -60, 17, 22, { pumpA, pumpB, pumpA }, 8, false)
	ctx:row("L_PumpTop", -96, -66, 22, 25, { pumpB, pumpA }, 10, false)
	ctx:box("L_PumpStem", -83, -78, 25, 31, leafDark)
	ctx:box("L_PumpVine", -78, -72, 28, 30.5, leafMid)

	-- Left garden crate slat bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { crateWood })

	-- Center Island: Giant Layered Green Cabbage / Lettuce Hill (climbable from both sides!)
	ctx:islandBase("C_Patch", -26, 26, 4, { furrowMid, furrowDark }, { leafDark, leafMid })
	ctx:row("C_Cab1", -23, 23, 4, 8, { leafDark, leafMid }, 11.5, false)
	ctx:row("C_Cab2", -18, 18, 8, 12, { leafMid, leafLime }, 12, false)
	ctx:row("C_Cab3", -13, 13, 12, 16, { leafLime, leafMid }, 13, false)
	ctx:row("C_Cab4", -8, 8, 16, 20, { leafLime }, 16, false)

	-- Right garden crate slat bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.0, { crateWood })

	-- Right Island: Giant Angled Orange Carrot Ramp rising to lush green carrot tops!
	ctx:islandBase("R_Patch", 38, 110, 4, { furrowDark, furrowMid }, { leafDark, leafMid })
	ctx:rampR("R_CarrotTip", 42, 66, 4, 14, carrotA)
	ctx:row("R_CarrotBase1", 66, 92, 4, 14, { carrotB, carrotA }, 13, false)
	ctx:rampR("R_CarrotUpper", 66, 88, 14, 22, carrotA)
	ctx:row("R_CarrotShoulder", 88, 98, 4, 23, { carrotB }, 10, false)
	-- Lush leafy green carrot-top foliage!
	ctx:row("R_CarrotGreens1", 98, 108, 4, 26, { leafDark, leafMid }, 10, false)
	ctx:row("R_CarrotGreens2", 94, 108, 26, 30, { leafMid, leafLime }, 7, false)
end

-- ==========================================================
-- 10. WORM TERRARIUM (ตู้เลี้ยงหนอน จีโอดม่วง & มอสบอล)
-- Stratified Glass-Tank Earth, Split Purple Amethyst Geode, Cork Arch & Marimo Moss Mound!
-- ==========================================================
local function buildWormTerrarium(ctx: BuilderCtx)
	local gravel = Color3.fromRGB(124, 130, 136)
	local humus = Color3.fromRGB(84, 66, 52)
	local mossDeep = Color3.fromRGB(52, 138, 84)
	local mossBright = Color3.fromRGB(82, 178, 106)
	local basalt = Color3.fromRGB(74, 76, 86)
	local amyDeep = Color3.fromRGB(126, 68, 192)
	local amyMid = Color3.fromRGB(164, 104, 232)
	local amyLight = Color3.fromRGB(208, 162, 250)
	local driftA = Color3.fromRGB(146, 110, 76)
	local driftB = Color3.fromRGB(116, 84, 56)
	local jadeCol = Color3.fromRGB(98, 196, 152)

	-- Left Island: Stratified terrarium earth + Stepped Climbable Purple Amethyst Crystal Geode!
	ctx:islandBase("L_Terr", -110, -38, 4, { gravel, humus }, { mossDeep, mossBright })
	-- Climbable amethyst crystal columns stepping up from right (-44) to tall geode wall (-104)!
	ctx:box("L_Amy1", -52, -42, 4, 7, amyLight)
	ctx:box("L_Amy2", -62, -52, 4, 10, amyMid)
	ctx:box("L_Amy3", -72, -62, 4, 14, amyDeep)
	ctx:box("L_Amy4", -82, -72, 4, 18, amyMid)
	ctx:box("L_Amy5", -92, -82, 4, 23, amyLight)
	ctx:row("L_GeodeShell", -104, -92, 4, 28, { basalt, amyDeep }, 6, false)

	-- Left driftwood bridge (flush at Y = 4!)
	ctx:bridge("BridgeL", -38, -26, 4, 2.0, { driftA, driftB })

	-- Center Island: Cork-Bark Tunnel Arch + Giant Round Marimo Moss Dome!
	ctx:islandBase("C_Terr", -26, 26, 4, { humus, gravel }, { mossDeep, mossBright })
	ctx:stairsR("C_CorkStepsL", -24, 5.0, 4, 6.5, 2, 2.5, { driftA, mossBright })
	ctx:stairsL("C_CorkStepsR", 24, 5.0, 4, 6.5, 2, 2.5, { driftA, mossBright })
	-- Hollow cork-bark arch (-7..+7, Y=4..12 open!)
	ctx:box("C_CorkL", -14, -7, 4, 13, driftB)
	ctx:box("C_CorkR", 7, 14, 4, 13, driftB)
	ctx:row("C_Marimo1", -15, 15, 13, 17, { mossDeep, mossBright }, 10, false)
	ctx:row("C_Marimo2", -11, 11, 17, 21, { mossBright, mossDeep }, 11, false)
	ctx:row("C_Marimo3", -6, 6, 21, 24, { mossBright }, 12, false)

	-- Right driftwood bridge (flush at Y = 4!)
	ctx:bridge("BridgeR", 26, 38, 4, 2.0, { driftA, driftB })

	-- Right Island: Climbable Driftwood Root Ramp + Basking Slate Shelf & Jade Succulent!
	ctx:islandBase("R_Terr", 38, 110, 4, { gravel, humus }, { mossDeep, mossBright })
	ctx:rampR("R_DriftRamp1", 42, 62, 4, 13, driftA)
	ctx:row("R_SlateMid", 62, 82, 4, 13, { basalt, gravel }, 10, false)
	ctx:rampR("R_DriftRamp2", 70, 82, 13, 19, driftB)
	ctx:row("R_SlateTop", 82, 106, 4, 19, { basalt, gravel }, 12, false)
	-- Giant Jade Succulent Rosette on top of the basking slate!
	ctx:row("R_Succ1", 86, 104, 19, 22, { jadeCol }, 9, false)
	ctx:row("R_Succ2", 90, 100, 22, 25, { mossBright, jadeCol }, 5, false)
end

local BUILDERS: { [string]: (BuilderCtx) -> () } = {
	rotten_log = buildRottenLog,
	kitchen_counter = buildKitchenCounter,
	picnic_blanket = buildPicnicBlanket,
	garden_pots = buildGardenPots,
	workbench_shed = buildWorkbenchShed,
	study_desk = buildStudyDesk,
	kids_sandbox = buildKidsSandbox,
	bathroom_sink = buildBathroomSink,
	vegetable_patch = buildVegetablePatch,
	worm_terrarium = buildWormTerrarium,
}

function LegoMapBuilders.has(mapId: string?): boolean
	return mapId ~= nil and BUILDERS[mapId] ~= nil
end

function LegoMapBuilders.build(parent: Instance, mapId: string, isPreview: boolean?): boolean
	local fn = BUILDERS[mapId]
	if not fn then
		return false
	end
	local ctx = createCtx(parent, isPreview == true)
	fn(ctx)
	return true
end

-- Populate a UI ViewportFrame with the ACTUAL 3D built map (both 10 Non-Lego Styles & 10 Lego Maps!)
function LegoMapBuilders.populateViewport(vp: ViewportFrame, mapDef: any)
	vp:ClearAllChildren()
	local isCyber = (mapDef.id == "style_neon_cyberpunk")
	vp.BackgroundColor3 = mapDef.swatchBg or Color3.fromRGB(132, 196, 244)
	vp.Ambient = if isCyber then Color3.fromRGB(122, 134, 178) else Color3.fromRGB(186, 194, 206)
	vp.LightColor = if isCyber then Color3.fromRGB(168, 236, 255) else Color3.fromRGB(255, 250, 238)
	vp.LightDirection = Vector3.new(-0.35, -0.85, -0.45)

	local cam = Instance.new("Camera")
	cam.FieldOfView = 16
	-- Exact framing of X=[-112..+112], Y=[-28..+36] across desktop & mobile card aspects!
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 5, 365), Vector3.new(0, 5, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam

	local model = Instance.new("Model")
	model.Name = "MapPreview_" .. tostring(mapDef.id)

	local isStyleMap = StyleMapBuilders.has(mapDef.id)
	if isStyleMap then
		StyleMapBuilders.build(model, mapDef.id, true)
	elseif not LegoMapBuilders.build(model, mapDef.id, true) then
		local fallback = Instance.new("Part")
		fallback.Size = Vector3.new(210, 24, D)
		fallback.CFrame = CFrame.new(0, -6, 0)
		fallback.Color = mapDef.swatchBody or Color3.fromRGB(120, 92, 66)
		fallback.Material = Enum.Material.SmoothPlastic
		fallback.Anchored = true
		fallback.Parent = model
	end

	-- Water surface slab at Y = -22..-34 so players clearly see the 3 islands & water color!
	local water = Instance.new("Part")
	water.Name = "PreviewWater"
	water.Size = Vector3.new(270, 14, D + 6)
	water.CFrame = CFrame.new(0, -29, -2)
	water.Color = mapDef.waterColor or Color3.fromRGB(42, 158, 228)
	water.Material = Enum.Material.SmoothPlastic
	water.TopSurface = Enum.SurfaceType.Smooth
	water.BottomSurface = Enum.SurfaceType.Smooth
	water.Transparency = 0.14
	water.Anchored = true
	water.Parent = model

	if isStyleMap then
		StyleMapBuilders.populatePreviewBackdrop(model, mapDef)
	else
		-- Tiny blocky white clouds in the sky background of Lego preview cards
		for _, c in { { -68, 30 }, { 4, 34 }, { 72, 29 } } do
			local cl = Instance.new("Part")
			cl.Size = Vector3.new(26, 5, 4)
			cl.CFrame = CFrame.new(c[1], c[2], -26)
			cl.Color = Color3.fromRGB(248, 250, 255)
			cl.Material = Enum.Material.SmoothPlastic
			cl.Anchored = true
			cl.Parent = model

			local clTop = Instance.new("Part")
			clTop.Size = Vector3.new(15, 4, 4)
			clTop.CFrame = CFrame.new(c[1] - 2, c[2] + 4.2, -26)
			clTop.Color = Color3.fromRGB(248, 250, 255)
			clTop.Material = Enum.Material.SmoothPlastic
			clTop.Anchored = true
			clTop.Parent = model
		end
	end

	model.Parent = vp
end

return LegoMapBuilders
