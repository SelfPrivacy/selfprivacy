import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/models/hive/backups_credential.dart';
import 'package:selfprivacy/logic/models/hive/server_details.dart';
import 'package:selfprivacy/logic/models/hive/server_domain.dart';
import 'package:selfprivacy/logic/models/provider_identity.dart';

class ProviderLogo extends StatelessWidget {
  const ProviderLogo({required this.provider, this.size = 40, super.key});

  final ProviderIdentity provider;
  final double size;

  @override
  Widget build(final BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, logo) = switch (provider) {
      ServerProviderType.hetzner => (
        const Color(0xFFD50C2D),
        SvgPicture.asset('assets/images/logos/hetzner.svg'),
      ),
      ServerProviderType.digitalOcean => (
        const Color(0xFF0080FF),
        SvgPicture.asset('assets/images/logos/digital_ocean.svg'),
      ),
      DnsProviderType.digitalOcean => (
        const Color(0xFF017EFB),
        SvgPicture.asset('assets/images/logos/digital_ocean.svg'),
      ),
      DnsProviderType.desec => (
        const Color(0xFFF5E552),
        SvgPicture.asset('assets/images/logos/desec.svg'),
      ),
      DnsProviderType.cloudflare => (
        const Color(0xFFF4801F),
        SvgPicture.asset('assets/images/logos/cloudflare.svg'),
      ),
      DnsProviderType.porkbun => (
        const Color(0xFFF27777),
        SvgPicture.asset('assets/images/logos/porkbun.svg'),
      ),
      BackupsProviderType.backblaze => (
        Colors.white,
        SvgPicture.asset('assets/images/logos/backblaze.svg'),
      ),
      _ => (
        colors.surfaceContainerHigh,
        Icon(Icons.token_outlined, size: size / 2, color: colors.onSurface),
      ),
    };

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size / 4),
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: logo,
    );
  }
}
