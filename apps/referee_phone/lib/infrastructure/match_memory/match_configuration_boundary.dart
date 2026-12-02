import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/configuration_frozen.dart';
import 'package:referee_phone/officiate/watch_provision_debug_bridge.dart';

export 'package:referee_phone/infrastructure/match_memory/configuration_frozen.dart';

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
    database.bindConfigurationCommit(commitMatch);
    rulesStore.bindConfigurationCommit(commitRules);
    store.observeConfiguration = _observeStored;
  }

  Future<void> commitMatch(Match match, Future<void> Function() persist) async {
    final result = await store.commitConfigurationChange(
      matchId: match.matchId,
      propose: (stage) => _propose(match, stage, rulesOverride: null),
      apply: persist,
    );
    if (result is ConfigurationChangeRefused) {
      throw ConfigurationFrozen(result.reason);
    }
  }

  Future<void> commitRules(
    String matchId,
    CompetitionRulesContext rules,
    bool ensureOnly,
    Future<void> Function() persist,
  ) async {
    final result = await store.commitConfigurationChange(
      matchId: matchId,
      propose: (stage) async {
        final match = await database.getMatch(matchId);
        final snapshot = await rulesStore.readFileSnapshot();
        if (snapshot is RulesFileUncertain) return _uncertain(match, stage);
        if (_protectedRulesMissing(snapshot)) return _uncertain(match, stage);
        final evidence = await rulesStore.readEvidence(matchId);
        if (evidence is CompetitionRulesUncertain) {
          return _uncertain(match, stage);
        }
        final stored =
            evidence is CompetitionRulesFound ? evidence.rules : null;
        final next = ensureOnly ? (stored ?? rules) : rules;
        return _observation(
          match,
          stage,
          next,
          rulesExplicit: evidence is CompetitionRulesFound,
        );
      },
      apply: persist,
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
    final evidence = await rulesStore.readEvidence(matchId);
    if (evidence is CompetitionRulesUncertain) return _uncertain(match, stage);
    if (evidence is CompetitionRulesFound) {
      return _observation(match, stage, evidence.rules, rulesExplicit: true);
    }
    return _observation(
      match,
      stage,
      MatchCompetitionRulesStore.unresolvedDefault,
    );
  }

  bool _protectedRulesMissing(RulesFileSnapshot snapshot) {
    final protected = store.explicitConfigurationBindings();
    if (protected.isEmpty) return false;
    if (snapshot is! RulesFileReady) return true;
    for (final binding in protected) {
      final stored = snapshot.rules[binding.matchId];
      if (stored == null) return true;
      if (rulesStore.fingerprintFor(stored) != binding.rulesFingerprint) {
        return true;
      }
    }
    return false;
  }

  Future<WatchConfigurationObservation> _propose(
    Match match,
    WatchProvisionPhoneStage? stage, {
    required CompetitionRulesContext? rulesOverride,
  }) async {
    final evidence = await rulesStore.readEvidence(match.matchId);
    if (evidence is CompetitionRulesUncertain) return _uncertain(match, stage);
    if (evidence is CompetitionRulesFound) {
      final rules = rulesOverride ?? evidence.rules;
      return _observation(match, stage, rules, rulesExplicit: true);
    }
    final rules = rulesOverride ?? MatchCompetitionRulesStore.unresolvedDefault;
    return _observation(match, stage, rules);
  }

  WatchConfigurationObservation _uncertain(
    Match? match,
    WatchProvisionPhoneStage? stage,
  ) {
    return WatchConfigurationObservation(
      contentHash: _contentHash(match, stage),
      rulesFingerprint: '',
      rulesEvidenceAvailable: false,
    );
  }

  String? _contentHash(Match? match, WatchProvisionPhoneStage? stage) {
    if (match == null || stage == null) return null;
    return documentForSavedMatch(
      match: match,
      principalId: stage.principalId,
      installationId: stage.writerDeviceId,
    )?.contentHash;
  }

  WatchConfigurationObservation _observation(
    Match? match,
    WatchProvisionPhoneStage? stage,
    CompetitionRulesContext rules, {
    bool rulesExplicit = false,
  }) {
    return WatchConfigurationObservation(
      contentHash: _contentHash(match, stage),
      rulesFingerprint: rulesStore.fingerprintFor(rules),
      rulesExplicit: rulesExplicit,
    );
  }
}
