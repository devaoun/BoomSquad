-- Server-side Lobby manager: queues (1v1 / FFA 4-8), zone prompts, shop actions, and state switching
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyConfig = require(ReplicatedStorage.Shared.LobbyConfig)
local LobbyBuilder = require(script.Parent.LobbyBuilder)
local PlayerDataService = require(script.Parent.PlayerDataService)

local LobbyService = {}

type QueueState = {
	Players: { Player },
	Countdown: number?,
}

local queues: { [string]: QueueState } = {}
for _, modeDef in LobbyConfig.MODES do
	queues[modeDef.Id] = { Players = {}, Countdown = nil }
end

local getLobbyDataRF: RemoteFunction? = nil
local spinWheelRF: RemoteFunction? = nil
local claimDailyRF: RemoteFunction? = nil
local lobbyUpdatedRE: RemoteEvent? = nil
local lastFreeSpinAt: { [number]: number } = {}
local dailyClaimedDay: { [number]: number } = {}
local shopActionRE: RemoteEvent? = nil
local queueActionRE: RemoteEvent? = nil
local openZoneRE: RemoteEvent? = nil

local onEnterMatchCallback: ((Player, string) -> ())? = nil
local onEnterLobbyCallback: ((Player) -> ())? = nil
local onAppearanceChangedCallback: ((Player) -> ())? = nil

local function getModeDef(modeId: string): any?
	for _, m in LobbyConfig.MODES do
		if m.Id == modeId then
			return m
		end
	end
	return nil
end

local function getQueueSnapshot()
	local counts: { [string]: number } = {}
	local countdowns: { [string]: number? } = {}
	local names: { [string]: { string } } = {}
	for modeId, q in queues do
		counts[modeId] = #q.Players
		countdowns[modeId] = q.Countdown
		local list = {}
		for _, p in q.Players do
			table.insert(list, p.DisplayName)
		end
		names[modeId] = list
	end
	return { Counts = counts, Countdowns = countdowns, Names = names }
end

local function broadcastQueues()
	local snap = getQueueSnapshot()
	LobbyBuilder.updateQueueDisplay(snap.Counts, snap.Countdowns)
	if lobbyUpdatedRE then
		lobbyUpdatedRE:FireAllClients("queues", snap)
	end
end

local function broadcastLeaderboard()
	local board = PlayerDataService.getSortedLeaderboard()
	LobbyBuilder.updateLeaderboard(board)
	if lobbyUpdatedRE then
		lobbyUpdatedRE:FireAllClients("leaderboard", board)
	end
end

local function removeFromAllQueues(player: Player): boolean
	local removed = false
	for _, q in queues do
		for i = #q.Players, 1, -1 do
			if q.Players[i] == player then
				table.remove(q.Players, i)
				removed = true
			end
		end
	end
	if removed then
		player:SetAttribute("QueuedMode", "")
	end
	return removed
end

local function startMatchFromQueue(modeId: string)
	local q = queues[modeId]
	local def = getModeDef(modeId)
	if not q then
		return
	end
	local batch = table.clone(q.Players)
	table.clear(q.Players)
	q.Countdown = nil
	broadcastQueues()

	local isTeamMode = (def and def.Category == "team")
	for i, p in batch do
		if p.Parent then
			p:SetAttribute("QueuedMode", "")
			if isTeamMode then
				local teamId = if i % 2 == 1 then "Red" else "Blue"
				local teamLabel = if teamId == "Red" then "ทีมแดง" else "ทีมน้ำเงิน"
				p:SetAttribute("TeamId", teamId)
				p:SetAttribute("TeamLabel", teamLabel)
			else
				p:SetAttribute("TeamId", "")
				p:SetAttribute("TeamLabel", "")
			end
			if onEnterMatchCallback then
				onEnterMatchCallback(p, modeId)
			end
		end
	end
end

local function joinQueue(player: Player, modeId: string)
	local def = getModeDef(modeId)
	if not def then
		return
	end
	if player:GetAttribute("GameState") ~= "Lobby" then
		return
	end
	local q = queues[modeId]
	if table.find(q.Players, player) then
		-- Toggle leave when clicking/stepping again
		removeFromAllQueues(player)
		broadcastQueues()
		if lobbyUpdatedRE then
			lobbyUpdatedRE:FireClient(player, "toast", "ออกจากคิว " .. def.Name .. " แล้ว")
		end
		return
	end
	if #q.Players >= def.MaxPlayers then
		if lobbyUpdatedRE then
			lobbyUpdatedRE:FireClient(player, "toast", "คิว " .. def.Name .. " เต็มแล้ว!")
		end
		return
	end

	removeFromAllQueues(player)
	table.insert(q.Players, player)
	player:SetAttribute("QueuedMode", modeId)

	if #q.Players >= def.MinPlayers and not q.Countdown then
		q.Countdown = def.CountdownSeconds
	end
	broadcastQueues()
	if lobbyUpdatedRE then
		lobbyUpdatedRE:FireClient(player, "toast", string.format("เข้าคิว %s แล้ว (%d/%d)", def.Name, #q.Players, def.MaxPlayers))
	end
end

local function wirePrompts()
	local folder = LobbyBuilder.getLobbyFolder()
	if not folder then
		return
	end
	for _, desc in folder:GetDescendants() do
		if desc:IsA("ProximityPrompt") and desc.Name == "LobbyZonePrompt" then
			local zoneId = desc.Parent and desc.Parent:GetAttribute("ZoneId")
			if typeof(zoneId) == "string" then
				desc.Triggered:Connect(function(player)
					if player:GetAttribute("GameState") == "Lobby" then
						if zoneId == "PracticeSolo" then
							removeFromAllQueues(player)
							broadcastQueues()
							if onEnterMatchCallback then
								onEnterMatchCallback(player, "Solo")
							end
						elseif openZoneRE then
							openZoneRE:FireClient(player, zoneId)
						end
					end
				end)
			end
		end
	end
end

function LobbyService.init(remotesFolder: Folder, callbacks: {
	onEnterMatch: (Player, string) -> (),
	onEnterLobby: (Player) -> (),
	onAppearanceChanged: (Player) -> (),
})
	onEnterMatchCallback = callbacks.onEnterMatch
	onEnterLobbyCallback = callbacks.onEnterLobby
	onAppearanceChangedCallback = callbacks.onAppearanceChanged

	PlayerDataService.init()
	LobbyBuilder.build()
	wirePrompts()

	local function ensureRE(name: string): RemoteEvent
		local old = remotesFolder:FindFirstChild(name)
		if old and old:IsA("RemoteEvent") then return old end
		local re = Instance.new("RemoteEvent")
		re.Name = name
		re.Parent = remotesFolder
		return re
	end

	local function ensureRF(name: string): RemoteFunction
		local old = remotesFolder:FindFirstChild(name)
		if old and old:IsA("RemoteFunction") then return old end
		local rf = Instance.new("RemoteFunction")
		rf.Name = name
		rf.Parent = remotesFolder
		return rf
	end

	getLobbyDataRF = ensureRF("GetLobbyData")
	spinWheelRF = ensureRF("SpinLuckyWheel")
	claimDailyRF = ensureRF("ClaimDailyLogin")
	lobbyUpdatedRE = ensureRE("LobbyDataUpdated")
	shopActionRE = ensureRE("ShopAction")
	queueActionRE = ensureRE("QueueAction")
	openZoneRE = ensureRE("OpenLobbyZone")

	getLobbyDataRF.OnServerInvoke = function(player: Player)
		local lastAt = lastFreeSpinAt[player.UserId]
		local nextFreeIn = 0
		if lastAt then
			nextFreeIn = math.max(0, math.ceil(LobbyConfig.WHEEL_FREE_COOLDOWN_SEC - (os.time() - lastAt)))
		end
		local today = math.floor(os.time() / 86400)
		return {
			Profile = PlayerDataService.getSnapshot(player),
			Leaderboard = PlayerDataService.getSortedLeaderboard(),
			Queues = getQueueSnapshot(),
			NextFreeSpinIn = nextFreeIn,
			DailyClaimed = (dailyClaimedDay[player.UserId] == today),
		}
	end

	claimDailyRF.OnServerInvoke = function(player: Player)
		local today = math.floor(os.time() / 86400)
		if dailyClaimedDay[player.UserId] == today then
			return { Ok = false, Message = "วันนี้รับรางวัลล็อกอินไปแล้ว!", Profile = PlayerDataService.getSnapshot(player) }
		end
		dailyClaimedDay[player.UserId] = today
		PlayerDataService.grantReward(player, 150, 0)
		broadcastLeaderboard()
		return {
			Ok = true,
			Coins = 150,
			Message = "รับรางวัลล็อกอินรายวัน +150 C แล้ว!",
			Profile = PlayerDataService.getSnapshot(player),
		}
	end

	spinWheelRF.OnServerInvoke = function(player: Player, reqCount: any)
		if player:GetAttribute("GameState") ~= "Lobby" then
			return { Ok = false, Message = "หมุนได้เฉพาะในหน้าล็อบบี้เท่านั้น!" }
		end
		local spinCount = if reqCount == 5 then 5 else 1
		local now = os.time()
		local lastAt = lastFreeSpinAt[player.UserId]
		local remaining = if lastAt then math.max(0, LobbyConfig.WHEEL_FREE_COOLDOWN_SEC - (now - lastAt)) else 0
		local isFree = (spinCount == 1 and remaining <= 0)
		local prof = PlayerDataService.get(player)
		local cost = if isFree then 0 else (LobbyConfig.WHEEL_SPIN_COST * spinCount)

		if not isFree and prof.Coins < cost then
			return {
				Ok = false,
				Message = string.format("Coins ไม่พอ (ต้องใช้ %d C)", cost),
				NextFreeIn = math.ceil(remaining),
				Profile = PlayerDataService.getSnapshot(player),
			}
		end

		if isFree then
			lastFreeSpinAt[player.UserId] = now
		end

		-- Weighted random pick(s) from LobbyConfig.WHEEL_PRIZES
		local prizes = LobbyConfig.WHEEL_PRIZES
		local totalW = 0
		for _, p in prizes do
			totalW += (p.Weight or 1)
		end

		local totalCoins = 0
		local totalRP = 0
		local results: { any } = {}
		local bestIdx = 1
		local bestScore = -1
		for _ = 1, spinCount do
			local roll = math.random() * totalW
			local acc = 0
			local pickIdx = 1
			for i, p in prizes do
				acc += (p.Weight or 1)
				if roll <= acc then
					pickIdx = i
					break
				end
			end
			local pz = prizes[pickIdx]
			totalCoins += (pz.Coins or 0)
			totalRP += (pz.RP or 0)
			local score = (pz.Coins or 0) + (pz.RP or 0) * 10
			if score >= bestScore then
				bestScore = score
				bestIdx = pickIdx
			end
			table.insert(results, { Index = pickIdx, Prize = pz })
		end

		local prize = prizes[bestIdx]
		PlayerDataService.grantReward(player, totalCoins - cost, totalRP)
		broadcastLeaderboard()

		local newLast = lastFreeSpinAt[player.UserId]
		local nextFreeIn = if newLast then math.max(0, math.ceil(LobbyConfig.WHEEL_FREE_COOLDOWN_SEC - (now - newLast))) else 0
		local summaryMsg = if spinCount == 1
			then ("ได้รับ " .. prize.Name .. "!")
			else string.format("หมุน 5x สำเร็จ! ได้รวม +%d C%s", totalCoins, if totalRP > 0 then string.format(" และ +%d RP", totalRP) else "")
		return {
			Ok = true,
			Count = spinCount,
			Index = bestIdx,
			Prize = prize,
			Results = results,
			TotalCoins = totalCoins,
			TotalRP = totalRP,
			WasFree = isFree,
			Cost = cost,
			NextFreeIn = nextFreeIn,
			Message = summaryMsg,
			Profile = PlayerDataService.getSnapshot(player),
		}
	end

	shopActionRE.OnServerEvent:Connect(function(player: Player, category: any, itemId: any)
		local ok, msg, snap = PlayerDataService.purchaseOrEquip(player, category, itemId)
		if lobbyUpdatedRE then
			lobbyUpdatedRE:FireClient(player, "profile", snap, msg, ok)
		end
		if ok then
			if onAppearanceChangedCallback then
				onAppearanceChangedCallback(player)
			end
			broadcastLeaderboard()
		end
	end)

	queueActionRE.OnServerEvent:Connect(function(player: Player, action: any, modeId: any)
		if typeof(action) ~= "string" then
			return
		end
		if action == "join" and typeof(modeId) == "string" then
			joinQueue(player, modeId)
		elseif action == "leave" then
			if removeFromAllQueues(player) then
				broadcastQueues()
				if lobbyUpdatedRE then
					lobbyUpdatedRE:FireClient(player, "toast", "ยกเลิกคิวแล้ว")
				end
			end
		elseif action == "solo" then
			removeFromAllQueues(player)
			broadcastQueues()
			if onEnterMatchCallback then
				onEnterMatchCallback(player, if typeof(modeId) == "string" then modeId else "Solo")
			end
		elseif action == "lobby" then
			removeFromAllQueues(player)
			broadcastQueues()
			if onEnterLobbyCallback then
				onEnterLobbyCallback(player)
			end
		end
	end)

	PlayerDataService.onProfileChanged(function(player, _prof)
		if lobbyUpdatedRE then
			lobbyUpdatedRE:FireClient(player, "profile", PlayerDataService.getSnapshot(player))
		end
	end)

	-- Matchmaking countdown loop (1 Hz)
	task.spawn(function()
		while true do
			task.wait(1)
			local changed = false
			for modeId, q in queues do
				local def = getModeDef(modeId)
				if not def then continue end
				-- Prune disconnected players
				for i = #q.Players, 1, -1 do
					if not q.Players[i].Parent or q.Players[i]:GetAttribute("GameState") ~= "Lobby" then
						table.remove(q.Players, i)
						changed = true
					end
				end
				if #q.Players >= def.MinPlayers then
					if q.Countdown == nil then
						q.Countdown = def.CountdownSeconds
						changed = true
					else
						q.Countdown -= 1
						changed = true
						if q.Countdown <= 0 then
							startMatchFromQueue(modeId)
							changed = false
						end
					end
				elseif q.Countdown ~= nil then
					q.Countdown = nil
					changed = true
				end
			end
			if changed then
				broadcastQueues()
			end
		end
	end)

	broadcastQueues()
	broadcastLeaderboard()
end

function LobbyService.onPlayerAdded(player: Player)
	player:SetAttribute("GameState", "Lobby")
	player:SetAttribute("QueuedMode", "")
	PlayerDataService.load(player)
	broadcastLeaderboard()
end

function LobbyService.onPlayerRemoving(player: Player)
	local removed = removeFromAllQueues(player)
	PlayerDataService.cleanup(player)
	if removed then
		broadcastQueues()
	end
	broadcastLeaderboard()
end

function LobbyService.getSpawnCFrame(): CFrame
	return LobbyBuilder.getSpawnCFrame()
end

return LobbyService
