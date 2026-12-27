-- Centralized Lobby, Shop, Wardrobe, Mode & Leaderboard Catalog (Boom Squad)
local SkinRegistry = require(script.Parent:WaitForChild("Skins"):WaitForChild("SkinRegistry"))
local LobbyConfig = {}

-- Placed high above and far from the 2.5D Battle Island (Z=0) so explosions & water never affect it
LobbyConfig.LOBBY_ORIGIN = Vector3.new(0, 120, 600)
LobbyConfig.PLAZA_RADIUS = 140
LobbyConfig.LOBBY_WALK_SPEED = 22
LobbyConfig.LOBBY_JUMP_POWER = 50
LobbyConfig.LOBBY_FALL_RESET_Y = 72

LobbyConfig.STARTING_COINS = 1500
LobbyConfig.STARTING_RP = 120
LobbyConfig.DATASTORE_NAME = "BoomSquad_PlayerData_v1"

-- Match Modes (1 room = max 8 players; 3 Solo + 3 Team)
LobbyConfig.MAX_ROOM_PLAYERS = 8

LobbyConfig.MODES = {
	-- แบบเดี่ยว (Solo / Free-for-All)
	{
		Id = "solo_2",
		Category = "solo",
		Name = "ห้อง 2 คน",
		ShortName = "เดี่ยว 2",
		Description = "ดวลเดี่ยว 1 ต่อ 1 ชิงแร้งค์สุดมันส์",
		MinPlayers = 2,
		MaxPlayers = 2,
		TeamSize = 1,
		CountdownSeconds = 5,
		RewardCoins = 120,
		RewardRP = 35,
		Color = Color3.fromRGB(58, 174, 255),
	},
	{
		Id = "solo_4",
		Category = "solo",
		Name = "ห้อง 4 คน",
		ShortName = "เดี่ยว 4",
		Description = "ตะลุมบอน 4 คน ใครรอดคนสุดท้ายชนะ",
		MinPlayers = 4,
		MaxPlayers = 4,
		TeamSize = 1,
		CountdownSeconds = 6,
		RewardCoins = 180,
		RewardRP = 45,
		Color = Color3.fromRGB(58, 208, 168),
	},
	{
		Id = "solo_8",
		Category = "solo",
		Name = "ห้อง 8 คน",
		ShortName = "เดี่ยว 8",
		Description = "ศึกเดือดเต็มห้อง 8 คน ระเบิดสนั่นเกาะ!",
		MinPlayers = 4,
		MaxPlayers = 8,
		TeamSize = 1,
		CountdownSeconds = 10,
		RewardCoins = 260,
		RewardRP = 65,
		Color = Color3.fromRGB(118, 134, 255),
	},
	-- แบบทีม (Team vs Team)
	{
		Id = "team_2v2",
		Category = "team",
		Name = "2 vs 2",
		ShortName = "2vs2",
		Description = "จับคู่ 2 คน ปะทะทีมตรงข้าม (รวม 4 คน)",
		MinPlayers = 4,
		MaxPlayers = 4,
		TeamSize = 2,
		TeamCount = 2,
		CountdownSeconds = 6,
		RewardCoins = 190,
		RewardRP = 45,
		Color = Color3.fromRGB(255, 168, 52),
	},
	{
		Id = "team_3v3",
		Category = "team",
		Name = "3 vs 3",
		ShortName = "3vs3",
		Description = "ทีมละ 3 คน ประสานงานถล่มเกาะ (รวม 6 คน)",
		MinPlayers = 6,
		MaxPlayers = 6,
		TeamSize = 3,
		TeamCount = 2,
		CountdownSeconds = 8,
		RewardCoins = 230,
		RewardRP = 55,
		Color = Color3.fromRGB(255, 118, 42),
	},
	{
		Id = "team_4v4",
		Category = "team",
		Name = "4 vs 4",
		ShortName = "4vs4",
		Description = "สงครามทีมใหญ่เต็มห้อง 8 คน (ทีมละ 4)",
		MinPlayers = 8,
		MaxPlayers = 8,
		TeamSize = 4,
		TeamCount = 2,
		CountdownSeconds = 10,
		RewardCoins = 280,
		RewardRP = 70,
		Color = Color3.fromRGB(238, 72, 92),
	},
}

-- Rank Tiers sorted highest -> lowest for easy lookup
LobbyConfig.RANKS = {
	{ Name = "Legend", Thai = "ตำนาน", MinRP = 1500, Color = Color3.fromRGB(255, 92, 168) },
	{ Name = "Diamond", Thai = "ไดมอนด์", MinRP = 1000, Color = Color3.fromRGB(92, 224, 255) },
	{ Name = "Platinum", Thai = "แพลทินัม", MinRP = 650, Color = Color3.fromRGB(118, 245, 200) },
	{ Name = "Gold", Thai = "โกลด์", MinRP = 380, Color = Color3.fromRGB(255, 212, 68) },
	{ Name = "Silver", Thai = "ซิลเวอร์", MinRP = 180, Color = Color3.fromRGB(205, 218, 235) },
	{ Name = "Bronze", Thai = "บรอนซ์", MinRP = 0, Color = Color3.fromRGB(208, 138, 86) },
}

function LobbyConfig.getRank(rp: number)
	local safeRp = math.max(0, rp or 0)
	for _, tier in LobbyConfig.RANKS do
		if safeRp >= tier.MinRP then
			return tier
		end
	end
	return LobbyConfig.RANKS[#LobbyConfig.RANKS]
end

-- Character Skins (pure Part colors so they always look crisp with zero missing textures)
LobbyConfig.SKIN_CATALOG = {
	{
		Id = "classic",
		Name = "คลาสสิกสกาย",
		Rarity = "เริ่มต้น",
		Price = 0,
		Shirt = Color3.fromRGB(58, 162, 245),
		Pants = Color3.fromRGB(48, 62, 86),
		Skin = Color3.fromRGB(255, 222, 92),
		Desc = "ชุดทีมมาตรฐาน Boom Squad",
	},
	{
		Id = "crimson",
		Name = "เพลิงภูเขาไฟ",
		Rarity = "หายาก",
		Price = 300,
		Shirt = Color3.fromRGB(232, 66, 52),
		Pants = Color3.fromRGB(54, 28, 32),
		Skin = Color3.fromRGB(255, 206, 118),
		Desc = "สายลุยร้อนแรง โดดเด่นกลางเกาะ",
	},
	{
		Id = "jungle",
		Name = "เรนเจอร์ป่าดิบ",
		Rarity = "ทั่วไป",
		Price = 250,
		Shirt = Color3.fromRGB(58, 178, 88),
		Pants = Color3.fromRGB(72, 62, 42),
		Skin = Color3.fromRGB(255, 228, 148),
		Desc = "พรางตัวเนียนบนหญ้าเกาะลอยฟ้า",
	},
	{
		Id = "frost",
		Name = "กัปตันน้ำแข็ง",
		Rarity = "หายาก",
		Price = 450,
		Shirt = Color3.fromRGB(92, 214, 255),
		Pants = Color3.fromRGB(42, 74, 118),
		Skin = Color3.fromRGB(224, 246, 255),
		Desc = "เยือกเย็นทุกนัด แม้ลมแรงสุดขีด",
	},
	{
		Id = "cyber",
		Name = "ไซเบอร์นีออน",
		Rarity = "เอพิก",
		Price = 750,
		Shirt = Color3.fromRGB(162, 76, 255),
		Pants = Color3.fromRGB(26, 28, 46),
		Skin = Color3.fromRGB(122, 252, 224),
		Desc = "สายล้ำยุค สว่างสะดุดตาทุกช็อต",
	},
	{
		Id = "royal_gold",
		Name = "ราชาทองคำ",
		Rarity = "ตำนาน",
		Price = 1200,
		Shirt = Color3.fromRGB(255, 202, 54),
		Pants = Color3.fromRGB(72, 44, 18),
		Skin = Color3.fromRGB(255, 236, 146),
		Desc = "ชุดแชมป์ประจำบิลบอร์ดอันดับ 1",
	},
}

-- Weapon Shop Items (cosmetic weapon finishes + unlockable arsenal themes)
-- RobuxPrice scaled strictly by 3D silhouette parts, glow tier, trail/aura VFX & custom finisher!
-- 4 Clean Valorant-inspired Skin Tiers (ธรรมดา → หายาก → ขั้นเทพ → ตำนาน)
LobbyConfig.SKIN_TIERS = {
	common = { Key = "common", Order = 1, Thai = "ธรรมดา", Eng = "Standard", Color = Color3.fromRGB(90, 159, 226), Symbol = "•" },
	rare = { Key = "rare", Order = 2, Thai = "หายาก", Eng = "Deluxe", Color = Color3.fromRGB(0, 196, 168), Symbol = "◆" },
	epic = { Key = "epic", Order = 3, Thai = "ขั้นเทพ", Eng = "Exclusive", Color = Color3.fromRGB(228, 92, 168), Symbol = "▲" },
	legend = { Key = "legend", Order = 4, Thai = "ตำนาน", Eng = "Ultra", Color = Color3.fromRGB(250, 214, 88), Symbol = "★" },
}
LobbyConfig.SKIN_TIER_ORDER = { "common", "rare", "epic", "legend" }

LobbyConfig.WEAPON_SHOP_CATALOG = {
	{
		Id = "w_classic",
		Name = "ชุดมาตรฐาน",
		ThemeName = "Standard Edition",
		Story = "ชุดอาวุธมาตรฐานประจำกองทัพ Boom Squad เรียบง่าย พร้อมลุยทุกสนาม!",
		Tier = "common",
		WeaponType = "All",
		WeaponLabel = "ทุกอาวุธ",
		Rarity = "ธรรมดา",
		Price = 0,
		RobuxPrice = 0,
		Primary = Color3.fromRGB(82, 114, 58),
		Accent = Color3.fromRGB(250, 210, 48),
		Trim = Color3.fromRGB(48, 52, 58),
		Material = "SmoothPlastic",
		FinisherName = "ประกายแสงมาตรฐาน",
		FinisherDesc = "ระเบิดการ์ตูนคลาสสิกสุดฮา",
		MaxLevel = 1,
		VFXTags = { "ทรงมาตรฐาน" },
		Variants = { Color3.fromRGB(82, 114, 58) },
		Desc = "บาซูก้า · ระเบิดมือ · ไม้ตีปลิว รุ่นดั้งเดิม",
	},
}

-- Explosion FX Skins (auto-populated below from SkinRegistry.EXPLOSIONS — 1:1 with Skin v2 Packs!)
LobbyConfig.EXPLOSION_CATALOG = {
	{
		Id = "exp_classic",
		Name = "บึ้มคลาสสิก",
		Rarity = "ธรรมดา",
		Tier = "common",
		Price = 0,
		RobuxPrice = 0,
		Core = Color3.fromRGB(255, 252, 198),
		Mid = Color3.fromRGB(255, 118, 28),
		Ring = Color3.fromRGB(255, 214, 72),
		Smoke = Color3.fromRGB(82, 86, 94),
		Spark = Color3.fromRGB(255, 168, 48),
		Desc = "ไฟส้ม-ควันเทา แบบมาตรฐานสุดมันส์",
	},
}

-- Gravestone / Tombstone Skins (auto-populated below from SkinRegistry.GRAVESTONES — all Blender UV!)
LobbyConfig.GRAVESTONE_CATALOG = {
	{
		Id = "grave_classic",
		Name = "ศิลาคลาสสิก",
		Rarity = "ธรรมดา",
		Tier = "common",
		Price = 0,
		RobuxPrice = 0,
		Primary = Color3.fromRGB(132, 138, 148),
		Accent = Color3.fromRGB(224, 232, 240),
		Desc = "ป้ายหินสลักไม้กางเขน R.I.P. สุดคลาสสิก",
	},
}

-- Wardrobe Hats (pure 3D geometric parts, zero asset 403 issues!)
LobbyConfig.HAT_CATALOG = {
	{ Id = "none", Name = "ไม่ใส่หมวก", Price = 0, Color = Color3.fromRGB(160, 174, 196), Desc = "โชว์ทรงผม/หัวแบบเรียบง่าย" },
	{ Id = "cap", Name = "หมวกแก๊ปแดง", Price = 150, Color = Color3.fromRGB(235, 62, 54), Desc = "สายซิ่งประจำเกาะ" },
	{ Id = "bucket", Name = "หมวกกันน็อกบึ้ม", Price = 280, Color = Color3.fromRGB(82, 118, 62), Desc = "กันสะเก็ดระเบิด (แฟชั่น)" },
	{ Id = "tophat", Name = "หมวกทรงสูงสุภาพ", Price = 420, Color = Color3.fromRGB(32, 36, 46), Desc = "ยิงเพื่อนตกเหวอย่างมีมารยาท" },
	{ Id = "crown", Name = "มงกุฎทองคำ", Price = 900, Color = Color3.fromRGB(255, 212, 52), Desc = "ของมันต้องมีสำหรับราชาบึ้ม" },
	{ Id = "halo", Name = "วงแหวนสวรรค์", Price = 700, Color = Color3.fromRGB(255, 242, 128), Desc = "ใสสะอาด...แต่พร้อมระเบิดทุกคน" },
}

-- Wardrobe Auras (pure ParticleEmitter / ring accent)
LobbyConfig.AURA_CATALOG = {
	{ Id = "none", Name = "ไม่มีออร่า", Price = 0, Color = Color3.fromRGB(160, 174, 196), Desc = "เรียบง่าย ไม่บังสายตา" },
	{ Id = "spark", Name = "ประกายทอง", Price = 300, Color = Color3.fromRGB(255, 224, 78), Desc = "ระยิบระยับรอบตัวตลอดเวลา" },
	{ Id = "flame", Name = "ออร่าเปลวไฟ", Price = 550, Color = Color3.fromRGB(255, 118, 36), Desc = "พลังเดือดพร้อมเปิดศึก" },
	{ Id = "frost", Name = "ละอองน้ำแข็ง", Price = 550, Color = Color3.fromRGB(92, 220, 255), Desc = "เย็นเฉียบระดับเซียน" },
	{ Id = "neon", Name = "คลื่นไซเบอร์", Price = 800, Color = Color3.fromRGB(186, 86, 255), Desc = "ออร่าม่วงนีออนสุดเท่" },
}

-- Sample NPC rival entries so the Rank Leaderboard Billboard is rich and sorted even in solo Studio tests
LobbyConfig.MOCK_LEADERBOARD = {
	{ Name = "บอสระเบิด99", Wins = 48, RankPoints = 1680, Coins = 5420, IsBot = true },
	{ Name = "น้องมิลค์สายโยน", Wins = 36, RankPoints = 1240, Coins = 3810, IsBot = true },
	{ Name = "ป๋าโฮมรัน", Wins = 29, RankPoints = 910, Coins = 2950, IsBot = true },
	{ Name = "ข้าวปั้นบึ้ม", Wins = 19, RankPoints = 680, Coins = 1890, IsBot = true },
	{ Name = "กัปตันลมแรง", Wins = 12, RankPoints = 430, Coins = 1120, IsBot = true },
	{ Name = "ต้าวกระเด็น", Wins = 6, RankPoints = 210, Coins = 640, IsBot = true },
}

-- Lucky Spin Wheel (left of Main Warp Gate; first spin free on session, paid spins use Coins)
LobbyConfig.WHEEL_SPIN_COST = 150
LobbyConfig.WHEEL_FREE_COOLDOWN_SEC = 1800 -- 30 minutes

LobbyConfig.WHEEL_PRIZES = {
	{ Id = "c50", Label = "50 C", Name = "50 Coins", Coins = 50, RP = 0, Weight = 24, Color = Color3.fromRGB(58, 172, 252) },
	{ Id = "c150", Label = "150 C", Name = "150 Coins", Coins = 150, RP = 0, Weight = 20, Color = Color3.fromRGB(48, 214, 152) },
	{ Id = "c100", Label = "100 C", Name = "100 Coins", Coins = 100, RP = 0, Weight = 22, Color = Color3.fromRGB(255, 148, 48) },
	{ Id = "rp20", Label = "+20 RP", Name = "+20 แต้ม RP", Coins = 0, RP = 20, Weight = 12, Color = Color3.fromRGB(168, 112, 248) },
	{ Id = "c300", Label = "300 C", Name = "300 Coins", Coins = 300, RP = 0, Weight = 10, Color = Color3.fromRGB(255, 206, 52) },
	{ Id = "rp50", Label = "+50 RP", Name = "+50 แต้ม RP", Coins = 0, RP = 50, Weight = 6, Color = Color3.fromRGB(244, 92, 148) },
	{ Id = "c500", Label = "500 C", Name = "500 Coins", Coins = 500, RP = 0, Weight = 4, Color = Color3.fromRGB(68, 224, 248) },
	{ Id = "c1000", Label = "1,000 C!", Name = "แจ็คพอต 1,000 Coins!", Coins = 1000, RP = 0, Weight = 2, Color = Color3.fromRGB(255, 192, 28) },
}

-- Zone metadata shared between LobbyBuilder (3D world) & LobbyClient (UI modals)
LobbyConfig.ZONES = {
	Play = { Id = "Play", Title = "เข้าสนามรบ", Prompt = "เลือกห้อง (สูงสุด 8 คน): เดี่ยว 2/4/8 · ทีม 2vs2/3vs3/4vs4", Offset = Vector3.new(0, 0, -92) },
	Practice = { Id = "PracticeSolo", Title = "ห้องฝึกซ้อม (SOLO)", Prompt = "กด [E] เพื่อลงสนามฝึกซ้อมทันที", Offset = Vector3.new(66, 0, -70) },
	LuckyWheel = { Id = "LuckyWheel", Title = "วงล้อนำโชค", Prompt = "กด [E] เพื่อหมุนวงล้อสุ่มรางวัล", Offset = Vector3.new(-66, 0, -70) },
	SkinShop = { Id = "SkinShop", Title = "ร้านค้าสกิน", Prompt = "เปิดร้านค้าสกิน", Offset = Vector3.new(-84, 0, -28) },
	WeaponShop = { Id = "WeaponShop", Title = "ร้านค้าอาวุธ", Prompt = "เปิดร้านค้าอาวุธ", Offset = Vector3.new(-82, 0, -20) },
	Wardrobe = { Id = "Wardrobe", Title = "ห้องแต่งตัว VIP", Prompt = "แต่งตัว & เปลี่ยนสกิน", Offset = Vector3.new(-76, 0, 30) },
	Leaderboard = { Id = "Leaderboard", Title = "ตารางจัดอันดับ", Prompt = "ดูบอร์ดอันดับแร้งค์", Offset = Vector3.new(82, 0, -22) },
}

-- Helper lookups
function LobbyConfig.getTierInfo(item: any?)
	if item and item.Tier and LobbyConfig.SKIN_TIERS[item.Tier] then
		return LobbyConfig.SKIN_TIERS[item.Tier]
	end
	local r = item and item.Rarity or "ธรรมดา"
	if r == "ตำนาน" then return LobbyConfig.SKIN_TIERS.legend
	elseif r == "ขั้นเทพ" or r == "เอพิก" then return LobbyConfig.SKIN_TIERS.epic
	elseif r == "หายาก" then return LobbyConfig.SKIN_TIERS.rare
	else return LobbyConfig.SKIN_TIERS.common end
end

function LobbyConfig.getRarityColor(rarity: string?): Color3
	if rarity == "ตำนาน" then
		return LobbyConfig.SKIN_TIERS.legend.Color
	elseif rarity == "ขั้นเทพ" or rarity == "เอพิก" then
		return LobbyConfig.SKIN_TIERS.epic.Color
	elseif rarity == "หายาก" then
		return LobbyConfig.SKIN_TIERS.rare.Color
	else
		return LobbyConfig.SKIN_TIERS.common.Color
	end
end

function LobbyConfig.findById(list: { any }, id: string): any?
	for _, item in list do
		if item.Id == id then
			return item
		end
	end
	return nil
end

-- Auto-register all Skin System v2 Packs, Gravestones & Cohesive Explosions in deterministic order!
LobbyConfig.SKIN_EXPLOSION_MAP = {
	w_classic = "exp_classic",
}
for _, packId in SkinRegistry.PACK_ORDER do
	local pack = SkinRegistry.PACKS[packId]
	if pack then
		table.insert(LobbyConfig.WEAPON_SHOP_CATALOG, SkinRegistry.toWeaponCatalogEntry(pack))
		LobbyConfig.SKIN_EXPLOSION_MAP[pack.Id] = pack.ExplosionId or "exp_classic"
	end
end
for _, graveId in SkinRegistry.GRAVE_ORDER do
	local gDef = SkinRegistry.GRAVESTONES[graveId]
	if gDef then
		table.insert(LobbyConfig.GRAVESTONE_CATALOG, gDef)
	end
end
for _, expDef in SkinRegistry.EXPLOSIONS do
	table.insert(LobbyConfig.EXPLOSION_CATALOG, expDef)
end

-- 6 Hero Weapons displayed per skin row in SkinCollectionPanel (1st column of F1-F6)
LobbyConfig.HERO_SHOWCASE_WEAPONS = { "Bazooka", "Grenade", "Bat", "TurboChicken", "AirDrop", "Grapple" }

return LobbyConfig
