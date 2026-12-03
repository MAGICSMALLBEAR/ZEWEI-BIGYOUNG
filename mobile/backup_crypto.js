/* 密碼加密備份（AES-256-GCM + PBKDF2-HMAC-SHA256，與 Flutter lib/backup_crypto.dart 互通）
   - Node 環境優先使用 node:crypto；瀏覽器安全來源使用 Web Crypto (crypto.subtle)；
     一般區網 HTTP 或無 subtle 環境自動退回純 JS 實作，確保任何開啟方式都能加解密。
   瀏覽器：window.ZiweiBackupCrypto；node：module.exports。 */
(function (root) {
  'use strict';

  const FORMAT = 'tw.dageng.ziwei.backup.encrypted';
  const SCHEMA = 1;
  const KDF = 'PBKDF2-SHA256';
  const CIPHER = 'AES-256-GCM';
  const DEFAULT_ITERATIONS = 300000;
  const MIN_ITERATIONS = 10000;
  const MAX_ITERATIONS = 1000000;
  const MIN_PASSWORD_LENGTH = 8;
  const MAX_BYTES = 20 * 1024 * 1024;
  const AAD_TEXT = FORMAT + ':' + SCHEMA;

  const enc = new TextEncoder();
  const dec = new TextDecoder('utf-8', { fatal: true });
  const AAD_BYTES = enc.encode(AAD_TEXT);

  const nodeCrypto = (typeof process !== 'undefined' && process.versions && process.versions.node && typeof require === 'function')
    ? require('crypto') : null;

  function toBase64(bytes) {
    if (typeof Buffer !== 'undefined') return Buffer.from(bytes).toString('base64');
    let bin = '';
    const chunk = 0x8000;
    for (let i = 0; i < bytes.length; i += chunk) {
      bin += String.fromCharCode.apply(null, bytes.subarray(i, i + chunk));
    }
    return btoa(bin);
  }

  function fromBase64(str) {
    if (typeof str !== 'string' || !/^[A-Za-z0-9+/]*={0,2}$/.test(str) || str.length % 4 !== 0) {
      throw makeError('加密備份欄位損毀或不完整', 'corrupted');
    }
    if (typeof Buffer !== 'undefined') return new Uint8Array(Buffer.from(str, 'base64'));
    const bin = atob(str);
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  }

  function makeError(message, kind) {
    const err = new Error(message);
    err.kind = kind;
    return err;
  }

  function randomBytes(length) {
    const out = new Uint8Array(length);
    if (root.crypto && typeof root.crypto.getRandomValues === 'function') {
      root.crypto.getRandomValues(out);
      return out;
    }
    if (nodeCrypto) return new Uint8Array(nodeCrypto.randomBytes(length));
    throw makeError('執行環境無法產生安全亂數', 'unsupported');
  }

  function isEncrypted(text) {
    if (typeof text !== 'string') return false;
    const trimmed = text.replace(/^\uFEFF/, '').trimStart();
    if (!trimmed.startsWith('{') || !trimmed.includes(FORMAT)) return false;
    try {
      const raw = JSON.parse(trimmed);
      return !!raw && typeof raw === 'object' && raw.format === FORMAT;
    } catch (_) {
      return false;
    }
  }

  // ============================================================== Pure-JS fallback (HTTP LAN / mock DOM)
  const SHA_K = new Uint32Array([
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ]);
  const SHA_INIT = new Uint32Array([
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ]);
  const rotr = (x, n) => ((x >>> n) | (x << (32 - n))) >>> 0;

  function sha256Compress(state, block, off, w) {
    for (let i = 0; i < 16; i++) {
      const j = off + (i << 2);
      w[i] = ((block[j] << 24) | (block[j + 1] << 16) | (block[j + 2] << 8) | block[j + 3]) >>> 0;
    }
    for (let i = 16; i < 64; i++) {
      const s0 = (rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3)) >>> 0;
      const s1 = (rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10)) >>> 0;
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
    }
    let a = state[0], b = state[1], c = state[2], d = state[3];
    let e = state[4], f = state[5], g = state[6], h = state[7];
    for (let i = 0; i < 64; i++) {
      const s1 = (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) >>> 0;
      const ch = ((e & f) ^ ((~e >>> 0) & g)) >>> 0;
      const t1 = (h + s1 + ch + SHA_K[i] + w[i]) >>> 0;
      const s0 = (rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) >>> 0;
      const maj = ((a & b) ^ (a & c) ^ (b & c)) >>> 0;
      const t2 = (s0 + maj) >>> 0;
      h = g; g = f; f = e; e = (d + t1) >>> 0;
      d = c; c = b; b = a; a = (t1 + t2) >>> 0;
    }
    state[0] = (state[0] + a) >>> 0; state[1] = (state[1] + b) >>> 0;
    state[2] = (state[2] + c) >>> 0; state[3] = (state[3] + d) >>> 0;
    state[4] = (state[4] + e) >>> 0; state[5] = (state[5] + f) >>> 0;
    state[6] = (state[6] + g) >>> 0; state[7] = (state[7] + h) >>> 0;
  }

  function sha256Js(data) {
    const state = new Uint32Array(SHA_INIT);
    const w = new Uint32Array(64);
    const len = data.length;
    const padLen = Math.ceil((len + 9) / 64) * 64;
    const buf = new Uint8Array(padLen);
    buf.set(data);
    buf[len] = 0x80;
    const bits = len * 8;
    buf[padLen - 4] = (bits >>> 24) & 0xff; buf[padLen - 3] = (bits >>> 16) & 0xff;
    buf[padLen - 2] = (bits >>> 8) & 0xff; buf[padLen - 1] = bits & 0xff;
    for (let o = 0; o < padLen; o += 64) sha256Compress(state, buf, o, w);
    const out = new Uint8Array(32);
    for (let i = 0; i < 8; i++) {
      const v = state[i];
      out[i * 4] = (v >>> 24) & 0xff; out[i * 4 + 1] = (v >>> 16) & 0xff;
      out[i * 4 + 2] = (v >>> 8) & 0xff; out[i * 4 + 3] = v & 0xff;
    }
    return out;
  }

  function pbkdf2Js(passBytes, salt, iterations, keyLen) {
    const keyBlock = new Uint8Array(64);
    keyBlock.set(passBytes.length > 64 ? sha256Js(passBytes) : passBytes);
    const ipad = new Uint8Array(64), opad = new Uint8Array(64);
    for (let i = 0; i < 64; i++) { ipad[i] = keyBlock[i] ^ 0x36; opad[i] = keyBlock[i] ^ 0x5c; }
    const w = new Uint32Array(64);
    const iState0 = new Uint32Array(SHA_INIT), oState0 = new Uint32Array(SHA_INIT);
    sha256Compress(iState0, ipad, 0, w);
    sha256Compress(oState0, opad, 0, w);
    const state = new Uint32Array(8);
    const msgBlock = new Uint8Array(64);
    msgBlock[32] = 0x80; msgBlock[62] = 0x03; msgBlock[63] = 0x00;

    const writeState = (s, dst) => {
      for (let i = 0; i < 8; i++) {
        const v = s[i];
        dst[i * 4] = (v >>> 24) & 0xff; dst[i * 4 + 1] = (v >>> 16) & 0xff;
        dst[i * 4 + 2] = (v >>> 8) & 0xff; dst[i * 4 + 3] = v & 0xff;
      }
    };
    const hmacFull = (msg, out) => {
      state.set(iState0);
      const mLen = msg.length, padLen = Math.ceil((mLen + 9) / 64) * 64;
      const buf = new Uint8Array(padLen);
      buf.set(msg); buf[mLen] = 0x80;
      const totalBits = (64 + mLen) * 8;
      buf[padLen - 4] = (totalBits >>> 24) & 0xff; buf[padLen - 3] = (totalBits >>> 16) & 0xff;
      buf[padLen - 2] = (totalBits >>> 8) & 0xff; buf[padLen - 1] = totalBits & 0xff;
      for (let o = 0; o < padLen; o += 64) sha256Compress(state, buf, o, w);
      writeState(state, msgBlock);
      state.set(oState0);
      sha256Compress(state, msgBlock, 0, w);
      writeState(state, out);
    };
    const hmac32 = (u) => {
      msgBlock.set(u, 0);
      state.set(iState0);
      sha256Compress(state, msgBlock, 0, w);
      writeState(state, msgBlock);
      state.set(oState0);
      sha256Compress(state, msgBlock, 0, w);
      writeState(state, u);
    };

    const blocks = Math.ceil(keyLen / 32);
    const derived = new Uint8Array(blocks * 32);
    const sb = new Uint8Array(salt.length + 4);
    sb.set(salt);
    const u = new Uint8Array(32), t = new Uint8Array(32);
    for (let b = 1; b <= blocks; b++) {
      sb[salt.length] = (b >>> 24) & 0xff; sb[salt.length + 1] = (b >>> 16) & 0xff;
      sb[salt.length + 2] = (b >>> 8) & 0xff; sb[salt.length + 3] = b & 0xff;
      hmacFull(sb, u);
      t.set(u);
      for (let it = 1; it < iterations; it++) {
        hmac32(u);
        for (let k = 0; k < 32; k++) t[k] ^= u[k];
      }
      derived.set(t, (b - 1) * 32);
    }
    return derived.subarray(0, keyLen);
  }

  const SBOX = new Uint8Array([
    0x63,0x7c,0x77,0x7b,0xf2,0x6b,0x6f,0xc5,0x30,0x01,0x67,0x2b,0xfe,0xd7,0xab,0x76,
    0xca,0x82,0xc9,0x7d,0xfa,0x59,0x47,0xf0,0xad,0xd4,0xa2,0xaf,0x9c,0xa4,0x72,0xc0,
    0xb7,0xfd,0x93,0x26,0x36,0x3f,0xf7,0xcc,0x34,0xa5,0xe5,0xf1,0x71,0xd8,0x31,0x15,
    0x04,0xc7,0x23,0xc3,0x18,0x96,0x05,0x9a,0x07,0x12,0x80,0xe2,0xeb,0x27,0xb2,0x75,
    0x09,0x83,0x2c,0x1a,0x1b,0x6e,0x5a,0xa0,0x52,0x3b,0xd6,0xb3,0x29,0xe3,0x2f,0x84,
    0x53,0xd1,0x00,0xed,0x20,0xfc,0xb1,0x5b,0x6a,0xcb,0xbe,0x39,0x4a,0x4c,0x58,0xcf,
    0xd0,0xef,0xaa,0xfb,0x43,0x4d,0x33,0x85,0x45,0xf9,0x02,0x7f,0x50,0x3c,0x9f,0xa8,
    0x51,0xa3,0x40,0x8f,0x92,0x9d,0x38,0xf5,0xbc,0xb6,0xda,0x21,0x10,0xff,0xf3,0xd2,
    0xcd,0x0c,0x13,0xec,0x5f,0x97,0x44,0x17,0xc4,0xa7,0x7e,0x3d,0x64,0x5d,0x19,0x73,
    0x60,0x81,0x4f,0xdc,0x22,0x2a,0x90,0x88,0x46,0xee,0xb8,0x14,0xde,0x5e,0x0b,0xdb,
    0xe0,0x32,0x3a,0x0a,0x49,0x06,0x24,0x5c,0xc2,0xd3,0xac,0x62,0x91,0x95,0xe4,0x79,
    0xe7,0xc8,0x37,0x6d,0x8d,0xd5,0x4e,0xa9,0x6c,0x56,0xf4,0xea,0x65,0x7a,0xae,0x08,
    0xba,0x78,0x25,0x2e,0x1c,0xa6,0xb4,0xc6,0xe8,0xdd,0x74,0x1f,0x4b,0xbd,0x8b,0x8a,
    0x70,0x3e,0xb5,0x66,0x48,0x03,0xf6,0x0e,0x61,0x35,0x57,0xb9,0x86,0xc1,0x1d,0x9e,
    0xe1,0xf8,0x98,0x11,0x69,0xd9,0x8e,0x94,0x9b,0x1e,0x87,0xe9,0xce,0x55,0x28,0xdf,
    0x8c,0xa1,0x89,0x0d,0xbf,0xe6,0x42,0x68,0x41,0x99,0x2d,0x0f,0xb0,0x54,0xbb,0x16,
  ]);
  const RCON = [0x00, 0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40];
  const xtime = (a) => ((a << 1) ^ ((a & 0x80) ? 0x1b : 0)) & 0xff;

  function aesExpand(key) {
    const rk = new Uint8Array(240);
    rk.set(key);
    let r = 1, i = 32;
    while (i < 240) {
      let t0 = rk[i - 4], t1 = rk[i - 3], t2 = rk[i - 2], t3 = rk[i - 1];
      if (i % 32 === 0) {
        const tmp = t0;
        t0 = SBOX[t1] ^ RCON[r++]; t1 = SBOX[t2]; t2 = SBOX[t3]; t3 = SBOX[tmp];
      } else if (i % 32 === 16) {
        t0 = SBOX[t0]; t1 = SBOX[t1]; t2 = SBOX[t2]; t3 = SBOX[t3];
      }
      rk[i] = rk[i - 32] ^ t0; rk[i + 1] = rk[i - 31] ^ t1;
      rk[i + 2] = rk[i - 30] ^ t2; rk[i + 3] = rk[i - 29] ^ t3;
      i += 4;
    }
    return rk;
  }

  function aesBlock(rk, inp, out) {
    const s = new Uint8Array(16);
    for (let i = 0; i < 16; i++) s[i] = inp[i] ^ rk[i];
    for (let rd = 1; rd <= 14; rd++) {
      const b0 = SBOX[s[0]], b1 = SBOX[s[5]], b2 = SBOX[s[10]], b3 = SBOX[s[15]];
      const b4 = SBOX[s[4]], b5 = SBOX[s[9]], b6 = SBOX[s[14]], b7 = SBOX[s[3]];
      const b8 = SBOX[s[8]], b9 = SBOX[s[13]], b10 = SBOX[s[2]], b11 = SBOX[s[7]];
      const b12 = SBOX[s[12]], b13 = SBOX[s[1]], b14 = SBOX[s[6]], b15 = SBOX[s[11]];
      const o = rd * 16;
      if (rd < 14) {
        const mix = (c, x0, x1, x2, x3) => {
          const t = x0 ^ x1 ^ x2 ^ x3;
          s[c] = (x0 ^ t ^ xtime(x0 ^ x1)) ^ rk[o + c];
          s[c + 1] = (x1 ^ t ^ xtime(x1 ^ x2)) ^ rk[o + c + 1];
          s[c + 2] = (x2 ^ t ^ xtime(x2 ^ x3)) ^ rk[o + c + 2];
          s[c + 3] = (x3 ^ t ^ xtime(x3 ^ x0)) ^ rk[o + c + 3];
        };
        mix(0, b0, b1, b2, b3); mix(4, b4, b5, b6, b7);
        mix(8, b8, b9, b10, b11); mix(12, b12, b13, b14, b15);
      } else {
        out[0] = b0 ^ rk[o]; out[1] = b1 ^ rk[o + 1]; out[2] = b2 ^ rk[o + 2]; out[3] = b3 ^ rk[o + 3];
        out[4] = b4 ^ rk[o + 4]; out[5] = b5 ^ rk[o + 5]; out[6] = b6 ^ rk[o + 6]; out[7] = b7 ^ rk[o + 7];
        out[8] = b8 ^ rk[o + 8]; out[9] = b9 ^ rk[o + 9]; out[10] = b10 ^ rk[o + 10]; out[11] = b11 ^ rk[o + 11];
        out[12] = b12 ^ rk[o + 12]; out[13] = b13 ^ rk[o + 13]; out[14] = b14 ^ rk[o + 14]; out[15] = b15 ^ rk[o + 15];
      }
    }
  }

  function gfMul(x, h) {
    const z = new Uint8Array(16), v = new Uint8Array(h);
    for (let i = 0; i < 128; i++) {
      if (x[i >> 3] & (0x80 >> (i & 7))) for (let j = 0; j < 16; j++) z[j] ^= v[j];
      const lsb = v[15] & 1;
      for (let j = 15; j > 0; j--) v[j] = (v[j] >> 1) | ((v[j - 1] & 1) << 7);
      v[0] = (v[0] >> 1) ^ (lsb ? 0xe1 : 0);
    }
    x.set(z);
  }

  function ghashJs(h, aad, ct) {
    const y = new Uint8Array(16);
    const feed = (d) => {
      for (let o = 0; o < d.length; o += 16) {
        const end = Math.min(o + 16, d.length);
        for (let i = o; i < end; i++) y[i - o] ^= d[i];
        gfMul(y, h);
      }
    };
    feed(aad); feed(ct);
    const lb = new Uint8Array(16);
    const aBits = aad.length * 8, cBits = ct.length * 8;
    lb[4] = (aBits >>> 24) & 0xff; lb[5] = (aBits >>> 16) & 0xff; lb[6] = (aBits >>> 8) & 0xff; lb[7] = aBits & 0xff;
    lb[12] = (cBits >>> 24) & 0xff; lb[13] = (cBits >>> 16) & 0xff; lb[14] = (cBits >>> 8) & 0xff; lb[15] = cBits & 0xff;
    for (let i = 0; i < 16; i++) y[i] ^= lb[i];
    gfMul(y, h);
    return y;
  }

  function inc32(c) {
    for (let i = 15; i >= 12; i--) {
      c[i] = (c[i] + 1) & 0xff;
      if (c[i] !== 0) break;
    }
  }

  function gcmEncryptJs(key, iv, plain, aad) {
    const rk = aesExpand(key), h = new Uint8Array(16);
    aesBlock(rk, new Uint8Array(16), h);
    const j0 = new Uint8Array(16); j0.set(iv, 0); j0[15] = 1;
    const ctr = new Uint8Array(j0), ks = new Uint8Array(16), ct = new Uint8Array(plain.length);
    for (let o = 0; o < plain.length; o += 16) {
      inc32(ctr); aesBlock(rk, ctr, ks);
      const end = Math.min(o + 16, plain.length);
      for (let i = o; i < end; i++) ct[i] = plain[i] ^ ks[i - o];
    }
    const s = ghashJs(h, aad, ct), mask = new Uint8Array(16), tag = new Uint8Array(16);
    aesBlock(rk, j0, mask);
    for (let i = 0; i < 16; i++) tag[i] = s[i] ^ mask[i];
    return { ciphertext: ct, tag };
  }

  function gcmDecryptJs(key, iv, ct, tag, aad) {
    const rk = aesExpand(key), h = new Uint8Array(16);
    aesBlock(rk, new Uint8Array(16), h);
    const j0 = new Uint8Array(16); j0.set(iv, 0); j0[15] = 1;
    const s = ghashJs(h, aad, ct), mask = new Uint8Array(16);
    aesBlock(rk, j0, mask);
    let diff = 0;
    for (let i = 0; i < 16; i++) diff |= (s[i] ^ mask[i]) ^ tag[i];
    if (diff !== 0) return null;
    const ctr = new Uint8Array(j0), ks = new Uint8Array(16), plain = new Uint8Array(ct.length);
    for (let o = 0; o < ct.length; o += 16) {
      inc32(ctr); aesBlock(rk, ctr, ks);
      const end = Math.min(o + 16, ct.length);
      for (let i = o; i < end; i++) plain[i] = ct[i] ^ ks[i - o];
    }
    return plain;
  }

  // ============================================================== Envelope API
  async function sealRaw(passBytes, salt, iv, iterations, plainBytes, forceJs) {
    if (!forceJs && nodeCrypto) {
      const key = nodeCrypto.pbkdf2Sync(passBytes, salt, iterations, 32, 'sha256');
      const c = nodeCrypto.createCipheriv('aes-256-gcm', key, iv);
      c.setAAD(AAD_BYTES);
      const ct = Buffer.concat([c.update(plainBytes), c.final()]);
      return { ciphertext: new Uint8Array(ct), tag: new Uint8Array(c.getAuthTag()) };
    }
    if (!forceJs && root.crypto && root.crypto.subtle) {
      const baseKey = await root.crypto.subtle.importKey('raw', passBytes, 'PBKDF2', false, ['deriveKey']);
      const aesKey = await root.crypto.subtle.deriveKey(
        { name: 'PBKDF2', salt, iterations, hash: 'SHA-256' },
        baseKey,
        { name: 'AES-GCM', length: 256 },
        false,
        ['encrypt']
      );
      const buf = new Uint8Array(await root.crypto.subtle.encrypt(
        { name: 'AES-GCM', iv, additionalData: AAD_BYTES, tagLength: 128 },
        aesKey,
        plainBytes
      ));
      return { ciphertext: buf.subarray(0, buf.length - 16), tag: buf.subarray(buf.length - 16) };
    }
    const key = pbkdf2Js(passBytes, salt, iterations, 32);
    return gcmEncryptJs(key, iv, plainBytes, AAD_BYTES);
  }

  async function openRaw(passBytes, salt, iv, iterations, ciphertext, tag, forceJs) {
    if (!forceJs && nodeCrypto) {
      const key = nodeCrypto.pbkdf2Sync(passBytes, salt, iterations, 32, 'sha256');
      try {
        const d = nodeCrypto.createDecipheriv('aes-256-gcm', key, iv);
        d.setAAD(AAD_BYTES);
        d.setAuthTag(tag);
        return new Uint8Array(Buffer.concat([d.update(ciphertext), d.final()]));
      } catch (_) {
        return null;
      }
    }
    if (!forceJs && root.crypto && root.crypto.subtle) {
      const baseKey = await root.crypto.subtle.importKey('raw', passBytes, 'PBKDF2', false, ['deriveKey']);
      const aesKey = await root.crypto.subtle.deriveKey(
        { name: 'PBKDF2', salt, iterations, hash: 'SHA-256' },
        baseKey,
        { name: 'AES-GCM', length: 256 },
        false,
        ['decrypt']
      );
      const combined = new Uint8Array(ciphertext.length + tag.length);
      combined.set(ciphertext, 0);
      combined.set(tag, ciphertext.length);
      try {
        return new Uint8Array(await root.crypto.subtle.decrypt(
          { name: 'AES-GCM', iv, additionalData: AAD_BYTES, tagLength: 128 },
          aesKey,
          combined
        ));
      } catch (_) {
        return null;
      }
    }
    const key = pbkdf2Js(passBytes, salt, iterations, 32);
    return gcmDecryptJs(key, iv, ciphertext, tag, AAD_BYTES);
  }

  async function encryptBackup(plaintext, password, opts) {
    const o = opts || {};
    if (typeof plaintext !== 'string') throw makeError('備份內容不是文字', 'corrupted');
    if (typeof password !== 'string' || password.length < MIN_PASSWORD_LENGTH) {
      throw makeError('請輸入至少 ' + MIN_PASSWORD_LENGTH + ' 個字元的備份密碼', 'invalidPassword');
    }
    const iterations = o.iterations == null ? DEFAULT_ITERATIONS : o.iterations;
    if (!Number.isInteger(iterations) || iterations < MIN_ITERATIONS || iterations > MAX_ITERATIONS) {
      throw makeError('加密迭代次數超出允許範圍', 'unsupported');
    }
    const plainBytes = enc.encode(plaintext);
    if (plainBytes.length > MAX_BYTES) throw makeError('備份超過 20 MB', 'corrupted');
    const salt = o.salt ? new Uint8Array(o.salt) : randomBytes(16);
    const iv = o.iv ? new Uint8Array(o.iv) : randomBytes(12);
    if (salt.length !== 16 || iv.length !== 12) throw makeError('加密參數長度不正確', 'corrupted');
    const sealed = await sealRaw(enc.encode(password), salt, iv, iterations, plainBytes, !!o.forceJs);
    return JSON.stringify({
      format: FORMAT,
      schema: SCHEMA,
      createdAt: (o.now || new Date()).toISOString(),
      kdf: KDF,
      iterations,
      cipher: CIPHER,
      salt: toBase64(salt),
      iv: toBase64(iv),
      ciphertext: toBase64(sealed.ciphertext),
      tag: toBase64(sealed.tag),
    }, null, 2);
  }

  async function decryptBackup(encryptedJson, password, opts) {
    const o = opts || {};
    if (typeof encryptedJson !== 'string') throw makeError('加密備份不是有效的文字', 'corrupted');
    if (enc.encode(encryptedJson).length > MAX_BYTES * 2) throw makeError('備份超過 20 MB', 'corrupted');
    if (typeof password !== 'string' || !password.length) throw makeError('請輸入備份密碼', 'invalidPassword');
    let raw;
    try { raw = JSON.parse(encryptedJson.replace(/^\uFEFF/, '')); } catch (_) {
      throw makeError('加密備份不是有效的 JSON 或檔案已損毀', 'corrupted');
    }
    if (!raw || typeof raw !== 'object' || raw.format !== FORMAT) {
      throw makeError('不是有效的加密備份格式', 'corrupted');
    }
    if (raw.schema !== SCHEMA || raw.kdf !== KDF || raw.cipher !== CIPHER) {
      throw makeError('不支援的加密備份版本或演算法', 'unsupported');
    }
    if (!Number.isInteger(raw.iterations) || raw.iterations < MIN_ITERATIONS || raw.iterations > MAX_ITERATIONS) {
      throw makeError('加密備份參數不正確或不受支援', 'unsupported');
    }
    const salt = fromBase64(raw.salt);
    const iv = fromBase64(raw.iv);
    const ciphertext = fromBase64(raw.ciphertext);
    const tag = fromBase64(raw.tag);
    if (salt.length < 8 || salt.length > 64 || iv.length !== 12 || tag.length !== 16 || ciphertext.length > MAX_BYTES) {
      throw makeError('加密備份欄位損毀或不完整', 'corrupted');
    }
    const plainBytes = await openRaw(enc.encode(password), salt, iv, raw.iterations, ciphertext, tag, !!o.forceJs);
    if (!plainBytes) throw makeError('密碼不正確或備份檔已損毀', 'wrongPassword');
    try {
      return dec.decode(plainBytes);
    } catch (_) {
      throw makeError('解密後的備份內容已損毀', 'corrupted');
    }
  }

  const api = {
    FORMAT, SCHEMA, KDF, CIPHER, DEFAULT_ITERATIONS, MIN_PASSWORD_LENGTH,
    isEncrypted, encryptBackup, decryptBackup,
    _raw: { sha256Js, pbkdf2Js, gcmEncryptJs, gcmDecryptJs },
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  else root.ZiweiBackupCrypto = api;
}(typeof globalThis !== 'undefined' ? globalThis : this));
