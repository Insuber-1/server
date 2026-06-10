# 📁 File Server

## 🚀 วิธีเริ่มใช้งาน

### วิธีที่ 1 — รันผ่าน SSH (แนะนำ)
```bash
bash start.sh
```
Script จะถามค่าตั้งค่าทุกอย่างแบบ interactive:
- 🔑 Admin Token
- 🌐 Port
- 📦 Storage สูงสุด (MB)
- 🧠 RAM สูงสุด (MB)
- 📄 ขนาดไฟล์สูงสุดต่อไฟล์ (MB)
- 🔄 เปิด Keep-Alive หรือไม่

### วิธีที่ 2 — รันตรงๆ พร้อม ENV
```bash
ADMIN_TOKEN=mytoken PORT=3000 MAX_STORAGE_MB=1000 MAX_RAM_MB=512 MAX_FILE_MB=100 \
  node --max-old-space-size=512 server.js
```

### วิธีที่ 3 — รันด้วยค่า default (ไม่แนะนำ production)
```bash
node server.js
```

---

## ⚙️ Environment Variables

| Variable | Default | คำอธิบาย |
|---|---|---|
| `ADMIN_TOKEN` | `1234` | Token สำหรับ admin |
| `PORT` | `3000` | Port ที่รัน |
| `MAX_STORAGE_MB` | `500` | พื้นที่รวมสูงสุด (MB), 0 = ไม่จำกัด |
| `MAX_RAM_MB` | `256` | RAM heap สูงสุด (MB) |
| `MAX_FILE_MB` | `50` | ขนาดไฟล์สูงสุดต่อครั้ง (MB) |

---

## 🔄 Keep-Alive
`start.sh` มี loop keep-alive ในตัว:
- ถ้า server crash → restart อัตโนมัติใน 3 วินาที
- ถ้า server หยุดปกติ (exit 0) → ไม่ restart
- กด `Ctrl+C` เพื่อหยุดทั้งหมด

---

## 📋 API Endpoints

### Public
| Method | Path | คำอธิบาย |
|---|---|---|
| GET | `/files?folder=` | รายการไฟล์ |
| GET | `/folders` | รายการโฟลเดอร์ |
| GET | `/download/:name?folder=` | ดาวน์โหลดไฟล์ |
| GET | `/storage-info` | สถานะพื้นที่ |

### Admin (ต้องส่ง header `x-admin-token`)
| Method | Path | คำอธิบาย |
|---|---|---|
| POST | `/upload?folder=` | อัปโหลดไฟล์ |
| DELETE | `/delete/:name?folder=` | ลบไฟล์ |
| POST | `/folder` | สร้างโฟลเดอร์ |
| DELETE | `/folder/:name` | ลบโฟลเดอร์ |
| GET | `/config` | ดู config |
| POST | `/config` | เปลี่ยน config runtime |
