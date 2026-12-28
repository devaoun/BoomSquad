# Boom Squad tool connections (DSH MCP bundle)

This local, configuration-only DSH bundle registers two MCP servers for the Boom Squad project on this PC:

| Server name | What it connects to | Launched by DSH as |
|---|---|---|
| `blender` | Blender Lab MCP add-on inside a running Blender window | `uv --directory C:\Users\PIG_W\AppData\Local\Programs\blender_mcp\mcp run blender-mcp` |
| `roblox` | Roblox Studio's built-in Studio MCP server | `cmd.exe /c C:\Users\PIG_W\AppData\Local\Programs\BoomSquadTools\roblox-studio-mcp.cmd` |

Both servers use `toolLoading: on-demand`, so they cost one loader tool plus a short tool catalog until the agent loads the tools it needs.

## One-time setup on the Blender side

1. Blender 5.3.1 is installed at `C:\Users\PIG_W\AppData\Local\Programs\Blender\blender-5.3.1-windows-x64\blender.exe` (added to the user PATH).
2. The Blender Lab **MCP** extension v1.0.3 is installed in Blender 5.3 and enabled. Online access is enabled in Blender preferences, and auto-start is on by default (localhost port 9876).
3. Launch Blender normally and keep the window open. The add-on starts the bridge about a second after Blender starts. Check **Preferences > Add-ons > MCP** if it does not.

## One-time setup on the Roblox Studio side

1. Open Roblox Studio and open any place or the Boom Squad place.
2. Go to **Assistant > ... > Manage MCP Servers** and switch on **Enable Studio as MCP server**.
3. Keep Studio open while using the `roblox` MCP tools. The wrapper picks the newest installed Studio version that contains `StudioMCP.exe`, so Studio updates do not break the DSH configuration.

## Using it in DSH

Tools appear as `mcp__blender__*` and `mcp__roblox__*`. With on-demand loading, first load the tools you need with `mcp__blender__load_tools` or `mcp__roblox__load_tools`.

The servers are configured by `cordis.patch.yml` in this folder and installed in the DSH desktop profile. Toggle either server in **Plugins > Connectors** when the official Connectors bundle is enabled.

## Local versions installed

- Rojo CLI 7.8.1: `C:\Users\PIG_W\AppData\Local\Programs\Rojo\rojo.exe`
- Rojo Studio plugin: `C:\Users\PIG_W\AppData\Local\Roblox\Plugins\RojoManagedPlugin.rbxm`
- uv 0.14.0: `C:\Users\PIG_W\AppData\Local\Programs\uv\uv.exe`
- Blender 5.3.1 (portable): `C:\Users\PIG_W\AppData\Local\Programs\Blender\blender-5.3.1-windows-x64\blender.exe`
- Blender MCP server source (v1.0.3): `C:\Users\PIG_W\AppData\Local\Programs\blender_mcp`
- Roblox Studio MCP wrapper: `C:\Users\PIG_W\AppData\Local\Programs\BoomSquadTools\roblox-studio-mcp.cmd`

## Limits

- MCP tools can read and change anything the connected Blender session or Studio can open. Only connect clients you trust.
- Local MCP commands run on this PC with your user permissions, outside the DSH sandbox.
- Blender tool calls need Blender running with the MCP add-on listening; Studio tool calls need Studio running with its MCP server enabled.
- The bundle pins absolute paths for this user profile. If the tools move, update `cordis.patch.yml` and recompose the bundle.
