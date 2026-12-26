import 'package:material_ui/material_ui.dart';

class const BrandHeader({
  super.key,
  this.title = '',
  this.hasBackButton = false,
  this.onBackButtonPressed,
}) extends StatelessWidget implements PreferredSizeWidget {
  @override
  Size get preferredSize => const Size.fromHeight(52);

  final String title;
  final bool hasBackButton;
  final VoidCallback? onBackButtonPressed;

  @override
  Widget build(BuildContext context) => AppBar(
    centerTitle: true,
    title: Text(title),
    leading: hasBackButton
        ? IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: onBackButtonPressed ?? () => Navigator.of(context).pop(),
          )
        : null,
  );
}
