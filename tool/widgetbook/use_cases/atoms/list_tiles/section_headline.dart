import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/section_headline.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';

@UseCase(name: 'Title', type: SectionHeadline, path: '[Atoms]/list_tiles')
Widget sectionHeadlineTitle(BuildContext context) => CatalogCase(
  key: const ValueKey('SectionHeadline/Title'),
  id: 'SectionHeadline/Title',
  variant: 'Title',
  host: PreviewHost.content,
  width: 560,
  height: 160,
  builder: (context, fixtures, controller, update) =>
      SectionHeadline(title: textKnob(context, 'Backups'), subtitle: null),
);

@UseCase(name: 'Subtitle', type: SectionHeadline, path: '[Atoms]/list_tiles')
Widget sectionHeadlineSubtitle(BuildContext context) => CatalogCase(
  key: const ValueKey('SectionHeadline/Subtitle'),
  id: 'SectionHeadline/Subtitle',
  variant: 'Subtitle',
  host: PreviewHost.content,
  width: 560,
  height: 160,
  builder: (context, fixtures, controller, update) => SectionHeadline(
    title: textKnob(context, 'Backups'),
    subtitle: 'Automatic and manual snapshots',
  ),
);
