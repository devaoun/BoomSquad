-- Server-side 2.5D EditableImage collision grid & crater sync.
-- Supports sharp 2-tile solid-only maps (1-stud exact grid, dynamic height, 8 px/stud visual!)
-- and legacy single-tile maps (2-stud grid, 128x64 cells).

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local T2D = require(ReplicatedStorage.Shared.Terrain2DConfig)

local Terrain2DService = {}

export type CraterEntry = {
	x: number,
	y: number,
	r: number,
	burning: boolean,
}

type GridMeta = {
	buf: buffer,
	leftX: number,
	topY: number,
	worldW: number,
	worldH: number,
	cell: number,
	gw: number,
	gh: number,
	chunkCells: number,
	isSharp: boolean,
}

local baseGrids: { [string]: GridMeta } = {}
local activeMeta: GridMeta? = nil
local activeGrid: buffer? = nil
local activeMapId: string? = nil
local activeFolder: Folder? = nil
local craterLog: { CraterEntry } = {}
local generation = 0
local carveRemote: RemoteEvent? = nil
local syncRemote: RemoteFunction? = nil

local function ensureRemotes()
	local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotesFolder then
		remotesFolder = Instance.new("Folder")
		remotesFolder.Name = "Remotes"
		remotesFolder.Parent = ReplicatedStorage
	end
	if not carveRemote or not carveRemote.Parent then
		local existing = remotesFolder:FindFirstChild(Config.REMOTE_TERRAIN2D_CARVE)
		if existing and existing:IsA("RemoteEvent") then
			carveRemote = existing
		else
			local re = Instance.new("RemoteEvent")
			re.Name = Config.REMOTE_TERRAIN2D_CARVE
			re.Parent = remotesFolder
			carveRemote = re
		end
	end
	if not syncRemote or not syncRemote.Parent then
		local existing = remotesFolder:FindFirstChild(Config.REMOTE_TERRAIN2D_SYNC)
		if existing and existing:IsA("RemoteFunction") then
			syncRemote = existing
		else
			local rf = Instance.new("RemoteFunction")
			rf.Name = Config.REMOTE_TERRAIN2D_SYNC
			rf.Parent = remotesFolder
			syncRemote = rf
		end
		syncRemote.OnServerInvoke = function(_player: Player)
			return {
				mapId = activeMapId,
				generation = generation,
				craters = craterLog,
			}
		end
	end
end

local function sampleTileIntoGrid(imageId: string, grid: buffer, gw: number, gh: number, colOffset: number, colCount: number, leftX: number, topY: number, cell: number, minWorldY: number, thresh: number): boolean
	local ok, ei = pcall(function()
		return AssetService:CreateEditableImageAsync(Content.fromUri(imageId))
	end)
	if not ok or not ei then
		warn(string.format("[Terrain2DService] Failed to load %s: %s", imageId, tostring(ei)))
		return false
	end
	local w = math.floor(ei.Size.X)
	local h = math.floor(ei.Size.Y)
	local raw = ei:ReadPixelsBuffer(Vector2.zero, Vector2.new(w, h))
	ei:Destroy()

	for cy = 0, gh - 1 do
		local wy = topY - (cy + 0.5) * cell
		if wy <= minWorldY then
			continue
		end
		local py0 = math.floor((cy / gh) * h)
		local py1 = math.min(h - 1, math.max(py0, math.floor(((cy + 1) / gh) * h) - 1))
		for lx = 0, colCount - 1 do
			local cx = colOffset + lx
			local px0 = math.floor((lx / colCount) * w)
			local px1 = math.min(w - 1, math.max(px0, math.floor(((lx + 1) / colCount) * w) - 1))
			-- Exact center + corner average inside this 1-stud cell!
			local solid = 0
			local total = 0
			local pyStep = math.max(1, math.floor((py1 - py0) / 2))
			local pxStep = math.max(1, math.floor((px1 - px0) / 2))
			for py = py0, py1, pyStep do
				for px = px0, px1, pxStep do
					local off = (py * w + px) * 4 + 3
					if buffer.readu8(raw, off) >= thresh then
						solid += 1
					end
					total += 1
				end
			end
			if total > 0 and solid >= math.ceil(total * 0.55) then
				buffer.writeu8(grid, cy * gw + cx, 1)
			end
		end
	end
	return true
end

local function buildBaseGrid(mapDef: any): GridMeta?
	if baseGrids[mapDef.id] then
		return baseGrids[mapDef.id]
	end
	local minWorldY = Config.WATER_TOP_Y + 0.25
	local thresh = T2D.ALPHA_SOLID_THRESHOLD

	if mapDef.solidTiles and mapDef.solidTiles.left and mapDef.solidTiles.right then
		local st = mapDef.solidTiles
		local worldW = st.worldW or T2D.SHARP_WORLD_W
		local worldH = st.worldH or T2D.SHARP_WORLD_H
		local leftX = st.leftX or T2D.SHARP_LEFT_X
		local bottomY = st.bottomY or T2D.SHARP_BOTTOM_Y
		local topY = bottomY + worldH
		local cell = st.cell or T2D.SHARP_CELL
		local gw = math.floor(worldW / cell + 0.5)
		local gh = math.floor(worldH / cell + 0.5)
		local grid = buffer.create(gw * gh)
		local okL = sampleTileIntoGrid(st.left, grid, gw, gh, 0, gw // 2, leftX, topY, cell, minWorldY, thresh)
		local okR = sampleTileIntoGrid(st.right, grid, gw, gh, gw // 2, gw // 2, leftX, topY, cell, minWorldY, thresh)
		if not okL or not okR then
			return nil
		end
		local meta: GridMeta = {
			buf = grid,
			leftX = leftX,
			topY = topY,
			worldW = worldW,
			worldH = worldH,
			cell = cell,
			gw = gw,
			gh = gh,
			chunkCells = T2D.SHARP_CHUNK_CELLS_X,
			isSharp = true,
		}
		baseGrids[mapDef.id] = meta
		return meta
	elseif mapDef.terrain2DImage and mapDef.terrain2DImage ~= "" then
		local gw, gh = T2D.GRID_W, T2D.GRID_H
		local grid = buffer.create(gw * gh)
		local ok = sampleTileIntoGrid(mapDef.terrain2DImage, grid, gw, gh, 0, gw, T2D.LEFT_X, T2D.TOP_Y, T2D.CELL, minWorldY, 170)
		if not ok then
			return nil
		end
		local meta: GridMeta = {
			buf = grid,
			leftX = T2D.LEFT_X,
			topY = T2D.TOP_Y,
			worldW = T2D.WORLD_W,
			worldH = T2D.WORLD_H,
			cell = T2D.CELL,
			gw = gw,
			gh = gh,
			chunkCells = T2D.CHUNK_CELLS_X,
			isSharp = false,
		}
		baseGrids[mapDef.id] = meta
		return meta
	end
	return nil
end

local function rebuildChunk(chunkIdx: number)
	local meta = activeMeta
	local grid = activeGrid
	if not meta or not grid or not activeFolder then return end
	local chunkName = "T2DChunk_" .. chunkIdx
	local old = activeFolder:FindFirstChild(chunkName)
	if old then
		old:Destroy()
	end
	local chunkFolder = Instance.new("Folder")
	chunkFolder.Name = chunkName

	local xStart = chunkIdx * meta.chunkCells
	local xEnd = math.min(meta.gw - 1, xStart + meta.chunkCells - 1)
	local cell = meta.cell
	local thickZ = Config.ISLAND_THICKNESS_Z
	local gw = meta.gw

	local openRuns: { [string]: { x0: number, x1: number, y0: number, y1: number } } = {}
	local finished: { { x0: number, x1: number, y0: number, y1: number } } = {}

	for cy = 0, meta.gh - 1 do
		local nextRuns: { [string]: { x0: number, x1: number, y0: number, y1: number } } = {}
		local cx = xStart
		while cx <= xEnd do
			if buffer.readu8(grid, cy * gw + cx) == 1 then
				local rx0 = cx
				while cx <= xEnd and buffer.readu8(grid, cy * gw + cx) == 1 do
					cx += 1
				end
				local rx1 = cx - 1
				local key = rx0 .. ":" .. rx1
				local prev = openRuns[key]
				if prev then
					prev.y1 = cy
					nextRuns[key] = prev
					openRuns[key] = nil
				else
					nextRuns[key] = { x0 = rx0, x1 = rx1, y0 = cy, y1 = cy }
				end
			else
				cx += 1
			end
		end
		for _, r in openRuns do
			table.insert(finished, r)
		end
		openRuns = nextRuns
	end
	for _, r in openRuns do
		table.insert(finished, r)
	end

	for _, r in finished do
		local sx = (r.x1 - r.x0 + 1) * cell
		local sy = (r.y1 - r.y0 + 1) * cell
		local wx = meta.leftX + (r.x0 + r.x1 + 1) * 0.5 * cell
		local wy = meta.topY - (r.y0 + r.y1 + 1) * 0.5 * cell
		local p = Instance.new("Part")
		p.Name = "Solid"
		p.Size = Vector3.new(sx, sy, thickZ)
		p.CFrame = CFrame.new(wx, wy, Config.PLANE_Z)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = true
		p.CanQuery = true
		p.CanTouch = false
		p.CastShadow = false
		p:SetAttribute("IsTerrain2DCollision", true)
		p.Parent = chunkFolder
	end

	chunkFolder.Parent = activeFolder
end

-- Wake sleeping Humanoid / bot rigs near a carved crater so they fall IMMEDIATELY!
local function wakeBodiesNear(wx: number, wy: number, r: number)
	local wakeR = r + 10
	for _, inst in workspace:GetDescendants() do
		if inst:IsA("BasePart") and inst.Name == "HumanoidRootPart" and not inst.Anchored then
			local dx = inst.Position.X - wx
			local dy = inst.Position.Y - wy
			if dx * dx + dy * dy <= wakeR * wakeR then
				local v = inst.AssemblyLinearVelocity
				if math.abs(v.Y) < 0.5 then
					inst.AssemblyLinearVelocity = Vector3.new(v.X, -2.5, 0)
				end
				inst:SetNetworkOwner(inst:GetNetworkOwner())
			end
		end
	end
end

function Terrain2DService.isActive(): boolean
	return activeGrid ~= nil and activeMeta ~= nil
end

function Terrain2DService.clear()
	activeGrid = nil
	activeMeta = nil
	activeMapId = nil
	craterLog = {}
	generation += 1
	ReplicatedStorage:SetAttribute("Terrain2DMode", "")
	ReplicatedStorage:SetAttribute("Terrain2DLeftId", "")
	ReplicatedStorage:SetAttribute("Terrain2DRightId", "")
	ReplicatedStorage:SetAttribute("Terrain2DImageId", "")
	ReplicatedStorage:SetAttribute("Terrain2DGeneration", generation)
end

function Terrain2DService.load(mapDef: any, targetFolder: Folder): boolean
	ensureRemotes()
	local meta = buildBaseGrid(mapDef)
	if not meta then
		Terrain2DService.clear()
		return false
	end

	local copy = buffer.create(buffer.len(meta.buf))
	buffer.copy(copy, 0, meta.buf, 0, buffer.len(meta.buf))

	activeMeta = meta
	activeGrid = copy
	activeMapId = mapDef.id
	activeFolder = targetFolder
	craterLog = {}
	generation += 1

	targetFolder:ClearAllChildren()
	local numChunks = math.ceil(meta.gw / meta.chunkCells)
	for ci = 0, numChunks - 1 do
		rebuildChunk(ci)
	end

	if meta.isSharp and mapDef.solidTiles then
		ReplicatedStorage:SetAttribute("Terrain2DMode", "sharp2")
		ReplicatedStorage:SetAttribute("Terrain2DLeftId", mapDef.solidTiles.left)
		ReplicatedStorage:SetAttribute("Terrain2DRightId", mapDef.solidTiles.right)
		ReplicatedStorage:SetAttribute("Terrain2DImageId", "")
		ReplicatedStorage:SetAttribute("Terrain2DWorldW", meta.worldW)
		ReplicatedStorage:SetAttribute("Terrain2DWorldH", meta.worldH)
		ReplicatedStorage:SetAttribute("Terrain2DLeftX", meta.leftX)
		ReplicatedStorage:SetAttribute("Terrain2DTopY", meta.topY)
	else
		ReplicatedStorage:SetAttribute("Terrain2DMode", "legacy1")
		ReplicatedStorage:SetAttribute("Terrain2DLeftId", "")
		ReplicatedStorage:SetAttribute("Terrain2DRightId", "")
		ReplicatedStorage:SetAttribute("Terrain2DImageId", mapDef.terrain2DImage or "")
		ReplicatedStorage:SetAttribute("Terrain2DWorldW", meta.worldW)
		ReplicatedStorage:SetAttribute("Terrain2DWorldH", meta.worldH)
		ReplicatedStorage:SetAttribute("Terrain2DLeftX", meta.leftX)
		ReplicatedStorage:SetAttribute("Terrain2DTopY", meta.topY)
	end
	ReplicatedStorage:SetAttribute("Terrain2DGeneration", generation)
	return true
end

function Terrain2DService.carve(position: Vector3, radius: number, burning: boolean?): { Vector3 }
	local meta = activeMeta
	local grid = activeGrid
	if not meta or not grid or not activeFolder then
		return {}
	end
	ensureRemotes()

	local wx = position.X
	local wy = position.Y
	local r = math.max(2.0, radius)
	local cell = meta.cell
	local gw, gh = meta.gw, meta.gh

	local cx0 = math.max(0, math.floor((wx - r - meta.leftX) / cell))
	local cx1 = math.min(gw - 1, math.floor((wx + r - meta.leftX) / cell))
	local cy0 = math.max(0, math.floor((meta.topY - (wy + r)) / cell))
	local cy1 = math.min(gh - 1, math.floor((meta.topY - (wy - r)) / cell))

	local r2 = r * r
	local carvedAny = false
	for cy = cy0, cy1 do
		local py = meta.topY - (cy + 0.5) * cell
		local dy = py - wy
		local dy2 = dy * dy
		for cx = cx0, cx1 do
			local px = meta.leftX + (cx + 0.5) * cell
			local dx = px - wx
			if dx * dx + dy2 <= r2 then
				local idx = cy * gw + cx
				if buffer.readu8(grid, idx) == 1 then
					buffer.writeu8(grid, idx, 0)
					carvedAny = true
				end
			end
		end
	end

	if carvedAny then
		local chunk0 = math.floor(cx0 / meta.chunkCells)
		local chunk1 = math.floor(cx1 / meta.chunkCells)
		for ci = chunk0, chunk1 do
			rebuildChunk(ci)
		end
		pcall(wakeBodiesNear, wx, wy, r)
	end

	local isBurn = (burning == true)
	table.insert(craterLog, { x = wx, y = wy, r = r, burning = isBurn })
	if carveRemote then
		carveRemote:FireAllClients(wx, wy, r, isBurn, generation)
	end

	local edgePts: { Vector3 } = {}
	for i = 0, 5 do
		local a = i * (math.pi * 2 / 6)
		table.insert(edgePts, Vector3.new(wx + math.cos(a) * (r * 0.92), wy + math.sin(a) * (r * 0.92), Config.PLANE_Z))
	end
	return edgePts
end

-- Create remotes immediately so clients never miss the first crater event!
ensureRemotes()

return Terrain2DService
