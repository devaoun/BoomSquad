-- Single source of truth for all 10 Worm-Scale Flush Lego Brick Maps in Boom Squad.
-- Every map simulates being a tiny 3 cm worm inside a giant everyday environment,
-- built 100% from flush Z=0 (10-stud uniform depth) climbable & destructible Roblox Lego bricks!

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
	mapGroup: string?,
}

local MapRegistry = {}

MapRegistry.DEFAULT_MAP_ID = "style_realistic_pbr"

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
	-- 1. Hollow Rotten Log & Giant Toadstools
	{
		id = "rotten_log",
		order = 1,
		name = "ขอนไม้ผุ & เห็ดแดงยักษ์",
		shortName = "ขอนไม้ผุ",
		themeTag = "รังหนอนป่า",
		desc = "จำลองหนอนไต่โพรงไม้ผุ บันไดเห็ดหิ้ง เห็ดแดงลายจุด และลูกโอ๊กยักษ์",
		accent = Color3.fromRGB(214, 58, 48),
		swatchTop = Color3.fromRGB(76, 164, 66),
		swatchBody = Color3.fromRGB(118, 78, 48),
		swatchBg = Color3.fromRGB(132, 184, 168),
		waterColor = Color3.fromRGB(56, 128, 108),
		waterTransparency = 0.24,
		waterReflectance = 0.35,
		foamColor = Color3.fromRGB(212, 238, 220),
		foamTransparency = 0.26,
		underwaterColor = Color3.fromRGB(40, 96, 82),
		lighting = makeLighting({
			clock = 14.5, brightness = 2.45, softness = 0.30,
			ambient = Color3.fromRGB(108, 124, 112), outdoor = Color3.fromRGB(158, 178, 164),
			atmoColor = Color3.fromRGB(178, 214, 198), atmoDecay = Color3.fromRGB(122, 168, 148),
			density = 0.16, offset = 0.2, haze = 0.25,
			tint = Color3.fromRGB(250, 254, 246), contrast = 0.08, sat = 0.12,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -78, 62, 9 },
		playerSpawnYs = { 12, 12, 36, 20, 24 },
		mineXs = { -102, -20, 20, 41, 102 },
		mineStarts = { 12, 14, 14, 14, 28 },
		botSpawns = makeBots(
			{ "บอทหมวกเห็ด #1", "บอทเห็ดหิ้ง #2", "บอทขอนกลาง #3", "บอททางลาดไม้ #4", "บอทลูกโอ๊ก #5" },
			{ -78, -52, 9, 62, 87 },
			{ 36, 18, 24, 20, 28 }
		),
		detailStyle = "brick",
		backdropStyle = "brick_world",
	},

	-- 2. Butcher Block, Giant Swiss Cheese & Bitten Apple Core
	{
		id = "kitchen_counter",
		order = 2,
		name = "เขียงครัว ชีสรู & แกนแอปเปิล",
		shortName = "เขียงครัว",
		themeTag = "อาหารยักษ์",
		desc = "หนอนบุกเขียงไม้ ปีนทางลาดชีสมีรู แกนแอปเปิลแหว่ง และขนมปังทาเนย",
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

	-- 3. Checkered Picnic Blanket, Giant Watermelon & Club Sandwich
	{
		id = "picnic_blanket",
		order = 3,
		name = "ผ้าปูปิกนิก แตงโม & แซนด์วิช",
		shortName = "ปิกนิก",
		themeTag = "ขนมกลางสวน",
		desc = "คลานบนผ้าปูลายตาราง ปีนชั้นแซนด์วิช ซีกแตงโมเม็ดดำ และคัพเค้กเชอร์รี",
		accent = Color3.fromRGB(234, 64, 76),
		swatchTop = Color3.fromRGB(234, 64, 76),
		swatchBody = Color3.fromRGB(214, 174, 122),
		swatchBg = Color3.fromRGB(142, 206, 246),
		waterColor = Color3.fromRGB(238, 212, 86),
		waterTransparency = 0.22,
		waterReflectance = 0.40,
		foamColor = Color3.fromRGB(255, 252, 214),
		foamTransparency = 0.18,
		underwaterColor = Color3.fromRGB(212, 180, 56),
		lighting = makeLighting({
			clock = 15.2, brightness = 2.65, softness = 0.26,
			ambient = Color3.fromRGB(128, 126, 122), outdoor = Color3.fromRGB(182, 184, 178),
			atmoColor = Color3.fromRGB(196, 232, 250), atmoDecay = Color3.fromRGB(156, 204, 228),
			density = 0.12, offset = 0.20, haze = 0.18,
			tint = Color3.fromRGB(255, 250, 240), contrast = 0.08, sat = 0.14,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -78, 0, 66 },
		playerSpawnYs = { 12, 12, 28, 32, 28 },
		mineXs = { -107, -24, 24, 41, 107 },
		mineStarts = { 12, 12, 12, 14, 12 },
		botSpawns = makeBots(
			{ "บอทแซนด์วิช #1", "บอทผักกาด #2", "บอทยอดแตงโม #3", "บอทครีมเค้กซ้าย #4", "บอทครีมเค้กขวา #5" },
			{ -78, -50, 0, 66, 95 },
			{ 28, 16, 32, 28, 28 }
		),
		detailStyle = "brick",
		backdropStyle = "brick_world",
	},

	-- 4. Terracotta Flower Pots, Snail Shell & Trowel Ramp
	{
		id = "garden_pots",
		order = 4,
		name = "กระถางดินเผา พลั่ว & หอยทาก",
		shortName = "กระถางสวน",
		themeTag = "ดินปุ๋ยหลังบ้าน",
		desc = "กระถางดินเผาคว่ำ เปลือกหอยทากยักษ์ และใบพลั่วเหล็กพาดขึ้นกระถางทานตะวัน",
		accent = Color3.fromRGB(196, 104, 64),
		swatchTop = Color3.fromRGB(78, 172, 68),
		swatchBody = Color3.fromRGB(196, 104, 64),
		swatchBg = Color3.fromRGB(156, 208, 224),
		waterColor = Color3.fromRGB(64, 152, 176),
		waterTransparency = 0.24,
		waterReflectance = 0.42,
		foamColor = Color3.fromRGB(228, 246, 248),
		foamTransparency = 0.22,
		underwaterColor = Color3.fromRGB(46, 118, 138),
		lighting = makeLighting({
			clock = 10.8, brightness = 2.55, softness = 0.28,
			ambient = Color3.fromRGB(118, 128, 120), outdoor = Color3.fromRGB(168, 182, 174),
			atmoColor = Color3.fromRGB(198, 228, 232), atmoDecay = Color3.fromRGB(148, 192, 198),
			density = 0.14, offset = 0.20, haze = 0.22,
			tint = Color3.fromRGB(252, 252, 244), contrast = 0.08, sat = 0.12,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -76, 0, 70 },
		playerSpawnYs = { 12, 12, 30, 34, 28 },
		mineXs = { -107, -22, 22, 40, 107 },
		mineStarts = { 12, 12, 12, 14, 12 },
		botSpawns = makeBots(
			{ "บอทกระถางคว่ำ #1", "บอทกองดิน #2", "บอทเปลือกหอยทาก #3", "บอทใบพลั่ว #4", "บอทกระถางขวา #5" },
			{ -76, -49, 0, 50, 70 },
			{ 30, 16, 34, 18, 28 }
		),
		detailStyle = "brick",
		backdropStyle = "brick_world",
	},

	-- 5. Carpenter Workbench, Thread Spool & Giant Pencil Bridge
	{
		id = "workbench_shed",
		order = 5,
		name = "โต๊ะช่างไม้ หลอดด้าย & ดินสอยักษ์",
		shortName = "โต๊ะช่างไม้",
		themeTag = "หนอนเจาะไม้",
		desc = "หลอดด้ายแดง เนินขี้เลื่อย น็อตหกเหลี่ยมยักษ์ สะพานดินสอ และทางลาดยางลบ",
		accent = Color3.fromRGB(246, 202, 44),
		swatchTop = Color3.fromRGB(232, 196, 124),
		swatchBody = Color3.fromRGB(162, 118, 74),
		swatchBg = Color3.fromRGB(186, 178, 164),
		waterColor = Color3.fromRGB(84, 124, 146),
		waterTransparency = 0.24,
		waterReflectance = 0.36,
		foamColor = Color3.fromRGB(214, 226, 232),
		foamTransparency = 0.26,
		underwaterColor = Color3.fromRGB(62, 94, 112),
		lighting = makeLighting({
			clock = 15.8, brightness = 2.45, softness = 0.32,
			ambient = Color3.fromRGB(122, 114, 104), outdoor = Color3.fromRGB(172, 162, 148),
			atmoColor = Color3.fromRGB(218, 208, 192), atmoDecay = Color3.fromRGB(176, 162, 142),
			density = 0.16, offset = 0.22, haze = 0.28,
			tint = Color3.fromRGB(255, 246, 232), contrast = 0.09, sat = 0.10,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 33, -86, 0, 70 },
		playerSpawnYs = { 12, 12, 32, 32, 24 },
		mineXs = { -107, -20, 20, 41, 107 },
		mineStarts = { 12, 16, 16, 14, 12 },
		botSpawns = makeBots(
			{ "บอทหลอดด้าย #1", "บอทเศษไม้ #2", "บอทน็อตยักษ์ #3", "บอทยางลบชมพู #4", "บอทยางลบฟ้า #5" },
			{ -86, -50, 0, 70, 95 },
			{ 32, 16, 32, 24, 30 }
		),
		detailStyle = "brick",
		backdropStyle = "brick_world",
	},

	-- 6. Study Desk, Giant Open Book & Mechanical Keycaps
	{
		id = "study_desk",
		order = 6,
		name = "โต๊ะเขียนหนังสือ สมุดเปิด & คีย์บอร์ด",
		shortName = "โต๊ะหนังสือ",
		themeTag = "หนอนหนังสือ",
		desc = "หนอนหนังสือตัวจริง! ไต่ตั้งหนังสือ แก้วกาแฟ หน้ากระดาษเปิด และปุ่มคีย์บอร์ดยักษ์",
		accent = Color3.fromRGB(64, 168, 176),
		swatchTop = Color3.fromRGB(246, 242, 226),
		swatchBody = Color3.fromRGB(146, 106, 74),
		swatchBg = Color3.fromRGB(172, 198, 226),
		waterColor = Color3.fromRGB(72, 146, 204),
		waterTransparency = 0.22,
		waterReflectance = 0.40,
		foamColor = Color3.fromRGB(232, 246, 255),
		foamTransparency = 0.20,
		underwaterColor = Color3.fromRGB(52, 112, 164),
		lighting = makeLighting({
			clock = 11.5, brightness = 2.55, softness = 0.28,
			ambient = Color3.fromRGB(124, 128, 138), outdoor = Color3.fromRGB(176, 182, 196),
			atmoColor = Color3.fromRGB(204, 222, 242), atmoDecay = Color3.fromRGB(158, 184, 214),
			density = 0.12, offset = 0.18, haze = 0.20,
			tint = Color3.fromRGB(252, 252, 255), contrast = 0.08, sat = 0.12,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -49, 22, 65 },
		playerSpawnYs = { 12, 12, 16, 24, 22 },
		mineXs = { -107, -24, 0, 41, 108 },
		mineStarts = { 12, 14, 14, 14, 12 },
		botSpawns = makeBots(
			{ "บอทปากแก้ว #1", "บอทสันหนังสือ #2", "บอทหน้ากระดาษ #3", "บอทคีย์แคป #4", "บอทปุ่ม ESC #5" },
			{ -89, -49, -22, 65, 98 },
			{ 36, 16, 24, 22, 32 }
		),
		detailStyle = "brick",
		backdropStyle = "brick_world",
	},

	-- 7. Kids Sandbox, Sandcastle & Beach Bucket
	{
		id = "kids_sandbox",
		order = 7,
		name = "กระบะทราย ปราสาททราย & ถังของเล่น",
		shortName = "กระบะทราย",
		themeTag = "ของเล่นสนาม",
		desc = "หนอนโผล่กระบะทรายหลังฝนตก ลอดประตูปราสาททราย ถังน้ำเงินคว่ำ และพลั่วแดง",
		accent = Color3.fromRGB(48, 142, 232),
		swatchTop = Color3.fromRGB(242, 208, 138),
		swatchBody = Color3.fromRGB(204, 164, 98),
		swatchBg = Color3.fromRGB(134, 204, 250),
		waterColor = Color3.fromRGB(42, 162, 234),
		waterTransparency = 0.22,
		waterReflectance = 0.44,
		foamColor = Color3.fromRGB(240, 252, 255),
		foamTransparency = 0.18,
		underwaterColor = Color3.fromRGB(28, 132, 202),
		lighting = makeLighting({
			clock = 13.2, brightness = 2.68, softness = 0.24,
			ambient = Color3.fromRGB(132, 134, 138), outdoor = Color3.fromRGB(186, 190, 198),
			atmoColor = Color3.fromRGB(188, 228, 252), atmoDecay = Color3.fromRGB(132, 188, 232),
			density = 0.11, offset = 0.18, haze = 0.16,
			tint = Color3.fromRGB(255, 252, 244), contrast = 0.08, sat = 0.14,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -81, 0, 78 },
		playerSpawnYs = { 12, 12, 26, 30, 30 },
		mineXs = { -107, -20, 20, 41, 108 },
		mineStarts = { 12, 14, 14, 14, 12 },
		botSpawns = makeBots(
			{ "บอทปราสาททราย #1", "บอทเนินทราย #2", "บอทถังของเล่น #3", "บอทบล็อกแดง #4", "บอทบล็อกเหลือง #5" },
			{ -81, -50, 0, 78, 93 },
			{ 26, 16, 30, 30, 34 }
		),
		detailStyle = "brick",
		backdropStyle = "brick_world",
	},

	-- 8. Bathroom Sink, Sponge & Giant Rubber Ducky
	{
		id = "bathroom_sink",
		order = 8,
		name = "อ่างฟองสบู่ ฟองน้ำ & เป็ดยางยักษ์",
		shortName = "อ่างเป็ดยาง",
		themeTag = "ฟองสบู่อ่างน้ำ",
		desc = "ไต่สบู่ก้อนชมพู ฟองน้ำรูพรุน ข้ามสะพานแปรงสีฟันไปหาเป็ดยางเหลืองและหลอดยาสีฟัน",
		accent = Color3.fromRGB(252, 212, 34),
		swatchTop = Color3.fromRGB(250, 252, 255),
		swatchBody = Color3.fromRGB(168, 218, 232),
		swatchBg = Color3.fromRGB(192, 236, 248),
		waterColor = Color3.fromRGB(78, 206, 232),
		waterTransparency = 0.18,
		waterReflectance = 0.48,
		foamColor = Color3.fromRGB(252, 255, 255),
		foamTransparency = 0.12,
		underwaterColor = Color3.fromRGB(54, 176, 208),
		lighting = makeLighting({
			clock = 11.0, brightness = 2.65, softness = 0.24,
			ambient = Color3.fromRGB(136, 144, 150), outdoor = Color3.fromRGB(188, 198, 206),
			atmoColor = Color3.fromRGB(214, 244, 252), atmoDecay = Color3.fromRGB(168, 218, 236),
			density = 0.10, offset = 0.16, haze = 0.16,
			tint = Color3.fromRGB(252, 255, 255), contrast = 0.07, sat = 0.13,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -83, -3, 82 },
		playerSpawnYs = { 12, 12, 30, 26, 28 },
		mineXs = { -107, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 14, 12 },
		botSpawns = makeBots(
			{ "บอทฟองน้ำ #1", "บอทสบู่ชมพู #2", "บอทหลังเป็ดยาง #3", "บอทหลอดยาสีฟัน #4", "บอทผ้าขนหนู #5" },
			{ -83, -52, -3, 62, 96 },
			{ 30, 16, 26, 20, 32 }
		),
		detailStyle = "brick",
		backdropStyle = "brick_world",
	},

	-- 9. Vegetable Patch, Hollow Pumpkin & Carrot Ramp
	{
		id = "vegetable_patch",
		order = 9,
		name = "แปลงผักยักษ์ ฟักทองโพรง & แครอท",
		shortName = "แปลงผักยักษ์",
		themeTag = "หนอนกินผัก",
		desc = "มุดโพรงฟักทองส้มยักษ์ ไต่ชั้นกะหล่ำปลีกรอบ และวิ่งขึ้นทางลาดแครอทยักษ์",
		accent = Color3.fromRGB(242, 116, 30),
		swatchTop = Color3.fromRGB(92, 184, 74),
		swatchBody = Color3.fromRGB(112, 78, 52),
		swatchBg = Color3.fromRGB(162, 208, 192),
		waterColor = Color3.fromRGB(62, 146, 134),
		waterTransparency = 0.24,
		waterReflectance = 0.38,
		foamColor = Color3.fromRGB(224, 244, 236),
		foamTransparency = 0.24,
		underwaterColor = Color3.fromRGB(44, 112, 104),
		lighting = makeLighting({
			clock = 15.0, brightness = 2.55, softness = 0.28,
			ambient = Color3.fromRGB(122, 126, 114), outdoor = Color3.fromRGB(174, 180, 164),
			atmoColor = Color3.fromRGB(198, 224, 204), atmoDecay = Color3.fromRGB(148, 186, 158),
			density = 0.14, offset = 0.20, haze = 0.22,
			tint = Color3.fromRGB(255, 250, 238), contrast = 0.08, sat = 0.13,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -90, 0, 76 },
		playerSpawnYs = { 12, 12, 34, 28, 26 },
		mineXs = { -107, -20, 20, 41, 56 },
		mineStarts = { 12, 14, 14, 14, 18 },
		botSpawns = makeBots(
			{ "บอทยอดฟักทอง #1", "บอทเถาไม้ #2", "บอทกะหล่ำกลาง #3", "บอทหัวแครอท #4", "บอทใบแครอท #5" },
			{ -90, -48, 0, 76, 101 },
			{ 34, 16, 28, 26, 38 }
		),
		detailStyle = "brick",
		backdropStyle = "brick_world",
	},

	-- 10. Glass Worm Terrarium, Amethyst Geode & Marimo Moss
	{
		id = "worm_terrarium",
		order = 10,
		name = "ตู้เลี้ยงหนอน จีโอดม่วง & มอสบอล",
		shortName = "ตู้เลี้ยงหนอน",
		themeTag = "ดินชั้นคริสตัล",
		desc = "ตู้กระจกเลี้ยงหนอน ไต่บันไดผลึกอเมทิสต์ม่วง มอสบอลกลม และรากไม้หินชนวน",
		accent = Color3.fromRGB(164, 104, 232),
		swatchTop = Color3.fromRGB(82, 178, 106),
		swatchBody = Color3.fromRGB(84, 66, 52),
		swatchBg = Color3.fromRGB(174, 214, 208),
		waterColor = Color3.fromRGB(78, 172, 168),
		waterTransparency = 0.20,
		waterReflectance = 0.48,
		foamColor = Color3.fromRGB(228, 248, 244),
		foamTransparency = 0.20,
		underwaterColor = Color3.fromRGB(54, 138, 136),
		lighting = makeLighting({
			clock = 13.5, brightness = 2.50, softness = 0.28,
			ambient = Color3.fromRGB(114, 126, 126), outdoor = Color3.fromRGB(164, 182, 182),
			atmoColor = Color3.fromRGB(198, 228, 224), atmoDecay = Color3.fromRGB(138, 184, 180),
			density = 0.15, offset = 0.22, haze = 0.24,
			tint = Color3.fromRGB(246, 252, 250), contrast = 0.08, sat = 0.12,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -87, 0, 65 },
		playerSpawnYs = { 12, 12, 32, 32, 20 },
		mineXs = { -107, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 14, 12 },
		botSpawns = makeBots(
			{ "บอทผลึกม่วง #1", "บอทคริสตัลต่ำ #2", "บอทมอสบอล #3", "บอทหินชนวน #4", "บอทกุหลาบหิน #5" },
			{ -87, -57, 0, 65, 95 },
			{ 32, 18, 32, 20, 34 }
		),
		detailStyle = "brick",
		backdropStyle = "brick_world",
		mapGroup = "lego",
	},

	-- ==========================================================
	-- 10 NEW NON-LEGO VISUAL STYLE SHOWCASE MAPS (#11 - #20)
	-- Each stage showcases a completely different art direction for future selection!
	-- ==========================================================

	-- 11. Style 1: Realistic Nature PBR
	{
		id = "style_realistic_pbr",
		order = 11,
		name = "สไตล์สมจริงธรรมชาติ (Realistic PBR)",
		shortName = "สมจริง PBR",
		themeTag = "1. Realistic",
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
		mapGroup = "style",
	},

	-- 12. Style 2: Stylized Low-Poly
	{
		id = "style_lowpoly_stylized",
		order = 12,
		name = "สไตล์โลว์โพลี (Stylized Low-Poly)",
		shortName = "โลว์โพลี",
		themeTag = "2. Low-Poly",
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
		mapGroup = "style",
	},

	-- 13. Style 3: Voxel Cube Craft
	{
		id = "style_voxel_craft",
		order = 13,
		name = "สไตล์ว็อกเซล (Voxel Cube Craft)",
		shortName = "ว็อกเซล",
		themeTag = "3. Voxel",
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
		mapGroup = "style",
	},

	-- 14. Style 4: Cyberpunk Neon PCB
	{
		id = "style_neon_cyberpunk",
		order = 14,
		name = "สไตล์นีออนไซเบอร์ (Cyberpunk Neon)",
		shortName = "นีออนไซเบอร์",
		themeTag = "4. Cyberpunk",
		desc = "รูปแบบไซเบอร์มืดตัดแสงนีออนเรืองแสง หนอนบุกแผงวงจรเมนบอร์ดและฮีตซิงก์ยักษ์",
		accent = Color3.fromRGB(36, 238, 255),
		swatchTop = Color3.fromRGB(36, 238, 255),
		swatchBody = Color3.fromRGB(32, 36, 48),
		swatchBg = Color3.fromRGB(20, 24, 44),
		waterColor = Color3.fromRGB(22, 118, 164),
		waterTransparency = 0.18,
		waterReflectance = 0.58,
		foamColor = Color3.fromRGB(88, 242, 255),
		foamTransparency = 0.18,
		underwaterColor = Color3.fromRGB(16, 62, 98),
		lighting = {
			ClockTime = 0.6,
			GeographicLatitude = 22,
			Brightness = 1.85,
			ShadowSoftness = 0.28,
			Ambient = Color3.fromRGB(78, 86, 118),
			OutdoorAmbient = Color3.fromRGB(96, 108, 148),
			ColorShiftTop = Color3.fromRGB(36, 18, 64),
			ColorShiftBottom = Color3.fromRGB(12, 34, 48),
			Atmosphere = {
				Color = Color3.fromRGB(36, 44, 82),
				Decay = Color3.fromRGB(22, 26, 54),
				Density = 0.22,
				Offset = 0.18,
				Glare = 0.06,
				Haze = 0.35,
			},
			ColorGrade = {
				TintColor = Color3.fromRGB(238, 246, 255),
				Brightness = 0.03,
				Contrast = 0.14,
				Saturation = 0.18,
			},
			Bloom = {
				Intensity = 0.36,
				Size = 18,
				Threshold = 1.15,
			},
		},
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -90, 0, 92 },
		playerSpawnYs = { 12, 12, 30, 26, 34 },
		mineXs = { -108, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 12, 12 },
		botSpawns = makeBots(
			{ "บอทซีพียู #1", "บอทฮีตซิงก์ #2", "บอทไมโครชิป #3", "บอทการ์ดจอ #4", "บอทคาปาซิเตอร์ #5" },
			{ -90, -53, 0, 53, 101 },
			{ 30, 18, 26, 18, 36 }
		),
		detailStyle = "style_cyber",
		backdropStyle = "style_world",
		mapGroup = "style",
	},

	-- 15. Style 5: 2D Cartoon Cel-Shade
	{
		id = "style_cel_cartoon",
		order = 15,
		name = "สไตล์การ์ตูนตัดเส้น (2D Cel-Shade)",
		shortName = "การ์ตูน 2D",
		themeTag = "5. Cel-Shade",
		desc = "รูปแบบภาพวาดการ์ตูน 2D สีแบนสดใสพร้อมเส้นขอบหมึกสีดำคมชัดรอบวัตถุ",
		accent = Color3.fromRGB(255, 214, 48),
		swatchTop = Color3.fromRGB(98, 224, 72),
		swatchBody = Color3.fromRGB(218, 142, 68),
		swatchBg = Color3.fromRGB(116, 208, 255),
		waterColor = Color3.fromRGB(36, 178, 252),
		waterTransparency = 0.12,
		waterReflectance = 0.15,
		foamColor = Color3.fromRGB(255, 255, 255),
		foamTransparency = 0.05,
		underwaterColor = Color3.fromRGB(24, 138, 224),
		lighting = makeLighting({
			clock = 12.2, brightness = 2.40, softness = 0.05,
			ambient = Color3.fromRGB(164, 168, 174), outdoor = Color3.fromRGB(204, 208, 214),
			atmoColor = Color3.fromRGB(162, 226, 255), atmoDecay = Color3.fromRGB(118, 198, 248),
			density = 0.06, offset = 0.10, haze = 0.08,
			tint = Color3.fromRGB(255, 254, 250), contrast = 0.14, sat = 0.22,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -86, 0, 94 },
		playerSpawnYs = { 12, 12, 32, 26, 36 },
		mineXs = { -108, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 12, 12 },
		botSpawns = makeBots(
			{ "บอทชามข้าวหมา #1", "บอทกระดูกขาว #2", "บอทชีสการ์ตูน #3", "บอทหัวรองเท้า #4", "บอทบู๊ตเหลือง #5" },
			{ -86, -53, 0, 54, 94 },
			{ 32, 18, 26, 18, 36 }
		),
		detailStyle = "style_cel",
		backdropStyle = "style_world",
		mapGroup = "style",
	},

	-- 16. Style 6: Papercraft & Origami
	{
		id = "style_papercraft_origami",
		order = 16,
		name = "สไตล์กระดาษพับ (Papercraft & Origami)",
		shortName = "กระดาษพับ",
		themeTag = "6. Papercraft",
		desc = "รูปแบบงานประดิษฐ์กระดาษลูกฟูก เทปกาว โพสต์อิต และกระดาษพับโอริกามิสีพาสเทล",
		accent = Color3.fromRGB(244, 132, 118),
		swatchTop = Color3.fromRGB(248, 242, 226),
		swatchBody = Color3.fromRGB(204, 164, 116),
		swatchBg = Color3.fromRGB(228, 218, 198),
		waterColor = Color3.fromRGB(118, 186, 218),
		waterTransparency = 0.18,
		waterReflectance = 0.20,
		foamColor = Color3.fromRGB(248, 244, 232),
		foamTransparency = 0.14,
		underwaterColor = Color3.fromRGB(92, 156, 190),
		lighting = makeLighting({
			clock = 14.8, brightness = 2.45, softness = 0.38,
			ambient = Color3.fromRGB(146, 138, 128), outdoor = Color3.fromRGB(192, 184, 172),
			atmoColor = Color3.fromRGB(238, 228, 210), atmoDecay = Color3.fromRGB(208, 194, 174),
			density = 0.12, offset = 0.18, haze = 0.22,
			tint = Color3.fromRGB(255, 248, 238), contrast = 0.06, sat = 0.08,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -53, 0, 87 },
		playerSpawnYs = { 12, 12, 18, 26, 30 },
		mineXs = { -108, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 12, 12 },
		botSpawns = makeBots(
			{ "บอทเรือกระดาษ #1", "บอทโพสต์อิต #2", "บอทนกโอริกามิ #3", "บอทพัดกระดาษ #4", "บอทแกนทิชชู #5" },
			{ -89, -53, 0, 52, 96 },
			{ 36, 18, 26, 18, 32 }
		),
		detailStyle = "style_paper",
		backdropStyle = "style_world",
		mapGroup = "style",
	},

	-- 17. Style 7: Claymation Stop-Motion
	{
		id = "style_clay_stopmotion",
		order = 17,
		name = "สไตล์ดินน้ำมันปั้น (Claymation)",
		shortName = "ดินน้ำมันปั้น",
		themeTag = "7. Claymation",
		desc = "รูปแบบดินน้ำมันปั้นมือทรงกลมมน นุ่มนวล อบอุ่น สไตล์แอนิเมชันสต็อปโมชัน",
		accent = Color3.fromRGB(214, 92, 124),
		swatchTop = Color3.fromRGB(116, 182, 118),
		swatchBody = Color3.fromRGB(208, 116, 84),
		swatchBg = Color3.fromRGB(236, 214, 192),
		waterColor = Color3.fromRGB(98, 188, 196),
		waterTransparency = 0.16,
		waterReflectance = 0.22,
		foamColor = Color3.fromRGB(248, 240, 226),
		foamTransparency = 0.14,
		underwaterColor = Color3.fromRGB(74, 152, 162),
		lighting = makeLighting({
			clock = 15.4, brightness = 2.42, softness = 0.46,
			ambient = Color3.fromRGB(142, 132, 126), outdoor = Color3.fromRGB(190, 178, 168),
			atmoColor = Color3.fromRGB(238, 218, 198), atmoDecay = Color3.fromRGB(206, 178, 158),
			density = 0.13, offset = 0.20, haze = 0.24,
			tint = Color3.fromRGB(255, 246, 236), contrast = 0.07, sat = 0.12,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -53, 0, 86 },
		playerSpawnYs = { 12, 12, 18, 28, 28 },
		mineXs = { -108, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 12, 12 },
		botSpawns = makeBots(
			{ "บอทกาน้ำดินปั้น #1", "บอทเส้นดินปั้น #2", "บอทหอยทากปั้น #3", "บอททางลาดแป้ง #4", "บอททาร์ตเบอร์รี #5" },
			{ -89, -53, 0, 53, 97 },
			{ 36, 18, 28, 18, 32 }
		),
		detailStyle = "style_clay",
		backdropStyle = "style_world",
		mapGroup = "style",
	},

	-- 18. Style 8: Translucent Ice & Crystal
	{
		id = "style_crystal_ice",
		order = 18,
		name = "สไตล์คริสตัลน้ำแข็ง (Crystal & Ice)",
		shortName = "คริสตัลน้ำแข็ง",
		themeTag = "8. Crystal Ice",
		desc = "รูปแบบน้ำแข็งและคริสตัลกึ่งโปร่งแสง สะท้อนแสงแวววาว หนอนบุกถาดน้ำแข็งในช่องฟรีซ",
		accent = Color3.fromRGB(128, 224, 255),
		swatchTop = Color3.fromRGB(244, 250, 255),
		swatchBody = Color3.fromRGB(108, 188, 236),
		swatchBg = Color3.fromRGB(154, 212, 246),
		waterColor = Color3.fromRGB(58, 168, 226),
		waterTransparency = 0.16,
		waterReflectance = 0.56,
		foamColor = Color3.fromRGB(244, 252, 255),
		foamTransparency = 0.12,
		underwaterColor = Color3.fromRGB(36, 126, 186),
		lighting = makeLighting({
			clock = 16.4, brightness = 2.55, softness = 0.24,
			ambient = Color3.fromRGB(122, 142, 164), outdoor = Color3.fromRGB(168, 194, 220),
			atmoColor = Color3.fromRGB(186, 226, 252), atmoDecay = Color3.fromRGB(132, 182, 228),
			density = 0.15, offset = 0.20, haze = 0.26,
			tint = Color3.fromRGB(242, 250, 255), contrast = 0.09, sat = 0.12,
		}),
		topY = flatTop, bottomY = flatBottom, islets = {}, tunnels = {}, props = {},
		playerSpawnXs = { -32, 32, -82, 0, 96 },
		playerSpawnYs = { 12, 12, 28, 28, 30 },
		mineXs = { -108, -21, 21, 41, 108 },
		mineStarts = { 12, 14, 14, 12, 12 },
		botSpawns = makeBots(
			{ "บอทก้อนน้ำแข็ง #1", "บอทบันไดเกล็ดหิมะ #2", "บอทไอศกรีมเชอร์เบท #3", "บอทหวานเย็น #4", "บอทถาดช่องฟรีซ #5" },
			{ -82, -53, 0, 53, 96 },
			{ 28, 18, 28, 18, 30 }
		),
		detailStyle = "style_ice",
		backdropStyle = "style_world",
		mapGroup = "style",
	},

	-- 19. Style 9: Steampunk Clockwork Brass
	{
		id = "style_steampunk_brass",
		order = 19,
		name = "สไตล์สตีมพัลก์ (Steampunk Brass)",
		shortName = "สตีมพัลก์",
		themeTag = "9. Steampunk",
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
		mapGroup = "style",
	},

	-- 20. Style 10: Sweet Candy & Jelly
	{
		id = "style_candy_pastel",
		order = 20,
		name = "สไตล์ขนมหวานเจลลี่ (Candy & Jelly)",
		shortName = "ขนมหวานเจลลี่",
		themeTag = "10. Candy",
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
		mapGroup = "style",
	},
}

local BY_ID: { [string]: MapDef } = {}
for _, def in MAPS do
	BY_ID[def.id] = def
end

function MapRegistry.getAll(): { MapDef }
	return MAPS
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

return MapRegistry
