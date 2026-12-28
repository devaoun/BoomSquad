# Boom Squad VFX — 4 แนวทางภาพ (mockup สำหรับเลือกสไตล์)

ภาพทั้ง 4 เป็น **ภาพบอร์ดแนวทาง (2D mockup)** ไม่ใช่ภาพจากในเกม Roblox โดยวางเลย์เอาต์เดียวกันเพื่อเทียบสไตล์: ระเบิดกลางจอ + สายลม + จานบิน UFO

| แบบ | ไฟล์ | แนวภาพ | เทคนิคที่ใช้ทำใน Roblox ได้ |
|---|---|---|---|
| A | [concept_A_toon_pop.png](concept_A_toon_pop.png) | Toon Pop — การ์ตูนสดใส ขอบหนา สีจัด | Part/Mesh แบบแฟลตสี, Particle sprite การ์ตูน, Beam วงแหวน, ScreenGui flash, camera punch |
| B | [concept_B_cinematic_stylized.png](concept_B_cinematic_stylized.png) | Cinematic Stylized — ซีนีม่ามีมิติ แสงเรือง ควันนุ่มลึก (แนะนำ) | ParticleEmitter flipbook (ควัน/ไฟ), แสงเพิ่มสีแบบ additive ผ่าน Part Neon/Beam, PointLight, depth smoke layers, screen shake, lens-style light streak |
| C | [concept_C_anime_energy.png](concept_C_anime_energy.png) | Anime Energy — อนิเมะ พลังงานคม เส้นความเร็ว | Mesh/Part ทรงดาวหลายชั้น, Beam lightning, Trail/Speed-line particles, ScreenGui impact flash, สี Neon สูง |
| D | [concept_D_tactical_realism.png](concept_D_tactical_realism.png) | Tactical Realism — สมจริงโทนทหาร ควันหนา ฝุ่น/เถ้า | ParticleEmitter ควัน/เถ้า/ประกายแบบ flipbook, Mesh debris, PointLight, fog-like layers, ข้อจำกัดคือ Roblox ไม่มี shader distortion/heat haze จริง |

## ข้อจำกัดที่ต้องเข้าใจ

- Roblox ไม่รองรับ custom post-process shader หรือ heat-haze distortion แบบเอนจินใหญ่ สิ่งที่ทำได้คือ layered Particles, Beams, Trails, MeshParts, PointLights, ScreenGui flash/vignette และกล้องสั่น/ซูม
- ภาพแนว D จะเป็น "สมจริงแบบCinematic" ในกรอบโลก low-poly ของเกม ไม่ใช่ Photorealistic
- ทุกเอฟเฟกต์จะต้องคุมจำนวน particle/instance ให้เล่นลื่นบนมือถือ และรองรับ `GuiService.ReducedMotionEnabled`

## แหล่งสร้างภาพ

สคริปต์ที่ใช้สร้างบอร์ดทั้งหมดอยู่ที่ [`tools/vfx-concepts/generate_concepts.py`](../../tools/vfx-concepts/generate_concepts.py)
