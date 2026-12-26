// ignore_for_file: unnecessary_this

import 'dart:ui';

import 'package:duration/duration.dart';
import 'package:duration/locale.dart';

extension DurationFormatter on Duration {
  String toTimezoneOffsetFormat() {
    final designator = this >= Duration.zero ? '+' : '-';

    final Iterable<String> segments = [
      this.inHours.remainder(24).abs(),
      this.inMinutes.remainder(60).abs(),
    ].map((int seg) => seg.toString().padLeft(2, '0'));

    return '$designator${segments.first}:${segments.last}';
  }

  String toPrettyString(
    Locale locale, {
    DurationTersity tersity = DurationTersity.second,
    DurationTersity upperTersity = DurationTersity.week,
    int maxUnits = 0,
  }) => prettyDuration(
    this,
    locale: getDurationLocale(locale),
    tersity: tersity,
    upperTersity: upperTersity,
    maxUnits: maxUnits,
  );
}

DurationLocale getDurationLocale(Locale locale) =>
    DurationLocale.fromLanguageCode(locale.languageCode) ??
    const EnglishDurationLocale();
