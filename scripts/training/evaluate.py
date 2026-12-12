#!/usr/bin/env python3
"""Shared evaluation utilities for TF-IDF + Logistic Regression."""
from __future__ import annotations

import json
import numpy as np
from pathlib import Path
from sklearn.metrics import (
    precision_recall_fscore_support,
    confusion_matrix,
    classification_report,
    precision_recall_curve,
    auc,
    roc_auc_score,
)
from sklearn.calibration import calibration_curve

PROCESSED = Path(__file__).resolve().parents[2] / ".training-data" / "processed"


def load_split_data(source_id: str, split: str) -> tuple[list[str], list[str]]:
    """Load texts and labels for a specific split from processed JSONL."""
    jsonl_path = PROCESSED / f"{source_id}.jsonl"
    if not jsonl_path.is_file():
        raise FileNotFoundError(f"Processed data not found: {jsonl_path}")

    texts = []
    labels = []
    with jsonl_path.open("r", encoding="utf-8") as f:
        for line in f:
            if not line.strip():
                continue
            row = json.loads(line)
            if row.get("split") == split:
                texts.append(row["text"])
                labels.append(row["label"])
    return texts, labels


def load_split_data_with_metadata(source_id: str, split: str) -> list[dict]:
    """Load full rows for a specific split with all metadata."""
    jsonl_path = PROCESSED / f"{source_id}.jsonl"
    if not jsonl_path.is_file():
        raise FileNotFoundError(f"Processed data not found: {jsonl_path}")

    rows = []
    with jsonl_path.open("r", encoding="utf-8") as f:
        for line in f:
            if not line.strip():
                continue
            row = json.loads(line)
            if row.get("split") == split:
                rows.append(row)
    return rows


def compute_per_class_metrics(y_true: list[str], y_pred: list[str], labels: list[str]) -> dict:
    """Compute per-class precision, recall, F1, support."""
    precision, recall, f1, support = precision_recall_fscore_support(
        y_true, y_pred, labels=labels, zero_division=0
    )

    metrics = {}
    for i, label in enumerate(labels):
        metrics[label] = {
            "precision": float(precision[i]),
            "recall": float(recall[i]),
            "f1": float(f1[i]),
            "support": int(support[i]),
        }

    # Macro, micro, weighted averages
    macro_precision, macro_recall, macro_f1, _ = precision_recall_fscore_support(
        y_true, y_pred, labels=labels, average="macro", zero_division=0
    )
    micro_precision, micro_recall, micro_f1, _ = precision_recall_fscore_support(
        y_true, y_pred, labels=labels, average="micro", zero_division=0
    )
    weighted_precision, weighted_recall, weighted_f1, _ = precision_recall_fscore_support(
        y_true, y_pred, labels=labels, average="weighted", zero_division=0
    )

    metrics["macro_avg"] = {
        "precision": float(macro_precision),
        "recall": float(macro_recall),
        "f1": float(macro_f1),
    }
    metrics["micro_avg"] = {
        "precision": float(micro_precision),
        "recall": float(micro_recall),
        "f1": float(micro_f1),
    }
    metrics["weighted_avg"] = {
        "precision": float(weighted_precision),
        "recall": float(weighted_recall),
        "f1": float(weighted_f1),
    }

    return metrics


def compute_confusion_matrix(y_true: list[str], y_pred: list[str], labels: list[str]) -> list[list[int]]:
    """Compute confusion matrix as list of lists."""
    cm = confusion_matrix(y_true, y_pred, labels=labels)
    return cm.tolist()


def compute_pr_auc(y_true: list[str], y_proba: np.ndarray, labels: list[str]) -> dict:
    """Compute PR-AUC per class (one-vs-rest)."""
    # Binarize labels for one-vs-rest
    from sklearn.preprocessing import label_binarize
    y_true_bin = label_binarize(y_true, classes=labels)

    pr_auc = {}
    for i, label in enumerate(labels):
        if len(np.unique(y_true_bin[:, i])) < 2:
            pr_auc[label] = 0.0
            continue
        precision, recall, _ = precision_recall_curve(y_true_bin[:, i], y_proba[:, i])
        pr_auc[label] = float(auc(recall, precision))

    return pr_auc


def compute_calibration(y_true: list[str], y_proba: np.ndarray, labels: list[str], n_bins: int = 10) -> dict:
    """Compute calibration metrics (ECE, reliability diagram data)."""
    # For multi-class, compute ECE per class and average
    from sklearn.preprocessing import label_binarize
    y_true_bin = label_binarize(y_true, classes=labels)

    calibration_data = {}
    ece_values = []

    for i, label in enumerate(labels):
        prob_true, prob_pred = calibration_curve(
            y_true_bin[:, i], y_proba[:, i], n_bins=n_bins, strategy="uniform"
        )
        # Expected Calibration Error - use the actual bins from calibration_curve
        # calibration_curve may return fewer bins if insufficient samples
        n_actual_bins = len(prob_true)
        if n_actual_bins == 0:
            ece = 0.0
        else:
            # Compute bin edges that match calibration_curve's output
            bin_edges = np.linspace(0, 1, n_bins + 1)
            bin_counts = np.histogram(y_proba[:, i], bins=bin_edges)[0]
            # Use only the bins that calibration_curve actually returned
            bin_weights = bin_counts[:n_actual_bins] / len(y_proba[:, i])
            ece = np.sum(bin_weights * np.abs(prob_true - prob_pred))
        ece_values.append(ece)

        calibration_data[label] = {
            "prob_true": prob_true.tolist(),
            "prob_pred": prob_pred.tolist(),
            "ece": float(ece),
        }

    calibration_data["mean_ece"] = float(np.mean(ece_values))
    return calibration_data


def compute_breakdown_metrics(
    y_true: list[str],
    y_pred: list[str],
    rows: list[dict],
    labels: list[str],
    group_by: str,
) -> dict:
    """Compute metrics broken down by a metadata field (source, origin, channel)."""
    # Group rows by the specified field
    groups = {}
    for i, row in enumerate(rows):
        key = row.get(group_by, "unknown")
        if key not in groups:
            groups[key] = {"y_true": [], "y_pred": []}
        groups[key]["y_true"].append(y_true[i])
        groups[key]["y_pred"].append(y_pred[i])

    breakdown = {}
    for key, data in groups.items():
        if len(data["y_true"]) == 0:
            continue
        breakdown[key] = compute_per_class_metrics(data["y_true"], data["y_pred"], labels)
        breakdown[key]["n_samples"] = len(data["y_true"])

    return breakdown


def find_false_positives_negatives(
    y_true: list[str],
    y_pred: list[str],
    texts: list[str],
    rows: list[dict],
    labels: list[str],
) -> dict:
    """Find false positives and false negatives with text snippets."""
    fp_examples = {"safe->spam": [], "safe->scam": [], "spam->scam": [], "scam->spam": []}
    fn_examples = {"spam->safe": [], "scam->safe": [], "scam->spam": [], "spam->scam": []}

    for i, (true_label, pred_label) in enumerate(zip(y_true, y_pred)):
        text = texts[i][:200]  # Truncate for readability
        row = rows[i]
        source = row.get("source", "unknown")
        origin = row.get("origin", "unknown")
        channel = row.get("channel", "unknown")

        if true_label == "safe" and pred_label == "spam":
            fp_examples["safe->spam"].append({"text": text, "source": source, "origin": origin, "channel": channel})
        elif true_label == "safe" and pred_label == "scam":
            fp_examples["safe->scam"].append({"text": text, "source": source, "origin": origin, "channel": channel})
        elif true_label == "spam" and pred_label == "scam":
            fp_examples["spam->scam"].append({"text": text, "source": source, "origin": origin, "channel": channel})
        elif true_label == "scam" and pred_label == "spam":
            fp_examples["scam->spam"].append({"text": text, "source": source, "origin": origin, "channel": channel})

        if true_label == "spam" and pred_label == "safe":
            fn_examples["spam->safe"].append({"text": text, "source": source, "origin": origin, "channel": channel})
        elif true_label == "scam" and pred_label == "safe":
            fn_examples["scam->safe"].append({"text": text, "source": source, "origin": origin, "channel": channel})
        elif true_label == "scam" and pred_label == "spam":
            fn_examples["scam->spam"].append({"text": text, "source": source, "origin": origin, "channel": channel})
        elif true_label == "spam" and pred_label == "scam":
            fn_examples["spam->scam"].append({"text": text, "source": source, "origin": origin, "channel": channel})

    # Limit examples per category
    for cat in fp_examples:
        fp_examples[cat] = fp_examples[cat][:10]
    for cat in fn_examples:
        fn_examples[cat] = fn_examples[cat][:10]

    return {
        "false_positives": fp_examples,
        "false_negatives": fn_examples,
    }


def evaluate_split(
    pipeline,
    source_id: str,
    split: str,
    labels: list[str],
) -> dict:
    """Evaluate model on a specific split."""
    # Load data
    texts, y_true = load_split_data(source_id, split)
    rows = load_split_data_with_metadata(source_id, split)

    if len(texts) == 0:
        return {"error": f"No data in {split} split"}

    # Predict
    y_pred = pipeline.predict(texts)
    y_proba = pipeline.predict_proba(texts)

    # Ensure probability columns match label order
    label_to_idx = {label: i for i, label in enumerate(pipeline.classes_)}
    proba_ordered = np.zeros((len(y_proba), len(labels)))
    for i, label in enumerate(labels):
        if label in label_to_idx:
            proba_ordered[:, i] = y_proba[:, label_to_idx[label]]

    # Compute metrics
    metrics = compute_per_class_metrics(y_true, y_pred, labels)
    cm = compute_confusion_matrix(y_true, y_pred, labels)
    pr_auc = compute_pr_auc(y_true, proba_ordered, labels)
    calibration = compute_calibration(y_true, proba_ordered, labels)
    breakdown_source = compute_breakdown_metrics(y_true, y_pred, rows, labels, "source")
    breakdown_origin = compute_breakdown_metrics(y_true, y_pred, rows, labels, "origin")
    breakdown_channel = compute_breakdown_metrics(y_true, y_pred, rows, labels, "channel")
    fp_fn = find_false_positives_negatives(y_true, y_pred, texts, rows, labels)

    return {
        "split": split,
        "n_samples": len(texts),
        "per_class_metrics": metrics,
        "confusion_matrix": cm,
        "labels": labels,
        "pr_auc": pr_auc,
        "calibration": calibration,
        "breakdown_by_source": breakdown_source,
        "breakdown_by_origin": breakdown_origin,
        "breakdown_by_channel": breakdown_channel,
        "fp_fn_analysis": fp_fn,
    }


def save_evaluation_report(report: dict, output_path: Path) -> None:
    """Save evaluation report as JSON."""
    output_path.parent.mkdir(parents=True, exist_ok=True)
    with output_path.open("w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)
    print(f"Saved evaluation report to {output_path}")