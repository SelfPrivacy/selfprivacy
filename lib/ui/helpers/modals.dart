import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/atoms/buttons/dialog_action_button.dart';

DialogRoute<void> showPopUpAlert({
  required final BuildContext context,
  required final String description,
  final String? actionButtonTitle,
  final void Function()? actionButtonOnPressed,
  final void Function()? cancelButtonOnPressed,
  final String? alertTitle,
  final String? cancelButtonTitle,
}) {
  final route = DialogRoute<void>(
    context: context,
    builder: (final context) => AlertDialog(
      title: Text(alertTitle ?? context.tr('basis.alert')),
      content: Text(description),
      actions: [
        if (actionButtonTitle != null)
          DialogActionButton(
            text: actionButtonTitle,
            isRed: true,
            onPressed: actionButtonOnPressed,
          ),
        DialogActionButton(
          text: cancelButtonTitle ?? context.tr('basis.cancel'),
          onPressed: cancelButtonOnPressed,
        ),
      ],
    ),
  );
  unawaited(Navigator.of(context).push(route));
  return route;
}
