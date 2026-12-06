library measurement;

import 'dart:io';
import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';

class MeasurementResults {
  final double modelSizeMB;
  final double loadTimeMs;
  final double inferenceMs;
  final double peakRAMMB;
  final double rssMB;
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
}

/// Read process memory from /proc/self/status. Values are returned in MiB.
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

    return {'vmhwm': vmhwm / 1024, 'vmrss': vmrss / 1024};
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

  OrtSessionOptions? sessionOptions;
  OrtRunOptions? runOptions;
  OrtSession? session;
  OrtValueTensor? idsTensor;
  OrtValueTensor? maskTensor;
  var environmentInitialized = false;

  try {
    // Cold-load timing includes asset read, environment init, and session creation.
    final loadClock = Stopwatch()..start();
    final modelBytes = await rootBundle.load(
      'assets/models/runtime-benchmark-model_quantized.onnx',
    );
    modelSizeMB = modelBytes.lengthInBytes / (1024 * 1024);

    OrtEnv.instance.init();
    environmentInitialized = true;
    sessionOptions = OrtSessionOptions();

    final modelData = modelBytes.buffer.asUint8List(
      modelBytes.offsetInBytes,
      modelBytes.lengthInBytes,
    );
    session = OrtSession.fromBuffer(modelData, sessionOptions);
    loadClock.stop();
    loadTimeMs = loadClock.elapsedMicroseconds / 1000.0;

    // Fixed synthetic input: runtime smoke workload, not message tokenization.
    const inputLen = 64;
    final inputIds = List<int>.generate(
      inputLen,
      (index) => index == 0 ? 101 : (index == inputLen - 1 ? 102 : 0),
    );
    final attentionMask = List<int>.filled(inputLen, 1);

    idsTensor = OrtValueTensor.createTensorWithDataList(inputIds, [1, inputLen]);
    maskTensor = OrtValueTensor.createTensorWithDataList(attentionMask, [1, inputLen]);
    final inputs = {
      'input_ids': idsTensor,
      'attention_mask': maskTensor,
    };
    runOptions = OrtRunOptions();

    // Warm up the asynchronous inference path; exclude warm-up calls from timing.
    for (int i = 0; i < 3; i++) {
      final outputs = await session.runAsync(runOptions, inputs);
      outputs?.forEach((output) => output?.release());
    }

    // Measure 20 ONNX session executions using a monotonic high-resolution clock.
    final timingsMicros = <int>[];
    for (int i = 0; i < 20; i++) {
      final clock = Stopwatch()..start();
      final outputs = await session.runAsync(runOptions, inputs);
      clock.stop();
      timingsMicros.add(clock.elapsedMicroseconds);
      outputs?.forEach((output) => output?.release());
    }

    inferenceMs = timingsMicros.reduce((a, b) => a + b) /
        timingsMicros.length /
        1000.0;

    final memory = await _readMemory();
    peakRAMMB = memory['vmhwm'] ?? 0;
    rssMB = memory['vmrss'] ?? 0;
  } catch (e) {
    errorMessage = e.toString();
    errorCount = 1;
  } finally {
    idsTensor?.release();
    maskTensor?.release();
    runOptions?.release();
    session?.release();
    sessionOptions?.release();
    if (environmentInitialized) {
      OrtEnv.instance.release();
    }
  }

  // A pass means only that these runtime thresholds were met.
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
