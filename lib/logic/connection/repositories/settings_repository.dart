import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_api.dart';
import 'package:selfprivacy/logic/api_maps/graphql_maps/server_api/server_mutation_result.dart';
import 'package:selfprivacy/logic/connection/cache/cached_value.dart';
import 'package:selfprivacy/logic/connection/cache/domain_reader.dart';
import 'package:selfprivacy/logic/connection/cache/domain_store.dart';
import 'package:selfprivacy/logic/connection/sync/server_command_coordinator.dart';
import 'package:selfprivacy/logic/models/auto_upgrade_settings.dart';
import 'package:selfprivacy/logic/models/job_draft.dart';
import 'package:selfprivacy/logic/models/ssh_settings.dart';
import 'package:selfprivacy/logic/models/system_settings.dart';
import 'package:selfprivacy/logic/operations/change_draft.dart';

class SettingsRepository {
  SettingsRepository({
    required this.commands,
    required this.reader,
    required ChangeDraft draft,
  }) : _draft = draft {
    if (!commands.owns(store)) {
      throw ArgumentError('Settings store belongs to another connection.');
    }
  }

  final ServerCommandCoordinator commands;
  final DomainReader<SystemSettings> reader;
  final ChangeDraft _draft;
  DomainStore<SystemSettings> get store => reader.store;

  CachedValue<SystemSettings> get value => reader.value;
  Stream<CachedValue<SystemSettings>> get changes => reader.changes;
  Future<RefreshResult> refresh({bool force = false}) =>
      reader.refresh(force: force);

  bool stageChange(ServerSettingsJob change) => _matchesCurrent(change)
      ? _draft.removeWhere(change.replaces)
      : _draft.add(change);

  void reconcileDraft() {
    final snapshot = value;
    if (snapshot.support != DomainSupport.supported ||
        snapshot.freshness != Freshness.fresh ||
        snapshot.lastError != null ||
        snapshot.needsReconciliation) {
      return;
    }
    _draft.removeWhere(
      (change) => change is ServerSettingsJob && _matchesCurrent(change),
    );
  }

  bool _matchesCurrent(ServerSettingsJob change) => switch (change) {
    ChangeAutoUpgradeSettingsJob(:final enable, :final allowReboot) =>
      value.data?.autoUpgradeSettings.enable == enable &&
          value.data?.autoUpgradeSettings.allowReboot == allowReboot,
    ChangeServerTimezoneJob(:final timezone) =>
      value.data?.timezone == timezone,
    ChangeSshSettingsJob(:final enable) =>
      value.data?.sshSettings.enable == enable,
  };

  Future<ServerMutationResult<AutoUpgradeSettings>> setAutoUpgradeSettings({
    required bool enable,
    required bool allowReboot,
  }) => _patch(
    (api) => api.setAutoUpgradeSettings(
      AutoUpgradeSettings(enable: enable, allowReboot: allowReboot),
    ),
    (current, returned) => current.copyWith(autoUpgradeSettings: returned),
  );

  Future<ServerMutationResult<String>> setServerTimezone(String timezone) =>
      _patch(
        (api) => api.setTimezone(timezone),
        (current, returned) => current.copyWith(timezone: returned),
      );

  Future<ServerMutationResult<SshSettings>> setSshSettings({
    required bool enable,
  }) => _patch(
    (api) => api.setSshSettings(SshSettings(enable: enable)),
    (current, returned) => current.copyWith(sshSettings: returned),
  );

  Future<ServerMutationResult<T>> _patch<T>(
    Future<ServerMutationResult<T>> Function(ServerApi) send,
    SystemSettings Function(SystemSettings, T) reduce,
  ) => commands.mutate(
    domains: [store],
    send: send,
    applyConfirmed: (result) {
      final returned = result.payload.value;
      if (returned == null) {
        return [];
      }
      final applied = store.patch((current) => reduce(current, returned));
      return applied ? [store] : [];
    },
  );
}
