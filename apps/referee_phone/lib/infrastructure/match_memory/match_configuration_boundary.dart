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
        final evidence = await rulesStore.readEvidence(matchId);
        if (evidence is CompetitionRulesUncertain) {
          return _uncertain(await database.getMatch(matchId), stage);
        }
        final stored =
            evidence is CompetitionRulesFound ? evidence.rules : null;
        final next = ensureOnly ? (stored ?? rules) : rules;
        final match = await database.getMatch(matchId);
        return _observation(match, stage, next);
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
    final rules = evidence is CompetitionRulesFound
        ? evidence.rules
        : MatchCompetitionRulesStore.unresolvedDefault;
    return _observation(match, stage, rules);
  }

  Future<WatchConfigurationObservation> _propose(
    Match match,
    WatchProvisionPhoneStage? stage, {
    required CompetitionRulesContext? rulesOverride,
  }) async {
    final evidence = await rulesStore.readEvidence(match.matchId);
    if (evidence is CompetitionRulesUncertain) return _uncertain(match, stage);
    final stored = evidence is CompetitionRulesFound ? evidence.rules : null;
    final rules =
        rulesOverride ?? stored ?? MatchCompetitionRulesStore.unresolvedDefault;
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
    CompetitionRulesContext rules,
  ) {
    return WatchConfigurationObservation(
      contentHash: _contentHash(match, stage),
      rulesFingerprint: rulesStore.fingerprintFor(rules),
    );
  }
}
