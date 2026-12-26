import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/ui/molecules/cards/server_job_card.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';
import '../../../fixtures.dart';

@UseCase(name: 'created', type: ServerJobCard, path: '[Molecules]/cards')
Widget serverJobCardCreated(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerJobCard/created'),
  id: 'ServerJobCard/created',
  variant: 'created',
  host: PreviewHost.content,
  width: 560,
  height: 250,
  builder: (context, fixtures, controller, update) =>
      ServerJobCard(serverJob: demoJob(JobStatusEnum.created)),
);

@UseCase(name: 'running', type: ServerJobCard, path: '[Molecules]/cards')
Widget serverJobCardRunning(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerJobCard/running'),
  id: 'ServerJobCard/running',
  variant: 'running',
  host: PreviewHost.content,
  width: 560,
  height: 250,
  builder: (context, fixtures, controller, update) =>
      ServerJobCard(serverJob: demoJob(JobStatusEnum.running)),
);

@UseCase(name: 'rebuilding', type: ServerJobCard, path: '[Molecules]/cards')
Widget serverJobCardRebuilding(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerJobCard/rebuilding'),
  id: 'ServerJobCard/rebuilding',
  variant: 'rebuilding',
  host: PreviewHost.content,
  width: 560,
  height: 250,
  builder: (context, fixtures, controller, update) => ServerJobCard(
    serverJob: ServerJob(
      name: 'Upgrade system',
      description: 'Upgrading the system to the latest version.',
      status: JobStatusEnum.running,
      uid: 'catalog-upgrade',
      typeId: 'system.nixos.upgrade',
      updatedAt: referenceTime,
      createdAt: referenceTime,
      progress: 0,
      statusText: 'Starting the system rebuild...',
    ),
  ),
);

@UseCase(name: 'finished', type: ServerJobCard, path: '[Molecules]/cards')
Widget serverJobCardFinished(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerJobCard/finished'),
  id: 'ServerJobCard/finished',
  variant: 'finished',
  host: PreviewHost.content,
  width: 560,
  height: 250,
  builder: (context, fixtures, controller, update) => ServerJobCard(
    serverJob: demoJob(JobStatusEnum.finished),
    onRemove: () => fixtures.record('Remove job'),
  ),
);

@UseCase(name: 'error', type: ServerJobCard, path: '[Molecules]/cards')
Widget serverJobCardError(BuildContext context) => CatalogCase(
  key: const ValueKey('ServerJobCard/error'),
  id: 'ServerJobCard/error',
  variant: 'error',
  host: PreviewHost.content,
  width: 560,
  height: 250,
  builder: (context, fixtures, controller, update) => ServerJobCard(
    serverJob: demoJob(JobStatusEnum.error),
    onRemove: () => fixtures.record('Remove job'),
  ),
);
