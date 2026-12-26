-- Centralized Lobby, Shop, Wardrobe, Mode & Leaderboard Catalog (Boom Squad)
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
		FinisherDesc = "ลำแสงดาวกระจายรอบจุดกำจัด",
		MaxLevel = 1,
		VFXTags = { "ทรงมาตรฐาน" },
		Variants = { Color3.fromRGB(82, 114, 58) },
		Desc = "บาซูก้า · ระเบิดมือ · ไม้ตีปลิว รุ่นดั้งเดิม",
	},
	{
		Id = "w_magma",
		Name = "มังกรลาวา",
		ThemeName = "Magma Core",
		Tier = "rare",
		WeaponType = "All",
		WeaponLabel = "ทุกอาวุธ (30)",
		Rarity = "หายาก",
		Price = 350,
		RobuxPrice = 99,
		Primary = Color3.fromRGB(56, 36, 34),
		Accent = Color3.fromRGB(255, 92, 34),
		Trim = Color3.fromRGB(98, 42, 26),
		Material = "Neon",
		FinisherName = "ภูเขาไฟระเบิด",
		FinisherDesc = "เสาลาวาพุ่งทะลุฟ้า พร้อมหนามหินอัคนี 3 แท่งและสะเก็ดแมกมา",
		MaxLevel = 3,
		VFXTags = { "Lv.2 ทรง 3D", "Lv.3 แสงลาวา", "Finisher" },
		Variants = { Color3.fromRGB(255, 92, 34), Color3.fromRGB(255, 198, 52), Color3.fromRGB(162, 68, 255) },
		Desc = "ธีมอัคนีภูเขาไฟ · หนามหิน 3 ชิ้น + แสงลาวา + Finisher!",
	},
	{
		Id = "w_frost_grenade",
		Name = "ผลึกเหมันต์",
		ThemeName = "Glacier Prism",
		Tier = "rare",
		WeaponType = "All",
		WeaponLabel = "ทุกอาวุธ (30)",
		Rarity = "หายาก",
		Price = 400,
		RobuxPrice = 129,
		Primary = Color3.fromRGB(64, 186, 245),
		Accent = Color3.fromRGB(224, 248, 255),
		Trim = Color3.fromRGB(36, 112, 178),
		Material = "Neon",
		FinisherName = "ปราสาทผลึกน้ำแข็ง",
		FinisherDesc = "เสาผลึกน้ำแข็ง 7 แท่งแทงทะลุพื้นพร้อมเศษเกล็ดหิมะหมุนกระจาย",
		MaxLevel = 3,
		VFXTags = { "Lv.2 ผลึก 3D", "Lv.3 แสงเย็น", "Finisher" },
		Variants = { Color3.fromRGB(98, 224, 255), Color3.fromRGB(168, 138, 255), Color3.fromRGB(224, 248, 255) },
		Desc = "ธีมน้ำแข็งคริสตัล · หนามน้ำแข็ง 4 ชิ้น + Finisher!",
	},
	{
		Id = "w_sakura",
		Name = "วิญญาณซากุระ",
		ThemeName = "Blossom Spirit",
		Tier = "rare",
		WeaponType = "All",
		WeaponLabel = "ทุกอาวุธ (30)",
		Rarity = "หายาก",
		Price = 420,
		RobuxPrice = 149,
		Primary = Color3.fromRGB(255, 148, 198),
		Accent = Color3.fromRGB(255, 240, 248),
		Trim = Color3.fromRGB(222, 88, 152),
		Material = "Neon",
		FinisherName = "พายุซากุระบาน",
		FinisherDesc = "ดอกซากุระยักษ์ 5 กลีบบานสะพรั่งพร้อมพายุกลีบดอกไม้ชมพู",
		MaxLevel = 4,
		VFXTags = { "Lv.2 ทรง 3D", "Lv.3 แสงพาสเทล", "Lv.4 Finisher" },
		Variants = { Color3.fromRGB(255, 148, 198), Color3.fromRGB(148, 232, 255), Color3.fromRGB(255, 232, 168) },
		Desc = "ธีมดอกซากุระพาสเทล · โบว์ + กลีบ 3 มิติ + Finisher!",
	},
	{
		Id = "w_toxic",
		Name = "สารพิษชีวภาพ",
		ThemeName = "Biohazard Lab",
		Tier = "epic",
		WeaponType = "All",
		WeaponLabel = "ทุกอาวุธ (30)",
		Rarity = "ขั้นเทพ",
		Price = 680,
		RobuxPrice = 229,
		Primary = Color3.fromRGB(36, 48, 40),
		Accent = Color3.fromRGB(132, 255, 68),
		Trim = Color3.fromRGB(24, 34, 28),
		Material = "Neon",
		FinisherName = "โดมกรดกัมมันตรังสี",
		FinisherDesc = "ถังสารพิษคู่พุ่งทะลุพื้นพร้อมหนามกรดและฟองกัมมันตรังสี",
		MaxLevel = 4,
		VFXTags = { "Lv.2 ถังกรด 3D", "Lv.3 เส้นแสง/ออร่า", "Lv.4 Finisher" },
		Variants = { Color3.fromRGB(132, 255, 68), Color3.fromRGB(255, 214, 52), Color3.fromRGB(118, 82, 255) },
		Desc = "ธีมแล็บชีวภาพ · ถังกรดคู่ + หนาม + ออร่า + Finisher!",
	},
	{
		Id = "w_cyber_set",
		Name = "โปรโตคอลไซเบอร์",
		ThemeName = "Protocol Cyber",
		Tier = "epic",
		WeaponType = "All",
		WeaponLabel = "ทุกอาวุธ (30)",
		Rarity = "ขั้นเทพ",
		Price = 850,
		RobuxPrice = 279,
		Primary = Color3.fromRGB(36, 34, 62),
		Accent = Color3.fromRGB(72, 248, 224),
		Trim = Color3.fromRGB(118, 64, 224),
		Material = "Neon",
		FinisherName = "เลเซอร์เรลคู่ & โฮโลแกรม",
		FinisherDesc = "ลำแสงเรลคู่ฟาดจากฟ้า วงแหวนโฮโลแกรม 3 ชั้น และลูกบาศก์ดิจิทัล",
		MaxLevel = 4,
		VFXTags = { "Lv.2 รางเลเซอร์", "Lv.3 เส้นแสง/ออร่า", "Lv.4 Finisher" },
		Variants = { Color3.fromRGB(72, 248, 224), Color3.fromRGB(255, 82, 162), Color3.fromRGB(255, 214, 72) },
		Desc = "ธีมไซไฟนีออน · รางพลังงานคู่ + โฮโลแกรม + Finisher!",
	},
	{
		Id = "w_obsidian",
		Name = "เงายมทูต",
		ThemeName = "Shadow Reaver",
		Tier = "epic",
		WeaponType = "All",
		WeaponLabel = "ทุกอาวุธ (30)",
		Rarity = "ขั้นเทพ",
		Price = 720,
		RobuxPrice = 319,
		Primary = Color3.fromRGB(28, 30, 38),
		Accent = Color3.fromRGB(245, 58, 72),
		Trim = Color3.fromRGB(48, 18, 28),
		Material = "Metal",
		FinisherName = "ดาบปีศาจผ่าเงา",
		FinisherDesc = "ดาบออบซิเดียนยักษ์ปักลงมาจากฟ้า พร้อมเขาคู่และรอยฟัน X สีแดงฉาน",
		MaxLevel = 4,
		VFXTags = { "Lv.2 เขา+ใบมีด", "Lv.3 ออร่าโลหิต", "Lv.4 Finisher" },
		Variants = { Color3.fromRGB(245, 58, 72), Color3.fromRGB(186, 82, 255), Color3.fromRGB(248, 248, 255) },
		Desc = "ธีมโกธิคมืด · ใบมีด + เขาคู่ + คมดาบนีออน + Finisher!",
	},
	{
		Id = "w_golden_bat",
		Name = "ทองคำจักรพรรดิ",
		ThemeName = "Sovereign Gold",
		Tier = "epic",
		WeaponType = "All",
		WeaponLabel = "ทุกอาวุธ (30)",
		Rarity = "ขั้นเทพ",
		Price = 600,
		RobuxPrice = 349,
		Primary = Color3.fromRGB(255, 204, 56),
		Accent = Color3.fromRGB(255, 248, 196),
		Trim = Color3.fromRGB(168, 118, 24),
		Material = "Metal",
		FinisherName = "ปีกทอง & มงกุฎแชมป์",
		FinisherDesc = "เสาแสงทองคำ ปีกสวรรค์คู่ มงกุฎลอยขึ้นฟ้า และฝนเหรียญทอง",
		MaxLevel = 4,
		VFXTags = { "Lv.2 ปีก+มงกุฎ", "Lv.3 ริบบิ้นทอง", "Lv.4 Finisher" },
		Variants = { Color3.fromRGB(255, 204, 56), Color3.fromRGB(132, 82, 255), Color3.fromRGB(82, 224, 178) },
		Desc = "ธีมศักดิ์สิทธิ์ทองคำ · ปีกทองคู่ + มงกุฎทับทิม + Finisher!",
	},
	{
		Id = "w_galaxy",
		Name = "ดาราจักรไร้สิ้นสุด",
		ThemeName = "Celestial Void",
		Tier = "legend",
		WeaponType = "All",
		WeaponLabel = "ทุกอาวุธ (30)",
		Rarity = "ตำนาน",
		Price = 1150,
		RobuxPrice = 499,
		Primary = Color3.fromRGB(48, 32, 98),
		Accent = Color3.fromRGB(98, 242, 255),
		Trim = Color3.fromRGB(142, 76, 255),
		Material = "Neon",
		FinisherName = "บิ๊กแบงดวงดาว",
		FinisherDesc = "ลำแสงจักรวาล ดาวเคราะห์แกนม่วง วงแหวนคู่ ดวงจันทร์ 2 ดวง และแฉกดาว",
		MaxLevel = 4,
		VFXTags = { "Lv.2 วงแหวน 8 ชิ้น", "Lv.3 ออร่าเนบิวลา", "Lv.4 Finisher พิเศษ" },
		Variants = { Color3.fromRGB(98, 242, 255), Color3.fromRGB(255, 92, 168), Color3.fromRGB(255, 224, 92) },
		Desc = "ธีมจักรวาลตำนาน · วงแหวนดาว + ดวงจันทร์คู่ + Finisher!",
	},
	{
		Id = "w_champ_gold",
		Name = "ตำนานแชมป์โลก",
		ThemeName = "Champion's Legacy",
		Tier = "legend",
		WeaponType = "All",
		WeaponLabel = "ทุกอาวุธ (30)",
		Rarity = "ตำนาน",
		Price = 1400,
		RobuxPrice = 599,
		Primary = Color3.fromRGB(255, 196, 42),
		Accent = Color3.fromRGB(255, 76, 62),
		Trim = Color3.fromRGB(255, 232, 108),
		Material = "Metal",
		FinisherName = "บัลลังก์แชมป์โลก",
		FinisherDesc = "เสาแสงสวรรค์ ปีกทอง มงกุฎ วงแหวนศักดิ์สิทธิ์ ทับทิมคู่ และฝนเหรียญ!",
		MaxLevel = 4,
		VFXTags = { "ตำนานรุ่นท็อป", "วงแหวน+ทับทิม", "Lv.4 Finisher พิเศษ" },
		Variants = { Color3.fromRGB(255, 196, 42), Color3.fromRGB(255, 68, 62), Color3.fromRGB(255, 248, 212) },
		Desc = "ธีมแชมป์โลกตำนาน · ปีกทอง + มงกุฎ + วงแหวนศักดิ์สิทธิ์!",
	},
}

-- Explosion FX Skins (changes blast core flash, shockwave ring, smoke tint & spark debris!)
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
	{
		Id = "exp_frost",
		Name = "ระเบิดน้ำแข็ง",
		Rarity = "หายาก",
		Price = 320,
		RobuxPrice = 79,
		Core = Color3.fromRGB(232, 252, 255),
		Mid = Color3.fromRGB(68, 198, 255),
		Ring = Color3.fromRGB(132, 238, 255),
		Smoke = Color3.fromRGB(168, 214, 238),
		Spark = Color3.fromRGB(210, 248, 255),
		Desc = "ระเบิดละอองน้ำแข็งฟ้าสดใสเย็นตา",
	},
	{
		Id = "exp_toxic",
		Name = "พิษระเบิด",
		Rarity = "หายาก",
		Price = 380,
		RobuxPrice = 89,
		Core = Color3.fromRGB(236, 255, 168),
		Mid = Color3.fromRGB(112, 238, 48),
		Ring = Color3.fromRGB(162, 255, 78),
		Smoke = Color3.fromRGB(58, 92, 52),
		Spark = Color3.fromRGB(152, 255, 62),
		Desc = "หมอกกรดสีเขียวสะท้อนแสงโคตรป่วน!",
	},
	{
		Id = "exp_sakura",
		Name = "กลีบซากุระ",
		Rarity = "หายาก",
		Price = 420,
		RobuxPrice = 99,
		Core = Color3.fromRGB(255, 244, 252),
		Mid = Color3.fromRGB(255, 108, 184),
		Ring = Color3.fromRGB(255, 178, 224),
		Smoke = Color3.fromRGB(238, 198, 218),
		Spark = Color3.fromRGB(255, 148, 206),
		Desc = "บึ้มชมพูฟุ้งน่ารัก...แต่ปลิวตกน้ำเหมือนเดิม!",
	},
	{
		Id = "exp_galaxy",
		Name = "บิ๊กแบงกาแล็กซี",
		Rarity = "ขั้นเทพ",
		Tier = "epic",
		Price = 650,
		RobuxPrice = 179,
		Core = Color3.fromRGB(224, 248, 255),
		Mid = Color3.fromRGB(152, 68, 255),
		Ring = Color3.fromRGB(82, 232, 255),
		Smoke = Color3.fromRGB(48, 38, 86),
		Spark = Color3.fromRGB(192, 128, 255),
		Desc = "วงคลื่นจักรวาลม่วง-ฟ้า สวยสะกดทุกช็อต",
	},
	{
		Id = "exp_gold",
		Name = "บึ้มมหาเศรษฐี",
		Rarity = "ตำนาน",
		Price = 950,
		RobuxPrice = 249,
		Core = Color3.fromRGB(255, 252, 214),
		Mid = Color3.fromRGB(255, 196, 36),
		Ring = Color3.fromRGB(255, 232, 92),
		Smoke = Color3.fromRGB(148, 118, 52),
		Spark = Color3.fromRGB(255, 218, 62),
		Desc = "ประกายทองคำระเบิดตูมเต็มจอ!",
	},
}

-- Gravestone / Tombstone Skins (3D monument spawned where a player or bot is eliminated!)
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
	{
		Id = "grave_sakura",
		Name = "ศาลเจ้าซากุระ",
		Rarity = "หายาก",
		Price = 380,
		RobuxPrice = 129,
		Primary = Color3.fromRGB(255, 138, 188),
		Accent = Color3.fromRGB(255, 232, 246),
		Desc = "เสาโทริอิชมพูพร้อมโคมไฟเรืองแสงและกลีบซากุระ",
	},
	{
		Id = "grave_toxic",
		Name = "ถังสารพิษ",
		Rarity = "ขั้นเทพ",
		Tier = "epic",
		Price = 620,
		RobuxPrice = 179,
		Primary = Color3.fromRGB(48, 62, 52),
		Accent = Color3.fromRGB(132, 255, 68),
		Desc = "ถังกรดกัมมันตรังสีเดือดปุด ๆ เหลือไว้ดูต่างหน้า",
	},
	{
		Id = "grave_obsidian",
		Name = "ดาบปีศาจ",
		Rarity = "ขั้นเทพ",
		Tier = "epic",
		Price = 740,
		RobuxPrice = 219,
		Primary = Color3.fromRGB(30, 32, 42),
		Accent = Color3.fromRGB(255, 58, 76),
		Desc = "ศิลาออบซิเดียนพร้อมดาบยักษ์เรืองแสงปักกลางหลุม",
	},
	{
		Id = "grave_gold",
		Name = "อนุสาวรีย์ทองคำ",
		Rarity = "ตำนาน",
		Price = 1100,
		RobuxPrice = 299,
		Primary = Color3.fromRGB(255, 204, 48),
		Accent = Color3.fromRGB(255, 248, 178),
		Desc = "แท่นทองคำแชมป์เปี้ยนพร้อมปีกและมงกุฎเรืองแสง!",
	},
	{
		Id = "grave_galaxy",
		Name = "แท่นดวงดาว",
		Rarity = "ตำนาน",
		Price = 1250,
		RobuxPrice = 349,
		Primary = Color3.fromRGB(58, 38, 118),
		Accent = Color3.fromRGB(98, 242, 255),
		Desc = "ผลึกจักรวาลลอยฟ้าล้อมด้วยวงแหวนดาวเคราะห์!",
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

return LobbyConfig
