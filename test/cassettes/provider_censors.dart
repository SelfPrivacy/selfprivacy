import 'package:sp_vcr/sp_vcr.dart';

Censors providerCensors(CensorPolicy policy) => Censors.defaultCredentialCensors
  ..censorHeaderElementsByKeys(<String>['Set-Cookie'])
  ..withPolicy(policy);
