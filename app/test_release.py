"""tools/release.py 的版本號改寫（純文字轉換，不碰真實檔案）"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / 'tools'))
import release  # noqa: E402

TEXTS = {
    'pubspec': 'name: ziwei\r\nversion: 0.77.0+82\r\nenvironment:\r\n',
    'app_version': "const String appVersion = '0.77.0';\nconst int appBuildNumber = 82;\n",
    'app_js': "  const APP_VERSION = '0.77.0';\n  const APP_SW_VERSION = 'v87';\n",
    'sw_js': "const VERSION = 'v87';\nconst CACHE = CACHE_PREFIX + VERSION;\n",
}


class BumpTest(unittest.TestCase):
    def test_bump_all_four_files(self):
        out = release.bump_texts(TEXTS, '0.78.0', 83, 88)
        self.assertIn('version: 0.78.0+83\r\n', out['pubspec'])
        self.assertIn("appVersion = '0.78.0'", out['app_version'])
        self.assertIn('appBuildNumber = 83;', out['app_version'])
        self.assertIn("APP_VERSION = '0.78.0'", out['app_js'])
        self.assertIn("APP_SW_VERSION = 'v88'", out['app_js'])
        self.assertIn("const VERSION = 'v88';", out['sw_js'])

    def test_keep_sw(self):
        out = release.bump_texts(TEXTS, '0.77.1', 83, None)
        self.assertIn("APP_SW_VERSION = 'v87'", out['app_js'])
        self.assertEqual(out['sw_js'], TEXTS['sw_js'])

    def test_missing_field_fails(self):
        broken = dict(TEXTS, app_js='no version here')
        with self.assertRaises(SystemExit):
            release.bump_texts(broken, '0.78.0', 83, 88)

    def test_real_files_readable(self):
        v, b, sw = release.current_version()
        self.assertRegex(v, r'^\d+\.\d+\.\d+$')
        self.assertGreater(b, 0)
        self.assertGreater(sw, 0)


if __name__ == '__main__':
    unittest.main()
