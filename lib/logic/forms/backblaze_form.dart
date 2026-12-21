import 'package:reactive_forms/reactive_forms.dart';

typedef BackblazeCredentials = ({String keyId, String applicationKey});

class BackblazeForm {
  BackblazeForm({required this.onSubmit});

  static const keyIdControlName = 'keyId';
  static const applicationKeyControlName = 'applicationKey';

  final Future<void> Function(BackblazeCredentials credentials) onSubmit;

  late final FormGroup form = FormGroup({
    keyIdControlName: FormControl<String>(validators: [Validators.required]),
    applicationKeyControlName: FormControl<String>(
      validators: [Validators.required],
    ),
  });

  Future<void> submit() async {
    if (!form.valid) {
      form.markAllAsTouched();
      return;
    }

    final BackblazeCredentials credentials = (
      keyId: form.control(keyIdControlName).value as String,
      applicationKey: form.control(applicationKeyControlName).value as String,
    );

    await onSubmit(credentials);
  }

  void dispose() => form.dispose();
}
