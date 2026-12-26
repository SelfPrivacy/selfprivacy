import 'dart:io';

import 'package:auto_route/auto_route.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:selfprivacy/config/get_it_config.dart';
import 'package:selfprivacy/logic/connection/server_connection_hub.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/link_list_tile.dart';
import 'package:selfprivacy/ui/atoms/list_tiles/section_title.dart';
import 'package:selfprivacy/ui/layouts/brand_hero_screen.dart';
import 'package:selfprivacy/utils/breakpoints.dart';
import 'package:selfprivacy/utils/platform_adapter.dart';

@RoutePage()
class AboutApplicationPage extends StatelessWidget {
  const AboutApplicationPage({super.key});

  @override
  Widget build(final BuildContext context) {
    final hub = getIt<ServerConnectionHub>();
    return StreamBuilder(
      stream: hub.changes,
      builder: (final context, _) {
        final versions = hub.active?.cache.apiVersion;
        return StreamBuilder(
          stream: versions?.stream,
          builder: (final context, _) =>
              _content(context, versions?.value.data?.toString()),
        );
      },
    );
  }

  Widget _content(final BuildContext context, final String? apiVersion) {
    IconData getPlatformIcon() {
      if (Platform.isAndroid) {
        if (Breakpoints.small.isActive(context)) {
          return Icons.phone_android_outlined;
        }
        return Icons.tablet_android_outlined;
      } else if (Platform.isIOS) {
        if (Breakpoints.small.isActive(context)) {
          return Icons.phone_iphone_outlined;
        }
        return Icons.tablet_mac_outlined;
      } else if (Platform.isWindows || Platform.isLinux) {
        return Icons.desktop_windows_outlined;
      } else if (Platform.isMacOS) {
        return Icons.desktop_mac_outlined;
      } else {
        return Icons.devices_other_outlined;
      }
    }

    final deviceIcon = getPlatformIcon();

    return BrandHeroScreen(
      hasBackButton: true,
      hasFlashButton: false,
      heroTitle: context.tr('about_application_page.title'),
      heroIcon: Icons.info_outline,
      children: [
        SectionTitle(title: context.tr('about_application_page.versions')),
        FutureBuilder(
          future: _packageVersion(),
          builder: (final context, final snapshot) => ListTile(
            title: Text(
              context.tr('about_application_page.application_version_text'),
            ),
            subtitle: Text(snapshot.data.toString()),
            leading: Icon(deviceIcon),
            onLongPress: () async {
              await PlatformAdapter.setClipboard(snapshot.data.toString());
              getIt<NavigationService>().showSnackBar(
                'basis.copied_to_clipboard'.tr(),
              );
            },
          ),
        ),
        if (apiVersion != null)
          ListTile(
            title: Text(context.tr('about_application_page.api_version_text')),
            subtitle: Text(apiVersion),
            leading: const Icon(Icons.api_outlined),
            onLongPress: () async {
              await PlatformAdapter.setClipboard(apiVersion);
              getIt<NavigationService>().showSnackBar(
                'basis.copied_to_clipboard'.tr(),
              );
            },
          ),
        FutureBuilder(
          future: _packageVersion(),
          builder: (final context, final snapshot) => ListTile(
            title: Text(
              context.tr('about_application_page.open_source_licenses'),
            ),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'SelfPrivacy',
              applicationVersion: snapshot.data.toString(),
              applicationLegalese: '© 2024 SelfPrivacy',
            ),
            leading: const Icon(Icons.copyright_outlined),
          ),
        ),
        SectionTitle(title: context.tr('about_application_page.links')),
        LinkListTile(
          title: context.tr('about_application_page.website'),
          subtitle: 'selfprivacy.org',
          uri: 'https://selfprivacy.org/',
          icon: Icons.language_outlined,
        ),
        LinkListTile(
          title: context.tr('about_application_page.documentation'),
          subtitle: 'selfprivacy.org/docs',
          uri: 'https://selfprivacy.org/docs/',
          icon: Icons.library_books_outlined,
        ),
        LinkListTile(
          title: context.tr('about_application_page.privacy_policy'),
          subtitle: 'selfprivacy.org/privacy-policy',
          uri: 'https://selfprivacy.org/privacy-policy/',
          icon: Icons.policy_outlined,
        ),
        LinkListTile(
          title: context.tr('about_application_page.matrix_channel'),
          subtitle: '#news:selfprivacy.org',
          uri: 'https://matrix.to/#/#news:selfprivacy.org',
          icon: Icons.feed_outlined,
          longPressText: '#news:selfprivacy.org',
        ),
        LinkListTile(
          title: context.tr('about_application_page.telegram_channel'),
          subtitle: '@selfprivacy',
          uri: 'https://t.me/selfprivacy',
          icon: Icons.feed_outlined,
          longPressText: '@selfprivacy',
        ),
        SectionTitle(title: context.tr('about_application_page.get_support')),
        LinkListTile(
          title: context.tr('about_application_page.matrix_support_chat'),
          subtitle: '#chat:selfprivacy.org',
          uri: 'https://matrix.to/#/#chat:selfprivacy.org',
          icon: Icons.question_answer_outlined,
          longPressText: '#chat:selfprivacy.org',
        ),
        LinkListTile(
          title: context.tr('about_application_page.telegram_support_chat'),
          subtitle: '@selfprivacy_chat',
          uri: 'https://t.me/selfprivacy_chat',
          icon: Icons.question_answer_outlined,
          longPressText: '@selfprivacy_chat',
        ),
        LinkListTile(
          title: context.tr('about_application_page.email_support'),
          subtitle: 'support@selfprivacy.org',
          uri: 'mailto:support@selfprivacy.org',
          icon: Icons.email_outlined,
          longPressText: 'support@selfprivacy.org',
        ),
        SectionTitle(title: context.tr('about_application_page.contribute')),
        LinkListTile(
          title: context.tr('about_application_page.source_code'),
          subtitle: 'git.selfprivacy.org',
          uri: 'https://git.selfprivacy.org/SelfPrivacy/selfprivacy.org.app',
          icon: Icons.code_outlined,
        ),
        LinkListTile(
          title: context.tr('about_application_page.bug_report'),
          subtitle: context.tr('about_application_page.bug_report_subtitle'),
          uri:
              'https://git.selfprivacy.org/SelfPrivacy/selfprivacy.org.app/issues',
          icon: Icons.bug_report_outlined,
        ),
        LinkListTile(
          title: context.tr('about_application_page.help_translate'),
          subtitle: 'weblate.selfprivacy.org',
          uri: 'https://weblate.selfprivacy.org/projects/selfprivacy/',
          icon: Icons.translate_outlined,
        ),
        LinkListTile(
          title: context.tr('about_application_page.matrix_contributors_chat'),
          subtitle: '#dev:selfprivacy.org',
          uri: 'https://matrix.to/#/#dev:selfprivacy.org',
          icon: Icons.question_answer_outlined,
          longPressText: '#dev:selfprivacy.org',
        ),
        LinkListTile(
          title: context.tr(
            'about_application_page.telegram_contributors_chat',
          ),
          subtitle: '@selfprivacy_dev',
          uri: 'https://t.me/selfprivacy_dev',
          icon: Icons.question_answer_outlined,
          longPressText: '@selfprivacy_dev',
        ),
      ],
    );
  }

  Future<String> _packageVersion() async {
    String packageVersion = 'unknown';
    try {
      final PackageInfo packageInfo = await PackageInfo.fromPlatform();
      packageVersion = '${packageInfo.version} (${packageInfo.buildNumber})';
    } catch (e) {
      if (kDebugMode) {
        print(e);
      }
    }

    return packageVersion;
  }
}
