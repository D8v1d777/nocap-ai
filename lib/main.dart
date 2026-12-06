library main;

import 'package:flutter/material.dart';
import 'measurement.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ONNX Runtime Feasibility Benchmark',
        home: const Page(),
        debugShowCheckedModeBanner: false,
      );
}

class Page extends StatefulWidget {
  const Page({super.key});
  @override
  State<Page> createState() => _PageState();
}

class _PageState extends State<Page> {
  late Future<MeasurementResults> results;

  @override
  void initState() {
    super.initState();
    results = runMeasurements();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Runtime Feasibility')),
      body: FutureBuilder<MeasurementResults>(
        future: results,
        builder: (context, snap) {
          final r = snap.data;
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text('BENCHMARK FAILED\n${snap.error}'),
              ),
            );
          }
          if (r == null) {
            return const Center(child: CircularProgressIndicator());
          }

          if (r.errorCount > 0) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              const Text('MEASUREMENT FAILED',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.red)),
              const SizedBox(height: 16),
              Card(
                color: Colors.red[50],
                child: ListTile(
                  title: const Text('Error', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(r.errorMessage, style: const TextStyle(color: Colors.red)),
                ),
              ),
            ]);
          }

          return ListView(padding: const EdgeInsets.all(16), children: [
            const Text('DEVICE: Android (model not captured)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Card(
              color: Colors.amber[50],
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'IMPORTANT: This is an ONNX runtime feasibility benchmark, not a scam detector. '
                  'It runs a model session with fixed synthetic token IDs. It does not validate '
                  'a trained scam-classification head, real-message tokenization, labels, '
                  'classification quality, or an end-to-end verdict.',
                ),
              ),
            ),
            const SizedBox(height: 12),
            _card('Model Size', '${r.modelSizeMB.toStringAsFixed(1)} MB',
                r.modelSizeMB < 150, r.modelSizeMB.isFinite && r.modelSizeMB > 0),
            _card('Model Load', '${r.loadTimeMs.toStringAsFixed(2)} ms',
                r.loadTimeMs < 2000, r.modelSizeMB > 0),
            _card('ONNX session.run avg (20)', '${r.inferenceMs.toStringAsFixed(3)} ms',
                r.inferenceMs < 800, r.loadTimeMs > 0),
            _card('Peak process RAM (VmHWM)', '${r.peakRAMMB.toStringAsFixed(1)} MB',
                r.peakRAMMB < 600, r.inferenceMs > 0),
            _card('Current process RAM (VmRSS)', '${r.rssMB.toStringAsFixed(1)} MB',
                true, r.peakRAMMB > 0, 'reference'),
            const Divider(height: 32),
            Center(
              child: Chip(
                label: Text(r.pass
                    ? 'RUNTIME TARGETS MET — FEASIBILITY ONLY'
                    : 'RUNTIME TARGETS NOT MET — REVIEW'),
                backgroundColor: r.pass ? Colors.green[100] : Colors.red[100],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Timing scope: model/session loading and ONNX session.run only. '
              'Tokenization, preprocessing, message handling, and scam-detection quality are not measured.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            const Text('Values are device measurements from this run; record device model, Android version, and commit separately.',
                style: TextStyle(color: Colors.grey)),
          ]);
        },
      ),
    );
  }

  Widget _card(String label, String value, bool pass, bool measured, [String status = '']) {
    return Card(
      child: ListTile(
        title: Text(label),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(width: 8),
          if (!status.contains('reference'))
            Icon(measured ? (pass ? Icons.check : Icons.close) : Icons.error,
                color: measured ? (pass ? Colors.green : Colors.red) : Colors.orange),
        ]),
      ),
    );
  }
}
