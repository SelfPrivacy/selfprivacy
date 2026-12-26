import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/backups/backups_bloc.dart';
import 'package:selfprivacy/logic/bloc/server_jobs/server_jobs_bloc.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/ui/molecules/cards/animated_hidden_content_card.dart';
import 'package:selfprivacy/ui/molecules/info_box/info_box.dart';
import 'package:selfprivacy/utils/platform_adapter.dart';

class CopyEncryptionKeyModal extends StatefulWidget {
  const CopyEncryptionKeyModal({required this.scrollController, super.key});

  final ScrollController scrollController;

  @override
  State<CopyEncryptionKeyModal> createState() => _CopyEncryptionKeyModalState();
}

class _CopyEncryptionKeyModalState extends State<CopyEncryptionKeyModal> {
  bool isKeyVisible = false;
  bool copiedToClipboard = false;
  Timer? copyToClipboardTimer;

  @override
  void dispose() {
    copyToClipboardTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) {
    final String? encryptionKey = context
        .watch<BackupsBloc>()
        .state
        .encryptionKey;
    if (encryptionKey == null) {
      return ListView(
        controller: widget.scrollController,
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 16),
          Text(
            context.tr('backup.backups_encryption_key'),
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          InfoBox(
            text: context.tr('backup.backups_encryption_key_not_found'),
            isWarning: true,
          ),
        ],
      );
    }
    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 16),
        Text(
          context.tr('backup.backups_encryption_key'),
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          context.tr('backup.backups_encryption_key_description'),
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        AnimatedHiddenContentCard(
          buttonText: context.tr('backup.backups_encryption_key_show'),
          hiddenText: encryptionKey,
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () async {
            setState(() {
              copiedToClipboard = true;
            });
            setState(() {
              copyToClipboardTimer?.cancel();
              copyToClipboardTimer = Timer(const Duration(seconds: 5), () {
                setState(() {
                  copiedToClipboard = false;
                });
              });
            });
            await PlatformAdapter.setClipboard(encryptionKey);
          },
          icon: const Icon(Icons.copy_all_outlined, size: 18),
          label: Text(
            copiedToClipboard
                ? context.tr('basis.copied_to_clipboard')
                : context.tr('backup.backups_encryption_key_copy'),
          ),
        ),
      ],
    );
  }
}
