/**
 * 把分享圖的繪製指令 dump 成 JSON，供 Python 端預覽（不需要 canvas）。
 * 用法: node dump_ops.mjs > ops.json
 */
import { writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
global.window = globalThis;
const Z = require('./ziwei.js');
global.Ziwei = Z;
const Share = require('./share.js');

const chart = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h: 4, mi: 56 }, '男');
const built = Share.buildOps(chart, Z.overlay(chart, 2026), 1080, Z.ZHI);
writeFileSync(new URL('../docs/ops.json', import.meta.url), JSON.stringify(built), 'utf8');
console.log('docs/ops.json', built.ops.length, 'ops');
