import 'package:flutter/material.dart';
import 'package:selfprivacy/ui/organisms/modals/tokens/remove_backup_token_dialog.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../../catalog_case.dart';

@UseCase(
  name: 'Confirmation',
  type: RemoveBackupTokenDialog,
  path: '[Organisms]/modals/tokens',
)
Widget removeBackupTokenConfirmation(final BuildContext context) => CatalogCase(
  key: const ValueKey('RemoveBackupTokenDialog/Confirmation'),
  id: 'RemoveBackupTokenDialog/Confirmation',
  variant: 'Confirmation',
  host: PreviewHost.dialog,
  builder: (final context, final fixtures, final controller, final update) =>
      RemoveBackupTokenDialog(
        providerName: 'backblaze',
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
