import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

class RemoveProviderTokenDialog extends StatelessWidget {
  const RemoveProviderTokenDialog({
    required this.providerName,
    required this.maskedTokenId,
    required this.onCancel,
    required this.onConfirm,
    super.key,
  });

  final String providerName;
  final String maskedTokenId;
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
          context.tr('tokens.remove_token_confirmation'),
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
            'tokens.remove_token_description',
            namedArgs: {'provider': providerName, 'tokenId': maskedTokenId},
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: onCancel, child: Text(context.tr('basis.cancel'))),
      TextButton(
        onPressed: onConfirm,
        child: Text(
          context.tr('tokens.remove'),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      ),
    ],
  );
}
