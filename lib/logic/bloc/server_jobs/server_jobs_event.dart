part of 'server_jobs_bloc.dart';

sealed class const ServerJobsEvent() extends Equatable {
  @override
  List<Object?> get props => [];
}

class const _JobsObserved(this.observation) extends ServerJobsEvent {
  final JobsSnapshot? observation;

  @override
  List<Object?> get props => [observation];
}

class const RemoveServerJob(this.uid, {this.result}) extends ServerJobsEvent {
  final String uid;
  final Completer<bool>? result;

  @override
  List<Object?> get props => [uid, result];
}

class RemoveAllFinishedJobs() extends ServerJobsEvent;
