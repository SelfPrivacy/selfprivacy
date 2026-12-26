import 'package:easy_localization/easy_localization.dart';
import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/models/credential_policy.dart';
import 'package:selfprivacy/logic/models/hive/user.dart';
import 'package:selfprivacy/logic/models/service.dart';
import 'package:selfprivacy/logic/models/telemetry_settings.dart';
import 'package:selfprivacy/utils/password_generator.dart';

@immutable
abstract class JobDraft({
  required this.title,
  String? id,
  this.requiresRebuild = true,
  this.requiresDnsUpdate = false,
}) extends Equatable {
  this : id = id ?? StringGenerators.simpleId();

  final String title;
  final String id;
  final bool requiresRebuild;
  final bool requiresDnsUpdate;

  bool canAddTo(List<JobDraft> jobs) => true;

  @override
  List<Object> get props => [id, title];
}

class UpgradeServerJob({super.id}) extends JobDraft {
  this : super(title: 'jobs.start_server_upgrade'.tr());

  @override
  bool canAddTo(List<JobDraft> jobs) =>
      !jobs.any((job) => job is UpgradeServerJob);
}

class UpdateDnsRecordsJob() extends JobDraft {
  this : super(title: 'jobs.update_dns_records'.tr(), id: jobId);

  static String jobId = 'dns_update';

  @override
  bool canAddTo(List<JobDraft> jobs) =>
      !jobs.any((job) => job is UpdateDnsRecordsJob);
}

class CollectNixGarbageJob({super.id}) extends JobDraft {
  this : super(title: 'jobs.collect_nix_garbage'.tr());

  @override
  bool canAddTo(List<JobDraft> jobs) =>
      !jobs.any((job) => job is CollectNixGarbageJob);
}

class RebootServerJob({super.id}) extends JobDraft {
  this : super(title: 'jobs.reboot_server'.tr(), requiresRebuild: false);

  @override
  bool canAddTo(List<JobDraft> jobs) =>
      !jobs.any((job) => job is RebootServerJob);
}

class DeleteUserJob({required this.user, super.id}) extends JobDraft {
  this : super(title: '${"jobs.delete_user".tr()} ${user.login}');

  final User user;

  @override
  bool canAddTo(List<JobDraft> jobs) =>
      !jobs.any((job) => job is DeleteUserJob && job.user.login == user.login);

  @override
  List<Object> get props => [...super.props, user];
}

class ServiceToggleJob({
  required this.service,
  required this.needToTurnOn,
  super.id,
}) extends JobDraft {
  this
    : super(
        title:
            '${needToTurnOn ? "jobs.service_turn_on".tr() : "jobs.service_turn_off".tr()} ${service.displayName}',
        requiresDnsUpdate: true,
      );

  final bool needToTurnOn;
  final Service service;

  @override
  bool canAddTo(List<JobDraft> jobs) => !jobs.any(
    (job) => job is ServiceToggleJob && job.service.id == service.id,
  );

  @override
  List<Object> get props => [...super.props, service];
}

class CreateSSHKeyJob({required this.user, required this.publicKey, super.id})
    extends JobDraft {
  this : super(title: 'jobs.create_ssh_key'.tr(args: [user.login]));

  final User user;
  final String publicKey;

  @override
  List<Object> get props => [...super.props, user, publicKey];
}

class DeleteSSHKeyJob({required this.user, required this.publicKey, super.id})
    extends JobDraft {
  this : super(title: 'jobs.delete_ssh_key'.tr(args: [user.login]));

  final User user;
  final String publicKey;

  @override
  bool canAddTo(List<JobDraft> jobs) => !jobs.any(
    (job) =>
        job is DeleteSSHKeyJob &&
        job.publicKey == publicKey &&
        job.user.login == user.login,
  );

  @override
  List<Object> get props => [...super.props, user, publicKey];
}

abstract class ReplaceableJobDraft({
  required super.title,
  super.id,
  super.requiresRebuild,
  super.requiresDnsUpdate,
}) extends JobDraft {
  bool get shouldReplaceOnlyIfSameId => false;

  bool replaces(JobDraft existing) =>
      existing.runtimeType == runtimeType &&
      (!shouldReplaceOnlyIfSameId || existing.id == id);
}

sealed class ServerSettingsJob({required super.title, super.id})
    extends ReplaceableJobDraft;

class ChangeAutoUpgradeSettingsJob({
  required this.enable,
  required this.allowReboot,
  super.id,
}) extends ServerSettingsJob {
  this : super(title: 'jobs.change_auto_upgrade_settings'.tr());

  final bool enable;
  final bool allowReboot;

  @override
  List<Object> get props => [...super.props, enable, allowReboot];
}

class ChangeUpdateChannelJob({
  required this.channelId,
  required this.channelName,
  super.id,
}) extends ReplaceableJobDraft {
  this : super(title: '${"jobs.change_update_channel".tr()}: $channelName');

  final String channelId;
  final String channelName;

  @override
  List<Object> get props => [...super.props, channelId, channelName];
}

class ChangeCredentialPolicyJob({required this.policy, super.id})
    extends ReplaceableJobDraft {
  this
    : super(
        title: 'jobs.change_credential_policy'.tr(),
        requiresRebuild: false,
      );

  final CredentialPolicy policy;

  @override
  List<Object> get props => [...super.props, policy];
}

class ChangeTelemetrySettingsJob({required this.settings, super.id})
    extends ReplaceableJobDraft {
  this : super(title: 'jobs.change_telemetry_settings'.tr());

  final TelemetryUpdate settings;

  @override
  List<Object> get props => [...super.props, settings];
}

class ChangeServerTimezoneJob({required this.timezone, super.id})
    extends ServerSettingsJob {
  this : super(title: 'jobs.change_server_timezone'.tr());

  final String timezone;

  @override
  List<Object> get props => [...super.props, timezone];
}

class ChangeSshSettingsJob({required this.enable, super.id})
    extends ServerSettingsJob {
  this : super(title: 'jobs.change_ssh_settings'.tr());

  final bool enable;

  @override
  List<Object> get props => [...super.props, enable];
}

class ChangeServiceConfiguration({
  required this.serviceId,
  required this.serviceDisplayName,
  required Map<String, dynamic> settings,
}) extends ReplaceableJobDraft {
  this
    : settings = Map<String, dynamic>.unmodifiable(
        settings.map((key, value) => MapEntry(key, _copyConfiguration(value))),
      ),
      super(
        title: 'jobs.change_service_settings'.tr(args: [serviceDisplayName]),
        id: 'change_settings_$serviceId',
        requiresDnsUpdate: true,
        requiresRebuild: true,
      );

  final String serviceId;
  final String serviceDisplayName;
  final Map<String, dynamic> settings;

  static Object? _copyConfiguration(Object? value) => switch (value) {
    Map<String, dynamic>() => Map<String, dynamic>.unmodifiable(
      value.map((key, value) => MapEntry(key, _copyConfiguration(value))),
    ),
    List() => List<Object?>.unmodifiable(value.map(_copyConfiguration)),
    _ => value,
  };

  @override
  bool get shouldReplaceOnlyIfSameId => true;

  @override
  List<Object> get props => [...super.props, serviceId, settings];
}
