import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

class QrModal extends StatelessWidget {
  const QrModal({
    required this.title,
    required this.qrData,
    required this.scrollController,
    super.key,
  });

  final String title;
  final String qrData;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    controller: scrollController,
    children: [
      const Gap(16),
      Text(
        title,
        style: Theme.of(context).textTheme.headlineSmall,
        textAlign: .center,
      ),
      const Gap(16),
      QrImageView(
        data: qrData,
        version: QrVersions.auto,
        dataModuleStyle: QrDataModuleStyle(
          dataModuleShape: .square,
          color: Theme.of(context).colorScheme.onSurface,
        ),
        eyeStyle: QrEyeStyle(
          eyeShape: .square,
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ],
  );
}
