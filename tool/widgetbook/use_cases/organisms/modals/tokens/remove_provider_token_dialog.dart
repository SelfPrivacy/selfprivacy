import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/organisms/modals/tokens/remove_provider_token_dialog.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../../catalog_case.dart';

@UseCase(
  name: 'Confirmation',
  type: RemoveProviderTokenDialog,
  path: '[Organisms]/modals/tokens',
)
Widget removeProviderTokenConfirmation(final BuildContext context) =>
    CatalogCase(
      key: const ValueKey('RemoveProviderTokenDialog/Confirmation'),
      id: 'RemoveProviderTokenDialog/Confirmation',
      variant: 'Confirmation',
      host: PreviewHost.dialog,
      builder:
          (final context, final fixtures, final controller, final update) =>
              RemoveProviderTokenDialog(
                providerName: 'Backblaze',
                maskedTokenId: '0123…cdef',
                onCancel: () {
                  catalogActions.record('Cancelled');
                  Navigator.of(context).pop();
                },
                onConfirm: () {
                  catalogActions.record('Confirmed');
                  Navigator.of(context).pop();
                },
              ),
    );
