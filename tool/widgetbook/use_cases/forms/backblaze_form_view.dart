import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/forms/backblaze_form.dart';
import 'package:selfprivacy/logic/forms/checks/credential_check_state.dart';
import 'package:selfprivacy/logic/forms/checks/credential_validation_result.dart';
import 'package:selfprivacy/ui/forms/backblaze_form_view.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../catalog_case.dart';
import '../../form_preview.dart';

@UseCase(name: 'Empty', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewEmpty(final BuildContext context) => _example('Empty');

@UseCase(name: 'Required', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewRequired(final BuildContext context) =>
    _example('Required');

@UseCase(name: 'Ready', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewReady(final BuildContext context) => _example('Ready');

@UseCase(name: 'Checking', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewChecking(final BuildContext context) =>
    _example('Checking');

@UseCase(name: 'Rejected', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewRejected(final BuildContext context) =>
    _example('Rejected');

@UseCase(name: 'Unavailable', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewUnavailable(final BuildContext context) =>
    _example('Unavailable');

CatalogCase _example(final String variant) => CatalogCase(
  key: ValueKey('BackblazeFormView/$variant'),
  id: 'BackblazeFormView/$variant',
  variant: variant,
  height: 900,
  builder: (final context, final fixtures, final controller, final update) =>
      FormPreview<BackblazeForm>(
        create: (final scope) {
          final form = BackblazeForm(onSubmit: (_) => scope.submit(variant));
          scope.onDispose(form.dispose);
          prepareForm(form.form, variant, {
            'keyId': 'catalog-key-id',
            'applicationKey': 'catalog-application-key',
          });
          return form;
        },
        builder: (final context, final form) => BackblazeFormView(
          backblazeForm: form,
          checkState: switch (variant) {
            'Checking' => const CredentialCheckRunning(),
            'Rejected' => const CredentialCheckFailed(
              CredentialValidationRejected(),
            ),
            'Unavailable' => const CredentialCheckFailed(
              CredentialValidationUnavailable(
                providerMessage: 'The provider is temporarily unavailable.',
              ),
            ),
            _ => const CredentialCheckIdle(),
          },
          submitLabel: variant == 'Ready'
              ? context.tr('tokens.save_token')
              : null,
        ),
      ),
);
