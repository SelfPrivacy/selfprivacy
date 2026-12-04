part of 'app_settings.dart';

class _ResetAppTile extends StatelessWidget {
  const _ResetAppTile({super.key});

  @override
  Widget build(final BuildContext context) => ListTile(
    title: Text(context.tr('application_settings.reset_config_title')),
    subtitle: Text(context.tr('application_settings.reset_config_description')),
    onTap: () => showDialog(
      context: context,
      builder: (final context) => const _ResetAppDialog(),
    ),
  );
}

class _ResetAppDialog extends StatelessWidget {
  const _ResetAppDialog();

  @override
  Widget build(final BuildContext context) => AlertDialog(
    title: Text(context.tr('modals.are_you_sure')),
    content: Text(context.tr('modals.purge_all_keys')),
    actions: [
      DialogActionButton(
        text: context.tr('modals.purge_all_keys_confirm'),
        isRed: true,
        onPressed: () async {
          unawaited(context.read<ServerInstallationCubit>().clearAppConfig());

          unawaited(context.router.maybePop([const RootRoute()]));
          await context.resetLocale();
        },
      ),
      DialogActionButton(text: context.tr('basis.cancel')),
    ],
  );
}
