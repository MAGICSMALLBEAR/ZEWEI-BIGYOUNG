import 'dart:convert';
import 'package:flutter/services.dart';

abstract class CredentialStore {
  Future<Map<String, String>> read();
  Future<void> write(Map<String, String> values);
}

/// Android Keystore、iOS Keychain、Windows Credential Manager。
class PlatformCredentialStore implements CredentialStore {
  static const channel = MethodChannel('tw.dageng.ziwei/secrets');
  @override
  Future<Map<String, String>> read() async {
    final raw = await channel.invokeMethod<String>('read');
    return raw == null || raw.isEmpty
        ? {}
        : Map<String, String>.from(jsonDecode(raw) as Map);
  }

  @override
  Future<void> write(Map<String, String> values) async {
    await channel.invokeMethod<void>('write', {'value': jsonEncode(values)});
  }
}
