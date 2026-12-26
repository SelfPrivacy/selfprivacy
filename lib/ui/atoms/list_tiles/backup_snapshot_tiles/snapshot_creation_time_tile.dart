import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';

class SnapshotCreationTimeTile extends StatelessWidget {
  const SnapshotCreationTimeTile({required this.time, super.key});

  final DateTime time;

  @override
  Widget build(final BuildContext context) => ListTile(
    leading: Icon(
      Icons.access_time_outlined,
      color: Theme.of(context).colorScheme.onSurface,
    ),
    title: Text(context.tr('backup.snapshot_creation_time_title')),
    subtitle: Text(
      '${MaterialLocalizations.of(context).formatShortDate(time.toLocal())} ${TimeOfDay.fromDateTime(time.toLocal()).format(context)}',
    ),
  );
}
