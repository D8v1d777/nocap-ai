import importlib.util
import json
import shutil
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "tests" / "fixtures" / "scam_shield"


def load_script(name, relative_path):
    spec = importlib.util.spec_from_file_location(name, ROOT / relative_path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


downloader = load_script("download_datasets", "scripts/data/download_datasets.py")
preparer = load_script("prepare_dataset", "scripts/data/prepare_dataset.py")


class DatasetPipelineTests(unittest.TestCase):
    def setUp(self):
        """Create temporary directory with fixture CSV files for each test."""
        self.tmp_dir = Path(tempfile.mkdtemp(prefix="nocap_test_"))
        # Monkey-patch RAW path for testing
        self._original_raw = preparer.RAW
        preparer.RAW = self.tmp_dir / ".training-data" / "raw"
        # Set up fixture files
        raw_dir = preparer.RAW / "scam_shield_sms"
        raw_dir.mkdir(parents=True)
        for fname in ("train.csv", "val.csv", "test.csv"):
            shutil.copy(FIXTURES / fname, raw_dir / fname)
        # Load source config
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        self.source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")

    def tearDown(self):
        preparer.RAW = self._original_raw
        shutil.rmtree(self.tmp_dir, ignore_errors=True)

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
            preparer.normalize_text("  hello\n  world "),
            "hello world"
        )

    # --- Scam Shield SMS v2.0 tests ---

    def test_scam_shield_source_exists_in_registry(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next((x for x in registry["sources"] if x["id"] == "scam_shield_sms"), None)
        self.assertIsNotNone(source, "scam_shield_sms source must exist in registry")

    def test_scam_shield_source_has_correct_revision(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertEqual(source["revision"], "596ea9a")
        self.assertEqual(source["full_commit_sha"], "596ea9aab799041e8629e77b22e43909c008bc36")

    def test_scam_shield_source_has_three_csv_files(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertEqual(source["format"], "csv")
        self.assertIn("files", source)
        file_paths = [f["path"] for f in source["files"]]
        self.assertIn("train.csv", file_paths)
        self.assertIn("val.csv", file_paths)
        self.assertIn("test.csv", file_paths)

    def test_scam_shield_source_preserves_three_labels(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertEqual(source["label_map"]["safe"], "safe")
        self.assertEqual(source["label_map"]["spam"], "spam")
        self.assertEqual(source["label_map"]["scam"], "scam")
        self.assertNotEqual(source["label_map"]["spam"], "scam")

    def test_scam_shield_source_excludes_enron(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertIn("enron", source["source_exclude_list"])
        self.assertNotIn("enron", source["source_allow_list"])

    def test_scam_shield_source_allow_list_has_explicit_licences(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        allow_list = source["source_allow_list"]
        # All allowed sources must have explicit licence entries
        for src in allow_list:
            self.assertIn(src, source["source_licences"], f"Missing licence for allowed source: {src}")
            self.assertNotEqual(source["source_licences"][src].lower(), "unknown")

    def test_scam_shield_source_split_mapping(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertEqual(source["split_mapping"]["train"], "train")
        self.assertEqual(source["split_mapping"]["validation"], "validation")
        self.assertEqual(source["split_mapping"]["test"], "test")

    def test_scam_shield_source_origin_values(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertIn("real", source["origin_values"])
        self.assertIn("translated", source["origin_values"])
        self.assertIn("written", source["origin_values"])

    def test_scam_shield_source_channel_values(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertIn("sms", source["channel_values"])
        self.assertIn("chat", source["channel_values"])
        self.assertIn("email", source["channel_values"])

    def test_scam_shield_source_max_download_bytes(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertLessEqual(source["max_download_bytes"], 25000000)
        self.assertGreater(source["max_download_bytes"], 0)

    def test_scam_shield_source_attribution_present(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertIn("attribution", source)
        self.assertGreater(len(source["attribution"]), 50)

    def test_scam_shield_status_approved_for_download(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertEqual(source["status"], "approved_for_download")

    def test_scam_shield_source_has_allowed_licences(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertIn("allowed_licences", source)
        self.assertIn("CC BY 4.0", source["allowed_licences"])
        self.assertIn("MIT", source["allowed_licences"])

    def test_scam_shield_source_has_file_base_url(self):
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")
        self.assertIn("file_base_url", source)
        self.assertTrue(source["file_base_url"].startswith("https://"))
        self.assertIn("596ea9aab799041e8629e77b22e43909c008bc36", source["file_base_url"])

    # --- Downloader tests ---

    def test_scam_shield_source_can_be_loaded(self):
        """Approved pinned source should load without error."""
        source = downloader.load_source("scam_shield_sms")
        self.assertEqual(source["id"], "scam_shield_sms")
        self.assertEqual(source["format"], "csv")

    def test_uci_source_still_loads(self):
        """Existing UCI ZIP source should still load."""
        source = downloader.load_source("uci_sms_spam_collection")
        self.assertEqual(source["id"], "uci_sms_spam_collection")
        self.assertEqual(source["format"], "zip")

    def test_load_source_rejects_missing_accept_license(self):
        """Download should fail without --accept-license."""
        source = downloader.load_source("uci_sms_spam_collection")
        with self.assertRaises(PermissionError):
            downloader.download(source, accept_license=False)

    def test_downloader_routes_by_format(self):
        """Download function should route to correct handler."""
        # This test verifies the dispatch logic exists
        self.assertTrue(hasattr(downloader, "download_zip"))
        self.assertTrue(hasattr(downloader, "download_csv"))
        self.assertTrue(hasattr(downloader, "download"))

    def test_sha256_file_is_deterministic(self):
        """SHA-256 helper should produce consistent output."""
        import tempfile
        with tempfile.NamedTemporaryFile(mode="w", delete=False) as f:
            f.write("test content")
            temp_path = Path(f.name)
        try:
            hash1 = downloader.sha256_file(temp_path)
            hash2 = downloader.sha256_file(temp_path)
            self.assertEqual(hash1, hash2)
            self.assertEqual(len(hash1), 64)  # SHA-256 hex length
        finally:
            temp_path.unlink()

    # --- Scam Shield CSV parser tests (Task 3) ---

    def test_scam_shield_parser_rejects_missing_raw_files(self):
        """Parser should fail if raw CSV files don't exist."""
        # Create a fresh temp dir without fixtures
        empty_dir = Path(tempfile.mkdtemp(prefix="nocap_empty_"))
        try:
            original_raw = preparer.RAW
            preparer.RAW = empty_dir / ".training-data" / "raw"
            with self.assertRaises(FileNotFoundError):
                preparer.load_scam_shield_csv(self.source)
        finally:
            preparer.RAW = original_raw
            shutil.rmtree(empty_dir, ignore_errors=True)

    def test_scam_shield_parser_loads_all_three_splits(self):
        """Parser should load train.csv, val.csv, test.csv from raw directory."""
        rows = preparer.load_scam_shield_csv(self.source)
        # 6 train + 3 val + 3 test = 12 rows (no enron in fixtures)
        self.assertEqual(len(rows), 12)
        splits = {r["split"] for r in rows}
        self.assertEqual(splits, {"train", "validation", "test"})

    def test_scam_shield_parser_excludes_enron_source(self):
        """Rows with source == 'enron' must be excluded."""
        # Add an enron row to train.csv
        raw_dir = preparer.RAW / "scam_shield_sms"
        with (raw_dir / "train.csv").open("a", encoding="utf-8") as f:
            f.write('\n"Enron email",safe,fam_enron,email,real,enron\n')
        rows = preparer.load_scam_shield_csv(self.source)
        # Should still be 12 rows (enron excluded)
        self.assertEqual(len(rows), 12)
        sources = {r["source"] for r in rows}
        self.assertNotIn("enron", sources)

    def test_scam_shield_parser_rejects_unknown_source(self):
        """Rows with source not in allow_list must fail closed."""
        # Add an unknown source row to train.csv
        raw_dir = preparer.RAW / "scam_shield_sms"
        with (raw_dir / "train.csv").open("a", encoding="utf-8") as f:
            f.write('\n"Unknown source msg",safe,fam_unk,sms,real,unknown_source\n')
        with self.assertRaises(ValueError) as cm:
            preparer.load_scam_shield_csv(self.source)
        self.assertIn("unknown_source", str(cm.exception))
        self.assertIn("not in allow-list", str(cm.exception))

    def test_scam_shield_parser_preserves_publisher_splits(self):
        """val.csv rows should get split='validation', test.csv->'test', train.csv->'train'."""
        rows = preparer.load_scam_shield_csv(self.source)
        split_counts = {}
        for r in rows:
            split_counts[r["split"]] = split_counts.get(r["split"], 0) + 1
        # train.csv has 6 rows, val.csv has 3, test.csv has 3
        self.assertEqual(split_counts["train"], 6)
        self.assertEqual(split_counts["validation"], 3)
        self.assertEqual(split_counts["test"], 3)

    def test_scam_shield_parser_preserves_three_labels(self):
        """Labels safe, spam, scam must remain distinct; no collapse."""
        rows = preparer.load_scam_shield_csv(self.source)
        labels = {r["label"] for r in rows}
        self.assertEqual(labels, {"safe", "spam", "scam"})
        # Verify no label was remapped incorrectly
        for r in rows:
            self.assertIn(r["label"], {"safe", "spam", "scam"})
            self.assertNotEqual(r["label"], "phishing")  # not in this dataset

    def test_scam_shield_parser_preserves_metadata(self):
        """Must preserve source, origin, channel, family, source_split columns."""
        rows = preparer.load_scam_shield_csv(self.source)
        for r in rows:
            self.assertIn("source", r)
            self.assertIn("origin", r)
            self.assertIn("channel", r)
            self.assertIn("family", r)
            self.assertIn("source_split", r)
            # Verify values are preserved from CSV
            self.assertIn(r["source_split"], {"train", "validation", "test"})

    def test_scam_shield_parser_written_translated_train_only(self):
        """origin == 'written' or 'translated' must only appear in train split."""
        rows = preparer.load_scam_shield_csv(self.source)
        for r in rows:
            if r["origin"] in ("written", "translated"):
                self.assertEqual(r["split"], "train", f"origin {r['origin']} found in non-train split")

    def test_scam_shield_parser_detects_exact_text_leakage(self):
        """Exact same text appearing in multiple splits must be rejected."""
        # Add duplicate text to val.csv (same as one in train.csv)
        raw_dir = preparer.RAW / "scam_shield_sms"
        with (raw_dir / "val.csv").open("a", encoding="utf-8") as f:
            f.write('\n"Hello world",safe,fam_leak,sms,real,imc2025\n')
        with self.assertRaises(ValueError) as cm:
            preparer.load_scam_shield_csv(self.source)
        self.assertIn("Exact-text leakage detected", str(cm.exception))

    def test_scam_shield_parser_detects_family_leakage(self):
        """Same family appearing in multiple splits must be rejected."""
        # Add row with family from train.csv to val.csv
        raw_dir = preparer.RAW / "scam_shield_sms"
        with (raw_dir / "val.csv").open("a", encoding="utf-8") as f:
            f.write('\n"Different text same family",scam,fam1,sms,real,imc2025\n')
        with self.assertRaises(ValueError) as cm:
            preparer.load_scam_shield_csv(self.source)
        self.assertIn("Family/template leakage detected", str(cm.exception))

    def test_scam_shield_parser_emits_group_id(self):
        """Each row must have deterministic group_id based on normalized text."""
        rows = preparer.load_scam_shield_csv(self.source)
        for r in rows:
            self.assertIn("group_id", r)
            self.assertEqual(len(r["group_id"]), 64)  # SHA-256 hex
            # Verify determinism: same text -> same group_id
            expected_gid = preparer.group_key(r["text"])
            self.assertEqual(r["group_id"], expected_gid)

    def test_scam_shield_parser_emits_valid_normalized_jsonl(self):
        """Output must be valid JSONL with expected schema."""
        rows = preparer.load_scam_shield_csv(self.source)
        required_fields = {"text", "label", "language", "channel", "source_id", "source_label",
                           "source", "origin", "family", "source_split", "split", "group_id"}
        for r in rows:
            self.assertEqual(set(r.keys()), required_fields)
            self.assertIn(r["label"], {"safe", "spam", "scam"})
            self.assertEqual(r["language"], "en")
            self.assertIn(r["split"], {"train", "validation", "test"})
            self.assertEqual(len(r["group_id"]), 64)


if __name__ == "__main__":
    unittest.main()