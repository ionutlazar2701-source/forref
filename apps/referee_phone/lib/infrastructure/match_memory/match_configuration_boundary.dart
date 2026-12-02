import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/officiate/watch_provision_debug_bridge.dart';

/// A configuration write disagreed with the authority or provision rows.
final class ConfigurationFrozen implements Exception {
  ConfigurationFrozen(this.reason);

  final String reason;

  @override
  String toString() => 'ConfigurationFrozen($reason)';
}

/// Puts Drift matches and competition rules on the Match Memory writer lock.
///
/// The immediate transaction reads the authority root, the provision stage,
/// and the configuration binding before the other store is allowed to change.
final class MatchConfigurationBoundary {
  MatchConfigurationBoundary({
    required this.database,
    required this.store,
    required this.rulesStore,
  });

  final LocalMatchDatabase database;
  final SqliteDurableMatchStore store;
  final MatchCompetitionRulesStore rulesStore;

  void bind() {
    database.configurationCommit = commitMatch;
    rulesStore.configurationCommit = commitRules;
    store.observeConfiguration = _observeStored;
  }

  Future<void> commitMatch(Match match) async {
    final result = await store.commitConfigurationChange(
      matchId: match.matchId,
      propose: (stage) => _propose(match, stage, rulesOverride: null),
      apply: () => database.duringConfigurationPermit(
        () => database.upsertMatch(match),
      ),
    );
    if (result is ConfigurationChangeRefused) {
      throw ConfigurationFrozen(result.reason);
    }
  }

  Future<void> commitRules(
    String matchId,
    CompetitionRulesContext rules, {
    required bool ensureOnly,
  }) async {
    final result = await store.commitConfigurationChange(
      matchId: matchId,
      propose: (stage) async {
        final stored = await rulesStore.storedForMatch(matchId);
        final next = ensureOnly ? (stored ?? rules) : rules;
        final match = await database.getMatch(matchId);
        return _observation(match, stage, next);
      },
      apply: () => rulesStore.duringConfigurationPermit(() {
        if (ensureOnly) return rulesStore.ensureForMatch(matchId);
        return rulesStore.saveForMatch(matchId, rules);
      }),
    );
    if (result is ConfigurationChangeRefused) {
      throw ConfigurationFrozen(result.reason);
    }
  }

  Future<WatchConfigurationObservation> _observeStored(
    String matchId,
    WatchProvisionPhoneStage stage,
  ) async {
    final match = await database.getMatch(matchId);
    final stored = await rulesStore.storedForMatch(matchId);
    final rules = stored ?? MatchCompetitionRulesStore.unresolvedDefault;
    return _observation(match, stage, rules);
  }

  Future<WatchConfigurationObservation> _propose(
    Match match,
    WatchProvisionPhoneStage? stage, {
    required CompetitionRulesContext? rulesOverride,
  }) async {
    final stored = await rulesStore.storedForMatch(match.matchId);
    final rules =
        rulesOverride ?? stored ?? MatchCompetitionRulesStore.unresolvedDefault;
    return _observation(match, stage, rules);
  }

  WatchConfigurationObservation _observation(
    Match? match,
    WatchProvisionPhoneStage? stage,
    CompetitionRulesContext rules,
  ) {
    String? hash;
    if (match != null && stage != null) {
      hash = documentForSavedMatch(
        match: match,
        principalId: stage.principalId,
        installationId: stage.writerDeviceId,
      )?.contentHash;
    }
    return WatchConfigurationObservation(
      contentHash: hash,
      rulesFingerprint: rulesStore.fingerprintFor(rules),
    );
  }
}
