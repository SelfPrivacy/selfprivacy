import 'package:selfprivacy/logic/models/hive/server_domain.dart';

import '../../../helpers/dns/dns_adapter_contract.dart';

void main() => registerDnsAdapterTests(DnsProviderType.digitalOcean);
