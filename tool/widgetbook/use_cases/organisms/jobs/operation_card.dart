import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/models/json/server_job.dart';
import 'package:selfprivacy/ui/organisms/jobs/operation_card.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../../catalog_case.dart';
import '../../../fixtures/models.dart';

@UseCase(name: 'Queued', type: OperationCard, path: '[Organisms]/jobs')
Widget operationQueued(BuildContext context) => CatalogCase(
  key: const ValueKey('OperationCard/Queued'),
  id: 'OperationCard/Queued',
  variant: 'Queued',
  builder: (context, fixtures, controller, update) => OperationCard(
    operation: demoOperation('Queued'),
    expanded: true,
    removing: false,
    onCancel: () => fixtures.record('Cancel operation'),
    onRemove: () => fixtures.record('Remove operation history'),
  ),
);

@UseCase(name: 'Running', type: OperationCard, path: '[Organisms]/jobs')
Widget operationRunning(BuildContext context) => CatalogCase(
  key: const ValueKey('OperationCard/Running'),
  id: 'OperationCard/Running',
  variant: 'Running',
  builder: (context, fixtures, controller, update) => OperationCard(
    operation: demoOperation('Running'),
    expanded: true,
    removing: false,
    onCancel: () => fixtures.record('Cancel operation'),
    onRemove: () => fixtures.record('Remove operation history'),
  ),
);

@UseCase(name: 'Waiting', type: OperationCard, path: '[Organisms]/jobs')
Widget operationWaiting(BuildContext context) => CatalogCase(
  key: const ValueKey('OperationCard/Waiting'),
  id: 'OperationCard/Waiting',
  variant: 'Waiting',
  builder: (context, fixtures, controller, update) => OperationCard(
    operation: demoOperation('Waiting'),
    jobs: [demoJob(JobStatusEnum.running)],
    expanded: true,
    removing: false,
    onCancel: () => fixtures.record('Cancel operation'),
    onRemove: () => fixtures.record('Remove operation history'),
  ),
);

@UseCase(name: 'Finished', type: OperationCard, path: '[Organisms]/jobs')
Widget operationFinished(BuildContext context) => CatalogCase(
  key: const ValueKey('OperationCard/Finished'),
  id: 'OperationCard/Finished',
  variant: 'Finished',
  builder: (context, fixtures, controller, update) => OperationCard(
    operation: demoOperation('Finished'),
    expanded: true,
    removing: false,
    onCancel: () => fixtures.record('Cancel operation'),
    onRemove: () => fixtures.record('Remove operation history'),
  ),
);

@UseCase(name: 'Partial failure', type: OperationCard, path: '[Organisms]/jobs')
Widget operationPartialfailure(BuildContext context) => CatalogCase(
  key: const ValueKey('OperationCard/Partial failure'),
  id: 'OperationCard/Partial failure',
  variant: 'Partial failure',
  builder: (context, fixtures, controller, update) => OperationCard(
    operation: demoOperation('Partial failure'),
    expanded: true,
    removing: false,
    onCancel: () => fixtures.record('Cancel operation'),
    onRemove: () => fixtures.record('Remove operation history'),
  ),
);

@UseCase(name: 'Unknown', type: OperationCard, path: '[Organisms]/jobs')
Widget operationUnknown(BuildContext context) => CatalogCase(
  key: const ValueKey('OperationCard/Unknown'),
  id: 'OperationCard/Unknown',
  variant: 'Unknown',
  builder: (context, fixtures, controller, update) => OperationCard(
    operation: demoOperation('Unknown'),
    expanded: true,
    removing: false,
    onCancel: () => fixtures.record('Cancel operation'),
    onRemove: () => fixtures.record('Remove operation history'),
  ),
);

@UseCase(name: 'Cancelled', type: OperationCard, path: '[Organisms]/jobs')
Widget operationCancelled(BuildContext context) => CatalogCase(
  key: const ValueKey('OperationCard/Cancelled'),
  id: 'OperationCard/Cancelled',
  variant: 'Cancelled',
  builder: (context, fixtures, controller, update) => OperationCard(
    operation: demoOperation('Cancelled'),
    expanded: true,
    removing: false,
    onCancel: () => fixtures.record('Cancel operation'),
    onRemove: () => fixtures.record('Remove operation history'),
  ),
);

@UseCase(name: 'Resize', type: OperationCard, path: '[Organisms]/jobs')
Widget operationResize(BuildContext context) => CatalogCase(
  key: const ValueKey('OperationCard/Resize'),
  id: 'OperationCard/Resize',
  variant: 'Resize',
  builder: (context, fixtures, controller, update) => OperationCard(
    operation: demoOperation('Resize'),
    expanded: true,
    removing: false,
    onCancel: () => fixtures.record('Cancel operation'),
    onRemove: () => fixtures.record('Remove operation history'),
  ),
);

@UseCase(name: 'Removing', type: OperationCard, path: '[Organisms]/jobs')
Widget operationRemoving(BuildContext context) => CatalogCase(
  key: const ValueKey('OperationCard/Removing'),
  id: 'OperationCard/Removing',
  variant: 'Removing',
  builder: (context, fixtures, controller, update) => OperationCard(
    operation: demoOperation('Finished'),
    expanded: true,
    removing: true,
    onCancel: () => fixtures.record('Cancel operation'),
    onRemove: () => fixtures.record('Remove operation history'),
  ),
);

@UseCase(name: 'Collapsed', type: OperationCard, path: '[Organisms]/jobs')
Widget operationCollapsed(BuildContext context) => CatalogCase(
  key: const ValueKey('OperationCard/Collapsed'),
  id: 'OperationCard/Collapsed',
  variant: 'Collapsed',
  builder: (context, fixtures, controller, update) => OperationCard(
    operation: demoOperation('Collapsed'),
    expanded: false,
    removing: false,
    onCancel: () => fixtures.record('Cancel operation'),
    onRemove: () => fixtures.record('Remove operation history'),
  ),
);
