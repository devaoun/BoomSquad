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

-- ==========================================================
-- BACKDROPS (7 distinct worm-scale diorama backgrounds)
-- ==========================================================
function MapThemeBuilders.buildBackdrop(folder: Folder, mapDef: any)
	local style = mapDef.backdropStyle or "meadow"
	makeWaterline(folder, mapDef)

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
		elseif id == "style_neon_cyberpunk" then
			-- Giant PC case cooling-fan rings & glowing Neon circuit traces!
			for _, fx in { -118, 0, 118 } do
				smoothDecor(Vector3.new(8, 76, 76), CFrame.new(fx, 34, -132) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(28, 34, 48), Enum.Material.Metal, Enum.PartType.Cylinder)
				smoothDecor(Vector3.new(9, 62, 62), CFrame.new(fx, 34, -131) * CFrame.Angles(0, math.rad(90), 0), if fx == 0 then Color3.fromRGB(255, 56, 198) else Color3.fromRGB(36, 238, 255), Enum.Material.Neon, Enum.PartType.Cylinder, 0.35)
				smoothDecor(Vector3.new(10, 48, 48), CFrame.new(fx, 34, -130) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(16, 20, 34), Enum.Material.Basalt, Enum.PartType.Cylinder)
			end
			for i = -3, 3 do
				smoothDecor(Vector3.new(2.2, 130, 2), CFrame.new(i * 54, 38, -138), Color3.fromRGB(36, 212, 248), Enum.Material.Neon, Enum.PartType.Block, 0.45)
			end
		elseif id == "style_cel_cartoon" then
			-- Bold ink-outlined comic clouds & giant backyard fence!
			for fx = -200, 200, 44 do
				smoothDecor(Vector3.new(34, 88, 6), CFrame.new(fx, 18, -136), Color3.fromRGB(24, 18, 26), Enum.Material.SmoothPlastic)
				smoothDecor(Vector3.new(28, 82, 7), CFrame.new(fx, 18, -135), Color3.fromRGB(244, 198, 128), Enum.Material.SmoothPlastic)
			end
			for _, cx in { -128, -18, 108 } do
				smoothDecor(Vector3.new(8, 30, 30), CFrame.new(cx, 66, -94) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(24, 18, 26), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
				smoothDecor(Vector3.new(9, 25, 25), CFrame.new(cx, 66, -93) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			end
		elseif id == "style_papercraft_origami" then
			-- Layered pastel paper cutout hills & hanging paper-cloud mobiles!
			smoothDecor(Vector3.new(240, 68, 4), CFrame.new(-110, 8, -136) * CFrame.Angles(0, 0, math.rad(6)), Color3.fromRGB(178, 216, 196), Enum.Material.Sandstone)
			smoothDecor(Vector3.new(260, 74, 4), CFrame.new(112, 10, -132) * CFrame.Angles(0, 0, math.rad(-5)), Color3.fromRGB(242, 194, 168), Enum.Material.Sandstone)
			for _, cx in { -126, -16, 106 } do
				smoothDecor(Vector3.new(1.2, 42, 1.2), CFrame.new(cx, 88, -94), Color3.fromRGB(196, 178, 152), Enum.Material.Fabric)
				smoothDecor(Vector3.new(36, 12, 4), CFrame.new(cx, 66, -94), Color3.fromRGB(250, 246, 234), Enum.Material.SmoothPlastic)
			end
		elseif id == "style_clay_stopmotion" then
			-- Soft rolled-clay rainbow arch & chubby clay clouds!
			for i, rCol in { Color3.fromRGB(232, 112, 104), Color3.fromRGB(244, 196, 98), Color3.fromRGB(132, 204, 156) } do
				local d = 176 - i * 16
				smoothDecor(Vector3.new(8, d, d), CFrame.new(0, -18, -138 + i) * CFrame.Angles(0, math.rad(90), 0), rCol, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			end
			smoothDecor(Vector3.new(12, 116, 116), CFrame.new(0, -18, -133) * CFrame.Angles(0, math.rad(90), 0), mapDef.swatchBg, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			for _, cx in { -132, 8, 134 } do
				makeEllipse(folder, Vector3.new(34, 16, 12), Vector3.new(cx, 64, -92), Color3.fromRGB(250, 242, 228), Enum.Material.SmoothPlastic)
			end
		elseif id == "style_crystal_ice" then
			-- Towering translucent glacier spires in the freezer distance!
			for _, sp in { { -142, 92, -12 }, { -46, 108, 8 }, { 64, 98, -10 }, { 152, 88, 14 } } do
				smoothDecor(Vector3.new(26, sp[2], 14), CFrame.new(sp[1], sp[2] * 0.35 - 12, -128) * CFrame.Angles(0, 0, math.rad(sp[3])), Color3.fromRGB(154, 224, 252), Enum.Material.Ice, Enum.PartType.Block, 0.24)
			end
			for _, cx in { -120, 12, 128 } do
				buildCartoonCloud(folder, Vector3.new(cx, 66, -92), 1.3, 0.7, Color3.fromRGB(238, 250, 255), Color3.fromRGB(196, 232, 250))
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
		local cloudTint = if id == "rotten_log" then Color3.fromRGB(224, 236, 228)
			elseif id == "bathroom_sink" then Color3.fromRGB(246, 252, 255)
			else Color3.fromRGB(248, 250, 255)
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
		if id == "rotten_log" or id == "vegetable_patch" then
			-- Giant towering tree trunks & forest canopy far behind the worm!
			for _, tx in { -145, -35, 95, 185 } do
				brickDecor(Vector3.new(28, 150, 16), Vector3.new(tx, 52, -128), Color3.fromRGB(96, 68, 46))
				brickDecor(Vector3.new(64, 26, 18), Vector3.new(tx, 118, -126), Color3.fromRGB(62, 134, 62))
			end
		elseif id == "kitchen_counter" then
			-- Giant Milk Carton, Ceramic Tile Backsplash & Giant Mug silhouette!
			brickDecor(Vector3.new(44, 78, 18), Vector3.new(-135, 18, -122), Color3.fromRGB(238, 244, 250))
			brickDecor(Vector3.new(44, 18, 18), Vector3.new(-135, 64, -122), Color3.fromRGB(64, 148, 224))
			brickDecor(Vector3.new(56, 46, 18), Vector3.new(128, 2, -124), Color3.fromRGB(196, 86, 72))
		elseif id == "picnic_blanket" then
			-- Giant Wicker Picnic Basket & Soda Can silhouettes on distant grass!
			brickDecor(Vector3.new(84, 52, 18), Vector3.new(-132, 4, -122), Color3.fromRGB(168, 122, 68))
			brickDecor(Vector3.new(88, 10, 20), Vector3.new(-132, 34, -122), Color3.fromRGB(198, 152, 92))
			brickDecor(Vector3.new(36, 68, 18), Vector3.new(138, 12, -122), Color3.fromRGB(218, 56, 56))
		elseif id == "garden_pots" then
			-- Giant Green Watering Can & Wooden Garden Fence pickets!
			for fx = -220, 220, 36 do
				brickDecor(Vector3.new(26, 94, 10), Vector3.new(fx, 25, -138), Color3.fromRGB(186, 156, 118))
			end
			brickDecor(Vector3.new(54, 58, 18), Vector3.new(126, 8, -116), Color3.fromRGB(68, 162, 96))
		elseif id == "workbench_shed" then
			-- Giant Workshop Pegboard, Hanging Saw & Paint Can silhouettes!
			brickDecor(Vector3.new(42, 54, 18), Vector3.new(-138, 5, -120), Color3.fromRGB(68, 124, 188))
			brickDecor(Vector3.new(18, 82, 12), Vector3.new(128, 36, -124), Color3.fromRGB(168, 176, 186))
			brickDecor(Vector3.new(28, 20, 14), Vector3.new(128, 82, -124), Color3.fromRGB(184, 116, 62))
		elseif id == "study_desk" then
			-- Giant Computer Monitor Frame & Desk Lamp hovering high above the bookworm!
			brickDecor(Vector3.new(130, 78, 14), Vector3.new(0, 48, -132), Color3.fromRGB(54, 60, 70))
			brickDecor(Vector3.new(116, 64, 15), Vector3.new(0, 48, -131), Color3.fromRGB(164, 212, 242))
			brickDecor(Vector3.new(24, 22, 14), Vector3.new(0, 0, -132), Color3.fromRGB(76, 82, 94))
		elseif id == "kids_sandbox" then
			-- Giant Backyard Plastic Slide & Fence behind the sandbox!
			brickDecor(Vector3.new(36, 88, 18), Vector3.new(-142, 22, -126), Color3.fromRGB(238, 72, 62))
			brickDecor(Vector3.new(64, 44, 18), Vector3.new(138, 0, -124), Color3.fromRGB(64, 158, 234))
		elseif id == "bathroom_sink" then
			-- Giant Chrome Sink Faucet Spout & Shampoo Bottle silhouettes!
			brickDecor(Vector3.new(22, 86, 18), Vector3.new(0, 22, -124), Color3.fromRGB(192, 206, 218))
			brickDecor(Vector3.new(22, 18, 34), Vector3.new(0, 62, -116), Color3.fromRGB(210, 222, 232))
			brickDecor(Vector3.new(38, 74, 18), Vector3.new(136, 15, -122), Color3.fromRGB(112, 206, 184))
		elseif id == "worm_terrarium" then
			-- Sunlit Window Frame & Giant Potted Monstera silhouettes outside the glass tank!
			brickDecor(Vector3.new(8, 150, 10), Vector3.new(-92, 46, -134), Color3.fromRGB(232, 226, 212))
			brickDecor(Vector3.new(8, 150, 10), Vector3.new(92, 46, -134), Color3.fromRGB(232, 226, 212))
			brickDecor(Vector3.new(240, 8, 10), Vector3.new(0, 48, -134), Color3.fromRGB(232, 226, 212))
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

	elseif style == "rotten_log" then
		-- Deep forest misty backdrop with towering giant tree trunks vanishing into canopy!
		makeDecor(folder, Vector3.new(540, 220, 6), CFrame.new(0, 64, -148), Color3.fromRGB(72, 92, 82), Enum.Material.SmoothPlastic)
		local trunks = {
			{ -220, -106, 38, Color3.fromRGB(78, 56, 40) },
			{ -152, -126, 46, Color3.fromRGB(64, 48, 36) },
			{ -84, -98, 32, Color3.fromRGB(84, 62, 44) },
			{ -18, -134, 52, Color3.fromRGB(62, 46, 34) },
			{ 56, -108, 36, Color3.fromRGB(76, 56, 42) },
			{ 126, -128, 48, Color3.fromRGB(68, 50, 38) },
			{ 198, -102, 40, Color3.fromRGB(80, 58, 42) },
		}
		for _, t in trunks do
			makeDecor(folder, Vector3.new(200, t[3], t[3] * 0.6), CFrame.new(t[1], 48, t[2]) * CFrame.Angles(0, 0, math.rad(90)), t[4], Enum.Material.Wood, Enum.PartType.Cylinder)
			-- Distant moss bracket shelves on giant trunks
			makeEllipse(folder, Vector3.new(t[3] * 1.1, 6, 12), Vector3.new(t[1] + 12, 16 + (t[1] % 24), t[2] + 12), Color3.fromRGB(118, 134, 88), Enum.Material.LeafyGrass)
			makeEllipse(folder, Vector3.new(t[3] * 0.9, 5, 10), Vector3.new(t[1] - 10, 42 + (t[1] % 16), t[2] + 10), Color3.fromRGB(96, 124, 78), Enum.Material.LeafyGrass)
		end
		-- Giant arching background roots
		makeDecor(folder, Vector3.new(120, 14, 16), CFrame.new(-140, -10, -86) * CFrame.Angles(0, 0, math.rad(-22)), Color3.fromRGB(86, 62, 42), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(130, 14, 16), CFrame.new(142, -8, -86) * CFrame.Angles(0, 0, math.rad(20)), Color3.fromRGB(86, 62, 42), Enum.Material.Wood)
		-- Canopy foliage arch overhead
		makeEllipse(folder, Vector3.new(280, 54, 40), Vector3.new(-110, 118, -110), Color3.fromRGB(54, 82, 54), Enum.Material.LeafyGrass)
		makeEllipse(folder, Vector3.new(300, 58, 40), Vector3.new(120, 122, -114), Color3.fromRGB(50, 78, 52), Enum.Material.LeafyGrass)
		-- Drifting forest spores & mist motes (muted pale sage, zero Neon!)
		local spores = {
			{ Vector3.new(-182, 26, -78), Vector3.new(4.2, 4.2, 4.2), 0.72, 0.45 },
			{ Vector3.new(-110, 52, -84), Vector3.new(5.5, 4.2, 4.2), 0.52, 0.55 },
			{ Vector3.new(-36, 38, -74), Vector3.new(3.8, 3.8, 3.8), 0.85, 0.40 },
			{ Vector3.new(28, 62, -92), Vector3.new(6.2, 4.6, 4.6), 0.48, 0.58 },
			{ Vector3.new(98, 40, -80), Vector3.new(4.0, 4.0, 4.0), 0.78, 0.42 },
			{ Vector3.new(172, 56, -86), Vector3.new(5.2, 4.2, 4.2), 0.62, 0.50 },
			{ Vector3.new(-68, 70, -104), Vector3.new(22, 6, 6), 0.35, 0.68 },
			{ Vector3.new(64, 68, -108), Vector3.new(26, 7, 6), 0.32, 0.70 },
		}
		for _, sp in spores do
			makeDriftOrb(folder, sp[1], sp[2], Color3.fromRGB(204, 218, 178), sp[3], sp[4])
		end

	elseif style == "picnic" then
		makeSoftSunDisc(folder, Vector3.new(138, 76, -180), 18, Color3.fromRGB(254, 240, 198), Color3.fromRGB(246, 224, 176))
		-- Rolling park hills & wooden picket fence
		makeEllipse(folder, Vector3.new(280, 74, 24), Vector3.new(-145, -14, -142), Color3.fromRGB(108, 152, 92), Enum.Material.LeafyGrass)
		makeEllipse(folder, Vector3.new(290, 82, 24), Vector3.new(142, -16, -146), Color3.fromRGB(98, 142, 86), Enum.Material.LeafyGrass)
		for x = -220, 220, 22 do
			makeDecor(folder, Vector3.new(8, 46, 4), CFrame.new(x, 12, -118), Color3.fromRGB(224, 212, 188), Enum.Material.Wood)
			makeDecor(folder, Vector3.new(6, 6, 4), CFrame.new(x, 36, -118) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(224, 212, 188), Enum.Material.Wood)
		end
		makeDecor(folder, Vector3.new(470, 5, 4.5), CFrame.new(0, 22, -116), Color3.fromRGB(210, 196, 172), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(470, 5, 4.5), CFrame.new(0, 6, -116), Color3.fromRGB(210, 196, 172), Enum.Material.Wood)
		-- Giant wicker picnic basket behind the left side!
		makeDecor(folder, Vector3.new(92, 46, 36), CFrame.new(-148, 22, -92), Color3.fromRGB(182, 134, 82), Enum.Material.WoodPlanks)
		makeDecor(folder, Vector3.new(98, 9, 40), CFrame.new(-148, 47, -92), Color3.fromRGB(196, 148, 92), Enum.Material.WoodPlanks)
		makeDecor(folder, Vector3.new(8, 28, 6), CFrame.new(-174, 58, -92), Color3.fromRGB(132, 88, 52), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(8, 28, 6), CFrame.new(-122, 58, -92), Color3.fromRGB(132, 88, 52), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(60, 8, 6), CFrame.new(-148, 72, -92), Color3.fromRGB(132, 88, 52), Enum.Material.Wood)
		-- Tall grass blades poking behind the picnic blanket
		for i = -8, 8 do
			local gx = i * 28 + ((i % 2) * 8)
			makeDecor(folder, Vector3.new(5, 36 + math.abs(i * 3), 3), CFrame.new(gx, 10, -82) * CFrame.Angles(0, 0, math.rad((i % 3 - 1) * 14)), Color3.fromRGB(92, 142, 74), Enum.Material.Grass)
		end
		-- Festive parabolic bunting flags strung across the picnic sky!
		local flagCols = {
			Color3.fromRGB(224, 92, 86),
			Color3.fromRGB(246, 236, 212),
			Color3.fromRGB(92, 184, 174),
			Color3.fromRGB(240, 188, 92),
		}
		local prevF: Vector3? = nil
		for i = 0, 12 do
			local t = i / 12
			local fx = -168 + t * 336
			local fy = 92 - math.sin(t * math.pi) * 20
			local curF = Vector3.new(fx, fy, -88)
			if prevF then
				local mid = (prevF + curF) * 0.5
				local len = (curF - prevF).Magnitude
				local ang = math.atan2(curF.Y - prevF.Y, curF.X - prevF.X)
				makeDecor(folder, Vector3.new(len + 0.5, 0.85, 0.85), CFrame.new(mid) * CFrame.Angles(0, 0, ang), Color3.fromRGB(118, 82, 54), Enum.Material.Wood)
				-- Triangular flag hanging below rope
				local fc = flagCols[(i % #flagCols) + 1]
				makeDecor(folder, Vector3.new(12, 14, 0.8), CFrame.new(mid + Vector3.new(0, -7.2, 0)) * CFrame.Angles(0, 0, ang + math.rad(180)), fc, Enum.Material.SmoothPlastic, Enum.PartType.Wedge)
			end
			prevF = curF
		end
		-- Warm fluffy park clouds
		for _, info in {
			{ Vector3.new(-190, 62, -104), 1.4, 1.0 },
			{ Vector3.new(-74, 72, -124), 1.65, 0.72 },
			{ Vector3.new(38, 60, -102), 1.45, 0.95 },
			{ Vector3.new(168, 54, -116), 1.35, 0.8 },
		} do
			buildCartoonCloud(folder, info[1], info[2], info[3], Color3.fromRGB(248, 244, 232), Color3.fromRGB(228, 218, 206))
		end

	elseif style == "garden_pots" then
		makeSoftSunDisc(folder, Vector3.new(-118, 72, -176), 16, Color3.fromRGB(252, 244, 206), Color3.fromRGB(240, 228, 186))
		-- Garden hedge hills & wooden fence
		makeEllipse(folder, Vector3.new(280, 66, 28), Vector3.new(-135, -4, -132), Color3.fromRGB(78, 114, 72), Enum.Material.LeafyGrass)
		makeEllipse(folder, Vector3.new(290, 72, 28), Vector3.new(138, -2, -136), Color3.fromRGB(72, 106, 68), Enum.Material.LeafyGrass)
		-- Giant tilted green watering can silhouette on right background!
		makeDecor(folder, Vector3.new(54, 48, 42), CFrame.new(142, 24, -98) * CFrame.Angles(0, 0, math.rad(14)), Color3.fromRGB(88, 134, 104), Enum.Material.Metal)
		makeDecor(folder, Vector3.new(66, 12, 12), CFrame.new(98, 28, -98) * CFrame.Angles(0, 0, math.rad(-22)), Color3.fromRGB(88, 134, 104), Enum.Material.Metal)
		makeDecor(folder, Vector3.new(10, 22, 22), CFrame.new(66, 16, -98) * CFrame.Angles(0, 0, math.rad(-22)), Color3.fromRGB(168, 174, 156), Enum.Material.Metal, Enum.PartType.Cylinder)
		-- Giant terracotta wall pot silhouette behind left hill
		makeDecor(folder, Vector3.new(62, 52, 42), CFrame.new(-146, 18, -96), Color3.fromRGB(178, 102, 72), Enum.Material.Brick)
		makeDecor(folder, Vector3.new(74, 14, 46), CFrame.new(-146, 46, -96), Color3.fromRGB(192, 114, 80), Enum.Material.Brick)
		-- Giant dandelion stems/puffs in the distance
		for _, dx in { -68, -24, 28, 72 } do
			makeDecor(folder, Vector3.new(3, 56, 3), CFrame.new(dx, 22, -108), Color3.fromRGB(98, 128, 82), Enum.Material.Grass)
			makeEllipse(folder, Vector3.new(20, 20, 12), Vector3.new(dx, 52, -108), Color3.fromRGB(234, 238, 226), Enum.Material.SmoothPlastic, 0.25)
		end
		for _, info in {
			{ Vector3.new(-170, 56, -112), 1.35, 0.9 },
			{ Vector3.new(-54, 68, -128), 1.6, 0.72 },
			{ Vector3.new(58, 62, -110), 1.4, 0.85 },
			{ Vector3.new(182, 48, -122), 1.25, 0.76 },
		} do
			buildCartoonCloud(folder, info[1], info[2], info[3])
		end

	elseif style == "workbench" then
		-- Dusty shed pegboard wall
		makeDecor(folder, Vector3.new(540, 210, 6), CFrame.new(0, 56, -120), Color3.fromRGB(122, 104, 84), Enum.Material.WoodPlanks)
		-- Pegboard framing beam
		makeDecor(folder, Vector3.new(540, 16, 12), CFrame.new(0, -14, -112), Color3.fromRGB(86, 68, 52), Enum.Material.Wood)
		-- Subtle dusty peg dots across upper wall
		for rx = -180, 180, 30 do
			for ry = 22, 86, 22 do
				makeDecor(folder, Vector3.new(3.2, 3.2, 1.5), CFrame.new(rx, ry, -116), Color3.fromRGB(74, 60, 48), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
			end
		end
		-- Giant sunlit shed window right side
		makeDecor(folder, Vector3.new(84, 68, 2.5), CFrame.new(124, 66, -114), Color3.fromRGB(238, 226, 198), Enum.Material.SmoothPlastic, Enum.PartType.Block, 0.14)
		makeDecor(folder, Vector3.new(92, 5, 4.5), CFrame.new(124, 32, -112), Color3.fromRGB(82, 62, 46), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(92, 5, 4.5), CFrame.new(124, 100, -112), Color3.fromRGB(82, 62, 46), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(5, 72, 4.5), CFrame.new(82, 66, -112), Color3.fromRGB(82, 62, 46), Enum.Material.Wood)
		makeDecor(folder, Vector3.new(5, 72, 4.5), CFrame.new(166, 66, -112), Color3.fromRGB(82, 62, 46), Enum.Material.Wood)
		-- Giant hanging hand saw silhouette on left pegboard!
		makeDecor(folder, Vector3.new(112, 22, 4), CFrame.new(-108, 66, -112) * CFrame.Angles(0, 0, math.rad(-8)), Color3.fromRGB(152, 158, 160), Enum.Material.Metal)
		makeDecor(folder, Vector3.new(30, 32, 6), CFrame.new(-164, 74, -111) * CFrame.Angles(0, 0, math.rad(-8)), Color3.fromRGB(142, 86, 52), Enum.Material.Wood)
		-- Giant hanging wrench silhouette in center
		makeDecor(folder, Vector3.new(16, 76, 4), CFrame.new(-8, 56, -112) * CFrame.Angles(0, 0, math.rad(16)), Color3.fromRGB(134, 138, 140), Enum.Material.Metal)
		makeDecor(folder, Vector3.new(30, 22, 4), CFrame.new(-18, 92, -112) * CFrame.Angles(0, 0, math.rad(16)), Color3.fromRGB(134, 138, 140), Enum.Material.Metal, Enum.PartType.Ball)
		-- Giant wooden carpenter ruler resting horizontally along the rear bench
		makeDecor(folder, Vector3.new(260, 14, 6), CFrame.new(16, 4, -92), Color3.fromRGB(204, 174, 114), Enum.Material.Wood)
		for tx = -104, 136, 20 do
			makeDecor(folder, Vector3.new(1.5, 6, 6.5), CFrame.new(tx, 8, -92), Color3.fromRGB(68, 52, 38), Enum.Material.SmoothPlastic)
		end
		-- Floating sawdust motes drifting across the beam
		local motes = {
			{ Vector3.new(-164, 34, -84), Vector3.new(4.5, 3.0, 3.0), 0.72, 0.42 },
			{ Vector3.new(-86, 54, -90), Vector3.new(5.5, 3.6, 3.0), 0.56, 0.52 },
			{ Vector3.new(-12, 42, -82), Vector3.new(4.2, 2.8, 3.0), 0.85, 0.40 },
			{ Vector3.new(58, 60, -96), Vector3.new(6.0, 3.8, 3.0), 0.62, 0.48 },
			{ Vector3.new(134, 46, -86), Vector3.new(4.8, 3.2, 3.0), 0.78, 0.42 },
			{ Vector3.new(186, 36, -92), Vector3.new(4.0, 2.8, 3.0), 0.68, 0.46 },
		}
		for _, sp in motes do
			makeDriftOrb(folder, sp[1], sp[2], Color3.fromRGB(224, 198, 152), sp[3], sp[4])
		end

	elseif style == "terrarium" then
		-- Sunlit windowsill wall & horizontal blinds behind the glass tank!
		makeDecor(folder, Vector3.new(540, 220, 6), CFrame.new(0, 62, -138), Color3.fromRGB(218, 232, 228), Enum.Material.SmoothPlastic)
		for y = 26, 118, 14 do
			makeDecor(folder, Vector3.new(340, 4, 3), CFrame.new(0, y, -132), Color3.fromRGB(238, 242, 236), Enum.Material.SmoothPlastic)
		end
		-- Distant houseplant leaf silhouettes outside the glass
		makeEllipse(folder, Vector3.new(78, 116, 10), Vector3.new(-162, 36, -116), Color3.fromRGB(98, 134, 114), Enum.Material.LeafyGrass)
		makeEllipse(folder, Vector3.new(68, 98, 10), Vector3.new(158, 42, -118), Color3.fromRGB(92, 128, 108), Enum.Material.LeafyGrass)
		makeEllipse(folder, Vector3.new(88, 62, 10), Vector3.new(-118, 64, -120), Color3.fromRGB(112, 148, 126), Enum.Material.LeafyGrass)
		-- Glass terrarium metal mullions & subtle rear glass panel framing the whole arena!
		local frameCol = Color3.fromRGB(82, 92, 92)
		makeDecor(folder, Vector3.new(8, 156, 8), CFrame.new(-158, 44, -84), frameCol, Enum.Material.Metal)
		makeDecor(folder, Vector3.new(8, 156, 8), CFrame.new(158, 44, -84), frameCol, Enum.Material.Metal)
		makeDecor(folder, Vector3.new(324, 8, 8), CFrame.new(0, 120, -84), frameCol, Enum.Material.Metal)
		makeDecor(folder, Vector3.new(324, 10, 10), CFrame.new(0, -24, -84), frameCol, Enum.Material.Metal)
		-- Rear tinted glass pane
		makeDecor(folder, Vector3.new(308, 138, 1.5), CFrame.new(0, 48, -86), Color3.fromRGB(204, 232, 230), Enum.Material.Glass, Enum.PartType.Block, 0.72)
		-- Soft condensation / mist orbs drifting inside the tank
		local mists = {
			{ Vector3.new(-122, 48, -74), Vector3.new(16, 7, 6), 0.52, 0.55 },
			{ Vector3.new(-38, 62, -78), Vector3.new(20, 8, 6), 0.42, 0.58 },
			{ Vector3.new(48, 54, -74), Vector3.new(18, 7, 6), 0.58, 0.52 },
			{ Vector3.new(124, 42, -76), Vector3.new(14, 6, 6), 0.48, 0.55 },
			{ Vector3.new(0, 32, -72), Vector3.new(22, 6, 5), 0.65, 0.62 },
		}
		for _, m in mists do
			makeDriftOrb(folder, m[1], m[2], Color3.fromRGB(232, 246, 242), m[3], m[4])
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
				elseif style == "style_cyber" then
					local ledCols = { Color3.fromRGB(36, 238, 255), Color3.fromRGB(255, 56, 198), Color3.fromRGB(118, 255, 92) }
					local p = makeDetailPatch(folder, Vector3.new(1.6, 0.28, 0.65), CFrame.new(x, y + 0.14, oz), ledCols[rngS:NextInteger(1, #ledCols)], Enum.Material.Neon, Enum.PartType.Block)
					p.TopSurface = Enum.SurfaceType.Smooth
				elseif style == "style_cel" then
					local p = makeDetailPatch(folder, Vector3.new(1.8, 0.32, 0.7), CFrame.new(x, y + 0.15, 3.8), Color3.fromRGB(24, 18, 26), Enum.Material.SmoothPlastic, Enum.PartType.Block)
					p.TopSurface = Enum.SurfaceType.Smooth
				elseif style == "style_paper" then
					local confCols = { Color3.fromRGB(244, 132, 118), Color3.fromRGB(142, 218, 188), Color3.fromRGB(250, 224, 128), Color3.fromRGB(142, 198, 242) }
					local p = makeDetailPatch(folder, Vector3.new(1.5, 0.18, 1.5), CFrame.new(x, y + 0.10, oz) * CFrame.Angles(0, rngS:NextNumber(-0.6, 0.6), 0), confCols[rngS:NextInteger(1, #confCols)], Enum.Material.SmoothPlastic, Enum.PartType.Block)
					p.TopSurface = Enum.SurfaceType.Smooth
				elseif style == "style_clay" then
					local clayCols = { Color3.fromRGB(246, 232, 206), Color3.fromRGB(232, 176, 96), Color3.fromRGB(214, 92, 124) }
					makeDetailPatch(folder, Vector3.new(1.3, 0.65, 1.3), CFrame.new(x, y + 0.26, oz), clayCols[rngS:NextInteger(1, #clayCols)], Enum.Material.SmoothPlastic)
				elseif style == "style_ice" then
					local p = makeDetailPatch(folder, Vector3.new(1.1, 1.5, 1.1), CFrame.new(x, y + 0.65, oz) * CFrame.Angles(0, 0, rngS:NextNumber(-0.35, 0.35)), Color3.fromRGB(182, 238, 255), Enum.Material.Ice, Enum.PartType.Block)
					p.Transparency = 0.18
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

	if style == "brick" then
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

		-- Multi-tier raycast sweep ONLY onto flat horizontal brick faces (Normal.Y > 0.98 skips WedgePart slopes cleanly!)
		for x = -108, 108, 2.5 do
			local placedYs: { number } = {}
			for _, startY in { 38, 27, 19, 11, 5.5 } do
				local hit = workspace:Raycast(Vector3.new(x, startY, Config.PLANE_Z), Vector3.new(0, -10, 0), rp)
				if hit and hit.Normal.Y > 0.98 and hit.Instance:IsA("Part") and hit.Instance.Shape == Enum.PartType.Block and not hit.Instance:GetAttribute("IsBarrelDeco") then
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
		local crumbCols = { Color3.fromRGB(224, 186, 114), Color3.fromRGB(198, 152, 88), Color3.fromRGB(238, 224, 182), Color3.fromRGB(222, 182, 74) }
		for _ = 1, 44 do
			local x = rng:NextNumber(-112, 112)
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
	end
end

return MapThemeBuilders
