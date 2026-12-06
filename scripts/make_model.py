#!/usr/bin/env python3
"""Generate and quantize ONNX model for scam detection.

Exit 0 on success, non-zero on failure.
"""

import os
import sys
from pathlib import Path

def main():
    # Install dependencies
    import subprocess
    subprocess.check_call([sys.executable, '-m', 'pip', 'install', 'torch', 'transformers', 'optimum[onnxruntime]', '-q'])

    from optimum.cli import export
    from optimum.onnxruntime import ORTQuantizer
    from onnxruntime.quantization import QuantType

    # Ensure directories exist
    out_dir = Path('out')
    assets_dir = Path('assets/models')
    out_dir.mkdir(exist_ok=True)
    assets_dir.mkdir(parents=True, exist_ok=True)

    # Export model to ONNX
    print("Exporting distilbert-base-multilingual-cased to ONNX...")
    sys.argv = ['optimum-cli', 'export', 'onnx',
                '--model', 'distilbert-base-multilingual-cased',
                '--task', 'text-classification',
                str(out_dir)]
    export.main()

    # Quantize to INT8
    print("Quantizing to INT8...")
    onnx_path = out_dir / 'model.onnx'

    if not onnx_path.exists():
        print("ERROR: ONNX model not created")
        sys.exit(1)

    quantizer = ORTQuantizer.from_pretrained(None, str(onnx_path))
    quantizer.quantize(
        save_dir=str(assets_dir),
        quantization_config=ORTQuantizer.default_quantization_config(
            quantization_method='dynamic',
            weight_type=QuantType.QInt8
        )
    )

    # Verify size
    final_model = assets_dir / 'model_quantized.onnx'
    if not final_model.exists():
        final_model = assets_dir / 'model.onnx'

    if not final_model.exists():
        print("ERROR: Quantized model not created")
        sys.exit(1)

    size_mb = final_model.stat().st_size / (1024 * 1024)
    print(f"Model size: {size_mb:.1f} MB")

    if size_mb < 20:
        print(f"ERROR: Model too small ({size_mb:.1f} MB < 20 MB minimum)")
        sys.exit(1)

    # Rename to expected name
    expected = assets_dir / 'scams-detector_quantized.onnx'
    if final_model != expected:
        final_model.rename(expected)

    # Copy tokenizer files
    import shutil
    tokenizer_dir = out_dir / 'tokenizer'
    if tokenizer_dir.exists():
        for f in tokenizer_dir.iterdir():
            shutil.copy2(f, assets_dir / f.name)

    print(f"✅ Model ready: {expected}")
    print(f"   Size: {size_mb:.1f} MB")
    return 0

if __name__ == '__main__':
    sys.exit(main())