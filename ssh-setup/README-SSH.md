# 🔐 วิธีติดตั้ง SSH บน Windows สำหรับ File Server

## ขั้นตอนเดียว (ทำครั้งแรกครั้งเดียว)

เปิด **PowerShell แบบ Run as Administrator** แล้วรัน:

```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
.\ssh-setup\install-ssh.ps1
```

Script จะ:
1. ติดตั้ง **OpenSSH Server** ที่มีอยู่ใน Windows 10/11
2. เปิด Firewall port **2222**
3. สร้าง Windows user `fileserver`
4. ตั้ง **ForceCommand** — พอ SSH เข้ามาจะเจอ prompt ตั้งค่าทันที ออก shell ปกติไม่ได้

---

## วิธีใช้ทุกครั้ง

```bash
ssh fileserver@IP_เครื่อง -p 2222
```

พอ login จะเจอ:

```
  🔑  Admin Token        [ซ่อน / Enter=ค่าเดิม]:
  🌐  Port               [3000]:
  📦  Storage สูงสุด (MB) [500]:
  🧠  RAM สูงสุด (MB)     [256]:
  📄  ขนาดไฟล์สูงสุด (MB) [50]:
  🔄  เปิด keep-alive?    [y]:
```

กด Enter เพื่อใช้ค่าเดิม หรือพิมพ์ค่าใหม่ — server เริ่มทันที

ค่าที่กรอกถูกบันทึกไว้ใน `.env.last` ใช้เป็น default ครั้งถัดไปอัตโนมัติ

---

## ไฟล์ที่เกี่ยวข้อง

| ไฟล์ | หน้าที่ |
|---|---|
| `install-ssh.ps1` | ติดตั้ง OpenSSH + สร้าง user + ตั้ง ForceCommand (ทำครั้งเดียว) |
| `fileserver-shell.ps1` | SSH login shell — ถามค่า แล้วรัน `node server.js` |
| `C:\fileserver.env` | เก็บ path ของ server (สร้างโดย install script) |
| `.env.last` | บันทึกค่าล่าสุด ใช้เป็น default ครั้งต่อไป |
| `server.js` | อ่านค่าจาก ENV ที่ shell ส่งให้ |
