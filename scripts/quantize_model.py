#!/usr/bin/env python3
"""
Model Quantization Script for Indian Scam Detector

Quantizes ONNX models to INT8 for mobile deployment.
Supports both static and dynamic quantization.
"""

import os
import sys
import argparse
import logging
from pathlib import Path

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)


def quantize_dynamic(input_path: str, output_path: str, model_type: str = "bert"):
    """Dynamic quantization (weights only) - simpler, good for BERT"""
    try:
        import onnx
        from onnxruntime.quantization import quantize_dynamic, QuantType

        logger.info(f"Dynamic quantization: {input_path} -> {output_path}")

        quantize_dynamic(
            model_input=input_path,
            model_output=output_path,
            weight_type=QuantType.QInt8,
            optimize_model=True,
            per_channel=False,
            reduce_range=False,
        )

        # Verify
        original_size = Path(input_path).stat().st_size
        quantized_size = Path(output_path).stat().st_size
        reduction = (1 - quantized_size / original_size) * 100

        logger.info(f"Original: {original_size / 1024 / 1024:.1f} MB")
        logger.info(f"Quantized: {quantized_size / 1024 / 1024:.1f} MB")
        logger.info(f"Reduction: {reduction:.1f}%")

        return True

    except ImportError:
        logger.error("onnxruntime not installed. Run: pip install onnxruntime onnx")
        return False
    except Exception as e:
        logger.error(f"Dynamic quantization failed: {e}")
        return False


def quantize_static(input_path: str, output_path: str, calibration_data_path: str = None):
    """Static quantization (weights + activations) - needs calibration data"""
    try:
        import onnx
        from onnxruntime.quantization import quantize_static, QuantType, CalibrationDataReader
        import numpy as np

        logger.info(f"Static quantization: {input_path} -> {output_path}")

        # Simple calibration data reader
        class SimpleCalibrationReader(CalibrationDataReader):
            def __init__(self, data_path, input_name='input_ids'):
                self.data_path = data_path
                self.input_name = input_name
                self.index = 0
                self.data = None
                if data_path and os.path.exists(data_path):
                    self.data = np.load(data_path)

            def get_next(self):
                if self.data is not None and self.index < len(self.data):
                    result = {self.input_name: self.data[self.index:self.index+1].astype(np.int64)}
                    self.index += 1
                    return result
                return None

            def rewind(self):
                self.index = 0

        calibration_reader = None
        if calibration_data_path:
            calibration_reader = SimpleCalibrationReader(calibration_data_path)

        from onnxruntime.quantization import quantize_static, QuantType

        quantize_static(
            model_input=input_path,
            model_output=output_path,
            calibration_data_reader=calibration_reader,
            quant_format=QuantType.QInt8,
            per_channel=True,
            reduce_range=False,
            activation_type=QuantType.QInt8,
            weight_type=QuantType.QInt8,
            optimize_model=True,
        )

        original_size = Path(input_path).stat().st_size
        quantized_size = Path(output_path).stat().st_size
        reduction = (1 - quantized_size / original_size) * 100

        logger.info(f"Original: {original_size / 1024 / 1024:.1f} MB")
        logger.info(f"Quantized: {quantized_size / 1024 / 1024:.1f} MB")
        logger.info(f"Reduction: {reduction:.1f}%")

        return True

    except ImportError:
        logger.error("onnxruntime not installed. Run: pip install onnxruntime onnx")
        return False
    except Exception as e:
        logger.error(f"Static quantization failed: {e}")
        return False


def quantize_bert_model(input_path: str, output_dir: str):
    """Quantize BERT-based model with appropriate settings"""
    output_path = Path(output_dir) / "distilbert_int8.onnx"

    # For BERT models, dynamic quantization is usually sufficient
    # and doesn't require calibration data
    return quantize_dynamic(input_path, str(output_path), "bert")


def main():
    parser = argparse.ArgumentParser(description="Quantize ONNX models to INT8")
    parser.add_argument("--input", required=True, help="Input ONNX model path")
    parser.add_argument("--output", required=True, help="Output directory")
    parser.add_argument("--mode", choices=["dynamic", "static", "bert"], default="bert",
                        help="Quantization mode")
    parser.add_argument("--calibration-data", help="Calibration data for static quantization")

    args = parser.parse_args()

    input_path = Path(args.input)
    output_dir = Path(args.output)
    output_dir.mkdir(parents=True, exist_ok=True)

    if not input_path.exists():
        logger.error(f"Input model not found: {input_path}")
        return 1

    success = False
    if args.mode == "dynamic":
        success = quantize_dynamic(str(input_path), str(output_dir / "model_int8.onnx"))
    elif args.mode == "static":
        success = quantize_static(str(input_path), str(output_dir / "model_int8.onnx"), args.calibration_data)
    elif args.mode == "bert":
        success = quantize_bert_model(str(input_path), str(output_dir))

    return 0 if success else 1


if __name__ == "__main__":
    sys.exit(main())