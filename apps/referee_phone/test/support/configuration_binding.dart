import 'dart:io';

import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/match_configuration_boundary.dart';

/// Production wiring: every match and rules write enters the boundary.
void bindAppConfiguration({
  required LocalMatchDatabase database,
  required SqliteDurableMatchStore store,
  required MatchCompetitionRulesStore rulesStore,
}) {
  MatchConfigurationBoundary(
    database: database,
    store: store,
    rulesStore: rulesStore,
  ).bind();
}

/// Storage-unit tests have no authority store. The one-shot persist still
/// writes only the match passed to that call.
void bindStorageOnlyMatchWrites(LocalMatchDatabase database) {
  database.bindConfigurationCommit((match, persist) => persist());
}

MatchCompetitionRulesStore storageOnlyRules(Directory directory) {
  final store = MatchCompetitionRulesStore(directory);
  store.bindConfigurationCommit(
    (matchId, rules, ensureOnly, persist) => persist(),
  );
  return store;
}

void bindStorageOnlyRules(MatchCompetitionRulesStore store) {
  store.bindConfigurationCommit(
    (matchId, rules, ensureOnly, persist) => persist(),
  );
}
