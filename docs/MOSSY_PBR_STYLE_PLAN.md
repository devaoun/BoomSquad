# แผนอ้างอิง Style 4 — Mossy PBR (Surface Detail Contract)

> **สถานะ:** เลือกใช้แล้ว — Style 4 **Mossy PBR** เป็นสไตล์พื้นผิว/รายละเอียดแมพมาตรฐานของ Boom Squad
> **ตัวอย่างอ้างอิง (reference implementation):** Practice Map (`src/ServerScriptService/TerrainService.luau` + `src/ReplicatedStorage/MossySurfaceStyle.luau`)
> **ขอบเขต:** หน้าตาพื้นผิว วัสดุ รายละเอียดตกแต่ง และแสงของแมพเท่านั้น — **ไม่กำหนด layout ภูมิประเทศ, theme เนื้อหา, จำนวน/ตำแหน่งฐานผู้เล่น หรือรูปแบบเกมเพลย์**

---

## 1. การตัดสินใจและหลักการ visuals

เลือก **Style 4 — Mossy PBR** จากบอร์ด [`docs/map-surface-styles/README.md`](map-surface-styles/README.md) (ภาพเทียบอยู่ที่ [`surface_styles_board.jpg`](map-surface-styles/surface_styles_board.jpg) และภาพเดี่ยว [`surface_mossy.png`](map-surface-styles/surface_mossy.png))

ภาพจำที่ทุกทีมต้องทำเหมือนกัน:

- **Turf (หญ้า/มอสด้านบน):** เขียวอมเหลืองแบบมอสธรรมชาติ มี texture ละเอียด ไม่ใช่เขียวสะท้อนแสงแบน ๆ
- **Soil (หน้าดินที่ถูกตัด):** น้ำตาลอุ่นอมเทา มี pattern เป็นเม็ด/จุดละเอียด อ่านออกว่าเป็นดิน ไม่ใช่กำแพงสีน้ำตาลเรียบ
- **Rock (หิน/เกาะลอย):** เทาอมเขียวหม่น ๆ
- **Moss accent:** ป้ายมอส/lichen เล็ก ๆ สีเขียวอ่อนวางตามขอบ turf, หน้าดินที่ตัด และบนหิน — เป็นรายละเอียดเสริม ไม่ใช่ของเล่นเรืองแสง
- **Props:** สีหม่นลง (muted) ใช้ `LeafyGrass`, `Wood`, `Rock`, `Grass`, `SmoothPlastic` — **ห้ามใช้ `Neon` กับ environment props**
- **Lighting:** แสงกลางวันนุ่ม ๆ ฟ้าอมเขียวเทา (muted), contrast/saturation ต่ำกว่าของเดิม, Bloom อ่อน
- **ห้าม:** custom shader, Freestyle outline, post-process นอกเหนือจาก `Lighting` effects ของ Roblox, การ copy asset จากเกมอื่น

---

## 2. ข้อจำกัด Roblox ที่ต้องรู้ก่อนทำ (สำคัญมาก)

| ข้อเท็จจริง | ผลต่อการออกแบบ |
|---|---|
| `SurfaceAppearance` **ใส่ได้เฉพาะ `MeshPart`** — ถ้า parent เข้ากับ `UnionOperation`/`Part` จะ error ทันที | terrain ที่เป็น CSG **ห้ามใช้ `SurfaceAppearance`** |
| `Texture` ใส่เป็น child ของ `BasePart` ได้ รวมทั้ง `UnionOperation` และเลือก `Face` ได้ + ตั้ง `StudsPerTileU/V` ได้ | ใช้ `Texture` (ColorMap ที่อัปโหลด) แปะหน้า terrain ที่ต้องการ |
| `Material` built-in (`LeafyGrass`, `Ground`, `Slate`, `Rock`, ฯลฯ) ให้ normal/detail/roughness ในตัว | ใช้คู่กับ `Texture` เพื่อให้ได้ฟีล PBR โดยไม่ต้องมี mesh UV |
| `SurfaceAppearance` บน `MeshPart` เดิมของโปรเจกต์ (`Env_Boulder`, `Env_PineTree` ฯลฯ) ทำให้เป็น **สีขาว** เพราะ UV ไม่ได้ทำมา | **ห้ามใส่ `SurfaceAppearance` กับ asset เดิม** — ใช้ built-in material + สีตาม §6.1 |
| CSG ที่ถูกเจาะจะถูกสร้าง instance ใหม่ | ต้อง copy attribute + เรียก `applyTerrainPart` กับผลลัพธ์ทุกชิ้น (ทำไว้แล้วใน `TerrainService.carveCraterUnlocked`) |
| Texture ต้องมี asset ID จากอัปโหลด (ไม่ใช่ path ในโปรเจกต์) | asset IDs เก็บใน `MossySurfaceStyle.Assets` เท่านั้น |

> สรุปสถาปัตยกรรม: **terrain CSG = tiled Color Texture + built-in material**; **MeshPart ที่มี UV เหมาะสมในอนาคต = `SurfaceAppearance` PBR เต็มชุด** (module รองรับทั้งสองทางอัตโนมัติผ่าน `applyTerrainPart`)

---

## 3. Canonical asset manifest

ไฟล์ต้นฉบับ 1024×1024 (tileable) อยู่ใน [`assets/map_textures/`](../assets/map_textures) สร้างด้วย [`tools/map_textures/generate_mossy_pbr.py`](../tools/map_textures/generate_mossy_pbr.py) — preview รวมอยู่ที่ [`mossy_pbr_texture_sheet.jpg`](../assets/map_textures/mossy_pbr_texture_sheet.jpg)

| Surface | Color (ใช้จริงบนแมพ) | Normal (อนาคต MeshPart) | Roughness (อนาคต MeshPart) |
|---|---|---|---|
| **Turf** | `rbxassetid://70621621018896` | `rbxassetid://72493688070735` | `rbxassetid://102756271604726` |
| **Soil** | `rbxassetid://71045109579435` | `rbxassetid://90417142189473` | `rbxassetid://89136607574172` |
| **Rock** | `rbxassetid://93435364952620` | `rbxassetid://127001480773026` | `rbxassetid://103400559761160` |

**กติกา asset:**

- ห้าม hardcode asset ID ซ้ำในไฟล์อื่น — `require` จาก `MossySurfaceStyle.Assets` เท่านั้น
- ห้ามอัปโหลด/สร้าง texture ชุดใหม่เองถ้าไม่ได้รับอนุมัติเป็น Style 4 v2
- Normal/Roughness ถูกอัปโหลดและผูกไว้ใน module แล้ว แต่ **ยังไม่ถูกใช้บน terrain CSG** (ใช้ได้เฉพาะ MeshPart path)
- หลีกเลี่ยง texture เพิ่มความละเอียดเกิน 1024 บนมือถือ

---

## 4. Shared module contract — `ReplicatedStorage.Shared.MossySurfaceStyle`

ไฟล์: [`src/ReplicatedStorage/MossySurfaceStyle.luau`](../src/ReplicatedStorage/MossySurfaceStyle.luau) (Rojo build แล้วอยู่ที่ `ReplicatedStorage.Shared.MossySurfaceStyle`)

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MossySurfaceStyle = require(ReplicatedStorage.Shared.MossySurfaceStyle)
```

### 4.1 ตาราง API

| API | ใช้เมื่อไร | ผลลัพธ์ |
|---|---|---|
| `MossySurfaceStyle.Attribute` | อ่าน/เขียน attribute `MossySurface` | `"MossySurface"` |
| `MossySurfaceStyle.Surfaces[kind]` | ดู recipe มาตรฐานของ `"Turf" \| "Soil" \| "Rock"` | `{ Material, PartColor, TileU, TileV, Faces, FallbackColor }` |
| `MossySurfaceStyle.Assets[kind]` | อ่าน asset IDs (Color/Normal/Roughness) | `{ Color, Normal, Roughness }` |
| `MossySurfaceStyle.Palette` | สี palette กลางของ props/details | Color3 ตามชื่อในตาราง |
| `MossySurfaceStyle.Lighting` | preset lighting สำหรับ match (source of truth เดียว) | ค่าตาม §7 |
| `applyTerrainPart(part, kind)` | กับ terrain 1 ชิ้น — **เรียกหลังสร้าง/หลัง carve ทุกครั้ง** | `boolean` (part ถูก style หรือไม่) |
| `applyTerrainFolder(folder)` | กับ folder terrain ทั้งหมด (เช่น `BoomIsland`) หลัง clone template | จำนวน part ที่ถูก style |
| `styleModel(model, kind)` | กับ env prop ที่ clone จาก `WeaponMeshData.cloneAsset` (`"tree" \| "boulder" \| "flowers" \| "sign" \| "cloud"`) | ไม่คืนค่า (แก้สี/วัสดุ descendant ตาม suffix `_Primary`, `_Secondary`, `_Accent`, `_Wood`, `_Metal`) |

### 4.2 ตัวอย่างการใช้

```lua
-- สร้าง terrain part ใหม่ (CSG)
local rockPart = unionChunk(rockParts, "IslandRock_1", rockCol, Enum.Material.Sandstone, targetFolder)
if rockPart then
    rockPart:SetAttribute(MossySurfaceStyle.Attribute, "Soil")
end
-- ... สร้างทุกชิ้นจนครบ แล้ว:
MossySurfaceStyle.applyTerrainFolder(targetFolder) -- set Material/Color + tiled Texture + attribute

-- หลัง carve: ทำกับทุก part ที่ SubtractAsync คืนกลับมา
np:SetAttribute(MossySurfaceStyle.Attribute, surfaceKind) -- surfaceKind = attr เดิมของ part ที่ถูกตัด
MossySurfaceStyle.applyTerrainPart(np, surfaceKind)

-- Prop MeshPart
local mesh = WeaponMeshData.cloneAsset("Env_Boulder", nil, 1.48 * scale, true, false)
if mesh then
    mesh.Name = "Boulder"
    MossySurfaceStyle.styleModel(mesh, "boulder")
end
```

### 4.3 กติกาการใช้ attribute `MossySurface`

- ค่าที่อนุญาต: `"Turf"`, `"Soil"`, `"Rock"` (ตรงตัวพิมพ์)
- ต้อง **set attribute ก่อน** `applyTerrainFolder` และก่อน `carveCrater` ทุกครั้ง
- `applyTerrainFolder` มี fallback เดาจากชื่อ (`Grass` → Turf, `Islet` → Rock, อื่น ๆ → Soil) แต่ **ห้ามพึ่ง fallback ในโค้ดใหม่** — set attribute ตรง ๆ เสมอ
- `carveCraterUnlocked` copy attribute จาก part เดิมไปยัง `SubtractAsync` result ทุกชิ้น แล้วเรียก `applyTerrainPart` ซ้ำ (ห้ามลบ logic นี้)
- ถ้าเพิ่ม terrain source ใหม่: set attribute ที่จุดสร้าง + เรียก `applyTerrainFolder` หลังสร้างครบ + ตรวจว่า saved template ถูก clone **หลัง** style

### 4.4 Recipe ที่ module ใช้จริง (ห้ามแก้เองในไฟล์อื่น)

| kind | Material (built-in) | PartColor (RGB) | Faces ที่แปะ `Texture` | StudsPerTileU / V |
|---|---|---|---|---|
| Turf | `Enum.Material.LeafyGrass` | `222, 238, 214` | `Back`, `Top` | `8` / `4` |
| Soil | `Enum.Material.Ground` | `236, 226, 212` | `Back` | `8` / `6` |
| Rock | `Enum.Material.Slate` | `224, 232, 226` | `Back`, `Top` | `6` / `6` |

> ชื่อ `Texture` ที่ module สร้าง: `Mossy<Kind>Texture<n>` และ `SurfaceAppearance`: `MossySurfacePBR` — `removeMossyChildren` จะลบเฉพาะของตัวเองก่อน apply ใหม่ จึง apply ซ้ำได้โดยไม่เกิด texture ซ้อน

---

## 5. Terrain lifecycle ใน Practice Map (จุดที่ต้องทำตาม)

ไฟล์ [`src/ServerScriptService/TerrainService.luau`](../src/ServerScriptService/TerrainService.luau):

1. **สร้าง:** `buildIslandGeometry()` สร้าง `IslandRock_*` (Soil), `IslandGrass_*` (Turf), `Islet*_Rock` (Rock), `Islet*_Grass` (Turf) พร้อม attribute → เจาะอุโมงค์ 4 หลุมแรก → `MossySurfaceStyle.applyTerrainFolder(targetFolder)` → **จึง clone เป็น `SavedBoomIslandTemplate`**
2. **Props/รายละเอียด:** `buildProps()` (tree/boulder/flowers/sign ผ่าน `styleModel`) → `buildMossDetails()`
3. **Carve:** `carveCraterUnlocked` (line ~916) — `SubtractAsync` ทุกชิ้นได้ attribute เดิม + เรียก `applyTerrainPart`; จากนั้น `blastProps` ลบ props และ `MossPatch` ในรัศมี
4. **Reset:** `resetIsland()` (line ~746) — รอ `carvingInProgress` จบ → `ClearAllChildren` ของ `BoomIsland` → clone template → `applyTerrainFolder` → `buildProps` → `buildMossDetails`
5. **Fallback path:** ถ้าไม่มี saved template → `buildIsland()` (มี `applyTerrainFolder` + `buildMossDetails` อยู่แล้ว)

**ข้อห้าม:** reset template ต้องเป็นเวอร์ชันที่ style แล้วเท่านั้น; ถ้าแก้ recipe ใน module ต้องตรวจว่า template ที่ clone ใหม่ใช้ค่าใหม่ (build ใหม่/รีสตาร์ต Play)

---

## 6. Props และรายละเอียดมอส

### 6.1 `styleModel` rules (Model จาก `cloneAsset`)

| kind | Suffix ที่คาดหวัง | วัสดุ/สีหลัก |
|---|---|---|
| `tree` | `Primary`, `Secondary`, `Wood`, `Accent` | `LeafyGrass` (สีเขียวอ่อน `212,230,200` / `196,221,185`), `Wood` (น้ำตาลอ่อน) |
| `boulder` | `Primary`, `Secondary`, `Accent` | `Rock` (เทาอมเขียว), `Accent` → `Grass` |
| `flowers` | `Primary`, `Secondary`, `Accent`, `Wood` | `SmoothPlastic` สี muted: `FlowerRose`, `FlowerCream`, `FlowerAmber`; ก้าน `Grass` |
| `sign` | `Primary`, `Wood`, `Accent`, `Metal` | `Wood` ไม้หม่น + `SmoothPlastic` แดงอิฐหม่น (`SignAccent`) — **ไม่มี Neon** |
| `cloud` | `Primary`, `Secondary`, `Accent` | `SmoothPlastic` ขาวนุ่ม (`Cloud`, `CloudShade`) |

> ถ้าเพิ่ม prop ใหม่ที่ไม่ได้เป็น Model จาก `cloneAsset`: ใช้สีจาก `MossySurfaceStyle.Palette` และวัสดุ built-in ตามตารางนี้ (ห้ามสร้างสี/วัสดุใหม่เอง)

### 6.2 Moss detail (`buildMossDetails`, line ~638)

- `workspace.BoomMossDetails` (Folder) — **52 parts**: 18 มอสก้อนแบนตามขอบ turf ด้านหน้า + 34 อาณานิคมมอสบนหน้าดินที่ตัด
- **9 moss caps** parent อยู่กับ Boulder 3 ลูก (3 ต่อลูก) — ถูกลบไปพร้อมหินเมื่อถูกระเบิด
- รวม **61 moss parts** ต่อ arena
- ทุกชิ้น: `Anchored=true`, `CanCollide=false`, `CanQuery=false`, `CanTouch=false`, `CastShadow=false`, `Shape=Ball` — **ห้ามให้กระทบ collision/raycast/aim/bot**
- สี/วัสดุ: ใช้ `LeafyGrass` (top tints) / `Grass` (moss tints) ตาม `buildMossDetails` — ไม่ใช้ `Neon`
- Deterministic `Random.new(90417)` — ห้ามเปลี่ยน seed โดยไม่ตั้งใจ
- `blastProps(center, radius)` ลบ `MossPatch` ที่อยู่ภายใน `radius + 3.2` (2D X/Y) — ต้องคงไว้
- **ห้าม** เพิ่ม moss details แบบ Part ต่อชิ้นเกินงบ (§8) — ถ้าต้องการรายละเอียดมากกว่านี้ ให้ bake ลง texture แทน

---

## 7. Lighting preset (single source of truth)

`MossySurfaceStyle.Lighting` ถูกใช้ 2 ที่:

- **Server** `TerrainService.setupAtmosphereAndSky()` (line 44) — สร้าง `BoomAtmosphere`, `BoomColorGrade`, `BoomBloom`
- **Client** `LobbyClient.applyLightingMood(false)` (line ~2783) — เซ็ต `Lighting.*` + ค่า effects เป็น preset เดียวกันเมื่อเข้า match (lobby branch ไม่เปลี่ยน)

| ค่า | Value |
|---|---|
| ClockTime / GeographicLatitude | `14.0` / `22` |
| Brightness / ShadowSoftness | `2.45` / `0.33` |
| Ambient / OutdoorAmbient | `93,106,102` / `142,164,166` |
| ColorShiftTop / Bottom | `0,0,0` / `0,0,0` |
| Atmosphere Color / Decay | `205,221,226` / `142,180,197` |
| Atmosphere Density / Offset / Glare / Haze | `0.24` / `0.28` / `0.04` / `0.45` |
| ColorGrade Tint / Brightness / Contrast / Saturation | `255,250,242` / `0.015` / `0.09` / `0.11` |
| Bloom Intensity / Size / Threshold | `0.22` / `18` / `1.65` |

**กติกา:** แก้ lighting ของ match ต้องแก้ที่ `MossySurfaceStyle.Lighting` เท่านั้น และต้องตรวจทั้ง 2 จุดที่ใช้ (server + client) — lobby lighting ยังเป็นของ lobby ห้ามแก้ปนกัน

---

## 8. Budget / performance guardrails

| รายการ | งบของ Practice Map (measured) | กติกาทีมอื่น |
|---|---|---|
| Terrain parts (`BoomIsland`) | 26 (หลังเจาะอุโมงค์เริ่มต้น) | เท่าโครงเดิมของแต่ละแมพ ไม่เพิ่มเพราะสไตล์ |
| `Texture` children บน terrain | 42 (Turf 13×2, Soil 10×1, Rock 3×2) | ใช้เฉพาะ 3 ColorMap ต่อแมพ; ไม่แปะเกินกว่า Faces ที่กำหนด |
| `SurfaceAppearance` บน terrain CSG | **0** | 0 เช่นกัน — ห้ามฝืนใส่ |
| Moss details | 61 (52 ใน folder + 9 caps) | ≤ ~64 ต่อ arena; ถ้าเกินให้ bake texture |
| Prop models | 19 (PineTree 7, Flowers 7, DangerSign 2, Boulder 3) | ไม่เพิ่มเพราะสไตล์ |
| Texture source | 9 PNG 1024² (ใช้ runtime 3 ColorMap บน terrain; Normal/Roughness รอ MeshPart path) | ≤ 1024² บนมือถือ; ห้าม 2K ทุกชุด |
| Lights เพิ่มจากสไตล์ | 0 | ห้ามเพิ่ม PointLight/SpotLight ถ้าไม่จำเป็น |
| Post effects | `Atmosphere`, `ColorCorrectionEffect`, `BloomEffect` มาตรฐานเท่านั้น | ห้าม custom shader/Freestyle/จอฟิล์มแปลก ๆ |

> ยัง **ไม่ได้วัดด้วย MicroProfiler / SceneAnalysis บนอุปกรณ์จริง** — ตัวเลขข้างต้นเป็นจำนวน instance/asset ที่ตรวจจาก runtime. ทีมที่เพิ่มรายละเอียดต้องวัดบนมือถือกลางก่อน merge

---

## 9. Do / Don't checklist สำหรับ AI ทีมอื่น

**Do**

- [ ] ใช้ `MossySurfaceStyle` เป็นแหล่งเดียวของสี/วัสดุ/asset IDs/lighting
- [ ] terrain ทุกชิ้นมี attribute `MossySurface` (`Turf`/`Soil`/`Rock`) ก่อน style และก่อน carve
- [ ] เรียก `applyTerrainFolder` หลังสร้าง/หลัง clone template และ `applyTerrainPart` กับทุก carve result
- [ ] ใช้ `Texture` + built-in material กับ CSG terrain (ตาม recipe §4.4)
- [ ] ใช้ `styleModel` กับ env props และสี muted จาก `Palette`
- [ ] moss details เป็น visual-only (`CanCollide/CanQuery/CanTouch=false`, `CastShadow=false`) และถูกลบตอน blast/reset
- [ ] ใช้ `MossySurfaceStyle.Lighting` ทั้ง server และ client

**Don't**

- [ ] อย่าใส่ `SurfaceAppearance` บน `UnionOperation`/`Part`/terrain CSG (Roblox ไม่รองรับ)
- [ ] อย่าใส่ `SurfaceAppearance` บน `Env_Boulder`/`Env_PineTree`/MeshPart เดิมที่ UV ไม่ได้ทำ (จะขาว)
- [ ] อย่าใช้ `Neon` กับ environment props/details (สงวนไว้ให้ VFX/สกิน)
- [ ] อย่า hardcode สี/material/asset ID ซ้ำนอก module (ให้ extends ผ่าน `Palette`/`Surfaces` เท่านั้น)
- [ ] อย่าเพิ่ม custom shader, Freestyle outline, post-process นอกเหนือ Roblox `Lighting` effects
- [ ] อย่าเพิ่ม moss เป็น Part จำนวนมากหรือความละเอียด texture เกินงบโดยไม่ตรวจ performance
- [ ] อย่าแก้ layout/theme/content ของแมพเพื่อให้ได้สไตล์นี้ — สไตล์คือ "หน้าตาพื้นผิว" เท่านั้น

---

## 10. QA / acceptance checklist

สำหรับทุก PR ที่แตะพื้นผิว/รายละเอียดแมพ:

1. `rojo build default.project.json -o places\BoomSquad.rbxl` ผ่าน (exit 0)
2. โมดูลและไฟล์ที่แก้ compile ผ่าน (Studio `loadstring` หรือเทียบเท่า)
3. เข้า Practice Map แล้วตรวจ:
   - `workspace.BoomIsland` ครบ 26 parts, ทุก part มี attribute `MossySurface` ถูกต้อง
   - `Texture` รวม 42 (Turf 26, Soil 10, Rock 6), `SurfaceAppearance` บน BoomIsland = 0
   - `workspace.BoomMossDetails` = 52 + caps บน boulder 9 = 61, ทุกชิ้น `CanCollide=false`, `CanQuery=false`
   - ภาพรวมเป็นโทนมอสหม่น: turf เขียวแบบ LeafyGrass, soil มี texture ชัด, prop ไม่มี Neon
4. ยิงอาวุธที่ทำลายพื้น (เช่น FireRain ที่ x=24) → รูถูกขุดจริง, part ที่เหลือยังมี attribute + texture, moss/props ในรัศมีถูกลบ
5. Reset → กลับมา 26 island parts / 42 textures / 52 moss / 19 props / attribute 26
6. ตรวจ `Lighting` effects ตรง preset ใน lobby → match (server + client)

### ผลทดสอบล่าสุด (2026-12-28, Studio Play fresh build)

- FireRain ที่ x=24 (build สุดท้าย): raycast Y ที่ x=12 → ~17.94→12.60, x=24 → ~13.21→7.73, x=36 → ~12.44→6.94, x=60 → 37.83 (ไม่เปลี่ยน); ก่อน/หลัง `BoomIsland`=26/26, attribute 26/26, `Texture` 42/42; part ที่ถูก carve เป็น `Ground`/`LeafyGrass` พร้อม texture และสีตาม recipe
- moss: 52 → 40 (ลบ 12 ชิ้นในรัศมี), props: 19 → 16 (ลบ 3 ชิ้น)
- Reset: 26/42/52/19/attribute 26 กลับมาครบ, wind ต้อง `SetWind(0)` หลัง reset ถ้าต้องการภาพนิ่ง
- ภาพอ้างอิง: [`practice_map_mossy_pbr_clean.jpg`](map-surface-styles/practice_map_mossy_pbr_clean.jpg), [`practice_map_mossy_pbr_crater.jpg`](map-surface-styles/practice_map_mossy_pbr_crater.jpg)

---

## 11. Change governance

- การเปลี่ยน recipe (สี/วัสดุ/tiling/faces/attribute semantics/lighting/asset IDs) ต้องแก้ `MossySurfaceStyle` + bump `Version` + PR review
- ห้ามทีมอื่น fork ค่าไว้ในไฟล์แมพของตัวเอง — ถ้าต้องมี variation ให้เพิ่มเป็น palette/surface key ใน module กลาง
- โครง layout/theme ยังเป็นอิสระของแต่ละทีม แต่ **พื้นผิวและรายละเอียดต้องเป็นไปตามข้อตกลงนี้**

## 12. Reference files

- [`src/ReplicatedStorage/MossySurfaceStyle.luau`](../src/ReplicatedStorage/MossySurfaceStyle.luau) — shared contract (module เดียว)
- [`src/ServerScriptService/TerrainService.luau`](../src/ServerScriptService/TerrainService.luau) — terrain/props/moss details/reference implementation
- [`src/StarterPlayerScripts/LobbyClient.client.luau`](../src/StarterPlayerScripts/LobbyClient.client.luau) — match lighting sync
- [`tools/map_textures/generate_mossy_pbr.py`](../tools/map_textures/generate_mossy_pbr.py) — texture generator (re-run ได้)
- [`assets/map_textures/`](../assets/map_textures) — 9 source PNGs + texture sheet
- [`docs/map-surface-styles/README.md`](map-surface-styles/README.md) — บอร์ดเทียบ 4 สไตล์ (ที่มาของการเลือก)
