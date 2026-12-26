import 'package:easy_localization/easy_localization.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/forms/recovery_device_form.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/forms/legacy_material.dart' as legacy;

class RecoveryDeviceFormView extends StatelessWidget {
  const RecoveryDeviceFormView({required this.recoveryDeviceForm, super.key});

  final RecoveryDeviceForm recoveryDeviceForm;

  @override
  Widget build(final BuildContext context) => legacy.reactiveForm(
    formGroup: recoveryDeviceForm.form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ReactiveTextField<String>(
          formControlName: RecoveryDeviceForm.tokenControlName,
          autofocus: true,
          decoration: legacy.InputDecoration(
            border: const legacy.OutlineInputBorder(),
            labelText: switch (recoveryDeviceForm.tokenType) {
              RecoveryDeviceTokenType.recoveryKey => context.tr(
                'recovery_key.key_main_header',
              ),
              RecoveryDeviceTokenType.newDeviceKey => context.tr(
                'recovering.new_device_key_input_placeholder',
              ),
              RecoveryDeviceTokenType.oldToken => context.tr(
                'recovering.method_device_input_placeholder',
              ),
            },
          ),
          validationMessages: {
            ValidationMessage.required: (final _) =>
                context.tr('validations.required'),
            RecoveryDeviceForm.errInvalidMnemonic: (final _) =>
                _invalidMnemonicMessage(context),
          },
        ),
        const Gap(16),
        ValueListenableBuilder<bool>(
          valueListenable: recoveryDeviceForm.isSubmitting,
          builder: (final context, final isSubmitting, final _) =>
              BrandButton.filled(
                onPressed: isSubmitting ? null : recoveryDeviceForm.submit,
                child: Text(context.tr('basis.continue')),
              ),
        ),
      ],
    ),
  );

  String _invalidMnemonicMessage(final BuildContext context) =>
      recoveryDeviceForm.tokenType == RecoveryDeviceTokenType.recoveryKey
      ? context.tr('recovering.invalid_recovery_key_format')
      : context.tr('recovering.invalid_new_device_key_format');
}
