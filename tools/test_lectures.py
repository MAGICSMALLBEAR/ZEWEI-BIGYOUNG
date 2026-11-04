"""課程內容驗收：節數、主題、來源時間及兩個 App 的發佈資料。"""
from __future__ import annotations

import hashlib
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


class LectureContentTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = json.loads((ROOT / "knowledge/wu_lectures.json").read_text(encoding="utf-8"))
        cls.episodes = cls.data["episodes"]

    def test_complete_course_and_video_numbering(self):
        self.assertEqual([e["lesson"] for e in self.episodes], list(range(12, 29)))
        self.assertEqual([e["video"] for e in self.episodes], [12, 13, 14] + list(range(16, 30)))
        self.assertEqual(self.data["meta"]["episode_count"], 17)

    def test_topic_reports_have_the_right_lessons(self):
        lessons = {t: {e["lesson"] for e in self.episodes if t in e["topics"]}
                   for t in ("love", "career", "wealth", "health", "family", "social", "mind")}
        for topic, required in {"love": {20, 21}, "career": {22, 23}, "wealth": {24, 25},
                                "health": {26}, "family": {27}}.items():
            self.assertTrue(required <= lessons[topic], f"{topic} 缺少 {required - lessons[topic]}")
        for topic in lessons:
            self.assertIn(19, lessons[topic], "化忌處理課程應供各主題回看")

    def test_content_is_readable_and_has_traceable_times(self):
        count = 0
        valid_topics = {t["id"] for t in json.loads((ROOT / "knowledge/topics.json").read_text(encoding="utf-8"))["topics"]}
        for episode in self.episodes:
            with self.subTest(lesson=episode["lesson"]):
                self.assertTrue(episode["summary"].strip())
                self.assertEqual(episode["review"], "text_sources")
                self.assertTrue(set(episode["topics"]) <= valid_topics)
                self.assertGreaterEqual(len(episode["sections"]), 2)
                previous = -1
                for section in episode["sections"]:
                    count += 1
                    self.assertNotRegex(section["title"], r"下節預告|本節主要內容|謝謝大家")
                    self.assertGreaterEqual(len(section["points"]), 2)
                    for point in section["points"]:
                        self.assertGreaterEqual(len(point), 8)
                        self.assertNotRegex(point, r"[�]|有書相伴|謝謝大家")
                    self.assertRegex(section["time"], r"^\d{2,}:[0-5]\d$")
                    minute, second = map(int, section["time"].split(":"))
                    start = minute * 60 + second
                    self.assertGreaterEqual(start, previous)
                    previous = start
                    source = section["source"]
                    self.assertEqual((source["video"], source["lesson"], source["time"]),
                                     (episode["video"], episode["lesson"], section["time"]))
                    frame = ROOT / source["frame"]
                    transcript = ROOT / source["transcript"]
                    self.assertTrue(frame.is_file())
                    self.assertTrue(frame.read_text(encoding="utf-8-sig").strip())
                    self.assertEqual(frame.parent.name, f"{episode['video']:02d}")
                    self.assertLessEqual(int(frame.stem[1:]), start)
                    self.assertTrue(transcript.name.startswith(f"{episode['video']:02d}_第{episode['lesson']}"))
                    stamps = re.findall(r"^\[(\d+):(\d+)\]", transcript.read_text(encoding="utf-8-sig"), re.M)
                    self.assertLessEqual(start, max(int(m) * 60 + int(s) for m, s in stamps))
        self.assertEqual(self.data["meta"]["section_count"], count)

    def test_published_assets_match_current_source(self):
        flutter = json.loads((ROOT / "flutter_app/assets/lectures.json").read_text(encoding="utf-8"))
        js = (ROOT / "mobile/lectures.js").read_text(encoding="utf-8").strip()
        self.assertTrue(js.startswith("window.LECTURES="))
        mobile = json.loads(js.removeprefix("window.LECTURES=").removesuffix(";"))
        self.assertEqual(flutter, self.data, "Flutter 課程資料未同步")
        self.assertEqual(mobile, self.data, "網頁課程資料未同步")
        curated = ROOT / "knowledge/wu_lectures_curated.json"
        self.assertEqual(self.data["meta"]["curated_sha256"], hashlib.sha256(curated.read_bytes()).hexdigest())

    def test_video_sample_evidence_matches_reviewed_content(self):
        audit = json.loads((ROOT / "knowledge/wu_video_review.json").read_text(encoding="utf-8"))
        self.assertEqual(audit["meta"]["curated_sha256"], self.data["meta"]["curated_sha256"])
        sampled = [s for e in self.episodes for s in e["sections"] if s.get("review") == "video_frames_sampled"]
        self.assertEqual(len(sampled), len(audit["reviews"]))
        self.assertEqual(self.data["meta"]["video_sampled_sections"], len(sampled))
        for section in sampled:
            for frame in section["source"]["video_frames"]:
                self.assertTrue((ROOT / frame).is_file(), f"抽查證據不存在：{frame}")


if __name__ == "__main__":
    unittest.main(verbosity=2)
