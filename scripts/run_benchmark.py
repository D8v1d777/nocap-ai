#!/usr/bin/env python3
"""
Benchmark Script for Indian Scam Detector

Runs performance benchmarks on the ONNX/TFLite model.
Measures latency, memory usage, and throughput.
"""

import os
import sys
import argparse
import logging
import time
import json
import statistics
from pathlib import Path

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)


def benchmark_onnx_runtime(
    model_path: str,
    runs: int = 100,
    warmup: int = 5,
    seq_length: int = 128
):
    """Benchmark ONNX Runtime inference"""
    try:
        import onnxruntime as ort
        import numpy as np

        logger.info(f"Benchmarking ONNX model: {model_path}")

        # Create session
        session_options = ort.SessionOptions()
        session_options.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
        session_options.intra_op_num_threads = 4

        session = ort.InferenceSession(model_path, session_options, providers=['CPUExecutionProvider'])

        # Get input info
        input_info = session.get_inputs()
        logger.info(f"Inputs: {[i.name for i in input_info]}")

        # Prepare dummy input
        input_ids = np.random.randint(0, 30000, size=(1, seq_length), dtype=np.int64)
        attention_mask = np.ones((1, seq_length), dtype=np.int64)

        feeds = {
            input_info[0].name: input_ids,
            input_info[1].name: attention_mask
        }

        # Warmup
        logger.info(f"Running {warmup} warmup iterations...")
        for _ in range(warmup):
            session.run(None, feeds)

        # Benchmark
        logger.info(f"Running {runs} benchmark iterations...")
        times = []

        for i in range(runs):
            start = time.perf_counter()
            session.run(None, feeds)
            end = time.perf_counter()
            times.append((end - start) * 1000)  # Convert to ms

            if (i + 1) % 20 == 0:
                logger.info(f"  Completed {i + 1}/{runs} runs")

        # Calculate statistics
        times.sort()
        stats = {
            "mean_ms": statistics.mean(times),
            "median_ms": statistics.median(times),
            "stdev_ms": statistics.stdev(times) if len(times) > 1 else 0,
            "min_ms": min(times),
            "max_ms": max(times),
            "p50_ms": times[len(times) // 2],
            "p90_ms": times[int(len(times) * 0.9)],
            "p95_ms": times[int(len(times) * 0.95)],
            "p99_ms": times[int(len(times) * 0.99)],
            "runs": runs,
            "warmup": warmup,
        }

        logger.info("Benchmark Results:")
        logger.info(f"  Mean:   {stats['mean_ms']:.2f} ms")
        logger.info(f"  Median: {stats['median_ms']:.2f} ms")
        logger.info(f"  P90:    {stats['p90_ms']:.2f} ms")
        logger.info(f"  P95:    {stats['p95_ms']:.2f} ms")
        logger.info(f"  P99:    {stats['p99_ms']:.2f} ms")
        logger.info(f"  Min:    {stats['min_ms']:.2f} ms")
        logger.info(f"  Max:    {stats['max_ms']:.2f} ms")
        logger.info(f"  StdDev: {stats['stdev_ms']:.2f} ms")

        return stats

    except ImportError:
        logger.error("onnxruntime not installed. Run: pip install onnxruntime")
        return None
    except Exception as e:
        logger.error(f"Benchmark failed: {e}")
        return None


def benchmark_tflite(
    model_path: str,
    runs: int = 100,
    warmup: int = 5
):
    """Benchmark TensorFlow Lite model"""
    try:
        import tensorflow as tf
        import numpy as np

        logger.info(f"Benchmarking TFLite model: {model_path}")

        # Load TFLite model
        interpreter = tf.lite.Interpreter(model_path=model_path, num_threads=4)
        interpreter.allocate_tensors()

        input_details = interpreter.get_input_details()
        output_details = interpreter.get_output_details()

        logger.info(f"Inputs: {[d['name'] for d in input_details]}")
        logger.info(f"Outputs: {[d['name'] for d in output_details]}")

        # Prepare dummy input
        input_shape = input_details[0]['shape']
        input_data = np.random.randint(0, 30000, size=input_shape, dtype=np.int64)

        # Warmup
        logger.info(f"Running {warmup} warmup iterations...")
        for _ in range(warmup):
            interpreter.set_tensor(input_details[0]['index'], input_data)
            interpreter.invoke()

        # Benchmark
        logger.info(f"Running {runs} benchmark iterations...")
        times = []

        for i in range(runs):
            start = time.perf_counter()
            interpreter.set_tensor(input_details[0]['index'], input_data)
            interpreter.invoke()
            end = time.perf_counter()
            times.append((end - start) * 1000)

            if (i + 1) % 20 == 0:
                logger.info(f"  Completed {i + 1}/{runs} runs")

        # Calculate statistics
        times.sort()
        stats = {
            "mean_ms": statistics.mean(times),
            "median_ms": statistics.median(times),
            "stdev_ms": statistics.stdev(times) if len(times) > 1 else 0,
            "min_ms": min(times),
            "max_ms": max(times),
            "p50_ms": times[len(times) // 2],
            "p90_ms": times[int(len(times) * 0.9)],
            "p95_ms": times[int(len(times) * 0.95)],
            "p99_ms": times[int(len(times) * 0.99)],
            "runs": runs,
            "warmup": warmup,
        }

        logger.info("Benchmark Results:")
        logger.info(f"  Mean:   {stats['mean_ms']:.2f} ms")
        logger.info(f"  Median: {stats['median_ms']:.2f} ms")
        logger.info(f"  P90:    {stats['p90_ms']:.2f} ms")
        logger.info(f"  P95:    {stats['p95_ms']:.2f} ms")
        logger.info(f"  P99:    {stats['p99_ms']:.2f} ms")
        logger.info(f"  Min:    {stats['min_ms']:.2f} ms")
        logger.info(f"  Max:    {stats['max_ms']:.2f} ms")
        logger.info(f"  StdDev: {stats['stdev_ms']:.2f} ms")

        return stats

    except ImportError:
        logger.error("tensorflow not installed. Run: pip install tensorflow")
        return None
    except Exception as e:
        logger.error(f"TFLite benchmark failed: {e}")
        return None


def measure_model_size(model_path: str):
    """Measure model file size"""
    path = Path(model_path)
    if path.exists():
        size_mb = path.stat().st_size / 1024 / 1024
        logger.info(f"Model size: {size_mb:.1f} MB")
        return size_mb
    else:
        logger.warning(f"Model not found: {model_path}")
        return 0


def main():
    parser = argparse.ArgumentParser(description="Benchmark Indian Scam Detector models")
    parser.add_argument("--model", required=True, help="Model file path (.onnx or .tflite)")
    parser.add_argument("--runs", type=int, default=100, help="Number of benchmark runs")
    parser.add_argument("--warmup", type=int, default=5, help="Number of warmup runs")
    parser.add_argument("--seq-length", type=int, default=128, help="Sequence length")
    parser.add_argument("--output", help="Output JSON file for results")

    args = parser.parse_args()

    model_path = Path(args.model)
    if not model_path.exists():
        logger.error(f"Model not found: {model_path}")
        return 1

    # Measure model size
    model_size_mb = measure_model_size(str(model_path))

    # Run benchmark based on file extension
    if model_path.suffix == ".onnx":
        stats = benchmark_onnx_runtime(str(model_path), args.runs, args.warmup, args.seq_length)
    elif model_path.suffix == ".tflite":
        stats = benchmark_tflite(str(model_path), args.runs, args.warmup)
    else:
        logger.error(f"Unsupported model format: {model_path.suffix}")
        return 1

    if stats:
        stats["model_size_mb"] = model_size_mb
        stats["model_path"] = str(model_path)

        if args.output:
            with open(args.output, 'w') as f:
                json.dump(stats, f, indent=2)
            logger.info(f"Results saved to {args.output}")

        # Check against targets
        logger.info("\n--- Target Verification ---")
        targets = {
            "model_size_mb": 150,
            "mean_ms": 800,
            "p95_ms": 1000,
        }

        for key, target in targets.items():
            actual = stats.get(key, 0)
            status = "✅ PASS" if actual <= target else "❌ FAIL"
            logger.info(f"  {key}: {actual:.1f} <= {target} {status}")

    return 0


if __name__ == "__main__":
    sys.exit(main())