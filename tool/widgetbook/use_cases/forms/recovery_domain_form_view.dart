import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:selfprivacy/logic/forms/recovery_domain_form.dart';
import 'package:selfprivacy/ui/forms/recovery_domain_form_view.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../catalog_case.dart';
import '../../form_preview.dart';

@UseCase(name: 'Empty', type: RecoveryDomainFormView, path: '[Forms]')
Widget recoveryDomainFormViewEmpty(BuildContext context) => _example('Empty');

@UseCase(name: 'Required', type: RecoveryDomainFormView, path: '[Forms]')
Widget recoveryDomainFormViewRequired(BuildContext context) =>
    _example('Required');

@UseCase(name: 'Ready', type: RecoveryDomainFormView, path: '[Forms]')
Widget recoveryDomainFormViewReady(BuildContext context) => _example('Ready');

@UseCase(name: 'Not found', type: RecoveryDomainFormView, path: '[Forms]')
Widget recoveryDomainFormViewNotFound(BuildContext context) =>
    _example('Not found');

@UseCase(name: 'Submitting', type: RecoveryDomainFormView, path: '[Forms]')
Widget recoveryDomainFormViewSubmitting(BuildContext context) =>
    _example('Submitting');

CatalogCase _example(String variant) => CatalogCase(
  key: ValueKey('RecoveryDomainFormView/$variant'),
  id: 'RecoveryDomainFormView/$variant',
  variant: variant,
  height: 900,
  builder: (context, fixtures, controller, update) =>
      FormPreview<RecoveryDomainForm>(
        create: (scope) {
          final form = RecoveryDomainForm(
            validateDomain: (_) async => variant != 'Not found',
            onSubmit: (_) => scope.submit(variant),
          );
          scope.onDispose(form.dispose);
          prepareForm(form.form, variant, {'domain': 'example.org'});
          if (['Not found', 'Submitting'].contains(variant)) {
            unawaited(form.submit());
          }
          return form;
        },
        builder: (context, form) =>
            RecoveryDomainFormView(recoveryDomainForm: form),
      ),
);
