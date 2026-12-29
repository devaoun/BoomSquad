-- Boom Squad — Style B "Cinematic Stylized" VFX kit
-- Shared client-side effects layered from pooled anchored Parts, ParticleEmitters,
-- PointLights, TweenService rings and the existing camera-shake helpers.
-- Built only from Roblox-native features: Particles, Neon parts, Beams/Lights, Tween + Camera.

local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local CinematicVFX = {}
CinematicVFX.__index = CinematicVFX

local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"
local WHITE = Color3.fromRGB(255, 255, 255)

local function cseq(pairs)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(pairs[1][1], pairs[1][2]),
		ColorSequenceKeypoint.new(pairs[2][1], pairs[2][2]),
		ColorSequenceKeypoint.new(pairs[3][1], pairs[3][2]),
	})
end

local function nseq(pairs)
	local points = {}
	for _, p in ipairs(pairs) do
		table.insert(points, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(points)
end

local function smokeSpec(colorA, colorB, colorC, sizeStart, sizeEnd, lifeMin, lifeMax, speedMin, speedMax, transparencyStart)
	return {
		texture = SMOKE_TEX,
		color = cseq({ { 0, colorA }, { 0.45, colorB }, { 1, colorC } }),
		size = nseq({ { 0, sizeStart }, { 0.35, (sizeStart + sizeEnd) * 0.5 }, { 1, sizeEnd } }),
		transparency = nseq({ { 0, transparencyStart or 0.2 }, { 0.65, (transparencyStart or 0.2) + 0.35 }, { 1, 1 } }),
		lifetime = NumberRange.new(lifeMin, lifeMax),
		speed = NumberRange.new(speedMin, speedMax),
		spread = Vector2.new(180, 180),
		drag = 2.4,
		rotSpeed = NumberRange.new(-28, 28),
		light = 0.04,
	}
end

local function fireSpec(colorA, colorB, colorC, sizeStart, sizeEnd, lifeMin, lifeMax, speedMin, speedMax)
	return {
		texture = FIRE_TEX,
		color = cseq({ { 0, colorA }, { 0.45, colorB }, { 1, colorC } }),
		size = nseq({ { 0, sizeStart }, { 0.5, (sizeStart + sizeEnd) * 0.5 }, { 1, sizeEnd } }),
		transparency = nseq({ { 0, 0.05 }, { 0.6, 0.35 }, { 1, 1 } }),
		lifetime = NumberRange.new(lifeMin, lifeMax),
		speed = NumberRange.new(speedMin, speedMax),
		spread = Vector2.new(180, 180),
		accel = Vector3.new(0, 7, 0),
		drag = 4,
		rotSpeed = NumberRange.new(-55, 55),
		light = 0.85,
	}
end

function CinematicVFX.new(ctx)
	return setmetatable({ ctx = ctx }, CinematicVFX)
end

function CinematicVFX:_anchor(pos: Vector3): Part
	local anchor = self.ctx.makeFXPart(
		self.ctx.fxFolder,
		Vector3.new(0.2, 0.2, 0.2),
		WHITE,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Block,
		1
	)
	anchor.Position = pos
	return anchor
end

function CinematicVFX:_emit(anchor: Part, spec: any, count: number, overrideAccel: Vector3?)
	if count < 1 then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "CinematicParticles"
	emitter.Texture = spec.texture or SMOKE_TEX
	emitter.Color = spec.color or ColorSequence.new(WHITE)
	emitter.Size = spec.size or nseq({ { 0, 1 }, { 1, 2 } })
	emitter.Transparency = spec.transparency or nseq({ { 0, 0 }, { 1, 1 } })
	emitter.Lifetime = spec.lifetime or NumberRange.new(0.4, 0.9)
	emitter.Speed = spec.speed or NumberRange.new(8, 22)
	emitter.SpreadAngle = spec.spread or Vector2.new(180, 180)
	emitter.Acceleration = overrideAccel or spec.accel or Vector3.zero
	emitter.Drag = spec.drag or 2
	emitter.RotSpeed = spec.rotSpeed or NumberRange.new(-30, 30)
	emitter.Rotation = spec.rotation or NumberRange.new(0, 360)
	emitter.LightEmission = spec.light or 0
	emitter.ZOffset = spec.zoffset or 0
	emitter.Enabled = false
	emitter.Parent = anchor
	emitter:Emit(math.max(1, math.floor(count)))
end

function CinematicVFX:_burst(pos: Vector3, items: { any }, duration: number, lightSpec: any?, countScale: number?)
	local scale = countScale or 1
	local anchor = self:_anchor(pos)
	for _, item in ipairs(items) do
		self:_emit(anchor, item.spec, (item.count or 8) * scale, item.accel)
	end
	if lightSpec then
		local light = Instance.new("PointLight")
		light.Color = lightSpec.color or Color3.fromRGB(255, 190, 110)
		light.Brightness = lightSpec.brightness or 4
		light.Range = lightSpec.range or 18
		light.Shadows = false
		light.Parent = anchor
		local fade = TweenService:Create(
			light,
			TweenInfo.new(lightSpec.time or 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Brightness = 0 }
		)
		fade:Play()
	end
	task.delay(duration, function()
		for _, child in ipairs(anchor:GetChildren()) do
			child:Destroy()
		end
		self.ctx.releaseFXPart(anchor)
	end)
end

function CinematicVFX:shockRing(pos: Vector3, color: Color3, startDiameter: number, endDiameter: number, duration: number, thickness: number)
	local ring = self.ctx.makeFXPart(
		self.ctx.fxFolder,
		Vector3.new(thickness, startDiameter, startDiameter),
		color,
		Enum.Material.Neon,
		Enum.PartType.Cylinder,
		0.08
	)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.1)) * CFrame.Angles(0, math.rad(90), 0)
	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(thickness * 0.35, endDiameter, endDiameter),
		Transparency = 1,
	}):Play()
	task.delay(duration + 0.05, function()
		self.ctx.releaseFXPart(ring)
	end)
end

-- Base cinematic explosion layers. The caller still owns the bright core sphere,
-- the shockwave ring, skin-specific shape bursts and damage popups.
function CinematicVFX:explosion(pos: Vector3, radius: number, expDef: any, dense: boolean?)
	local scale = math.clamp(radius / 9.5, 0.42, 2.0)
	local motion = if GuiService.ReducedMotionEnabled then 0.35 elseif dense then 0.55 else 1
	local core = expDef.Core or Color3.fromRGB(255, 244, 200)
	local mid = expDef.Mid or Color3.fromRGB(255, 120, 32)
	local smoke = expDef.Smoke or Color3.fromRGB(90, 82, 76)
	local spark = expDef.Spark or Color3.fromRGB(255, 220, 110)
	local darkSmoke = smoke:Lerp(Color3.fromRGB(20, 17, 18), 0.5)
	local lightSmoke = smoke:Lerp(Color3.fromRGB(214, 204, 190), 0.35)
	local hotWhite = Color3.fromRGB(255, 250, 236)

	local items = {
		-- billowing dark-to-warm smoke body
		{
			count = 18 * scale,
			spec = smokeSpec(
				darkSmoke, smoke, lightSmoke,
				2.2 * scale, 8.8 * scale,
				1.15, 2.2,
				6, 22,
				0.14
			),
		},
		-- warm outer fireball puffs
		{
			count = 15 * scale,
			spec = fireSpec(
				core, mid, smoke,
				1.6 * scale, 5.2 * scale,
				0.35, 0.78,
				14, 42
			),
		},
		-- white-hot inner fireball
		{
			count = 10 * scale,
			spec = fireSpec(
				hotWhite, core, mid,
				0.85 * scale, 2.6 * scale,
				0.22, 0.48,
				8, 26
			),
		},
		-- embers / sparks arcing out and falling
		{
			count = 26 * scale,
			spec = {
				texture = FIRE_TEX,
				color = cseq({ { 0, hotWhite }, { 0.5, spark }, { 1, mid } }),
				size = nseq({ { 0, 0.5 * scale }, { 1, 0.06 } }),
				transparency = nseq({ { 0, 0 }, { 0.55, 0.12 }, { 1, 1 } }),
				lifetime = NumberRange.new(0.45, 1.05),
				speed = NumberRange.new(38, 96),
				spread = Vector2.new(180, 180),
				accel = Vector3.new(0, -34, 0),
				drag = 1.2,
				rotSpeed = NumberRange.new(-180, 180),
				light = 1,
			},
		},
	}
	self:_burst(
		pos + Vector3.new(0, 0, 1.8),
		items,
		2.6,
		{ color = mid:Lerp(hotWhite, 0.5), brightness = 8, range = 22 * scale, time = 0.32 },
		motion
	)

	-- low rolling dust skirt
	local dustColor = smoke:Lerp(Color3.fromRGB(118, 104, 92), 0.45)
	self:_burst(
		pos + Vector3.new(0, -1.2, 1.3),
		{
			{
				count = 12 * scale,
				spec = {
					texture = SMOKE_TEX,
					color = cseq({ { 0, dustColor }, { 0.5, dustColor:Lerp(Color3.fromRGB(190, 176, 158), 0.35) }, { 1, dustColor } }),
					size = nseq({ { 0, 1.8 * scale }, { 0.4, 4.0 * scale }, { 1, 6.8 * scale } }),
					transparency = nseq({ { 0, 0.45 }, { 0.6, 0.65 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.8, 1.5),
					speed = NumberRange.new(10, 24),
					spread = Vector2.new(70, 180),
					accel = Vector3.new(0, -2, 0),
					drag = 3.2,
					rotSpeed = NumberRange.new(-10, 10),
					light = 0.02,
				},
			},
		},
		1.8,
		nil,
		motion * 0.8
	)
end

function CinematicVFX:dust(pos: Vector3, count: number, color: Color3, spread: number, rise: number)
	local items = {
		{
			count = math.max(2, count),
			spec = smokeSpec(
				color:Lerp(Color3.fromRGB(255, 255, 255), 0.25),
				color,
				color:Lerp(Color3.fromRGB(190, 184, 176), 0.45),
				1.0, 3.4,
				0.45, 0.95,
				3, 9,
				0.45
			),
		},
	}
	items[1].spec.accel = Vector3.new(0, rise * 0.7, 0)
	items[1].spec.drag = 2.8
	items[1].spec.spread = Vector2.new(80, 180)
	self:_burst(pos + Vector3.new(0, 0.8, 1.4), items, 1.05, nil, 1)
end

function CinematicVFX:spark(pos: Vector3, color: Color3, scale: number?)
	local s = scale or 1
	self:_burst(
		pos + Vector3.new(0, 0, 1.6),
		{
			{
				count = 7 * s,
				spec = {
					texture = FIRE_TEX,
					color = cseq({ { 0, WHITE }, { 0.5, color }, { 1, color } }),
					size = nseq({ { 0, 0.42 * s }, { 1, 0.05 } }),
					transparency = nseq({ { 0, 0 }, { 0.5, 0.15 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.22, 0.5),
					speed = NumberRange.new(18, 52),
					spread = Vector2.new(180, 180),
					accel = Vector3.new(0, -28, 0),
					drag = 1.6,
					rotSpeed = NumberRange.new(-160, 160),
					light = 1,
				},
			},
		},
		0.62,
		{ color = color, brightness = 2.6, range = 9 + 4 * s, time = 0.22 },
		1
	)
end

function CinematicVFX:waterSplash(pos: Vector3)
	local scale = if GuiService.ReducedMotionEnabled then 0.45 else 1
	local water = Color3.fromRGB(128, 224, 255)
	local foam = Color3.fromRGB(238, 252, 255)
	self:_burst(
		pos + Vector3.new(0, 0.4, 1.6),
		{
			{
				count = 20 * scale,
				spec = {
					texture = SMOKE_TEX,
					color = cseq({ { 0, foam }, { 0.45, water }, { 1, water } }),
					size = nseq({ { 0, 1.6 }, { 0.5, 3.2 }, { 1, 5.4 } }),
					transparency = nseq({ { 0, 0.25 }, { 0.55, 0.5 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.65, 1.25),
					speed = NumberRange.new(10, 28),
					spread = Vector2.new(70, 180),
					accel = Vector3.new(0, 8, 0),
					drag = 2.2,
					rotSpeed = NumberRange.new(-25, 25),
					light = 0.15,
				},
			},
			{
				count = 28 * scale,
				spec = {
					texture = FIRE_TEX,
					color = cseq({ { 0, foam }, { 0.5, water }, { 1, Color3.fromRGB(72, 178, 238) } }),
					size = nseq({ { 0, 0.85 }, { 1, 0.12 } }),
					transparency = nseq({ { 0, 0.02 }, { 0.6, 0.25 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.65, 1.25),
					speed = NumberRange.new(32, 82),
					spread = Vector2.new(150, 180),
					accel = Vector3.new(0, -46, 0),
					drag = 1.1,
					rotSpeed = NumberRange.new(-120, 120),
					light = 0.9,
				},
			},
		},
		1.5,
		{ color = water, brightness = 3.2, range = 18, time = 0.32 },
		scale
	)
end

function CinematicVFX:muzzleBlast(pos: Vector3, dir: Vector3, color: Color3?)
	local base = color or Color3.fromRGB(255, 186, 110)
	local s = if GuiService.ReducedMotionEnabled then 0.45 else 1
	local d = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(1, 0, 0)
	self:_burst(
		pos + Vector3.new(0, 0, 1.5),
		{
			{
				count = 12 * s,
				spec = fireSpec(WHITE, base, base:Lerp(Color3.fromRGB(160, 48, 18), 0.55), 1.0, 2.6, 0.16, 0.34, 3, 9),
				accel = d * 58,
			},
			{
				count = 7 * s,
				spec = smokeSpec(Color3.fromRGB(150, 142, 134), Color3.fromRGB(112, 106, 102), Color3.fromRGB(96, 92, 90), 1.1, 2.8, 0.45, 0.9, 2, 6, 0.5),
				accel = d * 28,
			},
		},
		1.1,
		{ color = base, brightness = 3.8, range = 15, time = 0.22 },
		s
	)
end

function CinematicVFX:impactBurst(pos: Vector3, color: Color3, dir: Vector3?, scale: number?, lightRange: number?)
	local s = scale or 1
	local motion = if GuiService.ReducedMotionEnabled then 0.4 else 1
	local d = if dir and dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 1, 0)
	self:_burst(
		pos + Vector3.new(0, 0, 1.6),
		{
			{
				count = 14 * s * motion,
				spec = {
					texture = FIRE_TEX,
					color = cseq({ { 0, WHITE }, { 0.45, color }, { 1, color:Lerp(Color3.fromRGB(90, 24, 12), 0.5) } }),
					size = nseq({ { 0, 0.62 * s }, { 1, 0.06 } }),
					transparency = nseq({ { 0, 0 }, { 0.5, 0.12 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.25, 0.58),
					speed = NumberRange.new(26 * math.sqrt(s), 68 * math.sqrt(s)),
					spread = Vector2.new(150, 180),
					accel = d * 18 + Vector3.new(0, -18, 0),
					drag = 1.7,
					rotSpeed = NumberRange.new(-160, 160),
					light = 1,
				},
			},
			{
				count = 7 * s * motion,
				spec = smokeSpec(
					color:Lerp(Color3.fromRGB(210, 200, 186), 0.45),
					Color3.fromRGB(128, 122, 114),
					Color3.fromRGB(102, 97, 92),
					1.2 * s, 3.4 * s,
					0.45, 0.95,
					3, 10,
					0.35
				),
				accel = d * 8 + Vector3.new(0, 2.5, 0),
			},
		},
		1.25,
		{ color = color, brightness = 4.2, range = lightRange or (11 + 6 * s), time = 0.26 },
		1
	)
	self:shockRing(pos, color:Lerp(WHITE, 0.35), 1.6 * s, 6.4 * s, 0.3, 0.22 * s)
end

function CinematicVFX:windGust(pos: Vector3, dir: Vector3, strength: number?, color: Color3?)
	local s = if GuiService.ReducedMotionEnabled then 0.45 else 1
	local d = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(1, 0, 0)
	local tint = color or Color3.fromRGB(148, 232, 255)
	local power = strength or 1
	self:_burst(
		pos + Vector3.new(0, 0, 1.6),
		{
			{
				count = 16 * s,
				spec = {
					texture = SMOKE_TEX,
					color = cseq({ { 0, tint:Lerp(WHITE, 0.55) }, { 0.5, tint }, { 1, tint:Lerp(Color3.fromRGB(40, 98, 128), 0.35) } }),
					size = nseq({ { 0, 1.0 }, { 0.5, 2.6 }, { 1, 4.8 } }),
					transparency = nseq({ { 0, 0.55 }, { 0.5, 0.72 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.5, 0.95),
					speed = NumberRange.new(3, 9),
					spread = Vector2.new(35, 60),
					accel = d * (58 * power),
					drag = 1.4,
					rotSpeed = NumberRange.new(-18, 18),
					light = 0.25,
				},
			},
			{
				count = 22 * s,
				spec = {
					texture = FIRE_TEX,
					color = cseq({ { 0, WHITE }, { 0.5, tint }, { 1, tint } }),
					size = nseq({ { 0, 0.55 }, { 1, 0.05 } }),
					transparency = nseq({ { 0, 0.15 }, { 0.6, 0.4 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.35, 0.7),
					speed = NumberRange.new(4, 10),
					spread = Vector2.new(18, 36),
					accel = d * (88 * power),
					drag = 1.1,
					rotSpeed = NumberRange.new(-70, 70),
					light = 0.9,
				},
			},
		},
		1.25,
		{ color = tint, brightness = 3.0, range = 17, time = 0.24 },
		1
	)
	-- long soft ribbons built from additive neon rings for a gust-line silhouette
	for i = 1, 3 do
		local offset = Vector3.new(math.cos(i * 2.1) * 2.2, (i - 2) * 1.5, 2.2)
		self:shockRing(pos + offset + d * 8, tint, 1.2, 4.6 + i * 0.6, 0.34, 0.1)
	end
end

function CinematicVFX:warpBurst(pos: Vector3, color: Color3?)
	local tint = color or Color3.fromRGB(182, 128, 255)
	local s = if GuiService.ReducedMotionEnabled then 0.5 else 1
	self:_burst(
		pos + Vector3.new(0, 0, 1.7),
		{
			{
				count = 20 * s,
				spec = {
					texture = FIRE_TEX,
					color = cseq({ { 0, WHITE }, { 0.4, tint }, { 1, Color3.fromRGB(64, 154, 255) } }),
					size = nseq({ { 0, 0.75 }, { 1, 0.08 } }),
					transparency = nseq({ { 0, 0.04 }, { 0.65, 0.35 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.38, 0.85),
					speed = NumberRange.new(18, 72),
					spread = Vector2.new(26, 180),
					accel = Vector3.new(0, 44, 0),
					drag = 1.6,
					rotSpeed = NumberRange.new(-120, 120),
					light = 1,
				},
			},
			{
				count = 8 * s,
				spec = smokeSpec(tint:Lerp(WHITE, 0.4), tint, tint:Lerp(Color3.fromRGB(48, 38, 112), 0.5), 1.2, 3.6, 0.5, 1.0, 3, 9, 0.5),
				accel = Vector3.new(0, 16, 0),
			},
		},
		1.35,
		{ color = tint, brightness = 5.0, range = 20, time = 0.3 },
		1
	)
end

function CinematicVFX:healBurst(pos: Vector3)
	local green = Color3.fromRGB(96, 244, 166)
	local s = if GuiService.ReducedMotionEnabled then 0.5 else 1
	self:_burst(
		pos + Vector3.new(0, -0.4, 1.7),
		{
			{
				count = 20 * s,
				spec = {
					texture = FIRE_TEX,
					color = cseq({ { 0, WHITE }, { 0.45, green }, { 1, Color3.fromRGB(36, 168, 108) } }),
					size = nseq({ { 0, 0.65 }, { 1, 0.08 } }),
					transparency = nseq({ { 0, 0.05 }, { 0.65, 0.35 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.65, 1.25),
					speed = NumberRange.new(16, 44),
					spread = Vector2.new(36, 180),
					accel = Vector3.new(0, 36, 0),
					drag = 1.4,
					rotSpeed = NumberRange.new(-60, 60),
					light = 1,
				},
			},
			{
				count = 7 * s,
				spec = smokeSpec(green:Lerp(WHITE, 0.5), green, green:Lerp(Color3.fromRGB(28, 112, 82), 0.4), 1.2, 3.2, 0.7, 1.3, 2, 7, 0.55),
				accel = Vector3.new(0, 18, 0),
			},
		},
		1.6,
		{ color = green, brightness = 4.2, range = 16, time = 0.5 },
		1
	)
end

function CinematicVFX:jetPuff(pos: Vector3)
	local motion = if GuiService.ReducedMotionEnabled then 0.35 else 1
	local orange = Color3.fromRGB(255, 168, 74)
	self:_burst(
		pos + Vector3.new(0, 0, 1.3),
		{
			{
				count = 5 * motion,
				spec = fireSpec(
					WHITE, orange, Color3.fromRGB(214, 68, 30),
					0.55, 1.8,
					0.14, 0.3,
					3, 9
				),
				accel = Vector3.new(0, -48, 0),
			},
			{
				count = 3 * motion,
				spec = smokeSpec(
					Color3.fromRGB(160, 150, 140), Color3.fromRGB(112, 106, 102), Color3.fromRGB(92, 88, 86),
					0.7, 2.2,
					0.35, 0.75,
					1, 5,
					0.5
				),
				accel = Vector3.new(0, -10, 0),
				drag = 2.4,
			},
		},
		0.85,
		{ color = orange, brightness = 2.4, range = 10, time = 0.18 },
		1
	)
end

function CinematicVFX:ufoLaunch(pos: Vector3, vel: Vector3)
	local cyan = Color3.fromRGB(120, 234, 255)
	local magenta = Color3.fromRGB(255, 108, 208)
	local s = if GuiService.ReducedMotionEnabled then 0.5 else 1
	local back = if vel.Magnitude > 0.01 then -vel.Unit else Vector3.new(0, -1, 0)
	self:_burst(
		pos + Vector3.new(0, 0, 1.8),
		{
			{
				count = 16 * s,
				spec = {
					texture = FIRE_TEX,
					color = cseq({ { 0, WHITE }, { 0.45, cyan }, { 1, magenta } }),
					size = nseq({ { 0, 0.7 }, { 1, 0.06 } }),
					transparency = nseq({ { 0, 0 }, { 0.6, 0.3 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.4, 0.85),
					speed = NumberRange.new(10, 44),
					spread = Vector2.new(90, 180),
					accel = back * 22 + Vector3.new(0, 8, 0),
					drag = 1.8,
					rotSpeed = NumberRange.new(-100, 100),
					light = 1,
				},
			},
			{
				count = 8 * s,
				spec = smokeSpec(cyan:Lerp(WHITE, 0.45), cyan, magenta, 1.0, 2.8, 0.55, 1.05, 2, 7, 0.55),
				accel = Vector3.new(0, 5, 0),
			},
		},
		1.35,
		{ color = cyan, brightness = 4.4, range = 18, time = 0.35 },
		1
	)
	self:shockRing(pos, magenta, 1.6, 7.2, 0.34, 0.22)
end

function CinematicVFX:ultPulse(pos: Vector3, color: Color3, scale: number?)
	local s = scale or 1.5
	local motion = if GuiService.ReducedMotionEnabled then 0.4 else 1
	self:_burst(
		pos + Vector3.new(0, 0, 1.8),
		{
			{
				count = 26 * s * motion,
				spec = fireSpec(WHITE, color, color:Lerp(Color3.fromRGB(70, 28, 22), 0.55), 1.4 * s, 5.2 * s, 0.45, 1.0, 24, 78),
			},
			{
				count = 16 * s * motion,
				spec = smokeSpec(
					color:Lerp(Color3.fromRGB(70, 62, 60), 0.5),
					Color3.fromRGB(76, 70, 68),
					Color3.fromRGB(164, 148, 132),
					2.2 * s, 7.4 * s,
					1.0, 1.9,
					6, 20,
					0.2
				),
			},
			{
				count = 22 * s * motion,
				spec = {
					texture = FIRE_TEX,
					color = cseq({ { 0, WHITE }, { 0.5, color }, { 1, color:Lerp(Color3.fromRGB(100, 30, 20), 0.5) } }),
					size = nseq({ { 0, 0.55 * s }, { 1, 0.06 } }),
					transparency = nseq({ { 0, 0 }, { 0.55, 0.15 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.55, 1.2),
					speed = NumberRange.new(44 * math.sqrt(s), 110 * math.sqrt(s)),
					spread = Vector2.new(180, 180),
					accel = Vector3.new(0, -28, 0),
					drag = 1.2,
					rotSpeed = NumberRange.new(-180, 180),
					light = 1,
				},
			},
		},
		2.3,
		{ color = color, brightness = 9, range = 26 * s, time = 0.42 },
		1
	)
end

function CinematicVFX:swingTrail(center: Vector3, dir: Vector3, color: Color3, scale: number?)
	-- A soft additive arc streak for melee swings; the caller keeps its crisp Part arc.
	local s = scale or 1
	local d = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(1, 0, 0)
	self:_burst(
		center + d * 1.6 + Vector3.new(0, 0.2, 2.0),
		{
			{
				count = 10 * s,
				spec = {
					texture = FIRE_TEX,
					color = cseq({ { 0, WHITE }, { 0.45, color }, { 1, color } }),
					size = nseq({ { 0, 0.55 * s }, { 1, 0.06 } }),
					transparency = nseq({ { 0, 0.1 }, { 0.55, 0.35 }, { 1, 1 } }),
					lifetime = NumberRange.new(0.16, 0.3),
					speed = NumberRange.new(14, 30),
					spread = Vector2.new(60, 120),
					accel = d * 10,
					drag = 1.8,
					rotSpeed = NumberRange.new(-120, 120),
					light = 0.9,
				},
			},
		},
		0.55,
		{ color = color, brightness = 2.5, range = 12, time = 0.18 },
		1
	)
end

return CinematicVFX
