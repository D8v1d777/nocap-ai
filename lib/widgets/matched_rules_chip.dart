/// Matched Rules Chips - Shows which scam patterns were detected

import 'package:flutter/material.dart';
import '../utils/constants.dart';

class MatchedRulesChips extends StatelessWidget {
  final List<String> rules;
  final String language;

  const MatchedRulesChips({
    super.key,
    required this.rules,
    required this.language,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Filter out internal rules
    final displayRules = rules.where((r) =>
        !r.startsWith('rules_') &&
        r != 'whitelist_match' &&
        r != 'ocr_extracted').toList();

    if (displayRules.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppConstants.largePadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.rule_outlined,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Detected Patterns',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: displayRules.map((rule) {
                final label = _getRuleLabel(rule);
                final color = _getRuleColor(rule);
                return Chip(
                  label: Text(label),
                  avatar: Icon(
                    _getRuleIcon(rule),
                    size: 16,
                    color: color,
                  ),
                  backgroundColor: color.withOpacity(0.1),
                  labelStyle: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w500,
                  ),
                  side: BorderSide(color: color.withOpacity(0.3)),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  String _getRuleLabel(String rule) {
    // Extract category from rule key (e.g., 'en_upi_fraud' -> 'UPI Fraud')
    final parts = rule.split('_');
    if (parts.length >= 3) {
      final category = parts.sublist(2).join('_');
      return _formatCategory(category);
    }
    return rule;
  }

  String _formatCategory(String category) {
    const labels = {
      'upi_fraud': 'UPI Fraud',
      'fake_kyc': 'Fake KYC',
      'digital_arrest': 'Digital Arrest',
      'phishing_link': 'Phishing Link',
      'loan_scam': 'Loan Scam',
      'job_scam': 'Job Scam',
      'prize_scam': 'Prize Scam',
    };
    return labels[category] ?? _capitalizeWords(category.replaceAll('_', ' '));
  }

  String _capitalizeWords(String text) {
    return text.split(' ').map((w) => w.isEmpty ? '' : w[0].toUpperCase() + w.substring(1)).join(' ');
  }

  Color _getRuleColor(String rule) {
    if (rule.contains('upi_fraud') || rule.contains('fake_kyc') ||
        rule.contains('digital_arrest') || rule.contains('phishing_link')) {
      return Colors.red;
    }
    if (rule.contains('loan_scam') || rule.contains('job_scam') || rule.contains('prize_scam')) {
      return Colors.orange;
    }
    return Colors.blue;
  }

  IconData _getRuleIcon(String rule) {
    if (rule.contains('upi_fraud')) return Icons.account_balance_wallet_outlined;
    if (rule.contains('fake_kyc')) return Icons.credit_card_off;
    if (rule.contains('digital_arrest')) return Icons.gavel;
    if (rule.contains('phishing_link')) return Icons.link_off;
    if (rule.contains('loan_scam')) return Icons.money_off;
    if (rule.contains('job_scam')) return Icons.work_off;
    if (rule.contains('prize_scam')) return Icons.card_giftcard_outlined;
    return Icons.rule_outlined;
  }
}