import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/utils/named_font_weight.dart';

class BrandTimer extends StatefulWidget {
  const BrandTimer({
    required this.startDateTime,
    required this.duration,
    this.now = DateTime.now,
    super.key,
  });

  final DateTime startDateTime;
  final Duration duration;

  final DateTime Function() now;

  @override
  State<BrandTimer> createState() => _BrandTimerState();
}

class _BrandTimerState extends State<BrandTimer> {
  late String _seconds;
  late Timer timer;

  @override
  void initState() {
    _timerStart();
    super.initState();
  }

  void _timerStart() {
    _seconds = _secondsRemaining;
    timer = Timer.periodic(const Duration(seconds: 1), (final Timer t) {
      final Duration timePassed = widget.now().difference(widget.startDateTime);
      if (timePassed > widget.duration) {
        t.cancel();
      } else {
        _getTime();
      }
    });
  }

  @override
  void didUpdateWidget(final BrandTimer oldWidget) {
    if (timer.isActive) {
      timer.cancel();
    }
    _timerStart();
    super.didUpdateWidget(oldWidget);
  }

  @override
  Widget build(final BuildContext context) => Text(
    context.tr('timer.sec', args: [_seconds]),
    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontWeight: NamedFontWeight.demiBold,
      color: Theme.of(context).colorScheme.onSurface,
    ),
  );

  void _getTime() {
    setState(() {
      _seconds = _secondsRemaining;
    });
  }

  String get _secondsRemaining {
    final elapsed = widget.now().difference(widget.startDateTime);
    return (widget.duration - elapsed).inSeconds.toString().padLeft(2, '0');
  }

  @override
  void dispose() {
    if (timer.isActive) {
      timer.cancel();
    }
    super.dispose();
  }
}
