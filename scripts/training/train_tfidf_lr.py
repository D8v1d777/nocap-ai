#!/usr/bin/env python3
"""Train TF-IDF + Logistic Regression baseline on Scam Shield SMS v2.0."""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

import joblib
import numpy as np
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import Pipeline

ROOT = Path(__file__).resolve().parents[2]
PROCESSED = ROOT / ".training-data" / "processed"
MODELS = ROOT / ".training-data" / "models" / "tfidf_lr"


def get_git_sha() -> str:
    """Get current git commit SHA."""
    try:
        result = subprocess.run(
            ["git", "rev-parse", "HEAD"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=True,
        )
        return result.stdout.strip()
    except Exception:
        return "unknown"


def sha256_file(path: Path) -> str:
    """Compute SHA-256 of a file."""
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def load_train_data(source_id: str) -> tuple[list[str], list[str]]:
    """Load training texts and labels from processed JSONL."""
    jsonl_path = PROCESSED / f"{source_id}.jsonl"
    if not jsonl_path.is_file():
        raise FileNotFoundError(f"Processed data not found: {jsonl_path}. Run prepare_dataset.py first.")

    texts = []
    labels = []
    with jsonl_path.open("r", encoding="utf-8") as f:
        for line in f:
            if not line.strip():
                continue
            row = json.loads(line)
            if row.get("split") == "train":
                texts.append(row["text"])
                labels.append(row["label"])
    return texts, labels


def train_model(
    texts: list[str],
    labels: list[str],
    vectorizer_config: dict,
    model_config: dict,
    random_seed: int,
) -> Pipeline:
    """Train TF-IDF + Logistic Regression pipeline."""
    vectorizer = TfidfVectorizer(**vectorizer_config)
    model = LogisticRegression(**model_config, random_state=random_seed)

    pipeline = Pipeline([
        ("tfidf", vectorizer),
        ("lr", model),
    ])

    pipeline.fit(texts, labels)
    return pipeline


def save_model_artifacts(
    pipeline: Pipeline,
    source_id: str,
    vectorizer_config: dict,
    model_config: dict,
    random_seed: int,
    labels: list[str],
) -> dict:
    """Save model, vectorizer, and provenance metadata."""
    MODELS.mkdir(parents=True, exist_ok=True)

    # Save pipeline (includes vectorizer and model)
    model_path = MODELS / f"{source_id}_pipeline.joblib"
    joblib.dump(pipeline, model_path)

    # Prepare provenance metadata
    jsonl_path = PROCESSED / f"{source_id}.jsonl"
    summary_path = PROCESSED / f"{source_id}.summary.json"

    provenance = {
        "training_commit": get_git_sha(),
        "dataset_manifest_sha256": sha256_file(jsonl_path) if jsonl_path.is_file() else None,
        "dataset_summary_sha256": sha256_file(summary_path) if summary_path.is_file() else None,
        "vectorizer_config": vectorizer_config,
        "model_config": model_config,
        "random_seed": random_seed,
        "train_timestamp_utc": datetime.now(timezone.utc).isoformat(),
        "labels": labels,
        "model_path": str(model_path.relative_to(ROOT)),
        "selected_on_validation": False,
        "test_evaluated": False,
    }

    provenance_path = MODELS / f"{source_id}_provenance.json"
    with provenance_path.open("w", encoding="utf-8") as f:
        json.dump(provenance, f, indent=2)

    print(f"Saved model to {model_path}")
    print(f"Saved provenance to {provenance_path}")
    return provenance


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, help="Dataset source ID (e.g., scam_shield_sms)")
    parser.add_argument("--max-features", type=int, default=10000, help="TF-IDF max features")
    parser.add_argument("--ngram-min", type=int, default=1, help="TF-IDF n-gram min")
    parser.add_argument("--ngram-max", type=int, default=2, help="TF-IDF n-gram max")
    parser.add_argument("--min-df", type=int, default=2, help="TF-IDF min document frequency")
    parser.add_argument("--C", type=float, default=1.0, help="Logistic Regression C parameter")
    parser.add_argument("--max-iter", type=int, default=1000, help="Logistic Regression max iterations")
    parser.add_argument("--class-weight", default="balanced", help="Logistic Regression class_weight")
    parser.add_argument("--random-seed", type=int, default=42, help="Random seed for reproducibility")
    args = parser.parse_args()

    try:
        # Load training data
        print(f"Loading training data for {args.source}...")
        texts, labels = load_train_data(args.source)
        print(f"Loaded {len(texts)} training samples")

        # Get unique labels in sorted order for consistency
        unique_labels = sorted(set(labels))
        print(f"Labels: {unique_labels}")

        # Build configurations
        vectorizer_config = {
            "max_features": args.max_features,
            "ngram_range": (args.ngram_min, args.ngram_max),
            "min_df": args.min_df,
            "sublinear_tf": True,
        }

        model_config = {
            "C": args.C,
            "max_iter": args.max_iter,
            "class_weight": args.class_weight if args.class_weight != "none" else None,
            "solver": "lbfgs",
            # multi_class removed: default is "multinomial" for lbfgs solver with multi-class (sklearn >= 1.5)
        }

        # Train model
        print("Training TF-IDF + Logistic Regression...")
        pipeline = train_model(texts, labels, vectorizer_config, model_config, args.random_seed)

        # Save artifacts
        provenance = save_model_artifacts(
            pipeline, args.source, vectorizer_config, model_config, args.random_seed, unique_labels
        )

        print("\nTraining complete!")
        print(f"Provenance: {json.dumps(provenance, indent=2)}")

    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        import traceback
        traceback.print_exc()
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())