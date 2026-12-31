import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../l10n/app_localizations.dart';
import '../../routing/app_router.dart';

/// Both entry points use the existing configuration boundary and setup page.
Future<bool> openNewMatchSetup(BuildContext context) async {
  try {
    final draft =
        await AppScope.of(context).database.createMatchDraft(DateTime.now());
    if (!context.mounted) return false;
    await Navigator.of(context)
        .pushNamed(AppRouter.matchSetup, arguments: draft.matchId);
    return true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context).matchSaveFailed),
      ));
    }
    return false;
  }
}
