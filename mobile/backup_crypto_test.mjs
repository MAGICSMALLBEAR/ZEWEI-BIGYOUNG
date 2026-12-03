// 密碼加密備份測試（AES-256-GCM + PBKDF2-HMAC-SHA256，含 Node / Pure-JS 與 Dart 跨端向量互通）
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const C = require('./backup_crypto.js');
const B = require('./backup.js');

// 0. RFC 6070 PBKDF2-HMAC-SHA256（含 >64 bytes 長密碼）與 NIST SP 800-38D AES-256-GCM 向量（Pure-JS 路徑）
const toHex = (u) => Buffer.from(u).toString('hex');
const fromHex = (h) => new Uint8Array(Buffer.from(h, 'hex'));
assert.equal(toHex(C._raw.sha256Js(Buffer.from('abc'))), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
for (const [p, s, it, want] of [
  ['password', 'salt', 1, '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b'],
  ['password', 'salt', 2, 'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43'],
  ['password', 'salt', 4096, 'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a'],
  ['passwordPASSWORDpassword', 'saltSALTsaltSALTsaltSALTsaltSALTsalt', 4096, '348c89dbcbd32b2f32d814b8116e84cf2b17347ebc1800181c4e2a1fb8dd53e1'],
  ['A'.repeat(80), 'long-salt-123456', 2, 'ecda3eb673fdab40ed40fbaa6e3573ae1661e0ecfae2c5e1aae7b6e238fb4ceb'],
]) {
  assert.equal(toHex(C._raw.pbkdf2Js(Buffer.from(p), Buffer.from(s), it, 32)), want, `PBKDF2 len=${p.length} it=${it}`);
}
for (const [name, kHex, ivHex, ptHex, aadHex, wantCt, wantTag] of [
  ['TC13', '00'.repeat(32), '00'.repeat(12), '', '', '', '530f8afbc74536b9a963b4f1c4cb738b'],
  ['TC14', '00'.repeat(32), '00'.repeat(12), '00'.repeat(16), '', 'cea7403d4d606b6e074ec5d3baf39d18', 'd0d1c8a799996bf0265b98b5d48ab919'],
  ['TC15', 'feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308', 'cafebabefacedbaddecaf888',
    'd9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b391aafd255',
    '', '522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662898015ad', 'b094dac5d93471bdec1a502270e3cc6c'],
  ['TC16', 'feffe9928665731c6d6a8f9467308308feffe9928665731c6d6a8f9467308308', 'cafebabefacedbaddecaf888',
    'd9313225f88406e5a55909c5aff5269a86a7a9531534f7da2e4c303d8a318a721c3c0c95956809532fcf0e2449a6b525b16aedf5aa0de657ba637b39',
    'feedfacedeadbeeffeedfacedeadbeefabaddad2',
    '522dc1f099567d07f47f37a32a84427d643a8cdcbfe5c0c97598a2bd2555d1aa8cb08e48590dbb3da7b08b1056828838c5f61e6393ba7a0abcc9f662', '76fc6ece0f4e1768cddf8853bb2d551b'],
]) {
  const k = fromHex(kHex), iv = fromHex(ivHex), pt = fromHex(ptHex), aad = fromHex(aadHex);
  const sealed = C._raw.gcmEncryptJs(k, iv, pt, aad);
  assert.equal(toHex(sealed.ciphertext), wantCt, name + ' ct');
  assert.equal(toHex(sealed.tag), wantTag, name + ' tag');
  const opened = C._raw.gcmDecryptJs(k, iv, sealed.ciphertext, sealed.tag, aad);
  assert.ok(opened && toHex(opened) === ptHex, name + ' decrypt');
  if (aad.length) {
    const badAad = new Uint8Array(aad); badAad[0] ^= 1;
    assert.equal(C._raw.gcmDecryptJs(k, iv, sealed.ciphertext, sealed.tag, badAad), null, name + ' bad aad');
  }
}

// 1. 固定跨端向量（與 flutter_app/test/backup_crypto_test.dart 完全一致）
const samplePlain = JSON.stringify({
  format: 'tw.dageng.ziwei.backup',
  schema: 1,
  data: { records: [{ name: '測試繁中命盤', date: '1990-07-12' }] },
});
const salt = new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]);
const iv = new Uint8Array([21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32]);
const expectedCt = 'tIAvtCmuhw9weby1SS4wP/7RGxD5izrF4S2pJJx+3ZF2oLrZt19Ii6xEjB52OhPxtD23oHcTntSfwHdwTDpYnNVREM1iTSGzi7bCGSMFIQy1blb1jquNqiP0mmmDyVUmtuPF0//pdyzlUnzweMtQT9hY8DNL';
const expectedTag = 'qp0phpv2pBjFmat3VVb5fA==';

const encNode = await C.encryptBackup(samplePlain, 'Pass1234!', {
  iterations: 100000, salt, iv, now: new Date('2026-11-19T00:00:00Z'),
});
const encJs = await C.encryptBackup(samplePlain, 'Pass1234!', {
  iterations: 100000, salt, iv, now: new Date('2026-11-19T00:00:00Z'), forceJs: true,
});
assert.equal(encNode, encJs, 'Node OpenSSL 與 Pure-JS 輸出須完全一致');
const parsedEnv = JSON.parse(encNode);
assert.equal(parsedEnv.ciphertext, expectedCt, '密文需符合 Dart 跨端向量');
assert.equal(parsedEnv.tag, expectedTag, '認證標籤需符合 Dart 跨端向量');
assert.equal(C.isEncrypted(encNode), true);
assert.equal(C.isEncrypted(samplePlain), false);
assert.equal(C.isEncrypted('{broken'), false);

// 2. 雙向解密互通（Node <-> Pure-JS）
assert.equal(await C.decryptBackup(encNode, 'Pass1234!', { forceJs: true }), samplePlain);
assert.equal(await C.decryptBackup(encJs, 'Pass1234!'), samplePlain);

// 3. 完整 App 備份檔往返測試
const appBackupText = fs.readFileSync(new URL('../app/fixtures/app_backup.json', import.meta.url), 'utf8');
const encFull = await C.encryptBackup(appBackupText, '中文密碼#2026', { iterations: 10000 });
assert.equal(C.isEncrypted(encFull), true);
assert.equal(encFull.includes('1990-07-12'), false, '加密後不可殘留明文生日');
const decFull = await C.decryptBackup(encFull, '中文密碼#2026');
const parsedFull = B.parseBackup(decFull);
assert.equal(parsedFull.kind, 'full');
assert.ok(parsedFull.records.length > 0);

// 4. 錯誤密碼與竄改／損毀檢查（新加密要求 >= 8 字且預設 300,000 次，舊 4 字＋100,000 次仍可解密）
await assert.rejects(() => C.encryptBackup(samplePlain, '1234567'), /至少 8 個字元/);
const defEnc = await C.encryptBackup('{"v":300}', 'ValidPass88', { forceJs: true });
assert.equal(JSON.parse(defEnc).iterations, 300000);
assert.equal(await C.decryptBackup(defEnc, 'ValidPass88'), '{"v":300}');
{
  const s = new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]);
  const iv0 = new Uint8Array([21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32]);
  const k0 = C._raw.pbkdf2Js(Buffer.from('abcd'), s, 100000, 32);
  const sealed0 = C._raw.gcmEncryptJs(k0, iv0, Buffer.from('{"legacy":true}'), Buffer.from(C.FORMAT + ':1'));
  const legacyEnv = JSON.stringify({
    format: C.FORMAT, schema: 1, kdf: C.KDF, iterations: 100000, cipher: C.CIPHER,
    salt: Buffer.from(s).toString('base64'), iv: Buffer.from(iv0).toString('base64'),
    ciphertext: Buffer.from(sealed0.ciphertext).toString('base64'), tag: Buffer.from(sealed0.tag).toString('base64'),
  });
  assert.equal(await C.decryptBackup(legacyEnv, 'abcd', { forceJs: true }), '{"legacy":true}');
}
await assert.rejects(() => C.decryptBackup(encNode, 'WrongPass!'), (e) => e.kind === 'wrongPassword' && /密碼不正確/.test(e.message));
await assert.rejects(() => C.decryptBackup(encNode, 'WrongPass!', { forceJs: true }), (e) => e.kind === 'wrongPassword');

// 竄改密文一個位元
const tamperedCt = JSON.parse(encNode);
const ctBytes = Buffer.from(tamperedCt.ciphertext, 'base64');
ctBytes[0] ^= 0x01;
tamperedCt.ciphertext = ctBytes.toString('base64');
await assert.rejects(() => C.decryptBackup(JSON.stringify(tamperedCt), 'Pass1234!'), (e) => e.kind === 'wrongPassword');

// 竄改標籤一個位元
const tamperedTag = JSON.parse(encNode);
const tagBytes = Buffer.from(tamperedTag.tag, 'base64');
tagBytes[15] ^= 0x80;
tamperedTag.tag = tagBytes.toString('base64');
await assert.rejects(() => C.decryptBackup(JSON.stringify(tamperedTag), 'Pass1234!', { forceJs: true }), (e) => e.kind === 'wrongPassword');

// 損毀與不支援版本
await assert.rejects(() => C.decryptBackup('{broken', 'Pass1234!'), (e) => e.kind === 'corrupted');
const badSchema = { ...JSON.parse(encNode), schema: 99 };
await assert.rejects(() => C.decryptBackup(JSON.stringify(badSchema), 'Pass1234!'), (e) => e.kind === 'unsupported');
const badIter = { ...JSON.parse(encNode), iterations: 5 };
await assert.rejects(() => C.decryptBackup(JSON.stringify(badIter), 'Pass1234!'), (e) => e.kind === 'unsupported');
const badB64 = { ...JSON.parse(encNode), iv: '!!!not-base64!!!' };
await assert.rejects(() => C.decryptBackup(JSON.stringify(badB64), 'Pass1234!'), (e) => e.kind === 'corrupted');

console.log('PASS backup_crypto_test (AES-256-GCM + PBKDF2-SHA256 跨端向量與錯誤處理)');
