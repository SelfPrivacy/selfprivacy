import 'package:easy_localization/easy_localization.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/forms/user_form.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/forms/legacy_material.dart' as legacy;

class UserFormView extends StatelessWidget {
  const UserFormView({
    required this.userForm,
    required this.domainName,
    required this.groupsSelector,
    super.key,
  });

  final UserForm userForm;
  final String domainName;
  final Widget groupsSelector;

  @override
  Widget build(final BuildContext context) => legacy.reactiveForm(
    formGroup: userForm.form,
    child: Column(
      children: [
        IntrinsicHeight(
          child: ReactiveTextField<String>(
            formControlName: UserForm.loginControlName,
            autofocus: true,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: userForm.isEdit
                  ? Theme.of(context).colorScheme.onSurface.withAlpha(97)
                  : Theme.of(context).colorScheme.onSurface,
            ),
            decoration: legacy.InputDecoration(
              labelText: context.tr('users.login'),
              suffixText: '@$domainName',
              border: const legacy.OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
            ),
            validationMessages: _validationMessages(context),
          ),
        ),
        const Gap(24),
        IntrinsicHeight(
          child: ReactiveTextField<String>(
            formControlName: UserForm.displayNameControlName,
            decoration: legacy.InputDecoration(
              labelText: context.tr('users.display_name'),
              border: const legacy.OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
            ),
            validationMessages: _validationMessages(context),
          ),
        ),
        const Gap(16),
        groupsSelector,
        const Gap(24),
        ValueListenableBuilder<bool>(
          valueListenable: userForm.isSubmitting,
          builder: (final context, final isSubmitting, final _) =>
              BrandButton.filled(
                onPressed: isSubmitting ? null : userForm.submit,
                title: userForm.isEdit
                    ? context.tr('basis.apply')
                    : context.tr('basis.create'),
              ),
        ),
        const SizedBox(height: 24),
      ],
    ),
  );

  static String _maxLengthMessage(
    final BuildContext context,
    final Object? error,
  ) {
    final details = error! as Map<String, dynamic>;
    return context.tr(
      'validations.length_longer',
      namedArgs: {
        'actualLength': details['actualLength'].toString(),
        'maxLength': details['requiredLength'].toString(),
      },
    );
  }

  static Map<String, String Function(Object?)> _validationMessages(
    final BuildContext context,
  ) => {
    ValidationMessage.required: (final _) => context.tr('validations.required'),
    ValidationMessage.maxLength: (final error) =>
        _maxLengthMessage(context, error),
    ValidationMessage.pattern: (final _) =>
        context.tr('validations.invalid_format'),
    UserForm.errReservedLogin: (final _) => context.tr('validations.root_name'),
    UserForm.errLoginTaken: (final _) =>
        context.tr('validations.already_exist'),
  };
}
