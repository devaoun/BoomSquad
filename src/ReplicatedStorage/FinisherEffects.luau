-- Single-source-of-truth 3D Finisher & Explosion VFX builder
-- Works identically in BOTH workspace.BoomFX (live match) AND ViewportFrame.WorldModel (modal showcase)!
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyConfig = require(ReplicatedStorage.Shared.LobbyConfig)
local WeaponMeshData = require(ReplicatedStorage.Shared.WeaponMeshData)
local SkinRuntime = require(ReplicatedStorage.Shared.Skins.SkinRuntime)

local FinisherEffects = {}

-- Helper: fade out & destroy every BasePart inside a Blender hero Model
local function fadeAndDestroyModel(mdl: Model, delaySec: number, durSec: number?, isCancelled: (() -> boolean)?)
	task.delay(delaySec, function()
		if not mdl.Parent or (isCancelled and isCancelled()) then return end
		local tInfo = TweenInfo.new(durSec or 0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, d in mdl:GetDescendants() do
			if d:IsA("BasePart") then
				TweenService:Create(d, tInfo, { Transparency = 1 }):Play()
			end
		end
		task.delay((durSec or 0.65) + 0.08, function()
			if mdl.Parent then mdl:Destroy() end
		end)
	end)
end

-- Helper: smoothly tween a Model's Pivot CFrame via temporary CFrameValue (works identically in live match & ViewportFrame!)
local function tweenModelPivot(mdl: Model, targetCF: CFrame, info: TweenInfo, isCancelled: (() -> boolean)?)
	if not mdl.Parent then return end
	local cv = Instance.new("CFrameValue")
	cv.Value = mdl:GetPivot()
	local conn = cv.Changed:Connect(function(v)
		if mdl.Parent and not (isCancelled and isCancelled()) then
			mdl:PivotTo(v)
		end
	end)
	local tw = TweenService:Create(cv, info, { Value = targetCF })
	tw.Completed:Connect(function()
		conn:Disconnect()
		cv:Destroy()
	end)
	tw:Play()
end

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

-- Story-driven 3D Weapon Finishers: EVERY skin performs an unmistakable 3-act action WITH the victim's body!
-- (UFO abducts victim, Blood Moon morphs victim into Wolf, Ice freezes into Snowman, Classic turns into Bomb & BOOM, etc.)
function FinisherEffects.playWeaponFinisher(
	container: Instance,
	basePos: Vector3,
	finisherSkinId: string,
	opts: { scale: number?, zOffset: number?, victimModel: Model?, isCancelled: (() -> boolean)?, onImpact: ((Color3) -> ())? }?
): (Color3, Color3)
	local sId = finisherSkinId or "w_classic"
	local scale = (opts and opts.scale) or 1.0
	local zOff = (opts and opts.zOffset) or 0
	local isCancelled = opts and opts.isCancelled
	local onImpact = opts and opts.onImpact
	local base = basePos + Vector3.new(0, 0, zOff)

	-- Skin System v2: Dedicated multi-act cinematic finisher modules!
	local handledV2, v2Primary, v2Secondary = SkinRuntime.tryPlayFinisher(container, base, sId, opts)
	if handledV2 then
		return v2Primary or Color3.fromRGB(255, 214, 78), v2Secondary or Color3.fromRGB(168, 232, 255)
	end

	local pCol = Color3.fromRGB(255, 214, 68)
	local sCol = Color3.fromRGB(255, 118, 42)

	local function S(v: Vector3): Vector3
		return v * scale
	end
	local function V(x: number, y: number, z: number): Vector3
		return Vector3.new(x * scale, y * scale, z * scale)
	end
	local function cancelled(): boolean
		return isCancelled ~= nil and isCancelled()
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
	local function cleanup(p: Instance, delaySec: number)
		task.delay(delaySec, function()
			if p.Parent then p:Destroy() end
		end)
	end
	local function fadeAndDestroy(p: BasePart, delaySec: number, durSec: number?)
		task.delay(delaySec, function()
			if not p.Parent or cancelled() then return end
			tw(p, TweenInfo.new(durSec or 0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 })
			cleanup(p, (durSec or 0.65) + 0.08)
		end)
	end

	-- Use passed showcase dummy OR spawn a temporary story dummy at `base` for live match kills!
	local ownDummy = false
	local victim = opts and opts.victimModel
	if not victim then
		ownDummy = true
		victim = FinisherEffects.spawnDummyTarget(container, base)
		for _, dp in victim:GetChildren() do
			if dp:IsA("BasePart") then
				dp.Size *= scale
				local off = dp.Position - base
				dp.Position = base + off * scale
			end
		end
	end

	local function moveVictim(offset: Vector3, dur: number, style: Enum.EasingStyle?, fade: boolean?, rotDeg: number?, colorOverride: Color3?, matOverride: Enum.Material?)
		if not victim or not victim.Parent then return end
		local tInfo = TweenInfo.new(dur, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local rad = math.rad(rotDeg or 0)
		for _, dp in victim:GetChildren() do
			if dp:IsA("BasePart") then
				local props: { [string]: any } = {
					CFrame = (dp.CFrame + V(offset.X, offset.Y, offset.Z)) * CFrame.Angles(0, rad, 0),
				}
				if fade then props.Transparency = 1 end
				if colorOverride then props.Color = colorOverride end
				if matOverride then dp.Material = matOverride end
				tw(dp, tInfo, props)
			end
		end
	end

	local function shrinkAndHideVictim(targetPos: Vector3, dur: number)
		if not victim or not victim.Parent then return end
		local tInfo = TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, dp in victim:GetChildren() do
			if dp:IsA("BasePart") then
				tw(dp, tInfo, {
					Position = targetPos,
					Size = S(Vector3.new(0.25, 0.25, 0.25)),
					Transparency = 1,
				})
			end
		end
	end

	if ownDummy and victim then
		cleanup(victim, 6.2)
	end

	local function popBurst(center: Vector3, c1: Color3, c2: Color3, radius: number, count: number, dur: number)
		local core = addPart(Vector3.new(2, 2, 2), c1, Enum.Material.Neon, Enum.PartType.Ball, 0, CFrame.new(center))
		tw(core, TweenInfo.new(dur * 0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = S(Vector3.new(radius * 2.1, radius * 2.1, radius * 1.4)),
			Color = c2,
			Transparency = 1,
		})
		cleanup(core, dur * 0.6)
		local ring = addPart(Vector3.new(0.55, 3, 3), c1, Enum.Material.Neon, Enum.PartType.Cylinder, 0.05, CFrame.new(center) * CFrame.Angles(0, math.rad(90), 0))
		tw(ring, TweenInfo.new(dur * 0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = S(Vector3.new(0.22, radius * 3.0, radius * 3.0)),
			Transparency = 1,
		})
		cleanup(ring, dur * 0.8)
		for i = 1, count do
			local a = (i / count) * math.pi * 2
			local sp = addPart(Vector3.new(2.0, 0.7, 0.7), if i % 2 == 0 then c1 else c2, Enum.Material.Neon, Enum.PartType.Block, 0, CFrame.new(center) * CFrame.Angles(0, 0, a))
			tw(sp, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(center + V(math.cos(a) * radius * 1.6, math.sin(a) * radius * 1.6, 0)) * CFrame.Angles(0, 0, a),
				Transparency = 1,
			})
			cleanup(sp, dur + 0.08)
		end
	end

	-- 1) w_cyber_set: UFO ABDUCTION! (UFO flies in -> tractor beam abducts victim -> warps straight up!)
	if sId == "w_cyber_set" then
		pCol = Color3.fromRGB(88, 255, 204)
		sCol = Color3.fromRGB(168, 92, 255)
		local parkPos = base + V(0, 12.2, 0.4)
		local startPos = parkPos + V(-24, 10, 0)
		local ufoHero = WeaponMeshData.cloneAsset("Fin_UFO", container, 2.7 * scale, true, false)
		if ufoHero then
			ufoHero.Name = "FinisherUFO"
			ufoHero:PivotTo(CFrame.new(startPos))
			cleanup(ufoHero, 5.2)
			tweenModelPivot(ufoHero, CFrame.new(parkPos), TweenInfo.new(0.95, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
			task.delay(0.95, function()
				if cancelled() then return end
				if onImpact then onImpact(pCol) end
				local beam = addPart(Vector3.new(12.2, 5.6, 5.6), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.52, CFrame.new(base + V(0, 6.2, 0.3)) * CFrame.Angles(0, 0, math.rad(90)))
				local beamRing = addPart(Vector3.new(0.4, 6.2, 6.2), Color3.fromRGB(182, 255, 228), Enum.Material.Neon, Enum.PartType.Cylinder, 0.15, CFrame.new(base + V(0, 0.4, 0.4)) * CFrame.Angles(0, 0, math.rad(90)))
				moveVictim(Vector3.new(0, 8.6, 0), 1.65, Enum.EasingStyle.Sine, false, 360)
				task.delay(1.1, function() shrinkAndHideVictim(parkPos - V(0, 0.8, 0), 0.72) end)
				task.delay(2.1, function()
					if cancelled() then return end
					tw(beam, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = S(Vector3.new(12.2, 0.3, 0.3)), Transparency = 1 })
					tw(beamRing, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 })
					cleanup(beam, 0.38); cleanup(beamRing, 0.38)
					task.delay(0.28, function()
						if cancelled() then return end
						tweenModelPivot(ufoHero, CFrame.new(parkPos + V(12, 34, 0)), TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.In), isCancelled)
						fadeAndDestroyModel(ufoHero, 0.25, 0.42, isCancelled)
					end)
				end)
			end)
			return pCol, sCol
		end
		local ufoModel = Instance.new("Model")
		ufoModel.Name = "FinisherUFO"
		local saucerParts: { { p: Part, off: Vector3, cf: CFrame } } = {}
		local function addUFO(size: Vector3, col: Color3, mat: Enum.Material, shape: Enum.PartType, offCF: CFrame, trans: number?)
			local p = makeFXPart(ufoModel, S(size), col, mat, shape, trans or 0)
			p.CFrame = CFrame.new(startPos) * offCF
			table.insert(saucerParts, { p = p, off = offCF.Position, cf = offCF })
		end
		addUFO(Vector3.new(1.5, 9.2, 9.2), Color3.fromRGB(158, 174, 204), Enum.Material.Metal, Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
		addUFO(Vector3.new(1.1, 10.0, 10.0), Color3.fromRGB(58, 66, 86), Enum.Material.Metal, Enum.PartType.Cylinder, CFrame.new(V(0, -0.35, 0)) * CFrame.Angles(0, 0, math.rad(90)))
		addUFO(Vector3.new(4.2, 3.8, 4.2), Color3.fromRGB(92, 242, 255), Enum.Material.Glass, Enum.PartType.Ball, CFrame.new(V(0, 1.35, 0)), 0.22)
		addUFO(Vector3.new(1.65, 1.95, 1.45), Color3.fromRGB(102, 242, 118), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(V(0, 1.55, 0)))
		addUFO(Vector3.new(0.45, 0.72, 0.25), Color3.fromRGB(14, 18, 24), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(V(-0.36, 1.68, 0.65)))
		addUFO(Vector3.new(0.45, 0.72, 0.25), Color3.fromRGB(14, 18, 24), Enum.Material.SmoothPlastic, Enum.PartType.Ball, CFrame.new(V(0.36, 1.68, 0.65)))
		for i = 0, 5 do
			local a = (i / 6) * math.pi * 2
			local lc = if i % 2 == 0 then Color3.fromRGB(98, 255, 198) else Color3.fromRGB(255, 224, 72)
			addUFO(Vector3.new(0.95, 0.95, 0.95), lc, Enum.Material.Neon, Enum.PartType.Ball, CFrame.new(V(math.cos(a) * 4.7, -0.1, math.sin(a) * 4.7)))
		end
		ufoModel.Parent = container
		cleanup(ufoModel, 5.2)

		-- Act 1: UFO flies in smoothly!
		for _, rec in saucerParts do
			tw(rec.p, TweenInfo.new(0.95, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(parkPos) * CFrame.new(rec.cf.Position * scale) * (rec.cf - rec.cf.Position),
			})
		end
		-- Act 2: Tractor beam drops -> Victim floats up spinning into saucer!
		task.delay(0.95, function()
			if cancelled() then return end
			if onImpact then onImpact(pCol) end
			local beam = addPart(Vector3.new(12.2, 5.6, 5.6), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.52, CFrame.new(base + V(0, 6.2, 0.3)) * CFrame.Angles(0, 0, math.rad(90)))
			local beamRing = addPart(Vector3.new(0.4, 6.2, 6.2), Color3.fromRGB(182, 255, 228), Enum.Material.Neon, Enum.PartType.Cylinder, 0.15, CFrame.new(base + V(0, 0.4, 0.4)) * CFrame.Angles(0, 0, math.rad(90)))
			moveVictim(Vector3.new(0, 8.6, 0), 1.65, Enum.EasingStyle.Sine, false, 360)
			task.delay(1.1, function()
				shrinkAndHideVictim(parkPos - V(0, 0.8, 0), 0.72)
			end)
			-- Close beam & UFO blasts straight up into space!
			task.delay(2.1, function()
				if cancelled() then return end
				tw(beam, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = S(Vector3.new(12.2, 0.3, 0.3)), Transparency = 1 })
				tw(beamRing, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 })
				cleanup(beam, 0.38); cleanup(beamRing, 0.38)
				task.delay(0.28, function()
					if cancelled() then return end
					for _, rec in saucerParts do
						tw(rec.p, TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
							CFrame = CFrame.new(parkPos + V(12, 34, 0)) * CFrame.new(rec.cf.Position * scale) * (rec.cf - rec.cf.Position),
							Transparency = 1,
						})
					end
				end)
			end)
		end)

	-- 2) w_obsidian: BLOOD MOON WOLF! (Blood moon rises -> shadow wraps victim -> victim morphs into howling wolf!)
	elseif sId == "w_obsidian" then
		pCol = Color3.fromRGB(255, 58, 76)
		sCol = Color3.fromRGB(24, 24, 34)
		if onImpact then onImpact(pCol) end

		local moon = addPart(Vector3.new(0.9, 2, 2), Color3.fromRGB(238, 48, 66), Enum.Material.Neon, Enum.PartType.Cylinder, 0.1, CFrame.new(base + V(0, 3.5, -1.2)) * CFrame.Angles(0, math.rad(90), 0))
		tw(moon, TweenInfo.new(1.1, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = S(Vector3.new(0.9, 13.5, 13.5)),
			CFrame = CFrame.new(base + V(0, 9.2, -1.2)) * CFrame.Angles(0, math.rad(90), 0),
		})
		fadeAndDestroy(moon, 3.8, 0.9)

		-- Swirling shadow cloud hides victim & morphs them into a fierce shadow wolf!
		moveVictim(Vector3.new(0, 1.2, 0), 0.75, Enum.EasingStyle.Quad, true, 0, Color3.fromRGB(24, 22, 32))
		for i = 1, 8 do
			local a = (i / 8) * math.pi * 2
			local sm = addPart(Vector3.new(3.2, 3.2, 3.2), sCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.15, CFrame.new(base + V(math.cos(a) * 1.4, 2.5 + math.sin(a) * 1.2, 0.5)))
			tw(sm, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = S(Vector3.new(6.8, 6.8, 6.8)),
				Position = base + V(math.cos(a) * 3.8, 4.0 + math.sin(a) * 3.2, 0.5),
				Transparency = 1,
			})
			cleanup(sm, 1.5)
		end

		-- Fierce 3D Wolf Head rises & tilts back howling at the Blood Moon!
		task.delay(0.55, function()
			if cancelled() then return end
			local wolfCenter = base + V(0, 4.2, 0.6)
			local wolfHero = WeaponMeshData.cloneAsset("Fin_Wolf", container, 3.0 * scale, true, false)
			if wolfHero then
				wolfHero:PivotTo(CFrame.new(wolfCenter - V(0, 3.2, 0)))
				tweenModelPivot(wolfHero, CFrame.new(wolfCenter), TweenInfo.new(0.75, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
				for h = 1, 3 do
					task.delay(0.65 + h * 0.42, function()
						if cancelled() then return end
						local howl = addPart(Vector3.new(0.4, 2, 2), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.12, CFrame.new(wolfCenter + V(4.8, 4.8, 0.4)) * CFrame.Angles(0, math.rad(90), 0))
						tw(howl, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(0.2, 16, 16)), Transparency = 1 })
						cleanup(howl, 0.9)
					end)
				end
				fadeAndDestroyModel(wolfHero, 3.05, 0.85, isCancelled)
				return
			end
			local wolfParts: { Part } = {}
			local function addW(size: Vector3, col: Color3, mat: Enum.Material, offCF: CFrame, shape: Enum.PartType?)
				local p = addPart(Vector3.new(0.4, 0.4, 0.4), col, mat, shape or Enum.PartType.Block, 0, CFrame.new(wolfCenter) * CFrame.new(offCF.Position * scale) * (offCF - offCF.Position))
				tw(p, TweenInfo.new(0.75, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(size) })
				table.insert(wolfParts, p)
			end
			addW(Vector3.new(4.2, 5.2, 3.4), sCol, Enum.Material.Slate, CFrame.new(0, -0.8, 0) * CFrame.Angles(0, 0, math.rad(-10)))
			addW(Vector3.new(4.6, 3.6, 3.8), sCol, Enum.Material.Slate, CFrame.new(0.6, 2.2, 0.2) * CFrame.Angles(0, 0, math.rad(28)))
			addW(Vector3.new(4.2, 1.7, 2.6), sCol, Enum.Material.Slate, CFrame.new(3.2, 3.5, 0.2) * CFrame.Angles(0, 0, math.rad(34)))
			addW(Vector3.new(1.5, 2.8, 1.1), sCol, Enum.Material.Slate, CFrame.new(-1.1, 4.4, -1.0) * CFrame.Angles(0, 0, math.rad(14)))
			addW(Vector3.new(1.5, 2.8, 1.1), sCol, Enum.Material.Slate, CFrame.new(-0.5, 4.6, 1.4) * CFrame.Angles(0, 0, math.rad(22)))
			addW(Vector3.new(0.95, 0.55, 0.95), pCol, Enum.Material.Neon, CFrame.new(1.6, 2.9, 1.95), Enum.PartType.Ball)
			addW(Vector3.new(0.95, 0.55, 0.95), pCol, Enum.Material.Neon, CFrame.new(1.6, 2.9, -1.55), Enum.PartType.Ball)
			-- Crisp white fangs!
			addW(Vector3.new(0.45, 0.95, 0.45), Color3.fromRGB(248, 248, 255), Enum.Material.SmoothPlastic, CFrame.new(3.6, 2.6, 0.95))
			addW(Vector3.new(0.45, 0.95, 0.45), Color3.fromRGB(248, 248, 255), Enum.Material.SmoothPlastic, CFrame.new(3.6, 2.6, -0.55))

			-- Howl sonic rings radiating from wolf snout!
			for h = 1, 3 do
				task.delay(0.65 + h * 0.42, function()
					if cancelled() then return end
					local howl = addPart(Vector3.new(0.4, 2, 2), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.12, CFrame.new(wolfCenter + V(4.8, 4.8, 0.4)) * CFrame.Angles(0, math.rad(90), 0))
					tw(howl, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(0.2, 16, 16)), Transparency = 1 })
					cleanup(howl, 0.9)
				end)
			end
			for _, wp in wolfParts do
				fadeAndDestroy(wp, 3.05, 0.85)
			end
		end)

	-- 3) w_classic: CARTOON BOMB! (Victim floats up -> turns into giant black bomb with burning fuse -> BOOM!)
	elseif sId == "w_classic" then
		pCol = Color3.fromRGB(255, 198, 48)
		sCol = Color3.fromRGB(255, 86, 36)
		local bCenter = base + V(0, 5.2, 0.5)
		shrinkAndHideVictim(bCenter, 0.55)
		task.delay(0.45, function()
			if cancelled() then return end
			local bombHero = WeaponMeshData.cloneAsset("Fin_CartoonBomb", container, 2.35 * scale, true, false)
			if bombHero then
				bombHero:PivotTo(CFrame.new(bCenter - V(0, 1.5, 0)))
				tweenModelPivot(bombHero, CFrame.new(bCenter), TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
				task.delay(0.62, function()
					if cancelled() then return end
					for _, d in bombHero:GetDescendants() do
						if d:IsA("MeshPart") and d.Name:find("_Primary") then
							TweenService:Create(d, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = Color3.fromRGB(238, 68, 42) }):Play()
						end
					end
					tweenModelPivot(bombHero, CFrame.new(bCenter) * CFrame.Angles(0, 0, math.rad(14)), TweenInfo.new(0.58, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), isCancelled)
				end)
				task.delay(1.25, function()
					if cancelled() then return end
					bombHero:Destroy()
					if onImpact then onImpact(pCol) end
					popBurst(bCenter, pCol, sCol, 10, 12, 0.85)
				end)
				return
			end
			local bomb = addPart(Vector3.new(1.5, 1.5, 1.5), Color3.fromRGB(28, 32, 42), Enum.Material.Metal, Enum.PartType.Ball, 0, CFrame.new(bCenter))
			local cap = addPart(Vector3.new(1.2, 0.9, 1.2), Color3.fromRGB(92, 98, 112), Enum.Material.Metal, Enum.PartType.Cylinder, 0, CFrame.new(bCenter + V(0, 2.3, 0)) * CFrame.Angles(0, 0, math.rad(90)))
			local fuse = addPart(Vector3.new(0.45, 2.1, 0.45), Color3.fromRGB(224, 192, 128), Enum.Material.SmoothPlastic, Enum.PartType.Block, 0, CFrame.new(bCenter + V(0.5, 3.3, 0)) * CFrame.Angles(0, 0, math.rad(-24)))
			local spark = addPart(Vector3.new(1.4, 1.4, 1.4), Color3.fromRGB(255, 224, 72), Enum.Material.Neon, Enum.PartType.Ball, 0, CFrame.new(bCenter + V(1.0, 4.1, 0.2)))
			tw(bomb, TweenInfo.new(0.95, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(5.2, 5.2, 5.2)) })
			tw(cap, TweenInfo.new(0.95, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(1.5, 2.2, 2.2)) })
			task.delay(0.55, function()
				if cancelled() then return end
				tw(bomb, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = S(Vector3.new(6.8, 6.8, 6.8)), Color = Color3.fromRGB(238, 68, 42) })
				tw(spark, TweenInfo.new(0.55, Enum.EasingStyle.Linear), { Position = bCenter + V(0.2, 2.9, 0.2), Size = S(Vector3.new(2.1, 2.1, 2.1)) })
			end)
			task.delay(1.25, function()
				if cancelled() then return end
				bomb:Destroy(); cap:Destroy(); fuse:Destroy(); spark:Destroy()
				if onImpact then onImpact(pCol) end
				popBurst(bCenter, pCol, sCol, 10, 12, 0.85)
			end)
		end)

	-- 4) w_frost_grenade: FROST SNOWMAN! (Ice cube freezes victim -> shatters -> cute 3D Snowman!)
	elseif sId == "w_frost_grenade" then
		pCol = Color3.fromRGB(118, 232, 255)
		sCol = Color3.fromRGB(242, 250, 255)
		if onImpact then onImpact(pCol) end

		local cube = addPart(Vector3.new(5.8, 6.8, 5.2), Color3.fromRGB(132, 232, 255), Enum.Material.Glass, Enum.PartType.Block, 0.35, CFrame.new(base + V(0, 14, 0.5)))
		tw(cube, TweenInfo.new(0.32, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { CFrame = CFrame.new(base + V(0, 3.2, 0.5)) })
		moveVictim(Vector3.new(0, 0, 0), 0.35, Enum.EasingStyle.Quad, false, 0, Color3.fromRGB(192, 240, 255), Enum.Material.Ice)

		task.delay(0.85, function()
			if cancelled() then return end
			tw(cube, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(7.8, 7.8, 7.8)), Transparency = 1 })
			cleanup(cube, 0.32)
			shrinkAndHideVictim(base + V(0, 2.8, 0.5), 0.18)

			-- Cute unmistakable 3D Snowman pops in!
			local smHero = WeaponMeshData.cloneAsset("Fin_Snowman", container, 2.35 * scale, true, false)
			if smHero then
				smHero:PivotTo(CFrame.new(base + V(0, 1.8, 0.5)))
				tweenModelPivot(smHero, CFrame.new(base + V(0, 4.1, 0.5)), TweenInfo.new(0.46, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
				fadeAndDestroyModel(smHero, 2.3, 0.72, isCancelled)
				return
			end
			local smParts: { Part } = {}
			local function addSM(size: Vector3, col: Color3, mat: Enum.Material, off: Vector3, shape: Enum.PartType?, rot: CFrame?)
				local p = addPart(Vector3.new(0.2, 0.2, 0.2), col, mat, shape or Enum.PartType.Ball, 0, CFrame.new(base + V(off.X, off.Y, off.Z)) * (rot or CFrame.new()))
				tw(p, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(size) })
				table.insert(smParts, p)
			end
			addSM(Vector3.new(4.2, 3.6, 4.2), sCol, Enum.Material.SmoothPlastic, Vector3.new(0, 1.6, 0.5))
			addSM(Vector3.new(3.1, 2.8, 3.1), sCol, Enum.Material.SmoothPlastic, Vector3.new(0, 4.0, 0.5))
			addSM(Vector3.new(2.3, 2.3, 2.3), sCol, Enum.Material.SmoothPlastic, Vector3.new(0, 6.0, 0.5))
			-- Red scarf, orange carrot nose, coal eyes, black top hat!
			addSM(Vector3.new(0.75, 2.9, 2.9), Color3.fromRGB(238, 56, 52), Enum.Material.SmoothPlastic, Vector3.new(0, 5.05, 0.5), Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
			addSM(Vector3.new(1.5, 0.52, 0.52), Color3.fromRGB(255, 132, 32), Enum.Material.SmoothPlastic, Vector3.new(0, 6.0, 1.9), Enum.PartType.Block, CFrame.Angles(0, math.rad(90), 0))
			addSM(Vector3.new(0.42, 0.42, 0.42), Color3.fromRGB(24, 26, 34), Enum.Material.SmoothPlastic, Vector3.new(-0.48, 6.38, 1.5))
			addSM(Vector3.new(0.42, 0.42, 0.42), Color3.fromRGB(24, 26, 34), Enum.Material.SmoothPlastic, Vector3.new(0.48, 6.38, 1.5))
			addSM(Vector3.new(0.32, 3.0, 3.0), Color3.fromRGB(32, 36, 46), Enum.Material.SmoothPlastic, Vector3.new(0, 7.15, 0.5), Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
			addSM(Vector3.new(1.85, 1.85, 1.85), Color3.fromRGB(32, 36, 46), Enum.Material.SmoothPlastic, Vector3.new(0, 8.15, 0.5), Enum.PartType.Cylinder, CFrame.Angles(0, 0, math.rad(90)))
			for _, sp in smParts do
				fadeAndDestroy(sp, 2.3, 0.72)
			end
		end)

	-- 5) w_sakura: FLOATING SAKURA LANTERN! (Victim tucked inside glowing Japanese paper lantern -> floats up!)
	elseif sId == "w_sakura" then
		pCol = Color3.fromRGB(255, 128, 182)
		sCol = Color3.fromRGB(255, 232, 246)
		if onImpact then onImpact(pCol) end

		local lStart = base + V(0, 4.0, 0.5)
		shrinkAndHideVictim(lStart, 0.65)
		local lanternHero = WeaponMeshData.cloneAsset("Fin_SakuraLantern", container, 2.05 * scale, true, false)
		if lanternHero then
			lanternHero:PivotTo(CFrame.new(lStart))
			tweenModelPivot(lanternHero, CFrame.new(lStart + V(0, 14.5, 0)), TweenInfo.new(3.8, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), isCancelled)
			fadeAndDestroyModel(lanternHero, 3.2, 0.85, isCancelled)
		else
			local lanternParts: { { p: Part, off: Vector3 } } = {}
			local function addL(size: Vector3, col: Color3, mat: Enum.Material, shape: Enum.PartType, off: Vector3, rot: CFrame?)
				local p = addPart(size, col, mat, shape, 0, CFrame.new(lStart + V(off.X, off.Y, off.Z)) * (rot or CFrame.new()))
				table.insert(lanternParts, { p = p, off = off })
			end
			addL(Vector3.new(4.2, 5.2, 4.2), Color3.fromRGB(255, 148, 188), Enum.Material.Neon, Enum.PartType.Ball, Vector3.zero)
			addL(Vector3.new(0.65, 2.8, 2.8), Color3.fromRGB(38, 30, 38), Enum.Material.Metal, Enum.PartType.Cylinder, Vector3.new(0, 2.55, 0), CFrame.Angles(0, 0, math.rad(90)))
			addL(Vector3.new(0.65, 2.4, 2.4), Color3.fromRGB(38, 30, 38), Enum.Material.Metal, Enum.PartType.Cylinder, Vector3.new(0, -2.55, 0), CFrame.Angles(0, 0, math.rad(90)))
			addL(Vector3.new(0.42, 2.2, 0.42), Color3.fromRGB(255, 214, 72), Enum.Material.Neon, Enum.PartType.Block, Vector3.new(0, -3.6, 0))
			for _, rec in lanternParts do
				tw(rec.p, TweenInfo.new(3.8, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
					Position = lStart + V(rec.off.X, rec.off.Y + 14.5, rec.off.Z),
				})
				fadeAndDestroy(rec.p, 3.2, 0.85)
			end
		end
		for i = 1, 20 do
			local a = (i / 20) * math.pi * 2
			local petal = addPart(Vector3.new(2.2, 0.25, 1.3), if i % 2 == 0 then pCol else sCol, Enum.Material.Neon, Enum.PartType.Block, 0.08, CFrame.new(base + V(math.cos(a) * 2.5, 1 + (i % 5), 0.7)) * CFrame.Angles(math.random(), math.random(), a))
			tw(petal, TweenInfo.new(3.0 + math.random() * 1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(base + V(math.cos(a + 2.2) * 14, 18 + math.sin(a) * 6, 0.7)) * CFrame.Angles(math.rad(240), math.rad(190), a + math.rad(180)),
				Transparency = 1,
			})
			cleanup(petal, 4.2)
		end

	-- 6) w_toxic: ACID LAB TANK! (Glass containment tank drops -> green acid fills up -> victim melts into slime!)
	elseif sId == "w_toxic" then
		pCol = Color3.fromRGB(132, 255, 62)
		sCol = Color3.fromRGB(48, 62, 52)
		if onImpact then onImpact(pCol) end

		local tankHero = WeaponMeshData.cloneAsset("Fin_AcidTank", container, 2.45 * scale, true, false)
		if tankHero then
			tankHero:PivotTo(CFrame.new(base + V(0, 14, 0.5)))
			tweenModelPivot(tankHero, CFrame.new(base + V(0, 3.8, 0.5)), TweenInfo.new(0.32, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), isCancelled)
			task.delay(0.35, function()
				if cancelled() then return end
				moveVictim(Vector3.new(0, -1.6, 0), 1.35, Enum.EasingStyle.Quad, true, 0, pCol, Enum.Material.Neon)
				for i = 1, 12 do
					task.delay(i * 0.16, function()
						if cancelled() then return end
						local b = addPart(Vector3.new(1.1, 1.1, 1.1), pCol, Enum.Material.Neon, Enum.PartType.Ball, 0.15, CFrame.new(base + V((math.random() - 0.5) * 3.6, 1.5, 0.6)))
						tw(b, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Position = b.Position + V(0, 6.2, 0), Transparency = 1 })
						cleanup(b, 1.15)
					end)
				end
			end)
			fadeAndDestroyModel(tankHero, 3.3, 0.85, isCancelled)
			return pCol, sCol
		end
		local tankH = 7.4
		local glass = addPart(Vector3.new(tankH, 5.2, 5.2), Color3.fromRGB(168, 255, 206), Enum.Material.Glass, Enum.PartType.Cylinder, 0.55, CFrame.new(base + V(0, 14, 0.5)) * CFrame.Angles(0, 0, math.rad(90)))
		local capT = addPart(Vector3.new(0.85, 5.7, 5.7), sCol, Enum.Material.Metal, Enum.PartType.Cylinder, 0, CFrame.new(base + V(0, 17.8, 0.5)) * CFrame.Angles(0, 0, math.rad(90)))
		local capB = addPart(Vector3.new(0.85, 5.7, 5.7), sCol, Enum.Material.Metal, Enum.PartType.Cylinder, 0, CFrame.new(base + V(0, 10.2, 0.5)) * CFrame.Angles(0, 0, math.rad(90)))
		tw(glass, TweenInfo.new(0.32, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { CFrame = CFrame.new(base + V(0, 3.8, 0.5)) * CFrame.Angles(0, 0, math.rad(90)) })
		tw(capT, TweenInfo.new(0.32, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { CFrame = CFrame.new(base + V(0, 7.6, 0.5)) * CFrame.Angles(0, 0, math.rad(90)) })
		tw(capB, TweenInfo.new(0.32, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { CFrame = CFrame.new(base + V(0, 0.2, 0.5)) * CFrame.Angles(0, 0, math.rad(90)) })

		local acid = addPart(Vector3.new(0.3, 4.75, 4.75), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.25, CFrame.new(base + V(0, 0.55, 0.5)) * CFrame.Angles(0, 0, math.rad(90)))
		task.delay(0.35, function()
			if cancelled() then return end
			tw(acid, TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = S(Vector3.new(6.6, 4.75, 4.75)),
				CFrame = CFrame.new(base + V(0, 3.8, 0.5)) * CFrame.Angles(0, 0, math.rad(90)),
			})
			moveVictim(Vector3.new(0, -1.6, 0), 1.35, Enum.EasingStyle.Quad, true, 0, pCol, Enum.Material.Neon)
			for i = 1, 12 do
				task.delay(i * 0.16, function()
					if cancelled() then return end
					local b = addPart(Vector3.new(1.1, 1.1, 1.1), pCol, Enum.Material.Neon, Enum.PartType.Ball, 0.15, CFrame.new(base + V((math.random() - 0.5) * 3.6, 1.5, 0.6)))
					tw(b, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Position = b.Position + V(0, 6.2, 0), Transparency = 1 })
					cleanup(b, 1.15)
				end)
			end
		end)
		fadeAndDestroy(glass, 3.3, 0.85)
		fadeAndDestroy(capT, 3.3, 0.85)
		fadeAndDestroy(capB, 3.3, 0.85)
		fadeAndDestroy(acid, 3.3, 0.85)

	-- 7) w_magma: VOLCANO ERUPTION! (Volcano cone rises around victim -> erupts launching victim sky-high!)
	elseif sId == "w_magma" then
		pCol = Color3.fromRGB(255, 92, 34)
		sCol = Color3.fromRGB(255, 224, 82)
		if onImpact then onImpact(pCol) end

		local volHero = WeaponMeshData.cloneAsset("Fin_Volcano", container, 2.55 * scale, true, false)
		if volHero then
			volHero:PivotTo(CFrame.new(base + V(0, -0.8, 0.4)))
			tweenModelPivot(volHero, CFrame.new(base + V(0, 2.8, 0.4)), TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
			fadeAndDestroyModel(volHero, 2.5, 0.72, isCancelled)
		else
			local cBot = addPart(Vector3.new(1.0, 9.2, 7.2), Color3.fromRGB(58, 38, 34), Enum.Material.Slate, Enum.PartType.Cylinder, 0, CFrame.new(base + V(0, 0.5, 0.4)) * CFrame.Angles(0, 0, math.rad(90)))
			local cTop = addPart(Vector3.new(1.0, 5.4, 4.8), Color3.fromRGB(72, 42, 34), Enum.Material.Slate, Enum.PartType.Cylinder, 0, CFrame.new(base + V(0, 1.0, 0.4)) * CFrame.Angles(0, 0, math.rad(90)))
			local rim = addPart(Vector3.new(0.6, 4.2, 4.2), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.05, CFrame.new(base + V(0, 1.2, 0.4)) * CFrame.Angles(0, 0, math.rad(90)))
			tw(cBot, TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(3.6, 9.2, 7.2)), CFrame = CFrame.new(base + V(0, 1.8, 0.4)) * CFrame.Angles(0, 0, math.rad(90)) })
			tw(cTop, TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(3.2, 5.4, 4.8)), CFrame = CFrame.new(base + V(0, 4.2, 0.4)) * CFrame.Angles(0, 0, math.rad(90)) })
			tw(rim, TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = CFrame.new(base + V(0, 5.8, 0.4)) * CFrame.Angles(0, 0, math.rad(90)) })
			fadeAndDestroy(cBot, 2.5, 0.72)
			fadeAndDestroy(cTop, 2.5, 0.72)
			fadeAndDestroy(rim, 2.5, 0.72)
		end

		task.delay(0.75, function()
			if cancelled() then return end
			moveVictim(Vector3.new(0, 16, 0), 0.95, Enum.EasingStyle.Quad, true, 540, pCol, Enum.Material.Neon)
			local geyser = addPart(Vector3.new(3.2, 4.0, 2.2), pCol, Enum.Material.Neon, Enum.PartType.Block, 0.08, CFrame.new(base + V(0, 6.2, 0.4)))
			tw(geyser, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = S(Vector3.new(5.2, 24, 2.2)), Position = base + V(0, 15.5, 0.4), Transparency = 1 })
			cleanup(geyser, 1.2)
			for i = 1, 10 do
				local rk = addPart(Vector3.new(1.8, 1.8, 1.8), if i % 2 == 0 then pCol else sCol, Enum.Material.Neon, Enum.PartType.Ball, 0, CFrame.new(base + V(0, 5.8, 0.5)))
				tw(rk, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = base + V((math.random() - 0.5) * 20, 14 + math.random() * 10, 0.5),
					Transparency = 1,
				})
				cleanup(rk, 1.55)
			end
		end)
		fadeAndDestroy(cBot, 2.5, 0.72)
		fadeAndDestroy(cTop, 2.5, 0.72)
		fadeAndDestroy(rim, 2.5, 0.72)

	-- 8) w_golden_bat: GOLDEN TROPHY STATUE! (Spotlight turns victim solid gold inside a giant Trophy Cup!)
	elseif sId == "w_golden_bat" then
		pCol = Color3.fromRGB(255, 212, 48)
		sCol = Color3.fromRGB(255, 248, 192)
		if onImpact then onImpact(pCol) end

		local spot = addPart(Vector3.new(7.5, 80, 1.4), sCol, Enum.Material.Neon, Enum.PartType.Block, 0.65, CFrame.new(base + V(0, 38, -0.3)))
		moveVictim(Vector3.new(0, 2.2, 0), 0.75, Enum.EasingStyle.Back, false, 0, pCol, Enum.Material.Metal)
		fadeAndDestroy(spot, 3.2, 0.78)
		task.delay(0.85, function()
			if cancelled() then return end
			shrinkAndHideVictim(base + V(0, 4.5, 0.5), 0.35)
			local cupHero = WeaponMeshData.cloneAsset("Grave_Gold", container, 2.35 * scale, true, false)
			if cupHero then
				cupHero:PivotTo(CFrame.new(base + V(0, 1.8, 0.5)))
				tweenModelPivot(cupHero, CFrame.new(base + V(0, 4.4, 0.5)), TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
				fadeAndDestroyModel(cupHero, 2.4, 0.78, isCancelled)
			else
				local cup = addPart(Vector3.new(0.4, 0.4, 0.4), pCol, Enum.Material.Metal, Enum.PartType.Cylinder, 0, CFrame.new(base + V(0, 5.2, 0.5)) * CFrame.Angles(0, 0, math.rad(90)))
				local rim = addPart(Vector3.new(0.6, 5.4, 5.4), sCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0, CFrame.new(base + V(0, 7.6, 0.5)) * CFrame.Angles(0, 0, math.rad(90)))
				local hL = addPart(Vector3.new(2.2, 3.2, 0.6), pCol, Enum.Material.Metal, Enum.PartType.Block, 0, CFrame.new(base + V(-3.4, 5.6, 0.5)))
				local hR = addPart(Vector3.new(2.2, 3.2, 0.6), pCol, Enum.Material.Metal, Enum.PartType.Block, 0, CFrame.new(base + V(3.4, 5.6, 0.5)))
				tw(cup, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(4.8, 5.0, 5.0)) })
				fadeAndDestroy(cup, 2.4, 0.78); fadeAndDestroy(rim, 2.4, 0.78); fadeAndDestroy(hL, 2.4, 0.78); fadeAndDestroy(hR, 2.4, 0.78)
			end
			for i = 1, 14 do
				local coin = addPart(Vector3.new(0.45, 2.1, 2.1), pCol, Enum.Material.Metal, Enum.PartType.Cylinder, 0, CFrame.new(base + V((math.random() - 0.5) * 4, 5, 0.8)) * CFrame.Angles(0, math.rad(90), 0))
				tw(coin, TweenInfo.new(2.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					CFrame = CFrame.new(base + V((math.random() - 0.5) * 24, 13 + math.random() * 12, 0.8)) * CFrame.Angles(math.rad(240), math.rad(360), math.rad(90)),
					Transparency = 1,
				})
				cleanup(coin, 2.2)
			end
		end)

	-- 9) w_galaxy: BLACK HOLE! (Swirling black hole swallows spiraling victim -> SUPERNOVA!)
	elseif sId == "w_galaxy" then
		pCol = Color3.fromRGB(98, 242, 255)
		sCol = Color3.fromRGB(168, 86, 255)
		if onImpact then onImpact(pCol) end

		local bhPos = base + V(0, 9.2, 0.4)
		local bhHero = WeaponMeshData.cloneAsset("Fin_BlackHole", container, 3.85 * scale, true, false)
		if bhHero then
			bhHero:PivotTo(CFrame.new(bhPos))
			task.spawn(function()
				local bt0 = os.clock()
				while bhHero.Parent and (os.clock() - bt0) < 2.5 do
					if cancelled() then break end
					bhHero:PivotTo(CFrame.new(bhPos) * CFrame.Angles(0, (os.clock() - bt0) * 3.6, 0))
					task.wait(0.03)
				end
			end)
			moveVictim(Vector3.new(0, 6.8, 0), 1.45, Enum.EasingStyle.Quad, false, 720, pCol, Enum.Material.Neon)
			task.delay(1.15, function() shrinkAndHideVictim(bhPos, 0.72) end)
			task.delay(2.5, function()
				if cancelled() then return end
				bhHero:Destroy()
				popBurst(bhPos, pCol, sCol, 14, 16, 1.35)
			end)
			return pCol, sCol
		end
		local bhCore = addPart(Vector3.new(1, 1, 1), Color3.fromRGB(8, 6, 18), Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0, CFrame.new(bhPos))
		local bhRing = addPart(Vector3.new(0.65, 2, 2), sCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.05, CFrame.new(bhPos) * CFrame.Angles(math.rad(68), math.rad(16), 0))
		local bhHalo = addPart(Vector3.new(0.45, 2.2, 2.2), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.12, CFrame.new(bhPos) * CFrame.Angles(math.rad(-22), math.rad(90), 0))
		tw(bhCore, TweenInfo.new(0.75, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(6.8, 6.8, 6.8)) })
		tw(bhRing, TweenInfo.new(0.85, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(0.65, 16.5, 16.5)) })
		tw(bhHalo, TweenInfo.new(0.85, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(0.45, 13.5, 13.5)) })

		moveVictim(Vector3.new(0, 6.8, 0), 1.45, Enum.EasingStyle.Quad, false, 720, pCol, Enum.Material.Neon)
		task.delay(1.15, function()
			shrinkAndHideVictim(bhPos, 0.72)
		end)
		task.delay(2.5, function()
			if cancelled() then return end
			tw(bhCore, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = S(Vector3.new(0.4, 0.4, 0.4)) })
			task.delay(0.45, function()
				if cancelled() then return end
				bhCore:Destroy(); bhRing:Destroy(); bhHalo:Destroy()
				popBurst(bhPos, pCol, sCol, 14, 16, 1.35)
			end)
		end)

	-- 10) w_champ_gold: GRAND GOLDEN WINGED BOMB & CHAMPION FIREWORKS!
	else
		pCol = Color3.fromRGB(255, 212, 42)
		sCol = Color3.fromRGB(255, 76, 62)
		if onImpact then onImpact(pCol) end

		local bPos = base + V(0, 6.8, 0.6)
		shrinkAndHideVictim(bPos, 0.55)
		local spot = addPart(Vector3.new(10, 90, 1.4), Color3.fromRGB(255, 236, 112), Enum.Material.Neon, Enum.PartType.Block, 0.62, CFrame.new(base + V(0, 42, -0.4)))
		fadeAndDestroy(spot, 4.4, 0.85)

		task.delay(0.5, function()
			if cancelled() then return end
			local wbHero = WeaponMeshData.cloneAsset("Fin_WingedBomb", container, 2.5 * scale, true, false)
			if wbHero then
				wbHero:PivotTo(CFrame.new(bPos - V(0, 1.8, 0)))
				tweenModelPivot(wbHero, CFrame.new(bPos), TweenInfo.new(0.85, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
				task.delay(1.45, function()
					if cancelled() then return end
					wbHero:Destroy()
					popBurst(bPos, pCol, sCol, 15, 18, 1.35)
					for i = 1, 22 do
						local isRuby = (i % 4 == 0)
						local coin = addPart(if isRuby then Vector3.new(1.7, 1.7, 1.7) else Vector3.new(0.45, 2.3, 2.3), if isRuby then sCol else pCol, if isRuby then Enum.Material.Neon else Enum.Material.Metal, if isRuby then Enum.PartType.Ball else Enum.PartType.Cylinder, 0, CFrame.new(bPos) * CFrame.Angles(0, math.rad(90), 0))
						tw(coin, TweenInfo.new(2.6 + math.random() * 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							CFrame = CFrame.new(bPos + V((math.random() - 0.5) * 30, 8 + math.random() * 14, 0.8)) * CFrame.Angles(math.rad(260), math.rad(420), math.rad(90)),
							Transparency = 1,
						})
						cleanup(coin, 3.6)
					end
				end)
				return
			end
			local bomb = addPart(Vector3.new(1.5, 1.5, 1.5), pCol, Enum.Material.Metal, Enum.PartType.Ball, 0, CFrame.new(bPos))
			local wL = addPart(Vector3.new(5.2, 1.6, 0.8), Color3.fromRGB(255, 228, 92), Enum.Material.Metal, Enum.PartType.Block, 0, CFrame.new(bPos + V(-4.2, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(-22)))
			local wR = addPart(Vector3.new(5.2, 1.6, 0.8), Color3.fromRGB(255, 228, 92), Enum.Material.Metal, Enum.PartType.Block, 0, CFrame.new(bPos + V(4.2, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(22)))
			local fuse = addPart(Vector3.new(1.8, 1.8, 1.8), sCol, Enum.Material.Neon, Enum.PartType.Ball, 0, CFrame.new(bPos + V(0, 3.6, 0.2)))
			tw(bomb, TweenInfo.new(0.85, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = S(Vector3.new(5.8, 5.8, 5.8)) })
			task.delay(1.45, function()
				if cancelled() then return end
				bomb:Destroy(); wL:Destroy(); wR:Destroy(); fuse:Destroy()
				popBurst(bPos, pCol, sCol, 15, 18, 1.35)
				for i = 1, 22 do
					local isRuby = (i % 4 == 0)
					local coin = addPart(if isRuby then Vector3.new(1.7, 1.7, 1.7) else Vector3.new(0.45, 2.3, 2.3), if isRuby then sCol else pCol, if isRuby then Enum.Material.Neon else Enum.Material.Metal, if isRuby then Enum.PartType.Ball else Enum.PartType.Cylinder, 0, CFrame.new(bPos) * CFrame.Angles(0, math.rad(90), 0))
					tw(coin, TweenInfo.new(2.6 + math.random() * 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						CFrame = CFrame.new(bPos + V((math.random() - 0.5) * 30, 8 + math.random() * 14, 0.8)) * CFrame.Angles(math.rad(260), math.rad(420), math.rad(90)),
						Transparency = 1,
					})
					cleanup(coin, 3.6)
				end
			end)
		end)
	end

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
	elseif eId == "exp_kraken" then
		for i = 1, 12 do
			local sz = (1.4 + (i % 3) * 0.8) * sc
			local bub = makeFXPart(container, Vector3.new(sz, sz, sz), if i % 2 == 0 then midCol else ringCol, Enum.Material.Neon, Enum.PartType.Ball, 0.14)
			bub.Position = basePos + Vector3.new((math.random() - 0.5) * radius * 1.4, 2 * sc, 0.2)
			TweenService:Create(bub, TweenInfo.new(0.95, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Position = bub.Position + Vector3.new((math.random() - 0.5) * 5 * sc, radius * 1.5 + 5 * sc, 0),
				Size = Vector3.new(sz * 1.5, sz * 1.5, sz * 1.5),
				Transparency = 1,
			}):Play()
			task.delay(1.0, function() if bub.Parent then bub:Destroy() end end)
		end
	elseif eId == "exp_candy" then
		local spCols = { Color3.fromRGB(255, 92, 168), Color3.fromRGB(72, 242, 212), Color3.fromRGB(255, 224, 68), Color3.fromRGB(168, 118, 255) }
		for i = 1, 18 do
			local ang = (i / 18) * math.pi * 2
			local sp = makeFXPart(container, Vector3.new(2.1, 0.68, 0.68) * sc, spCols[(i % #spCols) + 1], Enum.Material.Neon, Enum.PartType.Block, 0.04)
			sp.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3)) * CFrame.Angles(math.random(), math.random(), ang)
			TweenService:Create(sp, TweenInfo.new(0.88, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 1.8, math.sin(ang) * radius * 1.5 + 3.5 * sc, 0.3)) * CFrame.Angles(math.rad(220), math.rad(160), ang),
				Transparency = 1,
			}):Play()
			task.delay(0.95, function() if sp.Parent then sp:Destroy() end end)
		end
	elseif eId == "exp_amber" then
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2
			local spike = makeFXPart(container, Vector3.new(1.1, 3.6, 1.1) * sc, if i % 2 == 0 then midCol else ringCol, Enum.Material.Neon, Enum.PartType.Block, 0.05)
			spike.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3)) * CFrame.Angles(0, 0, ang)
			TweenService:Create(spike, TweenInfo.new(0.68, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 1.85, math.sin(ang) * radius * 1.65 + 2 * sc, 0.3)) * CFrame.Angles(0.5, 0.8, ang + 0.6),
				Size = Vector3.new(0.3, 1.2, 0.3) * sc,
				Transparency = 1,
			}):Play()
			task.delay(0.72, function() if spike.Parent then spike:Destroy() end end)
		end
	elseif eId == "exp_kitsune" then
		for i = 1, 14 do
			local ang = (i / 14) * math.pi * 2
			local isOrb = i % 3 == 0
			local p = makeFXPart(container, (if isOrb then Vector3.new(1.6, 1.6, 1.6) else Vector3.new(2.2, 0.24, 1.2)) * sc, if isOrb then ringCol else midCol, Enum.Material.Neon, if isOrb then Enum.PartType.Ball else Enum.PartType.Block, 0.08)
			p.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3)) * CFrame.Angles(math.random(), math.random(), ang)
			TweenService:Create(p, TweenInfo.new(1.0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 1.8, math.sin(ang) * radius * 1.4 + 4 * sc, 0.3)) * CFrame.Angles(math.rad(190), math.rad(140), ang + 1.5),
				Transparency = 1,
			}):Play()
			task.delay(1.06, function() if p.Parent then p:Destroy() end end)
		end
	elseif eId == "exp_steam" then
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2
			local cog = makeFXPart(container, Vector3.new(0.45, 2.3, 2.3) * sc, if i % 2 == 0 then midCol else ringCol, Enum.Material.Metal, Enum.PartType.Cylinder, 0)
			cog.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3)) * CFrame.Angles(0, math.rad(90), ang)
			TweenService:Create(cog, TweenInfo.new(0.82, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 1.85, math.sin(ang) * radius * 1.5 + 3 * sc, 0.3)) * CFrame.Angles(0, math.rad(90), ang + math.rad(280)),
				Transparency = 1,
			}):Play()
			task.delay(0.88, function() if cog.Parent then cog:Destroy() end end)
		end
	elseif eId == "exp_arcade" then
		local vCols = { Color3.fromRGB(52, 246, 255), Color3.fromRGB(255, 56, 198), Color3.fromRGB(255, 224, 58), Color3.fromRGB(72, 255, 148) }
		for i = 1, 16 do
			local ang = (i / 16) * math.pi * 2
			local vx = makeFXPart(container, Vector3.new(1.8, 1.8, 1.8) * sc, vCols[(i % #vCols) + 1], Enum.Material.Neon, Enum.PartType.Block, 0.05)
			vx.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3))
			TweenService:Create(vx, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 1.9, math.sin(ang) * radius * 1.65 + 2 * sc, 0.3)) * CFrame.Angles(math.rad(90), math.rad(180), ang),
				Size = Vector3.new(0.4, 0.4, 0.4) * sc,
				Transparency = 1,
			}):Play()
			task.delay(0.8, function() if vx.Parent then vx:Destroy() end end)
		end
	elseif eId == "exp_pharaoh" then
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2
			local ray = makeFXPart(container, Vector3.new(3.6, 0.56, 0.56) * sc, if i % 2 == 0 then midCol else ringCol, Enum.Material.Neon, Enum.PartType.Block, 0.05)
			ray.CFrame = CFrame.new(basePos + Vector3.new(0, 2 * sc, 0.3)) * CFrame.Angles(0, 0, ang)
			TweenService:Create(ray, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(basePos + Vector3.new(math.cos(ang) * radius * 2.2, math.sin(ang) * radius * 2.2 + 2 * sc, 0.3)) * CFrame.Angles(0, 0, ang),
				Size = Vector3.new(0.75, 0.16, 0.16) * sc,
				Transparency = 1,
			}):Play()
			task.delay(0.6, function() if ray.Parent then ray:Destroy() end end)
		end
	elseif eId == "exp_cosmic" then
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
