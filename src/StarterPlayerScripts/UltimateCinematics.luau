-- Epic Ultimate Sky-Strike VFX & Dynamic Camera Choreography for Boom Squad F5 Weapons!
-- Handles: AirDrop bomber tracking, ThunderBolt sky-charge + jagged multi-bolt, IceStorm blizzard vortex,
-- MeteorRain fiery sky-rift, FireRain ember cloud line. Respects ReducedMotionEnabled & restores Lighting/Camera cleanly.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WeaponMeshData = require(Shared:WaitForChild("WeaponMeshData"))

local UltimateCinematics = {}

export type CamOverride = {
	focus: Vector3,
	camZ: number,
	lerpSpeed: number,
}

type ActiveCamShot = {
	startedAt: number,
	duration: number,
	evalFn: (elapsed: number, t: number) -> CamOverride?,
}

local function makeFXPart(parent: Instance, size: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType, trans: number): Part
	local p = Instance.new("Part")
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = trans
	p.Parent = parent
	return p
end

local function spawnJaggedBolt(fxFolder: Folder, topPos: Vector3, botPos: Vector3, mainColor: Color3, thickness: number, life: number, segs: number, jitterX: number)
	local prev = topPos
	for i = 1, segs do
		local frac = i / segs
		local base = topPos:Lerp(botPos, frac)
		local offX = if i < segs then (math.random() - 0.5) * 2 * jitterX else 0
		local nxt = Vector3.new(base.X + offX, base.Y, base.Z)
		local delta = nxt - prev
		local len = math.max(0.5, delta.Magnitude)
		local seg = makeFXPart(fxFolder, Vector3.new(thickness, len, thickness * 0.6), mainColor, Enum.Material.Neon, Enum.PartType.Block, 0.02)
		seg.CFrame = CFrame.new((prev + nxt) * 0.5) * CFrame.Angles(0, 0, math.atan2(delta.Y, delta.X) + math.pi * 0.5)
		TweenService:Create(seg, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(thickness * 0.14, len, thickness * 0.12),
			Transparency = 1,
		}):Play()
		task.delay(life + 0.05, function() seg:Destroy() end)
		prev = nxt
	end
end

local function spawnStormCloudCluster(fxFolder: Folder, center: Vector3, width: number, color: Color3, accentCol: Color3, duration: number, swirl: boolean): Model
	local m = Instance.new("Model")
	m.Name = "UltStormCloud"
	local cloudEntries: { { mdl: Model, ox: number, oy: number, oz: number, baseScale: number } } = {}
	local count = 4
	local anyMesh = false
	for i = 1, count do
		local frac = if count > 1 then (i - 1) / (count - 1) else 0.5
		local ox = (frac - 0.5) * width
		local oy = math.sin(frac * math.pi) * 3.4 + (math.random() - 0.5) * 1.8
		local oz = (math.random() - 0.5) * 2.2
		local sc = 2.6 + math.random() * 1.2
		local cm = WeaponMeshData.cloneAsset("Prop_StormCloud", nil, sc, true, false)
		if cm then
			anyMesh = true
			for _, d in cm:GetDescendants() do
				if d:IsA("BasePart") then
					d.CastShadow = false
					if d.Name:find("_Primary") then d.Color = color
					elseif d.Name:find("_Secondary") then d.Color = color:Lerp(accentCol, 0.38)
					elseif d.Name:find("_Glow") then d.Color = accentCol; d.Material = Enum.Material.Neon end
					d.Transparency = 0.08
				end
			end
			cm:PivotTo(CFrame.new(center + Vector3.new(ox, oy, oz)))
			cm.Parent = m
			table.insert(cloudEntries, { mdl = cm, ox = ox, oy = oy, oz = oz, baseScale = sc })
		end
	end
	if anyMesh then
		m.Parent = fxFolder
		local t0 = os.clock()
		task.spawn(function()
			while m.Parent and (os.clock() - t0) < duration - 0.45 do
				local el = os.clock() - t0
				for idx, rec in cloudEntries do
					if rec.mdl.Parent then
						local driftX = if swirl then math.sin(el * 3.0 + idx * 0.9) * 3.2 else math.sin(el * 1.4 + idx) * 1.4
						local bobY = math.cos(el * 2.2 + idx * 0.7) * 1.0
						rec.mdl:PivotTo(CFrame.new(center + Vector3.new(rec.ox + driftX, rec.oy + bobY, rec.oz)))
					end
				end
				task.wait(0.05)
			end
			for _, rec in cloudEntries do
				for _, d in rec.mdl:GetDescendants() do
					if d:IsA("BasePart") then
						TweenService:Create(d, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
					end
				end
			end
			task.delay(0.5, function() if m.Parent then m:Destroy() end end)
		end)
		return m
	end

	local parts: { { p: Part, ox: number, oy: number, oz: number, baseSize: Vector3 } } = {}
	local pCount = 7
	for i = 1, pCount do
		local frac = (i - 1) / math.max(1, pCount - 1)
		local ox = (frac - 0.5) * width
		local oy = math.sin(frac * math.pi) * 3.8 + (math.random() - 0.5) * 2.2
		local oz = (math.random() - 0.5) * 2.4
		local sz = Vector3.new(8 + math.random() * 5, 5.2 + math.random() * 2.8, 5.5)
		local p = makeFXPart(m, Vector3.new(0.5, 0.5, 0.5), color:Lerp(accentCol, math.random() * 0.35), Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.9)
		p.Position = center + Vector3.new(ox, oy, oz)
		TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = sz,
			Transparency = 0.12,
		}):Play()
		table.insert(parts, { p = p, ox = ox, oy = oy, oz = oz, baseSize = sz })
	end
	m.Parent = fxFolder

	-- Animate slight brooding swirl & smooth fade-out at the end
	local t0 = os.clock()
	task.spawn(function()
		while m.Parent and (os.clock() - t0) < duration - 0.45 do
			local el = os.clock() - t0
			for idx, rec in parts do
				if rec.p.Parent then
					local driftX = if swirl then math.sin(el * 3.2 + idx * 0.9) * 2.8 else math.sin(el * 1.4 + idx) * 1.2
					local bobY = math.cos(el * 2.4 + idx * 0.7) * 0.9
					rec.p.Position = center + Vector3.new(rec.ox + driftX, rec.oy + bobY, rec.oz)
				end
			end
			task.wait(0.05)
		end
		for _, rec in parts do
			if rec.p.Parent then
				TweenService:Create(rec.p, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Size = rec.baseSize * 1.15,
					Transparency = 1,
				}):Play()
			end
		end
		task.delay(0.5, function()
			if m.Parent then m:Destroy() end
		end)
	end)
	return m
end

function UltimateCinematics.create(fxFolder: Folder, hudParent: Instance, deps: {
	addTrauma: (amount: number) -> (),
	addZoomPunch: (amount: number) -> (),
	popup: (pos: Vector3, text: string, color: Color3, size: number) -> (),
	isShakeEnabled: () -> boolean,
})
	-- Non-destructive temporary tint effect for dramatic ultimate skies (always fades back to neutral!)
	local tintCC = Lighting:FindFirstChild("BoomUltTint") :: ColorCorrectionEffect?
	if not tintCC then
		tintCC = Instance.new("ColorCorrectionEffect")
		tintCC.Name = "BoomUltTint"
		tintCC.TintColor = Color3.new(1, 1, 1)
		tintCC.Brightness = 0
		tintCC.Contrast = 0
		tintCC.Saturation = 0
		tintCC.Enabled = true
		tintCC.Parent = Lighting
	end

	-- Subtle full-screen flash overlay (for thunder strike climax, respects ReducedMotionEnabled!)
	local flashFrame = Instance.new("Frame")
	flashFrame.Name = "UltFlashOverlay"
	flashFrame.Size = UDim2.fromScale(1, 1)
	flashFrame.BackgroundColor3 = Color3.fromRGB(255, 250, 210)
	flashFrame.BackgroundTransparency = 1
	flashFrame.BorderSizePixel = 0
	flashFrame.ZIndex = 90
	flashFrame.Active = false
	flashFrame.Parent = hudParent

	local activeCamShot: ActiveCamShot? = nil
	local activeTintSeq = 0
	local activeBannerGui: Frame? = nil

	local function canPlayMotion(): boolean
		return (not GuiService.ReducedMotionEnabled) and deps.isShakeEnabled()
	end

	local function triggerSkyTint(tintCol: Color3, brightness: number, contrast: number, holdSec: number, fadeIn: number, fadeOut: number)
		activeTintSeq += 1
		local mySeq = activeTintSeq
		TweenService:Create(tintCC, TweenInfo.new(fadeIn, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			TintColor = tintCol,
			Brightness = brightness,
			Contrast = contrast,
		}):Play()
		task.delay(fadeIn + holdSec, function()
			if activeTintSeq == mySeq and tintCC and tintCC.Parent then
				TweenService:Create(tintCC, TweenInfo.new(fadeOut, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), {
					TintColor = Color3.new(1, 1, 1),
					Brightness = 0,
					Contrast = 0,
				}):Play()
			end
		end)
	end

	local function triggerFlash(color: Color3, peakAlpha: number, fadeSec: number)
		if GuiService.ReducedMotionEnabled then return end
		flashFrame.BackgroundColor3 = color
		flashFrame.BackgroundTransparency = 1 - peakAlpha
		TweenService:Create(flashFrame, TweenInfo.new(fadeSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
	end

	local function showUltBanner(title: string, color: Color3, holdSec: number)
		if activeBannerGui then
			activeBannerGui:Destroy()
			activeBannerGui = nil
		end
		local pill = Instance.new("Frame")
		pill.Name = "UltBanner"
		pill.AnchorPoint = Vector2.new(0.5, 1)
		pill.Position = UDim2.new(0.5, 0, 1, -142)
		pill.Size = UDim2.fromOffset(300, 44)
		pill.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
		pill.BackgroundTransparency = 0.12
		pill.BorderSizePixel = 0
		pill.ZIndex = 65
		pill.Parent = hudParent
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = pill
		local s = Instance.new("UIStroke")
		s.Color = color
		s.Thickness = 2.6
		s.Parent = pill
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.SourceSansBold
		lbl.TextSize = 24
		lbl.TextColor3 = color
		lbl.TextStrokeColor3 = Color3.fromRGB(8, 10, 16)
		lbl.TextStrokeTransparency = 0
		lbl.Text = title
		lbl.ZIndex = 66
		lbl.Parent = pill
		activeBannerGui = pill

		pill.Size = UDim2.fromOffset(180, 36)
		TweenService:Create(pill, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(300, 44),
		}):Play()
		task.delay(holdSec, function()
			if activeBannerGui == pill and pill.Parent then
				TweenService:Create(pill, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					BackgroundTransparency = 1,
				}):Play()
				TweenService:Create(lbl, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					TextTransparency = 1,
					TextStrokeTransparency = 1,
				}):Play()
				TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Transparency = 1,
				}):Play()
				task.delay(0.28, function()
					if pill.Parent then pill:Destroy() end
					if activeBannerGui == pill then activeBannerGui = nil end
				end)
			end
		end)
	end

	-- 1) AIR DROP: Follow heavy bomber flying across dramatic sky (~5.6s total!), then linger on bomb impact zone!
	local function playAirDrop(targetPos: Vector3, planeModel: Model?)
		local tx = targetPos.X
		local planeY = Config.AIR_DROP.PLANE_Y
		showUltBanner("เครื่องบินทิ้งระเบิดกำลังมา!", Color3.fromRGB(255, 112, 82), 4.0)
		triggerSkyTint(Color3.fromRGB(255, 220, 206), -0.07, 0.10, 4.5, 0.35, 0.95)
		deps.addTrauma(0.20)

		-- Red ground smoke flare marking drop zone
		local flare = makeFXPart(fxFolder, Vector3.new(1.5, 92, 0.4), Color3.fromRGB(255, 68, 56), Enum.Material.Neon, Enum.PartType.Block, 0.42)
		flare.Position = Vector3.new(tx, 34, Config.PLANE_Z + 4.4)
		TweenService:Create(flare, TweenInfo.new(4.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.15, 92, 0.15),
			Transparency = 1,
		}):Play()
		task.delay(4.3, function() flare:Destroy() end)

		if canPlayMotion() then
			local startAt = os.clock()
			activeCamShot = {
				startedAt = startAt,
				duration = 5.6,
				evalFn = function(el: number, _t: number): CamOverride?
					if el < 3.45 and planeModel and planeModel.Parent then
						local px = planeModel:GetPivot().Position.X
						-- Smoothly track bomber across sky while framing target zone ahead
						local focusX = math.clamp(px, -95, 95)
						return { focus = Vector3.new(focusX, planeY - 20, Config.PLANE_Z), camZ = 154, lerpSpeed = 5.2 }
					end
					-- Swing down & linger over the explosions!
					return { focus = Vector3.new(tx, 18, Config.PLANE_Z), camZ = 136, lerpSpeed = 4.2 }
				end,
			}
		end
	end

	-- 2) THUNDER BOLT: Epic Valorant-paced sky-charge! (~1.85s build-up + ~2.6s aftermath = ~4.5s total!)
	local function playThunderCharge(strikePos: Vector3, chargeDur: number)
		local tx = strikePos.X
		local cloudCenter = Vector3.new(tx, 84, Config.PLANE_Z + 2.0)
		showUltBanner("กำลังชาร์จสายฟ้าพิฆาต!", Color3.fromRGB(255, 240, 88), chargeDur + 1.4)
		triggerSkyTint(Color3.fromRGB(136, 158, 224), -0.26, 0.22, chargeDur + 1.45, 0.40, 1.05)
		spawnStormCloudCluster(fxFolder, cloudCenter, 40, Color3.fromRGB(44, 52, 74), Color3.fromRGB(92, 118, 184), chargeDur + 2.8, true)
		deps.addTrauma(0.28)

		-- Vertical rising charge beam connecting ground lock to cloud
		local beamH = math.max(12, cloudCenter.Y - strikePos.Y)
		local beam = makeFXPart(fxFolder, Vector3.new(0.45, beamH, 0.3), Color3.fromRGB(255, 244, 128), Enum.Material.Neon, Enum.PartType.Block, 0.55)
		beam.Position = Vector3.new(tx, strikePos.Y + beamH * 0.5, Config.PLANE_Z + 4.4)
		TweenService:Create(beam, TweenInfo.new(chargeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = Vector3.new(4.2, beamH, 0.9),
			Transparency = 0.06,
		}):Play()
		task.delay(chargeDur + 0.1, function() beam:Destroy() end)

		-- Concentric shrinking lock ring on the ground
		local ring = makeFXPart(fxFolder, Vector3.new(0.45, 38, 38), Color3.fromRGB(255, 240, 92), Enum.Material.Neon, Enum.PartType.Cylinder, 0.50)
		ring.CFrame = CFrame.new(tx, strikePos.Y + 0.4, Config.PLANE_Z + 4.2) * CFrame.Angles(0, math.rad(90), 0)
		TweenService:Create(ring, TweenInfo.new(chargeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = Vector3.new(0.65, 4.5, 4.5),
			Transparency = 0.04,
		}):Play()
		task.delay(chargeDur + 0.1, function() ring:Destroy() end)

		-- Escalating crackle arcs dancing inside the storm cloud during full charge!
		task.spawn(function()
			local t0 = os.clock()
			while (os.clock() - t0) < chargeDur - 0.12 do
				local frac = (os.clock() - t0) / chargeDur
				local a = Vector3.new(tx + (math.random() - 0.5) * (24 - frac * 10), 86, Config.PLANE_Z + 3.5)
				local b = a + Vector3.new((math.random() - 0.5) * 14, -18 - frac * 22, 0)
				spawnJaggedBolt(fxFolder, a, b, Color3.fromRGB(192, 236, 255), 0.75 + frac * 0.6, 0.22, 5, 2.6)
				task.wait(math.max(0.09, 0.20 - frac * 0.10))
			end
		end)

		if canPlayMotion() then
			activeCamShot = {
				startedAt = os.clock(),
				duration = chargeDur + 2.65,
				evalFn = function(el: number, _t: number): CamOverride?
					if el < chargeDur * 0.78 then
						-- Pan UP and hold on the storm clouds charging down!
						return { focus = Vector3.new(tx, 58, Config.PLANE_Z), camZ = 150, lerpSpeed = 4.2 }
					else
						-- Whip-track straight down to ground & linger on the crater aftermath!
						return { focus = Vector3.new(tx, math.max(strikePos.Y + 6, 4), Config.PLANE_Z), camZ = 114, lerpSpeed = 8.2 }
					end
				end,
			}
		end
	end

	local function playThunderImpact(strikePos: Vector3)
		local tx = strikePos.X
		local zFX = Config.PLANE_Z + 4.5
		triggerFlash(Color3.fromRGB(255, 252, 210), 0.55, 0.58)
		deps.addTrauma(0.95)
		deps.addZoomPunch(16.0)

		-- Dramatic sculpted 3D Lightning Bolt hero mesh flashing down at climax!
		local boltMesh = WeaponMeshData.cloneAsset("Ult_LightningBolt", fxFolder, 14.0, true, false)
		if boltMesh then
			boltMesh:PivotTo(CFrame.new(tx, strikePos.Y + 38, zFX + 0.4))
			task.delay(0.55, function()
				for _, d in boltMesh:GetDescendants() do
					if d:IsA("BasePart") then
						TweenService:Create(d, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
					end
				end
			end)
			task.delay(1.02, function() if boltMesh.Parent then boltMesh:Destroy() end end)
		end

		-- Triple jagged lightning strike lingering dramatically (~1.0s!) + secondary aftershock arcs!
		spawnJaggedBolt(fxFolder, Vector3.new(tx, 92, zFX), Vector3.new(tx, strikePos.Y, zFX), Color3.fromRGB(255, 255, 255), 3.2, 0.95, 9, 4.4)
		spawnJaggedBolt(fxFolder, Vector3.new(tx, 92, zFX - 0.1), Vector3.new(tx, strikePos.Y, zFX - 0.1), Color3.fromRGB(255, 232, 68), 6.0, 0.85, 8, 5.2)
		spawnJaggedBolt(fxFolder, Vector3.new(tx - 7, 78, zFX), Vector3.new(tx - 16, strikePos.Y + 5, zFX), Color3.fromRGB(168, 224, 255), 1.6, 0.72, 6, 3.2)
		spawnJaggedBolt(fxFolder, Vector3.new(tx + 6, 76, zFX), Vector3.new(tx + 15, strikePos.Y + 7, zFX), Color3.fromRGB(168, 224, 255), 1.6, 0.72, 6, 3.2)
		task.delay(0.32, function()
			spawnJaggedBolt(fxFolder, Vector3.new(tx + 1, 90, zFX), Vector3.new(tx, strikePos.Y, zFX), Color3.fromRGB(255, 248, 178), 1.8, 0.55, 8, 3.6)
		end)

		-- Expanding electric shockwave rings at impact
		for rIdx = 1, 2 do
			local wave = makeFXPart(fxFolder, Vector3.new(0.6, 4, 4), if rIdx == 1 then Color3.fromRGB(255, 240, 108) else Color3.fromRGB(168, 228, 255), Enum.Material.Neon, Enum.PartType.Cylinder, 0.05)
			wave.CFrame = CFrame.new(tx, strikePos.Y + 0.6, zFX) * CFrame.Angles(0, math.rad(90), 0)
			TweenService:Create(wave, TweenInfo.new(0.65 + rIdx * 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.25, 36 + rIdx * 10, 36 + rIdx * 10),
				Transparency = 1,
			}):Play()
			task.delay(1.0 + rIdx * 0.3, function() wave:Destroy() end)
		end
		deps.popup(strikePos + Vector3.new(0, 9, 3), "เปรี้ยง!!", Color3.fromRGB(255, 244, 98), 38)
	end

	-- 3) ICE STORM: Swirling Arctic Blizzard Vortex (~4.5s total!)
	local function playIceStorm(tx: number, spreadX: number)
		showUltBanner("พายุน้ำแข็งพิฆาต!", Color3.fromRGB(118, 228, 255), 3.6)
		triggerSkyTint(Color3.fromRGB(186, 228, 255), -0.09, 0.12, 3.8, 0.35, 0.95)
		spawnStormCloudCluster(fxFolder, Vector3.new(tx, 78, Config.PLANE_Z + 2.0), spreadX + 14, Color3.fromRGB(182, 224, 248), Color3.fromRGB(108, 198, 248), 4.6, true)
		deps.addTrauma(0.28)

		-- Spinning sculpted 3D Blizzard Vortex tornado funnel!
		local vortex = WeaponMeshData.cloneAsset("Ult_BlizzardVortex", fxFolder, 9.5, true, false)
		if vortex then
			task.spawn(function()
				local vt0 = os.clock()
				while vortex.Parent and (os.clock() - vt0) < 4.1 do
					local el = os.clock() - vt0
					local sway = math.sin(el * 2.5) * 3.8
					vortex:PivotTo(CFrame.new(tx + sway, 46, Config.PLANE_Z + 1.8) * CFrame.Angles(0, el * 5.2, 0))
					task.wait(0.03)
				end
				for _, d in vortex:GetDescendants() do
					if d:IsA("BasePart") then
						TweenService:Create(d, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
					end
				end
				task.delay(0.5, function() if vortex.Parent then vortex:Destroy() end end)
			end)
		end

		-- Crisp diagonal blizzard streaks running across the entire storm duration
		task.spawn(function()
			for _ = 1, 28 do
				local sx = tx + (math.random() - 0.5) * (spreadX + 20)
				local sy = 36 + math.random() * 44
				local streak = makeFXPart(fxFolder, Vector3.new(8.0, 0.38, 0.25), Color3.fromRGB(218, 246, 255), Enum.Material.Neon, Enum.PartType.Block, 0.28)
				streak.CFrame = CFrame.new(sx, sy, Config.PLANE_Z + 4.4) * CFrame.Angles(0, 0, -math.rad(68))
				TweenService:Create(streak, TweenInfo.new(0.58, Enum.EasingStyle.Linear), {
					Position = Vector3.new(sx - 12, sy - 38, Config.PLANE_Z + 4.4),
					Transparency = 1,
				}):Play()
				task.delay(0.62, function() streak:Destroy() end)
				task.wait(0.13)
			end
		end)

		if canPlayMotion() then
			activeCamShot = {
				startedAt = os.clock(),
				duration = 4.6,
				evalFn = function(_el: number, _t: number): CamOverride?
					return { focus = Vector3.new(tx, 34, Config.PLANE_Z), camZ = 154, lerpSpeed = 4.2 }
				end,
			}
		end
	end

	-- 4) METEOR RAIN: Volcanic Ember Sky-Rift & wide apocalypse camera (~4.8s total!)
	local function playMeteorRain(tx: number, spreadX: number)
		showUltBanner("ฝนอุกกาบาตล้างผลาญ!", Color3.fromRGB(255, 102, 52), 3.8)
		triggerSkyTint(Color3.fromRGB(255, 178, 132), -0.16, 0.18, 4.0, 0.38, 1.0)
		spawnStormCloudCluster(fxFolder, Vector3.new(tx - 16, 86, Config.PLANE_Z + 2.0), spreadX + 16, Color3.fromRGB(64, 34, 30), Color3.fromRGB(255, 118, 42), 5.0, false)
		deps.addTrauma(0.34)

		-- Fiery sculpted 3D Sky-Rift tearing open at top-left sky entry!
		local riftMesh = WeaponMeshData.cloneAsset("Ult_SkyRift", fxFolder, 7.6, true, false)
		if riftMesh then
			riftMesh:PivotTo(CFrame.new(tx - 20, 82, Config.PLANE_Z + 4.2) * CFrame.Angles(0, 0, -math.rad(16)))
			task.delay(2.8, function()
				for _, d in riftMesh:GetDescendants() do
					if d:IsA("BasePart") then
						TweenService:Create(d, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
					end
				end
			end)
			task.delay(3.55, function() if riftMesh.Parent then riftMesh:Destroy() end end)
		else
			local rift = makeFXPart(fxFolder, Vector3.new(32, 2.8, 0.4), Color3.fromRGB(255, 128, 36), Enum.Material.Neon, Enum.PartType.Block, 0.15)
			rift.CFrame = CFrame.new(tx - 20, 82, Config.PLANE_Z + 4.2) * CFrame.Angles(0, 0, -math.rad(16))
			TweenService:Create(rift, TweenInfo.new(3.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(48, 0.45, 0.2),
				Transparency = 1,
			}):Play()
			task.delay(3.5, function() rift:Destroy() end)
		end

		if canPlayMotion() then
			activeCamShot = {
				startedAt = os.clock(),
				duration = 4.9,
				evalFn = function(el: number, _t: number): CamOverride?
					if el < 1.25 then
						return { focus = Vector3.new(tx - 14, 52, Config.PLANE_Z), camZ = 158, lerpSpeed = 4.2 }
					end
					return { focus = Vector3.new(tx, 26, Config.PLANE_Z), camZ = 148, lerpSpeed = 3.8 }
				end,
			}
		end
	end

	-- 5) FIRE RAIN: Blazing Inferno Cloud Bank sweeping across the strip (~4.4s total!)
	local function playFireRain(tx: number, spreadX: number)
		showUltBanner("ทะเลเพลิงถล่มจากฟ้า!", Color3.fromRGB(255, 148, 38), 3.6)
		triggerSkyTint(Color3.fromRGB(255, 204, 152), -0.10, 0.14, 3.8, 0.32, 0.95)
		spawnStormCloudCluster(fxFolder, Vector3.new(tx, 76, Config.PLANE_Z + 2.0), spreadX + 12, Color3.fromRGB(74, 38, 26), Color3.fromRGB(255, 138, 32), 4.6, true)
		deps.addTrauma(0.26)

		if canPlayMotion() then
			activeCamShot = {
				startedAt = os.clock(),
				duration = 4.5,
				evalFn = function(_el: number, _t: number): CamOverride?
					return { focus = Vector3.new(tx, 32, Config.PLANE_Z), camZ = 150, lerpSpeed = 4.0 }
				end,
			}
		end
	end

	local function getCameraOverride(now: number): CamOverride?
		local shot = activeCamShot
		if not shot then return nil end
		local el = now - shot.startedAt
		if el >= shot.duration then
			activeCamShot = nil
			return nil
		end
		return shot.evalFn(el, el / shot.duration)
	end

	local function clear()
		activeCamShot = nil
		activeTintSeq += 1
		if tintCC and tintCC.Parent then
			tintCC.TintColor = Color3.new(1, 1, 1)
			tintCC.Brightness = 0
			tintCC.Contrast = 0
		end
		flashFrame.BackgroundTransparency = 1
		if activeBannerGui then
			activeBannerGui:Destroy()
			activeBannerGui = nil
		end
	end

	return {
		playAirDrop = playAirDrop,
		playThunderCharge = playThunderCharge,
		playThunderImpact = playThunderImpact,
		playIceStorm = playIceStorm,
		playMeteorRain = playMeteorRain,
		playFireRain = playFireRain,
		getCameraOverride = getCameraOverride,
		clear = clear,
	}
end

return UltimateCinematics
