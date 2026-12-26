import 'package:material_ui/material_ui.dart';

class const SectionHeadline({required this.title, this.subtitle, super.key})
    extends StatelessWidget {
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(
      title,
      style: Theme.of(context).textTheme.headlineSmall!
          .copyWith(color: Theme.of(context).colorScheme.secondary),
    ),
    subtitle: subtitle != null
        ? Text(subtitle!, style: Theme.of(context).textTheme.labelMedium)
        : null,
  );
}
