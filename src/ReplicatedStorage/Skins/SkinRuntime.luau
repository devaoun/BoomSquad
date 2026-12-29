-- Skin System v2: Runtime Loader, Asset Cloner, Themed Aura & Centralized Gimmick Animator
-- Drives traveling bulb chase, lantern/star glow flicker, core breathing, charge escalation & per-pack live particle auras!
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SkinDesignSystem = require(script.Parent:WaitForChild("SkinDesignSystem"))
local SkinRegistry = require(script.Parent:WaitForChild("SkinRegistry"))

local SkinRuntime = {}

type GimmickRec = {
	part: BasePart,
	kind: string,
	baseColor: Color3,
	model: Model,
}

local activeGimmicks: { GimmickRec } = {}
local animatorStarted = false
local globalChargeBoost = 0 -- 0..1 live charge-up escalation!

local BULB_ORDER = {
	bulbR = 0, bulbG = 1, bulbY = 2, bulbB = 3,
	bulb1 = 0, bulb2 = 1, bulb3 = 2, bulb4 = 3,
}
local LEGACY_BULB_COLORS = {
	bulbR = Color3.fromRGB(255, 58, 68),
	bulbG = Color3.fromRGB(52, 255, 128),
	bulbY = Color3.fromRGB(255, 224, 78),
	bulbB = Color3.fromRGB(72, 224, 255),
}

local function ensureAnimator()
	if animatorStarted or not RunService:IsClient() then return end
	animatorStarted = true
	local accum = 0
	RunService.Heartbeat:Connect(function(dt: number)
		if #activeGimmicks == 0 then return end
		accum += dt
		-- 30 Hz gimmick color tick (cuts C++ bridge Color writes by 50–85% on 60–240 FPS monitors with identical visual smoothness!)
		if accum < (1 / 30) then return end
		accum = 0
		local now = os.clock()
		local speed = 3.2 + globalChargeBoost * 6.8
		local i = #activeGimmicks
		while i >= 1 do
			local rec = activeGimmicks[i]
			if not rec.part.Parent or not rec.model.Parent then
				table.remove(activeGimmicks, i)
			else
				local k = rec.kind
				local bIdx = BULB_ORDER[k]
				if bIdx ~= nil then
					local phase = math.sin(now * speed - bIdx * 1.45)
					local glow = 0.25 + 0.75 * math.clamp((phase + 0.35) / 1.35, 0, 1)
					local c = LEGACY_BULB_COLORS[k] or rec.baseColor
					rec.part.Color = Color3.new(
						math.clamp(c.R * glow + 0.12, 0, 1),
						math.clamp(c.G * glow + 0.12, 0, 1),
						math.clamp(c.B * glow + 0.12, 0, 1)
					)
				elseif k == "lantern" or k == "core" or k == "glowA" then
					local flick = 0.84 + 0.16 * math.sin(now * (5.8 + globalChargeBoost * 6.0)) * math.cos(now * 3.4) + globalChargeBoost * 0.20
					rec.part.Color = Color3.new(
						math.clamp(rec.baseColor.R * flick, 0, 1),
						math.clamp(rec.baseColor.G * flick, 0, 1),
						math.clamp(rec.baseColor.B * flick, 0, 1)
					)
				elseif k == "star" or k == "nose" or k == "glowB" then
					local tw = 0.78 + 0.22 * math.sin(now * (4.2 + globalChargeBoost * 7.5)) + globalChargeBoost * 0.24
					rec.part.Color = Color3.new(
						math.clamp(rec.baseColor.R * tw, 0, 1),
						math.clamp(rec.baseColor.G * tw, 0, 1),
						math.clamp(rec.baseColor.B * tw, 0, 1)
					)
				end
			end
			i -= 1
		end
	end)
end

function SkinRuntime.setChargeBoost(power01: number)
	globalChargeBoost = math.clamp(power01 or 0, 0, 1)
end

function SkinRuntime.registerGimmickPart(model: Model, mp: BasePart, kind: string?, baseCol: Color3?)
	if not kind or not RunService:IsClient() then return end
	if not model:IsDescendantOf(workspace) then return end -- Skip static ViewportFrame previews for zero idle lag!
	ensureAnimator()
	table.insert(activeGimmicks, {
		part = mp,
		kind = kind,
		baseColor = baseCol or mp.Color,
		model = model,
	})
end

function SkinRuntime.getFolder(): Folder?
	return ReplicatedStorage:FindFirstChild("SkinMeshes") :: Folder?
end

-- Find which pack owns `assetName` so finishers & cloners apply exact calibrated pack overrides!
local function findPackByAsset(assetName: string): any?
	for _, pack in SkinRegistry.PACKS do
		if pack.Assets and pack.Assets[assetName] then
			return pack
		end
	end
	return nil
end

-- Clone any preloaded Skin v2 Blender asset with semantic PBR colors & preserved UV TextureIDs!
function SkinRuntime.cloneAsset(assetName: string, parent: Instance?, scale: number?, anchored: boolean?, castShadow: boolean?, packOverride: any?): (Model?, Part?)
	local folder = SkinRuntime.getFolder()
	local tmpl = folder and folder:FindFirstChild(assetName)
	if not tmpl or not tmpl:IsA("Model") then
		return nil, nil
	end
	local pack = packOverride or findPackByAsset(assetName)
	local ov = SkinDesignSystem.buildPackOverrides(pack)

	local clone = tmpl:Clone()
	clone.Name = assetName
	local pivot = clone:FindFirstChild("MeshPivot") :: Part?
	if not pivot then
		clone:Destroy()
		return nil, nil
	end
	local isAnchored = if anchored == nil then true else anchored
	pivot.Anchored = isAnchored
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	for _, d in clone:GetChildren() do
		if d:IsA("MeshPart") then
			d.Anchored = isAnchored
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = if castShadow == nil then true else castShadow
			local gimmick, gCol = SkinDesignSystem.applyPartStyle(d, ov)
			if not isAnchored then
				local w = Instance.new("WeldConstraint")
				w.Part0 = pivot
				w.Part1 = d
				w.Parent = d
			end
			if gimmick then
				SkinRuntime.registerGimmickPart(clone, d, gimmick, gCol)
			end
		end
	end
	if scale and math.abs(scale - 1) > 0.01 then
		clone:ScaleTo(scale)
	end
	if parent then
		clone.Parent = parent
	end
	return clone, pivot
end

-- Attach cohesive theme-matched ambient particles + warm/colored PointLight onto any live held weapon or projectile!
function SkinRuntime.attachThemeAura(model: Model, pivot: BasePart, pack: any)
	if model:FindFirstChild("SkinThemeAuraAtt", true) then return end
	local aura = pack.Aura or {}
	local att = Instance.new("Attachment")
	att.Name = "SkinThemeAuraAtt"
	att.Position = Vector3.new(0, 0.55, 0)
	att.Parent = pivot

	local p1 = Instance.new("ParticleEmitter")
	p1.Name = "PrimaryMote"
	p1.Texture = aura.Texture or "rbxasset://textures/particles/sparkles_main.dds"
	p1.Color = ColorSequence.new(aura.ColorA or Color3.new(1, 1, 1), aura.ColorB or pack.Accent)
	p1.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, aura.SizeMin or 0.16),
		NumberSequenceKeypoint.new(0.45, aura.SizeMid or 0.34),
		NumberSequenceKeypoint.new(1, 0),
	})
	p1.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.38),
		NumberSequenceKeypoint.new(1, 1),
	})
	p1.LightEmission = math.clamp(aura.LightEmission or 0.85, 0, 0.45)
	p1.Rate = math.clamp((aura.Rate or 14) * 0.55, 4, 9)
	p1.Lifetime = NumberRange.new(0.6, 1.25)
	p1.Speed = NumberRange.new(0.7, 2.0)
	p1.Acceleration = aura.Accel or Vector3.new(0, -2.5, 0)
	p1.SpreadAngle = Vector2.new(180, 180)
	p1.Parent = att

	local dust = Instance.new("ParticleEmitter")
	dust.Name = "AccentSpark"
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), pack.Accent)
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.45, 0.28),
		NumberSequenceKeypoint.new(1, 0),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.30),
		NumberSequenceKeypoint.new(0.55, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.LightEmission = 0.45
	dust.Rate = 5
	dust.Lifetime = NumberRange.new(0.4, 0.85)
	dust.Speed = NumberRange.new(0.8, 2.3)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Parent = att

	local glow = Instance.new("PointLight")
	glow.Name = "SkinThemeGlow"
	glow.Color = aura.LightColor or pack.Accent
	glow.Brightness = 0.9
	glow.Range = 11
	glow.Shadows = false
	glow.Parent = att
end

-- Back-compat alias for any external caller
SkinRuntime.attachSnowAura = SkinRuntime.attachThemeAura

-- Attach a preloaded v2 MeshPart model directly around an existing pivot (for held weapons, projectiles, gravestones)
local function attachAssetParts(targetModel: Model, pivot: BasePart, assetName: string, localOffset: CFrame?, scale: number?, anchorForPreview: boolean?, castShadow: boolean?, packOverride: any?): boolean
	local folder = SkinRuntime.getFolder()
	local tmpl = folder and folder:FindFirstChild(assetName)
	if not tmpl or not tmpl:IsA("Model") then
		return false
	end
	local pack = packOverride or findPackByAsset(assetName)
	local ov = SkinDesignSystem.buildPackOverrides(pack)
	local off = localOffset or CFrame.new()
	local sc = scale or 1.0
	local count = 0
	for _, desc in tmpl:GetChildren() do
		if desc:IsA("MeshPart") then
			local mp = desc:Clone()
			mp.CanCollide = false
			mp.CanQuery = false
			mp.CanTouch = false
			mp.Massless = true
			mp.CastShadow = if castShadow == nil then true else castShadow
			mp.Anchored = anchorForPreview and true or false
			local localCF = if math.abs(sc - 1) > 0.01
				then CFrame.new(desc.CFrame.Position * sc) * (desc.CFrame - desc.CFrame.Position)
				else desc.CFrame
			if math.abs(sc - 1) > 0.01 then
				mp.Size = desc.Size * sc
			end
			mp.CFrame = pivot.CFrame * off * localCF
			mp.Parent = targetModel
			local gimmick, gCol = SkinDesignSystem.applyPartStyle(mp, ov)
			if not anchorForPreview then
				local w = Instance.new("WeldConstraint")
				w.Part0 = pivot
				w.Part1 = mp
				w.Parent = mp
			end
			if gimmick then
				SkinRuntime.registerGimmickPart(targetModel, mp, gimmick, gCol)
			end
			count += 1
		end
	end
	return count > 0
end

function SkinRuntime.tryBuildWeapon(model: Model, pivot: BasePart, wName: string, skinId: string?, anchorForPreview: boolean?): (boolean, boolean)
	local pack = SkinRegistry.getPack(skinId)
	if not pack or not pack.IsV2 then
		return false, false
	end
	local overrideAsset = pack.WeaponOverrides[wName]
	if overrideAsset then
		local off = pack.PivotOffsets[wName] or CFrame.new()
		local ok = attachAssetParts(model, pivot, overrideAsset, off, 1.0, anchorForPreview, true, pack)
		if ok then
			if not anchorForPreview then
				SkinRuntime.attachThemeAura(model, pivot, pack)
			end
			return true, true
		end
	end
	return false, false
end

function SkinRuntime.attachSharedAccent(model: Model, pivot: BasePart, skinId: string?, anchorForPreview: boolean?)
	local pack = SkinRegistry.getPack(skinId)
	if not pack or not pack.IsV2 or not pack.SharedAccent then return end

	local minX, maxX = 999, -999
	local maxY = -999
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child ~= pivot then
			local lp = pivot.CFrame:PointToObjectSpace(child.Position)
			local hs = child.Size * 0.5
			minX = math.min(minX, lp.X - hs.X)
			maxX = math.max(maxX, lp.X + hs.X)
			maxY = math.max(maxY, lp.Y + hs.Y)
		end
	end
	local cx = if minX < maxX then (minX + maxX) * 0.5 else 0
	local topY = if maxY > -999 then maxY + 0.14 else 0.72
	attachAssetParts(model, pivot, pack.SharedAccent, CFrame.new(cx, topY, 0.28), 0.92, anchorForPreview, false, pack)
	if not anchorForPreview then
		SkinRuntime.attachThemeAura(model, pivot, pack)
	end
end

function SkinRuntime.tryBuildProjectile(targetModel: Model, pivot: BasePart, skinId: string?, scale: number?): boolean
	local pack = SkinRegistry.getPack(skinId)
	if not pack or not pack.IsV2 or not pack.ProjectileOverride then return false end
	local ok = attachAssetParts(targetModel, pivot, pack.ProjectileOverride, CFrame.new(), scale or 1.0, false, true, pack)
	if ok then
		SkinRuntime.attachThemeAura(targetModel, pivot, pack)
	end
	return ok
end

function SkinRuntime.tryBuildGravestone(targetModel: Model, pivot: BasePart, graveId: string?, anchorForPreview: boolean?): boolean
	local gDef = SkinRegistry.getGravestoneDef(graveId)
	if not gDef or not gDef.AssetName then return false end
	local pack = SkinRegistry.getPack(gDef.PackId)
	return attachAssetParts(targetModel, pivot, gDef.AssetName, CFrame.new(0, 0.15, 0), 1.0, anchorForPreview, true, pack)
end

function SkinRuntime.tryPlayFinisher(container: Instance, basePos: Vector3, skinId: string?, opts: any?): (boolean, Color3?, Color3?)
	local pack = SkinRegistry.getPack(skinId)
	if not pack or not pack.IsV2 or not pack.FinisherModule then
		return false, nil, nil
	end
	local finFolder = script.Parent:FindFirstChild("Finishers")
	local mod = finFolder and finFolder:FindFirstChild(pack.FinisherModule)
	if not mod or not mod:IsA("ModuleScript") then
		return false, nil, nil
	end
	local fnMod = require(mod)
	local pCol, sCol = fnMod.play(container, basePos, opts, pack)
	return true, pCol, sCol
end

return SkinRuntime
