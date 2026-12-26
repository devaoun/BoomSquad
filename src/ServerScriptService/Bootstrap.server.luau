local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local TerrainService = require(script.Parent.TerrainService)
local WeaponService = require(script.Parent.WeaponService)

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
local explosionFXRemote = ensureRemote(Config.REMOTE_EXPLOSION_FX)
local feedbackFXRemote = ensureRemote(Config.REMOTE_FEEDBACK_FX)
local rocketStateRemote = ensureRemote(Config.REMOTE_ROCKET_STATE)
local aimUpdateRemote = ensureRemote(Config.REMOTE_AIM_UPDATE)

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

-- Invisible ghost SpawnLocation (CanCollide/CanQuery/CanTouch ALL false per roblox-physics!)
local spawnLoc = Instance.new("SpawnLocation")
spawnLoc.Name = "SafeSpawn"
spawnLoc.Size = Vector3.new(6, 1, 6)
spawnLoc.Position = Vector3.new(0, Config.SPAWN_Y, Config.PLANE_Z)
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

-- Reused terrain spawn raycast params
local spawnRayParams = RaycastParams.new()
spawnRayParams.FilterType = Enum.RaycastFilterType.Include
spawnRayParams.FilterDescendantsInstances = { workspace.Terrain }
spawnRayParams.IgnoreWater = true

local spawnXs = { -48, 48, -28, 28, 0 }
local nextSpawnIndex = 1

local function getSpawnPosition(): Vector3
	local x = spawnXs[nextSpawnIndex]
	nextSpawnIndex = (nextSpawnIndex % #spawnXs) + 1
	local hit = workspace:Raycast(Vector3.new(x, 65, Config.PLANE_Z), Vector3.new(0, -100, 0), spawnRayParams)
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
	gui.Size = UDim2.new(0, 154, 0, 54)
	gui.StudsOffset = Vector3.new(0, 3.0, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 320
	gui.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0, 26)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = player.DisplayName
	nameLabel.TextColor3 = Color3.fromRGB(255, 240, 120)
	nameLabel.TextStrokeColor3 = Color3.fromRGB(10, 12, 18)
	nameLabel.TextStrokeTransparency = 0
	nameLabel.Font = Enum.Font.SourceSansBold
	nameLabel.TextSize = 22
	nameLabel.Parent = gui

	local hpBg = Instance.new("Frame")
	hpBg.AnchorPoint = Vector2.new(0.5, 0)
	hpBg.Position = UDim2.new(0.5, 0, 0, 28)
	hpBg.Size = UDim2.new(0, 92, 0, 20)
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

-- Temporary pure-Part visual avatar overlay (zero rbxassetid needed while Avatar meshes fail HTTP 403!)
local function attachFallbackVisuals(player: Player, character: Model)
	if not Config.USE_FALLBACK_AVATAR then
		return
	end
	local old = character:FindFirstChild("FallbackVisual")
	if old then
		old:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "FallbackVisual"
	folder.Parent = character

	local palette = {
		Color3.fromRGB(58, 162, 245),
		Color3.fromRGB(242, 92, 78),
		Color3.fromRGB(72, 202, 118),
		Color3.fromRGB(245, 168, 52),
		Color3.fromRGB(168, 108, 242),
	}
	local shirtColor = palette[(math.abs(player.UserId) % #palette) + 1]
	local skinColor = Color3.fromRGB(255, 222, 92)
	local pantsColor = Color3.fromRGB(48, 62, 86)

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
		p.Massless = true
		p.Transparency = 0
		p.CFrame = limb.CFrame * (offset or CFrame.new())
		p.Parent = folder

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = limb
		weld.Part1 = p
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
	print(string.format("[BoomSquad] FallbackVisual built: %d parts on %s at %s", count, character.Name, tostring(character:GetPivot().Position)))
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

local function safeAttachWeapon(player: Player, character: Model)
	local ok, err = pcall(function()
		WeaponService.attachWeapon(character, WeaponService.getEquipped(player))
	end)
	if not ok then
		warn("[BoomSquad] attachWeapon FAILED:", err)
	end
end

local function setupCharacter(player: Player, character: Model)
	local gen = (charGens[player.UserId] or 0) + 1
	charGens[player.UserId] = gen
	player:SetAttribute("CharGen", gen)

	local hrp = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	if not hrp or player.Character ~= character or charGens[player.UserId] ~= gen then
		return
	end
	if humanoid then
		humanoid.WalkSpeed = Config.MOVEMENT.BASE_WALK_SPEED
		humanoid.UseJumpPower = true
		humanoid.JumpPower = Config.MOVEMENT.JUMP_POWER
		humanoid.AutoRotate = false -- strict 2.5D instant left/right flip controlled by client
	end

	-- Wait briefly so Roblox's initial SpawnLocation placement doesn't overwrite our spawn X back to 0
	task.wait(0.15)
	if not hrp.Parent or player.Character ~= character or charGens[player.UserId] ~= gen then
		return
	end
	hrp.CFrame = CFrame.new(getSpawnPosition())
	hrp.AssemblyLinearVelocity = Vector3.zero

	task.spawn(attachNameAndHealthTag, player, character, gen)
	task.spawn(attachCartoonOutline, character)
	task.spawn(function()
		character:WaitForChild("Head", 3)
		if player.Character == character and charGens[player.UserId] == gen then
			attachFallbackVisuals(player, character)
		end
	end)
	task.spawn(safeAttachWeapon, player, character)
end

local function onPlayerAdded(player: Player)
	player:SetAttribute("Weapon", WeaponService.getEquipped(player))
	player.CharacterAdded:Connect(function(char)
		setupCharacter(player, char)
	end)
	player.CharacterAppearanceLoaded:Connect(function(char)
		if player.Character == char then
			attachFallbackVisuals(player, char)
			attachCartoonOutline(char)
			safeAttachWeapon(player, char)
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
	charGens[player.UserId] = nil
	lastAimSync[player.UserId] = nil
end)

-- Keep all characters locked on the 2.5D Z=0 plane & check water ring-outs
RunService.Heartbeat:Connect(function()
	for _, player in Players:GetPlayers() do
		local char = player.Character
		if not char then
			continue
		end
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		if not hrp or not humanoid or humanoid.Health <= 0 then
			continue
		end

		if hrp.Position.Y <= Config.WATER_DEATH_Y then
			local splashPos = Vector3.new(hrp.Position.X, Config.WATER_TOP_Y, Config.PLANE_Z)
			humanoid.Health = 0
			feedbackFXRemote:FireAllClients("splash", splashPos)
			continue
		end

		if math.abs(hrp.Position.Z - Config.PLANE_Z) > 0.25 then
			local pos = hrp.Position
			local rot = hrp.CFrame.Rotation
			hrp.CFrame = CFrame.new(pos.X, pos.Y, Config.PLANE_Z) * rot
			local vel = hrp.AssemblyLinearVelocity
			hrp.AssemblyLinearVelocity = Vector3.new(vel.X, vel.Y, 0)
		end
	end
end)

-- Wire remotes
fireRemote.OnServerEvent:Connect(function(player, aimDir, power)
	WeaponService.fire(player, aimDir, power)
end)

selectWeaponRemote.OnServerEvent:Connect(function(player, weaponName)
	WeaponService.selectWeapon(player, weaponName)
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
	TerrainService.resetIsland()
	for _, player in Players:GetPlayers() do
		task.spawn(function()
			player:LoadCharacterAsync()
		end)
	end
end)
