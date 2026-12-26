import 'package:hive_ce/hive.dart';

part 'provider_credentials.g.dart';

sealed class const ProviderCredentials();

@HiveType(typeId: 11)
final class const BearerTokenCredential({required this.token})
    extends ProviderCredentials {
  @HiveField(0)
  final String token;
}
