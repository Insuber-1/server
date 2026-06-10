const express = require('express');
const fs      = require('fs');
const path    = require('path');

const app = express();
app.use(express.json());

// ─────────────────────────────────────────────────────────
// ⚙️  CONFIG — อ่านจาก ENV (set โดย start.ps1 / start.bat)
// ─────────────────────────────────────────────────────────
const CONFIG = {
    ADMIN_TOKEN:    process.env.ADMIN_TOKEN                       || '1234',
    PORT:           parseInt(process.env.PORT)                    || 3000,
    MAX_STORAGE_MB: parseInt(process.env.MAX_STORAGE_MB)          || 0,    // 0 = ไม่จำกัด
    MAX_RAM_MB:     parseInt(process.env.MAX_RAM_MB)              || 256,
    MAX_FILE_MB:    parseInt(process.env.MAX_FILE_MB)             || 0,    // 0 = ไม่จำกัด
    ALLOWED_TYPES:  [],
    CHUNK_SIZE:     4 * 1024 * 1024,   // 4 MB chunk สำหรับ download stream
};

// ─────────────────────────────────────────────────────────
// 🧠  RAM MONITOR
// ─────────────────────────────────────────────────────────
setInterval(() => {
    const used = process.memoryUsage().heapUsed / 1024 / 1024;
    if (CONFIG.MAX_RAM_MB > 0 && used > CONFIG.MAX_RAM_MB * 0.9) {
        console.warn(`⚠️  RAM สูง: ${used.toFixed(1)} MB / ${CONFIG.MAX_RAM_MB} MB`);
        if (global.gc) global.gc();
    }
}, 10000);

// ─────────────────────────────────────────────────────────
// 📂  PATHS
// ─────────────────────────────────────────────────────────
const uploadRoot = path.join(__dirname, 'uploads');
if (!fs.existsSync(uploadRoot)) fs.mkdirSync(uploadRoot);

// ─────────────────────────────────────────────────────────
// 🛠  HELPERS
// ─────────────────────────────────────────────────────────
function safeFolderPath(folder) {
    const safe = (folder || '').replace(/\.\./g, '').replace(/[\/\\]/g, '');
    return path.join(uploadRoot, safe);
}
function ensureFolder(folder) {
    const p = safeFolderPath(folder);
    if (!fs.existsSync(p)) fs.mkdirSync(p, { recursive: true });
    return p;
}
function getTotalStorageMB() {
    let total = 0;
    function walk(dir) {
        for (const f of fs.readdirSync(dir)) {
            const full = path.join(dir, f);
            const st   = fs.statSync(full);
            if (st.isDirectory()) walk(full);
            else total += st.size;
        }
    }
    walk(uploadRoot);
    return total / 1024 / 1024;
}
function listFiles(folder) {
    const dir = folder ? safeFolderPath(folder) : uploadRoot;
    if (!fs.existsSync(dir)) return [];
    return fs.readdirSync(dir)
        .filter(f => !fs.statSync(path.join(dir, f)).isDirectory())
        .map(f => {
            const st = fs.statSync(path.join(dir, f));
            return { name: f, size: st.size, mtime: st.mtime, folder: folder || '' };
        });
}
function listFolders() {
    return fs.readdirSync(uploadRoot)
        .filter(f => fs.statSync(path.join(uploadRoot, f)).isDirectory());
}
function fmtBytes(b) {
    if (b < 1024) return b + ' B';
    if (b < 1048576) return (b/1024).toFixed(1) + ' KB';
    if (b < 1073741824) return (b/1048576).toFixed(2) + ' MB';
    return (b/1073741824).toFixed(2) + ' GB';
}

// ─────────────────────────────────────────────────────────
// 🔐  MIDDLEWARE
// ─────────────────────────────────────────────────────────
function isAdmin(req, res, next) {
    if (req.headers['x-admin-token'] === CONFIG.ADMIN_TOKEN) return next();
    res.status(403).json({ error: 'Forbidden' });
}

// ─────────────────────────────────────────────────────────
// 🌐  STATIC
// ─────────────────────────────────────────────────────────
app.use('/uploads', express.static(uploadRoot));
app.use(express.static('public'));

// ─────────────────────────────────────────────────────────
// 📡  PUBLIC API
// ─────────────────────────────────────────────────────────
app.get('/files',   (req, res) => res.json(listFiles(req.query.folder || '')));
app.get('/folders', (req, res) => res.json(listFolders()));

app.get('/storage-info', (req, res) => {
    const used = getTotalStorageMB();
    res.json({
        usedMB:      parseFloat(used.toFixed(2)),
        limitMB:     CONFIG.MAX_STORAGE_MB,
        usedPercent: CONFIG.MAX_STORAGE_MB > 0
            ? parseFloat((used / CONFIG.MAX_STORAGE_MB * 100).toFixed(1)) : 0
    });
});

// ── Download แบบ stream + รองรับ Range (resume) ──
app.get('/download/:name', (req, res) => {
    const folder   = req.query.folder || '';
    const filePath = path.join(folder ? safeFolderPath(folder) : uploadRoot, req.params.name);
    if (!fs.existsSync(filePath)) return res.status(404).send('ไม่พบไฟล์');

    const stat     = fs.statSync(filePath);
    const fileSize = stat.size;
    const range    = req.headers.range;

    res.setHeader('Accept-Ranges', 'bytes');
    res.setHeader('Content-Disposition', `attachment; filename="${encodeURIComponent(req.params.name)}"`);

    if (range) {
        // รองรับ resume download
        const [startStr, endStr] = range.replace(/bytes=/, '').split('-');
        const start = parseInt(startStr, 10);
        const end   = endStr ? parseInt(endStr, 10) : fileSize - 1;
        const chunk = end - start + 1;

        res.writeHead(206, {
            'Content-Range':  `bytes ${start}-${end}/${fileSize}`,
            'Content-Length': chunk,
            'Content-Type':   'application/octet-stream',
        });
        fs.createReadStream(filePath, { start, end }).pipe(res);
    } else {
        res.writeHead(200, {
            'Content-Length': fileSize,
            'Content-Type':   'application/octet-stream',
        });
        fs.createReadStream(filePath).pipe(res);
    }
});

// ─────────────────────────────────────────────────────────
// 🔑  ADMIN API
// ─────────────────────────────────────────────────────────

// ── Upload แบบ stream โดยตรงสู่ disk — ไม่โหลดเข้า RAM ──
app.post('/upload', isAdmin, (req, res) => {
    const folder   = req.query.folder || '';
    const rawName  = req.headers['x-filename'];
    if (!rawName) return res.status(400).json({ error: 'ต้องส่ง header x-filename' });

    const fileName = decodeURIComponent(rawName);
    const destDir  = ensureFolder(folder);
    const filePath = path.join(destDir, fileName);

    // ตรวจ storage limit ก่อน
    if (CONFIG.MAX_STORAGE_MB > 0 && getTotalStorageMB() >= CONFIG.MAX_STORAGE_MB)
        return res.status(507).json({ error: `พื้นที่เต็ม (${CONFIG.MAX_STORAGE_MB} MB)` });

    // ตรวจ file size limit จาก Content-Length header
    const contentLength = parseInt(req.headers['content-length'] || '0');
    if (CONFIG.MAX_FILE_MB > 0 && contentLength > CONFIG.MAX_FILE_MB * 1024 * 1024)
        return res.status(413).json({ error: `ไฟล์ใหญ่เกิน ${CONFIG.MAX_FILE_MB} MB` });

    const writeStream = fs.createWriteStream(filePath);
    let received = 0;

    req.on('data', chunk => {
        received += chunk.length;
        // log progress ใน server console
        if (contentLength > 0) {
            const pct = (received / contentLength * 100).toFixed(1);
            process.stdout.write(`\r  📤  ${fileName} — ${fmtBytes(received)} / ${fmtBytes(contentLength)} (${pct}%)`);
        }
    });

    req.on('error', err => {
        writeStream.destroy();
        fs.existsSync(filePath) && fs.unlinkSync(filePath);
        console.error(`\n  ❌  upload error: ${err.message}`);
        res.status(500).json({ error: err.message });
    });

    writeStream.on('error', err => {
        console.error(`\n  ❌  write error: ${err.message}`);
        res.status(500).json({ error: err.message });
    });

    writeStream.on('finish', () => {
        console.log(`\n  ✅  อัปโหลดสำเร็จ: ${fileName} (${fmtBytes(received)})`);
        res.json({ ok: true, name: fileName, folder, size: received });
    });

    req.pipe(writeStream);
});

app.delete('/delete/:name', isAdmin, (req, res) => {
    const folder = req.query.folder || '';
    const file   = path.join(folder ? safeFolderPath(folder) : uploadRoot, req.params.name);
    if (!fs.existsSync(file)) return res.status(404).json({ error: 'ไม่พบไฟล์' });
    fs.unlinkSync(file);
    res.json({ ok: true });
});

app.post('/folder', isAdmin, (req, res) => {
    const { name } = req.body;
    if (!name) return res.status(400).json({ error: 'ต้องระบุชื่อโฟลเดอร์' });
    ensureFolder(name);
    res.json({ ok: true, name });
});

app.delete('/folder/:name', isAdmin, (req, res) => {
    const dir = safeFolderPath(req.params.name);
    if (!fs.existsSync(dir)) return res.status(404).json({ error: 'ไม่พบโฟลเดอร์' });
    if (fs.readdirSync(dir).length > 0)
        return res.status(400).json({ error: 'โฟลเดอร์ไม่ว่าง' });
    fs.rmdirSync(dir);
    res.json({ ok: true });
});

app.get('/config',  isAdmin, (req, res) => res.json(CONFIG));
app.post('/config', isAdmin, (req, res) => {
    const { maxStorageMB, maxFileMB } = req.body;
    if (maxStorageMB !== undefined) CONFIG.MAX_STORAGE_MB = Number(maxStorageMB);
    if (maxFileMB    !== undefined) CONFIG.MAX_FILE_MB    = Number(maxFileMB);
    res.json({ ok: true, config: CONFIG });
});

app.get('/admin', (req, res) =>
    res.sendFile(path.join(__dirname, 'public', 'admin.html')));

app.get('/ai', (req, res) =>
    res.sendFile(path.join(__dirname, 'public', 'ai.html')));

// ─────────────────────────────────────────────────────────
// 🚀  START
// ─────────────────────────────────────────────────────────
const server = app.listen(CONFIG.PORT, '0.0.0.0', () => {
    console.log('');
    console.log('  ✅  Server พร้อมใช้งาน');
    console.log(`  🌐  http://localhost:${CONFIG.PORT}`);
    console.log(`  ⚙️   http://localhost:${CONFIG.PORT}/admin`);
    console.log('');
    console.log(`  📦  Storage : ${CONFIG.MAX_STORAGE_MB || '∞'} MB`);
    console.log(`  🧠  RAM     : ${CONFIG.MAX_RAM_MB} MB`);
    console.log(`  📄  Max file: ${CONFIG.MAX_FILE_MB || '∞'} MB`);
    console.log('');
});

// timeout = 0 → ไม่มี timeout เลย รองรับไฟล์ขนาดใหญ่ได้ไม่จำกัดเวลา
server.timeout         = 0;
server.keepAliveTimeout = 0;
