# Boom Squad — Project Rules

- **Game:** *Boom Squad: มิตรภาพจบตรงนี้* (Roblox 2.5D Turn-based Artillery, player Avatar, Code + Rojo).
- **Rojo Live Sync:** When the user starts working on code or testing in this project, check if `localhost:34872` is already listening. If not, automatically start `rojo serve default.project.json` in the background (`IsDaemon: true`).
  - Use `rojo` from PATH, or fallback to `%LOCALAPPDATA%\Microsoft\WinGet\Packages\Rojo.Rojo_Microsoft.Winget.Source_8wekyb3d8bbwe\rojo.exe`.
- **Build & Sync:** Keep `src/` as the source of truth; verify builds with `rojo build -o places\BoomSquad.rbxl` (`places/*.rbxl` is gitignored so teammates never hit binary merge conflicts).
- **Collaboration:** Safe `git pull` on start; split feature work across separate files or branches when multiple developers push simultaneously.
- **Security:** Keep damage, turns, currency, economy, and explosion positions validated server-side.
- **IP Safety:** Do not copy Team17 / *Worms* assets, names, or audio.
- **Map Authoring Pipeline:** Read and follow `docs/IMAGE_TO_MAP_PIPELINE.md` whenever generating map concepts or building real **Match Maps** (4 distinct concepts first, 300-stud flush `Z=0` CSG geometry, curved `disc`/`arch` silhouettes + `IsBarrelDeco` cross-section details, tight diorama frustum backdrop, and `hasWater` rules).
- **Default Skills (always apply for this project):**
  - **Graphics & Visuals:** Read and follow `game-visuals` (`~/.gemini/config/skills/game-visuals/SKILL.md`) for lighting, materials, particles, atmosphere, and readability.
  - **Game Feel & Juice:** Read and follow `game-feel` (`~/.gemini/config/skills/game-feel/SKILL.md`) for screen shake, hit-stop, knockback, squash/stretch, and punchy feedback.
  - **Projectiles & Physics:** Read and follow `roblox-physics` (`~/.gemini/config/skills/roblox-physics/SKILL.md`) and `physics-tuning` (`~/.gemini/config/skills/physics-tuning/SKILL.md`) for raycasts, tunneling prevention, arcs, gravity, and network ownership.
  - **Characters & Rigs:** Read and follow `roblox-characters` (`~/.gemini/config/skills/roblox-characters/SKILL.md`) for R15/R6/`AnimationConstraint` belly-crawl rigs, respawn, and `Humanoid` tuning.
  - **UX/UI & Mobile HUD:** Read and follow `roblox-ui` (`~/.gemini/config/skills/roblox-ui/SKILL.md`) and `game-ui-ux` (`~/.gemini/config/skills/game-ui-ux/SKILL.md`) for responsive `ScreenGui`, safe areas, scaling, touch controls, and readable HUD/menus.
