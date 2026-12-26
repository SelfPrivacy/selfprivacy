// reactive_forms 18 builds its fields with Flutter's bundled Material widgets.
import 'package:flutter/material.dart' as legacy;
import 'package:material_ui/material_ui.dart';
import 'package:reactive_forms/reactive_forms.dart';

export 'package:flutter/material.dart'
    show
        FloatingLabelBehavior,
        InputDecoration,
        OutlineInputBorder,
        SwitchListTile,
        TextField;

Widget reactiveForm({
  required FormGroup formGroup,
  required Widget child,
  Key? key,
}) => legacy.Material(
  key: key,
  type: legacy.MaterialType.transparency,
  child: ReactiveForm(formGroup: formGroup, child: child),
);
