-- High-detail 3-island multi-tier CSG diorama builders for Boom Squad.
-- Every map has 3 separated vertical islands rising from the water, recessed cave depths,
-- sagging rope/plank bridges, diagonal trusses, waterfalls, hanging crates, and iconic
-- worm-scale landmarks — 100% original IP-safe Boom Squad designs!

local GeometryService = game:GetService("GeometryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MossySurfaceStyle = require(ReplicatedStorage.Shared.MossySurfaceStyle)
local LegoMapBuilders = require(ReplicatedStorage.Shared.LegoMapBuilders)
local StyleMapBuilders = require(ReplicatedStorage.Shared.StyleMapBuilders)

local function cloneRealMesh(name: string, targetHeight: number, centerPos: Vector3, rot: CFrame?, solid: boolean?, parent: Instance): Model?
	local lib = ServerStorage:FindFirstChild("MapProps")
	local tmpl = lib and lib:FindFirstChild(name)
	if not tmpl or not tmpl:IsA("Model") then
		return nil
	end
	local clone = tmpl:Clone()
	local _, sz = clone:GetBoundingBox()
	local maxDim = math.max(sz.X, sz.Y, sz.Z)
	if maxDim > 0.05 then
		clone:ScaleTo(clone:GetScale() * (targetHeight / maxDim))
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = true
		end
	end
	clone:PivotTo(CFrame.new(centerPos) * (rot or CFrame.identity))
	local cf, nsz = clone:GetBoundingBox()
	if solid then
		local col = Instance.new("Part")
		col.Name = "MeshCollider"
		col.Size = Vector3.new(nsz.X * 0.85, nsz.Y * 0.88, math.max(5.0, nsz.Z * 0.6))
		col.CFrame = CFrame.new(cf.Position.X, cf.Position.Y, Config.PLANE_Z)
		col.Transparency = 1
		col.Anchored = true
		col.CanCollide = true
		col.CanQuery = true
		col.CanTouch = false
		col.CastShadow = false
		col.Parent = clone
	end
	clone.Parent = parent
	return clone
end

local MapGeometryBuilders = {}

local Z = Config.PLANE_Z
local D = Config.ISLAND_THICKNESS_Z

local function stamp(part: BasePart, name: string, color: Color3, material: Enum.Material, mossKind: string?, collide: boolean?)
	part.Name = name
	part.Color = color
	part.Material = material
	if part:IsA("UnionOperation") then
		part.UsePartColor = true
	end
	local solid = if collide == nil then true else collide
	part.Anchored = true
	part.CanCollide = solid
	part.CanQuery = solid
	part.CanTouch = false
	part.CastShadow = solid
	part:SetAttribute("KeepCustomSurface", true)
	part:SetAttribute(MossySurfaceStyle.Attribute, mossKind or "Soil")
	return part
end

local function makeBox(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, mossKind: string?, collide: boolean?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Transparency = transparency or 0
	p.Parent = parent
	stamp(p, name, color, material, mossKind, collide)
	return p
end

local function makeWedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, mossKind: string?, collide: boolean?): WedgePart
	local w = Instance.new("WedgePart")
	w.Size = size
	w.CFrame = cf
	w.Parent = parent
	stamp(w, name, color, material, mossKind, collide)
	return w
end

local function makeCyl(parent: Instance, name: string, len: number, dia: number, cf: CFrame, color: Color3, material: Enum.Material, mossKind: string?, collide: boolean?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(len, dia, dia)
	p.CFrame = cf
	p.Transparency = transparency or 0
	p.Parent = parent
	stamp(p, name, color, material, mossKind, collide)
	return p
end

local function makeBall(parent: Instance, name: string, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material, mossKind: string?, collide: boolean?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Block
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Transparency = transparency or 0
	p.Parent = parent
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	stamp(p, name, color, material, mossKind, collide)
	return p
end

local function unionList(parts: { BasePart }, name: string, color: Color3, material: Enum.Material, parent: Folder, mossKind: string?): BasePart?
	if #parts == 0 then
		return nil
	end
	if #parts == 1 then
		stamp(parts[1], name, color, material, mossKind, true)
		parts[1].Parent = parent
		return parts[1]
	end
	local main = parts[1]
	local rest = {}
	for i = 2, #parts do
		table.insert(rest, parts[i])
	end
	local ok, res = pcall(function()
		return GeometryService:UnionAsync(main, rest, {
			CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
			RenderFidelity = Enum.RenderFidelity.Precise,
			SplitApart = false,
		})
	end)
	for _, p in parts do
		p:Destroy()
	end
	if ok and res and res[1] then
		local u = res[1] :: BasePart
		stamp(u, name, color, material, mossKind, true)
		u.Parent = parent
		return u
	end
	return nil
end

local function subtractList(target: BasePart, cutters: { BasePart }, name: string, color: Color3, material: Enum.Material, parent: Folder, mossKind: string?): BasePart?
	local ok, res = pcall(function()
		return GeometryService:SubtractAsync(target, cutters, {
			CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
			RenderFidelity = Enum.RenderFidelity.Precise,
			SplitApart = false,
		})
	end)
	for _, c in cutters do
		c:Destroy()
	end
	if ok and res and res[1] then
		target:Destroy()
		local u = res[1] :: BasePart
		stamp(u, name, color, material, mossKind, true)
		u.Parent = parent
		return u
	end
	return target
end

local function holeCutter(x: number, y: number, r: number): Part
	local c = Instance.new("Part")
	c.Shape = Enum.PartType.Cylinder
	c.Size = Vector3.new(D + 14, r * 2, r * 2)
	c.CFrame = CFrame.new(x, y, Z) * CFrame.Angles(0, math.rad(90), 0)
	c.Anchored = true
	return c
end

-- ==========================================================
-- Reusable high-craft diorama helpers!
-- ==========================================================
local function buildRopeBridge(folder: Folder, x0: number, y0: number, x1: number, y1: number, sag: number, segments: number, plankCol: Color3, ropeCol: Color3, postCol: Color3?)
	local pCol = postCol or Color3.fromRGB(98, 68, 42)
	-- Anchor posts on both ends
	makeBox(folder, "BridgePostL", Vector3.new(1.5, 7.2, 1.5), CFrame.new(x0, y0 + 2.8, Z + D * 0.42), pCol, Enum.Material.Wood, "Soil", false)
	makeBox(folder, "BridgePostR", Vector3.new(1.5, 7.2, 1.5), CFrame.new(x1, y1 + 2.8, Z + D * 0.42), pCol, Enum.Material.Wood, "Soil", false)
	makeBox(folder, "BridgePostBL", Vector3.new(1.5, 7.2, 1.5), CFrame.new(x0, y0 + 2.8, Z - D * 0.42), pCol, Enum.Material.Wood, "Soil", false)
	makeBox(folder, "BridgePostBR", Vector3.new(1.5, 7.2, 1.5), CFrame.new(x1, y1 + 2.8, Z - D * 0.42), pCol, Enum.Material.Wood, "Soil", false)

	local prevPt: Vector3? = nil
	for i = 0, segments do
		local t = i / segments
		local x = x0 + (x1 - x0) * t
		local y = y0 + (y1 - y0) * t - math.sin(t * math.pi) * sag
		local cur = Vector3.new(x, y, Z)
		if prevPt then
			local mid = (prevPt + cur) * 0.5
			local len = (cur - prevPt).Magnitude
			local ang = math.atan2(cur.Y - prevPt.Y, cur.X - prevPt.X)
			-- Solid walkable plank!
			makeBox(folder, "BridgePlank_" .. i, Vector3.new(len * 0.94, 1.5, D - 0.6), CFrame.new(mid) * CFrame.Angles(0, 0, ang), plankCol, Enum.Material.WoodPlanks, "Turf", true)
			-- Front & back handrail ropes
			makeBox(folder, "BridgeRopeF_" .. i, Vector3.new(len + 0.3, 0.55, 0.55), CFrame.new(mid + Vector3.new(0, 4.4, D * 0.42)) * CFrame.Angles(0, 0, ang), ropeCol, Enum.Material.Fabric, "Rock", false)
			makeBox(folder, "BridgeRopeB_" .. i, Vector3.new(len + 0.3, 0.55, 0.55), CFrame.new(mid + Vector3.new(0, 4.4, -D * 0.42)) * CFrame.Angles(0, 0, ang), ropeCol, Enum.Material.Fabric, "Rock", false)
			if i % 2 == 0 then
				makeBox(folder, "BridgeTie_" .. i, Vector3.new(0.45, 4.6, 0.45), CFrame.new(cur + Vector3.new(0, 2.2, D * 0.42)), ropeCol, Enum.Material.Fabric, "Rock", false)
			end
		end
		prevPt = cur
	end
end

local function buildTrussStrut(folder: Folder, x0: number, y0: number, x1: number, y1: number, col: Color3, mat: Enum.Material)
	local p0 = Vector3.new(x0, y0, Z - D * 0.35)
	local p1 = Vector3.new(x1, y1, Z - D * 0.35)
	local delta = p1 - p0
	local len = delta.Magnitude
	local mid = (p0 + p1) * 0.5
	local ang = math.atan2(delta.Y, delta.X)
	makeBox(folder, "TrussBeam", Vector3.new(len, 1.35, 1.35), CFrame.new(mid) * CFrame.Angles(0, 0, ang), col, mat, "Rock", false)
	local steps = math.max(2, math.floor(len / 5.5))
	for i = 0, steps do
		local t = i / steps
		local cx = x0 + (x1 - x0) * t
		local cy = y0 + (y1 - y0) * t
		makeBox(folder, "TrussCross", Vector3.new(1.0, 3.2, 1.0), CFrame.new(cx, cy, Z - D * 0.35) * CFrame.Angles(0, 0, ang + math.rad(if i % 2 == 0 then 48 else -48)), col, mat, "Rock", false)
	end
end

local function buildWaterfall(folder: Folder, x: number, topY: number, botY: number, width: number, waterCol: Color3, foamCol: Color3)
	local h = topY - botY
	local cy = (topY + botY) * 0.5
	makeBox(folder, "WaterfallSheet", Vector3.new(width, h, 2.2), CFrame.new(x, cy, Z - D * 0.25), waterCol, Enum.Material.Glass, "Rock", false, 0.22)
	makeBox(folder, "WaterfallStreakL", Vector3.new(width * 0.18, h, 2.5), CFrame.new(x - width * 0.24, cy, Z - D * 0.20), foamCol, Enum.Material.SmoothPlastic, "Rock", false, 0.28)
	makeBox(folder, "WaterfallStreakR", Vector3.new(width * 0.14, h, 2.5), CFrame.new(x + width * 0.22, cy, Z - D * 0.20), foamCol, Enum.Material.SmoothPlastic, "Rock", false, 0.32)
	-- Crest foam + splash foam rings at waterline!
	makeBall(folder, "WaterfallCrest", Vector3.new(width * 1.25, 3.0, 3.2), Vector3.new(x, topY, Z - D * 0.12), foamCol, Enum.Material.SmoothPlastic, "Rock", false, 0.12)
	makeBall(folder, "WaterfallSplash1", Vector3.new(width * 1.7, 3.8, 4.6), Vector3.new(x, botY + 1.0, Z - D * 0.08), foamCol, Enum.Material.SmoothPlastic, "Rock", false, 0.16)
	makeBall(folder, "WaterfallSplash2", Vector3.new(width * 1.1, 5.2, 3.6), Vector3.new(x - width * 0.45, botY + 2.0, Z), foamCol, Enum.Material.SmoothPlastic, "Rock", false, 0.26)
	makeBall(folder, "WaterfallSplash3", Vector3.new(width * 1.1, 4.6, 3.6), Vector3.new(x + width * 0.45, botY + 1.8, Z), foamCol, Enum.Material.SmoothPlastic, "Rock", false, 0.28)
end

local function buildCaveBacking(folder: Folder, x: number, y: number, w: number, h: number, col: Color3?)
	makeBox(folder, "CaveBacking", Vector3.new(w, h, 1.4), CFrame.new(x, y, Z - D * 0.56), col or Color3.fromRGB(38, 28, 24), Enum.Material.Slate, "Soil", false)
end

local function buildPalmTree(folder: Folder, x: number, baseY: number, height: number, leanDeg: number)
	if cloneRealMesh("M_PalmTree", height * 1.15, Vector3.new(x, baseY + height * 0.52, Z - D * 0.32), CFrame.Angles(0, math.rad(leanDeg * 2), math.rad(leanDeg * 0.35)), false, folder) then
		return
	end
	local trunkCol = Color3.fromRGB(142, 98, 58)
	local leafColA = Color3.fromRGB(78, 152, 62)
	local leafColB = Color3.fromRGB(108, 178, 72)
	local segs = 5
	local cx, cy = x, baseY
	local stepH = height / segs
	for i = 1, segs do
		local ang = math.rad(leanDeg * (i / segs))
		local nx = cx + math.sin(ang) * stepH
		local ny = cy + math.cos(ang) * stepH
		local mid = Vector3.new((cx + nx) * 0.5, (cy + ny) * 0.5, Z - D * 0.36)
		makeCyl(folder, "PalmSeg_" .. i, stepH + 0.6, 2.3 - i * 0.16, CFrame.new(mid) * CFrame.Angles(0, 0, -ang + math.rad(90)), trunkCol, Enum.Material.Wood, "Soil", false)
		cx, cy = nx, ny
	end
	for _, frond in { { -62, 11, leafColA }, { -32, 13, leafColB }, { 0, 12, leafColA }, { 34, 13, leafColB }, { 64, 11, leafColA } } do
		local fa = math.rad(frond[1])
		local fx = cx + math.sin(fa) * frond[2] * 0.55
		local fy = cy + math.cos(fa) * 3.0 - math.abs(frond[1]) * 0.04
		makeBall(folder, "PalmFrond", Vector3.new(frond[2], 2.4, 2.8), Vector3.new(fx, fy, Z - D * 0.30), frond[3], Enum.Material.LeafyGrass, "Turf", false)
	end
end

local function buildCrate(folder: Folder, x: number, y: number, sz: number, col: Color3?)
	if cloneRealMesh("M_WoodenCrate", sz * 1.15, Vector3.new(x, y, Z), CFrame.identity, true, folder) then
		return
	end
	local c = col or Color3.fromRGB(178, 130, 78)
	makeBox(folder, "WoodCrate", Vector3.new(sz, sz, sz * 0.9), CFrame.new(x, y, Z), c, Enum.Material.WoodPlanks, "Rock", true)
	makeBox(folder, "CrateCross", Vector3.new(sz * 1.15, sz * 0.22, sz * 0.96), CFrame.new(x, y, Z) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(122, 84, 48), Enum.Material.Wood, "Rock", false)
end

local function buildLadder(folder: Folder, x: number, y0: number, y1: number, col: Color3)
	local h = y1 - y0
	local cy = (y0 + y1) * 0.5
	makeBox(folder, "LadderRailL", Vector3.new(0.7, h, 0.7), CFrame.new(x - 1.6, cy, Z + D * 0.48), col, Enum.Material.Wood, "Soil", false)
	makeBox(folder, "LadderRailR", Vector3.new(0.7, h, 0.7), CFrame.new(x + 1.6, cy, Z + D * 0.48), col, Enum.Material.Wood, "Soil", false)
	for ry = y0 + 1.5, y1 - 1.0, 2.8 do
		makeBox(folder, "LadderRung", Vector3.new(3.4, 0.55, 0.55), CFrame.new(x, ry, Z + D * 0.48), col, Enum.Material.Wood, "Soil", false)
	end
end

-- ==========================================================
-- 1. KITCHEN COUNTER: 3-Island Vertical Breakfast Factory!
-- Left: Swiss Cheese Tower + Glass Milk Vat | Center: 3-Tier Pancake Citadel + Syrup Falls | Right: Toast Arch Fortress + Toaster Silo
-- ==========================================================
local function buildKitchen(folder: Folder)
	local oakTop = Color3.fromRGB(220, 178, 120)
	local oakDark = Color3.fromRGB(132, 90, 52)
	local cheese = Color3.fromRGB(242, 202, 74)
	local cheeseCrust = Color3.fromRGB(214, 158, 44)
	local cakeBody = Color3.fromRGB(224, 168, 90)
	local cakeRim = Color3.fromRGB(178, 108, 46)
	local syrup = Color3.fromRGB(154, 78, 22)
	local crust = Color3.fromRGB(168, 104, 48)
	local crumb = Color3.fromRGB(238, 218, 178)
	local steel = Color3.fromRGB(184, 194, 200)
	local ceramic = Color3.fromRGB(242, 238, 228)

	-- --- LEFT ISLAND (-116 .. -52): Swiss Cheese Multi-Tier Cliff + Glass Milk Vat! ---
	makeBox(folder, "L_BoardBase", Vector3.new(64, 14, D), CFrame.new(-84, -14, Z), oakDark, Enum.Material.WoodPlanks, "Soil")
	makeBox(folder, "L_BoardTop", Vector3.new(68, 3.6, D + 1.0), CFrame.new(-84, -5.8, Z), oakTop, Enum.Material.Wood, "Turf")
	-- Tier 1 hollow cheese cave!
	local lc1 = makeBox(workspace, "L_Cheese1", Vector3.new(58, 20, D), CFrame.new(-84, 5.5, Z), cheese, Enum.Material.SmoothPlastic, "Rock")
	subtractList(lc1, { holeCutter(-92, 4.5, 6.2), holeCutter(-68, 2.0, 4.4) }, "L_CheeseCave", cheese, Enum.Material.SmoothPlastic, folder, "Rock")
	buildCaveBacking(folder, -92, 4.5, 16, 15, Color3.fromRGB(122, 86, 28))
	makeBox(folder, "L_DeckMid", Vector3.new(62, 3.2, D + 0.8), CFrame.new(-84, 16.5, Z), cheeseCrust, Enum.Material.SmoothPlastic, "Turf")
	-- Tier 2 stepped Swiss cheese wedge tower!
	makeBox(folder, "L_Cheese2", Vector3.new(38, 14, D), CFrame.new(-94, 25.0, Z), cheese, Enum.Material.SmoothPlastic, "Rock")
	makeWedge(folder, "L_CheeseSlope", Vector3.new(D, 14, 18), CFrame.new(-66, 25.0, Z) * CFrame.Angles(0, math.rad(-90), 0), cheese, Enum.Material.SmoothPlastic, "Rock")
	makeBox(folder, "L_DeckTop", Vector3.new(40, 2.8, D + 0.8), CFrame.new(-94, 33.0, Z), cheeseCrust, Enum.Material.SmoothPlastic, "Turf")
	-- Landmark: Towering glass MILK VAT with glowing cream milk column!
	makeCyl(folder, "MilkVatGlass", 20, 12, CFrame.new(-104, 44.5, Z - D * 0.15) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(220, 238, 242), Enum.Material.Glass, "Rock", false, 0.55)
	makeCyl(folder, "MilkVatLiquid", 15, 10, CFrame.new(-104, 42.0, Z - D * 0.15) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(248, 246, 238), Enum.Material.SmoothPlastic, "Turf", false)
	makeCyl(folder, "MilkVatCap", 2.8, 13.5, CFrame.new(-104, 55.2, Z - D * 0.15) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(196, 76, 68), Enum.Material.Metal, "Rock", false)
	buildLadder(folder, -66, -4, 16, oakDark)
	buildTrussStrut(folder, -74, 17, -60, 2, steel, Enum.Material.Metal)

	-- --- CENTER ISLAND (-30 .. 30): 3-Tier Pancake Citadel + Maple Syrup Waterfall! ---
	makeBox(folder, "C_BaseRock", Vector3.new(58, 16, D), CFrame.new(0, -14, Z), oakDark, Enum.Material.WoodPlanks, "Soil")
	makeBox(folder, "C_Plate", Vector3.new(64, 3.6, D + 1.2), CFrame.new(0, -4.4, Z), ceramic, Enum.Material.SmoothPlastic, "Turf")
	makeBox(folder, "C_PlateLipL", Vector3.new(10, 3.0, D + 1.0), CFrame.new(-34, -2.0, Z) * CFrame.Angles(0, 0, math.rad(-22)), ceramic, Enum.Material.SmoothPlastic, "Turf")
	makeBox(folder, "C_PlateLipR", Vector3.new(10, 3.0, D + 1.0), CFrame.new(34, -2.0, Z) * CFrame.Angles(0, 0, math.rad(22)), ceramic, Enum.Material.SmoothPlastic, "Turf")

	-- Tier 1 pancake cave + skewer trusses
	local cp1 = makeBox(workspace, "C_CakeBody", Vector3.new(52, 16, D), CFrame.new(0, 5.2, Z), cakeBody, Enum.Material.Sandstone, "Soil")
	subtractList(cp1, { holeCutter(-4, 3.5, 6.2) }, "C_CakeArch", cakeBody, Enum.Material.Sandstone, folder, "Soil")
	buildCaveBacking(folder, -4, 3.5, 16, 14, Color3.fromRGB(78, 46, 24))
	makeBox(folder, "C_CakeDeck1", Vector3.new(56, 3.4, D + 0.8), CFrame.new(0, 14.5, Z), cakeRim, Enum.Material.SmoothPlastic, "Turf")

	-- Tier 2 elevated pancake deck propped on wooden skewers!
	buildTrussStrut(folder, -18, 16, -24, 30, Color3.fromRGB(194, 154, 98), Enum.Material.Wood)
	buildTrussStrut(folder, 18, 16, 24, 30, Color3.fromRGB(194, 154, 98), Enum.Material.Wood)
	makeBox(folder, "C_CakeDeck2", Vector3.new(44, 4.4, D + 0.6), CFrame.new(0, 30.5, Z), cakeBody, Enum.Material.Sandstone, "Turf")
	makeBox(folder, "C_CakeTop2", Vector3.new(46, 2.2, D + 0.8), CFrame.new(0, 33.4, Z), cakeRim, Enum.Material.SmoothPlastic, "Turf")
	-- Golden melting butter crown on top!
	makeBox(folder, "C_ButterPat", Vector3.new(10, 4.2, 6.2), CFrame.new(-4, 36.2, Z) * CFrame.Angles(0, math.rad(14), 0), Color3.fromRGB(248, 228, 118), Enum.Material.SmoothPlastic, "Turf")
	-- Glossy maple syrup WATERFALL pouring down the right side into the milk pond!
	buildWaterfall(folder, 22, 33.5, -21.5, 6.5, syrup, Color3.fromRGB(224, 158, 72))

	-- --- RIGHT ISLAND (52 .. 116): Hollow Toast Arch Fortress + Retro Toaster Silo! ---
	makeBox(folder, "R_BoardBase", Vector3.new(64, 14, D), CFrame.new(84, -14, Z), oakDark, Enum.Material.WoodPlanks, "Soil")
	makeBox(folder, "R_BoardTop", Vector3.new(68, 3.6, D + 1.0), CFrame.new(84, -5.8, Z), oakTop, Enum.Material.Wood, "Turf")
	local rb = makeBox(workspace, "R_ToastBody", Vector3.new(58, 28, D), CFrame.new(84, 9.5, Z), crumb, Enum.Material.Sandstone, "Soil")
	subtractList(rb, { holeCutter(82, 4.5, 10.5) }, "R_ToastArch", crumb, Enum.Material.Sandstone, folder, "Soil")
	buildCaveBacking(folder, 82, 4.5, 24, 22, Color3.fromRGB(98, 66, 36))
	makeBox(folder, "R_CrustL", Vector3.new(3.8, 28, D + 0.6), CFrame.new(55, 9.5, Z), crust, Enum.Material.Wood, "Turf")
	makeBox(folder, "R_CrustR", Vector3.new(3.8, 28, D + 0.6), CFrame.new(113, 9.5, Z), crust, Enum.Material.Wood, "Turf")
	makeBox(folder, "R_CrustTop", Vector3.new(62, 4.6, D + 0.9), CFrame.new(84, 24.8, Z), crust, Enum.Material.Wood, "Turf")
	-- Landmark: Giant stainless Toaster Silo perched on right deck with popping golden toast!
	makeBox(folder, "R_ToasterBody", Vector3.new(26, 20, D - 0.6), CFrame.new(98, 36.8, Z - D * 0.25), steel, Enum.Material.Metal, "Rock", false)
	makeBox(folder, "R_PopToast1", Vector3.new(16, 9, 2.2), CFrame.new(95, 50.0, Z - D * 0.25) * CFrame.Angles(0, 0, math.rad(-4)), oakTop, Enum.Material.Sandstone, "Turf", false)
	makeBox(folder, "R_PopToast2", Vector3.new(15, 8, 2.2), CFrame.new(102, 49.0, Z - D * 0.15) * CFrame.Angles(0, 0, math.rad(6)), crumb, Enum.Material.Sandstone, "Turf", false)
	buildLadder(folder, 110, -4, 25, oakDark)

	-- --- HANGING & LINKING BRIDGES ---
	buildRopeBridge(folder, -54, 16.5, -28, 14.5, 4.6, 7, oakTop, Color3.fromRGB(204, 166, 96), oakDark)
	buildRopeBridge(folder, 28, 14.5, 55, 24.5, 4.2, 7, steel, Color3.fromRGB(142, 152, 158), steel)

	-- --- OVERHEAD FLOATING FOOD LANDMARK: Real 3D Donut Ring + Giant Blender Whisk! ---
	if not cloneRealMesh("M_Donut", 20.0, Vector3.new(-38, 48, Z), CFrame.Angles(math.rad(90), 0, math.rad(14)), true, folder) then
		local dOuter = makeCyl(workspace, "DonutOut", D - 0.2, 22, CFrame.new(-38, 46, Z) * CFrame.Angles(0, math.rad(90), 0), cakeBody, Enum.Material.Sandstone, "Rock")
		subtractList(dOuter, { holeCutter(-38, 46, 5.4) }, "FloatingDonutRing", cakeBody, Enum.Material.Sandstone, folder, "Rock")
		makeBox(folder, "DonutIcing", Vector3.new(26, 3.2, D + 0.5), CFrame.new(-38, 55.4, Z), Color3.fromRGB(234, 134, 158), Enum.Material.SmoothPlastic, "Turf")
	end
	cloneRealMesh("M_KitchenWhisk", 24.0, Vector3.new(44, 46, Z - D * 0.25), CFrame.Angles(0, 0, math.rad(-22)), false, folder)
	buildCrate(folder, -74, 20.5, 6.0, Color3.fromRGB(196, 144, 82))
	buildCrate(folder, 68, 29.5, 6.0, Color3.fromRGB(184, 128, 76))
end

-- ==========================================================
-- 2. ROTTEN LOG: Lush 3-Island Jungle Hollow + Waterfall + Palm Trees + Rope Bridges!
-- ==========================================================
local function buildRottenLog(folder: Folder)
	local bark = Color3.fromRGB(74, 52, 36)
	local wood = Color3.fromRGB(124, 88, 56)
	local moss = Color3.fromRGB(88, 142, 62)
	local mossDark = Color3.fromRGB(58, 98, 48)
	local shroomCap = Color3.fromRGB(192, 134, 82)
	local gill = Color3.fromRGB(224, 210, 178)
	local waterCol = Color3.fromRGB(68, 184, 188)
	local foamCol = Color3.fromRGB(224, 248, 244)

	-- --- LEFT ISLAND (-116 .. -52): Hollow Stump Fortress + Palm Canopy + Vine Cave ---
	makeBox(folder, "L_StumpBase", Vector3.new(64, 14, D), CFrame.new(-84, -15, Z), bark, Enum.Material.WoodPlanks, "Soil")
	local ls = makeBox(workspace, "L_StumpBody", Vector3.new(58, 30, D), CFrame.new(-84, 7.0, Z), wood, Enum.Material.Wood, "Soil")
	subtractList(ls, { holeCutter(-88, 2.0, 9.5), holeCutter(-64, 11.0, 5.2) }, "L_StumpHollow", wood, Enum.Material.Wood, folder, "Soil")
	buildCaveBacking(folder, -88, 2.0, 22, 20, Color3.fromRGB(36, 26, 20))
	makeBox(folder, "L_MossRoof", Vector3.new(64, 4.0, D + 1.0), CFrame.new(-84, 23.0, Z), moss, Enum.Material.LeafyGrass, "Turf")
	-- Upper shelf mushroom balcony
	makeBox(folder, "L_ShroomDeck", Vector3.new(32, 3.6, D + 0.8), CFrame.new(-96, 38, Z), shroomCap, Enum.Material.SmoothPlastic, "Turf")
	makeBox(folder, "L_ShroomGill", Vector3.new(26, 3.2, D - 0.2), CFrame.new(-96, 34.8, Z), gill, Enum.Material.WoodPlanks, "Rock")
	buildTrussStrut(folder, -104, 24, -100, 34, bark, Enum.Material.Wood)
	buildPalmTree(folder, -106, 39, 26, -12)
	buildLadder(folder, -60, -8, 23, bark)

	-- --- CENTER ISLAND (-28 .. 28): Multi-Tier Moss Pillar + Rushing Jungle WATERFALL! ---
	makeBox(folder, "C_RootBase", Vector3.new(56, 16, D), CFrame.new(0, -14, Z), bark, Enum.Material.WoodPlanks, "Soil")
	local cm = makeBox(workspace, "C_LogMid", Vector3.new(50, 22, D), CFrame.new(0, 4.5, Z), wood, Enum.Material.Wood, "Soil")
	subtractList(cm, { holeCutter(-6, 3.0, 7.6) }, "C_LogCave", wood, Enum.Material.Wood, folder, "Soil")
	buildCaveBacking(folder, -6, 3.0, 18, 17, Color3.fromRGB(30, 22, 18))
	makeBox(folder, "C_MossDeck1", Vector3.new(56, 3.8, D + 1.0), CFrame.new(0, 17.0, Z), moss, Enum.Material.LeafyGrass, "Turf")
	-- High mossy overhanging cliff deck supported by wooden bracing!
	buildTrussStrut(folder, -18, 18, -14, 34, bark, Enum.Material.Wood)
	buildTrussStrut(folder, 18, 18, 14, 34, bark, Enum.Material.Wood)
	makeBox(folder, "C_CliffTop", Vector3.new(44, 5.2, D + 0.6), CFrame.new(2, 34.5, Z), wood, Enum.Material.Wood, "Soil")
	makeBox(folder, "C_CliffMoss", Vector3.new(48, 3.6, D + 1.0), CFrame.new(2, 38.4, Z), mossDark, Enum.Material.LeafyGrass, "Turf")
	buildPalmTree(folder, -12, 39.5, 22, 14)
	-- Rushing turquoise WATERFALL pouring cleanly from high deck down to the swamp!
	buildWaterfall(folder, 20, 38.0, -21.5, 8.5, waterCol, foamCol)

	-- --- RIGHT ISLAND (52 .. 116): Hollow Log Watchtower + Bracket Mushroom Balconies! ---
	makeBox(folder, "R_LogBase", Vector3.new(64, 14, D), CFrame.new(84, -15, Z), bark, Enum.Material.WoodPlanks, "Soil")
	local rl = makeBox(workspace, "R_LogBody", Vector3.new(58, 28, D), CFrame.new(84, 6.0, Z), wood, Enum.Material.Wood, "Soil")
	subtractList(rl, { holeCutter(82, 4.0, 9.5) }, "R_LogCave", wood, Enum.Material.Wood, folder, "Soil")
	buildCaveBacking(folder, 82, 4.0, 22, 20, Color3.fromRGB(32, 24, 18))
	makeBox(folder, "R_MossRoof", Vector3.new(64, 3.8, D + 1.0), CFrame.new(84, 21.2, Z), moss, Enum.Material.LeafyGrass, "Turf")
	-- Two-tier wooden watchtower perched right on the log!
	makeBox(folder, "R_TowerPostL", Vector3.new(3.0, 26, 3.0), CFrame.new(88, 35, Z - D * 0.3), bark, Enum.Material.Wood, "Soil", false)
	makeBox(folder, "R_TowerPostR", Vector3.new(3.0, 26, 3.0), CFrame.new(108, 35, Z - D * 0.3), bark, Enum.Material.Wood, "Soil", false)
	makeBox(folder, "R_TowerDeck", Vector3.new(28, 3.6, D + 0.6), CFrame.new(98, 40, Z), wood, Enum.Material.WoodPlanks, "Turf")
	makeBox(folder, "R_TowerRoof", Vector3.new(32, 3.2, D + 1.0), CFrame.new(98, 52, Z), mossDark, Enum.Material.LeafyGrass, "Turf", false)
	makeWedge(folder, "R_RoofPeakL", Vector3.new(D + 1.0, 5.5, 16), CFrame.new(90, 56, Z) * CFrame.Angles(0, math.rad(90), 0), moss, Enum.Material.LeafyGrass, "Turf", false)
	makeWedge(folder, "R_RoofPeakR", Vector3.new(D + 1.0, 5.5, 16), CFrame.new(106, 56, Z) * CFrame.Angles(0, math.rad(-90), 0), moss, Enum.Material.LeafyGrass, "Turf", false)
	buildLadder(folder, 98, 22, 41, bark)
	buildPalmTree(folder, 66, 22.5, 21, -18)

	-- --- HANGING WOODEN ROPE BRIDGES + REAL 3D BARREL & CRATE ---
	buildRopeBridge(folder, -52, 23.0, -28, 17.0, 5.2, 7, wood, Color3.fromRGB(168, 134, 86), bark)
	buildRopeBridge(folder, 28, 17.0, 52, 21.2, 4.8, 7, wood, Color3.fromRGB(168, 134, 86), bark)
	buildCrate(folder, 68, 25.5, 6.2, Color3.fromRGB(148, 106, 66))
	cloneRealMesh("M_WoodBarrel", 8.5, Vector3.new(-74, 29.0, Z - D * 0.1), CFrame.identity, true, folder)
end

-- ==========================================================
-- 3. PICNIC BLANKET: 3-Island Giant Picnic Spread (Checkered Cloth + Cake Citadel + Watermelon Cliff!)
-- ==========================================================
local function buildPicnic(folder: Folder)
	local clothRed = Color3.fromRGB(220, 88, 82)
	local clothCream = Color3.fromRGB(244, 234, 210)
	local earth = Color3.fromRGB(166, 108, 62)
	local wicker = Color3.fromRGB(178, 126, 72)
	local biscuit = Color3.fromRGB(224, 174, 102)
	local wmRind = Color3.fromRGB(68, 146, 72)
	local wmPink = Color3.fromRGB(232, 88, 102)
	local sponge = Color3.fromRGB(236, 206, 138)
	local icing = Color3.fromRGB(244, 168, 186)

	local function addCheckeredBand(name: string, x0: number, x1: number, y: number)
		local w = 8
		local n = math.floor((x1 - x0) / w)
		for i = 0, n - 1 do
			local isRed = (i % 2 == 0)
			makeBox(folder, name .. "_T" .. i, Vector3.new(w + 0.2, 2.4, D + 1.0), CFrame.new(x0 + (i + 0.5) * w, y + 1.2, Z), if isRed then clothRed else clothCream, Enum.Material.SmoothPlastic, "Turf")
			makeBox(folder, name .. "_B" .. i, Vector3.new(w + 0.2, 2.0, D + 0.9), CFrame.new(x0 + (i + 0.5) * w, y - 0.8, Z), if isRed then clothCream else clothRed, Enum.Material.SmoothPlastic, "Turf")
		end
	end

	-- --- LEFT ISLAND (-116 .. -52): Giant Wicker Picnic Basket Fortress + Checkered Blanket! ---
	makeBox(folder, "L_PicnicEarth", Vector3.new(64, 22, D), CFrame.new(-84, -8, Z), earth, Enum.Material.Sandstone, "Soil")
	addCheckeredBand("L_Cloth", -116, -52, 4.0)
	local lb = makeBox(workspace, "L_BasketWall", Vector3.new(48, 22, D), CFrame.new(-88, 16.5, Z), wicker, Enum.Material.WoodPlanks, "Rock")
	subtractList(lb, { holeCutter(-84, 14.5, 7.6) }, "L_BasketCave", wicker, Enum.Material.WoodPlanks, folder, "Rock")
	buildCaveBacking(folder, -84, 14.5, 18, 17, Color3.fromRGB(68, 44, 26))
	makeBox(folder, "L_BasketLid", Vector3.new(54, 4.4, D + 0.8), CFrame.new(-88, 29.0, Z), Color3.fromRGB(198, 146, 86), Enum.Material.WoodPlanks, "Turf")
	-- Giant curved basket handle arch overhead!
	makeBox(folder, "L_HandleL", Vector3.new(4.2, 18, 4.2), CFrame.new(-106, 39, Z - D * 0.25), Color3.fromRGB(128, 82, 42), Enum.Material.Wood, "Soil", false)
	makeBox(folder, "L_HandleR", Vector3.new(4.2, 18, 4.2), CFrame.new(-70, 39, Z - D * 0.25), Color3.fromRGB(128, 82, 42), Enum.Material.Wood, "Soil", false)
	makeBox(folder, "L_HandleTop", Vector3.new(40, 4.2, 4.2), CFrame.new(-88, 48, Z - D * 0.25), Color3.fromRGB(128, 82, 42), Enum.Material.Wood, "Soil", false)

	-- --- CENTER ISLAND (-28 .. 28): Giant 2-Tier Club Sandwich & Strawberry Cake Citadel! ---
	makeBox(folder, "C_PicnicEarth", Vector3.new(56, 18, D), CFrame.new(0, -11, Z), earth, Enum.Material.Sandstone, "Soil")
	addCheckeredBand("C_Cloth", -28, 28, -1.0)
	-- Layer 1: Sandwich Arch!
	local sb = makeBox(workspace, "C_SandBody", Vector3.new(48, 16, D), CFrame.new(0, 9.0, Z), biscuit, Enum.Material.Sandstone, "Rock")
	subtractList(sb, { holeCutter(0, 7.5, 6.4) }, "C_SandCave", biscuit, Enum.Material.Sandstone, folder, "Rock")
	buildCaveBacking(folder, 0, 7.5, 16, 15, Color3.fromRGB(98, 62, 34))
	makeBox(folder, "C_Lettuce", Vector3.new(54, 2.2, D + 1.0), CFrame.new(0, 17.5, Z), Color3.fromRGB(108, 176, 82), Enum.Material.LeafyGrass, "Turf")
	makeBox(folder, "C_Tomato", Vector3.new(50, 2.2, D + 0.6), CFrame.new(0, 19.6, Z), Color3.fromRGB(218, 76, 68), Enum.Material.SmoothPlastic, "Turf")
	makeBox(folder, "C_Cheese", Vector3.new(52, 1.8, D + 0.8), CFrame.new(0, 21.5, Z), Color3.fromRGB(246, 212, 86), Enum.Material.SmoothPlastic, "Turf")
	-- Layer 2: Strawberry Cake Crown propped on striped picnic straws!
	buildTrussStrut(folder, -18, 22, -16, 36, clothRed, Enum.Material.SmoothPlastic)
	buildTrussStrut(folder, 18, 22, 16, 36, clothCream, Enum.Material.SmoothPlastic)
	makeBox(folder, "C_CakeDeck", Vector3.new(42, 6.2, D + 0.4), CFrame.new(0, 38.0, Z), sponge, Enum.Material.Sandstone, "Turf")
	makeBox(folder, "C_CakeIcing", Vector3.new(45, 3.0, D + 0.9), CFrame.new(0, 42.2, Z), icing, Enum.Material.SmoothPlastic, "Turf")
	makeBall(folder, "C_Cherry", Vector3.new(7.5, 7.5, 6.5), Vector3.new(0, 46.8, Z), Color3.fromRGB(204, 42, 54), Enum.Material.SmoothPlastic, "Turf")

	-- --- RIGHT ISLAND (52 .. 116): Giant Sliced Watermelon Cliff + Biscuit Terrace! ---
	makeBox(folder, "R_PicnicEarth", Vector3.new(64, 18, D), CFrame.new(84, -11, Z), earth, Enum.Material.Sandstone, "Soil")
	addCheckeredBand("R_Cloth", 52, 116, -1.0)
	makeBox(folder, "R_MelonRind", Vector3.new(58, 5.2, D + 0.6), CFrame.new(84, 3.2, Z), wmRind, Enum.Material.SmoothPlastic, "Rock")
	makeBox(folder, "R_MelonWhite", Vector3.new(55, 2.4, D + 0.7), CFrame.new(84, 6.8, Z), clothCream, Enum.Material.SmoothPlastic, "Rock")
	local wm = makeBox(workspace, "R_MelonPink", Vector3.new(52, 20, D + 0.5), CFrame.new(84, 17.5, Z), wmPink, Enum.Material.SmoothPlastic, "Turf")
	subtractList(wm, { holeCutter(82, 14.0, 6.8) }, "R_MelonCave", wmPink, Enum.Material.SmoothPlastic, folder, "Turf")
	buildCaveBacking(folder, 82, 14.0, 16, 15, Color3.fromRGB(118, 36, 46))
	for _, sx in { 64, 72, 92, 102 } do
		makeBall(folder, "MelonSeed", Vector3.new(1.8, 3.2, 1.2), Vector3.new(sx, 20.5 + (sx % 3), Z + D * 0.5 + 0.35), Color3.fromRGB(38, 28, 26), Enum.Material.SmoothPlastic, "Turf", false)
	end
	makeBox(folder, "R_BiscuitTop", Vector3.new(34, 4.2, D + 0.6), CFrame.new(96, 36, Z), biscuit, Enum.Material.Sandstone, "Turf")
	buildLadder(folder, 60, 0, 27, wicker)
	buildTrussStrut(folder, 96, 28, 96, 35, wicker, Enum.Material.Wood)

	-- --- BRIDGES + REAL 3D GIANT CUPCAKE & WATERMELON SLICE ---
	buildRopeBridge(folder, -60, 28.8, -24, 21.5, 4.8, 7, biscuit, clothRed, wicker)
	buildRopeBridge(folder, 24, 21.5, 56, 27.5, 4.6, 7, biscuit, clothRed, wicker)
	cloneRealMesh("M_GiantCupcake", 22.0, Vector3.new(-92, 41.5, Z - D * 0.25), CFrame.identity, false, folder)
	cloneRealMesh("M_WatermelonSlice", 10.5, Vector3.new(96, 43.0, Z - D * 0.1), CFrame.Angles(0, 0, math.rad(-8)), false, folder)
end

-- ==========================================================
-- 4. GARDEN POTS: 3-Island Terraced Flower Pots + Watering Can Waterfall + Trellis Bridges!
-- ==========================================================
local function buildGardenPots(folder: Folder)
	local clay = Color3.fromRGB(188, 102, 66)
	local clayRim = Color3.fromRGB(208, 122, 82)
	local soil = Color3.fromRGB(88, 62, 44)
	local clover = Color3.fromRGB(88, 152, 66)
	local cedar = Color3.fromRGB(148, 102, 64)
	local waterCol = Color3.fromRGB(92, 184, 206)
	local foamCol = Color3.fromRGB(232, 248, 246)

	-- --- LEFT ISLAND (-116 .. -52): Towering Stacked Terracotta Flower Pots! ---
	makeBox(folder, "L_PotBot", Vector3.new(56, 24, D), CFrame.new(-84, -8, Z), clay, Enum.Material.Brick, "Rock")
	makeBox(folder, "L_PotRim1", Vector3.new(64, 6.4, D + 1.0), CFrame.new(-84, 6.5, Z), clayRim, Enum.Material.Brick, "Rock")
	makeBox(folder, "L_PotSoil1", Vector3.new(56, 3.6, D + 0.5), CFrame.new(-84, 10.6, Z), soil, Enum.Material.Ground, "Soil")
	makeBox(folder, "L_PotClover1", Vector3.new(58, 2.4, D + 0.9), CFrame.new(-84, 13.4, Z), clover, Enum.Material.LeafyGrass, "Turf")
	-- Upper stacked mini pot tower!
	makeBox(folder, "L_PotTop", Vector3.new(36, 18, D), CFrame.new(-92, 23, Z), clay, Enum.Material.Brick, "Rock")
	makeBox(folder, "L_PotRim2", Vector3.new(44, 5.8, D + 1.0), CFrame.new(-92, 34, Z), clayRim, Enum.Material.Brick, "Rock")
	makeBox(folder, "L_PotClover2", Vector3.new(38, 2.6, D + 0.8), CFrame.new(-92, 38, Z), clover, Enum.Material.LeafyGrass, "Turf")
	buildPalmTree(folder, -104, 39, 20, -10)
	buildLadder(folder, -68, 14, 35, cedar)

	-- --- CENTER ISLAND (-32 .. 32): Tipped-Over Hollow Pot Cave + Watering Can Waterfall! ---
	makeBox(folder, "C_MudBase", Vector3.new(60, 14, D), CFrame.new(0, -14, Z), soil, Enum.Material.Ground, "Soil")
	local tp = makeBox(workspace, "C_TipPot", Vector3.new(56, 26, D + 0.4), CFrame.new(0, 5, Z), clay, Enum.Material.Brick, "Rock")
	subtractList(tp, { holeCutter(0, 4.5, 9.8) }, "C_TipPotCave", clay, Enum.Material.Brick, folder, "Rock")
	buildCaveBacking(folder, 0, 4.5, 22, 21, Color3.fromRGB(48, 30, 22))
	makeBox(folder, "C_RimL", Vector3.new(7.5, 29, D + 1.2), CFrame.new(-28, 5, Z), clayRim, Enum.Material.Brick, "Rock")
	makeBox(folder, "C_CloverRoof", Vector3.new(54, 3.4, D + 1.0), CFrame.new(0, 19.6, Z), clover, Enum.Material.LeafyGrass, "Turf")
	-- Floating broad leaf deck braced with bamboo trellis!
	buildTrussStrut(folder, -16, 21, -18, 36, cedar, Enum.Material.Wood)
	buildTrussStrut(folder, 16, 21, 18, 36, cedar, Enum.Material.Wood)
	makeBox(folder, "C_LeafDeck", Vector3.new(44, 3.0, D + 0.8), CFrame.new(0, 36.5, Z), Color3.fromRGB(102, 168, 76), Enum.Material.LeafyGrass, "Turf")
	-- Tilted watering stream pouring cleanly down into the garden trench!
	buildWaterfall(folder, 20, 36.0, -21.5, 6.2, waterCol, foamCol)

	-- --- RIGHT ISLAND (52 .. 116): Raised Cedar Planter Tower + Greenhouse Arch! ---
	for i = 0, 4 do
		local py = -14 + i * 7.6
		makeBox(folder, "R_Slat_" .. i, Vector3.new(62, 6.6, D), CFrame.new(84, py, Z), if i % 2 == 0 then cedar else Color3.fromRGB(116, 76, 46), Enum.Material.WoodPlanks, "Soil")
	end
	makeBox(folder, "R_TrimL", Vector3.new(5.5, 38, D + 0.8), CFrame.new(54, 2, Z), Color3.fromRGB(102, 66, 38), Enum.Material.Wood, "Rock")
	makeBox(folder, "R_TrimR", Vector3.new(5.5, 38, D + 0.8), CFrame.new(114, 2, Z), Color3.fromRGB(102, 66, 38), Enum.Material.Wood, "Rock")
	makeBox(folder, "R_CloverTop", Vector3.new(60, 3.4, D + 1.0), CFrame.new(84, 22.0, Z), clover, Enum.Material.LeafyGrass, "Turf")
	-- Greenhouse glass mini-frame on top right!
	makeBox(folder, "R_GlassBack", Vector3.new(34, 24, 2.0), CFrame.new(96, 35, Z - D * 0.35), Color3.fromRGB(204, 236, 232), Enum.Material.Glass, "Rock", false, 0.52)
	makeBox(folder, "R_FrameL", Vector3.new(2.8, 25, 3.0), CFrame.new(79, 35, Z - D * 0.32), Color3.fromRGB(78, 108, 92), Enum.Material.Metal, "Rock", false)
	makeBox(folder, "R_FrameR", Vector3.new(2.8, 25, 3.0), CFrame.new(113, 35, Z - D * 0.32), Color3.fromRGB(78, 108, 92), Enum.Material.Metal, "Rock", false)
	makeBox(folder, "R_GreenRoof", Vector3.new(38, 3.2, D + 0.6), CFrame.new(96, 48, Z), Color3.fromRGB(78, 108, 92), Enum.Material.Metal, "Turf")
	buildLadder(folder, 82, 23, 49, cedar)

	-- --- BRIDGES ---
	buildRopeBridge(folder, -52, 13.4, -30, 19.4, 4.6, 7, cedar, Color3.fromRGB(186, 152, 98), cedar)
	buildRopeBridge(folder, 28, 19.4, 54, 22.0, 4.6, 7, cedar, Color3.fromRGB(186, 152, 98), cedar)
	buildCrate(folder, 66, 26.8, 6.2, cedar)
end

-- ==========================================================
-- 5. WORKBENCH SHED: 3-Island Factory Bench with Cranes, Hanging Crates & Wrench/Ruler Bridges!
-- ==========================================================
local function buildWorkbench(folder: Folder)
	local benchTop = Color3.fromRGB(188, 144, 92)
	local benchDark = Color3.fromRGB(116, 82, 50)
	local lumber = Color3.fromRGB(218, 180, 126)
	local redMetal = Color3.fromRGB(186, 62, 54)
	local steel = Color3.fromRGB(148, 158, 166)
	local craneYel = Color3.fromRGB(224, 178, 62)
	local toxicGreen = Color3.fromRGB(132, 176, 82)

	-- --- LEFT ISLAND (-116 .. -52): Stacked Lumber Tower + Yellow Workshop Crane! ---
	makeBox(folder, "L_BenchBase", Vector3.new(64, 14, D), CFrame.new(-84, -14, Z), benchDark, Enum.Material.WoodPlanks, "Soil")
	makeBox(folder, "L_BenchTop", Vector3.new(68, 4.0, D + 0.8), CFrame.new(-84, -5.6, Z), benchTop, Enum.Material.WoodPlanks, "Turf")
	makeBox(folder, "L_Pillar1", Vector3.new(12, 16, D), CFrame.new(-108, 4.0, Z), benchDark, Enum.Material.Wood, "Soil")
	makeBox(folder, "L_Pillar2", Vector3.new(12, 16, D), CFrame.new(-60, 4.0, Z), benchDark, Enum.Material.Wood, "Soil")
	buildCaveBacking(folder, -84, 4.0, 38, 16, Color3.fromRGB(46, 34, 26))
	buildTrussStrut(folder, -104, -3, -64, 12, steel, Enum.Material.Metal)
	makeBox(folder, "L_Deck1", Vector3.new(64, 4.4, D + 0.8), CFrame.new(-84, 14.0, Z), lumber, Enum.Material.WoodPlanks, "Turf")
	makeBox(folder, "L_UpperLumber", Vector3.new(40, 12, D), CFrame.new(-94, 22.0, Z), lumber, Enum.Material.WoodPlanks, "Soil")
	makeBox(folder, "L_Deck2", Vector3.new(44, 3.6, D + 0.8), CFrame.new(-94, 29.5, Z), benchTop, Enum.Material.WoodPlanks, "Turf")
	-- Landmark: Giant YELLOW CRANE towering over left island holding a suspended crate!
	makeBox(folder, "L_CraneMast", Vector3.new(5.5, 36, 4.5), CFrame.new(-98, 48, Z - D * 0.25), craneYel, Enum.Material.Metal, "Rock", false)
	makeBox(folder, "L_CraneBoom", Vector3.new(48, 4.2, 4.0), CFrame.new(-76, 62, Z - D * 0.25) * CFrame.Angles(0, 0, math.rad(10)), craneYel, Enum.Material.Metal, "Rock", false)
	makeBox(folder, "L_CraneCable", Vector3.new(0.8, 22, 0.8), CFrame.new(-54, 54, Z), Color3.fromRGB(58, 62, 66), Enum.Material.Metal, "Rock", false)
	buildCrate(folder, -54, 40, 8.5, Color3.fromRGB(178, 128, 76))
	buildLadder(folder, -66, -4, 14, steel)

	-- --- CENTER ISLAND (-30 .. 30): Red Metal Toolbox Citadel + Oil Spill Waterfall! ---
	makeBox(folder, "C_BenchBase", Vector3.new(58, 16, D), CFrame.new(0, -14, Z), benchDark, Enum.Material.WoodPlanks, "Soil")
	makeBox(folder, "C_ToolboxBody", Vector3.new(52, 20, D + 0.2), CFrame.new(0, 4.0, Z), redMetal, Enum.Material.Metal, "Rock")
	makeBox(folder, "C_LatchL", Vector3.new(5, 4.6, D + 0.9), CFrame.new(-14, 11.0, Z), steel, Enum.Material.Metal, "Rock")
	makeBox(folder, "C_LatchR", Vector3.new(5, 4.6, D + 0.9), CFrame.new(14, 11.0, Z), steel, Enum.Material.Metal, "Rock")
	makeBox(folder, "C_ToolboxLid", Vector3.new(56, 4.6, D + 0.8), CFrame.new(0, 16.0, Z), Color3.fromRGB(204, 72, 62), Enum.Material.Metal, "Turf")
	-- Upper pallet propped on steel trusses
	buildTrussStrut(folder, -20, 18, -16, 32, steel, Enum.Material.Metal)
	buildTrussStrut(folder, 20, 18, 16, 32, steel, Enum.Material.Metal)
	makeBox(folder, "C_PalletDeck", Vector3.new(40, 4.0, D + 0.6), CFrame.new(0, 33.0, Z), lumber, Enum.Material.WoodPlanks, "Turf")
	buildWaterfall(folder, 22, 16.0, -21.5, 6.2, toxicGreen, Color3.fromRGB(198, 226, 138))

	-- --- RIGHT ISLAND (52 .. 116): Sawhorse Rig + Second Workshop Crane! ---
	makeBox(folder, "R_BenchBase", Vector3.new(64, 14, D), CFrame.new(84, -14, Z), benchDark, Enum.Material.WoodPlanks, "Soil")
	makeBox(folder, "R_LegL", Vector3.new(10, 26, D), CFrame.new(60, 6.0, Z) * CFrame.Angles(0, 0, math.rad(-10)), benchDark, Enum.Material.Wood, "Soil")
	makeBox(folder, "R_LegR", Vector3.new(10, 26, D), CFrame.new(108, 6.0, Z) * CFrame.Angles(0, 0, math.rad(10)), benchDark, Enum.Material.Wood, "Soil")
	buildTrussStrut(folder, 62, -4, 106, 16, steel, Enum.Material.Metal)
	buildTrussStrut(folder, 62, 16, 106, -4, steel, Enum.Material.Metal)
	makeBox(folder, "R_SawDeck", Vector3.new(64, 4.8, D + 0.8), CFrame.new(84, 20.5, Z), lumber, Enum.Material.WoodPlanks, "Turf")
	-- Landmark: Red Paint Vat Silo + Yellow Crane arm!
	makeCyl(folder, "R_PaintBucket", 18, 16, CFrame.new(102, 31.5, Z - D * 0.15) * CFrame.Angles(0, 0, math.rad(90)), redMetal, Enum.Material.Metal, "Rock", false)
	makeCyl(folder, "R_PaintTop", 2.0, 14, CFrame.new(102, 41.0, Z - D * 0.15) * CFrame.Angles(0, 0, math.rad(90)), toxicGreen, Enum.Material.SmoothPlastic, "Turf", false)
	makeBox(folder, "R_CraneMast", Vector3.new(5.0, 32, 4.0), CFrame.new(78, 38, Z - D * 0.25), craneYel, Enum.Material.Metal, "Rock", false)
	makeBox(folder, "R_CraneBoom", Vector3.new(36, 3.8, 3.6), CFrame.new(62, 52, Z - D * 0.25) * CFrame.Angles(0, 0, math.rad(-8)), craneYel, Enum.Material.Metal, "Rock", false)
	makeBox(folder, "R_CraneCable", Vector3.new(0.8, 18, 0.8), CFrame.new(46, 44, Z), Color3.fromRGB(58, 62, 66), Enum.Material.Metal, "Rock", false)
	buildCrate(folder, 46, 32, 8.0, redMetal)

	-- --- BRIDGES: Yellow Yardstick Ruler (Left→Center) + Steel Wrench (Center→Right) + REAL 3D GEAR & TOOLBOX! ---
	makeBox(folder, "RulerBridge", Vector3.new(30, 3.0, D + 0.4), CFrame.new(-40, 15.0, Z), craneYel, Enum.Material.Wood, "Turf")
	for tx = -52, -28, 4 do
		makeBox(folder, "RulerTick", Vector3.new(0.7, 1.8, D + 0.7), CFrame.new(tx, 15.6, Z), Color3.fromRGB(36, 30, 24), Enum.Material.SmoothPlastic, "Rock", false)
	end
	makeBox(folder, "WrenchBridge", Vector3.new(32, 3.0, D + 0.2), CFrame.new(41, 18.2, Z), steel, Enum.Material.Metal, "Rock")
	makeBox(folder, "WrenchHeadL", Vector3.new(6.5, 6.8, D + 0.4), CFrame.new(27, 18.2, Z), steel, Enum.Material.Metal, "Rock")
	makeBox(folder, "WrenchHeadR", Vector3.new(6.5, 6.8, D + 0.4), CFrame.new(55, 18.2, Z), steel, Enum.Material.Metal, "Rock")
	cloneRealMesh("M_BrassGear", 24.0, Vector3.new(0, 46.0, Z - D * 0.28), CFrame.Angles(math.rad(90), 0, 0), false, folder)
	cloneRealMesh("M_Toolbox", 12.0, Vector3.new(-80, 34.5, Z - D * 0.1), CFrame.identity, true, folder)
	cloneRealMesh("M_WoodBarrel", 10.5, Vector3.new(72, 26.8, Z - D * 0.1), CFrame.identity, true, folder)
end

-- ==========================================================
-- 6. WORM TERRARIUM: 3-Island Stratified Glass Cutaway + Mist Waterfall + Driftwood Rope Bridges!
-- ==========================================================
local function buildTerrarium(folder: Folder)
	local moss = Color3.fromRGB(102, 168, 96)
	local humus = Color3.fromRGB(98, 72, 52)
	local charcoal = Color3.fromRGB(52, 58, 62)
	local gravel = Color3.fromRGB(186, 184, 172)
	local drift = Color3.fromRGB(132, 102, 74)
	local quartz = Color3.fromRGB(196, 228, 232)
	local waterCol = Color3.fromRGB(98, 194, 196)
	local foamCol = Color3.fromRGB(232, 248, 246)

	local function makeStrataIsland(prefix: string, x0: number, x1: number, topY: number)
		local cx = (x0 + x1) * 0.5
		local w = x1 - x0
		makeBox(folder, prefix .. "_Gravel", Vector3.new(w, 8.0, D), CFrame.new(cx, -16.5, Z), gravel, Enum.Material.Pebble, "Rock")
		makeBox(folder, prefix .. "_Charcoal", Vector3.new(w, 5.2, D + 0.1), CFrame.new(cx, -9.8, Z), charcoal, Enum.Material.Slate, "Rock")
		local hPart = makeBox(workspace, prefix .. "_Humus", Vector3.new(w, topY + 6.5, D + 0.2), CFrame.new(cx, (topY - 6.5) * 0.5, Z), humus, Enum.Material.Ground, "Soil")
		subtractList(hPart, { holeCutter(cx - w * 0.12, 2.0, 6.8) }, prefix .. "_HumusCave", humus, Enum.Material.Ground, folder, "Soil")
		buildCaveBacking(folder, cx - w * 0.12, 2.0, 16, 15, Color3.fromRGB(34, 28, 24))
		makeBox(folder, prefix .. "_Moss", Vector3.new(w + 1.4, 3.8, D + 1.0), CFrame.new(cx, topY + 1.2, Z), moss, Enum.Material.LeafyGrass, "Turf")
	end

	-- 3 DISTINCT STRATIFIED ISLANDS!
	makeStrataIsland("L_Terr", -116, -52, 16)
	makeBox(folder, "L_QuartzSpire1", Vector3.new(10, 26, 8), CFrame.new(-102, 30, Z - D * 0.2) * CFrame.Angles(0, 0, math.rad(-10)), quartz, Enum.Material.Glass, "Rock", false, 0.20)
	makeBox(folder, "L_QuartzSpire2", Vector3.new(8, 18, 7), CFrame.new(-92, 26, Z - D * 0.15) * CFrame.Angles(0, 0, math.rad(14)), quartz, Enum.Material.Glass, "Rock", false, 0.22)
	makeBox(folder, "L_UpperDrift", Vector3.new(30, 3.6, D + 0.6), CFrame.new(-96, 36, Z), drift, Enum.Material.Wood, "Turf")

	makeStrataIsland("C_Terr", -28, 28, 14)
	buildTrussStrut(folder, -18, 15, -14, 34, drift, Enum.Material.Wood)
	buildTrussStrut(folder, 18, 15, 14, 34, drift, Enum.Material.Wood)
	makeCyl(folder, "C_Marimo", D + 0.4, 16, CFrame.new(0, 36, Z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(76, 138, 72), Enum.Material.LeafyGrass, "Turf")
	makeBox(folder, "C_MarimoTop", Vector3.new(26, 3.2, D + 0.8), CFrame.new(0, 43.2, Z), moss, Enum.Material.LeafyGrass, "Turf")
	-- Gentle misty terrarium waterfall down right cliff!
	buildWaterfall(folder, 22, 15.0, -21.5, 6.2, waterCol, foamCol)

	makeStrataIsland("R_Terr", 52, 116, 18)
	makeBox(folder, "R_QuartzShelf", Vector3.new(34, 4.4, D + 0.8), CFrame.new(96, 38, Z), quartz, Enum.Material.Glass, "Rock")
	buildTrussStrut(folder, 86, 19, 92, 36, quartz, Enum.Material.Glass)
	makeBox(folder, "R_SpireTall", Vector3.new(10, 24, 7), CFrame.new(106, 48, Z - D * 0.25) * CFrame.Angles(0, 0, math.rad(8)), quartz, Enum.Material.Glass, "Rock", false, 0.18)
	buildLadder(folder, 74, 19, 39, drift)

	-- --- SAGGING DRIFTWOOD ROPE BRIDGES ---
	buildRopeBridge(folder, -52, 17.2, -28, 15.2, 4.6, 7, drift, Color3.fromRGB(142, 168, 112), drift)
	buildRopeBridge(folder, 28, 15.2, 52, 19.2, 4.6, 7, drift, Color3.fromRGB(142, 168, 112), drift)
end

-- ==========================================================
-- Classic Lego / Stud Brick Map: "เกาะบริกกล้วย" (brick_banana_lab)
-- Pure native Roblox Parts + Wedges + Cylinders with TopSurface = Studs & Material = Plastic!
-- Individual destructible bricks so explosions carve clean circular craters while untouched bricks keep crisp studs.
-- ==========================================================
local function makeBrick(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, collide: boolean?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Transparency = transparency or 0
	p.Material = Enum.Material.Plastic
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Studs
	p.BottomSurface = Enum.SurfaceType.Inlet
	p.LeftSurface = Enum.SurfaceType.Smooth
	p.RightSurface = Enum.SurfaceType.Smooth
	p.FrontSurface = Enum.SurfaceType.Smooth
	p.BackSurface = Enum.SurfaceType.Smooth
	local solid = if collide == nil then true else collide
	p.Name = name
	p.Anchored = true
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = solid
	p:SetAttribute("KeepCustomSurface", true)
	p:SetAttribute(MossySurfaceStyle.Attribute, "Soil")
	p.Parent = parent
	return p
end

local function makeBrickWedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, collide: boolean?): WedgePart
	local w = Instance.new("WedgePart")
	w.Size = size
	w.CFrame = cf
	w.Material = Enum.Material.Plastic
	w.Color = color
	w.TopSurface = Enum.SurfaceType.Studs
	w.BottomSurface = Enum.SurfaceType.Inlet
	w.LeftSurface = Enum.SurfaceType.Smooth
	w.RightSurface = Enum.SurfaceType.Smooth
	w.FrontSurface = Enum.SurfaceType.Smooth
	w.BackSurface = Enum.SurfaceType.Smooth
	local solid = if collide == nil then true else collide
	w.Name = name
	w.Anchored = true
	w.CanCollide = solid
	w.CanQuery = solid
	w.CanTouch = false
	w.CastShadow = solid
	w:SetAttribute("KeepCustomSurface", true)
	w:SetAttribute(MossySurfaceStyle.Attribute, "Soil")
	w.Parent = parent
	return w
end

local function makeBrickBarrel(folder: Folder, x: number, groundY: number, z: number)
	local red = Color3.fromRGB(220, 44, 38)
	local black = Color3.fromRGB(36, 40, 46)
	local yellow = Color3.fromRGB(248, 206, 36)
	-- Standing vertical cylinder barrel
	local body = Instance.new("Part")
	body.Name = "LegoBarrel"
	body.Shape = Enum.PartType.Cylinder
	body.Size = Vector3.new(4.6, 3.4, 3.4)
	body.CFrame = CFrame.new(x, groundY + 2.3, z) * CFrame.Angles(0, 0, math.rad(90))
	body.Color = red
	body.Material = Enum.Material.Plastic
	body.TopSurface = Enum.SurfaceType.Smooth
	body.BottomSurface = Enum.SurfaceType.Smooth
	body.Anchored = true
	body.CanCollide = true
	body.CanQuery = true
	body.CanTouch = false
	body.CastShadow = true
	body:SetAttribute("KeepCustomSurface", true)
	body:SetAttribute("IsBarrelDeco", true)
	body.Parent = folder
	-- Hazard black bands (tagged BarrelDeco so blastProps cleans entire barrel cleanly!)
	for _, dy in { -1.1, 1.1 } do
		local band = Instance.new("Part")
		band.Name = "BarrelBand"
		band.Shape = Enum.PartType.Cylinder
		band.Size = Vector3.new(0.55, 3.55, 3.55)
		band.CFrame = CFrame.new(x, groundY + 2.3 + dy, z) * CFrame.Angles(0, 0, math.rad(90))
		band.Color = black
		band.Material = Enum.Material.Plastic
		band.Anchored = true
		band.CanCollide = false
		band.CanQuery = false
		band.CanTouch = false
		band.CastShadow = false
		band:SetAttribute("IsBarrelDeco", true)
		band.Parent = folder
	end
	-- Top stud cap
	local cap = makeBrick(folder, "BarrelCap", Vector3.new(1.2, 0.55, 1.2), CFrame.new(x, groundY + 4.85, z), yellow, false)
	cap:SetAttribute("IsBarrelDeco", true)
end

local function makeBrickRow(folder: Folder, prefix: string, x0: number, x1: number, y0: number, y1: number, depth: number, colors: { Color3 }, step: number, stagger: boolean?)
	local h = y1 - y0
	local cy = (y0 + y1) * 0.5
	local x = x0
	local idx = 1
	local offset = if stagger then step * 0.5 else 0
	while x < x1 - 0.1 do
		local w = if idx == 1 and offset > 0 then math.min(offset, x1 - x) else math.min(step, x1 - x)
		local col = colors[((idx - 1) % #colors) + 1]
		makeBrick(folder, prefix .. "_" .. idx, Vector3.new(w - 0.08, h - 0.04, depth), CFrame.new(x + w * 0.5, cy, Z), col, true)
		x += w
		idx += 1
	end
end

local function buildBrickBananaLab(folder: Folder)
	local BD = 12 -- classic 12-stud chunky Lego depth!
	local grassA = Color3.fromRGB(48, 174, 68)
	local grassB = Color3.fromRGB(62, 190, 78)
	local dirtA = Color3.fromRGB(132, 78, 42)
	local dirtB = Color3.fromRGB(152, 94, 52)
	local tanStone = Color3.fromRGB(168, 146, 114)
	local stoneA = Color3.fromRGB(142, 148, 156)
	local stoneB = Color3.fromRGB(108, 114, 124)
	local darkMetal = Color3.fromRGB(68, 74, 82)
	local woodA = Color3.fromRGB(146, 94, 48)
	local woodDark = Color3.fromRGB(98, 62, 34)
	local yellowA = Color3.fromRGB(248, 206, 36)
	local yellowB = Color3.fromRGB(232, 184, 28)
	local stemCol = Color3.fromRGB(92, 72, 36)
	local glassCol = Color3.fromRGB(128, 212, 248)
	local hazardBlack = Color3.fromRGB(36, 40, 46)

	-- Water edge trim bars (bright translucent blue Lego baseplate accent along waterline)
	makeBrick(folder, "WaterStudTrimL", Vector3.new(86, 1.0, BD + 4), CFrame.new(-72, -21.8, Z), Color3.fromRGB(36, 148, 232), false, 0.35)
	makeBrick(folder, "WaterStudTrimC", Vector3.new(66, 1.0, BD + 4), CFrame.new(0, -21.8, Z), Color3.fromRGB(36, 148, 232), false, 0.35)
	makeBrick(folder, "WaterStudTrimR", Vector3.new(86, 1.0, BD + 4), CFrame.new(72, -21.8, Z), Color3.fromRGB(36, 148, 232), false, 0.35)

	-- ==========================================================
	-- 1. LEFT ISLAND (X: -108 to -36, Grass Top Y = 4) + Yellow Banana Lab Base!
	-- ==========================================================
	makeBrickRow(folder, "L_Base", -106, -38, -22, -16, BD, { tanStone, stoneB }, 14, false)
	makeBrickRow(folder, "L_Dirt1", -108, -36, -16, -10, BD, { dirtA, dirtB }, 12, true)
	makeBrickRow(folder, "L_Dirt2", -108, -36, -10, -4, BD, { dirtB, dirtA }, 12, false)
	makeBrickRow(folder, "L_Dirt3", -108, -36, -4, 2, BD, { dirtA, dirtB }, 12, true)
	makeBrickRow(folder, "L_Grass", -108, -36, 2, 4, BD + 0.6, { grassA, grassB }, 12, false)

	-- Stepped Yellow Banana-Shaped Lab Base (iconic Lego crescent built from Parts & Wedges!)
	-- Rear solid wall slightly recessed so players can walk cleanly in front of lab doors & on balconies!
	makeBrick(folder, "BLab_Floor1", Vector3.new(44, 6, BD - 1.2), CFrame.new(-74, 7, Z - 0.6), yellowA, true)
	makeBrickWedge(folder, "BLab_BaseWedgeR", Vector3.new(BD - 1.2, 6, 8), CFrame.new(-48, 7, Z - 0.6) * CFrame.Angles(0, math.rad(-90), 0), yellowB, true)
	makeBrick(folder, "BLab_Body2", Vector3.new(36, 8, BD - 1.6), CFrame.new(-78, 14, Z - 0.8), yellowB, true)
	makeBrickWedge(folder, "BLab_CurveR", Vector3.new(BD - 1.6, 8, 8), CFrame.new(-56, 14, Z - 0.8) * CFrame.Angles(0, math.rad(-90), 0), yellowA, true)
	makeBrick(folder, "BLab_Body3", Vector3.new(26, 8, BD - 2.0), CFrame.new(-83, 22, Z - 1.0), yellowA, true)
	makeBrick(folder, "BLab_Body4", Vector3.new(20, 8, BD - 2.4), CFrame.new(-86, 30, Z - 1.2), yellowB, true)
	makeBrickWedge(folder, "BLab_Crown", Vector3.new(BD - 2.4, 8, 10), CFrame.new(-90, 38, Z - 1.2) * CFrame.Angles(0, math.rad(-90), 0), yellowA, true)
	makeBrick(folder, "BLab_CrownFlat", Vector3.new(10, 8, BD - 2.4), CFrame.new(-95, 38, Z - 1.2), yellowA, true)
	-- Banana stem top bricks!
	makeBrick(folder, "BLab_Stem1", Vector3.new(6, 5, 6), CFrame.new(-95, 44.5, Z - 1.2), stemCol, true)
	makeBrick(folder, "BLab_StemTip", Vector3.new(5, 3, 5), CFrame.new(-92, 48.0, Z - 1.2), grassA, true)

	-- Lab playable balcony ledges!
	makeBrick(folder, "BLab_BalconyR", Vector3.new(18, 2, BD + 0.6), CFrame.new(-53, 19, Z), stoneA, true)
	makeBrick(folder, "BLab_BalconyStrut", Vector3.new(2, 14, 2), CFrame.new(-46, 11, Z - 4.0), darkMetal, false)
	makeBrick(folder, "BLab_RoofLedge", Vector3.new(18, 2, BD + 0.6), CFrame.new(-85, 35, Z), stoneA, true)

	-- Lab door, porthole windows & mini radar (non-colliding crisp front brick details!)
	makeBrick(folder, "BLab_DoorFrame", Vector3.new(8.4, 10.2, 0.8), CFrame.new(-74, 9.1, Z + BD * 0.5 - 0.5), darkMetal, false)
	makeBrick(folder, "BLab_DoorGlass", Vector3.new(6.4, 8.6, 0.9), CFrame.new(-74, 9.0, Z + BD * 0.5 - 0.45), glassCol, false, 0.25)
	for _, wx in { -88, -66 } do
		makeBrick(folder, "BLab_WinFrame", Vector3.new(5.8, 5.8, 0.8), CFrame.new(wx, 14.5, Z + BD * 0.5 - 0.8), darkMetal, false)
		makeBrick(folder, "BLab_WinGlass", Vector3.new(4.2, 4.2, 0.9), CFrame.new(wx, 14.5, Z + BD * 0.5 - 0.75), glassCol, false, 0.28)
	end
	-- Specimen glass tube on left flank with a mini yellow banana brick inside!
	makeBrick(folder, "BLab_TubeBot", Vector3.new(6.2, 2.0, 6.2), CFrame.new(-102, 5.0, Z), darkMetal, true)
	makeBrick(folder, "BLab_TubeGlass", Vector3.new(5.0, 12.0, 5.0), CFrame.new(-102, 12.0, Z), glassCol, false, 0.45)
	makeBrick(folder, "BLab_TubeTop", Vector3.new(6.2, 2.0, 6.2), CFrame.new(-102, 19.0, Z), darkMetal, true)
	makeBrick(folder, "BLab_MiniBanana", Vector3.new(2.0, 6.0, 2.0), CFrame.new(-102, 12.0, Z) * CFrame.Angles(0, 0, math.rad(16)), yellowA, false)
	-- Cute radar dish on upper roof
	makeBrick(folder, "BLab_RadarPole", Vector3.new(1.4, 6, 1.4), CFrame.new(-79, 39, Z - 3.5), darkMetal, false)
	makeBrick(folder, "BLab_RadarDish", Vector3.new(6.5, 4.5, 1.4), CFrame.new(-76.5, 42.5, Z - 3.5) * CFrame.Angles(0, 0, math.rad(-26)), stoneA, false)

	-- ==========================================================
	-- 2. CENTER ISLAND (X: -26 to +26) — Stepped 2-Tier Cliff + Cave Arch + Barrels!
	-- ==========================================================
	-- Left & right lower pillars leaving a recessed brick archway cave in the center!
	makeBrickRow(folder, "C_BaseL", -26, -8, -22, -4, BD, { tanStone, dirtA }, 9, false)
	makeBrickRow(folder, "C_BaseR", 8, 26, -22, -4, BD, { dirtA, tanStone }, 9, false)
	makeBrick(folder, "C_CaveBack", Vector3.new(16, 18, 1.5), CFrame.new(0, -13, Z - BD * 0.5 + 0.8), Color3.fromRGB(36, 30, 28), false)
	makeBrickRow(folder, "C_ArchTop", -26, 26, -4, 2, BD, { dirtB, dirtA }, 13, true)
	makeBrickRow(folder, "C_GrassLow", -26, 26, 2, 4, BD + 0.6, { grassA, grassB }, 13, false)

	-- Mid playable flat tier (Y = 12, X: -18 to +18)
	makeBrickRow(folder, "C_Tier1Dirt", -18, 18, 4, 10, BD, { dirtA, dirtB }, 12, false)
	makeBrickRow(folder, "C_Tier1Grass", -18, 18, 10, 12, BD + 0.6, { grassB, grassA }, 12, true)

	-- Upper playable flat tier (Y = 24, X: -10 to +16)
	makeBrickRow(folder, "C_Tier2Dirt", -10, 16, 12, 18, BD, { stoneB, dirtA }, 13, false)
	makeBrickRow(folder, "C_Tier2DirtB", -10, 16, 18, 22, BD, { dirtB, dirtA }, 13, true)
	makeBrickRow(folder, "C_Tier2Grass", -10, 16, 22, 24, BD + 0.6, { grassA, grassB }, 13, false)

	-- Red cylinder explosive barrel props!
	makeBrickBarrel(folder, -14, 12, Z + 1.5)
	makeBrickBarrel(folder, 11, 24, Z + 1.5)

	-- Small blocky Lego tree on upper cliff left edge!
	makeBrick(folder, "C_TreeTrunk", Vector3.new(2.4, 8, 2.4), CFrame.new(-6, 28, Z - 2.6), woodDark, false)
	makeBrick(folder, "C_TreeLeaf1", Vector3.new(9.5, 2.2, 7.0), CFrame.new(-6, 33, Z - 2.6), grassA, false)
	makeBrick(folder, "C_TreeLeaf2", Vector3.new(6.8, 2.2, 5.2), CFrame.new(-6, 35.2, Z - 2.6), grassB, false)
	makeBrick(folder, "C_TreeLeaf3", Vector3.new(3.8, 2.0, 3.6), CFrame.new(-6, 37.3, Z - 2.6), grassA, false)

	-- ==========================================================
	-- 3. RIGHT ISLAND (X: +36 to +108, Grass Top Y = 4) + Factory Tower + Launch Ramp + Pipes!
	-- ==========================================================
	makeBrickRow(folder, "R_Base", 38, 106, -22, -16, BD, { stoneB, tanStone }, 14, false)
	makeBrickRow(folder, "R_Dirt1", 36, 108, -16, -10, BD, { dirtA, dirtB }, 12, true)
	makeBrickRow(folder, "R_Dirt2", 36, 108, -10, -4, BD, { dirtB, dirtA }, 12, false)
	makeBrickRow(folder, "R_Dirt3", 36, 108, -4, 2, BD, { dirtA, dirtB }, 12, true)
	makeBrickRow(folder, "R_Grass", 36, 108, 2, 4, BD + 0.6, { grassA, grassB }, 12, false)

	-- Grey blocky industrial factory/tower
	makeBrick(folder, "R_FacLow", Vector3.new(28, 12, BD - 1.2), CFrame.new(58, 10, Z - 0.6), stoneA, true)
	makeBrick(folder, "R_FacMid", Vector3.new(22, 12, BD - 1.6), CFrame.new(57, 22, Z - 0.8), stoneB, true)
	-- Hazard yellow/black trim deck at Y = 30
	for i = 0, 5 do
		makeBrick(folder, "R_Hazard_" .. i, Vector3.new(4.0, 2.0, BD + 0.4), CFrame.new(47 + i * 4.0, 29, Z), if i % 2 == 0 then yellowA else hazardBlack, true)
	end
	-- Playable factory mid balcony ledge
	makeBrick(folder, "R_Balcony", Vector3.new(14, 2, BD + 0.4), CFrame.new(45, 17, Z), stoneA, true)
	-- Factory bay door & window
	makeBrick(folder, "R_Door", Vector3.new(8.0, 9.0, 0.8), CFrame.new(58, 8.5, Z + BD * 0.5 - 0.5), darkMetal, false)
	makeBrick(folder, "R_Win", Vector3.new(6.0, 4.4, 0.8), CFrame.new(57, 22.0, Z + BD * 0.5 - 0.7), glassCol, false, 0.30)

	-- Grey industrial cylinder pipes on the back/right flank!
	for _, px in { 71, 76 } do
		local pipe = Instance.new("Part")
		pipe.Name = "R_Pipe"
		pipe.Shape = Enum.PartType.Cylinder
		pipe.Size = Vector3.new(26, 3.0, 3.0)
		pipe.CFrame = CFrame.new(px, 17, Z - 3.6) * CFrame.Angles(0, 0, math.rad(90))
		pipe.Color = stoneA
		pipe.Material = Enum.Material.Plastic
		pipe.Anchored = true
		pipe.CanCollide = false
		pipe.CanQuery = false
		pipe.CanTouch = false
		pipe.CastShadow = true
		pipe.Parent = folder
		makeBrick(folder, "R_PipeCollar", Vector3.new(3.6, 1.4, 3.6), CFrame.new(px, 29.8, Z - 3.6), darkMetal, false)
	end
	-- Horizontal elbow pipe bar
	local hPipe = Instance.new("Part")
	hPipe.Name = "R_PipeCross"
	hPipe.Shape = Enum.PartType.Cylinder
	hPipe.Size = Vector3.new(12, 2.4, 2.4)
	hPipe.CFrame = CFrame.new(68, 22, Z - 3.6)
	hPipe.Color = darkMetal
	hPipe.Material = Enum.Material.Plastic
	hPipe.Anchored = true
	hPipe.CanCollide = false
	hPipe.CanQuery = false
	hPipe.CanTouch = false
	hPipe.Parent = folder

	-- Stepped Yellow Banana Launch Ramp on right side!
	makeBrick(folder, "R_RampBase", Vector3.new(26, 6, BD - 1.2), CFrame.new(88, 7, Z - 0.6), yellowB, true)
	makeBrickWedge(folder, "R_RampWedge1", Vector3.new(BD - 1.2, 8, 12), CFrame.new(82, 14, Z - 0.6) * CFrame.Angles(0, math.rad(-90), 0), yellowA, true)
	makeBrick(folder, "R_RampStep2", Vector3.new(16, 8, BD - 1.2), CFrame.new(96, 14, Z - 0.6), yellowA, true)
	makeBrickWedge(folder, "R_RampWedge2", Vector3.new(BD - 1.2, 10, 12), CFrame.new(94, 23, Z - 0.6) * CFrame.Angles(0, math.rad(-90), 0), yellowB, true)
	makeBrick(folder, "R_RampTop", Vector3.new(10, 10, BD - 1.2), CFrame.new(102, 23, Z - 0.6), yellowA, true)
	makeBrick(folder, "R_RampTip", Vector3.new(8, 8, BD - 1.6), CFrame.new(103, 32, Z - 0.8), yellowB, true)
	makeBrick(folder, "R_RampStem", Vector3.new(4, 4.5, 4), CFrame.new(103, 38.2, Z - 0.8), stemCol, true)
	-- Launch crane arm (non-blocking high decor so players stand cleanly on roof)
	makeBrick(folder, "R_CraneMast", Vector3.new(2.2, 14, 2.2), CFrame.new(68, 36, Z - 3.6), yellowA, false)
	makeBrick(folder, "R_CraneBoom", Vector3.new(18, 2.0, 2.0), CFrame.new(75, 42.5, Z - 3.6) * CFrame.Angles(0, 0, math.rad(8)), yellowA, false)
	makeBrick(folder, "R_CraneCable", Vector3.new(0.5, 8, 0.5), CFrame.new(82, 39.2, Z - 3.6), hazardBlack, false)
	makeBrick(folder, "R_CraneCrate", Vector3.new(4.2, 4.2, 4.2), CFrame.new(82, 33.8, Z - 3.6), woodA, false)

	-- ==========================================================
	-- 4. FLAT BROWN WOODEN BRICK BRIDGES spanning BOTH gaps!
	-- ==========================================================
	for _, bxStart in { -36, 26 } do
		for i = 0, 4 do
			local px = bxStart + i * 2.0 + 1.0
			makeBrick(folder, "BridgePlank_" .. bxStart .. "_" .. i, Vector3.new(1.92, 2.0, BD - 1.4), CFrame.new(px, 3.0, Z), if i % 2 == 0 then woodA else woodDark, true)
		end
		-- Crisp back rail posts & top handrail bar (non-blocking background rail)
		makeBrick(folder, "BridgePostL_" .. bxStart, Vector3.new(1.2, 5.2, 1.2), CFrame.new(bxStart + 0.8, 6.2, Z - BD * 0.42), woodDark, false)
		makeBrick(folder, "BridgePostR_" .. bxStart, Vector3.new(1.2, 5.2, 1.2), CFrame.new(bxStart + 9.2, 6.2, Z - BD * 0.42), woodDark, false)
		makeBrick(folder, "BridgeRail_" .. bxStart, Vector3.new(10.0, 1.0, 1.0), CFrame.new(bxStart + 5.0, 8.2, Z - BD * 0.42), woodA, false)
	end
end

local BUILDERS = {
	brick_banana_lab = buildBrickBananaLab,
	kitchen_counter = buildKitchen,
	rotten_log = buildRottenLog,
	picnic_blanket = buildPicnic,
	garden_pots = buildGardenPots,
	workbench_shed = buildWorkbench,
	worm_terrarium = buildTerrarium,
}

function MapGeometryBuilders.hasCustom(mapId: string): boolean
	return StyleMapBuilders.has(mapId) or LegoMapBuilders.has(mapId) or BUILDERS[mapId] ~= nil
end

function MapGeometryBuilders.build(folder: Folder, mapDef: any): boolean
	if StyleMapBuilders.has(mapDef.id) then
		return StyleMapBuilders.build(folder, mapDef.id, false)
	end
	if LegoMapBuilders.has(mapDef.id) then
		return LegoMapBuilders.build(folder, mapDef.id, false)
	end
	local fn = BUILDERS[mapDef.id]
	if not fn then
		return false
	end
	fn(folder)
	return true
end

return MapGeometryBuilders
