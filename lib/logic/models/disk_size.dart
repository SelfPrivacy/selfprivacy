import 'package:easy_localization/easy_localization.dart';

class DiskSize {
  const DiskSize({this.byte = 0});

  DiskSize.fromKibibyte(double kibibyte)
    : this(byte: (kibibyte * 1024).round());
  DiskSize.fromMebibyte(double mebibyte)
    : this(byte: (mebibyte * 1024 * 1024).round());
  DiskSize.fromGibibyte(double gibibyte)
    : this(byte: (gibibyte * 1024 * 1024 * 1024).round());

  final int byte;

  double get kibibyte => byte / 1024.0;
  double get mebibyte => byte / 1024.0 / 1024.0;
  double get gibibyte => byte / 1024.0 / 1024.0 / 1024.0;

  DiskSize operator +(DiskSize other) => DiskSize(byte: byte + other.byte);
  DiskSize operator -(DiskSize other) => DiskSize(byte: byte - other.byte);
  DiskSize operator *(double other) => DiskSize(byte: (byte * other).round());

  @override
  String toString() {
    if (byte < 1024) {
      return '${byte.toStringAsFixed(0)} ${tr('storage.bytes')}';
    } else if (byte < 1024 * 1024) {
      return 'storage.kb'.tr(args: [kibibyte.toStringAsFixed(1)]);
    } else if (byte < 1024 * 1024 * 1024) {
      return 'storage.mb'.tr(args: [mebibyte.toStringAsFixed(1)]);
    } else {
      return 'storage.gb'.tr(args: [gibibyte.toStringAsFixed(1)]);
    }
  }
}
