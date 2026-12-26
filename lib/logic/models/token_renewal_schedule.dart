enum TokenRenewalState { noToken, dueNow, scheduled }

class TokenRenewalSchedule {
  const TokenRenewalSchedule._({required this.state, this.renewalAt});

  factory TokenRenewalSchedule.fromToken({
    required String? token,
    required DateTime? rotatedAt,
  }) {
    if (token == null || token.isEmpty) {
      return const TokenRenewalSchedule._(state: .noToken);
    }
    if (rotatedAt == null) {
      return const TokenRenewalSchedule._(state: .dueNow);
    }
    return TokenRenewalSchedule._(
      state: .scheduled,
      renewalAt: rotatedAt.add(interval),
    );
  }

  static const Duration interval = Duration(days: 30);

  final TokenRenewalState state;
  final DateTime? renewalAt;

  bool shouldRefreshAutomatically({
    required bool enabled,
    required DateTime now,
  }) =>
      enabled &&
      switch (state) {
        TokenRenewalState.noToken => false,
        TokenRenewalState.dueNow => true,
        TokenRenewalState.scheduled => !renewalAt!.isAfter(now),
      };
}
