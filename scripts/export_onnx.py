#!/usr/bin/env python3
"""
ONNX Export Script for Indian Scam Detector

Exports trained PyTorch model to ONNX format for mobile deployment.
"""

import os
import sys
import argparse
import logging
from pathlib import Path

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)


def export_pytorch_to_onnx(
    model_path: str,
    output_path: str,
    model_name: str = "distilbert-base-multilingual-cased",
    num_labels: int = 3,
    max_seq_length: int = 128,
    opset_version: int = 14
):
    """Export PyTorch model to ONNX"""
    try:
        import torch
        from transformers import AutoModelForSequenceClassification, AutoTokenizer

        logger.info(f"Loading model from {model_path or model_name}...")

        if model_path and os.path.exists(model_path):
            model = AutoModelForSequenceClassification.from_pretrained(
                model_path,
                num_labels=num_labels,
                torch_dtype=torch.float32
            )
            tokenizer = AutoTokenizer.from_pretrained(model_path)
        else:
            model = AutoModelForSequenceClassification.from_pretrained(
                model_name,
                num_labels=num_labels,
                torch_dtype=torch.float32
            )
            tokenizer = AutoTokenizer.from_pretrained(model_name)

        model.eval()

        # Create dummy input
        dummy_text = "This is a sample message for ONNX export"
        inputs = tokenizer(
            dummy_text,
            return_tensors="pt",
            max_length=max_seq_length,
            padding="max_length",
            truncation=True
        )

        input_ids = inputs["input_ids"]
        attention_mask = inputs["attention_mask"]

        # Export to ONNX
        logger.info(f"Exporting to ONNX: {output_path}")

        torch.onnx.export(
            model,
            (input_ids, attention_mask),
            output_path,
            export_params=True,
            opset_version=opset_version,
            do_constant_folding=True,
            input_names=["input_ids", "attention_mask"],
            output_names=["logits"],
            dynamic_axes={
                "input_ids": {0: "batch_size", 1: "sequence_length"},
                "attention_mask": {0: "batch_size", 1: "sequence_length"},
                "logits": {0: "batch_size"}
            },
            verbose=False
        )

        # Verify export
        import onnx
        onnx_model = onnx.load(output_path)
        onnx.checker.check_model(onnx_model)

        logger.info(f"ONNX model exported successfully: {output_path}")
        logger.info(f"Model size: {Path(output_path).stat().st_size / 1024 / 1024:.1f} MB")

        return True

    except ImportError as e:
        logger.error(f"Missing dependencies: {e}")
        logger.info("Install with: pip install torch transformers onnx")
        return False
    except Exception as e:
        logger.error(f"Export failed: {e}")
        return False


def export_with_optimum(
    model_name: str,
    output_dir: str,
    num_labels: int = 3,
    task: str = "text-classification"
):
    """Export using Hugging Face Optimum (recommended)"""
    try:
        from optimum.onnxruntime import ORTModelForSequenceClassification
        from transformers import AutoTokenizer

        logger.info(f"Exporting {model_name} using Optimum...")

        output_path = Path(output_dir)
        output_path.mkdir(parents=True, exist_ok=True)

        # Load and export
        ort_model = ORTModelForSequenceClassification.from_pretrained(
            model_name,
            export=True,
            num_labels=num_labels,
            task=task
        )

        tokenizer = AutoTokenizer.from_pretrained(model_name)

        # Save
        ort_model.save_pretrained(output_path)
        tokenizer.save_pretrained(output_path / "tokenizer")

        onnx_file = output_path / "model.onnx"
        logger.info(f"Model exported to {onnx_file}")
        logger.info(f"Model size: {onnx_file.stat().st_size / 1024 / 1024:.1f} MB")

        return True

    except ImportError as e:
        logger.error(f"Missing dependencies: {e}")
        logger.info("Install with: pip install optimum[onnxruntime] transformers")
        return False
    except Exception as e:
        logger.error(f"Optimum export failed: {e}")
        return False


def main():
    parser = argparse.ArgumentParser(description="Export PyTorch model to ONNX")
    parser.add_argument("--model", default="distilbert-base-multilingual-cased",
                        help="Model name or path")
    parser.add_argument("--output", default="models/distilbert.onnx",
                        help="Output ONNX file path")
    parser.add_argument("--output-dir", default="models/onnx",
                        help="Output directory for Optimum export")
    parser.add_argument("--num-labels", type=int, default=3,
                        help="Number of classification labels")
    parser.add_argument("--max-length", type=int, default=128,
                        help="Maximum sequence length")
    parser.add_argument("--opset", type=int, default=14,
                        help="ONNX opset version")
    parser.add_argument("--use-optimum", action="store_true",
                        help="Use Optimum for export (recommended)")

    args = parser.parse_args()

    if args.use_optimum:
        success = export_with_optimum(
            args.model,
            args.output_dir,
            args.num_labels
        )
    else:
        success = export_pytorch_to_onnx(
            args.model,
            args.output,
            args.model,
            args.num_labels,
            args.max_length,
            args.opset
        )

    return 0 if success else 1


if __name__ == "__main__":
    sys.exit(main())