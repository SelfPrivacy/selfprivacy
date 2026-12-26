import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/backup_snapshot_tiles/snapshot_id_tile.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../../catalog_case.dart';

@UseCase(
  name: 'Default',
  type: SnapshotIdTile,
  path: '[Atoms]/list_tiles/backup_snapshot_tiles',
)
Widget snapshotIdTileDefault(BuildContext context) => CatalogCase(
  key: const ValueKey('SnapshotIdTile/Default'),
  id: 'SnapshotIdTile/Default',
  variant: 'Default',
  host: PreviewHost.content,
  width: 560,
  height: 170,
  builder: (context, fixtures, controller, update) =>
      const SnapshotIdTile(snapshotId: 'a1b2c3d4'),
);
