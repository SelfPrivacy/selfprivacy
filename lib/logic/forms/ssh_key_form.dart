import 'package:reactive_forms/reactive_forms.dart';
import 'package:selfprivacy/logic/forms/validators/ssh_validator.dart';

class SshKeyForm {
  SshKeyForm({required this.onSubmit, this.existingKeys = const []});

  static const errInvalidSshKey = 'invalidSshKey';
  static const errDuplicateSshKey = 'duplicateSshKey';

  final Future<void> Function(String key) onSubmit;
  final List<String> existingKeys;

  late final FormGroup form = FormGroup({
    'key': FormControl<String>(
      validators: [
        Validators.required,
        Validators.delegate(_isValidKey),
        Validators.delegate(_notDuplicate),
      ],
    ),
  });

  Map<String, dynamic>? _notDuplicate(AbstractControl<dynamic> control) {
    final value = control.value;
    return value is String && existingKeys.contains(value.trim())
        ? {errDuplicateSshKey: true}
        : null;
  }

  Map<String, dynamic>? _isValidKey(AbstractControl<dynamic> control) {
    final value = control.value;
    return value is String && SshValidator.validate(value)
        ? null
        : {errInvalidSshKey: true};
  }

  Future<void> submit() async {
    if (!form.valid) {
      form.markAllAsTouched();
      return;
    }
    await onSubmit((form.control('key').value as String).trim());
  }
}
