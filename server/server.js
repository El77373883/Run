'use strict';
// Servidor multijugador de Metro Rush.
// Sin dependencias: WebSocket implementado con módulos nativos de Node (http + crypto).
// Ejecutar:  node server.js   (usa la variable PORT si existe; si no, 8080)

const http = require('http');
const crypto = require('crypto');

const PORT = process.env.PORT || 8080;
const GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';
const MAX_PER_ROOM = 8;
const MAX_FRAME = 64 * 1024;

const rooms = new Map(); // código -> { players: Map<id, Client>, racing, seed }
let nextId = 1;

const server = http.createServer((req, res) => {
  res.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' });
  res.end('Metro Rush server OK - salas activas: ' + rooms.size + '\n');
});

server.on('upgrade', (req, socket) => {
  const key = req.headers['sec-websocket-key'];
  if (!key || String(req.headers.upgrade || '').toLowerCase() !== 'websocket') {
    socket.destroy();
    return;
  }
  const accept = crypto.createHash('sha1').update(key + GUID).digest('base64');
  socket.write(
    'HTTP/1.1 101 Switching Protocols\r\n' +
    'Upgrade: websocket\r\n' +
    'Connection: Upgrade\r\n' +
    'Sec-WebSocket-Accept: ' + accept + '\r\n\r\n'
  );
  socket.setNoDelay(true);
  new Client(socket);
});

class Client {
  constructor(socket) {
    this.socket = socket;
    this.id = nextId++;
    this.buf = Buffer.alloc(0);
    this.frag = null;
    this.closed = false;
    this.room = null;
    this.name = 'Jugador';
    this.look = {};
    this.alive = false;
    this.lane = 1; this.x = 0; this.y = 0; this.dist = 0; this.speed = 0; this.score = 0; this.slide = false;
    this.lastSeen = Date.now();
    clients.add(this);
    socket.on('data', (d) => this.onData(d));
    socket.on('close', () => this.onClose());
    socket.on('error', () => this.onClose());
  }

  onData(chunk) {
    this.buf = Buffer.concat([this.buf, chunk]);
    while (this.buf.length >= 2) {
      const b0 = this.buf[0], b1 = this.buf[1];
      const fin = (b0 & 0x80) !== 0;
      const op = b0 & 0x0f;
      const masked = (b1 & 0x80) !== 0;
      let len = b1 & 0x7f;
      let off = 2;
      if (len === 126) {
        if (this.buf.length < 4) return;
        len = this.buf.readUInt16BE(2); off = 4;
      } else if (len === 127) {
        if (this.buf.length < 10) return;
        const big = this.buf.readBigUInt64BE(2);
        if (big > BigInt(MAX_FRAME)) { this.destroy(); return; }
        len = Number(big); off = 10;
      }
      if (len > MAX_FRAME) { this.destroy(); return; }
      const maskLen = masked ? 4 : 0;
      if (this.buf.length < off + maskLen + len) return;
      let payload = Buffer.from(this.buf.subarray(off + maskLen, off + maskLen + len));
      if (masked) {
        const mask = this.buf.subarray(off, off + 4);
        for (let i = 0; i < payload.length; i++) payload[i] ^= mask[i & 3];
      }
      this.buf = this.buf.subarray(off + maskLen + len);
      this.lastSeen = Date.now();

      if (op === 0x8) { this.sendFrame(0x8, Buffer.alloc(0)); this.destroy(); return; } // close
      if (op === 0x9) { this.sendFrame(0xA, payload); continue; }                      // ping -> pong
      if (op === 0xA) continue;                                                          // pong
      if (op === 0x1 || op === 0x2) {
        if (fin) this.onText(payload.toString('utf8')); else this.frag = [payload];
        continue;
      }
      if (op === 0x0 && this.frag) {
        this.frag.push(payload);
        if (fin) { const all = Buffer.concat(this.frag); this.frag = null; this.onText(all.toString('utf8')); }
        continue;
      }
    }
  }

  sendFrame(op, payload) {
    if (this.closed || !this.socket.writable) return;
    const len = payload.length;
    let header;
    if (len < 126) {
      header = Buffer.from([0x80 | op, len]);
    } else if (len < 65536) {
      header = Buffer.alloc(4); header[0] = 0x80 | op; header[1] = 126; header.writeUInt16BE(len, 2);
    } else {
      header = Buffer.alloc(10); header[0] = 0x80 | op; header[1] = 127; header.writeBigUInt64BE(BigInt(len), 2);
    }
    try { this.socket.write(Buffer.concat([header, payload])); } catch (e) { this.destroy(); }
  }

  send(obj) { this.sendFrame(0x1, Buffer.from(JSON.stringify(obj))); }

  destroy() {
    try { this.socket.destroy(); } catch (e) { /* nada */ }
    this.onClose();
  }

  onClose() {
    if (this.closed) return;
    this.closed = true;
    clients.delete(this);
    leaveRoom(this);
  }

  onText(text) {
    let m;
    try { m = JSON.parse(text); } catch (e) { return; }
    if (!m || typeof m !== 'object') return;
    switch (m.t) {
      case 'join': {
        leaveRoom(this);
        const code = String(m.room || 'PUBLICA').toUpperCase().replace(/[^A-Z0-9_-]/g, '').slice(0, 12) || 'PUBLICA';
        let r = rooms.get(code);
        if (!r) { r = { players: new Map(), racing: false, seed: 1 }; rooms.set(code, r); }
        if (r.players.size >= MAX_PER_ROOM) { this.send({ t: 'error', msg: 'La sala está llena (máx. 8).' }); return; }
        this.name = String(m.name || 'Jugador').slice(0, 14);
        this.look = cleanLook(m.look);
        this.alive = false;
        this.room = code;
        r.players.set(this.id, this);
        this.send({ t: 'welcome', id: this.id, room: code });
        broadcastLobby(r);
        break;
      }
      case 'start': {
        const r = rooms.get(this.room);
        if (!r || r.racing) return;
        r.racing = true;
        r.seed = 1 + Math.floor(Math.random() * 2147483646);
        for (const p of r.players.values()) {
          p.alive = true; p.dist = 0; p.score = 0; p.speed = 0; p.lane = 1; p.x = 0; p.y = 0; p.slide = false;
        }
        broadcast(r, { t: 'start', seed: r.seed });
        broadcastLobby(r);
        break;
      }
      case 'state': {
        const r = rooms.get(this.room);
        if (!r || !r.racing) return;
        const n = (v, d) => (typeof v === 'number' && isFinite(v) ? v : d);
        this.lane = n(m.lane, 1); this.x = n(m.x, 0); this.y = n(m.y, 0);
        this.dist = n(m.dist, 0); this.speed = n(m.speed, 0); this.score = Math.floor(n(m.score, 0));
        this.slide = !!m.slide;
        if (m.alive === false && this.alive) { this.alive = false; checkFinished(r); }
        break;
      }
    }
  }
}

const clients = new Set();

function cleanLook(l) {
  const out = {};
  if (l && typeof l === 'object') {
    for (const k of ['c', 'o', 'b', 'e']) if (typeof l[k] === 'string') out[k] = l[k].slice(0, 24);
  }
  return out;
}

function snapshot(p) {
  return { id: p.id, name: p.name, look: p.look, lane: p.lane, x: p.x, y: p.y, dist: p.dist, speed: p.speed,
           score: p.score, alive: p.alive, slide: p.slide };
}

function broadcast(r, obj) {
  const data = Buffer.from(JSON.stringify(obj));
  for (const p of r.players.values()) p.sendFrame(0x1, data);
}

function broadcastLobby(r) {
  broadcast(r, {
    t: 'lobby',
    racing: r.racing,
    players: [...r.players.values()].map((p) => ({ id: p.id, name: p.name, alive: p.alive, look: p.look }))
  });
}

function checkFinished(r) {
  if (!r.racing) return;
  for (const p of r.players.values()) if (p.alive) return;
  r.racing = false;
  const ranking = [...r.players.values()]
    .sort((a, b) => b.score - a.score)
    .map((p) => ({ id: p.id, name: p.name, score: p.score }));
  broadcast(r, { t: 'finished', ranking });
  broadcastLobby(r);
}

function leaveRoom(c) {
  if (!c.room) return;
  const code = c.room;
  const r = rooms.get(code);
  c.room = null;
  if (!r) return;
  r.players.delete(c.id);
  if (r.players.size === 0) { rooms.delete(code); return; }
  broadcastLobby(r);
  checkFinished(r);
}

// Envía posiciones 10 veces por segundo a las salas en carrera
setInterval(() => {
  for (const r of rooms.values()) {
    if (!r.racing) continue;
    broadcast(r, { t: 'players', list: [...r.players.values()].map(snapshot) });
  }
}, 100);

// Mantener vivas las conexiones y limpiar las muertas
setInterval(() => {
  const now = Date.now();
  for (const c of clients) {
    if (now - c.lastSeen > 60000) c.destroy();
    else c.sendFrame(0x9, Buffer.alloc(0));
  }
}, 20000);

server.listen(PORT, () => console.log('Metro Rush server escuchando en puerto ' + PORT));
