import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/features/settings/watch_provision_debug_section.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:referee_phone/l10n/app_localizations.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scope = AppScope.of(context);
    final locale = scope.locale;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        children: [
          ListTile(title: Text(l10n.language)),
          ListTile(
            title: Text(l10n.english),
            onTap: () => locale.value = const Locale('en'),
          ),
          ListTile(
            title: Text(l10n.romanian),
            onTap: () => locale.value = const Locale('ro'),
          ),
          if (scope.storageRoot case final root?)
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: Text(l10n.matchProfileName),
              onTap: () => _editName(context, PreparationLibrary(root)),
            ),
          if (kDebugMode) const WatchProvisionDebugSection(),
        ],
      ),
    );
  }

  Future<void> _editName(
      BuildContext context, PreparationLibrary library) async {
    final l10n = AppLocalizations.of(context);
    try {
      var name = library.readProfile() ?? '';
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.matchSetProfile),
          content: TextFormField(
            initialValue: name,
            maxLength: 80,
            decoration: InputDecoration(labelText: l10n.matchProfileName),
            onChanged: (value) => name = value.trim(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.back),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, name),
              child: Text(MaterialLocalizations.of(context).okButtonLabel),
            ),
          ],
        ),
      );
      if (result != null) library.saveProfile(result);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.matchSaveFailed)));
      }
    }
  }
}
