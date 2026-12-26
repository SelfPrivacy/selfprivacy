import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

@Deprecated('Use skeletons instead')
// ignore: use_primary_constructors
class BrandLoader {
  static HorizontalLoader horizontal() => const HorizontalLoader();
}

class const HorizontalLoader({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: .min,
    children: [
      Text(context.tr('basis.wait')),
      const SizedBox(height: 10),
      const LinearProgressIndicator(minHeight: 3),
    ],
  );
}
