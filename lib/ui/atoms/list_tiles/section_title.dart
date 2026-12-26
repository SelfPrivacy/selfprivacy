import 'package:material_ui/material_ui.dart';

class const SectionTitle({required this.title, this.error = false, super.key})
    extends StatelessWidget {
  final String title;
  final bool error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Text(
      title,
      style: Theme.of(context).textTheme.labelLarge!.copyWith(
        color: error
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.secondary,
      ),
    ),
  );
}
