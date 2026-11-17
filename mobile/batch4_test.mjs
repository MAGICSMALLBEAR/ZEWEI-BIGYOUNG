// 第四批進階功能測試：合盤進階、擇日進階（避沖與大限流年連動）、定盤外貌與專項檢查
import assert from 'node:assert';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const makeExtra = require('./extra.js');
const R = require('./zeri.js');

const X = makeExtra(Z);

const meBirth = { y: 1990, m: 7, d: 12, h: 4, mi: 56 };
const otBirth = { y: 1992, m: 3, d: 18, h: 14, mi: 20 };
const me = Z.chartFromSolar(meBirth, '男');
const other = Z.chartFromSolar(otBirth, '女');

// 1. 合盤進階（與 Python/Dart 對拍同一盤組）
const deep = X.synastryDeep(me, other, 2026);
assert.strictEqual(deep.aToB.length, 6);
assert.strictEqual(deep.bToA.length, 6);
assert(deep.aToB.every((r) => r.items.some((it) => it.hua === '忌' && it.clashPalace)));
assert.strictEqual(deep.decadeSync.year, 2026);
assert.strictEqual(deep.decadeSync.me.palace, '田宅');
assert.strictEqual(deep.decadeSync.other.palace, '子女');
assert.strictEqual(deep.compositeScore, 74);

// 2. 擇日進階 vs 預設（與 Python/Dart 對拍）
const plain = R.range(me, 'contract', 2026, 11, 10, 15);
const adv = R.range(me, 'contract', 2026, 11, 10, 15, { advanced: true });
assert.strictEqual(plain.length, 15);
assert.strictEqual(adv.length, 15);
assert.strictEqual(adv[0].score, -6);
const keys = ['避沖', '合太歲', '三合日', '日柱六合', '連動', '警示'];
assert(plain.every((d) => d.reasons.every((r) => !keys.some((k) => r.includes(k)))));
assert(adv.some((d) => d.reasons.some((r) => keys.some((k) => r.includes(k)))));

// 3. 晚子時設定（「隔日」vs「當日」）應連動影響擇日出生日支避沖與六合
const lateBirth = { y: 1990, m: 7, d: 12, h: 23, mi: 30 };
const cNext = Z.chartFromSolar(lateBirth, '男', { lateZi: '隔日' });
const cSame = Z.chartFromSolar(lateBirth, '男', { lateZi: '當日' });
const advNext = R.range(cNext, 'contract', 2026, 11, 10, 15, { advanced: true });
const advSame = R.range(cSame, 'contract', 2026, 11, 10, 15, { advanced: true });
assert(advNext[9].reasons.includes('避沖：當日酉沖出生日支卯 -2'));
assert(advNext[10].reasons.includes('日柱六合：當日戌與出生日支卯六合 +1'));
assert(advSame[8].reasons.includes('避沖：當日申沖出生日支寅 -2'));
assert(advSame[11].reasons.includes('日柱六合：當日亥與出生日支寅六合 +1'));

// 4. 定盤外貌與專項規則檢查 + 多維特徵選項評估
assert.strictEqual(X.RECTIFY_TRAIT_OPTIONS.length, 12);
for (const h of [0, 6, 12, 18]) {
  const c = Z.chartFromSolar({ y: 1990, m: 7, d: 12, h, mi: 30 }, '男');
  const prof = X.inspectCandidateProfile(c);
  assert(prof.appearance.summary.includes('體型：'));
  assert(prof.appearance.summary.includes('臉型：'));
  assert(prof.siblingsNote.startsWith('手足：'));
  assert(prof.marriageNote.startsWith('婚姻：'));
  assert(prof.careerNote.startsWith('職業：'));
  const traits = X.evaluateTraits(c, ['body_lean', 'body_solid', 'car_manage']);
  assert.strictEqual(traits.length, 3);
  assert(traits.every((t) => typeof t.ok === 'boolean' && typeof t.rule === 'string' && typeof t.detail === 'string'));
}

console.log(
  `PASS  batch4_mjs  score=${deep.compositeScore} ` +
  `meDec=${deep.decadeSync.me.palace} otDec=${deep.decadeSync.other.palace} ` +
  `zeri_adv0=${adv[0].score}`
);
