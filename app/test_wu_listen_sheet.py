"""tools/wu_listen_sheet.py 的寫回邏輯（不碰真實檔案）"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / 'tools'))
import wu_listen_sheet as w  # noqa: E402


def lect():
    return {'episodes': [{'video': 12, 'sections': [
        {'time': '01:48', 'title': 'A', 'source': {'time': '01:48'}},
        {'time': '10:00', 'title': 'B'},
        {'time': '20:00', 'title': 'C'},
    ]}]}


class ApplyTest(unittest.TestCase):
    def test_move_ok_skip(self):
        data = lect()
        changes = w.apply_progress(data, {
            '12@01:48': {'status': 'move', 'time': '05:30'},
            '12@10:00': {'status': 'ok'},
            '12@20:00': {'status': 'skip', 'note': '聽不清楚'},
        })
        s = data['episodes'][0]['sections']
        self.assertEqual((s[0]['time'], s[0]['source']['time'], s[0]['review']), ('05:30', '05:30', 'human_listen'))
        self.assertEqual(s[1]['review'], 'human_listen')
        self.assertNotIn('review', s[2])
        self.assertEqual(len(changes), 2)
        # 再套一次不會重複變更
        self.assertEqual(w.apply_progress(data, {'12@05:30': {'status': 'ok'}}), [])

    def test_order_guard(self):
        with self.assertRaises(SystemExit):
            w.apply_progress(lect(), {'12@01:48': {'status': 'move', 'time': '15:00'}})

    def test_real_flagged_list(self):
        items = w.flagged()
        self.assertTrue(items)
        self.assertTrue(all(r['flags'] and w.TIME_RE.match(r['best_time']) for r in items))


if __name__ == '__main__':
    unittest.main()
