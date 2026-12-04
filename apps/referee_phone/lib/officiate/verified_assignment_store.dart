import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';

/// One durable assignment per match, written before any export.
///
/// A lost acknowledgement reads this file again. It does not insert another
/// assignment. A different recipient or a different canonical is refused.
final class VerifiedAssignmentStore {
  VerifiedAssignmentStore(this.root);

  /// One file per match. A corrupt file refuses only that match.
  static String fileNameFor(String matchId) =>
      'forref_verified_assignment_v2.$matchId.txt';

  final Directory root;

  /// Test hook. When set, the temporary file is written and the primary
  /// file is left unpublished. A later commit of the same canonical publishes it.
  bool failBeforeRenameForTest = false;

  AssignmentCommit commit(AssignmentEnvelopeV2 envelope) {
    final canonical = envelope.canonical;
    final parsed = parseAssignmentEnvelopeV2(canonical).document;
    if (parsed == null ||
        parsed.matchId != envelope.matchId ||
        parsed.contentHash != envelope.contentHash) {
      return const AssignmentRefused('assignment');
    }
    final existing = _read(envelope.matchId);
    if (existing == null) {
      return const AssignmentRefused('assignment-unreadable');
    }
    if (existing != _missing) {
      if (existing.canonical == canonical) return AssignmentReplayed(existing);
      if (existing.recipientInstallationId !=
          envelope.recipientInstallationId) {
        return const AssignmentRefused('recipient');
      }
      return const AssignmentRefused('conflict');
    }
    final stored = StoredAssignment(
      matchId: envelope.matchId,
      recipientInstallationId: envelope.recipientInstallationId,
      canonical: canonical,
      contentHash: envelope.contentHash,
    );
    if (!_write(stored)) return const AssignmentRefused('assignment-readback');
    final readBack = find(envelope.matchId);
    if (readBack == null || readBack.canonical != canonical) {
      return const AssignmentRefused('assignment-readback');
    }
    return AssignmentCommitted(readBack);
  }

  StoredAssignment? find(String matchId) {
    final read = _read(matchId);
    if (read == null || identical(read, _missing)) return null;
    return read;
  }

  /// Absent, unreadable, and a parsed assignment stay distinct.
  /// A missing file is not reported as a readable v1 configuration.
  AssignmentEvidence readEvidence(String matchId) {
    final read = _read(matchId);
    if (identical(read, _missing)) return const AssignmentEvidenceAbsent();
    if (read == null) return const AssignmentEvidenceUnreadable();
    return AssignmentEvidenceReady(read);
  }

  int get length {
    if (!root.existsSync()) return 0;
    return root
        .listSync()
        .whereType<File>()
        .where((file) => _matchIdOf(file.path) != null)
        .length;
  }

  StoredAssignment? _read(String matchId) {
    final file = File('${root.path}/${fileNameFor(matchId)}');
    if (!file.existsSync()) return _missing;
    try {
      final canonical = file.readAsStringSync();
      final document = parseAssignmentEnvelopeV2(canonical).document;
      if (document == null || document.matchId != matchId) return null;
      return StoredAssignment(
        matchId: document.matchId,
        recipientInstallationId: document.recipientInstallationId,
        canonical: document.canonical,
        contentHash: document.contentHash,
      );
    } on Object {
      return null;
    }
  }

  bool _write(StoredAssignment stored) {
    final file = File('${root.path}/${fileNameFor(stored.matchId)}');
    final temporary = File('${file.path}.tmp');
    try {
      temporary.writeAsStringSync(stored.canonical, flush: true);
      if (temporary.readAsStringSync() != stored.canonical) return false;
      if (failBeforeRenameForTest) return false;
      temporary.renameSync(file.path);
      return file.readAsStringSync() == stored.canonical;
    } on Object {
      return false;
    }
  }

  String? _matchIdOf(String path) {
    final name = path.split(Platform.pathSeparator).last;
    const prefix = 'forref_verified_assignment_v2.';
    const suffix = '.txt';
    if (!name.startsWith(prefix) || !name.endsWith(suffix)) return null;
    if (name.endsWith('.txt.tmp')) return null;
    return name.substring(prefix.length, name.length - suffix.length);
  }
}

const _missing = StoredAssignment(
  matchId: '',
  recipientInstallationId: '',
  canonical: '',
  contentHash: '',
);

final class StoredAssignment {
  const StoredAssignment({
    required this.matchId,
    required this.recipientInstallationId,
    required this.canonical,
    required this.contentHash,
  });

  final String matchId;
  final String recipientInstallationId;
  final String canonical;
  final String contentHash;
}

sealed class AssignmentEvidence {
  const AssignmentEvidence();
}

final class AssignmentEvidenceAbsent extends AssignmentEvidence {
  const AssignmentEvidenceAbsent();
}

final class AssignmentEvidenceUnreadable extends AssignmentEvidence {
  const AssignmentEvidenceUnreadable();
}

final class AssignmentEvidenceReady extends AssignmentEvidence {
  const AssignmentEvidenceReady(this.stored);
  final StoredAssignment stored;
}

sealed class AssignmentCommit {
  const AssignmentCommit();
}

final class AssignmentCommitted extends AssignmentCommit {
  const AssignmentCommitted(this.stored);
  final StoredAssignment stored;
}

final class AssignmentReplayed extends AssignmentCommit {
  const AssignmentReplayed(this.stored);
  final StoredAssignment stored;
}

final class AssignmentRefused extends AssignmentCommit {
  const AssignmentRefused(this.reason);
  final String reason;
}

/// Builds the envelope from what FMobile already holds.
///
/// Squads on [match] are supplied information, including an empty squad.
///
/// participantId and teamId are taken from the squad. name, shirtNumber, and
/// role are copied only when the player has them; otherwise the canonical
/// carries null. A null field is unavailable, not a complete roster.
/// Competition rules are null when the rules file has no row for the match.
/// An unreadable rules file is [AssignmentSupplyRefused], not a default.
AssignmentSupply assignmentEnvelopeForMatch({
  required Match match,
  required String principalId,
  required String recipientInstallationId,
  required CompetitionRulesEvidence rules,
}) {
  if (rules is CompetitionRulesUncertain) {
    return const AssignmentSupplyRefused('rules');
  }
  final homeName = match.teams.home.name;
  final awayName = match.teams.away.name;
  final homeId = match.teams.home.teamId;
  final awayId = match.teams.away.teamId;
  if (homeName == null ||
      awayName == null ||
      homeName.isEmpty ||
      awayName.isEmpty ||
      homeId.isEmpty ||
      awayId.isEmpty ||
      homeId == awayId) {
    return const AssignmentSupplyRefused('invalid');
  }
  final participants = <AssignmentParticipantV2>[
    for (final player in match.squads.home.players)
      AssignmentParticipantV2(
        participantId: player.playerId,
        teamId: homeId,
        name: player.name,
        shirtNumber: player.shirtNumber,
        role: player.role?.jsonValue,
      ),
    for (final player in match.squads.away.players)
      AssignmentParticipantV2(
        participantId: player.playerId,
        teamId: awayId,
        name: player.name,
        shirtNumber: player.shirtNumber,
        role: player.role?.jsonValue,
      ),
  ];
  final envelope = AssignmentEnvelopeV2(
    matchId: match.matchId,
    recipientInstallationId: recipientInstallationId,
    principalId: principalId,
    homeTeamId: homeId,
    homeName: homeName,
    awayTeamId: awayId,
    awayName: awayName,
    halfDurationMs: match.settings.halfDurationSeconds * 1000,
    participants: participants,
    competitionRules: rules is CompetitionRulesFound ? rules.rules : null,
  );
  if (parseAssignmentEnvelopeV2(envelope.canonical).document == null) {
    return const AssignmentSupplyRefused('invalid');
  }
  return AssignmentSupplied(envelope);
}

sealed class AssignmentSupply {
  const AssignmentSupply();
}

final class AssignmentSupplied extends AssignmentSupply {
  const AssignmentSupplied(this.envelope);
  final AssignmentEnvelopeV2 envelope;
}

final class AssignmentSupplyRefused extends AssignmentSupply {
  const AssignmentSupplyRefused(this.reason);
  final String reason;
}
