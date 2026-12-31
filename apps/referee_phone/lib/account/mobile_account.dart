import 'dart:io';

import 'package:flutter/foundation.dart';

import 'account_store.dart';

class MobileAccount extends ChangeNotifier {
  MobileAccount(Directory? root)
      : store = root == null ? null : AccountStore(root) {
    try {
      presentation = store?.readPresentation() ?? const MobilePresentation();
    } on Exception {
      preferencesUnreadable = true;
    }
  }

  final AccountStore? store;
  MobilePresentation presentation = const MobilePresentation();
  bool preferencesUnreadable = false;

  bool update(MobilePresentation updated) {
    if (store?.savePresentation(updated) != true) return false;
    presentation = updated;
    preferencesUnreadable = false;
    notifyListeners();
    return true;
  }
}
