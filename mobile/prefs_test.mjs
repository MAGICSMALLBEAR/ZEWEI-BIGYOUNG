// 顯示設定：宮名切換、中宮各行、版面解析，與 Flutter 版對跑
// （app/fixtures/prefs.json 由 flutter_app/tool/export_prefs.dart 產生）
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Z = require('./ziwei.js');
const B = require('./bazi.js')(Z);
const P = require('./prefs.js');
const center = P.make({ Z, B, Shensha: require('./shensha.js'), Tools: require('./tools.js') });
const DATA = JSON.parse(readFileSync(new URL('../app/fixtures/prefs.json', import.meta.url), 'utf8'));

const fails = [];
let n = 0;
const eq = (got, want, tag) => { n++; if (JSON.stringify(got) !== JSON.stringify(want)) fails.push(tag + '：' + JSON.stringify(got) + ' ≠ ' + JSON.stringify(want)); };

for (const c of DATA.naming) {
  P.applyNaming(c.settings);
  for (const [k, v] of Object.entries(c.pn)) eq(P.pn(k), v, 'pn ' + JSON.stringify(c.settings) + ' ' + k);
  for (const [k, v] of Object.entries(c.text)) eq(P.palaceText(k), v, 'text ' + JSON.stringify(c.settings) + ' ' + k);
}

const all = Object.keys(P.CENTER_ITEMS).map((id) => ({ id, on: true }));
for (const c of DATA.center) {
  P.applyNaming(c.naming);
  const [y, m, d, h, mi, g] = c.input;
  const chart = Z.chartFromSolar({ y, m, d, h, mi }, g);
  const lines = center.centerLines({
    chart, ov: Z.overlay(chart, y + 40), privacy: c.privacy, ageOnly: !!c.ageOnly,
    record: { name: '王同學', relationship: '朋友', category: '測試', centerNote: '{姓名}{關係}・{虛歲}歲 {未知}' },
    sharedText: '{分類} {流年}{流年干支} {大限} {命宮}{身宮} {局數}{性別}{年干支} {今天}',
    today: new Date(2026, 10, 12),
  }, all);
  eq(lines.map((l) => [l.kind, l.label, l.value]), c.lines, 'center ' + c.input.join(' ') + (c.privacy ? ' 隱私' : '') + (c.ageOnly ? ' 只顯示歲數' : '') + ' ' + c.naming.palaceFriend);
}
P.applyNaming({});

for (const c of DATA.layout) {
  eq(P.centerLayoutOf(c.raw).map((i) => [i.id, i.on]), c.items, 'layout ' + JSON.stringify(c.raw));
}

// 飛化總表：與 Flutter FlyingTable 對跑
const T = require('./tools.js');
for (const c of DATA.table) {
  const [y, m, d, h, mi, g] = c.input;
  const chart = Z.chartFromSolar({ y, m, d, h, mi }, g);
  const t = P.flyingTable(chart, T.flyingFrom);
  const tag = 'table ' + c.input.join(' ');
  eq(t.order, c.order, tag + ' order');
  eq(t.out.map((row) => row.map((x) => [x.target, x.hua, x.star])), c.out, tag + ' out');
  eq(Array.from({ length: 12 }, (_, i) => P.HUA_ORDER.map((hua) => t.count(i, hua))), c.count, tag + ' count');
  eq(Array.from({ length: 12 }, (_, i) => t.birthHua(i)), c.birth, tag + ' birth');
  eq(t.mostHit('忌'), c.mostJi, tag + ' 忌');
  eq(t.mostHit('祿'), c.mostLu, tag + ' 祿');
  eq(Array.from({ length: 12 }, (_, i) => t.clashCount(i)), c.clashCount, tag + ' clashCount');
  eq(t.mostClashed(), c.mostClashed, tag + ' mostClashed');
  eq(T.birthSelfReactions(chart).map((r) => [r.palace, r.kind, r.birthStar, r.birthHua, r.selfHua.star, r.selfHua.hua, r.selfHua.centripetal]), c.reactions, tag + ' reactions');
  eq(T.selfHuaChains(chart).map((ch) => ({ group: ch.group, items: ch.items.map((s) => [s.palace, s.hua, s.centripetal]) })), c.chains, tag + ' chains');
  const ly = T.laiyinDetail(chart);
  eq({ palace: ly.palace, opp: ly.oppositePalace, qishu: ly.qishuPalace, stars: ly.birthStars.map((s) => [s.star, s.hua, s.yinYang]) }, c.laiyin, tag + ' laiyin');
  eq(Array.from({ length: 12 }, (_, i) => {
    const h = T.heluoAndAnheOf(chart, i);
    return {
      heluo: h.heluoPartner,
      anhe: h.anhePartner,
      heluoLinks: h.heluoLinks.map((m) => [m.source, m.target, m.hua, m.star]),
      anheLinks: h.anheLinks.map((m) => [m.source, m.target, m.hua, m.star]),
      shared: h.sharedTargets.length,
    };
  }), c.heluoAnhe, tag + ' heluoAnhe');
  const layers = [['本命', null], ['大限', Z.decadeOf(chart, 25)], ['流年', Z.yearPeriod(chart, 2025)]];
  eq(T.periodFlyingFrom(chart, 0, layers).map((pm) => ({
    hua: pm.mark.hua,
    target: pm.mark.target,
    targetRoles: pm.targetRoles.map((r) => r.palaceName),
    clashRoles: pm.clashRoles.map((r) => r.palaceName),
  })), c.periodFly, tag + ' periodFly');
  if (c.faxiang) {
    eq(T.faxiangOf(chart).map((x) => ({
      palace: x.palace,
      hua: x.selfHua[1],
      birthPalace: x.birthPalace,
      birthStar: x.birthStar,
      relType: x.relationType,
    })), c.faxiang, tag + ' faxiang');
  }
  if (c.specialJi) {
    eq(T.scanSpecialJiPatterns(chart).map((x) => ({
      name: x.name,
      auspicious: x.isAuspicious,
      source: x.sourcePalace,
      target: x.targetPalace,
    })), c.specialJi, tag + ' specialJi');
  }
  if (c.matrix) {
    const m = T.evaluateInternalExternalMatrix(chart);
    eq({
      inToIn: m.inToIn.total,
      inToOut: m.inToOut.total,
      outToIn: m.outToIn.total,
      outToOut: m.outToOut.total,
      netBenefit: m.netBenefit,
      lossRisk: m.lossRisk,
      archetype: m.archetype,
    }, c.matrix, tag + ' matrix');
  }
  if (c.collision) {
    const col = T.scanCollisionRadar(chart, layers[1][1], layers[2][1]);
    eq({
      dangerCount: col.dangerCount,
      auspiciousCount: col.auspiciousCount,
      items: col.items.map((it) => ({
        kind: it.kind,
        danger: it.isDanger,
        palaces: it.palaces,
        stars: it.stars,
      })),
    }, c.collision, tag + ' collision');
  }
  if (c.taiji) {
    const t = T.rotateTaiji(chart, (chart.mingIndex - 1 + 12) % 12);
    eq({
      baseIndex: t.baseIndex,
      roleLabel: t.roleLabel,
      palaces: t.palaces.map((p) => ({
        index: p.index,
        taijiName: p.taijiName,
        stars: p.mainStars,
      })),
    }, c.taiji, tag + ' taiji');
  }
}

// 箭頭樣式：與 Dart ArrowStyle.fromJson 相同的規則
{
  const def = P.arrowStyleOf(null);
  eq(def, P.arrowStyleOf('oops'), 'arrow 壞值');
  eq(P.arrowPresetName(def), '經典', 'arrow 預設樣式組');
  eq(P.isDefaultArrow(def), true, 'arrow isDefault');
  const s = P.arrowStyleOf({ width: 3.4, head: 'triangle', curved: false, halo: false, colors: { '忌': 0xFFB3121B, '祿': 'red' } });
  eq([s.width, s.head, s.curved, s.halo, s.colors['忌'], s.colors['祿']], [3.4, 'triangle', false, false, 0xFFB3121B, 0xFF107C41], 'arrow 部分自訂');
  eq(P.arrowStyleOf({ width: 99, head: 'star', curved: 'yes' }), def, 'arrow 壞值欄位');
  const simple = P.withPreset(s, '簡約');
  eq([P.arrowPresetName(simple), simple.colors['忌']], ['簡約', 0xFFB3121B], 'arrow 換樣式組保留顏色');
  eq(P.cssColor(0xFF107C41), '#107c41', 'arrow 色碼');
  eq(P.HUA_PALETTE[0], P.DEFAULT_HUA_COLORS['祿'], 'arrow 色票第一個為祿預設');
}

// 自化微徽章風格與符號測試
{
  eq(P.selfHuaBadgeStyleOf(null), 'classic', '自化風格預設 classic');
  eq(P.selfHuaBadgeStyleOf({ selfHuaBadgeStyle: 'circle' }), 'circle', '自化風格 circle');
  eq(P.selfHuaBadgeStyleOf({ selfHuaBadgeStyle: 'unknown' }), 'classic', '自化風格未知值退回 classic');
  eq(P.selfHuaSymbol(true, 'classic'), '向', '向心 classic');
  eq(P.selfHuaSymbol(false, 'classic'), '↻', '離心 classic');
  eq(P.selfHuaSymbol(true, 'circle'), '⇥', '向心 circle');
  eq(P.selfHuaSymbol(false, 'circle'), '↺', '離心 circle');
  eq(P.selfHuaSymbol(true, 'arrow'), '➔', '向心 arrow');
  eq(P.selfHuaSymbol(false, 'arrow'), '⟳', '離心 arrow');
  eq(P.selfHuaSymbol(true, 'badge'), '向', '向心 badge');
  eq(P.selfHuaSymbol(false, 'badge'), '離', '離心 badge');
}

if (fails.length) {
  console.log('FAIL 顯示設定 ' + fails.length + ' 項不一致');
  fails.slice(0, 12).forEach((f) => console.log('  ', f));
  process.exit(1);
}
console.log('PASS 宮名切換／中宮顯示／版面解析／飛化總表／箭頭樣式 ' + n + ' 項與 Flutter 版一致');
