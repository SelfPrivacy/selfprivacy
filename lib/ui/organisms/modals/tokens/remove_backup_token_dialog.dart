import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class RemoveBackupTokenDialog extends StatelessWidget {
  const RemoveBackupTokenDialog({
    required this.providerName,
    required this.onCancel,
    required this.onConfirm,
    super.key,
  });

  final String providerName;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(final BuildContext context) => AlertDialog(
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Icon(Icons.link_off_outlined),
        const SizedBox(height: 16),
        Text(
          context.tr('tokens.remove_backup_token_alert.title'),
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
      ],
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr(
            'tokens.remove_backup_token_alert.description',
            args: [providerName],
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: onCancel,
        child: Text(context.tr('tokens.remove_backup_token_alert.no')),
      ),
      TextButton(
        onPressed: onConfirm,
        child: Text(
          context.tr('tokens.remove_backup_token_alert.yes'),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      ),
    ],
  );
}
