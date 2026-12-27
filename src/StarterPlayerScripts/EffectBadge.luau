-- Pure-Roblox geometric vector corner icon badges (ZERO emoji tofu boxes, crisp on every device!)
local EffectBadge = {}

local function mk(parent: Instance, size: UDim2, pos: UDim2, col: Color3, rot: number?, corner: UDim?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = pos
	f.Size = size
	f.BackgroundColor3 = col
	f.BorderSizePixel = 0
	f.Rotation = rot or 0
	f.ZIndex = (parent :: GuiObject).ZIndex + 1
	f.Parent = parent
	if corner then
		local c = Instance.new("UICorner")
		c.CornerRadius = corner
		c.Parent = f
	end
	return f
end

local BADGE_BG: { [string]: { bg: Color3, stroke: Color3 } } = {
	burn = { bg = Color3.fromRGB(224, 62, 22), stroke = Color3.fromRGB(255, 224, 112) },
	dig = { bg = Color3.fromRGB(142, 92, 34), stroke = Color3.fromRGB(255, 212, 118) },
	move = { bg = Color3.fromRGB(24, 152, 204), stroke = Color3.fromRGB(168, 246, 255) },
	ice = { bg = Color3.fromRGB(48, 162, 232), stroke = Color3.fromRGB(218, 248, 255) },
	bolt = { bg = Color3.fromRGB(218, 178, 18), stroke = Color3.fromRGB(255, 252, 168) },
	heal = { bg = Color3.fromRGB(36, 178, 98), stroke = Color3.fromRGB(212, 255, 228) },
	homing = { bg = Color3.fromRGB(48, 108, 224), stroke = Color3.fromRGB(162, 224, 255) },
	split = { bg = Color3.fromRGB(204, 64, 58), stroke = Color3.fromRGB(255, 212, 198) },
	pull = { bg = Color3.fromRGB(132, 62, 208), stroke = Color3.fromRGB(232, 192, 255) },
	stick = { bg = Color3.fromRGB(92, 178, 36), stroke = Color3.fromRGB(228, 255, 162) },
	push = { bg = Color3.fromRGB(38, 174, 192), stroke = Color3.fromRGB(212, 252, 255) },
}

local function drawIconGlyph(badge: Frame, tag: string)
	local pill = UDim.new(1, 0)
	local white = Color3.fromRGB(255, 255, 255)

	if tag == "burn" then
		-- Iconic 2-layer cartoon flame!
		mk(badge, UDim2.fromOffset(9, 10), UDim2.fromScale(0.5, 0.57), Color3.fromRGB(255, 138, 28), 0, pill)
		mk(badge, UDim2.fromOffset(6, 7), UDim2.fromScale(0.5, 0.36), Color3.fromRGB(255, 158, 32), 45, UDim.new(0, 2))
		mk(badge, UDim2.fromOffset(5, 6), UDim2.fromScale(0.5, 0.62), Color3.fromRGB(255, 246, 128), 0, pill)
	elseif tag == "dig" then
		-- Bold downward drill/pickaxe chevron + shaft!
		mk(badge, UDim2.fromOffset(3, 8), UDim2.fromScale(0.5, 0.42), Color3.fromRGB(255, 232, 172), 0, UDim.new(0, 1))
		mk(badge, UDim2.fromOffset(7, 3), UDim2.fromScale(0.39, 0.64), white, 42, UDim.new(0, 1))
		mk(badge, UDim2.fromOffset(7, 3), UDim2.fromScale(0.61, 0.64), white, -42, UDim.new(0, 1))
	elseif tag == "move" then
		-- Crisp double forward arrow (>>) mobility emblem!
		mk(badge, UDim2.fromOffset(6, 2), UDim2.fromScale(0.37, 0.40), white, 42, UDim.new(0, 1))
		mk(badge, UDim2.fromOffset(6, 2), UDim2.fromScale(0.37, 0.60), white, -42, UDim.new(0, 1))
		mk(badge, UDim2.fromOffset(6, 2), UDim2.fromScale(0.63, 0.40), Color3.fromRGB(210, 252, 255), 42, UDim.new(0, 1))
		mk(badge, UDim2.fromOffset(6, 2), UDim2.fromScale(0.63, 0.60), Color3.fromRGB(210, 252, 255), -42, UDim.new(0, 1))
	elseif tag == "ice" then
		-- 3 crossing snowflake crystal bars!
		mk(badge, UDim2.fromOffset(11, 2), UDim2.fromScale(0.5, 0.5), white, 0, UDim.new(0, 1))
		mk(badge, UDim2.fromOffset(11, 2), UDim2.fromScale(0.5, 0.5), white, 60, UDim.new(0, 1))
		mk(badge, UDim2.fromOffset(11, 2), UDim2.fromScale(0.5, 0.5), white, -60, UDim.new(0, 1))
	elseif tag == "bolt" then
		-- Crisp electric lightning bolt!
		mk(badge, UDim2.fromOffset(6, 2.5), UDim2.fromScale(0.52, 0.31), white, -58, UDim.new(0, 1))
		mk(badge, UDim2.fromOffset(6, 2.5), UDim2.fromScale(0.5, 0.5), white, 12, UDim.new(0, 1))
		mk(badge, UDim2.fromOffset(6, 2.5), UDim2.fromScale(0.47, 0.69), white, -58, UDim.new(0, 1))
	elseif tag == "heal" then
		-- Crisp white medical cross (+)
		mk(badge, UDim2.fromOffset(10, 3), UDim2.fromScale(0.5, 0.5), white, 0, UDim.new(0, 1))
		mk(badge, UDim2.fromOffset(3, 10), UDim2.fromScale(0.5, 0.5), white, 0, UDim.new(0, 1))
	elseif tag == "homing" then
		-- Crisp target crosshair ring + dot!
		local ring = mk(badge, UDim2.fromOffset(10, 10), UDim2.fromScale(0.5, 0.5), badge.BackgroundColor3, 0, pill)
		local rs = Instance.new("UIStroke")
		rs.Color = white
		rs.Thickness = 1.6
		rs.Parent = ring
		mk(badge, UDim2.fromOffset(4, 4), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(255, 112, 92), 0, pill)
	elseif tag == "split" then
		-- 3 clustered scatter dots!
		mk(badge, UDim2.fromOffset(4, 4), UDim2.fromScale(0.5, 0.32), Color3.fromRGB(255, 240, 132), 0, pill)
		mk(badge, UDim2.fromOffset(4, 4), UDim2.fromScale(0.32, 0.66), white, 0, pill)
		mk(badge, UDim2.fromOffset(4, 4), UDim2.fromScale(0.68, 0.66), white, 0, pill)
	elseif tag == "pull" then
		-- Magnet inward ring!
		local outer = mk(badge, UDim2.fromOffset(11, 11), UDim2.fromScale(0.5, 0.5), badge.BackgroundColor3, 0, pill)
		local os = Instance.new("UIStroke")
		os.Color = Color3.fromRGB(242, 212, 255)
		os.Thickness = 1.5
		os.Parent = outer
		mk(badge, UDim2.fromOffset(4, 4), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(255, 232, 98), 0, pill)
	elseif tag == "stick" then
		-- Glowing sticky blob drop!
		mk(badge, UDim2.fromOffset(8, 8), UDim2.fromScale(0.5, 0.56), Color3.fromRGB(236, 255, 138), 0, pill)
		mk(badge, UDim2.fromOffset(4, 4), UDim2.fromScale(0.5, 0.32), Color3.fromRGB(236, 255, 138), 0, pill)
	elseif tag == "push" then
		-- Twin wind-gust streaks!
		mk(badge, UDim2.fromOffset(10, 2), UDim2.fromScale(0.47, 0.38), white, 0, pill)
		mk(badge, UDim2.fromOffset(8, 2), UDim2.fromScale(0.55, 0.62), Color3.fromRGB(218, 252, 255), 0, pill)
	end
end

-- Attach compact stack of special-effect icon badges at the TOP-RIGHT corner of any weapon card!
function EffectBadge.attachToCard(card: GuiObject, tags: { string }?, baseZIndex: number)
	if not tags or #tags == 0 then
		return
	end
	local row = Instance.new("Frame")
	row.Name = "EffectBadges"
	row.AnchorPoint = Vector2.new(1, 0)
	row.Position = UDim2.new(1, 2, 0, -3)
	row.Size = UDim2.fromOffset(#tags * 20, 20)
	row.BackgroundTransparency = 1
	row.ZIndex = baseZIndex
	row.Parent = card

	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 2)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row

	for idx, tag in tags do
		local pal = BADGE_BG[tag]
		if pal then
			local b = Instance.new("Frame")
			b.Name = "Badge_" .. tag
			b.LayoutOrder = idx
			b.Size = UDim2.fromOffset(18, 18)
			b.BackgroundColor3 = pal.bg
			b.BorderSizePixel = 0
			b.ZIndex = baseZIndex
			b.Parent = row

			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = b

			local st = Instance.new("UIStroke")
			st.Color = pal.stroke
			st.Thickness = 1.4
			st.Transparency = 0.08
			st.Parent = b

			drawIconGlyph(b, tag)
		end
	end
end

return EffectBadge
