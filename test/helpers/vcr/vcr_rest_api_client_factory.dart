import 'package:dio/dio.dart';
import 'package:selfprivacy/logic/api_maps/rest_maps/rest_api_map.dart';
import 'package:sp_vcr/sp_vcr.dart';

import '../../cassettes/provider_censors.dart';

RestApiClientFactory vcrRestApiClientFactory({
  required Cassette cassette,
  required Mode mode,
  required CensorPolicy censorPolicy,
  RestApiClientFactory? liveClientFactory,
  ReplayStrategy replayStrategy = ReplayStrategy.latest,
  MatchRules? matchRules,
}) {
  final vcr = VCR(
    advancedOptions: AdvancedOptions(
      censors: providerCensors(censorPolicy),
      replayStrategy: replayStrategy,
      matchRules: matchRules,
    ),
  )..insert(cassette);

  switch (mode) {
    case Mode.auto:
      vcr.recordIfNeeded();
    case Mode.record:
      vcr.record();
    case Mode.replay:
      vcr.replay();
    case Mode.bypass:
      vcr.pause();
  }

  final RestApiClientFactory createLiveClient = liveClientFactory ?? Dio.new;
  return (options) {
    final dio = createLiveClient(options);
    vcr.attach(dio);
    return dio;
  };
}
