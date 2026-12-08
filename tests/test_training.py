#!/usr/bin/env python3
"""Tests for TF-IDF + Logistic Regression training and evaluation."""
from __future__ import annotations

import importlib.util
import json
import shutil
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def load_script(name, relative_path):
    spec = importlib.util.spec_from_file_location(name, ROOT / relative_path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


training = load_script("train_tfidf_lr", "scripts/training/train_tfidf_lr.py")
evaluate = load_script("evaluate", "scripts/training/evaluate.py")
evaluate_cli = load_script("evaluate_tfidf_lr", "scripts/training/evaluate_tfidf_lr.py")


class TrainingTests(unittest.TestCase):
    def setUp(self):
        """Create temporary directories and minimal fixture data."""
        self.tmp_dir = Path(tempfile.mkdtemp(prefix="nocap_train_test_"))
        self.processed_dir = self.tmp_dir / ".training-data" / "processed"
        self.models_dir = self.tmp_dir / ".training-data" / "models" / "tfidf_lr"
        self.processed_dir.mkdir(parents=True)
        self.models_dir.mkdir(parents=True)

        # Monkey-patch paths
        self._original_processed = training.PROCESSED
        self._original_models = training.MODELS
        self._original_root = training.ROOT
        self._original_eval_processed = evaluate.PROCESSED

        training.PROCESSED = self.processed_dir
        training.MODELS = self.models_dir
        training.ROOT = self.tmp_dir  # For relative_to(ROOT) in save_model_artifacts
        evaluate.PROCESSED = self.processed_dir

        # Create minimal processed JSONL for testing
        self.source_id = "test_source"
        self._create_fixture_data()

    def tearDown(self):
        training.PROCESSED = self._original_processed
        training.MODELS = self._original_models
        training.ROOT = self._original_root
        evaluate.PROCESSED = self._original_eval_processed
        shutil.rmtree(self.tmp_dir, ignore_errors=True)

    def _create_fixture_data(self):
        """Create small balanced fixture dataset for testing."""
        # 12 samples per class = 36 total, balanced
        rows = []
        texts_per_class = {
            "safe": [
                "Hello how are you",
                "Meeting at 3pm",
                "Thanks for the update",
                "See you tomorrow",
                "Lunch is ready",
                "Call me back",
                "Good morning",
                "Have a nice day",
                "The report is done",
                "Please review this",
                "Meeting notes attached",
                "Weekend plans",
            ],
            "spam": [
                "Buy now limited offer",
                "Click here for discount",
                "Special promotion today",
                "Free gift with purchase",
                "Limited time deal",
                "Exclusive offer inside",
                "Shop now save big",
                "Clearance sale ends soon",
                "New collection available",
                "Subscribe for updates",
                "VIP access granted",
                "Don't miss out",
            ],
            "scam": [
                "Verify your account now",
                "Urgent security alert",
                "Your account is locked",
                "Click to claim prize",
                "Send money immediately",
                "Bitcoin investment opportunity",
                "Prince needs your help",
                "IRS owes you refund",
                "Package delivery failed",
                "Password reset required",
                "Bank account compromised",
                "You have won lottery",
            ],
        }

        # Assign splits: 8 train, 2 validation, 2 test per class
        for label, texts in texts_per_class.items():
            for i, text in enumerate(texts):
                if i < 8:
                    split = "train"
                elif i < 10:
                    split = "validation"
                else:
                    split = "test"
                rows.append({
                    "text": text,
                    "label": label,
                    "language": "en",
                    "channel": "sms",
                    "source_id": self.source_id,
                    "source_label": label,
                    "source": "test_source_component",
                    "origin": "real",
                    "family": f"fam_{label}_{i}",
                    "source_split": split,
                    "split": split,
                    "group_id": f"{label}{i:062d}",
                })

        # Write JSONL
        jsonl_path = self.processed_dir / f"{self.source_id}.jsonl"
        with jsonl_path.open("w", encoding="utf-8") as f:
            for row in rows:
                f.write(json.dumps(row) + "\n")

        # Write summary
        summary = {
            "rows": len(rows),
            "labels": {"safe": 12, "spam": 12, "scam": 12},
            "splits": {"train": 24, "validation": 6, "test": 6},
        }
        summary_path = self.processed_dir / f"{self.source_id}.summary.json"
        with summary_path.open("w", encoding="utf-8") as f:
            json.dump(summary, f, indent=2)

    def test_train_model_creates_artifacts(self):
        """Training should create model and provenance files."""
        provenance = training.train_model(
            texts=["hello", "buy now", "verify account"] * 4,  # 12 samples
            labels=["safe", "spam", "scam"] * 4,
            vectorizer_config={"max_features": 100, "ngram_range": (1, 1), "min_df": 1, "sublinear_tf": True},
            model_config={"C": 1.0, "max_iter": 100, "class_weight": "balanced", "solver": "lbfgs"},
            random_seed=42,
        )
        self.assertIsNotNone(provenance)

    def test_save_model_artifacts(self):
        """save_model_artifacts should write model and provenance."""
        from sklearn.pipeline import Pipeline
        from sklearn.feature_extraction.text import TfidfVectorizer
        from sklearn.linear_model import LogisticRegression

        pipeline = Pipeline([
            ("tfidf", TfidfVectorizer(max_features=100)),
            ("lr", LogisticRegression(random_state=42)),
        ])
        pipeline.fit(["hello", "buy now", "verify account"] * 4, ["safe", "spam", "scam"] * 4)

        provenance = training.save_model_artifacts(
            pipeline, self.source_id,
            vectorizer_config={"max_features": 100, "ngram_range": (1, 1), "min_df": 1, "sublinear_tf": True},
            model_config={"C": 1.0, "max_iter": 100, "class_weight": "balanced", "solver": "lbfgs"},
            random_seed=42,
            labels=["safe", "spam", "scam"],
        )

        model_path = self.models_dir / f"{self.source_id}_pipeline.joblib"
        prov_path = self.models_dir / f"{self.source_id}_provenance.json"

        self.assertTrue(model_path.is_file())
        self.assertTrue(prov_path.is_file())

        with prov_path.open("r") as f:
            prov = json.load(f)
        self.assertEqual(prov["labels"], ["safe", "spam", "scam"])
        self.assertFalse(prov["selected_on_validation"])
        self.assertFalse(prov["test_evaluated"])

    def test_load_train_data(self):
        """load_train_data should load only train split."""
        texts, labels = training.load_train_data(self.source_id)
        self.assertEqual(len(texts), 24)  # 8 per class * 3
        self.assertEqual(len(labels), 24)
        # All should be train split
        for label in labels:
            self.assertIn(label, ["safe", "spam", "scam"])

    def test_evaluate_split(self):
        """evaluate_split should compute metrics for a split."""
        from sklearn.pipeline import Pipeline
        from sklearn.feature_extraction.text import TfidfVectorizer
        from sklearn.linear_model import LogisticRegression

        # Train a quick model on fixture data
        texts, labels = training.load_train_data(self.source_id)
        pipeline = Pipeline([
            ("tfidf", TfidfVectorizer(max_features=100, ngram_range=(1, 1), min_df=1)),
            ("lr", LogisticRegression(random_state=42, max_iter=200, class_weight="balanced")),
        ])
        pipeline.fit(texts, labels)

        # Evaluate on validation
        result = evaluate.evaluate_split(pipeline, self.source_id, "validation", ["safe", "spam", "scam"])

        self.assertEqual(result["split"], "validation")
        self.assertEqual(result["n_samples"], 6)  # 2 per class
        self.assertIn("per_class_metrics", result)
        self.assertIn("confusion_matrix", result)
        self.assertIn("pr_auc", result)
        self.assertIn("calibration", result)
        self.assertIn("breakdown_by_source", result)
        self.assertIn("breakdown_by_origin", result)
        self.assertIn("breakdown_by_channel", result)
        self.assertIn("fp_fn_analysis", result)

        # Check per-class metrics structure
        for label in ["safe", "spam", "scam"]:
            self.assertIn(label, result["per_class_metrics"])
            m = result["per_class_metrics"][label]
            self.assertIn("precision", m)
            self.assertIn("recall", m)
            self.assertIn("f1", m)
            self.assertIn("support", m)

        # Check confusion matrix is 3x3
        cm = result["confusion_matrix"]
        self.assertEqual(len(cm), 3)
        self.assertEqual(len(cm[0]), 3)

    def test_compute_per_class_metrics(self):
        """compute_per_class_metrics should return correct structure."""
        y_true = ["safe", "spam", "scam", "safe", "spam"]
        y_pred = ["safe", "spam", "safe", "safe", "scam"]
        labels = ["safe", "spam", "scam"]

        metrics = evaluate.compute_per_class_metrics(y_true, y_pred, labels)

        for label in labels:
            self.assertIn(label, metrics)
            self.assertIn("precision", metrics[label])
            self.assertIn("recall", metrics[label])
            self.assertIn("f1", metrics[label])
            self.assertIn("support", metrics[label])

        self.assertIn("macro_avg", metrics)
        self.assertIn("micro_avg", metrics)
        self.assertIn("weighted_avg", metrics)

    def test_compute_confusion_matrix(self):
        """compute_confusion_matrix should return 3x3 matrix."""
        y_true = ["safe", "spam", "scam", "safe", "spam"]
        y_pred = ["safe", "spam", "safe", "safe", "scam"]
        labels = ["safe", "spam", "scam"]

        cm = evaluate.compute_confusion_matrix(y_true, y_pred, labels)
        self.assertEqual(len(cm), 3)
        self.assertEqual(len(cm[0]), 3)
        # Diagonal should have correct predictions
        self.assertEqual(cm[0][0], 2)  # safe->safe
        self.assertEqual(cm[1][1], 1)  # spam->spam
        self.assertEqual(cm[2][2], 0)  # scam->scam (none correct)

    def test_find_false_positives_negatives(self):
        """find_false_positives_negatives should categorize errors."""
        y_true = ["safe", "spam", "scam"]
        y_pred = ["spam", "safe", "spam"]
        texts = ["safe text", "spam text", "scam text"]
        rows = [
            {"source": "src1", "origin": "real", "channel": "sms"},
            {"source": "src2", "origin": "real", "channel": "sms"},
            {"source": "src3", "origin": "real", "channel": "sms"},
        ]

        fp_fn = evaluate.find_false_positives_negatives(y_true, y_pred, texts, rows, ["safe", "spam", "scam"])

        self.assertIn("false_positives", fp_fn)
        self.assertIn("false_negatives", fp_fn)

        # safe->spam false positive
        self.assertEqual(len(fp_fn["false_positives"]["safe->spam"]), 1)
        # spam->safe false negative
        self.assertEqual(len(fp_fn["false_negatives"]["spam->safe"]), 1)
        # scam->spam false negative
        self.assertEqual(len(fp_fn["false_negatives"]["scam->spam"]), 1)

    def test_breakdown_metrics(self):
        """compute_breakdown_metrics should group by metadata field."""
        y_true = ["safe", "spam", "scam", "safe"]
        y_pred = ["safe", "spam", "safe", "safe"]
        rows = [
            {"source": "src1", "origin": "real", "channel": "sms"},
            {"source": "src1", "origin": "real", "channel": "sms"},
            {"source": "src2", "origin": "written", "channel": "chat"},
            {"source": "src2", "origin": "translated", "channel": "email"},
        ]

        breakdown = evaluate.compute_breakdown_metrics(y_true, y_pred, rows, ["safe", "spam", "scam"], "source")

        self.assertIn("src1", breakdown)
        self.assertIn("src2", breakdown)
        self.assertIn("n_samples", breakdown["src1"])
        self.assertEqual(breakdown["src1"]["n_samples"], 2)


if __name__ == "__main__":
    unittest.main()