import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/dns_providers/desired_dns_record.dart';
import 'package:selfprivacy/logic/cubit/dns_records/dns_records_cubit.dart';
import 'package:selfprivacy/logic/cubit/dns_records/dns_records_repository.dart';
import 'package:selfprivacy/logic/models/json/dns_records.dart';
import 'package:selfprivacy/logic/providers/dns_providers/dns_provider.dart';
import 'package:selfprivacy/ui/molecules/list_items/dns_record_item.dart';
import 'package:selfprivacy/ui/pages/dns_details/dns_details.dart';

import '../../../tool/widgetbook/fixtures/catalog_fixtures.dart';
import '../../helpers/fixtures/dns_record_fixtures.dart';
import '../../helpers/fixtures/dns_txt_values.dart';
import '../../helpers/fixtures/server_fixtures.dart';
import '../../helpers/widget_harness.dart';

class _Api extends Mock implements ServerApi {}

class _Provider extends Mock implements DnsProvider {}

void main() {
  setUpAll(setUpWidgetTestHarness);

  testWidgets('pull and refresh button reload DNS on a short page', (
    final tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixtures = CatalogFixtures('Empty', (_) {});
    addTearDown(fixtures.dispose);
    var satisfied = true;
    final cubit = DnsRecordsCubit(
      access: Stream.value(true),
      read: () async => GenericResult<List<DesiredDnsRecord>>(
        success: true,
        data: [aDesiredDnsRecord(isSatisfied: satisfied)],
      ),
      repair: () async => throw StateError('Refresh must only read records'),
    );
    addTearDown(cubit.close);
    await pumpForTest(
      tester,
      fixtures.wrap(
        BlocProvider.value(value: cubit, child: const DnsDetailsPage()),
      ),
    );
    expect(find.text('Records are OK'), findsOneWidget);

    satisfied = false;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('Problems found'), findsOneWidget);

    satisfied = true;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('Records are OK'), findsOneWidget);
  });

  testWidgets('Domains reports missing DKIM and clears after repair', (
    final tester,
  ) async {
    final fixtures = CatalogFixtures('Empty', (_) {});
    addTearDown(fixtures.dispose);
    final domain = aServerDomain();
    final service = aDnsRecord();
    const dkim = DnsRecord(
      name: 'selector._domainkey',
      displayName: 'DKIM key',
      type: 'TXT',
      content: dnsTestDkim,
    );
    final api = _Api();
    final provider = _Provider();
    var zone = [service];
    when(api.getDnsRecords).thenAnswer((_) async => [service, dkim]);
    when(() => provider.isAuthorized).thenReturn(true);
    when(
      () => provider.getDnsRecords(domain: domain),
    ).thenAnswer((_) async => GenericResult(success: true, data: zone));
    when(
      () => provider.removeDomainRecords(
        records: any(named: 'records'),
        domain: domain,
      ),
    ).thenAnswer((_) async {
      zone = [];
      return GenericResult(success: true, data: null);
    });
    when(
      () => provider.createDomainRecords(
        records: any(named: 'records'),
        domain: domain,
      ),
    ).thenAnswer((final call) async {
      zone = call.namedArguments[#records]! as List<DnsRecord>;
      return GenericResult(success: true, data: null);
    });
    final repository = DnsRecordsRepository(
      api: api,
      domain: domain,
      provider: provider,
      canContinue: () => true,
    );
    final cubit = DnsRecordsCubit(
      access: Stream.value(true),
      read: repository.read,
      repair: repository.repair,
    );
    addTearDown(cubit.close);
    await pumpForTest(
      tester,
      fixtures.wrap(
        BlocProvider.value(value: cubit, child: const DnsDetailsPage()),
      ),
    );

    final dkimRow = find.ancestor(
      of: find.text('DKIM key'),
      matching: find.byType(DnsRecordItem),
    );
    expect(find.text('Problems found'), findsOneWidget);
    expect(
      find.descendant(of: dkimRow, matching: find.byIcon(Icons.error_outline)),
      findsOneWidget,
    );

    await tester.tap(find.text('Problems found'));
    await tester.pumpAndSettle();
    expect(zone.where((final record) => record.name == dkim.name), [dkim]);
    expect(find.text('Records are OK'), findsOneWidget);
    expect(
      find.descendant(
        of: dkimRow,
        matching: find.byIcon(Icons.check_circle_outline),
      ),
      findsOneWidget,
    );
  });
}
