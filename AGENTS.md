# Boom Squad — Project Rules

- **Game:** *Boom Squad: มิตรภาพจบตรงนี้* (Roblox 2.5D Turn-based Artillery, player Avatar, Code + Rojo).
- **Rojo Live Sync:** When the user starts working on code or testing in this project, check if `localhost:34872` is already listening. If not, automatically start `rojo serve default.project.json` in the background (`IsDaemon: true`).
  - Use `rojo` from PATH, or fallback to `C:\Users\MyPC\AppData\Local\Microsoft\WinGet\Packages\Rojo.Rojo_Microsoft.Winget.Source_8wekyb3d8bbwe\rojo.exe`.
- **Build & Sync:** Keep `src/` as the source of truth; rebuild `places/BoomSquad.rbxl` with `rojo build -o places\BoomSquad.rbxl` on milestone commits.
- **Security:** Keep damage, turns, currency, economy, and explosion positions validated server-side.
- **IP Safety:** Do not copy Team17 / *Worms* assets, names, or audio.
