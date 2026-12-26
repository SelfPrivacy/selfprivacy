part of 'outdated_server_checker_bloc.dart';

sealed class const OutdatedServerCheckerState() extends Equatable {
  VersionConstraint get requiredVersion =>
      VersionConstraint.parse(requiredServerVersion);
}

final class OutdatedServerCheckerInitial() extends OutdatedServerCheckerState {
  @override
  List<Object> get props => [];
}

final class const OutdatedServerCheckerOutdated(this.currentVersion)
    extends OutdatedServerCheckerState {
  final Version currentVersion;

  @override
  List<Object> get props => [currentVersion];
}

final class const OutdatedServerCheckerUpToDate(this.currentVersion)
    extends OutdatedServerCheckerState {
  final Version currentVersion;

  @override
  List<Object> get props => [currentVersion];
}
