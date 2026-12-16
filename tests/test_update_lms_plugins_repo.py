import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
from scripts.update_lms_plugins_repo import update, BASE, NAME

class FeedTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / "repo.xml"
        self.path.write_text('<extensions><details><title lang="EN">Feed</title></details><plugins><plugin name="Other" version="1.2.3"><sha>old</sha></plugin></plugins></extensions>')
        self.sha = "a" * 40

    def publish(self, version="0.1.0", sha=None, url=None):
        update(self.path, version, url or f"{BASE}/v{version}/lms-raopbridge-extras-{version}.zip", sha or self.sha)

    def test_insert_and_repeat(self):
        self.publish()
        first = self.path.read_bytes()
        self.publish()
        self.assertEqual(first, self.path.read_bytes())
        root = ET.parse(self.path).getroot()
        self.assertEqual(root.findtext("details/title"), "Feed")
        self.assertEqual(root.findtext("plugins/plugin[@name='Other']/sha"), "old")
        entries = root.findall(f"plugins/plugin[@name='{NAME}']")
        self.assertEqual(len(entries), 1)
        self.assertIsNone(entries[0].find("target"))
        self.assertEqual(entries[0].get("minTarget"), "8.5")
        self.assertEqual(entries[0].findtext("sha"), self.sha)

    def test_upgrade(self):
        self.publish()
        self.publish("0.2.0", "b"*40)
        root = ET.parse(self.path).getroot()
        self.assertEqual(len(root.findall(f"plugins/plugin[@name='{NAME}']")), 1)
        self.assertEqual(root.find(f"plugins/plugin[@name='{NAME}']").get("version"), "0.2.0")

    def test_bad_values_and_downgrade(self):
        self.publish("0.2.0")
        before = self.path.read_bytes()
        for version, sha, url in [("0.1.0", self.sha, None), ("0.2.0", "b"*40, None), ("0.3.0-rc.1", self.sha, None), ("0.3.0", "bad", None), ("0.3.0", self.sha, "https://example.com/a.zip")]:
            with self.assertRaises(ValueError):
                self.publish(version, sha, url)
            self.assertEqual(before, self.path.read_bytes())

if __name__ == "__main__":
    unittest.main()
