import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:selfprivacy/logic/bloc/outdated_server_checker/outdated_server_checker_bloc.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';

void main() {
  final minimumVersion =
      (VersionConstraint.parse(requiredServerVersion) as VersionRange).min!;
  late StreamController<CachedValue<Version>?> source;
  late OutdatedServerCheckerBloc bloc;

  setUp(() {
    source = StreamController.broadcast(sync: true);
    bloc = OutdatedServerCheckerBloc(versions: source.stream);
  });
  tearDown(() async {
    await bloc.close();
    await source.close();
  });

  test('checks the observed version against the required version', () async {
    final earlierVersion = minimumVersion.firstPreRelease;
    source.add(CachedValue(data: earlierVersion));
    await pumpEventQueue();
    expect(bloc.state, OutdatedServerCheckerOutdated(earlierVersion));
    source.add(CachedValue(data: minimumVersion));
    await pumpEventQueue();
    expect(bloc.state, OutdatedServerCheckerUpToDate(minimumVersion));
  });

  test(
    'a retained version survives refresh failure, but not removal',
    () async {
      source.add(
        CachedValue(data: minimumVersion, lastError: StateError('offline')),
      );
      await pumpEventQueue();
      expect(bloc.state, OutdatedServerCheckerUpToDate(minimumVersion));
      source.add(null);
      await pumpEventQueue();
      expect(bloc.state, isA<OutdatedServerCheckerInitial>());
    },
  );
}
