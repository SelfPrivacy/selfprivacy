import 'package:selfprivacy/logic/api_maps/generic_result.dart';

class const ProviderCredentialDetails({
  required this.resources,
  this.accounts,
}) {
  final Future<GenericResult<List<String>>> resources;
  final Future<GenericResult<List<String>>>? accounts;
}
