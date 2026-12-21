import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/forms/checks/credential_check_state.dart';
import 'package:selfprivacy/logic/forms/server_provider_form.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/forms/credential_check_error.dart';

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
  Widget build(final BuildContext context) => ReactiveForm(
    formGroup: serverProviderForm.form,
    child: checkState != null
        ? _fields(context, checkState!)
        : ValueListenableBuilder<CredentialCheckState>(
            valueListenable: serverProviderForm.credentialCheckState,
            builder: (final context, final state, final _) =>
                _fields(context, state),
          ),
  );

  Widget _fields(
    final BuildContext context,
    final CredentialCheckState checkState,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ReactiveTextField<String>(
        readOnly: checkState is CredentialCheckRunning,
        onChanged: (final _) => onChanged?.call(),
        formControlName: ServerProviderForm.apiKeyControlName,
        autofocus: true,
        scrollPadding: const EdgeInsets.only(bottom: 70),
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          labelText: fieldLabel,
        ),
        validationMessages: {
          ValidationMessage.required: (final _) =>
              context.tr('validations.required'),
        },
      ),
      if (checkState case CredentialCheckFailed(:final failure)) ...[
        const Gap(16),
        CredentialCheckError(
          failure: failure,
          rejectedMessage: context.tr('initializing.provider_bad_key_error'),
        ),
      ],
      const Gap(16),
      ReactiveFormConsumer(
        builder: (final context, final form, final _) => BrandButton.filled(
          onPressed: form.valid && checkState is! CredentialCheckRunning
              ? serverProviderForm.submit
              : null,
          title: submitLabel,
        ),
      ),
    ],
  );
}
