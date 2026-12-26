import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/bloc/tokens/tokens_bloc.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/list_tile_on_surface_variant.dart';

class ProviderTokenListItem extends StatelessWidget {
  const ProviderTokenListItem({
    required this.providerName,
    required this.maskedTokenId,
    required this.status,
    this.associatedServers = const [],
    this.onTap,
    super.key,
  });

  final String providerName;
  final String maskedTokenId;
  final TokenStatus status;
  final List<String> associatedServers;
  final VoidCallback? onTap;

  @override
  Widget build(final BuildContext context) {
    final (statusKey, icon) = switch (status) {
      TokenStatus.valid => ('tokens.valid', Icons.check_circle_outlined),
      TokenStatus.invalid => ('tokens.invalid', Icons.error_outline_outlined),
      TokenStatus.noAccess => (
        'tokens.no_access',
        Icons.no_encryption_outlined,
      ),
      TokenStatus.loading => ('tokens.loading', Icons.sync_outlined),
      TokenStatus.unavailable => (
        'tokens.check_unavailable',
        Icons.cloud_off_outlined,
      ),
    };
    var subtitle = context.tr(statusKey);
    if (associatedServers.isNotEmpty) {
      final usedBy = context.tr(
        'tokens.used_by',
        namedArgs: {'servers': associatedServers.join(', ')},
      );
      subtitle = '$subtitle. $usedBy';
    }

    return ListTileOnSurfaceVariant(
      title: '$providerName ($maskedTokenId)',
      subtitle: subtitle,
      leadingIcon: icon,
      trailingIcon: onTap != null ? Icons.chevron_right : null,
      onTap: onTap,
    );
  }
}
