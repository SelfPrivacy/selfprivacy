import 'package:material_ui/material_ui.dart';

class const ColoredCircle({required this.color, super.key})
    extends StatelessWidget {
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(5),
      color: color.withAlpha(102),
      border: Border.all(color: color, width: 1.5),
    ),
  );
}
