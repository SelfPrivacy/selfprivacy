import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/molecules/chips/support_level_chip.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';

@UseCase(name: 'normal', type: SupportLevelChip, path: '[Molecules]/chips')
Widget supportLevelChipNormal(BuildContext context) => CatalogCase(
  key: const ValueKey('SupportLevelChip/normal'),
  id: 'SupportLevelChip/normal',
  variant: 'normal',
  host: .content,
  width: 560,
  height: 160,
  builder: (context, fixtures, controller, update) =>
      const SupportLevelChip(supportLevel: .normal, dense: false),
);

@UseCase(
  name: 'experimental',
  type: SupportLevelChip,
  path: '[Molecules]/chips',
)
Widget supportLevelChipExperimental(BuildContext context) => CatalogCase(
  key: const ValueKey('SupportLevelChip/experimental'),
  id: 'SupportLevelChip/experimental',
  variant: 'experimental',
  host: .content,
  width: 560,
  height: 160,
  builder: (context, fixtures, controller, update) =>
      const SupportLevelChip(supportLevel: .experimental, dense: false),
);

@UseCase(name: 'deprecated', type: SupportLevelChip, path: '[Molecules]/chips')
Widget supportLevelChipDeprecated(BuildContext context) => CatalogCase(
  key: const ValueKey('SupportLevelChip/deprecated'),
  id: 'SupportLevelChip/deprecated',
  variant: 'deprecated',
  host: .content,
  width: 560,
  height: 160,
  builder: (context, fixtures, controller, update) =>
      const SupportLevelChip(supportLevel: .deprecated, dense: false),
);

@UseCase(name: 'community', type: SupportLevelChip, path: '[Molecules]/chips')
Widget supportLevelChipCommunity(BuildContext context) => CatalogCase(
  key: const ValueKey('SupportLevelChip/community'),
  id: 'SupportLevelChip/community',
  variant: 'community',
  host: .content,
  width: 560,
  height: 160,
  builder: (context, fixtures, controller, update) =>
      const SupportLevelChip(supportLevel: .community, dense: false),
);

@UseCase(name: 'unknown', type: SupportLevelChip, path: '[Molecules]/chips')
Widget supportLevelChipUnknown(BuildContext context) => CatalogCase(
  key: const ValueKey('SupportLevelChip/unknown'),
  id: 'SupportLevelChip/unknown',
  variant: 'unknown',
  host: .content,
  width: 560,
  height: 160,
  builder: (context, fixtures, controller, update) =>
      const SupportLevelChip(supportLevel: .unknown, dense: false),
);

@UseCase(name: 'Dense', type: SupportLevelChip, path: '[Molecules]/chips')
Widget supportLevelChipDense(BuildContext context) => CatalogCase(
  key: const ValueKey('SupportLevelChip/Dense'),
  id: 'SupportLevelChip/Dense',
  variant: 'Dense',
  host: .content,
  width: 560,
  height: 160,
  builder: (context, fixtures, controller, update) =>
      const SupportLevelChip(supportLevel: .normal, dense: true),
);

@UseCase(
  name: 'Normal explanation',
  type: SupportLevelChip,
  path: '[Molecules]/chips',
)
Widget supportLevelChipNormalExplanation(BuildContext context) => CatalogCase(
  key: const ValueKey('SupportLevelChip/Normal explanation'),
  id: 'SupportLevelChip/Normal explanation',
  variant: 'Normal explanation',
  prepare: .chipDialog,
  host: .content,
  width: 560,
  height: 600,
  builder: (context, fixtures, controller, update) =>
      const SupportLevelChip(supportLevel: .normal, dense: false),
);

@UseCase(
  name: 'Experimental explanation',
  type: SupportLevelChip,
  path: '[Molecules]/chips',
)
Widget supportLevelChipExperimentalExplanation(BuildContext context) =>
    CatalogCase(
      key: const ValueKey('SupportLevelChip/Experimental explanation'),
      id: 'SupportLevelChip/Experimental explanation',
      variant: 'Experimental explanation',
      prepare: .chipDialog,
      host: .content,
      width: 560,
      height: 600,
      builder: (context, fixtures, controller, update) =>
          const SupportLevelChip(supportLevel: .experimental, dense: false),
    );

@UseCase(
  name: 'Deprecated explanation',
  type: SupportLevelChip,
  path: '[Molecules]/chips',
)
Widget supportLevelChipDeprecatedExplanation(BuildContext context) =>
    CatalogCase(
      key: const ValueKey('SupportLevelChip/Deprecated explanation'),
      id: 'SupportLevelChip/Deprecated explanation',
      variant: 'Deprecated explanation',
      prepare: .chipDialog,
      host: .content,
      width: 560,
      height: 600,
      builder: (context, fixtures, controller, update) =>
          const SupportLevelChip(supportLevel: .deprecated, dense: false),
    );

@UseCase(
  name: 'Community explanation',
  type: SupportLevelChip,
  path: '[Molecules]/chips',
)
Widget supportLevelChipCommunityExplanation(BuildContext context) =>
    CatalogCase(
      key: const ValueKey('SupportLevelChip/Community explanation'),
      id: 'SupportLevelChip/Community explanation',
      variant: 'Community explanation',
      prepare: .chipDialog,
      host: .content,
      width: 560,
      height: 600,
      builder: (context, fixtures, controller, update) =>
          const SupportLevelChip(supportLevel: .community, dense: false),
    );

@UseCase(
  name: 'Unknown explanation',
  type: SupportLevelChip,
  path: '[Molecules]/chips',
)
Widget supportLevelChipUnknownExplanation(BuildContext context) => CatalogCase(
  key: const ValueKey('SupportLevelChip/Unknown explanation'),
  id: 'SupportLevelChip/Unknown explanation',
  variant: 'Unknown explanation',
  prepare: .chipDialog,
  host: .content,
  width: 560,
  height: 600,
  builder: (context, fixtures, controller, update) =>
      const SupportLevelChip(supportLevel: .unknown, dense: false),
);
