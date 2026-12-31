import 'package:flutter/services.dart';

class AccountPlatform {
  const AccountPlatform();

  static const _channel = MethodChannel('forref.mobile/account');

  Future<Map<String, Object?>?> inspect() async {
    try {
      return await _channel.invokeMapMethod<String, Object?>('inspect');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<bool> openSettings() => _action('openSettings');
  Future<bool> shareDiagnostics(String report) =>
      _action('shareDiagnostics', {'report': report});

  Future<bool> _action(String method, [Map<String, String>? args]) async {
    try {
      return await _channel.invokeMethod<bool>(method, args) == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
