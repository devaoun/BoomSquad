-- Exact 1:1 coordinate mapping for Boom Squad's 2.5D destructible EditableImage terrain.
-- Supports BOTH:
--   1) Sharp 2-tile single-layer solid mode (solidTiles = { left, right }):
--      Each tile is 1024x560 covering 128x70 studs = 8 px/stud exact (2048x560 combined!)
--      Blender Z=[-12..+58] (sea Z=-9.2 -> Roblox Y=-22.0) => Roblox Y=[-24.8..+45.2].
--   2) Legacy single-tile mode (terrain2DImage): 1024x512 covering 256x128 studs (4 px/stud).

local Terrain2DConfig = {}

-- Sharp 2-tile solid layer constants (default for upgraded single-layer maps!)
Terrain2DConfig.SHARP_TILE_PIX_W = 1024
Terrain2DConfig.SHARP_TILE_PIX_H = 560
Terrain2DConfig.SHARP_TILE_WORLD_W = 128
Terrain2DConfig.SHARP_WORLD_W = 256
Terrain2DConfig.SHARP_WORLD_H = 70
Terrain2DConfig.SHARP_LEFT_X = -128
Terrain2DConfig.SHARP_RIGHT_X = 128
Terrain2DConfig.SHARP_BOTTOM_Y = -24.8
Terrain2DConfig.SHARP_TOP_Y = 45.2
Terrain2DConfig.SHARP_CENTER_Y = 10.2
Terrain2DConfig.SHARP_CELL = 1 -- 1-stud exact collision precision!
Terrain2DConfig.SHARP_GRID_W = 256
Terrain2DConfig.SHARP_GRID_H = 70
Terrain2DConfig.SHARP_CHUNK_CELLS_X = 16 -- 16 studs wide per dirty rebuild chunk (16 chunks)

-- Legacy single-tile constants
Terrain2DConfig.PIX_W = 1024
Terrain2DConfig.PIX_H = 512
Terrain2DConfig.WORLD_W = 256
Terrain2DConfig.WORLD_H = 128
Terrain2DConfig.CENTER_X = 0
Terrain2DConfig.CENTER_Y = 31.2
Terrain2DConfig.LEFT_X = -128
Terrain2DConfig.RIGHT_X = 128
Terrain2DConfig.BOTTOM_Y = -32.8
Terrain2DConfig.TOP_Y = 95.2
Terrain2DConfig.CELL = 2
Terrain2DConfig.GRID_W = 128
Terrain2DConfig.GRID_H = 64
Terrain2DConfig.CHUNK_CELLS_X = 8

-- Visual plane Z: just behind players/bots/crosshair/projectiles (Z=0), way in front of sky backdrop!
Terrain2DConfig.VISUAL_Z = -1.6
Terrain2DConfig.ALPHA_SOLID_THRESHOLD = 190

return Terrain2DConfig
