import 'package:material_ui/material_ui.dart';

class ListTileOnSurfaceVariant extends StatelessWidget {
  const ListTileOnSurfaceVariant({
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.trailingIcon,
    this.onTap,
    this.disableSubtitleOverflow = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final Function()? onTap;
  final bool disableSubtitleOverflow;

  Widget? getSubtitle() {
    if (subtitle == null) {
      return null;
    }
    if (disableSubtitleOverflow) {
      return Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    return Text(subtitle!);
  }

  @override
  Widget build(final BuildContext context) => ListTile(
    title: Text(title),
    subtitle: getSubtitle(),
    onTap: onTap,
    textColor: Theme.of(context).colorScheme.onSurfaceVariant,
    leading: leadingIcon != null ? Icon(leadingIcon) : null,
    trailing: trailingIcon != null ? Icon(trailingIcon) : null,
    iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
  );
}
