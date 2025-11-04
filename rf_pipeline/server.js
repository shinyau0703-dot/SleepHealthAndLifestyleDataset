// server.js
const path = require('path');
const express = require('express');
const fetch = require('node-fetch');

const dotenv = require('dotenv');
dotenv.config();                                  // 讀 .env
dotenv.config({ path: path.join(__dirname, 'env'), override: false }); // 備援讀 env

const app = express();

const PORT = process.env.PORT || 3000;
const VIYA_BASE = process.env.VIYA_BASE;           // 例：https://hack-3cs4wpmqhi.engage.sas.com
const VIYA_TOKEN = process.env.VIYA_TOKEN;         // PAT 或 OAuth access token
const STATUS_FILE_ID = process.env.STATUS_FILE_ID; // ★ /Public/Sandy/sleep_test/rf_status.json 的 fileId

if (!VIYA_BASE || !VIYA_TOKEN || !STATUS_FILE_ID) {
  console.warn('[WARN] 請在 .env 或 env 設定 VIYA_BASE / VIYA_TOKEN / STATUS_FILE_ID / PORT');
}

app.use(express.static(__dirname)); // 提供 rf_job.html、其他資產

// 代理讀取 rf_status.json（解 CORS）
app.get('/status', async (req, res) => {
  try {
    const url = `${VIYA_BASE}/files/files/${encodeURIComponent(STATUS_FILE_ID)}/content?_=${Date.now()}`;
    const r = await fetch(url, {
      headers: {
        'Authorization': `Bearer ${VIYA_TOKEN}`,
        'Accept': 'application/json',
        'Cache-Control': 'no-cache'
      }
    });
    if (!r.ok) return res.status(r.status).json({ error: `Viya 回應 ${r.status}` });
    const text = await r.text();
    res.setHeader('Content-Type', 'application/json; charset=utf-8');
    res.send(text);
  } catch (e) {
    res.status(500).json({ error: e.message });
  }
});

app.listen(PORT, () => {
  console.log(`UI 開啟 → http://localhost:${PORT}/rf_job.html`);
});
