part of 'app_settings.dart';

class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker({super.key});

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(context.tr('application_settings.language')),
    subtitle: Text(context.tr('application_settings.click_to_change_locale')),
    trailing: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        Localization.getLanguageName(context.locale),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
    onTap: () async {
      final appController = InheritedAppController.of(context);
      final Locale? newLocale = await showDialog<Locale?>(
        context: context,
        builder: (context) => const _LanguagePickerDialog(),
        routeSettings: _LanguagePickerDialog.routeSettings,
      );

      if (newLocale != null) {
        await appController.setLocale(newLocale);
      }
    },
  );
}

class _LanguagePickerDialog extends StatelessWidget {
  const _LanguagePickerDialog();
  static const routeSettings = RouteSettings(name: 'LanguagePickerDialog');

  @override
  Widget build(BuildContext context) {
    final appController = InheritedAppController.of(context);

    return SimpleDialog(
      title: Text(context.tr('application_settings.language')),
      children: [
        for (final locale in appController.supportedLocales)
          RadioMenuButton(
            groupValue: appController.locale,
            value: locale,
            child: Text(
              Localization.getLanguageName(locale),
              style: TextStyle(
                fontWeight: locale == appController.locale
                    ? FontWeight.w800
                    : FontWeight.w400,
              ),
            ),
            onChanged: (newValue) => Navigator.of(context).pop(newValue),
          ),
      ],
    );
  }
}
