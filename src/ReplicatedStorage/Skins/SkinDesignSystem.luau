-- Skin System v2: 4-Layer Visual Design System & Semantic Material Spec
-- Every v2 skin pack follows this single standard across Blender GLBs, live match VFX, and UI previews.
local SkinDesignSystem = {}

SkinDesignSystem.LAYERS = {
	"Silhouette",  -- Bespoke 3D Blender sculpts + shared theme accents (25-40% silhouette shift)
	"PatternPBR",  -- Baked/UV-mapped embedded textures inside GLB (_Tex* MeshParts preserved verbatim!)
	"Gimmicks",    -- Traveling fairy/indicator bulb chase, lantern/star glow, core breathing, charge escalation, themed live aura
	"Finisher",    -- Dedicated multi-act cinematic module in Skins/Finishers/
}

export type ZoneStyle = {
	color: Color3?,
	material: Enum.Material,
	preserveTexture: boolean?,
	transparency: number?,
	reflectance: number?,
	gimmick: string?, -- "bulbR"|"bulbG"|"bulbY"|"bulbB"|"bulb1".."bulb4"|"glowA"|"glowB"|"star"|"lantern"|"nose"|"core"|"spin"
}

-- Canonical semantic suffix styling rules (matched against the trailing "_<Zone>" of every MeshPart name).
-- Any zone with preserveTexture = true keeps its GLB-embedded UV TextureID / SurfaceAppearance completely intact!
SkinDesignSystem.ZONE_RULES = {
	-- Generic reusable UV-Mapped Pattern PBR Texture Slots (ALL new v2 packs!)
	TexPri     = { material = Enum.Material.SmoothPlastic, preserveTexture = true, reflectance = 0.08 },
	TexSec     = { material = Enum.Material.SmoothPlastic, preserveTexture = true, reflectance = 0.14 },
	TexDet     = { material = Enum.Material.SmoothPlastic, preserveTexture = true, reflectance = 0.06 },

	-- Legacy Christmas UV-Mapped Pattern PBR Texture Slots (preserved verbatim!)
	TexCandy   = { material = Enum.Material.SmoothPlastic, preserveTexture = true, reflectance = 0.08 },
	TexNordic  = { material = Enum.Material.Fabric,        preserveTexture = true },
	TexGift    = { material = Enum.Material.SmoothPlastic, preserveTexture = true, reflectance = 0.06 },
	TexBrass   = { material = Enum.Material.Metal,         preserveTexture = true, reflectance = 0.25 },
	TexWalnut  = { material = Enum.Material.Wood,          preserveTexture = true },
	TexPine    = { material = Enum.Material.Grass,         preserveTexture = true },
	TexBauble  = { material = Enum.Material.Glass,         preserveTexture = true, reflectance = 0.35 },
	TexGranite = { material = Enum.Material.Slate,         preserveTexture = true },
	Warhead    = { material = Enum.Material.SmoothPlastic, preserveTexture = true, reflectance = 0.06 },

	-- Generic Pack-Overridable Solid PBR Zones (color overridden per pack via SkinRegistry.ZoneOverrides!)
	SolidA     = { color = Color3.fromRGB(160, 168, 184), material = Enum.Material.SmoothPlastic, reflectance = 0.10 },
	SolidB     = { color = Color3.fromRGB(220, 128, 72),  material = Enum.Material.SmoothPlastic, reflectance = 0.12 },
	SolidDark  = { color = Color3.fromRGB(34, 38, 48),    material = Enum.Material.Slate },
	SolidLight = { color = Color3.fromRGB(246, 244, 240), material = Enum.Material.SmoothPlastic, reflectance = 0.08 },
	Metal      = { color = Color3.fromRGB(152, 164, 178), material = Enum.Material.Metal, reflectance = 0.34 },

	-- Calibrated Solid PBR Zones (Christmas + shared)
	Fur     = { color = Color3.fromRGB(250, 245, 238), material = Enum.Material.Fabric },
	Snow    = { color = Color3.fromRGB(242, 248, 255), material = Enum.Material.Snow },
	Emerald = { color = Color3.fromRGB(20, 118, 56),   material = Enum.Material.SmoothPlastic, reflectance = 0.08 },
	Crimson = { color = Color3.fromRGB(214, 22, 34),   material = Enum.Material.SmoothPlastic, reflectance = 0.14 },
	Gold    = { color = Color3.fromRGB(252, 198, 58),  material = Enum.Material.Metal,         reflectance = 0.32 },
	Wire    = { color = Color3.fromRGB(18, 42, 26),    material = Enum.Material.Rubber },
	Bore    = { color = Color3.fromRGB(16, 14, 20),    material = Enum.Material.SmoothPlastic },
	Cream   = { color = Color3.fromRGB(232, 212, 180), material = Enum.Material.Fabric },
	Antlers = { color = Color3.fromRGB(202, 162, 104), material = Enum.Material.Wood },
	Hoof    = { color = Color3.fromRGB(36, 26, 22),    material = Enum.Material.SmoothPlastic, reflectance = 0.08 },
	Harness = { color = Color3.fromRGB(68, 28, 16),    material = Enum.Material.Leather },
	Eyes    = { color = Color3.fromRGB(16, 16, 22),    material = Enum.Material.Glass,         reflectance = 0.4 },
	Trunk   = { color = Color3.fromRGB(76, 42, 24),    material = Enum.Material.Wood },
	Gifts   = { color = Color3.fromRGB(186, 36, 48),   material = Enum.Material.SmoothPlastic, preserveTexture = true, reflectance = 0.08 },

	-- Interactive Animated Gimmick Zones (Christmas + Generic v2 Packs)
	BulbR       = { color = Color3.fromRGB(255, 58, 68),   material = Enum.Material.Neon, gimmick = "bulbR" },
	BulbG       = { color = Color3.fromRGB(52, 255, 128),  material = Enum.Material.Neon, gimmick = "bulbG" },
	BulbY       = { color = Color3.fromRGB(255, 218, 68),  material = Enum.Material.Neon, gimmick = "bulbY" },
	BulbB       = { color = Color3.fromRGB(72, 218, 255),  material = Enum.Material.Neon, gimmick = "bulbB" },
	Bulb1       = { color = Color3.fromRGB(255, 92, 132),  material = Enum.Material.Neon, gimmick = "bulb1" },
	Bulb2       = { color = Color3.fromRGB(72, 242, 224),  material = Enum.Material.Neon, gimmick = "bulb2" },
	Bulb3       = { color = Color3.fromRGB(255, 218, 72),  material = Enum.Material.Neon, gimmick = "bulb3" },
	Bulb4       = { color = Color3.fromRGB(168, 118, 255), material = Enum.Material.Neon, gimmick = "bulb4" },
	GlowA       = { color = Color3.fromRGB(92, 242, 255),  material = Enum.Material.Neon, gimmick = "glowA" },
	GlowB       = { color = Color3.fromRGB(255, 118, 198), material = Enum.Material.Neon, gimmick = "glowB" },
	StarGlow    = { color = Color3.fromRGB(255, 232, 108), material = Enum.Material.Neon, gimmick = "star" },
	LanternGlow = { color = Color3.fromRGB(255, 196, 86),  material = Enum.Material.Neon, gimmick = "lantern" },
	NoseGlow    = { color = Color3.fromRGB(255, 38, 42),   material = Enum.Material.Neon, gimmick = "nose" },
	CoreGlow    = { color = Color3.fromRGB(255, 238, 148), material = Enum.Material.Neon, gimmick = "core" },
	SpinStar    = { color = Color3.fromRGB(255, 232, 108), material = Enum.Material.Neon, gimmick = "spin" },
}

-- Resolve a MeshPart's trailing semantic zone name (e.g. "Kraken_Bazooka_Bulb1" -> "Bulb1")
function SkinDesignSystem.extractZone(partName: string): string?
	return string.match(partName, "_([^_]+)$")
end

-- Build a per-pack zone style override table cleanly from SkinRegistry palette data
function SkinDesignSystem.buildPackOverrides(pack: any?): { [string]: ZoneStyle }?
	if not pack or not pack.Palette then return nil end
	local pal = pack.Palette
	local ov: { [string]: ZoneStyle } = {}
	if pal.SolidA     then ov.SolidA     = { color = pal.SolidA,     material = Enum.Material.SmoothPlastic, reflectance = 0.12 } end
	if pal.SolidB     then ov.SolidB     = { color = pal.SolidB,     material = Enum.Material.SmoothPlastic, reflectance = 0.12 } end
	if pal.SolidDark  then ov.SolidDark  = { color = pal.SolidDark,  material = Enum.Material.Slate } end
	if pal.SolidLight then ov.SolidLight = { color = pal.SolidLight, material = Enum.Material.SmoothPlastic, reflectance = 0.08 } end
	if pal.Gold       then ov.Gold       = { color = pal.Gold,       material = Enum.Material.Metal, reflectance = 0.34 } end
	if pal.GlowA      then ov.GlowA      = { color = pal.GlowA,      material = Enum.Material.Neon, gimmick = "glowA" } end
	if pal.GlowB      then ov.GlowB      = { color = pal.GlowB,      material = Enum.Material.Neon, gimmick = "glowB" } end
	if pal.GlowA      then ov.CoreGlow   = { color = pal.GlowA,      material = Enum.Material.Neon, gimmick = "core" } end
	if pal.GlowB      then ov.LanternGlow= { color = pal.GlowB,      material = Enum.Material.Neon, gimmick = "lantern" } end
	if pal.Gold       then ov.StarGlow   = { color = pal.Gold,       material = Enum.Material.Neon, gimmick = "star" } end
	if pal.Bulbs then
		if pal.Bulbs[1] then ov.Bulb1 = { color = pal.Bulbs[1], material = Enum.Material.Neon, gimmick = "bulb1" } end
		if pal.Bulbs[2] then ov.Bulb2 = { color = pal.Bulbs[2], material = Enum.Material.Neon, gimmick = "bulb2" } end
		if pal.Bulbs[3] then ov.Bulb3 = { color = pal.Bulbs[3], material = Enum.Material.Neon, gimmick = "bulb3" } end
		if pal.Bulbs[4] then ov.Bulb4 = { color = pal.Bulbs[4], material = Enum.Material.Neon, gimmick = "bulb4" } end
	end
	return ov
end

-- Apply calibrated PBR styling while NEVER destroying embedded GLB TextureIDs or SurfaceAppearances!
function SkinDesignSystem.applyPartStyle(mp: MeshPart, overrideMap: { [string]: ZoneStyle }?): (string?, Color3?)
	local zone = SkinDesignSystem.extractZone(mp.Name)
	local rule: ZoneStyle? = (zone and overrideMap and overrideMap[zone]) or (zone and SkinDesignSystem.ZONE_RULES[zone]) or nil
	local hasTex = (mp.TextureID ~= "") or (mp:FindFirstChildOfClass("SurfaceAppearance") ~= nil)

	if rule then
		mp.Material = rule.material
		if rule.reflectance then mp.Reflectance = rule.reflectance end
		if rule.transparency then mp.Transparency = rule.transparency end
		if hasTex and rule.preserveTexture then
			-- Keep crisp neutral white base so TextureID multiplies true-to-life!
			mp.Color = Color3.fromRGB(255, 255, 255)
		elseif not hasTex and rule.color then
			mp.Color = rule.color
		end
		return rule.gimmick, rule.color
	end

	-- Special fallback for multi-primitive Blender joins (keep TextureID if present!)
	if hasTex then
		mp.Color = Color3.fromRGB(255, 255, 255)
		mp.Material = Enum.Material.SmoothPlastic
		return nil, nil
	end
	if string.find(mp.Name, "_Gifts", 1, true) then
		mp.Color = Color3.fromRGB(168, 28, 38)
		mp.Material = Enum.Material.SmoothPlastic
	elseif string.find(mp.Name, "_Fur", 1, true) then
		mp.Color = Color3.fromRGB(132, 76, 42)
		mp.Material = Enum.Material.Fabric
	end
	return nil, nil
end

return SkinDesignSystem
