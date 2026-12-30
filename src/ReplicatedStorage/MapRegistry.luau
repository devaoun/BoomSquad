-- Single source of truth for Boom Squad maps.
-- Currently holds 6 Style Showcase Maps (Practice Room ONLY — not used in competitive matches).
-- Real Match Maps (~300 studs, distinct worm-scale layouts) are added one by one.

local Config = require(script.Parent:WaitForChild("Config"))

export type SurfaceOverride = {
	Material: Enum.Material,
	PartColor: Color3,
	UseMossyTexture: boolean?,
	TileU: number?,
	TileV: number?,
}

export type IsletSpec = {
	name: string,
	x: number,
	y: number,
	rx: number,
	ry: number,
	topSurface: string?,
	bodySurface: string?,
}

export type TunnelSpec = {
	x: number,
	y: number,
	r: number,
}

export type BotSpawnSpec = {
	name: string,
	x: number,
	startY: number?,
	color: Color3,
}

export type PropPlacement = {
	kind: string,
	x: number,
	startY: number?,
	scale: number?,
	variant: number?,
	foreground: boolean?,
}

export type WaterZoneSpec = {
	x0: number,
	x1: number,
	topY: number,
	bottomY: number,
}

export type MapDef = {
	id: string,
	order: number,
	name: string,
	shortName: string,
	themeTag: string,
	desc: string,
	accent: Color3,
	swatchTop: Color3,
	swatchBody: Color3,
	swatchBg: Color3,
	waterColor: Color3,
	waterTransparency: number,
	waterReflectance: number,
	foamColor: Color3,
	foamTransparency: number,
	underwaterColor: Color3,
	surfaces: {
		Turf: SurfaceOverride?,
		Soil: SurfaceOverride?,
		Rock: SurfaceOverride?,
	}?,
	useMossyDefault: boolean?,
	lighting: any,
	topY: (x: number) -> number,
	bottomY: (x: number) -> number,
	islets: { IsletSpec },
	tunnels: { TunnelSpec },
	playerSpawnXs: { number },
	playerSpawnYs: { number }?,
	mineXs: { number },
	mineStarts: { number }?,
	botSpawns: { BotSpawnSpec },
	props: { PropPlacement },
	detailStyle: string,
	backdropStyle: string,
	isStyleShowcase: boolean?,
	hasWater: boolean?,
	enclosedSides: boolean?,
	previewFocusY: number?,
	waterZones: { WaterZoneSpec }?,
	arenaHalfWidth: number?,
	spawnProfiles: { [string]: { xs: { number }, ys: { number }? } }?,
}

local MapRegistry = {}

MapRegistry.DEFAULT_MAP_ID = "match_ant_farm_terrarium"

local function makeLighting(opts: {
	clock: number,
	brightness: number,
	softness: number,
	ambient: Color3,
	outdoor: Color3,
	atmoColor: Color3,
	atmoDecay: Color3,
	density: number,
	offset: number,
	haze: number,
	tint: Color3,
	contrast: number,
	sat: number,
})
	return {
		ClockTime = opts.clock,
		GeographicLatitude = 22,
		Brightness = opts.brightness,
		ShadowSoftness = opts.softness,
		Ambient = opts.ambient,
		OutdoorAmbient = opts.outdoor,
		ColorShiftTop = Color3.new(0, 0, 0),
		ColorShiftBottom = Color3.new(0, 0, 0),
		Atmosphere = {
			Color = opts.atmoColor,
			Decay = opts.atmoDecay,
			Density = opts.density,
			Offset = opts.offset,
			Glare = 0.03,
			Haze = opts.haze,
		},
		ColorGrade = {
			TintColor = opts.tint,
			Brightness = 0.02,
			Contrast = opts.contrast,
			Saturation = opts.sat,
		},
		Bloom = {
			Intensity = 0.10,
			Size = 14,
			Threshold = 1.85,
		},
	}
end

local botColors = {
	Color3.fromRGB(238, 86, 72),
	Color3.fromRGB(246, 152, 56),
	Color3.fromRGB(68, 174, 248),
	Color3.fromRGB(58, 206, 138),
	Color3.fromRGB(168, 108, 246),
}

local function makeBots(names: { string }, xs: { number }, startYs: { number }): { BotSpawnSpec }
	local list = {}
	for i = 1, #xs do
		table.insert(list, {
			name = names[i] or ("บอทเป้าซ้อม #" .. i),
			x = xs[i],
			startY = startYs[i] or 36,
			color = botColors[((i - 1) % #botColors) + 1],
		})
	end
	return list
end

local function flatTop(_x: number): number
	return 4
end

local function flatBottom(_x: number): number
	return -22
end

local MAPS: { MapDef } = {
	-- ==========================================================
	-- REAL MATCH MAPS (~400 studs wide, unique worm-scale layouts!)
	-- ==========================================================

	-- M1. Butcher Block Feast (Concept A · Realistic PBR · 300 studs · Solid-Floor · No Water)
	{
		id = "match_kitchen_feast",
		order = 1,
		name = "โต๊ะครัวเศษอาหาร (Butcher Block Feast)",
		shortName = "โต๊ะครัวเศษอาหาร",
		themeTag = "Match · 300s",
		desc = "เขียงไม้ทึบ 300 studs (ไม่มีน้ำ) · เขียงลาด/มะเขือเทศ/ซุ้มหัวหอม ซ้าย · ขวดเกลือพริกไทย กลาง · บาแกตต์กลวง/อะโวคาโด/กระเทียม ขวา (ขุดทะลุตกเหวใต้โต๊ะ)",
		isStyleShowcase = false,
		hasWater = false,
		arenaHalfWidth = 150,
		accent = Color3.fromRGB(214, 128, 56),
		swatchTop = Color3.fromRGB(204, 158, 104),
		swatchBody = Color3.fromRGB(142, 96, 56),
		swatchBg = Color3.fromRGB(224, 218, 206),
		waterColor = Color3.fromRGB(48, 26, 18),
		waterTransparency = 0.08,
		waterReflectance = 0.52,
		foamColor = Color3.fromRGB(134, 88, 52),
		foamTransparency = 0.28,
		underwaterColor = Color3.fromRGB(28, 14, 10),
		lighting = makeLighting({
			clock = 10.6, brightness = 2.65, softness = 0.30,
			ambient = Color3.fromRGB(134, 126, 118), outdoor = Color3.fromRGB(188, 178, 166),
			atmoColor = Color3.fromRGB(238, 232, 220), atmoDecay = Color3.fromRGB(206, 194, 176),
			density = 0.14, offset = 0.18, haze = 0.24,
			tint = Color3.fromRGB(255, 249, 238), contrast = 0.10, sat = 0.10,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -141, 143, -80, 64, -38, 108, -112, 28 },
		playerSpawnYs = { 34, 32, 32, 34, 32, 28, 28, 28 },
		spawnProfiles = {
			team_1v1 = { xs = { -80, 64 }, ys = { 32, 34 } },
			team_2v2 = { xs = { -80, -38, 64, 108 }, ys = { 32, 32, 34, 28 } },
			team_4v4 = { xs = { -141, -112, -80, -38, 28, 64, 108, 143 }, ys = { 34, 28, 32, 32, 28, 34, 28, 32 } },
			solo_4 = { xs = { -141, -38, 64, 143 }, ys = { 34, 32, 34, 32 } },
			solo_8 = { xs = { -141, -112, -80, -38, 28, 64, 108, 143 }, ys = { 34, 28, 32, 32, 28, 34, 28, 32 } },
		},
		mineXs = { -114, -74, -22, 24, 68, 114 },
		mineStarts = { 30, 26, 18, 20, 26, 20 },
		botSpawns = makeBots(
			{ "บอทเขียงลาด #1", "บอทมะเขือเทศ #2", "บอทซุ้มหัวหอม #3", "บอทบาแกตต์ #4", "บอทอะโวคาโด #5" },
			{ -141, -80, -38, 64, 108 },
			{ 34, 32, 32, 34, 28 }
		),
		detailStyle = "crumbs",
		backdropStyle = "kitchen_feast",
	},

	-- M2. Mossy Stump & Rain Trench (Concept D · Voxel Cube Craft · 300 studs · Gap Arena · Localized Central Water Trenches)
	{
		id = "match_mossy_stump_trench",
		order = 2,
		name = "ตอไม้โพรงยักษ์ & ร่องน้ำหินมอส (Mossy Stump & Rain Trench)",
		shortName = "ตอไม้ร่องน้ำ",
		themeTag = "Match · 300s",
		desc = "สวนว็อกเซลหลังฝน 300 studs (มีน้ำเฉพาะร่องคู่ตรงกลาง) · เห็ดแดง/ซุ้มกระถางดินเผา ซ้าย · เสาหินมอสคั่นร่องน้ำกลาง · ป้อมตอไม้โอ๊กกลวง/หอยทากว็อกเซล ขวา",
		isStyleShowcase = false,
		hasWater = false,
		waterZones = {
			{ x0 = -34, x1 = -12, topY = 0.0, bottomY = -14.5 },
			{ x0 = 12, x1 = 34, topY = 0.0, bottomY = -14.5 },
		},
		arenaHalfWidth = 150,
		accent = Color3.fromRGB(96, 184, 68),
		swatchTop = Color3.fromRGB(96, 176, 64),
		swatchBody = Color3.fromRGB(138, 96, 58),
		swatchBg = Color3.fromRGB(186, 224, 248),
		waterColor = Color3.fromRGB(58, 152, 206),
		waterTransparency = 0.22,
		waterReflectance = 0.42,
		foamColor = Color3.fromRGB(228, 246, 255),
		foamTransparency = 0.18,
		underwaterColor = Color3.fromRGB(38, 108, 158),
		lighting = makeLighting({
			clock = 11.2, brightness = 2.60, softness = 0.22,
			ambient = Color3.fromRGB(128, 136, 138), outdoor = Color3.fromRGB(182, 192, 196),
			atmoColor = Color3.fromRGB(196, 228, 252), atmoDecay = Color3.fromRGB(148, 192, 232),
			density = 0.11, offset = 0.18, haze = 0.16,
			tint = Color3.fromRGB(254, 252, 248), contrast = 0.09, sat = 0.13,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -132, 136, -80, 84, -46, 46, -114, 0 },
		playerSpawnYs = { 46, 36, 36, 34, 14, 18, 22, 14 },
		spawnProfiles = {
			team_1v1 = { xs = { -80, 84 }, ys = { 36, 34 } },
			team_2v2 = { xs = { -80, -46, 46, 84 }, ys = { 36, 14, 18, 34 } },
			team_4v4 = { xs = { -132, -114, -80, -46, 0, 46, 84, 136 }, ys = { 46, 22, 36, 14, 14, 18, 34, 36 } },
			solo_4 = { xs = { -114, -46, 46, 118 }, ys = { 22, 14, 18, 24 } },
			solo_8 = { xs = { -132, -114, -80, -46, 0, 46, 84, 136 }, ys = { 46, 22, 36, 14, 14, 18, 34, 36 } },
		},
		mineXs = { -114, -52, -4, 42, 84, 118 },
		mineStarts = { 22, 16, 14, 16, 34, 22 },
		botSpawns = makeBots(
			{ "บอทเห็ดบล็อกแดง #1", "บอทซุ้มกระถาง #2", "บอทเสาหินมอส #3", "บอทตอไม้กลวง #4", "บอทหอยทากว็อกเซล #5" },
			{ -132, -80, 0, 84, 136 },
			{ 46, 36, 14, 34, 36 }
		),
		detailStyle = "voxel_garden",
		backdropStyle = "mossy_stump_voxel",
	},

	-- M3. Sweet Bakery & Chocolate Bar Bridge (Concept C · Candy & Bakery · 300 studs · Destructible Bridge + Localized Jam Basin)
	{
		id = "match_bakery_picnic",
		order = 3,
		name = "เบเกอรี่หวานฉ่ำ & สะพานช็อกโกแลต (Sweet Bakery & Jam Bridge)",
		shortName = "เบเกอรี่แยม",
		themeTag = "Match · 300s",
		desc = "ร้านเบเกอรี่พาสเทล 300 studs · เวเฟอร์โพรงลับ/คัพเค้กเชอร์รี/มาการอง ซ้าย · สะพานช็อกโกแลตบาร์ยิงพังได้ข้ามบ่อแยมเบอร์รี กลาง · เค้กช็อกโกแลต/โดนัทชมพูยิงลอดรูได้/เยลลี่ส้ม/มาร์ชเมลโลว์ ขวา",
		isStyleShowcase = false,
		hasWater = false,
		waterZones = {
			{ x0 = -34, x1 = 34, topY = -8.5, bottomY = -22.5 },
		},
		arenaHalfWidth = 150,
		accent = Color3.fromRGB(252, 122, 174),
		swatchTop = Color3.fromRGB(252, 166, 196),
		swatchBody = Color3.fromRGB(112, 66, 42),
		swatchBg = Color3.fromRGB(244, 232, 216),
		waterColor = Color3.fromRGB(204, 24, 96),
		waterTransparency = 0.24,
		waterReflectance = 0.44,
		foamColor = Color3.fromRGB(252, 134, 184),
		foamTransparency = 0.20,
		underwaterColor = Color3.fromRGB(128, 12, 58),
		lighting = makeLighting({
			clock = 10.8, brightness = 2.62, softness = 0.28,
			ambient = Color3.fromRGB(146, 136, 138), outdoor = Color3.fromRGB(198, 188, 190),
			atmoColor = Color3.fromRGB(246, 236, 240), atmoDecay = Color3.fromRGB(224, 202, 212),
			density = 0.11, offset = 0.18, haze = 0.18,
			tint = Color3.fromRGB(255, 250, 248), contrast = 0.09, sat = 0.14,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -136, 136, -75, 68, -46, 46, -104, 0 },
		playerSpawnYs = { 28, 36, 28, 44, 16, 14, 46, 16 },
		spawnProfiles = {
			team_1v1 = { xs = { -75, 68 }, ys = { 28, 44 } },
			team_2v2 = { xs = { -104, -46, 46, 102 }, ys = { 46, 16, 14, 24 } },
			team_4v4 = { xs = { -136, -104, -75, -46, 46, 68, 102, 136 }, ys = { 28, 46, 28, 16, 14, 44, 24, 36 } },
			solo_4 = { xs = { -136, -46, 46, 136 }, ys = { 28, 16, 14, 36 } },
			solo_8 = { xs = { -136, -104, -75, -46, 0, 46, 68, 136 }, ys = { 28, 46, 28, 16, 16, 14, 44, 36 } },
		},
		mineXs = { -126, -54, -12, 12, 50, 118 },
		mineStarts = { 26, 18, 14, 14, 16, 30 },
		botSpawns = makeBots(
			{ "บอทเวเฟอร์ซ้าย #1", "บอทยอดคัพเค้ก #2", "บอทสะพานช็อกโกแลต #3", "บอทยอดโดนัทชมพู #4", "บอทมาร์ชเมลโลว์ #5" },
			{ -136, -104, 0, 68, 136 },
			{ 28, 46, 16, 44, 36 }
		),
		detailStyle = "candy_sprinkles",
		backdropStyle = "bakery_picnic",
	},

	-- M4. Steampunk Brass Sink Drain & Copper U-Trap (Concept D · Steampunk Brass · 300 studs · Twin U-Trap Sump Channels)
	{
		id = "match_steampunk_sink",
		order = 4,
		name = "ปากท่อซิงค์ทองเหลือง & อุโมงค์ท่อใต้อ่าง (Brass Sink Drain & U-Trap)",
		shortName = "ซิงค์ท่อทองเหลือง",
		themeTag = "Match · 300s",
		desc = "ซิงค์ท่อสตีมพังก์ 300 studs · แท่นเหล็กหมุดย้ำ/อุโมงค์ท่อทองแดงสามทางเดินมุดทะลุได้/ทางลาดประแจ ซ้าย · บ่อดักน้ำ U-Trap คู่คั่นด้วยเสาวาล์วพวงมาลัยแดง กลาง · ทางลาดท่อ/ซุ้มโค้งทองแดง/ป้อมหม้อต้มเกจวัดแรงดัน ขวา",
		isStyleShowcase = false,
		hasWater = false,
		waterZones = {
			{ x0 = -33, x1 = -9, topY = -2.5, bottomY = -15.5 },
			{ x0 = 9, x1 = 33, topY = -2.5, bottomY = -15.5 },
		},
		arenaHalfWidth = 150,
		accent = Color3.fromRGB(214, 166, 76),
		swatchTop = Color3.fromRGB(204, 120, 74),
		swatchBody = Color3.fromRGB(58, 66, 72),
		swatchBg = Color3.fromRGB(168, 124, 92),
		waterColor = Color3.fromRGB(54, 172, 166),
		waterTransparency = 0.22,
		waterReflectance = 0.44,
		foamColor = Color3.fromRGB(192, 246, 238),
		foamTransparency = 0.20,
		underwaterColor = Color3.fromRGB(28, 98, 96),
		lighting = makeLighting({
			clock = 15.2, brightness = 2.55, softness = 0.28,
			ambient = Color3.fromRGB(138, 124, 108), outdoor = Color3.fromRGB(192, 174, 152),
			atmoColor = Color3.fromRGB(236, 218, 194), atmoDecay = Color3.fromRGB(196, 168, 138),
			density = 0.12, offset = 0.18, haze = 0.20,
			tint = Color3.fromRGB(255, 247, 234), contrast = 0.10, sat = 0.12,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -138, 136, -93, 93, -68, 68, -119, 121 },
		playerSpawnYs = { 36, 48, 40, 35, 16, 16, 16, 34 },
		spawnProfiles = {
			team_1v1 = { xs = { -93, 93 }, ys = { 40, 35 } },
			team_2v2 = { xs = { -93, -68, 68, 93 }, ys = { 40, 16, 16, 35 } },
			team_4v4 = { xs = { -138, -119, -93, -68, 68, 93, 121, 136 }, ys = { 36, 16, 40, 16, 16, 35, 34, 48 } },
			solo_4 = { xs = { -138, -68, 93, 136 }, ys = { 36, 16, 35, 48 } },
			solo_8 = { xs = { -138, -93, -68, 0, 68, 93, 121, 136 }, ys = { 36, 40, 16, 28, 16, 35, 34, 48 } },
		},
		mineXs = { -119, -54, -2, 52, 93, 121 },
		mineStarts = { 16, 18, 26, 18, 34, 34 },
		botSpawns = makeBots(
			{ "บอทแท่นหมุดย้ำ #1", "บอทท่อทองแดงสามทาง #2", "บอทวาล์วพวงมาลัยแดง #3", "บอทซุ้มท่อโค้ง #4", "บอทหม้อต้มเกจแรงดัน #5" },
			{ -138, -93, 0, 93, 136 },
			{ 36, 40, 28, 35, 48 }
		),
		detailStyle = "steampunk_rivets",
		backdropStyle = "steampunk_sink",
	},

	-- M5. Twin High Lego Citadels & Deep Dig Canyon (Concept B2 · Lego Brick · 300 studs · Dig-Only Enclosed Vertical Arena!)
	{
		id = "match_lego_twin_citadels",
		order = 5,
		name = "หุบเขาสองปราสาทตัวต่อเลโก้ (Twin Brick Citadels & Dig Canyon)",
		shortName = "หุบเขาสองปราสาทเลโก้",
		themeTag = "Match · 300s · ขุดล้วน",
		desc = "ด่านภูเขาสูงปิดขอบซ้าย-ขวากันตก 100% (ไม่มีน้ำ ไม่มีเหวเปิด ต้องขุดพื้นทะลุเท่านั้นถึงตก!) · ขุนเขาปราสาทน้ำเงิน/ถ้ำหิน/สโลปแดง ซ้าย · ก้นหุบเขาพื้นบาง 3 ชั้น & บังเกอร์เฟือง กลาง · ขุนเขาปราสาทแดง/อุโมงค์ถังไม้/สโลปเหลือง ขวา",
		isStyleShowcase = false,
		hasWater = false,
		enclosedSides = true,
		previewFocusY = 22,
		arenaHalfWidth = 150,
		accent = Color3.fromRGB(246, 200, 32),
		swatchTop = Color3.fromRGB(48, 168, 68),
		swatchBody = Color3.fromRGB(146, 152, 160),
		swatchBg = Color3.fromRGB(218, 198, 170),
		waterColor = Color3.fromRGB(36, 30, 26),
		waterTransparency = 0.14,
		waterReflectance = 0.25,
		foamColor = Color3.fromRGB(146, 152, 160),
		foamTransparency = 0.25,
		underwaterColor = Color3.fromRGB(24, 18, 16),
		lighting = makeLighting({
			clock = 10.5, brightness = 2.62, softness = 0.26,
			ambient = Color3.fromRGB(138, 132, 124), outdoor = Color3.fromRGB(190, 184, 174),
			atmoColor = Color3.fromRGB(238, 228, 212), atmoDecay = Color3.fromRGB(206, 190, 168),
			density = 0.11, offset = 0.18, haze = 0.18,
			tint = Color3.fromRGB(255, 250, 242), contrast = 0.09, sat = 0.14,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -139, 139, -119, 119, -86, 86, -34, 34 },
		playerSpawnYs = { 82, 82, 70, 70, 44, 44, 22, 22 },
		spawnProfiles = {
			team_1v1 = { xs = { -119, 119 }, ys = { 70, 70 } },
			team_2v2 = { xs = { -139, -86, 86, 139 }, ys = { 82, 44, 44, 82 } },
			team_4v4 = { xs = { -139, -119, -86, -34, 34, 86, 119, 139 }, ys = { 82, 70, 44, 22, 22, 44, 70, 82 } },
			solo_4 = { xs = { -139, -34, 34, 139 }, ys = { 82, 22, 22, 82 } },
			solo_8 = { xs = { -139, -119, -86, -34, 0, 34, 86, 139 }, ys = { 82, 70, 44, 22, 30, 22, 44, 82 } },
		},
		mineXs = { -119, -77, -26, 26, 77, 119 },
		mineStarts = { 70, 28, 18, 18, 28, 70 },
		botSpawns = makeBots(
			{ "บอทยอดป้อมน้ำเงิน #1", "บอทหลังคาถ้ำหิน #2", "บอทก้นหุบเขาซ้าย #3", "บอทบังเกอร์เฟือง #4", "บอทยอดป้อมแดง #5" },
			{ -139, -92, -39, 0, 139 },
			{ 82, 44, 22, 30, 82 }
		),
		detailStyle = "lego_citadel",
		backdropStyle = "lego_playroom",
	},

	-- M6. Glass Ant-Farm Terrarium & Central Aquarium Moat (Concept A · Realistic PBR · 300 studs · Enclosed Sides + Uncrossable Central Water Moat!)
	{
		id = "match_ant_farm_terrarium",
		order = 6,
		name = "ตู้เลี้ยงมดกระจกใส & สระน้ำกั้นกลาง (Glass Ant-Farm Terrarium)",
		shortName = "ตู้เลี้ยงมดสระน้ำ",
		themeTag = "Match · 300s · ข้ามด้วยอุปกรณ์",
		desc = "ตู้เลี้ยงมดไม้โอ๊กปิดขอบซ้าย-ขวา 300 studs · มดยักษ์ 3D ยืนเหยียบและยิงแหว่งเป็นหลุมได้ 4 ตัว (มดไฟแดงซ้าย vs มดตะนอยดำขวา) · รังมดปล่องภูเขาไฟ & โพรงนางพญา ซ้าย · สระน้ำลึกกว้าง 58 studs ตรงกลาง (ต้องใช้อุปกรณ์ข้าม!) · รังมดปล่องคู่ อุโมงค์ไม้ก๊อก & คลังลูกโอ๊ก ขวา",
		isStyleShowcase = false,
		hasWater = false,
		enclosedSides = true,
		previewFocusY = 20,
		waterZones = {
			{ x0 = -29.0, x1 = 29.0, topY = 6.8, bottomY = -15.5 },
		},
		arenaHalfWidth = 150,
		accent = Color3.fromRGB(204, 134, 78),
		swatchTop = Color3.fromRGB(224, 192, 146),
		swatchBody = Color3.fromRGB(178, 86, 60),
		swatchBg = Color3.fromRGB(168, 154, 132),
		waterColor = Color3.fromRGB(64, 178, 214),
		waterTransparency = 0.24,
		waterReflectance = 0.46,
		foamColor = Color3.fromRGB(214, 246, 255),
		foamTransparency = 0.20,
		underwaterColor = Color3.fromRGB(32, 114, 152),
		lighting = makeLighting({
			clock = 14.6, brightness = 2.58, softness = 0.30,
			ambient = Color3.fromRGB(136, 128, 116), outdoor = Color3.fromRGB(188, 178, 162),
			atmoColor = Color3.fromRGB(232, 222, 204), atmoDecay = Color3.fromRGB(196, 178, 152),
			density = 0.12, offset = 0.18, haze = 0.20,
			tint = Color3.fromRGB(255, 248, 236), contrast = 0.10, sat = 0.11,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -134, 142, -104, 104, -58, 58, -33, 33 },
		playerSpawnYs = { 74, 76, 62, 62, 34, 34, 24, 24 },
		spawnProfiles = {
			team_1v1 = { xs = { -88, 88 }, ys = { 58, 58 } },
			team_2v2 = { xs = { -134, -58, 58, 142 }, ys = { 74, 34, 34, 76 } },
			team_4v4 = { xs = { -134, -104, -58, -33, 33, 58, 104, 142 }, ys = { 74, 62, 34, 24, 24, 34, 62, 76 } },
			solo_4 = { xs = { -134, -58, 58, 142 }, ys = { 74, 34, 34, 76 } },
			solo_8 = { xs = { -134, -104, -58, -33, 33, 58, 104, 142 }, ys = { 74, 62, 34, 24, 24, 34, 62, 76 } },
		},
		mineXs = { -114, -75, 75, 114, 133.5 },
		mineStarts = { 62, 26, 26, 62, 60 },
		botSpawns = makeBots(
			{ "บอทปากปล่องรังมดซ้าย #1", "บอทขี่มดทหารไฟแดง #2", "บอทตลิ่งหินกรวดซ้าย #3", "บอทขี่มดตะนอยดำ #4", "บอทยอดปล่องคู่ขวา #5" },
			{ -134, -58, -33, 58, 142 },
			{ 74, 34, 24, 34, 76 }
		),
		detailStyle = "ant_farm_sand",
		backdropStyle = "ant_farm_study",
	},

	-- ==========================================================
	-- STYLE SHOWCASE MAPS (Practice Room ONLY — used as visual references)
	-- ==========================================================

	-- 1. Style 0: Lego Brick Showcase (formerly Kitchen Counter Apple/Cheese)
	{
		id = "kitchen_counter",
		order = 101,
		name = "สไตล์เลโก้ (Lego)",
		shortName = "เลโก้",
		themeTag = "0. Lego",
		desc = "ตัวอย่างสไตล์บล็อกเลโก้มีปุ่มสตัดต่อกันเต็มระนาบ Z=0 สำหรับอ้างอิงในห้องซ้อม",
		isStyleShowcase = true,
		accent = Color3.fromRGB(250, 206, 52),
		swatchTop = Color3.fromRGB(250, 208, 54),
		swatchBody = Color3.fromRGB(178, 132, 84),
		swatchBg = Color3.fromRGB(218, 228, 238),
		waterColor = Color3.fromRGB(236, 240, 242),
		waterTransparency = 0.14,
		waterReflectance = 0.35,
		foamColor = Color3.fromRGB(255, 255, 252),
		foamTransparency = 0.15,
		underwaterColor = Color3.fromRGB(208, 218, 224),
		lighting = makeLighting({
			clock = 10.2, brightness = 2.60, softness = 0.28,
			ambient = Color3.fromRGB(132, 128, 122), outdoor = Color3.fromRGB(184, 180, 172),
			atmoColor = Color3.fromRGB(236, 234, 226), atmoDecay = Color3.fromRGB(204, 198, 184),
			density = 0.12, offset = 0.18, haze = 0.20,
			tint = Color3.fromRGB(255, 250, 242), contrast = 0.08, sat = 0.12,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -88, 57, 90 },
		playerSpawnYs = { 12, 12, 34, 18, 32 },
		mineXs = { -107, -22, 22, 41, 104 },
		mineStarts = { 12, 12, 12, 14, 26 },
		botSpawns = makeBots(
			{ "บอทยอดชีส #1", "บอททางลาดชีส #2", "บอทแกนแอปเปิล #3", "บอทแผ่นขนมปัง #4", "บอทก้อนเนย #5" },
			{ -88, -52, -8, 57, 90 },
			{ 34, 16, 35, 18, 32 }
		),
		detailStyle = "brick",
		backdropStyle = "brick_world",
	},

	-- 2. Style 1: Realistic Nature PBR
	{
		id = "style_realistic_pbr",
		order = 102,
		name = "สไตล์สมจริงธรรมชาติ (Realistic PBR)",
		shortName = "สมจริง PBR",
		themeTag = "1. Realistic",
		isStyleShowcase = true,
		desc = "รูปแบบวัสดุ PBR สมจริง หินแม่น้ำ รากไม้โค้งมน มอสป่า และแสงแดดส่องทะลุหมอก",
		accent = Color3.fromRGB(96, 168, 78),
		swatchTop = Color3.fromRGB(84, 134, 64),
		swatchBody = Color3.fromRGB(92, 68, 50),
		swatchBg = Color3.fromRGB(146, 178, 164),
		waterColor = Color3.fromRGB(52, 114, 106),
		waterTransparency = 0.22,
		waterReflectance = 0.48,
		foamColor = Color3.fromRGB(214, 232, 224),
		foamTransparency = 0.28,
		underwaterColor = Color3.fromRGB(36, 82, 76),
		lighting = makeLighting({
			clock = 15.6, brightness = 2.55, softness = 0.34,
			ambient = Color3.fromRGB(98, 112, 102), outdoor = Color3.fromRGB(148, 168, 154),
			atmoColor = Color3.fromRGB(186, 212, 196), atmoDecay = Color3.fromRGB(124, 156, 138),
			density = 0.22, offset = 0.24, haze = 0.42,
			tint = Color3.fromRGB(252, 248, 236), contrast = 0.12, sat = 0.08,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -88, 0, 74 },
		playerSpawnYs = { 12, 12, 28, 26, 20 },
		mineXs = { -107, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 12, 12 },
		botSpawns = makeBots(
			{ "บอทรากไม้PBR #1", "บอทเนินมอส #2", "บอทหินแม่น้ำ #3", "บอทตลิ่งขวา #4", "บอทลูกสนป่า #5" },
			{ -88, -54, 0, 54, 88 },
			{ 28, 18, 26, 18, 28 }
		),
		detailStyle = "style_pbr",
		backdropStyle = "style_world",
	},

	-- 3. Style 2: Stylized Low-Poly
	{
		id = "style_lowpoly_stylized",
		order = 103,
		name = "สไตล์โลว์โพลี (Stylized Low-Poly)",
		shortName = "โลว์โพลี",
		themeTag = "2. Low-Poly",
		isStyleShowcase = true,
		desc = "รูปแบบเหลี่ยมเรขาคณิตสีสะอาดตา (Faceted Low-Poly) โทนเกมอินดี้สีสดใสไร้มุมโค้ง",
		accent = Color3.fromRGB(84, 206, 132),
		swatchTop = Color3.fromRGB(84, 206, 132),
		swatchBody = Color3.fromRGB(228, 136, 98),
		swatchBg = Color3.fromRGB(142, 218, 248),
		waterColor = Color3.fromRGB(54, 186, 224),
		waterTransparency = 0.20,
		waterReflectance = 0.36,
		foamColor = Color3.fromRGB(238, 252, 255),
		foamTransparency = 0.16,
		underwaterColor = Color3.fromRGB(38, 148, 188),
		lighting = makeLighting({
			clock = 11.4, brightness = 2.65, softness = 0.14,
			ambient = Color3.fromRGB(136, 142, 152), outdoor = Color3.fromRGB(188, 196, 208),
			atmoColor = Color3.fromRGB(192, 236, 255), atmoDecay = Color3.fromRGB(142, 204, 238),
			density = 0.10, offset = 0.18, haze = 0.14,
			tint = Color3.fromRGB(255, 252, 248), contrast = 0.09, sat = 0.16,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -84, 0, 88 },
		playerSpawnYs = { 12, 12, 32, 28, 28 },
		mineXs = { -107, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 12, 12 },
		botSpawns = makeBots(
			{ "บอทรังผึ้งเหลี่ยม #1", "บอทโพลีซ้าย #2", "บอทบัวคริสตัล #3", "บอทโพลีขวา #4", "บอทยอดผลึก #5" },
			{ -91, -52, 0, 53, 88 },
			{ 34, 18, 28, 18, 28 }
		),
		detailStyle = "style_lowpoly",
		backdropStyle = "style_world",
	},

	-- 4. Style 3: Voxel Cube Craft
	{
		id = "style_voxel_craft",
		order = 104,
		name = "สไตล์ว็อกเซล (Voxel Cube Craft)",
		shortName = "ว็อกเซล",
		themeTag = "3. Voxel",
		isStyleShowcase = true,
		desc = "รูปแบบบล็อกลูกบาศก์ 1:1 มีเท็กซ์เจอร์หญ้า ดิน หินแร่ และไม้ (ไร้ปุ่ม Lego สไตล์แซนด์บ็อกซ์)",
		accent = Color3.fromRGB(82, 218, 224),
		swatchTop = Color3.fromRGB(92, 178, 66),
		swatchBody = Color3.fromRGB(134, 94, 58),
		swatchBg = Color3.fromRGB(136, 196, 250),
		waterColor = Color3.fromRGB(46, 126, 224),
		waterTransparency = 0.24,
		waterReflectance = 0.32,
		foamColor = Color3.fromRGB(224, 242, 255),
		foamTransparency = 0.22,
		underwaterColor = Color3.fromRGB(32, 92, 182),
		lighting = makeLighting({
			clock = 12.6, brightness = 2.55, softness = 0.20,
			ambient = Color3.fromRGB(126, 132, 136), outdoor = Color3.fromRGB(178, 186, 192),
			atmoColor = Color3.fromRGB(186, 222, 252), atmoDecay = Color3.fromRGB(138, 184, 232),
			density = 0.11, offset = 0.18, haze = 0.16,
			tint = Color3.fromRGB(252, 252, 250), contrast = 0.08, sat = 0.13,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -74, 0, 78 },
		playerSpawnYs = { 12, 12, 24, 22, 24 },
		mineXs = { -106, -21, 21, 42, 106 },
		mineStarts = { 12, 14, 14, 12, 12 },
		botSpawns = makeBots(
			{ "บอทเห็ดว็อกเซล #1", "บอทบันไดสแล็บ #2", "บอทบล็อกทอง #3", "บอทโต๊ะคราฟต์ #4", "บอทเตาหลอม #5" },
			{ -88, -50, 0, 78, 96 },
			{ 34, 18, 22, 24, 28 }
		),
		detailStyle = "style_voxel",
		backdropStyle = "style_world",
	},

	-- 5. Style 4: Steampunk Clockwork Brass
	{
		id = "style_steampunk_brass",
		order = 105,
		name = "สไตล์สตีมพัลก์ (Steampunk Brass)",
		shortName = "สตีมพัลก์",
		themeTag = "4. Steampunk",
		isStyleShowcase = true,
		desc = "รูปแบบเครื่องจักรทองเหลือง ทองแดง เหล็กตอกหมุด และฟันเฟืองนาฬิกาพกโบราณขนาดยักษ์",
		accent = Color3.fromRGB(238, 186, 72),
		swatchTop = Color3.fromRGB(218, 174, 72),
		swatchBody = Color3.fromRGB(118, 76, 48),
		swatchBg = Color3.fromRGB(154, 128, 98),
		waterColor = Color3.fromRGB(76, 112, 116),
		waterTransparency = 0.22,
		waterReflectance = 0.44,
		foamColor = Color3.fromRGB(224, 212, 188),
		foamTransparency = 0.24,
		underwaterColor = Color3.fromRGB(52, 78, 82),
		lighting = makeLighting({
			clock = 17.0, brightness = 2.45, softness = 0.30,
			ambient = Color3.fromRGB(122, 104, 86), outdoor = Color3.fromRGB(172, 148, 120),
			atmoColor = Color3.fromRGB(204, 176, 138), atmoDecay = Color3.fromRGB(152, 122, 88),
			density = 0.18, offset = 0.22, haze = 0.32,
			tint = Color3.fromRGB(255, 240, 218), contrast = 0.11, sat = 0.10,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -84, 0, 97 },
		playerSpawnYs = { 12, 12, 30, 28, 34 },
		mineXs = { -108, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 12, 12 },
		botSpawns = makeBots(
			{ "บอทฟันเฟืองใหญ่ #1", "บอทบันไดทองเหลือง #2", "บอทแกนนาฬิกา #3", "บอทลานสปริง #4", "บอทเม็ดมะยม #5" },
			{ -84, -53, 0, 53, 97 },
			{ 30, 18, 28, 18, 34 }
		),
		detailStyle = "style_steampunk",
		backdropStyle = "style_world",
	},

	-- 6. Style 5: Sweet Candy & Jelly
	{
		id = "style_candy_pastel",
		order = 106,
		name = "สไตล์ขนมหวานเจลลี่ (Candy & Jelly)",
		shortName = "ขนมหวานเจลลี่",
		themeTag = "5. Candy",
		isStyleShowcase = true,
		desc = "รูปแบบโลกขนมหวานพาสเทล เยลลี่ใสเด้งดึ๋ง เวเฟอร์กรอบ ช็อกโกแลต และมาร์ชเมลโลว์",
		accent = Color3.fromRGB(252, 112, 168),
		swatchTop = Color3.fromRGB(252, 138, 178),
		swatchBody = Color3.fromRGB(234, 186, 118),
		swatchBg = Color3.fromRGB(252, 212, 234),
		waterColor = Color3.fromRGB(246, 148, 196),
		waterTransparency = 0.16,
		waterReflectance = 0.42,
		foamColor = Color3.fromRGB(255, 246, 250),
		foamTransparency = 0.12,
		underwaterColor = Color3.fromRGB(214, 108, 162),
		lighting = makeLighting({
			clock = 13.8, brightness = 2.60, softness = 0.26,
			ambient = Color3.fromRGB(146, 134, 142), outdoor = Color3.fromRGB(198, 186, 196),
			atmoColor = Color3.fromRGB(255, 224, 240), atmoDecay = Color3.fromRGB(236, 184, 214),
			density = 0.11, offset = 0.18, haze = 0.18,
			tint = Color3.fromRGB(255, 248, 252), contrast = 0.08, sat = 0.16,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -90, 0, 90 },
		playerSpawnYs = { 12, 12, 28, 32, 28 },
		mineXs = { -108, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 12, 12 },
		botSpawns = makeBots(
			{ "บอทโดนัทสตรอว์เบอร์รี #1", "บอทมาการอง #2", "บอทวิปครีมเชอร์รี #3", "บอททางลาดเยลลี่ #4", "บอทอมยิ้มยักษ์ #5" },
			{ -90, -53, 0, 53, 96.5 },
			{ 28, 18, 32, 18, 40 }
		),
		detailStyle = "style_candy",
		backdropStyle = "style_world",
	},
}

local BY_ID: { [string]: MapDef } = {}
for _, def in MAPS do
	BY_ID[def.id] = def
end

function MapRegistry.getAll(): { MapDef }
	return MAPS
end

function MapRegistry.getPracticeMaps(): { MapDef }
	local out = {}
	for _, def in MAPS do
		if def.isStyleShowcase then
			table.insert(out, def)
		end
	end
	return out
end

function MapRegistry.getMatchMaps(): { MapDef }
	local out = {}
	for _, def in MAPS do
		if not def.isStyleShowcase then
			table.insert(out, def)
		end
	end
	return out
end

function MapRegistry.get(mapId: string?): MapDef
	if mapId and BY_ID[mapId] then
		return BY_ID[mapId]
	end
	return BY_ID[MapRegistry.DEFAULT_MAP_ID]
end

function MapRegistry.exists(mapId: string?): boolean
	return mapId ~= nil and BY_ID[mapId] ~= nil
end

function MapRegistry.getWaterZoneAt(mapDef: MapDef?, x: number, y: number?): WaterZoneSpec?
	if not mapDef or not mapDef.waterZones then
		return nil
	end
	for _, z in mapDef.waterZones do
		if x >= z.x0 and x <= z.x1 then
			if y == nil or (y <= z.topY and y >= z.bottomY - 2.5) then
				return z
			end
		end
	end
	return nil
end

function MapRegistry.getWaterSurfaceYAt(mapDef: MapDef?, x: number): number?
	if not mapDef then
		return Config.WATER_TOP_Y
	end
	if mapDef.waterZones then
		for _, z in mapDef.waterZones do
			if x >= z.x0 and x <= z.x1 then
				return z.topY
			end
		end
	end
	if mapDef.hasWater ~= false then
		return Config.WATER_TOP_Y
	end
	return nil
end

return MapRegistry
