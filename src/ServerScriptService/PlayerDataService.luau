-- Server-authoritative player profile, economy, purchases, cosmetics & sorted rank leaderboard
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local LobbyConfig = require(ReplicatedStorage.Shared.LobbyConfig)

local PlayerDataService = {}

type Profile = {
	Coins: number,
	Wins: number,
	Matches: number,
	RankPoints: number,
	OwnedSkins: { [string]: boolean },
	EquippedSkin: string,
	OwnedWeapons: { [string]: boolean },
	EquippedWeaponSkin: string,
	OwnedHats: { [string]: boolean },
	EquippedHat: string,
	OwnedAuras: { [string]: boolean },
	EquippedAura: string,
	OwnedExplosions: { [string]: boolean },
	EquippedExplosionSkin: string,
	OwnedGravestones: { [string]: boolean },
	EquippedGravestoneSkin: string,
}

local profiles: { [number]: Profile } = {}
local profileChangedListeners: { (Player, Profile) -> () } = {}
local dataStore: DataStore? = nil

-- Safe DataStore initialization (won't error in unpublished Studio places)
local function initDataStore()
	if RunService:IsStudio() and game.GameId == 0 then
		return
	end
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(LobbyConfig.DATASTORE_NAME)
	end)
	if ok then
		dataStore = store
	end
end

local function unlockAllForDev(prof: Profile)
	if not Config.DEV_UNLOCK_ALL then
		return
	end
	for _, item in LobbyConfig.SKIN_CATALOG do prof.OwnedSkins[item.Id] = true end
	for _, item in LobbyConfig.WEAPON_SHOP_CATALOG do prof.OwnedWeapons[item.Id] = true end
	for _, item in LobbyConfig.HAT_CATALOG do prof.OwnedHats[item.Id] = true end
	for _, item in LobbyConfig.AURA_CATALOG do prof.OwnedAuras[item.Id] = true end
	for _, item in LobbyConfig.EXPLOSION_CATALOG do prof.OwnedExplosions[item.Id] = true end
	for _, item in LobbyConfig.GRAVESTONE_CATALOG do prof.OwnedGravestones[item.Id] = true end
end

local function makeDefaultProfile(): Profile
	local prof: Profile = {
		Coins = LobbyConfig.STARTING_COINS,
		Wins = 0,
		Matches = 0,
		RankPoints = LobbyConfig.STARTING_RP,
		OwnedSkins = { classic = true },
		EquippedSkin = "classic",
		OwnedWeapons = { w_classic = true },
		EquippedWeaponSkin = "w_classic",
		OwnedHats = { none = true },
		EquippedHat = "none",
		OwnedAuras = { none = true },
		EquippedAura = "none",
		OwnedExplosions = { exp_classic = true },
		EquippedExplosionSkin = "exp_classic",
		OwnedGravestones = { grave_classic = true },
		EquippedGravestoneSkin = "grave_classic",
	}
	unlockAllForDev(prof)
	return prof
end

local function mergeProfile(raw: any): Profile
	local def = makeDefaultProfile()
	if type(raw) ~= "table" then
		return def
	end
	if type(raw.Coins) == "number" then def.Coins = math.max(0, math.floor(raw.Coins)) end
	if type(raw.Wins) == "number" then def.Wins = math.max(0, math.floor(raw.Wins)) end
	if type(raw.Matches) == "number" then def.Matches = math.max(0, math.floor(raw.Matches)) end
	if type(raw.RankPoints) == "number" then def.RankPoints = math.max(0, math.floor(raw.RankPoints)) end
	if type(raw.OwnedSkins) == "table" then
		for k, v in raw.OwnedSkins do
			if v == true and LobbyConfig.findById(LobbyConfig.SKIN_CATALOG, k) then
				def.OwnedSkins[k] = true
			end
		end
	end
	if type(raw.EquippedSkin) == "string" and def.OwnedSkins[raw.EquippedSkin] then
		def.EquippedSkin = raw.EquippedSkin
	end
	if type(raw.OwnedWeapons) == "table" then
		for k, v in raw.OwnedWeapons do
			if v == true and LobbyConfig.findById(LobbyConfig.WEAPON_SHOP_CATALOG, k) then
				def.OwnedWeapons[k] = true
			end
		end
	end
	if type(raw.EquippedWeaponSkin) == "string" and def.OwnedWeapons[raw.EquippedWeaponSkin] then
		def.EquippedWeaponSkin = raw.EquippedWeaponSkin
	end
	if type(raw.OwnedHats) == "table" then
		for k, v in raw.OwnedHats do
			if v == true and LobbyConfig.findById(LobbyConfig.HAT_CATALOG, k) then
				def.OwnedHats[k] = true
			end
		end
	end
	if type(raw.EquippedHat) == "string" and def.OwnedHats[raw.EquippedHat] then
		def.EquippedHat = raw.EquippedHat
	end
	if type(raw.OwnedAuras) == "table" then
		for k, v in raw.OwnedAuras do
			if v == true and LobbyConfig.findById(LobbyConfig.AURA_CATALOG, k) then
				def.OwnedAuras[k] = true
			end
		end
	end
	if type(raw.EquippedAura) == "string" and def.OwnedAuras[raw.EquippedAura] then
		def.EquippedAura = raw.EquippedAura
	end
	if type(raw.OwnedExplosions) == "table" then
		for k, v in raw.OwnedExplosions do
			if v == true and LobbyConfig.findById(LobbyConfig.EXPLOSION_CATALOG, k) then
				def.OwnedExplosions[k] = true
			end
		end
	end
	if type(raw.EquippedExplosionSkin) == "string" and def.OwnedExplosions[raw.EquippedExplosionSkin] then
		def.EquippedExplosionSkin = raw.EquippedExplosionSkin
	end
	if type(raw.OwnedGravestones) == "table" then
		for k, v in raw.OwnedGravestones do
			if v == true and LobbyConfig.findById(LobbyConfig.GRAVESTONE_CATALOG, k) then
				def.OwnedGravestones[k] = true
			end
		end
	end
	if type(raw.EquippedGravestoneSkin) == "string" and def.OwnedGravestones[raw.EquippedGravestoneSkin] then
		def.EquippedGravestoneSkin = raw.EquippedGravestoneSkin
	end
	unlockAllForDev(def)
	return def
end

local function cloneSet(t: { [string]: boolean }): { [string]: boolean }
	local out = {}
	for k, v in t do
		if v then out[k] = true end
	end
	return out
end

local function syncAttributes(player: Player, prof: Profile)
	local rank = LobbyConfig.getRank(prof.RankPoints)
	player:SetAttribute("Coins", prof.Coins)
	player:SetAttribute("Wins", prof.Wins)
	player:SetAttribute("RankPoints", prof.RankPoints)
	player:SetAttribute("RankName", rank.Thai)
	player:SetAttribute("EquippedSkin", prof.EquippedSkin)
	player:SetAttribute("EquippedWeaponSkin", prof.EquippedWeaponSkin)
	player:SetAttribute("EquippedHat", prof.EquippedHat)
	player:SetAttribute("EquippedAura", prof.EquippedAura)
	player:SetAttribute("EquippedExplosionSkin", prof.EquippedExplosionSkin)
	player:SetAttribute("EquippedGravestoneSkin", prof.EquippedGravestoneSkin)
end

local function notifyChanged(player: Player, prof: Profile)
	syncAttributes(player, prof)
	for _, cb in profileChangedListeners do
		task.spawn(cb, player, prof)
	end
end

function PlayerDataService.init()
	initDataStore()
end

function PlayerDataService.onProfileChanged(cb: (Player, Profile) -> ())
	table.insert(profileChangedListeners, cb)
end

function PlayerDataService.load(player: Player): Profile
	local loaded: any = nil
	if dataStore then
		local ok, res = pcall(function()
			return dataStore:GetAsync("u_" .. tostring(player.UserId))
		end)
		if ok then
			loaded = res
		end
	end
	local prof = mergeProfile(loaded)
	profiles[player.UserId] = prof
	notifyChanged(player, prof)
	return prof
end

function PlayerDataService.save(player: Player)
	local prof = profiles[player.UserId]
	if not prof or not dataStore then
		return
	end
	local payload = {
		Coins = prof.Coins,
		Wins = prof.Wins,
		Matches = prof.Matches,
		RankPoints = prof.RankPoints,
		OwnedSkins = cloneSet(prof.OwnedSkins),
		EquippedSkin = prof.EquippedSkin,
		OwnedWeapons = cloneSet(prof.OwnedWeapons),
		EquippedWeaponSkin = prof.EquippedWeaponSkin,
		OwnedHats = cloneSet(prof.OwnedHats),
		EquippedHat = prof.EquippedHat,
		OwnedAuras = cloneSet(prof.OwnedAuras),
		EquippedAura = prof.EquippedAura,
		OwnedExplosions = cloneSet(prof.OwnedExplosions),
		EquippedExplosionSkin = prof.EquippedExplosionSkin,
		OwnedGravestones = cloneSet(prof.OwnedGravestones),
		EquippedGravestoneSkin = prof.EquippedGravestoneSkin,
	}
	pcall(function()
		dataStore:SetAsync("u_" .. tostring(player.UserId), payload)
	end)
end

function PlayerDataService.get(player: Player): Profile
	local prof = profiles[player.UserId]
	if not prof then
		prof = makeDefaultProfile()
		profiles[player.UserId] = prof
		syncAttributes(player, prof)
	end
	return prof
end

function PlayerDataService.getSnapshot(player: Player)
	local prof = PlayerDataService.get(player)
	return {
		Coins = prof.Coins,
		Wins = prof.Wins,
		Matches = prof.Matches,
		RankPoints = prof.RankPoints,
		OwnedSkins = cloneSet(prof.OwnedSkins),
		EquippedSkin = prof.EquippedSkin,
		OwnedWeapons = cloneSet(prof.OwnedWeapons),
		EquippedWeaponSkin = prof.EquippedWeaponSkin,
		OwnedHats = cloneSet(prof.OwnedHats),
		EquippedHat = prof.EquippedHat,
		OwnedAuras = cloneSet(prof.OwnedAuras),
		EquippedAura = prof.EquippedAura,
		OwnedExplosions = cloneSet(prof.OwnedExplosions),
		EquippedExplosionSkin = prof.EquippedExplosionSkin,
		OwnedGravestones = cloneSet(prof.OwnedGravestones),
		EquippedGravestoneSkin = prof.EquippedGravestoneSkin,
	}
end

function PlayerDataService.getGravestoneSkin(player: Player): string
	local prof = PlayerDataService.get(player)
	return prof.EquippedGravestoneSkin or "grave_classic"
end

function PlayerDataService.getSkinColors(player: Player): (Color3, Color3, Color3)
	local prof = PlayerDataService.get(player)
	local skin = LobbyConfig.findById(LobbyConfig.SKIN_CATALOG, prof.EquippedSkin) or LobbyConfig.SKIN_CATALOG[1]
	return skin.Shirt, skin.Pants, skin.Skin
end

function PlayerDataService.getWeaponSkin(player: Player)
	local prof = PlayerDataService.get(player)
	return LobbyConfig.findById(LobbyConfig.WEAPON_SHOP_CATALOG, prof.EquippedWeaponSkin) or LobbyConfig.WEAPON_SHOP_CATALOG[1]
end

-- Server-validated buy or equip handler
function PlayerDataService.purchaseOrEquip(player: Player, category: string, itemId: string): (boolean, string, any)
	if typeof(category) ~= "string" or typeof(itemId) ~= "string" then
		return false, "คำสั่งไม่ถูกต้อง", PlayerDataService.getSnapshot(player)
	end
	local prof = PlayerDataService.get(player)

	local catalog: { any }? = nil
	local ownedTable: { [string]: boolean }? = nil
	local equippedKey: string = ""

	if category == "skin" then
		catalog = LobbyConfig.SKIN_CATALOG
		ownedTable = prof.OwnedSkins
		equippedKey = "EquippedSkin"
	elseif category == "weapon" then
		catalog = LobbyConfig.WEAPON_SHOP_CATALOG
		ownedTable = prof.OwnedWeapons
		equippedKey = "EquippedWeaponSkin"
	elseif category == "hat" then
		catalog = LobbyConfig.HAT_CATALOG
		ownedTable = prof.OwnedHats
		equippedKey = "EquippedHat"
	elseif category == "aura" then
		catalog = LobbyConfig.AURA_CATALOG
		ownedTable = prof.OwnedAuras
		equippedKey = "EquippedAura"
	elseif category == "explosion" then
		catalog = LobbyConfig.EXPLOSION_CATALOG
		ownedTable = prof.OwnedExplosions
		equippedKey = "EquippedExplosionSkin"
	elseif category == "gravestone" then
		catalog = LobbyConfig.GRAVESTONE_CATALOG
		ownedTable = prof.OwnedGravestones
		equippedKey = "EquippedGravestoneSkin"
	else
		return false, "หมวดสินค้าไม่ถูกต้อง", PlayerDataService.getSnapshot(player)
	end

	local item = LobbyConfig.findById(catalog, itemId)
	if not item then
		return false, "ไม่พบสินค้านี้", PlayerDataService.getSnapshot(player)
	end

	local function setEquipped(id: string)
		if category == "skin" then
			prof.EquippedSkin = id
		elseif category == "weapon" then
			prof.EquippedWeaponSkin = id
		elseif category == "hat" then
			prof.EquippedHat = id
		elseif category == "aura" then
			prof.EquippedAura = id
		elseif category == "explosion" then
			prof.EquippedExplosionSkin = id
		elseif category == "gravestone" then
			prof.EquippedGravestoneSkin = id
		end
	end

	if ownedTable[itemId] then
		setEquipped(itemId)
		notifyChanged(player, prof)
		return true, "สวมใส่ " .. item.Name .. " แล้ว!", PlayerDataService.getSnapshot(player)
	end

	local price = math.max(0, math.floor(item.Price or 0))
	if prof.Coins < price then
		return false, string.format("Coins ไม่พอ (ขาดอีก %d)", price - prof.Coins), PlayerDataService.getSnapshot(player)
	end

	prof.Coins -= price
	ownedTable[itemId] = true
	setEquipped(itemId)
	notifyChanged(player, prof)
	return true, "ซื้อและสวมใส่ " .. item.Name .. " สำเร็จ!", PlayerDataService.getSnapshot(player)
end

-- Attach 3D Hat & Aura (pure Parts & Particles — zero rbxassetid 403 risk!)
function PlayerDataService.applyCosmeticsToCharacter(player: Player, character: Model)
	local prof = PlayerDataService.get(player)

	-- Clean previous cosmetics
	local oldHat = character:FindFirstChild("BoomHat")
	if oldHat then oldHat:Destroy() end
	local oldAura = character:FindFirstChild("BoomAura")
	if oldAura then oldAura:Destroy() end

	-- HAT
	local head = character:FindFirstChild("Head") :: BasePart?
	if head and prof.EquippedHat ~= "none" then
		local hatItem = LobbyConfig.findById(LobbyConfig.HAT_CATALOG, prof.EquippedHat)
		if hatItem then
			local hatModel = Instance.new("Model")
			hatModel.Name = "BoomHat"
			hatModel.Parent = character

			local function addHatPart(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?)
				local p = Instance.new("Part")
				p.Name = name
				p.Size = size
				p.Color = color
				p.Material = material
				p.Shape = shape or Enum.PartType.Block
				p.Anchored = false
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.Massless = true
				p.CFrame = head.CFrame * offset
				p.Parent = hatModel

				local w = Instance.new("WeldConstraint")
				w.Part0 = head
				w.Part1 = p
				w.Parent = p
				return p
			end

			local col = hatItem.Color
			if prof.EquippedHat == "cap" then
				addHatPart("Dome", Vector3.new(1.52, 0.72, 1.52), CFrame.new(0, 0.56, 0), col, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
				addHatPart("Visor", Vector3.new(1.24, 0.16, 0.9), CFrame.new(0, 0.42, -0.78), col, Enum.Material.SmoothPlastic)
			elseif prof.EquippedHat == "bucket" then
				addHatPart("Helmet", Vector3.new(1.66, 1.05, 1.66), CFrame.new(0, 0.48, 0), col, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
				addHatPart("Rim", Vector3.new(1.88, 0.2, 1.88), CFrame.new(0, 0.28, 0), Color3.fromRGB(56, 76, 44), Enum.Material.SmoothPlastic)
			elseif prof.EquippedHat == "tophat" then
				addHatPart("Brim", Vector3.new(2.0, 0.18, 2.0), CFrame.new(0, 0.66, 0), col, Enum.Material.SmoothPlastic)
				addHatPart("Crown", Vector3.new(1.36, 1.15, 1.36), CFrame.new(0, 1.24, 0), col, Enum.Material.SmoothPlastic)
				addHatPart("Band", Vector3.new(1.42, 0.24, 1.42), CFrame.new(0, 0.86, 0), Color3.fromRGB(238, 68, 56), Enum.Material.SmoothPlastic)
			elseif prof.EquippedHat == "crown" then
				addHatPart("Base", Vector3.new(1.44, 0.52, 1.44), CFrame.new(0, 0.78, 0), col, Enum.Material.Metal)
				local pts = {
					CFrame.new(-0.52, 1.12, -0.52),
					CFrame.new(0.52, 1.12, -0.52),
					CFrame.new(-0.52, 1.12, 0.52),
					CFrame.new(0.52, 1.12, 0.52),
					CFrame.new(0, 1.2, -0.56),
				}
				for i, off in pts do
					addHatPart("Spike" .. i, Vector3.new(0.32, 0.52, 0.32), off, col, Enum.Material.Metal)
				end
				addHatPart("Gem", Vector3.new(0.28, 0.28, 0.22), CFrame.new(0, 0.82, -0.76), Color3.fromRGB(255, 62, 72), Enum.Material.Neon, Enum.PartType.Ball)
			elseif prof.EquippedHat == "halo" then
				addHatPart("Ring", Vector3.new(0.18, 1.68, 1.68), CFrame.new(0, 1.28, 0) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.Neon, Enum.PartType.Cylinder)
			end
		end
	end

	-- AURA
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp and prof.EquippedAura ~= "none" then
		local auraItem = LobbyConfig.findById(LobbyConfig.AURA_CATALOG, prof.EquippedAura)
		if auraItem then
			local att = Instance.new("Attachment")
			att.Name = "BoomAura"
			att.Position = Vector3.new(0, -0.4, 0)
			att.Parent = hrp

			local emitter = Instance.new("ParticleEmitter")
			emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			emitter.Color = ColorSequence.new(auraItem.Color, Color3.fromRGB(255, 255, 255))
			emitter.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.65),
				NumberSequenceKeypoint.new(0.5, 1.05),
				NumberSequenceKeypoint.new(1, 0),
			})
			emitter.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(1, 1),
			})
			emitter.LightEmission = 0.85
			emitter.Rate = 18
			emitter.Lifetime = NumberRange.new(0.65, 1.2)
			emitter.Speed = NumberRange.new(2, 4.5)
			emitter.SpreadAngle = Vector2.new(180, 180)
			emitter.Parent = att
		end
	end
end

function PlayerDataService.getSortedLeaderboard()
	local entries = {}

	-- Live online players
	for _, p in Players:GetPlayers() do
		local prof = PlayerDataService.get(p)
		local rank = LobbyConfig.getRank(prof.RankPoints)
		table.insert(entries, {
			UserId = p.UserId,
			Name = p.DisplayName,
			Wins = prof.Wins,
			RankPoints = prof.RankPoints,
			Coins = prof.Coins,
			RankThai = rank.Thai,
			RankColor = rank.Color,
			IsBot = false,
		})
	end

	-- Merge mock benchmark rivals so board always stays populated & sorted
	for _, bot in LobbyConfig.MOCK_LEADERBOARD do
		local rank = LobbyConfig.getRank(bot.RankPoints)
		table.insert(entries, {
			UserId = 0,
			Name = bot.Name,
			Wins = bot.Wins,
			RankPoints = bot.RankPoints,
			Coins = bot.Coins,
			RankThai = rank.Thai,
			RankColor = rank.Color,
			IsBot = true,
		})
	end

	table.sort(entries, function(a, b)
		if a.RankPoints ~= b.RankPoints then
			return a.RankPoints > b.RankPoints
		end
		if a.Wins ~= b.Wins then
			return a.Wins > b.Wins
		end
		return a.Coins > b.Coins
	end)

	return entries
end

function PlayerDataService.grantReward(player: Player, coinsDelta: number, rpDelta: number)
	local prof = PlayerDataService.get(player)
	prof.Coins = math.max(0, math.floor(prof.Coins + coinsDelta))
	prof.RankPoints = math.max(0, math.floor(prof.RankPoints + rpDelta))
	notifyChanged(player, prof)
end

function PlayerDataService.cleanup(player: Player)
	PlayerDataService.save(player)
	profiles[player.UserId] = nil
end

return PlayerDataService
