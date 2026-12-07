import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def load_script(name, relative_path):
    spec = importlib.util.spec_from_file_location(name, ROOT / relative_path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


downloader = load_script("download_datasets", "scripts/data/download_datasets.py")
preparer = load_script("prepare_dataset", "scripts/data/prepare_dataset.py")


class DatasetPipelineTests(unittest.TestCase):
    def test_only_approved_sources_can_be_downloaded(self):
        with self.assertRaises(PermissionError):
            downloader.load_source("mishra_soni_sms_phishing")

    def test_unknown_source_is_rejected(self):
        with self.assertRaises(ValueError):
            downloader.load_source("made_up_dataset")

    def test_exact_duplicates_share_group_id_and_split(self):
        first = {"text": "  Your parcel is ready  "}
        duplicate = {"text": "your parcel is ready"}
        self.assertEqual(
            preparer.group_key(first["text"]),
            preparer.group_key(duplicate["text"])
        )
        rows = [
            {"text": first["text"], "group_id": preparer.group_key(first["text"])},
            {"text": duplicate["text"], "group_id": preparer.group_key(duplicate["text"])}
        ]
        preparer.assign_splits(rows)
        self.assertEqual(rows[0]["split"], rows[1]["split"])

    def test_label_mapping_does_not_call_spam_scam(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "uci_sms_spam_collection")
        self.assertEqual(source["label_map"]["spam"], "spam")
        self.assertNotEqual(source["label_map"]["spam"], "scam")

    def test_normalization_is_deterministic(self):
        self.assertEqual(
            preparer.normalize_text("  hello\\n  world "),
            "hello world"
        )


if __name__ == "__main__":
    unittest.main()
