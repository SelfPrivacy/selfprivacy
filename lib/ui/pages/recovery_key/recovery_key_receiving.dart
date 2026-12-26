import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/ui/organisms/displays/key_display.dart';

class NewRecoveryKeyPage extends StatelessWidget {
  const NewRecoveryKeyPage({required this.recoveryKey, super.key});

  final String recoveryKey;

  @override
  Widget build(final BuildContext context) => BrandHeroScreen(
    heroTitle: context.tr('recovery_key.key_main_header'),
    heroSubtitle: context.tr('recovery_key.key_receiving_description'),
    hasBackButton: false,
    hasFlashButton: false,
    children: [
      KeyDisplay(
        keyToDisplay: recoveryKey,
        canCopy: false,
        infoboxText: context.tr('recovery_key.key_receiving_info'),
      ),
    ],
  );
}
