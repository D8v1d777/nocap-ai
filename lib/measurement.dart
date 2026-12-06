library measurement;

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';

class MeasurementResults {
  final double modelSizeMB;
  final double loadTimeMs;
  final double inferenceMs;
  final double peakRAMMB; // VmHWM
  final double rssMB; // VmRSS
  final double errorCount;
  final String errorMessage;
  final bool pass;

  MeasurementResults({
    required this.modelSizeMB,
    required this.loadTimeMs,
    required this.inferenceMs,
    required this.peakRAMMB,
    required this.rssMB,
    required this.errorCount,
    required this.errorMessage,
    required this.pass,
  });

  /// Check if a value is MEASURED (non-zero).
  bool isMeasured(double val) => val > 0;
}

/// Read process memory from /proc/self/status (Android/Linux).
Future<Map<String, double>> _readMemory() async {
  try {
    final content = await File('/proc/self/status').readAsString();
    double vmhwm = 0, vmrss = 0;

    for (final line in content.split('\n')) {
      final parts = line.split(RegExp(r'\s+'));
      if (parts.length < 2) continue;
      if (line.startsWith('VmHWM:')) vmhwm = double.parse(parts[1]);
      if (line.startsWith('VmRSS:')) vmrss = double.parse(parts[1]);
    }

    return {
      'vmhwm': vmhwm / 1024,
      'vmrss': vmrss / 1024,
    };
  } catch (_) {
    return {'vmhwm': 0, 'vmrss': 0};
  }
}

Future<MeasurementResults> runMeasurements() async {
  double modelSizeMB = 0;
  double loadTimeMs = 0;
  double inferenceMs = 0;
  double peakRAMMB = 0;
  double rssMB = 0;
  String errorMessage = '';
  double errorCount = 0;

  try {
    // Load model bytes from the bundled asset.
    final modelBytes = await rootBundle.load('assets/models/scams-detector_quantized.onnx');
    modelSizeMB = modelBytes.lengthInBytes / (1024 * 1024);

    // Measure ONNX environment + session creation using a monotonic high-resolution clock.
    final loadClock = Stopwatch()..start();
    await OrtEnv.instance.init();
    final modelData = modelBytes.buffer.asUint8List(
      modelBytes.offsetInBytes,
      modelBytes.lengthInBytes,
    );
    final session = await OrtEnv.instance.createSessionFromBuffer(modelData);
    loadClock.stop();
    loadTimeMs = loadClock.elapsedMicroseconds / 1000.0;

    // Fixed synthetic input: this is a runtime smoke workload, not real message tokenization.
    const inputLen = 64;
    final inputIds = List.generate(
      inputLen,
      (index) => index == 0 ? 101 : (index == inputLen - 1 ? 102 : 0),
    );
    final attnMask = List.filled(inputLen, 1);
    final idsTensor = OrtTensor.fromInt64List(Int64List.fromList(inputIds), [1, inputLen]);
    final maskTensor = OrtTensor.fromInt64List(Int64List.fromList(attnMask), [1, inputLen]);
    final feed = {
      'input_ids': idsTensor,
      'attention_mask': maskTensor,
    };

    // Warm up the session; warm-up calls are intentionally excluded from the average.
    for (int i = 0; i < 3; i++) {
      await session.run(feed);
    }

    // Measure 20 session.run calls with microsecond precision.
    final timingsMicros = <int>[];
    for (int i = 0; i < 20; i++) {
      final clock = Stopwatch()..start();
      await session.run(feed);
      clock.stop();
      timingsMicros.add(clock.elapsedMicroseconds);
    }

    inferenceMs = timingsMicros.reduce((a, b) => a + b) /
        timingsMicros.length /
        1000.0;

    idsTensor.close();
    maskTensor.close();

    // VmHWM is process-lifetime high-water mark; VmRSS is current resident memory.
    final memory = await _readMemory();
    peakRAMMB = memory['vmhwm'] ?? 0;
    rssMB = memory['vmrss'] ?? 0;

    await session.close();
    OrtEnv.instance.release();
  } catch (e) {
    errorMessage = e.toString();
    errorCount = 1;
  }

  // A pass means only that the measured runtime thresholds were met.
  final pass = modelSizeMB > 0 &&
      loadTimeMs > 0 &&
      inferenceMs > 0 &&
      peakRAMMB > 0 &&
      modelSizeMB < 150 &&
      loadTimeMs < 2000 &&
      inferenceMs < 800 &&
      peakRAMMB < 600 &&
      errorCount == 0;

  return MeasurementResults(
    modelSizeMB: modelSizeMB,
    loadTimeMs: loadTimeMs,
    inferenceMs: inferenceMs,
    peakRAMMB: peakRAMMB,
    rssMB: rssMB,
    errorCount: errorCount,
    errorMessage: errorMessage,
    pass: pass,
  );
}
