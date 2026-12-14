/// Verdict Card - Main result display with animated verdict icon

import 'package:flutter/material.dart';
import '../models/scam_result.dart';
import '../utils/constants.dart';

class VerdictCard extends StatelessWidget {
  final VerdictType verdict;
  final double confidence;
  final String verdictLabel;
  final Duration processingTime;
  final bool fromOCR;

  const VerdictCard({
    super.key,
    required this.verdict,
    required this.confidence,
    required this.verdictLabel,
    required this.processingTime,
    this.fromOCR = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 4,
      shadowColor: verdict.color.withOpacity(0.3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        side: BorderSide(color: verdict.color, width: 2),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppConstants.cardRadius),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              verdict.color.withOpacity(0.12),
              verdict.color.withOpacity(0.04),
            ],
          ),
        ),
        padding: const EdgeInsets.all(AppConstants.largePadding),
        child: Column(
          children: [
            // Verdict emoji and label
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Animated verdict icon
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: verdict.color.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    verdict.emoji,
                    style: const TextStyle(fontSize: 56),
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      verdictLabel,
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: verdict.color,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${(confidence * 100).toStringAsFixed(1)}% Confidence',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: verdict.color.withOpacity(0.8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Confidence bar
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Confidence Level',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      '${(confidence * 100).toStringAsFixed(0)}%',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: verdict.color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: confidence,
                    minHeight: 10,
                    backgroundColor: verdict.color.withOpacity(0.15),
                    valueColor: AlwaysStoppedAnimation<Color>(verdict.color),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Metadata row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildMetaItem(
                  context,
                  Icons.timer_outlined,
                  '${processingTime.inMilliseconds}ms',
                  'Processing',
                ),
                _buildMetaItem(
                  context,
                  fromOCR ? Icons.camera_alt_outlined : Icons.text_fields_outlined,
                  fromOCR ? 'OCR + ML' : 'Text Input',
                  'Source',
                ),
                _buildMetaItem(
                  context,
                  Icons.security_outlined,
                  'On-Device',
                  'Privacy',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetaItem(BuildContext context, IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: verdict.color, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: verdict.color,
              ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}