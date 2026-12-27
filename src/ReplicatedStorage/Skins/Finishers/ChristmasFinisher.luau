-- Dedicated 4-Act Cinematic Realistic Finisher: "NORTHSTAR SLEIGH STRIKE" (ขบวนซานต้าถล่มของขวัญ!)
-- Works identically in BOTH live match (workspace.BoomFX) AND SkinShowcaseModal (ViewportFrame)!
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local SkinRuntime = require(script.Parent.Parent:WaitForChild("SkinRuntime"))

local ChristmasFinisher = {}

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

-- Place a model's bottom face cleanly on `targetY`
local function bottomOffset(mdl: Model): number
	local cf, sz = mdl:GetBoundingBox()
	local pivY = mdl:GetPivot().Position.Y
	return (pivY - (cf.Position.Y - sz.Y * 0.5))
end

function ChristmasFinisher.play(container: Instance, basePos: Vector3, opts: any?): (Color3, Color3)
	local scale = (opts and opts.scale) or 1.0
	local zOff = (opts and opts.zOffset) or 0
	local isCancelled = opts and opts.isCancelled
	local onImpact = opts and opts.onImpact
	local victim = opts and opts.victimModel
	local base = basePos + Vector3.new(0, 0, zOff)

	local pCol = Color3.fromRGB(255, 214, 78)  -- Northstar Warm Gold
	local sCol = Color3.fromRGB(168, 232, 255) -- Silent-Night Frost Blue

	local function S(v: Vector3): Vector3 return v * scale end
	local function V(x: number, y: number, z: number): Vector3 return Vector3.new(x * scale, y * scale, z * scale) end
	local function cancelled(): boolean return isCancelled ~= nil and isCancelled() end
	local function cleanup(inst: Instance, delaySec: number)
		task.delay(delaySec, function() if inst.Parent then inst:Destroy() end end)
	end

	-- Keep a neat FX root folder so everything cleans up cleanly on cancel/finish
	local stage = Instance.new("Folder")
	stage.Name = "XmasFinisherStage"
	stage.Parent = container
	cleanup(stage, 7.6)

	-- =========================================================================
	-- ACT 1 (0.0 - 0.9s): SILENT NIGHT FROST DOME & SWIRLING SNOWSTORM!
	-- =========================================================================
	local frostDisc = makeFX(stage, S(Vector3.new(0.28, 2.0, 2.0)), sCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.25)
	frostDisc.CFrame = CFrame.new(base + V(0, 0.14, 0)) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(frostDisc, TweenInfo.new(0.9, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = S(Vector3.new(0.28, 18.5, 18.5)),
		Transparency = 0.58,
	}):Play()

	local frostRim = makeFX(stage, S(Vector3.new(0.45, 2.5, 2.5)), Color3.fromRGB(235, 250, 255), Enum.Material.Neon, Enum.PartType.Cylinder, 0.1)
	frostRim.CFrame = CFrame.new(base + V(0, 0.22, 0)) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(frostRim, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = S(Vector3.new(0.18, 20.5, 20.5)),
		Transparency = 0.72,
	}):Play()

	-- Falling volumetric-feel winter snowfall particles over the arena
	local snowEmitterPart = makeFX(stage, S(Vector3.new(26, 0.4, 8)), Color3.new(1,1,1), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
	snowEmitterPart.Position = base + V(0, 22, 0)
	local snowEmit = Instance.new("ParticleEmitter")
	snowEmit.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	snowEmit.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(192, 238, 255))
	snowEmit.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35 * scale),
		NumberSequenceKeypoint.new(0.5, 0.75 * scale),
		NumberSequenceKeypoint.new(1, 0.15 * scale),
	})
	snowEmit.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.85, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	snowEmit.LightEmission = 0.55
	snowEmit.Rate = 55
	snowEmit.Lifetime = NumberRange.new(2.2, 3.6)
	snowEmit.Speed = NumberRange.new(4.5 * scale, 9.0 * scale)
	snowEmit.EmissionDirection = Enum.NormalId.Bottom
	snowEmit.SpreadAngle = Vector2.new(22, 22)
	snowEmit.Parent = snowEmitterPart

	-- Soft cool winter spotlight casting glow onto the snow ring
	local skyLight = Instance.new("PointLight")
	skyLight.Color = sCol
	skyLight.Brightness = 4.2
	skyLight.Range = 36 * scale
	skyLight.Shadows = false
	skyLight.Parent = frostDisc

	-- Gentle snow-flake spiral motes rising in Act 1
	local shimmerOrbs: { Part } = {}
	for i = 1, 8 do
		local a = (i / 8) * math.pi * 2
		local orb = makeFX(stage, S(Vector3.new(0.52, 0.52, 0.52)), if i % 2 == 0 then pCol else sCol, Enum.Material.Neon, Enum.PartType.Ball, 0.1)
		orb.Position = base + V(math.cos(a) * 6.5, 0.8 + (i % 3) * 0.8, math.sin(a) * 2.2)
		TweenService:Create(orb, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			Position = base + V(math.cos(a + 1.2) * 3.8, 5.2 + (i % 3) * 1.4, math.sin(a + 1.2) * 1.6),
			Transparency = 0.45,
		}):Play()
		table.insert(shimmerOrbs, orb)
	end

	-- =========================================================================
	-- ACT 2 (0.45 - 2.35s): REINDEER & SANTA'S ROYAL SLEIGH FLYBY + GIFT DROP!
	-- =========================================================================
	task.delay(0.45, function()
		if cancelled() then return end

		local sleigh = SkinRuntime.cloneAsset("Xmas_Fin_Sleigh", stage, 1.35 * scale, true, true)
		local deerLead = SkinRuntime.cloneAsset("Xmas_Fin_Reindeer", stage, 1.28 * scale, true, true)
		local deerWing = SkinRuntime.cloneAsset("Xmas_Fin_Reindeer", stage, 1.22 * scale, true, true)

		local flyStartX = -32
		local flyEndX   = 32
		local flyY      = 15.2
		local tFlyStart = os.clock()
		local flyDur    = 2.15

		-- Golden sleigh runner sparkle trail!
		local trailPart = makeFX(stage, S(Vector3.new(0.4, 0.4, 0.4)), pCol, Enum.Material.Neon, Enum.PartType.Ball, 1)
		local goldDust = Instance.new("ParticleEmitter")
		goldDust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		goldDust.Color = ColorSequence.new(Color3.fromRGB(255, 250, 198), pCol)
		goldDust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.65 * scale), NumberSequenceKeypoint.new(1, 0) })
		goldDust.LightEmission = 1
		goldDust.Rate = 75
		goldDust.Lifetime = NumberRange.new(0.55, 1.1)
		goldDust.Speed = NumberRange.new(0.8, 2.2)
		goldDust.SpreadAngle = Vector2.new(180, 180)
		goldDust.Parent = trailPart

		-- Golden leather reins connecting Reindeer to Sleigh
		local reinL = makeFX(stage, S(Vector3.new(0.08, 0.08, 6.2)), pCol, Enum.Material.Neon, Enum.PartType.Block, 0.15)
		local reinR = makeFX(stage, S(Vector3.new(0.08, 0.08, 6.2)), pCol, Enum.Material.Neon, Enum.PartType.Block, 0.15)

		local flyConn: RBXScriptConnection? = nil
		flyConn = RunService.Heartbeat:Connect(function()
			if cancelled() or not stage.Parent then
				if flyConn then flyConn:Disconnect() end
				return
			end
			local u = (os.clock() - tFlyStart) / flyDur
			if u >= 1 then
				if flyConn then flyConn:Disconnect() end
				goldDust.Enabled = false
				if sleigh then sleigh:Destroy() end
				if deerLead then deerLead:Destroy() end
				if deerWing then deerWing:Destroy() end
				reinL:Destroy(); reinR:Destroy()
				return
			end
			-- Smooth swooping curve dipping gently right above the target!
			local x = flyStartX + (flyEndX - flyStartX) * u
			local dip = math.sin(u * math.pi) * -3.6
			local bob = math.sin(u * math.pi * 6.0) * 0.45
			local pitch = math.cos(u * math.pi) * math.rad(-14)
			local sPos = base + V(x, flyY + dip + bob, 0.4)
			local sCF = CFrame.new(sPos) * CFrame.Angles(0, 0, pitch)
			if sleigh then sleigh:PivotTo(sCF) end
			trailPart.Position = sPos + V(-1.2, -1.5, 0)

			local leadPos = sPos + V(9.2, 0.55 + math.sin(u * math.pi * 8.0) * 0.55, 0.65)
			local wingPos = sPos + V(7.4, 0.25 + math.cos(u * math.pi * 8.0) * 0.55, -0.75)
			if deerLead then deerLead:PivotTo(CFrame.new(leadPos) * CFrame.Angles(0, 0, pitch + math.sin(u * math.pi * 8.0) * 0.16)) end
			if deerWing then deerWing:PivotTo(CFrame.new(wingPos) * CFrame.Angles(0, 0, pitch + math.cos(u * math.pi * 8.0) * 0.16)) end

			local sFront = sPos + V(3.0, 0.4, 0.4)
			local dBackL = leadPos + V(-1.0, 0.2, 0)
			local dBackR = wingPos + V(-1.0, 0.2, 0)
			local lenL = (dBackL - sFront).Magnitude
			reinL.Size = Vector3.new(0.08 * scale, 0.08 * scale, lenL)
			reinL.CFrame = CFrame.lookAt((sFront + dBackL) * 0.5, dBackL)
			local lenR = (dBackR - sFront).Magnitude
			reinR.Size = Vector3.new(0.08 * scale, 0.08 * scale, lenR)
			reinR.CFrame = CFrame.lookAt((sFront + dBackR) * 0.5, dBackR)
		end)

		-- =====================================================================
		-- ACT 3 (1.02 - 2.95s): GIANT GIFT BOX DROPS, SLAMS, TREMBLES & POPS OPEN!
		-- =====================================================================
		task.delay(0.95, function()
			if cancelled() then return end

			local giftBase = SkinRuntime.cloneAsset("Xmas_Fin_GiftBase", stage, 1.32 * scale, true, true)
			local giftLid  = SkinRuntime.cloneAsset("Xmas_Fin_GiftLid",  stage, 1.34 * scale, true, true)
			local baseBottomOff = if giftBase then bottomOffset(giftBase) else 0
			local landBaseY = base.Y + baseBottomOff
			local dropStartY = base.Y + 13.5 * scale

			local dropBaseStart = CFrame.new(base.X, dropStartY, base.Z) * CFrame.Angles(0, math.rad(-18), math.rad(8))
			local dropBaseLand  = CFrame.new(base.X, landBaseY, base.Z) * CFrame.Angles(0, math.rad(-12), 0)
			local lidHeight = 3.6 * 1.32 * scale

			if giftBase then giftBase:PivotTo(dropBaseStart) end
			if giftLid then giftLid:PivotTo(dropBaseStart * CFrame.new(0, lidHeight, 0)) end

			local dropInfo = TweenInfo.new(0.46, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			if giftBase then tweenPivot(giftBase, dropBaseLand, dropInfo, isCancelled) end
			if giftLid then tweenPivot(giftLid, dropBaseLand * CFrame.new(0, lidHeight, 0), dropInfo, isCancelled) end

			-- SLAM IMPACT!
			task.delay(0.46, function()
				if cancelled() then return end
				if onImpact then onImpact(pCol) end

				-- Hide victim neatly inside the slammed present!
				if victim and victim.Parent then
					for _, dp in victim:GetChildren() do
						if dp:IsA("BasePart") then
							TweenService:Create(dp, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
								Transparency = 1,
								Position = base + V(0, 1.4, 0),
							}):Play()
						end
					end
				end

				-- Snow puff shockwave ring on impact!
				local slamRing = makeFX(stage, S(Vector3.new(0.65, 3.0, 3.0)), Color3.fromRGB(244, 250, 255), Enum.Material.Neon, Enum.PartType.Cylinder, 0.08)
				slamRing.CFrame = CFrame.new(base + V(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
				TweenService:Create(slamRing, TweenInfo.new(0.58, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = S(Vector3.new(0.22, 22, 22)),
					Transparency = 1,
				}):Play()

				-- Anticipation wobble + golden light seam leaks!
				local seamGlow = makeFX(stage, S(Vector3.new(5.2, 0.25, 5.2)), pCol, Enum.Material.Neon, Enum.PartType.Block, 0.15)
				seamGlow.Position = Vector3.new(base.X, landBaseY + lidHeight * 0.46, base.Z)
				TweenService:Create(seamGlow, TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
					Size = S(Vector3.new(7.4, 0.9, 7.4)),
					Transparency = 0.05,
				}):Play()

				for s = 1, 6 do
					task.delay((s - 1) * 0.08, function()
						if cancelled() or not giftBase then return end
						local tilt = (if s % 2 == 0 then 1 else -1) * math.rad(3.5 + s * 0.8)
						giftBase:PivotTo(dropBaseLand * CFrame.Angles(0, 0, tilt))
						if giftLid then giftLid:PivotTo(dropBaseLand * CFrame.new(0, lidHeight + s * 0.16 * scale, 0) * CFrame.Angles(0, 0, -tilt)) end
					end)
				end

				-- LID POPS SKY-HIGH + ERUPTION + GRAND CHRISTMAS TREE FINALE (ACT 4)!
				task.delay(0.58, function()
					if cancelled() then return end
					if onImpact then onImpact(Color3.fromRGB(255, 238, 128)) end
					seamGlow:Destroy()
					if giftBase then giftBase:PivotTo(dropBaseLand) end

					if giftLid then
						tweenPivot(
							giftLid,
							dropBaseLand * CFrame.new(V(8.5, 20.0, 2.0)) * CFrame.Angles(math.rad(68), math.rad(140), math.rad(115)),
							TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							isCancelled
						)
						fadeModel(giftLid, 0.42, 0.55, isCancelled)
					end

					-- Golden Northern-Lights eruption column!
					local beam = makeFX(stage, S(Vector3.new(2.2, 1.0, 2.2)), pCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.12)
					beam.CFrame = CFrame.new(base + V(0, 12, 0)) * CFrame.Angles(0, 0, math.rad(90))
					TweenService:Create(beam, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Size = S(Vector3.new(28, 11.5, 11.5)),
						Transparency = 1,
					}):Play()

					-- Festive ornament & star confetti burst!
					local confColors = {
						Color3.fromRGB(255, 214, 72),
						Color3.fromRGB(238, 46, 56),
						Color3.fromRGB(48, 224, 108),
						Color3.fromRGB(128, 232, 255),
					}
					for i = 1, 20 do
						local a = (i / 20) * math.pi * 2
						local cf = makeFX(stage, S(Vector3.new(0.75, 0.75, 0.75)), confColors[(i % #confColors) + 1], Enum.Material.Neon, if i % 2 == 0 then Enum.PartType.Ball else Enum.PartType.Block, 0)
						cf.Position = base + V(0, 3.8, 0)
						TweenService:Create(cf, TweenInfo.new(1.35 + (i % 4) * 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							CFrame = CFrame.new(base + V(math.cos(a) * (10 + (i % 3) * 3.5), 11 + (i % 5) * 2.2, math.sin(a) * 3.2)) * CFrame.Angles(a, a * 2, a),
							Transparency = 1,
						}):Play()
						cleanup(cf, 2.2)
					end

					-- ACT 4: Towering Snow-Laden Grand Christmas Tree rises majestically from the gift box!
					local tree = SkinRuntime.cloneAsset("Xmas_Fin_PineTree", stage, 1.38 * scale, true, true)
					if tree then
						local tBottom = bottomOffset(tree)
						local tStart = CFrame.new(base.X, base.Y + tBottom - 8.5 * scale, base.Z) * CFrame.Angles(0, math.rad(-25), 0)
						local tEnd   = CFrame.new(base.X, base.Y + tBottom + 2.4 * scale, base.Z)
						tree:PivotTo(tStart)
						tweenPivot(tree, tEnd, TweenInfo.new(1.05, Enum.EasingStyle.Back, Enum.EasingDirection.Out), isCancelled)

						local tLight = Instance.new("PointLight")
						tLight.Color = Color3.fromRGB(255, 224, 128)
						tLight.Brightness = 5.5
						tLight.Range = 32 * scale
						tLight.Shadows = false
						tLight.Parent = frostDisc

						fadeModel(tree, 2.6, 0.75, isCancelled)
					end
					if giftBase then
						fadeModel(giftBase, 2.6, 0.75, isCancelled)
					end
					for _, o in shimmerOrbs do
						if o.Parent then
							TweenService:Create(o, TweenInfo.new(0.8), { Transparency = 1 }):Play()
						end
					end
					task.delay(2.6, function()
						snowEmit.Enabled = false
						TweenService:Create(frostDisc, TweenInfo.new(0.8), { Transparency = 1 }):Play()
						TweenService:Create(frostRim, TweenInfo.new(0.8), { Transparency = 1 }):Play()
					end)
				end)
			end)
		end)
	end)

	return pCol, sCol
end

return ChristmasFinisher
