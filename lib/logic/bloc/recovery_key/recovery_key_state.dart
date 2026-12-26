part of 'recovery_key_bloc.dart';

sealed class const RecoveryKeyState({RecoveryKeyStatus? keyStatus})
    extends Equatable {
  this
    : _status =
          keyStatus ?? const RecoveryKeyStatus(exists: false, valid: false);

  final RecoveryKeyStatus _status;

  bool get exists => _status.exists;
  bool get isValid => _status.valid;
  DateTime? get generatedAt => _status.date;
  DateTime? get expiresAt => _status.expiration;
  int? get usesLeft => _status.usesLeft;
  bool get isInvalidBecauseExpired =>
      _status.expiration?.isBefore(DateTime.now()) ?? false;
  bool get isInvalidBecauseUsed => _status.usesLeft == 0;

  @override
  List<Object> get props => [_status];
}

class const RecoveryKeyInitial() extends RecoveryKeyState;

class const RecoveryKeyRefreshing({super.keyStatus}) extends RecoveryKeyState;

class const RecoveryKeyLoaded({required super.keyStatus})
    extends RecoveryKeyState;

class const RecoveryKeyError({super.keyStatus}) extends RecoveryKeyState;
