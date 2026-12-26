import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

const EdgeInsets paddingH16V0 = EdgeInsets.symmetric(horizontal: 16);

Widget wrapWithAppTheme(final BuildContext context, final Widget child) =>
    SkeletonizerConfig(
      data: SkeletonizerConfigData(brightness: Theme.of(context).brightness),
      // reactive_forms and flutter_markdown_plus still use bundled Material.
      // Its default IconTheme overrides the standalone IconButton colors.
      child: MaterialUiCompatibilityBridge(
        child: IconTheme(data: IconTheme.of(context), child: child),
      ),
    );
