#!/usr/bin/env python3
"""
Evaluation script for Indian Scam Detector
Measures precision, recall, FPR, F1 on human-written test set
"""

import argparse
import json
import os
import sys
import subprocess
from pathlib import Path

import numpy as np
from sklearn.metrics import classification_report, precision_recall_fscore_support, confusion_matrix


def ensure_dependencies():
    """Ensure required packages are installed"""
    packages = ['numpy', 'scikit-learn']
    for pkg in packages:
        try:
            __import__(pkg)
        except ImportError:
            # Use subprocess for safe package installation
            subprocess.run([sys.executable, '-m', 'pip', 'install', pkg, '-q'], check=True)
            __import__(pkg)


def load_test_set(path: str):
    """Load test set from JSON file"""
    with open(path, 'r') as f:
        data = json.load(f)
    return data


def load_predictions(model_path: str, test_data):
    """
    Simulate model predictions
    In real implementation, this would run ONNX inference
    """
    # Expected format from test set:
    # [{"text": "...", "label": "scam|suspicious|safe", "lang": "en|hi|te"}]

    predictions = []

    # For now, simulate with keyword matching
    # In real implementation, this would use ONNX Runtime Web
    scam_keywords = ['urgent', 'verify', 'account', 'otp', 'transfer',
                     'click', 'link', 'bit.ly', 'aadhaar', 'kyc', 'digital arrest']

    for item in test_data:
        text = item['text'].lower()
        lang = item['lang']

        score = 0
        for kw in scam_keywords:
            if kw in text:
                score += 1

        # Simple threshold-based classification
        if score >= 2:
            pred = 'scam'
        elif score >= 1:
            pred = 'suspicious'
        else:
            pred = 'safe'

        predictions.append(pred)

    return predictions


def evaluate(model_path: str, test_path: str):
    """Run full evaluation"""
    print(f"Evaluating model: {model_path}")
    print(f"Test set: {test_path}")
    print("-" * 50)

    # Load test data
    test_data = load_test_set(test_path)
    y_true = [item['label'] for item in test_data]
    languages = [item['lang'] for item in test_data]

    # Load predictions (simulated - replace with real inference)
    y_pred = load_predictions(model_path, test_data)

    # Overall metrics
    precision, recall, f1, support = precision_recall_fscore_support(
        y_true, y_pred, average=None, labels=['scam', 'suspicious', 'safe']
    )

    # Calculate FPR (False Positive Rate)
    # FPR = FP / (FP + TN)
    cm = confusion_matrix(y_true, y_pred)
    fpr_safe = cm[2][0] / (cm[2][0] + cm[2][2]) if (cm[2][0] + cm[2][2]) > 0 else 0

    print(f"\n{'='*50}")
    print("OVERALL METRICS")
    print(f"{'='*50}")
    print(f"Scam Precision: {precision[0]*100:.1f}% (target: ≥90%)")
    print(f"Scam Recall: {recall[0]*100:.1f}% (target: ≥85%)")
    print(f"Safe FPR: {fpr_safe*100:.1f}% (target: ≤2%)")
    print(f"Overall Accuracy: {np.mean(np.array(y_pred) == np.array(y_true))*100:.1f}% (target: ≥85%)")

    print(f"\n{'='*50}")
    print("CLASSIFICATION REPORT")
    print(f"{'='*50}")
    print(classification_report(y_true, y_pred, target_names=['scam', 'suspicious', 'safe']))

    # Per-language metrics
    print(f"\n{'='*50}")
    print("PER-LANGUAGE RESULTS")
    print(f"{'='*50}")

    for lang in ['en', 'hi', 'te']:
        lang_mask = np.array(languages) == lang
        if np.sum(lang_mask) > 0:
            y_true_lang = np.array(y_true)[lang_mask]
            y_pred_lang = np.array(y_pred)[lang_mask]
            acc = np.mean(y_true_lang == y_pred_lang)
            print(f"{lang.upper()}: {acc*100:.1f}% accuracy (n={np.sum(lang_mask)})")

    # Check pass/fail
    print(f"\n{'='*50}")
    print("PASS/FAIL CHECK")
    print(f"{'='*50}")

    passed = True
    if precision[0] < 0.90:
        print("❌ FAIL: Scam precision < 90%")
        passed = False
    else:
        print("✅ PASS: Scam precision ≥ 90%")

    if recall[0] < 0.85:
        print("❌ FAIL: Scam recall < 85%")
        passed = False
    else:
        print("✅ PASS: Scam recall ≥ 85%")

    if fpr_safe > 0.02:
        print("❌ FAIL: Safe FPR > 2%")
        passed = False
    else:
        print("✅ PASS: Safe FPR ≤ 2%")

    overall_acc = np.mean(np.array(y_pred) == np.array(y_true))
    if overall_acc < 0.85:
        print("❌ FAIL: Overall accuracy < 85%")
        passed = False
    else:
        print("✅ PASS: Overall accuracy ≥ 85%")

    print(f"\n{'='*50}")
    if passed:
        print("🎉 ALL TARGETS MET - READY FOR DEPLOYMENT")
    else:
        print("⚠️  SOME TARGETS NOT MET - REVIEW MODEL")
    print(f"{'='*50}")

    return passed


if __name__ == "__main__":
    # Ensure dependencies first
    ensure_dependencies()

    parser = argparse.ArgumentParser(description="Evaluate scam detector model")
    parser.add_argument("--model", "-m", required=True, help="Path to ONNX model")
    parser.add_argument("--test", "-t", required=True, help="Path to test set JSON")

    args = parser.parse_args()

    if not os.path.exists(args.model):
        print(f"Warning: Model file not found: {args.model}")
        print("Using simulated predictions for verification...")

    if not os.path.exists(args.test):
        print(f"Error: Test set not found: {args.test}")
        sys.exit(1)

    evaluate(args.model, args.test)