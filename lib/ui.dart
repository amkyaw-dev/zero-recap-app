import 'package:flutter/material.dart';

import 'theme.dart';

void showAppToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
  );
}

class PageHeader extends StatelessWidget {
  final String eyebrow;
  final String title1;
  final String title2;
  final String lede;
  final Widget? trailing;

  const PageHeader({
    super.key,
    required this.eyebrow,
    required this.title1,
    required this.title2,
    required this.lede,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final isMy = Localizations.localeOf(context).languageCode == 'my';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 18, height: 1.5, color: AppColors.accent),
            const SizedBox(width: 8),
            Expanded(child: MonoLabel(eyebrow, color: AppColors.textDim)),
          ],
        ),
        const SizedBox(height: 10),
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontFamily: 'Fraunces',
              fontFamilyFallback: const ['NotoSansMyanmar', 'InstrumentSans'],
              fontSize: isMy ? 30 : 36,
              height: isMy ? 1.35 : 1.08,
              fontWeight: FontWeight.w500,
              color: AppColors.text,
            ),
            children: [
              TextSpan(text: title1),
              TextSpan(
                text: title2,
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  color: AppColors.accent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          lede,
          style: TextStyle(
            fontSize: 14,
            height: isMy ? 1.8 : 1.55,
            color: AppColors.textDim,
          ),
        ),
        if (trailing != null) ...[const SizedBox(height: 12), trailing!],
      ],
    );
  }
}

class Labeled extends StatelessWidget {
  final String label;
  final Widget child;
  final Widget? trailing;

  const Labeled({
    super.key,
    required this.label,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: MonoLabel(label)),
            if (trailing != null) trailing!,
          ],
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class PanelHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const PanelHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: MonoLabel(title)),
        if (trailing != null) trailing!,
      ],
    );
  }
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.panelHi,
      title: Text(title,
          style: const TextStyle(fontFamily: 'Fraunces', fontSize: 20)),
      content: Text(message,
          style: const TextStyle(color: AppColors.textDim, height: 1.5)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}
