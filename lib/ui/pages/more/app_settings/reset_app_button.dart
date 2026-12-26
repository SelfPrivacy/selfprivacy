part of 'app_settings.dart';

class const _ResetAppTile({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(context.tr('application_settings.reset_config_title')),
    subtitle: Text(context.tr('application_settings.reset_config_description')),
    onTap: () => showDialog(
      context: context,
      builder: (context) => const _ResetAppDialog(),
    ),
  );
}

class const _ResetAppDialog() extends StatelessWidget {
  @override
  Widget build(BuildContext context) => AlertDialog(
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
