// 密碼加密備份測試（AES-256-GCM + PBKDF2-HMAC-SHA256，含 Node / Pure-JS 與 Dart 跨端向量互通）
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const C = require('./backup_crypto.js');
const B = require('./backup.js');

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

// 4. 錯誤密碼與竄改／損毀檢查
await assert.rejects(() => C.encryptBackup(samplePlain, '123'), /至少 4 個字元/);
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
