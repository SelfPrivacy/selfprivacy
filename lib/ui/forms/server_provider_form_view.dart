import 'package:easy_localization/easy_localization.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/forms/checks/credential_check_state.dart';
import 'package:selfprivacy/logic/forms/server_provider_form.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/forms/credential_check_error.dart';
import 'package:selfprivacy/ui/forms/legacy_material.dart' as legacy;

class ServerProviderFormView extends StatelessWidget {
  const ServerProviderFormView({
    required this.serverProviderForm,
    required this.fieldLabel,
    required this.submitLabel,
    this.checkState,
    this.onChanged,
    super.key,
  });

  final ServerProviderForm serverProviderForm;
  final String fieldLabel;
  final String submitLabel;

  final CredentialCheckState? checkState;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) => legacy.reactiveForm(
    formGroup: serverProviderForm.form,
    child: checkState != null
        ? _fields(context, checkState!)
        : ValueListenableBuilder<CredentialCheckState>(
            valueListenable: serverProviderForm.credentialCheckState,
            builder: (context, state, _) => _fields(context, state),
          ),
  );

  Widget _fields(BuildContext context, CredentialCheckState checkState) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ReactiveTextField<String>(
            readOnly: checkState is CredentialCheckRunning,
            onChanged: (_) => onChanged?.call(),
            formControlName: ServerProviderForm.apiKeyControlName,
            autofocus: true,
            scrollPadding: const EdgeInsets.only(bottom: 70),
            decoration: legacy.InputDecoration(
              border: const legacy.OutlineInputBorder(),
              labelText: fieldLabel,
            ),
            validationMessages: {
              ValidationMessage.required: (_) =>
                  context.tr('validations.required'),
            },
          ),
          if (checkState case CredentialCheckFailed(:final failure)) ...[
            const Gap(16),
            CredentialCheckError(
              failure: failure,
              rejectedMessage: context.tr(
                'initializing.provider_bad_key_error',
              ),
            ),
          ],
          const Gap(16),
          ReactiveFormConsumer(
            builder: (context, form, _) => BrandButton.filled(
              onPressed: form.valid && checkState is! CredentialCheckRunning
                  ? serverProviderForm.submit
                  : null,
              title: submitLabel,
            ),
          ),
        ],
      );
}
