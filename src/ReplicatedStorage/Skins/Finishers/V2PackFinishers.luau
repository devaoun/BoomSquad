-- 8 Bespoke 4-Act Cinematic Finishers for Skin System v2 Packs!
-- Each pack runs its own story choreography with REAL Blender 3D finisher props!
-- Works identically in live matches (workspace.BoomFX) AND SkinShowcaseModal (ViewportFrame)!
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local SkinRuntime = require(script.Parent.Parent:WaitForChild("SkinRuntime"))

local V2PackFinishers = {}

local function makeFX(parent: Instance, size: Vector3, col: Color3, mat: Enum.Material, shape: Enum.PartType?, trans: number?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = col
	p.Material = mat
	p.Shape = shape or Enum.PartType.Block
	p.Transparency = trans or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

local function fadeModel(mdl: Model, delaySec: number, durSec: number, isCancelled: (() -> boolean)?)
	task.delay(delaySec, function()
		if not mdl.Parent or (isCancelled and isCancelled()) then return end
		local tInfo = TweenInfo.new(durSec, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		for _, d in mdl:GetDescendants() do
			if d:IsA("BasePart") then
				TweenService:Create(d, tInfo, { Transparency = 1 }):Play()
			end
		end
		task.delay(durSec + 0.08, function()
			if mdl.Parent then mdl:Destroy() end
		end)
	end)
end

local function tweenPivot(mdl: Model, targetCF: CFrame, info: TweenInfo, isCancelled: (() -> boolean)?)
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

local function bottomOffset(mdl: Model): number
	local cf, sz = mdl:GetBoundingBox()
	return mdl:GetPivot().Position.Y - (cf.Position.Y - sz.Y * 0.5)
end

local function hideVictim(victim: Model?, base: Vector3, scale: number, delaySec: number)
	if not victim or not victim.Parent then return end
	task.delay(delaySec, function()
		if not victim.Parent then return end
		for _, dp in victim:GetChildren() do
			if dp:IsA("BasePart") then
				TweenService:Create(dp, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Transparency = 1,
					Position = base + Vector3.new(0, 1.5 * scale, 0),
				}):Play()
			end
		end
	end)
end

local function emitRain(stage: Instance, base: Vector3, scale: number, colA: Color3, colB: Color3, rate: number)
	local emPart = makeFX(stage, Vector3.new(26 * scale, 0.4, 8 * scale), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
	emPart.Position = base + Vector3.new(0, 21 * scale, 0)
	local em = Instance.new("ParticleEmitter")
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new(colA, colB)
	em.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35 * scale),
		NumberSequenceKeypoint.new(0.5, 0.72 * scale),
		NumberSequenceKeypoint.new(1, 0),
	})
	em.LightEmission = 0.85
	em.Rate = rate
	em.Lifetime = NumberRange.new(1.8, 3.0)
	em.Speed = NumberRange.new(4.5 * scale, 9.5 * scale)
	em.EmissionDirection = Enum.NormalId.Bottom
	em.SpreadAngle = Vector2.new(24, 24)
	em.Parent = emPart
	return em
end

local function burstConfetti(stage: Instance, base: Vector3, scale: number, cols: { Color3 }, count: number, yStart: number, shape: Enum.PartType?)
	for i = 1, count do
		local a = (i / count) * math.pi * 2
		local sz = (0.65 + (i % 3) * 0.2) * scale
		local p = makeFX(stage, Vector3.new(sz, sz, sz), cols[(i % #cols) + 1], Enum.Material.Neon, shape or Enum.PartType.Block, 0)
		p.Position = base + Vector3.new(0, yStart * scale, 0)
		TweenService:Create(p, TweenInfo.new(1.15 + (i % 4) * 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(base + Vector3.new(math.cos(a) * (9 + (i % 3) * 3.5) * scale, (10 + (i % 5) * 2.1) * scale, math.sin(a) * 3.5 * scale)) * CFrame.Angles(a, a * 2, a),
			Transparency = 1,
		}):Play()
		task.delay(1.9, function() if p.Parent then p:Destroy() end end)
	end
end

local function groundDisc(stage: Instance, base: Vector3, scale: number, col: Color3, rimCol: Color3)
	local d = makeFX(stage, Vector3.new(0.28 * scale, 2 * scale, 2 * scale), col, Enum.Material.Neon, Enum.PartType.Cylinder, 0.22)
	d.CFrame = CFrame.new(base + Vector3.new(0, 0.14 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(d, TweenInfo.new(0.85, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.26 * scale, 18 * scale, 18 * scale),
		Transparency = 0.55,
	}):Play()
	local r = makeFX(stage, Vector3.new(0.4 * scale, 2.5 * scale, 2.5 * scale), rimCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.1)
	r.CFrame = CFrame.new(base + Vector3.new(0, 0.22 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(r, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.18 * scale, 20.5 * scale, 20.5 * scale),
		Transparency = 0.72,
	}):Play()
	local pl = Instance.new("PointLight")
	pl.Color = col; pl.Brightness = 4.5; pl.Range = 34 * scale; pl.Shadows = false; pl.Parent = d
	return d, r
end

local function beamColumn(stage: Instance, base: Vector3, scale: number, col: Color3, height: number, width: number, dur: number)
	local b = makeFX(stage, Vector3.new(height * scale, width * scale, width * scale), col, Enum.Material.Neon, Enum.PartType.Cylinder, 0.12)
	b.CFrame = CFrame.new(base + Vector3.new(0, height * 0.5 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(b, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new((height + 6) * scale, width * 2.6 * scale, width * 2.6 * scale),
		Transparency = 1,
	}):Play()
	task.delay(dur + 0.08, function() if b.Parent then b:Destroy() end end)
end

function V2PackFinishers.play(container: Instance, basePos: Vector3, opts: any?, pack: any): (Color3, Color3)
	local scale = (opts and opts.scale) or 1.0
	local zOff = (opts and opts.zOffset) or 0
	local isCancelled = opts and opts.isCancelled
	local onImpact = opts and opts.onImpact
	local victim = opts and opts.victimModel
	local base = basePos + Vector3.new(0, 0, zOff)
	local pid = pack.Id
	local pCol = pack.Accent
	local sCol = pack.Primary

	local function V(x: number, y: number, z: number): Vector3 return Vector3.new(x * scale, y * scale, z * scale) end
	local function cancelled(): boolean return isCancelled ~= nil and isCancelled() end

	local stage = Instance.new("Folder")
	stage.Name = "FinisherStage_" .. pid
	stage.Parent = container
	task.delay(7.2, function() if stage.Parent then stage:Destroy() end end)

	local disc, rim = groundDisc(stage, base, scale, pCol, sCol)
	local rain = emitRain(stage, base, scale, pCol, Color3.new(1, 1, 1), 46)

	task.delay(2.8, function()
		rain.Enabled = false
		if disc.Parent then TweenService:Create(disc, TweenInfo.new(0.8), { Transparency = 1 }):Play() end
		if rim.Parent then TweenService:Create(rim, TweenInfo.new(0.8), { Transparency = 1 }):Play() end
	end)

	-- =========================================================================
	-- 1) ABYSSAL KRAKEN: Whirlpool -> 4 Tentacles Rise -> Anchor Slam -> Pearl Geyser!
	-- =========================================================================
	if pid == "deep_kraken" then
		for i = 1, 4 do
			local a = (i / 4) * math.pi * 2 + 0.4
			task.delay(0.25 + i * 0.08, function()
				if cancelled() then return end
				local tent = SkinRuntime.cloneAsset("Kraken_Fin_Tentacle", stage, 1.15 * scale, true, true, pack)
				if tent then
					local startCF = CFrame.new(base + V(math.cos(a) * 5.2, -7.5, math.sin(a) * 2.8)) * CFrame.Angles(0, -a, math.rad(16))
					local upCF = CFrame.new(base + V(math.cos(a) * 4.4, 2.2, math.sin(a) * 2.4)) * CFrame.Angles(0, -a, math.rad(-8))
					tent:PivotTo(startCF)
					tweenPivot(tent, upCF, TweenInfo.new(0.65, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
					fadeModel(tent, 3.2, 0.7, isCancelled)
				end
			end)
		end
		task.delay(0.95, function()
			if cancelled() then return end
			local anchor = SkinRuntime.cloneAsset("Kraken_Fin_Anchor", stage, 1.45 * scale, true, true, pack)
			if anchor then
				local bOff = bottomOffset(anchor)
				anchor:PivotTo(CFrame.new(base.X, base.Y + 20 * scale, base.Z) * CFrame.Angles(0, math.rad(18), math.rad(12)))
				tweenPivot(anchor, CFrame.new(base.X, base.Y + bOff, base.Z) * CFrame.Angles(0, math.rad(8), 0), TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), isCancelled)
				fadeModel(anchor, 2.9, 0.7, isCancelled)
			end
			hideVictim(victim, base, scale, 0.44)
			task.delay(0.45, function()
				if cancelled() then return end
				if onImpact then onImpact(pCol) end
				beamColumn(stage, base, scale, pCol, 24, 3.5, 0.95)
				burstConfetti(stage, base, scale, { pCol, Color3.fromRGB(198, 252, 255), Color3.fromRGB(255, 204, 72) }, 18, 2.5, Enum.PartType.Ball)
				local chest = SkinRuntime.cloneAsset("Kraken_Fin_Chest", stage, 1.15 * scale, true, true, pack)
				if chest then
					local cOff = bottomOffset(chest)
					chest:PivotTo(CFrame.new(base.X + 4.5 * scale, base.Y + cOff - 5 * scale, base.Z) * CFrame.Angles(0, math.rad(-24), 0))
					tweenPivot(chest, CFrame.new(base.X + 4.5 * scale, base.Y + cOff, base.Z) * CFrame.Angles(0, math.rad(-24), 0), TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
					fadeModel(chest, 2.4, 0.65, isCancelled)
				end
			end)
		end)

	-- =========================================================================
	-- 2) SUGAR RUSH BAKERY: Whisk Spin -> Cupcake Wrapper Slam -> Frosting Pop!
	-- =========================================================================
	elseif pid == "candy_pop" then
		local whisk = SkinRuntime.cloneAsset("Candy_Fin_Whisk", stage, 1.25 * scale, true, true, pack)
		if whisk then
			local t0 = os.clock()
			local conn: RBXScriptConnection?
			conn = RunService.Heartbeat:Connect(function()
				if cancelled() or not whisk.Parent then if conn then conn:Disconnect() end return end
				local u = (os.clock() - t0) / 1.15
				if u >= 1 then if conn then conn:Disconnect() end fadeModel(whisk, 0.0, 0.35, isCancelled) return end
				whisk:PivotTo(CFrame.new(base + V(0, 5.5 - math.sin(u * math.pi) * 2.5, 0)) * CFrame.Angles(0, u * math.pi * 8, 0))
			end)
		end
		task.delay(0.85, function()
			if cancelled() then return end
			local cBase = SkinRuntime.cloneAsset("Candy_Fin_CupcakeBase", stage, 1.38 * scale, true, true, pack)
			local cTop  = SkinRuntime.cloneAsset("Candy_Fin_CupcakeTop",  stage, 1.38 * scale, true, true, pack)
			if cBase then
				local bOff = bottomOffset(cBase)
				cBase:PivotTo(CFrame.new(base.X, base.Y + 16 * scale, base.Z))
				tweenPivot(cBase, CFrame.new(base.X, base.Y + bOff, base.Z), TweenInfo.new(0.45, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), isCancelled)
				fadeModel(cBase, 2.8, 0.7, isCancelled)
			end
			hideVictim(victim, base, scale, 0.4)
			task.delay(0.45, function()
				if cancelled() then return end
				if onImpact then onImpact(pCol) end
				if cTop then
					cTop:PivotTo(CFrame.new(base.X, base.Y + 19 * scale, base.Z) * CFrame.Angles(0, 0, math.rad(25)))
					tweenPivot(cTop, CFrame.new(base.X, base.Y + 3.1 * scale, base.Z), TweenInfo.new(0.55, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), isCancelled)
					fadeModel(cTop, 2.4, 0.7, isCancelled)
				end
				burstConfetti(stage, base, scale, { Color3.fromRGB(255, 92, 168), Color3.fromRGB(72, 242, 212), Color3.fromRGB(255, 224, 68), Color3.fromRGB(168, 118, 255) }, 24, 4.0)
			end)
		end)

	-- =========================================================================
	-- 3) AMBER REX: T-Rex Skull Erupts -> Amber Meteor Crashes -> Ribcage Rise!
	-- =========================================================================
	elseif pid == "dino_fossil" then
		local skull = SkinRuntime.cloneAsset("Dino_Fin_Skull", stage, 1.55 * scale, true, true, pack)
		if skull then
			skull:PivotTo(CFrame.new(base + V(-1.5, -7.0, 0)) * CFrame.Angles(0, math.rad(25), math.rad(18)))
			tweenPivot(skull, CFrame.new(base + V(-0.5, 4.2, 0)) * CFrame.Angles(0, math.rad(12), math.rad(-8)), TweenInfo.new(0.68, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
			fadeModel(skull, 3.0, 0.7, isCancelled)
		end
		task.delay(0.85, function()
			if cancelled() then return end
			local meteor = SkinRuntime.cloneAsset("Dino_Fin_Meteor", stage, 1.45 * scale, true, true, pack)
			if meteor then
				meteor:PivotTo(CFrame.new(base + V(12, 24, 0)))
				tweenPivot(meteor, CFrame.new(base + V(0, 2.2, 0)) * CFrame.Angles(math.rad(120), math.rad(85), 0), TweenInfo.new(0.46, Enum.EasingStyle.Quad, Enum.EasingDirection.In), isCancelled)
				fadeModel(meteor, 0.55, 0.45, isCancelled)
			end
			hideVictim(victim, base, scale, 0.46)
			task.delay(0.46, function()
				if cancelled() then return end
				if onImpact then onImpact(Color3.fromRGB(255, 168, 42)) end
				beamColumn(stage, base, scale, Color3.fromRGB(255, 148, 28), 26, 4.5, 0.9)
				burstConfetti(stage, base, scale, { Color3.fromRGB(255, 188, 48), Color3.fromRGB(255, 88, 22), Color3.fromRGB(238, 222, 188) }, 22, 3.2)
				local rib = SkinRuntime.cloneAsset("Dino_Fin_Ribcage", stage, 1.28 * scale, true, true, pack)
				if rib then
					local rOff = bottomOffset(rib)
					rib:PivotTo(CFrame.new(base.X, base.Y + rOff - 6 * scale, base.Z))
					tweenPivot(rib, CFrame.new(base.X, base.Y + rOff, base.Z), TweenInfo.new(0.75, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
					fadeModel(rib, 2.2, 0.7, isCancelled)
				end
			end)
		end)

	-- =========================================================================
	-- 4) CRIMSON KITSUNE: Grand Torii Erupts -> Orbiting Lanterns -> Giant Mask!
	-- =========================================================================
	elseif pid == "kitsune_shrine" then
		local torii = SkinRuntime.cloneAsset("Kitsune_Fin_Torii", stage, 1.48 * scale, true, true, pack)
		if torii then
			local tOff = bottomOffset(torii)
			torii:PivotTo(CFrame.new(base.X, base.Y + tOff - 10 * scale, base.Z - 1.2 * scale))
			tweenPivot(torii, CFrame.new(base.X, base.Y + tOff, base.Z - 1.2 * scale), TweenInfo.new(0.78, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
			fadeModel(torii, 3.2, 0.75, isCancelled)
		end
		-- 3 orbiting spirit lanterns!
		local lanterns: { Model } = {}
		for i = 1, 3 do
			local ln = SkinRuntime.cloneAsset("Kitsune_Fin_Lantern", stage, 0.72 * scale, true, false, pack)
			if ln then table.insert(lanterns, ln) end
		end
		local t0 = os.clock()
		local conn: RBXScriptConnection?
		conn = RunService.Heartbeat:Connect(function()
			if cancelled() or not stage.Parent then if conn then conn:Disconnect() end return end
			local u = (os.clock() - t0) / 1.45
			if u >= 1 then
				if conn then conn:Disconnect() end
				for _, ln in lanterns do fadeModel(ln, 0, 0.35, isCancelled) end
				return
			end
			local rad = (6.5 * (1 - u * 0.78)) * scale
			for i, ln in lanterns do
				local a = u * math.pi * 5 + (i / 3) * math.pi * 2
				ln:PivotTo(CFrame.new(base + Vector3.new(math.cos(a) * rad, (3.2 + math.sin(u * math.pi) * 2.5) * scale, math.sin(a) * rad * 0.6)))
			end
		end)
		task.delay(1.38, function()
			if cancelled() then return end
			if onImpact then onImpact(Color3.fromRGB(98, 232, 255)) end
			hideVictim(victim, base, scale, 0)
			beamColumn(stage, base, scale, Color3.fromRGB(98, 232, 255), 26, 3.8, 1.0)
			burstConfetti(stage, base, scale, { Color3.fromRGB(255, 92, 138), Color3.fromRGB(108, 238, 255), Color3.fromRGB(255, 224, 92) }, 22, 4.5)
			local mask = SkinRuntime.cloneAsset("Kitsune_Fin_Mask", stage, 1.55 * scale, true, true, pack)
			if mask then
				mask:PivotTo(CFrame.new(base + V(0, 1.5, 1.2)) * CFrame.Angles(0, math.rad(90), 0))
				tweenPivot(mask, CFrame.new(base + V(0, 7.6, 1.2)) * CFrame.Angles(0, math.rad(90), 0), TweenInfo.new(0.85, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
				fadeModel(mask, 2.2, 0.7, isCancelled)
			end
		end)

	-- =========================================================================
	-- 5) CLOCKWORK BRASS: Giant Clock Face -> Grinding Twin Gears -> Bell Slam!
	-- =========================================================================
	elseif pid == "steam_clockwork" then
		local dial = SkinRuntime.cloneAsset("Steam_Fin_ClockFace", stage, 1.85 * scale, true, true, pack)
		if dial then
			dial:PivotTo(CFrame.new(base + V(0, 0.35, 0)))
			fadeModel(dial, 3.4, 0.7, isCancelled)
		end
		local gL = SkinRuntime.cloneAsset("Steam_Fin_Gear", stage, 1.25 * scale, true, true, pack)
		local gR = SkinRuntime.cloneAsset("Steam_Fin_Gear", stage, 1.25 * scale, true, true, pack)
		local t0 = os.clock()
		local conn: RBXScriptConnection?
		conn = RunService.Heartbeat:Connect(function()
			if cancelled() or not stage.Parent then if conn then conn:Disconnect() end return end
			local u = (os.clock() - t0) / 1.35
			if u >= 1 then
				if conn then conn:Disconnect() end
				if gL then fadeModel(gL, 0.3, 0.5, isCancelled) end
				if gR then fadeModel(gR, 0.3, 0.5, isCancelled) end
				return
			end
			local xOff = 8.5 * (1 - u * 0.55)
			if gL then gL:PivotTo(CFrame.new(base + V(-xOff, 4.2, 0)) * CFrame.Angles(math.rad(90), 0, u * math.pi * 6)) end
			if gR then gR:PivotTo(CFrame.new(base + V(xOff, 4.2, 0)) * CFrame.Angles(math.rad(90), 0, -u * math.pi * 6)) end
		end)
		task.delay(1.15, function()
			if cancelled() then return end
			local bell = SkinRuntime.cloneAsset("Steam_Fin_Bell", stage, 1.75 * scale, true, true, pack)
			if bell then
				local bOff = bottomOffset(bell)
				bell:PivotTo(CFrame.new(base.X, base.Y + 22 * scale, base.Z))
				tweenPivot(bell, CFrame.new(base.X, base.Y + bOff, base.Z), TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In), isCancelled)
				fadeModel(bell, 2.5, 0.7, isCancelled)
			end
			hideVictim(victim, base, scale, 0.42)
			task.delay(0.42, function()
				if cancelled() then return end
				if onImpact then onImpact(pCol) end
				beamColumn(stage, base, scale, Color3.fromRGB(255, 224, 118), 24, 4.2, 0.9)
				burstConfetti(stage, base, scale, { pCol, Color3.fromRGB(255, 248, 222), Color3.fromRGB(186, 128, 68) }, 18, 2.8)
			end)
		end)

	-- =========================================================================
	-- 6) PIXEL ARCADE '89: Giant Coin Spin -> Pixel Voxel Burst -> Cabinet Drop!
	-- =========================================================================
	elseif pid == "cyber_arcade" then
		local coin = SkinRuntime.cloneAsset("Arcade_Fin_Coin", stage, 1.45 * scale, true, true, pack)
		if coin then
			local t0 = os.clock()
			local conn: RBXScriptConnection?
			conn = RunService.Heartbeat:Connect(function()
				if cancelled() or not coin.Parent then if conn then conn:Disconnect() end return end
				local u = (os.clock() - t0) / 1.15
				if u >= 1 then if conn then conn:Disconnect() end coin:Destroy() return end
				coin:PivotTo(CFrame.new(base + V(0, 12.0 - u * 7.5, 0)) * CFrame.Angles(0, u * math.pi * 8, 0))
			end)
		end
		task.delay(1.12, function()
			if cancelled() then return end
			local cab = SkinRuntime.cloneAsset("Arcade_Fin_Cabinet", stage, 1.55 * scale, true, true, pack)
			if cab then
				local bOff = bottomOffset(cab)
				cab:PivotTo(CFrame.new(base.X, base.Y + 24 * scale, base.Z))
				tweenPivot(cab, CFrame.new(base.X, base.Y + bOff, base.Z), TweenInfo.new(0.38, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), isCancelled)
				fadeModel(cab, 2.5, 0.65, isCancelled)
			end
			hideVictim(victim, base, scale, 0.36)
			task.delay(0.38, function()
				if cancelled() then return end
				if onImpact then onImpact(Color3.fromRGB(72, 248, 255)) end
				beamColumn(stage, base, scale, Color3.fromRGB(255, 58, 198), 26, 4.0, 0.85)
				for i = 1, 8 do
					local vx = SkinRuntime.cloneAsset("Arcade_Fin_Voxel", stage, 0.72 * scale, true, false, pack)
					if vx then
						local a = (i / 8) * math.pi * 2
						vx:PivotTo(CFrame.new(base + V(0, 3.0, 0)))
						tweenPivot(vx, CFrame.new(base + V(math.cos(a) * 10, 8 + (i % 3) * 3, math.sin(a) * 3)) * CFrame.Angles(a, a * 2, a), TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), isCancelled)
						fadeModel(vx, 0.6, 0.55, isCancelled)
					end
				end
			end)
		end)

	-- =========================================================================
	-- 7) SUNBURST PHARAOH: Sarcophagus Seal -> Pyramid Obelisk -> Solar Judgment!
	-- =========================================================================
	elseif pid == "pharaoh_dune" then
		local sarc = SkinRuntime.cloneAsset("Pharaoh_Fin_Sarcophagus", stage, 1.48 * scale, true, true, pack)
		if sarc then
			local bOff = bottomOffset(sarc)
			sarc:PivotTo(CFrame.new(base.X, base.Y + bOff - 8 * scale, base.Z))
			tweenPivot(sarc, CFrame.new(base.X, base.Y + bOff, base.Z), TweenInfo.new(0.68, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
			fadeModel(sarc, 2.9, 0.7, isCancelled)
		end
		hideVictim(victim, base, scale, 0.55)
		task.delay(0.95, function()
			if cancelled() then return end
			if onImpact then onImpact(Color3.fromRGB(255, 224, 72)) end
			beamColumn(stage, base, scale, Color3.fromRGB(255, 228, 92), 34, 5.2, 1.15)
			local pyr = SkinRuntime.cloneAsset("Pharaoh_Fin_Pyramid", stage, 1.32 * scale, true, true, pack)
			if pyr then
				local pOff = bottomOffset(pyr)
				pyr:PivotTo(CFrame.new(base.X + 6.2 * scale, base.Y + pOff - 8 * scale, base.Z - 2 * scale))
				tweenPivot(pyr, CFrame.new(base.X + 6.2 * scale, base.Y + pOff, base.Z - 2 * scale), TweenInfo.new(0.82, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
				fadeModel(pyr, 2.3, 0.7, isCancelled)
			end
			local scarab = SkinRuntime.cloneAsset("Pharaoh_Fin_Scarab", stage, 1.25 * scale, true, true, pack)
			if scarab then
				scarab:PivotTo(CFrame.new(base + V(0, 1.5, 1.2)))
				tweenPivot(scarab, CFrame.new(base + V(0, 9.8, 1.2)), TweenInfo.new(1.0, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)
				fadeModel(scarab, 2.3, 0.7, isCancelled)
			end
			burstConfetti(stage, base, scale, { Color3.fromRGB(255, 214, 68), Color3.fromRGB(28, 212, 202), Color3.fromRGB(32, 92, 224) }, 22, 4.5)
		end)

	-- =========================================================================
	-- 8) STARLIGHT MECHA: Twin Satellites Lock -> Orbital Plasma Beam -> Planet Nova!
	-- =========================================================================
	else -- cosmic_mecha
		local gate = SkinRuntime.cloneAsset("Cosmic_Fin_Ring", stage, 1.95 * scale, true, true, pack)
		if gate then
			gate:PivotTo(CFrame.new(base + V(0, 14.5, 0)) * CFrame.Angles(math.rad(90), 0, 0))
			fadeModel(gate, 3.0, 0.7, isCancelled)
		end
		for _, side in { -1, 1 } do
			local sat = SkinRuntime.cloneAsset("Cosmic_Fin_Satellite", stage, 1.05 * scale, true, true, pack)
			if sat then
				sat:PivotTo(CFrame.new(base + V(side * 18, 13.5, 0)))
				tweenPivot(sat, CFrame.new(base + V(side * 7.8, 11.2, 0)) * CFrame.Angles(0, 0, side * math.rad(-28)), TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), isCancelled)
				fadeModel(sat, 2.8, 0.7, isCancelled)
			end
		end
		task.delay(0.95, function()
			if cancelled() then return end
			if onImpact then onImpact(Color3.fromRGB(88, 242, 255)) end
			hideVictim(victim, base, scale, 0.1)
			beamColumn(stage, base, scale, Color3.fromRGB(88, 242, 255), 32, 4.6, 1.2)
			beamColumn(stage, base, scale, Color3.fromRGB(255, 78, 218), 32, 2.6, 0.95)
			local planet = SkinRuntime.cloneAsset("Cosmic_Fin_Planet", stage, 1.55 * scale, true, true, pack)
			if planet then
				planet:PivotTo(CFrame.new(base + V(0, 4.8, 0)) * CFrame.Angles(0, 0, math.rad(16)))
				local t0 = os.clock()
				local conn: RBXScriptConnection?
				conn = RunService.Heartbeat:Connect(function()
					if cancelled() or not planet.Parent then if conn then conn:Disconnect() end return end
					local u = (os.clock() - t0) / 2.6
					if u >= 1 then if conn then conn:Disconnect() end return end
					planet:PivotTo(CFrame.new(base + V(0, 4.8 + math.sin(u * math.pi) * 2.2, 0)) * CFrame.Angles(0, u * math.pi * 2.5, math.rad(16)))
				end)
				fadeModel(planet, 2.1, 0.7, isCancelled)
			end
			burstConfetti(stage, base, scale, { Color3.fromRGB(88, 242, 255), Color3.fromRGB(255, 78, 218), Color3.fromRGB(255, 240, 128) }, 24, 5.2, Enum.PartType.Ball)
		end)
	end

	return pCol, sCol
end

return V2PackFinishers
