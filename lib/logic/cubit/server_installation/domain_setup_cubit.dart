import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:selfprivacy/logic/api_maps/generic_result.dart';
import 'package:selfprivacy/logic/cubit/server_installation/server_installation_cubit.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/providers/providers_controller.dart';

class DomainSetupCubit(this.serverInstallationCubit)
    extends Cubit<DomainSetupState> {
  this : super(Initial());

  final ServerInstallationCubit serverInstallationCubit;

  Future<void> load() async {
    emit(Loading(LoadingTypes.loadingDomain));
    final GenericResult<List<ServerDomain>> result = await ProvidersController
        .currentDnsProvider!
        .domainList();
    if (!result.success || result.data.isEmpty) {
      emit(Empty());
    } else if (result.data.length == 1) {
      emit(Loaded(result.data.first.domainName));
    } else {
      emit(MoreThenOne(result.data.map<String>((d) => d.domainName).toList()));
    }
  }

  Future<void> saveDomain(String domainName) async {
    emit(Loading(LoadingTypes.saving));

    final dnsProvider = ProvidersController.currentDnsProvider!;

    final accessResult = await dnsProvider.validateDomainAccess(domainName);
    if (!accessResult.success) {
      emit(DomainAccessDenied(domainName));
      return;
    }

    final ServerDomain domain = ServerDomain(
      domainName: domainName,
      provider: dnsProvider.type,
    );

    await serverInstallationCubit.setDomain(domain);
    emit(DomainSet());
  }
}

abstract class DomainSetupState();

class Initial() extends DomainSetupState;

class Empty() extends DomainSetupState;

class MoreThenOne(this.domains) extends DomainSetupState {
  final List<String> domains;
}

class Loading(this.type) extends DomainSetupState {
  final LoadingTypes type;
}

enum LoadingTypes() {
  loadingDomain,
  saving,
}

class Loaded(this.domain) extends DomainSetupState {
  final String domain;
}

class DomainSet() extends DomainSetupState;

class DomainAccessDenied(this.domainName) extends DomainSetupState {
  final String domainName;
}
