/// Input Section - Text input with action buttons

import 'package:flutter/material.dart';
import '../models/scam_result.dart';
import '../utils/constants.dart';

class InputSection extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onAnalyze;
  final VoidCallback onPaste;
  final VoidCallback onScreenshot;
  final bool isProcessing;
  final SupportedLanguage selectedLanguage;

  const InputSection({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onAnalyze,
    required this.onPaste,
    required this.onScreenshot,
    required this.isProcessing,
    required this.selectedLanguage,
  });

  @override
  Widget build(BuildContext context) {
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
                  Icons.message_outlined,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Message to Analyze',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Text field
            TextField(
              controller: controller,
              focusNode: focusNode,
              maxLines: 6,
              minLines: 4,
              textInputAction: TextInputAction.newline,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontSize: AppConstants.textSizeLarge,
                height: 1.5,
              ),
              decoration: InputDecoration(
                hintText: _getHintText(),
                hintStyle: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant.withOpacity(0.6),
                  fontSize: AppConstants.textSizeLarge,
                ),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withOpacity(0.3),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(16),
              ),
            ),

            const SizedBox(height: 16),

            // Character count and language info
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${controller.text.length} characters',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    selectedLanguage.nativeName,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Action buttons row
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isProcessing ? null : onPaste,
                    icon: const Icon(Icons.content_paste, size: 20),
                    label: const Text('Paste'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isProcessing ? null : onScreenshot,
                    icon: const Icon(Icons.camera_alt_outlined, size: 20),
                    label: const Text('Screenshot'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppConstants.buttonRadius),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getHintText() {
    switch (selectedLanguage) {
      case SupportedLanguage.hindi:
        return 'यहां संदेश पेस्ट करें या टाइप करें...\nउदाहरण: "आपका खाता ₹50,000 जमा हुआ। पुष्टि करें: bit.ly/verify"';
      case SupportedLanguage.telugu:
        return 'ఇక్కడ సందేశాన్ని పేస్ట్ చేయండి లేదా టైప్ చేయండి...\nఉదాహరణ: "మీ ఖాతా ₹50,000 జమైంది। ధృవీకరించండి: bit.ly/verify"';
      default:
        return 'Paste or type a message here...\nExample: "URGENT: Your account credited ₹50,000. Confirm: bit.ly/verify"';
    }
  }
}