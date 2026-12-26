import 'dart:async';

import 'package:duration/duration.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/get_it/resources_model.dart';
import 'package:selfprivacy/logic/models/token_renewal_schedule.dart';
import 'package:selfprivacy/utils/extensions/duration.dart';

class TokenRenewalSubtitle extends StatefulWidget {
  const TokenRenewalSubtitle({
    required this.resourcesModel,
    this.now = DateTime.now,
    super.key,
  });

  final ResourcesModel resourcesModel;

  final DateTime Function() now;

  @override
  State<TokenRenewalSubtitle> createState() => _TokenRenewalSubtitleState();
}

class _TokenRenewalSubtitleState extends State<TokenRenewalSubtitle> {
  Timer? _timer;
  StreamSubscription<ResourcesModelEvent>? _resourcesSubscription;

  @override
  void initState() {
    super.initState();
    _resourcesSubscription = widget.resourcesModel.statusStream.listen((_) {
      if (mounted) {
        setState(() {});
      }
    });
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_resourcesSubscription?.cancel());
    super.dispose();
  }

  TokenRenewalSchedule get _schedule {
    final servers = widget.resourcesModel.servers;
    final details = servers.isEmpty ? null : servers.first.hostingDetails;
    return TokenRenewalSchedule.fromToken(
      token: details?.apiToken,
      rotatedAt: details?.apiTokenRotatedAt,
    );
  }

  @override
  Widget build(final BuildContext context) => Text(switch (_schedule.state) {
    TokenRenewalState.noToken => context.tr(
      'developer_settings.token_renewal_no_token',
    ),
    TokenRenewalState.dueNow => context.tr(
      'developer_settings.token_renewal_due_now',
    ),
    TokenRenewalState.scheduled => _scheduledRenewal(
      context,
      _schedule.renewalAt!,
    ),
  });

  String _scheduledRenewal(
    final BuildContext context,
    final DateTime renewalAt,
  ) {
    final now = widget.now();
    if (renewalAt.isAfter(now)) {
      return context.tr(
        'developer_settings.token_renewal_next',
        args: [_relativeDuration(renewalAt.difference(now))],
      );
    }
    return context.tr(
      'developer_settings.token_renewal_overdue',
      args: [_relativeDuration(now.difference(renewalAt))],
    );
  }

  String _relativeDuration(final Duration duration) {
    final displayDuration = duration.inMinutes == 0
        ? const Duration(minutes: 1)
        : duration;
    return displayDuration.toPrettyString(
      context.locale,
      tersity: DurationTersity.minute,
      upperTersity: DurationTersity.day,
      maxUnits: 1,
    );
  }
}
