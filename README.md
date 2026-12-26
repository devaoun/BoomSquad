# Boom Squad: มิตรภาพจบตรงนี้

โปรเจกต์เกม Roblox แนว **Turn-based Artillery** (ผลัดกันยิงทำลายพื้นดิน ได้แรงบันดาลใจจากเกม Worms แต่สร้างธีม ตัวละคร อาวุธ และทรัพย์สินทั้งหมดขึ้นเอง)

## เอกสารหลัก

- [`GAME_PLAN.md`](./GAME_PLAN.md) — แผนการทำเกมฉบับเต็ม (Concept, MVP Scope, Architecture, Monetization, Roadmap จาก 0 → Launch)

## โครงสร้างโฟลเดอร์

```text
RobloxBoomSquad/
├── GAME_PLAN.md                 # แผนการพัฒนาและทำเงินทั้งหมด
├── README.md                    # ภาพรวมโปรเจกต์และวิธีใช้งาน Git
├── .gitignore                   # รายการไฟล์ที่ไม่ต้องอัปขึ้น Git
├── assets/                      # ภาพปก, ไอคอน, สเก็ตช์, เสียงที่ทำเอง
├── docs/                        # เอกสารเสริม (เช่น ราคาของ, รายละเอียดอาวุธ, บันทึกเทสต์)
├── places/                      # ไฟล์ Roblox Place (.rbxl / .rbxlx)
└── src/                         # สคริปต์ Luau (พร้อมต่อกับ Rojo ในอนาคต)
    ├── ReplicatedStorage/       # Module/Config ที่ใช้ร่วมกันระหว่าง Server และ Client
    ├── ServerScriptService/     # ระบบหลักฝั่ง Server (กันโปรโกง)
    ├── StarterGui/              # UI (ร้านค้า, HUD เทิร์น, ปุ่มมือถือ)
    └── StarterPlayerScripts/    # สคริปต์ฝั่ง Client (กล้อง, เล็ง, เอฟเฟกต์)
```

## วิธีเชื่อมต่อและอัปขึ้น GitHub / Git

1. สร้าง Repository ใหม่บน GitHub (เช่น `roblox-boom-squad`)
2. เปิด Terminal ในโฟลเดอร์นี้ แล้วรันคำสั่ง:

```bash
git add .
git commit -m "chore: init project structure and game plan"
git branch -M main
git remote add origin <URL-ของ-repo-คุณ>
git push -u origin main
```

> **หมายเหตุ:** ตอนบันทึกไฟล์ `.rbxl` ขนาดใหญ่ในอนาคต สามารถพิจารณาใช้ Git LFS หรือเก็บเฉพาะสคริปต์ Luau ใน `src/` เป็นหลัก
