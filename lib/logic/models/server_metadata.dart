import 'package:material_ui/material_ui.dart';

enum MetadataType({required this.icon}) {
  id(icon: Icons.numbers_outlined),
  status(icon: Icons.mode_standby_outlined),
  cpu(icon: Icons.memory_outlined),
  ram(icon: Icons.memory_outlined),
  cost(icon: Icons.payments_outlined),
  location(icon: Icons.location_on_outlined),

  other(icon: Icons.info_outlined);

  final IconData icon;
}

class ServerMetadataEntity({
  required this.trId,
  required this.value,
  this.type = .other,
}) {
  final MetadataType type;
  final String trId;
  final String value;
}
