import 'package:flutter_test/flutter_test.dart';
import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/forms/backblaze_form.dart';

const _credentials = (keyId: ' key-id ', applicationKey: ' application-key ');

void _fill(final BackblazeForm form) {
  form.form.control(BackblazeForm.keyIdControlName).value = _credentials.keyId;
  form.form.control(BackblazeForm.applicationKeyControlName).value =
      _credentials.applicationKey;
}

void main() {
  group('BackblazeForm', () {
    test('requires both credential fields', () {
      final form = BackblazeForm(onSubmit: (final _) async {});
      addTearDown(form.dispose);

      expect(
        form.form
            .control(BackblazeForm.keyIdControlName)
            .hasError(ValidationMessage.required),
        isTrue,
      );
      expect(
        form.form
            .control(BackblazeForm.applicationKeyControlName)
            .hasError(ValidationMessage.required),
        isTrue,
      );
    });

    test('invalid submit touches fields without calling onSubmit', () async {
      var submitCalls = 0;
      final form = BackblazeForm(onSubmit: (final _) async => submitCalls++);
      addTearDown(form.dispose);

      await form.submit();

      expect(submitCalls, 0);
      expect(form.form.control(BackblazeForm.keyIdControlName).touched, isTrue);
      expect(
        form.form.control(BackblazeForm.applicationKeyControlName).touched,
        isTrue,
      );
    });

    test('submits the exact values typed by the user', () async {
      BackblazeCredentials? submitted;
      final form = BackblazeForm(
        onSubmit: (final credentials) async => submitted = credentials,
      );
      addTearDown(form.dispose);
      _fill(form);

      await form.submit();

      expect(submitted, _credentials);
    });
  });
}
