#!/usr/bin/env python3
"""Evaluate TF-IDF + Logistic Regression model on validation and test splits."""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import joblib

# Add scripts/training to path for local module imports
TRAINING_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TRAINING_DIR))

from evaluate import evaluate_split, save_evaluation_report

ROOT = Path(__file__).resolve().parents[2]
MODELS = ROOT / ".training-data" / "models" / "tfidf_lr"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, help="Dataset source ID (e.g., scam_shield_sms)")
    parser.add_argument("--model-dir", default=None, help="Model directory (default: .training-data/models/tfidf_lr)")
    parser.add_argument("--splits", nargs="+", default=["validation", "test"], help="Splits to evaluate")
    parser.add_argument("--output", default=None, help="Output JSON report path")
    args = parser.parse_args()

    try:
        model_dir = Path(args.model_dir) if args.model_dir else MODELS
        model_path = model_dir / f"{args.source}_pipeline.joblib"
        provenance_path = model_dir / f"{args.source}_provenance.json"

        if not model_path.is_file():
            raise FileNotFoundError(f"Model not found: {model_path}. Run train_tfidf_lr.py first.")

        # Load model and provenance
        print(f"Loading model from {model_path}...")
        pipeline = joblib.load(model_path)

        with provenance_path.open("r", encoding="utf-8") as f:
            provenance = json.load(f)

        labels = provenance.get("labels", ["safe", "spam", "scam"])
        print(f"Model labels: {labels}")

        # Evaluate on each split
        report = {
            "model_provenance": provenance,
            "evaluations": {},
        }

        for split in args.splits:
            print(f"\nEvaluating on {split} split...")
            eval_result = evaluate_split(pipeline, args.source, split, labels)
            report["evaluations"][split] = eval_result

            # Print summary
            if "error" not in eval_result:
                metrics = eval_result["per_class_metrics"]
                print(f"  {split}: n={eval_result['n_samples']}")
                for label in labels:
                    m = metrics.get(label, {})
                    print(f"    {label}: P={m.get('precision', 0):.3f} R={m.get('recall', 0):.3f} F1={m.get('f1', 0):.3f} (n={m.get('support', 0)})")
                macro = metrics.get("macro_avg", {})
                print(f"  Macro F1: {macro.get('f1', 0):.3f}")

        # Save report
        output_path = Path(args.output) if args.output else MODELS / f"{args.source}_evaluation_report.json"
        save_evaluation_report(report, output_path)

        print("\nEvaluation complete!")
        return 0

    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        import traceback
        traceback.print_exc()
        return 1


if __name__ == "__main__":
    raise SystemExit(main())