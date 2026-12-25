import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Carte titrée du tableau de bord et des rapports.
class ReportPanel extends StatelessWidget {
  const ReportPanel({
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    this.icon,
    this.gap = 16,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final IconData? icon;
  final double gap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final subtitle = this.subtitle;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: AppColors.primary),
                  const SizedBox(width: 12),
                ],
                Expanded(child: Text(title, style: text.titleLarge)),
                ?trailing,
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle, style: text.bodySmall),
            ],
            SizedBox(height: gap),
            child,
          ],
        ),
      ),
    );
  }
}
