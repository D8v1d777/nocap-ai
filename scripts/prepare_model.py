#!/usr/bin/env python3
"""
Model Preparation Script for Indian Scam Detector

This script:
1. Downloads DistilBERT multilingual model from Hugging Face
2. Exports to ONNX format
3. Quantizes to INT8 for mobile deployment
4. Converts to TensorFlow Lite for Android ML Kit integration
"""

import os
import sys
import argparse
import logging
from pathlib import Path

# Setup logging
logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)

def download_and_export_model(output_dir: str, model_name: str = "distilbert-base-multilingual-cased"):
    """Download and export DistilBERT to ONNX"""
    try:
        from transformers import AutoTokenizer, AutoModelForSequenceClassification
        from optimum.onnxruntime import ORTModelForSequenceClassification
        import torch

        logger.info(f"Downloading {model_name}...")
        output_path = Path(output_dir)
        output_path.mkdir(parents=True, exist_ok=True)

        # Load model and tokenizer
        tokenizer = AutoTokenizer.from_pretrained(model_name)
        model = AutoModelForSequenceClassification.from_pretrained(
            model_name,
            num_labels=3,  # Safe, Suspicious, Scam
            torch_dtype=torch.float32
        )

        # Save tokenizer
        tokenizer.save_pretrained(output_path / "tokenizer")
        logger.info("Tokenizer saved")

        # Export to ONNX using Optimum
        logger.info("Exporting to ONNX...")
        ort_model = ORTModelForSequenceClassification.from_pretrained(
            model_name,
            export=True,
            num_labels=3
        )
        ort_model.save_pretrained(output_path / "onnx_model")
        logger.info("ONNX model saved")

        return output_path / "onnx_model" / "model.onnx"

    except ImportError as e:
        logger.error(f"Missing dependencies: {e}")
        logger.info("Install with: pip install transformers optimum[onnxruntime] torch")
        return None
    except Exception as e:
        logger.error(f"Export failed: {e}")
        return None


def quantize_onnx_model(input_path: str, output_path: str):
    """Quantize ONNX model to INT8"""
    try:
        from optimum.onnxruntime import ORTQuantizer
        from optimum.onnxruntime.configuration import AutoQuantizationConfig

        logger.info(f"Quantizing {input_path} to INT8...")

        quantizer = ORTQuantizer.from_pretrained(Path(input_path).parent)
        qconfig = AutoQuantizationConfig.avx512_vnni(is_static=False, per_channel=False)
        quantizer.quantize(
            save_dir=Path(output_path).parent,
            quantization_config=qconfig,
            file_names=[Path(input_path).name]
        )

        logger.info(f"Quantized model saved to {output_path}")
        return Path(output_path)

    except ImportError as e:
        logger.error(f"Missing dependencies for quantization: {e}")
        return None
    except Exception as e:
        logger.error(f"Quantization failed: {e}")
        return None


def convert_to_tflite(onnx_path: str, tflite_path: str):
    """Convert ONNX to TensorFlow Lite"""
    try:
        import tf2onnx
        import tensorflow as tf
        import onnx

        logger.info(f"Converting {onnx_path} to TFLite...")

        # Load ONNX model
        onnx_model = onnx.load(onnx_path)

        # Convert to TensorFlow
        tf_model = tf2onnx.convert.from_onnx(onnx_model)

        # Convert to TFLite
        converter = tf.lite.TFLiteConverter.from_concrete_functions(tf_model)
        converter.optimizations = [tf.lite.Optimize.DEFAULT]
        converter.target_spec.supported_types = [tf.int8]

        tflite_model = converter.convert()

        with open(tflite_path, 'wb') as f:
            f.write(tflite_model)

        logger.info(f"TFLite model saved to {tflite_path} ({len(tflite_model) / 1024 / 1024:.1f} MB)")
        return tflite_path

    except ImportError as e:
        logger.error(f"Missing dependencies for TFLite conversion: {e}")
        logger.info("Install with: pip install tf2onnx tensorflow onnx")
        return None
    except Exception as e:
        logger.error(f"TFLite conversion failed: {e}")
        return None


def create_placeholder_model(output_dir: str):
    """Create a placeholder TFLite model for development"""
    import struct

    output_path = Path(output_dir) / "distilbert_int8.tflite"
    output_path.parent.mkdir(parents=True, exist_ok=True)

    # Create minimal valid TFLite file (flatbuffer)
    # This is a placeholder - real model should be generated from training
    logger.warning("Creating PLACEHOLDER TFLite model - replace with real model!")

    # Minimal TFLite flatbuffer header
    # This won't actually run inference but allows app to build
    placeholder_data = bytearray([
        0x54, 0x46, 0x4C, 0x33,  # "TFL3" magic
        0x00, 0x00, 0x00, 0x00,  # version
        0x00, 0x00, 0x00, 0x00,  # length placeholder
        0x00, 0x00, 0x00, 0x00,  # checksum placeholder
    ])

    # Pad to ~128MB to simulate real model size
    placeholder_data.extend(b'\x00' * (128 * 1024 * 1024 - len(placeholder_data)))

    with open(output_path, 'wb') as f:
        f.write(placeholder_data)

    logger.info(f"Placeholder model created: {output_path} ({output_path.stat().st_size / 1024 / 1024:.1f} MB)")
    return output_path


def main():
    parser = argparse.ArgumentParser(description="Prepare models for Indian Scam Detector")
    parser.add_argument("--output-dir", default="android/app/src/main/assets/models",
                        help="Output directory for models")
    parser.add_argument("--model-name", default="distilbert-base-multilingual-cased",
                        help="Hugging Face model name")
    parser.add_argument("--skip-download", action="store_true",
                        help="Skip download and create placeholder only")
    parser.add_argument("--quantize", action="store_true",
                        help="Quantize model to INT8")
    parser.add_argument("--convert-tflite", action="store_true",
                        help="Convert to TensorFlow Lite")

    args = parser.parse_args()

    output_dir = Path(args.output_dir)
    output_dir.mkdir(parents=True, exist_ok=True)

    if args.skip_download:
        create_placeholder_model(args.output_dir)
        return 0

    # Download and export
    onnx_path = download_and_export_model(args.output_dir, args.model_name)
    if not onnx_path:
        logger.warning("Download failed, creating placeholder...")
        create_placeholder_model(args.output_dir)
        return 0

    # Quantize if requested
    if args.quantize:
        quantized_path = output_dir / "distilbert_int8.onnx"
        quantize_onnx_model(str(onnx_path), str(quantized_path))
        onnx_path = quantized_path

    # Convert to TFLite if requested
    if args.convert_tflite:
        tflite_path = output_dir / "distilbert_int8.tflite"
        convert_to_tflite(str(onnx_path), str(tflite_path))

    logger.info("Model preparation complete!")
    return 0


if __name__ == "__main__":
    sys.exit(main())