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
local resetRemote = ensureRemote(Config.REMOTE_RESET)
local explosionFXRemote = ensureRemote(Config.REMOTE_EXPLOSION_FX)

-- Build the floating sky island before players spawn
TerrainService.buildIsland()
WeaponService.init(explosionFXRemote)

-- Add an invisible SpawnLocation above the island so players never spawn inside rock for a frame
local spawnLoc = Instance.new("SpawnLocation")
spawnLoc.Name = "SafeSpawn"
spawnLoc.Size = Vector3.new(6, 1, 6)
spawnLoc.Position = Vector3.new(0, Config.SPAWN_Y, Config.PLANE_Z)
spawnLoc.Anchored = true
spawnLoc.CanCollide = false
spawnLoc.Transparency = 1
spawnLoc.Enabled = true
spawnLoc.Neutral = true
local decal = spawnLoc:FindFirstChildOfClass("Decal")
if decal then
	decal:Destroy()
end
spawnLoc.Parent = workspace

-- Add a subtle invisible floor-free spawn marker helper
local spawnPositions = {
	Vector3.new(-44, 24, Config.PLANE_Z),
	Vector3.new(44, 24, Config.PLANE_Z),
	Vector3.new(-22, 31, Config.PLANE_Z),
	Vector3.new(24, 33, Config.PLANE_Z),
	Vector3.new(0, 26, Config.PLANE_Z),
}

local nextSpawnIndex = 1
local function getSpawnPosition(): Vector3
	local pos = spawnPositions[nextSpawnIndex]
	nextSpawnIndex = (nextSpawnIndex % #spawnPositions) + 1
	return pos
end

local function setupCharacter(character: Model)
	local hrp = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not hrp then
		return
	end
	hrp.CFrame = CFrame.new(getSpawnPosition())
	hrp.AssemblyLinearVelocity = Vector3.zero
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(setupCharacter)
	if player.Character then
		task.spawn(setupCharacter, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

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

		-- Ring-out: falling into water kills immediately
		if hrp.Position.Y <= Config.WATER_DEATH_Y then
			humanoid.Health = 0
			continue
		end

		-- Clamp gently onto the 2.5D gameplay plane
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
	WeaponService.fireBazooka(player, aimDir, power)
end)

local lastResetTime = 0
resetRemote.OnServerEvent:Connect(function(_player)
	local now = os.clock()
	if now - lastResetTime < Config.BAZOOKA.RESET_COOLDOWN then
		return
	end
	lastResetTime = now
	TerrainService.resetIsland()
	for _, player in Players:GetPlayers() do
		player:LoadCharacter()
	end
end)
