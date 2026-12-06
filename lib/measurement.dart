library measurement;

import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:onnxruntime/onnxruntime.dart';

class MeasurementResults {
  final double modelSizeMB;
  final double loadTimeMs;
  final double inferenceMs;
  final double peakRAMMB;  // VmHWM
  final double rssMB;      // VmRSS
  final bool pass;

  MeasurementResults({
    required this.modelSizeMB,
    required this.loadTimeMs,
    required this.inferenceMs,
    required this.peakRAMMB,
    required this.rssMB,
    required this.pass,
  });
}

/// Read memory from /proc/self/status (Android only)
Future<Map<String, double>> _readMemory() async {
  try {
    final status = await rootBundle.loadString('/proc/self/status');
    final lines = status.split('\n');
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
    return {'vmhwm': 0, 'vmrss': 0};  // FAILED case - returns 0
  }
}

Future<MeasurementResults> runMeasurements() async {
  final memory = await _readMemory();
  final vmhwm = memory['vmhwm'] ?? 0;
  final rss = memory['vmrss'] ?? 0;

  OrtEnv? env;
  OrtSession? session;

  try {
    // 1. Load model from rootBundle
    final startTime = DateTime.now();
    final modelBytes = await rootBundle.load('assets/models/scams-detector.onnx');
    final modelContent = modelBytes.buffer.asUint64List();

    env = OrtEnv();
    session = await env!.createSessionFromBuffer(modelContent);
    final loadMs = DateTime.now().difference(startTime).inMilliseconds.toDouble();

    // 2. Run 20 inferences
    final timings = <int>[];
    final tokenizer = _SimpleTokenizer();  // Placeholder, Phase 1 needs real tokenizer
    const inputLen = 64;  // Max sequence length

    for (int i = 0; i < 20; i++) {
      final inputIds = tokenizer.encode("test message for inference");
      final attnMask = List.filled(inputLen, 1).toList();

      final feed = {
        'input_ids': Int64Tensor(inputIds.length, inputIds),
        'attention_mask': Int64Tensor(attnMask.length, attnMask),
      };

      final inferStart = DateTime.now();
      await session!.run(feed);
      timings.add(DateTime.now().difference(inferStart).inMilliseconds);
    }

    final avgMs = timings.reduce((a, b) => a + b) / timings.length;
    final modelSize = (await _getModelSize());

    return MeasurementResults(
      modelSizeMB: modelSize,
      loadTimeMs: loadMs,
      inferenceMs: avgMs,
      peakRAMMB: vmhwm,
      rssMB: rss,
      pass: modelSize < 150 && loadMs < 2000 && avgMs < 800 && vmhwm < 600,
    );
  } catch (e) {
    // Any failure returns 0 (FAILED)
    return MeasurementResults(
      modelSizeMB: 0,
      loadTimeMs: 0,
      inferenceMs: 0,
      peakRAMMB: 0,
      rssMB: 0,
      pass: false,
    );
  } finally {
    await session?.close();
    await env?.close();
  }
}

Future<double> _getModelSize() async {
  try {
    final byteData = await rootBundle.load('assets/models/scams-detector.onnx');
    return byteData.lengthInBytes / (1024 * 1024);
  } catch (_) {
    return 0;  // FAILED if not present
  }
}

class _SimpleTokenizer {
  List<int> encode(String text) {
    final tokens = <int>[];
    tokens.add(101);  // [CLS]
    final words = text.split(' ');
    for (final w in words.take(31)) {
      tokens.add(w.hashCode % 30000 + 100);
    }
    tokens.add(102);  // [SEP]
    while (tokens.length < 64) tokens.add(0);
    return tokens;
  }
}