import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:selfprivacy/logic/bloc/backups/backups_bloc.dart';
import 'package:selfprivacy/logic/bloc/server_jobs/server_jobs_bloc.dart';
import 'package:selfprivacy/logic/bloc/services/services_bloc.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/logic/cubit/app_readiness/app_readiness_cubit.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/provider_credential_reference.dart';
import 'package:selfprivacy/ui/pages/backups/backup_details.dart';
import 'package:selfprivacy/ui/router/router.dart';

import '../../helpers/fixtures/backup_fixtures.dart';
import '../../helpers/fixtures/credential_fixtures.dart';
import '../../helpers/fixtures/server_fixtures.dart';
import '../../helpers/preview_router.dart';
import '../../helpers/widget_harness.dart';

class _Backups extends Mock implements BackupsBloc {}

class _ServerJobs extends Mock implements ServerJobsBloc {}

class _Services extends Mock implements ServicesBloc {}

class _Tokens extends Mock implements TokensBloc {}

class _Readiness extends Mock implements AppReadinessCubit {}

void main() {
  late _Backups backups;
  late _Readiness readiness;
  late PreviewRouter router;
  final firstCredential = aBackupsCredential(
    uuid: 'first-credential',
    keyId: '0001first1234',
    applicationKey: 'first-application-key',
  );
  final secondCredential = aBackupsCredential(
    uuid: 'second-credential',
    keyId: '0002second5678',
    applicationKey: 'second-application-key',
  );

  setUpAll(() async {
    await setUpWidgetTestHarness();
    registerFallbackValue(InitializeBackupsRepository(aBackupsCredential()));
    registerFallbackValue(
      AddProviderTokenRoute(kind: ProviderCredentialKind.backups),
    );
  });

  Future<void> pumpBackupDetails(
    final WidgetTester tester,
    final List<BackupsCredential> credentials, {
    final BackupsState state = const BackupsUninitialized(),
  }) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    backups = _Backups();
    readiness = _Readiness();
    router = PreviewRouter();
    final serverJobs = _ServerJobs();
    final services = _Services();
    final tokens = _Tokens();
    when(() => backups.state).thenReturn(state);
    when(() => backups.isClosed).thenReturn(false);
    when(() => backups.stream).thenAnswer((_) => const Stream.empty());
    when(() => serverJobs.state).thenReturn(ServerJobsListEmptyState());
    when(() => serverJobs.stream).thenAnswer((_) => const Stream.empty());
    when(() => services.state).thenReturn(ServicesInitial());
    when(() => services.stream).thenAnswer((_) => const Stream.empty());
    when(() => tokens.state).thenReturn(
      TokensChecked(
        serverProviderCredentials: const [],
        dnsProviderCredentials: const [],
        backupsCredentials: [
          for (final credential in credentials)
            TokenStatusWrapper(data: credential, status: TokenStatus.valid),
        ],
      ),
    );
    when(() => tokens.stream).thenAnswer((_) => const Stream.empty());
    when(() => readiness.state).thenReturn(ServerConfigured(aServer()));
    when(() => readiness.stream).thenAnswer((_) => const Stream.empty());
    when(() => router.push<void>(any())).thenAnswer((_) async {});
    await pumpForTest(
      tester,
      MultiBlocProvider(
        providers: [
          BlocProvider<BackupsBloc>.value(value: backups),
          BlocProvider<ServerJobsBloc>.value(value: serverJobs),
          BlocProvider<ServicesBloc>.value(value: services),
          BlocProvider<TokensBloc>.value(value: tokens),
          BlocProvider<AppReadinessCubit>.value(value: readiness),
        ],
        child: router.wrap(const BackupDetailsPage()),
      ),
    );
  }

  testWidgets('opens the backup provider picker without a saved key', (
    final tester,
  ) async {
    await pumpBackupDetails(tester, []);

    await tester.tap(find.text('Add backups provider token'));
    await tester.pumpAndSettle();

    final route =
        verify(() => router.push<void>(captureAny())).captured.single
            as AddProviderTokenRoute;
    expect(route.args!.kind, ProviderCredentialKind.backups);
    verifyNever(() => backups.add(any()));
  });

  testWidgets('uses the only saved backup key directly', (final tester) async {
    await pumpBackupDetails(tester, [firstCredential]);
    await tester.tap(find.text('Set up backup storage'));
    await tester.pumpAndSettle();

    final event =
        verify(() => backups.add(captureAny())).captured.single
            as InitializeBackupsRepository;
    expect(event.credential, same(firstCredential));
  });

  testWidgets('retries setup with the saved bucket without an account key', (
    final tester,
  ) async {
    await pumpBackupDetails(
      tester,
      [],
      state: BackupsUninitialized(backblazeBucket: aBackblazeBucket()),
    );

    await tester.tap(find.text('Retry backup setup'));
    await tester.pumpAndSettle();

    final event =
        verify(() => backups.add(captureAny())).captured.single
            as InitializeBackupsRepository;
    expect(event.credential, isNull);
    verifyNever(() => router.push<void>(any()));
  });

  testWidgets('uses the backup key selected in the dialog', (
    final tester,
  ) async {
    await pumpBackupDetails(tester, [firstCredential, secondCredential]);
    await tester.tap(find.text('Set up backup storage'));
    await tester.pumpAndSettle();

    expect(find.text('0001…1234'), findsOneWidget);
    expect(find.text('0002…5678'), findsOneWidget);
    expect(find.text(secondCredential.keyId), findsNothing);
    expect(find.text(secondCredential.applicationKey), findsNothing);
    verifyNever(() => backups.add(any()));

    await tester.tap(find.text('0002…5678'));
    await tester.pumpAndSettle();

    final event =
        verify(() => backups.add(captureAny())).captured.single
            as InitializeBackupsRepository;
    expect(event.credential, same(secondCredential));
  });

  testWidgets('cancelling the key dialog leaves setup available', (
    final tester,
  ) async {
    await pumpBackupDetails(tester, [firstCredential, secondCredential]);
    await tester.tap(find.text('Set up backup storage'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('0001…1234'), findsNothing);
    expect(find.text('Set up backup storage'), findsOneWidget);
    verifyNever(() => backups.add(any()));
  });

  testWidgets('ignores a key selected after the active server changes', (
    final tester,
  ) async {
    await pumpBackupDetails(tester, [firstCredential, secondCredential]);
    await tester.tap(find.text('Set up backup storage'));
    await tester.pumpAndSettle();
    when(
      () => readiness.state,
    ).thenReturn(ServerConfigured(aServer(uuid: 'another-server')));

    await tester.tap(find.text('0002…5678'));
    await tester.pumpAndSettle();

    verifyNever(() => backups.add(any()));
  });
}
