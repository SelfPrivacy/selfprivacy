part of 'server_jobs_bloc.dart';

sealed class ServerJobsState({
  List<ServerJob> serverJobList = const [],
  this.isComplete = false,
  this.hasError = false,
}) extends Equatable {
  this
    : serverJobList = List.unmodifiable(
        <ServerJob>[...serverJobList]
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
      );

  final List<ServerJob> serverJobList;
  final bool isComplete;
  final bool hasError;

  List<ServerJob> get backupJobList => serverJobList
      .where(
        // The backup jobs has the format of 'service.<service_id>.backup'
        (job) =>
            job.typeId.contains('backup') || job.typeId.contains('restore'),
      )
      .toList();

  List<String> get busyServices => backupJobList
      .where(
        (ServerJob job) =>
            job.status == JobStatusEnum.running ||
            job.status == JobStatusEnum.created,
      )
      .map((ServerJob job) => job.typeId.split('.')[1])
      .toList();

  bool get hasRemovableJobs => serverJobList.any(
    (job) =>
        job.status == JobStatusEnum.finished ||
        job.status == JobStatusEnum.error,
  );

  bool get hasJobsBlockingRebuild => serverJobList.any(
    (job) =>
        (job.status == JobStatusEnum.running ||
            job.status == JobStatusEnum.created) &&
        (job.typeId.contains('system.nixos.rebuild') ||
            job.typeId.contains('system.nixos.upgrade') ||
            job.typeId.contains('move')),
  );

  @override
  List<Object?> get props => [serverJobList, isComplete, hasError];
}

class ServerJobsInitialState() extends ServerJobsState;

class ServerJobsListEmptyState() extends ServerJobsState {
  this : super(isComplete: true);
}

class ServerJobsListWithJobsState({
  required super.serverJobList,
  super.isComplete = true,
  super.hasError,
}) extends ServerJobsState;

class ServerJobsUnsupportedState() extends ServerJobsState;

class ServerJobsErrorState() extends ServerJobsState {
  this : super(hasError: true);
}
