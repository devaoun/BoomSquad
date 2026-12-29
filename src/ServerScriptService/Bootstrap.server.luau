local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local LobbyConfig = require(ReplicatedStorage.Shared.LobbyConfig)
local MapRegistry = require(ReplicatedStorage.Shared.MapRegistry)
local TerrainService = require(script.Parent.TerrainService)
local WeaponService = require(script.Parent.WeaponService)
local MapHazardService = require(script.Parent.MapHazardService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local LobbyService = require(script.Parent.LobbyService)

-- Create Remotes folder & RemoteEvents
local remotes = ReplicatedStorage:FindFirstChild(Config.REMOTES_FOLDER)
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = Config.REMOTES_FOLDER
	remotes.Parent = ReplicatedStorage
end

local function ensureRemote(name: string): RemoteEvent
	local existing = remotes:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	local re = Instance.new("RemoteEvent")
	re.Name = name
	re.Parent = remotes
	return re
end

local fireRemote = ensureRemote(Config.REMOTE_FIRE)
local selectWeaponRemote = ensureRemote(Config.REMOTE_SELECT_WEAPON)
local resetRemote = ensureRemote(Config.REMOTE_RESET)
local setWindRemote = ensureRemote(Config.REMOTE_SET_WIND)
local setMapRemote = ensureRemote(Config.REMOTE_SET_MAP)
local explosionFXRemote = ensureRemote(Config.REMOTE_EXPLOSION_FX)
local feedbackFXRemote = ensureRemote(Config.REMOTE_FEEDBACK_FX)
local rocketStateRemote = ensureRemote(Config.REMOTE_ROCKET_STATE)
local aimUpdateRemote = ensureRemote(Config.REMOTE_AIM_UPDATE)
local utilityRemote = ensureRemote(Config.REMOTE_UTILITY)

-- Randomize wind value (exposed as attribute so all clients read it immediately)
local function rollWind()
	if Config.WIND.ENABLED then
		local maxW = Config.WIND.MAX_ACCEL
		local w = math.floor(((math.random() * 2 - 1) * maxW) * 10 + 0.5) / 10
		ReplicatedStorage:SetAttribute("Wind", w)
	else
		ReplicatedStorage:SetAttribute("Wind", 0)
	end
end

rollWind()

-- Build sculpted Worms-style diorama island before players spawn
TerrainService.buildIsland()
WeaponService.init(explosionFXRemote, feedbackFXRemote, rocketStateRemote)
WeaponService.setSkinProvider(PlayerDataService.getWeaponSkin)
WeaponService.setKillHook(function(victimModel: Model, killer: Player?, deathPos: Vector3, victimName: string)
	local victimPlayer = Players:GetPlayerFromCharacter(victimModel)
	local graveSkinId = if victimPlayer
		then PlayerDataService.getGravestoneSkin(victimPlayer)
		elseif killer then PlayerDataService.getGravestoneSkin(killer)
		else "grave_classic"
	MapHazardService.spawnGravestone(deathPos, victimName, graveSkinId)
end)
MapHazardService.init(feedbackFXRemote)

-- Invisible ghost SpawnLocation placed directly on the Sky-Deck Lobby Hub (frame 0 start in Lobby!)
local spawnLoc = Instance.new("SpawnLocation")
spawnLoc.Name = "SafeSpawn"
spawnLoc.Size = Vector3.new(6, 1, 6)
spawnLoc.CFrame = LobbyService.getSpawnCFrame()
spawnLoc.Anchored = true
spawnLoc.CanCollide = false
spawnLoc.CanQuery = false
spawnLoc.CanTouch = false
spawnLoc.Transparency = 1
spawnLoc.Enabled = true
spawnLoc.Neutral = true
local decal = spawnLoc:FindFirstChildOfClass("Decal")
if decal then
	decal:Destroy()
end
spawnLoc.Parent = workspace

-- Reused destructible island spawn raycast params
local spawnRayParams = RaycastParams.new()
spawnRayParams.FilterType = Enum.RaycastFilterType.Include
spawnRayParams.FilterDescendantsInstances = { TerrainService.getIslandFolder() }
spawnRayParams.IgnoreWater = true

local nextSpawnIndex = 1

local function getSpawnPosition(modeId: string?): Vector3
	local mapDef = TerrainService.getCurrentMap()
	local profile = (modeId and mapDef.spawnProfiles and mapDef.spawnProfiles[modeId]) or nil
	local xs = (profile and profile.xs) or mapDef.playerSpawnXs or { -44, 44, -84, 84, 14 }
	local ys = (profile and profile.ys) or mapDef.playerSpawnYs
	local idx = ((nextSpawnIndex - 1) % #xs) + 1
	local x = xs[idx]
	local startY = (ys and ys[idx]) or 105
	nextSpawnIndex = (nextSpawnIndex % #xs) + 1
	local hit = workspace:Raycast(Vector3.new(x, startY, Config.PLANE_Z), Vector3.new(0, -(startY + 40), 0), spawnRayParams)
	local y = if hit then hit.Position.Y + 4.5 else Config.SPAWN_Y
	return Vector3.new(x, y, Config.PLANE_Z)
end

-- Crisp Worms-style overhead Name + HP bar tag (event-driven via HealthChanged)
local function attachNameAndHealthTag(player: Player, character: Model, generation: number)
	local head = character:WaitForChild("Head", 5) :: BasePart?
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	if not head or not humanoid or player.Character ~= character then
		return
	end
	if player:GetAttribute("CharGen") ~= generation then
		return
	end

	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	local old = head:FindFirstChild("WormsTag")
	if old then
		old:Destroy()
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "WormsTag"
	gui.Size = UDim2.new(0, 148, 0, 46)
	gui.StudsOffset = Vector3.zero
	gui.StudsOffsetWorldSpace = Vector3.new(0, 5.2, 0) -- floats cleanly ABOVE avatar/hats/weapons in world Y!
	gui.AlwaysOnTop = true
	gui.MaxDistance = 320
	gui.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 22)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = player.DisplayName
	nameLabel.TextColor3 = Color3.fromRGB(255, 240, 120)
	nameLabel.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	nameLabel.TextStrokeTransparency = 0
	nameLabel.Font = Enum.Font.SourceSansBold
	nameLabel.TextSize = 19
	nameLabel.Parent = gui

	local hpBg = Instance.new("Frame")
	hpBg.AnchorPoint = Vector2.new(0.5, 0)
	hpBg.Position = UDim2.new(0.5, 0, 0, 24)
	hpBg.Size = UDim2.new(0, 88, 0, 18)
	hpBg.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	hpBg.BorderSizePixel = 0
	hpBg.Parent = gui

	local hpBgCorner = Instance.new("UICorner")
	hpBgCorner.CornerRadius = UDim.new(0, 6)
	hpBgCorner.Parent = hpBg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = 1.6
	stroke.Parent = hpBg

	local hpFill = Instance.new("Frame")
	hpFill.Size = UDim2.new(1, -2, 1, -2)
	hpFill.Position = UDim2.new(0, 1, 0, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(78, 224, 88)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 5)
	fillCorner.Parent = hpFill

	local hpText = Instance.new("TextLabel")
	hpText.Size = UDim2.new(1, 0, 1, 0)
	hpText.BackgroundTransparency = 1
	hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpText.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	hpText.TextStrokeTransparency = 0
	hpText.Font = Enum.Font.SourceSansBold
	hpText.TextSize = 15
	hpText.Text = tostring(math.floor(humanoid.Health))
	hpText.Parent = hpBg

	local function refresh()
		local pct = math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1)
		hpFill.Size = UDim2.new(pct, -2, 1, -2)
		hpText.Text = tostring(math.max(0, math.floor(humanoid.Health + 0.5)))
		if pct > 0.55 then
			hpFill.BackgroundColor3 = Color3.fromRGB(78, 224, 88)
		elseif pct > 0.25 then
			hpFill.BackgroundColor3 = Color3.fromRGB(255, 200, 48)
		else
			hpFill.BackgroundColor3 = Color3.fromRGB(240, 62, 52)
		end
	end

	humanoid.HealthChanged:Connect(refresh)
	refresh()
end

-- Per-player generation-guarded character binding (per roblox-characters skill)
local charGens: { [number]: number } = {}
local lastAimSync: { [number]: number } = {}

-- Pure-Part visual avatar overlay welded rigidly with C0 (zero rbxassetid needed while Avatar meshes fail HTTP 403!)
local function attachFallbackVisuals(player: Player, character: Model, forceRebuild: boolean?)
	if not Config.USE_FALLBACK_AVATAR then
		local old = character:FindFirstChild("FallbackVisual")
		if old then
			old:Destroy()
		end
		for _, desc in character:GetDescendants() do
			if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" then
				desc.Transparency = 0
			end
		end
		return
	end

	local shirtColor, pantsColor, skinColor = PlayerDataService.getSkinColors(player)
	local skinKey = tostring(player:GetAttribute("EquippedSkin") or "classic")
	local existing = character:FindFirstChild("FallbackVisual")
	if existing and not forceRebuild and character:GetAttribute("FallbackSkin") == skinKey then
		return
	end
	if existing then
		existing:Destroy()
	end
	character:SetAttribute("FallbackSkin", skinKey)

	-- Use a Model parented directly under character + Weld (C0 offset) so parts never drift or disappear on replication!
	local folder = Instance.new("Model")
	folder.Name = "FallbackVisual"
	folder.Parent = character

	local count = 0
	local function makeBox(limbName: string, size: Vector3, color: Color3, shape: Enum.PartType?, offset: CFrame?): Part?
		local limb = character:FindFirstChild(limbName) :: BasePart?
		if not limb then
			return nil
		end
		limb.Transparency = 1
		local p = Instance.new("Part")
		p.Name = limbName .. "_Vis"
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Shape = shape or Enum.PartType.Block
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = true
		p.Massless = true
		p.Transparency = 0
		p.CFrame = limb.CFrame * (offset or CFrame.new())
		p.Parent = folder

		local weld = Instance.new("Weld")
		weld.Name = limbName .. "_Weld"
		weld.Part0 = limb
		weld.Part1 = p
		weld.C0 = offset or CFrame.new()
		weld.C1 = CFrame.new()
		weld.Parent = p
		count += 1
		return p
	end

	-- Hide broken accessories so nothing floats weirdly
	for _, child in character:GetChildren() do
		if child:IsA("Accessory") then
			for _, desc in child:GetDescendants() do
				if desc:IsA("BasePart") then
					desc.Transparency = 1
				end
			end
		end
	end

	-- Head + cute cartoon face (front = -Z)
	makeBox("Head", Vector3.new(1.35, 1.35, 1.35), skinColor, Enum.PartType.Ball)
	makeBox("Head", Vector3.new(0.24, 0.28, 0.14), Color3.fromRGB(20, 22, 28), Enum.PartType.Block, CFrame.new(-0.28, 0.12, -0.62))
	makeBox("Head", Vector3.new(0.24, 0.28, 0.14), Color3.fromRGB(20, 22, 28), Enum.PartType.Block, CFrame.new(0.28, 0.12, -0.62))
	makeBox("Head", Vector3.new(0.46, 0.12, 0.12), Color3.fromRGB(20, 22, 28), Enum.PartType.Block, CFrame.new(0, -0.22, -0.62))

	-- R15 parts (falls back cleanly to R6 below if missing)
	if character:FindFirstChild("UpperTorso") then
		makeBox("UpperTorso", Vector3.new(1.9, 1.45, 1.0), shirtColor)
		makeBox("LowerTorso", Vector3.new(1.8, 0.55, 0.96), pantsColor)

		makeBox("RightUpperArm", Vector3.new(0.82, 1.15, 0.82), shirtColor)
		makeBox("RightLowerArm", Vector3.new(0.76, 1.0, 0.76), skinColor)
		makeBox("RightHand", Vector3.new(0.72, 0.45, 0.72), skinColor)

		makeBox("LeftUpperArm", Vector3.new(0.82, 1.15, 0.82), shirtColor)
		makeBox("LeftLowerArm", Vector3.new(0.76, 1.0, 0.76), skinColor)
		makeBox("LeftHand", Vector3.new(0.72, 0.45, 0.72), skinColor)

		makeBox("RightUpperLeg", Vector3.new(0.85, 1.15, 0.85), pantsColor)
		makeBox("RightLowerLeg", Vector3.new(0.8, 1.05, 0.8), pantsColor)
		makeBox("RightFoot", Vector3.new(0.82, 0.42, 1.05), Color3.fromRGB(36, 40, 48))

		makeBox("LeftUpperLeg", Vector3.new(0.85, 1.15, 0.85), pantsColor)
		makeBox("LeftLowerLeg", Vector3.new(0.8, 1.05, 0.8), pantsColor)
		makeBox("LeftFoot", Vector3.new(0.82, 0.42, 1.05), Color3.fromRGB(36, 40, 48))
	else
		makeBox("Torso", Vector3.new(2.0, 2.0, 1.0), shirtColor)
		makeBox("Right Arm", Vector3.new(0.9, 1.9, 0.9), skinColor)
		makeBox("Left Arm", Vector3.new(0.9, 1.9, 0.9), skinColor)
		makeBox("Right Leg", Vector3.new(0.9, 1.9, 0.9), pantsColor)
		makeBox("Left Leg", Vector3.new(0.9, 1.9, 0.9), pantsColor)
	end
	print(string.format("[BoomSquad] FallbackVisual built: %d parts (%s) on %s at %s", count, skinKey, character.Name, tostring(character:GetPivot().Position)))
end

local function attachCartoonOutline(character: Model)
	local old = character:FindFirstChild("CartoonOutline")
	if old then
		old:Destroy()
	end
	local hl = Instance.new("Highlight")
	hl.Name = "CartoonOutline"
	hl.Adornee = character
	hl.FillTransparency = 1
	hl.OutlineColor = Color3.fromRGB(16, 20, 28)
	hl.OutlineTransparency = 0.08
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = character
end

local function removeOutline(character: Model)
	local old = character:FindFirstChild("CartoonOutline")
	if old then
		old:Destroy()
	end
end

local function safeAttachWeapon(player: Player, character: Model)
	local ok, err = pcall(function()
		WeaponService.attachWeapon(character, WeaponService.getEquipped(player), PlayerDataService.getWeaponSkin(player))
	end)
	if not ok then
		warn("[BoomSquad] attachWeapon FAILED:", err)
	end
end

local function removeWeapon(character: Model)
	local old = character:FindFirstChild("BoomWeapon")
	if old then
		old:Destroy()
	end
end

local function applyPlayerAppearance(player: Player)
	local char = player.Character
	if not char then
		return
	end
	attachFallbackVisuals(player, char)
	PlayerDataService.applyCosmeticsToCharacter(player, char)
	if player:GetAttribute("GameState") == "Match" then
		attachCartoonOutline(char)
		safeAttachWeapon(player, char)
	else
		removeWeapon(char)
		removeOutline(char)
	end
end

local function placeInLobby(player: Player)
	player:SetAttribute("GameState", "Lobby")
	player:SetAttribute("MatchMode", "")
	local char = player.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = LobbyConfig.LOBBY_WALK_SPEED
		humanoid.UseJumpPower = true
		humanoid.JumpPower = LobbyConfig.LOBBY_JUMP_POWER
		humanoid.AutoRotate = true -- normal 3D movement inside Lobby
		humanoid.Health = humanoid.MaxHealth
	end
	if hrp then
		local jitter = Vector3.new((math.random() - 0.5) * 8, 0, (math.random() - 0.5) * 4)
		hrp.CFrame = LobbyService.getSpawnCFrame() + jitter
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
	removeWeapon(char)
	removeOutline(char)
	local head = char:FindFirstChild("Head")
	local tag = head and head:FindFirstChild("WormsTag")
	if tag then
		tag:Destroy()
	end
end

local function placeInMatch(player: Player, modeId: string?)
	player:SetAttribute("GameState", "Match")
	player:SetAttribute("MatchMode", modeId or "Solo")
	local char = player.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = Config.MOVEMENT.BASE_WALK_SPEED
		humanoid.UseJumpPower = true
		humanoid.JumpPower = Config.MOVEMENT.JUMP_POWER
		humanoid.AutoRotate = false -- strict 2.5D instant left/right flip controlled by client
		humanoid.Health = humanoid.MaxHealth
	end
	if hrp then
		hrp.CFrame = CFrame.new(getSpawnPosition(modeId))
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
	local gen = charGens[player.UserId] or 0
	task.spawn(attachNameAndHealthTag, player, char, gen)
	task.spawn(attachCartoonOutline, char)
	task.spawn(safeAttachWeapon, player, char)
end

-- Initialize Lobby Map, Economy, Shop, Queues & 3D Rank Leaderboard Billboard
LobbyService.init(remotes, {
	onEnterMatch = function(player, modeId)
		placeInMatch(player, modeId)
	end,
	onEnterLobby = function(player)
		placeInLobby(player)
	end,
	onAppearanceChanged = function(player)
		applyPlayerAppearance(player)
	end,
})
-- Keep default SpawnLocation synced with Lobby spawn so players NEVER flash on the battle island
spawnLoc.CFrame = LobbyService.getSpawnCFrame()

local function setupCharacter(player: Player, character: Model)
	local gen = (charGens[player.UserId] or 0) + 1
	charGens[player.UserId] = gen
	player:SetAttribute("CharGen", gen)

	local hrp = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	if not hrp or player.Character ~= character or charGens[player.UserId] ~= gen then
		return
	end

	-- Wait briefly so Roblox's initial SpawnLocation placement doesn't overwrite our spawn position
	task.wait(0.15)
	if not hrp.Parent or player.Character ~= character or charGens[player.UserId] ~= gen then
		return
	end

	if player:GetAttribute("GameState") == "Match" then
		placeInMatch(player, tostring(player:GetAttribute("MatchMode") or "Solo"))
	else
		placeInLobby(player)
	end

	task.spawn(function()
		character:WaitForChild("Head", 3)
		if player.Character == character and charGens[player.UserId] == gen then
			attachFallbackVisuals(player, character)
			PlayerDataService.applyCosmeticsToCharacter(player, character)
		end
	end)
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("Weapon", WeaponService.getEquipped(player))
	LobbyService.onPlayerAdded(player)
	player.CharacterAdded:Connect(function(char)
		setupCharacter(player, char)
	end)
	player.CharacterAppearanceLoaded:Connect(function(char)
		if player.Character == char then
			attachFallbackVisuals(player, char)
			PlayerDataService.applyCosmeticsToCharacter(player, char)
			if player:GetAttribute("GameState") == "Match" then
				attachCartoonOutline(char)
				safeAttachWeapon(player, char)
			end
		end
	end)
	if player.Character then
		task.defer(setupCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	LobbyService.onPlayerRemoving(player)
	charGens[player.UserId] = nil
	lastAimSync[player.UserId] = nil
end)

-- Keep Match characters locked on the 2.5D Z=0 plane & rescue Lobby jumpers if they fall off the sky plaza
do
	local serverCharRefs = setmetatable({}, { __mode = "k" }) :: any
	RunService.Heartbeat:Connect(function()
		local curMap = TerrainService.getCurrentMap()
		local hasWater = (curMap.hasWater ~= false)
		local deathY = if hasWater then Config.WATER_DEATH_Y else -48

		for _, player in Players:GetPlayers() do
			local char = player.Character
			if not char then
				continue
			end
			local refs = serverCharRefs[char]
			if not refs or not refs.hrp.Parent or not refs.hum.Parent then
				local foundHrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local foundHum = char:FindFirstChildOfClass("Humanoid")
				if not foundHrp or not foundHum then
					continue
				end
				refs = { hrp = foundHrp, hum = foundHum }
				serverCharRefs[char] = refs
			end
			local hrp: BasePart = refs.hrp
			local humanoid: Humanoid = refs.hum
			if humanoid.Health <= 0 then
				continue
			end

			if player:GetAttribute("GameState") == "Match" then
				local pos = hrp.Position
				local wz = MapRegistry.getWaterZoneAt(curMap, pos.X, pos.Y + 0.6)
				if wz and pos.Y <= wz.topY - 0.5 then
					humanoid.Health = 0
					feedbackFXRemote:FireAllClients("splash", Vector3.new(pos.X, wz.topY, Config.PLANE_Z))
					continue
				elseif pos.Y <= deathY then
					humanoid.Health = 0
					if hasWater then
						feedbackFXRemote:FireAllClients("splash", Vector3.new(pos.X, Config.WATER_TOP_Y, Config.PLANE_Z))
					end
					continue
				end

				if math.abs(pos.Z - Config.PLANE_Z) > 0.25 then
					hrp.CFrame = CFrame.new(pos.X, pos.Y, Config.PLANE_Z) * hrp.CFrame.Rotation
					local vel = hrp.AssemblyLinearVelocity
					hrp.AssemblyLinearVelocity = Vector3.new(vel.X, vel.Y, 0)
				end
			elseif hrp.Position.Y < LobbyConfig.LOBBY_FALL_RESET_Y then
				hrp.CFrame = LobbyService.getSpawnCFrame()
				hrp.AssemblyLinearVelocity = Vector3.zero
			end
		end
	end)
end

-- Wire remotes
fireRemote.OnServerEvent:Connect(function(player, aimDir, power, extra)
	WeaponService.fire(player, aimDir, power, extra)
end)

selectWeaponRemote.OnServerEvent:Connect(function(player, weaponName)
	WeaponService.selectWeapon(player, weaponName, PlayerDataService.getWeaponSkin(player))
end)

utilityRemote.OnServerEvent:Connect(function(player, action, payload)
	WeaponService.useUtility(player, action, payload)
end)

aimUpdateRemote.OnServerEvent:Connect(function(player, aimDir)
	local now = os.clock()
	if now - (lastAimSync[player.UserId] or 0) < 0.08 then
		return
	end
	lastAimSync[player.UserId] = now
	WeaponService.updateAim(player, aimDir)
end)

local lastResetTime = 0
resetRemote.OnServerEvent:Connect(function(_player)
	local now = os.clock()
	if now - lastResetTime < Config.BAZOOKA.RESET_COOLDOWN then
		return
	end
	lastResetTime = now
	rollWind()
	WeaponService.clearActiveHazards()
	TerrainService.resetIsland()
	MapHazardService.reset()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("GameState") == "Match" then
			task.spawn(function()
				player:LoadCharacterAsync()
			end)
		end
	end
end)

-- Practice room manual wind control (server-validated integer level -4..+4 or "random")
local lastWindSetByUser: { [number]: number } = {}
setWindRemote.OnServerEvent:Connect(function(player, targetLevel)
	if not Config.WIND.ALLOW_PRACTICE_CONTROL or not Config.WIND.ENABLED then
		return
	end
	local now = os.clock()
	if now - (lastWindSetByUser[player.UserId] or 0) < 0.06 then
		return
	end
	lastWindSetByUser[player.UserId] = now

	if targetLevel == "random" then
		local lvl = math.random(-4, 4)
		local sign = if lvl < 0 then -1 elseif lvl > 0 then 1 else 0
		local mag = Config.WIND.LEVEL_ACCELS[math.abs(lvl)] or 0
		ReplicatedStorage:SetAttribute("Wind", sign * mag)
		return
	end
	if typeof(targetLevel) ~= "number" or targetLevel ~= targetLevel then
		return
	end
	local lvl = math.clamp(math.floor(targetLevel + 0.5), -4, 4)
	local sign = if lvl < 0 then -1 elseif lvl > 0 then 1 else 0
	local mag = Config.WIND.LEVEL_ACCELS[math.abs(lvl)] or 0
	ReplicatedStorage:SetAttribute("Wind", sign * mag)
end)

-- Server-validated map switcher for the 7 worm-scale diorama maps
local lastMapSwitchTime = 0
setMapRemote.OnServerEvent:Connect(function(_player, mapId)
	if typeof(mapId) ~= "string" or not MapRegistry.exists(mapId) then
		return
	end
	local now = os.clock()
	if now - lastMapSwitchTime < 0.75 then
		return
	end
	lastMapSwitchTime = now
	if mapId == TerrainService.getCurrentMapId() then
		return
	end
	rollWind()
	WeaponService.clearActiveHazards()
	if not TerrainService.setMap(mapId) then
		return
	end
	MapHazardService.reset()
	nextSpawnIndex = 1
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("GameState") == "Match" then
			local char = p.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 then
				hum.Health = hum.MaxHealth
				hrp.CFrame = CFrame.new(getSpawnPosition(tostring(p:GetAttribute("MatchMode") or "")))
				hrp.AssemblyLinearVelocity = Vector3.zero
			else
				task.spawn(function()
					p:LoadCharacterAsync()
				end)
			end
		end
	end
end)
