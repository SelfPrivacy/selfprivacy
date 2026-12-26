import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selfprivacy/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Startup stops when secure storage is unavailable', (
    final tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (final call) async => '.',
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (final call) async => throw PlatformException(
        code: 'unavailable',
        message: 'Keychain unavailable',
      ),
    );
    app.main();
    await tester.pumpAndSettle();
    expect(find.text('Error: Keychain unavailable'), findsOneWidget);
  });
}
