-- Registry of all 30 Boom Squad Stylized Default 3D Blender Weapon Models uploaded to Roblox Open Cloud
-- Semantic part names inside each Model: <Weapon>_Primary, _Secondary, _Accent, _Metal, _Steel, _Grip, _Lens, _Glow, _Tritium, _Warhead, _Fuse, _Bore, _Wood, _Eyes
local WeaponMeshData = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Owner Group: Boom Squad Studio (groupId: 652250053) — shared permanently across all team developers!
-- All 30 Approved Asset IDs (uploaded 2026-12-27 from assets/models/default/*.glb)
WeaponMeshData.GROUP_ID = 652250053
WeaponMeshData.ASSET_IDS = {
	-- F1 เครื่องยิง
	Bazooka      = 111202404677827,
	HomingRocket = 127752765247262,
	TwinRocket   = 114907317041573,
	DrillShell   = 117187268193853,
	SkyShell     = 107247988956776,
	-- F2 ระเบิดขว้าง
	Grenade      = 135898086516813,
	ClusterBomb  = 109531903692494,
	RubberBomb   = 70937667935969,
	StickyBomb   = 86222486715085,
	MagnetBomb   = 130106212804455,
	-- F3 ประชิด
	Bat          = 135684562744244,
	RocketFist   = 129089577097474,
	Shovel       = 84567681351500,
	HammerSlam   = 123513654903176,
	WindFan      = 98495377247149,
	-- F4 ป่วนฮา
	TurboChicken = 82945037563120,
	RubberDuck   = 70966582862565,
	LandMine     = 120147835338629,
	PartyBalloon = 117547087352726,
	BouncyPig    = 136950509698209,
	-- F5 อัลติ
	AirDrop      = 128230609601878,
	FireRain     = 116941608059325,
	MeteorRain   = 118446634190222,
	IceStorm     = 78586753921897,
	ThunderBolt  = 119836039028909,
	-- F6 อุปกรณ์
	Grapple      = 96023015157200,
	JetBooster   = 136966478466386,
	WarpPad      = 89327217528938,
	MedCrate     = 135569900623057,
	SkipTurn     = 73959565686477,
}

-- All 35 Approved Environment, Projectile, Gravestone, Finisher, Ult & Reticle Models (Group 652250053)
WeaponMeshData.PROP_ASSET_IDS = {
	-- Map & Environment
	Env_Cloud          = 120105930134434,
	Env_PineTree       = 121593698077200,
	Env_Boulder        = 100239050893238,
	Env_Flowers        = 104743620823380,
	Env_DangerSign     = 83980540571210,
	Env_FarIsland      = 88104832474518,
	-- Vehicles, Ult FX & Reticle
	Prop_BomberPlane   = 112183670218741,
	Prop_StormCloud    = 139448540117550,
	Ret_TargetBeacon   = 84244500646789,
	Ult_SkyRift        = 95451641988949,
	Ult_LightningBolt  = 114238575530827,
	Ult_BlizzardVortex = 132223848187899,
	-- Projectiles & Sub-Munitions
	Proj_BazookaRocket = 84376242013145,
	Proj_HomingRocket  = 79336493089242,
	Proj_Icicle        = 130191093487105,
	Proj_Meteor        = 118506036940009,
	Proj_AirBomb       = 129482055442708,
	Proj_Mortar        = 132155190965515,
	Proj_Bomblet       = 75037763299905,
	Proj_FirePool      = 76377209184436,
	-- 6 Gravestone Monuments
	Grave_Classic      = 80874797456578,
	Grave_Gold         = 124725992859869,
	Grave_Sakura       = 108667733668402,
	Grave_Toxic        = 104057487391289,
	Grave_Obsidian     = 117349214660265,
	Grave_Galaxy       = 112196488639583,
	-- 9 Finisher Hero Story Props
	Fin_UFO            = 88120088240751,
	Fin_Wolf           = 128447461209742,
	Fin_CartoonBomb    = 129944797568122,
	Fin_WingedBomb     = 122643053786029,
	Fin_Snowman        = 138783175736041,
	Fin_SakuraLantern  = 74562138069712,
	Fin_Volcano        = 114718841739713,
	Fin_BlackHole      = 76284914078998,
	Fin_AcidTank       = 118402248193891,
}

-- Models whose expressive front sits on Blender -Y (glTF -> Roblox +Z) and should NOT be rotated 180 deg around Y
WeaponMeshData.NO_FLIP_Y = {
	Env_Flowers = true,
	Fin_Snowman = true,
	Fin_UFO     = true,
	Grave_Galaxy = true,
}

-- Shared base hardware defaults
local METAL = { rgb(52, 60, 74), Enum.Material.Metal }
local STEEL = { rgb(172, 184, 200), Enum.Material.Metal }
local GRIP  = { rgb(28, 32, 40), Enum.Material.SmoothPlastic }
local BORE  = { rgb(18, 20, 26), Enum.Material.SmoothPlastic }
local WOOD  = { rgb(168, 114, 62), Enum.Material.Wood }
local EYES  = { rgb(18, 20, 26), Enum.Material.SmoothPlastic }

-- Per-weapon Default Colors & Materials (bright daylight-friendly Boom Squad Stylized PBR!)
-- Each entry maps zone suffix ("Primary", "Secondary", "Accent", etc.) -> { Color3, Enum.Material, Transparency? }
WeaponMeshData.DEFAULT_PALETTE = {
	-- F1 เครื่องยิง
	Bazooka = {
		Primary = { rgb(78, 128, 56), Enum.Material.SmoothPlastic },
		Secondary = { rgb(52, 86, 40), Enum.Material.SmoothPlastic },
		Accent = { rgb(252, 198, 36), Enum.Material.SmoothPlastic },
		Metal = METAL, Steel = STEEL, Grip = GRIP, Bore = BORE,
		Lens = { rgb(56, 224, 255), Enum.Material.Neon },
		Tritium = { rgb(82, 255, 128), Enum.Material.Neon },
		Warhead = { rgb(232, 52, 42), Enum.Material.SmoothPlastic },
		Fuse = { rgb(246, 198, 58), Enum.Material.Metal },
	},
	HomingRocket = {
		Primary = { rgb(48, 112, 224), Enum.Material.SmoothPlastic },
		Secondary = { rgb(32, 68, 152), Enum.Material.SmoothPlastic },
		Accent = { rgb(240, 246, 255), Enum.Material.SmoothPlastic },
		Metal = METAL, Steel = STEEL, Grip = GRIP, Bore = BORE,
		Lens = { rgb(68, 236, 255), Enum.Material.Neon },
	},
	TwinRocket = {
		Primary = { rgb(232, 118, 38), Enum.Material.SmoothPlastic },
		Secondary = { rgb(156, 68, 22), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 214, 48), Enum.Material.SmoothPlastic },
		Metal = METAL, Steel = STEEL, Grip = GRIP, Bore = BORE,
		Glow = { rgb(255, 228, 68), Enum.Material.Neon },
	},
	DrillShell = {
		Primary = { rgb(248, 190, 38), Enum.Material.SmoothPlastic },
		Secondary = { rgb(42, 46, 54), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 232, 82), Enum.Material.Metal },
		Metal = METAL, Steel = STEEL, Grip = GRIP,
		Glow = { rgb(255, 228, 72), Enum.Material.Neon },
	},
	SkyShell = {
		Primary = { rgb(112, 68, 198), Enum.Material.SmoothPlastic },
		Secondary = { rgb(72, 42, 134), Enum.Material.SmoothPlastic },
		Accent = { rgb(198, 128, 255), Enum.Material.Neon },
		Metal = METAL, Steel = STEEL, Grip = GRIP, Bore = BORE,
		Glow = { rgb(255, 216, 68), Enum.Material.Neon },
	},
	-- F2 ระเบิดขว้าง
	Grenade = {
		Primary = { rgb(78, 132, 58), Enum.Material.SmoothPlastic },
		Accent = { rgb(252, 200, 36), Enum.Material.SmoothPlastic },
		Metal = METAL, Steel = STEEL,
		Glow = { rgb(248, 62, 52), Enum.Material.Neon },
	},
	ClusterBomb = {
		Primary = { rgb(244, 82, 44), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 216, 48), Enum.Material.SmoothPlastic },
		Metal = METAL, Steel = STEEL,
		Glow = { rgb(255, 236, 82), Enum.Material.Neon },
	},
	RubberBomb = {
		Primary = { rgb(255, 76, 154), Enum.Material.SmoothPlastic },
		Secondary = { rgb(248, 246, 255), Enum.Material.SmoothPlastic },
		Accent = { rgb(78, 252, 208), Enum.Material.Neon },
		Metal = METAL,
		Glow = { rgb(255, 226, 56), Enum.Material.Neon },
	},
	StickyBomb = {
		Primary = { rgb(128, 246, 52), Enum.Material.Neon },
		Accent = { rgb(255, 62, 52), Enum.Material.Neon },
		Metal = METAL, Steel = STEEL,
	},
	MagnetBomb = {
		Primary = { rgb(236, 54, 54), Enum.Material.Metal },
		Secondary = { rgb(52, 128, 248), Enum.Material.Metal },
		Accent = { rgb(118, 242, 255), Enum.Material.Neon },
		Metal = METAL, Steel = STEEL,
	},
	-- F3 ประชิด
	Bat = {
		Primary = { rgb(224, 166, 82), Enum.Material.Wood },
		Accent = { rgb(236, 58, 48), Enum.Material.SmoothPlastic },
		Grip = { rgb(46, 36, 30), Enum.Material.SmoothPlastic },
		Steel = STEEL,
	},
	RocketFist = {
		Primary = { rgb(242, 58, 48), Enum.Material.SmoothPlastic },
		Secondary = { rgb(246, 248, 255), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 192, 44), Enum.Material.Neon },
		Metal = METAL, Steel = STEEL,
	},
	Shovel = {
		Primary = { rgb(172, 192, 216), Enum.Material.Metal },
		Accent = { rgb(228, 72, 56), Enum.Material.SmoothPlastic },
		Wood = WOOD, Metal = METAL, Steel = STEEL,
	},
	HammerSlam = {
		Primary = { rgb(78, 92, 116), Enum.Material.Metal },
		Accent = { rgb(255, 148, 42), Enum.Material.Neon },
		Wood = WOOD, Metal = METAL, Grip = GRIP, Steel = STEEL,
	},
	WindFan = {
		Primary = { rgb(62, 188, 248), Enum.Material.Metal },
		Secondary = { rgb(244, 250, 255), Enum.Material.SmoothPlastic },
		Accent = { rgb(148, 246, 255), Enum.Material.Neon },
		Metal = METAL, Grip = GRIP,
	},
	-- F4 ป่วนฮา
	TurboChicken = {
		Primary = { rgb(252, 248, 236), Enum.Material.SmoothPlastic },
		Secondary = { rgb(240, 56, 46), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 188, 42), Enum.Material.SmoothPlastic },
		Metal = METAL, Eyes = EYES,
		Glow = { rgb(255, 218, 52), Enum.Material.Neon },
	},
	RubberDuck = {
		Primary = { rgb(255, 222, 46), Enum.Material.SmoothPlastic },
		Secondary = { rgb(255, 118, 32), Enum.Material.SmoothPlastic },
		Accent = { rgb(244, 56, 46), Enum.Material.Neon },
		Metal = METAL, Eyes = EYES,
	},
	LandMine = {
		Primary = { rgb(64, 72, 86), Enum.Material.Metal },
		Secondary = { rgb(252, 198, 36), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 48, 42), Enum.Material.Neon },
		Steel = STEEL,
	},
	PartyBalloon = {
		Primary = { rgb(255, 86, 188), Enum.Material.SmoothPlastic },
		Secondary = { rgb(246, 250, 255), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 228, 56), Enum.Material.Neon },
		Metal = METAL,
	},
	BouncyPig = {
		Primary = { rgb(255, 152, 190), Enum.Material.SmoothPlastic },
		Secondary = { rgb(242, 98, 148), Enum.Material.SmoothPlastic },
		Accent = { rgb(248, 56, 52), Enum.Material.Neon },
		Metal = METAL, Eyes = EYES,
	},
	-- F5 อัลติ
	AirDrop = {
		Primary = { rgb(238, 62, 52), Enum.Material.SmoothPlastic },
		Secondary = { rgb(246, 248, 255), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 210, 48), Enum.Material.SmoothPlastic },
		Metal = METAL,
		Lens = { rgb(86, 222, 255), Enum.Material.Neon },
		Glow = { rgb(255, 124, 38), Enum.Material.Neon },
	},
	FireRain = {
		Primary = { rgb(228, 86, 28), Enum.Material.Glass, 0.25 },
		Secondary = { rgb(228, 188, 134), Enum.Material.Fabric },
		Accent = { rgb(255, 118, 28), Enum.Material.Neon },
		Glow = { rgb(255, 232, 78), Enum.Material.Neon },
	},
	MeteorRain = {
		Primary = { rgb(82, 56, 48), Enum.Material.Slate },
		Accent = { rgb(255, 102, 28), Enum.Material.Neon },
		Glow = { rgb(255, 228, 72), Enum.Material.Neon },
	},
	IceStorm = {
		Primary = { rgb(178, 230, 255), Enum.Material.SmoothPlastic },
		Secondary = { rgb(98, 206, 255), Enum.Material.Ice },
		Glow = { rgb(218, 250, 255), Enum.Material.Neon },
	},
	ThunderBolt = {
		Primary = { rgb(66, 74, 98), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 234, 52), Enum.Material.Neon },
		Glow = { rgb(255, 252, 168), Enum.Material.Neon },
	},
	-- F6 อุปกรณ์
	Grapple = {
		Primary = { rgb(62, 88, 114), Enum.Material.Metal },
		Secondary = { rgb(228, 188, 98), Enum.Material.Fabric },
		Accent = { rgb(68, 242, 198), Enum.Material.Neon },
		Metal = METAL, Steel = STEEL, Grip = GRIP,
	},
	JetBooster = {
		Primary = { rgb(226, 236, 248), Enum.Material.Metal },
		Secondary = { rgb(240, 62, 52), Enum.Material.SmoothPlastic },
		Accent = { rgb(56, 188, 255), Enum.Material.Neon },
		Metal = METAL, Steel = STEEL,
	},
	WarpPad = {
		Primary = { rgb(62, 52, 108), Enum.Material.Metal },
		Secondary = { rgb(168, 112, 255), Enum.Material.SmoothPlastic },
		Accent = { rgb(86, 236, 255), Enum.Material.Neon },
		Steel = STEEL,
	},
	MedCrate = {
		Primary = { rgb(246, 250, 252), Enum.Material.SmoothPlastic },
		Secondary = { rgb(58, 218, 128), Enum.Material.SmoothPlastic },
		Accent = { rgb(242, 58, 52), Enum.Material.SmoothPlastic },
		Metal = METAL, Steel = STEEL,
	},
	SkipTurn = {
		Primary = { rgb(246, 250, 255), Enum.Material.Fabric },
		Accent = { rgb(52, 158, 255), Enum.Material.Neon },
		Steel = STEEL,
	},
	-- ==========================================================
	-- Map, Clouds, Far Islands, Bomber, Reticle & Ult VFX
	-- ==========================================================
	Env_Cloud = {
		Primary = { rgb(252, 253, 255), Enum.Material.SmoothPlastic },
		Secondary = { rgb(212, 232, 250), Enum.Material.SmoothPlastic },
	},
	Env_PineTree = {
		Primary = { rgb(36, 134, 46), Enum.Material.SmoothPlastic },
		Secondary = { rgb(66, 182, 62), Enum.Material.SmoothPlastic },
		Wood = { rgb(118, 74, 40), Enum.Material.Wood },
		Accent = { rgb(88, 56, 30), Enum.Material.Wood },
	},
	Env_Boulder = {
		Primary = { rgb(124, 130, 140), Enum.Material.Rock },
		Secondary = { rgb(98, 104, 114), Enum.Material.Rock },
		Accent = { rgb(84, 178, 66), Enum.Material.Grass },
	},
	Env_Flowers = {
		Primary = { rgb(255, 104, 144), Enum.Material.SmoothPlastic },
		Secondary = { rgb(255, 224, 62), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 152, 34), Enum.Material.SmoothPlastic },
		Wood = { rgb(48, 158, 56), Enum.Material.SmoothPlastic },
	},
	Env_DangerSign = {
		Primary = { rgb(196, 138, 74), Enum.Material.Wood },
		Wood = { rgb(118, 74, 38), Enum.Material.Wood },
		Accent = { rgb(242, 52, 44), Enum.Material.Neon },
		Metal = METAL,
	},
	Env_FarIsland = {
		Primary = { rgb(104, 152, 194), Enum.Material.Fabric },
		Secondary = { rgb(102, 182, 146), Enum.Material.Fabric },
		Accent = { rgb(74, 154, 122), Enum.Material.Fabric },
	},
	Prop_BomberPlane = {
		Primary = { rgb(232, 58, 48), Enum.Material.SmoothPlastic },
		Secondary = { rgb(246, 248, 255), Enum.Material.SmoothPlastic },
		Accent = { rgb(252, 208, 48), Enum.Material.SmoothPlastic },
		Metal = METAL,
		Lens = { rgb(96, 212, 255), Enum.Material.Glass, 0.25 },
		Glow = { rgb(255, 76, 48), Enum.Material.Neon },
	},
	Prop_StormCloud = {
		Primary = { rgb(52, 62, 88), Enum.Material.SmoothPlastic },
		Secondary = { rgb(86, 108, 148), Enum.Material.SmoothPlastic },
		Glow = { rgb(255, 232, 92), Enum.Material.Neon },
	},
	Ret_TargetBeacon = {
		Primary = { rgb(255, 118, 42), Enum.Material.Neon },
		Accent = { rgb(255, 236, 108), Enum.Material.Neon },
		Metal = { rgb(22, 26, 36), Enum.Material.SmoothPlastic },
	},
	Ult_SkyRift = {
		Primary = { rgb(255, 108, 32), Enum.Material.Neon },
		Secondary = { rgb(56, 30, 30), Enum.Material.Slate },
		Glow = { rgb(255, 242, 148), Enum.Material.Neon },
	},
	Ult_LightningBolt = {
		Primary = { rgb(255, 218, 52), Enum.Material.Neon },
		Glow = { rgb(255, 252, 208), Enum.Material.Neon },
	},
	Ult_BlizzardVortex = {
		Primary = { rgb(172, 234, 255), Enum.Material.Neon, 0.22 },
		Accent = { rgb(242, 250, 255), Enum.Material.Neon, 0.10 },
	},
	-- ==========================================================
	-- Projectiles & Sub-Munitions
	-- ==========================================================
	Proj_BazookaRocket = {
		Primary = { rgb(244, 246, 250), Enum.Material.SmoothPlastic },
		Accent = { rgb(232, 52, 42), Enum.Material.SmoothPlastic },
		Metal = METAL,
		Glow = { rgb(255, 188, 48), Enum.Material.Neon },
	},
	Proj_HomingRocket = {
		Primary = { rgb(42, 118, 238), Enum.Material.SmoothPlastic },
		Secondary = { rgb(242, 248, 255), Enum.Material.SmoothPlastic },
		Lens = { rgb(78, 242, 255), Enum.Material.Neon },
		Metal = METAL,
	},
	Proj_Icicle = {
		Primary = { rgb(156, 228, 255), Enum.Material.Ice, 0.12 },
		Accent = { rgb(236, 250, 255), Enum.Material.Ice, 0.04 },
	},
	Proj_Meteor = {
		Primary = { rgb(64, 48, 44), Enum.Material.Slate },
		Glow = { rgb(255, 108, 28), Enum.Material.Neon },
		Accent = { rgb(255, 228, 86), Enum.Material.Neon },
	},
	Proj_AirBomb = {
		Metal = { rgb(50, 56, 66), Enum.Material.Metal },
		Primary = { rgb(236, 56, 46), Enum.Material.SmoothPlastic },
		Accent = { rgb(252, 208, 52), Enum.Material.SmoothPlastic },
	},
	Proj_Mortar = {
		Primary = { rgb(112, 72, 198), Enum.Material.Metal },
		Accent = { rgb(255, 214, 62), Enum.Material.SmoothPlastic },
		Metal = { rgb(48, 42, 68), Enum.Material.Metal },
	},
	Proj_Bomblet = {
		Metal = { rgb(68, 76, 86), Enum.Material.Metal },
		Accent = { rgb(255, 148, 42), Enum.Material.SmoothPlastic },
		Glow = { rgb(255, 62, 48), Enum.Material.Neon },
	},
	Proj_FirePool = {
		Primary = { rgb(56, 34, 28), Enum.Material.Slate },
		Glow = { rgb(255, 118, 28), Enum.Material.Neon },
	},
	-- ==========================================================
	-- 6 Gravestone Monuments
	-- ==========================================================
	Grave_Classic = {
		Primary = { rgb(148, 154, 166), Enum.Material.Slate },
		Secondary = { rgb(98, 104, 116), Enum.Material.Slate },
		Accent = { rgb(242, 246, 252), Enum.Material.SmoothPlastic },
		Wood = { rgb(68, 188, 72), Enum.Material.SmoothPlastic },
		Glow = { rgb(255, 216, 68), Enum.Material.SmoothPlastic },
	},
	Grave_Gold = {
		Primary = { rgb(255, 212, 48), Enum.Material.Metal },
		Secondary = { rgb(36, 38, 48), Enum.Material.Slate },
		Glow = { rgb(255, 238, 128), Enum.Material.Neon },
		Accent = { rgb(255, 62, 58), Enum.Material.Neon },
	},
	Grave_Sakura = {
		Primary = { rgb(242, 72, 122), Enum.Material.SmoothPlastic },
		Secondary = { rgb(42, 34, 46), Enum.Material.SmoothPlastic },
		Accent = { rgb(255, 178, 214), Enum.Material.SmoothPlastic },
		Metal = { rgb(156, 150, 160), Enum.Material.Slate },
		Glow = { rgb(255, 142, 192), Enum.Material.Neon },
	},
	Grave_Toxic = {
		Primary = { rgb(244, 200, 42), Enum.Material.Metal },
		Metal = { rgb(34, 38, 36), Enum.Material.Metal },
		Glow = { rgb(132, 255, 62), Enum.Material.Neon },
	},
	Grave_Obsidian = {
		Primary = { rgb(28, 28, 42), Enum.Material.Slate },
		Secondary = { rgb(48, 48, 66), Enum.Material.Slate },
		Glow = { rgb(255, 56, 78), Enum.Material.Neon },
		Accent = { rgb(248, 248, 255), Enum.Material.SmoothPlastic },
	},
	Grave_Galaxy = {
		Primary = { rgb(156, 172, 202), Enum.Material.Metal },
		Secondary = { rgb(52, 60, 78), Enum.Material.Metal },
		Lens = { rgb(92, 242, 255), Enum.Material.Glass, 0.28 },
		Accent = { rgb(98, 242, 118), Enum.Material.SmoothPlastic },
		Glow = { rgb(88, 255, 204), Enum.Material.Neon },
	},
	-- ==========================================================
	-- 9 Finisher Story Hero Props
	-- ==========================================================
	Fin_UFO = {
		Primary = { rgb(158, 176, 206), Enum.Material.Metal },
		Secondary = { rgb(52, 60, 78), Enum.Material.Metal },
		Lens = { rgb(92, 242, 255), Enum.Material.Glass, 0.28 },
		Accent = { rgb(98, 242, 118), Enum.Material.SmoothPlastic },
		Glow = { rgb(88, 255, 204), Enum.Material.Neon },
	},
	Fin_Wolf = {
		Primary = { rgb(26, 24, 38), Enum.Material.Slate },
		Secondary = { rgb(46, 44, 62), Enum.Material.Slate },
		Glow = { rgb(255, 56, 76), Enum.Material.Neon },
		Accent = { rgb(248, 248, 255), Enum.Material.SmoothPlastic },
	},
	Fin_CartoonBomb = {
		Primary = { rgb(30, 34, 44), Enum.Material.Metal },
		Accent = { rgb(224, 192, 128), Enum.Material.SmoothPlastic },
		Metal = { rgb(96, 102, 118), Enum.Material.Metal },
		Glow = { rgb(255, 224, 72), Enum.Material.Neon },
	},
	Fin_WingedBomb = {
		Primary = { rgb(255, 212, 42), Enum.Material.Metal },
		Accent = { rgb(255, 228, 92), Enum.Material.Metal },
		Metal = { rgb(212, 162, 42), Enum.Material.Metal },
		Glow = { rgb(255, 72, 62), Enum.Material.Neon },
	},
	Fin_Snowman = {
		Primary = { rgb(244, 250, 255), Enum.Material.SmoothPlastic },
		Accent = { rgb(238, 56, 52), Enum.Material.SmoothPlastic },
		Secondary = { rgb(30, 34, 44), Enum.Material.SmoothPlastic },
		Glow = { rgb(255, 132, 32), Enum.Material.SmoothPlastic },
		Wood = { rgb(118, 74, 40), Enum.Material.Wood },
	},
	Fin_SakuraLantern = {
		Glow = { rgb(255, 148, 188), Enum.Material.Neon },
		Secondary = { rgb(42, 32, 42), Enum.Material.Metal },
		Accent = { rgb(255, 214, 72), Enum.Material.Neon },
	},
	Fin_Volcano = {
		Primary = { rgb(62, 42, 38), Enum.Material.Slate },
		Glow = { rgb(255, 92, 28), Enum.Material.Neon },
		Accent = { rgb(255, 228, 86), Enum.Material.Neon },
	},
	Fin_BlackHole = {
		Secondary = { rgb(8, 6, 18), Enum.Material.SmoothPlastic },
		Primary = { rgb(168, 86, 255), Enum.Material.Neon },
		Glow = { rgb(98, 242, 255), Enum.Material.Neon },
	},
	Fin_AcidTank = {
		Lens = { rgb(172, 255, 206), Enum.Material.Glass, 0.52 },
		Metal = { rgb(52, 62, 56), Enum.Material.Metal },
		Glow = { rgb(132, 255, 62), Enum.Material.Neon },
	},
}

-- Per-weapon offset to match existing BoomWeapon grip/shoulder pivot in game!
-- Every Blender GLB imports with +X negated -> rotated 180 deg around Y fixes muzzle to +X.
WeaponMeshData.PIVOT_OFFSET = {
	Bazooka      = CFrame.new(1.15, 0.0, 0.0),
	HomingRocket = CFrame.new(1.15, 0.05, 0.0),
	TwinRocket   = CFrame.new(1.05, 0.0, 0.0),
	DrillShell   = CFrame.new(1.10, 0.0, 0.0),
	SkyShell     = CFrame.new(1.05, 0.0, 0.0),
	Bat          = CFrame.new(2.35, 0.0, 0.0),
	RocketFist   = CFrame.new(1.45, 0.0, 0.0),
	Shovel       = CFrame.new(2.65, 0.0, 0.0),
	HammerSlam   = CFrame.new(2.05, 0.0, 0.0),
	WindFan      = CFrame.new(1.15, 0.0, 0.0),
	Grapple      = CFrame.new(1.25, 0.0, 0.0),
	JetBooster   = CFrame.new(-0.25, 0.05, 0.0),
	WarpPad      = CFrame.new(0.25, 0.15, 0.0),
	PartyBalloon = CFrame.new(0.0, 0.65, 0.0),
	SkipTurn     = CFrame.new(0.35, 0.45, 0.0),
}

-- Apply default palette (and optional skin override!) to any cloned weapon MeshPart model
function WeaponMeshData.applyPaletteAndSkin(model: Model, wName: string, skinDef: any?, applyTint: boolean, primaryCol: Color3?, accentCol: Color3?, primaryMat: Enum.Material?, accentMat: Enum.Material?, trimCol: Color3?)
	local pal = WeaponMeshData.DEFAULT_PALETTE[wName] or {}
	local isNeonSkin = applyTint and skinDef and skinDef.Material == "Neon"
	local isMetalSkin = applyTint and skinDef and skinDef.Material == "Metal"

	for _, desc in model:GetDescendants() do
		if not desc:IsA("MeshPart") then continue end
		local zone = string.match(desc.Name, "_([^_]+)$")
		local base = zone and pal[zone] or nil
		if base then
			desc.Color = base[1]
			desc.Material = base[2]
			if base[3] then
				desc.Transparency = base[3]
			end
		end

		if applyTint then
			if zone == "Primary" and primaryCol then
				desc.Color = primaryCol
				desc.Material = primaryMat or Enum.Material.SmoothPlastic
			elseif zone == "Secondary" and primaryCol then
				desc.Color = primaryCol:Lerp(Color3.new(0, 0, 0), 0.28)
				desc.Material = primaryMat or Enum.Material.SmoothPlastic
			elseif (zone == "Accent" or zone == "Warhead" or zone == "Fuse") and accentCol then
				desc.Color = accentCol
				desc.Material = accentMat or (if isNeonSkin then Enum.Material.Neon else Enum.Material.SmoothPlastic)
			elseif (zone == "Lens" or zone == "Glow" or zone == "Tritium") and accentCol then
				desc.Color = accentCol
				desc.Material = Enum.Material.Neon
			elseif zone == "Metal" and trimCol then
				desc.Color = trimCol
				desc.Material = if isMetalSkin then Enum.Material.Metal else Enum.Material.Metal
			elseif zone == "Steel" and trimCol and isMetalSkin then
				desc.Color = trimCol:Lerp(Color3.new(1, 1, 1), 0.25)
				desc.Material = Enum.Material.Metal
			end
		end
	end
end

-- Clone any preloaded Blender asset from ReplicatedStorage.WeaponMeshes!
-- Returns (Model?, BasePart? primaryPivot) or nil if not preloaded yet.
function WeaponMeshData.cloneAsset(name: string, parent: Instance?, scale: number?, anchored: boolean?, canCollide: boolean?): (Model?, Part?)
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("WeaponMeshes")
	local tmpl = folder and folder:FindFirstChild(name)
	if not tmpl or not tmpl:IsA("Model") then
		return nil, nil
	end
	local clone = tmpl:Clone()
	clone.Name = name
	local pivot = clone:FindFirstChild("MeshPivot") :: Part?
	if not pivot then
		clone:Destroy()
		return nil, nil
	end
	local isAnchored = if anchored == nil then true else anchored
	pivot.Anchored = isAnchored
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	for _, d in clone:GetChildren() do
		if d:IsA("MeshPart") then
			d.Anchored = isAnchored
			d.CanCollide = canCollide or false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			if not isAnchored then
				local w = Instance.new("WeldConstraint")
				w.Part0 = pivot
				w.Part1 = d
				w.Parent = d
			end
		end
	end
	if scale and math.abs(scale - 1) > 0.01 then
		clone:ScaleTo(scale)
	end
	if parent then
		clone.Parent = parent
	end
	return clone, pivot
end

-- Attach preloaded Blender MeshParts directly around an existing `pivot` BasePart (used by WeaponModels, WeaponService, Gravestones)
function WeaponMeshData.attachToPivot(targetModel: Model, pivot: BasePart, assetName: string, scale: number?, anchorForPreview: boolean?, castShadow: boolean?): boolean
	local folder = game:GetService("ReplicatedStorage"):FindFirstChild("WeaponMeshes")
	local tmpl = folder and folder:FindFirstChild(assetName)
	if not tmpl or not tmpl:IsA("Model") then
		return false
	end
	local sc = scale or 1.0
	local count = 0
	for _, desc in tmpl:GetChildren() do
		if desc:IsA("MeshPart") then
			local mp = desc:Clone()
			mp.CanCollide = false
			mp.CanQuery = false
			mp.CanTouch = false
			mp.Massless = true
			mp.CastShadow = if castShadow == nil then true else castShadow
			mp.Anchored = anchorForPreview and true or false
			if math.abs(sc - 1) > 0.01 then
				mp.Size = desc.Size * sc
				mp.CFrame = pivot.CFrame * CFrame.new(desc.CFrame.Position * sc) * (desc.CFrame - desc.CFrame.Position)
			else
				mp.CFrame = pivot.CFrame * desc.CFrame
			end
			mp.Parent = targetModel
			if not anchorForPreview then
				local w = Instance.new("WeldConstraint")
				w.Part0 = pivot
				w.Part1 = mp
				w.Parent = mp
			end
			count += 1
		end
	end
	return count > 0
end

return WeaponMeshData
