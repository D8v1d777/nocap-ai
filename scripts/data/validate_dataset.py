#!/usr/bin/env python3
"""Validate Scam Shield SMS v2.0 processed dataset against 7 data acceptance gates."""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROCESSED = ROOT / ".training-data" / "processed"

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

        if group_id_leaks or family_leaks:
            msg = []
            if group_id_leaks:
                msg.append(f"Exact-text leakage: {len(group_id_leaks)} group_ids in multiple splits")
            if family_leaks:
                msg.append(f"Family leakage: {len(family_leaks)} families in multiple splits")
            return False, "; ".join(msg)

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
    if gate.run_all_gates():
        return 0
    return 1


if __name__ == "__main__":
    raise SystemExit(main())