-- Shared Worm-Scale Flush Lego Brick Map Builder (Kitchen Counter) for Server & Client 3D preview.
-- Rules enforced on EVERY brick:
--   1) 100% Worm-Scale perspective: butcher block, Swiss cheese wedge, bitten apple core & sliced bread!
--   2) 100% Flush Single-Layer Z-Plane: every playable & landmark brick sits at Z = Config.PLANE_Z (0)
--   2) 100% Flush Single-Layer Z-Plane: every playable & landmark brick sits at Z = Config.PLANE_Z (0)
--      with uniform World-Z depth D = Config.ISLAND_THICKNESS_Z (10 studs). Zero floating off-plane decor!
--   3) 100% Climbable & Destructible: bridges sit flush at Y = 4 with island decks, elevated tiers use
--      2.0-stud Lego brick stairs and smooth WedgePart ramps so crawling worms can climb, and every part
--      is CanCollide=true & CanQuery=true so GeometryService:SubtractAsync carves clean circular craters.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MossySurfaceStyle = require(ReplicatedStorage.Shared.MossySurfaceStyle)
local StyleMapBuilders = require(ReplicatedStorage.Shared.StyleMapBuilders)
local MatchMapBuilders = require(ReplicatedStorage.Shared.MatchMapBuilders)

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
-- 1. KITCHEN COUNTER (เขียงครัว ชีสรู & แกนแอปเปิล)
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

local BUILDERS: { [string]: (BuilderCtx) -> () } = {
	kitchen_counter = buildKitchenCounter,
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

-- Populate a UI ViewportFrame with the ACTUAL 3D built map (5 Non-Lego Styles & Kitchen Counter Lego Map!)
function LegoMapBuilders.populateViewport(vp: ViewportFrame, mapDef: any)
	vp:ClearAllChildren()
	vp.BackgroundColor3 = mapDef.swatchBg or Color3.fromRGB(132, 196, 244)
	vp.Ambient = Color3.fromRGB(186, 194, 206)
	vp.LightColor = Color3.fromRGB(255, 250, 238)
	vp.LightDirection = Vector3.new(-0.35, -0.85, -0.45)

	local halfW = mapDef.arenaHalfWidth or 112
	local focusY = mapDef.previewFocusY or 6
	local cam = Instance.new("Camera")
	cam.FieldOfView = 16
	-- Exact framing of X=[-halfW..+halfW] across desktop & mobile card aspects!
	cam.CFrame = CFrame.lookAt(Vector3.new(0, focusY, math.max(365, halfW * 3.18)), Vector3.new(0, focusY, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam

	local model = Instance.new("Model")
	model.Name = "MapPreview_" .. tostring(mapDef.id)

	local isMatchMap = MatchMapBuilders.has(mapDef.id)
	local isStyleMap = StyleMapBuilders.has(mapDef.id)
	if isMatchMap then
		MatchMapBuilders.build(model, mapDef.id, true)
	elseif isStyleMap then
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

	-- Water surface: localized waterZones (e.g. central trench only) OR full ocean slab for island maps!
	if mapDef.waterZones and #mapDef.waterZones > 0 then
		for idx, wz in mapDef.waterZones do
			local w = Instance.new("Part")
			w.Name = "PreviewWaterZone_" .. idx
			w.Size = Vector3.new(wz.x1 - wz.x0, wz.topY - wz.bottomY, D + 0.6)
			w.CFrame = CFrame.new((wz.x0 + wz.x1) * 0.5, (wz.topY + wz.bottomY) * 0.5, 0)
			w.Color = mapDef.waterColor or Color3.fromRGB(58, 168, 224)
			w.Material = Enum.Material.Glass
			w.Transparency = 0.35
			w.Anchored = true
			w.Parent = model
		end
	elseif mapDef.hasWater ~= false then
		local water = Instance.new("Part")
		water.Name = "PreviewWater"
		water.Size = Vector3.new(math.max(270, halfW * 2.3), 14, D + 6)
		water.CFrame = CFrame.new(0, -29, -2)
		water.Color = mapDef.waterColor or Color3.fromRGB(42, 158, 228)
		water.Material = Enum.Material.SmoothPlastic
		water.TopSurface = Enum.SurfaceType.Smooth
		water.BottomSurface = Enum.SurfaceType.Smooth
		water.Transparency = 0.14
		water.Anchored = true
		water.Parent = model
	end

	if isMatchMap then
		MatchMapBuilders.populatePreviewBackdrop(model, mapDef)
	elseif isStyleMap then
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
