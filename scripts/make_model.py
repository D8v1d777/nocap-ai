#!/usr/bin/env python3
"""Export a generic multilingual DistilBERT feature extractor for runtime benchmarking.

This artifact is not a scam classifier and must not be used to classify messages.
"""
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path

MODEL_ID = "distilbert/distilbert-base-multilingual-cased"
EXPORT_DIR = Path("build/onnx-export")
QUANTIZED_DIR = Path("build/onnx-quantized")
ASSETS_DIR = Path("assets/models")
MODEL_FILENAME = "runtime-benchmark-model_quantized.onnx"


def run(command):
    print("+", " ".join(str(part) for part in command), flush=True)
    subprocess.run(command, check=True)


def main():
    run([
        sys.executable,
        "-m",
        "pip",
        "install",
        "--disable-pip-version-check",
        "torch",
        "transformers",
        "optimum-onnx[onnxruntime]",
    ])

    if EXPORT_DIR.exists():
        shutil.rmtree(EXPORT_DIR)
    if QUANTIZED_DIR.exists():
        shutil.rmtree(QUANTIZED_DIR)
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)

    # Export the pretrained base encoder, not a randomly initialized classifier head.
    run([
        "optimum-cli",
        "export",
        "onnx",
        "--model",
        MODEL_ID,
        "--task",
        "feature-extraction",
        str(EXPORT_DIR),
    ])

    source_model = EXPORT_DIR / "model.onnx"
    if not source_model.is_file():
        raise FileNotFoundError(f"ONNX export missing: {source_model}")

    # Use ARM64 dynamic quantization for the Android target.
    run([
        "optimum-cli",
        "onnxruntime",
        "quantize",
        "--onnx_model",
        str(EXPORT_DIR),
        "--arm64",
        "-o",
        str(QUANTIZED_DIR),
    ])

    quantized_model = QUANTIZED_DIR / "model_quantized.onnx"
    if not quantized_model.is_file():
        raise FileNotFoundError(f"Quantized ONNX model missing: {quantized_model}")

    import onnx
    from transformers import AutoTokenizer

    model = onnx.load(str(quantized_model))
    onnx.checker.check_model(model)
    input_names = [value.name for value in model.graph.input]
    output_names = [value.name for value in model.graph.output]

    required_inputs = {"input_ids", "attention_mask"}
    if not required_inputs.issubset(input_names):
        raise RuntimeError(
            f"Unexpected model inputs: {input_names}; expected at least {sorted(required_inputs)}"
        )
    if not output_names or "logits" in output_names:
        raise RuntimeError(
            f"Expected generic feature-extraction outputs, received: {output_names}"
        )

    destination = ASSETS_DIR / MODEL_FILENAME
    shutil.copy2(quantized_model, destination)

    # Export the checkpoint's actual cased WordPiece vocabulary for Dart.
    # Do not alias this feature extractor to a classifier-looking model.onnx path.
    from transformers import AutoTokenizer

    TOKENIZER_DIR = Path("assets/tokenizer")
    TOKENIZER_DIR.mkdir(parents=True, exist_ok=True)
    tokenizer = AutoTokenizer.from_pretrained(MODEL_ID)
    if getattr(tokenizer, "do_lower_case", None) is not False:
        raise RuntimeError("Expected the checkpoint's cased tokenizer (do_lower_case=false).")
    tokenizer.save_pretrained(TOKENIZER_DIR)

    vocab_path = TOKENIZER_DIR / "vocab.txt"
    if not vocab_path.is_file():
        raise FileNotFoundError("Expected WordPiece vocab.txt from the checkpoint tokenizer.")
    vocab_size = len(vocab_path.read_text(encoding="utf-8").splitlines())
    if vocab_size < 100000:
        raise RuntimeError(f"Unexpectedly small multilingual WordPiece vocabulary: {vocab_size}")

    # Generate parity fixtures from the exact upstream tokenizer implementation.
    # The Flutter tests compare every token ID and attention-mask value against
    # these fixtures before any classifier is allowed to use this tokenizer.
    seed_texts = [
        "Your OTP is 123456. Do not share it with anyone.",
        "नमस्ते! कृपया अपना बैंक OTP किसी के साथ साझा न करें।",
        "आपका KYC समाप्त हो जाएगा। अभी अपने बैंक से जाँच करें।",
        "మీ బ్యాంక్ ఖాతా నిలిపివేయబడుతుంది. వెంటనే KYC నవీకరించండి.",
        "మీ OTP 123456. దయచేసి ఎవరికీ చెప్పవద్దు.",
        "আপনার অ্যাকাউন্ট বন্ধ হয়ে যাবে। এখনই আপনার ব্যাংকে যাচাই করুন।",
        "আপনার OTP 123456। কারও সঙ্গে শেয়ার করবেন না।",
        "Hello मित्र, your UPI account needs verification.",
        "नमस्ते, your parcel is delayed. कृपया लिंक पर क्लिक न करें।",
        "UPI ID user@bank पर ₹500 भेजें।",
        "Click https://example.in/verify?id=123 now!",
        "RBI never asks for your PIN, password or OTP.",
        "LIC premium receipt: policy renewal completed successfully.",
        "Your insurance claim reference number is ABC123.",
        "Electricity bill payment received. Thank you.",
        "Payment of Rs. 2,450.00 was received on 09/12/2026.",
        "Hello, are we still meeting at 6:30 pm?",
        "বাংলা এবং English মিশিয়ে লেখা একটি বার্তা।",
        "తెలుగు మరియు English కలిపిన సందేశం.",
        "你好，您的账户需要验证。",
    ]
    suffixes = ["", "!", " 2026", " कृपया पुष्टि करें।", " # सुरक्षित"]
    parity_texts = [
        f"{text}{suffix}"
        for text in seed_texts
        for suffix in suffixes
    ]
    parity_cases = []
    for sample in parity_texts:
        encoded = tokenizer(
            sample,
            add_special_tokens=True,
            truncation=True,
            padding="max_length",
            max_length=512,
        )
        parity_cases.append({
            "text": sample,
            "input_ids": encoded["input_ids"],
            "attention_mask": encoded["attention_mask"],
        })
    parity_path = TOKENIZER_DIR / "tokenizer_parity_fixtures.json"
    parity_path.write_text(
        json.dumps({
            "tokenizer_id": MODEL_ID,
            "vocab_size": tokenizer.vocab_size,
            "max_length": 512,
            "cases": parity_cases,
        }, ensure_ascii=False),
        encoding="utf-8",
    )
    print(f"Generated {len(parity_cases)} Hugging Face tokenizer parity cases.")

    tokenizer_digest = hashlib.sha256(vocab_path.read_bytes()).hexdigest()
    digest = hashlib.sha256(destination.read_bytes()).hexdigest()
    metadata = {
        "model_id": MODEL_ID,
        "task": "feature-extraction",
        "classification_head": False,
        "intended_use": "ONNX Runtime feasibility benchmark only",
        "not_for": "scam classification or user-facing verdicts",
        "license": "Apache-2.0",
        "quantization": "dynamic INT8, ARM64 target",
        "input_names": input_names,
        "output_names": output_names,
        "sha256": digest,
        "tokenizer_type": "bert-wordpiece",
        "tokenizer_do_lower_case": False,
        "tokenizer_vocab_sha256": tokenizer_digest,
        "vocab_size": vocab_size,
    }
    (ASSETS_DIR / "runtime-benchmark-model.json").write_text(
        json.dumps(metadata, indent=2) + "\n",
        encoding="utf-8",
    )

    size_mb = destination.stat().st_size / (1024 * 1024)
    print(f"Model size: {size_mb:.2f} MiB")
    if size_mb < 20:
        raise RuntimeError(f"Model too small: {size_mb:.2f} MiB (<20 MiB)")
    print(f"Runtime benchmark model ready: {destination}")
    print("WARNING: This is a feature extractor, not a scam classifier.")


if __name__ == "__main__":
    main()
