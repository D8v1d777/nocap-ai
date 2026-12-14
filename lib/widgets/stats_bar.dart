/// Stats Bar - Shows detection statistics and performance metrics

import 'package:flutter/material.dart';
import '../services/scam_detector_service.dart';
import '../utils/constants.dart';

class StatsBar extends StatelessWidget {
  final ScamDetectorService detectorService;

  const StatsBar({
    super.key,
    required this.detectorService,
  });

  @override
  Widget build(BuildContext context) {
    final stats = detectorService.getStats();
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.largePadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.analytics_outlined,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Session Statistics',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Detection counts
            Row(
              children: [
                Expanded(child: _buildStatItem('Total', stats.totalDetections.toString(), Icons.format_list_numbered, theme.colorScheme.primary)),
                Expanded(child: _buildStatItem('Scams', stats.scamDetections.toString(), Icons.warning_amber_rounded, Colors.red)),
                Expanded(child: _buildStatItem('Suspicious', stats.suspiciousDetections.toString(), Icons.help_outline, Colors.orange)),
                Expanded(child: _buildStatItem('Safe', stats.safeDetections.toString(), Icons.check_circle_outline, Colors.green)),
              ],
            ),

            const SizedBox(height: 16),

            // Performance metrics
            const Divider(),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: _buildPerfItem(
                    'Avg Time',
                    '${stats.averageProcessingTime.inMilliseconds}ms',
                    Icons.timer_outlined,
                  ),
                ),
                Expanded(
                  child: _buildPerfItem(
                    'Model',
                    stats.onnxMetrics.isModelLoaded ? 'Loaded' : 'Not Loaded',
                    stats.onnxMetrics.isModelLoaded ? Icons.check_circle : Icons.cloud_off,
                  ),
                ),
                Expanded(
                  child: _buildPerfItem(
                    'Model Size',
                    '${stats.onnxMetrics.modelSizeMB.toStringAsFixed(1)}MB',
                    Icons.data_object_outlined,
                  ),
                ),
                Expanded(
                  child: _buildPerfItem(
                    'Peak RAM',
                    '${stats.onnxMetrics.peakMemoryMB.toStringAsFixed(1)}MB',
                    Icons.memory_outlined,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildPerfItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.grey[600], size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.grey[800],
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Colors.grey[500],
          ),
        ),
      ],
    );
  }
}