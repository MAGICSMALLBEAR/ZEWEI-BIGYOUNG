import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    String? credentials;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('tw.dageng.ziwei/secrets'), (call) async {
      if (call.method == 'read') return credentials;
      if (call.method == 'write') {
        credentials = (call.arguments as Map)['value'] as String;
        return null;
      }
      throw MissingPluginException();
    });
  });
  await testMain();
}
