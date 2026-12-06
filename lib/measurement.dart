library measurement;

import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';

class MeasurementResults {
  final double modelSizeMB;
  final double loadTimeMs;
  final double inferenceMs;
  final double peakRAMMB;  // VmHWM
  final double rssMB;      // VmRSS
  final double errorCount; // number of errors
  final String errorMessage; // error text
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

  /// Check if a value is MEASURED (non-zero)
  bool isMeasured(double val) => val > 0;
}

/// Read memory from /proc/self/status (Android only) using dart:io File
Future<Map<String, double>> _readMemory() async {
  try {
    final file = File('/proc/self/status');
    final content = await file.readAsString();
    final lines = content.split('\n');
    double vmhwm = 0, vmrss = 0;

    for (final line in lines) {
      if (line.startsWith('VmHWM:')) vmhwm = double.parse(line.split(RegExp(r'\s+'))[1]);
      if (line.startsWith('VmRSS:')) vmrss = double.parse(line.split(RegExp(r'\s+'))[1]);
    }

    return {
      'vmhwm': vmhwm / 1024,  // Convert to MB
      'vmrss': vmrss / 1024,
    };
  } catch (e) {
    return {'vmhwm': 0, 'vmrss': 0};  // FAILED case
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
    // 1. Load model from rootBundle and get size
    final modelBytes = await rootBundle.load('assets/models/scams-detector_quantized.onnx');
    final modelSize = modelBytes.lengthInBytes;
    modelSizeMB = modelSize / (1024 * 1024);

    // 2. Load time test
    final loadStart = DateTime.now();
    await OrtEnv.instance.init();

    // Use asUint8List for model bytes (required by onnxruntime API)
    final modelData = modelBytes.buffer.asUint8List();
    final session = await OrtEnv.instance.createSessionFromBuffer(modelData);
    loadTimeMs = DateTime.now().difference(loadStart).inMilliseconds.toDouble();

    // 3. Run 20 inferences (tokenizer placeholder)
    final timings = <int>[];
    const inputLen = 64;  // Max sequence length (shape: [1, 64])

    for (int i = 0; i < 20; i++) {
      // Create input tensors with correct shape [1, 64] for BERT
      final inputIds = List.generate(inputLen, (i) => i == 0 ? 101 : (i == inputLen - 1 ? 102 : 0));
      final attnMask = List.filled(inputLen, 1);

      // Create Int64 tensors with shape [1, 64]
      final idsBuffer = Int64List.fromList(inputIds);
      final maskBuffer = Int64List.fromList(attnMask);

      final idsTensor = OrtTensor.fromInt64List(idsBuffer, [1, inputLen]);
      final maskTensor = OrtTensor.fromInt64List(maskBuffer, [1, inputLen]);

      final feed = {
        'input_ids': idsTensor,
        'attention_mask': maskTensor,
      };

      final inferStart = DateTime.now();
      await session.run(feed);
      timings.add(DateTime.now().difference(inferStart).inMilliseconds);

      // Release tensors
      idsTensor.close();
      maskTensor.close();
    }

    inferenceMs = timings.reduce((a, b) => a + b) / timings.length;

    // 4. Read memory AFTER inference (VmHWM = peak, VmRSS = current)
    final memory = await _readMemory();
    peakRAMMB = memory['vmhwm'] ?? 0;
    rssMB = memory['vmrss'] ?? 0;

    await session.close();
    OrtEnv.instance.release();

  } catch (e) {
    errorMessage = e.toString();
    errorCount = 1;
    // Report actual error, not zeros
  }

  // Check pass/fail - all MEASURED values must meet targets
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