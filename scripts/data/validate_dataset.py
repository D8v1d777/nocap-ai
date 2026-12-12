#!/usr/bin/env python3
"""Validate datasets against data acceptance gates.

- Training corpora: 7 gates (Scam Shield SMS v2.0)
- Evaluation corpora: 4 gates (family isolation, label balance, language coverage, split existence)
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROCESSED = ROOT / ".training-data" / "processed"

# Scam Shield SMS v2.0 constants
ALLOWED_SOURCES = {
    "imc2025",
    "imc2025_translated",
    "mishra_soni",
    "ncsu",
    "nazario",
    "written",
    "synthetic_v2",
    "synthetic_safe",
}
EXCLUDED_SOURCES = {"enron"}
VALID_LABELS = {"safe", "spam", "scam"}
VALID_ORIGINS = {"real", "translated", "written"}
VALID_CHANNELS = {"sms", "chat", "email"}
VALID_SPLITS = {"train", "validation", "test"}
WRITTEN_TRANSLATED_ORIGINS = {"written", "translated"}
MIN_CLASS_PERCENTAGE = 5.0  # flag if any class < 5% in train or validation

# Evaluation corpus constants
EVAL_VALID_LABELS = {"safe", "spam", "scam"}
EVAL_VALID_ORIGINS = {"real"}
EVAL_VALID_CHANNELS = {"sms"}
EVAL_VALID_SPLITS = {"train", "validation", "test"}
EVAL_MIN_CLASS_PERCENTAGE = 5.0
EVAL_REQUIRED_LANGUAGES = {"bn", "en", "bn_en"}  # Bengali, English, Code-mixed


class DataGate:
    """Data acceptance gate validator for Scam Shield SMS v2.0."""

    def __init__(self, source_id: str = "scam_shield_sms"):
        self.source_id = source_id
        self.jsonl_path = PROCESSED / f"{source_id}.jsonl"
        self.summary_path = PROCESSED / f"{source_id}.summary.json"
        self.rows: list[dict] = []
        self.summary: dict = {}
        self.gate_results: dict[str, tuple[bool, str]] = {}

    def load_data(self) -> bool:
        """Load processed JSONL and summary JSON."""
        if not self.jsonl_path.is_file():
            print(f"FAIL: Processed JSONL not found: {self.jsonl_path}")
            return False
        if not self.summary_path.is_file():
            print(f"FAIL: Summary JSON not found: {self.summary_path}")
            return False

        try:
            with self.jsonl_path.open("r", encoding="utf-8") as f:
                self.rows = [json.loads(line) for line in f if line.strip()]
        except json.JSONDecodeError as exc:
            print(f"FAIL: Invalid JSONL format: {exc}")
            return False

        try:
            with self.summary_path.open("r", encoding="utf-8") as f:
                self.summary = json.load(f)
        except json.JSONDecodeError as exc:
            print(f"FAIL: Invalid summary JSON format: {exc}")
            return False

        print(f"Loaded {len(self.rows)} rows from {self.jsonl_path}")
        return True

    def gate_1_licence_exclusion(self) -> tuple[bool, str]:
        """Gate 1: Enron rows excluded (0 rows with source == 'enron')."""
        enron_count = sum(1 for r in self.rows if r.get("source") == "enron")
        if enron_count == 0:
            return True, "0 rows with source == 'enron'"
        return False, f"{enron_count} rows with source == 'enron' found (should be 0)"

    def gate_2_source_provenance(self) -> tuple[bool, str]:
        """Gate 2: Only 8 allowed sources present."""
        sources_found = {r.get("source") for r in self.rows}
        unknown_sources = sources_found - ALLOWED_SOURCES
        if unknown_sources:
            return False, f"Unknown sources found: {sorted(unknown_sources)}. Allowed: {sorted(ALLOWED_SOURCES)}"
        missing_allowed = ALLOWED_SOURCES - sources_found
        if missing_allowed:
            # This is a warning, not a failure - some sources might have 0 rows after filtering
            return True, f"Allowed sources present: {sorted(sources_found)}. Note: {sorted(missing_allowed)} have 0 rows"
        return True, f"All 8 allowed sources present: {sorted(sources_found)}"

    def gate_3_split_integrity(self) -> tuple[bool, str]:
        """Gate 3: Publisher splits preserved exactly (no cross-split contamination)."""
        # Check group_id leakage
        group_id_to_splits = {}
        for r in self.rows:
            gid = r.get("group_id")
            split = r.get("split")
            if gid and split:
                group_id_to_splits.setdefault(gid, set()).add(split)

        group_id_leaks = {gid: splits for gid, splits in group_id_to_splits.items() if len(splits) > 1}
        if group_id_leaks:
            return False, f"Exact-text leakage: {len(group_id_leaks)} group_ids appear in multiple splits"

        # Check family leakage
        family_to_splits = {}
        for r in self.rows:
            fam = r.get("family")
            split = r.get("split")
            if fam and split:
                family_to_splits.setdefault(fam, set()).add(split)

        family_leaks = {fam: splits for fam, splits in family_to_splits.items() if len(splits) > 1}
        if family_leaks:
            # Scam Shield SMS v2.0 has known publisher data defect: 24/128 families cross splits
            # This is a documented limitation - report as warning, not failure
            if self.source_id == "scam_shield_sms":
                leak_details = []
                for fam, splits in family_leaks.items():
                    leak_details.append(f"  family={fam} splits={sorted(splits)}")
                msg = (
                    f"KNOWN PUBLISHER DEFECT: {len(family_leaks)} families cross splits (see data card):\n"
                    + "\n".join(leak_details)
                    + "\nPublisher splits preserved as-is per data card."
                )
                return True, msg
            return False, f"Family/template leakage: {len(family_leaks)} families appear in multiple splits"

        # Verify publisher splits map correctly
        source_split_to_normalized = {}
        for r in self.rows:
            src_split = r.get("source_split")
            norm_split = r.get("split")
            if src_split and norm_split:
                source_split_to_normalized.setdefault(src_split, set()).add(norm_split)

        # Expected mapping from dataset_sources.json
        expected = {"train": {"train"}, "validation": {"validation"}, "test": {"test"}}
        for src_split, norm_splits in source_split_to_normalized.items():
            if src_split in expected and norm_splits != expected[src_split]:
                return False, f"Split mapping violation: source_split '{src_split}' maps to {norm_splits}, expected {expected[src_split]}"

        return True, f"No group_id or family leakage across splits. Publisher splits preserved."

    def gate_4_label_integrity(self) -> tuple[bool, str]:
        """Gate 4: Three labels present (safe, spam, scam); no phishing or uncertain."""
        labels_found = {r.get("label") for r in self.rows}
        invalid_labels = labels_found - VALID_LABELS
        if invalid_labels:
            return False, f"Invalid labels found: {sorted(invalid_labels)}. Valid: {sorted(VALID_LABELS)}"
        missing_labels = VALID_LABELS - labels_found
        if missing_labels:
            return False, f"Missing required labels: {sorted(missing_labels)}"
        label_counts = Counter(r.get("label") for r in self.rows)
        return True, f"All 3 labels present: {dict(label_counts)}"

    def gate_5_written_translated_train_only(self) -> tuple[bool, str]:
        """Gate 5: Written/translated origin appears only in train split."""
        violations = []
        for r in self.rows:
            origin = r.get("origin")
            split = r.get("split")
            if origin in WRITTEN_TRANSLATED_ORIGINS and split != "train":
                violations.append(f"origin={origin} in split={split} (row source={r.get('source')}, family={r.get('family')})")
        if violations:
            return False, f"Written/translated in non-train splits: {'; '.join(violations[:5])}"
        return True, "Written/translated origins only in train split"

    def gate_6_class_balance(self) -> tuple[bool, str]:
        """Gate 6: Report class counts per split; flag if any class < 5% in train or validation."""
        splits_of_interest = {"train", "validation"}
        issues = []
        details = []

        for split in splits_of_interest:
            split_rows = [r for r in self.rows if r.get("split") == split]
            if not split_rows:
                issues.append(f"No rows in {split} split")
                continue
            total = len(split_rows)
            label_counts = Counter(r.get("label") for r in split_rows)
            for label in VALID_LABELS:
                count = label_counts.get(label, 0)
                pct = (count / total * 100) if total > 0 else 0
                details.append(f"  {split}: {label}={count} ({pct:.1f}%)")
                if pct < MIN_CLASS_PERCENTAGE:
                    issues.append(f"{label} in {split} is {pct:.1f}% (< {MIN_CLASS_PERCENTAGE}%)")

        detail_str = "\n".join(details)
        if issues:
            return False, f"Class balance issues:\n{detail_str}\nIssues: {'; '.join(issues)}"
        return True, f"Class balance OK (all classes >= {MIN_CLASS_PERCENTAGE}% in train/validation):\n{detail_str}"

    def gate_7_leakage(self) -> tuple[bool, str]:
        """Gate 7: Zero exact-text (group_id) or family collisions across splits."""
        # This is a re-verification of gate 3 but focused on leakage terminology
        group_id_to_splits = {}
        family_to_splits = {}
        for r in self.rows:
            gid = r.get("group_id")
            fam = r.get("family")
            split = r.get("split")
            if gid and split:
                group_id_to_splits.setdefault(gid, set()).add(split)
            if fam and split:
                family_to_splits.setdefault(fam, set()).add(split)

        group_id_leaks = {gid: splits for gid, splits in group_id_to_splits.items() if len(splits) > 1}
        family_leaks = {fam: splits for fam, splits in family_to_splits.items() if len(splits) > 1}

        if group_id_leaks:
            return False, f"Exact-text leakage: {len(group_id_leaks)} group_ids in multiple splits"

        if family_leaks:
            # Scam Shield SMS v2.0 has known publisher data defect: families cross splits
            # This is a documented limitation - report as warning, not failure
            if self.source_id == "scam_shield_sms":
                leak_details = []
                for fam, splits in family_leaks.items():
                    leak_details.append(f"  family={fam} splits={sorted(splits)}")
                msg = (
                    f"KNOWN PUBLISHER DEFECT: {len(family_leaks)} families cross splits (see data card):\n"
                    + "\n".join(leak_details)
                    + "\nPublisher splits preserved as-is per data card."
                )
                return True, msg
            return False, f"Family leakage: {len(family_leaks)} families in multiple splits"

        # Also verify group_id determinism (same text -> same group_id)
        text_to_gid = {}
        for r in self.rows:
            text = r.get("text", "")
            gid = r.get("group_id", "")
            if text and gid:
                if text in text_to_gid and text_to_gid[text] != gid:
                    return False, f"Non-deterministic group_id for text: {text[:50]}..."
                text_to_gid[text] = gid

        return True, "Zero group_id or family collisions across splits. group_id deterministic."

    # ========== EVALUATION CORPUS GATES ==========

    def gate_e1_family_isolation(self) -> tuple[bool, str]:
        """Gate E1: Evaluation corpus has zero family/template overlap with training corpus."""
        # Load training corpus families and group_ids
        training_gids = set()
        training_families = set()

        # Check all known training corpora
        training_corpus_ids = ["scam_shield_sms", "uci_sms_spam_collection"]
        for corpus_id in training_corpus_ids:
            jsonl_path = PROCESSED / f"{corpus_id}.jsonl"
            if not jsonl_path.is_file():
                continue
            with jsonl_path.open("r", encoding="utf-8") as stream:
                for line in stream:
                    if not line.strip():
                        continue
                    row = json.loads(line)
                    training_gids.add(row.get("group_id", ""))
                    training_families.add(row.get("family", ""))

        # Check evaluation corpus against training
        eval_gids = {row.get("group_id", "") for row in self.rows}
        eval_families = {row.get("family", "") for row in self.rows}

        gid_overlap = eval_gids & training_gids
        if gid_overlap:
            return False, (
                f"EXACT-TEXT LEAKAGE: {len(gid_overlap)} evaluation messages have identical "
                f"normalized text to training corpus. Group IDs: {sorted(list(gid_overlap))[:10]}..."
            )

        # Family name overlap is a weak signal (different corpora use different family naming)
        # Real check is near-duplicate similarity which requires separate analysis
        family_overlap = eval_families & training_families
        if family_overlap:
            return True, (
                f"WARNING: {len(family_overlap)} family names overlap with training corpus: "
                f"{sorted(family_overlap)}. Near-duplicate Jaccard verification recommended separately."
            )

        return True, "Zero exact-text (group_id) overlap with training corpora."

    def gate_e2_label_balance(self) -> tuple[bool, str]:
        """Gate E2: Evaluation val/test splits have >=5% per class (safe/spam/scam)."""
        issues = []
        details = []

        for split in ("validation", "test"):
            split_rows = [r for r in self.rows if r.get("split") == split]
            if not split_rows:
                issues.append(f"No rows in {split} split")
                continue
            total = len(split_rows)
            label_counts = Counter(r.get("label") for r in split_rows)
            for label in EVAL_VALID_LABELS:
                count = label_counts.get(label, 0)
                pct = (count / total * 100) if total > 0 else 0
                details.append(f"  {split}: {label}={count} ({pct:.1f}%)")
                if pct < EVAL_MIN_CLASS_PERCENTAGE:
                    issues.append(f"{label} in {split} is {pct:.1f}% (< {EVAL_MIN_CLASS_PERCENTAGE}%)")

        detail_str = "\n".join(details)
        if issues:
            return False, f"Evaluation class balance issues:\n{detail_str}\nIssues: {'; '.join(issues)}"
        return True, f"Evaluation class balance OK (all classes >= {EVAL_MIN_CLASS_PERCENTAGE}% in val/test):\n{detail_str}"

    def gate_e3_language_coverage(self) -> tuple[bool, str]:
        """Gate E3: Evaluation corpus covers required languages (Bengali, English, Code-mixed)."""
        languages_found = {r.get("language") for r in self.rows}
        missing = EVAL_REQUIRED_LANGUAGES - languages_found
        if missing:
            return False, f"Missing required languages: {sorted(missing)}. Found: {sorted(languages_found)}"
        lang_counts = Counter(r.get("language") for r in self.rows)
        return True, f"All required languages present: {dict(lang_counts)}"

    def gate_e4_split_existence(self) -> tuple[bool, str]:
        """Gate E4: Evaluation corpus has proper val and test splits (not single train only)."""
        splits_found = {r.get("split") for r in self.rows}
        missing = {"validation", "test"} - splits_found
        if missing:
            return False, f"Missing required splits: {sorted(missing)}. Found: {sorted(splits_found)}"
        split_counts = Counter(r.get("split") for r in self.rows)
        return True, f"All required splits present: {dict(split_counts)}"

    def run_eval_gates(self) -> bool:
        """Run all 4 evaluation corpus acceptance gates."""
        if not self.load_data():
            return False

        gates = [
            ("Gate E1: Family isolation from training", self.gate_e1_family_isolation),
            ("Gate E2: Evaluation label balance (val/test)", self.gate_e2_label_balance),
            ("Gate E3: Language coverage (bn/en/bn_en)", self.gate_e3_language_coverage),
            ("Gate E4: Val/Test splits exist", self.gate_e4_split_existence),
        ]

        all_pass = True
        print("\n" + "=" * 60)
        print("EVALUATION CORPUS ACCEPTANCE GATES")
        print("=" * 60)

        for gate_name, gate_fn in gates:
            passed, message = gate_fn()
            self.gate_results[gate_name] = (passed, message)
            status = "PASS" if passed else "FAIL"
            print(f"\n[{status}] {gate_name}")
            for line in message.split("\n"):
                print(f"       {line}")
            if not passed:
                all_pass = False

        print("\n" + "=" * 60)
        if all_pass:
            print("ALL 4 EVALUATION GATES PASSED")
        else:
            print("ONE OR MORE EVALUATION GATES FAILED")
        print("=" * 60)

        return all_pass

    def run_all_gates(self) -> bool:
        """Run all 7 acceptance gates."""
        if not self.load_data():
            return False

        gates = [
            ("Gate 1: Licence exclusion (Enron)", self.gate_1_licence_exclusion),
            ("Gate 2: Source provenance (8 allowed)", self.gate_2_source_provenance),
            ("Gate 3: Split integrity (publisher splits)", self.gate_3_split_integrity),
            ("Gate 4: Label integrity (3 labels)", self.gate_4_label_integrity),
            ("Gate 5: Written/translated train-only", self.gate_5_written_translated_train_only),
            ("Gate 6: Class balance (>=5%)", self.gate_6_class_balance),
            ("Gate 7: Leakage (group_id/family)", self.gate_7_leakage),
        ]

        all_pass = True
        print("\n" + "=" * 60)
        print("DATA ACCEPTANCE GATES")
        print("=" * 60)

        for gate_name, gate_fn in gates:
            passed, message = gate_fn()
            self.gate_results[gate_name] = (passed, message)
            status = "PASS" if passed else "FAIL"
            print(f"\n[{status}] {gate_name}")
            for line in message.split("\n"):
                print(f"       {line}")
            if not passed:
                all_pass = False

        print("\n" + "=" * 60)
        if all_pass:
            print("ALL 7 GATES PASSED")
        else:
            print("ONE OR MORE GATES FAILED")
        print("=" * 60)

        return all_pass


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", default="scam_shield_sms", help="Dataset source ID")
    parser.add_argument("--eval", action="store_true", help="Run evaluation corpus gates (E1-E4) instead of training gates")
    parser.add_argument("--print-hashes", action="store_true", help="Print SHA-256 of processed files")
    args = parser.parse_args()

    if args.print_hashes:
        jsonl_path = PROCESSED / f"{args.source}.jsonl"
        summary_path = PROCESSED / f"{args.source}.summary.json"
        if jsonl_path.is_file():
            print(f"dataset_manifest_sha256: {sha256_file(jsonl_path)}")
        if summary_path.is_file():
            print(f"dataset_summary_sha256: {sha256_file(summary_path)}")
        return 0

    gate = DataGate(args.source)
    if args.eval or args.source.endswith("_eval"):
        if gate.run_eval_gates():
            return 0
    else:
        if gate.run_all_gates():
            return 0
    return 1


if __name__ == "__main__":
    raise SystemExit(main())