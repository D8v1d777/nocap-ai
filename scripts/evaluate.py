#!/usr/bin/env python3
"""
Evaluation Script for Indian Scam Detector

Evaluates model on human-written test set.
Calculates precision, recall, F1, FPR per class and language.
"""

import os
import sys
import argparse
import logging
import json
from pathlib import Path
from collections import defaultdict
from sklearn.metrics import (
    accuracy_score, precision_score, recall_score, f1_score,
    classification_report, confusion_matrix
)

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)


# Label mapping
LABEL_MAP = {
    'safe': 0,
    'suspicious': 1,
    'scam': 2,
    'Safe': 0,
    'Suspicious': 1,
    'Scam': 2,
}

LABEL_NAMES = ['Safe', 'Suspicious', 'Scam']


def load_test_set(test_path: str):
    """Load human-written test set"""
    with open(test_path, 'r', encoding='utf-8') as f:
        data = json.load(f)

    # Handle different formats
    if isinstance(data, list):
        samples = data
    elif isinstance(data, dict) and 'samples' in data:
        samples = data['samples']
    else:
        raise ValueError("Test set must be a list or dict with 'samples' key")

    texts = []
    labels = []
    languages = []

    for sample in samples:
        texts.append(sample.get('text', ''))
        label = sample.get('label', sample.get('verdict', 'safe'))
        labels.append(LABEL_MAP.get(label.lower(), 0))
        languages.append(sample.get('language', 'en'))

    return texts, labels, languages


def load_predictions(pred_path: str):
    """Load model predictions"""
    with open(pred_path, 'r', encoding='utf-8') as f:
        data = json.load(f)

    if isinstance(data, list):
        predictions = data
    elif isinstance(data, dict) and 'predictions' in data:
        predictions = data['predictions']
    else:
        raise ValueError("Predictions must be a list or dict with 'predictions' key")

    preds = []
    for p in predictions:
        label = p.get('verdict', p.get('label', 'safe'))
        preds.append(LABEL_MAP.get(label.lower(), 0))

    return preds


def evaluate_model(
    model_path: str,
    texts: list,
    labels: list,
    languages: list,
    batch_size: int = 32
):
    """Run model inference on test set"""
    try:
        import onnxruntime as ort
        import numpy as np

        logger.info(f"Loading model: {model_path}")

        session_options = ort.SessionOptions()
        session_options.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
        session = ort.InferenceSession(model_path, session_options, providers=['CPUExecutionProvider'])

        input_names = [i.name for i in session.get_inputs()]

        predictions = []

        # Simple tokenizer (placeholder - replace with real tokenizer)
        def simple_tokenize(text, max_len=128):
            tokens = text.lower().split()[:max_len-2]
            input_ids = [101] + [hash(t) % 30000 + 1000 for t in tokens] + [102]
            attention_mask = [1] * len(input_ids)
            # Pad
            while len(input_ids) < max_len:
                input_ids.append(0)
                attention_mask.append(0)
            return input_ids[:max_len], attention_mask[:max_len]

        for i, text in enumerate(texts):
            input_ids, attention_mask = simple_tokenize(text)

            feeds = {
                input_names[0]: np.array([input_ids], dtype=np.int64),
                input_names[1]: np.array([attention_mask], dtype=np.int64),
            }

            outputs = session.run(None, feeds)
            logits = outputs[0][0]

            # Softmax
            exp_logits = np.exp(logits - np.max(logits))
            probs = exp_logits / np.sum(exp_logits)

            pred = np.argmax(probs)
            predictions.append(int(pred))

            if (i + 1) % 100 == 0:
                logger.info(f"Processed {i + 1}/{len(texts)} samples")

        return predictions

    except ImportError:
        logger.error("onnxruntime not installed")
        return None
    except Exception as e:
        logger.error(f"Evaluation failed: {e}")
        return None


def calculate_metrics(y_true, y_pred, labels=None):
    """Calculate all metrics"""
    if labels is None:
        labels = [0, 1, 2]

    metrics = {}

    # Overall accuracy
    metrics['accuracy'] = accuracy_score(y_true, y_pred)

    # Per-class metrics
    precision = precision_score(y_true, y_pred, labels=labels, average=None, zero_division=0)
    recall = recall_score(y_true, y_pred, labels=labels, average=None, zero_division=0)
    f1 = f1_score(y_true, y_pred, labels=labels, average=None, zero_division=0)

    for i, label in enumerate(LABEL_NAMES):
        metrics[f'{label.lower()}_precision'] = float(precision[i])
        metrics[f'{label.lower()}_recall'] = float(recall[i])
        metrics[f'{label.lower()}_f1'] = float(f1[i])

    # Macro averages
    metrics['macro_precision'] = float(np.mean(precision))
    metrics['macro_recall'] = float(np.mean(recall))
    metrics['macro_f1'] = float(np.mean(f1))

    # Weighted averages
    metrics['weighted_precision'] = float(precision_score(y_true, y_pred, average='weighted', zero_division=0))
    metrics['weighted_recall'] = float(recall_score(y_true, y_pred, average='weighted', zero_division=0))
    metrics['weighted_f1'] = float(f1_score(y_true, y_pred, average='weighted', zero_division=0))

    # Confusion matrix
    cm = confusion_matrix(y_true, y_pred, labels=labels)
    metrics['confusion_matrix'] = cm.tolist()

    # False Positive Rate for Safe class (Safe predicted as Scam/Suspicious)
    safe_idx = LABEL_MAP['safe']
    safe_total = sum(1 for y in y_true if y == safe_idx)
    safe_fp = sum(1 for yt, yp in zip(y_true, y_pred) if yt == safe_idx and yp != safe_idx)
    metrics['safe_fpr'] = safe_fp / safe_total if safe_total > 0 else 0.0

    return metrics


def calculate_per_language_metrics(y_true, y_pred, languages):
    """Calculate metrics per language"""
    lang_groups = defaultdict(lambda: {'true': [], 'pred': []})

    for yt, yp, lang in zip(y_true, y_pred, languages):
        lang_groups[lang]['true'].append(yt)
        lang_groups[lang]['pred'].append(yp)

    results = {}
    for lang, data in lang_groups.items():
        if len(data['true']) > 0:
            results[lang] = calculate_metrics(data['true'], data['pred'])
            results[lang]['sample_count'] = len(data['true'])

    return results


def print_results(metrics, per_lang_metrics=None):
    """Print formatted results"""
    logger.info("\n" + "=" * 60)
    logger.info("EVALUATION RESULTS")
    logger.info("=" * 60)

    logger.info(f"\nOverall Accuracy: {metrics['accuracy']:.4f}")
    logger.info(f"Macro F1: {metrics['macro_f1']:.4f}")
    logger.info(f"Weighted F1: {metrics['weighted_f1']:.4f}")
    logger.info(f"Safe FPR: {metrics['safe_fpr']:.4f}")

    logger.info("\nPer-Class Metrics:")
    logger.info(f"{'Class':<12} {'Precision':>10} {'Recall':>10} {'F1':>10}")
    logger.info("-" * 42)
    for label in LABEL_NAMES:
        p = metrics[f'{label.lower()}_precision']
        r = metrics[f'{label.lower()}_recall']
        f = metrics[f'{label.lower()}_f1']
        logger.info(f"{label:<12} {p:>10.4f} {r:>10.4f} {f:>10.4f}")

    logger.info("\nConfusion Matrix:")
    cm = metrics['confusion_matrix']
    logger.info(f"       Pred:  Safe  Susp  Scam")
    for i, label in enumerate(LABEL_NAMES):
        row = cm[i]
        logger.info(f"True {label:<6} {row[0]:>4}  {row[1]:>4}  {row[2]:>4}")

    # Target verification
    logger.info("\n--- Target Verification ---")
    targets = {
        'accuracy': 0.85,
        'scam_precision': 0.90,
        'scam_recall': 0.85,
        'safe_fpr': 0.02,
    }

    for key, target in targets.items():
        actual = metrics.get(key, 0)
        status = "✅ PASS" if actual >= target else "❌ FAIL"
        logger.info(f"  {key}: {actual:.4f} >= {target} {status}")

    # Per-language results
    if per_lang_metrics:
        logger.info("\n--- Per-Language Results ---")
        for lang, lang_metrics in per_lang_metrics.items():
            logger.info(f"\n{lang.upper()} ({lang_metrics.get('sample_count', 0)} samples):")
            logger.info(f"  Accuracy: {lang_metrics['accuracy']:.4f}")
            for label in LABEL_NAMES:
                p = lang_metrics.get(f'{label.lower()}_precision', 0)
                r = lang_metrics.get(f'{label.lower()}_recall', 0)
                f = lang_metrics.get(f'{label.lower()}_f1', 0)
                logger.info(f"  {label}: P={p:.3f} R={r:.3f} F1={f:.3f}")


def main():
    parser = argparse.ArgumentParser(description="Evaluate model on test set")
    parser.add_argument("--model", required=True, help="ONNX model path")
    parser.add_argument("--test", required=True, help="Test set JSON path")
    parser.add_argument("--predictions", help="Pre-computed predictions JSON path")
    parser.add_argument("--output", help="Output JSON file for metrics")
    parser.add_argument("--batch-size", type=int, default=32, help="Batch size")

    args = parser.parse_args()

    # Load test set
    logger.info(f"Loading test set: {args.test}")
    texts, labels, languages = load_test_set(args.test)
    logger.info(f"Loaded {len(texts)} samples")
    logger.info(f"Languages: {set(languages)}")

    # Get predictions
    if args.predictions:
        logger.info(f"Loading predictions: {args.predictions}")
        predictions = load_predictions(args.predictions)
    else:
        logger.info("Running model inference...")
        predictions = evaluate_model(args.model, texts, labels, languages, args.batch_size)

    if predictions is None or len(predictions) != len(labels):
        logger.error("Prediction count mismatch or evaluation failed")
        return 1

    # Calculate metrics
    logger.info("Calculating metrics...")
    metrics = calculate_metrics(labels, predictions)
    per_lang_metrics = calculate_per_language_metrics(labels, predictions, languages)

    # Print results
    print_results(metrics, per_lang_metrics)

    # Save results
    if args.output:
        results = {
            'overall': metrics,
            'per_language': per_lang_metrics,
            'sample_count': len(texts),
        }
        with open(args.output, 'w') as f:
            json.dump(results, f, indent=2)
        logger.info(f"Results saved to {args.output}")

    return 0


if __name__ == "__main__":
    import numpy as np
    sys.exit(main())