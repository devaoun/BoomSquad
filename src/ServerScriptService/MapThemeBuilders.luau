-- Modular worm-scale prop & parallax backdrop builders for Boom Squad's 7 maps.
-- Follows Style 4 muted PBR material rules: built-in materials, soft colors, NO Neon on env props.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MossySurfaceStyle = require(ReplicatedStorage.Shared.MossySurfaceStyle)
local WeaponMeshData = require(ReplicatedStorage.Shared.WeaponMeshData)

local MapThemeBuilders = {}

local function placeRealMapProp(folder: Folder, templateName: string, targetHeight: number, x: number, groundY: number, z: number, sink: number, rot: CFrame?): boolean
	local lib = ServerStorage:FindFirstChild("MapProps")
	local tmpl = lib and lib:FindFirstChild(templateName)
	if not tmpl or not tmpl:IsA("Model") then
		return false
	end
	local clone = tmpl:Clone()
	clone.Name = templateName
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
	local baseRot = rot or CFrame.identity
	clone:PivotTo(CFrame.new(x, groundY, z) * baseRot)
	local cf, nsz = clone:GetBoundingBox()
	local dy = groundY - (cf.Position.Y - nsz.Y * 0.5) - sink
	clone:PivotTo(CFrame.new(x, groundY + dy, z) * baseRot)
	local fcf, fsz = clone:GetBoundingBox()
	local col = Instance.new("Part")
	col.Name = "PropCollider"
	col.Size = Vector3.new(fsz.X * 0.80, fsz.Y * 0.84, 5.0)
	col.CFrame = CFrame.new(fcf.Position.X, fcf.Position.Y, Config.PLANE_Z)
	col.Transparency = 1
	col.Anchored = true
	col.CanCollide = true
	col.CanQuery = true
	col.CanTouch = false
	col.CastShadow = false
	col.Parent = clone
	clone.Parent = folder
	return true
end

local function makeDecor(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function makeEllipse(parent: Instance, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material, transparency: number?): Part
	local p = makeDecor(parent, size, CFrame.new(pos), color, material, Enum.PartType.Block, transparency)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

local function makePropPart(model: Model, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.Parent = model
	return p
end

local function makeSolidCollider(model: Model, name: string, size: Vector3, cframe: CFrame): Part
	local col = Instance.new("Part")
	col.Name = name
	col.Size = size
	col.CFrame = cframe
	col.Transparency = 1
	col.Anchored = true
	col.CanCollide = true
	col.CanQuery = true
	col.CanTouch = false
	col.CastShadow = false
	col.Parent = model
	return col
end

local function prepVisualOnly(model: Model, castShadow: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = castShadow
		end
	end
end

local function groundModelAt(model: Model, x: number, groundY: number, z: number, sink: number, rot: CFrame?)
	local baseRot = rot or CFrame.identity
	model:PivotTo(CFrame.new(x, groundY, z) * baseRot)
	local cf, sz = model:GetBoundingBox()
	local bottomY = cf.Position.Y - sz.Y * 0.5
	local dy = groundY - bottomY - sink
	model:PivotTo(CFrame.new(x, groundY + dy, z) * baseRot)
	return model:GetBoundingBox()
end

local function makeDriftOrb(folder: Instance, center: Vector3, size: Vector3, color: Color3, driftFactor: number, transparency: number)
	local m = Instance.new("Model")
	m.Name = "Cloud"
	m:SetAttribute("DriftFactor", driftFactor)
	m.Parent = folder
	makeEllipse(m, size, center, color, Enum.Material.SmoothPlastic, transparency)
end

local function buildCartoonCloud(parent: Instance, center: Vector3, scale: number, driftFactor: number, tint: Color3?, shadeTint: Color3?)
	local cloud = WeaponMeshData.cloneAsset("Env_Cloud", nil, 5.2 * scale, true, false)
	if cloud then
		cloud.Name = "Cloud"
		cloud:SetAttribute("DriftFactor", driftFactor)
		for _, d in cloud:GetDescendants() do
			if d:IsA("BasePart") then d.CastShadow = false end
		end
		MossySurfaceStyle.styleModel(cloud, "cloud")
		if tint then
			for _, d in cloud:GetDescendants() do
				if d:IsA("BasePart") then
					d.Color = if d.Name:find("_Secondary") and shadeTint then shadeTint else tint
				end
			end
		end
		cloud:PivotTo(CFrame.new(center))
		cloud.Parent = parent
		return
	end
	local cloudM = Instance.new("Model")
	cloudM.Name = "Cloud"
	cloudM:SetAttribute("DriftFactor", driftFactor)
	cloudM.Parent = parent

	local col = tint or MossySurfaceStyle.Palette.Cloud
	local shade = shadeTint or MossySurfaceStyle.Palette.CloudShade
	local puffs = {
		{ Vector3.new(0, 0, 0), Vector3.new(20, 8, 6) * scale, col },
		{ Vector3.new(-7.5 * scale, -0.5 * scale, 0), Vector3.new(12, 6.5, 5.5) * scale, col },
		{ Vector3.new(7.5 * scale, -0.6 * scale, 0), Vector3.new(12.5, 6, 5.5) * scale, col },
		{ Vector3.new(-2.5 * scale, 2.8 * scale, 0), Vector3.new(10.5, 6.5, 5.5) * scale, col },
		{ Vector3.new(3.2 * scale, 2.3 * scale, 0), Vector3.new(9.5, 5.8, 5.2) * scale, col },
		{ Vector3.new(0, -2.1 * scale, 0.2), Vector3.new(21, 3.2, 5.8) * scale, shade },
	}
	for _, info in puffs do
		makeEllipse(cloudM, info[2], center + info[1], info[3], Enum.Material.SmoothPlastic)
	end
end

local function makeWaterline(folder: Folder, mapDef: any)
	local frontZ = Config.ISLAND_THICKNESS_Z * 0.5 + 1.2
	local foam = makeDecor(
		folder,
		Vector3.new(Config.OCEAN_HALF_X * 2, 1.15, 2.2),
		CFrame.new(0, Config.WATER_TOP_Y + 0.2, frontZ),
		mapDef.foamColor or Color3.fromRGB(232, 252, 255),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Block,
		mapDef.foamTransparency or 0.25
	)
	foam.Name = "FoamWave"
	makeDecor(
		folder,
		Vector3.new(Config.OCEAN_HALF_X * 2, 18, 2.0),
		CFrame.new(0, Config.WATER_TOP_Y - 9, frontZ + 0.2),
		mapDef.underwaterColor or Color3.fromRGB(28, 172, 224),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Block,
		0.32
	)
end

local function makeSoftSunDisc(folder: Folder, pos: Vector3, radius: number, coreCol: Color3, haloCol: Color3)
	makeEllipse(folder, Vector3.new(radius * 2.1, radius * 2.1, 2), pos + Vector3.new(0, 0, -2), haloCol, Enum.Material.SmoothPlastic, 0.65)
	makeEllipse(folder, Vector3.new(radius, radius, 2), pos, coreCol, Enum.Material.SmoothPlastic, 0.22)
end

local function makeLocalizedWaterZones(folder: Folder, mapDef: any)
	local d = Config.ISLAND_THICKNESS_Z
	local waterCol = mapDef.waterColor or Color3.fromRGB(64, 168, 218)
	local deepCol = mapDef.underwaterColor or Color3.fromRGB(38, 114, 166)
	for idx, wz in mapDef.waterZones do
		local w = math.max(1, wz.x1 - wz.x0)
		local h = math.max(1, wz.topY - wz.bottomY)
		local cx = (wz.x0 + wz.x1) * 0.5
		local cy = (wz.topY + wz.bottomY) * 0.5
		-- Translucent crystal-blue water body flush inside the 2.5D trench (submerged stone steps stay visible!)
		local body = makeDecor(
			folder,
			Vector3.new(w - 0.08, h, d - 0.16),
			CFrame.new(cx, cy, Config.PLANE_Z),
			waterCol,
			Enum.Material.Glass,
			Enum.PartType.Block,
			0.44
		)
		body.Name = "WaterZoneBody_" .. idx
		body.Reflectance = 0.18
		-- Subtle deeper blue tint at the bottom third of the trench
		makeDecor(
			folder,
			Vector3.new(w - 0.12, h * 0.42, d - 0.24),
			CFrame.new(cx, wz.bottomY + h * 0.21, Config.PLANE_Z),
			deepCol,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Block,
			0.62
		)
	end
end

-- ==========================================================
-- BACKDROPS (7 distinct worm-scale diorama backgrounds)
-- ==========================================================
function MapThemeBuilders.buildBackdrop(folder: Folder, mapDef: any)
	local style = mapDef.backdropStyle or "meadow"
	if mapDef.waterZones and #mapDef.waterZones > 0 then
		makeLocalizedWaterZones(folder, mapDef)
	elseif mapDef.hasWater ~= false then
		makeWaterline(folder, mapDef)
	end

	-- Sky-high horizontal keep-in side guards for enclosed Dig-Only maps (blocks knocked-back characters without blocking sky projectiles!)
	if mapDef.enclosedSides then
		local hw = mapDef.arenaHalfWidth or 150
		local d = Config.ISLAND_THICKNESS_Z + 6
		for _, sign in { -1, 1 } do
			local guard = Instance.new("Part")
			guard.Name = "EnclosedSkySideGuard_" .. (if sign < 0 then "L" else "R")
			guard.Size = Vector3.new(8, 160, d)
			guard.CFrame = CFrame.new(sign * (hw + 4), 152, Config.PLANE_Z)
			guard.Transparency = 1
			guard.Anchored = true
			guard.CanCollide = true
			guard.CanQuery = false
			guard.CanTouch = false
			guard.CastShadow = false
			guard.Parent = folder
		end
	end

	if style == "lego_playroom" then
		-- Full-Frustum Cozy Indoor Playroom Backdrop (1400 x 680 studs at Z = -36..-44):
		-- Seals 100% of camera angles up to the Y=+74 Castle Towers and high rocket arcs (zero skybox leak!),
		-- while framing a deep dark under-table void below Y=-22 so the dig-through floor thickness reads immediately!
		local wallW = 1400
		local plasterWarm = Color3.fromRGB(224, 212, 192)
		local ceilingCream = Color3.fromRGB(236, 228, 214)
		local shelfOak = Color3.fromRGB(168, 128, 86)
		local shelfBack = Color3.fromRGB(122, 90, 58)
		local basketWoven = Color3.fromRGB(142, 118, 92)
		local underVoid = Color3.fromRGB(24, 18, 15)
		local tableRim = Color3.fromRGB(78, 54, 38)

		-- 1) Tall warm playroom plaster wall & ceiling soffit (Y = -22 .. +390 -> zero skybox leak even on high tower shots!)
		makeDecor(folder, Vector3.new(wallW, 352, 4), CFrame.new(0, 154, -44), plasterWarm, Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(wallW, 64, 7), CFrame.new(0, 358, -41), ceilingCream, Enum.Material.SmoothPlastic)

		-- 2) Deep dark under-table abyss directly below Y = -22 (makes the 3-layer dig floor hover unmistakably over the void!)
		makeDecor(folder, Vector3.new(wallW, 6, 12), CFrame.new(0, -25, -36), tableRim, Enum.Material.Wood)
		makeDecor(folder, Vector3.new(wallW, 250, 6), CFrame.new(0, -153, -38), underVoid, Enum.Material.SmoothPlastic)

		-- 3) Center Playroom Low Storage Credenza, Woven Toy Baskets & Warm Desk Lamp (visible through the deep U-canyon!)
		makeDecor(folder, Vector3.new(96, 36, 10), CFrame.new(0, -4, -39), shelfOak, Enum.Material.Wood)
		makeDecor(folder, Vector3.new(90, 30, 8), CFrame.new(0, -4, -37.5), shelfBack, Enum.Material.Wood)
		for _, bx in { -32, -11, 11, 32 } do
			makeDecor(folder, Vector3.new(17, 11, 8), CFrame.new(bx, 3.5, -36.5), basketWoven, Enum.Material.Fabric)
			makeDecor(folder, Vector3.new(17, 11, 8), CFrame.new(bx, -11.5, -36.5), basketWoven, Enum.Material.Fabric)
		end
		-- Cozy warm bedside lamp on right end of credenza (X = +36, soft non-Neon warm shade matching Concept B2!)
		makeDecor(folder, Vector3.new(4.2, 11, 4.2), CFrame.new(36, 19.5, -38), Color3.fromRGB(212, 186, 146), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(10.5, 9.5, 10.5), CFrame.new(36, 28.5, -38), Color3.fromRGB(255, 232, 178), Enum.Material.SmoothPlastic)

		-- 4) Flanking Wooden Toy Bookcases & Out-of-Focus Plastic Brick Storage Bins (X = -82, +98, -216, +222)
		for _, sh in {
			{ x = -82, w = 58, h = 68, y = 12 },
			{ x = 98, w = 64, h = 88, y = 22 },
			{ x = -216, w = 74, h = 84, y = 20 },
			{ x = 222, w = 74, h = 84, y = 20 },
		} do
			makeDecor(folder, Vector3.new(sh.w, sh.h, 10), CFrame.new(sh.x, sh.y, -40), shelfOak, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(sh.w - 6, sh.h - 6, 8), CFrame.new(sh.x, sh.y, -38.5), shelfBack, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(sh.w - 4, 2.4, 9.5), CFrame.new(sh.x, sh.y, -38.0), shelfOak, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(sh.w - 4, 2.4, 9.5), CFrame.new(sh.x, sh.y + sh.h * 0.28, -38.0), shelfOak, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(16, 11, 7), CFrame.new(sh.x - 12, sh.y + 8, -37.2), Color3.fromRGB(64, 118, 192), Enum.Material.SmoothPlastic, Enum.PartType.Block, 0.15)
			makeDecor(folder, Vector3.new(15, 10, 7), CFrame.new(sh.x + 11, sh.y + 7.5, -37.2), Color3.fromRGB(206, 68, 58), Enum.Material.SmoothPlastic, Enum.PartType.Block, 0.15)
			makeDecor(folder, Vector3.new(14, 9, 7), CFrame.new(sh.x + 4, sh.y + sh.h * 0.28 + 6, -37.2), Color3.fromRGB(232, 190, 56), Enum.Material.SmoothPlastic, Enum.PartType.Block, 0.15)
		end

		-- 5) Soft sunlit playroom window frame high on the far-left wall (X = -265, Y = 112)
		makeDecor(folder, Vector3.new(92, 118, 3), CFrame.new(-265, 112, -41.5), Color3.fromRGB(246, 242, 232), Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(80, 104, 2.5), CFrame.new(-265, 112, -40.8), Color3.fromRGB(255, 250, 236), Enum.Material.SmoothPlastic)
		return
	end

	if style == "ant_farm_study" then
		-- Full-Frustum Naturalist Study Room & Glass Ant-Farm Frame Backdrop (1400 x 680 studs at Z = -36..-44):
		-- Matches Concept A: Open-topped oak-and-brass glass terrarium rim at Z = -5.5 (never blocks sky bombs!),
		-- warm olive-taupe plaster study wall, tall walnut bookcase packed with vintage leather books & specimen jars,
		-- articulated brass desk lamp shining warmly behind the water moat, and floating upper specimen shelf!
		local wallW = 1400
		local plasterStudy = Color3.fromRGB(168, 156, 136)
		local ceilingWarm = Color3.fromRGB(186, 174, 154)
		local oakFrame = Color3.fromRGB(118, 78, 46)
		local walnutDark = Color3.fromRGB(82, 54, 34)
		local walnutBack = Color3.fromRGB(58, 38, 24)
		local brassMetal = Color3.fromRGB(204, 166, 82)
		local underDeskVoid = Color3.fromRGB(26, 18, 13)

		-- 0) Rear Open-Topped Terrarium Glass Rim & Oak Bottom Base Molding (Z = -5.6, behind playable Z = [-5..+5]!)
		makeDecor(folder, Vector3.new(300, 0.9, 0.45), CFrame.new(0, 73.55, -5.35), Color3.fromRGB(214, 236, 242), Enum.Material.Glass, Enum.PartType.Block, 0.48)
		makeDecor(folder, Vector3.new(316, 4.8, 1.4), CFrame.new(0, -24.4, -5.75), oakFrame, Enum.Material.Wood)
		for _, bx in { -149.5, 149.5 } do
			local bPlate = makeDecor(folder, Vector3.new(17.0, 4.9, 1.6), CFrame.new(bx, -24.4, -5.65), brassMetal, Enum.Material.Metal)
			bPlate.Reflectance = 0.22
		end

		-- 1) Tall Warm Olive-Taupe Study Wall & Ceiling Soffit (Y = -22 .. +392 -> 100% zero skybox leak!)
		makeDecor(folder, Vector3.new(wallW, 354, 4), CFrame.new(0, 155, -44), plasterStudy, Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(wallW, 64, 7), CFrame.new(0, 360, -41), ceilingWarm, Enum.Material.SmoothPlastic)

		-- 2) Wooden Study Tabletop & Shadowed Under-Table Study Paneling (Y = -280 .. -22)
		makeDecor(folder, Vector3.new(wallW, 7, 12), CFrame.new(0, -25.5, -36), Color3.fromRGB(104, 70, 44), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(wallW, 252, 6), CFrame.new(0, -155, -38), underDeskVoid, Enum.Material.SmoothPlastic)

		-- 3) Tall Left Naturalist Bookcase (X = -76) + Outer Flanking Bookcases (X = -254, +264)
		local bookCols = {
			Color3.fromRGB(142, 66, 48),
			Color3.fromRGB(72, 96, 68),
			Color3.fromRGB(168, 122, 68),
			Color3.fromRGB(64, 78, 98),
			Color3.fromRGB(116, 82, 56),
		}
		for _, bc in {
			{ x = -76, w = 128, h = 148, y = 52 },
			{ x = -254, w = 110, h = 140, y = 48 },
			{ x = 264, w = 112, h = 140, y = 48 },
		} do
			makeDecor(folder, Vector3.new(bc.w, bc.h, 10), CFrame.new(bc.x, bc.y, -40), walnutDark, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(bc.w - 8, bc.h - 8, 8), CFrame.new(bc.x, bc.y, -38.4), walnutBack, Enum.Material.Wood)
			for sIdx = -1, 2 do
				local sy = bc.y - bc.h * 0.36 + (sIdx + 1) * (bc.h * 0.24)
				makeDecor(folder, Vector3.new(bc.w - 6, 2.8, 9.4), CFrame.new(bc.x, sy, -37.8), walnutDark, Enum.Material.Wood)
				-- Clusters of cloth-bound naturalist books & glass specimen jars on each shelf!
				for bIdx = 0, 5 do
					local bx = bc.x - bc.w * 0.38 + bIdx * (bc.w * 0.13)
					if (bIdx + sIdx) % 4 == 2 then
						-- Corked glass specimen jar!
						makeDecor(folder, Vector3.new(13, 8.5, 8.5), CFrame.new(bx, sy + 8.0, -37.2) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(206, 220, 214), Enum.Material.Glass, Enum.PartType.Cylinder, 0.38)
						makeDecor(folder, Vector3.new(2.4, 6.2, 6.2), CFrame.new(bx, sy + 15.2, -37.2) * CFrame.Angles(0, 0, math.rad(90)), oakFrame, Enum.Material.Wood, Enum.PartType.Cylinder)
					else
						local bh = 14 + ((bIdx * 3 + sIdx) % 5) * 1.8
						local col = bookCols[((bIdx + sIdx) % #bookCols) + 1]
						makeDecor(folder, Vector3.new(6.8, bh, 7.6), CFrame.new(bx, sy + 1.4 + bh * 0.5, -37.2), col, Enum.Material.SmoothPlastic)
					end
				end
			end
		end

		-- 4) Center-Right Wooden Writing Desk, Articulated Brass Study Lamp (X = +24) & Framed Entomology Sketch!
		makeDecor(folder, Vector3.new(146, 5.5, 11), CFrame.new(58, 12, -38), oakFrame, Enum.Material.Wood)
		makeDecor(folder, Vector3.new(7, 34, 9), CFrame.new(-6, -6, -38.5), walnutDark, Enum.Material.Wood)
		makeDecor(folder, Vector3.new(7, 34, 9), CFrame.new(122, -6, -38.5), walnutDark, Enum.Material.Wood)
		-- Articulated Brass Desk Lamp shining warmly behind the central water moat (zero Neon bloom!)
		makeDecor(folder, Vector3.new(2.6, 13, 13), CFrame.new(14, 16.0, -36.8) * CFrame.Angles(0, 0, math.rad(90)), brassMetal, Enum.Material.Metal, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(2.4, 22, 2.4), CFrame.new(10, 26.5, -36.8) * CFrame.Angles(0, 0, math.rad(22)), brassMetal, Enum.Material.Metal)
		makeDecor(folder, Vector3.new(2.2, 19, 2.2), CFrame.new(16, 42.0, -36.8) * CFrame.Angles(0, 0, math.rad(-34)), brassMetal, Enum.Material.Metal)
		makeDecor(folder, Vector3.new(13, 13, 13), CFrame.new(25, 43.5, -36.5) * CFrame.Angles(0, 0, math.rad(-28)), brassMetal, Enum.Material.Metal, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(4.5, 10.5, 10.5), CFrame.new(27, 38.5, -36.2) * CFrame.Angles(0, 0, math.rad(-28)), Color3.fromRGB(255, 238, 182), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		-- Framed botanical/insect sketch & ceramic pencil holder on the desk
		makeDecor(folder, Vector3.new(28, 22, 2.5), CFrame.new(66, 26, -38.5), oakFrame, Enum.Material.Wood)
		makeDecor(folder, Vector3.new(23, 17, 2.2), CFrame.new(66, 26, -37.8), Color3.fromRGB(232, 222, 198), Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(9.5, 6.8, 6.8), CFrame.new(42, 19.5, -37.2) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(196, 186, 168), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)

		-- 5) Upper Right Floating Wooden Wall Shelf (X = +106, Y = +88) with Potted Plant & Specimen Jars!
		makeDecor(folder, Vector3.new(98, 3.6, 10), CFrame.new(106, 88, -39), oakFrame, Enum.Material.Wood)
		makeDecor(folder, Vector3.new(12, 11, 11), CFrame.new(78, 95.2, -38) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(156, 114, 78), Enum.Material.Brick, Enum.PartType.Cylinder)
		makeEllipse(folder, Vector3.new(15, 11, 9), Vector3.new(78, 104, -38), Color3.fromRGB(82, 122, 68), Enum.Material.LeafyGrass)
		makeDecor(folder, Vector3.new(16, 10, 10), CFrame.new(108, 97.5, -38) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(206, 220, 214), Enum.Material.Glass, Enum.PartType.Cylinder, 0.38)
		makeDecor(folder, Vector3.new(13, 8.5, 8.5), CFrame.new(130, 96.0, -38) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(198, 214, 206), Enum.Material.Glass, Enum.PartType.Cylinder, 0.38)

		-- 6) Soft sunlit window frame on far left wall (X = -176, Y = +64) casting warm afternoon light
		makeDecor(folder, Vector3.new(44, 116, 3), CFrame.new(-176, 64, -41.5), Color3.fromRGB(228, 220, 202), Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(36, 104, 2.5), CFrame.new(-176, 64, -40.8), Color3.fromRGB(246, 238, 218), Enum.Material.SmoothPlastic)
		return
	end

	if style == "kitchen_feast" then
		-- Full-Room Kitchen Diorama Backdrop (1400 x 620 studs at Z = -36):
		-- Completely seals the camera frustum across ultrawide screens, max zoom-out, RMB panning, and high rocket arcs
		-- so ZERO blue skybox ever leaks behind the kitchen (auto-hidden locally while the player is in the outdoor Lobby!).
		local wallW = 1400
		-- 1) Upper kitchen plaster wall, ceiling molding & high wall cabinets (Y = 162 .. 360)
		makeDecor(folder, Vector3.new(wallW, 198, 4), CFrame.new(0, 261, -36.5), Color3.fromRGB(224, 218, 208), Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(wallW, 44, 6), CFrame.new(0, 338, -34.5), Color3.fromRGB(208, 200, 188), Enum.Material.SmoothPlastic)
		for _, cabX in { -380, -304, -228, 36, 112, 188, 264, 340 } do
			makeDecor(folder, Vector3.new(72, 96, 10), CFrame.new(cabX, 214, -31.5), Color3.fromRGB(238, 234, 224), Enum.Material.SmoothPlastic)
			makeDecor(folder, Vector3.new(64, 84, 2), CFrame.new(cabX, 214, -26.2), Color3.fromRGB(226, 220, 210), Enum.Material.SmoothPlastic)
			makeDecor(folder, Vector3.new(2.2, 12, 2.2), CFrame.new(cabX - 24, 184, -25.0), Color3.fromRGB(168, 142, 96), Enum.Material.Metal)
		end
		makeDecor(folder, Vector3.new(wallW, 4, 11), CFrame.new(0, 164, -31.2), Color3.fromRGB(172, 156, 136), Enum.Material.Wood)
		-- High brushed stainless range hood & chimney centered above the left stove (X = -96)
		makeDecor(folder, Vector3.new(96, 14, 14), CFrame.new(-96, 170, -29.5), Color3.fromRGB(192, 198, 204), Enum.Material.Metal)
		makeDecor(folder, Vector3.new(34, 170, 10), CFrame.new(-96, 262, -31.0), Color3.fromRGB(182, 188, 194), Enum.Material.Metal)

		-- 2) Tall sunlit subway-tile backsplash wall (Y = -2 .. +164, full 1400 studs wide — clean behind top HUD!)
		makeDecor(folder, Vector3.new(wallW, 166, 3), CFrame.new(0, 81, -36), Color3.fromRGB(234, 230, 222), Enum.Material.SmoothPlastic)
		for ty = 8, 152, 12 do
			makeDecor(folder, Vector3.new(wallW, 0.75, 1.2), CFrame.new(0, ty, -34.2), Color3.fromRGB(208, 202, 192), Enum.Material.SmoothPlastic)
		end
		for tx = -672, 672, 28 do
			makeDecor(folder, Vector3.new(0.75, 166, 1.2), CFrame.new(tx, 81, -34.2), Color3.fromRGB(210, 204, 194), Enum.Material.SmoothPlastic)
		end

		-- 3) Distant warm wooden countertop ledge (Y = -8 .. -1, full width)
		makeDecor(folder, Vector3.new(wallW, 7, 10), CFrame.new(0, -4.5, -31), Color3.fromRGB(196, 162, 120), Enum.Material.Wood)

		-- 4) Lower shadowed kitchen cabinets & deep floor wall sealing bottom camera view (Y = -260 .. -8)
		makeDecor(folder, Vector3.new(wallW, 124, 4), CFrame.new(0, -70, -35), Color3.fromRGB(72, 60, 50), Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(wallW, 128, 5), CFrame.new(0, -196, -36), Color3.fromRGB(48, 38, 32), Enum.Material.SmoothPlastic)
		for cx = -600, 600, 75 do
			makeDecor(folder, Vector3.new(64, 82, 2), CFrame.new(cx, -56, -32.5), Color3.fromRGB(88, 74, 62), Enum.Material.Wood)
			makeDecor(folder, Vector3.new(2.2, 12, 2), CFrame.new(cx + 23, -25, -31.2), Color3.fromRGB(168, 142, 96), Enum.Material.Metal)
		end

		-- 5) Distant kitchen fixtures along rear countertop (stove, sink/faucet, flanking canister & pot silhouettes)
		makeDecor(folder, Vector3.new(78, 12, 8), CFrame.new(-96, 4, -30), Color3.fromRGB(194, 196, 200), Enum.Material.Metal)
		for _, kx in { -122, -105, -88, -71 } do
			makeDecor(folder, Vector3.new(4, 6.2, 6.2), CFrame.new(kx, 4, -25.5) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(122, 124, 128), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		makeDecor(folder, Vector3.new(76, 6, 12), CFrame.new(92, 1.5, -30), Color3.fromRGB(178, 184, 190), Enum.Material.Metal)
		makeDecor(folder, Vector3.new(7, 38, 7), CFrame.new(106, 21, -31), Color3.fromRGB(196, 202, 208), Enum.Material.Metal)
		makeDecor(folder, Vector3.new(26, 6.2, 6.2), CFrame.new(94, 38, -31), Color3.fromRGB(196, 202, 208), Enum.Material.Metal)
		makeDecor(folder, Vector3.new(5.8, 10, 5.8), CFrame.new(82, 33, -31), Color3.fromRGB(184, 190, 196), Enum.Material.Metal)
		-- Outer counter accents when panning wide left/right
		makeDecor(folder, Vector3.new(26, 34, 26), CFrame.new(-228, 16, -30) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(204, 196, 182), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(30, 6, 30), CFrame.new(-228, 35, -30) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(156, 120, 84), Enum.Material.Wood, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(44, 28, 12), CFrame.new(232, 13, -30), Color3.fromRGB(178, 140, 98), Enum.Material.Wood)
		return
	end

	if style == "mossy_stump_voxel" then
		-- Post-Rain Voxel Backyard Garden Horizon (1400 studs wide at Z = -54..-88):
		-- Left boxwood voxel hedge with pink rosebuds + Right wooden plank fence + Sunny lawn & drifting cubic voxel clouds!
		local spanW = 1400
		-- Distant sunlit backyard lawn & deep earth band below waterline (seals bottom horizon cleanly)
		makeDecor(folder, Vector3.new(spanW, 28, 6), CFrame.new(0, -10, -58), Color3.fromRGB(124, 176, 92), Enum.Material.Grass)
		makeDecor(folder, Vector3.new(spanW, 190, 6), CFrame.new(0, -118, -60), Color3.fromRGB(58, 72, 54), Enum.Material.Slate)

		-- Left-Center Voxel Boxwood Garden Hedge (X = -700 .. -6, Y = 2 .. 25)
		makeDecor(folder, Vector3.new(694, 24, 8), CFrame.new(-353, 13, -54), Color3.fromRGB(88, 142, 70), Enum.Material.LeafyGrass)
		for hx = -320, -24, 36 do
			makeDecor(folder, Vector3.new(22, 6, 9), CFrame.new(hx, 23, -53.5), Color3.fromRGB(102, 158, 80), Enum.Material.LeafyGrass)
		end
		-- Tiny voxel rosebush flower clusters tucked along the hedge (matching Concept D!)
		for _, fx in { -44, -36, -28, -124, -132 } do
			makeDecor(folder, Vector3.new(3.2, 3.2, 2.5), CFrame.new(fx, 8 + (math.abs(fx) % 7), -49.5), Color3.fromRGB(228, 118, 134), Enum.Material.SmoothPlastic)
		end

		-- Right-Center Voxel Backyard Wooden Plank Fence (X = -6 .. +700, Y = 2 .. 24)
		makeDecor(folder, Vector3.new(706, 22, 4), CFrame.new(347, 12, -55), Color3.fromRGB(178, 154, 126), Enum.Material.WoodPlanks)
		makeDecor(folder, Vector3.new(706, 2.4, 5.2), CFrame.new(347, 18.5, -54.2), Color3.fromRGB(154, 130, 102), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(706, 2.4, 5.2), CFrame.new(347, 7.5, -54.2), Color3.fromRGB(154, 130, 102), Enum.Material.Wood)
		for px = -4, 420, 18 do
			makeDecor(folder, Vector3.new(2.6, 24.5, 5.6), CFrame.new(px, 12.8, -54.0), Color3.fromRGB(146, 122, 96), Enum.Material.Wood)
		end

		-- Soft distant voxel tree & bush silhouettes behind the fence/hedge (Z = -86)
		for _, bt in { { -188, 32, 54, 34 }, { -92, 29, 44, 28 }, { 48, 30, 48, 30 }, { 176, 34, 58, 36 }, { 268, 28, 46, 28 } } do
			makeDecor(folder, Vector3.new(bt[3], bt[4], 10), CFrame.new(bt[1], bt[2], -86), Color3.fromRGB(134, 174, 118), Enum.Material.LeafyGrass)
			makeDecor(folder, Vector3.new(bt[3] * 0.62, bt[4] * 0.55, 10), CFrame.new(bt[1] + 4, bt[2] + bt[4] * 0.45, -86), Color3.fromRGB(148, 186, 130), Enum.Material.LeafyGrass)
		end

		-- Crisp stepped cubic white Voxel Clouds drifting with the wind in the open sky!
		local cloudWhite = Color3.fromRGB(248, 251, 255)
		local cloudShade = Color3.fromRGB(218, 228, 240)
		for _, cl in {
			{ -178, 76, -84, 1.35, 0.75 },
			{ -64, 58, -96, 0.85, 0.55 },
			{ 18, 82, -88, 1.15, 0.85 },
			{ 126, 74, -82, 1.40, 0.70 },
			{ 232, 60, -94, 0.95, 0.60 },
		} do
			local cm = Instance.new("Model")
			cm.Name = "Cloud"
			cm:SetAttribute("DriftFactor", cl[5])
			cm.Parent = folder
			local s = cl[4]
			makeDecor(cm, Vector3.new(42 * s, 7.5 * s, 10), CFrame.new(cl[1], cl[2], cl[3]), cloudWhite, Enum.Material.SmoothPlastic)
			makeDecor(cm, Vector3.new(24 * s, 7.0 * s, 10), CFrame.new(cl[1] - 3 * s, cl[2] + 7.0 * s, cl[3]), cloudWhite, Enum.Material.SmoothPlastic)
			makeDecor(cm, Vector3.new(42 * s, 2.2 * s, 10.2), CFrame.new(cl[1], cl[2] - 3.2 * s, cl[3]), cloudShade, Enum.Material.SmoothPlastic)
		end
		return
	end

	if style == "bakery_picnic" then
		-- Full-Frustum Pastel Patisserie Window & Bakery Kitchen Backdrop (1400 x 620 studs at Z = -38..-76):
		-- Matches Concept C: Open pastel sky window framed by warm sunlit side window walls, cream bakery counter & lower
		-- cabinet doors (sealing the bottom view completely!), wooden rolling pin, glass pastel-powder jars & stepped pink clouds!
		local wallW = 1400
		-- 1) Soft pastel morning sky backdrop canvas behind the wide bakery window (seals high camera angles cleanly!)
		makeDecor(folder, Vector3.new(wallW, 380, 4), CFrame.new(0, 178, -78), Color3.fromRGB(214, 236, 250), Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(wallW, 96, 4), CFrame.new(0, 34, -76), Color3.fromRGB(238, 244, 248), Enum.Material.SmoothPlastic)

		-- 2) Warm cream bakery countertop & lower wooden cabinet doors (Y = -260 .. +2 across full 1400 studs!)
		makeDecor(folder, Vector3.new(wallW, 8, 12), CFrame.new(0, -2, -42), Color3.fromRGB(238, 214, 182), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(wallW, 118, 5), CFrame.new(0, -65, -45), Color3.fromRGB(228, 218, 204), Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(wallW, 136, 6), CFrame.new(0, -192, -46), Color3.fromRGB(194, 180, 164), Enum.Material.SmoothPlastic)
		for cx = -560, 560, 80 do
			makeDecor(folder, Vector3.new(68, 86, 2.2), CFrame.new(cx, -58, -42.2), Color3.fromRGB(238, 230, 218), Enum.Material.SmoothPlastic)
			makeDecor(folder, Vector3.new(2.4, 14, 2.4), CFrame.new(cx + 25, -34, -40.8), Color3.fromRGB(204, 174, 132), Enum.Material.Metal)
		end

		-- 3) Sunlit Left & Right Bakery Window Walls & Mullions (X <= -152 and X >= +152)
		local creamWall = Color3.fromRGB(244, 232, 216)
		local trimWood = Color3.fromRGB(218, 192, 160)
		local glassSun = Color3.fromRGB(255, 250, 238)
		makeDecor(folder, Vector3.new(548, 370, 6), CFrame.new(-426, 178, -44), creamWall, Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(548, 370, 6), CFrame.new(426, 178, -44), creamWall, Enum.Material.SmoothPlastic)
		-- Left & Right sunlit window panes + wooden cross mullions
		for _, side in { -1, 1 } do
			local wx = side * 198
			makeDecor(folder, Vector3.new(72, 92, 2.5), CFrame.new(wx, 52, -40.5), glassSun, Enum.Material.SmoothPlastic, Enum.PartType.Block, 0.08)
			makeDecor(folder, Vector3.new(78, 5, 4), CFrame.new(wx, 98, -39.8), trimWood, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(78, 5, 4), CFrame.new(wx, 6, -39.8), trimWood, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(4, 92, 4), CFrame.new(wx, 52, -39.8), trimWood, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(72, 4, 4), CFrame.new(wx, 52, -39.8), trimWood, Enum.Material.Wood)
		end

		-- 4) Patisserie Counter Props behind the Arena (Wooden Rolling Pin, Pastel Sugar Glass Jars & Mixing Bowls!)
		-- Wooden Rolling Pin (left-center counter X = -44)
		makeDecor(folder, Vector3.new(44, 11, 11), CFrame.new(-44, 7.5, -40) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(224, 188, 142), Enum.Material.Wood, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(62, 4.2, 4.2), CFrame.new(-44, 7.5, -40) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(198, 158, 112), Enum.Material.Wood, Enum.PartType.Cylinder)
		-- Left Glass Apothecary Jars filled with Mint & Strawberry Icing Sugar!
		makeDecor(folder, Vector3.new(46, 30, 30), CFrame.new(-118, 25, -41) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(232, 242, 246), Enum.Material.Glass, Enum.PartType.Cylinder, 0.42)
		makeDecor(folder, Vector3.new(28, 27, 27), CFrame.new(-118, 16, -41) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(206, 232, 224), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(5, 32, 32), CFrame.new(-118, 50, -41) * CFrame.Angles(0, 0, math.rad(90)), trimWood, Enum.Material.Wood, Enum.PartType.Cylinder)

		makeDecor(folder, Vector3.new(34, 24, 24), CFrame.new(-84, 19, -40) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(232, 242, 246), Enum.Material.Glass, Enum.PartType.Cylinder, 0.42)
		makeDecor(folder, Vector3.new(20, 21, 21), CFrame.new(-84, 12, -40) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(246, 206, 218), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(4, 25, 25), CFrame.new(-84, 38, -40) * CFrame.Angles(0, 0, math.rad(90)), trimWood, Enum.Material.Wood, Enum.PartType.Cylinder)

		-- Right Glass Vanilla Flour Jar & Pastel Ceramic canisters
		makeDecor(folder, Vector3.new(48, 30, 30), CFrame.new(114, 26, -41) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(232, 242, 246), Enum.Material.Glass, Enum.PartType.Cylinder, 0.42)
		makeDecor(folder, Vector3.new(32, 27, 27), CFrame.new(114, 18, -41) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(248, 238, 208), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(5, 32, 32), CFrame.new(114, 52, -41) * CFrame.Angles(0, 0, math.rad(90)), trimWood, Enum.Material.Wood, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(18, 22, 14), CFrame.new(32, 11, -40), Color3.fromRGB(204, 224, 234), Enum.Material.SmoothPlastic)

		-- 5) Stepped Pastel Blush-Pink Clouds drifting gently across the bakery window sky (exact match to Concept C!)
		local pinkCloud = Color3.fromRGB(252, 234, 238)
		local pinkShade = Color3.fromRGB(238, 212, 220)
		for _, cl in {
			{ -118, 72, -52, 1.35, 0.70 },
			{ -46, 52, -62, 0.78, 0.50 },
			{ 48, 50, -62, 0.74, 0.55 },
			{ 122, 70, -52, 1.35, 0.68 },
		} do
			local cm = Instance.new("Model")
			cm.Name = "Cloud"
			cm:SetAttribute("DriftFactor", cl[5])
			cm.Parent = folder
			local s = cl[4]
			makeDecor(cm, Vector3.new(46 * s, 6.5 * s, 8), CFrame.new(cl[1], cl[2], cl[3]), pinkCloud, Enum.Material.SmoothPlastic)
			makeDecor(cm, Vector3.new(30 * s, 6.5 * s, 8), CFrame.new(cl[1], cl[2] + 6.2 * s, cl[3]), pinkCloud, Enum.Material.SmoothPlastic)
			makeDecor(cm, Vector3.new(16 * s, 6.0 * s, 8), CFrame.new(cl[1] - 2 * s, cl[2] + 12.0 * s, cl[3]), pinkCloud, Enum.Material.SmoothPlastic)
			makeDecor(cm, Vector3.new(46 * s, 2.0 * s, 8.2), CFrame.new(cl[1], cl[2] - 2.8 * s, cl[3]), pinkShade, Enum.Material.SmoothPlastic)
		end
		return
	end

	if style == "steampunk_sink" then
		-- Full-Frustum Steampunk Brass Kitchen Sink & Plumbing Alcove Backdrop (1400 x 620 studs at Z = -34..-42):
		-- Matches Concept D: Warm cream ceramic backsplash tiles, exposed rustic red-brown brick upper wall, dark walnut
		-- wall cabinets, white farmhouse porcelain double-sink & brass twin-handle gooseneck faucet centered behind the
		-- U-Trap, vertical copper steam risers with brass pressure gauges, and shadowed walnut/copper lower cabinetry!
		local wallW = 1400
		local brickWarm = Color3.fromRGB(136, 86, 62)
		local tileCream = Color3.fromRGB(224, 210, 184)
		local groutWarm = Color3.fromRGB(192, 176, 150)
		local walnutDark = Color3.fromRGB(72, 48, 34)
		local walnutTrim = Color3.fromRGB(96, 66, 46)
		local copperPipe = Color3.fromRGB(184, 104, 62)
		local brassFixture = Color3.fromRGB(212, 170, 82)

		-- 1) Upper exposed rustic brick wall & ceiling timber beam (Y = 74 .. 360 across full 1400 studs -> zero skybox leak!)
		makeDecor(folder, Vector3.new(wallW, 286, 4), CFrame.new(0, 217, -40), brickWarm, Enum.Material.Brick)
		makeDecor(folder, Vector3.new(wallW, 38, 7), CFrame.new(0, 342, -37), walnutDark, Enum.Material.Wood)

		-- 2) Warm cream ceramic subway-tile backsplash wall (Y = -2 .. +76)
		makeDecor(folder, Vector3.new(wallW, 78, 3.5), CFrame.new(0, 37, -38), tileCream, Enum.Material.SmoothPlastic)
		for ty = 8, 68, 12 do
			makeDecor(folder, Vector3.new(wallW, 0.75, 1.2), CFrame.new(0, ty, -36.1), groutWarm, Enum.Material.SmoothPlastic)
		end
		for tx = -672, 672, 26 do
			makeDecor(folder, Vector3.new(0.75, 78, 1.2), CFrame.new(tx, 37, -36.1), groutWarm, Enum.Material.SmoothPlastic)
		end
		makeDecor(folder, Vector3.new(wallW, 3.5, 5.5), CFrame.new(0, 76, -36.5), walnutTrim, Enum.Material.Wood)

		-- 3) Flanking Dark Walnut Upper Kitchen Cabinets (X <= -96 and X >= +96, leaving center brick & gauges open!)
		for _, cabX in { -348, -264, -180, -116, 116, 180, 264, 348 } do
			makeDecor(folder, Vector3.new(62, 92, 12), CFrame.new(cabX, 132, -33.5), walnutDark, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(52, 78, 2.2), CFrame.new(cabX, 132, -27.2), walnutTrim, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(2.2, 11, 2.4), CFrame.new(cabX + (if cabX < 0 then 20 else -20), 108, -25.8), brassFixture, Enum.Material.Metal)
		end

		-- 4) Rear Stone/Wood Countertop & White Porcelain Farmhouse Double-Sink + Brass Gooseneck Faucet (centered at X = 0!)
		makeDecor(folder, Vector3.new(wallW, 7, 12), CFrame.new(0, -3.5, -33), Color3.fromRGB(168, 152, 132), Enum.Material.Slate)
		-- White porcelain farmhouse sink apron behind the foreground brass U-Trap
		makeDecor(folder, Vector3.new(112, 28, 12), CFrame.new(0, 8, -31.5), Color3.fromRGB(236, 232, 222), Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(2.4, 24, 12.4), CFrame.new(0, 8, -31.3), Color3.fromRGB(212, 206, 196), Enum.Material.SmoothPlastic)
		-- Vintage Brass Twin-Handle Gooseneck Faucet
		makeDecor(folder, Vector3.new(34, 4.5, 6), CFrame.new(0, 24, -31), brassFixture, Enum.Material.Metal)
		makeDecor(folder, Vector3.new(6.2, 34, 6.2), CFrame.new(0, 41, -31), brassFixture, Enum.Material.Metal)
		makeDecor(folder, Vector3.new(16, 5.5, 5.5), CFrame.new(0, 56, -28.5), brassFixture, Enum.Material.Metal)
		for _, hx in { -13, 13 } do
			makeDecor(folder, Vector3.new(4.5, 8, 4.5), CFrame.new(hx, 28, -31), brassFixture, Enum.Material.Metal)
			makeDecor(folder, Vector3.new(9.5, 2.4, 3.2), CFrame.new(hx + (if hx < 0 then -2 else 2), 32, -31), brassFixture, Enum.Material.Metal)
		end

		-- 5) Background Vertical Copper Steam Pipes, Brass Pressure Gauges & Vintage Brass Water Boiler (exact Concept D framing!)
		for _, px in { -64, 68 } do
			makeDecor(folder, Vector3.new(220, 6.5, 6.5), CFrame.new(px, 112, -34) * CFrame.Angles(0, 0, math.rad(90)), copperPipe, Enum.Material.Metal, Enum.PartType.Cylinder)
			makeDecor(folder, Vector3.new(4, 10.2, 10.2), CFrame.new(px, 64, -34) * CFrame.Angles(0, 0, math.rad(90)), brassFixture, Enum.Material.Metal, Enum.PartType.Cylinder)
			-- Mounted round brass pressure gauge on each vertical riser
			makeDecor(folder, Vector3.new(3.5, 16, 16), CFrame.new(px, 108, -31.5) * CFrame.Angles(0, math.rad(90), 0), brassFixture, Enum.Material.Metal, Enum.PartType.Cylinder)
			makeDecor(folder, Vector3.new(3.8, 12, 12), CFrame.new(px, 108, -31.2) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(242, 234, 212), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		end
		-- Horizontal copper wall pipes & right-counter brass hot-water urn/boiler
		makeDecor(folder, Vector3.new(380, 5.2, 5.2), CFrame.new(-254, 64, -34.5) * CFrame.Angles(0, 0, math.rad(90)), copperPipe, Enum.Material.Metal, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(380, 5.2, 5.2), CFrame.new(258, 64, -34.5) * CFrame.Angles(0, 0, math.rad(90)), copperPipe, Enum.Material.Metal, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(42, 26, 26), CFrame.new(98, 21, -32) * CFrame.Angles(0, 0, math.rad(90)), brassFixture, Enum.Material.Metal, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(4, 15, 15), CFrame.new(98, 46, -32) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(178, 46, 38), Enum.Material.Metal, Enum.PartType.Cylinder)
		-- Left counter ceramic utensil crock
		makeDecor(folder, Vector3.new(24, 17, 17), CFrame.new(-92, 12, -32) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(214, 206, 192), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)

		-- 6) Deep Under-Sink Walnut & Riveted Bronze Alcove Wall (Y = -260 .. -7 -> completely seals bottom camera frustum!)
		makeDecor(folder, Vector3.new(wallW, 122, 5), CFrame.new(0, -68, -36), Color3.fromRGB(52, 38, 28), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(wallW, 134, 6), CFrame.new(0, -195, -37), Color3.fromRGB(34, 26, 20), Enum.Material.Slate)
		for cx = -560, 560, 80 do
			makeDecor(folder, Vector3.new(66, 84, 2.2), CFrame.new(cx, -58, -33.2), walnutDark, Enum.Material.Wood)
			makeDecor(folder, Vector3.new(2.2, 12, 2.2), CFrame.new(cx + 24, -28, -31.8), brassFixture, Enum.Material.Metal)
		end
		return
	end

	if style == "style_world" then
		-- 10 Distinct Non-Lego Art-Direction Backdrops (smooth non-stud materials matching each style!)
		local function smoothDecor(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?, transp: number?): Part
			local p = Instance.new("Part")
			p.Shape = shape or Enum.PartType.Block
			p.Size = size
			p.CFrame = cf
			p.Color = color
			p.Material = mat
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Transparency = transp or 0
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = folder
			return p
		end

		local id = mapDef.id
		if id == "style_realistic_pbr" then
			makeSoftSunDisc(folder, Vector3.new(-174, 78, -172), 18, Color3.fromRGB(255, 246, 212), Color3.fromRGB(242, 224, 178))
			for _, tx in { -156, -48, 74, 172 } do
				smoothDecor(Vector3.new(180, 28, 28), CFrame.new(tx, 48, -134) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(76, 56, 42), Enum.Material.Wood, Enum.PartType.Cylinder)
				smoothDecor(Vector3.new(48, 12, 12), CFrame.new(tx - 16, -12, -132) * CFrame.Angles(0, 0, math.rad(28)), Color3.fromRGB(68, 50, 38), Enum.Material.Wood)
				smoothDecor(Vector3.new(48, 12, 12), CFrame.new(tx + 16, -12, -132) * CFrame.Angles(0, 0, math.rad(-28)), Color3.fromRGB(68, 50, 38), Enum.Material.Wood)
				makeEllipse(folder, Vector3.new(112, 42, 28), Vector3.new(tx, 96, -126), Color3.fromRGB(54, 92, 50), Enum.Material.LeafyGrass)
				makeEllipse(folder, Vector3.new(84, 34, 24), Vector3.new(tx + 24, 84, -124), Color3.fromRGB(66, 108, 58), Enum.Material.LeafyGrass)
			end
			for _, c in { { -112, 62, 1.25 }, { 8, 70, 1.45 }, { 126, 62, 1.30 } } do
				buildCartoonCloud(folder, Vector3.new(c[1], c[2], -96), c[3], 0.7, Color3.fromRGB(238, 244, 236), Color3.fromRGB(204, 218, 208))
			end
		elseif id == "style_lowpoly_stylized" then
			-- Faceted geometric mountain peaks & triangular clouds!
			for _, m in { { -145, 58, 86, Color3.fromRGB(122, 176, 214) }, { -28, 72, 108, Color3.fromRGB(102, 158, 198) }, { 116, 62, 92, Color3.fromRGB(132, 184, 220) } } do
				local wpL = Instance.new("WedgePart")
				wpL.Size = Vector3.new(12, m[2], m[3] * 0.5)
				wpL.CFrame = CFrame.new(m[1] - m[3] * 0.25, m[2] * 0.5 - 22, -134) * CFrame.Angles(0, math.rad(90), 0)
				wpL.Color = m[4]
				wpL.Material = Enum.Material.SmoothPlastic
				wpL.Anchored = true; wpL.CanCollide = false; wpL.CanQuery = false; wpL.CanTouch = false
				wpL.Parent = folder
				local wpR = Instance.new("WedgePart")
				wpR.Size = Vector3.new(12, m[2], m[3] * 0.5)
				wpR.CFrame = CFrame.new(m[1] + m[3] * 0.25, m[2] * 0.5 - 22, -134) * CFrame.Angles(0, math.rad(-90), 0)
				wpR.Color = m[4]:Lerp(Color3.new(1, 1, 1), 0.16)
				wpR.Material = Enum.Material.SmoothPlastic
				wpR.Anchored = true; wpR.CanCollide = false; wpR.CanQuery = false; wpR.CanTouch = false
				wpR.Parent = folder
			end
			for _, cx in { -135, -34, 68, 154 } do
				smoothDecor(Vector3.new(30, 8, 8), CFrame.new(cx, 64, -88) * CFrame.Angles(0, 0, math.rad(6)), Color3.fromRGB(250, 252, 255), Enum.Material.SmoothPlastic)
			end
		elseif id == "style_voxel_craft" then
			-- Square voxel sun, cubic clouds & giant voxel trees!
			smoothDecor(Vector3.new(22, 22, 4), CFrame.new(-126, 74, -150), Color3.fromRGB(255, 238, 112), Enum.Material.Neon, Enum.PartType.Block, 0.12)
			for _, tx in { -150, 146 } do
				smoothDecor(Vector3.new(16, 68, 16), CFrame.new(tx, 12, -126), Color3.fromRGB(112, 78, 46), Enum.Material.Wood)
				smoothDecor(Vector3.new(52, 28, 20), CFrame.new(tx, 58, -126), Color3.fromRGB(76, 156, 58), Enum.Material.Grass)
			end
			for _, cx in { -136, -32, 64, 152 } do
				smoothDecor(Vector3.new(36, 8, 10), CFrame.new(cx, 66, -92), Color3.fromRGB(248, 250, 255), Enum.Material.SmoothPlastic)
				smoothDecor(Vector3.new(20, 8, 10), CFrame.new(cx + 4, 74, -92), Color3.fromRGB(248, 250, 255), Enum.Material.SmoothPlastic)
			end
		elseif id == "style_steampunk_brass" then
			-- Giant interlocking clockwork brass cogwheels & copper steam pipes!
			for _, g in { { -116, 42, 78, Color3.fromRGB(186, 142, 62) }, { -42, 58, 54, Color3.fromRGB(162, 92, 56) }, { 108, 38, 84, Color3.fromRGB(198, 154, 68) } } do
				smoothDecor(Vector3.new(8, g[3], g[3]), CFrame.new(g[1], g[2], -132) * CFrame.Angles(0, math.rad(90), 0), g[4], Enum.Material.Metal, Enum.PartType.Cylinder)
				smoothDecor(Vector3.new(10, g[3] * 0.42, g[3] * 0.42), CFrame.new(g[1], g[2], -130) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(72, 58, 46), Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
			end
			for _, cx in { -130, 6, 128 } do
				buildCartoonCloud(folder, Vector3.new(cx, 68, -90), 1.25, 0.85, Color3.fromRGB(236, 224, 202), Color3.fromRGB(198, 182, 156))
			end
		elseif id == "style_candy_pastel" then
			-- Giant pastel lollipops & cotton-candy pink clouds!
			for _, lp in { { -136, Color3.fromRGB(255, 122, 176) }, { 138, Color3.fromRGB(122, 232, 204) } } do
				smoothDecor(Vector3.new(6, 78, 6), CFrame.new(lp[1], 10, -126), Color3.fromRGB(252, 246, 238), Enum.Material.SmoothPlastic)
				smoothDecor(Vector3.new(10, 48, 48), CFrame.new(lp[1], 56, -125) * CFrame.Angles(0, math.rad(90), 0), lp[2], Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			end
			for _, cx in { -118, 0, 118 } do
				buildCartoonCloud(folder, Vector3.new(cx, 66, -92), 1.35, 0.75, Color3.fromRGB(255, 232, 244), Color3.fromRGB(244, 196, 222))
			end
		end
		return
	end

	if style == "brick_world" then
		-- Worm-Scale Lego Backdrop: giant distant everyday objects far behind (Z = -105..-140)
		-- so the player ALWAYS feels like a tiny 3 cm worm!
		local function brickDecor(size: Vector3, pos: Vector3, color: Color3, transp: number?)
			local p = Instance.new("Part")
			p.Size = size
			p.CFrame = CFrame.new(pos)
			p.Color = color
			p.Material = Enum.Material.Plastic
			p.TopSurface = Enum.SurfaceType.Studs
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Transparency = transp or 0
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = folder
			return p
		end

		local id = mapDef.id
		-- Stepped blocky clouds in bright outdoor / window-lit skies
		local cloudTint = Color3.fromRGB(248, 250, 255)
		local cloudSpecs = {
			{ -150, 58, -78, 1.15 },
			{ -58, 70, -90, 1.35 },
			{ 36, 62, -82, 1.2 },
			{ 142, 66, -88, 1.3 },
		}
		for _, c in cloudSpecs do
			local cx, cy, cz, s = c[1], c[2], c[3], c[4]
			brickDecor(Vector3.new(32 * s, 6.5 * s, 8), Vector3.new(cx, cy, cz), cloudTint)
			brickDecor(Vector3.new(20 * s, 6.5 * s, 8), Vector3.new(cx - 2 * s, cy + 6 * s, cz), cloudTint)
		end

		-- Theme-specific GIANT WORM-SCALE background silhouettes!
		if id == "kitchen_counter" then
			-- Giant Milk Carton, Ceramic Tile Backsplash & Giant Mug silhouette!
			brickDecor(Vector3.new(44, 78, 18), Vector3.new(-135, 18, -122), Color3.fromRGB(238, 244, 250))
			brickDecor(Vector3.new(44, 18, 18), Vector3.new(-135, 64, -122), Color3.fromRGB(64, 148, 224))
			brickDecor(Vector3.new(56, 46, 18), Vector3.new(128, 2, -124), Color3.fromRGB(196, 86, 72))
		end
		return
	end

	if style == "meadow" then
		makeSoftSunDisc(folder, Vector3.new(-132, 74, -180), 18, Color3.fromRGB(252, 246, 212), Color3.fromRGB(246, 232, 188))
		local farColor = Color3.fromRGB(99, 136, 151)
		local midColor = Color3.fromRGB(84, 120, 114)
		local midGrass = Color3.fromRGB(99, 139, 113)
		local farIslands = {
			{ Vector3.new(-245, -24, -155), Vector3.new(125, 46, 18), farColor, false },
			{ Vector3.new(-105, -26, -176), Vector3.new(145, 52, 18), farColor, false },
			{ Vector3.new(35, -25, -170), Vector3.new(140, 48, 18), farColor, false },
			{ Vector3.new(195, -22, -156), Vector3.new(135, 54, 18), farColor, false },
			{ Vector3.new(-250, -22, -110), Vector3.new(82, 36, 16), midColor, true },
			{ Vector3.new(240, -22, -110), Vector3.new(84, 38, 16), midColor, true },
			{ Vector3.new(-18, -26, -112), Vector3.new(96, 32, 16), midColor, true },
		}
		for idx, info in farIslands do
			local p, s, c = info[1], info[2], info[3]
			local meshScale = math.max(10, s.X / 5.2)
			local islMesh = WeaponMeshData.cloneAsset("Env_FarIsland", nil, meshScale, true, false)
			if islMesh then
				islMesh.Name = "FarIsland_" .. idx
				for _, d in islMesh:GetDescendants() do
					if d:IsA("BasePart") then
						d.CastShadow = false
						if d.Name:find("_Primary") then d.Color = c end
					end
				end
				islMesh:PivotTo(CFrame.new(p + Vector3.new(0, 12, 0)) * CFrame.Angles(0, math.rad((idx % 2 == 0) and 180 or 0), 0))
				islMesh.Parent = folder
			else
				makeEllipse(folder, s, p, c, Enum.Material.Fabric)
				if info[4] then
					makeEllipse(folder, Vector3.new(s.X * 0.72, 6, s.Z * 0.9), p + Vector3.new(0, s.Y * 0.36, 0), midGrass, Enum.Material.Fabric)
				end
			end
		end
		local cloudSpots = {
			{ Vector3.new(-205, 48, -94), 1.45, 1.25 },
			{ Vector3.new(-118, 66, -122), 1.75, 0.72 },
			{ Vector3.new(-28, 56, -92), 1.4, 1.15 },
			{ Vector3.new(64, 68, -118), 1.65, 0.8 },
			{ Vector3.new(152, 46, -96), 1.35, 1.1 },
			{ Vector3.new(212, 36, -118), 1.25, 0.88 },
			{ Vector3.new(-158, 28, -138), 1.1, 0.58 },
			{ Vector3.new(108, 24, -130), 1.15, 0.68 },
		}
		for _, info in cloudSpots do
			buildCartoonCloud(folder, info[1], info[2], info[3])
		end

	elseif style == "kitchen" then
		-- Cream tiled kitchen backsplash wall behind the cutting board!
		makeDecor(folder, Vector3.new(540, 210, 6), CFrame.new(0, 56, -118), Color3.fromRGB(224, 214, 194), Enum.Material.CeramicTiles)
		-- Grout trim band / lower counter edge
		makeDecor(folder, Vector3.new(540, 22, 14), CFrame.new(0, -18, -96), Color3.fromRGB(168, 156, 138), Enum.Material.SmoothPlastic)
		-- Subtle checkered backsplash accent strip
		for i = -14, 14 do
			local c = if (i % 2 == 0) then Color3.fromRGB(178, 196, 186) else Color3.fromRGB(238, 232, 216)
			makeDecor(folder, Vector3.new(18, 16, 2), CFrame.new(i * 18, 14, -114), c, Enum.Material.SmoothPlastic)
		end
		-- Giant sunlit kitchen window with mullions on upper left
		makeDecor(folder, Vector3.new(96, 78, 2.5), CFrame.new(-118, 66, -114), Color3.fromRGB(240, 246, 238), Enum.Material.SmoothPlastic, Enum.PartType.Block, 0.08)
		makeDecor(folder, Vector3.new(106, 6, 4.5), CFrame.new(-118, 27, -112), Color3.fromRGB(142, 114, 86), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(106, 5, 4.5), CFrame.new(-118, 105, -112), Color3.fromRGB(142, 114, 86), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(5, 82, 4.5), CFrame.new(-168, 66, -112), Color3.fromRGB(142, 114, 86), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(5, 82, 4.5), CFrame.new(-68, 66, -112), Color3.fromRGB(142, 114, 86), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(4, 78, 3.8), CFrame.new(-118, 66, -112), Color3.fromRGB(142, 114, 86), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(98, 4, 3.8), CFrame.new(-118, 66, -112), Color3.fromRGB(142, 114, 86), Enum.Material.Wood)
		-- Giant hanging wooden shelf on right with ceramic jars & breadbox
		makeDecor(folder, Vector3.new(188, 7, 16), CFrame.new(88, 52, -104), Color3.fromRGB(132, 98, 68), Enum.Material.WoodPlanks)
		makeDecor(folder, Vector3.new(34, 28, 18), CFrame.new(42, 72, -104) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(204, 212, 198), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(26, 22, 16), CFrame.new(94, 66, -104), Color3.fromRGB(186, 112, 96), Enum.Material.SmoothPlastic)
		makeDecor(folder, Vector3.new(38, 28, 18), CFrame.new(142, 69, -104), Color3.fromRGB(168, 188, 196), Enum.Material.SmoothPlastic)
		-- Giant toaster silhouette on rear counter
		makeDecor(folder, Vector3.new(56, 38, 24), CFrame.new(16, 10, -96), Color3.fromRGB(162, 166, 164), Enum.Material.Metal)
		makeDecor(folder, Vector3.new(44, 10, 14), CFrame.new(16, 31, -96), Color3.fromRGB(208, 164, 104), Enum.Material.Wood)
		-- Giant ceramic coffee mug silhouette behind left hill
		makeDecor(folder, Vector3.new(48, 38, 38), CFrame.new(-158, 8, -90) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(196, 128, 108), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeDecor(folder, Vector3.new(46, 38, 12), CFrame.new(-128, 8, -90), Color3.fromRGB(196, 128, 108), Enum.Material.SmoothPlastic)
		-- Rising gentle steam wisps (drifting as Cloud models!)
		local steamSpots = {
			{ Vector3.new(-158, 42, -88), 0.72, 0.7 },
			{ Vector3.new(16, 52, -92), 0.85, 0.9 },
			{ Vector3.new(-62, 62, -96), 0.95, 0.65 },
			{ Vector3.new(98, 46, -88), 0.75, 0.8 },
			{ Vector3.new(-16, 72, -102), 1.05, 0.5 },
			{ Vector3.new(152, 58, -94), 0.82, 0.75 },
		}
		for _, s in steamSpots do
			buildCartoonCloud(folder, s[1], s[2], s[3], Color3.fromRGB(246, 244, 236), Color3.fromRGB(224, 222, 214))
		end

	end
end

-- ==========================================================
-- PROPS (solid destructible cover + worm-scale landmarks)
-- ==========================================================
function MapThemeBuilders.buildProp(folder: Folder, kind: string, x: number, groundY: number, scale: number, foreground: boolean?)
	local z = if foreground then (Config.PLANE_Z + 2.4) else Config.PLANE_Z
	local s = scale or 1.0

	-- Existing Blender Env_* props (Practice Meadow & shared foliage)
	if kind == "pine_tree" then
		local mesh = WeaponMeshData.cloneAsset("Env_PineTree", nil, 2.05 * s, true, false)
		if mesh then
			mesh.Name = "PineTree"
			MossySurfaceStyle.styleModel(mesh, "tree")
			prepVisualOnly(mesh, true)
			groundModelAt(mesh, x, groundY, Config.PLANE_Z, 0.35 * s)
			makeSolidCollider(mesh, "TrunkCollider", Vector3.new(1.85 * s, 5.1 * s, 5.2), CFrame.new(x, groundY + 2.35 * s, Config.PLANE_Z))
			makeSolidCollider(mesh, "CanopyLowCollider", Vector3.new(3.9 * s, 2.2 * s, 5.0), CFrame.new(x, groundY + 4.35 * s, Config.PLANE_Z))
			makeSolidCollider(mesh, "CanopyTopCollider", Vector3.new(2.3 * s, 2.0 * s, 4.8), CFrame.new(x, groundY + 6.1 * s, Config.PLANE_Z))
			mesh.Parent = folder
			return
		end
		local model = Instance.new("Model")
		model.Name = "PineTree"
		model.Parent = folder
		local trunkH = 3.2 * s
		makePropPart(model, Vector3.new(trunkH, 1.05 * s, 1.05 * s), CFrame.new(x, groundY + trunkH * 0.5 - 0.3, Config.PLANE_Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(190, 160, 128), Enum.Material.Wood, Enum.PartType.Cylinder)
		local foliageColors = { Color3.fromRGB(196, 220, 185), Color3.fromRGB(210, 230, 195), Color3.fromRGB(226, 240, 212) }
		for i, c in foliageColors do
			local w = (4.6 - i * 1.15) * s
			local yOff = groundY + trunkH + i * 1.45 * s - 0.4
			makePropPart(model, Vector3.new(w, 2.3 * s, w * 0.72), CFrame.new(x, yOff, Config.PLANE_Z), c, Enum.Material.LeafyGrass, Enum.PartType.Ball)
		end
		makeSolidCollider(model, "TrunkCollider", Vector3.new(1.5 * s, trunkH, 5.0), CFrame.new(x, groundY + trunkH * 0.5 - 0.2, Config.PLANE_Z))
		makeSolidCollider(model, "CanopyCollider", Vector3.new(3.8 * s, 3.6 * s, 4.8), CFrame.new(x, groundY + trunkH + 1.4 * s, Config.PLANE_Z))
		return
	elseif kind == "boulder" then
		local mesh = WeaponMeshData.cloneAsset("Env_Boulder", nil, 1.48 * s, true, false)
		if mesh then
			mesh.Name = "Boulder"
			MossySurfaceStyle.styleModel(mesh, "boulder")
			prepVisualOnly(mesh, true)
			local _, sz = groundModelAt(mesh, x, groundY, Config.PLANE_Z, 0.28 * s, CFrame.Angles(0, math.rad(((x * 13) % 44) - 22), 0))
			makeSolidCollider(mesh, "RockCollider", Vector3.new(sz.X * 0.88, sz.Y * 0.90, 5.0), CFrame.new(x, groundY + sz.Y * 0.40 - 0.12, Config.PLANE_Z))
			mesh.Parent = folder
			return
		end
		local model = Instance.new("Model")
		model.Name = "Boulder"
		model.Parent = folder
		makePropPart(model, Vector3.new(2.8 * s, 2.0 * s, 2.2 * s), CFrame.new(x, groundY + 0.4 * s, Config.PLANE_Z), Color3.fromRGB(196, 208, 198), Enum.Material.Rock, Enum.PartType.Ball)
		makeSolidCollider(model, "RockCollider", Vector3.new(2.5 * s, 1.8 * s, 5.0), CFrame.new(x, groundY + 0.65 * s, Config.PLANE_Z))
		return
	elseif kind == "flowers" then
		local mesh = WeaponMeshData.cloneAsset("Env_Flowers", nil, 1.65, true, false)
		if mesh then
			mesh.Name = "Flowers"
			MossySurfaceStyle.styleModel(mesh, "flowers")
			prepVisualOnly(mesh, false)
			groundModelAt(mesh, x, groundY, Config.PLANE_Z + 2.35, 0.15)
			mesh.Parent = folder
			return
		end
		local model = Instance.new("Model")
		model.Name = "Flowers"
		model.Parent = folder
		local petalColors = { MossySurfaceStyle.Palette.FlowerRose, MossySurfaceStyle.Palette.FlowerCream, MossySurfaceStyle.Palette.FlowerAmber }
		for i = -1, 1 do
			local fx = x + i * 1.1
			makePropPart(model, Vector3.new(0.18, 1.0, 0.18), CFrame.new(fx, groundY + 0.35, Config.PLANE_Z + 2.35), Color3.fromRGB(188, 208, 168), Enum.Material.Grass)
			makePropPart(model, Vector3.new(0.75, 0.75, 0.75), CFrame.new(fx, groundY + 0.95, Config.PLANE_Z + 2.35), petalColors[((i + 1) % #petalColors) + 1], Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		end
		return
	elseif kind == "sign" then
		local mesh = WeaponMeshData.cloneAsset("Env_DangerSign", nil, 1.62, true, false)
		if mesh then
			mesh.Name = "DangerSign"
			MossySurfaceStyle.styleModel(mesh, "sign")
			prepVisualOnly(mesh, false)
			groundModelAt(mesh, x, groundY, Config.PLANE_Z + 2.45, 0.25)
			mesh.Parent = folder
			return
		end
		local model = Instance.new("Model")
		model.Name = "DangerSign"
		model.Parent = folder
		makePropPart(model, Vector3.new(0.42, 3.2, 0.42), CFrame.new(x, groundY + 1.3, Config.PLANE_Z + 2.45), MossySurfaceStyle.Palette.SignDark, Enum.Material.Wood)
		makePropPart(model, Vector3.new(2.8, 1.65, 0.36), CFrame.new(x, groundY + 2.75, Config.PLANE_Z + 2.45) * CFrame.Angles(0, 0, math.rad(-5)), MossySurfaceStyle.Palette.SignWood, Enum.Material.Wood)
		makePropPart(model, Vector3.new(0.4, 0.95, 0.45), CFrame.new(x - 0.5, groundY + 2.8, Config.PLANE_Z + 2.49) * CFrame.Angles(0, 0, math.rad(18)), MossySurfaceStyle.Palette.SignAccent, Enum.Material.SmoothPlastic)
		makePropPart(model, Vector3.new(0.4, 0.95, 0.45), CFrame.new(x + 0.5, groundY + 2.8, Config.PLANE_Z + 2.49) * CFrame.Angles(0, 0, math.rad(-18)), MossySurfaceStyle.Palette.SignAccent, Enum.Material.SmoothPlastic)
		return
	end

	-- Use real textured 3D assets from ServerStorage.MapProps whenever available!
	if kind == "apple" and placeRealMapProp(folder, "M_Apple", 4.6 * s, x, groundY, z, 0.25 * s) then return end
	if kind == "tomato_slice" and placeRealMapProp(folder, "M_Tomato", 4.4 * s, x, groundY, z, 0.25 * s) then return end
	if kind == "mug" and placeRealMapProp(folder, "M_CoffeeMug", 5.2 * s, x, groundY, z, 0.2 * s) then return end
	if kind == "donut" and placeRealMapProp(folder, "M_Donut", 4.2 * s, x, groundY, z, 0.15 * s, CFrame.Angles(math.rad(90), 0, 0)) then return end
	if kind == "mushroom_red" and placeRealMapProp(folder, "M_MushroomRed", 5.8 * s, x, groundY, z, 0.35 * s) then return end
	if kind == "mushroom_cluster" and placeRealMapProp(folder, "M_MushroomRed", 4.6 * s, x, groundY, z, 0.3 * s) then return end
	if kind == "cupcake" and placeRealMapProp(folder, "M_GiantCupcake", 6.2 * s, x, groundY, z, 0.2 * s) then return end
	if kind == "watermelon_wedge" and placeRealMapProp(folder, "M_WatermelonSlice", 4.8 * s, x, groundY, z, 0.2 * s) then return end

	-- New worm-scale themed props (chunky scale so players feel genuinely worm-sized!)
	s = s * 1.42
	local model = Instance.new("Model")
	model.Name = kind
	model.Parent = folder

	if kind == "cheese_wedge" then
		makePropPart(model, Vector3.new(4.2 * s, 3.4 * s, 4.4 * s), CFrame.new(x, groundY + 1.55 * s, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(232, 192, 82), Enum.Material.SmoothPlastic, Enum.PartType.Wedge)
		-- Holes recessed in front
		makePropPart(model, Vector3.new(1.1 * s, 1.1 * s, 0.3 * s), CFrame.new(x - 0.6 * s, groundY + 1.0 * s, z + 2.1 * s), Color3.fromRGB(186, 140, 48), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		makePropPart(model, Vector3.new(0.8 * s, 0.8 * s, 0.3 * s), CFrame.new(x + 0.9 * s, groundY + 1.45 * s, z + 2.1 * s), Color3.fromRGB(186, 140, 48), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		makeSolidCollider(model, "PropCollider", Vector3.new(4.0 * s, 3.1 * s, 5.0), CFrame.new(x, groundY + 1.45 * s, z))

	elseif kind == "shaker_salt" or kind == "shaker_pepper" then
		local bodyCol = if kind == "shaker_salt" then Color3.fromRGB(232, 232, 224) else Color3.fromRGB(92, 74, 62)
		makePropPart(model, Vector3.new(4.6 * s, 2.8 * s, 2.8 * s), CFrame.new(x, groundY + 2.2 * s, z) * CFrame.Angles(0, 0, math.rad(90)), bodyCol, Enum.Material.Glass, Enum.PartType.Cylinder, 0.14)
		makePropPart(model, Vector3.new(1.2 * s, 2.9 * s, 2.9 * s), CFrame.new(x, groundY + 4.9 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(178, 184, 182), Enum.Material.Metal, Enum.PartType.Cylinder)
		makeSolidCollider(model, "PropCollider", Vector3.new(2.8 * s, 5.3 * s, 5.0), CFrame.new(x, groundY + 2.5 * s, z))

	elseif kind == "donut" then
		makePropPart(model, Vector3.new(4.8 * s, 2.0 * s, 4.4 * s), CFrame.new(x, groundY + 0.9 * s, z), Color3.fromRGB(204, 152, 92), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		makePropPart(model, Vector3.new(4.6 * s, 1.15 * s, 4.2 * s), CFrame.new(x, groundY + 1.35 * s, z), Color3.fromRGB(214, 128, 146), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		makePropPart(model, Vector3.new(1.8 * s, 1.4 * s, 1.4 * s), CFrame.new(x, groundY + 1.45 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(108, 72, 48), Enum.Material.Wood, Enum.PartType.Cylinder)
		local sprCols = { Color3.fromRGB(238, 218, 114), Color3.fromRGB(132, 198, 204), Color3.fromRGB(240, 240, 232) }
		for i = 1, 5 do
			local a = i * 1.25
			makePropPart(model, Vector3.new(0.65 * s, 0.22 * s, 0.24 * s), CFrame.new(x + math.cos(a) * 1.45 * s, groundY + 1.88 * s, z + math.sin(a) * 1.2 * s) * CFrame.Angles(0, a, 0), sprCols[(i % #sprCols) + 1], Enum.Material.SmoothPlastic)
		end
		makeSolidCollider(model, "PropCollider", Vector3.new(4.4 * s, 1.9 * s, 5.0), CFrame.new(x, groundY + 0.9 * s, z))

	elseif kind == "apple" then
		makePropPart(model, Vector3.new(3.4 * s, 3.2 * s, 3.2 * s), CFrame.new(x, groundY + 1.45 * s, z), Color3.fromRGB(192, 68, 58), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		makePropPart(model, Vector3.new(0.32 * s, 1.15 * s, 0.32 * s), CFrame.new(x, groundY + 3.2 * s, z) * CFrame.Angles(0, 0, math.rad(-14)), Color3.fromRGB(98, 70, 46), Enum.Material.Wood)
		makePropPart(model, Vector3.new(1.25 * s, 0.42 * s, 0.65 * s), CFrame.new(x + 0.65 * s, groundY + 3.35 * s, z) * CFrame.Angles(0, 0, math.rad(22)), Color3.fromRGB(88, 148, 72), Enum.Material.LeafyGrass, Enum.PartType.Ball)
		makeSolidCollider(model, "PropCollider", Vector3.new(3.1 * s, 3.0 * s, 5.0), CFrame.new(x, groundY + 1.4 * s, z))

	elseif kind == "tomato_slice" then
		makePropPart(model, Vector3.new(1.1 * s, 3.8 * s, 3.8 * s), CFrame.new(x, groundY + 1.65 * s, z) * CFrame.Angles(0, math.rad(90), math.rad(12)), Color3.fromRGB(198, 72, 58), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(1.2 * s, 3.0 * s, 3.0 * s), CFrame.new(x, groundY + 1.65 * s, z) * CFrame.Angles(0, math.rad(90), math.rad(12)), Color3.fromRGB(224, 108, 86), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeSolidCollider(model, "PropCollider", Vector3.new(3.4 * s, 3.2 * s, 5.0), CFrame.new(x, groundY + 1.55 * s, z))

	elseif kind == "cookie_stack" then
		for i = 0, 2 do
			local oy = groundY + 0.45 * s + i * 0.72 * s
			local ox = (i - 1) * 0.25 * s
			makePropPart(model, Vector3.new(0.75 * s, 3.8 * s, 3.8 * s), CFrame.new(x + ox, oy, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(186, 134, 78), Enum.Material.Sandstone, Enum.PartType.Cylinder)
		end
		makeSolidCollider(model, "PropCollider", Vector3.new(3.8 * s, 2.3 * s, 5.0), CFrame.new(x, groundY + 1.15 * s, z))

	elseif kind == "cutlery_fork" then
		-- Decorative giant leaning fork in the foreground!
		makePropPart(model, Vector3.new(0.45 * s, 7.6 * s, 0.22 * s), CFrame.new(x, groundY + 3.2 * s, z) * CFrame.Angles(0, 0, math.rad(-22)), Color3.fromRGB(184, 190, 192), Enum.Material.Metal)
		for ti = -1, 1 do
			makePropPart(model, Vector3.new(0.22 * s, 2.0 * s, 0.22 * s), CFrame.new(x + (1.35 + ti * 0.36) * s, groundY + 6.9 * s, z) * CFrame.Angles(0, 0, math.rad(-22)), Color3.fromRGB(184, 190, 192), Enum.Material.Metal)
		end

	elseif kind == "mug" then
		makePropPart(model, Vector3.new(4.2 * s, 4.0 * s, 4.0 * s), CFrame.new(x, groundY + 1.95 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(224, 214, 196), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(0.9 * s, 2.6 * s, 0.65 * s), CFrame.new(x + 2.25 * s, groundY + 2.0 * s, z), Color3.fromRGB(186, 114, 96), Enum.Material.SmoothPlastic)
		makeSolidCollider(model, "PropCollider", Vector3.new(4.0 * s, 4.0 * s, 5.0), CFrame.new(x, groundY + 1.9 * s, z))

	elseif kind == "mushroom_red" then
		makePropPart(model, Vector3.new(3.2 * s, 1.45 * s, 1.45 * s), CFrame.new(x, groundY + 1.45 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(228, 216, 194), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(4.6 * s, 2.2 * s, 4.0 * s), CFrame.new(x, groundY + 3.1 * s, z), Color3.fromRGB(178, 72, 62), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		for _, off in { Vector3.new(-1.0, 0.6, 1.4), Vector3.new(0.9, 0.45, 1.5), Vector3.new(0.0, 0.9, 1.1) } do
			makePropPart(model, Vector3.new(0.78 * s, 0.62 * s, 0.42 * s), CFrame.new(x + off.X * s, groundY + 3.1 * s + off.Y * s, z + off.Z * s), Color3.fromRGB(238, 232, 216), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		end
		makeSolidCollider(model, "StemCollider", Vector3.new(1.5 * s, 2.8 * s, 5.0), CFrame.new(x, groundY + 1.3 * s, z))
		makeSolidCollider(model, "CapCollider", Vector3.new(4.4 * s, 2.0 * s, 5.0), CFrame.new(x, groundY + 3.1 * s, z))

	elseif kind == "mushroom_cluster" then
		for i, spec in { { -1.1, 1.8, 2.2 }, { 0.0, 2.7, 3.0 }, { 1.15, 1.5, 2.0 } } do
			makePropPart(model, Vector3.new(spec[2] * s, 0.85 * s, 0.85 * s), CFrame.new(x + spec[1] * s, groundY + spec[2] * 0.45 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(218, 206, 182), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			local capCol = if i == 2 then Color3.fromRGB(168, 134, 82) else Color3.fromRGB(142, 114, 72)
			makePropPart(model, Vector3.new(spec[3] * s, 1.15 * s, spec[3] * 0.9 * s), CFrame.new(x + spec[1] * s, groundY + spec[2] * 0.92 * s, z), capCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		end
		makeSolidCollider(model, "PropCollider", Vector3.new(3.8 * s, 2.8 * s, 5.0), CFrame.new(x, groundY + 1.4 * s, z))

	elseif kind == "fern" then
		for i = -2, 2 do
			local ang = i * 24
			makePropPart(model, Vector3.new(0.95 * s, 4.2 * s, 0.32 * s), CFrame.new(x + i * 0.65 * s, groundY + 1.75 * s, z) * CFrame.Angles(0, 0, math.rad(-ang)), Color3.fromRGB(78, 128, 66), Enum.Material.LeafyGrass, Enum.PartType.Ball)
		end
		makeSolidCollider(model, "PropCollider", Vector3.new(3.4 * s, 3.2 * s, 4.8), CFrame.new(x, groundY + 1.6 * s, z))

	elseif kind == "acorn" then
		makePropPart(model, Vector3.new(2.7 * s, 2.9 * s, 2.6 * s), CFrame.new(x, groundY + 1.3 * s, z), Color3.fromRGB(158, 110, 68), Enum.Material.Wood, Enum.PartType.Ball)
		makePropPart(model, Vector3.new(3.1 * s, 1.35 * s, 3.0 * s), CFrame.new(x, groundY + 2.35 * s, z), Color3.fromRGB(98, 70, 48), Enum.Material.WoodPlanks, Enum.PartType.Ball)
		makePropPart(model, Vector3.new(0.32 * s, 0.8 * s, 0.32 * s), CFrame.new(x, groundY + 3.1 * s, z), Color3.fromRGB(82, 58, 38), Enum.Material.Wood)
		makeSolidCollider(model, "PropCollider", Vector3.new(2.8 * s, 2.8 * s, 5.0), CFrame.new(x, groundY + 1.35 * s, z))

	elseif kind == "pinecone" then
		for row = 0, 2 do
			local w = (2.8 - row * 0.58) * s
			makePropPart(model, Vector3.new(w, 1.45 * s, w * 0.9), CFrame.new(x, groundY + 0.7 * s + row * 0.95 * s, z), Color3.fromRGB(112, 78, 52), Enum.Material.WoodPlanks, Enum.PartType.Ball)
		end
		makeSolidCollider(model, "PropCollider", Vector3.new(2.6 * s, 3.2 * s, 5.0), CFrame.new(x, groundY + 1.55 * s, z))

	elseif kind == "strawberry" then
		makePropPart(model, Vector3.new(3.6 * s, 4.4 * s, 3.2 * s), CFrame.new(x, groundY + 2.0 * s, z), Color3.fromRGB(218, 72, 74), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		for _, sd in { { -0.9, 1.8 }, { 0.8, 2.2 }, { 0.0, 1.3 }, { -0.5, 2.8 }, { 0.6, 1.2 } } do
			makePropPart(model, Vector3.new(0.28 * s, 0.42 * s, 0.25 * s), CFrame.new(x + sd[1] * s, groundY + sd[2] * s, z + 1.55 * s), Color3.fromRGB(246, 224, 128), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		end
		for i = -2, 2 do
			makePropPart(model, Vector3.new(1.35 * s, 0.68 * s, 1.15 * s), CFrame.new(x + i * 0.56 * s, groundY + 3.65 * s, z) * CFrame.Angles(0, 0, math.rad(-i * 20)), Color3.fromRGB(88, 158, 72), Enum.Material.LeafyGrass, Enum.PartType.Ball)
		end
		makeSolidCollider(model, "PropCollider", Vector3.new(3.4 * s, 3.8 * s, 5.0), CFrame.new(x, groundY + 1.9 * s, z))

	elseif kind == "cupcake" then
		makePropPart(model, Vector3.new(2.2 * s, 3.4 * s, 3.4 * s), CFrame.new(x, groundY + 1.0 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(186, 152, 114), Enum.Material.Fabric, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(3.9 * s, 2.1 * s, 3.7 * s), CFrame.new(x, groundY + 2.45 * s, z), Color3.fromRGB(224, 168, 178), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		makePropPart(model, Vector3.new(1.0 * s, 1.0 * s, 1.0 * s), CFrame.new(x, groundY + 3.65 * s, z), Color3.fromRGB(188, 64, 62), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		makeSolidCollider(model, "PropCollider", Vector3.new(3.6 * s, 3.3 * s, 5.0), CFrame.new(x, groundY + 1.6 * s, z))

	elseif kind == "watermelon_wedge" then
		makePropPart(model, Vector3.new(4.8 * s, 1.2 * s, 2.2 * s), CFrame.new(x, groundY + 0.55 * s, z), Color3.fromRGB(72, 132, 68), Enum.Material.SmoothPlastic)
		makePropPart(model, Vector3.new(4.4 * s, 3.2 * s, 2.0 * s), CFrame.new(x, groundY + 2.55 * s, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(208, 86, 92), Enum.Material.SmoothPlastic, Enum.PartType.Wedge)
		makeSolidCollider(model, "PropCollider", Vector3.new(4.5 * s, 3.4 * s, 5.0), CFrame.new(x, groundY + 1.7 * s, z))

	elseif kind == "lemon_slice" then
		makePropPart(model, Vector3.new(1.0 * s, 3.8 * s, 3.8 * s), CFrame.new(x, groundY + 1.7 * s, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(234, 212, 92), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(1.1 * s, 3.0 * s, 3.0 * s), CFrame.new(x, groundY + 1.7 * s, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(246, 234, 152), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeSolidCollider(model, "PropCollider", Vector3.new(3.5 * s, 3.3 * s, 5.0), CFrame.new(x, groundY + 1.6 * s, z))

	elseif kind == "bottle_cap" then
		makePropPart(model, Vector3.new(1.15 * s, 3.9 * s, 3.9 * s), CFrame.new(x, groundY + 0.55 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(178, 72, 68), Enum.Material.Metal, Enum.PartType.Cylinder)
		makeSolidCollider(model, "PropCollider", Vector3.new(3.9 * s, 1.15 * s, 5.0), CFrame.new(x, groundY + 0.55 * s, z))

	elseif kind == "picnic_flag" then
		makePropPart(model, Vector3.new(0.28 * s, 5.4 * s, 0.28 * s), CFrame.new(x, groundY + 2.5 * s, z), Color3.fromRGB(178, 144, 98), Enum.Material.Wood)
		makePropPart(model, Vector3.new(2.8 * s, 1.65 * s, 0.22 * s), CFrame.new(x + 1.4 * s, groundY + 4.35 * s, z), Color3.fromRGB(194, 78, 72), Enum.Material.Fabric)

	elseif kind == "terracotta_pot" then
		makePropPart(model, Vector3.new(4.0 * s, 3.6 * s, 3.6 * s), CFrame.new(x, groundY + 1.9 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(178, 102, 70), Enum.Material.Brick, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(1.15 * s, 4.3 * s, 4.3 * s), CFrame.new(x, groundY + 3.9 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(192, 114, 80), Enum.Material.Brick, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(3.2 * s, 2.2 * s, 3.2 * s), CFrame.new(x, groundY + 5.1 * s, z), Color3.fromRGB(84, 134, 70), Enum.Material.LeafyGrass, Enum.PartType.Ball)
		makeSolidCollider(model, "PropCollider", Vector3.new(4.1 * s, 4.4 * s, 5.0), CFrame.new(x, groundY + 2.1 * s, z))

	elseif kind == "sprout" then
		makePropPart(model, Vector3.new(0.45 * s, 4.0 * s, 0.45 * s), CFrame.new(x, groundY + 1.9 * s, z), Color3.fromRGB(96, 146, 78), Enum.Material.Grass)
		makePropPart(model, Vector3.new(2.2 * s, 0.72 * s, 1.3 * s), CFrame.new(x - 1.15 * s, groundY + 3.6 * s, z) * CFrame.Angles(0, 0, math.rad(28)), Color3.fromRGB(114, 166, 86), Enum.Material.LeafyGrass, Enum.PartType.Ball)
		makePropPart(model, Vector3.new(2.2 * s, 0.72 * s, 1.3 * s), CFrame.new(x + 1.15 * s, groundY + 3.8 * s, z) * CFrame.Angles(0, 0, math.rad(-26)), Color3.fromRGB(122, 174, 92), Enum.Material.LeafyGrass, Enum.PartType.Ball)
		makeSolidCollider(model, "PropCollider", Vector3.new(1.2 * s, 3.6 * s, 4.8), CFrame.new(x, groundY + 1.8 * s, z))

	elseif kind == "snail_shell" then
		makePropPart(model, Vector3.new(1.8 * s, 3.6 * s, 3.6 * s), CFrame.new(x, groundY + 1.65 * s, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(168, 128, 86), Enum.Material.Sandstone, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(2.0 * s, 2.2 * s, 2.2 * s), CFrame.new(x + 0.15 * s, groundY + 1.65 * s, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(126, 92, 62), Enum.Material.Wood, Enum.PartType.Cylinder)
		makeSolidCollider(model, "PropCollider", Vector3.new(3.5 * s, 3.2 * s, 5.0), CFrame.new(x, groundY + 1.55 * s, z))

	elseif kind == "garden_trowel" then
		makePropPart(model, Vector3.new(1.1 * s, 4.6 * s, 1.1 * s), CFrame.new(x + 0.8 * s, groundY + 5.2 * s, z) * CFrame.Angles(0, 0, math.rad(-18)), Color3.fromRGB(136, 92, 58), Enum.Material.Wood)
		makePropPart(model, Vector3.new(2.4 * s, 4.2 * s, 0.55 * s), CFrame.new(x - 0.55 * s, groundY + 1.8 * s, z) * CFrame.Angles(0, 0, math.rad(-18)), Color3.fromRGB(138, 146, 148), Enum.Material.Metal)
		makeSolidCollider(model, "PropCollider", Vector3.new(2.8 * s, 6.2 * s, 5.0), CFrame.new(x, groundY + 3.0 * s, z))

	elseif kind == "pencil" then
		local ang = math.rad(68)
		local dir = Vector3.new(math.cos(ang), math.sin(ang), 0)
		local center = Vector3.new(x, groundY + 3.4 * s, z)
		makePropPart(model, Vector3.new(7.4 * s, 1.35 * s, 1.35 * s), CFrame.new(center) * CFrame.Angles(0, 0, ang), Color3.fromRGB(224, 184, 78), Enum.Material.Wood, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(0.85 * s, 1.42 * s, 1.42 * s), CFrame.new(center + dir * (3.95 * s)) * CFrame.Angles(0, 0, ang), Color3.fromRGB(184, 172, 134), Enum.Material.Metal, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(1.05 * s, 1.38 * s, 1.38 * s), CFrame.new(center + dir * (4.75 * s)) * CFrame.Angles(0, 0, ang), Color3.fromRGB(214, 144, 142), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		makeSolidCollider(model, "PropCollider", Vector3.new(3.2 * s, 6.8 * s, 5.0), CFrame.new(x + 0.6 * s, groundY + 3.3 * s, z))

	elseif kind == "hex_nut" then
		makePropPart(model, Vector3.new(1.6 * s, 3.6 * s, 3.6 * s), CFrame.new(x, groundY + 1.65 * s, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(142, 148, 150), Enum.Material.Metal, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(1.7 * s, 1.65 * s, 1.65 * s), CFrame.new(x, groundY + 1.65 * s, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(68, 72, 74), Enum.Material.Slate, Enum.PartType.Cylinder)
		makeSolidCollider(model, "PropCollider", Vector3.new(3.5 * s, 3.2 * s, 5.0), CFrame.new(x, groundY + 1.6 * s, z))

	elseif kind == "cork" then
		makePropPart(model, Vector3.new(3.2 * s, 2.8 * s, 2.8 * s), CFrame.new(x, groundY + 1.5 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(184, 142, 96), Enum.Material.Sandstone, Enum.PartType.Cylinder)
		makeSolidCollider(model, "PropCollider", Vector3.new(2.8 * s, 3.0 * s, 5.0), CFrame.new(x, groundY + 1.5 * s, z))

	elseif kind == "spool" then
		makePropPart(model, Vector3.new(0.75 * s, 4.0 * s, 4.0 * s), CFrame.new(x, groundY + 0.38 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(146, 108, 70), Enum.Material.Wood, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(2.8 * s, 3.0 * s, 3.0 * s), CFrame.new(x, groundY + 2.1 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(164, 88, 78), Enum.Material.Fabric, Enum.PartType.Cylinder)
		makePropPart(model, Vector3.new(0.75 * s, 4.0 * s, 4.0 * s), CFrame.new(x, groundY + 3.8 * s, z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(146, 108, 70), Enum.Material.Wood, Enum.PartType.Cylinder)
		makeSolidCollider(model, "PropCollider", Vector3.new(3.8 * s, 4.1 * s, 5.0), CFrame.new(x, groundY + 2.0 * s, z))

	elseif kind == "wood_block" then
		makePropPart(model, Vector3.new(4.4 * s, 2.8 * s, 4.4 * s), CFrame.new(x, groundY + 1.3 * s, z), Color3.fromRGB(174, 134, 86), Enum.Material.WoodPlanks)
		makeSolidCollider(model, "PropCollider", Vector3.new(4.4 * s, 2.8 * s, 5.0), CFrame.new(x, groundY + 1.3 * s, z))

	elseif kind == "quartz_cluster" then
		for _, q in { { -1.0, 2.8, 1.3, 18 }, { 0.0, 4.2, 1.65, -4 }, { 1.1, 2.4, 1.2, -22 } } do
			makePropPart(model, Vector3.new(q[3] * s, q[2] * s, q[3] * s), CFrame.new(x + q[1] * s, groundY + q[2] * 0.45 * s, z) * CFrame.Angles(0, 0, math.rad(q[4])), Color3.fromRGB(204, 224, 224), Enum.Material.Glass, Enum.PartType.Block, 0.16)
		end
		makeSolidCollider(model, "PropCollider", Vector3.new(3.4 * s, 3.8 * s, 5.0), CFrame.new(x, groundY + 1.8 * s, z))

	elseif kind == "succulent" then
		for i = 0, 5 do
			local a = i * (math.pi / 3)
			makePropPart(model, Vector3.new(2.1 * s, 1.2 * s, 1.3 * s), CFrame.new(x + math.cos(a) * 1.1 * s, groundY + 0.9 * s, z + math.sin(a) * 0.7 * s) * CFrame.Angles(0, -a, math.rad(28)), Color3.fromRGB(108, 162, 128), Enum.Material.LeafyGrass, Enum.PartType.Ball)
		end
		makePropPart(model, Vector3.new(1.8 * s, 1.5 * s, 1.8 * s), CFrame.new(x, groundY + 1.45 * s, z), Color3.fromRGB(134, 184, 148), Enum.Material.LeafyGrass, Enum.PartType.Ball)
		makeSolidCollider(model, "PropCollider", Vector3.new(3.6 * s, 2.1 * s, 5.0), CFrame.new(x, groundY + 1.0 * s, z))

	elseif kind == "pebble_stack" then
		for i, p in { { 3.8, 1.3, 0.6 }, { 2.8, 1.15, 1.65 }, { 1.9, 0.95, 2.55 } } do
			local shade = 152 + i * 16
			makePropPart(model, Vector3.new(p[1] * s, p[2] * s, p[1] * 0.85 * s), CFrame.new(x, groundY + p[3] * s, z), Color3.fromRGB(shade, shade + 6, shade + 4), Enum.Material.Slate, Enum.PartType.Ball)
		end
		makeSolidCollider(model, "PropCollider", Vector3.new(3.6 * s, 2.9 * s, 5.0), CFrame.new(x, groundY + 1.45 * s, z))
	end
end

-- ==========================================================
-- SURFACE MICRO-DETAILS (visual-only, zero collision/raycast)
-- ==========================================================
local function makeDetailPatch(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = "MossPatch"
	p.Size = size
	p.CFrame = cframe
	p.Shape = shape or Enum.PartType.Ball
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

function MapThemeBuilders.buildSurfaceDetails(folder: Folder, propsFolder: Folder?, mapDef: any, findSurfaceY: (x: number, startY: number?) -> number?)
	local style = mapDef.detailStyle or "moss"
	if string.sub(style, 1, 6) == "style_" then
		-- Style-matched non-Lego surface micro-details (placed in BoomMossDetails so explosions auto-clear them!)
		local island = workspace:FindFirstChild("BoomIsland")
		if not island then return end
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { island }
		rp.IgnoreWater = true
		local rngS = Random.new(44109 + (mapDef.order or 11) * 97)

		for x = -106, 106, 5.5 do
			local hit = workspace:Raycast(Vector3.new(x, 38, Config.PLANE_Z), Vector3.new(0, -38, 0), rp)
			if hit and hit.Normal.Y > 0.92 then
				local y = hit.Position.Y
				local oz = rngS:NextNumber(-3.2, 3.2)
				if style == "style_pbr" then
					makeDetailPatch(folder, Vector3.new(2.4, 0.45, 1.4), CFrame.new(x, y + 0.16, oz), Color3.fromRGB(98, 148, 72), Enum.Material.LeafyGrass)
				elseif style == "style_lowpoly" then
					local wp = Instance.new("WedgePart")
					wp.Name = "LowPolyTuft"
					wp.Size = Vector3.new(0.9, 1.1, 1.6)
					wp.CFrame = CFrame.new(x, y + 0.52, oz) * CFrame.Angles(0, math.rad(if x % 2 == 0 then 90 else -90), 0)
					wp.Color = Color3.fromRGB(104, 224, 148)
					wp.Material = Enum.Material.SmoothPlastic
					wp.Anchored = true; wp.CanCollide = false; wp.CanQuery = false; wp.CanTouch = false
					wp.Parent = folder
				elseif style == "style_voxel" then
					local p = makeDetailPatch(folder, Vector3.new(1.2, 1.2, 1.2), CFrame.new(x, y + 0.6, oz), if rngS:NextNumber() > 0.6 then Color3.fromRGB(246, 206, 58) else Color3.fromRGB(104, 194, 76), Enum.Material.SmoothPlastic, Enum.PartType.Block)
					p.TopSurface = Enum.SurfaceType.Smooth
				elseif style == "style_steampunk" then
					local p = makeDetailPatch(folder, Vector3.new(0.45, 1.1, 1.1), CFrame.new(x, y + 0.22, oz) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(236, 194, 88), Enum.Material.Metal, Enum.PartType.Cylinder)
					p.Reflectance = 0.24
				elseif style == "style_candy" then
					local spCols = { Color3.fromRGB(255, 108, 168), Color3.fromRGB(118, 236, 210), Color3.fromRGB(255, 218, 78), Color3.fromRGB(182, 138, 255) }
					local p = makeDetailPatch(folder, Vector3.new(1.5, 0.42, 0.48), CFrame.new(x, y + 0.20, oz) * CFrame.Angles(0, rngS:NextNumber(-1.4, 1.4), 0), spCols[rngS:NextInteger(1, #spCols)], Enum.Material.SmoothPlastic, Enum.PartType.Block)
					p.TopSurface = Enum.SurfaceType.Smooth
				end
			end
		end
		return
	end

	if style == "brick" or style == "lego_citadel" then
		-- Real crisp 3D Lego stud rows across EVERY flat walkable horizontal surface!
		-- Placed inside BoomMossDetails so explosions automatically blast nearby studs cleanly.
		local island = workspace:FindFirstChild("BoomIsland")
		if not island then return end
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { island }
		rp.IgnoreWater = true

		local function addStudRow(x: number, y: number, color: Color3)
			local bright = Color3.new(
				math.min(1, color.R * 1.07 + 0.02),
				math.min(1, color.G * 1.07 + 0.02),
				math.min(1, color.B * 1.07 + 0.02)
			)
			for _, sz in { -3.2, 0.0, 3.2 } do
				local stud = Instance.new("Part")
				stud.Name = "LegoStud"
				stud.Shape = Enum.PartType.Cylinder
				stud.Size = Vector3.new(0.62, 1.45, 1.45)
				stud.CFrame = CFrame.new(x, y + 0.31, Config.PLANE_Z + sz) * CFrame.Angles(0, 0, math.rad(90))
				stud.Color = bright
				stud.Material = Enum.Material.Plastic
				stud.Anchored = true
				stud.CanCollide = false
				stud.CanQuery = false
				stud.CanTouch = false
				stud.CastShadow = true
				stud.Parent = folder
			end
		end

		local halfSpan = if style == "lego_citadel" then ((mapDef.arenaHalfWidth or 150) - 2) else 108
		local stepX = if style == "lego_citadel" then 3.0 else 2.5
		local probeHeights = if style == "lego_citadel"
			then { 76, 63, 49, 36, 24, 9 }
			else { 38, 27, 19, 11, 5.5 }

		-- Multi-tier raycast sweep ONLY onto flat horizontal brick faces (Normal.Y > 0.98 skips WedgePart slopes cleanly!)
		for x = -halfSpan, halfSpan, stepX do
			local placedYs: { number } = {}
			for _, startY in probeHeights do
				local hit = workspace:Raycast(Vector3.new(x, startY, Config.PLANE_Z), Vector3.new(0, -14, 0), rp)
				if hit and hit.Normal.Y > 0.98 and hit.Instance:IsA("Part") and hit.Instance.Shape == Enum.PartType.Block and not hit.Instance:GetAttribute("IsBarrelDeco") and not hit.Instance:GetAttribute("Uncarvable") then
					local duplicate = false
					for _, py in placedYs do
						if math.abs(hit.Position.Y - py) < 1.8 then
							duplicate = true
							break
						end
					end
					if not duplicate then
						table.insert(placedYs, hit.Position.Y)
						addStudRow(x, hit.Position.Y, hit.Instance.Color)
					end
				end
			end
		end
		return
	end
	local rng = Random.new(90417 + (mapDef.order or 1) * 131)
	local depthFront = Config.ISLAND_THICKNESS_Z * 0.5

	if style == "moss" or style == "spores" or style == "pebbles" or style == "terrarium" then
		local topTints = if style == "terrarium"
			then { Color3.fromRGB(162, 206, 174), Color3.fromRGB(184, 218, 192), Color3.fromRGB(198, 224, 204) }
			elseif style == "spores"
			then { Color3.fromRGB(132, 162, 114), Color3.fromRGB(154, 178, 128), Color3.fromRGB(172, 190, 142) }
			else { Color3.fromRGB(196, 222, 184), Color3.fromRGB(212, 232, 198), Color3.fromRGB(228, 240, 214) }
		local mossTints = { Color3.fromRGB(148, 180, 118), Color3.fromRGB(170, 198, 134), Color3.fromRGB(188, 210, 150) }

		for i = 1, 18 do
			local x = -113 + (i - 0.5) * (226 / 18) + rng:NextNumber(-2, 2)
			local y = findSurfaceY(x, 80)
			if y then
				local sx = rng:NextNumber(2.8, 5.2)
				local sy = rng:NextNumber(0.14, 0.26)
				local sz = rng:NextNumber(0.7, 1.4)
				makeDetailPatch(folder, Vector3.new(sx, sy, sz), CFrame.new(x, y + sy * 0.10, depthFront + 0.1) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0), topTints[rng:NextInteger(1, #topTints)], Enum.Material.LeafyGrass)
			end
		end
		for _ = 1, 30 do
			local x = rng:NextNumber(-113, 113)
			local y = findSurfaceY(x, 80)
			if y then
				local drop = rng:NextNumber(0.55, 1.9)
				local col = if style == "pebbles" then Color3.fromRGB(154, 158, 152) else mossTints[rng:NextInteger(1, #mossTints)]
				local mat = if style == "pebbles" then Enum.Material.Slate else Enum.Material.Grass
				makeDetailPatch(folder, Vector3.new(rng:NextNumber(0.55, 1.55), rng:NextNumber(0.35, 0.85), 0.14), CFrame.new(x, y - drop, depthFront + 0.16) * CFrame.Angles(0, 0, rng:NextNumber(-0.5, 0.5)), col, mat)
			end
		end
		-- Terrarium stratified bottom drainage gravel band on front face!
		if style == "terrarium" then
			for i = 1, 22 do
				local x = -110 + (i - 1) * 10.4
				local gravelY = -10.5 + rng:NextNumber(-1.4, 1.4)
				local gShade = rng:NextInteger(136, 178)
				makeDetailPatch(folder, Vector3.new(rng:NextNumber(2.8, 5.2), rng:NextNumber(1.4, 2.4), 0.18), CFrame.new(x, gravelY, depthFront + 0.15) * CFrame.Angles(0, 0, rng:NextNumber(-0.2, 0.2)), Color3.fromRGB(gShade, gShade + 6, gShade + 4), Enum.Material.Slate)
			end
		end
		-- Moss caps on solid boulders
		if propsFolder then
			for _, model in ipairs(propsFolder:GetChildren()) do
				if model:IsA("Model") and model:FindFirstChild("RockCollider") then
					local cf, sz = model:GetBoundingBox()
					for j = 1, 3 do
						local sx = rng:NextNumber(0.45, 0.95) * math.clamp(sz.X / 3.4, 0.7, 1.5)
						local sy = rng:NextNumber(0.16, 0.30)
						local ox = rng:NextNumber(-0.30, 0.30) * sz.X
						local oz = sz.Z * 0.30
						makeDetailPatch(model, Vector3.new(sx * 2.0, sy, sx * 1.05), CFrame.new(cf.Position.X + ox, cf.Position.Y + sz.Y * 0.5 - 0.10 - j * 0.04, cf.Position.Z + oz) * CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0), topTints[rng:NextInteger(1, #topTints)], Enum.Material.LeafyGrass)
					end
				end
			end
		end

	elseif style == "crumbs" then
		-- Breadcrumbs, sesame seeds & cheese specks across the kitchen cutting board!
		local hw = (mapDef.arenaHalfWidth or 112) - 4
		local count = math.floor(44 * (hw / 108))
		local crumbCols = { Color3.fromRGB(224, 186, 114), Color3.fromRGB(198, 152, 88), Color3.fromRGB(238, 224, 182), Color3.fromRGB(222, 182, 74) }
		for _ = 1, count do
			local x = rng:NextNumber(-hw, hw)
			local y = findSurfaceY(x, 80)
			if y then
				local onTop = rng:NextNumber() > 0.38
				local dy = if onTop then 0.12 else -rng:NextNumber(0.5, 1.8)
				makeDetailPatch(folder, Vector3.new(rng:NextNumber(0.45, 1.15), rng:NextNumber(0.28, 0.62), 0.35), CFrame.new(x, y + dy, depthFront + 0.14) * CFrame.Angles(0, 0, rng:NextNumber(-0.6, 0.6)), crumbCols[rng:NextInteger(1, #crumbCols)], Enum.Material.Sandstone)
			end
		end

	elseif style == "picnic" then
		-- 3D checkered cloth bands are now authored directly in MapGeometryBuilders!
		return

	elseif style == "sawdust" then
		-- Pale golden sawdust curls & wood chips along the workbench planks!
		local chipCols = { Color3.fromRGB(218, 186, 128), Color3.fromRGB(198, 162, 106), Color3.fromRGB(168, 128, 82) }
		for _ = 1, 42 do
			local x = rng:NextNumber(-112, 112)
			local y = findSurfaceY(x, 80)
			if y then
				local onTop = rng:NextNumber() > 0.45
				local dy = if onTop then 0.12 else -rng:NextNumber(0.4, 2.0)
				makeDetailPatch(folder, Vector3.new(rng:NextNumber(0.8, 1.9), rng:NextNumber(0.22, 0.45), 0.35), CFrame.new(x, y + dy, depthFront + 0.14) * CFrame.Angles(0, 0, rng:NextNumber(-0.4, 0.4)), chipCols[rng:NextInteger(1, #chipCols)], Enum.Material.Wood)
			end
		end

	elseif style == "voxel_garden" then
		-- Cubic 1:1 voxel grass sprouts, moss cubes & post-rain pebbles across the 300-stud Voxel Garden!
		local hw = (mapDef.arenaHalfWidth or 150) - 5
		local voxCols = {
			Color3.fromRGB(106, 194, 74),
			Color3.fromRGB(84, 166, 58),
			Color3.fromRGB(154, 162, 156),
			Color3.fromRGB(242, 214, 92),
		}
		for i = 1, 46 do
			local x = -hw + (i - 0.5) * ((hw * 2) / 46) + rng:NextNumber(-1.8, 1.8)
			-- Skip the two open rainwater trenches (-34..-12 and +12..+34)
			local inWaterGap = (x > -34.5 and x < -11.5) or (x > 11.5 and x < 34.5)
			if not inWaterGap then
				local y = findSurfaceY(x, 60)
				if y and y > -4 then
					local sz = rng:NextNumber(0.85, 1.35)
					local col = voxCols[rng:NextInteger(1, #voxCols)]
					local p = makeDetailPatch(
						folder,
						Vector3.new(sz, sz, sz),
						CFrame.new(x, y + sz * 0.46, rng:NextNumber(-3.4, 3.4)),
						col,
						Enum.Material.SmoothPlastic,
						Enum.PartType.Block
					)
					p.TopSurface = Enum.SurfaceType.Smooth
				end
			end
		end

	elseif style == "candy_sprinkles" then
		-- Colorful pastel sugar sprinkles & cookie crumbs across the 300-stud Bakery Arena!
		local hw = (mapDef.arenaHalfWidth or 150) - 5
		local spCols = {
			Color3.fromRGB(255, 128, 178),
			Color3.fromRGB(108, 224, 246),
			Color3.fromRGB(255, 218, 86),
			Color3.fromRGB(156, 234, 184),
			Color3.fromRGB(204, 162, 252),
			Color3.fromRGB(255, 248, 242),
		}
		for i = 1, 52 do
			local x = -hw + (i - 0.5) * ((hw * 2) / 52) + rng:NextNumber(-1.6, 1.6)
			local y = findSurfaceY(x, 60)
			if y and y > 2.5 then
				local col = spCols[rng:NextInteger(1, #spCols)]
				local p = makeDetailPatch(
					folder,
					Vector3.new(1.55, 0.42, 0.52),
					CFrame.new(x, y + 0.18, rng:NextNumber(-3.4, 3.4)) * CFrame.Angles(0, rng:NextNumber(-1.5, 1.5), 0),
					col,
					Enum.Material.SmoothPlastic,
					Enum.PartType.Block
				)
				p.TopSurface = Enum.SurfaceType.Smooth
			end
		end

	elseif style == "steampunk_rivets" then
		-- Tiny polished brass rivets & copper bolts scattered along flat horizontal deck plates (auto-cleared by blasts!)
		local hw = (mapDef.arenaHalfWidth or 150) - 5
		local rivCols = {
			Color3.fromRGB(224, 182, 92),
			Color3.fromRGB(196, 118, 72),
			Color3.fromRGB(164, 132, 66),
		}
		for i = 1, 44 do
			local x = -hw + (i - 0.5) * ((hw * 2) / 44) + rng:NextNumber(-1.6, 1.6)
			local inSump = (x > -34.5 and x < -9.0) or (x > 9.0 and x < 34.5)
			if not inSump then
				local y = findSurfaceY(x, 60)
				if y and y > 2.5 then
					local col = rivCols[rng:NextInteger(1, #rivCols)]
					local p = makeDetailPatch(
						folder,
						Vector3.new(0.42, 1.15, 1.15),
						CFrame.new(x, y + 0.20, rng:NextNumber(-3.4, 3.4)) * CFrame.Angles(0, 0, math.rad(90)),
						col,
						Enum.Material.Metal,
						Enum.PartType.Cylinder
					)
					p.Reflectance = 0.26
				end
			end
		end

	elseif style == "ant_farm_sand" then
		-- Coarse sand clods, tiny river pebbles & scattered seed husks along both stratified anthill mounds!
		local hw = (mapDef.arenaHalfWidth or 150) - 4
		local grainCols = {
			Color3.fromRGB(214, 174, 122),
			Color3.fromRGB(186, 116, 74),
			Color3.fromRGB(236, 206, 162),
			Color3.fromRGB(142, 138, 128),
		}
		for i = 1, 48 do
			local x = -hw + (i - 0.5) * ((hw * 2) / 48) + rng:NextNumber(-1.5, 1.5)
			-- Skip the 58-stud central open water moat (-29.8 .. +29.8)
			if x < -29.8 or x > 29.8 then
				local y = findSurfaceY(x, 76)
				if y and y > 7.5 then
					local col = grainCols[rng:NextInteger(1, #grainCols)]
					local sx = rng:NextNumber(0.75, 1.45)
					local sy = rng:NextNumber(0.32, 0.62)
					makeDetailPatch(
						folder,
						Vector3.new(sx, sy, rng:NextNumber(0.65, 1.15)),
						CFrame.new(x, y + sy * 0.35, rng:NextNumber(-3.4, 3.4)) * CFrame.Angles(0, rng:NextNumber(-1.2, 1.2), 0),
						col,
						Enum.Material.Sandstone,
						Enum.PartType.Block
					)
				end
			end
		end
	end
end

return MapThemeBuilders
