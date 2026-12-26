import 'package:easy_localization/easy_localization.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/forms/recovery_domain_form.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/forms/legacy_material.dart' as legacy;

class RecoveryDomainFormView extends StatelessWidget {
  const RecoveryDomainFormView({required this.recoveryDomainForm, super.key});

  final RecoveryDomainForm recoveryDomainForm;

  @override
  Widget build(final BuildContext context) => legacy.reactiveForm(
    formGroup: recoveryDomainForm.form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ReactiveTextField<String>(
          formControlName: RecoveryDomainForm.domainControlName,
          autofocus: true,
          decoration: legacy.InputDecoration(
            border: const legacy.OutlineInputBorder(),
            labelText: context.tr('recovering.domain_recover_placeholder'),
          ),
          onChanged: (final _) => recoveryDomainForm.clearDomainNotFoundError(),
          validationMessages: {
            ValidationMessage.required: (final _) =>
                context.tr('validations.required'),
            RecoveryDomainForm.errDomainNotFound: (final _) =>
                context.tr('recovering.domain_recover_error'),
          },
        ),
        const Gap(16),
        ValueListenableBuilder<bool>(
          valueListenable: recoveryDomainForm.isSubmitting,
          builder: (final context, final isSubmitting, final _) =>
              BrandButton.filled(
                onPressed: isSubmitting ? null : recoveryDomainForm.submit,
                child: Text(context.tr('basis.continue')),
              ),
        ),
      ],
    ),
  );
}
