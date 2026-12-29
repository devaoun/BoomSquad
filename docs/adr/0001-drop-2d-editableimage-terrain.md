# Use 3D Flush Parts + CSG instead of 2D EditableImage Terrain

`Terrain2D*` (`EditableImage`) exists in the repository from an earlier experiment, but it does not work well enough for Boom Squad's worm-scale arenas. We decided to drop the 2D `EditableImage` terrain path completely and standardize all **Match Maps** on 3D flush single-layer parts carved with CSG (`GeometryService:SubtractAsync`), which already integrates with lighting, depth, worm climbing physics, and crater carving.

## Consequences

- `Terrain2DService`, `Terrain2DClient`, and `Terrain2DConfig` should be removed once map design alignment is complete.
- Every new **Match Map** concept image must be buildable from solid CSG-carvable 3D primitives on the playable Z-plane.
