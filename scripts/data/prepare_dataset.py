#!/usr/bin/env python3
"""Normalize approved SMS corpora and create deterministic leakage-aware splits."""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RAW = ROOT / ".training-data" / "raw"
PROCESSED = ROOT / ".training-data" / "processed"
LABELS = {"safe", "spam", "phishing", "scam", "uncertain"}


def normalize_text(text: str) -> str:
    text = text.replace("\\ufeff", "").strip()
    text = re.sub(r"\\s+", " ", text)
    return text


def group_key(text: str) -> str:
    # Exact normalized-message grouping prevents identical copies crossing splits.
    canonical = normalize_text(text).casefold()
    return hashlib.sha256(canonical.encode("utf-8")).hexdigest()


def load_uci(source: dict) -> list[dict]:
    path = RAW / source["id"] / source["member"]
    if not path.is_file():
        raise FileNotFoundError(f"Dataset not downloaded: run download_datasets.py first ({path})")
    rows = []
    with path.open("r", encoding=source.get("encoding", "utf-8"), errors="strict") as stream:
        for line_number, line in enumerate(stream, 1):
            line = line.rstrip("\\r\\n")
            if not line:
                continue
            try:
                raw_label, raw_text = line.split("\\t", 1)
            except ValueError as exc:
                raise ValueError(f"Malformed TSV row at line {line_number}") from exc
            if raw_label not in source["label_map"]:
                raise ValueError(f"Unexpected source label {raw_label!r} at line {line_number}")
            text = normalize_text(raw_text)
            if not text:
                raise ValueError(f"Empty message at line {line_number}")
            rows.append({
                "text": text,
                "label": source["label_map"][raw_label],
                "language": "unknown",
                "channel": "sms",
                "source_id": source["id"],
                "source_label": raw_label,
                "origin": "published_dataset",
                "group_id": group_key(text),
            })
    return rows


def assign_splits(rows: list[dict]) -> None:
    # Stable hash assignment groups exact duplicate messages into the same split.
    for row in rows:
        bucket = int(row["group_id"][:8], 16) % 100
        row["split"] = "train" if bucket < 80 else ("validation" if bucket < 90 else "test")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, help="Approved source ID")
    args = parser.parse_args()
    try:
        registry = json.loads((ROOT / "dataset_sources.json").read_text(encoding="utf-8"))
        source = next(item for item in registry["sources"] if item["id"] == args.source)
        if source.get("status") != "approved_for_download":
            raise PermissionError("Source is not approved for automated processing.")
        if source["id"] != "uci_sms_spam_collection":
            raise ValueError("No audited parser is implemented for this source yet.")
        rows = load_uci(source)
        assign_splits(rows)
        PROCESSED.mkdir(parents=True, exist_ok=True)
        output = PROCESSED / f"{source['id']}.jsonl"
        with output.open("w", encoding="utf-8") as stream:
            for row in rows:
                if row["label"] not in LABELS:
                    raise ValueError(f"Invalid normalized label: {row['label']}")
                stream.write(json.dumps(row, ensure_ascii=False) + "\\n")
        counts = {
            "rows": len(rows),
            "labels": dict(Counter(row["label"] for row in rows)),
            "splits": dict(Counter(row["split"] for row in rows)),
            "source_id": source["id"],
            "warning": "UCI spam labels are not scam/phishing labels; do not relabel them as scams."
        }
        (PROCESSED / f"{source['id']}.summary.json").write_text(
            json.dumps(counts, indent=2) + "\\n", encoding="utf-8"
        )
        print(json.dumps(counts, indent=2))
        print(f"Prepared dataset: {output}")
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
