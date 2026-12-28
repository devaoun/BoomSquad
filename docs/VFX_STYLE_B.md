# VFX Style B — Cinematic Stylized (ทุกอาวุธ)

ระบบ VFX ใหม่ถูกแยกเป็นโมดูลกลาง [`src/StarterPlayerScripts/CinematicVFX.luau`](../src/StarterPlayerScripts/CinematicVFX.luau) และเรียกใช้ร่วมกันทุกอาวุธ โดยไม่ใช้ custom shader/texture ภายนอก — ใช้เฉพาะ `ParticleEmitter`, `PointLight`, Part Neon, TweenService และกล้องสั่น/ซูมที่มีอยู่แล้ว

## สิ่งที่เพิ่ม

- **ระเบิดทุกชนิด:** ควันหนาหลายชั้น, fireball 2 ชั้น, ประกายไฟ/เถ้า, แสงวาบ, ฝุ่นกระจายตัวที่ฐาน explode และโทนสีตาม Explosion Skin ที่ผู้เล่นสวม
- **อาวุธยิง/ขว้าง:** rocket exhaust มีประกายไฟเพิ่ม, กระสุนทุกชนิดมี smoke/ember trail ตามสีอาวุธ, backblast มี muzzle flash + ควัน
- **อาวุธประชิด/สกิล:** swing trail, impact burst, shockwave ring, ฝุ่น/ประกาย และแสงวาบสำหรับ Bat / RocketFist / Shovel / HammerSlam / WindFan
- **สายลม:** particle gust + light flash + ribbon ring สำหรับ WindFan และลมของเกม
- **UFO:** trail สีฟ้า/ชมพู, launch flare, light ใต้จานบิน — เมื่อบินไปถึงจุดหมาย UFO จะ **ลอยค้างกลางอากาศ** เหนือจุดปล่อยประมาณ 15 studs แล้วเปิดช่องปล่อย **แก๊งเอเลี่ยน 3 ตัว** (โมเดล procedural ฝั่ง server) ร่วงลงตามแนวดิ่ง แต่ละตัวจะมองหาเป้าหมายที่มีชีวิตอยู่ **ใกล้จุดที่ตัวเองร่อนลงไม่เกิน 9 studs** (ยกเว้นผู้ยิง) วิ่งเข้าต่อยครั้งเดียว 10 ดาเมจ + แรงกระเด็น 40 แล้วหายไป ถ้าไม่มีเป้าใกล้ ๆ จะหายไปเอง — ไม่มีการระเบิดเป็นวงกว้างหรือวิ่งข้ามแมพอีก
- **โมโลตอฟ:** ขวดแก้วไม่มี countdown/ไม่เด้งแล้ว — กระทบพื้นหรือสิ่งกีดขวางครั้งแรกจะแตกทันทีและสร้างกองเพลิงลาม (ดาเมจเผาไหม้เดิม)
- **อัลติทั้ง 5:** ใช้ชุดเอฟเฟกต์เฉพาะของ `UltimateCinematics` เท่านั้น ไม่ซ้อน `ultPulse` ทั่วไปอีก — MeteorRain ใช้แนวเมฆขี้เถ้าที่สร้างจาก `Env_Cloud` (ไม่ใช้ `Prop_StormCloud`/`Ult_SkyRift` แล้ว), FireRain/IceStorm ใช้เมฆชุดเดียวกันเป็นแนวต่อเนื่อง, AirDrop ใช้เครื่องบินทิ้งระเบิดพร้อม flare จุดทิ้ง, ThunderBolt ใช้ lightning bolt เฉพาะตัว
- **IceStorm:** เอา `Ult_BlizzardVortex` เกลียวขาวสว่างที่บังทุกอย่างออกแล้ว — เหลือแนวเมฆน้ำแข็ง + เกล็ดหิมะบาง ๆ + ลูกเห็บ `Proj_Icicle` + **ice impact burst สีฟ้า** (บังคับสไตล์จาก server ไม่ใช้ explosion skin สีส้มของผู้ยิง) ไม่มีไฟ/เศษดินสีส้มในอัลติตัวนี้; ถ้า IceStorm ไปจุดชนวนทุ่นระเบิด ลูกโซ่ที่ตามมาจะใช้ธีมน้ำแข็งและติดแช่แข็งด้วย แทนที่จะกลายเป็นลูกไฟสีส้ม
- **ของใช้ F6:** grapple spark, jet exhaust puffs, warp particles, heal particles, skip-turn spark

## สถานะแช่แข็ง (IceStorm)

- ผู้ที่รอดชีวิตและโดนดาเมจจาก IceStorm จะได้ attribute `IsFrozen = true` และ `FrozenSkipTurns` (ค่าเริ่มต้น 1)
- ถ้ารับดาเมจใด ๆ หลังจากนั้น `HealthChanged` ฝั่ง server จะปลด `IsFrozen` ทันที (รวมถึงโดนไฟเผา/ระเบิด/ต่อย) — ถ้าเป็นลูกเห็บ IceStorm ลูกใหม่ จะโดนดาเมจแล้วติดแช่แข็งใหม่ตามกฎ
- ฝั่ง client แสดง **เปลือกน้ำแข็ง** รอบตัว, ป้ายเหนือหัว `❄ แช่แข็ง · ข้ามตา 1 เทิร์น`, และแถบสถานะเหนือปุ่มอาวุธ (แสดงแทนสถานะไฟเมื่อแช่แข็งพร้อมกัน)
- **TODO (เมื่อมีระบบเทิร์น):** ตอนเริ่มเทิร์นของผู้เล่น/บอทแต่ละคน ให้เรียก `WeaponService.consumeFrozenTurn(target)` — ถ้าได้ `true` ให้ข้ามแอ็กชันแล้วไปเทิร์นถัดไป ฟังก์ชันนี้จะลด/ล้าง `FrozenSkipTurns` ให้เอง
- ตอนนี้ยังไม่มีระบบเทิร์น จึง **ยังไม่ล็อกการเดินหรือการยิง** ระหว่างแช่แข็ง — เป็นการจงใจไม่ให้ free-roam พังก่อนมีเทิร์น

## การเล็งอัลติและความสว่างของสกิน

- เพิ่ม `src/ReplicatedStorage/UltimateTargeting.luau` เป็นสูตรกลางระหว่าง `WeaponService` และ `AimReticle` — แต่ละลูกถูกกำหนดจุดตกเป็นช่องคงที่รอบจุดเล็ง แล้วคำนวณจุดปล่อย/ความเร็วตั้งต้นย้อนกลับเพื่อชดเชยลมและแรงตก
- AirDrop / FireRain / MeteorRain / IceStorm ใช้การชนเฉพาะภูมิประเทศ `BoomIsland` (รวมเกาะลอย) และระเบิดเมื่อกระทบพื้นครั้งแรก จึงไม่ไปสะดุดต้นไม้หรือตัวละครระหว่างทางจนเยื้องจากเรติน่า; MeteorRain ใช้มุมเอียงเล็กน้อย 4 studs แทนวิถีเฉียง 26 studs เดิม
- เรติน่าสกายอัลติแสดง marker/ticks ที่จุดตกลูกจริงของทุกกระสุนแล้ว (ไม่แสดงแถบความกว้างหลอก ๆ ที่จุดเกิด); ThunderBolt ใช้รัศมีดาเมจจริง 15 studs และยิงตรงจุดที่ raycast ตรวจพบ
- ลด Bloom ในห้องต่อสู้จาก Intensity 0.42 / Threshold 1.35 → **0.28 / 1.55**, lobby → 0.18 / 1.58; สกินแบบ Neon ใช้ `SmoothPlastic` กับชิ้นส่วน accent ขนาดใหญ่แทน `Neon` ทั้งชิ้น และลด `SkinThemeGlow` จาก 3.2/range 20 → **0.9/range 11** พร้อมลด particle rate/emission ของ aura

## โมเดลที่เพิ่ม (อัปโหลดเข้า Roblox แล้ว — กลุ่ม Boom Squad Studio)

| โมเดล | ไฟล์ | ใช้แทน | Roblox asset (กลุ่ม 652250053) |
|---|---|---|---|
| โมโลตอฟ | `assets/models/default/Molotov.blend/.glb/.fbx` | `RubberBomb` | `BS_Default_Molotov` — `95394589813646` |
| จานบิน UFO | `assets/models/default/UFO.blend/.glb/.fbx` | `PartyBalloon` (บินไปปล่อยแก๊งเอเลี่ยน 3 ตัว ต่อยเป้าหมายใกล้สุด) | `BS_Default_UFO` — `71159100769800` |

ทั้งสองเป็น **Model asset ของกลุ่ม Boom Squad Studio (`groupId = 652250053`)** ซึ่งผ่าน moderation และ `state = Active` แล้ว — dev ทุกคนในกลุ่มเห็น/ใช้ได้ผ่าน Creator Hub → Creations → Group Creations (Models) หรือ Toolbox → Creations → Group Packages ไม่ใช่ asset ของบัญชีส่วนตัว

ผูก ID เข้า `WeaponMeshData.ASSET_IDS` แล้ว (`RubberBomb = 95394589813646`, `PartyBalloon = 71159100769800`) — `WeaponMeshPreloader` จะโหลดเป็น `ReplicatedStorage.WeaponMeshes.RubberBomb` / `.PartyBalloon` พร้อมสร้าง `MeshPivot` ให้เอง และ `WeaponModels` จะสลับไปใช้ mesh จริงอัตโนมัติ ถ้าโหลดไม่สำเร็จ (เช่น asset ถูกลบ/ย้าย) เกมยังมี procedural fallback เดิมรองรับ

**สำหรับ dev ที่รับช่วงต่อ:** รัน `git pull` เพื่อรับ ID ใน `WeaponMeshData.luau` แล้วเปิด Play — ต้องเห็น log `[WeaponMeshPreloader] Ready: 62 / 62` (เพิ่มจาก 60 เป็น 62 จากสองโมเดลนี้) ถ้าต้องการดู asset โดยตรงให้เข้า Creator Hub → Creations → Group Creations ในนามกลุ่ม Boom Squad Studio (ไม่ใช่ inventory ส่วนตัว)

## หมายเหตุ

- ตรวจแล้ว: `rojo build` ผ่าน, โมดูลใหม่โหลดและเรียกใช้ได้ใน Studio MCP, fallback ของ UFO/โมโลตอฟสร้างได้, โค้ดทุกไฟล์ที่แก้ compile ผ่าน `loadstring`
- ยังไม่ได้ทดสอบเล่นจริงแบบไล่ยิงทุกอาวุธครบ 30 ชิ้น — ควรกด **Stop → Play** ใน Studio แล้วลองยิงอาวุธแต่ละกลุ่มอีกครั้ง
- ภาพแนวทางที่เลือก: [docs/vfx-concepts](vfx-concepts/README.md) แบบ B
