local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UITheme = require(Shared:WaitForChild("UITheme"))
local LegoMapBuilders = require(Shared:WaitForChild("LegoMapBuilders"))
local WeaponModels = require(Shared:WaitForChild("WeaponModels"))
local LobbyConfig = require(Shared:WaitForChild("LobbyConfig"))
local FinisherEffects = require(Shared:WaitForChild("FinisherEffects"))
local SkinShowcaseModal = require(script.Parent:WaitForChild("SkinShowcaseModal"))
local SkinRuntime = require(Shared:WaitForChild("Skins"):WaitForChild("SkinRuntime"))
local EffectBadge = require(script.Parent:WaitForChild("EffectBadge"))
local AimReticle = require(script.Parent:WaitForChild("AimReticle"))
local UltimateCinematics = require(script.Parent:WaitForChild("UltimateCinematics"))
local SkinCollectionPanel = require(script.Parent:WaitForChild("SkinCollectionPanel"))
local CinematicVFX = require(script.Parent:WaitForChild("CinematicVFX"))

local remotes = ReplicatedStorage:WaitForChild(Config.REMOTES_FOLDER)
local fireRemote = remotes:WaitForChild(Config.REMOTE_FIRE) :: RemoteEvent
local selectWeaponRemote = remotes:WaitForChild(Config.REMOTE_SELECT_WEAPON) :: RemoteEvent
local resetRemote = remotes:WaitForChild(Config.REMOTE_RESET) :: RemoteEvent
local setWindRemote = remotes:WaitForChild(Config.REMOTE_SET_WIND) :: RemoteEvent
local explosionFXRemote = remotes:WaitForChild(Config.REMOTE_EXPLOSION_FX) :: RemoteEvent
local feedbackFXRemote = remotes:WaitForChild(Config.REMOTE_FEEDBACK_FX) :: RemoteEvent
local rocketStateRemote = remotes:WaitForChild(Config.REMOTE_ROCKET_STATE) :: RemoteEvent
local aimUpdateRemote = remotes:WaitForChild(Config.REMOTE_AIM_UPDATE) :: RemoteEvent
local utilityRemote = remotes:WaitForChild(Config.REMOTE_UTILITY) :: RemoteEvent

local queueActionRemote = remotes:WaitForChild(Config.REMOTE_QUEUE_ACTION) :: RemoteEvent
local shopActionRemote = remotes:WaitForChild(Config.REMOTE_SHOP_ACTION) :: RemoteEvent
local getLobbyDataRF = remotes:WaitForChild(Config.REMOTE_GET_LOBBY_DATA) :: RemoteFunction
local lobbyUpdatedRE = remotes:WaitForChild(Config.REMOTE_LOBBY_UPDATED) :: RemoteEvent

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local playerGui = player:WaitForChild("PlayerGui")

-- Show full-screen Boom Squad loading skeleton until BOTH WeaponMeshes & SkinMeshes finish preloading!
do
	local LoadingSkeleton = require(Shared:WaitForChild("LoadingSkeleton"))
	LoadingSkeleton.createBootOverlay(playerGui)
end

local function isInMatch(): boolean
	return player:GetAttribute("GameState") == "Match"
end

-- Server-set knockback grace: local movement controllers must not overwrite the
-- pushed velocity while a wind fan / blast knockback is still active.
local function isKnockbackGrace(hrp: BasePart?): boolean
	if not hrp then
		return false
	end
	local untilT = hrp:GetAttribute("BoomKnockUntil")
	return typeof(untilT) == "number" and untilT > workspace:GetServerTimeNow()
end

-- Disable W/S depth movement ONLY during Match so players walk freely in 3D inside the Lobby!
ContextActionService:BindAction("BoomBlockDepth", function()
	if not isInMatch() then
		return Enum.ContextActionResult.Pass
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.W, Enum.KeyCode.S, Enum.KeyCode.Up, Enum.KeyCode.Down)

-- State
local currentWeapon = "Bazooka"
local aimDir = Vector2.new(1, 0.45).Unit
local isCharging = false
local chargePower = 0
local isJumpCharging = false
local jumpCharge = 0
local lastJumpTime = 0
local facingDir = 1 -- +1 right, -1 left
local leapActive = false
local leapVx = 0
local leapStartTime = 0
local leapLastY = 0
local camFocus = Vector3.new(0, 12, Config.PLANE_Z)
local targetCamZ = Config.CAMERA_Z
local currentCamZ = Config.CAMERA_Z
local camPan = { zoomPunch = 0, dragging = false, moved = false, startMouse = Vector2.zero, lastMouse = Vector2.zero, offset = Vector2.zero }
local lastAimSend = 0
local BAT_SWING_DURATION = 0.56
local batSwingTimers: { [number]: number } = {} -- userId -> os.clock() end time of realistic 4-beat swing
local grenadeThrowTimers: { [number]: number } = {} -- userId -> os.clock() end time of throw follow-through

-- Mobility gadget states (Grapple / JetBooster / WarpPad)
local mouseWorldPos = Vector3.new(0, 20, Config.PLANE_Z)
local grappleHooks: { [number]: { pos: Vector3, length: number, rope: Part, claw: Part } } = {}
local jetActivePlayers: { [number]: boolean } = {}
local jetFuel = Config.JETBOOSTER.MAX_FUEL
local jetActive = false
local jetFxAccum = 0
local lastWarpCheckPos = Vector3.new(9999, 9999, 9999)
local lastWarpClear = true
local lastWarpCheckTime = 0
local localWarpNotice = ""
local localWarpNoticeUntil = 0

-- HomingRocket target lock state (beacon GUI created right after fxFolder below)
local homingLockedPos: Vector2? = nil
local lockBeaconGui: BillboardGui? = nil

-- Realistic 4-beat baseball swing curve: Wind-up -> Explosive Strike -> Follow-through -> Recovery
local function lerpNum(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function sampleBatSwing(userId: number)
	local endTime = batSwingTimers[userId] or 0
	local rem = endTime - os.clock()
	if rem <= 0 then
		return {
			active = false,
			elevDeg = 108,
			yawOutDeg = -18,
			waistDeg = 0,
			armElevDeg = 98,
			elbowDeg = 52,
			handX = 0,
			handY = 0,
		}
	end
	local t = 1 - math.clamp(rem / BAT_SWING_DURATION, 0, 1)
	if t < 0.24 then
		-- Beat 1: Anticipation / Coil wind-up
		local u = 1 - (1 - t / 0.24) ^ 3
		return {
			active = true,
			elevDeg = lerpNum(108, 142, u),
			yawOutDeg = lerpNum(-18, -48, u),
			waistDeg = lerpNum(0, -28, u),
			armElevDeg = lerpNum(98, 128, u),
			elbowDeg = lerpNum(52, 68, u),
			handX = lerpNum(0, -0.45, u),
			handY = lerpNum(0, 0.18, u),
		}
	elseif t < 0.42 then
		-- Beat 2: Explosive crack / whip sweep across the strike zone!
		local u = ((t - 0.24) / 0.18) ^ 1.8
		return {
			active = true,
			elevDeg = lerpNum(142, 0, u),
			yawOutDeg = lerpNum(-48, 28, u),
			waistDeg = lerpNum(-28, 42, u),
			armElevDeg = lerpNum(128, 14, u),
			elbowDeg = lerpNum(68, 10, u),
			handX = lerpNum(-0.45, 0.95, u),
			handY = lerpNum(0.18, -0.14, u),
		}
	elseif t < 0.72 then
		-- Beat 3: Follow-through wraps high over the opposite shoulder
		local u = 1 - (1 - (t - 0.42) / 0.30) ^ 3
		return {
			active = true,
			elevDeg = lerpNum(0, 44, u),
			yawOutDeg = lerpNum(28, 122, u),
			waistDeg = lerpNum(42, 46, u),
			armElevDeg = lerpNum(14, 58, u),
			elbowDeg = lerpNum(10, 44, u),
			handX = lerpNum(0.95, 0.42, u),
			handY = lerpNum(-0.14, 0.28, u),
		}
	else
		-- Beat 4: Smooth recovery back to batter stance
		local raw = (t - 0.72) / 0.28
		local u = raw * raw * (3 - 2 * raw)
		return {
			active = true,
			elevDeg = lerpNum(44, 108, u),
			yawOutDeg = lerpNum(122, -18, u),
			waistDeg = lerpNum(46, 0, u),
			armElevDeg = lerpNum(58, 98, u),
			elbowDeg = lerpNum(44, 52, u),
			handX = lerpNum(0.42, 0, u),
			handY = lerpNum(0.28, 0, u),
		}
	end
end

-- Accessibility: trauma-shake strength & reduce motion (per game-feel & roblox-ui)
local shakeEnabled = not GuiService.ReducedMotionEnabled
local trauma = 0
local shakeTime = 0

-- Rocket/grenade follow camera state
local trackedProjectile: Model? = nil
local trackedProjId = 0
local holdPos: Vector3? = nil
local holdUntil = 0
local activeRemoteKind: string? = nil -- "chicken" | "duck" | nil
local lastChickenSteerSend = 0
local fistSwingTimers: { [number]: number } = {}
local shovelDigTimers: { [number]: number } = {}
local recoilTimers: { [number]: number } = {}
local hammerTimers: { [number]: number } = {}
local remoteRaiseTimers: { [number]: number } = {}
local fanGustTimers: { [number]: number } = {}

-- Reusable destructible island query params (per roblox-physics)
local boomIsland = workspace:WaitForChild("BoomIsland", 10)
local terrainRayParams = RaycastParams.new()
terrainRayParams.FilterType = Enum.RaycastFilterType.Include
terrainRayParams.FilterDescendantsInstances = if boomIsland then { boomIsland } else { workspace.Terrain }
terrainRayParams.IgnoreWater = true

-- Local FX container + lightweight Part Recycling Pool (eliminates GC spikes during huge explosions!)
local fxFolder = Instance.new("Folder")
fxFolder.Name = "BoomLocalFX"
fxFolder.Parent = workspace

local fxPartPool: { Part } = {}
local recentBlastTimes: { number } = {}

local function makeFXPart(parent: Instance, size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?, transparency: number?): Part
	local p = table.remove(fxPartPool)
	if not p then
		p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
	end
	p.Orientation = Vector3.zero
	p.Reflectance = 0
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.Neon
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

local function releaseFXPart(p: Part?)
	if not p or not p.Parent then return end
	if #p:GetChildren() > 0 then
		p:ClearAllChildren()
	end
	if #fxPartPool < 180 then
		p.Parent = nil
		p.CFrame = CFrame.new(0, -500, 0)
		table.insert(fxPartPool, p)
	else
		p:Destroy()
	end
end

-- ==========================================================
-- Game Feel: Trauma Shake & Tiered Feedback (per game-feel skill)
-- ==========================================================
local function addTrauma(amount: number)
	if not shakeEnabled or GuiService.ReducedMotionEnabled then
		return
	end
	trauma = math.min(1, trauma + math.max(0, amount))
end

-- Style B "Cinematic Stylized" VFX kit shared by every weapon's impact/explosion path.
local cinematic = CinematicVFX.new({
	fxFolder = fxFolder,
	makeFXPart = makeFXPart,
	releaseFXPart = releaseFXPart,
	addTrauma = addTrauma,
	setZoomPunch = function(amount: number)
		camPan.zoomPunch = math.max(camPan.zoomPunch, amount)
	end,
})

local function spawnDustPuff(pos: Vector3, count: number, color: Color3, spread: number, rise: number)
	cinematic:dust(pos, count, color, spread, rise)
	for i = 1, count do
		local p = makeFXPart(fxFolder, Vector3.new(1.1, 1.1, 1.1), color, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.2)
		local dirX = ((i / math.max(1, count)) - 0.5) * 2
		p.Position = pos + Vector3.new(dirX * 0.8, 0.2, 1.4)
		local dest = pos + Vector3.new(dirX * spread + (math.random() - 0.5) * 2, rise + math.random() * 2, 1.6)
		local sz = 2.2 + math.random() * 2.0
		TweenService:Create(p, TweenInfo.new(0.45 + math.random() * 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = dest,
			Size = Vector3.new(sz, sz, sz),
			Transparency = 1,
		}):Play()
		task.delay(0.7, function()
			releaseFXPart(p)
		end)
	end
end

local function spawnFloatingPopup(worldPos: Vector3, text: string, color: Color3, fontSize: number?)
	local anchor = makeFXPart(fxFolder, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
	anchor.Position = worldPos

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 190, 0, 62)
	gui.AlwaysOnTop = true
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(10, 10, 14)
	label.TextStrokeTransparency = 0
	label.Font = UITheme.Fonts.Display
	label.TextSize = fontSize or 38
	label.Parent = gui

	local endPos = worldPos + Vector3.new(math.random(-3, 3), 9.5, 0)
	TweenService:Create(anchor, TweenInfo.new(1.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = endPos }):Play()
	TweenService:Create(label, TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.25, function()
		releaseFXPart(anchor)
	end)
end

local function spawnWaterSplash(pos: Vector3)
	if ReplicatedStorage:GetAttribute("CurrentMapHasAnyWater") == false then
		return
	end
	local isJam = (ReplicatedStorage:GetAttribute("CurrentMapId") == "match_bakery_picnic")
	addTrauma(Config.FEEDBACK.TIER_TRAUMA.medium)
	if not isJam then
		cinematic:waterSplash(pos)
	end
	local colA = if isJam then Color3.fromRGB(252, 134, 184) else Color3.fromRGB(232, 252, 255)
	local colB = if isJam then Color3.fromRGB(204, 24, 96) else Color3.fromRGB(64, 198, 245)
	for i = 1, 12 do
		local sz = 2.0 + math.random() * 2.2
		local col = if i % 2 == 0 then colA else colB
		local drop = makeFXPart(fxFolder, Vector3.new(sz, sz, sz), col, Enum.Material.SmoothPlastic, Enum.PartType.Ball, 0.08)
		drop.Position = pos + Vector3.new((math.random() - 0.5) * 4, 0.5, 1.8)
		local vx = (math.random() - 0.5) * 28
		local vy = 16 + math.random() * 24
		TweenService:Create(drop, TweenInfo.new(0.75 + math.random() * 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = pos + Vector3.new(vx * 0.55, vy * 0.65, 2.2),
			Size = Vector3.new(sz * 1.4, sz * 1.4, sz * 1.4),
			Transparency = 1,
		}):Play()
		task.delay(1.05, function()
			drop:Destroy()
		end)
	end
	if isJam then
		spawnFloatingPopup(pos + Vector3.new(0, 8, 2), "แผละ! ตกบ่อแยม!", Color3.fromRGB(255, 128, 182), 28)
	else
		spawnFloatingPopup(pos + Vector3.new(0, 8, 2), "ตูม! ตกน้ำ!", Color3.fromRGB(115, 232, 255), 28)
	end
end

local function spawnIceImpact(pos: Vector3, radius: number, damageHits: any)
	addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.9)
	local coreCol = Color3.fromRGB(238, 252, 255)
	local iceCol = Color3.fromRGB(108, 210, 255)
	local frostCol = Color3.fromRGB(194, 238, 255)

	-- Soft cyan flash instead of an opaque orange fireball.
	if not GuiService.ReducedMotionEnabled then
		local flash = makeFXPart(fxFolder, Vector3.new(1.6, 1.6, 1.6), coreCol, Enum.Material.Neon, Enum.PartType.Ball, 0.55)
		flash.Position = pos + Vector3.new(0, 0, 1.7)
		TweenService:Create(flash, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(radius * 1.35, radius * 1.35, radius),
			Transparency = 1,
		}):Play()
		task.delay(0.28, function()
			flash:Destroy()
		end)
	end

	local ring = makeFXPart(fxFolder, Vector3.new(0.4, 2, 2), frostCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.22)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.1)) * CFrame.Angles(0, math.rad(90), 0)
	TweenService:Create(ring, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.16, radius * 2.3, radius * 2.3),
		Transparency = 1,
	}):Play()
	task.delay(0.46, function()
		ring:Destroy()
	end)

	-- Frost crystal shards fan out from the impact (no fire, debris or orange popup).
	for i = 1, 9 do
		local ang = (i / 9) * math.pi * 2 + (math.random() - 0.5) * 0.22
		local length = 1.5 + math.random() * 1.7
		local shard = makeFXPart(fxFolder, Vector3.new(0.55, length, 0.55), if i % 2 == 0 then coreCol else iceCol, Enum.Material.Ice, Enum.PartType.Block, 0.12)
		local startPos = pos + Vector3.new(math.cos(ang) * 0.8, math.sin(ang) * 0.8, 2.1)
		shard.CFrame = CFrame.new(startPos) * CFrame.Angles(0, 0, ang - math.pi * 0.5)
		local dist = radius * (0.92 + math.random() * 0.45)
		TweenService:Create(shard, TweenInfo.new(0.46 + math.random() * 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * dist, math.sin(ang) * dist * 0.75 + 2.0, 2.1)) * CFrame.Angles(0, math.rad(80), ang),
			Size = Vector3.new(0.18, length * 0.5, 0.18),
			Transparency = 1,
		}):Play()
		task.delay(0.64, function()
			shard:Destroy()
		end)
	end

	spawnDustPuff(pos, 4, Color3.fromRGB(194, 236, 252), radius * 0.62, radius * 0.5)

	if type(damageHits) == "table" then
		for _, hit in damageHits do
			if hit and hit.pos and hit.amount then
				spawnFloatingPopup(hit.pos, string.format("❄ -%d", hit.amount), Color3.fromRGB(170, 238, 255), 24)
			end
		end
	end
end

local function spawnCartoonExplosion(pos: Vector3, radius: number, damageHits: any, isWater: boolean?, expSkinId: string?, fxStyle: string?)
	if isWater then
		spawnWaterSplash(pos)
		return
	end
	if fxStyle == "ice" then
		spawnIceImpact(pos, radius, damageHits)
		return
	end

	local expDef = LobbyConfig.findById(LobbyConfig.EXPLOSION_CATALOG, expSkinId or "exp_classic") or LobbyConfig.EXPLOSION_CATALOG[1]
	local coreCol = expDef.Core
	local midCol = expDef.Mid
	local ringCol = expDef.Ring
	local smokeCol = expDef.Smoke
	local sparkCol = expDef.Spark

	-- Tier: large feedback bundle
	addTrauma(Config.FEEDBACK.TIER_TRAUMA.large)
	if not GuiService.ReducedMotionEnabled and shakeEnabled then
		camPan.zoomPunch = math.max(camPan.zoomPunch, 7.5)
	end

	-- 1) Exact 1:1 circular fireball core matching carved crater diameter (2 * radius)!
	if not GuiService.ReducedMotionEnabled then
		local diam = radius * 2.0
		local core = makeFXPart(fxFolder, Vector3.new(diam * 0.45, diam * 0.45, diam * 0.45), coreCol, Enum.Material.Neon, Enum.PartType.Ball, 0.04)
		core.Position = pos + Vector3.new(0, 0, Config.ISLAND_THICKNESS_Z * 0.5 + 0.3)
		TweenService:Create(core, TweenInfo.new(0.09, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = Vector3.new(diam, diam, diam * 0.85),
			Color = midCol,
			Transparency = 0.08,
		}):Play()
		task.delay(0.11, function()
			if core.Parent then
				TweenService:Create(core, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					Size = Vector3.new(diam * 0.92, diam * 0.92, diam * 0.72),
					Transparency = 1,
				}):Play()
			end
		end)
		task.delay(0.33, function()
			core:Destroy()
		end)
	end

	-- 2) Crisp circular crater-rim ring snapping straight to exact crater diameter (2 * radius), then gentle shockwave fade
	local craterDiam = radius * 2.0
	local ring = makeFXPart(fxFolder, Vector3.new(0.55, craterDiam * 0.6, craterDiam * 0.6), ringCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.04)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0, Config.ISLAND_THICKNESS_Z * 0.5 + 0.55)) * CFrame.Angles(0, math.rad(90), 0)
	TweenService:Create(ring, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.45, craterDiam, craterDiam),
		Transparency = 0.06,
	}):Play()
	task.delay(0.13, function()
		if ring.Parent then
			TweenService:Create(ring, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.18, craterDiam * 1.25, craterDiam * 1.25),
				Transparency = 1,
			}):Play()
		end
	end)
	task.delay(0.40, function()
		ring:Destroy()
	end)

	-- 3) Style B Cinematic Stylized volumetric layers shared by every damaging weapon
	local nowBlast = os.clock()
	local iB = #recentBlastTimes
	while iB >= 1 do
		if nowBlast - recentBlastTimes[iB] > 0.25 then table.remove(recentBlastTimes, iB) end
		iB -= 1
	end
	table.insert(recentBlastTimes, nowBlast)
	local isDenseSalvo = #recentBlastTimes >= 3
	cinematic:explosion(pos, radius, expDef, isDenseSalvo)

	-- 4) UNIQUE 3D shape burst per Skin System v2 Explosion Skin (matches weapon & finisher!)
	local skinId = expDef.Id
	if skinId == "exp_frost" then
		-- Flying 3D ice crystal shards + Northstar gold sparkles!
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2 + math.random() * 0.25
			local shard = makeFXPart(fxFolder, Vector3.new(0.9, 3.6, 0.9), if i % 2 == 0 then ringCol else coreCol, Enum.Material.Ice, Enum.PartType.Block, 0.08)
			shard.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.2)) * CFrame.Angles(0, 0, ang - math.pi * 0.5)
			TweenService:Create(shard, TweenInfo.new(0.58, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * radius * 1.9, math.sin(ang) * radius * 1.9, 2.2)) * CFrame.Angles(0, math.rad(120), ang - math.pi * 0.5),
				Size = Vector3.new(0.25, 1.2, 0.25),
				Transparency = 1,
			}):Play()
			task.delay(0.62, function() shard:Destroy() end)
		end
	elseif skinId == "exp_kraken" then
		-- Rising bioluminescent ocean bubbles + splash ring!
		for i = 1, 12 do
			local sz = 1.4 + math.random() * 1.9
			local bub = makeFXPart(fxFolder, Vector3.new(sz, sz, sz), if i % 2 == 0 then midCol else ringCol, Enum.Material.Neon, Enum.PartType.Ball, 0.14)
			bub.Position = pos + Vector3.new((math.random() - 0.5) * radius * 1.4, (math.random() - 0.5) * 3, 2.1)
			TweenService:Create(bub, TweenInfo.new(0.9 + math.random() * 0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Position = bub.Position + Vector3.new((math.random() - 0.5) * 7, radius * 1.5 + 7, 0),
				Size = Vector3.new(sz * 1.55, sz * 1.55, sz * 1.55),
				Transparency = 1,
			}):Play()
			task.delay(1.25, function() bub:Destroy() end)
		end
	elseif skinId == "exp_candy" then
		-- Tumbling rainbow sugar sprinkles!
		local spCols = { Color3.fromRGB(255, 92, 168), Color3.fromRGB(72, 242, 212), Color3.fromRGB(255, 224, 68), Color3.fromRGB(168, 118, 255) }
		for i = 1, 18 do
			local ang = (i / 18) * math.pi * 2 + math.random() * 0.25
			local sp = makeFXPart(fxFolder, Vector3.new(2.2, 0.72, 0.72), spCols[(i % #spCols) + 1], Enum.Material.Neon, Enum.PartType.Block, 0.04)
			sp.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.3)) * CFrame.Angles(math.random(), math.random(), ang)
			TweenService:Create(sp, TweenInfo.new(0.82 + math.random() * 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * radius * 1.8, math.sin(ang) * radius * 1.55 + 4, 2.3)) * CFrame.Angles(math.rad(220), math.rad(160), ang),
				Transparency = 1,
			}):Play()
			task.delay(1.15, function() sp:Destroy() end)
		end
	elseif skinId == "exp_amber" then
		-- Molten amber crystal spikes & basalt shards!
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2
			local spike = makeFXPart(fxFolder, Vector3.new(1.1, 3.8, 1.1), if i % 2 == 0 then midCol else ringCol, Enum.Material.Neon, Enum.PartType.Block, 0.05)
			spike.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.2)) * CFrame.Angles(0, 0, ang)
			TweenService:Create(spike, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * radius * 1.85, math.sin(ang) * radius * 1.7 + 2, 2.2)) * CFrame.Angles(0.5, 0.8, ang + 0.6),
				Size = Vector3.new(0.3, 1.4, 0.3),
				Transparency = 1,
			}):Play()
			task.delay(0.68, function() spike:Destroy() end)
		end
	elseif skinId == "exp_kitsune" then
		-- Swirling vermilion-gold sakura petals + blue spirit foxfire orbs!
		for i = 1, 14 do
			local ang = (i / 14) * math.pi * 2 + math.random() * 0.25
			local isOrb = i % 3 == 0
			local p = makeFXPart(fxFolder, if isOrb then Vector3.new(1.7, 1.7, 1.7) else Vector3.new(2.2, 0.26, 1.2), if isOrb then ringCol else midCol, Enum.Material.Neon, if isOrb then Enum.PartType.Ball else Enum.PartType.Block, 0.08)
			p.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.3)) * CFrame.Angles(math.random(), math.random(), ang)
			TweenService:Create(p, TweenInfo.new(0.95 + math.random() * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * radius * 1.75, math.sin(ang) * radius * 1.4 + 4.5, 2.3)) * CFrame.Angles(math.rad(190), math.rad(140), ang + 1.5),
				Transparency = 1,
			}):Play()
			task.delay(1.28, function() p:Destroy() end)
		end
	elseif skinId == "exp_steam" then
		-- Spinning brass cogs bursting out through billowing steam!
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2
			local cog = makeFXPart(fxFolder, Vector3.new(0.45, 2.4, 2.4), if i % 2 == 0 then midCol else ringCol, Enum.Material.Metal, Enum.PartType.Cylinder, 0)
			cog.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.2)) * CFrame.Angles(0, math.rad(90), ang)
			TweenService:Create(cog, TweenInfo.new(0.75 + math.random() * 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * radius * 1.9, math.sin(ang) * radius * 1.5 + 3, 2.3)) * CFrame.Angles(0, math.rad(90), ang + math.rad(280)),
				Transparency = 1,
			}):Play()
			task.delay(1.05, function() cog:Destroy() end)
		end
	elseif skinId == "exp_arcade" then
		-- Neon pixel voxel cubes exploding outward!
		local vCols = { Color3.fromRGB(52, 246, 255), Color3.fromRGB(255, 56, 198), Color3.fromRGB(255, 224, 58), Color3.fromRGB(72, 255, 148) }
		for i = 1, 16 do
			local ang = (i / 16) * math.pi * 2
			local vx = makeFXPart(fxFolder, Vector3.new(1.85, 1.85, 1.85), vCols[(i % #vCols) + 1], Enum.Material.Neon, Enum.PartType.Block, 0.05)
			vx.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.3))
			TweenService:Create(vx, TweenInfo.new(0.7 + math.random() * 0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * radius * 1.95, math.sin(ang) * radius * 1.7 + 2, 2.3)) * CFrame.Angles(math.rad(90), math.rad(180), ang),
				Size = Vector3.new(0.4, 0.4, 0.4),
				Transparency = 1,
			}):Play()
			task.delay(0.98, function() vx:Destroy() end)
		end
	elseif skinId == "exp_pharaoh" then
		-- Solar judgment golden sun-rays + turquoise lapis sandburst!
		for i = 1, 10 do
			local ang = (i / 10) * math.pi * 2
			local ray = makeFXPart(fxFolder, Vector3.new(3.8, 0.58, 0.58), if i % 2 == 0 then midCol else ringCol, Enum.Material.Neon, Enum.PartType.Block, 0.05)
			ray.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.4)) * CFrame.Angles(0, 0, ang)
			TweenService:Create(ray, TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * radius * 2.25, math.sin(ang) * radius * 2.25, 2.4)) * CFrame.Angles(0, 0, ang),
				Size = Vector3.new(0.8, 0.18, 0.18),
				Transparency = 1,
			}):Play()
			task.delay(0.52, function() ray:Destroy() end)
		end
	elseif skinId == "exp_cosmic" then
		-- Double tilted orbital shockwave rings + shooting star beams!
		for _, tilt in { math.rad(28), math.rad(-28) } do
			local gRing = makeFXPart(fxFolder, Vector3.new(0.38, 2.2, 2.2), midCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.06)
			gRing.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.3)) * CFrame.Angles(tilt, math.rad(90), 0)
			TweenService:Create(gRing, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.18, radius * 3.9, radius * 3.9),
				Transparency = 1,
			}):Play()
			task.delay(0.58, function() gRing:Destroy() end)
		end
		for i = 1, 8 do
			local ang = (i / 8) * math.pi * 2
			local beam = makeFXPart(fxFolder, Vector3.new(3.6, 0.44, 0.44), ringCol, Enum.Material.Neon, Enum.PartType.Block, 0.05)
			beam.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.4)) * CFrame.Angles(0, 0, ang)
			TweenService:Create(beam, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * radius * 2.25, math.sin(ang) * radius * 2.25, 2.4)) * CFrame.Angles(0, 0, ang),
				Size = Vector3.new(0.6, 0.14, 0.14),
				Transparency = 1,
			}):Play()
			task.delay(0.45, function() beam:Destroy() end)
		end
	else
		-- Classic crisp bright spark burst
		for i = 1, 8 do
			local ang = (i / 8) * math.pi * 2 + math.random() * 0.4
			local spark = makeFXPart(fxFolder, Vector3.new(1.5, 0.38, 0.38), sparkCol, Enum.Material.Neon, Enum.PartType.Block, 0.05)
			spark.CFrame = CFrame.new(pos + Vector3.new(0, 0, 2.3)) * CFrame.Angles(0, 0, ang)
			TweenService:Create(spark, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * radius * 1.85, math.sin(ang) * radius * 1.85, 2.3)) * CFrame.Angles(0, 0, ang),
				Size = Vector3.new(0.4, 0.14, 0.14),
				Transparency = 1,
			}):Play()
			task.delay(0.36, function() spark:Destroy() end)
		end
	end

	-- 5) Lightweight anchored ballistic debris chunks (ZERO physics solver cost during huge salvos!)
	if not isDenseSalvo then
		local debrisColors = {
			Color3.fromRGB(118, 78, 46),
			Color3.fromRGB(92, 96, 104),
			Color3.fromRGB(68, 178, 66),
			sparkCol,
		}
		for i = 1, 8 do
			local sz = math.random(10, 20) * 0.1
			local chunk = makeFXPart(fxFolder, Vector3.new(sz, sz, sz), debrisColors[(i % #debrisColors) + 1], Enum.Material.SmoothPlastic)
			local startPos = pos + Vector3.new((math.random() - 0.5) * 4, (math.random() - 0.5) * 4, 1.4)
			chunk.Position = startPos
			local ang = math.random() * math.pi * 0.9 + math.pi * 0.05
			local dist = radius * (1.2 + math.random() * 0.9)
			local dir = if i % 2 == 0 then 1 else -1
			local endPos = startPos + Vector3.new(math.cos(ang) * dist * dir, math.sin(ang) * dist * 0.75 + 4, (math.random() - 0.5) * 3)
			TweenService:Create(chunk, TweenInfo.new(0.78 + math.random() * 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(endPos) * CFrame.Angles(math.rad(180), math.rad(140), math.rad(90)),
				Transparency = 1,
			}):Play()
			task.delay(1.02, function()
				releaseFXPart(chunk)
			end)
		end
	end

	if type(damageHits) == "table" then
		for _, hit in damageHits do
			if hit and hit.pos and hit.amount then
				spawnFloatingPopup(hit.pos, string.format("-%d!", hit.amount), Color3.fromRGB(255, 72, 62))
			end
		end
	end
	spawnFloatingPopup(pos + Vector3.new(0, radius * 0.65, 2), "บึ้ม!", UITheme.Colors.AccentGold, 32)
end

-- ==========================================================
-- Responsive HUD (CoreUISafeInsets + UITheme + PreferredInput)
-- ==========================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BoomSquadHUD"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = false
screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

local hudRoot = Instance.new("Frame")
hudRoot.Name = "Root"
hudRoot.Size = UDim2.fromScale(1, 1)
hudRoot.BackgroundTransparency = 1
hudRoot.Parent = screenGui

-- TopBar container (flexible layout, zero overlap with Roblox Topbar!)
local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 8)
topBar.Size = UDim2.new(1, -24, 0, 48)
topBar.BackgroundTransparency = 1
topBar.Parent = hudRoot

-- Title Badge (bottom-left so top-left stays completely clear for Roblox Chat!)
local titleBadge = Instance.new("Frame")
titleBadge.Name = "TitleBadge"
titleBadge.AnchorPoint = Vector2.new(0, 1)
titleBadge.Position = UDim2.new(0, 12, 1, -12)
titleBadge.Size = UDim2.fromOffset(292, 34)
titleBadge.BackgroundColor3 = UITheme.Colors.Surface
titleBadge.BackgroundTransparency = 0.14
titleBadge.Parent = hudRoot
UITheme.addCorner(titleBadge, UITheme.Radii.Small)
UITheme.addStroke(titleBadge, UITheme.Colors.StrokeGold, 1.4, 0.35)

local titleText = Instance.new("TextLabel")
titleText.Size = UDim2.fromScale(1, 1)
titleText.BackgroundTransparency = 1
titleText.Font = UITheme.Fonts.Display
titleText.TextSize = 15
titleText.TextColor3 = UITheme.Colors.AccentGold
titleText.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
titleText.TextStrokeTransparency = 0.72
titleText.Text = Config.GAME_TITLE .. " · " .. (Config.MAP_LABEL or "ห้องซ้อม")
titleText.Parent = titleBadge

-- Compact Local Player Status Chip (frozen takes priority over burning).
local burnHudChip = Instance.new("Frame")
burnHudChip.Name = "BurnHudChip"
burnHudChip.AnchorPoint = Vector2.new(0.5, 1)
burnHudChip.Position = UDim2.new(0.5, 0, 1, -92)
burnHudChip.Size = UDim2.fromOffset(212, 34)
burnHudChip.BackgroundColor3 = Color3.fromRGB(62, 18, 12)
burnHudChip.BackgroundTransparency = 0.08
burnHudChip.Visible = false
burnHudChip.ZIndex = 20
burnHudChip.Parent = hudRoot
UITheme.addCorner(burnHudChip, UITheme.Radii.Pill)
local burnHudStroke = UITheme.addStroke(burnHudChip, Color3.fromRGB(255, 138, 36), 2.2, 0.05)

local burnHudText = Instance.new("TextLabel")
burnHudText.Size = UDim2.fromScale(1, 1)
burnHudText.BackgroundTransparency = 1
burnHudText.Font = UITheme.Fonts.Display
burnHudText.TextSize = 16
burnHudText.TextColor3 = Color3.fromRGB(255, 224, 108)
burnHudText.TextStrokeColor3 = Color3.fromRGB(28, 10, 6)
burnHudText.TextStrokeTransparency = 0.25
burnHudText.Text = "🔥 กำลังเผาไหม้!"
burnHudText.Parent = burnHudChip

local function refreshLocalStatusHud()
	local char = player.Character
	local frozen = char ~= nil and char:GetAttribute("IsFrozen") == true
	local burning = char ~= nil and char:GetAttribute("IsBurning") == true
	if not char or not isInMatch() or not (frozen or burning) then
		burnHudChip.Visible = false
		return
	end
	burnHudChip.Visible = true
	if frozen then
		local turns = math.max(1, math.floor(char:GetAttribute("FrozenSkipTurns") or 1))
		burnHudChip.Size = UDim2.fromOffset(272, 34)
		burnHudChip.BackgroundColor3 = Color3.fromRGB(12, 40, 64)
		burnHudStroke.Color = Color3.fromRGB(138, 232, 255)
		burnHudText.TextColor3 = Color3.fromRGB(220, 249, 255)
		burnHudText.Text = string.format("❄ แช่แข็ง! จะข้ามตา %d เทิร์น", turns)
	else
		local timeLeft = char:GetAttribute("BurnTimeLeft") or 0
		burnHudChip.Size = UDim2.fromOffset(212, 34)
		burnHudChip.BackgroundColor3 = Color3.fromRGB(62, 18, 12)
		burnHudStroke.Color = Color3.fromRGB(255, 138, 36)
		burnHudText.TextColor3 = Color3.fromRGB(255, 224, 108)
		burnHudText.Text = string.format("🔥 กำลังเผาไหม้! (%ds)", math.max(1, math.ceil(timeLeft)))
	end
end

-- Cartoon Cloud Wind Indicator (swirling breeze icon + 4 chunky directional arrow levels; 0 = calm!)
local windWidget = Instance.new("Frame")
windWidget.Name = "WindWidget"
windWidget.AnchorPoint = Vector2.new(0.5, 0)
windWidget.Position = UDim2.new(0.5, 0, 0, -2)
windWidget.Size = UDim2.fromOffset(224, 58)
windWidget.BackgroundTransparency = 1
windWidget.Parent = topBar

-- Fluffy cartoon cloud pill silhouette (pure overlapping rounded shapes, zero external textures!)
local cloudBase = Instance.new("Frame")
cloudBase.Name = "CloudShadow"
cloudBase.AnchorPoint = Vector2.new(0.5, 0)
cloudBase.Position = UDim2.new(0.5, 0, 0, 10)
cloudBase.Size = UDim2.fromOffset(206, 36)
cloudBase.BackgroundColor3 = Color3.fromRGB(186, 212, 238)
cloudBase.BorderSizePixel = 0
cloudBase.ZIndex = 1
cloudBase.Parent = windWidget
UITheme.addCorner(cloudBase, UITheme.Radii.Pill)

local cloudBody = Instance.new("Frame")
cloudBody.Name = "CloudBody"
cloudBody.AnchorPoint = Vector2.new(0.5, 0)
cloudBody.Position = UDim2.new(0.5, 0, 0, 7)
cloudBody.Size = UDim2.fromOffset(206, 35)
cloudBody.BackgroundColor3 = Color3.fromRGB(246, 250, 255)
cloudBody.BorderSizePixel = 0
cloudBody.ZIndex = 2
cloudBody.Parent = windWidget
UITheme.addCorner(cloudBody, UITheme.Radii.Pill)
UITheme.addStroke(cloudBody, Color3.fromRGB(98, 128, 178), 2.0, 0.12)

for _, puffSpec in {
	{ -62, 1, 46, 36 },
	{ -18, -3, 56, 44 },
	{ 30, -1, 52, 40 },
	{ 68, 3, 40, 32 },
} do
	local puff = Instance.new("Frame")
	puff.AnchorPoint = Vector2.new(0.5, 0)
	puff.Position = UDim2.new(0.5, puffSpec[1], 0, puffSpec[2])
	puff.Size = UDim2.fromOffset(puffSpec[3], puffSpec[4])
	puff.BackgroundColor3 = Color3.fromRGB(248, 252, 255)
	puff.BorderSizePixel = 0
	puff.ZIndex = 2
	puff.Parent = windWidget
	UITheme.addCorner(puff, UITheme.Radii.Pill)
end

-- Content row centered on the cloud
local windRow = Instance.new("Frame")
windRow.Name = "WindRow"
windRow.AnchorPoint = Vector2.new(0.5, 0.5)
windRow.Position = UDim2.new(0.5, 0, 0, 23)
windRow.Size = UDim2.fromOffset(186, 30)
windRow.BackgroundTransparency = 1
windRow.ZIndex = 4
windRow.Parent = windWidget

local windRowLayout = Instance.new("UIListLayout")
windRowLayout.FillDirection = Enum.FillDirection.Horizontal
windRowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
windRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
windRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
windRowLayout.Padding = UDim.new(0, 4)
windRowLayout.Parent = windRow

-- Stylized 3-streak swirling wind gust icon (mirrors cleanly for left/right wind!)
local windIcon = Instance.new("Frame")
windIcon.Name = "WindSwirlIcon"
windIcon.Size = UDim2.fromOffset(36, 26)
windIcon.BackgroundTransparency = 1
windIcon.LayoutOrder = 0
windIcon.ZIndex = 5
windIcon.Parent = windRow

local swirlBars = {}
local swirlCurls = {}
for i, spec in {
	{ 2, 4, 24, 3.5, 22, 0, 9, 9 },
	{ 0, 12, 30, 3.5, 0, 0, 0, 0 },
	{ 4, 20, 22, 3.5, 20, 18, 8, 8 },
} do
	local bar = Instance.new("Frame")
	bar.Name = "Streak" .. i
	bar.Position = UDim2.fromOffset(spec[1], spec[2])
	bar.Size = UDim2.fromOffset(spec[3], spec[4])
	bar.BackgroundColor3 = Color3.fromRGB(72, 118, 212)
	bar.BorderSizePixel = 0
	bar.ZIndex = 5
	bar.Parent = windIcon
	UITheme.addCorner(bar, UITheme.Radii.Pill)
	table.insert(swirlBars, { inst = bar, x = spec[1], y = spec[2], w = spec[3], h = spec[4] })

	if spec[7] > 0 then
		local curl = Instance.new("Frame")
		curl.Name = "Curl" .. i
		curl.Position = UDim2.fromOffset(spec[5], spec[6])
		curl.Size = UDim2.fromOffset(spec[7], spec[8])
		curl.BackgroundTransparency = 1
		curl.ZIndex = 5
		curl.Parent = windIcon
		UITheme.addCorner(curl, UITheme.Radii.Pill)
		local cs = UITheme.addStroke(curl, Color3.fromRGB(72, 118, 212), 2.2, 0)
		table.insert(swirlCurls, { inst = curl, stroke = cs, x = spec[5], y = spec[6], w = spec[7] })
	end
end

-- 4 Chunky cartoon chevron arrows (◄◄◄◄ or ►►►►) matching user's reference style!
local windArrows = {}
for i = 1, 4 do
	local a = Instance.new("TextLabel")
	a.Name = "Arrow" .. i
	a.Size = UDim2.fromOffset(22, 26)
	a.BackgroundTransparency = 1
	a.Font = UITheme.Fonts.Display
	a.TextSize = 24
	a.TextColor3 = Color3.fromRGB(205, 218, 255)
	a.Text = "►"
	a.LayoutOrder = i
	a.ZIndex = 5
	a.Parent = windRow

	local aStroke = Instance.new("UIStroke")
	aStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	aStroke.Color = Color3.fromRGB(68, 88, 192)
	aStroke.Thickness = 2.6
	aStroke.Parent = a
	windArrows[i] = { lbl = a, stroke = aStroke }
end

-- Compact pill label underneath cloud (`ลมสงบ · 0/4` or `ระดับ 3/4`)
local windBadge = Instance.new("Frame")
windBadge.Name = "WindLevelBadge"
windBadge.AnchorPoint = Vector2.new(0.5, 1)
windBadge.Position = UDim2.new(0.5, 0, 1, 0)
windBadge.Size = UDim2.fromOffset(108, 18)
windBadge.BackgroundColor3 = Color3.fromRGB(24, 34, 62)
windBadge.BackgroundTransparency = 0.14
windBadge.BorderSizePixel = 0
windBadge.ZIndex = 6
windBadge.Parent = windWidget
UITheme.addCorner(windBadge, UITheme.Radii.Pill)
UITheme.addStroke(windBadge, Color3.fromRGB(245, 250, 255), 1.4, 0.25)

local windLabel = Instance.new("TextLabel")
windLabel.Size = UDim2.fromScale(1, 1)
windLabel.BackgroundTransparency = 1
windLabel.Font = UITheme.Fonts.Display
windLabel.TextSize = 11
windLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
windLabel.Text = "ลมสงบ · 0/4"
windLabel.ZIndex = 7
windLabel.Parent = windBadge

local function getWindLevel(absW: number): number
	if absW < 1.5 then return 0
	elseif absW < 6.5 then return 1
	elseif absW < 12.0 then return 2
	elseif absW < 17.5 then return 3
	else return 4
	end
end

local function getCurrentSignedWindLevel(): number
	local w = ReplicatedStorage:GetAttribute("Wind") or 0
	local lvl = getWindLevel(math.abs(w))
	if lvl == 0 then return 0 end
	return if w < 0 then -lvl else lvl
end

-- Compact Practice Room wind adjustment pills right underneath the Wind Cloud ([◄] [0] [►] [สุ่ม])
local windCtrlRow: Frame? = nil
local windLeftBtn: TextButton? = nil
local windZeroBtn: TextButton? = nil
local windRightBtn: TextButton? = nil
if Config.WIND.ALLOW_PRACTICE_CONTROL then
	local row = Instance.new("Frame")
	row.Name = "PracticeWindControls"
	row.AnchorPoint = Vector2.new(0.5, 0)
	row.Position = UDim2.new(0.5, 0, 0, 61)
	row.Size = UDim2.fromOffset(172, 24)
	row.BackgroundTransparency = 1
	row.ZIndex = 6
	row.Parent = windWidget
	windCtrlRow = row

	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rl.VerticalAlignment = Enum.VerticalAlignment.Center
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Padding = UDim.new(0, 4)
	rl.Parent = row

	local function makeWindPill(name: string, text: string, width: number, order: number, bg: Color3, textCol: Color3): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = UDim2.fromOffset(width, 24)
		btn.BackgroundColor3 = bg
		btn.BackgroundTransparency = 0.08
		btn.BorderSizePixel = 0
		btn.Font = UITheme.Fonts.Display
		btn.TextSize = 13
		btn.TextColor3 = textCol
		btn.Text = text
		btn.AutoButtonColor = true
		btn.LayoutOrder = order
		btn.ZIndex = 7
		btn.Parent = row
		UITheme.addCorner(btn, UITheme.Radii.Pill)
		UITheme.addStroke(btn, Color3.fromRGB(72, 98, 168), 1.6, 0.2)
		return btn
	end

	local leftBtn = makeWindPill("WindLeftBtn", "◄", 34, 1, Color3.fromRGB(242, 248, 255), Color3.fromRGB(48, 86, 178))
	local zeroBtn = makeWindPill("WindZeroBtn", "0", 38, 2, Color3.fromRGB(236, 244, 255), Color3.fromRGB(42, 62, 108))
	local rightBtn = makeWindPill("WindRightBtn", "►", 34, 3, Color3.fromRGB(242, 248, 255), Color3.fromRGB(48, 86, 178))
	local randBtn = makeWindPill("WindRandBtn", "สุ่ม", 48, 4, Color3.fromRGB(255, 242, 196), Color3.fromRGB(142, 86, 18))

	windLeftBtn = leftBtn
	windZeroBtn = zeroBtn
	windRightBtn = rightBtn

	leftBtn.Activated:Connect(function()
		local nextLvl = math.clamp(getCurrentSignedWindLevel() - 1, -4, 4)
		setWindRemote:FireServer(nextLvl)
	end)
	zeroBtn.Activated:Connect(function()
		setWindRemote:FireServer(0)
	end)
	rightBtn.Activated:Connect(function()
		local nextLvl = math.clamp(getCurrentSignedWindLevel() + 1, -4, 4)
		setWindRemote:FireServer(nextLvl)
	end)
	randBtn.Activated:Connect(function()
		setWindRemote:FireServer("random")
	end)
end

local function refreshWindUI()
	local w = ReplicatedStorage:GetAttribute("Wind") or 0
	local absW = math.abs(w)
	local level = getWindLevel(absW)
	local blowingLeft = (w < 0)

	-- Tint progression: Calm gray -> Mild indigo -> Medium blue -> Strong orange-gold -> Max storm crimson!
	local fillCol = if level == 0 then Color3.fromRGB(168, 182, 206)
		elseif level == 1 then Color3.fromRGB(182, 198, 255)
		elseif level == 2 then Color3.fromRGB(122, 188, 255)
		elseif level == 3 then Color3.fromRGB(255, 214, 96)
		else Color3.fromRGB(255, 118, 92)
	local strokeCol = if level == 0 then Color3.fromRGB(122, 138, 162)
		elseif level == 1 then Color3.fromRGB(72, 92, 206)
		elseif level == 2 then Color3.fromRGB(36, 98, 212)
		elseif level == 3 then Color3.fromRGB(204, 108, 18)
		else Color3.fromRGB(188, 32, 28)

	-- Mirror swirl icon & arrow order cleanly for left vs right!
	windIcon.LayoutOrder = if blowingLeft then 10 else 0
	for _, b in swirlBars do
		b.inst.BackgroundColor3 = strokeCol
		local nx = if blowingLeft then (36 - b.x - b.w) else b.x
		b.inst.Position = UDim2.fromOffset(nx, b.y)
	end
	for _, c in swirlCurls do
		c.stroke.Color = strokeCol
		local nx = if blowingLeft then (36 - c.x - c.w) else c.x
		c.inst.Position = UDim2.fromOffset(nx, c.y)
	end

	for i = 1, 4 do
		local slot = windArrows[i]
		local lit = if blowingLeft then ((5 - i) <= level) else (i <= level)
		slot.lbl.Text = if blowingLeft then "◄" else "►"
		if level == 0 then
			slot.lbl.Visible = false
		else
			slot.lbl.Visible = true
			slot.lbl.TextColor3 = if lit then fillCol else Color3.fromRGB(224, 232, 246)
			slot.lbl.TextTransparency = if lit then 0 else 0.72
			slot.stroke.Color = if lit then strokeCol else Color3.fromRGB(152, 168, 198)
			slot.stroke.Transparency = if lit then 0 else 0.72
		end
	end

	if level == 0 then
		windLabel.Text = "ไม่มีลม · 0/4"
		windLabel.TextColor3 = Color3.fromRGB(218, 232, 248)
		windRowLayout.Padding = UDim.new(0, 0)
	else
		local tag = if level == 4 then "พายุ!" elseif level == 3 then "แรง" elseif level == 2 then "ปานกลาง" else "อ่อน"
		windLabel.Text = string.format("%s · %d/4", tag, level)
		windLabel.TextColor3 = if level >= 3 then fillCol else Color3.fromRGB(255, 255, 255)
		windRowLayout.Padding = UDim.new(0, 4)
	end

	if windCtrlRow then
		local signed = if level == 0 then 0 elseif blowingLeft then -level else level
		if windLeftBtn then
			windLeftBtn.BackgroundTransparency = if signed <= -4 then 0.52 else 0.08
			windLeftBtn.TextTransparency = if signed <= -4 then 0.45 else 0
		end
		if windRightBtn then
			windRightBtn.BackgroundTransparency = if signed >= 4 then 0.52 else 0.08
			windRightBtn.TextTransparency = if signed >= 4 then 0.45 else 0
		end
		if windZeroBtn then
			windZeroBtn.BackgroundColor3 = if signed == 0 then Color3.fromRGB(186, 224, 255) else Color3.fromRGB(236, 244, 255)
		end
	end
end
ReplicatedStorage:GetAttributeChangedSignal("Wind"):Connect(refreshWindUI)
refreshWindUI()

-- Action Row (right: Motion toggle + Reset Island)
local actionRow = Instance.new("Frame")
actionRow.Name = "ActionRow"
actionRow.AnchorPoint = Vector2.new(1, 0)
actionRow.Position = UDim2.fromScale(1, 0)
actionRow.Size = UDim2.fromOffset(370, 44)
actionRow.BackgroundTransparency = 1
actionRow.Parent = topBar

local actionList = Instance.new("UIListLayout")
actionList.FillDirection = Enum.FillDirection.Horizontal
actionList.HorizontalAlignment = Enum.HorizontalAlignment.Right
actionList.SortOrder = Enum.SortOrder.LayoutOrder
actionList.Padding = UDim.new(0, 6)
actionList.Parent = actionRow

local lobbyBackBtn = Instance.new("TextButton")
lobbyBackBtn.Name = "BackToLobbyBtn"
lobbyBackBtn.LayoutOrder = 2
lobbyBackBtn.Size = UDim2.fromOffset(76, 40)
lobbyBackBtn.BackgroundColor3 = Color3.fromRGB(36, 128, 224)
lobbyBackBtn.Font = UITheme.Fonts.Body
lobbyBackBtn.TextSize = 16
lobbyBackBtn.TextColor3 = UITheme.Colors.TextPrimary
lobbyBackBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
lobbyBackBtn.TextStrokeTransparency = 0.72
lobbyBackBtn.Text = "ล็อบบี้"
lobbyBackBtn.AutoButtonColor = true
lobbyBackBtn.Parent = actionRow
UITheme.addCorner(lobbyBackBtn, UITheme.Radii.Small)
lobbyBackBtn.Activated:Connect(function()
	queueActionRemote:FireServer("lobby")
end)

local motionBtn = Instance.new("TextButton")
motionBtn.Name = "MotionToggle"
motionBtn.LayoutOrder = 3
motionBtn.Size = UDim2.fromOffset(82, 40)
motionBtn.BackgroundColor3 = UITheme.Colors.SurfaceElevated
motionBtn.Font = UITheme.Fonts.Body
motionBtn.TextSize = 15
motionBtn.TextColor3 = UITheme.Colors.TextPrimary
motionBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
motionBtn.TextStrokeTransparency = 0.72
motionBtn.AutoButtonColor = true
motionBtn.Parent = actionRow
UITheme.addCorner(motionBtn, UITheme.Radii.Small)
UITheme.addStroke(motionBtn, UITheme.Colors.Stroke, 1.5, 0.4)

local function refreshMotionBtn()
	if shakeEnabled and not GuiService.ReducedMotionEnabled then
		motionBtn.Text = "สั่น: เปิด"
		motionBtn.BackgroundColor3 = UITheme.Colors.SurfaceElevated
	else
		motionBtn.Text = "สั่น: ปิด"
		motionBtn.BackgroundColor3 = UITheme.Colors.SurfaceSoft
	end
end
motionBtn.Activated:Connect(function()
	shakeEnabled = not shakeEnabled
	if not shakeEnabled then
		trauma = 0
		camPan.zoomPunch = 0
	end
	refreshMotionBtn()
end)
refreshMotionBtn()

local resetBtn = Instance.new("TextButton")
resetBtn.Name = "ResetBtn"
resetBtn.LayoutOrder = 4
resetBtn.Size = UDim2.fromOffset(102, 40)
resetBtn.BackgroundColor3 = UITheme.Colors.Danger
resetBtn.Font = UITheme.Fonts.Body
resetBtn.TextSize = 15
resetBtn.TextColor3 = UITheme.Colors.TextPrimary
resetBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
resetBtn.TextStrokeTransparency = 0.72
resetBtn.Text = "รีเซ็ตเกาะ"
resetBtn.AutoButtonColor = true
resetBtn.Parent = actionRow
UITheme.addCorner(resetBtn, UITheme.Radii.Small)
resetBtn.Activated:Connect(function()
	resetRemote:FireServer()
end)

-- Map Selector UI (wrapped in do...end to stay well under Luau's 200-local limit)
do
	local MapRegistry = require(Shared:WaitForChild("MapRegistry"))
	local setMapRemote = remotes:WaitForChild(Config.REMOTE_SET_MAP) :: RemoteEvent

	local function refreshTitleBadge()
		local mName = ReplicatedStorage:GetAttribute("CurrentMapName")
		local label = if typeof(mName) == "string" and mName ~= "" then mName else (Config.MAP_LABEL or "ห้องซ้อม")
		titleText.Text = Config.GAME_TITLE .. " · " .. label
	end
	ReplicatedStorage:GetAttributeChangedSignal("CurrentMapName"):Connect(refreshTitleBadge)
	refreshTitleBadge()

	local mapBtn = Instance.new("TextButton")
	mapBtn.Name = "MapSelectBtn"
	mapBtn.LayoutOrder = 1
	mapBtn.Size = UDim2.fromOffset(82, 40)
	mapBtn.BackgroundColor3 = Color3.fromRGB(68, 128, 76)
	mapBtn.Font = UITheme.Fonts.Body
	mapBtn.TextSize = 15
	mapBtn.TextColor3 = UITheme.Colors.TextPrimary
	mapBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	mapBtn.TextStrokeTransparency = 0.72
	mapBtn.Text = "เลือกแมพ"
	mapBtn.AutoButtonColor = true
	mapBtn.Parent = actionRow
	UITheme.addCorner(mapBtn, UITheme.Radii.Small)
	UITheme.addStroke(mapBtn, Color3.fromRGB(168, 212, 148), 1.4, 0.35)

	local overlay = Instance.new("TextButton")
	overlay.Name = "MapPickerOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(8, 12, 14)
	overlay.BackgroundTransparency = 0.42
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.Visible = false
	overlay.ZIndex = 60
	overlay.Parent = hudRoot

	local panel = Instance.new("Frame")
	panel.Name = "MapPickerPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(0.94, 0, 0.84, 0)
	panel.BackgroundColor3 = UITheme.Colors.Surface
	panel.BackgroundTransparency = 0.04
	panel.ZIndex = 61
	panel.Parent = overlay
	UITheme.addCorner(panel, UITheme.Radii.Large)
	UITheme.addStroke(panel, UITheme.Colors.StrokeGold, 1.8, 0.35)

	local panelConstraint = Instance.new("UISizeConstraint")
	panelConstraint.MaxSize = Vector2.new(880, 580)
	panelConstraint.MinSize = Vector2.new(300, 320)
	panelConstraint.Parent = panel

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, -28, 0, 40)
	header.Position = UDim2.fromOffset(14, 10)
	header.BackgroundTransparency = 1
	header.ZIndex = 62
	header.Parent = panel

	local allMaps = MapRegistry.getAll()

	local heading = Instance.new("TextLabel")
	heading.Size = UDim2.new(1, -90, 0, 38)
	heading.BackgroundTransparency = 1
	heading.Font = UITheme.Fonts.Display
	heading.TextSize = 21
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.TextColor3 = UITheme.Colors.AccentGold
	heading.Text = string.format("เลือกแมพแข่ง & ตัวอย่างสไตล์ (%d ด่าน)", #allMaps)
	heading.ZIndex = 62
	heading.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "CloseMapPicker"
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, 0, 0, 2)
	closeBtn.Size = UDim2.fromOffset(78, 36)
	closeBtn.BackgroundColor3 = UITheme.Colors.SurfaceElevated
	closeBtn.Font = UITheme.Fonts.Body
	closeBtn.TextSize = 16
	closeBtn.TextColor3 = UITheme.Colors.TextPrimary
	closeBtn.Text = "ปิด"
	closeBtn.ZIndex = 62
	closeBtn.Parent = header
	UITheme.addCorner(closeBtn, UITheme.Radii.Small)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "MapGrid"
	scroll.Position = UDim2.fromOffset(14, 56)
	scroll.Size = UDim2.new(1, -28, 1, -70)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 62
	scroll.Parent = panel

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = scroll

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(264, 174)
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	local cardStrokes: { [string]: UIStroke } = {}
	local cardTags: { [string]: TextLabel } = {}
	local previewSlots: { { vp: ViewportFrame, def: any } } = {}
	local previewsBuilt = false

	local function ensurePreviewsBuilt()
		if previewsBuilt then
			return
		end
		previewsBuilt = true
		for _, slot in previewSlots do
			LegoMapBuilders.populateViewport(slot.vp, slot.def)
		end
	end

	local function refreshMapSelection()
		local activeId = ReplicatedStorage:GetAttribute("CurrentMapId")
		for id, stroke in cardStrokes do
			local selected = (id == activeId)
			stroke.Color = if selected then UITheme.Colors.AccentGold else UITheme.Colors.Stroke
			stroke.Thickness = if selected then 2.8 else 1.2
			stroke.Transparency = if selected then 0.0 else 0.55
			local badge = cardTags[id]
			if badge then
				badge.Text = if selected then "กำลังเล่น" else badge:GetAttribute("DefaultTag")
				badge.TextColor3 = if selected then UITheme.Colors.AccentGold else UITheme.Colors.TextMuted
			end
		end
	end

	local function setPickerOpen(open: boolean)
		overlay.Visible = open
		if open then
			ensurePreviewsBuilt()
			refreshMapSelection()
		end
	end

	local function updateGridCols()
		local w = scroll.AbsoluteSize.X - 14
		local cols = if w < 460 then 1 elseif w < 720 then 2 else 3
		local cellW = math.floor((math.max(240, w) - (cols - 1) * 10) / cols)
		grid.CellSize = UDim2.fromOffset(cellW, 174)
	end
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateGridCols)

	for _, def in allMaps do
		local card = Instance.new("TextButton")
		card.Name = "MapCard_" .. def.id
		card.LayoutOrder = def.order
		card.BackgroundColor3 = UITheme.Colors.SurfaceElevated
		card.AutoButtonColor = true
		card.Text = ""
		card.ZIndex = 63
		card.Parent = scroll
		UITheme.addCorner(card, UITheme.Radii.Medium)
		local st = UITheme.addStroke(card, UITheme.Colors.Stroke, 1.2, 0.55)
		cardStrokes[def.id] = st

		-- Live 3D preview of the ACTUAL built Lego worm-scale map!
		local previewVp = Instance.new("ViewportFrame")
		previewVp.Name = "MapPreviewViewport"
		previewVp.Position = UDim2.fromOffset(8, 8)
		previewVp.Size = UDim2.new(1, -16, 0, 92)
		previewVp.BackgroundColor3 = def.swatchBg
		previewVp.BorderSizePixel = 0
		previewVp.ClipsDescendants = true
		previewVp.ZIndex = 64
		previewVp.Parent = card
		UITheme.addCorner(previewVp, UITheme.Radii.Small)
		UITheme.addStroke(previewVp, def.accent, 1.0, 0.55)
		table.insert(previewSlots, { vp = previewVp, def = def })

		local numBadge = Instance.new("TextLabel")
		numBadge.Position = UDim2.fromOffset(14, 14)
		numBadge.Size = UDim2.fromOffset(32, 20)
		numBadge.BackgroundColor3 = Color3.fromRGB(14, 18, 24)
		numBadge.BackgroundTransparency = 0.20
		numBadge.Font = UITheme.Fonts.Display
		numBadge.TextSize = 12
		numBadge.TextColor3 = UITheme.Colors.AccentGold
		numBadge.Text = if def.isStyleShowcase then "สไตล์" else "MATCH"
		numBadge.Size = UDim2.fromOffset(if def.isStyleShowcase then 44 else 52, 20)
		numBadge.ZIndex = 66
		numBadge.Parent = card
		UITheme.addCorner(numBadge, UITheme.Radii.Small)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(10, 104)
		nameLbl.Size = UDim2.new(1, -106, 0, 22)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = UITheme.Fonts.Display
		nameLbl.TextSize = 15
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextColor3 = UITheme.Colors.TextPrimary
		nameLbl.Text = def.name
		nameLbl.ZIndex = 64
		nameLbl.Parent = card

		local tagLbl = Instance.new("TextLabel")
		tagLbl.AnchorPoint = Vector2.new(1, 0)
		tagLbl.Position = UDim2.new(1, -10, 0, 106)
		tagLbl.Size = UDim2.fromOffset(92, 18)
		tagLbl.BackgroundTransparency = 1
		tagLbl.Font = UITheme.Fonts.Body
		tagLbl.TextSize = 12
		tagLbl.TextXAlignment = Enum.TextXAlignment.Right
		tagLbl.TextColor3 = UITheme.Colors.TextMuted
		tagLbl.Text = def.themeTag
		tagLbl:SetAttribute("DefaultTag", def.themeTag)
		tagLbl.ZIndex = 64
		tagLbl.Parent = card
		cardTags[def.id] = tagLbl

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(10, 128)
		descLbl.Size = UDim2.new(1, -20, 0, 38)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = UITheme.Fonts.Body
		descLbl.TextSize = 13
		descLbl.TextWrapped = true
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextYAlignment = Enum.TextYAlignment.Top
		descLbl.TextColor3 = UITheme.Colors.TextMuted
		descLbl.Text = def.desc
		descLbl.ZIndex = 64
		descLbl.Parent = card

		card.Activated:Connect(function()
			setMapRemote:FireServer(def.id)
			setPickerOpen(false)
		end)
	end

	mapBtn.Activated:Connect(function()
		setPickerOpen(not overlay.Visible)
		updateGridCols()
	end)
	closeBtn.Activated:Connect(function()
		setPickerOpen(false)
	end)
	overlay.Activated:Connect(function()
		setPickerOpen(false)
	end)
	UserInputService.InputBegan:Connect(function(input, gp)
		if not gp and overlay.Visible and input.KeyCode == Enum.KeyCode.Escape then
			setPickerOpen(false)
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("CurrentMapId"):Connect(refreshMapSelection)
	player:GetAttributeChangedSignal("GameState"):Connect(function()
		if not isInMatch() then
			setPickerOpen(false)
		end
	end)
	refreshMapSelection()
end

-- Bottom Dock: Weapon Bar + Charge Gauge + Contextual Hint
local bottomDock = Instance.new("Frame")
bottomDock.Name = "BottomDock"
bottomDock.AnchorPoint = Vector2.new(0.5, 1)
bottomDock.Position = UDim2.new(0.5, 0, 1, -10)
bottomDock.Size = UDim2.new(0, 580, 0, 138)
bottomDock.BackgroundTransparency = 1
bottomDock.Parent = hudRoot

local chargeLabel = Instance.new("TextLabel")
chargeLabel.Name = "ChargeLabel"
chargeLabel.AnchorPoint = Vector2.new(0.5, 0)
chargeLabel.Position = UDim2.new(0.5, 0, 0, 0)
chargeLabel.Size = UDim2.new(1, 0, 0, 26)
chargeLabel.BackgroundTransparency = 1
chargeLabel.Font = UITheme.Fonts.Body
chargeLabel.TextSize = 22
chargeLabel.TextColor3 = UITheme.Colors.TextPrimary
chargeLabel.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
chargeLabel.TextStrokeTransparency = 0
chargeLabel.Text = ""
chargeLabel.Parent = bottomDock

local barBg = Instance.new("Frame")
barBg.Name = "ChargeTrack"
barBg.AnchorPoint = Vector2.new(0.5, 0)
barBg.Position = UDim2.new(0.5, 0, 0, 28)
barBg.Size = UDim2.fromOffset(252, 16)
barBg.BackgroundColor3 = UITheme.Colors.Surface
barBg.BackgroundTransparency = 0.08
barBg.Visible = false
barBg.Parent = bottomDock
UITheme.addCorner(barBg, UITheme.Radii.Pill)
UITheme.addStroke(barBg, UITheme.Colors.Stroke, 1.5, 0.35)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(0, 1)
barFill.BackgroundColor3 = UITheme.Colors.AccentGold
barFill.BorderSizePixel = 0
barFill.Parent = barBg
UITheme.addCorner(barFill, UITheme.Radii.Pill)

local weaponBar = Instance.new("Frame")
weaponBar.Name = "WeaponBar"
weaponBar.AnchorPoint = Vector2.new(0.5, 0)
weaponBar.Position = UDim2.new(0.5, 0, 0, 52)
weaponBar.Size = UDim2.fromOffset(524, 54)
weaponBar.BackgroundColor3 = UITheme.Colors.Surface
weaponBar.BackgroundTransparency = 0.08
weaponBar.Parent = bottomDock
UITheme.addCorner(weaponBar, UITheme.Radii.Medium)
UITheme.addStroke(weaponBar, UITheme.Colors.Stroke, 1.6, 0.4)
UITheme.addPadding(weaponBar, 6, 4)

local weaponList = Instance.new("UIListLayout")
weaponList.FillDirection = Enum.FillDirection.Horizontal
weaponList.HorizontalAlignment = Enum.HorizontalAlignment.Center
weaponList.VerticalAlignment = Enum.VerticalAlignment.Center
weaponList.SortOrder = Enum.SortOrder.LayoutOrder
weaponList.Padding = UDim.new(0, 8)
weaponList.Parent = weaponBar

local hintBg = Instance.new("Frame")
hintBg.Name = "KeyHintsPill"
hintBg.AnchorPoint = Vector2.new(0.5, 1)
hintBg.Position = UDim2.fromScale(0.5, 1)
hintBg.Size = UDim2.fromOffset(540, 26)
hintBg.BackgroundColor3 = UITheme.Colors.Surface
hintBg.BackgroundTransparency = 0.25
hintBg.Parent = bottomDock
UITheme.addCorner(hintBg, UITheme.Radii.Small)

local hintLabel = Instance.new("TextLabel")
hintLabel.Name = "KeyHints"
hintLabel.Size = UDim2.fromScale(1, 1)
hintLabel.BackgroundTransparency = 1
hintLabel.Font = UITheme.Fonts.Body
hintLabel.TextSize = 14
hintLabel.TextColor3 = UITheme.Colors.TextPrimary
hintLabel.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
hintLabel.TextStrokeTransparency = 0.72
hintLabel.Text = "A/D คลาน · Space โดด · คลิกขวาค้าง เลื่อนดูแมพ · Scroll ซูม"
hintLabel.Parent = hintBg

-- Touch-only action buttons (kept clear of default Roblox thumbstick!)
local touchControls = Instance.new("Frame")
touchControls.Name = "TouchControls"
touchControls.AnchorPoint = Vector2.new(1, 1)
touchControls.Position = UDim2.new(1, -12, 1, -20)
touchControls.Size = UDim2.fromOffset(210, 60)
touchControls.BackgroundTransparency = 1
touchControls.Visible = false
touchControls.Parent = hudRoot

local touchList = Instance.new("UIListLayout")
touchList.FillDirection = Enum.FillDirection.Horizontal
touchList.HorizontalAlignment = Enum.HorizontalAlignment.Right
touchList.VerticalAlignment = Enum.VerticalAlignment.Bottom
touchList.Padding = UDim.new(0, 10)
touchList.Parent = touchControls

local jumpBtn = Instance.new("TextButton")
jumpBtn.Name = "JumpBtn"
jumpBtn.Size = UDim2.fromOffset(96, 58)
jumpBtn.BackgroundColor3 = UITheme.Colors.AccentMint
jumpBtn.Font = UITheme.Fonts.Display
jumpBtn.TextSize = 28
jumpBtn.TextColor3 = UITheme.Colors.TextPrimary
jumpBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
jumpBtn.TextStrokeTransparency = 0.2
jumpBtn.Text = "โดด"
jumpBtn.Parent = touchControls
UITheme.addCorner(jumpBtn, UITheme.Radii.Large)

local fireBtn = Instance.new("TextButton")
fireBtn.Name = "FireBtn"
fireBtn.Size = UDim2.fromOffset(116, 58)
fireBtn.BackgroundColor3 = UITheme.Colors.AccentOrange
fireBtn.Font = UITheme.Fonts.Display
fireBtn.TextSize = 28
fireBtn.TextColor3 = UITheme.Colors.TextPrimary
fireBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
fireBtn.TextStrokeTransparency = 0.2
fireBtn.Text = "บึ้ม!"
fireBtn.Parent = touchControls
UITheme.addCorner(fireBtn, UITheme.Radii.Large)

-- Build Weapon Buttons cleanly with active tween pop!
local weaponButtons: { [string]: TextButton } = {}
local activeBtnTweens: { [string]: Tween } = {}
local arsenalSlotButtons: { [string]: TextButton } = {}
local arsenalOpen = false
local setArsenalOpen: (boolean) -> ()

local function refreshWeaponUI()
	local meta = UITheme.WeaponsMeta[currentWeapon]
	if meta then
		fireBtn.Text = meta.Short
		fireBtn.BackgroundColor3 = meta.Color
	end
	for _, wName in Config.QUICK_WEAPONS do
		local btn = weaponButtons[wName]
		local wm = UITheme.WeaponsMeta[wName]
		local selected = (wName == currentWeapon)
		if btn and wm then
			if activeBtnTweens[wName] then
				activeBtnTweens[wName]:Cancel()
			end
			local targetBg = if selected then wm.Color else UITheme.Colors.SurfaceElevated
			local targetStroke = btn:FindFirstChildOfClass("UIStroke")
			if targetStroke then
				targetStroke.Transparency = if selected then 0 else 0.72
				targetStroke.Color = if selected then UITheme.Colors.TextPrimary else UITheme.Colors.Stroke
			end
			if GuiService.ReducedMotionEnabled then
				btn.BackgroundColor3 = targetBg
			else
				local tw = TweenService:Create(btn, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					BackgroundColor3 = targetBg,
				})
				activeBtnTweens[wName] = tw
				tw:Play()
			end
		end
	end
	-- Sync active highlight inside classic cream-framed ArsenalPanel grid
	for itemId, slot in arsenalSlotButtons do
		local isSel = (itemId == currentWeapon)
		local outerStroke = slot:FindFirstChild("SelStroke") :: UIStroke?
		if outerStroke then
			outerStroke.Color = if isSel then Color3.fromRGB(255, 224, 62) else Color3.fromRGB(36, 28, 22)
			outerStroke.Thickness = if isSel then 3.8 else 2.6
			outerStroke.Transparency = 0
		end
		if slot:GetAttribute("Unlocked") == true then
			slot.BackgroundColor3 = if isSel then Color3.fromRGB(255, 224, 88) else Color3.fromRGB(245, 230, 196)
		end
	end
end

local function releaseLocalGrapple(launch: boolean)
	local hk = grappleHooks[player.UserId]
	if not hk then
		return
	end
	hk.rope:Destroy()
	hk.claw:Destroy()
	grappleHooks[player.UserId] = nil
	utilityRemote:FireServer("grapple_release")
	if launch then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local v = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(v.X * Config.GRAPPLE.LAUNCH_BOOST, math.max(v.Y, Config.GRAPPLE.LAUNCH_UP), 0)
			spawnDustPuff(hrp.Position, 4, Color3.fromRGB(162, 245, 224), 4.0, 1.5)
		end
	end
end

local function setLocalJetActive(active: boolean)
	if jetActive == active then
		return
	end
	jetActive = active
	jetActivePlayers[player.UserId] = if active then true else nil
	utilityRemote:FireServer("jet_state", active)
end

local function selectWeapon(wName: string)
	if not UITheme.WeaponsMeta[wName] then
		return
	end
	if currentWeapon ~= wName then
		releaseLocalGrapple(false)
		setLocalJetActive(false)
		homingLockedPos = nil
		if lockBeaconGui then
			lockBeaconGui.Enabled = false
		end
		currentWeapon = wName
		isCharging = false
		chargePower = 0
		barBg.Visible = false
		chargeLabel.Text = ""
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.4)
		selectWeaponRemote:FireServer(wName)
		refreshWeaponUI()
	end
	if arsenalOpen and setArsenalOpen then
		setArsenalOpen(false)
	end
end

for _, wName in Config.QUICK_WEAPONS do
	local wm = UITheme.WeaponsMeta[wName]
	local btn = Instance.new("TextButton")
	btn.Name = wName .. "Btn"
	btn.Size = UDim2.fromOffset(124, 44)
	btn.BackgroundColor3 = UITheme.Colors.SurfaceElevated
	btn.Font = UITheme.Fonts.Body
	btn.TextSize = 18
	btn.TextColor3 = UITheme.Colors.TextPrimary
	btn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	btn.TextStrokeTransparency = 0.72
	btn.Text = string.format("[%s] %s", wm.Key, wm.Label)
	btn.AutoButtonColor = false
	btn.LayoutOrder = tonumber(wm.Key) or 1
	btn.Parent = weaponBar
	UITheme.addCorner(btn, UITheme.Radii.Small)
	UITheme.addStroke(btn, UITheme.Colors.Stroke, 1.5, 0.72)
	btn.Activated:Connect(function()
		selectWeapon(wName)
	end)
	weaponButtons[wName] = btn
end

local arsenalToggleBtn = Instance.new("TextButton")
arsenalToggleBtn.Name = "ArsenalToggleBtn"
arsenalToggleBtn.Size = UDim2.fromOffset(102, 44)
arsenalToggleBtn.BackgroundColor3 = UITheme.Colors.SurfaceSoft
arsenalToggleBtn.Font = UITheme.Fonts.Display
arsenalToggleBtn.TextSize = 18
arsenalToggleBtn.TextColor3 = UITheme.Colors.AccentGold
arsenalToggleBtn.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
arsenalToggleBtn.TextStrokeTransparency = 0.75
arsenalToggleBtn.Text = "คลังอาวุธ"
arsenalToggleBtn.LayoutOrder = 99
arsenalToggleBtn.AutoButtonColor = true
arsenalToggleBtn.Parent = weaponBar
UITheme.addCorner(arsenalToggleBtn, UITheme.Radii.Small)
UITheme.addStroke(arsenalToggleBtn, UITheme.Colors.StrokeGold, 1.6, 0.25)

-- ==========================================================
-- Classic Cartoon Floating Crate-Tile Weapon Grid (2 Pages × 5×3!)
-- Transparent backdrop floating right over the bright sky & island
-- ==========================================================
local arsenalPanel = Instance.new("Frame")
arsenalPanel.Name = "ArsenalPanel"
arsenalPanel.AnchorPoint = Vector2.new(0.5, 0.5)
arsenalPanel.Position = UDim2.fromScale(0.5, 0.52)
arsenalPanel.Size = UDim2.fromOffset(704, 526)
arsenalPanel.BackgroundTransparency = 1
arsenalPanel.Visible = false
arsenalPanel.ZIndex = 20
arsenalPanel.SelectionGroup = true
arsenalPanel.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
arsenalPanel.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
arsenalPanel.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
arsenalPanel.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
arsenalPanel.Parent = hudRoot

local arsenalScale = Instance.new("UIScale")
arsenalScale.Name = "ResponsiveScale"
arsenalScale.Scale = 1
arsenalScale.Parent = arsenalPanel

-- Top Floating Title (huge cartoon orange-red wordmark with bold dark outline!)
local arsenalHeader = Instance.new("Frame")
arsenalHeader.Name = "Header"
arsenalHeader.Size = UDim2.new(1, 0, 0, 52)
arsenalHeader.BackgroundTransparency = 1
arsenalHeader.Parent = arsenalPanel

local arsenalTitle = Instance.new("TextLabel")
arsenalTitle.Name = "FloatingWeaponName"
arsenalTitle.AnchorPoint = Vector2.new(0.5, 0.5)
arsenalTitle.Position = UDim2.fromScale(0.5, 0.5)
arsenalTitle.Size = UDim2.new(0, 460, 1, 0)
arsenalTitle.BackgroundTransparency = 1
arsenalTitle.Font = UITheme.Fonts.Display
arsenalTitle.TextSize = 40
arsenalTitle.TextColor3 = Color3.fromRGB(255, 114, 46)
arsenalTitle.TextStrokeColor3 = Color3.fromRGB(24, 16, 12)
arsenalTitle.TextStrokeTransparency = 0
arsenalTitle.Text = "บาซูก้า"
arsenalTitle.Parent = arsenalHeader
local titleTextStroke = Instance.new("UIStroke")
titleTextStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
titleTextStroke.Color = Color3.fromRGB(24, 16, 12)
titleTextStroke.Thickness = 3.2
titleTextStroke.Parent = arsenalTitle

local skinToggleBtn = Instance.new("TextButton")
skinToggleBtn.Name = "SkinToggleBtn"
skinToggleBtn.AnchorPoint = Vector2.new(1, 0.5)
skinToggleBtn.Position = UDim2.new(1, -50, 0.5, 0)
skinToggleBtn.Size = UDim2.fromOffset(74, 34)
skinToggleBtn.BackgroundColor3 = Color3.fromRGB(168, 92, 238)
skinToggleBtn.Font = UITheme.Fonts.Display
skinToggleBtn.TextSize = 17
skinToggleBtn.TextColor3 = UITheme.Colors.TextPrimary
skinToggleBtn.TextStrokeColor3 = Color3.fromRGB(20, 14, 28)
skinToggleBtn.TextStrokeTransparency = 0.25
skinToggleBtn.Text = "สกิน"
skinToggleBtn.Parent = arsenalHeader
UITheme.addCorner(skinToggleBtn, UITheme.Radii.Small)
UITheme.addStroke(skinToggleBtn, Color3.fromRGB(245, 230, 196), 2.2, 0.05)

-- Clean 2-Tab Valorant-style Skin Collection Panel (extracted to SkinCollectionPanel.luau)
local cachedProfile: any = nil
local openSkinShowcase: (string, string?) -> ()
local skinDrawer: Frame
local skinCollection: any

local function refreshLobbyProfileAsync()
	task.spawn(function()
		local ok, data = pcall(function()
			return getLobbyDataRF:InvokeServer()
		end)
		if ok and type(data) == "table" and data.Profile then
			cachedProfile = data.Profile
			if skinCollection then skinCollection.setProfile(cachedProfile) end
		end
	end)
end

skinCollection = SkinCollectionPanel.create({
	parent = hudRoot,
	player = player,
	shopActionRemote = shopActionRemote,
	onOpenShowcase = function(mode: string, itemId: string?)
		openSkinShowcase(mode, itemId)
	end,
	onClose = function()
		if arsenalOpen then
			arsenalPanel.Visible = true
		end
	end,
	onRefreshProfile = refreshLobbyProfileAsync,
})
skinDrawer = skinCollection.panel

skinToggleBtn.Activated:Connect(function()
	local willShow = not skinCollection.isVisible()
	skinCollection.setVisible(willShow)
	-- Hide ArsenalPanel while SkinDrawer is open: ZERO overlap & kills 30 background ViewportFrames!
	if willShow then
		arsenalPanel.Visible = false
	elseif arsenalOpen then
		arsenalPanel.Visible = true
	end
end)
lobbyUpdatedRE.OnClientEvent:Connect(function(kind: string, payload: any, msg: any)
	if kind == "profile" and type(payload) == "table" then
		cachedProfile = payload
		skinCollection.setProfile(cachedProfile)
		if type(msg) == "string" and msg ~= "" and isInMatch() then
			localWarpNotice = msg
			localWarpNoticeUntil = os.clock() + 1.4
		end
	end
end)
player:GetAttributeChangedSignal("EquippedWeaponSkin"):Connect(function()
	skinCollection.refreshIfVisible()
end)
player:GetAttributeChangedSignal("EquippedExplosionSkin"):Connect(function()
	skinCollection.refreshIfVisible()
end)
player:GetAttributeChangedSignal("EquippedGravestoneSkin"):Connect(function()
	skinCollection.refreshIfVisible()
end)

local arsenalCloseBtn = Instance.new("TextButton")
arsenalCloseBtn.Name = "CloseBtn"
arsenalCloseBtn.AnchorPoint = Vector2.new(1, 0.5)
arsenalCloseBtn.Position = UDim2.new(1, -6, 0.5, 0)
arsenalCloseBtn.Size = UDim2.fromOffset(36, 34)
arsenalCloseBtn.BackgroundColor3 = Color3.fromRGB(232, 68, 56)
arsenalCloseBtn.Font = UITheme.Fonts.Display
arsenalCloseBtn.TextSize = 20
arsenalCloseBtn.TextColor3 = UITheme.Colors.TextPrimary
arsenalCloseBtn.Text = "X"
arsenalCloseBtn.Parent = arsenalHeader
UITheme.addCorner(arsenalCloseBtn, UITheme.Radii.Small)
UITheme.addStroke(arsenalCloseBtn, Color3.fromRGB(245, 230, 196), 2.2, 0.05)

-- Grouped F1-F6 Stage (all 6 categories & 30 weapons visible at ONE glance — no paging!)
local gridStage = Instance.new("Frame")
gridStage.Name = "GridStage"
gridStage.Position = UDim2.fromOffset(0, 50)
gridStage.Size = UDim2.new(1, 0, 0, 404)
gridStage.BackgroundTransparency = 1
gridStage.ClipsDescendants = false
gridStage.Parent = arsenalPanel

local rowsList = Instance.new("UIListLayout")
rowsList.FillDirection = Enum.FillDirection.Vertical
rowsList.HorizontalAlignment = Enum.HorizontalAlignment.Center
rowsList.VerticalAlignment = Enum.VerticalAlignment.Center
rowsList.Padding = UDim.new(0, 6)
rowsList.SortOrder = Enum.SortOrder.LayoutOrder
rowsList.Parent = gridStage

local arsenalFooter = Instance.new("Frame")
arsenalFooter.Name = "Footer"
arsenalFooter.AnchorPoint = Vector2.new(0.5, 1)
arsenalFooter.Position = UDim2.new(0.5, 0, 1, -4)
arsenalFooter.Size = UDim2.fromOffset(664, 62)
arsenalFooter.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
arsenalFooter.BackgroundTransparency = 0.24
arsenalFooter.BorderSizePixel = 0
arsenalFooter.Parent = arsenalPanel
UITheme.addCorner(arsenalFooter, UITheme.Radii.Medium)
UITheme.addStroke(arsenalFooter, Color3.fromRGB(245, 230, 196), 1.8, 0.25)

local arsenalFooterTitle = Instance.new("TextLabel")
arsenalFooterTitle.Visible = false
arsenalFooterTitle.Parent = arsenalFooter

local arsenalFooterDesc = Instance.new("TextLabel")
arsenalFooterDesc.Position = UDim2.fromOffset(14, 4)
arsenalFooterDesc.Size = UDim2.new(1, -28, 0, 18)
arsenalFooterDesc.BackgroundTransparency = 1
arsenalFooterDesc.Font = UITheme.Fonts.Body
arsenalFooterDesc.TextSize = 15
arsenalFooterDesc.TextXAlignment = Enum.TextXAlignment.Center
arsenalFooterDesc.TextColor3 = Color3.fromRGB(255, 248, 228)
arsenalFooterDesc.TextTruncate = Enum.TextTruncate.AtEnd
arsenalFooterDesc.Text = "จรวดตามลม ระเบิดหลุมใหญ่"
arsenalFooterDesc.Parent = arsenalFooter

-- Single-row 4-stat bar strip driven by Config.WEAPON_STATS!
local statsGrid = Instance.new("Frame")
statsGrid.Name = "StatsGrid"
statsGrid.Position = UDim2.fromOffset(14, 28)
statsGrid.Size = UDim2.new(1, -28, 0, 26)
statsGrid.BackgroundTransparency = 1
statsGrid.Parent = arsenalFooter

local statsLayout = Instance.new("UIGridLayout")
statsLayout.CellSize = UDim2.new(0.25, -14, 1, 0)
statsLayout.CellPadding = UDim2.fromOffset(18, 0)
statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
statsLayout.Parent = statsGrid

local statCells = {}
for idx = 1, 4 do
	local cell = Instance.new("Frame")
	cell.Name = "Stat_" .. idx
	cell.BackgroundTransparency = 1
	cell.LayoutOrder = idx
	cell.Parent = statsGrid

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromOffset(50, 24)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Body
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = Color3.fromRGB(224, 218, 200)
	lbl.Text = "-"
	lbl.Parent = cell

	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Position = UDim2.new(0, 44, 0.5, 0)
	track.Size = UDim2.new(1, -96, 0, 8)
	track.BackgroundColor3 = Color3.fromRGB(38, 34, 30)
	track.BorderSizePixel = 0
	track.Parent = cell
	UITheme.addCorner(track, UITheme.Radii.Pill)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = UITheme.Colors.AccentGold
	fill.BorderSizePixel = 0
	fill.Parent = track
	UITheme.addCorner(fill, UITheme.Radii.Pill)

	local val = Instance.new("TextLabel")
	val.AnchorPoint = Vector2.new(1, 0)
	val.Position = UDim2.fromScale(1, 0)
	val.Size = UDim2.fromOffset(48, 24)
	val.BackgroundTransparency = 1
	val.Font = UITheme.Fonts.Display
	val.TextSize = 11
	val.TextXAlignment = Enum.TextXAlignment.Right
	val.TextColor3 = UITheme.Colors.TextPrimary
	val.Text = "-"
	val.Parent = cell

	statCells[idx] = { lbl = lbl, fill = fill, val = val }
end

local function buildStatRows(itemId: string)
	local s = Config.WEAPON_STATS[itemId]
	if not s then
		return {
			{ "ดาเมจ", 0, "-", UITheme.Colors.TextMuted },
			{ "เจาะรู", 0, "-", UITheme.Colors.TextMuted },
			{ "แรงปลิว", 0, "-", UITheme.Colors.TextMuted },
			{ "รับลม", 0, "-", UITheme.Colors.TextMuted },
		}
	end
	if s.category == "ranged" then
		local maxDmg, maxCrater, maxKb = 60, 18, 110
		local dmg = s.damage or 0
		local crater = s.craterRadius or 0
		local kb = s.knockback or 0
		local windPct = math.floor((s.windFactor or 0) * 100 + 0.5)
		return {
			{ "ดาเมจ", math.clamp(dmg / maxDmg, 0, 1), string.format("%d/%d", dmg, maxDmg), Color3.fromRGB(255, 102, 78) },
			{ "เจาะรู", math.clamp(crater / maxCrater, 0, 1), string.format("%d/%d", crater, maxCrater), Color3.fromRGB(255, 198, 68) },
			{ "แรงปลิว", math.clamp(kb / maxKb, 0, 1), string.format("%d/%d", kb, maxKb), Color3.fromRGB(108, 206, 255) },
			{ "รับลม", math.clamp(s.windFactor or 0, 0, 1), string.format("%d/100%%", windPct), Color3.fromRGB(122, 232, 192) },
		}
	elseif s.category == "melee" then
		local maxDmg, maxReach, maxKb = 60, 16, 115
		local dmg = s.damage or 0
		local reach = s.reach or 0
		local kb = s.knockback or 0
		local upPct = math.floor((s.upBias or 0) * 100 + 0.5)
		return {
			{ "ดาเมจ", math.clamp(dmg / maxDmg, 0, 1), string.format("%d/%d", dmg, maxDmg), Color3.fromRGB(255, 102, 78) },
			{ "ระยะตี", math.clamp(reach / maxReach, 0, 1), string.format("%.1f/%d", reach, maxReach), Color3.fromRGB(255, 206, 78) },
			{ "แรงปลิว", math.clamp(kb / maxKb, 0, 1), string.format("%d/%d", kb, maxKb), Color3.fromRGB(108, 206, 255) },
			{ "งัดขึ้น", math.clamp(s.upBias or 0, 0, 1), string.format("%d/100%%", upPct), Color3.fromRGB(148, 238, 128) },
		}
	else
		local maxRng, maxFuel, maxSpd, maxCd = 120, 4, 100, 1.5
		local rng = s.maxRange or 0
		local fuel = s.fuel or 0
		local spd = s.speed or 0
		local cd = s.cooldown or 0
		return {
			{ "ระยะ", math.clamp(rng / maxRng, 0, 1), if rng > 0 then string.format("%d/%d", rng, maxRng) else "-", Color3.fromRGB(168, 132, 255) },
			{ "เชื้อเพลิง", math.clamp(fuel / maxFuel, 0, 1), if fuel > 0 then string.format("%.1f/%ds", fuel, maxFuel) else "∞", Color3.fromRGB(98, 202, 255) },
			{ "ความเร็ว", math.clamp(spd / maxSpd, 0, 1), if s.instant then "ทันที" elseif spd > 0 then string.format("%d/%d", spd, maxSpd) else "-", Color3.fromRGB(84, 214, 186) },
			{ "คูลดาวน์", math.clamp(1 - cd / maxCd, 0.15, 1), string.format("%.1f/%.1fs", cd, maxCd), Color3.fromRGB(255, 204, 88) },
		}
	end
end

local function updateFooter(label: string, ammo: string, desc: string, accent: Color3?, itemId: string?)
	local wId = itemId or currentWeapon
	local wStat = Config.WEAPON_STATS[wId]
	arsenalTitle.Text = label
	arsenalTitle.TextColor3 = if accent then accent:Lerp(Color3.fromRGB(255, 118, 42), 0.35) else Color3.fromRGB(255, 114, 46)
	arsenalFooterTitle.Text = string.format("%s · %s", label, ammo)
	if wStat and wStat.burn == true then
		arsenalFooterDesc.TextColor3 = Color3.fromRGB(255, 206, 112)
		arsenalFooterDesc.Text = string.format("%s  ·  🔥 หลุมไฟ %d/วิ (%.1fวิ)  ·  จำนวน: %s", desc, wStat.burnDps or 6, wStat.burnCraterDuration or 5.0, ammo)
	else
		arsenalFooterDesc.TextColor3 = Color3.fromRGB(255, 248, 228)
		arsenalFooterDesc.Text = string.format("%s  ·  จำนวน: %s", desc, ammo)
	end
	local rows = buildStatRows(wId)
	for idx = 1, 4 do
		local d = rows[idx]
		local c = statCells[idx]
		if d and c then
			c.lbl.Text = d[1]
			c.fill.Size = UDim2.fromScale(d[2], 1)
			c.fill.BackgroundColor3 = d[4]
			c.val.Text = d[3]
		end
	end
end

local function resetFooterToEquipped()
	for _, cat in UITheme.ArsenalCategories do
		for _, item in cat.Items do
			if item.Id == currentWeapon then
				updateFooter(item.Label, item.Ammo, item.Desc, item.Color, item.Id)
				return
			end
		end
	end
end

local SLOTS_PER_ROW = 5
local catAccentColors = {
	F1 = Color3.fromRGB(238, 118, 42),
	F2 = Color3.fromRGB(76, 178, 72),
	F3 = Color3.fromRGB(224, 162, 42),
	F4 = Color3.fromRGB(232, 92, 152),
	F5 = Color3.fromRGB(224, 68, 56),
	F6 = Color3.fromRGB(58, 178, 214),
}

for catIdx, cat in UITheme.ArsenalCategories do
	local row = Instance.new("Frame")
	row.Name = "Row_" .. cat.Key
	row.Size = UDim2.fromOffset(664, 62)
	row.BackgroundTransparency = 1
	row.LayoutOrder = catIdx
	row.ClipsDescendants = false
	row.Parent = gridStage

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.Padding = UDim.new(0, 8)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = row

	-- Crisp Left Category Group Badge (`F1` + Thai Group Name)
	local catColor = catAccentColors[cat.Key] or UITheme.Colors.AccentGold
	local groupCard = Instance.new("Frame")
	groupCard.Name = "Group_" .. cat.Key
	groupCard.Size = UDim2.fromOffset(102, 60)
	groupCard.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
	groupCard.BackgroundTransparency = 0.08
	groupCard.BorderSizePixel = 0
	groupCard.LayoutOrder = 0
	groupCard.Parent = row
	UITheme.addCorner(groupCard, UDim.new(0, 8))
	UITheme.addStroke(groupCard, catColor, 2.2, 0.1)

	local strip = Instance.new("Frame")
	strip.Size = UDim2.new(0, 6, 1, -12)
	strip.Position = UDim2.fromOffset(5, 6)
	strip.BackgroundColor3 = catColor
	strip.BorderSizePixel = 0
	strip.Parent = groupCard
	UITheme.addCorner(strip, UITheme.Radii.Pill)

	local keyLbl = Instance.new("TextLabel")
	keyLbl.Position = UDim2.fromOffset(15, 7)
	keyLbl.Size = UDim2.new(1, -20, 0, 22)
	keyLbl.BackgroundTransparency = 1
	keyLbl.Font = UITheme.Fonts.Display
	keyLbl.TextSize = 18
	keyLbl.TextXAlignment = Enum.TextXAlignment.Left
	keyLbl.TextColor3 = catColor:Lerp(Color3.new(1, 1, 1), 0.35)
	keyLbl.Text = cat.Key
	keyLbl.Parent = groupCard

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(15, 29)
	titleLbl.Size = UDim2.new(1, -20, 0, 22)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = UITheme.Fonts.Display
	titleLbl.TextSize = 14
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = Color3.fromRGB(250, 244, 232)
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.Text = cat.Title
	titleLbl.Parent = groupCard

	for slotIdx = 1, SLOTS_PER_ROW do
		local item = cat.Items[slotIdx]
		if item then
			local slot = Instance.new("TextButton")
			slot.Name = "Slot_" .. item.Id
			slot.Size = UDim2.fromOffset(104, 60)
			slot.BackgroundColor3 = Color3.fromRGB(245, 230, 196) -- Warm cream crate frame!
			slot.BorderSizePixel = 0
			slot.AutoButtonColor = false
			slot.ClipsDescendants = false
			slot.Text = ""
			slot.LayoutOrder = slotIdx
			slot:SetAttribute("Unlocked", item.Unlocked)
			slot:SetAttribute("ItemId", item.Id)
			slot.Parent = row
			UITheme.addCorner(slot, UDim.new(0, 7))

			local selStroke = UITheme.addStroke(slot, Color3.fromRGB(36, 28, 22), 2.4, 0)
			selStroke.Name = "SelStroke"

			local slotScale = Instance.new("UIScale")
			slotScale.Scale = 1
			slotScale.Parent = slot

			-- Recessed warm cardboard inner well (classic crate depth!)
			local innerShadow = Instance.new("Frame")
			innerShadow.Position = UDim2.fromOffset(5, 5)
			innerShadow.Size = UDim2.new(1, -10, 1, -10)
			innerShadow.BackgroundColor3 = Color3.fromRGB(132, 102, 66)
			innerShadow.BorderSizePixel = 0
			innerShadow.ZIndex = slot.ZIndex + 1
			innerShadow.Parent = slot
			UITheme.addCorner(innerShadow, UDim.new(0, 4))

			local innerWell = Instance.new("Frame")
			innerWell.Position = UDim2.fromOffset(7, 7)
			innerWell.Size = UDim2.new(1, -14, 1, -14)
			innerWell.BackgroundColor3 = Color3.fromRGB(182, 148, 102)
			innerWell.BorderSizePixel = 0
			innerWell.ZIndex = slot.ZIndex + 1
			innerWell.Parent = slot
			UITheme.addCorner(innerWell, UDim.new(0, 3))

			-- Live 3D ViewportFrame popping crisply inside the cream tile!
			local meta3D = if item.Unlocked then WeaponModels.PreviewMeta[item.Id] else nil
			if meta3D then
				local vp = Instance.new("ViewportFrame")
				vp.Name = "Preview3D"
				vp.AnchorPoint = Vector2.new(0.5, 0.5)
				vp.Position = UDim2.fromScale(0.5, 0.40)
				vp.Size = UDim2.fromOffset(102, 72)
				vp.BackgroundTransparency = 1
				vp.Ambient = Color3.fromRGB(218, 224, 236)
				vp.LightColor = Color3.fromRGB(255, 252, 240)
				vp.LightDirection = Vector3.new(-1, -1.2, -1.5)
				vp.ZIndex = slot.ZIndex + 3
				vp.Parent = slot

				local wm = Instance.new("WorldModel")
				wm.Parent = vp

				local cam = Instance.new("Camera")
				cam.FieldOfView = 38
				vp.CurrentCamera = cam
				cam.Parent = vp

				local skelOv = require(Shared:WaitForChild("LoadingSkeleton")).addTileOverlay(vp, 4)

				local function rebuildPreview()
					if not vp.Parent then return end
					for _, old in wm:GetChildren() do
						old:Destroy()
					end
					if not (ReplicatedStorage:GetAttribute("WeaponMeshesReady") and ReplicatedStorage:GetAttribute("SkinMeshesReady")) then
						return
					end
					local pModel = Instance.new("Model")
					pModel.Name = item.Id .. "_Preview"
					local pPivot = Instance.new("Part")
					pPivot.Name = "Pivot"
					pPivot.Size = Vector3.new(0.2, 0.2, 0.2)
					pPivot.Transparency = 1
					pPivot.Anchored = true
					pPivot.CanCollide = false
					pPivot.CFrame = CFrame.new(0, 0, 0)
					pPivot.Parent = pModel
					pModel.PrimaryPart = pPivot

					local skinId = player:GetAttribute("EquippedWeaponSkin")
					local skinDef = if type(skinId) == "string"
						then LobbyConfig.findById(LobbyConfig.WEAPON_SHOP_CATALOG, skinId)
						else nil
					WeaponModels.buildGeometry(pModel, pPivot, item.Id, skinDef, true)

					local rotCF = meta3D.tilt * CFrame.new(-meta3D.center)
					for _, part in pModel:GetDescendants() do
						if part:IsA("BasePart") then
							part.CFrame = rotCF * part.CFrame
						end
					end
					pModel.Parent = wm
					cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.35, meta3D.dist * 0.96), Vector3.new(0, 0, 0))
					require(Shared:WaitForChild("LoadingSkeleton")).clearTileOverlay(skelOv)
				end

				-- Register into ONE shared staggered queue; defer building 30 3D ViewportFrames until Arsenal is opened!
				local reg = shared._bsArsenalRebuilders or {}
				shared._bsArsenalRebuilders = reg
				table.insert(reg, rebuildPreview)
				if not shared._bsArsenalHooked then
					shared._bsArsenalHooked = true
					local function flushArsenalPreviews()
						if not shared._bsArsenalOpenedOnce then
							return
						end
						if not (ReplicatedStorage:GetAttribute("WeaponMeshesReady") and ReplicatedStorage:GetAttribute("SkinMeshesReady")) then
							return
						end
						if shared._bsArsenalFlushing then
							return
						end
						shared._bsArsenalFlushing = true
						local tok = (shared._bsArsenalTok or 0) + 1
						shared._bsArsenalTok = tok
						task.spawn(function()
							for i, fn in (shared._bsArsenalRebuilders or {}) do
								if shared._bsArsenalTok ~= tok then break end
								fn()
								if i % 4 == 0 then task.wait() end
							end
							shared._bsArsenalFlushing = false
						end)
					end
					shared._bsFlushArsenalPreviews = flushArsenalPreviews
					local function triggerStaggeredRebuild()
						shared._bsArsenalFlushing = false
						flushArsenalPreviews()
					end
					ReplicatedStorage:GetAttributeChangedSignal("WeaponMeshesReady"):Connect(triggerStaggeredRebuild)
					ReplicatedStorage:GetAttributeChangedSignal("SkinMeshesReady"):Connect(triggerStaggeredRebuild)
					player:GetAttributeChangedSignal("EquippedWeaponSkin"):Connect(triggerStaggeredRebuild)
				end

				slot.MouseEnter:Connect(function()
					if not GuiService.ReducedMotionEnabled then
						TweenService:Create(cam, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							CFrame = CFrame.lookAt(Vector3.new(0.7, 0.5, meta3D.dist * 0.82), Vector3.new(0, 0, 0)),
						}):Play()
					end
				end)
				slot.MouseLeave:Connect(function()
					if not GuiService.ReducedMotionEnabled then
						TweenService:Create(cam, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
							CFrame = CFrame.lookAt(Vector3.new(0, 0.35, meta3D.dist * 0.96), Vector3.new(0, 0, 0)),
						}):Play()
					end
				end)
			end

			-- Subtle crisp Thai name pill at bottom edge (readable without hovering!)
			local nameBadge = Instance.new("TextLabel")
			nameBadge.Name = "ItemName"
			nameBadge.AnchorPoint = Vector2.new(0.5, 1)
			nameBadge.Position = UDim2.new(0.5, 0, 1, -2)
			nameBadge.Size = UDim2.new(1, -8, 0, 16)
			nameBadge.BackgroundColor3 = Color3.fromRGB(24, 18, 14)
			nameBadge.BackgroundTransparency = 0.2
			nameBadge.BorderSizePixel = 0
			nameBadge.Font = UITheme.Fonts.Display
			nameBadge.TextSize = 11
			nameBadge.ZIndex = slot.ZIndex + 4
			nameBadge.TextColor3 = Color3.fromRGB(255, 250, 236)
			nameBadge.TextTruncate = Enum.TextTruncate.AtEnd
			nameBadge.Text = item.Label
			nameBadge.Parent = slot
			UITheme.addCorner(nameBadge, UDim.new(0, 4))

			-- Compact bold yellow ammo badge (`×∞`) at top-left corner so it never hides the Thai label!
			local ammoLbl = Instance.new("TextLabel")
			ammoLbl.Name = "AmmoBadge"
			ammoLbl.AnchorPoint = Vector2.new(0, 0)
			ammoLbl.Position = UDim2.fromOffset(2, -3)
			ammoLbl.Size = UDim2.fromOffset(36, 18)
			ammoLbl.BackgroundTransparency = 1
			ammoLbl.Font = UITheme.Fonts.Display
			ammoLbl.TextSize = 14
			ammoLbl.ZIndex = slot.ZIndex + 5
			ammoLbl.TextXAlignment = Enum.TextXAlignment.Left
			ammoLbl.TextColor3 = Color3.fromRGB(255, 224, 52)
			ammoLbl.TextStrokeColor3 = Color3.fromRGB(16, 12, 8)
			ammoLbl.TextStrokeTransparency = 0
			ammoLbl.Text = if item.Unlocked then ("×" .. item.Ammo) else "🔒"
			ammoLbl.Parent = slot
			local ammoTextStroke = Instance.new("UIStroke")
			ammoTextStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			ammoTextStroke.Color = Color3.fromRGB(16, 12, 8)
			ammoTextStroke.Thickness = 2.0
			ammoTextStroke.Parent = ammoLbl

			-- Special-effect vector corner badges (top-right: burn/ไฟ, dig/ขุด, move/เคลื่อนที่, ice, bolt, heal, etc.)
			local fxTags = UITheme.WeaponEffectTags[item.Id]
			if fxTags then
				EffectBadge.attachToCard(slot, fxTags, slot.ZIndex + 6)
			end

			slot.MouseEnter:Connect(function()
				updateFooter(item.Label, if item.Unlocked then item.Ammo else "เร็วๆ นี้", item.Desc, item.Color, item.Id)
				if not GuiService.ReducedMotionEnabled then
					TweenService:Create(slotScale, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.07 }):Play()
				end
				if item.Id ~= currentWeapon then
					slot.BackgroundColor3 = Color3.fromRGB(255, 236, 152)
					selStroke.Color = Color3.fromRGB(255, 214, 62)
					selStroke.Thickness = 3.0
				end
			end)
			slot.MouseLeave:Connect(function()
				resetFooterToEquipped()
				if not GuiService.ReducedMotionEnabled then
					TweenService:Create(slotScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
				end
				if item.Id ~= currentWeapon then
					slot.BackgroundColor3 = Color3.fromRGB(245, 230, 196)
					selStroke.Color = Color3.fromRGB(36, 28, 22)
					selStroke.Thickness = 2.4
				end
			end)
			slot.Activated:Connect(function()
				if item.Unlocked then
					selectWeapon(item.Id)
				else
					updateFooter(item.Label, "เร็วๆ นี้", "ยังอยู่ในคิวพัฒนา · เลือกช่องที่ปลดล็อกก่อนนะ!", UITheme.Colors.AccentGold, item.Id)
					addTrauma(0.05)
				end
			end)

			arsenalSlotButtons[item.Id] = slot
		else
			local empty = Instance.new("Frame")
			empty.Name = "Empty_" .. cat.Key .. "_" .. slotIdx
			empty.Size = UDim2.fromOffset(104, 60)
			empty.BackgroundColor3 = Color3.fromRGB(245, 230, 196)
			empty.BorderSizePixel = 0
			empty.LayoutOrder = slotIdx
			empty.Parent = row
			UITheme.addCorner(empty, UDim.new(0, 7))
			UITheme.addStroke(empty, Color3.fromRGB(36, 28, 22), 2.4, 0)
			local innerE = Instance.new("Frame")
			innerE.Position = UDim2.fromOffset(6, 6)
			innerE.Size = UDim2.new(1, -12, 1, -12)
			innerE.BackgroundColor3 = Color3.fromRGB(168, 136, 92)
			innerE.BorderSizePixel = 0
			innerE.Parent = empty
			UITheme.addCorner(innerE, UDim.new(0, 4))
		end
	end
end
resetFooterToEquipped()

local arsenalTween: Tween? = nil
setArsenalOpen = function(open: boolean)
	if arsenalOpen == open then
		return
	end
	arsenalOpen = open
	if arsenalTween then
		arsenalTween:Cancel()
		arsenalTween = nil
	end
	bottomDock.Visible = not open
	if open then
		if not shared._bsArsenalOpenedOnce then
			shared._bsArsenalOpenedOnce = true
			if shared._bsFlushArsenalPreviews then
				shared._bsFlushArsenalPreviews()
			end
		end
		isCharging = false
		chargePower = 0
		resetFooterToEquipped()
		arsenalPanel.Visible = true
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad or UserInputService.PreferredInput == Enum.PreferredInput.MicroGamepad then
			task.spawn(function()
				RunService.PreRender:Wait()
				if arsenalOpen then
					GuiService.SelectedObject = arsenalSlotButtons[currentWeapon]
				end
			end)
		end
	else
		skinDrawer.Visible = false
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(arsenalPanel) then
			GuiService.SelectedObject = nil
		end
	end

	local targetScale = math.clamp(math.min((hudRoot.AbsoluteSize.X - 24) / 704, (hudRoot.AbsoluteSize.Y - 82) / 526), 0.55, 1.0)
	if GuiService.ReducedMotionEnabled or not open then
		arsenalScale.Scale = targetScale
		arsenalPanel.Visible = open
	else
		arsenalScale.Scale = targetScale * 0.90
		local tw = TweenService:Create(arsenalScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = targetScale,
		})
		arsenalTween = tw
		tw:Play()
	end
end

arsenalToggleBtn.Activated:Connect(function()
	setArsenalOpen(not arsenalOpen)
end)
arsenalCloseBtn.Activated:Connect(function()
	setArsenalOpen(false)
end)
refreshWeaponUI()

-- Responsive composition + PreferredInput awareness (per roblox-ui skill!)
local function applyResponsiveLayout()
	local narrow = hudRoot.AbsoluteSize.X < UITheme.Breakpoints.NarrowWidth
	titleBadge.Visible = hudRoot.AbsoluteSize.X >= 1040
	windWidget.Size = if narrow then UDim2.fromOffset(204, 56) else UDim2.fromOffset(224, 58)
	weaponBar.Size = if narrow then UDim2.fromOffset(398, 48) else UDim2.fromOffset(524, 54)
	for _, wName in Config.QUICK_WEAPONS do
		local btn = weaponButtons[wName]
		if btn then
			btn.Size = if narrow then UDim2.fromOffset(92, 38) else UDim2.fromOffset(124, 44)
			btn.TextSize = if narrow then 15 else 18
		end
	end
	arsenalToggleBtn.Size = if narrow then UDim2.fromOffset(82, 38) else UDim2.fromOffset(102, 44)
	arsenalToggleBtn.TextSize = if narrow then 15 else 18
	arsenalPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	arsenalPanel.Position = UDim2.fromScale(0.5, 0.52)
	arsenalPanel.Size = UDim2.fromOffset(704, 526)
	local sx = (hudRoot.AbsoluteSize.X - 24) / 704
	local sy = (hudRoot.AbsoluteSize.Y - 82) / 526
	arsenalScale.Scale = math.clamp(math.min(sx, sy), 0.55, 1.0)
end

local function applyInputMode()
	local pref = UserInputService.PreferredInput
	local isTouch = (pref == Enum.PreferredInput.Touch)
	touchControls.Visible = isTouch
	hintBg.Visible = not isTouch
	bottomDock.Position = if isTouch then UDim2.new(0.40, 0, 1, -10) else UDim2.new(0.5, 0, 1, -10)
end

hudRoot:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyResponsiveLayout)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(applyInputMode)
applyResponsiveLayout()
applyInputMode()

-- ==========================================================
-- Purpose-matched World-Space Aiming Reticles (extracted to AimReticle.luau)
-- ==========================================================
local aimReticle = AimReticle.create(fxFolder)
local ultCinematics = UltimateCinematics.create(fxFolder, hudRoot, {
	addTrauma = addTrauma,
	addZoomPunch = function(amount: number)
		if not GuiService.ReducedMotionEnabled and shakeEnabled then
			camPan.zoomPunch = math.max(camPan.zoomPunch, amount)
		end
	end,
	popup = spawnFloatingPopup,
	isShakeEnabled = function()
		return shakeEnabled
	end,
})

-- HomingRocket pulsing cyan/gold target lock beacon
local lockBeaconAnchor = makeFXPart(fxFolder, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.PartType.Block, 1)
lockBeaconAnchor.Name = "HomingLockBeacon"
lockBeaconGui = Instance.new("BillboardGui")
lockBeaconGui.Size = UDim2.fromOffset(58, 58)
lockBeaconGui.AlwaysOnTop = true
lockBeaconGui.LightInfluence = 0
lockBeaconGui.Enabled = false
lockBeaconGui.Parent = lockBeaconAnchor
local lockRing = Instance.new("Frame")
lockRing.AnchorPoint = Vector2.new(0.5, 0.5)
lockRing.Position = UDim2.fromScale(0.5, 0.5)
lockRing.Size = UDim2.fromOffset(36, 36)
lockRing.BackgroundTransparency = 1
lockRing.Parent = lockBeaconGui
UITheme.addCorner(lockRing, UITheme.Radii.Pill)
UITheme.addStroke(lockRing, Color3.fromRGB(72, 238, 255), 3.0, 0.05)
local lockDiamond = Instance.new("Frame")
lockDiamond.AnchorPoint = Vector2.new(0.5, 0.5)
lockDiamond.Position = UDim2.fromScale(0.5, 0.5)
lockDiamond.Size = UDim2.fromOffset(18, 18)
lockDiamond.Rotation = 45
lockDiamond.BackgroundTransparency = 1
lockDiamond.Parent = lockBeaconGui
UITheme.addStroke(lockDiamond, Color3.fromRGB(255, 224, 78), 2.2, 0.1)

local chargeSegs = {}
local NUM_SEGS = 12
for i = 1, NUM_SEGS do
	local t = i / NUM_SEGS
	local width = 0.62 + t * 1.15
	local col = if t < 0.45
		then Color3.fromRGB(72, 208, 68):Lerp(Color3.fromRGB(245, 202, 42), t / 0.45)
		else Color3.fromRGB(245, 202, 42):Lerp(Color3.fromRGB(232, 46, 36), (t - 0.45) / 0.55)
	table.insert(chargeSegs, makeFXPart(fxFolder, Vector3.new(0.4, width, 0.3), col, Enum.Material.SmoothPlastic, Enum.PartType.Block, 1))
end

-- Ambient wind specks drifting across 2.5D plane
local windSpecks = {}
for _ = 1, 22 do
	local sp = makeFXPart(fxFolder, Vector3.new(1.6, 0.16, 0.16), Color3.fromRGB(255, 255, 255), Enum.Material.Neon, Enum.PartType.Block, 0.55)
	sp.Position = Vector3.new(math.random(-185, 185), math.random(-16, 52), Config.PLANE_Z + math.random(6, 12))
	table.insert(windSpecks, sp)
end

-- ==========================================================
-- Signature 3D Kill Finisher VFX (100% matched to each weapon skin's silhouette & theme!)
-- ==========================================================
local function spawnKillFinisher(pos: Vector3, finisherSkinId: string, victimName: string)
	addTrauma(Config.FEEDBACK.TIER_TRAUMA.large)
	if not GuiService.ReducedMotionEnabled and shakeEnabled then
		camPan.zoomPunch = math.max(camPan.zoomPunch, 12.0)
	end
	local base = Vector3.new(pos.X, pos.Y, Config.PLANE_Z + 1.8)
	local pCol = FinisherEffects.playWeaponFinisher(fxFolder, base, finisherSkinId, { scale = 1.0 })
	local bannerTxt = if victimName and victimName ~= "" then ("ปิดฉาก! " .. victimName) else "ตัวอย่าง Finisher!"
	spawnFloatingPopup(pos + Vector3.new(0, 12, 2.4), bannerTxt, pCol, 34)
end

-- ==========================================================
local showcaseModal = SkinShowcaseModal.create({
	parent = hudRoot,
	player = player,
	shopActionRemote = shopActionRemote,
	onOpen = function()
		-- Hide ALL background ViewportFrame panels while modal showcase is open -> 1 single smooth ViewportFrame!
		arsenalPanel.Visible = false
		skinDrawer.Visible = false
	end,
	onClose = function()
		if arsenalOpen then
			skinDrawer.Visible = true
		end
	end,
	onLiveMapPreview = function(skinId: string)
		setArsenalOpen(false)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local targetPos = if hrp then Vector3.new(hrp.Position.X + 10, hrp.Position.Y, Config.PLANE_Z) else Vector3.new(0, 12, Config.PLANE_Z)
		spawnKillFinisher(targetPos, skinId, "")
	end,
})
openSkinShowcase = function(mode: string, itemId: string?)
	showcaseModal.open(mode, itemId)
end

-- ==========================================================
-- Network FX Listeners
-- ==========================================================
explosionFXRemote.OnClientEvent:Connect(function(pos: Vector3, radius: number, _shooterId: number, damageHits: any, isWater: boolean?, expSkinId: string?, fxStyle: string?)
	spawnCartoonExplosion(pos, radius, damageHits, isWater, expSkinId, fxStyle)
end)

feedbackFXRemote.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
	if kind == "backblast" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small)
		spawnDustPuff(a, 5, Color3.fromRGB(245, 245, 248), 5.5, 2.5)
		spawnDustPuff(a - b * 5.2, 4, Color3.fromRGB(215, 215, 222), 4.5, 2.0)
		cinematic:muzzleBlast(a, b, Color3.fromRGB(255, 178, 108))
	elseif kind == "bounce" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.8)
		spawnDustPuff(a, 3, Color3.fromRGB(255, 232, 130), 3.2, 2.2)
		cinematic:spark(a, Color3.fromRGB(255, 220, 146), 0.55)
	elseif kind == "ufo_launch" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.45)
		cinematic:ufoLaunch(a, b)
	elseif kind == "ufo_drop" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.7)
		cinematic:impactBurst(a + Vector3.new(0, 1.0, 0), Color3.fromRGB(124, 240, 255), Vector3.new(0, 1, 0), 1.15, 22)
		spawnFloatingPopup(a + Vector3.new(0, 5.0, 2), "แก๊งเอเลี่ยน!", Color3.fromRGB(146, 248, 160), 26)
	elseif kind == "alien_land" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.5)
		cinematic:impactBurst(a + Vector3.new(0, 0.9, 0), Color3.fromRGB(150, 255, 120), Vector3.new(0, 1, 0), 0.7, 11)
	elseif kind == "alien_punch" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small)
		local punchDir = if typeof(c) == "Vector3" then c else Vector3.new(0, 1, 0)
		cinematic:impactBurst(a, Color3.fromRGB(150, 255, 120), punchDir, 0.95, 14)
		if typeof(b) == "number" then
			spawnFloatingPopup(a, string.format("-%d", b), Color3.fromRGB(170, 255, 140), 26)
		end
	elseif kind == "alien_poof" and typeof(a) == "Vector3" then
		cinematic:spark(a + Vector3.new(0, 0.6, 0), Color3.fromRGB(140, 255, 150), 0.7)
	elseif kind == "splash" and typeof(a) == "Vector3" then
		spawnWaterSplash(a)
	elseif kind == "bat_swing" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small)
		-- Trigger arm whip pose on the nearest character swinging the bat
		local nearestUserId = 0
		local bestDist = 18
		for _, p in Players:GetPlayers() do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp then
				local d = (hrp.Position - a).Magnitude
				if d < bestDist then
					bestDist = d
					nearestUserId = p.UserId
				end
			end
		end
		if nearestUserId ~= 0 and (batSwingTimers[nearestUserId] or 0) <= os.clock() then
			batSwingTimers[nearestUserId] = os.clock() + BAT_SWING_DURATION
		end
		-- Curved swoosh arc fires right on the crack/impact frame (~0.17s after wind-up)!
		local swingCenter = a
		local swingDir = b
		local signX = if swingDir.X >= 0 then 1 else -1
		task.delay(0.17, function()
			addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.85)
			cinematic:swingTrail(swingCenter, swingDir, Color3.fromRGB(255, 224, 142), 1.0)
			local baseAng = math.atan2(swingDir.Y, swingDir.X)
			for i = 1, 5 do
				local frac = (i - 1) / 4
				local arcOff = signX * math.rad(48 - frac * 96)
				local segLen = 3.2 - math.abs(frac - 0.5) * 1.4
				local swoosh = makeFXPart(fxFolder, Vector3.new(segLen, 1.35 - frac * 0.45, 0.25), Color3.fromRGB(255, 246, 178), Enum.Material.Neon, Enum.PartType.Block, 0.12 + frac * 0.12)
				local r = 4.2
				local pOff = Vector3.new(math.cos(baseAng + arcOff) * r, math.sin(baseAng + arcOff) * r, 2.1)
				swoosh.CFrame = CFrame.new(swingCenter - swingDir * 2.2 + pOff) * CFrame.Angles(0, 0, baseAng + arcOff + math.pi * 0.5)
				TweenService:Create(swoosh, TweenInfo.new(0.18 + frac * 0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = Vector3.new(segLen * 1.25, 0.18, 0.1),
					Transparency = 1,
				}):Play()
				task.delay(0.26, function()
					swoosh:Destroy()
				end)
			end
		end)
	elseif kind == "bat_hit" and typeof(a) == "Vector3" and type(b) == "table" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.large * 0.85)
		cinematic:impactBurst(a, Color3.fromRGB(255, 214, 130), Vector3.new(0, 1, 0), 1.0)
		for _, hit in b do
			if hit and hit.pos then
				spawnFloatingPopup(hit.pos, hit.label or "โฮมรัน!", UITheme.Colors.AccentGold, 30)
				spawnFloatingPopup(hit.pos + Vector3.new(0, 2.2, 0), string.format("-%d", hit.amount or 0), Color3.fromRGB(255, 82, 68), 24)
			end
		end
	elseif kind == "grapple_attach" and type(a) == "number" and typeof(b) == "Vector3" then
		local old = grappleHooks[a]
		if old then
			old.rope:Destroy()
			old.claw:Destroy()
		end
		local rope = makeFXPart(fxFolder, Vector3.new(0.24, 0.24, 1), Color3.fromRGB(238, 206, 128), Enum.Material.SmoothPlastic, Enum.PartType.Block, 0.05)
		local claw = makeFXPart(fxFolder, Vector3.new(0.95, 0.95, 0.95), Color3.fromRGB(84, 214, 186), Enum.Material.Metal, Enum.PartType.Ball, 0)
		claw.Position = b + Vector3.new(0, 0, 0.9)
		local targetP = Players:GetPlayerByUserId(a)
		local tHrp = targetP and targetP.Character and targetP.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local initLen = if tHrp then math.clamp((tHrp.Position - b).Magnitude, Config.GRAPPLE.MIN_LENGTH, Config.GRAPPLE.MAX_LENGTH) else 24
		grappleHooks[a] = { pos = b, length = initLen, rope = rope, claw = claw }
		spawnDustPuff(b, 4, Color3.fromRGB(165, 255, 232), 3.6, 1.4)
		cinematic:spark(b, Color3.fromRGB(148, 255, 230), 0.7)
		if a == player.UserId then
			leapActive = false
			addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.7)
		end
	elseif kind == "grapple_release" and type(a) == "number" then
		local old = grappleHooks[a]
		if old then
			old.rope:Destroy()
			old.claw:Destroy()
			grappleHooks[a] = nil
		end
	elseif kind == "grapple_miss" and typeof(a) == "Vector3" then
		spawnFloatingPopup(a, "ไม่ถึงหิน!", Color3.fromRGB(255, 168, 92), 24)
	elseif kind == "jet_state" and type(a) == "number" then
		jetActivePlayers[a] = if b == true then true else nil
		if b == true then
			local jp = Players:GetPlayerByUserId(a)
			local jHrp = jp and jp.Character and jp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if jHrp then
				cinematic:spark(jHrp.Position + Vector3.new(0, -0.4, 0), Color3.fromRGB(255, 170, 80), 0.85)
			end
		end
	elseif kind == "warp_blocked" and typeof(a) == "Vector3" then
		localWarpNotice = "จุดนี้ติดพื้น!"
		localWarpNoticeUntil = os.clock() + 1.0
		spawnFloatingPopup(a + Vector3.new(0, 3, 2), "ติดพื้น!", Color3.fromRGB(255, 92, 82), 26)
	elseif kind == "warp_fx" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.medium * 0.75)
		for _, wp in { a, b } do
			local ring = makeFXPart(fxFolder, Vector3.new(0.45, 2, 2), Color3.fromRGB(182, 128, 255), Enum.Material.Neon, Enum.PartType.Cylinder, 0.08)
			ring.CFrame = CFrame.new(wp + Vector3.new(0, 0, 1.8)) * CFrame.Angles(0, math.rad(90), 0)
			TweenService:Create(ring, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.18, 13, 13),
				Transparency = 1,
			}):Play()
			task.delay(0.46, function()
				ring:Destroy()
			end)
			spawnDustPuff(wp, 6, Color3.fromRGB(202, 162, 255), 5.2, 2.2)
			cinematic:warpBurst(wp, Color3.fromRGB(182, 128, 255))
		end
	elseif kind == "chicken_launch" then
		activeRemoteKind = "chicken"
		localWarpNotice = "บังคับไก่ด้วยเมาส์ · คลิกซ้ำเพื่อระเบิด!"
		localWarpNoticeUntil = os.clock() + 4.5
	elseif kind == "chicken_done" then
		if activeRemoteKind == "chicken" then activeRemoteKind = nil end
		localWarpNoticeUntil = 0
		if chargeLabel.Text == localWarpNotice then
			chargeLabel.Text = ""
		end
	elseif kind == "duck_launch" then
		activeRemoteKind = "duck"
		localWarpNotice = "เป็ดกำลังเดิน! คลิกซ้ำเพื่อจุดชนวนเอง"
		localWarpNoticeUntil = os.clock() + 5.0
	elseif kind == "duck_done" then
		if activeRemoteKind == "duck" then activeRemoteKind = nil end
		localWarpNoticeUntil = 0
		if chargeLabel.Text == localWarpNotice then
			chargeLabel.Text = ""
		end
	elseif kind == "rocket_fist_fx" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.medium * 0.7)
		fistSwingTimers[player.UserId] = os.clock() + 0.28
		spawnDustPuff(a, 6, Color3.fromRGB(255, 168, 52), 5.0, 2.2)
		cinematic:impactBurst(a, Color3.fromRGB(255, 188, 72), b, 1.15)
		-- Client owns local HumanoidRootPart, so apply crisp self-hop right here on contact!
		local myHrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if myHrp and (myHrp.Position - a).Magnitude < 12 then
			local v = myHrp.AssemblyLinearVelocity
			myHrp.AssemblyLinearVelocity = Vector3.new(v.X + b.X * 14, math.max(v.Y, Config.ROCKET_FIST.SELF_HOP_VY), 0)
		end
		local ring = makeFXPart(fxFolder, Vector3.new(0.4, 2.2, 2.2), Color3.fromRGB(255, 198, 52), Enum.Material.Neon, Enum.PartType.Cylinder, 0.08)
		ring.CFrame = CFrame.new(a + Vector3.new(0, 0, 1.5)) * CFrame.Angles(0, 0, math.atan2(b.Y, b.X))
		TweenService:Create(ring, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.18, 9.5, 9.5),
			Transparency = 1,
		}):Play()
		task.delay(0.28, function() ring:Destroy() end)
	elseif kind == "shovel_dig" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.9)
		shovelDigTimers[player.UserId] = os.clock() + 0.26
		spawnDustPuff(a, 6, Color3.fromRGB(168, 132, 88), 4.6, 2.0)
		cinematic:impactBurst(a, Color3.fromRGB(214, 176, 122), Vector3.new(0, 1, 0), 0.65)
	elseif kind == "ult_airdrop" and typeof(a) == "Vector3" then
		ultCinematics.playAirDrop(a, if typeof(b) == "Instance" and b:IsA("Model") then b else nil)
	elseif kind == "ult_thunder_charge" and typeof(a) == "Vector3" then
		ultCinematics.playThunderCharge(a, if typeof(b) == "number" then b else 0.95)
	elseif kind == "ult_thunder_impact" and typeof(a) == "Vector3" then
		ultCinematics.playThunderImpact(a)
	elseif kind == "ult_icestorm" and typeof(a) == "number" then
		ultCinematics.playIceStorm(a, if typeof(b) == "number" then b else Config.ICE_STORM.SPREAD_X)
	elseif kind == "ult_meteor" and typeof(a) == "number" then
		ultCinematics.playMeteorRain(a, if typeof(b) == "number" then b else Config.METEOR_RAIN.SPREAD_X)
	elseif kind == "ult_firerain" and typeof(a) == "number" then
		ultCinematics.playFireRain(a, if typeof(b) == "number" then b else Config.FIRE_RAIN.SPREAD_X)
	elseif kind == "airdrop_call" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small)
		spawnFloatingPopup(a + Vector3.new(0, 8, 2), "ฝนระเบิดมาแล้ว!", Color3.fromRGB(255, 108, 92), 28)
		local beam = makeFXPart(fxFolder, Vector3.new(1.2, 86, 0.4), Color3.fromRGB(255, 72, 62), Enum.Material.Neon, Enum.PartType.Block, 0.55)
		beam.Position = Vector3.new(a.X, 34, Config.PLANE_Z + 1.5)
		TweenService:Create(beam, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.1, 86, 0.1),
			Transparency = 1,
		}):Play()
		task.delay(1.45, function() beam:Destroy() end)
	elseif kind == "mine_placed" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.5)
		cinematic:spark(a, Color3.fromRGB(255, 198, 92), 0.6)
		spawnFloatingPopup(a + Vector3.new(0, 3.0, 2), "วางกับดักแล้ว!", Color3.fromRGB(255, 188, 72), 22)
		spawnDustPuff(a, 4, Color3.fromRGB(224, 214, 186), 3.4, 1.4)
	elseif kind == "fire_tick" and typeof(a) == "Vector3" then
		local dmgVal = if typeof(b) == "number" then b else 5
		local src = if typeof(c) == "string" then c else "burn"
		spawnFloatingPopup(a, string.format("🔥 -%d", dmgVal), if src == "crater" then Color3.fromRGB(255, 108, 28) else Color3.fromRGB(255, 168, 42), if src == "crater" then 22 else 19)
	elseif kind == "skip_turn" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.35)
		cinematic:spark(a, Color3.fromRGB(190, 214, 255), 0.65)
		spawnFloatingPopup(a, "ข้ามตา! (Phase 3)", Color3.fromRGB(198, 214, 238), 26)
	elseif kind == "launcher_recoil" and typeof(a) == "Vector3" then
		for _, p in Players:GetPlayers() do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and (hrp.Position - a).Magnitude < 10 then
				recoilTimers[p.UserId] = os.clock() + 0.30
			end
		end
	elseif kind == "remote_raise" and typeof(a) == "Vector3" then
		cinematic:spark(a + Vector3.new(0, 3.2, 0), Color3.fromRGB(255, 226, 170), 0.5)
		for _, p in Players:GetPlayers() do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and (hrp.Position - a).Magnitude < 10 then
				remoteRaiseTimers[p.UserId] = os.clock() + 0.48
			end
		end
	elseif kind == "thunder_fx" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.large * 0.9)
		local bolt = makeFXPart(fxFolder, Vector3.new(2.2, 110, 0.8), Color3.fromRGB(255, 248, 128), Enum.Material.Neon, Enum.PartType.Block, 0.05)
		bolt.Position = Vector3.new(a.X, a.Y + 54, Config.PLANE_Z + 1.8)
		TweenService:Create(bolt, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.2, 110, 0.2),
			Transparency = 1,
		}):Play()
		task.delay(0.32, function() bolt:Destroy() end)
		spawnFloatingPopup(a + Vector3.new(0, 6, 2), "เปรี้ยง!", Color3.fromRGB(255, 240, 88), 32)
	elseif kind == "wind_gust" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.medium * 0.65)
		local shooterId = if typeof(c) == "number" then c else player.UserId
		fanGustTimers[shooterId] = os.clock() + 0.36
		cinematic:windGust(a, b, 1.0, Color3.fromRGB(170, 240, 255))
		for i = 1, 5 do
			local streak = makeFXPart(fxFolder, Vector3.new(6.5, 0.45, 0.25), Color3.fromRGB(198, 248, 255), Enum.Material.Neon, Enum.PartType.Block, 0.18)
			streak.CFrame = CFrame.new(a + Vector3.new(0, (i - 3) * 1.4, 1.5)) * CFrame.Angles(0, 0, math.atan2(b.Y, b.X))
			TweenService:Create(streak, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = streak.CFrame + b * 14,
				Transparency = 1,
			}):Play()
			task.delay(0.28, function() streak:Destroy() end)
		end
	elseif kind == "wind_hit" and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.6)
		cinematic:impactBurst(a, Color3.fromRGB(150, 235, 255), b, 0.7, 12)
	elseif kind == "hammer_fx" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.large * 0.7)
		cinematic:impactBurst(a, Color3.fromRGB(238, 190, 110), Vector3.new(0, 1, 0), 1.4, 22)
		for _, p in Players:GetPlayers() do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and (hrp.Position - a).Magnitude < 16 then
				hammerTimers[p.UserId] = os.clock() + 0.40
			end
		end
		spawnDustPuff(a, 8, Color3.fromRGB(235, 198, 128), 6.2, 2.5)
	elseif kind == "magnet_pull" and typeof(a) == "Vector3" then
		cinematic:impactBurst(a, Color3.fromRGB(202, 104, 255), Vector3.new(0, 0, 0), 1.0)
		local ring = makeFXPart(fxFolder, Vector3.new(0.3, 18, 18), Color3.fromRGB(198, 92, 255), Enum.Material.Neon, Enum.PartType.Cylinder, 0.42)
		ring.CFrame = CFrame.new(a + Vector3.new(0, 0, 1.5)) * CFrame.Angles(0, math.rad(90), 0)
		TweenService:Create(ring, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = Vector3.new(0.2, 2.0, 2.0),
			Transparency = 1,
		}):Play()
		task.delay(0.4, function() ring:Destroy() end)
	elseif kind == "heal_fx" and typeof(a) == "Vector3" then
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.4)
		cinematic:healBurst(a)
		spawnDustPuff(a, 7, Color3.fromRGB(88, 242, 152), 4.8, 2.0)
		spawnFloatingPopup(a + Vector3.new(0, 1.6, 2), string.format("+%d HP!", typeof(b) == "number" and b or 30), Color3.fromRGB(92, 248, 152), 28)
	elseif kind == "finisher" and typeof(a) == "Vector3" then
		spawnKillFinisher(a, if typeof(b) == "string" then b else "w_classic", if typeof(c) == "string" then c else "")
	end
end)

rocketStateRemote.OnClientEvent:Connect(function(state: string, projId: number, pos: Vector3, model: Model?)
	if state == "launch" and model then
		trackedProjId = projId
		trackedProjectile = model
		holdPos = nil
	elseif state == "explode" and projId == trackedProjId then
		trackedProjectile = nil
		holdPos = pos
		holdUntil = os.clock() + Config.CAMERA_ROCKET_HOLD
	end
end)

-- ==========================================================
-- Input: Charge Jump (Space), Fire (LMB/Touch), Weapon Keys (1/2/3), Zoom
-- ==========================================================
local function beginJumpCharge()
	if isJumpCharging then
		return
	end
	if os.clock() - lastJumpTime < Config.JUMP_CHARGE.COOLDOWN then
		return
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 or humanoid.FloorMaterial == Enum.Material.Air then
		return
	end
	isJumpCharging = true
	jumpCharge = Config.JUMP_CHARGE.MIN_POWER
	humanoid.WalkSpeed = 0
	local v = hrp.AssemblyLinearVelocity
	hrp.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
end

local function releaseJumpCharge()
	if not isJumpCharging then
		return
	end
	isJumpCharging = false
	local power = math.clamp(jumpCharge, Config.JUMP_CHARGE.MIN_POWER, 1)
	jumpCharge = 0
	lastJumpTime = os.clock()

	if not isCharging then
		barBg.Visible = false
		barFill.Size = UDim2.fromScale(0, 1)
		chargeLabel.Text = ""
	end

	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 then
		return
	end
	if isKnockbackGrace(hrp) then
		-- Knocked while charging: do not launch and do not overwrite the push velocity.
		humanoid.WalkSpeed = Config.MOVEMENT.BASE_WALK_SPEED
		if not isCharging then
			barBg.Visible = false
			barFill.Size = UDim2.fromScale(0, 1)
			chargeLabel.Text = ""
		end
		return
	end

	local cfg = Config.JUMP_CHARGE
	local vx = facingDir * (cfg.MIN_VX + (cfg.MAX_VX - cfg.MIN_VX) * power)
	local vy = cfg.MIN_VY + (cfg.MAX_VY - cfg.MIN_VY) * power

	spawnDustPuff(Vector3.new(hrp.Position.X, hrp.Position.Y - 1.5, Config.PLANE_Z), 5, Color3.fromRGB(224, 214, 186), 4.5, 1.5)
	addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.6)

	-- Strict 2.5D facing angle (front -Z snapped to +X right or -X left, zero 3D spin!)
	local yaw = if facingDir >= 0 then -math.pi * 0.5 else math.pi * 0.5
	hrp.CFrame = CFrame.new(hrp.Position.X, hrp.Position.Y, Config.PLANE_Z) * CFrame.Angles(0, yaw, 0)
	humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	hrp.AssemblyLinearVelocity = Vector3.new(vx, vy, 0)
	leapActive = true
	leapVx = vx
	leapStartTime = os.clock()
	leapLastY = vy
end

-- Exact CSG geometry check for local WarpPad preview (works cleanly inside circular craters!)
local function isLocalWarpSpotClear(worldPos: Vector3): boolean
	if math.abs(worldPos.X) > Config.WARPPAD.MAX_X or worldPos.Y <= Config.WATER_TOP_Y + 3 or worldPos.Y > Config.WARPPAD.MAX_Y then
		return false
	end
	local island = workspace:FindFirstChild("BoomIsland")
	if not island then
		return true
	end
	local probe = Instance.new("Part")
	probe.Size = Vector3.new(2.6, 3.6, 5.0)
	probe.CFrame = CFrame.new(worldPos.X, worldPos.Y, Config.PLANE_Z)
	probe.Anchored = true
	probe.CanCollide = false
	probe.CanQuery = false
	probe.Transparency = 1
	probe.Parent = fxFolder

	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { island }
	op.MaxParts = 4
	local ok, hits = pcall(function()
		return workspace:GetPartsInPart(probe, op)
	end)
	probe:Destroy()
	return ok and #hits == 0
end

RunService.PreSimulation:Connect(function(dt)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not hrp or humanoid.Health <= 0 then
		leapActive = false
		setLocalJetActive(false)
		return
	end
	local knockGrace = isKnockbackGrace(hrp)
	if knockGrace then
		leapActive = false
	end

	-- 1) Grapple pendulum rope constraint (single movement owner while hooked!)
	local myHook = grappleHooks[player.UserId]
	if myHook then
		leapActive = false
		if knockGrace then
			return
		end
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		local reelIn = UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
		local reelOut = UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
		if reelIn then
			myHook.length = math.max(Config.GRAPPLE.MIN_LENGTH, myHook.length - Config.GRAPPLE.REEL_SPEED * dt)
		elseif reelOut then
			myHook.length = math.min(Config.GRAPPLE.MAX_LENGTH, myHook.length + Config.GRAPPLE.REEL_SPEED * dt)
		end

		local pos = Vector3.new(hrp.Position.X, hrp.Position.Y, Config.PLANE_Z)
		local delta = pos - myHook.pos
		local dist = delta.Magnitude
		local vel = hrp.AssemblyLinearVelocity
		if dist > 0.01 then
			local radial = delta / dist
			local tangent = Vector3.new(radial.Y, -radial.X, 0) -- perpendicular swing axis
			local moveInput = 0
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveInput += 1 end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveInput -= 1 end
			if moveInput ~= 0 then
				local swingSign = if tangent.X >= 0 then 1 else -1
				vel += tangent * (moveInput * swingSign * Config.GRAPPLE.SWING_ACCEL * dt)
			end
			if dist >= myHook.length then
				local outSpeed = vel:Dot(radial)
				if outSpeed > 0 then
					vel -= radial * outSpeed
				end
				if dist > myHook.length + 0.15 then
					local clampedPos = myHook.pos + radial * myHook.length
					hrp.CFrame = CFrame.new(clampedPos.X, clampedPos.Y, Config.PLANE_Z) * hrp.CFrame.Rotation
				end
			end
		end
		hrp.AssemblyLinearVelocity = Vector3.new(vel.X, vel.Y, 0)
		return
	end

	-- 2) JetBooster flight control & fuel drain/refill
	if jetActive then
		if currentWeapon ~= "JetBooster" or jetFuel <= 0 then
			setLocalJetActive(false)
			if jetFuel <= 0 then
				localWarpNotice = "เชื้อเพลิงหมด!"
				localWarpNoticeUntil = os.clock() + 1.0
			end
		else
			leapActive = false
			jetFuel = math.max(0, jetFuel - dt)
			local moveX = 0
			if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveX += 1 end
			if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveX -= 1 end
			local vy = if hrp.Position.Y < Config.JETBOOSTER.MAX_HEIGHT then Config.JETBOOSTER.THRUST_VY else 0
			if not knockGrace then
				humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
				hrp.AssemblyLinearVelocity = Vector3.new(moveX * Config.JETBOOSTER.THRUST_VX, vy, 0)
			end
			return
		end
	elseif humanoid.FloorMaterial ~= Enum.Material.Air and jetFuel < Config.JETBOOSTER.MAX_FUEL then
		jetFuel = math.min(Config.JETBOOSTER.MAX_FUEL, jetFuel + Config.JETBOOSTER.REFILL_RATE * dt)
	end

	-- 3) Compact forward leap velocity lock
	if not leapActive then
		return
	end

	local elapsed = os.clock() - leapStartTime
	local vel = hrp.AssemblyLinearVelocity
	if elapsed > 0.16 and humanoid.FloorMaterial ~= Enum.Material.Air then
		leapActive = false
		spawnDustPuff(Vector3.new(hrp.Position.X, hrp.Position.Y - 1.5, Config.PLANE_Z), 6, Color3.fromRGB(205, 190, 155), 5.0, 1.6)
		addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.75)
		return
	end
	if elapsed > 0.08 and (vel.Y > leapLastY + 14 or (math.abs(vel.X - leapVx) > 28 and math.abs(vel.X) > 2)) then
		leapActive = false
		return
	end
	if workspace:Raycast(hrp.Position, Vector3.new(facingDir * 2.2, 0, 0), terrainRayParams) then
		leapActive = false
		return
	end
	hrp.AssemblyLinearVelocity = Vector3.new(leapVx, vel.Y, 0)
	leapLastY = vel.Y
end)

ContextActionService:BindAction("BoomChargeJump", function(_name, inputState)
	if not isInMatch() then
		return Enum.ContextActionResult.Pass
	end
	if grappleHooks[player.UserId] then
		if inputState == Enum.UserInputState.Begin then
			releaseLocalGrapple(true)
		end
		return Enum.ContextActionResult.Sink
	end
	if currentWeapon == "JetBooster" then
		if inputState == Enum.UserInputState.Begin and jetFuel > 0.05 then
			setLocalJetActive(true)
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			setLocalJetActive(false)
		end
		return Enum.ContextActionResult.Sink
	end
	if inputState == Enum.UserInputState.Begin then
		beginJumpCharge()
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		releaseJumpCharge()
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.Space)

local function findMagneticTarget(rawPos: Vector3): Vector2
	local bestPos = Vector2.new(rawPos.X, rawPos.Y)
	local bestDist = 6.5
	local botsFolder = workspace:FindFirstChild("BoomBots")
	if botsFolder then
		for _, bot in botsFolder:GetChildren() do
			local bHrp = bot:FindFirstChild("HumanoidRootPart") :: BasePart?
			local bHum = bot:FindFirstChildOfClass("Humanoid")
			if bHrp and bHum and bHum.Health > 0 then
				local d = Vector2.new(bHrp.Position.X - rawPos.X, bHrp.Position.Y - rawPos.Y).Magnitude
				if d < bestDist then
					bestDist = d
					bestPos = Vector2.new(bHrp.Position.X, bHrp.Position.Y)
				end
			end
		end
	end
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("GameState") == "Match" then
			local pHrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local pHum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if pHrp and pHum and pHum.Health > 0 then
				local d = Vector2.new(pHrp.Position.X - rawPos.X, pHrp.Position.Y - rawPos.Y).Magnitude
				if d < bestDist then
					bestDist = d
					bestPos = Vector2.new(pHrp.Position.X, pHrp.Position.Y)
				end
			end
		end
	end
	return bestPos
end

local function beginFireCharge()
	if not isInMatch() then
		return
	end
	-- Remote trigger / early detonate for active TurboChicken or RubberDuck!
	if activeRemoteKind then
		utilityRemote:FireServer("detonate_active")
		return
	end
	if currentWeapon == "HomingRocket" then
		if not homingLockedPos then
			homingLockedPos = findMagneticTarget(mouseWorldPos)
			localWarpNotice = "ล็อกเป้าแล้ว! กดคลิกค้างเพื่อยิง"
			localWarpNoticeUntil = os.clock() + 1.4
			addTrauma(Config.FEEDBACK.TIER_TRAUMA.small * 0.45)
			return
		end
		isCharging = true
		chargePower = Config.HOMING_ROCKET.MIN_POWER
		return
	end
	if currentWeapon == "Grapple" then
		if grappleHooks[player.UserId] then
			releaseLocalGrapple(false)
		else
			utilityRemote:FireServer("grapple_fire", aimDir)
		end
		return
	elseif currentWeapon == "JetBooster" then
		if jetFuel > 0.05 then
			setLocalJetActive(true)
		end
		return
	elseif currentWeapon == "WarpPad" then
		utilityRemote:FireServer("warp", Vector2.new(mouseWorldPos.X, mouseWorldPos.Y))
		return
	elseif Config.WEAPON_AIM_MODE[currentWeapon] == "sky" then
		fireRemote:FireServer(aimDir, 1, Vector2.new(mouseWorldPos.X, mouseWorldPos.Y))
		return
	elseif currentWeapon == "LandMine" or currentWeapon == "SkipTurn" or currentWeapon == "TurboChicken" or currentWeapon == "RocketFist" or currentWeapon == "Shovel" or currentWeapon == "HammerSlam" or currentWeapon == "WindFan" or currentWeapon == "MedCrate" then
		if currentWeapon == "RocketFist" then
			fistSwingTimers[player.UserId] = os.clock() + 0.28
		elseif currentWeapon == "Shovel" then
			shovelDigTimers[player.UserId] = os.clock() + 0.26
		elseif currentWeapon == "HammerSlam" then
			hammerTimers[player.UserId] = os.clock() + 0.40
		elseif currentWeapon == "WindFan" then
			fanGustTimers[player.UserId] = os.clock() + 0.36
		elseif currentWeapon == "SkipTurn" or currentWeapon == "MedCrate" then
			remoteRaiseTimers[player.UserId] = os.clock() + 0.48
		end
		fireRemote:FireServer(aimDir, 1)
		return
	elseif currentWeapon == "Bat" then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
			local m = UserInputService:GetMouseLocation()
			local ray = camera:ViewportPointToRay(m.X, m.Y)
			if math.abs(ray.Direction.Z) > 0.0001 then
				local t = (Config.PLANE_Z - ray.Origin.Z) / ray.Direction.Z
				local wp = ray.Origin + ray.Direction * t
				local d = Vector2.new(wp.X - hrp.Position.X, wp.Y - (hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y))
				if d.Magnitude > 0.5 then
					aimDir = d.Unit
				end
			end
		end
		if math.abs(aimDir.X) > 0.05 then
			facingDir = if aimDir.X >= 0 then 1 else -1
		end
		-- Instant zero-latency wind-up start on click!
		if (batSwingTimers[player.UserId] or 0) <= os.clock() then
			batSwingTimers[player.UserId] = os.clock() + BAT_SWING_DURATION
		end
		fireRemote:FireServer(aimDir, 1)
		return
	end
	isCharging = true
	chargePower = if currentWeapon == "Grenade" then Config.GRENADE.MIN_POWER
		elseif currentWeapon == "ClusterBomb" then Config.CLUSTER_BOMB.MIN_POWER
		elseif currentWeapon == "RubberBomb" then Config.RUBBER_BOMB.MIN_POWER
		elseif currentWeapon == "StickyBomb" then Config.STICKY_BOMB.MIN_POWER
		elseif currentWeapon == "MagnetBomb" then Config.MAGNET_BOMB.MIN_POWER
		elseif currentWeapon == "PartyBalloon" then Config.PARTY_BALLOON.MIN_POWER
		elseif currentWeapon == "BouncyPig" then Config.BOUNCY_PIG.MIN_POWER
		elseif currentWeapon == "SkyShell" then Config.SKYSHELL.MIN_POWER
		elseif currentWeapon == "TwinRocket" then Config.TWIN_ROCKET.MIN_POWER
		elseif currentWeapon == "DrillShell" then Config.DRILL_SHELL.MIN_POWER
		elseif currentWeapon == "RubberDuck" then Config.RUBBER_DUCK.MIN_POWER
		else Config.BAZOOKA.MIN_POWER
end

local function releaseShot()
	if currentWeapon == "JetBooster" then
		setLocalJetActive(false)
		return
	end
	if not isCharging then
		return
	end
	isCharging = false
	local minP = if currentWeapon == "Grenade" then Config.GRENADE.MIN_POWER
		elseif currentWeapon == "ClusterBomb" then Config.CLUSTER_BOMB.MIN_POWER
		elseif currentWeapon == "RubberBomb" then Config.RUBBER_BOMB.MIN_POWER
		elseif currentWeapon == "StickyBomb" then Config.STICKY_BOMB.MIN_POWER
		elseif currentWeapon == "MagnetBomb" then Config.MAGNET_BOMB.MIN_POWER
		elseif currentWeapon == "PartyBalloon" then Config.PARTY_BALLOON.MIN_POWER
		elseif currentWeapon == "BouncyPig" then Config.BOUNCY_PIG.MIN_POWER
		elseif currentWeapon == "SkyShell" then Config.SKYSHELL.MIN_POWER
		elseif currentWeapon == "TwinRocket" then Config.TWIN_ROCKET.MIN_POWER
		elseif currentWeapon == "DrillShell" then Config.DRILL_SHELL.MIN_POWER
		elseif currentWeapon == "RubberDuck" then Config.RUBBER_DUCK.MIN_POWER
		elseif currentWeapon == "HomingRocket" then Config.HOMING_ROCKET.MIN_POWER
		else Config.BAZOOKA.MIN_POWER
	fireRemote:FireServer(aimDir, math.max(minP, chargePower), if currentWeapon == "HomingRocket" then homingLockedPos else nil)
	if Config.WEAPON_AIM_MODE[currentWeapon] == "throw" then
		grenadeThrowTimers[player.UserId] = os.clock() + 0.28
	elseif currentWeapon == "HomingRocket" then
		homingLockedPos = nil
		if lockBeaconGui then
			lockBeaconGui.Enabled = false
		end
	end
	chargePower = 0
	if not isJumpCharging then
		barBg.Visible = false
		barFill.Size = UDim2.fromScale(0, 1)
		chargeLabel.Text = ""
	end
end

local cancelMsgSeq = 0

local function cancelActiveCharge(): boolean
	local didCancel = false
	if grappleHooks[player.UserId] then
		releaseLocalGrapple(false)
		didCancel = true
	end
	if jetActive then
		setLocalJetActive(false)
		didCancel = true
	end
	if homingLockedPos then
		homingLockedPos = nil
		if lockBeaconGui then
			lockBeaconGui.Enabled = false
		end
		didCancel = true
	end
	if not isCharging and not isJumpCharging and not didCancel then
		return false
	end
	isCharging = false
	chargePower = 0
	isJumpCharging = false
	jumpCharge = 0

	for _, seg in chargeSegs do
		seg.Transparency = 1
	end
	barBg.Visible = false
	barFill.Size = UDim2.fromScale(0, 1)

	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = Config.MOVEMENT.BASE_WALK_SPEED
	end

	cancelMsgSeq += 1
	local mySeq = cancelMsgSeq
	chargeLabel.TextColor3 = UITheme.Colors.AccentGold
	chargeLabel.Text = "ยกเลิก!"
	task.delay(0.55, function()
		if cancelMsgSeq == mySeq and not isCharging and not isJumpCharging then
			chargeLabel.Text = ""
			chargeLabel.TextColor3 = UITheme.Colors.TextPrimary
		end
	end)
	return true
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not isInMatch() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		-- Priority 1: Right-click cancels active shot/jump charge or releases Grapple
		if cancelActiveCharge() then
			return
		end
		-- Priority 2: Hold right-click & drag to pan camera across the map (tap right-click to recenter!)
		if not gameProcessed and not arsenalOpen then
			local mPos = UserInputService:GetMouseLocation()
			camPan.dragging = true
			camPan.moved = false
			camPan.startMouse = mPos
			camPan.lastMouse = mPos
		end
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape then
		if cancelActiveCharge() then
			return
		end
		if arsenalOpen then
			setArsenalOpen(false)
		end
		return
	end
	if input.KeyCode == Enum.KeyCode.Tab or input.KeyCode == Enum.KeyCode.B then
		setArsenalOpen(not arsenalOpen)
		return
	end
	if gameProcessed or arsenalOpen then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		chargeLabel.TextColor3 = UITheme.Colors.TextPrimary
		beginFireCharge()
	elseif input.KeyCode == Enum.KeyCode.One then
		selectWeapon("Bazooka")
	elseif input.KeyCode == Enum.KeyCode.Two then
		selectWeapon("Grenade")
	elseif input.KeyCode == Enum.KeyCode.Three then
		selectWeapon("Bat")
	elseif input.KeyCode == Enum.KeyCode.Four then
		selectWeapon("Grapple")
	elseif input.KeyCode == Enum.KeyCode.Five then
		selectWeapon("JetBooster")
	elseif input.KeyCode == Enum.KeyCode.Six then
		selectWeapon("WarpPad")
	elseif input.KeyCode == Enum.KeyCode.Seven then
		selectWeapon("HomingRocket")
	elseif input.KeyCode == Enum.KeyCode.Eight then
		selectWeapon("SkyShell")
	elseif input.KeyCode == Enum.KeyCode.Nine then
		selectWeapon("ClusterBomb")
	elseif input.KeyCode == Enum.KeyCode.Zero then
		selectWeapon("RubberBomb")
	elseif input.KeyCode == Enum.KeyCode.Minus then
		selectWeapon("RocketFist")
	elseif input.KeyCode == Enum.KeyCode.Equals then
		selectWeapon("Shovel")
	elseif input.KeyCode == Enum.KeyCode.Q then
		selectWeapon("TurboChicken")
	elseif input.KeyCode == Enum.KeyCode.E then
		selectWeapon("RubberDuck")
	elseif input.KeyCode == Enum.KeyCode.R then
		selectWeapon("LandMine")
	elseif input.KeyCode == Enum.KeyCode.T then
		selectWeapon("AirDrop")
	elseif input.KeyCode == Enum.KeyCode.Y then
		selectWeapon("FireRain")
	elseif input.KeyCode == Enum.KeyCode.X then
		selectWeapon("SkipTurn")
	elseif input.KeyCode == Enum.KeyCode.Z then
		selectWeapon("TwinRocket")
	elseif input.KeyCode == Enum.KeyCode.C then
		selectWeapon("DrillShell")
	elseif input.KeyCode == Enum.KeyCode.V then
		selectWeapon("StickyBomb")
	elseif input.KeyCode == Enum.KeyCode.N then
		selectWeapon("MagnetBomb")
	elseif input.KeyCode == Enum.KeyCode.G then
		selectWeapon("HammerSlam")
	elseif input.KeyCode == Enum.KeyCode.H then
		selectWeapon("WindFan")
	elseif input.KeyCode == Enum.KeyCode.J then
		selectWeapon("PartyBalloon")
	elseif input.KeyCode == Enum.KeyCode.K then
		selectWeapon("BouncyPig")
	elseif input.KeyCode == Enum.KeyCode.U then
		selectWeapon("MeteorRain")
	elseif input.KeyCode == Enum.KeyCode.I then
		selectWeapon("IceStorm")
	elseif input.KeyCode == Enum.KeyCode.O then
		selectWeapon("ThunderBolt")
	elseif input.KeyCode == Enum.KeyCode.P then
		selectWeapon("MedCrate")
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		releaseShot()
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		if camPan.dragging then
			if not camPan.moved and camPan.offset.Magnitude > 0.5 then
				camPan.offset = Vector2.zero
			end
			camPan.dragging = false
		end
	end
end)

UserInputService.InputChanged:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		targetCamZ = math.clamp(targetCamZ - input.Position.Z * 10, Config.CAMERA_MIN_Z, Config.CAMERA_MAX_Z)
	end
end)

fireBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		beginFireCharge()
	end
end)
fireBtn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		releaseShot()
	end
end)
jumpBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		beginJumpCharge()
	end
end)
jumpBtn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		releaseJumpCharge()
	end
end)

local function updateAimFromScreenPos(screenPos: Vector2, hrpPos: Vector3)
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	if math.abs(ray.Direction.Z) < 0.0001 then
		return
	end
	local t = (Config.PLANE_Z - ray.Origin.Z) / ray.Direction.Z
	local worldPoint = ray.Origin + ray.Direction * t
	mouseWorldPos = Vector3.new(worldPoint.X, worldPoint.Y, Config.PLANE_Z)
	local origin = Vector3.new(hrpPos.X, hrpPos.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z)
	local delta = Vector2.new(worldPoint.X - origin.X, worldPoint.Y - origin.Y)
	if delta.Magnitude > 0.5 then
		aimDir = delta.Unit
	end
end

UserInputService.TouchMoved:Connect(function(touch, gameProcessed)
	if gameProcessed then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then
		updateAimFromScreenPos(Vector2.new(touch.Position.X, touch.Position.Y), hrp.Position)
	end
end)

local function applyLocalWeaponAim(char: Model, hrp: BasePart)
	local model = char:FindFirstChild("BoomWeapon")
	local pivot = model and model:FindFirstChild("Pivot")
	local motor = pivot and pivot:FindFirstChild("AimMotor") :: Motor6D?
	if motor then
		local wName = model and model:GetAttribute("WeaponName") or currentWeapon
		local sign = if facingDir >= 0 then 1 else -1
		local angle = math.atan2(aimDir.Y, aimDir.X)
		local worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z + 1.05)

		local nowT = os.clock()
		local bob = math.sin(nowT * 3.4) * 0.10
		if wName == "Bazooka" or wName == "HomingRocket" or wName == "SkyShell" or wName == "TwinRocket" or wName == "DrillShell" then
			local recRem = (recoilTimers[player.UserId] or 0) - nowT
			local recKick = if recRem > 0 then math.sin((recRem / 0.30) * math.pi) else 0
			local shiver = if isCharging then math.sin(nowT * 42) * 0.06 * chargePower else 0
			worldPos = worldPos - Vector3.new(aimDir.X, aimDir.Y, 0) * (recKick * 1.15 + (if isCharging then chargePower * 0.38 else 0)) + Vector3.new(shiver, bob * 0.5, 0)
			angle += sign * math.rad(recKick * 18)
		elseif wName == "Grenade" or wName == "ClusterBomb" or wName == "RubberBomb" or wName == "FireRain" or wName == "StickyBomb" or wName == "MagnetBomb" or wName == "PartyBalloon" then
			local throwRem = (grenadeThrowTimers[player.UserId] or 0) - nowT
			local balloonFloat = if wName == "PartyBalloon" then math.sin(nowT * 2.8) * 0.28 else 0
			if throwRem > 0 then
				local t = 1 - math.clamp(throwRem / 0.28, 0, 1)
				local holdAng = if sign >= 0 then math.rad(145 - t * 135) else math.rad(35 + t * 135)
				worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.45, Config.PLANE_Z + 1.05) + Vector3.new(math.cos(holdAng), math.sin(holdAng), 0) * 2.25
				angle = if sign >= 0 then math.rad(-20) else math.rad(20)
			else
				local windupDeg = if isCharging then chargePower * 38 else 0
				local holdAng = if sign >= 0 then math.rad(118 + windupDeg) else math.rad(62 - windupDeg)
				worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.45 + balloonFloat, Config.PLANE_Z + 1.05) + Vector3.new(math.cos(holdAng), math.sin(holdAng), 0) * 2.15
				angle = if sign >= 0 then math.rad(18 + windupDeg * 0.5) else math.rad(-18 - windupDeg * 0.5)
			end
		elseif wName == "RocketFist" or wName == "WindFan" then
			if wName == "WindFan" then
				local gustRem = (fanGustTimers[player.UserId] or 0) - nowT
				local jitter = if gustRem > 0 then math.sin(nowT * 52) * 0.14 else 0
				worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.52 + jitter, Config.PLANE_Z + 1.05) + Vector3.new(aimDir.X, aimDir.Y, 0) * (0.75 + (if gustRem > 0 then 0.5 else 0))
				angle = math.atan2(aimDir.Y, aimDir.X) + (if gustRem > 0 then math.sin(nowT * 46) * 0.08 else 0)
			else
				local rem = (fistSwingTimers[player.UserId] or 0) - nowT
				local u = if rem > 0 then (1 - rem / 0.28) else 0
				local punchExt = if rem > 0 then math.sin(u * math.pi) * 2.9 else 0
				local upperY = if rem > 0 then math.sin(u * math.pi) * 1.15 else bob * 0.5
				worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.5 + upperY, Config.PLANE_Z + 1.05) + Vector3.new(aimDir.X, aimDir.Y, 0) * (0.65 + punchExt)
				angle = math.atan2(aimDir.Y, aimDir.X) + sign * (if rem > 0 then math.rad(u * 28) else 0)
			end
		elseif wName == "Shovel" or wName == "HammerSlam" then
			if wName == "HammerSlam" then
				local hRem = (hammerTimers[player.UserId] or 0) - nowT
				if hRem > 0 then
					local u = 1 - math.clamp(hRem / 0.40, 0, 1)
					local slamDeg = if u < 0.3 then (115 + (u / 0.3) * 45) elseif u < 0.62 then (160 - ((u - 0.3) / 0.32) * 198) else (-38 + ((u - 0.62) / 0.38) * 150)
					worldPos = Vector3.new(hrp.Position.X + sign * 0.35, hrp.Position.Y + 0.85, Config.PLANE_Z + 1.05)
					angle = if sign >= 0 then math.rad(slamDeg) else math.pi - math.rad(slamDeg)
				else
					worldPos = Vector3.new(hrp.Position.X + sign * 0.25, hrp.Position.Y + 0.72 + bob * 0.6, Config.PLANE_Z + 1.05)
					angle = if sign >= 0 then math.rad(112) else math.rad(68)
				end
			else
				local rem = (shovelDigTimers[player.UserId] or 0) - nowT
				local u = if rem > 0 then (1 - rem / 0.26) else 0
				local digExt = if rem > 0 then math.sin(u * math.pi) * 2.1 else 0
				worldPos = Vector3.new(hrp.Position.X, hrp.Position.Y + 0.45 + bob * 0.5, Config.PLANE_Z + 1.05) + Vector3.new(aimDir.X, aimDir.Y, 0) * (0.2 + digExt)
				angle = math.atan2(aimDir.Y, aimDir.X) + sign * (if rem > 0 then math.rad(math.sin(u * math.pi) * -22) else 0)
			end
		elseif wName == "TurboChicken" or wName == "RubberDuck" or wName == "LandMine" or wName == "BouncyPig" then
			local wobble = math.sin(nowT * (if wName == "TurboChicken" then 7.5 else 4.2)) * math.rad(7)
			worldPos = Vector3.new(hrp.Position.X + sign * 1.15, hrp.Position.Y + 0.35 + math.abs(math.sin(nowT * 4.5)) * 0.2, Config.PLANE_Z + 1.05)
			angle = (if sign >= 0 then 0 else math.pi) + wobble
		elseif wName == "Bat" then
			local sw = sampleBatSwing(player.UserId)
			local breathe = if not sw.active then math.sin(nowT * 3.0) * 3.5 else 0
			local pitchZ = math.rad(sw.elevDeg + breathe)
			local worldZ = if sign >= 0 then pitchZ else (math.pi - pitchZ)
			local yawOut = math.rad(sw.yawOutDeg)
			-- Tilt swing plane subtly toward mouse elevation at contact!
			local aimBias = if sw.active then math.clamp(math.atan2(aimDir.Y, math.max(0.25, math.abs(aimDir.X))), math.rad(-15), math.rad(35)) * math.max(0, 1 - math.abs(sw.yawOutDeg - 15) / 60) else 0
			worldZ += sign * aimBias
			worldPos = Vector3.new(hrp.Position.X + sign * (0.28 + sw.handX), hrp.Position.Y + 0.62 + sw.handY, Config.PLANE_Z + 1.05)
			motor.C0 = hrp.CFrame:ToObjectSpace(CFrame.new(worldPos) * CFrame.Angles(0, -sign * yawOut, 0) * CFrame.Angles(0, 0, worldZ))
			motor.C1 = CFrame.new()
			return
		elseif wName == "JetBooster" then
			worldPos = Vector3.new(hrp.Position.X - sign * 0.95, hrp.Position.Y + 0.65, Config.PLANE_Z + 0.2)
			angle = if sign >= 0 then math.rad(-14) else math.rad(14)
		elseif wName == "WarpPad" or wName == "AirDrop" or wName == "SkipTurn" or wName == "ThunderBolt" or wName == "MeteorRain" or wName == "IceStorm" or wName == "MedCrate" then
			local rRem = (remoteRaiseTimers[player.UserId] or 0) - nowT
			local liftY = if rRem > 0 then math.sin((rRem / 0.48) * math.pi) * 1.15 else bob * 0.6
			local flagWave = if wName == "SkipTurn" then math.sin(nowT * (if rRem > 0 then 18 else 4)) * math.rad(16) else 0
			worldPos = Vector3.new(hrp.Position.X + sign * 0.65, hrp.Position.Y + 0.35 + liftY, Config.PLANE_Z + 1.0)
			angle = (if sign >= 0 then math.rad(12) else math.rad(-12)) + flagWave
		end

		motor.C0 = hrp.CFrame:ToObjectSpace(CFrame.new(worldPos) * CFrame.Angles(0, 0, angle))
		motor.C1 = CFrame.new()
	end
end

-- ==========================================================
-- Belly-Crawl Rig (Motor6D + AnimationConstraint) + Ground Contact Shadows
-- ==========================================================
type RigJoint = {
	inst: Instance,
	kind: string,
	baseCF: CFrame,
}

type WormAnimState = {
	phase: number,
	humanoid: Humanoid?,
	hrp: BasePart?,
	upperTorso: BasePart?,
	head: BasePart?,
	animator: Animator?,
	nextJointProbe: number,
	nextTrackSync: number,
	root: RigJoint?,
	neck: RigJoint?,
	waist: RigJoint?,
	rightShoulder: RigJoint?,
	leftShoulder: RigJoint?,
	rightElbow: RigJoint?,
	leftElbow: RigJoint?,
	rightHip: RigJoint?,
	leftHip: RigJoint?,
	rightKnee: RigJoint?,
	leftKnee: RigJoint?,
	shadow: Part?,
	airTime: number,
	torsoPitchRad: number,
	weaponHolstered: boolean,
	poseMode: string,
	crawlPhase: number,
}
local wormStates: { [Model]: WormAnimState } = {}

local function wrapJoint(inst: Instance?): RigJoint?
	if not inst then
		return nil
	end
	if inst:IsA("Motor6D") then
		return { inst = inst, kind = "Motor6D", baseCF = inst.C0 }
	elseif inst:IsA("AnimationConstraint") and inst.Attachment0 then
		return { inst = inst, kind = "AnimationConstraint", baseCF = inst.Attachment0.CFrame }
	end
	return nil
end

local function getJointCF(j: RigJoint): CFrame
	if j.kind == "Motor6D" then
		return (j.inst :: Motor6D).C0
	end
	local att = (j.inst :: AnimationConstraint).Attachment0
	return if att then att.CFrame else j.baseCF
end

local function setJointCF(j: RigJoint, cf: CFrame)
	if j.kind == "Motor6D" then
		(j.inst :: Motor6D).C0 = cf
	else
		local att = (j.inst :: AnimationConstraint).Attachment0
		if att then
			att.CFrame = cf
		end
	end
end

local function findNamedJoint(char: Model, names: { string }, preferredParents: { string }?): RigJoint?
	if preferredParents then
		for _, pName in preferredParents do
			local parent = char:FindFirstChild(pName)
			if parent then
				for _, jName in names do
					local j = wrapJoint(parent:FindFirstChild(jName))
					if j then return j end
				end
			end
		end
	end
	for _, desc in char:GetDescendants() do
		if desc:IsA("Motor6D") or desc:IsA("AnimationConstraint") then
			for _, jName in names do
				if desc.Name == jName then
					return wrapJoint(desc)
				end
			end
		end
	end
	return nil
end

local function findRootJoint(char: Model): RigJoint?
	return findNamedJoint(char, { "Root", "RootJoint" }, { "LowerTorso", "HumanoidRootPart" })
end

local function findNeckJoint(char: Model): RigJoint?
	return findNamedJoint(char, { "Neck" }, { "Head", "Torso" })
end

local function findWaistJoint(char: Model): RigJoint?
	return findNamedJoint(char, { "Waist" }, { "UpperTorso" })
end

local function findRightShoulder(char: Model): RigJoint?
	return findNamedJoint(char, { "RightShoulder", "Right Shoulder" }, { "RightUpperArm", "Torso" })
end

local function findLeftShoulder(char: Model): RigJoint?
	return findNamedJoint(char, { "LeftShoulder", "Left Shoulder" }, { "LeftUpperArm", "Torso" })
end

local function findRightElbow(char: Model): RigJoint?
	return findNamedJoint(char, { "RightElbow" }, { "RightLowerArm" })
end

local function findLeftElbow(char: Model): RigJoint?
	return findNamedJoint(char, { "LeftElbow" }, { "LeftLowerArm" })
end

local function findRightHip(char: Model): RigJoint?
	return findNamedJoint(char, { "RightHip", "Right Hip" }, { "RightUpperLeg", "Torso" })
end

local function findLeftHip(char: Model): RigJoint?
	return findNamedJoint(char, { "LeftHip", "Left Hip" }, { "LeftUpperLeg", "Torso" })
end

local function findRightKnee(char: Model): RigJoint?
	return findNamedJoint(char, { "RightKnee" }, { "RightLowerLeg" })
end

local function findLeftKnee(char: Model): RigJoint?
	return findNamedJoint(char, { "LeftKnee" }, { "LeftLowerLeg" })
end

local function setWeaponHolstered(char: Model, holstered: boolean)
	local weaponModel = char:FindFirstChild("BoomWeapon")
	if not weaponModel then
		return
	end
	if weaponModel:GetAttribute("Holstered") == holstered then
		return
	end
	weaponModel:SetAttribute("Holstered", holstered)
	for _, desc in weaponModel:GetDescendants() do
		if desc:IsA("BasePart") then
			local orig = desc:GetAttribute("OrigTransparency")
			if orig == nil then
				orig = desc.Transparency
				desc:SetAttribute("OrigTransparency", orig)
			end
			desc.Transparency = if holstered then 1 else (orig :: number)
		end
	end
end

-- Distinct expressive weapon-holding + TRUE chest-on-ground army/belly-crawl limb poses via Transform!
-- (Never mutates RigAttachment / WrapDeformer!)
local function applyWeaponArmPose(p: Player, char: Model, state: WormAnimState)
	local function setTransform(j: RigJoint?, rot: CFrame)
		if not j or not j.inst or not j.inst.Parent then
			return
		end
		if j.kind == "Motor6D" then
			(j.inst :: Motor6D).Transform = rot
		elseif j.kind == "AnimationConstraint" then
			(j.inst :: AnimationConstraint).Transform = rot
		end
	end

	-- 1) Drive legs for authentic prone posture in EVERY mode (flat behind body, frog-pushing while crawling!)
	local rHipRot, lHipRot = CFrame.new(), CFrame.new()
	local rKneeRot, lKneeRot = CFrame.new(), CFrame.new()
	local mode = state.poseMode
	if mode == "crawl" then
		local ph = state.crawlPhase
		-- Opposite-arm / leg sync: Right leg pushes when Left arm pulls!
		local legR = math.sin(ph + math.pi)
		local legL = math.sin(ph)
		local tuckR = (legR + 1) * 0.5 -- 0 = trailing straight back, 1 = bent pushing forward
		local tuckL = (legL + 1) * 0.5
		rHipRot = CFrame.Angles(math.rad(6 + tuckR * 36), 0, math.rad(14 + tuckR * 24))
		lHipRot = CFrame.Angles(math.rad(6 + tuckL * 36), 0, math.rad(-(14 + tuckL * 24)))
		rKneeRot = CFrame.Angles(-math.rad(6 + tuckR * 64), 0, 0)
		lKneeRot = CFrame.Angles(-math.rad(6 + tuckL * 64), 0, 0)
	elseif mode == "charge" then
		-- Knees coiled tightly ready to leap!
		rHipRot = CFrame.Angles(math.rad(46), 0, math.rad(20))
		lHipRot = CFrame.Angles(math.rad(46), 0, math.rad(-20))
		rKneeRot = CFrame.Angles(-math.rad(82), 0, 0)
		lKneeRot = CFrame.Angles(-math.rad(82), 0, 0)
	elseif mode == "air" then
		rHipRot = CFrame.Angles(math.rad(18), 0, math.rad(8))
		lHipRot = CFrame.Angles(math.rad(10), 0, math.rad(-8))
		rKneeRot = CFrame.Angles(-math.rad(26), 0, 0)
		lKneeRot = CFrame.Angles(-math.rad(18), 0, 0)
	else
		-- Resting prone: legs stretched flat & slightly splayed on the grass
		rHipRot = CFrame.Angles(math.rad(6), 0, math.rad(10))
		lHipRot = CFrame.Angles(math.rad(6), 0, math.rad(-10))
		rKneeRot = CFrame.Angles(-math.rad(12), 0, 0)
		lKneeRot = CFrame.Angles(-math.rad(12), 0, 0)
	end
	setTransform(state.rightHip, rHipRot)
	setTransform(state.leftHip, lHipRot)
	setTransform(state.rightKnee, rKneeRot)
	setTransform(state.leftKnee, lKneeRot)

	-- 2) If weapon is holstered (crawling / jump-charge / airborne), drive real belly-crawl arm pulls!
	if state.weaponHolstered then
		if mode == "crawl" then
			local ph = state.crawlPhase
			-- Reach forward flat along grass (+138..176 deg X), elbows splayed beside chest & bending on pull!
			local reachR = (math.sin(ph) + 1) * 0.5        -- 1 = reaching far forward, 0 = pulled back
			local reachL = (math.sin(ph + math.pi) + 1) * 0.5
			local pullR = 1 - reachR
			local pullL = 1 - reachL
			-- Rotate around torso +Z (world UP) FIRST, then pitch forward +174 deg X so arms & forearms skim FLAT on the grass!
			local sweepR = math.rad(8 + pullR * 44) -- 8 deg = straight ahead, 52 deg = pulled wide out beside shoulder
			local sweepL = math.rad(8 + pullL * 44)
			local rSh = CFrame.Angles(0, 0, -sweepR) * CFrame.Angles(math.rad(174), 0, 0)
			local lSh = CFrame.Angles(0, 0,  sweepL) * CFrame.Angles(math.rad(174), 0, 0)
			local rEl = CFrame.Angles(math.rad(pullR * 12), 0, 0)
			local lEl = CFrame.Angles(math.rad(pullL * 12), 0, 0)
			setTransform(state.rightShoulder, rSh)
			setTransform(state.leftShoulder, lSh)
			setTransform(state.rightElbow, rEl)
			setTransform(state.leftElbow, lEl)
			if state.waist then
				-- Horizontal hip wiggle around torso +Z (world UP) so shoulders stay flat on the grass (zero sideways roll!)
				setTransform(state.waist, CFrame.Angles(0, 0, math.rad(math.sin(ph) * 6)))
			end
		elseif mode == "charge" then
			-- Elbows planted bracing into dirt ready to spring forward
			setTransform(state.rightShoulder, CFrame.Angles(math.rad(115), 0, math.rad(28)))
			setTransform(state.leftShoulder, CFrame.Angles(math.rad(115), 0, math.rad(-28)))
			setTransform(state.rightElbow, CFrame.Angles(math.rad(82), 0, 0))
			setTransform(state.leftElbow, CFrame.Angles(math.rad(82), 0, 0))
		elseif mode == "air" then
			setTransform(state.rightShoulder, CFrame.Angles(math.rad(145), 0, math.rad(18)))
			setTransform(state.leftShoulder, CFrame.Angles(math.rad(145), 0, math.rad(-18)))
			setTransform(state.rightElbow, CFrame.Angles(math.rad(24), 0, 0))
			setTransform(state.leftElbow, CFrame.Angles(math.rad(24), 0, 0))
		end
		return
	end
	local weaponModel = char:FindFirstChild("BoomWeapon")
	local wName = (weaponModel and weaponModel:GetAttribute("WeaponName")) or (p:GetAttribute("Weapon")) or "Bazooka"

	-- Compensate for belly-down torso pitch so arms point in exact 2.5D world-space angles!
	local torsoPitch = state.torsoPitchRad
	local elevRad = if p == player then math.atan2(aimDir.Y, math.max(0.15, math.abs(aimDir.X))) else math.rad(15)
	elevRad = math.clamp(elevRad, math.rad(-35), math.rad(82))
	local function worldArmPitch(elevAngle: number): number
		return (math.pi * 0.5) + elevAngle - torsoPitch
	end

	local isLocalCharging = (p == player and isCharging)
	local chargeAmt = if isLocalCharging then chargePower else 0
	local swingRem = (batSwingTimers[p.UserId] or 0) - os.clock()
	local isSwinging = swingRem > 0
	local throwRem = (grenadeThrowTimers[p.UserId] or 0) - os.clock()
	local isThrowing = throwRem > 0

	local rShoulderRot = CFrame.new()
	local lShoulderRot = CFrame.new()
	local rElbowRot = CFrame.new()
	local lElbowRot = CFrame.new()
	local waistRot = CFrame.new()

	local nowT = os.clock()
	if wName == "Bazooka" or wName == "HomingRocket" or wName == "SkyShell" or wName == "TwinRocket" or wName == "DrillShell" then
		local recRem = (recoilTimers[p.UserId] or 0) - nowT
		local kickDeg = if recRem > 0 then math.sin((recRem / 0.30) * math.pi) * 20 else 0
		local rearP = worldArmPitch(elevRad - math.rad(12) + math.rad(kickDeg))
		local frontP = worldArmPitch(elevRad + math.rad(6) + math.rad(kickDeg))
		rShoulderRot = CFrame.Angles(rearP, 0, math.rad(-22))
		lShoulderRot = CFrame.Angles(frontP, 0, math.rad(28))
		rElbowRot = CFrame.Angles(math.rad(42), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(22), 0, 0)
	elseif wName == "Grenade" or wName == "ClusterBomb" or wName == "RubberBomb" or wName == "FireRain" or wName == "StickyBomb" or wName == "MagnetBomb" or wName == "PartyBalloon" then
		-- Camera-facing arm holds Grenade HIGH above/behind head; whips forward on throw!
		local facingRight = if p == player then (facingDir >= 0) else true
		local throwElev = math.rad(118 + chargeAmt * 36)
		local throwElbow = math.rad(54 + chargeAmt * 18)
		if isThrowing then
			local t = 1 - math.clamp(throwRem / 0.28, 0, 1)
			throwElev = math.rad(145 - math.sin(t * math.pi) * 135)
			throwElbow = math.rad(16)
		end
		local throwPitch = worldArmPitch(throwElev)
		local aimOffPitch = worldArmPitch(math.clamp(elevRad, math.rad(-10), math.rad(55)))
		if facingRight then
			rShoulderRot = CFrame.Angles(throwPitch, 0, math.rad(-14))
			rElbowRot = CFrame.Angles(throwElbow, 0, 0)
			lShoulderRot = CFrame.Angles(aimOffPitch, 0, math.rad(18))
			lElbowRot = CFrame.Angles(math.rad(18), 0, 0)
		else
			lShoulderRot = CFrame.Angles(throwPitch, 0, math.rad(14))
			lElbowRot = CFrame.Angles(throwElbow, 0, 0)
			rShoulderRot = CFrame.Angles(aimOffPitch, 0, math.rad(-18))
			rElbowRot = CFrame.Angles(math.rad(18), 0, 0)
		end
	elseif wName == "Grapple" then
		local pA = worldArmPitch(elevRad)
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(-14))
		lShoulderRot = CFrame.Angles(pA - math.rad(8), 0, math.rad(16))
		rElbowRot = CFrame.Angles(math.rad(18), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(28), 0, 0)
	elseif wName == "JetBooster" then
		local pA = worldArmPitch(if jetActivePlayers[p.UserId] then math.rad(-42) else math.rad(-15))
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(18))
		lShoulderRot = CFrame.Angles(pA, 0, math.rad(-18))
		rElbowRot = CFrame.Angles(math.rad(24), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(24), 0, 0)
	elseif wName == "WarpPad" or wName == "AirDrop" or wName == "SkipTurn" or wName == "ThunderBolt" or wName == "MeteorRain" or wName == "IceStorm" or wName == "MedCrate" then
		local rRem = (remoteRaiseTimers[p.UserId] or 0) - nowT
		local raiseDeg = if rRem > 0 then math.sin((rRem / 0.48) * math.pi) * 78 else 0
		local pA = worldArmPitch(math.rad(12 + raiseDeg))
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(-18))
		lShoulderRot = CFrame.Angles(worldArmPitch(math.rad(4)), 0, math.rad(18))
		rElbowRot = CFrame.Angles(math.rad(if rRem > 0 then 16 else 48), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(38), 0, 0)
	elseif wName == "HammerSlam" then
		local hRem = (hammerTimers[p.UserId] or 0) - nowT
		local armDeg = 104
		if hRem > 0 then
			local u = 1 - math.clamp(hRem / 0.40, 0, 1)
			armDeg = if u < 0.3 then (104 + (u / 0.3) * 46) elseif u < 0.62 then (150 - ((u - 0.3) / 0.32) * 185) else (-35 + ((u - 0.62) / 0.38) * 139)
		end
		local pA = worldArmPitch(math.rad(armDeg))
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(-16))
		lShoulderRot = CFrame.Angles(pA, 0, math.rad(16))
		rElbowRot = CFrame.Angles(math.rad(28), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(28), 0, 0)
	elseif wName == "RocketFist" or wName == "WindFan" then
		local rem = (fistSwingTimers[p.UserId] or 0) - nowT
		local punchBoost = if wName == "RocketFist" and rem > 0 then math.sin((1 - rem / 0.28) * math.pi) * 32 else 0
		local pA = worldArmPitch(elevRad + math.rad(punchBoost))
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(-14))
		lShoulderRot = CFrame.Angles(pA - math.rad(14), 0, math.rad(20))
		rElbowRot = CFrame.Angles(math.rad(if rem > 0 then 8 else 26), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(34), 0, 0)
	elseif wName == "Shovel" or wName == "TurboChicken" or wName == "RubberDuck" or wName == "LandMine" or wName == "BouncyPig" then
		local sRem = (shovelDigTimers[p.UserId] or 0) - nowT
		local scoopDeg = if wName == "Shovel" and sRem > 0 then math.sin((1 - sRem / 0.26) * math.pi) * -28 else 0
		local pA = worldArmPitch(elevRad + math.rad(scoopDeg))
		rShoulderRot = CFrame.Angles(pA, 0, math.rad(-18))
		lShoulderRot = CFrame.Angles(pA - math.rad(10), 0, math.rad(20))
		rElbowRot = CFrame.Angles(math.rad(26), 0, 0)
		lElbowRot = CFrame.Angles(math.rad(34), 0, 0)
	elseif wName == "Bat" then
		-- Synchronized 4-beat realistic baseball swing: coil waist -> whip arms across -> MLB follow-through!
		local sw = sampleBatSwing(p.UserId)
		local sign = if p == player then (if facingDir >= 0 then 1 else -1) else 1
		local breathe = if not sw.active then math.sin(os.clock() * 3.0) * 3 else 0
		local armP = worldArmPitch(math.rad(sw.armElevDeg + breathe))
		local elb = math.rad(sw.elbowDeg)
		local sideShift = math.rad(sw.waistDeg * 0.45)
		rShoulderRot = CFrame.Angles(armP, 0, math.rad(-26) + sideShift)
		lShoulderRot = CFrame.Angles(armP - math.rad(6), 0, math.rad(26) + sideShift)
		rElbowRot = CFrame.Angles(elb, 0, 0)
		lElbowRot = CFrame.Angles(elb + math.rad(4), 0, 0)
		waistRot = CFrame.Angles(0, -sign * math.rad(sw.waistDeg), 0)
	end

	setTransform(state.rightShoulder, rShoulderRot)
	setTransform(state.leftShoulder, lShoulderRot)
	setTransform(state.rightElbow, rElbowRot)
	setTransform(state.leftElbow, lElbowRot)
	if state.waist then
		setTransform(state.waist, waistRot)
	end
end

-- Prevent prone UpperTorso/LowerTorso/Head from intersecting sloped BoomIsland terrain & causing sliding!
-- (Runs on Stepped with per-character cached BasePart list -> ZERO GetChildren() allocations per frame!)
do
	local charPartCache: { [Model]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any
	local function getNonHrpParts(char: Model): { BasePart }
		local cached = charPartCache[char]
		if cached then return cached end
		local list: { BasePart } = {}
		for _, desc in char:GetChildren() do
			if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
				table.insert(list, desc)
			end
		end
		charPartCache[char] = list
		char.ChildAdded:Connect(function(ch)
			if ch:IsA("BasePart") and ch.Name ~= "HumanoidRootPart" then
				table.insert(list, ch)
			end
		end)
		return list
	end
	RunService.Stepped:Connect(function()
		for _, p in Players:GetPlayers() do
			if p:GetAttribute("GameState") ~= "Match" then continue end
			local char = p.Character
			if not char then continue end
			for _, bp in getNonHrpParts(char) do
				if bp.Parent and bp.CanCollide then
					bp.CanCollide = false
				end
			end
		end
	end)
end

-- Apply limb Transforms right after Animator updates (safe for R15 AnimationConstraint + layered clothing!)
RunService.PreSimulation:Connect(function()
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("GameState") ~= "Match" then
			continue
		end
		local char = p.Character
		local state = char and wormStates[char]
		if char and state then
			applyWeaponArmPose(p, char, state)
		end
	end
end)

local function clearWormState(char: Model)
	local p = Players:GetPlayerFromCharacter(char)
	if p then
		local hk = grappleHooks[p.UserId]
		if hk then
			hk.rope:Destroy()
			hk.claw:Destroy()
			grappleHooks[p.UserId] = nil
		end
		jetActivePlayers[p.UserId] = nil
		if p == player then
			jetActive = false
			jetFuel = Config.JETBOOSTER.MAX_FUEL
		end
	end
	local st = wormStates[char]
	if st then
		if st.shadow then
			st.shadow:Destroy()
		end
		wormStates[char] = nil
	end
end

-- Character-scoped cleanup (per roblox-characters skill)
for _, p in Players:GetPlayers() do
	p.CharacterRemoving:Connect(clearWormState)
end
Players.PlayerAdded:Connect(function(p)
	p.CharacterRemoving:Connect(clearWormState)
end)

local function updateWormMovementAndShadows(dt: number)
	local mv = Config.MOVEMENT
	local idlePitchRad = math.rad(mv.IDLE_PITCH_DEG)
	local ampPitchRad = math.rad(mv.CRAWL_PITCH_AMP_DEG)
	local headLiftRad = math.rad(mv.HEAD_LIFT_DEG)

	for _, p in Players:GetPlayers() do
		local char = p.Character
		if not char or not char.Parent then
			continue
		end
		if p:GetAttribute("GameState") ~= "Match" then
			local existing = wormStates[char]
			if existing then
				if existing.root then setJointCF(existing.root, existing.root.baseCF) end
				if existing.neck then setJointCF(existing.neck, existing.neck.baseCF) end
				clearWormState(char)
			end
			continue
		end
		local state = wormStates[char]
		local humanoid = if state and state.humanoid and state.humanoid.Parent == char then state.humanoid else char:FindFirstChildOfClass("Humanoid")
		local hrp = if state and state.hrp and state.hrp.Parent == char then state.hrp else (char:FindFirstChild("HumanoidRootPart") :: BasePart?)
		if not humanoid or not hrp or humanoid.Health <= 0 then
			continue
		end

		local nowClock = os.clock()
		if not state then
			local shadow = makeFXPart(fxFolder, Vector3.new(0.18, 4.4, 2.8), Color3.fromRGB(16, 22, 18), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder, 0.58)
			state = {
				phase = 0,
				humanoid = humanoid,
				hrp = hrp,
				upperTorso = char:FindFirstChild("UpperTorso") :: BasePart?,
				head = char:FindFirstChild("Head") :: BasePart?,
				animator = humanoid:FindFirstChildOfClass("Animator"),
				nextJointProbe = nowClock + 0.6,
				nextTrackSync = 0,
				root = findRootJoint(char),
				neck = findNeckJoint(char),
				waist = findWaistJoint(char),
				rightShoulder = findRightShoulder(char),
				leftShoulder = findLeftShoulder(char),
				rightElbow = findRightElbow(char),
				leftElbow = findLeftElbow(char),
				rightHip = findRightHip(char),
				leftHip = findLeftHip(char),
				rightKnee = findRightKnee(char),
				leftKnee = findLeftKnee(char),
				shadow = shadow,
				airTime = 0,
				torsoPitchRad = -idlePitchRad,
				weaponHolstered = false,
				poseMode = "idle",
				crawlPhase = 0,
			}
			wormStates[char] = state
			if p == player then
				task.delay(1.0, function()
					if char.Parent and hrp.Parent then
						local wp = char:FindFirstChild("BoomWeapon")
						local head = char:FindFirstChild("Head") :: BasePart?
						local rHand = char:FindFirstChild("RightHand") :: BasePart?
						local rSh = state.rightShoulder
						local rShInfo = if rSh then (rSh.kind .. (if rSh.kind == "AnimationConstraint" then ":kin=" .. tostring((rSh.inst :: AnimationConstraint).IsKinematic) else "")) else "nil"
						print(string.format("[BoomSquad] 1s Check: hrp=%s head=%s rHand=%s rSh=%s wp=%s pitch=%.0f",
							tostring(hrp.Position),
							head and tostring(head.Position) or "nil",
							rHand and tostring(rHand.Position) or "nil",
							rShInfo,
							wp and tostring(#wp:GetChildren()) or "nil",
							math.deg(state.torsoPitchRad)
						))
					end
				end)
			end
		else
			state.humanoid = humanoid
			state.hrp = hrp
			-- Probe missing joints at most ~1.5x/sec so R6/partial avatars NEVER trigger GetDescendants() every frame!
			if nowClock >= state.nextJointProbe then
				state.nextJointProbe = nowClock + 0.65
				if not state.upperTorso or not state.upperTorso.Parent then state.upperTorso = char:FindFirstChild("UpperTorso") :: BasePart? end
				if not state.head or not state.head.Parent then state.head = char:FindFirstChild("Head") :: BasePart? end
				if not state.animator or not state.animator.Parent then state.animator = humanoid:FindFirstChildOfClass("Animator") end
				if not state.root then state.root = findRootJoint(char) end
				if not state.neck then state.neck = findNeckJoint(char) end
				if not state.waist then state.waist = findWaistJoint(char) end
				if not state.rightShoulder then state.rightShoulder = findRightShoulder(char) end
				if not state.leftShoulder then state.leftShoulder = findLeftShoulder(char) end
				if not state.rightElbow then state.rightElbow = findRightElbow(char) end
				if not state.leftElbow then state.leftElbow = findLeftElbow(char) end
				if not state.rightHip then state.rightHip = findRightHip(char) end
				if not state.leftHip then state.leftHip = findLeftHip(char) end
				if not state.rightKnee then state.rightKnee = findRightKnee(char) end
				if not state.leftKnee then state.leftKnee = findLeftKnee(char) end
			end
		end

		-- Soft contact drop shadow directly beneath every Avatar (readability during jumps!)
		if state.shadow then
			local hit = workspace:Raycast(hrp.Position, Vector3.new(0, -45, 0), terrainRayParams)
			if hit then
				local dist = math.clamp(hrp.Position.Y - hit.Position.Y, 0, 35)
				local shrink = math.clamp(1 - dist / 40, 0.35, 1)
				state.shadow.CFrame = CFrame.new(hit.Position.X, hit.Position.Y + 0.14, Config.PLANE_Z) * CFrame.Angles(0, 0, math.rad(90))
				state.shadow.Size = Vector3.new(0.14, 4.6 * shrink, 2.8 * shrink)
				state.shadow.Transparency = math.clamp(0.54 + dist * 0.012, 0.54, 0.92)
			else
				state.shadow.Transparency = 1
			end
		end

		local moveMag = humanoid.MoveDirection.Magnitude
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		if grounded then
			state.airTime = 0
		else
			state.airTime += dt
		end

		if p == player then
			if not isJumpCharging then
				if humanoid.MoveDirection.X > 0.1 then
					facingDir = 1
				elseif humanoid.MoveDirection.X < -0.1 then
					facingDir = -1
				elseif moveMag < 0.05 then
					-- Flip cleanly to face crosshair side when standing still
					if aimDir.X > 0.2 then
						facingDir = 1
					elseif aimDir.X < -0.2 then
						facingDir = -1
					end
				end
			end

			-- Strict 2.5D instant flip: never spin in 3D toward/away from camera!
			local desiredYaw = if facingDir >= 0 then -math.pi * 0.5 else math.pi * 0.5
			local pos = hrp.Position
			hrp.CFrame = CFrame.new(pos.X, pos.Y, Config.PLANE_Z) * CFrame.Angles(0, desiredYaw, 0)
		end

		local localJumpCharging = (p == player and isJumpCharging)
		local isCrawling = (not localJumpCharging) and moveMag > 0.1 and state.airTime < 0.35
		local isAirborne = (state.airTime > 0.35) or (p == player and leapActive and state.airTime > 0.12)
		local isActiveAttack = (p == player and isCharging)
			or ((batSwingTimers[p.UserId] or 0) > os.clock())
			or ((grenadeThrowTimers[p.UserId] or 0) > os.clock())
			or ((fistSwingTimers[p.UserId] or 0) > os.clock())
			or ((shovelDigTimers[p.UserId] or 0) > os.clock())
			or ((recoilTimers[p.UserId] or 0) > os.clock())
			or ((hammerTimers[p.UserId] or 0) > os.clock())
			or ((remoteRaiseTimers[p.UserId] or 0) > os.clock())
			or ((fanGustTimers[p.UserId] or 0) > os.clock())
			or (grappleHooks[p.UserId] ~= nil)
			or (jetActivePlayers[p.UserId] == true)
		local shouldHolster = (not isActiveAttack) and (isCrawling or localJumpCharging or isAirborne)
		state.weaponHolstered = shouldHolster
		setWeaponHolstered(char, shouldHolster)

		-- Dynamic per-avatar chest-on-ground offset so ANY R15/R6 avatar's chest hugs the grass cleanly!
		local groundDrop = humanoid.HipHeight + hrp.Size.Y * 0.5
		local utPart = state.upperTorso
		local halfChestThick = if utPart then math.min(0.75, utPart.Size.Z * 0.62) else 0.64
		local dynamicBellyY = if groundDrop > 1.2 then -math.clamp(groundDrop - halfChestThick, 1.50, 2.65) else mv.BELLY_Y_OFFSET

		if localJumpCharging then
			state.phase = 0
			state.poseMode = "charge"
			state.crawlPhase = 0
			humanoid.WalkSpeed = 0
			local v = hrp.AssemblyLinearVelocity
			if not isKnockbackGrace(hrp) then
				hrp.AssemblyLinearVelocity = Vector3.new(0, v.Y, 0)
			end
			if state.root then
				local shiver = math.sin(os.clock() * 48) * 0.06 * jumpCharge
				local yOff = dynamicBellyY - 0.08 + jumpCharge * 0.24
				local pitch = -math.rad(mv.IDLE_PITCH_DEG + 3 + jumpCharge * 4)
				state.torsoPitchRad = pitch
				local targetCF = CFrame.new(shiver, yOff, 0.2 * jumpCharge) * CFrame.Angles(pitch, 0, 0) * state.root.baseCF
				setJointCF(state.root, getJointCF(state.root):Lerp(targetCF, math.clamp(dt * 18, 0, 1)))
			end
			if state.neck then
				setJointCF(state.neck, getJointCF(state.neck):Lerp(CFrame.Angles(headLiftRad + math.rad(10 * jumpCharge), 0, 0) * state.neck.baseCF, math.clamp(dt * 16, 0, 1)))
			end
		elseif isCrawling then
			state.phase = (state.phase + dt * mv.CYCLE_HZ * math.pi * 2) % (math.pi * 2)
			state.poseMode = "crawl"
			state.crawlPhase = state.phase
			local s = math.sin(state.phase)
			local arch = (math.abs(s))
			if p == player then
				-- Rhythmic army-crawl forward surge synchronized with arm pull!
				humanoid.WalkSpeed = mv.COIL_SPEED + (mv.SURGE_SPEED - mv.COIL_SPEED) * ((1 - arch) ^ 1.15)
			end
			if nowClock >= state.nextTrackSync then
				state.nextTrackSync = nowClock + 0.18
				local animator = state.animator or humanoid:FindFirstChildOfClass("Animator")
				state.animator = animator
				if animator then
					for _, track in animator:GetPlayingAnimationTracks() do
						local name = string.lower(track.Name)
						if string.find(name, "walk") or string.find(name, "run") then
							track:AdjustSpeed(mv.SQUISH_ANIM_SPEED)
						end
					end
				end
			end
			if state.root then
				-- TRUE chest-flat crawl: ZERO sideways roll (yawTwist before pitch around world UP!) so BOTH shoulders hug the grass!
				local yOff = dynamicBellyY + (1 - arch) * mv.ARCH_Y_AMP
				local zScoot = -s * 0.22
				local pitch = -(math.rad(88) + s * ampPitchRad)
				state.torsoPitchRad = pitch
				setJointCF(state.root, getJointCF(state.root):Lerp(CFrame.new(0, yOff, zScoot) * CFrame.Angles(pitch, 0, 0) * state.root.baseCF, math.clamp(dt * 20, 0, 1)))
			end
			if state.neck then
				setJointCF(state.neck, getJointCF(state.neck):Lerp(CFrame.Angles(headLiftRad + math.rad(s * 6), 0, 0) * state.neck.baseCF, math.clamp(dt * 16, 0, 1)))
			end
		else
			state.phase = 0
			state.poseMode = if isAirborne then "air" else "idle"
			state.crawlPhase = 0
			if p == player then
				humanoid.WalkSpeed = mv.BASE_WALK_SPEED
			end
			local airborne = isAirborne
			if state.root then
				local targetPitch = if airborne then -math.rad(28) else -idlePitchRad
				state.torsoPitchRad = targetPitch
				local targetY = if airborne then -0.8 else dynamicBellyY
				setJointCF(state.root, getJointCF(state.root):Lerp(CFrame.new(0, targetY, 0) * CFrame.Angles(targetPitch, 0, 0) * state.root.baseCF, math.clamp(dt * 12, 0, 1)))
			end
			if state.neck then
				local targetLift = if airborne then math.rad(18) else headLiftRad
				setJointCF(state.neck, getJointCF(state.neck):Lerp(CFrame.Angles(targetLift, 0, 0) * state.neck.baseCF, math.clamp(dt * 12, 0, 1)))
			end
		end
	end

	for char in wormStates do
		if not char.Parent then
			clearWormState(char)
		end
	end
end

-- ==========================================================
-- Smooth 60-240 FPS Local Projectile Proxy Renderer
-- Eliminates ~20Hz server Anchored PivotTo replication stutter & camera judder!
-- ==========================================================
type ProjProxyEntry = {
	server: Model,
	proxy: Model,
	pos0: Vector3,
	vel0: Vector3,
	accel: Vector3,
	t0: number,
	errOffset: Vector3,
	curPos: Vector3,
	faceVel: boolean,
	spinRate: number,
	spinAngle: number,
	yaw: number,
	waddle: number,
	spawnClock: number,
	fading: boolean,
	serverTimer: TextLabel?,
	proxyTimer: TextLabel?,
	colorPairs: { { src: BasePart, dst: BasePart } },
	glowLight: PointLight?,
	glowBase: number,
	conns: { RBXScriptConnection },
}
local projProxies: { [Model]: ProjProxyEntry } = {}

local function suppressServerVisuals(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
		elseif d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("BillboardGui") or d:IsA("Trail") or d:IsA("Highlight") then
			d.Enabled = false
		end
	end
end

local function fadeProjProxy(entry: ProjProxyEntry)
	if entry.fading then
		return
	end
	entry.fading = true
	local finalPos = entry.server:GetAttribute("ProjFinalPos") :: Vector3?
	if finalPos and entry.proxy.Parent then
		entry.curPos = finalPos
		entry.proxy:PivotTo(CFrame.new(finalPos) * entry.proxy:GetPivot().Rotation)
	end
	for _, conn in entry.conns do
		conn:Disconnect()
	end
	table.clear(entry.conns)
	for _, d in entry.proxy:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("BillboardGui") or d:IsA("Trail") or d:IsA("Highlight") then
			d.Enabled = false
		elseif d:IsA("BasePart") then
			d.Transparency = 1
		end
	end
	task.delay(1.8, function()
		if entry.proxy.Parent then
			entry.proxy:Destroy()
		end
		projProxies[entry.server] = nil
	end)
end

local function registerBoomProjectile(serverModel: Model)
	if projProxies[serverModel] or not serverModel:IsA("Model") then
		return
	end
	if serverModel:GetAttribute("IsBoomProj") ~= true then
		return
	end

	-- Immediately hide raw stuttering server copy locally while waiting for full replication!
	suppressServerVisuals(serverModel)
	local hideConn = serverModel.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
		elseif d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("BillboardGui") or d:IsA("Trail") or d:IsA("Highlight") then
			d.Enabled = false
		end
	end)

	task.spawn(function()
		local expected = serverModel:GetAttribute("ProjPartCount") or 1
		local waitStart = os.clock()
		while serverModel.Parent and os.clock() - waitStart < 0.6 do
			local cnt = 0
			for _, d in serverModel:GetDescendants() do
				if d:IsA("BasePart") then
					cnt += 1
				end
			end
			if cnt >= expected and serverModel.PrimaryPart then
				break
			end
			task.wait()
		end
		if not serverModel.Parent or not serverModel.PrimaryPart or projProxies[serverModel] then
			hideConn:Disconnect()
			return
		end
		if serverModel:GetAttribute("ProjActive") == false then
			hideConn:Disconnect()
			return
		end

		local proxy = serverModel:Clone()
		proxy.Name = serverModel.Name .. "_Smooth"
		-- Detach welds & anchor all proxy parts so PivotTo updates rigidly with zero physics cost
		for _, d in proxy:GetDescendants() do
			if d:IsA("WeldConstraint") or d:IsA("Weld") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.LocalTransparencyModifier = 0
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			elseif d:IsA("ParticleEmitter") or d:IsA("PointLight") or d:IsA("BillboardGui") or d:IsA("Trail") then
				d.Enabled = true
			elseif d:IsA("Highlight") then
				d.Adornee = proxy
				d.Enabled = true
			end
		end
		suppressServerVisuals(serverModel)
		proxy.Parent = fxFolder

		local glowLight = proxy:FindFirstChild("SkinGlowLight", true) :: PointLight?
		local glowBase = if glowLight then glowLight.Brightness else 0

		-- Pair beacon/timer parts so countdown text & fuse blink mirror the authoritative server model
		local serverTimer = serverModel:FindFirstChild("TimerLabel", true) :: TextLabel?
		local proxyTimer = proxy:FindFirstChild("TimerLabel", true) :: TextLabel?
		local colorPairs: { { src: BasePart, dst: BasePart } } = {}
		for _, bName in { "Pin", "FuseCap", "Sensor", "Beacon", "BombBand", "Flame" } do
			local sP = serverModel:FindFirstChild(bName) :: BasePart?
			local dP = proxy:FindFirstChild(bName) :: BasePart?
			if sP and dP then
				table.insert(colorPairs, { src = sP, dst = dP })
			end
		end

		local pos0 = (serverModel:GetAttribute("ProjPos") :: Vector3?) or serverModel.PrimaryPart.Position
		local vel0 = (serverModel:GetAttribute("ProjVel") :: Vector3?) or Vector3.zero
		local accel = (serverModel:GetAttribute("ProjAccel") :: Vector3?) or Vector3.zero
		local t0 = (serverModel:GetAttribute("ProjT") :: number?) or workspace:GetServerTimeNow()

		local entry: ProjProxyEntry = {
			server = serverModel,
			proxy = proxy,
			pos0 = pos0,
			vel0 = vel0,
			accel = accel,
			t0 = t0,
			errOffset = Vector3.zero,
			curPos = pos0,
			faceVel = serverModel:GetAttribute("ProjFaceVel") == true,
			spinRate = (serverModel:GetAttribute("ProjSpinRate") :: number?) or 0,
			spinAngle = 0,
			yaw = (serverModel:GetAttribute("ProjYaw") :: number?) or 0,
			waddle = (serverModel:GetAttribute("ProjWaddle") :: number?) or 0,
			spawnClock = os.clock(),
			fading = false,
			serverTimer = serverTimer,
			proxyTimer = proxyTimer,
			colorPairs = colorPairs,
			glowLight = glowLight,
			glowBase = glowBase,
			conns = { hideConn },
		}
		projProxies[serverModel] = entry

		table.insert(entry.conns, serverModel:GetAttributeChangedSignal("ProjT"):Connect(function()
			if entry.fading then return end
			local nPos = (serverModel:GetAttribute("ProjPos") :: Vector3?) or entry.curPos
			local nVel = (serverModel:GetAttribute("ProjVel") :: Vector3?) or entry.vel0
			local nAcc = (serverModel:GetAttribute("ProjAccel") :: Vector3?) or entry.accel
			local nT = (serverModel:GetAttribute("ProjT") :: number?) or workspace:GetServerTimeNow()
			local nYaw = serverModel:GetAttribute("ProjYaw")
			if typeof(nYaw) == "number" then
				entry.yaw = nYaw
			end
			-- Preserve exact visual position at snapshot moment, easing out any tiny delta smoothly!
			local dtNet = math.clamp(workspace:GetServerTimeNow() - nT, 0, 0.25)
			local targetNow = nPos + nVel * dtNet + 0.5 * nAcc * dtNet * dtNet
			entry.errOffset = (entry.curPos - targetNow)
			if entry.errOffset.Magnitude > 14 then
				entry.errOffset = Vector3.zero
			end
			entry.pos0 = nPos
			entry.vel0 = nVel
			entry.accel = nAcc
			entry.t0 = nT
		end))

		table.insert(entry.conns, serverModel:GetAttributeChangedSignal("ProjActive"):Connect(function()
			if serverModel:GetAttribute("ProjActive") == false then
				fadeProjProxy(entry)
			end
		end))

		table.insert(entry.conns, serverModel.AncestryChanged:Connect(function(_, parent)
			if not parent then
				fadeProjProxy(entry)
			end
		end))
	end)
end

local function stepSmoothProjectiles(dt: number)
	local serverNow = workspace:GetServerTimeNow()
	local localNow = os.clock()
	for serverModel, entry in projProxies do
		if entry.fading then
			continue
		end
		if not serverModel.Parent or not entry.proxy.Parent then
			fadeProjProxy(entry)
			continue
		end
		local dtNet = math.clamp(serverNow - entry.t0, 0, 12.0)
		local predPos = entry.pos0 + entry.vel0 * dtNet + 0.5 * entry.accel * dtNet * dtNet
		local predVel = entry.vel0 + entry.accel * dtNet
		entry.errOffset = entry.errOffset:Lerp(Vector3.zero, math.clamp(dt * 18, 0, 1))
		local smoothPos = predPos + entry.errOffset
		entry.curPos = smoothPos

		local rotCF = CFrame.new()
		if entry.faceVel and predVel.Magnitude > 0.25 then
			rotCF = CFrame.Angles(0, 0, math.atan2(predVel.Y, predVel.X))
		elseif entry.spinRate ~= 0 then
			entry.spinAngle += predVel.X * dt * entry.spinRate
			rotCF = CFrame.Angles(0, 0, entry.spinAngle)
		elseif entry.waddle ~= 0 then
			rotCF = CFrame.Angles(0, entry.yaw, math.sin((localNow - entry.spawnClock) * 14) * entry.waddle)
		elseif entry.yaw ~= 0 then
			rotCF = CFrame.Angles(0, entry.yaw, 0)
		end

		entry.proxy:PivotTo(CFrame.new(smoothPos) * rotCF)

		if entry.serverTimer and entry.proxyTimer then
			entry.proxyTimer.Text = entry.serverTimer.Text
			entry.proxyTimer.TextColor3 = entry.serverTimer.TextColor3
		end
		for _, pair in entry.colorPairs do
			if pair.src.Parent and pair.dst.Parent then
				pair.dst.Color = pair.src.Color
			end
		end
		if entry.glowLight and entry.glowLight.Parent then
			entry.glowLight.Brightness = entry.glowBase * (0.9 + 0.2 * math.sin(localNow * 8.0))
		end
	end
end

local function getSmoothProjectilePos(serverModel: Model?): Vector3?
	if not serverModel then
		return nil
	end
	local entry = projProxies[serverModel]
	if entry and not entry.fading then
		return entry.curPos
	end
	return serverModel.PrimaryPart and serverModel.PrimaryPart.Position or nil
end

workspace.ChildAdded:Connect(function(child)
	if child:IsA("Model") then
		if child:GetAttribute("IsBoomProj") == true then
			registerBoomProjectile(child)
		else
			local c: RBXScriptConnection? = nil
			c = child:GetAttributeChangedSignal("IsBoomProj"):Connect(function()
				if child:GetAttribute("IsBoomProj") == true then
					if c then c:Disconnect() end
					registerBoomProjectile(child)
				end
			end)
			task.delay(0.6, function()
				if c then c:Disconnect() end
			end)
		end
	end
end)
for _, child in workspace:GetChildren() do
	if child:IsA("Model") and child:GetAttribute("IsBoomProj") == true then
		registerBoomProjectile(child)
	end
end

-- ==========================================================
-- Main Render Loop (auto-switches between 3D Lobby & 2.5D Match!)
-- ==========================================================
local wasInMatch = false
RunService.RenderStepped:Connect(function(dt)
	stepSmoothProjectiles(dt)
	updateWormMovementAndShadows(dt)

	local inMatch = isInMatch()
	screenGui.Enabled = inMatch

	-- Hide large indoor arena backdrops locally while the player is in the outdoor Village Lobby,
	-- and reveal them 100% seamlessly the moment the player enters a Match (zero per-frame cost!).
	do
		local curBackdrop = workspace:FindFirstChild("WormsBackdrop")
		if curBackdrop ~= shared._bsVisBackdrop or shared._bsVisInMatch ~= inMatch then
			shared._bsVisBackdrop = curBackdrop
			shared._bsVisInMatch = inMatch
			if shared._bsVisBackdropConn then
				shared._bsVisBackdropConn:Disconnect()
				shared._bsVisBackdropConn = nil
			end
			if curBackdrop then
				local ltm = if inMatch then 0 else 1
				local function applyVis(inst: Instance)
					if inst:IsA("BasePart") then
						inst.LocalTransparencyModifier = ltm
					elseif inst:IsA("LayerCollector") then
						inst.Enabled = inMatch
					end
				end
				for _, d in curBackdrop:GetDescendants() do
					applyVis(d)
				end
				shared._bsVisBackdropConn = curBackdrop.DescendantAdded:Connect(function(d)
					local nowVis = isInMatch()
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = if nowVis then 0 else 1
					elseif d:IsA("LayerCollector") then
						d.Enabled = nowVis
					end
				end)
			end
		end
	end

	if not inMatch then
		aimReticle.hide()
		ultCinematics.clear()
		lockBeaconGui.Enabled = false
		if arsenalOpen then
			setArsenalOpen(false)
		end
		if wasInMatch then
			wasInMatch = false
			releaseLocalGrapple(false)
			setLocalJetActive(false)
			homingLockedPos = nil
			activeRemoteKind = nil
			localWarpNoticeUntil = 0
			isCharging = false
			isJumpCharging = false
			leapActive = false
			for _, seg in chargeSegs do seg.Transparency = 1 end
			barBg.Visible = false
			chargeLabel.Text = ""
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
			local c = player.Character
			local hum = c and c:FindFirstChildOfClass("Humanoid")
			if hum then
				camera.CameraSubject = hum
			end
		end
		if camera.CameraType ~= Enum.CameraType.Custom then
			camera.CameraType = Enum.CameraType.Custom
			camera.FieldOfView = 70
		end
		return
	end
	wasInMatch = true

	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Config.CAMERA_FOV

	local now = os.clock()
	local wind = ReplicatedStorage:GetAttribute("Wind") or 0

	-- Parallax clouds & gentle waterline foam shimmer (cached per backdrop instance -> ZERO GetChildren() table allocs per frame!)
	local backdrop = shared._bsBackdropFolder
	if not backdrop or backdrop.Parent ~= workspace then
		backdrop = workspace:FindFirstChild("WormsBackdrop")
		shared._bsBackdropFolder = backdrop
		local clouds: { Model } = {}
		local foams: { BasePart } = {}
		if backdrop then
			for _, child in backdrop:GetChildren() do
				if child.Name == "Cloud" and child:IsA("Model") then
					table.insert(clouds, child)
				elseif child.Name == "FoamWave" and child:IsA("BasePart") then
					table.insert(foams, child)
				end
			end
		end
		shared._bsBackdropClouds = clouds
		shared._bsBackdropFoams = foams
	end
	if backdrop then
		local clouds = shared._bsBackdropClouds :: { Model }?
		if clouds and #clouds > 0 then
			local baseDrift = if math.abs(wind) > 0.2 then wind * 0.45 else 2.2
			for _, child in clouds do
				if child.Parent then
					local factor = child:GetAttribute("DriftFactor") or 1
					local p = child:GetPivot()
					local nx = p.Position.X + baseDrift * factor * dt
					if nx > 295 then nx = -295 elseif nx < -295 then nx = 295 end
					child:PivotTo(CFrame.new(nx, p.Position.Y, p.Position.Z))
				end
			end
		end
		local foams = shared._bsBackdropFoams :: { BasePart }?
		if foams then
			for _, child in foams do
				if child.Parent then
					local bx = child:GetAttribute("BaseX") or 0
					local by = child:GetAttribute("BaseY") or (Config.WATER_TOP_Y + 0.2)
					child.Position = Vector3.new(bx, by + math.sin(now * 2.2 + bx * 0.1) * 0.14, child.Position.Z)
				end
			end
		end
	end

	-- Wind specks: completely sleep at 0 C++ property writes when wind is calm!
	local absWind = math.abs(wind)
	if absWind <= 0.2 then
		if not shared._bsWindSpecksHidden then
			shared._bsWindSpecksHidden = true
			shared._bsLastWindVal = nil
			for _, sp in windSpecks do
				sp.Transparency = 1
			end
		end
	else
		shared._bsWindSpecksHidden = false
		local windChanged = (shared._bsLastWindVal ~= wind)
		shared._bsLastWindVal = wind
		local spTransp = if absWind > 0.8 then 0.52 else 0.92
		local spSize = Vector3.new(math.clamp(absWind * 0.22, 0.8, 3.6), 0.14, 0.14)
		for _, sp in windSpecks do
			local p = sp.Position
			local nx = p.X + wind * 1.4 * dt
			if nx > 185 then nx = -185 elseif nx < -185 then nx = 185 end
			sp.Position = Vector3.new(nx, p.Y, p.Z)
			if windChanged then
				sp.Transparency = spTransp
				sp.Size = spSize
			end
		end
	end

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?

	local desiredFocus = camFocus
	local desiredZ = targetCamZ
	local camLerpSpeed = 4.5
	local ultCam = ultCinematics.getCameraOverride(now)
	local trackedPos = if trackedProjectile and trackedProjectile.Parent then getSmoothProjectilePos(trackedProjectile) else nil
	if camPan.dragging then
		if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			camPan.dragging = false
		else
			local curMouse = UserInputService:GetMouseLocation()
			if (curMouse - camPan.startMouse).Magnitude > 4 then
				camPan.moved = true
			end
			local dm = curMouse - camPan.lastMouse
			camPan.lastMouse = curMouse
			local vpH = math.max(1, camera.ViewportSize.Y)
			local studsPerPx = (2 * currentCamZ * math.tan(math.rad(Config.CAMERA_FOV * 0.5))) / vpH
			camPan.offset = Vector2.new(
				camPan.offset.X - dm.X * studsPerPx,
				camPan.offset.Y + dm.Y * studsPerPx
			)
		end
	end

	local hw = tonumber(ReplicatedStorage:GetAttribute("CurrentMapHalfWidth")) or 0
	if ultCam then
		camPan.offset = Vector2.zero
		if hw > 0 then
			desiredFocus = Vector3.new(
				math.clamp(ultCam.focus.X, -(hw + 165), hw + 165),
				math.clamp(ultCam.focus.Y, -44, 188),
				ultCam.focus.Z
			)
		else
			desiredFocus = ultCam.focus
		end
		desiredZ = ultCam.camZ
		camLerpSpeed = ultCam.lerpSpeed
	elseif trackedPos then
		camPan.offset = Vector2.zero
		if hw > 0 then
			desiredFocus = Vector3.new(
				math.clamp(trackedPos.X, -(hw + 165), hw + 165),
				math.clamp(trackedPos.Y, -44, 188),
				Config.PLANE_Z
			)
		else
			desiredFocus = Vector3.new(trackedPos.X, math.max(trackedPos.Y, -8), Config.PLANE_Z)
		end
		desiredZ = math.clamp(targetCamZ * 0.92, Config.CAMERA_MIN_Z + 12, 132)
		camLerpSpeed = 7.5
	elseif holdPos and now < holdUntil then
		if hw > 0 then
			desiredFocus = Vector3.new(
				math.clamp(holdPos.X, -(hw + 165), hw + 165),
				math.clamp(holdPos.Y, -44, 188),
				Config.PLANE_Z
			)
		else
			desiredFocus = Vector3.new(holdPos.X, math.max(holdPos.Y, -8), Config.PLANE_Z)
		end
	elseif hrp then
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not camPan.dragging and ((hum and hum.MoveDirection.Magnitude > 0.05) or isJumpCharging) then
			camPan.offset = camPan.offset:Lerp(Vector2.zero, math.clamp(dt * 10, 0, 1))
			if camPan.offset.Magnitude < 0.25 then
				camPan.offset = Vector2.zero
			end
		end

		local maxCharY = if hw > 0 then 84 else 46
		local baseX = hrp.Position.X + camPan.offset.X
		local baseY = math.clamp(hrp.Position.Y, -16, maxCharY) + Config.CAMERA_OFFSET_Y + camPan.offset.Y
		if hw > 0 then
			local maxFocusX = hw + 75
			local clampedX = math.clamp(baseX, -maxFocusX, maxFocusX)
			local clampedY = math.clamp(baseY, -24, 118)
			-- Keep pan offset clamped so reversing drag responds immediately without deadzone!
			camPan.offset = Vector2.new(
				clampedX - hrp.Position.X,
				clampedY - (math.clamp(hrp.Position.Y, -16, maxCharY) + Config.CAMERA_OFFSET_Y)
			)
			desiredFocus = Vector3.new(clampedX, clampedY, Config.PLANE_Z)
		else
			local clampedX = math.clamp(baseX, -155, 155)
			local clampedY = math.clamp(baseY, -14, 54)
			camPan.offset = Vector2.new(
				clampedX - hrp.Position.X,
				clampedY - (math.clamp(hrp.Position.Y, -16, maxCharY) + Config.CAMERA_OFFSET_Y)
			)
			desiredFocus = Vector3.new(clampedX, clampedY, Config.PLANE_Z)
		end
		if camPan.dragging then
			camLerpSpeed = 26
		end
	end

	camFocus = camFocus:Lerp(desiredFocus, math.clamp(dt * camLerpSpeed, 0, 1))
	camPan.zoomPunch = math.max(0, camPan.zoomPunch - dt * 18)
	currentCamZ = currentCamZ + ((desiredZ - camPan.zoomPunch) - currentCamZ) * math.clamp(dt * 4.5, 0, 1)

	if hrp and char then
		if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse and not camPan.dragging then
			updateAimFromScreenPos(UserInputService:GetMouseLocation(), hrp.Position)
		end
		applyLocalWeaponAim(char, hrp)
		if now - lastAimSend > 0.1 then
			lastAimSend = now
			aimUpdateRemote:FireServer(aimDir)
		end

		if isJumpCharging then
			jumpCharge = math.min(1, jumpCharge + Config.JUMP_CHARGE.CHARGE_RATE * dt)
			barBg.Visible = true
			barFill.Size = UDim2.fromScale(jumpCharge, 1)
			barFill.BackgroundColor3 = UITheme.Colors.AccentMint:Lerp(UITheme.Colors.AccentLime, jumpCharge)
			chargeLabel.Text = string.format("แรงโดด %d%%", math.floor(jumpCharge * 100 + 0.5))
		else
			if isCharging then
				local rate = if currentWeapon == "Grenade" then Config.GRENADE.CHARGE_RATE
					elseif currentWeapon == "ClusterBomb" then Config.CLUSTER_BOMB.CHARGE_RATE
					elseif currentWeapon == "RubberBomb" then Config.RUBBER_BOMB.CHARGE_RATE
					elseif currentWeapon == "StickyBomb" then Config.STICKY_BOMB.CHARGE_RATE
					elseif currentWeapon == "MagnetBomb" then Config.MAGNET_BOMB.CHARGE_RATE
					elseif currentWeapon == "PartyBalloon" then Config.PARTY_BALLOON.CHARGE_RATE
					elseif currentWeapon == "BouncyPig" then Config.BOUNCY_PIG.CHARGE_RATE
					elseif currentWeapon == "SkyShell" then Config.SKYSHELL.CHARGE_RATE
					elseif currentWeapon == "TwinRocket" then Config.TWIN_ROCKET.CHARGE_RATE
					elseif currentWeapon == "DrillShell" then Config.DRILL_SHELL.CHARGE_RATE
					elseif currentWeapon == "RubberDuck" then Config.RUBBER_DUCK.CHARGE_RATE
					elseif currentWeapon == "HomingRocket" then Config.HOMING_ROCKET.CHARGE_RATE
					else Config.BAZOOKA.CHARGE_RATE
				chargePower = math.min(1, chargePower + rate * dt)
				barBg.Visible = true
				barFill.Size = UDim2.fromScale(chargePower, 1)
				local wMeta = UITheme.WeaponsMeta[currentWeapon]
				barFill.BackgroundColor3 = if currentWeapon == "HomingRocket"
					then Color3.fromRGB(64, 214, 255):Lerp(Color3.fromRGB(48, 108, 255), chargePower)
					elseif wMeta then wMeta.Color:Lerp(Color3.fromRGB(255, 72, 52), chargePower * 0.45)
					else Color3.fromRGB(255, math.floor(220 - chargePower * 165), 40)
				local verb = if Config.WEAPON_AIM_MODE[currentWeapon] == "throw" then "โยน" else "ยิง"
				chargeLabel.Text = string.format("แรง%s %d%%", verb, math.floor(chargePower * 100 + 0.5))
			end
		end

		local shoulderPos = Vector3.new(hrp.Position.X, hrp.Position.Y + Config.MOVEMENT.BAZOOKA_OFFSET_Y, Config.PLANE_Z + 1.5)
		local aimAngle = math.atan2(aimDir.Y, aimDir.X)

		-- Render taut Grapple ropes for all active hooks
		for uid, hk in grappleHooks do
			local gp = Players:GetPlayerByUserId(uid)
			local gHrp = gp and gp.Character and gp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if gHrp then
				local pA = Vector3.new(gHrp.Position.X, gHrp.Position.Y + 0.55, Config.PLANE_Z + 1.0)
				local pB = Vector3.new(hk.pos.X, hk.pos.Y, Config.PLANE_Z + 1.0)
				local seg = pB - pA
				local dist = math.max(0.2, seg.Magnitude)
				hk.rope.Size = Vector3.new(0.24, 0.24, dist)
				hk.rope.CFrame = CFrame.lookAt((pA + pB) * 0.5, pB)
				hk.claw.Position = pB
			end
		end

		-- JetBooster flame & smoke trail for all boosting players
		jetFxAccum += dt
		if jetFxAccum > 0.055 then
			jetFxAccum = 0
			for uid in jetActivePlayers do
				local jp = Players:GetPlayerByUserId(uid)
				local jHrp = jp and jp.Character and jp.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if jHrp then
					local exhaust = jHrp.Position + Vector3.new(0, -0.8, 0.2)
					local flame = makeFXPart(fxFolder, Vector3.new(0.85, 1.35, 0.85), Color3.fromRGB(255, 168, 48), Enum.Material.Neon, Enum.PartType.Ball, 0.1)
					flame.Position = exhaust
					TweenService:Create(flame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Position = exhaust + Vector3.new((math.random() - 0.5) * 1.4, -3.6, 0),
						Size = Vector3.new(1.8, 1.8, 1.8),
						Color = Color3.fromRGB(228, 72, 36),
						Transparency = 1,
					}):Play()
					task.delay(0.24, function() releaseFXPart(flame) end)
					if (math.floor(os.clock() * 18) % 2) == 0 then
						cinematic:jetPuff(exhaust)
					end
				end
			end
		end

		-- Live mouse steering for active TurboChicken!
		if activeRemoteKind == "chicken" and trackedProjectile and trackedProjectile.Parent then
			if now - lastChickenSteerSend > 0.06 then
				lastChickenSteerSend = now
				local cp = getSmoothProjectilePos(trackedProjectile)
				if cp then
					local delta = Vector2.new(mouseWorldPos.X - cp.X, mouseWorldPos.Y - cp.Y)
					if delta.Magnitude > 0.5 then
						utilityRemote:FireServer("steer_chicken", delta.Unit)
					end
				end
			end
		end

		-- Purpose-matched World-Space Aiming Reticle & guides (driven by Config.WEAPON_AIM_MODE!)
		local aimMode = Config.WEAPON_AIM_MODE[currentWeapon] or "launcher"
		local isChargeWeapon = (aimMode == "launcher" or aimMode == "throw" or aimMode == "homing")
		local reticleTargetWorld = mouseWorldPos

		if aimMode == "homing" then
			if homingLockedPos then
				lockBeaconGui.Enabled = true
				lockBeaconAnchor.Position = Vector3.new(homingLockedPos.X, homingLockedPos.Y, Config.PLANE_Z + 2.0)
				lockDiamond.Rotation = (now * 90) % 360
				local pulse = 32 + math.sin(now * 9) * 5
				lockRing.Size = UDim2.fromOffset(pulse, pulse)
			else
				local mag = findMagneticTarget(mouseWorldPos)
				reticleTargetWorld = Vector3.new(mag.X, mag.Y, Config.PLANE_Z)
				lockBeaconGui.Enabled = false
			end
		else
			lockBeaconGui.Enabled = false
		end

		if aimMode == "warp" then
			if now - lastWarpCheckTime > 0.08 or (mouseWorldPos - lastWarpCheckPos).Magnitude > 1.5 then
				lastWarpCheckPos = mouseWorldPos
				lastWarpCheckTime = now
				lastWarpClear = isLocalWarpSpotClear(mouseWorldPos)
			end
		end

		local aimAssistAttr = player:GetAttribute("HasAimAssist")
		local aimAssistEnabled = if typeof(aimAssistAttr) == "boolean"
			then aimAssistAttr
			else Config.AIM_ASSIST.ENABLED_BY_DEFAULT

		SkinRuntime.setChargeBoost(if isCharging then chargePower else 0)

		aimReticle.update({
			weapon = currentWeapon,
			mode = aimMode,
			now = now,
			hrpPos = hrp.Position,
			shoulderPos = shoulderPos,
			aimDir = aimDir,
			mouseWorldPos = reticleTargetWorld,
			isWarpClear = lastWarpClear,
			homingLocked = homingLockedPos ~= nil,
			homingTargetPos = homingLockedPos,
			isCharging = isCharging,
			chargePower = chargePower,
			aimAssistEnabled = aimAssistEnabled,
			shooterChar = char,
			terrainRayParams = terrainRayParams,
		})

		-- Contextual action hint matching each weapon's true purpose (zero misleading charge prompts!)
		if not isJumpCharging and not isCharging then
			if now < localWarpNoticeUntil then
				chargeLabel.TextColor3 = UITheme.Colors.AccentGold
				chargeLabel.Text = localWarpNotice
			elseif jetActive or jetFuel < Config.JETBOOSTER.MAX_FUEL - 0.05 then
				local pct = math.clamp(jetFuel / Config.JETBOOSTER.MAX_FUEL, 0, 1)
				barBg.Visible = true
				barFill.Size = UDim2.fromScale(pct, 1)
				barFill.BackgroundColor3 = UITheme.Colors.AccentBlue:Lerp(Color3.fromRGB(255, 88, 62), 1 - pct)
				chargeLabel.TextColor3 = UITheme.Colors.TextPrimary
				chargeLabel.Text = string.format("เชื้อเพลิง %d%%", math.floor(pct * 100 + 0.5))
			elseif aimMode == "homing" and not homingLockedPos then
				chargeLabel.TextColor3 = UITheme.WeaponsMeta.HomingRocket.Color
				chargeLabel.Text = "คลิกเพื่อล็อกเป้าหมาย"
				barBg.Visible = false
			elseif aimMode == "sky" then
				local wm = UITheme.WeaponsMeta[currentWeapon]
				chargeLabel.TextColor3 = if wm then wm.Color else UITheme.Colors.AccentOrange
				chargeLabel.Text = "ชี้จุดแล้วคลิก! ทิ้งจากฟ้าทันที"
				barBg.Visible = false
			elseif aimMode == "warp" then
				chargeLabel.TextColor3 = if lastWarpClear then UITheme.WeaponsMeta.WarpPad.Color else UITheme.Colors.AccentRed
				chargeLabel.Text = if lastWarpClear then "คลิกจุดว่างเพื่อวาป" else "จุดนี้ติดพื้น!"
				barBg.Visible = false
			elseif aimMode == "deploy" then
				chargeLabel.TextColor3 = UITheme.WeaponsMeta.LandMine.Color
				chargeLabel.Text = "คลิกวางกับดักตรงหน้า"
				barBg.Visible = false
			elseif aimMode == "remote" then
				chargeLabel.TextColor3 = UITheme.WeaponsMeta.TurboChicken.Color
				chargeLabel.Text = "คลิกปล่อยไก่ · บังคับด้วยเมาส์"
				barBg.Visible = false
			elseif aimMode == "self" then
				local wm = UITheme.WeaponsMeta[currentWeapon]
				chargeLabel.TextColor3 = if wm then wm.Color else UITheme.Colors.TextPrimary
				chargeLabel.Text = if currentWeapon == "MedCrate" then "คลิกเพื่อฟื้นเลือด +30 HP" else "คลิกเพื่อข้ามตา"
				barBg.Visible = false
			elseif grappleHooks[player.UserId] then
				chargeLabel.TextColor3 = UITheme.WeaponsMeta.Grapple.Color
				chargeLabel.Text = "A/D แกว่ง · W/S ดึง-ผ่อน · Space ดีด · คลิกขวา ปล่อย"
				barBg.Visible = false
			elseif barBg.Visible or (localWarpNotice ~= "" and chargeLabel.Text == localWarpNotice) or chargeLabel.Text ~= "" then
				barBg.Visible = false
				chargeLabel.Text = ""
				localWarpNotice = ""
			end
		end

		-- Hide local player's overhead Name/HP tag while charging so the power wedge is NEVER obscured at any angle!
		local myHead = char:FindFirstChild("Head")
		local myTag = myHead and myHead:FindFirstChild("WormsTag") :: BillboardGui?
		if myTag then
			myTag.Enabled = not (isCharging or isJumpCharging)
		end

		-- Power charge wedge strictly for charge weapons (launcher / throw / homing)
		for i, seg in chargeSegs do
			local threshold = i / NUM_SEGS
			if isCharging and isChargeWeapon and chargePower >= threshold - (1 / NUM_SEGS) then
				local d = 3.8 + (i / NUM_SEGS) * (Config.BAZOOKA.AIM_CROSSHAIR_DIST - 6.2)
				seg.CFrame = CFrame.new(shoulderPos + Vector3.new(aimDir.X, aimDir.Y, 0.2) * d) * CFrame.Angles(0, 0, aimAngle)
				seg.Transparency = 0.05
			else
				seg.Transparency = 1
			end
		end
	end

	-- Trauma-based decaying screen shake using summed sines + roll (per game-feel skill!)
	local shakeOffset = Vector3.zero
	local shakeRoll = 0
	if trauma > 0.001 then
		trauma = math.max(0, trauma - Config.FEEDBACK.SHAKE_DECAY * dt)
		local shake = trauma * trauma
		shakeTime += dt * 32
		local maxOff = Config.FEEDBACK.MAX_OFFSET
		shakeOffset = Vector3.new(
			math.sin(shakeTime * 1.7) * maxOff * shake,
			math.sin(shakeTime * 2.3) * maxOff * shake,
			0
		)
		shakeRoll = math.rad(Config.FEEDBACK.MAX_ROLL_DEG) * shake * math.sin(shakeTime * 1.1)
	end

	local camPos = Vector3.new(camFocus.X, camFocus.Y, Config.PLANE_Z + currentCamZ) + shakeOffset
	camera.CFrame = CFrame.lookAt(camPos, camFocus + shakeOffset) * CFrame.Angles(0, 0, shakeRoll)
end)

-- ==========================================================
-- Live Burning Status VFX & Overhead Badge (for Players & Practice Bots!)
-- ==========================================================
do
local burnFXMap: { [Model]: { att: Attachment, badge: BillboardGui, lbl: TextLabel } } = {}

local function syncModelBurnFX(model: Model)
	local isBurning = (model:GetAttribute("IsBurning") == true)
	local timeLeft = model:GetAttribute("BurnTimeLeft") or 0
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = model:FindFirstChildOfClass("Humanoid")

	if not isBurning or not model.Parent or not hrp or not hum or hum.Health <= 0 then
		local old = burnFXMap[model]
		if old then
			if old.att and old.att.Parent then old.att:Destroy() end
			if old.badge and old.badge.Parent then old.badge:Destroy() end
			burnFXMap[model] = nil
		end
		if model == player.Character then
			refreshLocalStatusHud()
		end
		return
	end

	local entry = burnFXMap[model]
	if not entry or not entry.att.Parent then
		local att = Instance.new("Attachment")
		att.Name = "BurnStatusFX"
		att.Position = Vector3.new(0, 0.2, 0.2)
		att.Parent = hrp

		local flames = Instance.new("ParticleEmitter")
		flames.Texture = "rbxasset://textures/particles/fire_main.dds"
		flames.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 248, 148)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 118, 28)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 28, 12)),
		})
		flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.55), NumberSequenceKeypoint.new(1, 0.25) })
		flames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.08), NumberSequenceKeypoint.new(1, 1) })
		flames.LightEmission = 0.92
		flames.Lifetime = NumberRange.new(0.32, 0.65)
		flames.Rate = 22
		flames.Speed = NumberRange.new(2.2, 5.2)
		flames.SpreadAngle = Vector2.new(35, 35)
		flames.Acceleration = Vector3.new(0, 7.5, 0)
		flames.Parent = att

		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(68, 56, 52), Color3.fromRGB(132, 132, 138))
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 2.4) })
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		smoke.Lifetime = NumberRange.new(0.7, 1.3)
		smoke.Rate = 7
		smoke.Speed = NumberRange.new(1.5, 3.0)
		smoke.Acceleration = Vector3.new(0, 4.5, 0)
		smoke.Parent = att

		local gl = Instance.new("PointLight")
		gl.Color = Color3.fromRGB(255, 128, 36)
		gl.Brightness = 2.4
		gl.Range = 12
		gl.Shadows = false
		gl.Parent = att

		local head = (model:FindFirstChild("Head") :: BasePart?) or hrp
		local badge = Instance.new("BillboardGui")
		badge.Name = "BurnStatusBadge"
		badge.Size = UDim2.fromOffset(102, 22)
		badge.StudsOffset = Vector3.zero
		badge.StudsOffsetWorldSpace = Vector3.new(0, 7.1, 0)
		badge.AlwaysOnTop = true
		badge.Parent = head

		local pill = Instance.new("Frame")
		pill.Size = UDim2.fromScale(1, 1)
		pill.BackgroundColor3 = Color3.fromRGB(72, 22, 12)
		pill.BackgroundTransparency = 0.08
		pill.BorderSizePixel = 0
		pill.Parent = badge
		UITheme.addCorner(pill, UITheme.Radii.Pill)
		UITheme.addStroke(pill, Color3.fromRGB(255, 148, 42), 1.5, 0.08)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Display
		lbl.TextSize = 12
		lbl.TextColor3 = Color3.fromRGB(255, 228, 118)
		lbl.TextStrokeColor3 = Color3.fromRGB(24, 8, 4)
		lbl.TextStrokeTransparency = 0.25
		lbl.Parent = pill

		entry = { att = att, badge = badge, lbl = lbl }
		burnFXMap[model] = entry
	end

	entry.lbl.Text = string.format("🔥 เผาไหม้ · %ds", math.max(1, math.ceil(timeLeft)))
	if model == player.Character then
		refreshLocalStatusHud()
	end
end

local function watchBurnModel(model: Model)
	if not model:IsA("Model") then return end
	model:GetAttributeChangedSignal("IsBurning"):Connect(function() syncModelBurnFX(model) end)
	model:GetAttributeChangedSignal("BurnTimeLeft"):Connect(function() syncModelBurnFX(model) end)
	model.AncestryChanged:Connect(function()
		if not model.Parent then syncModelBurnFX(model) end
	end)
	syncModelBurnFX(model)
end

for _, p in Players:GetPlayers() do
	if p.Character then watchBurnModel(p.Character) end
	p.CharacterAdded:Connect(watchBurnModel)
end
Players.PlayerAdded:Connect(function(p)
	p.CharacterAdded:Connect(watchBurnModel)
end)

task.spawn(function()
	local bf = workspace:WaitForChild("BoomBots", 10)
	if not bf then return end
	for _, b in bf:GetChildren() do
		if b:IsA("Model") then watchBurnModel(b) end
	end
	bf.ChildAdded:Connect(function(c)
		if c:IsA("Model") then watchBurnModel(c) end
	end)
end)
end

-- ==========================================================
-- Frozen Status VFX: icy shell + overhead "skip turn" badge.
-- Server clears IsFrozen immediately when the model takes any damage.
-- ==========================================================
do
local freezeFXMap: { [Model]: { block: Part, badge: BillboardGui, lbl: TextLabel, hrp: BasePart } } = {}
local freezeWatchedModels = setmetatable({}, { __mode = "k" })
local freezeWatchedFolders = setmetatable({}, { __mode = "k" })
local freezeStepConn: RBXScriptConnection? = nil

local function ensureFreezeStepConn()
	if next(freezeFXMap) == nil then
		if freezeStepConn then
			freezeStepConn:Disconnect()
			freezeStepConn = nil
		end
		return
	end
	if freezeStepConn then
		return
	end
	freezeStepConn = RunService.RenderStepped:Connect(function()
		for _, entry in freezeFXMap do
			if entry.hrp.Parent and entry.block.Parent then
				entry.block.CFrame = entry.hrp.CFrame * CFrame.new(0, 0.2, 0)
			end
		end
	end)
end

local function spawnFreezeBreak(pos: Vector3)
	spawnDustPuff(pos, 3, Color3.fromRGB(196, 238, 255), 4.2, 2.3)
	for i = 1, 6 do
		local ang = (i / 6) * math.pi * 2 + math.random() * 0.3
		local shard = makeFXPart(fxFolder, Vector3.new(0.45, 1.1 + math.random() * 0.8, 0.45), if i % 2 == 0 then Color3.fromRGB(232, 250, 255) else Color3.fromRGB(136, 220, 255), Enum.Material.Ice, Enum.PartType.Block, 0.12)
		shard.CFrame = CFrame.new(pos + Vector3.new(0, 0.2, 1.7)) * CFrame.Angles(0, 0, ang)
		TweenService:Create(shard, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * 4.0, math.sin(ang) * 3.0 + 1.5, 1.7)) * CFrame.Angles(0, math.rad(70), ang + math.rad(50)),
			Size = Vector3.new(0.16, 0.55, 0.16),
			Transparency = 1,
		}):Play()
		task.delay(0.42, function()
			releaseFXPart(shard)
		end)
	end
end

local function syncModelFreezeFX(model: Model)
	local isFrozen = model:GetAttribute("IsFrozen") == true
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = model:FindFirstChildOfClass("Humanoid")
	local entry = freezeFXMap[model]

	if not isFrozen or not model.Parent or not hrp or not hum or hum.Health <= 0 then
		if entry then
			freezeFXMap[model] = nil
			ensureFreezeStepConn()
			if entry.block and entry.block.Parent then
				releaseFXPart(entry.block)
			end
			-- Shatter only when a living target thaws from damage, not on respawn/despawn.
			if model.Parent and hrp and hum and hum.Health > 0 then
				spawnFreezeBreak(hrp.Position + Vector3.new(0, 0.4, 0))
			end
		end
		if model == player.Character then
			refreshLocalStatusHud()
		end
		return
	end

	local turns = math.max(1, math.floor(model:GetAttribute("FrozenSkipTurns") or 1))
	if not entry or not entry.block.Parent then
		if entry and entry.block then
			entry.block:Destroy()
		end
		local block = makeFXPart(fxFolder, Vector3.new(4.7, 5.8, 3.8), Color3.fromRGB(164, 224, 250), Enum.Material.Ice, Enum.PartType.Block, 0.58)
		block.Name = "FreezeShell"
		block.Reflectance = 0.06
		block.CastShadow = false
		block.CFrame = hrp.CFrame * CFrame.new(0, 0.2, 0)

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(126, 220, 255)
		light.Brightness = 1.0
		light.Range = 7
		light.Shadows = false
		light.Parent = block

		local badge = Instance.new("BillboardGui")
		badge.Name = "FreezeStatusBadge"
		badge.Size = UDim2.fromOffset(178, 22)
		badge.StudsOffsetWorldSpace = Vector3.new(0, 3.3, 0)
		badge.AlwaysOnTop = true
		badge.Parent = block

		local pill = Instance.new("Frame")
		pill.Size = UDim2.fromScale(1, 1)
		pill.BackgroundColor3 = Color3.fromRGB(10, 36, 58)
		pill.BackgroundTransparency = 0.14
		pill.BorderSizePixel = 0
		pill.Parent = badge
		UITheme.addCorner(pill, UITheme.Radii.Pill)
		UITheme.addStroke(pill, Color3.fromRGB(140, 232, 255), 1.4, 0.08)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = UITheme.Fonts.Display
		lbl.TextSize = 12
		lbl.TextColor3 = Color3.fromRGB(220, 249, 255)
		lbl.TextStrokeColor3 = Color3.fromRGB(4, 18, 30)
		lbl.TextStrokeTransparency = 0.2
		lbl.Parent = pill

		entry = { block = block, badge = badge, lbl = lbl, hrp = hrp }
		freezeFXMap[model] = entry
		ensureFreezeStepConn()
	end
	entry.hrp = hrp

	entry.lbl.Text = string.format("❄ แช่แข็ง · ข้ามตา %d เทิร์น", turns)
	if model == player.Character then
		refreshLocalStatusHud()
	end
end

local function watchFreezeModel(instance: Instance)
	if not instance:IsA("Model") then return end
	local model = instance :: Model
	if freezeWatchedModels[model] then return end
	freezeWatchedModels[model] = true
	model:GetAttributeChangedSignal("IsFrozen"):Connect(function() syncModelFreezeFX(model) end)
	model:GetAttributeChangedSignal("FrozenSkipTurns"):Connect(function() syncModelFreezeFX(model) end)
	model.AncestryChanged:Connect(function()
		if not model.Parent then syncModelFreezeFX(model) end
	end)
	syncModelFreezeFX(model)
end

for _, p in Players:GetPlayers() do
	if p.Character then watchFreezeModel(p.Character) end
	p.CharacterAdded:Connect(watchFreezeModel)
end
Players.PlayerAdded:Connect(function(p)
	if p.Character then watchFreezeModel(p.Character) end
	p.CharacterAdded:Connect(watchFreezeModel)
end)

local function watchFreezeFolder(folder: Instance)
	if freezeWatchedFolders[folder] then return end
	freezeWatchedFolders[folder] = true
	for _, child in folder:GetChildren() do
		watchFreezeModel(child)
	end
	folder.ChildAdded:Connect(watchFreezeModel)
end

local function refreshBoomBotsFreezeWatch()
	local bf = workspace:FindFirstChild("BoomBots")
	if bf then
		watchFreezeFolder(bf)
	end
end
refreshBoomBotsFreezeWatch()
workspace.ChildAdded:Connect(function(child)
	if child.Name == "BoomBots" then
		watchFreezeFolder(child)
	end
end)
end
