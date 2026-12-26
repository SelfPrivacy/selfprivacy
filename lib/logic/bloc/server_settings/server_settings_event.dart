part of 'server_settings_bloc.dart';

sealed class const ServerSettingsEvent();

class const _SettingsObserved() extends ServerSettingsEvent;

class const SshSettingChanged({required this.enabled})
    extends ServerSettingsEvent {
  final bool enabled;
}

class const AutoUpgradeChanged({required this.enabled})
    extends ServerSettingsEvent {
  final bool enabled;
}

class const RebootAfterUpgradeChanged({required this.enabled})
    extends ServerSettingsEvent {
  final bool enabled;
}

class const TimezoneSelected(this.timezone) extends ServerSettingsEvent {
  final String timezone;
}

class const UpdateChannelSelected(this.channel) extends ServerSettingsEvent {
  final UpdateChannel channel;
}

class const CredentialPolicySelected(this.policy) extends ServerSettingsEvent {
  final CredentialPolicy policy;
}

class const TelemetrySettingsSelected(this.settings)
    extends ServerSettingsEvent {
  final TelemetryUpdate settings;
}
