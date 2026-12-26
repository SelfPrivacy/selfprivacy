import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/forms/backblaze_form.dart';
import 'package:selfprivacy/logic/forms/checks/credential_check_state.dart';
import 'package:selfprivacy/logic/forms/checks/credential_validation_result.dart';
import 'package:selfprivacy/ui/forms/backblaze_form_view.dart';

import '../../helpers/widget_harness.dart';

FilledButton _submitButton(final WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Connect'));

Future<void> _fill(final WidgetTester tester) async {
  final fields = find.byType(ReactiveTextField<String>);
  await tester.enterText(fields.at(0), 'key-id');
  await tester.enterText(fields.at(1), 'application-key');
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(setUpWidgetTestHarness);

  group('BackblazeFormView', () {
    testWidgets('renders both credential fields', (final tester) async {
      final form = BackblazeForm(onSubmit: (final _) async {});
      addTearDown(form.dispose);

      await pumpForTest(tester, BackblazeFormView(backblazeForm: form));

      expect(find.text('Key ID'), findsOneWidget);
      expect(find.text('Master Application Key'), findsOneWidget);
      expect(find.byType(ReactiveTextField<String>), findsNWidgets(2));
    });

    testWidgets('shows required errors after invalid submit', (
      final tester,
    ) async {
      final form = BackblazeForm(onSubmit: (final _) async {});
      addTearDown(form.dispose);
      await pumpForTest(tester, BackblazeFormView(backblazeForm: form));

      await form.submit();
      await tester.pumpAndSettle();

      expect(find.text('Required'), findsNWidgets(2));
      expect(_submitButton(tester).onPressed, isNull);
    });

    testWidgets('shows a rejected message and safe provider detail', (
      final tester,
    ) async {
      final form = BackblazeForm(onSubmit: (final _) async {});
      addTearDown(form.dispose);
      await pumpForTest(
        tester,
        BackblazeFormView(
          backblazeForm: form,
          checkState: const CredentialCheckFailed(
            CredentialValidationRejected(
              providerMessage: 'Account is disabled',
            ),
          ),
        ),
      );
      await _fill(tester);

      expect(
        find.text('Backblaze storage information is invalid'),
        findsOneWidget,
      );
      expect(find.text('Account is disabled'), findsOneWidget);
      expect(_submitButton(tester).onPressed, isNotNull);
    });

    testWidgets('translates and suppresses a duplicate provider detail', (
      final tester,
    ) async {
      final form = BackblazeForm(onSubmit: (final _) async {});
      addTearDown(form.dispose);
      await pumpForTest(
        tester,
        BackblazeFormView(
          backblazeForm: form,
          checkState: const CredentialCheckFailed(
            CredentialValidationRejected(
              providerMessage: 'initializing.backblaze_bad_key_error',
            ),
          ),
        ),
      );
      await _fill(tester);

      expect(
        find.text('Backblaze storage information is invalid'),
        findsOneWidget,
      );
      expect(find.text('initializing.backblaze_bad_key_error'), findsNothing);
    });

    testWidgets('checks block edits and submission until the result arrives', (
      final tester,
    ) async {
      final form = BackblazeForm(onSubmit: (final _) async {});
      addTearDown(form.dispose);
      await pumpForTest(tester, BackblazeFormView(backblazeForm: form));
      await _fill(tester);
      await pumpForTest(
        tester,
        BackblazeFormView(
          backblazeForm: form,
          checkState: const CredentialCheckRunning(),
        ),
      );
      for (final field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        expect(field.readOnly, isTrue);
      }
      expect(_submitButton(tester).onPressed, isNull);

      await pumpForTest(
        tester,
        BackblazeFormView(
          backblazeForm: form,
          checkState: const CredentialCheckFailed(
            CredentialValidationUnavailable(),
          ),
        ),
      );
      for (final field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        expect(field.readOnly, isFalse);
      }
      expect(find.text("Couldn't connect to the provider."), findsOneWidget);
      expect(_submitButton(tester).onPressed, isNotNull);
    });
  });
}
