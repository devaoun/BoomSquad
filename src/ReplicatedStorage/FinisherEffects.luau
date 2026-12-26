-- Single-source-of-truth 3D Finisher & Explosion VFX builder
-- Works identically in BOTH workspace.BoomFX (live match) AND ViewportFrame.WorldModel (modal showcase)!
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyConfig = require(ReplicatedStorage.Shared.LobbyConfig)

local FinisherEffects = {}

local function makeFXPart(parent: Instance, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?, transparency: number?): Part
	local p = Instance.new("Part")
	p.Size = size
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

-- Returns primaryColor, secondaryColor, and a cleanup handle
function FinisherEffects.playWeaponFinisher(
	container: Instance,
	basePos: Vector3,
	finisherSkinId: string,
	opts: { scale: number?, zOffset: number?, isCancelled: (() -> boolean)?, onImpact: ((Color3) -> ())? }?
): (Color3, Color3)
	local sId = finisherSkinId or "w_classic"
	local scale = (opts and opts.scale) or 1.0
	local zOff = (opts and opts.zOffset) or 0
	local isCancelled = opts and opts.isCancelled
	local onImpact = opts and opts.onImpact
	local base = basePos + Vector3.new(0, 0, zOff)

	local pCol = Color3.fromRGB(255, 214, 68)
	local sCol = Color3.fromRGB(255, 118, 42)

	local function S(v: Vector3): Vector3
		return v * scale
	end
	local function V(x: number, y: number, z: number): Vector3
		return Vector3.new(x * scale, y * scale, z * scale)
	end

	local function addPart(size: Vector3, col: Color3, mat: Enum.Material, shape: Enum.PartType?, trans: number?, cf: CFrame): Part
		local p = makeFXPart(container, S(size), col, mat, shape or Enum.PartType.Block, trans or 0)
		p.CFrame = cf
		return p
	end

	local function tw(p: BasePart, info: TweenInfo, props: { [string]: any })
		if not p.Parent then return end
		TweenService:Create(p, info, props):Play()
	end

	local function cleanup(p: BasePart, delaySec: number)
		task.delay(delaySec, function()
			if p.Parent then p:Destroy() end
		end)
	end

	local function fadeAndDestroy(p: BasePart, delaySec: number, durSec: number?)
		task.delay(delaySec, function()
			if not p.Parent or (isCancelled and isCancelled()) then return end
			tw(p, TweenInfo.new(durSec or 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 })
			cleanup(p, (durSec or 0.4) + 0.06)
		end)
	end

	if sId == "w_galaxy" then
		pCol = Color3.fromRGB(98, 242, 255)
		sCol = Color3.fromRGB(168, 86, 255)
		if onImpact then onImpact(pCol) end

		local beam = addPart(Vector3.new(1.8, 130, 1.5), sCol, Enum.Material.Neon, Enum.PartType.Block, 0.12, CFrame.new(base + V(0, 56, -0.3)))
		tw(beam, TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(14, 130, 1.5)), Transparency = 1 })
		cleanup(beam, 1.3)

		local planet = addPart(Vector3.new(2, 2, 2), Color3.fromRGB(58, 34, 128), Enum.Material.Neon, Enum.PartType.Ball, 0, CFrame.new(base + V(0, 6.5, 0.5)))
		tw(planet, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(9.5, 9.5, 9.5)) })
		fadeAndDestroy(planet, 1.15, 0.45)

		for _, tilt in { math.rad(28), math.rad(-22) } do
			local ring = addPart(Vector3.new(0.6, 3, 3), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.02, CFrame.new(base + V(0, 6.5, 0.5)) * CFrame.Angles(tilt, math.rad(90), 0))
			tw(ring, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(0.28, 38, 38)), Transparency = 1 })
			cleanup(ring, 1.2)
		end

		for idx, mInfo in { { Color3.fromRGB(198, 138, 255), 11, 2.2 }, { Color3.fromRGB(255, 248, 158), -11, -1.8 } } do
			local moon = addPart(Vector3.new(3.2 - idx * 0.6, 3.2 - idx * 0.6, 3.2 - idx * 0.6), mInfo[1], Enum.Material.Neon, Enum.PartType.Ball, 0, CFrame.new(base + V(mInfo[2] * 0.2, 6.5, 1.0)))
			tw(moon, TweenInfo.new(0.85, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V(mInfo[2], 6.5 + mInfo[3], 1.2)),
			})
			fadeAndDestroy(moon, 1.1, 0.45)
		end

		for i = 1, 14 do
			local a = (i / 14) * math.pi * 2
			local star = addPart(Vector3.new(4.6, 0.55, 0.55), if i % 2 == 0 then pCol else Color3.fromRGB(255, 248, 168), Enum.Material.Neon, Enum.PartType.Block, 0, CFrame.new(base + V(0, 6.5, 0.6)) * CFrame.Angles(0, 0, a))
			tw(star, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V(math.cos(a) * 28, math.sin(a) * 28 + 6.5, 0.6)) * CFrame.Angles(0, 0, a),
				Size = S(Vector3.new(0.6, 0.15, 0.15)),
				Transparency = 1,
			})
			cleanup(star, 0.8)
		end

	elseif sId == "w_champ_gold" then
		pCol = Color3.fromRGB(255, 212, 42)
		sCol = Color3.fromRGB(255, 76, 62)
		if onImpact then onImpact(pCol) end

		local pillar = addPart(Vector3.new(13, 140, 1.6), Color3.fromRGB(255, 232, 92), Enum.Material.Neon, Enum.PartType.Block, 0.2, CFrame.new(base + V(0, 62, -0.5)))
		tw(pillar, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(1.8, 140, 0.5)), Transparency = 1 })
		cleanup(pillar, 1.55)

		local crestY = 8.5
		local crownBase = addPart(Vector3.new(5.2, 1.6, 2.2), pCol, Enum.Material.Metal, Enum.PartType.Block, 0, CFrame.new(base + V(0, 1.5, 0.6)))
		tw(crownBase, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = CFrame.new(base + V(0, crestY, 0.6)) })
		fadeAndDestroy(crownBase, 1.45, 0.45)

		for _, side in { -1, 1 } do
			local wing = addPart(Vector3.new(7.2, 1.8, 1.0), Color3.fromRGB(255, 224, 78), Enum.Material.Metal, Enum.PartType.Block, 0, CFrame.new(base + V(side * 2.5, 1.5, 0.5)) * CFrame.Angles(0, 0, math.rad(side * 12)))
			tw(wing, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V(side * 6.4, crestY + 1.2, 0.5)) * CFrame.Angles(0, 0, math.rad(side * 28)),
			})
			fadeAndDestroy(wing, 1.45, 0.45)

			local ruby = addPart(Vector3.new(2.2, 2.2, 2.2), sCol, Enum.Material.Neon, Enum.PartType.Ball, 0, CFrame.new(base + V(side * 4.5, crestY + 4.8, 1.0)))
			tw(ruby, TweenInfo.new(0.75, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V(side * 8.2, crestY + 5.6, 1.0)),
			})
			fadeAndDestroy(ruby, 1.4, 0.4)
		end

		for i = -1, 1 do
			local pt = addPart(Vector3.new(1.25, 2.9, 1.25), Color3.fromRGB(255, 240, 118), Enum.Material.Neon, Enum.PartType.Block, 0, CFrame.new(base + V(i * 1.8, 3.2, 0.7)))
			tw(pt, TweenInfo.new(0.52, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = CFrame.new(base + V(i * 1.8, crestY + 2.1, 0.7)) })
			fadeAndDestroy(pt, 1.45, 0.45)
		end

		local halo = addPart(Vector3.new(0.7, 3.5, 3.5), Color3.fromRGB(255, 248, 152), Enum.Material.Neon, Enum.PartType.Cylinder, 0, CFrame.new(base + V(0, crestY + 4.8, 0.6)) * CFrame.Angles(math.rad(14), 0, math.rad(90)))
		tw(halo, TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(0.6, 15.5, 15.5)) })
		fadeAndDestroy(halo, 1.45, 0.45)

		for i = 1, 20 do
			local isRuby = (i % 5 == 0)
			local coin = addPart(if isRuby then Vector3.new(1.6, 1.6, 1.6) else Vector3.new(0.45, 2.4, 2.4), if isRuby then sCol else pCol, if isRuby then Enum.Material.Neon else Enum.Material.Metal, if isRuby then Enum.PartType.Ball else Enum.PartType.Cylinder, 0, CFrame.new(base + V((math.random() - 0.5) * 4, 2, 0.8)) * CFrame.Angles(0, math.rad(90), 0))
			tw(coin, TweenInfo.new(1.1 + math.random() * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V((math.random() - 0.5) * 32, 14 + math.random() * 18, 1.0)) * CFrame.Angles(math.rad(180), math.rad(360), math.rad(90)),
				Transparency = 1,
			})
			cleanup(coin, 1.55)
		end

	elseif sId == "w_golden_bat" then
		pCol = Color3.fromRGB(255, 214, 58)
		sCol = Color3.fromRGB(255, 248, 196)
		if onImpact then onImpact(pCol) end

		local pillar = addPart(Vector3.new(8.0, 120, 1.2), pCol, Enum.Material.Neon, Enum.PartType.Block, 0.25, CFrame.new(base + V(0, 52, -0.4)))
		tw(pillar, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(1.2, 120, 0.4)), Transparency = 1 })
		cleanup(pillar, 1.25)

		for _, side in { -1, 1 } do
			local wing = addPart(Vector3.new(5.6, 1.5, 0.8), pCol, Enum.Material.Metal, Enum.PartType.Block, 0, CFrame.new(base + V(side * 2.0, 2.5, 0.5)) * CFrame.Angles(0, 0, math.rad(side * 10)))
			tw(wing, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V(side * 5.2, 10.5, 0.5)) * CFrame.Angles(0, 0, math.rad(side * 32)),
				Transparency = 1,
			})
			cleanup(wing, 1.15)
		end

		local crown = addPart(Vector3.new(3.8, 1.6, 2.2), pCol, Enum.Material.Metal, Enum.PartType.Cylinder, 0, CFrame.new(base + V(0, 2, 0.6)) * CFrame.Angles(0, 0, math.rad(90)))
		tw(crown, TweenInfo.new(1.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(base + V(0, 14, 0.6)) * CFrame.Angles(0, math.rad(270), math.rad(90)),
			Transparency = 1,
		})
		cleanup(crown, 1.2)

		for i = 1, 12 do
			local coin = addPart(Vector3.new(0.4, 2.0, 2.0), pCol, Enum.Material.Metal, Enum.PartType.Cylinder, 0, CFrame.new(base + V((math.random() - 0.5) * 4, 2, 0.7)) * CFrame.Angles(0, math.rad(90), 0))
			tw(coin, TweenInfo.new(0.95 + math.random() * 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V((math.random() - 0.5) * 24, 10 + math.random() * 14, 0.9)) * CFrame.Angles(math.rad(180), math.rad(360), math.rad(90)),
				Transparency = 1,
			})
			cleanup(coin, 1.35)
		end

	elseif sId == "w_sakura" then
		pCol = Color3.fromRGB(255, 138, 198)
		sCol = Color3.fromRGB(255, 224, 244)
		if onImpact then onImpact(pCol) end

		local flowerCenter = base + V(0, 6.5, 0.6)
		local core = addPart(Vector3.new(1.2, 1.2, 1.2), Color3.fromRGB(255, 242, 138), Enum.Material.Neon, Enum.PartType.Ball, 0, CFrame.new(flowerCenter))
		tw(core, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(3.4, 3.4, 2.2)) })
		fadeAndDestroy(core, 1.15, 0.45)

		for i = 1, 5 do
			local a = (i / 5) * math.pi * 2
			local bigPetal = addPart(Vector3.new(2.2, 0.55, 1.4), pCol, Enum.Material.Neon, Enum.PartType.Block, 0.05, CFrame.new(flowerCenter) * CFrame.Angles(0, 0, a))
			tw(bigPetal, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Size = S(Vector3.new(7.4, 0.85, 4.2)),
				CFrame = CFrame.new(flowerCenter + V(math.cos(a) * 4.5, math.sin(a) * 4.5, 0)) * CFrame.Angles(0, 0, a),
			})
			fadeAndDestroy(bigPetal, 1.15, 0.45)
		end

		for i = 1, 22 do
			local a = (i / 22) * math.pi * 2
			local r = 4 + (i % 4) * 3.4
			local petal = addPart(Vector3.new(2.4, 0.25, 1.35), if i % 2 == 0 then pCol else sCol, Enum.Material.Neon, Enum.PartType.Block, 0.06, CFrame.new(base + V(math.cos(a) * 1.5, 1 + (i % 5), 0.7)) * CFrame.Angles(math.random(), math.random(), a))
			tw(petal, TweenInfo.new(1.35 + math.random() * 0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V(math.cos(a + 2.4) * r * 1.8, 15 + math.sin(a) * 10, 0.7)) * CFrame.Angles(math.rad(220), math.rad(180), a + math.rad(160)),
				Transparency = 1,
			})
			cleanup(petal, 1.8)
		end

	elseif sId == "w_obsidian" then
		pCol = Color3.fromRGB(255, 58, 76)
		sCol = Color3.fromRGB(26, 28, 38)

		local eclipse = addPart(Vector3.new(3, 3, 3), sCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.05, CFrame.new(base + V(0, 4, 0)))
		tw(eclipse, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(20, 20, 12)), Transparency = 1 })
		cleanup(eclipse, 0.9)

		local swordBlade = addPart(Vector3.new(2.2, 18, 0.8), pCol, Enum.Material.Neon, Enum.PartType.Block, 0, CFrame.new(base + V(0, 32, 0.8)))
		local swordGuard = addPart(Vector3.new(8.5, 1.4, 1.4), sCol, Enum.Material.Metal, Enum.PartType.Block, 0, CFrame.new(base + V(0, 39, 0.8)))
		tw(swordBlade, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(base + V(0, 6.5, 0.8)) })
		tw(swordGuard, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(base + V(0, 13.5, 0.8)) })
		task.delay(0.24, function()
			if onImpact and not (isCancelled and isCancelled()) then
				onImpact(pCol)
			end
		end)
		fadeAndDestroy(swordBlade, 1.2, 0.45)
		fadeAndDestroy(swordGuard, 1.2, 0.45)

		for _, side in { -1, 1 } do
			local horn = addPart(Vector3.new(1.5, 8.5, 1.5), sCol, Enum.Material.Metal, Enum.PartType.Block, 0, CFrame.new(base + V(side * 6.5, 1.5, 0.6)) * CFrame.Angles(0, 0, math.rad(-side * 28)))
			tw(horn, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = CFrame.new(base + V(side * 7.8, 5.5, 0.6)) * CFrame.Angles(0, 0, math.rad(-side * 28)) })
			fadeAndDestroy(horn, 1.2, 0.45)
		end

		for _, deg in { 40, -40 } do
			local slash = addPart(Vector3.new(40, 1.8, 0.6), pCol, Enum.Material.Neon, Enum.PartType.Block, 0, CFrame.new(base + V(0, 4.5, 1.1)) * CFrame.Angles(0, 0, math.rad(deg)))
			tw(slash, TweenInfo.new(0.58, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(58, 0.2, 0.2)), Transparency = 1 })
			cleanup(slash, 0.65)
		end

	elseif sId == "w_toxic" then
		pCol = Color3.fromRGB(132, 255, 62)
		sCol = Color3.fromRGB(48, 88, 42)
		if onImpact then onImpact(pCol) end

		local dome = addPart(Vector3.new(3, 3, 3), pCol, Enum.Material.Neon, Enum.PartType.Ball, 0.28, CFrame.new(base + V(0, 2, 0.2)))
		tw(dome, TweenInfo.new(1.0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(28, 28, 14)), Transparency = 1 })
		cleanup(dome, 1.05)

		for _, side in { -1, 1 } do
			local tank = addPart(Vector3.new(6.8, 3.6, 3.6), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.08, CFrame.new(base + V(side * 5.2, 0, 0.6)) * CFrame.Angles(0, 0, math.rad(90)))
			tw(tank, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = CFrame.new(base + V(side * 5.2, 4.6, 0.6)) * CFrame.Angles(0, 0, math.rad(90)) })
			fadeAndDestroy(tank, 1.15, 0.45)
		end

		for i = -1, 1 do
			local spike = addPart(Vector3.new(1.4, 2.0, 1.4), pCol, Enum.Material.Neon, Enum.PartType.Block, 0, CFrame.new(base + V(i * 2.8, 0.5, 0.8)) * CFrame.Angles(0, 0, math.rad(-14 * i)))
			tw(spike, TweenInfo.new(0.38, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(1.6, 12 - math.abs(i) * 3, 1.6)), CFrame = CFrame.new(base + V(i * 2.8, 5.5, 0.8)) * CFrame.Angles(0, 0, math.rad(-14 * i)) })
			fadeAndDestroy(spike, 1.1, 0.4)
		end

		for i = 1, 16 do
			local sz = 2.0 + math.random() * 2.4
			local bub = addPart(Vector3.new(sz, sz, sz), if i % 2 == 0 then pCol else sCol, Enum.Material.Neon, Enum.PartType.Ball, 0.12, CFrame.new(base + V((math.random() - 0.5) * 16, 1, 0.7)))
			tw(bub, TweenInfo.new(1.15 + math.random() * 0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Position = bub.Position + V((math.random() - 0.5) * 8, 20 + math.random() * 10, 0),
				Size = S(Vector3.new(sz * 1.9, sz * 1.9, sz * 1.9)),
				Transparency = 1,
			})
			cleanup(bub, 1.55)
		end

	elseif sId == "w_cyber_set" then
		pCol = Color3.fromRGB(72, 248, 224)
		sCol = Color3.fromRGB(142, 76, 255)
		if onImpact then onImpact(pCol) end

		for _, side in { -1, 1 } do
			local rail = addPart(Vector3.new(2.2, 120, 0.9), pCol, Enum.Material.Neon, Enum.PartType.Block, 0.12, CFrame.new(base + V(side * 4.5, 54, 0)))
			tw(rail, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(0.4, 120, 0.2)), Transparency = 1 })
			cleanup(rail, 1.0)
		end

		for h = 1, 3 do
			local ring = addPart(Vector3.new(0.6, 4, 4), if h % 2 == 0 then sCol else pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.05, CFrame.new(base + V(0, h * 3.8, 0.4)) * CFrame.Angles(0, 0, math.rad(90)))
			tw(ring, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(0.3, 24 + h * 4, 24 + h * 4)), Transparency = 1 })
			cleanup(ring, 0.9)
		end

		for i = 1, 16 do
			local cube = addPart(Vector3.new(2.0, 2.0, 2.0), if i % 2 == 0 then pCol else sCol, Enum.Material.Neon, Enum.PartType.Block, 0.06, CFrame.new(base + V((math.random() - 0.5) * 14, 1, 0.6)))
			tw(cube, TweenInfo.new(0.95 + math.random() * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = cube.CFrame * CFrame.new(V((math.random() - 0.5) * 10, 16 + math.random() * 12, 0)) * CFrame.Angles(math.rad(160), math.rad(160), 0),
				Size = S(Vector3.new(0.3, 0.3, 0.3)),
				Transparency = 1,
			})
			cleanup(cube, 1.3)
		end

	elseif sId == "w_frost_grenade" then
		pCol = Color3.fromRGB(122, 238, 255)
		sCol = Color3.fromRGB(224, 252, 255)
		if onImpact then onImpact(pCol) end

		for i = -3, 3 do
			local h = 20 - math.abs(i) * 2.8
			local spire = addPart(Vector3.new(1.8, 1, 1.6), if i % 2 == 0 then sCol else pCol, Enum.Material.Ice, Enum.PartType.Block, 0.08, CFrame.new(base + V(i * 2.4, 0, 0.6)) * CFrame.Angles(0, 0, math.rad(-i * 11)))
			tw(spire, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Size = S(Vector3.new(2.3, h, 1.9)),
				CFrame = CFrame.new(base + V(i * 2.4, h * 0.45, 0.6)) * CFrame.Angles(0, 0, math.rad(-i * 11)),
			})
			fadeAndDestroy(spire, 1.1, 0.45)
		end
		for i = 1, 12 do
			local a = (i / 12) * math.pi * 2
			local shard = addPart(Vector3.new(1.2, 3.2, 0.8), sCol, Enum.Material.Neon, Enum.PartType.Block, 0.1, CFrame.new(base + V(0, 5, 0.8)) * CFrame.Angles(0, 0, a))
			tw(shard, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V(math.cos(a) * 20, math.sin(a) * 16 + 6, 0.8)) * CFrame.Angles(0, 0, a + math.rad(120)),
				Transparency = 1,
			})
			cleanup(shard, 0.8)
		end

	elseif sId == "w_magma" then
		pCol = Color3.fromRGB(255, 92, 34)
		sCol = Color3.fromRGB(255, 224, 82)
		if onImpact then onImpact(pCol) end

		local geyser = addPart(Vector3.new(6.0, 4, 1.5), pCol, Enum.Material.Neon, Enum.PartType.Block, 0.1, CFrame.new(base + V(0, 2, 0)))
		tw(geyser, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = S(Vector3.new(12.5, 68, 1.5)),
			Position = base + V(0, 34, 0),
			Transparency = 1,
		})
		cleanup(geyser, 0.95)

		for i = -1, 1 do
			local sp = addPart(Vector3.new(3.2, 3, 2.2), if i == 0 then sCol else Color3.fromRGB(56, 36, 34), if i == 0 then Enum.Material.Neon else Enum.Material.Slate, Enum.PartType.Block, 0, CFrame.new(base + V(i * 4.2, 0.5, 0.6)) * CFrame.Angles(0, 0, math.rad(-i * 18)))
			tw(sp, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Size = S(Vector3.new(3.6, if i == 0 then 18 else 13, 2.4)),
				CFrame = CFrame.new(base + V(i * 4.2, if i == 0 then 8 else 5.5, 0.6)) * CFrame.Angles(0, 0, math.rad(-i * 18)),
			})
			fadeAndDestroy(sp, 1.05, 0.45)
		end

		for i = 1, 10 do
			local rock = addPart(Vector3.new(2.0, 2.0, 2.0), if i % 2 == 0 then pCol else sCol, Enum.Material.Neon, Enum.PartType.Ball, 0, CFrame.new(base + V((math.random() - 0.5) * 6, 3, 0.7)))
			tw(rock, TweenInfo.new(0.8 + math.random() * 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = base + V((math.random() - 0.5) * 26, 14 + math.random() * 14, 0.7),
				Size = S(Vector3.new(0.4, 0.4, 0.4)),
				Transparency = 1,
			})
			cleanup(rock, 1.2)
		end

	else
		if onImpact then onImpact(pCol) end
		for i = 1, 10 do
			local a = (i / 10) * math.pi * 2
			local ray = addPart(Vector3.new(3.6, 0.6, 0.6), pCol, Enum.Material.Neon, Enum.PartType.Block, 0, CFrame.new(base + V(0, 2, 0.4)) * CFrame.Angles(0, 0, a))
			tw(ray, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V(math.cos(a) * 18, math.sin(a) * 18 + 2, 0.4)) * CFrame.Angles(0, 0, a),
				Transparency = 1,
			})
			cleanup(ray, 0.6)
		end
	end

	local gRing = addPart(Vector3.new(0.6, 3, 3), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.05, CFrame.new(base + V(0, 0.6, 0.2)) * CFrame.Angles(0, math.rad(90), 0))
	tw(gRing, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = S(Vector3.new(0.2, 34, 34)),
		Transparency = 1,
	})
	cleanup(gRing, 0.8)

	return pCol, sCol
end

-- Play the exact 3D Explosion Skin FX (used inside the Showcase Modal!)
function FinisherEffects.playExplosionPreview(container: Instance, basePos: Vector3, expSkinId: string, scale: number?)
	local sc = scale or 0.72
	local radius = 11 * sc
	local expDef = LobbyConfig.findById(LobbyConfig.EXPLOSION_CATALOG, expSkinId or "exp_classic") or LobbyConfig.EXPLOSION_CATALOG[1]
	local coreCol, midCol, ringCol, smokeCol, sparkCol = expDef.Core, expDef.Mid, expDef.Ring, expDef.Smoke, expDef.Spark

	local core = makeFXPart(container, Vector3.new(2, 2, 2) * sc, coreCol, Enum.Material.Neon, Enum.PartType.Ball, 0)
	core.Position = basePos + Vector3.new(0, 2 * sc, 0)
	TweenService:Create(core, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 2.2, radius * 2.2, radius * 1.4),
		Color = midCol,
		Transparency = 1,
	}):Play()
	task.delay(0.36, function() if core.Parent then core:Destroy() end end)

	local ring = makeFXPart(container, Vector3.new(0.55, 2, 2) * sc, ringCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.06)
	ring.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.4)) * CFrame.Angles(0, math.rad(90), 0)
	TweenService:Create(ring, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.25 * sc, radius * 3.4, radius * 3.4),
		Transparency = 1,
	}):Play()
	task.delay(0.54, function() if ring.Parent then ring:Destroy() end end)

	local smokeLight = smokeCol:Lerp(Color3.fromRGB(235, 240, 248), 0.35)
	for i = 1, 12 do
		local ang = (i / 12) * math.pi * 2
		local puff = makeFXPart(container, Vector3.new(3.2, 3.2, 3.2) * sc, if i % 2 == 0 then smokeCol else smokeLight, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.08)
		puff.Position = basePos + Vector3.new(math.cos(ang) * 1.5 * sc, math.sin(ang) * 1.5 * sc + 2 * sc, 0)
		local targetSz = (8 + (i % 4) * 1.6) * sc
		TweenService:Create(puff, TweenInfo.new(0.85 + (i % 3) * 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = basePos + Vector3.new(math.cos(ang) * radius * 1.2, math.sin(ang) * radius * 1.2 + 4 * sc, 0.2),
			Size = Vector3.new(targetSz, targetSz, targetSz),
			Transparency = 1,
		}):Play()
		task.delay(1.25, function() if puff.Parent then puff:Destroy() end end)
	end

	local eId = expDef.Id
	if eId == "exp_frost" then
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2
			local shard = makeFXPart(container, Vector3.new(0.9, 3.4, 0.9) * sc, if i % 2 == 0 then ringCol else coreCol, Enum.Material.Ice, Enum.PartType.Block, 0.06)
			shard.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3)) * CFrame.Angles(0, 0, ang - math.pi * 0.5)
			TweenService:Create(shard, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 1.9, math.sin(ang) * radius * 1.9 + 2 * sc, 0.3)) * CFrame.Angles(0, math.rad(120), ang - math.pi * 0.5),
				Size = Vector3.new(0.25, 1.0, 0.25) * sc,
				Transparency = 1,
			}):Play()
			task.delay(0.7, function() if shard.Parent then shard:Destroy() end end)
		end
	elseif eId == "exp_toxic" then
		for i = 1, 10 do
			local sz = (1.6 + (i % 3) * 0.8) * sc
			local bub = makeFXPart(container, Vector3.new(sz, sz, sz), if i % 2 == 0 then midCol else coreCol, Enum.Material.Neon, Enum.PartType.Ball, 0.14)
			bub.Position = basePos + Vector3.new((math.random() - 0.5) * radius * 1.4, 2 * sc, 0.2)
			TweenService:Create(bub, TweenInfo.new(0.95, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Position = bub.Position + Vector3.new((math.random() - 0.5) * 4 * sc, radius * 1.5 + 4 * sc, 0),
				Size = Vector3.new(sz * 1.6, sz * 1.6, sz * 1.6),
				Transparency = 1,
			}):Play()
			task.delay(1.0, function() if bub.Parent then bub:Destroy() end end)
		end
	elseif eId == "exp_sakura" then
		for i = 1, 16 do
			local ang = (i / 16) * math.pi * 2
			local petal = makeFXPart(container, Vector3.new(2.2, 0.22, 1.2) * sc, if i % 2 == 0 then midCol else ringCol, Enum.Material.Neon, Enum.PartType.Block, 0.06)
			petal.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3)) * CFrame.Angles(math.random(), math.random(), ang)
			TweenService:Create(petal, TweenInfo.new(1.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 1.8, math.sin(ang) * radius * 1.4 + 3.5 * sc, 0.3)) * CFrame.Angles(math.rad(190), math.rad(140), ang + math.rad(120)),
				Transparency = 1,
			}):Play()
			task.delay(1.12, function() if petal.Parent then petal:Destroy() end end)
		end
	elseif eId == "exp_galaxy" then
		for _, tilt in { math.rad(28), math.rad(-28) } do
			local gRing = makeFXPart(container, Vector3.new(0.38, 2.2, 2.2) * sc, midCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.06)
			gRing.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3)) * CFrame.Angles(tilt, math.rad(90), 0)
			TweenService:Create(gRing, TweenInfo.new(0.62, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.2 * sc, radius * 3.8, radius * 3.8),
				Transparency = 1,
			}):Play()
			task.delay(0.66, function() if gRing.Parent then gRing:Destroy() end end)
		end
		for i = 1, 8 do
			local ang = (i / 8) * math.pi * 2
			local beam = makeFXPart(container, Vector3.new(3.2, 0.42, 0.42) * sc, ringCol, Enum.Material.Neon, Enum.PartType.Block, 0.05)
			beam.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3)) * CFrame.Angles(0, 0, ang)
			TweenService:Create(beam, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 2.1, math.sin(ang) * radius * 2.1 + 2 * sc, 0.3)) * CFrame.Angles(0, 0, ang),
				Transparency = 1,
			}):Play()
			task.delay(0.65, function() if beam.Parent then beam:Destroy() end end)
		end
	elseif eId == "exp_gold" then
		for i = 1, 14 do
			local ang = (i / 14) * math.pi * 2
			local coin = makeFXPart(container, Vector3.new(0.35, 1.9, 1.9) * sc, if i % 2 == 0 then ringCol else coreCol, Enum.Material.Metal, Enum.PartType.Cylinder, 0)
			coin.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3)) * CFrame.Angles(0.3, 0.5, ang)
			TweenService:Create(coin, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 1.75, math.sin(ang) * radius * 1.55 + 4 * sc, 0.5)) * CFrame.Angles(math.rad(190), math.rad(300), ang),
				Transparency = 1,
			}):Play()
			task.delay(1.0, function() if coin.Parent then coin:Destroy() end end)
		end
	end

	for i = 1, 10 do
		local ang = (i / 10) * math.pi * 2 + 0.25
		local sp = makeFXPart(container, Vector3.new(1.2, 0.4, 0.4) * sc, sparkCol, Enum.Material.Neon, Enum.PartType.Block, 0)
		sp.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.2)) * CFrame.Angles(0, 0, ang)
		TweenService:Create(sp, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 1.8, math.sin(ang) * radius * 1.8 + 2 * sc, 0.2)) * CFrame.Angles(0, 0, ang),
			Transparency = 1,
		}):Play()
		task.delay(0.6, function() if sp.Parent then sp:Destroy() end end)
	end
end

-- Stylized Boom Squad dummy target for the Finisher Showcase Modal pedestal
function FinisherEffects.spawnDummyTarget(parent: Instance, basePos: Vector3): Model
	local m = Instance.new("Model")
	m.Name = "ShowcaseDummy"
	local function add(name: string, size: Vector3, col: Color3, offset: Vector3, shape: Enum.PartType?): Part
		local p = makeFXPart(m, size, col, Enum.Material.SmoothPlastic, shape or Enum.PartType.Block, 0)
		p.Name = name
		p.Position = basePos + offset
		return p
	end
	add("Torso", Vector3.new(1.9, 2.0, 1.1), Color3.fromRGB(228, 72, 62), Vector3.new(0, 2.4, 0))
	add("Head", Vector3.new(1.45, 1.45, 1.45), Color3.fromRGB(255, 224, 108), Vector3.new(0, 4.15, 0), Enum.PartType.Ball)
	add("EyeL", Vector3.new(0.24, 0.34, 0.14), Color3.fromRGB(24, 26, 34), Vector3.new(-0.3, 4.25, 0.68), Enum.PartType.Ball)
	add("EyeR", Vector3.new(0.24, 0.34, 0.14), Color3.fromRGB(24, 26, 34), Vector3.new(0.3, 4.25, 0.68), Enum.PartType.Ball)
	add("ArmL", Vector3.new(0.75, 1.8, 0.75), Color3.fromRGB(255, 224, 108), Vector3.new(-1.35, 2.45, 0))
	add("ArmR", Vector3.new(0.75, 1.8, 0.75), Color3.fromRGB(255, 224, 108), Vector3.new(1.35, 2.45, 0))
	add("LegL", Vector3.new(0.85, 1.45, 0.9), Color3.fromRGB(48, 62, 86), Vector3.new(-0.5, 0.72, 0))
	add("LegR", Vector3.new(0.85, 1.45, 0.9), Color3.fromRGB(48, 62, 86), Vector3.new(0.5, 0.72, 0))
	m.Parent = parent
	return m
end

return FinisherEffects
