# คู่มือทำงานร่วมกันหลายเครื่อง (Boom Squad)

โปรเจกต์นี้ใช้ **GitHub + Rojo (`src/` เป็นตัวจริง)** เพื่อไม่ให้ไฟล์ `.rbxl` ชนกันเวลาทำหลายคนพร้อมกันครับ

## 1. ตั้งค่าเครื่องเพื่อน (ทำแค่ครั้งแรก)
> **ทางลัดแบบให้ AI ติดตั้งให้หมดจาก 0:** เปิดไฟล์ [`docs/FRIEND_SETUP_PROMPT.md`](./FRIEND_SETUP_PROMPT.md) ก๊อป Prompt ข้างในไปวางให้ **Gemini Helium (High)** จัดการทั้งหมดอัตโนมัติได้เลย!

1. เจ้าของ Repo เพิ่มชื่อ GitHub เพื่อนที่ **Settings → Collaborators → Add people** (`imsoyombri1702` เชิญแล้ว!)
2. เพื่อนติดตั้ง:
   - **Git**
   - **Roblox Studio**
   - **Rojo CLI**: รันใน PowerShell `winget install --id Rojo.Rojo`
   - **ปลั๊กอิน Rojo ใน Roblox Studio**: ค้นหา `Rojo` ใน Toolbox → Plugins (หรือโหลด `Rojo.rbxm` จาก Release ของ `rojo-rbx/rojo` วางใน `%LOCALAPPDATA%\Roblox\Plugins`)
3. โคลนโปรเจกต์ลงเครื่อง:
   ```powershell
   git clone https://github.com/devaoun/BoomSquad.git
   cd BoomSquad
   ```

## 2. เริ่มทำงานแต่ละวัน (คลิกเดียว!)
1. ดับเบิลคลิก **`StartBoomSquad.bat`** — ระบบจะทำให้ครบอัตโนมัติ:
   - ดึงโค้ดล่าสุดจาก GitHub (`git pull --ff-only`)
   - สร้างไฟล์ `places\BoomSquad.rbxl` จาก `src/`
   - เปิด **Rojo Live Sync** (พอร์ต `34872`)
   - เปิด **Roblox Studio**
2. ใน Studio กด **Plugins → Rojo → Connect** (ครั้งเดียวต่อรอบ)
3. *(ถ้าอยากให้เกมอัปเดตอัตโนมัติทุกครั้งที่เพื่อน push)* เปิด **`AutoSyncPull.bat`** ทิ้งไว้ข้าง ๆ — จะเช็ก GitHub ทุก 15 วินาที และดึงโค้ดให้อัตโนมัติเฉพาะตอนที่เครื่องไม่มีไฟล์แก้ค้าง (ไม่ทับงานตัวเอง!) → พอซิงก์เข้า Rojo แล้วกด **Stop → Play** ลองของใหม่ได้เลย

## 3. กติกาไม่ให้งานชนกัน
- **ห้ามแก้/commit ไฟล์ `places/*.rbxl`** (ถูกใส่ใน `.gitignore` แล้ว — ให้แต่ละเครื่อง build จาก `src/` เอง)
- **แบ่งไฟล์กันทำ** หรือ **แยก Branch** ถ้าแก้ฟีเจอร์ใหญ่พร้อมกัน:
  - เช่น คน A ทำ `src/ServerScriptService/TurnManager.server.luau`
  - คน B ทำ `src/StarterPlayerScripts/ShopUI.client.luau`
- เวลาจะส่งงานขึ้นให้เพื่อน:
  ```powershell
  git add .
  git commit -m "feat: อธิบายสิ่งที่เพิ่ม"
  git pull --rebase origin main
  git push origin main
  ```

## 4. เช็ก Build บนคลาวด์ / โหลดไฟล์ล่าสุด
ทุกครั้งที่มีคน `push` ขึ้น `main` ระบบ **GitHub Actions** จะตรวจสอบ `rojo build` ให้อัตโนมัติ และแนบไฟล์ `BoomSquad.rbxl` ให้โหลดได้ในแท็บ **Actions** ของ Repo ครับ
