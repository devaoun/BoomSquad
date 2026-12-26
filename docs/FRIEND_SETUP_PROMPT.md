# คู่มือตั้งค่าเครื่องเพื่อนจาก 0 (Boom Squad: มิตรภาพจบตรงนี้)

คู่มือนี้ทำให้เครื่องของ **`imsoyombri1702`** (Windows, เริ่มจากไม่มีโปรแกรมอะไรเลย) มาอยู่จุดเดียวกับเครื่องหลักเป๊ะ ๆ — **ทำเองแค่ 3 ขั้นตอนสั้น ๆ** ที่เหลือให้ AI จัดการทั้งหมดครับ!

---

## สิ่งที่เพื่อนต้องทำเอง (3 ขั้นตอน)

1. **กดรับคำเชิญ GitHub:** เปิด https://github.com/devaoun/BoomSquad/invitations แล้วกด **Accept invitation**
2. **เปิด Antigravity** (เลือกโมเดล **Gemini Helium (High)**)
3. **ก๊อปข้อความในกล่อง Prompt ด้านล่างทั้งหมด** ไปวางส่งให้ AI แล้วรอมันติดตั้งทุกอย่างจนเสร็จ
   *(ตอน AI ติดตั้งเสร็จจะมีแค่ล็อกอินบัญชี **Roblox** ใน Roblox Studio และ **GitHub** ตอนจะ `git push` ครั้งแรก ซึ่งต้องพิมพ์รหัสผ่านเองเพื่อความปลอดภัยครับ)*

---

## Prompt สำหรับโยนให้ Gemini Helium (High)

```text
ช่วยติดตั้งและตั้งค่าเครื่อง Windows นี้จาก 0 สำหรับโปรเจกต์เกม Roblox "Boom Squad: มิตรภาพจบตรงนี้" (https://github.com/devaoun/BoomSquad.git) ให้พร้อมทำงานต่อจุดเดียวกับทีมทันที โดยลงมือทำทุกขั้นตอนให้อัตโนมัติและรายงานสรุปตอนจบ (อย่าแก้โค้ดเกมหรือ push อะไรขึ้น GitHub ในขั้นนี้):

1. ตรวจสอบเครื่องมือที่มีอยู่แล้ว และติดตั้งส่วนที่ยังขาดผ่าน winget (--accept-source-agreements --accept-package-agreements --silent):
   - Git (`Git.Git`)
   - Visual Studio Code (`Microsoft.VisualStudioCode`)
   - Roblox Studio (`Roblox.RobloxStudio`)
   - Rojo CLI (`Rojo.Rojo` v7.8.1 หรือล่าสุด)
   (รีเฟรช PATH ใน PowerShell session หรือเรียก path เต็มจาก $env:LOCALAPPDATA\Microsoft\WinGet\Packages\... หากยังหาไม่เจอ)

2. ติดตั้งปลั๊กอิน Rojo สำหรับ Roblox Studio:
   - ลองรัน `rojo plugin install` ก่อน
   - หากขึ้น error "Couldn't find registry keys" (เพราะยังไม่เคยเปิด Studio ครั้งแรก) ให้ดาวน์โหลดไฟล์ `.rbxm` จาก official GitHub release ล่าสุดของ `rojo-rbx/rojo` (ตรงเวอร์ชัน CLI เช่น v7.8.1) ผ่าน `https://api.github.com/repos/rojo-rbx/rojo/releases/tags/v7.8.1` ไปวางที่ `$env:LOCALAPPDATA\Roblox\Plugins\Rojo.rbxm`

3. ติดตั้ง VS Code Extensions (ข้ามได้หาก `code` ยังไม่อยู่ใน PATH แต่ให้รีเฟรช PATH หรือเรียกจาก `$env:LOCALAPPDATA\Programs\Microsoft VS Code\bin\code.cmd`):
   - `evaera.vscode-rojo`
   - `JohnnyMorganz.luau-lsp`

4. ติดตั้ง 7 Game-Dev & Roblox Global Skills เข้าที่ `$env:USERPROFILE\.gemini\config\skills\<name>\SKILL.md` จาก repo `https://raw.githubusercontent.com/gamedev-skills/awesome-gamedev-agent-skills/main` (ตรวจสอบเนื้อหาไม่ให้มีคำสั่งอันตรายก่อนเขียนไฟล์):
   - `skills/disciplines/game-ui-ux/SKILL.md`
   - `skills/disciplines/game-visuals/SKILL.md`
   - `skills/disciplines/game-feel/SKILL.md`
   - `skills/disciplines/physics-tuning/SKILL.md`
   - `skills/other-engines/roblox-ui/SKILL.md`
   - `skills/other-engines/roblox-physics/SKILL.md`
   - `skills/other-engines/roblox-characters/SKILL.md`

5. โคลนโปรเจกต์ `https://github.com/devaoun/BoomSquad.git` ลงที่ `$env:USERPROFILE\Desktop\Developer\RobloxBoomSquad` (หากมีโฟลเดอร์อยู่แล้วให้เช็กและ `git pull --ff-only origin main` แทน)
   - อ่าน `AGENTS.md` และ `GAME_PLAN.md` เพื่อให้เข้าใจโครงสร้าง กติกา Default Skills และสถานะเกมล่าสุด

6. สร้างไฟล์โลคอล `.vscode\tasks.json` (ไฟล์นี้อยู่ใน `.gitignore`) เพื่อรัน `rojo serve default.project.json` อัตโนมัติตอนเปิดโฟลเดอร์ใน VS Code หากพอร์ต 34872 ยังไม่ listening

7. ตรวจสอบความพร้อมของโปรเจกต์:
   - รัน `rojo sourcemap default.project.json` ตรวจโครงสร้างโปรเจกต์
   - รัน `rojo build default.project.json -o places\BoomSquad.rbxl` เพื่อสร้างไฟล์ทดลองเล่นในเครื่อง (ห้าม commit `places\BoomSquad.rbxl`)
   - เช็กพอร์ต 34872 ถ้ายังไม่ listening ให้รัน `rojo serve default.project.json` ในพื้นหลัง (`IsDaemon: true`)

8. ตั้งค่า Git `user.name` เป็น `imsoyombri1702` (หากยังไม่มี) และถามอีเมลสำหรับ Git commit หากยังไม่ได้ตั้งไว้

9. สรุปผลเป็นภาษาไทยแบบสั้นกระชับว่าติดตั้งอะไรสำเร็จบ้าง พร้อมบอกขั้นตอนสุดท้ายที่ฉันต้องกดเอง:
   - เปิด `places\BoomSquad.rbxl` (หรือดับเบิลคลิก `StartBoomSquad.bat`) และล็อกอิน Roblox Studio ครั้งแรก
   - ใน Studio กด `Plugins → Rojo → Connect` (localhost:34872) แล้วกด `Play`
   - เปิด `AutoSyncPull.bat` ทิ้งไว้ข้าง ๆ ถ้าอยากให้ดึงโค้ดใหม่จากเพื่อนอัตโนมัติทุก 15 วินาที
   - ย้ำกติกาทีม: ใช้ `src/` เป็นตัวจริง, ไม่ commit `places/*.rbxl`, ก่อนเริ่มทำฟีเจอร์ให้ `git pull`, แบ่งไฟล์/branch กันทำ
   - ถามฉันว่าพร้อมรับคำสั่งฟีเจอร์แรกที่จะทำต่อใน Boom Squad หรือยัง
```

---

## หลังจาก AI ตั้งค่าเสร็จ (สิ่งที่เพื่อนจะได้)
- **โปรแกรมครบเหมือนเครื่องหลัก:** Git, VS Code + Extensions, Roblox Studio, Rojo CLI + ปลั๊กอิน Rojo
- **7 Skill สายเกม & Roblox** เป็นค่าเริ่มต้นตาม `AGENTS.md`
- **โค้ดเกม *Boom Squad: มิตรภาพจบตรงนี้* ล่าสุด** (เกาะ Diorama 2.5D, ตัวละครนอนคลาน `AnimationConstraint`, โดดชาร์จตรงเส้นโค้ง, อาวุธครบ 3 ชิ้น: บาซูก้า / ระเบิดมือสไตล์ Worms / ไม้ตีปลิว, HUD รองรับมือถือ & ภาษาไทยอ่านชัด)
- **Rojo Live Sync** พร้อมกด **Play** ทดลองและรับงานแก้โค้ดได้ทันที!
