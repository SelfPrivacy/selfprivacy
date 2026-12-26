import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/schema/server_api.graphql.dart';
import 'package:selfprivacy/logic/models/json/server_job.dart';
import 'package:selfprivacy/logic/operations/operation.dart';
import 'package:selfprivacy/ui/organisms/jobs/operation_card.dart';

import '../../helpers/widget_harness.dart';

void main() {
  setUpAll(setUpWidgetTestHarness);
  testWidgets('a running upgrade with zero progress keeps animating', (
    final tester,
  ) async {
    final job = ServerJob.fromGraphQL(
      Fragment$basicApiJobsFields.fromJson({
        'createdAt': '2026-12-03T06:08:44.976745',
        'description': 'Upgrading the system to the latest version.',
        'name': 'Upgrade system',
        'progress': 0,
        'status': 'RUNNING',
        'statusText': 'Starting the system rebuild...',
        'uid': 'upgrade-job',
        'typeId': 'system.nixos.upgrade',
        'updatedAt': '2026-12-03T06:08:45.053769',
        '__typename': 'ApiJob',
      }),
    );
    await tester.runAsync(() async {
      await tester.pumpWidget(
        wrapForTest(
          child: OperationCard(
            operation: OperationSnapshot(
              id: 1,
              serverId: 'server',
              kind: OperationKind.upgradeServer,
              events: [OperationEvent(job.createdAt, OperationStatus.accepted)],
              jobIds: [job.uid],
            ),
            expanded: true,
            jobs: [job],
          ),
        ),
      );
    });
    await waitForContent(
      tester,
      () => find.text('Upgrade system').evaluate().isNotEmpty,
      'The upgrade job must be visible in the expanded operation',
    );

    final indicator = find.byType(LinearProgressIndicator);
    expect(indicator, findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(indicator).value, isNull);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('resize completion discloses that the final size is unverified', (
    final tester,
  ) async {
    final operation = OperationSnapshot(
      id: 1,
      serverId: 'server',
      kind: OperationKind.resizeVolume,
      events: [OperationEvent(DateTime.utc(2026), OperationStatus.succeeded)],
    );
    var removed = false;
    await pumpForTest(
      tester,
      OperationCard(
        operation: operation,
        expanded: true,
        onRemove: () => removed = true,
      ),
    );
    expect(
      find.text('The final disk size has not been verified.'),
      findsOneWidget,
    );
    expect(
      tester.getCenter(find.byIcon(Icons.expand_more)).dx,
      tester.getCenter(find.byIcon(Icons.delete_outline)).dx,
      reason: 'Expansion and history actions share the trailing column',
    );
    await tester.tap(find.byTooltip('Remove from history'));
    expect(removed, isTrue);
  });

  testWidgets('only queued operations offer cancellation', (
    final tester,
  ) async {
    for (final status in [OperationStatus.queued, OperationStatus.running]) {
      await pumpForTest(
        tester,
        OperationCard(
          key: ValueKey(status),
          expanded: true,
          operation: OperationSnapshot(
            id: 1,
            serverId: 'server',
            kind: OperationKind.manageUsers,
            events: [OperationEvent(DateTime.utc(2026), status)],
          ),
          onCancel: () {},
          onRemove: () {},
        ),
      );
      expect(
        find.byTooltip('Cancel'),
        status == OperationStatus.queued ? findsOneWidget : findsNothing,
      );
      expect(find.byTooltip('Remove from history'), findsNothing);
      if (status == OperationStatus.running) {
        expect(find.byIcon(Icons.pending_outlined), findsOneWidget);
      }
    }
  });
}
