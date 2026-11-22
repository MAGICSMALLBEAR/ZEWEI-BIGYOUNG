// mobile/companion_test.mjs - 導覽伴侶控制器與浮動氣泡錦囊單元測試
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);

const Companion = require('./companion.js');
const Z = require('./ziwei.js');

let fails = 0;
function assert(cond, msg) {
  if (!cond) {
    console.error('FAIL:', msg);
    fails++;
  }
}

console.log('--- 測試紫微斗數導覽伴侶系統 ---');

// 1. 檢查 7 位角色是否完整登錄
const expectedIds = ['xiaogeng', 'wenqu_cat', 'xuanjia_turtle', 'golden_crow', 'moon_rabbit', 'master_gengyun', 'fortune_fox'];
expectedIds.forEach((id) => {
  assert(Companion.CHARACTERS[id], `角色 ${id} 必須存在於角色檔案中`);
  assert(Companion.CHARACTERS[id].name, `角色 ${id} 必須有中文名稱`);
  assert(Companion.CHARACTERS[id].themeColor, `角色 ${id} 必須有主題配色`);
  assert(Companion.CHARACTERS[id].star, `角色 ${id} 必須有對應象徵星曜`);
});
console.log('✓ 7 位角色核心資料庫驗證通過');

// 2. 測試向量 SVG 繪製（5 種狀態）
const states = ['idle', 'thinking', 'speaking', 'alert', 'happy'];
expectedIds.forEach((id) => {
  states.forEach((st) => {
    const svg = Companion.renderAvatarSvg(id, st, 48);
    assert(svg.startsWith('<svg') && svg.endsWith('</svg>'), `角色 ${id} 狀態 ${st} 必須產出合法 SVG`);
    assert(svg.includes('viewBox="0 0 48 48"'), `SVG 必須有正確的 viewBox 規格`);
  });
});
console.log('✓ 7 角色 × 5 狀態 = 35 款向量 SVG 頭像產生驗證通過');

// 3. 測試宮位錦囊與四化情境觸發
const mockPalaceNormal = { name: '官祿宮', stars: ['天同', '巨門'] };
const mockPalaceJi = { name: '財帛宮', stars: ['武曲', '化忌'] };
const mockPalaceLu = { name: '遷移宮', stars: ['天梁', '化祿'] };

// 3a. 阿龜遇化忌示警
const turtleJiTip = Companion.getPalaceTip('xuanjia_turtle', mockPalaceJi);
assert(turtleJiTip.includes('避坑預警') && turtleJiTip.includes('化忌'), '阿龜遇化忌必須跳出避坑預警');

// 3b. 金烏遇化祿報喜
const crowLuTip = Companion.getPalaceTip('golden_crow', mockPalaceLu);
assert(crowLuTip.includes('金烏報喜') && crowLuTip.includes('化祿'), '金烏遇化祿必須跳出金烏報喜');

// 3c. 耕雲先生拆解因果
const gengyunTip = Companion.getPalaceTip('master_gengyun', mockPalaceNormal);
assert(gengyunTip.includes('耕雲先生拆解') && gengyunTip.includes('官祿'), '耕雲先生必須以理性邏輯拆解宮位');

console.log('✓ 角色宮位錦囊與化忌/化祿情境判定通過');

// 4. 測試命宮主星智能推薦
const testChartCat = { palaces: [{ name: '命宮', stars: ['文曲', '天梁'] }] };
const testChartTurtle = { palaces: [{ name: '命宮', stars: ['武曲', '天府'] }] };
const testChartCrow = { palaces: [{ name: '命宮', stars: ['太陽', '巨門'] }] };
const testChartRabbit = { palaces: [{ name: '命宮', stars: ['太陰', '天同'] }] };
const testChartMaster = { palaces: [{ name: '命宮', stars: ['紫微', '天府'] }] };
const testChartFox = { palaces: [{ name: '命宮', stars: ['貪狼'] }] };

assert(Companion.recommendCompanion(testChartCat) === 'wenqu_cat', '文曲坐命應推薦文曲喵');
assert(Companion.recommendCompanion(testChartTurtle) === 'xuanjia_turtle', '武曲天府坐命應推薦玄甲阿龜');
assert(Companion.recommendCompanion(testChartCrow) === 'golden_crow', '太陽坐命應推薦太陽金烏');
assert(Companion.recommendCompanion(testChartRabbit) === 'moon_rabbit', '太陰坐命應推薦太陰月兔');
assert(Companion.recommendCompanion(testChartMaster) === 'master_gengyun', '紫微坐命應推薦耕雲先生');
assert(Companion.recommendCompanion(testChartFox) === 'fortune_fox', '貪狼坐命應推薦貪狼聚寶狐');

console.log('✓ 命宮主星智能契合推薦驗證通過');

// 5. 控制器狀態機切換
Companion.setCompanion('moon_rabbit');
assert(Companion.activeId === 'moon_rabbit', '切換角色應為 moon_rabbit');
assert(Companion.active.name === '太陰月兔', 'active 角色物件應對應太陰月兔');

Companion.onPalaceTap(mockPalaceJi);
assert(Companion.status === 'alert', '遇化忌 status 應切換為 alert');

Companion.onPalaceTap(mockPalaceLu);
assert(Companion.status === 'happy', '遇化祿 status 應切換為 happy');

// 6. 測試小耕童子新手村導覽步驟
assert(Array.isArray(Companion.ONBOARDING_STEPS), '必須提供 ONBOARDING_STEPS 陣列');
assert(Companion.ONBOARDING_STEPS.length === 4, '新手村導覽應為 4 個步驟');
Companion.ONBOARDING_STEPS.forEach((step, idx) => {
  assert(step.id && step.target && step.title && step.content, `導覽步驟 ${idx + 1} 資料必須齊全`);
});
console.log('✓ 小耕童子新手村導覽步驟與資料驗證通過');

if (fails === 0) {
  console.log('\nPASS: 導覽伴侶控制器所有單元測試通過！');
} else {
  console.error(`\nFAIL: 共有 ${fails} 個測試失敗！`);
  process.exit(1);
}
