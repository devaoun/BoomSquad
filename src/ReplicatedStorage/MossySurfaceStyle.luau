-- Style 4: Mossy PBR — shared visual contract for all Boom Squad maps.
-- Source textures: assets/map_textures/ (1024x1024 Color / Normal / Roughness).
-- Terrain note: Roblox only allows SurfaceAppearance on MeshParts. BoomSquad's destructive
-- terrain is a CSG UnionOperation, so terrain uses a tiled Color Texture + built-in material
-- for normal/roughness, while future MeshPart terrain can use the full PBR path below.
local MossySurfaceStyle = {}

MossySurfaceStyle.Version = 1
MossySurfaceStyle.Name = "Mossy PBR"

MossySurfaceStyle.Assets = {
	Turf = {
		Color = "rbxassetid://70621621018896",
		Normal = "rbxassetid://72493688070735",
		Roughness = "rbxassetid://102756271604726",
	},
	Soil = {
		Color = "rbxassetid://71045109579435",
		Normal = "rbxassetid://90417142189473",
		Roughness = "rbxassetid://89136607574172",
	},
	Rock = {
		Color = "rbxassetid://93435364952620",
		Normal = "rbxassetid://127001480773026",
		Roughness = "rbxassetid://103400559761160",
	},
}

MossySurfaceStyle.Attribute = "MossySurface"

-- BasePart/CSG terrain recipe. PartColor is a near-neutral material tint so built-in
-- material faces (crater walls, sides, arches) match the tiled color texture.
MossySurfaceStyle.Surfaces = {
	Turf = {
		Material = Enum.Material.LeafyGrass,
		PartColor = Color3.fromRGB(222, 238, 214),
		TileU = 8,
		TileV = 4,
		Faces = { Enum.NormalId.Back, Enum.NormalId.Top },
		FallbackColor = Color3.fromRGB(78, 126, 72),
	},
	Soil = {
		Material = Enum.Material.Ground,
		PartColor = Color3.fromRGB(236, 226, 212),
		TileU = 8,
		TileV = 6,
		Faces = { Enum.NormalId.Back },
		FallbackColor = Color3.fromRGB(108, 83, 60),
	},
	Rock = {
		Material = Enum.Material.Slate,
		PartColor = Color3.fromRGB(224, 232, 226),
		TileU = 6,
		TileV = 6,
		Faces = { Enum.NormalId.Back, Enum.NormalId.Top },
		FallbackColor = Color3.fromRGB(96, 111, 102),
	},
}

MossySurfaceStyle.Palette = {
	TurfDark = Color3.fromRGB(55, 90, 50),
	TurfMid = Color3.fromRGB(78, 126, 64),
	TurfLight = Color3.fromRGB(123, 162, 86),
	SoilDark = Color3.fromRGB(59, 43, 32),
	SoilMid = Color3.fromRGB(96, 68, 47),
	SoilWarm = Color3.fromRGB(128, 91, 59),
	RockDark = Color3.fromRGB(70, 83, 79),
	RockMid = Color3.fromRGB(104, 118, 110),
	RockLight = Color3.fromRGB(139, 152, 139),
	Moss = Color3.fromRGB(79, 108, 59),
	MossLight = Color3.fromRGB(125, 151, 87),
	PineDark = Color3.fromRGB(45, 83, 57),
	PineMid = Color3.fromRGB(70, 118, 76),
	PineWood = Color3.fromRGB(92, 63, 44),
	FlowerRose = Color3.fromRGB(199, 154, 164),
	FlowerCream = Color3.fromRGB(231, 218, 166),
	FlowerAmber = Color3.fromRGB(209, 150, 98),
	SignWood = Color3.fromRGB(144, 111, 82),
	SignDark = Color3.fromRGB(102, 74, 54),
	SignAccent = Color3.fromRGB(177, 75, 64),
	Cloud = Color3.fromRGB(243, 246, 240),
	CloudShade = Color3.fromRGB(213, 228, 228),
}

-- One source of truth for the practice arena's match lighting.
MossySurfaceStyle.Lighting = {
	ClockTime = 14.0,
	GeographicLatitude = 22,
	Brightness = 2.45,
	ShadowSoftness = 0.33,
	Ambient = Color3.fromRGB(93, 106, 102),
	OutdoorAmbient = Color3.fromRGB(142, 164, 166),
	ColorShiftTop = Color3.new(0, 0, 0),
	ColorShiftBottom = Color3.new(0, 0, 0),
	Atmosphere = {
		Color = Color3.fromRGB(205, 221, 226),
		Decay = Color3.fromRGB(142, 180, 197),
		Density = 0.24,
		Offset = 0.28,
		Glare = 0.04,
		Haze = 0.45,
	},
	ColorGrade = {
		TintColor = Color3.fromRGB(255, 250, 242),
		Brightness = 0.015,
		Contrast = 0.09,
		Saturation = 0.11,
	},
	Bloom = {
		Intensity = 0.22,
		Size = 18,
		Threshold = 1.65,
	},
}

local function removeMossyChildren(part: BasePart)
	for _, child in ipairs(part:GetChildren()) do
		if child:IsA("Texture") and string.sub(child.Name, 1, 5) == "Mossy" then
			child:Destroy()
		elseif child:IsA("SurfaceAppearance") and child.Name == "MossySurfacePBR" then
			child:Destroy()
		end
	end
end

local function applyMeshPartPBR(part: MeshPart, assets: any): boolean
	if assets.Color == "" or assets.Normal == "" or assets.Roughness == "" then
		return false
	end
	local sa = Instance.new("SurfaceAppearance")
	sa.Name = "MossySurfacePBR"
	sa.ColorMap = assets.Color
	sa.NormalMap = assets.Normal
	sa.RoughnessMap = assets.Roughness
	sa.Parent = part
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	return true
end

-- Apply the canonical Mossy PBR recipe (or an optional per-map surface override) to one terrain part.
-- kind = "Turf" | "Soil" | "Rock". Returns true when a part was styled.
function MossySurfaceStyle.applyTerrainPart(part: BasePart, kind: string?, overrides: { [string]: any }?): boolean
	if not part or not part:IsA("BasePart") then
		return false
	end
	local style = kind and MossySurfaceStyle.Surfaces[kind] or nil
	if not style then
		return false
	end
	local ov = overrides and overrides[kind] or nil
	local assets = MossySurfaceStyle.Assets[kind]
	part:SetAttribute(MossySurfaceStyle.Attribute, kind)
	removeMossyChildren(part)

	-- Per-map material/color override without Mossy texture (e.g. wood, cheese, picnic cloth, brick).
	if ov then
		if part:IsA("UnionOperation") then
			part.UsePartColor = true
		end
		part.Material = ov.Material or style.Material
		part.Color = ov.PartColor or style.PartColor
		if ov.UseMossyTexture and assets and assets.Color ~= "" then
			for i, face in ipairs(style.Faces) do
				local texture = Instance.new("Texture")
				texture.Name = "Mossy" .. kind .. "Texture" .. i
				texture.Face = face
				texture.Texture = assets.Color
				texture.StudsPerTileU = ov.TileU or style.TileU
				texture.StudsPerTileV = ov.TileV or style.TileV
				texture.Transparency = 0
				texture.Parent = part
			end
		end
		return true
	end

	-- Future-proof true PBR path for maps built from UV-mapped MeshParts.
	if part:IsA("MeshPart") and applyMeshPartPBR(part, assets) then
		return true
	end

	-- CSG terrain path: tiled color map + built-in material for normal / roughness detail.
	if part:IsA("UnionOperation") then
		part.UsePartColor = true
	end
	part.Material = style.Material
	part.Color = style.PartColor
	if assets.Color ~= "" then
		for i, face in ipairs(style.Faces) do
			local texture = Instance.new("Texture")
			texture.Name = "Mossy" .. kind .. "Texture" .. i
			texture.Face = face
			texture.Texture = assets.Color
			texture.StudsPerTileU = style.TileU
			texture.StudsPerTileV = style.TileV
			texture.Transparency = 0
			texture.Parent = part
		end
	end
	-- If an uploaded asset fails to load, PartColor + the built-in material still give
	-- a coherent mossy fallback instead of the old bright flat terrain.
	return true
end

local function inferSurfaceKind(part: BasePart): string
	local attr = part:GetAttribute(MossySurfaceStyle.Attribute)
	if attr == "Turf" or attr == "Soil" or attr == "Rock" then
		return attr
	end
	local name = part.Name
	if string.find(name, "Grass", 1, true) then
		return "Turf"
	elseif string.find(name, "Islet", 1, true) then
		return "Rock"
	end
	return "Soil"
end

function MossySurfaceStyle.applyTerrainFolder(folder: Folder, overrides: { [string]: any }?): number
	local count = 0
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("BasePart") then
			local kind = inferSurfaceKind(child)
			if MossySurfaceStyle.applyTerrainPart(child, kind, overrides) then
				count += 1
			end
		end
	end
	return count
end

type PartRule = { Color: Color3, Material: Enum.Material }

local function applyPartRules(model: Model, rules: { [string]: PartRule }, shadow: boolean?)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local zone = string.match(part.Name, "_([^_]+)$")
			local rule = zone and rules[zone] or nil
			if rule then
				part.Color = rule.Color
				part.Material = rule.Material
			end
			if shadow ~= nil then
				part.CastShadow = shadow
			end
		end
	end
end

-- Restyle existing environment MeshParts without breaking their shared Blender silhouettes.
-- Existing Env_Boulder / Env_PineTree UVs are not authored for a full SurfaceAppearance pass,
-- so they use built-in textured materials (Rock / LeafyGrass / Wood) for consistent detail.
function MossySurfaceStyle.styleModel(model: Model, kind: string)
	local p = MossySurfaceStyle.Palette
	if kind == "tree" then
		applyPartRules(model, {
			Primary = { Color = Color3.fromRGB(212, 230, 200), Material = Enum.Material.LeafyGrass },
			Secondary = { Color = Color3.fromRGB(196, 221, 185), Material = Enum.Material.LeafyGrass },
			Wood = { Color = Color3.fromRGB(200, 172, 140), Material = Enum.Material.Wood },
			Accent = { Color = Color3.fromRGB(176, 145, 114), Material = Enum.Material.Wood },
		})
	elseif kind == "boulder" then
		applyPartRules(model, {
			Primary = { Color = Color3.fromRGB(208, 218, 208), Material = Enum.Material.Rock },
			Secondary = { Color = Color3.fromRGB(182, 196, 186), Material = Enum.Material.Rock },
			Accent = { Color = Color3.fromRGB(200, 221, 180), Material = Enum.Material.Grass },
		})
	elseif kind == "flowers" then
		applyPartRules(model, {
			Primary = { Color = p.FlowerRose, Material = Enum.Material.SmoothPlastic },
			Secondary = { Color = p.FlowerCream, Material = Enum.Material.SmoothPlastic },
			Accent = { Color = p.FlowerAmber, Material = Enum.Material.SmoothPlastic },
			Wood = { Color = Color3.fromRGB(188, 208, 168), Material = Enum.Material.Grass },
		}, false)
	elseif kind == "sign" then
		applyPartRules(model, {
			Primary = { Color = p.SignWood, Material = Enum.Material.Wood },
			Wood = { Color = p.SignDark, Material = Enum.Material.Wood },
			Accent = { Color = p.SignAccent, Material = Enum.Material.SmoothPlastic },
			Metal = { Color = Color3.fromRGB(183, 192, 188), Material = Enum.Material.Metal },
		}, false)
	elseif kind == "cloud" then
		applyPartRules(model, {
			Primary = { Color = p.Cloud, Material = Enum.Material.SmoothPlastic },
			Secondary = { Color = p.CloudShade, Material = Enum.Material.SmoothPlastic },
			Accent = { Color = p.Cloud, Material = Enum.Material.SmoothPlastic },
		}, false)
	end
end

return MossySurfaceStyle
