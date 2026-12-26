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
	Grenade = {
		Key = "2",
		Label = "ระเบิดมือ",
		Short = "โยน!",
		Color = Color3.fromRGB(92, 196, 86),
		UsesWind = false,
	},
	Bat = {
		Key = "3",
		Label = "ไม้ตีปลิว",
		Short = "หวด!",
		Color = Color3.fromRGB(236, 176, 58),
		UsesWind = false,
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
}

-- Classic categorized item grid data (100% original Boom Squad entries; locked slots preview upcoming phases)
UITheme.ArsenalCategories = {
	{
		Key = "F1",
		Title = "เครื่องยิง",
		Items = {
			{ Id = "Bazooka", Label = "บาซูก้า", Icon = "🚀", Color = Color3.fromRGB(255, 124, 42), Ammo = "∞", Desc = "จรวดตามลม ระเบิดหลุมใหญ่", Unlocked = true },
			{ Id = "HomingRocket", Label = "จรวดล็อกเป้า", Icon = "🎯", Color = Color3.fromRGB(92, 168, 255), Ammo = "-", Desc = "เร็วๆ นี้ · ตามเป้าที่คลิก", Unlocked = false },
			{ Id = "SkyShell", Label = "กระสุนตกดิ่ง", Icon = "☄", Color = Color3.fromRGB(168, 126, 255), Ammo = "-", Desc = "เร็วๆ นี้ · ยิงโค้งสูงแตกกลางอากาศ", Unlocked = false },
		},
	},
	{
		Key = "F2",
		Title = "ระเบิดขว้าง",
		Items = {
			{ Id = "Grenade", Label = "ระเบิดมือ", Icon = "💣", Color = Color3.fromRGB(92, 196, 86), Ammo = "∞", Desc = "นับ 3 วิ เด้งต่ำจอดแม่น", Unlocked = true },
			{ Id = "ClusterBomb", Label = "ระเบิดพวง", Icon = "🧨", Color = Color3.fromRGB(238, 92, 72), Ammo = "-", Desc = "เร็วๆ นี้ · แตกกระจายหลายลูก", Unlocked = false },
			{ Id = "RubberBomb", Label = "ระเบิดเด้งดึ๋ง", Icon = "🔴", Color = Color3.fromRGB(255, 84, 152), Ammo = "-", Desc = "เร็วๆ นี้ · เด้งทะลุซอกแคบ", Unlocked = false },
		},
	},
	{
		Key = "F3",
		Title = "ประชิด",
		Items = {
			{ Id = "Bat", Label = "ไม้ตีปลิว", Icon = "🏏", Color = Color3.fromRGB(236, 176, 58), Ammo = "∞", Desc = "หวดโฮมรัน ตีศัตรูตกน้ำ", Unlocked = true },
			{ Id = "RocketFist", Label = "หมัดจรวด", Icon = "🥊", Color = Color3.fromRGB(255, 108, 64), Ammo = "-", Desc = "เร็วๆ นี้ · อัปเปอร์คัตสุดแรง", Unlocked = false },
			{ Id = "Shovel", Label = "พลั่วขุดดิน", Icon = "⛏", Color = Color3.fromRGB(142, 168, 196), Ammo = "-", Desc = "เร็วๆ นี้ · ขุดทะลุหน้าผา", Unlocked = false },
		},
	},
	{
		Key = "F4",
		Title = "ป่วนฮา",
		Items = {
			{ Id = "TurboChicken", Label = "ไก่ติดจรวด", Icon = "🐔", Color = Color3.fromRGB(255, 206, 68), Ammo = "-", Desc = "เร็วๆ นี้ · บังคับบินชนได้", Unlocked = false },
			{ Id = "RubberDuck", Label = "เป็ดระเบิด", Icon = "🦆", Color = Color3.fromRGB(255, 224, 96), Ammo = "-", Desc = "เร็วๆ นี้ · กดจุดชนวนเอง", Unlocked = false },
			{ Id = "LandMine", Label = "กับดักระเบิด", Icon = "⚠", Color = Color3.fromRGB(224, 132, 64), Ammo = "-", Desc = "เร็วๆ นี้ · วางดักทางเดิน", Unlocked = false },
		},
	},
	{
		Key = "F5",
		Title = "ถล่มพื้นที่",
		Items = {
			{ Id = "AirDrop", Label = "ฝนระเบิด", Icon = "✈", Color = Color3.fromRGB(240, 88, 82), Ammo = "-", Desc = "เร็วๆ นี้ · ทิ้งจากฟากฟ้า", Unlocked = false },
			{ Id = "FireRain", Label = "ทะเลเพลิง", Icon = "🔥", Color = Color3.fromRGB(255, 128, 36), Ammo = "-", Desc = "เร็วๆ นี้ · เผาพื้นต่อเนื่อง", Unlocked = false },
		},
	},
	{
		Key = "F6",
		Title = "อุปกรณ์",
		Items = {
			{ Id = "Grapple", Label = "ตะขอโหน", Icon = "⚓", Color = Color3.fromRGB(84, 214, 186), Ammo = "∞", Desc = "ยิงเกาะหิน · A/D แกว่ง · W/S ดึง-ผ่อน · Space ดีด", Unlocked = true },
			{ Id = "JetBooster", Label = "เจ็ตแพ็ก", Icon = "🛸", Color = Color3.fromRGB(98, 202, 255), Ammo = "∞", Desc = "กดคลิก/Space ค้างบิน · A/D บังคับทิศ", Unlocked = true },
			{ Id = "WarpPad", Label = "วาปฉุกเฉิน", Icon = "🌀", Color = Color3.fromRGB(168, 132, 255), Ammo = "∞", Desc = "ชี้จุดว่างแล้วคลิกเพื่อเทเลพอร์ตทันที", Unlocked = true },
			{ Id = "SkipTurn", Label = "ข้ามตา", Icon = "⏭", Color = Color3.fromRGB(178, 192, 212), Ammo = "-", Desc = "เร็วๆ นี้ · ส่งเทิร์นให้คนถัดไป", Unlocked = false },
		},
	},
}

function UITheme.addCorner(parent: Instance, radius: UDim): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
	return c
end

function UITheme.addStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0.35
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
