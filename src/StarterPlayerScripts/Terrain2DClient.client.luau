-- Client-side EditableImage pixel-exact destructible terrain renderer.
-- Supports sharp 2-tile solid mode (2 x 1024x560 = 2048x560, 8 px/stud!) AND legacy 1-tile mode.
-- Uses exact circular cutout matching Terrain2DService collision 1:1 with zero mismatch.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local T2D = require(ReplicatedStorage.Shared.Terrain2DConfig)

type TileRuntime = {
	ei: EditableImage,
	label: ImageLabel,
	leftX: number,
	topY: number,
	worldW: number,
	worldH: number,
	w: number,
	h: number,
}

local basePixelCache: { [string]: { buf: buffer, w: number, h: number } } = {}
local activeTiles: { TileRuntime } = {}
local visualFolder: Folder? = nil
local currentGen = -1
local loadingGen = -1

local function clearVisual()
	for _, t in activeTiles do
		t.ei:Destroy()
	end
	activeTiles = {}
	if visualFolder then
		visualFolder:Destroy()
		visualFolder = nil
	end
end

local function createTilePart(parent: Folder, name: string, centerX: number, centerY: number, worldW: number, worldH: number, pixW: number, pixH: number): ImageLabel
	local board = Instance.new("Part")
	board.Name = name
	board.Size = Vector3.new(worldW, worldH, 0.2)
	board.CFrame = CFrame.new(centerX, centerY, T2D.VISUAL_Z)
	board.Transparency = 1
	board.Anchored = true
	board.CanCollide = false
	board.CanQuery = false
	board.CanTouch = false
	board.CastShadow = false
	board.Parent = parent

	local sg = Instance.new("SurfaceGui")
	sg.Name = name .. "Gui"
	sg.Face = Enum.NormalId.Back -- faces +Z camera!
	sg.LightInfluence = 0
	sg.Brightness = 1.02
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(pixW, pixH)
	sg.AlwaysOnTop = false
	sg.Parent = board

	local img = Instance.new("ImageLabel")
	img.Name = "TerrainPixels"
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Stretch
	img.Parent = sg
	return img
end

local function applyCraterToTile(tile: TileRuntime, wx: number, wy: number, r: number, burning: boolean)
	local ppsX = tile.w / tile.worldW
	local ppsY = tile.h / tile.worldH
	local scorchPad = if burning then 2.2 else 1.5
	local outerStud = r + scorchPad

	-- Quick reject if crater doesn't touch this tile!
	if wx + outerStud < tile.leftX or wx - outerStud > tile.leftX + tile.worldW then return end
	if wy - outerStud > tile.topY or wy + outerStud < tile.topY - tile.worldH then return end

	local cx = (wx - tile.leftX) * ppsX
	local cy = (tile.topY - wy) * ppsY
	local rPx = r * ppsX
	local outerPx = outerStud * ppsX

	local x0 = math.max(0, math.floor(cx - outerPx))
	local x1 = math.min(tile.w - 1, math.ceil(cx + outerPx))
	local y0 = math.max(0, math.floor(cy - outerPx))
	local y1 = math.min(tile.h - 1, math.ceil(cy + outerPx))
	if x1 < x0 or y1 < y0 then return end

	local rw = x1 - x0 + 1
	local rh = y1 - y0 + 1
	local patch = tile.ei:ReadPixelsBuffer(Vector2.new(x0, y0), Vector2.new(rw, rh))

	local r2 = rPx * rPx
	local out2 = outerPx * outerPx
	local sR = if burning then 40 else 26
	local sG = if burning then 20 else 20
	local sB = if burning then 10 else 16

	for ly = 0, rh - 1 do
		local py = y0 + ly
		local dy = py - cy
		local dy2 = dy * dy
		for lx = 0, rw - 1 do
			local px = x0 + lx
			local dx = px - cx
			local d2 = dx * dx + dy2
			if d2 > out2 then continue end
			local off = (ly * rw + lx) * 4
			local a = buffer.readu8(patch, off + 3)
			if a == 0 then continue end

			if d2 <= r2 then
				-- Exact circular alpha=0 hole matching server collision grid 1:1!
				buffer.writeu8(patch, off, 0)
				buffer.writeu8(patch, off + 1, 0)
				buffer.writeu8(patch, off + 2, 0)
				buffer.writeu8(patch, off + 3, 0)
			else
				local dist = math.sqrt(d2)
				local t = 1 - ((dist - rPx) / math.max(1, outerPx - rPx))
				local dark = math.clamp(t * 0.85, 0, 0.88)
				buffer.writeu8(patch, off, math.floor(buffer.readu8(patch, off) * (1 - dark) + sR * dark))
				buffer.writeu8(patch, off + 1, math.floor(buffer.readu8(patch, off + 1) * (1 - dark) + sG * dark))
				buffer.writeu8(patch, off + 2, math.floor(buffer.readu8(patch, off + 2) * (1 - dark) + sB * dark))
			end
		end
	end

	tile.ei:WritePixelsBuffer(Vector2.new(x0, y0), Vector2.new(rw, rh), patch)
end

local function fetchPixels(imageId: string, gen: number): { buf: buffer, w: number, h: number }?
	if basePixelCache[imageId] then
		return basePixelCache[imageId]
	end
	local ok, loadedEI = pcall(function()
		return AssetService:CreateEditableImageAsync(Content.fromUri(imageId))
	end)
	if loadingGen ~= gen then
		if ok and loadedEI then loadedEI:Destroy() end
		return nil
	end
	if not ok or not loadedEI then
		warn("[Terrain2DClient] CreateEditableImageAsync failed for " .. imageId .. ": " .. tostring(loadedEI))
		return nil
	end
	local w = math.floor(loadedEI.Size.X)
	local h = math.floor(loadedEI.Size.Y)
	local buf = loadedEI:ReadPixelsBuffer(Vector2.zero, Vector2.new(w, h))
	loadedEI:Destroy()
	local entry = { buf = buf, w = w, h = h }
	basePixelCache[imageId] = entry
	return entry
end

local function loadFromAttributes()
	local mode = ReplicatedStorage:GetAttribute("Terrain2DMode")
	local gen = ReplicatedStorage:GetAttribute("Terrain2DGeneration")
	if typeof(gen) ~= "number" then gen = 0 end
	if typeof(mode) ~= "string" then mode = "" end
	if mode == "" then
		clearVisual()
		currentGen = gen
		return
	end
	if currentGen == gen and #activeTiles > 0 then
		return
	end
	loadingGen = gen

	local specs = {}
	if mode == "sharp2" then
		local lId = ReplicatedStorage:GetAttribute("Terrain2DLeftId")
		local rId = ReplicatedStorage:GetAttribute("Terrain2DRightId")
		if typeof(lId) ~= "string" or typeof(rId) ~= "string" or lId == "" or rId == "" then
			return
		end
		local attrW = ReplicatedStorage:GetAttribute("Terrain2DWorldW")
		local attrH = ReplicatedStorage:GetAttribute("Terrain2DWorldH")
		local attrLX = ReplicatedStorage:GetAttribute("Terrain2DLeftX")
		local attrTY = ReplicatedStorage:GetAttribute("Terrain2DTopY")
		local ww = if typeof(attrW) == "number" then attrW else T2D.SHARP_WORLD_W
		local wh = if typeof(attrH) == "number" then attrH else T2D.SHARP_WORLD_H
		local lx = if typeof(attrLX) == "number" then attrLX else T2D.SHARP_LEFT_X
		local ty = if typeof(attrTY) == "number" then attrTY else T2D.SHARP_TOP_Y
		local tileW = ww * 0.5
		local cy = ty - wh * 0.5
		table.insert(specs, { name = "SolidTileL", id = lId, cx = lx + tileW * 0.5, cy = cy, lx = lx, ty = ty, ww = tileW, wh = wh })
		table.insert(specs, { name = "SolidTileR", id = rId, cx = lx + tileW * 1.5, cy = cy, lx = lx + tileW, ty = ty, ww = tileW, wh = wh })
	else
		local id = ReplicatedStorage:GetAttribute("Terrain2DImageId")
		if typeof(id) ~= "string" or id == "" then return end
		table.insert(specs, { name = "Terrain2DCanvas", id = id, cx = T2D.CENTER_X, cy = T2D.CENTER_Y, lx = T2D.LEFT_X, ty = T2D.TOP_Y, ww = T2D.WORLD_W, wh = T2D.WORLD_H })
	end

	local loadedData = {}
	for _, s in specs do
		local d = fetchPixels(s.id, gen)
		if not d or loadingGen ~= gen then return end
		table.insert(loadedData, { spec = s, data = d })
	end

	if loadingGen ~= gen then return end
	clearVisual()

	local f = Instance.new("Folder")
	f.Name = "BoomTerrain2DVisual"
	f.Parent = workspace
	visualFolder = f

	for _, item in loadedData do
		local s, d = item.spec, item.data
		local ei = AssetService:CreateEditableImage({ Size = Vector2.new(d.w, d.h) })
		ei:WritePixelsBuffer(Vector2.zero, Vector2.new(d.w, d.h), d.buf)
		local lbl = createTilePart(f, s.name, s.cx, s.cy, s.ww, s.wh, d.w, d.h)
		lbl.ImageContent = Content.fromObject(ei)
		table.insert(activeTiles, {
			ei = ei,
			label = lbl,
			leftX = s.lx,
			topY = s.ty,
			worldW = s.ww,
			worldH = s.wh,
			w = d.w,
			h = d.h,
		})
	end
	currentGen = gen

	-- Replay any craters already carved in this generation!
	task.spawn(function()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local rf = remotes and remotes:FindFirstChild(Config.REMOTE_TERRAIN2D_SYNC)
		if rf and rf:IsA("RemoteFunction") then
			local ok, state = pcall(function() return rf:InvokeServer() end)
			if ok and state and state.generation == gen and currentGen == gen and state.craters then
				for _, c in state.craters do
					for _, tile in activeTiles do
						applyCraterToTile(tile, c.x, c.y, c.r, c.burning == true)
					end
				end
			end
		end
	end)
end

ReplicatedStorage:GetAttributeChangedSignal("Terrain2DGeneration"):Connect(loadFromAttributes)
loadFromAttributes()

local connectedCarve: RBXScriptConnection? = nil
local function hookCarveRemote(re: Instance)
	if connectedCarve or not re:IsA("RemoteEvent") or re.Name ~= Config.REMOTE_TERRAIN2D_CARVE then
		return
	end
	connectedCarve = re.OnClientEvent:Connect(function(wx: number, wy: number, r: number, burning: boolean, gen: number)
		if gen ~= currentGen then
			loadFromAttributes()
		end
		for _, tile in activeTiles do
			applyCraterToTile(tile, wx, wy, r, burning)
		end
	end)
end

task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local existing = remotes:FindFirstChild(Config.REMOTE_TERRAIN2D_CARVE)
	if existing then
		hookCarveRemote(existing)
	else
		remotes.ChildAdded:Connect(hookCarveRemote)
	end
end)
