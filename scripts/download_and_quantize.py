#!/usr/bin/env python3
"""
Download and quantize a small multilingual model for feasibility testing
Uses subprocess for safety instead of os.system
"""

import argparse
import os
import subprocess
import sys
from pathlib import Path


def run_command(cmd: list, description: str):
    """Run a command safely using subprocess"""
    print(f"\n{'='*60}")
    print(f"Executing: {description}")
    print(f"Command: {' '.join(cmd)}")
    print(f"{'='*60}")

    result = subprocess.run(cmd, capture_output=False)
    if result.returncode != 0:
        print(f"❌ FAILED: {description}")
        sys.exit(1)
    print(f"✅ SUCCEEDED: {description}")
    return result


def ensure_package(pkg: str, install: str):
    """Ensure a Python package is installed"""
    try:
        __import__(pkg)
        print(f"✓ {pkg} already installed")
        return True
    except ImportError:
        print(f"Installing {pkg}...")
        subprocess.run([sys.executable, '-m', 'pip', 'install', install, '-q'], check=True)
        return True


def main():
    parser = argparse.ArgumentParser(description="Download and quantize ONNX model")
    parser.add_argument("--model", default="distilbert-base-uncased", help="Model name from HuggingFace")
    parser.add_argument("--output", default="models/scams-detector.onnx", help="Output path")

    args = parser.parse_args()

    # Create models directory
    models_dir = Path(args.output).parent
    models_dir.mkdir(parents=True, exist_ok=True)

    print(f"\n{'#'*60}")
    print("# FEASIBILITY SPIKE: MODEL PREPARATION")
    print(f"{'#'*60}")

    # Step 1: Check/install packages
    print("\n📦 Checking dependencies...")
    packages = [
        ('transformers', 'transformers'),
        ('torch', 'torch'),
        ('onnx', 'onnx'),
        ('onnxruntime', 'onnxruntime'),
        ('optimum', 'optimum'),
    ]

    for pkg, install in packages:
        ensure_package(pkg, install)

    # Import after installation
    from transformers import AutoTokenizer
    from optimum.onnxruntime import ORTQuantizer

    # Step 2: Download model
    print(f"\n📥 Downloading model: {args.model}")
    tokenizer = AutoTokenizer.from_pretrained(args.model)

    # Save tokenizer files
    tokenizer_dir = models_dir / "tokenizer"
    tokenizer.save_pretrained(str(tokenizer_dir))
    print(f"✓ Tokenizer saved to {tokenizer_dir}")

    # Step 3: Convert to ONNX
    print("\n🔄 Converting to ONNX...")
    from optimum.exporters import TasksManager
    from transformers import AutoModelForSequenceClassification

    model = AutoModelForSequenceClassification.from_pretrained(args.model)

    # Export to ONNX
    onnx_path = models_dir / "temp_model.onnx"

    # Use optimum export
    from optimum.onnxruntime import export_model_from_pytorch

    # This is a complex export, so let's use a simpler approach
    # Actually export using ONNX direct
    import torch.onnx

    # Create sample input
    sample_input = tokenizer("test message", return_tensors="pt")

    # Export
    torch.onnx.export(
        model,
        (sample_input['input_ids'], sample_input['attention_mask']),
        str(onnx_path),
        input_names=['input_ids', 'attention_mask'],
        output_names=['logits'],
        dynamic_axes={
            'input_ids': {0: 'batch', 1: 'sequence'},
            'attention_mask': {0: 'batch', 1: 'sequence'},
            'logits': {0: 'batch'}
        },
        opset_version=12
    )
    print(f"✓ ONNX model exported to {onnx_path}")

    # Step 4: Quantize
    print("\n⚡ Quantizing to INT8...")
    quantizer = ORTQuantizer.from_pretrained(model, str(onnx_path))

    quantized_path = models_dir / "scams-detector_quantized.onnx"

    quantizer.quantize(
        save_dir=str(models_dir),
        quantization_config=ORTQuantizer.default_quantization_config(
            quantization_method="int8",
            per_channel=True
        )
    )

    # Clean up temp file
    if onnx_path.exists():
        onnx_path.unlink()

    # Rename to expected name
    final_path = models_dir / args.output.split('/')[-1]
    if quantized_path.exists():
        quantized_path.rename(final_path)

    # Report size
    actual_size = final_path.stat().st_size / (1024 * 1024)
    print(f"\n✅ Model ready: {final_path}")
    print(f"   Size: {actual_size:.1f} MB (target: <150MB)")

    print(f"\n{'#'*60}")
    print("# Next steps:")
    print(f"{'#'*60}")
    print("1. Start a local server: python3 -m http.server 8080")
    print(f"2. On your Android phone, visit: http://YOUR_IP:8080/feasibility-test.html")
    print("3. Click 'Run Full Benchmark' and record measurements")
    print(f"{'#'*60}")


if __name__ == "__main__":
    main()