import importlib.util
import json
import shutil
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "tests" / "fixtures" / "scam_shield"

try:
    import pyarrow as pa
    import pyarrow.parquet as pq
    import pandas as pd
    PYARROW_AVAILABLE = True
except ImportError:
    PYARROW_AVAILABLE = False
    pd = None


def load_script(name, relative_path):
    spec = importlib.util.spec_from_file_location(name, ROOT / relative_path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


downloader = load_script("download_datasets", "scripts/data/download_datasets.py")
preparer = load_script("prepare_dataset", "scripts/data/prepare_dataset.py")
validator = load_script("validate_dataset", "scripts/data/validate_dataset.py")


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
        # 6 train + 4 val + 3 test = 13 rows (no enron in fixtures)
        self.assertEqual(len(rows), 13)
        splits = {r["split"] for r in rows}
        self.assertEqual(splits, {"train", "validation", "test"})

    def test_scam_shield_parser_excludes_enron_source(self):
        """Rows with source == 'enron' must be excluded."""
        # Add an enron row to train.csv
        raw_dir = preparer.RAW / "scam_shield_sms"
        with (raw_dir / "train.csv").open("a", encoding="utf-8") as f:
            f.write('\n"Enron email",safe,fam_enron,email,real,enron\n')
        rows = preparer.load_scam_shield_csv(self.source)
        # Should still be 13 rows (enron excluded)
        self.assertEqual(len(rows), 13)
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
        # train.csv has 6 rows, val.csv has 4, test.csv has 3
        self.assertEqual(split_counts["train"], 6)
        self.assertEqual(split_counts["validation"], 4)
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
        """Same family appearing in multiple splits is warned (known publisher defect)."""
        # Add row with family from train.csv to val.csv
        raw_dir = preparer.RAW / "scam_shield_sms"
        with (raw_dir / "val.csv").open("a", encoding="utf-8") as f:
            f.write('\n"Different text same family",scam,fam1,sms,real,imc2025\n')
        # Should NOT raise - family leakage is now a warning for scam_shield_sms
        rows = preparer.load_scam_shield_csv(self.source)
        # Verify the family appears in multiple splits
        fam_splits = {}
        for r in rows:
            fam = r.get("family")
            split = r.get("split")
            if fam and split:
                fam_splits.setdefault(fam, set()).add(split)
        fam1_splits = fam_splits.get("fam1", set())
        self.assertIn("train", fam1_splits)
        self.assertIn("validation", fam1_splits)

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

    # --- Validation script tests (DATA-TRAIN-01 Task 1) ---

    def setUp_validation(self):
        """Create temporary processed data for validation tests."""
        self.val_tmp_dir = Path(tempfile.mkdtemp(prefix="nocap_val_test_"))
        self._original_processed = validator.PROCESSED
        validator.PROCESSED = self.val_tmp_dir / ".training-data" / "processed"
        validator.PROCESSED.mkdir(parents=True)
        # Use the same source config
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        self.val_source = next(x for x in registry["sources"] if x["id"] == "scam_shield_sms")

    def tearDown_validation(self):
        validator.PROCESSED = self._original_processed
        shutil.rmtree(self.val_tmp_dir, ignore_errors=True)

    def _write_processed_files(self, rows: list[dict], summary: dict):
        """Helper to write processed JSONL and summary JSON for validation tests."""
        jsonl_path = validator.PROCESSED / "scam_shield_sms.jsonl"
        summary_path = validator.PROCESSED / "scam_shield_sms.summary.json"
        with jsonl_path.open("w", encoding="utf-8") as f:
            for row in rows:
                f.write(json.dumps(row) + "\n")
        with summary_path.open("w", encoding="utf-8") as f:
            json.dump(summary, f)

    def _make_base_row(self, **overrides) -> dict:
        """Create a base valid row with optional overrides."""
        base = {
            "text": "test message",
            "label": "safe",
            "language": "en",
            "channel": "sms",
            "source_id": "scam_shield_sms",
            "source_label": "safe",
            "source": "imc2025",
            "origin": "real",
            "family": "fam1",
            "source_split": "train",
            "split": "train",
            "group_id": "a" * 64,
        }
        base.update(overrides)
        return base

    def _make_gate(self, rows: list[dict], summary: dict) -> validator.DataGate:
        """Helper to create a DataGate with data loaded."""
        self._write_processed_files(rows, summary)
        gate = validator.DataGate("scam_shield_sms")
        gate.load_data()
        return gate

    def test_validation_gate_1_enron_excluded(self):
        """Gate 1: Enron rows excluded."""
        self.setUp_validation()
        try:
            rows = [
                self._make_base_row(source="imc2025", text="msg1", group_id="a" * 64, split="train"),
                self._make_base_row(source="enron", text="msg2", group_id="b" * 64, split="train"),
            ]
            summary = {"rows": 2, "labels": {"safe": 2}, "splits": {"train": 2}}
            gate = self._make_gate(rows, summary)
            passed, msg = gate.gate_1_licence_exclusion()
            self.assertFalse(passed, "Should fail when enron rows present")
            self.assertIn("enron", msg.lower())
        finally:
            self.tearDown_validation()

    def test_validation_gate_1_enron_absent_passes(self):
        """Gate 1: Passes when no enron rows."""
        self.setUp_validation()
        try:
            rows = [
                self._make_base_row(source="imc2025", text="msg1", group_id="a" * 64, split="train"),
                self._make_base_row(source="mishra_soni", text="msg2", group_id="b" * 64, split="train"),
            ]
            summary = {"rows": 2, "labels": {"safe": 2}, "splits": {"train": 2}}
            gate = self._make_gate(rows, summary)
            passed, msg = gate.gate_1_licence_exclusion()
            self.assertTrue(passed, f"Should pass when no enron rows: {msg}")
        finally:
            self.tearDown_validation()

    def test_validation_gate_2_source_provenance(self):
        """Gate 2: Only allowed sources present."""
        self.setUp_validation()
        try:
            rows = [
                self._make_base_row(source="imc2025", text="msg1", group_id="a" * 64, split="train"),
                self._make_base_row(source="unknown_src", text="msg2", group_id="b" * 64, split="train"),
            ]
            summary = {"rows": 2, "labels": {"safe": 2}, "splits": {"train": 2}}
            gate = self._make_gate(rows, summary)
            passed, msg = gate.gate_2_source_provenance()
            self.assertFalse(passed, "Should fail with unknown source")
            self.assertIn("unknown_src", msg)
        finally:
            self.tearDown_validation()

    def test_validation_gate_3_split_integrity_leakage(self):
        """Gate 3: Detects group_id leakage across splits."""
        self.setUp_validation()
        try:
            # Same group_id in train and validation
            gid = "c" * 64
            rows = [
                self._make_base_row(text="same text", group_id=gid, split="train"),
                self._make_base_row(text="same text", group_id=gid, split="validation"),
            ]
            summary = {"rows": 2, "labels": {"safe": 2}, "splits": {"train": 1, "validation": 1}}
            gate = self._make_gate(rows, summary)
            passed, msg = gate.gate_3_split_integrity()
            self.assertFalse(passed, "Should fail with group_id leakage")
            self.assertIn("leakage", msg.lower())
        finally:
            self.tearDown_validation()

    def test_validation_gate_3_split_integrity_family_leakage(self):
        """Gate 3: For scam_shield_sms, family leakage is a known publisher defect (warning, not failure)."""
        self.setUp_validation()
        try:
            rows = [
                self._make_base_row(family="fam_leak", text="msg1", group_id="a" * 64, split="train"),
                self._make_base_row(family="fam_leak", text="msg2", group_id="b" * 64, split="validation"),
            ]
            summary = {"rows": 2, "labels": {"safe": 2}, "splits": {"train": 1, "validation": 1}}
            gate = self._make_gate(rows, summary)
            passed, msg = gate.gate_3_split_integrity()
            # For scam_shield_sms, family leakage is a warning, not failure
            self.assertTrue(passed, "Should pass with warning for scam_shield_sms family leakage")
            self.assertIn("KNOWN PUBLISHER DEFECT", msg)
            self.assertIn("fam_leak", msg)
        finally:
            self.tearDown_validation()

    def test_validation_gate_4_label_integrity(self):
        """Gate 4: Invalid label (phishing) rejected."""
        self.setUp_validation()
        try:
            rows = [
                self._make_base_row(label="phishing", text="msg1", group_id="a" * 64, split="train"),
            ]
            summary = {"rows": 1, "labels": {"phishing": 1}, "splits": {"train": 1}}
            gate = self._make_gate(rows, summary)
            passed, msg = gate.gate_4_label_integrity()
            self.assertFalse(passed, "Should fail with invalid label")
            self.assertIn("phishing", msg)
        finally:
            self.tearDown_validation()

    def test_validation_gate_4_label_integrity_missing_labels(self):
        """Gate 4: Missing required labels (safe/spam/scam) rejected."""
        self.setUp_validation()
        try:
            rows = [
                self._make_base_row(label="safe", text="msg1", group_id="a" * 64, split="train"),
            ]
            summary = {"rows": 1, "labels": {"safe": 1}, "splits": {"train": 1}}
            gate = self._make_gate(rows, summary)
            passed, msg = gate.gate_4_label_integrity()
            self.assertFalse(passed, "Should fail with missing labels")
            self.assertIn("missing", msg.lower())
        finally:
            self.tearDown_validation()

    def test_validation_gate_5_written_translated_train_only(self):
        """Gate 5: Written/translated only in train split."""
        self.setUp_validation()
        try:
            rows = [
                self._make_base_row(origin="written", text="msg1", group_id="a" * 64, split="validation"),
            ]
            summary = {"rows": 1, "labels": {"safe": 1}, "splits": {"validation": 1}}
            gate = self._make_gate(rows, summary)
            passed, msg = gate.gate_5_written_translated_train_only()
            self.assertFalse(passed, "Should fail with written in validation")
            self.assertIn("written", msg.lower())
        finally:
            self.tearDown_validation()

    def test_validation_gate_6_class_balance(self):
        """Gate 6: Flags class < 5% in train/validation."""
        self.setUp_validation()
        try:
            # Create train split with 99 safe, 1 spam, 0 scam -> scam is 0%
            rows = []
            for i in range(99):
                rows.append(self._make_base_row(label="safe", text=f"safe{i}", group_id=f"{i:064d}", split="train"))
            rows.append(self._make_base_row(label="spam", text="spam1", group_id="z" * 64, split="train"))
            # Add validation rows too (need at least one row per split for gate to check)
            rows.append(self._make_base_row(label="safe", text="val1", group_id="y" * 64, split="validation"))
            rows.append(self._make_base_row(label="spam", text="val2", group_id="x" * 64, split="validation"))
            # No scam rows in train -> 0%
            summary = {"rows": 102, "labels": {"safe": 100, "spam": 2}, "splits": {"train": 100, "validation": 2}}
            gate = self._make_gate(rows, summary)
            passed, msg = gate.gate_6_class_balance()
            self.assertFalse(passed, "Should fail with class < 5%")
            self.assertIn("scam", msg)
        finally:
            self.tearDown_validation()

    def test_validation_gate_7_leakage_reverify(self):
        """Gate 7: Re-verifies zero leakage."""
        self.setUp_validation()
        try:
            gid = "d" * 64
            rows = [
                self._make_base_row(text="same", group_id=gid, split="train"),
                self._make_base_row(text="same", group_id=gid, split="test"),
            ]
            summary = {"rows": 2, "labels": {"safe": 2}, "splits": {"train": 1, "test": 1}}
            gate = self._make_gate(rows, summary)
            passed, msg = gate.gate_7_leakage()
            self.assertFalse(passed, "Should fail with leakage")
            self.assertIn("leakage", msg.lower())
        finally:
            self.tearDown_validation()

    def test_validation_all_gates_pass_on_valid_fixture(self):
        """All 7 gates should pass on the valid fixture data."""
        self.setUp_validation()
        try:
            # Use the actual fixture data processed through prepare_dataset
            rows = preparer.load_scam_shield_csv(self.source)
            summary = {
                "rows": len(rows),
                "labels": {"safe": 6, "spam": 3, "scam": 4},
                "splits": {"train": 6, "validation": 4, "test": 3},
            }
            self._write_processed_files(rows, summary)
            gate = validator.DataGate("scam_shield_sms")
            self.assertTrue(gate.run_all_gates(), "All gates should pass on valid fixture data")
        finally:
            self.tearDown_validation()


# --- Bengali SMS Smishing Evaluation Corpus Tests ---

@unittest.skipIf(not PYARROW_AVAILABLE, "pyarrow not available; skipping Bengali parquet tests")
class BengaliSMSSmishingTests(unittest.TestCase):
    """Tests for Bengali SMS Smishing evaluation corpus parser and validation gates."""

    def setUp(self):
        """Create temporary directory with fixture parquet files (generated in-memory)."""
        self.tmp_dir = Path(tempfile.mkdtemp(prefix="nocap_bengali_test_"))
        # Monkey-patch RAW path for testing
        self._original_raw = preparer.RAW
        self._original_processed = validator.PROCESSED
        preparer.RAW = self.tmp_dir / ".training-data" / "raw"
        validator.PROCESSED = self.tmp_dir / ".training-data" / "processed"
        validator.PROCESSED.mkdir(parents=True)
        # Create parquet fixtures in-memory
        raw_dir = preparer.RAW / "bengali_sms_smishing_eval"
        raw_dir.mkdir(parents=True)

        train_data = {
            "text": [
                "আপনি ৩ vori gold জিতেছেন! Claim করুন: +8801716677889",
                "Tumi ki kheladhula korcho?",
                "Bonus soho 2GB-45Tk-3din. Dial *121*5534#",
                r"জয়! আপনি Google লটারিতে \$৫০০০০ জিতেছেন।",
                "Congratulations on your new job!",
            ],
            "label": ["smish", "normal", "promo", "smish", "normal"],
            "source": ["CodeMix", "Banglish", "Banglish", "Bengali", "English"],
        }
        val_data = {
            "text": [
                "Your OTP is 123456. Do not share.",
                "Free gift! Click here: http://scam.com",
                "Special offer: 50% off today only!",
            ],
            "label": ["normal", "smish", "promo"],
            "source": ["English", "CodeMix", "English"],
        }
        test_data = {
            "text": [
                "Bank alert: Your account debited 5000.",
                "You won lottery! Call now.",
                "Limited time discount - buy now!",
            ],
            "label": ["normal", "smish", "promo"],
            "source": ["English", "Banglish", "English"],
        }
        for split, data in [("train", train_data), ("validation", val_data), ("test", test_data)]:
            table = pa.Table.from_pydict(data)
            path = raw_dir / "data" / f"{split}-00000-of-00001.parquet"
            path.parent.mkdir(parents=True, exist_ok=True)
            pq.write_table(table, path)

        # Load source config
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        self.source = next(x for x in registry["sources"] if x["id"] == "bengali_sms_smishing_eval")

    def tearDown(self):
        preparer.RAW = self._original_raw
        validator.PROCESSED = self._original_processed
        shutil.rmtree(self.tmp_dir, ignore_errors=True)

    def _write_processed_files(self, rows: list[dict], summary: dict):
        """Helper to write processed JSONL and summary JSON for validation tests."""
        jsonl_path = validator.PROCESSED / "bengali_sms_smishing_eval.jsonl"
        summary_path = validator.PROCESSED / "bengali_sms_smishing_eval.summary.json"
        with jsonl_path.open("w", encoding="utf-8") as f:
            for row in rows:
                f.write(json.dumps(row) + "\n")
        with summary_path.open("w", encoding="utf-8") as f:
            json.dump(summary, f)

    def test_bengali_parser_loads_all_three_splits(self):
        """Parser should load train, validation, test parquet files."""
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        self.assertEqual(len(rows), 11)  # 5 train + 3 val + 3 test
        splits = {r["split"] for r in rows}
        self.assertEqual(splits, {"train", "validation", "test"})

    def test_bengali_parser_label_mapping(self):
        """Labels mapped correctly: normal->safe, promo->spam, smish->scam."""
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        labels = {r["label"] for r in rows}
        self.assertEqual(labels, {"safe", "spam", "scam"})
        for r in rows:
            self.assertIn(r["label"], {"safe", "spam", "scam"})
            # Verify mapping
            if r["source_label"] == "normal":
                self.assertEqual(r["label"], "safe")
            elif r["source_label"] == "promo":
                self.assertEqual(r["label"], "spam")
            elif r["source_label"] == "smish":
                self.assertEqual(r["label"], "scam")

    def test_bengali_parser_preserves_metadata(self):
        """Must preserve family (source), language, channel, origin."""
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        for r in rows:
            self.assertIn("family", r)
            self.assertIn("language", r)
            self.assertIn("channel", r)
            self.assertIn("origin", r)
            self.assertIn("source_split", r)
            self.assertEqual(r["channel"], "sms")
            self.assertEqual(r["origin"], "real")
            self.assertIn(r["family"], {"CodeMix", "Banglish", "Bengali", "English"})
            self.assertIn(r["language"], {"bn", "en", "bn_en"})

    def test_bengali_parser_language_mapping(self):
        """Language field correctly derived from family."""
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        for r in rows:
            if r["family"] == "Bengali":
                self.assertEqual(r["language"], "bn")
            elif r["family"] == "English":
                self.assertEqual(r["language"], "en")
            elif r["family"] in ("CodeMix", "Banglish"):
                self.assertEqual(r["language"], "bn_en")

    def test_bengali_parser_allows_exact_text_leakage_for_eval_corpus(self):
        """Evaluation corpora allow exact-text duplicates across splits (logged as warning)."""
        # Add duplicate text to validation split (same as first train row)
        raw_dir = preparer.RAW / "bengali_sms_smishing_eval"
        val_path = raw_dir / "data" / "validation-00000-of-00001.parquet"
        # Read existing and append duplicate
        import pyarrow.parquet as pq
        table = pq.read_table(val_path)
        df = table.to_pandas()
        # Add duplicate of first train row
        dup_row = {"text": "আপনি ৩ vori gold জিতেছেন! Claim করুন: +8801716677889", "label": "smish", "source": "CodeMix"}
        df = pd.concat([df, pd.DataFrame([dup_row])], ignore_index=True)
        pq.write_table(pa.Table.from_pandas(df), val_path)

        # Should NOT raise ValueError for exact-text leakage in evaluation corpus
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        # Verify the duplicate row was added (now 12 rows instead of 11)
        self.assertEqual(len(rows), 12, "Duplicate row should be included in evaluation corpus")
        # Verify both train and validation have the same text
        train_texts = {r["text"] for r in rows if r["split"] == "train"}
        val_texts = {r["text"] for r in rows if r["split"] == "validation"}
        self.assertIn("আপনি ৩ vori gold জিতেছেন! Claim করুন: +8801716677889", train_texts)
        self.assertIn("আপনি ৩ vori gold জিতেছেন! Claim করুন: +8801716677889", val_texts)

    def test_bengali_parser_allows_family_leakage_for_eval_corpus(self):
        """Evaluation corpora allow language/style families across splits (expected)."""
        # Add row with Banglish family to validation (already in train)
        raw_dir = preparer.RAW / "bengali_sms_smishing_eval"
        val_path = raw_dir / "data" / "validation-00000-of-00001.parquet"
        import pyarrow.parquet as pq
        table = pq.read_table(val_path)
        df = table.to_pandas()
        dup_row = {"text": "Different Banglish text", "label": "smish", "source": "Banglish"}
        df = pd.concat([df, pd.DataFrame([dup_row])], ignore_index=True)
        pq.write_table(pa.Table.from_pandas(df), val_path)

        # Should NOT raise ValueError for family leakage in evaluation corpus
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        # Verify the row was added
        banglish_val = [r for r in rows if r["split"] == "validation" and r["family"] == "Banglish"]
        self.assertTrue(len(banglish_val) >= 1, "Banglish should appear in validation")

    def test_bengali_parser_emits_group_id(self):
        """Each row must have deterministic group_id based on normalized text."""
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        for r in rows:
            self.assertIn("group_id", r)
            self.assertEqual(len(r["group_id"]), 64)  # SHA-256 hex
            expected_gid = preparer.group_key(r["text"])
            self.assertEqual(r["group_id"], expected_gid)

    def test_bengali_parser_emits_valid_normalized_jsonl(self):
        """Output must be valid JSONL with expected schema."""
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        required_fields = {"text", "label", "language", "channel", "source_id", "source_label",
                           "source", "origin", "family", "source_split", "split", "group_id"}
        for r in rows:
            self.assertEqual(set(r.keys()), required_fields)
            self.assertIn(r["label"], {"safe", "spam", "scam"})
            self.assertIn(r["language"], {"bn", "en", "bn_en"})
            self.assertIn(r["split"], {"train", "validation", "test"})
            self.assertEqual(len(r["group_id"]), 64)

    def test_bengali_parser_rejects_missing_raw_files(self):
        """Parser should fail if raw parquet files don't exist."""
        empty_dir = Path(tempfile.mkdtemp(prefix="nocap_bengali_empty_"))
        try:
            original_raw = preparer.RAW
            preparer.RAW = empty_dir / ".training-data" / "raw"
            with self.assertRaises(FileNotFoundError):
                preparer.load_bengali_sms_smishing_parquet(self.source)
        finally:
            preparer.RAW = original_raw
            shutil.rmtree(empty_dir, ignore_errors=True)

    # --- Validation gate tests for evaluation corpus ---

    def test_eval_gate_e1_family_isolation(self):
        """Gate E1: Zero exact-text overlap with training corpora."""
        # Create mock training corpus with some group_ids
        jsonl_path = validator.PROCESSED / "scam_shield_sms.jsonl"
        jsonl_path.parent.mkdir(parents=True, exist_ok=True)
        with jsonl_path.open("w", encoding="utf-8") as f:
            f.write(json.dumps({"group_id": "a" * 64, "family": "fam1"}) + "\n")

        # Process Bengali data (no overlap)
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        self._write_processed_files(rows, {"rows": len(rows), "labels": {}, "splits": {}})

        gate = validator.DataGate("bengali_sms_smishing_eval")
        gate.load_data()
        passed, msg = gate.gate_e1_family_isolation()
        self.assertTrue(passed, f"Should pass with no overlap: {msg}")

    def test_eval_gate_e1_family_isolation_detects_leakage(self):
        """Gate E1: Detects exact-text overlap with training."""
        # Create mock training corpus with a specific group_id
        jsonl_path = validator.PROCESSED / "scam_shield_sms.jsonl"
        jsonl_path.parent.mkdir(parents=True, exist_ok=True)
        # Use the group_id of first Bengali row
        bengali_rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        leaked_gid = bengali_rows[0]["group_id"]
        with jsonl_path.open("w", encoding="utf-8") as f:
            f.write(json.dumps({"group_id": leaked_gid, "family": "fam1"}) + "\n")

        self._write_processed_files(bengali_rows, {"rows": len(bengali_rows), "labels": {}, "splits": {}})

        gate = validator.DataGate("bengali_sms_smishing_eval")
        gate.load_data()
        passed, msg = gate.gate_e1_family_isolation()
        self.assertFalse(passed, "Should fail with exact-text leakage")
        self.assertIn("EXACT-TEXT LEAKAGE", msg)

    def test_eval_gate_e2_label_balance(self):
        """Gate E2: Evaluation val/test have >=5% per class."""
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        self._write_processed_files(rows, {"rows": len(rows), "labels": {}, "splits": {}})

        gate = validator.DataGate("bengali_sms_smishing_eval")
        gate.load_data()
        passed, msg = gate.gate_e2_label_balance()
        self.assertTrue(passed, f"Should pass: {msg}")

    def test_eval_gate_e3_language_coverage(self):
        """Gate E3: Bengali, English, and Code-mixed languages present."""
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        self._write_processed_files(rows, {"rows": len(rows), "labels": {}, "splits": {}})

        gate = validator.DataGate("bengali_sms_smishing_eval")
        gate.load_data()
        passed, msg = gate.gate_e3_language_coverage()
        self.assertTrue(passed, f"Should pass: {msg}")

    def test_eval_gate_e4_split_existence(self):
        """Gate E4: Val and test splits exist."""
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        self._write_processed_files(rows, {"rows": len(rows), "labels": {}, "splits": {}})

        gate = validator.DataGate("bengali_sms_smishing_eval")
        gate.load_data()
        passed, msg = gate.gate_e4_split_existence()
        self.assertTrue(passed, f"Should pass: {msg}")

    def test_eval_all_gates_pass(self):
        """All 4 evaluation gates should pass on valid fixture data."""
        rows = preparer.load_bengali_sms_smishing_parquet(self.source)
        self._write_processed_files(rows, {"rows": len(rows), "labels": {}, "splits": {}})

        gate = validator.DataGate("bengali_sms_smishing_eval")
        self.assertTrue(gate.run_eval_gates(), "All evaluation gates should pass")


if __name__ == "__main__":
    unittest.main()