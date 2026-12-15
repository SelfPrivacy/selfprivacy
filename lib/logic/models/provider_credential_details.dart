import 'package:selfprivacy/logic/api_maps/generic_result.dart';

class ProviderCredentialDetails {
  const ProviderCredentialDetails({required this.resources, this.accounts});

  final Future<GenericResult<List<String>>> resources;
  final Future<GenericResult<List<String>>>? accounts;
}
