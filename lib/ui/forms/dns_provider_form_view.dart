import 'package:easy_localization/easy_localization.dart';
import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/forms/checks/credential_check_state.dart';
import 'package:selfprivacy/logic/forms/dns_provider_form.dart';
import 'package:selfprivacy/ui/atoms/buttons/brand_button.dart';
import 'package:selfprivacy/ui/forms/credential_check_error.dart';
import 'package:selfprivacy/ui/forms/legacy_material.dart' as legacy;

class DnsProviderFormView extends StatelessWidget {
  const DnsProviderFormView({
    required this.dnsProviderForm,
    required this.tokenLabel,
    required this.submitLabel,
    this.checkState,
    this.onChanged,
    super.key,
  });

  final DnsProviderForm dnsProviderForm;
  final String tokenLabel;
  final String submitLabel;

  final CredentialCheckState? checkState;
  final VoidCallback? onChanged;

  @override
  Widget build(final BuildContext context) => legacy.reactiveForm(
    formGroup: dnsProviderForm.form,
    child: checkState != null
        ? _fields(context, checkState!)
        : ValueListenableBuilder<CredentialCheckState>(
            valueListenable: dnsProviderForm.credentialCheckState,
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
      if (dnsProviderForm.providerType.requiredCredentials.requiresTokenId)
        _CredentialField(
          readOnly: checkState is CredentialCheckRunning,
          onChanged: onChanged,
          controlName: DnsProviderForm.tokenIdControlName,
          label: 'Provider API Token ID',
        ),
      if (dnsProviderForm.providerType.requiredCredentials.requiresTokenId)
        const Gap(16),
      _CredentialField(
        readOnly: checkState is CredentialCheckRunning,
        onChanged: onChanged,
        controlName: DnsProviderForm.tokenControlName,
        label: tokenLabel,
      ),
      if (dnsProviderForm.providerType.requiredCredentials.requiresUrl) ...[
        const Gap(16),
        _CredentialField(
          readOnly: checkState is CredentialCheckRunning,
          onChanged: onChanged,
          controlName: DnsProviderForm.urlControlName,
          label: 'Provider API URL',
        ),
      ],
      if (dnsProviderForm.providerType.requiredCredentials.requiresTenant) ...[
        const Gap(16),
        _CredentialField(
          readOnly: checkState is CredentialCheckRunning,
          onChanged: onChanged,
          controlName: DnsProviderForm.tenantControlName,
          label: 'Provider API Tenant',
        ),
      ],
      if (dnsProviderForm
          .providerType
          .requiredCredentials
          .requiresSecondaryToken) ...[
        const Gap(16),
        _CredentialField(
          readOnly: checkState is CredentialCheckRunning,
          onChanged: onChanged,
          controlName: DnsProviderForm.secondaryTokenControlName,
          label: 'Provider API Secondary Token',
        ),
      ],
      if (checkState case CredentialCheckFailed(:final failure)) ...[
        const Gap(16),
        CredentialCheckError(
          failure: failure,
          rejectedMessage: context.tr(
            'initializing.dns_provider_bad_key_error',
          ),
        ),
      ],
      const Gap(32),
      ReactiveFormConsumer(
        builder: (final context, final form, final _) => BrandButton.filled(
          onPressed: form.valid && checkState is! CredentialCheckRunning
              ? dnsProviderForm.submit
              : null,
          title: submitLabel,
        ),
      ),
    ],
  );
}

class _CredentialField extends StatelessWidget {
  const _CredentialField({
    required this.controlName,
    required this.label,
    required this.readOnly,
    required this.onChanged,
  });

  final String controlName;
  final String label;
  final bool readOnly;
  final VoidCallback? onChanged;

  @override
  Widget build(final BuildContext context) => ReactiveTextField<String>(
    formControlName: controlName,
    readOnly: readOnly,
    onChanged: (final _) => onChanged?.call(),
    autofocus: true,
    scrollPadding: const EdgeInsets.only(bottom: 70),
    decoration: legacy.InputDecoration(
      border: const legacy.OutlineInputBorder(),
      labelText: label,
    ),
    validationMessages: {
      ValidationMessage.required: (final _) =>
          context.tr('validations.required'),
    },
  );
}
