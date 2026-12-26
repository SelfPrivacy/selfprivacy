import 'dart:async';

import 'package:material_ui/material_ui.dart';

class NavigationService() {
  final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  void showPopUpDialog(AlertDialog dialog) {
    final BuildContext? context = navigatorKey.currentContext;

    if (context == null) {
      showSnackBar(
        'Could not show dialog. This should not happen, please report this.',
      );
      return;
    }

    unawaited(showDialog(context: context, builder: (_) => dialog));
  }

  void showSnackBar(String text, {SnackBarBehavior? behavior}) {
    final ScaffoldMessengerState state = scaffoldMessengerKey.currentState!;
    final SnackBar snack = SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 2),
      behavior: behavior,
    );
    state.showSnackBar(snack);
  }
}
