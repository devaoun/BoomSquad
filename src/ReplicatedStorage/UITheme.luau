-- Centralized Design Tokens for Boom Squad (per roblox-ui & game-ui-ux skills)
local UITheme = {}

UITheme.Colors = {
	Surface = Color3.fromRGB(16, 22, 34),
	SurfaceElevated = Color3.fromRGB(26, 35, 52),
	SurfaceSoft = Color3.fromRGB(36, 48, 68),
	Stroke = Color3.fromRGB(210, 228, 250),
	StrokeGold = Color3.fromRGB(255, 214, 72),
	TextPrimary = Color3.fromRGB(248, 250, 255),
	TextMuted = Color3.fromRGB(184, 198, 220),
	AccentGold = Color3.fromRGB(255, 224, 78),
	AccentOrange = Color3.fromRGB(255, 118, 36),
	AccentRed = Color3.fromRGB(238, 72, 60),
	AccentBlue = Color3.fromRGB(64, 178, 255),
	AccentMint = Color3.fromRGB(58, 224, 166),
	AccentLime = Color3.fromRGB(152, 248, 96),
	Danger = Color3.fromRGB(224, 68, 56),
}

UITheme.Fonts = {
	-- SourceSansBold renders Thai vowels & tone marks noticeably larger and crisper than FredokaOne/Gotham
	Display = Enum.Font.SourceSansBold,
	Body = Enum.Font.SourceSansBold,
}

UITheme.Radii = {
	Small = UDim.new(0, 8),
	Medium = UDim.new(0, 12),
	Large = UDim.new(0, 16),
	Pill = UDim.new(1, 0),
}

UITheme.Spacing = {
	Tight = 6,
	Normal = 10,
	EdgePad = 14,
}

UITheme.Breakpoints = {
	NarrowWidth = 720,
}

UITheme.WeaponsMeta = {
	Bazooka = {
		Key = "1",
		Label = "บาซูก้า",
		Short = "บึ้ม!",
		Color = Color3.fromRGB(255, 124, 42),
		UsesWind = true,
	},
	HomingRocket = {
		Key = "7",
		Label = "จรวดล็อกเป้า",
		Short = "ล็อก!",
		Color = Color3.fromRGB(72, 168, 255),
		UsesWind = true,
	},
	SkyShell = {
		Key = "8",
		Label = "กระสุนตกดิ่ง",
		Short = "แตก!",
		Color = Color3.fromRGB(168, 126, 255),
		UsesWind = true,
	},
	Grenade = {
		Key = "2",
		Label = "ระเบิดมือ",
		Short = "โยน!",
		Color = Color3.fromRGB(92, 196, 86),
		UsesWind = false,
	},
	ClusterBomb = {
		Key = "9",
		Label = "ระเบิดพวง",
		Short = "กระจาย!",
		Color = Color3.fromRGB(238, 92, 72),
		UsesWind = false,
	},
	RubberBomb = {
		Key = "0",
		Label = "โมโลตอฟ",
		Short = "ไฟ!",
		Color = Color3.fromRGB(255, 106, 44),
		UsesWind = false,
	},
	Bat = {
		Key = "3",
		Label = "ไม้ตีปลิว",
		Short = "หวด!",
		Color = Color3.fromRGB(236, 176, 58),
		UsesWind = false,
	},
	RocketFist = {
		Key = "-",
		Label = "หมัดจรวด",
		Short = "ผัวะ!",
		Color = Color3.fromRGB(255, 108, 64),
		UsesWind = false,
	},
	Shovel = {
		Key = "=",
		Label = "พลั่วขุดดิน",
		Short = "ขุด!",
		Color = Color3.fromRGB(142, 168, 196),
		UsesWind = false,
	},
	TurboChicken = {
		Key = "Q",
		Label = "ไก่ติดจรวด",
		Short = "กุ๊ก!",
		Color = Color3.fromRGB(255, 206, 68),
		UsesWind = false,
	},
	RubberDuck = {
		Key = "E",
		Label = "เป็ดระเบิด",
		Short = "ก๊าบ!",
		Color = Color3.fromRGB(255, 224, 96),
		UsesWind = false,
	},
	LandMine = {
		Key = "R",
		Label = "กับดักระเบิด",
		Short = "วาง!",
		Color = Color3.fromRGB(224, 132, 64),
		UsesWind = false,
	},
	AirDrop = {
		Key = "T",
		Label = "ฝนระเบิด",
		Short = "ทิ้ง!",
		Color = Color3.fromRGB(240, 88, 82),
		UsesWind = true,
	},
	FireRain = {
		Key = "Y",
		Label = "ทะเลเพลิง",
		Short = "เผา!",
		Color = Color3.fromRGB(255, 128, 36),
		UsesWind = true,
	},
	Grapple = {
		Key = "4",
		Label = "ตะขอโหน",
		Short = "โหน!",
		Color = Color3.fromRGB(84, 214, 186),
		UsesWind = false,
	},
	JetBooster = {
		Key = "5",
		Label = "เจ็ตแพ็ก",
		Short = "บิน!",
		Color = Color3.fromRGB(98, 202, 255),
		UsesWind = false,
	},
	WarpPad = {
		Key = "6",
		Label = "วาปฉุกเฉิน",
		Short = "วาป!",
		Color = Color3.fromRGB(168, 132, 255),
		UsesWind = false,
	},
	SkipTurn = {
		Key = "X",
		Label = "ข้ามตา",
		Short = "ข้าม!",
		Color = Color3.fromRGB(178, 192, 212),
		UsesWind = false,
	},
	TwinRocket = {
		Key = "Z",
		Label = "จรวดคู่",
		Short = "คู่!",
		Color = Color3.fromRGB(255, 162, 52),
		UsesWind = true,
	},
	DrillShell = {
		Key = "C",
		Label = "หัวสว่าน",
		Short = "เจาะ!",
		Color = Color3.fromRGB(238, 192, 68),
		UsesWind = true,
	},
	StickyBomb = {
		Key = "V",
		Label = "ระเบิดกาว",
		Short = "หนึบ!",
		Color = Color3.fromRGB(172, 238, 72),
		UsesWind = false,
	},
	MagnetBomb = {
		Key = "N",
		Label = "ระเบิดแม่เหล็ก",
		Short = "ดูด!",
		Color = Color3.fromRGB(198, 92, 255),
		UsesWind = false,
	},
	HammerSlam = {
		Key = "G",
		Label = "ค้อนทุบดิน",
		Short = "ปัง!",
		Color = Color3.fromRGB(235, 128, 62),
		UsesWind = false,
	},
	WindFan = {
		Key = "H",
		Label = "พัดลมยักษ์",
		Short = "ฟู่!",
		Color = Color3.fromRGB(122, 232, 255),
		UsesWind = false,
	},
	PartyBalloon = {
		Key = "J",
		Label = "จานบิน UFO",
		Short = "เอเลี่ยน!",
		Color = Color3.fromRGB(112, 226, 255),
		UsesWind = true,
	},
	BouncyPig = {
		Key = "K",
		Label = "หมูเด้งป่วน",
		Short = "อู๊ด!",
		Color = Color3.fromRGB(255, 152, 188),
		UsesWind = false,
	},
	MeteorRain = {
		Key = "U",
		Label = "ฝนอุกกาบาต",
		Short = "ถล่ม!",
		Color = Color3.fromRGB(255, 92, 52),
		UsesWind = false,
	},
	IceStorm = {
		Key = "I",
		Label = "พายุน้ำแข็ง",
		Short = "หนาว!",
		Color = Color3.fromRGB(112, 218, 255),
		UsesWind = false,
	},
	ThunderBolt = {
		Key = "O",
		Label = "สายฟ้าฟาด",
		Short = "เปรี้ยง!",
		Color = Color3.fromRGB(255, 240, 88),
		UsesWind = false,
	},
	MedCrate = {
		Key = "P",
		Label = "กล่องพยาบาล",
		Short = "ฮีล!",
		Color = Color3.fromRGB(78, 232, 148),
		UsesWind = false,
	},
}

-- Classic categorized item grid data (100% original Boom Squad entries; locked slots preview upcoming phases)
UITheme.ArsenalCategories = {
	{
		Key = "F1",
		Title = "เครื่องยิง",
		Items = {
			{ Id = "Bazooka", Label = "บาซูก้า", Icon = "🚀", Color = Color3.fromRGB(255, 124, 42), Ammo = "∞", Desc = "จรวดตามลม ระเบิดหลุมใหญ่", Unlocked = true },
			{ Id = "HomingRocket", Label = "จรวดล็อกเป้า", Icon = "🎯", Color = Color3.fromRGB(92, 168, 255), Ammo = "∞", Desc = "คลิก1 ล็อกเป้า · คลิก2 ค้างยิง · จรวดเลี้ยวตามเอง", Unlocked = true },
			{ Id = "SkyShell", Label = "กระสุนตกดิ่ง", Icon = "☄", Color = Color3.fromRGB(168, 126, 255), Ammo = "∞", Desc = "ยิงโค้งสูงแล้วแตก 3 ลูกตกดิ่งใส่หัว!", Unlocked = true },
			{ Id = "TwinRocket", Label = "จรวดคู่", Icon = "🚀", Color = Color3.fromRGB(255, 162, 52), Ammo = "∞", Desc = "ปล่อยจรวด 2 ลูกซ้อน กระจายกว้างโดนง่าย", Unlocked = true },
			{ Id = "DrillShell", Label = "หัวสว่าน", Icon = "🪛", Color = Color3.fromRGB(238, 192, 68), Ammo = "∞", Desc = "เจาะทะลุหินเข้าไประเบิดจากด้านใน!", Unlocked = true },
		},
	},
	{
		Key = "F2",
		Title = "ระเบิดขว้าง",
		Items = {
			{ Id = "Grenade", Label = "ระเบิดมือ", Icon = "💣", Color = Color3.fromRGB(92, 196, 86), Ammo = "∞", Desc = "นับ 3 วิ เด้งต่ำจอดแม่น", Unlocked = true },
			{ Id = "ClusterBomb", Label = "ระเบิดพวง", Icon = "🧨", Color = Color3.fromRGB(238, 92, 72), Ammo = "∞", Desc = "นับ 3 วิ แตกกระจายลูกย่อยอีก 5 ลูก!", Unlocked = true },
			{ Id = "RubberBomb", Label = "โมโลตอฟ", Icon = "🔥", Color = Color3.fromRGB(255, 106, 44), Ammo = "∞", Desc = "ขว้างขวดไฟ แตกทันทีเมื่อกระทบพื้น ลามเป็นกองเพลิง!", Unlocked = true },
			{ Id = "StickyBomb", Label = "ระเบิดกาว", Icon = "🟢", Color = Color3.fromRGB(172, 238, 72), Ammo = "∞", Desc = "แปะติดพื้น/ผนัง/ศัตรูทันที นับ 2.2 วิ!", Unlocked = true },
			{ Id = "MagnetBomb", Label = "ระเบิดแม่เหล็ก", Icon = "🧲", Color = Color3.fromRGB(198, 92, 255), Ammo = "∞", Desc = "ดูดศัตรูเข้ามารวมกันก่อนระเบิด!", Unlocked = true },
		},
	},
	{
		Key = "F3",
		Title = "ประชิด",
		Items = {
			{ Id = "Bat", Label = "ไม้ตีปลิว", Icon = "🏏", Color = Color3.fromRGB(236, 176, 58), Ammo = "∞", Desc = "หวดโฮมรัน ตีศัตรูตกน้ำ", Unlocked = true },
			{ Id = "RocketFist", Label = "หมัดจรวด", Icon = "🥊", Color = Color3.fromRGB(255, 108, 64), Ammo = "∞", Desc = "อัปเปอร์คัตจรวด เสยปลิวสูงลิบ!", Unlocked = true },
			{ Id = "Shovel", Label = "พลั่วขุดดิน", Icon = "⛏", Color = Color3.fromRGB(142, 168, 196), Ammo = "∞", Desc = "ขุดอุโมงค์ทะลุหน้าผาตามทิศเล็ง", Unlocked = true },
			{ Id = "HammerSlam", Label = "ค้อนทุบดิน", Icon = "🔨", Color = Color3.fromRGB(235, 128, 62), Ammo = "∞", Desc = "ทุบพื้นยุบเป็นหลุม + คลื่นซัดศัตรูปลิว!", Unlocked = true },
			{ Id = "WindFan", Label = "พัดลมยักษ์", Icon = "🌀", Color = Color3.fromRGB(122, 232, 255), Ammo = "∞", Desc = "เป่าศัตรูปลิวตกน้ำ (0 ดาเมจ แต่ฮาสุด!)", Unlocked = true },
		},
	},
	{
		Key = "F4",
		Title = "ป่วนฮา",
		Items = {
			{ Id = "TurboChicken", Label = "ไก่ติดจรวด", Icon = "🐔", Color = Color3.fromRGB(255, 206, 68), Ammo = "∞", Desc = "บินตามเมาส์ · คลิกซ้ำเพื่อระเบิดทันที!", Unlocked = true },
			{ Id = "RubberDuck", Label = "เป็ดระเบิด", Icon = "🦆", Color = Color3.fromRGB(255, 224, 96), Ammo = "∞", Desc = "เดินดุ๊กดิ๊ก · คลิกซ้ำกดจุดชนวนเอง!", Unlocked = true },
			{ Id = "LandMine", Label = "กับดักระเบิด", Icon = "⚠", Color = Color3.fromRGB(224, 132, 64), Ammo = "∞", Desc = "วางกับระเบิดดักทางเดินศัตรูตรงหน้า", Unlocked = true },
			{ Id = "PartyBalloon", Label = "จานบิน UFO", Icon = "🛸", Color = Color3.fromRGB(112, 226, 255), Ammo = "∞", Desc = "บินไปลอยกลางอากาศ ปล่อยเอเลี่ยน 3 ตัวลงมาต่อยคนใกล้จุดร่อนลง!", Unlocked = true },
			{ Id = "BouncyPig", Label = "หมูเด้งป่วน", Icon = "🐷", Color = Color3.fromRGB(255, 152, 188), Ammo = "∞", Desc = "วิ่งกระโดดข้ามเนินไปบึ้มใส่เป้าหมาย!", Unlocked = true },
		},
	},
	{
		Key = "F5",
		Title = "อัลติ",
		Items = {
			{ Id = "AirDrop", Label = "ฝนระเบิด", Icon = "✈", Color = Color3.fromRGB(240, 88, 82), Ammo = "∞", Desc = "ชี้จุดแล้วคลิก เรียกเครื่องบินทิ้ง 5 ลูก!", Unlocked = true },
			{ Id = "FireRain", Label = "ทะเลเพลิง", Icon = "🔥", Color = Color3.fromRGB(255, 128, 36), Ammo = "∞", Desc = "ชี้จุดแล้วคลิก! ฝนไฟ 7 จุด + หลุมไฟเผา 10/วิ · ติดเผาไหม้!", Unlocked = true },
			{ Id = "MeteorRain", Label = "ฝนอุกกาบาต", Icon = "🌠", Color = Color3.fromRGB(255, 92, 52), Ammo = "∞", Desc = "อุกกาบาต 6 ลูก + หลุมไฟเผา 8/วิ · ติดเผาไหม้!", Unlocked = true },
			{ Id = "IceStorm", Label = "พายุน้ำแข็ง", Icon = "❄", Color = Color3.fromRGB(112, 218, 255), Ammo = "∞", Desc = "ลูกเห็บน้ำแข็ง 6 ก้อนซัดกระเด็น · โดนแล้วแช่แข็ง ข้ามตาถัดไป!", Unlocked = true },
			{ Id = "ThunderBolt", Label = "สายฟ้าฟาด", Icon = "⚡", Color = Color3.fromRGB(255, 240, 88), Ammo = "∞", Desc = "ฟาดฟ้าผ่าทันที + หลุมไหม้เผา 6/วิ · ติดเผาไหม้!", Unlocked = true },
		},
	},
	{
		Key = "F6",
		Title = "อุปกรณ์",
		Items = {
			{ Id = "Grapple", Label = "ตะขอโหน", Icon = "⚓", Color = Color3.fromRGB(84, 214, 186), Ammo = "∞", Desc = "ยิงเกาะหิน · A/D แกว่ง · W/S ดึง-ผ่อน · Space ดีด", Unlocked = true },
			{ Id = "JetBooster", Label = "เจ็ตแพ็ก", Icon = "🛸", Color = Color3.fromRGB(98, 202, 255), Ammo = "∞", Desc = "กดคลิก/Space ค้างบิน · A/D บังคับทิศ", Unlocked = true },
			{ Id = "WarpPad", Label = "วาปฉุกเฉิน", Icon = "🌀", Color = Color3.fromRGB(168, 132, 255), Ammo = "∞", Desc = "ชี้จุดว่างแล้วคลิกเพื่อเทเลพอร์ตทันที", Unlocked = true },
			{ Id = "SkipTurn", Label = "ข้ามตา", Icon = "⏭", Color = Color3.fromRGB(178, 192, 212), Ammo = "∞", Desc = "กดส่งสัญญาณข้ามตา (รอระบบเทิร์น Phase 3)", Unlocked = true },
			{ Id = "MedCrate", Label = "กล่องพยาบาล", Icon = "➕", Color = Color3.fromRGB(78, 232, 148), Ammo = "∞", Desc = "ฟื้นเลือดตัวเอง +30 HP ทันที!", Unlocked = true },
		},
	},
}

-- Special-effect corner badge tags per weapon (single source of truth for ArsenalPanel!)
-- Priority tags requested: "burn" (มีไฟ), "dig" (ขุด/เจาะ), "move" (เคลื่อนที่) + extra special effects
UITheme.WeaponEffectTags = {
	HomingRocket = { "homing" },
	SkyShell = { "split" },
	TwinRocket = { "split" },
	DrillShell = { "dig" },
	ClusterBomb = { "split" },
	StickyBomb = { "stick" },
	MagnetBomb = { "pull" },
	Shovel = { "dig" },
	WindFan = { "push" },
	TurboChicken = { "homing" },
	FireRain = { "burn" },
	MeteorRain = { "burn" },
	IceStorm = { "ice" },
	ThunderBolt = { "burn", "bolt" },
	Grapple = { "move" },
	JetBooster = { "move" },
	WarpPad = { "move" },
	MedCrate = { "heal" },
}

function UITheme.addCorner(parent: Instance, radius: UDim): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
	return c
end

function UITheme.addStroke(parent: Instance, color: Color3, thickness: number, transparency: number?, applyMode: Enum.ApplyStrokeMode?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0.35
	s.ApplyStrokeMode = applyMode or Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function UITheme.addPadding(parent: Instance, px: number, py: number?): UIPadding
	local p = Instance.new("UIPadding")
	local vy = py or px
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.PaddingTop = UDim.new(0, vy)
	p.PaddingBottom = UDim.new(0, vy)
	p.Parent = parent
	return p
end

return UITheme
