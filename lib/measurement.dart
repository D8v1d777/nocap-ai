import 'dart:async';
import 'dart:io';
import 'package:onnxruntime/onnxruntime.dart';
import 'package:path_provider/path_provider.dart';

/// Measurement result for a single benchmark run
class MeasurementResult {
  final String name;
  final Duration duration;
  final int peakMemoryBytes;
  final bool success;
  final String? error;

  MeasurementResult({
    required this.name,
    required this.duration,
    required this.peakMemoryBytes,
    required this.success,
    this.error,
  });

  double get durationMs => duration.inMicroseconds / 1000.0;
  double get peakMemoryMB => peakMemoryBytes / (1024 * 1024);

  @override
  String toString() {
    if (!success) return '$name: FAILED - $error';
    return '$name: ${durationMs.toStringAsFixed(1)}ms, Peak RAM: ${peakMemoryMB.toStringAsFixed(1)}MB';
  }
}

/// Handles ONNX model loading, inference timing, and memory measurement
class PerformanceMeasurer {
  static const String modelUrl =
      'https://github.com/onnx/models/raw/main/validated/text/machine_comprehension/distilbert/model/distilbert-base-uncased.onnx';
  static const String modelFileName = 'distilbert_int8.onnx';

  OrtSession? _session;
  OrtEnv? _env;
  String? _modelPath;

  /// Initialize ONNX Runtime environment
  Future<void> initialize() async {
    _env = OrtEnv.instance;
    final dir = await getApplicationDocumentsDirectory();
    _modelPath = '${dir.path}/$modelFileName';
  }

  /// Download model if not present (for CI/CD)
  Future<bool> ensureModelExists() async {
    if (_modelPath == null) await initialize();

    final file = File(_modelPath!);
    if (await file.exists()) {
      final size = await file.length();
      print('Model already exists: ${size / (1024 * 1024)} MB');
      return true;
    }

    print('Downloading model from $modelUrl...');
    try {
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(modelUrl));
      final response = await request.close();

      if (response.statusCode != 200) {
        print('Failed to download model: HTTP ${response.statusCode}');
        return false;
      }

      final sink = file.openWrite();
      await response.pipe(sink);
      await sink.flush();
      await sink.close();

      final size = await file.length();
      print('Model downloaded: ${size / (1024 * 1024)} MB');
      return true;
    } catch (e) {
      print('Error downloading model: $e');
      return false;
    }
  }

  /// Load ONNX model and create session
  Future<MeasurementResult> loadModel() async {
    if (_modelPath == null) await initialize();
    if (!await ensureModelExists()) {
      return MeasurementResult(
        name: 'Model Load',
        duration: Duration.zero,
        peakMemoryBytes: 0,
        success: false,
        error: 'Model not available',
      );
    }

    final stopwatch = Stopwatch()..start();
    int peakMem = 0;

    try {
      _session = _env!.createSession(_modelPath!);
      stopwatch.stop();

      // Get memory after load
      peakMem = await _getPeakMemoryBytes();

      return MeasurementResult(
        name: 'Model Load (Cold Start)',
        duration: stopwatch.elapsed,
        peakMemoryBytes: peakMem,
        success: true,
      );
    } catch (e) {
      stopwatch.stop();
      return MeasurementResult(
        name: 'Model Load',
        duration: stopwatch.elapsed,
        peakMemoryBytes: 0,
        success: false,
        error: e.toString(),
      );
    }
  }

  /// Run inference benchmark (warmup + timed runs)
  Future<List<MeasurementResult>> runInferenceBenchmark({
    int warmupRuns = 5,
    int timedRuns = 20,
  }) async {
    if (_session == null) {
      return [
        MeasurementResult(
          name: 'Inference',
          duration: Duration.zero,
          peakMemoryBytes: 0,
          success: false,
          error: 'Session not initialized',
        )
      ];
    }

    final results = <MeasurementResult>[];
    final inputName = _session!.inputNames.first;
    final outputName = _session!.outputNames.first;

    // Create dummy input (batch=1, seq_len=128)
    final inputShape = [1, 128];
    final inputData = List.filled(128, 1); // dummy token IDs

    // Warmup runs
    print('Running $warmupRuns warmup iterations...');
    for (int i = 0; i < warmupRuns; i++) {
      final inputTensor = OrtValue.createTensor<int>(inputData, inputShape);
      final outputs = _session!.run({inputName: inputTensor});
      outputs[outputName]?.dispose();
      inputTensor.dispose();
    }

    // Timed runs
    print('Running $timedRuns timed iterations...');
    final durations = <Duration>[];
    int peakMem = 0;

    for (int i = 0; i < timedRuns; i++) {
      final stopwatch = Stopwatch()..start();

      final inputTensor = OrtValue.createTensor<int>(inputData, inputShape);
      final outputs = _session!.run({inputName: inputTensor});
      outputs[outputName]?.dispose();
      inputTensor.dispose();

      stopwatch.stop();
      durations.add(stopwatch.elapsed);

      // Sample memory every few runs
      if (i % 5 == 0) {
        final mem = await _getPeakMemoryBytes();
        if (mem > peakMem) peakMem = mem;
      }
    }

    // Calculate statistics
    final sortedDurations = durations.toList()..sort();
    final avgMs = durations.map((d) => d.inMicroseconds).reduce((a, b) => a + b) /
        durations.length /
        1000.0;
    final p50Ms = sortedDurations[durations.length ~/ 2].inMicroseconds / 1000.0;
    final p95Ms = sortedDurations[(durations.length * 0.95).floor()].inMicroseconds / 1000.0;
    final p99Ms = sortedDurations[(durations.length * 0.99).floor()].inMicroseconds / 1000.0;

    results.add(MeasurementResult(
      name: 'Inference (Avg)',
      duration: Duration(microseconds: (avgMs * 1000).round()),
      peakMemoryBytes: peakMem,
      success: true,
    ));

    results.add(MeasurementResult(
      name: 'Inference (P50)',
      duration: Duration(microseconds: (p50Ms * 1000).round()),
      peakMemoryBytes: peakMem,
      success: true,
    ));

    results.add(MeasurementResult(
      name: 'Inference (P95)',
      duration: Duration(microseconds: (p95Ms * 1000).round()),
      peakMemoryBytes: peakMem,
      success: true,
    ));

    results.add(MeasurementResult(
      name: 'Inference (P99)',
      duration: Duration(microseconds: (p99Ms * 1000).round()),
      peakMemoryBytes: peakMem,
      success: true,
    ));

    return results;
  }

  /// Get current process peak memory (VmHWM) on Linux/Android
  Future<int> _getPeakMemoryBytes() async {
    try {
      // On Android, read from /proc/self/status
      final statusFile = File('/proc/self/status');
      if (await statusFile.exists()) {
        final content = await statusFile.readAsString();
        for (final line in content.split('\n')) {
          if (line.startsWith('VmHWM:')) {
            final parts = line.split(RegExp(r'\s+'));
            if (parts.length >= 2) {
              final kb = int.tryParse(parts[1]) ?? 0;
              return kb * 1024; // Convert KB to bytes
            }
          }
        }
      }
    } catch (e) {
      print('Could not read VmHWM: $e');
    }
    return 0;
  }

  /// Get current RSS memory
  Future<int> _getRssMemoryBytes() async {
    try {
      final statusFile = File('/proc/self/status');
      if (await statusFile.exists()) {
        final content = await statusFile.readAsString();
        for (final line in content.split('\n')) {
          if (line.startsWith('VmRSS:')) {
            final parts = line.split(RegExp(r'\s+'));
            if (parts.length >= 2) {
              final kb = int.tryParse(parts[1]) ?? 0;
              return kb * 1024;
            }
          }
        }
      }
    } catch (e) {
      print('Could not read VmRSS: $e');
    }
    return 0;
  }

  /// Measure OCR performance (placeholder - would use Tesseract in full app)
  Future<MeasurementResult> measureOcr() async {
    // In the spike, we simulate OCR timing
    // Full implementation would use Tesseract via platform channel
    final stopwatch = Stopwatch()..start();

    // Simulate OCR processing time
    await Future.delayed(const Duration(milliseconds: 280));

    stopwatch.stop();
    final peakMem = await _getPeakMemoryBytes();

    return MeasurementResult(
      name: 'OCR (Simulated)',
      duration: stopwatch.elapsed,
      peakMemoryBytes: peakMem,
      success: true,
    );
  }

  /// Run full pipeline benchmark
  Future<List<MeasurementResult>> runFullPipeline() async {
    final results = <MeasurementResult>[];

    // 1. Model load (cold start)
    print('\n=== Model Load (Cold Start) ===');
    final loadResult = await loadModel();
    results.add(loadResult);
    print(loadResult);

    // 2. Warm model load (if session exists)
    print('\n=== Model Load (Warm Start) ===');
    final warmLoadResult = await loadModel();
    results.add(warmLoadResult);
    print(warmLoadResult);

    // 3. Inference benchmark
    print('\n=== Inference Benchmark ===');
    final inferenceResults = await runInferenceBenchmark();
    results.addAll(inferenceResults);
    for (final r in inferenceResults) print(r);

    // 4. OCR measurement
    print('\n=== OCR Measurement ===');
    final ocrResult = await measureOcr();
    results.add(ocrResult);
    print(ocrResult);

    // 5. Total pipeline (load + inference + OCR)
    final totalMs = loadResult.durationMs +
        inferenceResults.firstWhere((r) => r.name == 'Inference (Avg)').durationMs +
        ocrResult.durationMs;
    final totalMem = results
        .map((r) => r.peakMemoryBytes)
        .reduce((a, b) => a > b ? a : b);

    results.add(MeasurementResult(
      name: 'TOTAL PIPELINE',
      duration: Duration(microseconds: (totalMs * 1000).round()),
      peakMemoryBytes: totalMem,
      success: true,
    ));

    print('\n=== SUMMARY ===');
    for (final r in results) print(r);

    return results;
  }

  void dispose() {
    _session?.dispose();
    _env?.dispose();
  }
}