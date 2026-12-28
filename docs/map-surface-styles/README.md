# Surface Detail / Material Styles — แมพโครงเดียวกัน 4 แบบ

> **เลือกใช้แล้ว: Style 4 — Mossy PBR**
> Practice Map ถูกปรับเป็นตัวอย่างอ้างอิงของ Style 4 แล้ว — ดูแผน/สเปกสำหรับทีม AI ทั้งหมดที่ [`../MOSSY_PBR_STYLE_PLAN.md`](../MOSSY_PBR_STYLE_PLAN.md), โมดูลกลาง [`MossySurfaceStyle.luau`](../../src/ReplicatedStorage/MossySurfaceStyle.luau) และภาพหน้าจอจริง [`practice_map_mossy_pbr_clean.jpg`](practice_map_mossy_pbr_clean.jpg) / [`practice_map_mossy_pbr_crater.jpg`](practice_map_mossy_pbr_crater.jpg)
>
> *หมายเหตุ:* ภาพ `surface_mossy.png` เป็น **คอนเซปต์เชิงภาพ** (PBR เต็มรูปแบบ) ส่วนใน Roblox จริง terrain เป็น CSG จึงใช้ tiled Color `Texture` + built-in material (`LeafyGrass`/`Ground`/`Slate`) และเก็บ Normal/Roughness ไว้ใช้กับ MeshPart ในอนาคต — รายละเอียดอยู่ในแผน

ชุดนี้ตอบคำถามเรื่อง **หน้าตาพื้นผิวและรายละเอียดของแมพ** ไม่ใช่การเปลี่ยน layout หรือเปลี่ยน theme/content ของโลก

ทุกภาพใช้ **โครงพื้นดิน จุดเกิด เนิน จุดวางต้นไม้/ดอกไม้/หิน/หนอน และกล้องเดียวกันทั้งหมด** ต่างกันเฉพาะวัสดุ พื้นผิว รายละเอียด และแสง

## ทั้ง 4 แบบทำใน Roblox ได้อย่างไร

| แบบ | หน้าตา | วิธีทำใน Roblox | ต้นทุน/หมายเหตุ |
|---|---|---|---|
| 1. Soft Clay — ดินปั้นนุ่ม | ด้าน นุ่ม ขอบมน มี texture คล้ายดินปั้น | `SmoothPlastic` + `SurfaceAppearance` (ColorMap/NormalMap/RoughnessMap แบบด้าน) หรือใช้สี/material พื้นฐานก่อน | เบาและเข้ากับของเดิมที่สุด; ถ้าไม่ทำ texture ก็ยังได้ฟีลใกล้เคียงด้วยสีด้าน + แสงนุ่ม |
| 2. Painterly — สีวาดมือ | สีแต้มเป็นฝีแปรง มีความเปื้อนของสี | `SurfaceAppearance` ที่ bake สีแบบฝีแปรงลง ColorMap + NormalMap เบา ๆ | ต้องมี texture เพ้นต์; ไม่ใช้ shader/outline พิเศษ |
| 3. Vinyl Toy — พลาสติกเงา | มันวาว สีสด มีไฮไลต์ชัดเหมือนของเล่น | `SurfaceAppearance` roughness ต่ำ + `Glass`/`SmoothPlastic` กับหินและน้ำค้าง; คุมแสงด้วย `PointLight`/`SpotLight` | ไม่ต้องใช้ custom shader; ระวังอย่าให้ค่าสะท้อนแรงเกิน |
| 4. Mossy PBR — มอสสมจริง | ดิน หิน หญ้า มี texture ละเอียดและ bump ชัด | terrain CSG: `Texture` ColorMap (tiled) + built-in `LeafyGrass/Ground/Slate` + เศษมอสชิ้นเล็ก; MeshPart ที่มี UV: `SurfaceAppearance` PBR เต็มชุด | รายละเอียดเยอะที่สุด ใช้ texture หลายชุดและหนักกว่าแบบอื่น (implementation จริงดูในแผน) |

> ทุกแบบไม่ต้องใช้ Freestyle outline, custom shader หรือ post-process ที่ Roblox ไม่รองรับ — ใช้ `BasePart`/`MeshPart`, `SurfaceAppearance`, `Material`, `Lighting` และ `ParticleEmitter` มาตรฐานเท่านั้น

## ไฟล์ภาพ

- [Soft Clay](surface_clay.png)
- [Painterly](surface_painterly.png)
- [Vinyl Toy](surface_vinyl.png)
- [Mossy PBR](surface_mossy.png)
- [ตารางเทียบ 4 แบบ](surface_styles_board.jpg)
