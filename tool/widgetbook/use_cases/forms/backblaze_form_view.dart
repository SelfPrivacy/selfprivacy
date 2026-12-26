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
Widget backblazeFormViewEmpty(BuildContext context) => _example('Empty');

@UseCase(name: 'Required', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewRequired(BuildContext context) => _example('Required');

@UseCase(name: 'Ready', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewReady(BuildContext context) => _example('Ready');

@UseCase(name: 'Checking', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewChecking(BuildContext context) => _example('Checking');

@UseCase(name: 'Rejected', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewRejected(BuildContext context) => _example('Rejected');

@UseCase(name: 'Unavailable', type: BackblazeFormView, path: '[Forms]')
Widget backblazeFormViewUnavailable(BuildContext context) =>
    _example('Unavailable');

CatalogCase _example(String variant) => CatalogCase(
  key: ValueKey('BackblazeFormView/$variant'),
  id: 'BackblazeFormView/$variant',
  variant: variant,
  height: 900,
  builder: (context, fixtures, controller, update) =>
      FormPreview<BackblazeForm>(
        create: (scope) {
          final form = BackblazeForm(onSubmit: (_) => scope.submit(variant));
          scope.onDispose(form.dispose);
          prepareForm(form.form, variant, {
            'keyId': 'catalog-key-id',
            'applicationKey': 'catalog-application-key',
          });
          return form;
        },
        builder: (context, form) => BackblazeFormView(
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
