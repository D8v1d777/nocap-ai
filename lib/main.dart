library main;

import 'package:flutter/material.dart';
import 'measurement.dart';

void main() => runApp(const App());

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Scam Detector - Feasibility',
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
      appBar: AppBar(title: const Text('Feasibility Spike')),
      body: FutureBuilder<MeasurementResults>(
        future: results,
        builder: (context, snap) {
          final r = snap.data;
          if (r == null) return const Center(child: CircularProgressIndicator());

          return ListView(padding: const EdgeInsets.all(16), children: [
            const Text('📱 DEVICE: Android phone',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _card('Model Size', '${r.modelSizeMB.toStringAsFixed(1)} MB',
                r.modelSizeMB < 150),
            _card('Load Time', '${r.loadTimeMs.toStringAsFixed(0)} ms',
                r.loadTimeMs < 2000),
            _card('Inference (avg 20)', '${r.inferenceMs.toStringAsFixed(0)} ms',
                r.inferenceMs < 800),
            _card('Peak RAM (VmHWM)', '${r.peakRAMMB.toStringAsFixed(0)} MB',
                r.peakRAMMB < 600),
            _card('VmRSS', '${r.rssMB.toStringAsFixed(0)} MB', true),
            const Divider(height: 32),
            Center(
              child: Chip(
                label: Text(r.pass
                    ? '✅ ALL TARGETS MET - READY FOR PHASE 1'
                    : '❌ SOME TARGETS FAILED - REVIEW'),
                backgroundColor:
                    r.pass ? Colors.green[100] : Colors.red[100],
              ),
            ),
            const SizedBox(height: 16),
            const Text('Status: MEASURED values only. No estimates.',
                style: TextStyle(color: Colors.grey)),
          ]);
        },
      ),
    );
  }

  Widget _card(String label, String value, bool pass) => Card(
        child: ListTile(
          title: Text(label),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(width: 8),
            Icon(pass ? Icons.check : Icons.close,
                color: pass ? Colors.green : Colors.red),
          ]),
        ),
      );
}