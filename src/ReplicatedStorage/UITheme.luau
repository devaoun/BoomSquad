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
