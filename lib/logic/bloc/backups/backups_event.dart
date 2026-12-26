part of 'backups_bloc.dart';

sealed class const BackupsEvent() extends Equatable;

class const _BackupsObserved(this.observation) extends BackupsEvent {
  final BackupsSnapshot? observation;
  @override
  List<Object?> get props => [observation];
}

class const InitializeBackupsRepository([this.credential])
    extends BackupsEvent {
  final BackupsCredential? credential;

  @override
  List<Object?> get props => [];
}

class const ForceSnapshotListUpdate() extends BackupsEvent {
  @override
  List<Object?> get props => [];
}

class const CreateBackups(this.services) extends BackupsEvent {
  final List<Service> services;

  @override
  List<Object?> get props => [services];
}

class const RestoreBackup(this.backupId, this.restoreStrategy)
    extends BackupsEvent {
  final String backupId;
  final BackupRestoreStrategy restoreStrategy;

  @override
  List<Object?> get props => [backupId, restoreStrategy];
}

class const SetAutobackupPeriod(this.period) extends BackupsEvent {
  final Duration? period;

  @override
  List<Object?> get props => [period];
}

class const SetAutobackupQuotas(this.quotas) extends BackupsEvent {
  final AutobackupQuotas quotas;

  @override
  List<Object?> get props => [quotas];
}

class const ForgetSnapshot(this.backupId) extends BackupsEvent {
  final String backupId;

  @override
  List<Object?> get props => [backupId];
}

class const RemoveBackupsRepository() extends BackupsEvent {
  @override
  List<Object?> get props => [];
}
