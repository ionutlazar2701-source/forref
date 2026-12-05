import 'dart:convert';

import '../semantics/v1_semantic_payload.dart';
import 'sha256_hex.dart';

/// Versioned configuration envelope for a verified execution assignment.
///
/// A missing JSON key is not this document. [participants] and
/// [competitionRules] are null when the supplier did not provide them.
/// An empty list is information that was supplied and is empty.
///
/// Each participant supplies participantId and teamId. name, shirtNumber,
/// and role are present in the canonical and are null when the phone did
/// not have them. This is not a claim that the roster is complete.
const assignmentSchemaV2 = 'forref.assignment.v2';

final class AssignmentParticipantV2 {
  const AssignmentParticipantV2({
    required this.participantId,
    required this.teamId,
    required this.name,
    this.shirtNumber,
    this.role,
  });

  final String participantId;
  final String teamId;
  final String? name;

  /// Null means the phone did not supply a shirt number.
  final int? shirtNumber;

  /// Null means the phone did not supply a role. When set, the wire value
  /// is `starter` or `substitute`.
  final String? role;
}

final class AssignmentEnvelopeV2 {
  const AssignmentEnvelopeV2({
    required this.matchId,
    required this.recipientInstallationId,
    required this.principalId,
    required this.homeTeamId,
    required this.homeName,
    required this.awayTeamId,
    required this.awayName,
    required this.halfDurationMs,
    required this.participants,
    required this.competitionRules,
  });

  final String matchId;
  final String recipientInstallationId;
  final String principalId;
  final String homeTeamId;
  final String homeName;
  final String awayTeamId;
  final String awayName;
  final int halfDurationMs;

  /// Null means the supplier did not provide a roster.
  final List<AssignmentParticipantV2>? participants;

  /// Null means the supplier did not provide competition rules.
  final CompetitionRulesContext? competitionRules;

  String get canonical => canonicalAssignmentEnvelopeV2(this);

  String get contentHash => sha256Hex(canonical);
}

final class AssignmentEnvelopeParse {
  const AssignmentEnvelopeParse.ok(this.document) : reason = '';
  const AssignmentEnvelopeParse.invalid(this.reason) : document = null;

  final AssignmentEnvelopeV2? document;
  final String reason;
}

String canonicalAssignmentEnvelopeV2(AssignmentEnvelopeV2 document) {
  return jsonEncode(<String, Object?>{
    'schema': assignmentSchemaV2,
    'matchId': document.matchId,
    'recipientInstallationId': document.recipientInstallationId,
    'principalId': document.principalId,
    'generation': 1,
    'teams': <String, Object?>{
      'home': <String, Object?>{
        'teamId': document.homeTeamId,
        'name': document.homeName,
      },
      'away': <String, Object?>{
        'teamId': document.awayTeamId,
        'name': document.awayName,
      },
    },
    'participants': document.participants
        ?.map(
          (participant) => <String, Object?>{
            'participantId': participant.participantId,
            'teamId': participant.teamId,
            'name': participant.name,
            'shirtNumber': participant.shirtNumber,
            'role': participant.role,
          },
        )
        .toList(),
    'clock': <String, Object?>{'halfDurationMs': document.halfDurationMs},
    'competitionRules': document.competitionRules == null
        ? null
        : <String, Object?>{
            'rulesetId': document.competitionRules!.rulesetId,
            'additionalPlayingPhase':
                document.competitionRules!.additionalPlayingPhase.wireValue,
            'penaltyShootOutAfterMatchEnd':
                document.competitionRules!.penaltyShootOutAfterMatchEnd,
          },
  });
}

/// The Match Document opts into byte-exact, portable Header validation.
/// Standalone assignment readers retain their original compatibility behavior.
AssignmentEnvelopeParse parseAssignmentEnvelopeV2(
  String raw, {
  bool requirePortableCanonical = false,
}) {
  Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return const AssignmentEnvelopeParse.invalid('schema');
  }
  if (decoded is! Map) return const AssignmentEnvelopeParse.invalid('schema');
  final map = decoded.cast<Object?, Object?>();
  const allowed = {
    'schema',
    'matchId',
    'recipientInstallationId',
    'principalId',
    'generation',
    'teams',
    'participants',
    'clock',
    'competitionRules',
  };
  if (map.length != allowed.length || !map.keys.every(allowed.contains)) {
    return const AssignmentEnvelopeParse.invalid('schema');
  }
  if (map['schema'] != assignmentSchemaV2) {
    return const AssignmentEnvelopeParse.invalid('schema');
  }
  final matchId = _id(map['matchId']);
  if (matchId == null) return const AssignmentEnvelopeParse.invalid('matchId');
  final recipient = map['recipientInstallationId'];
  if (recipient is! String || !_installationUuid.hasMatch(recipient)) {
    return const AssignmentEnvelopeParse.invalid('recipient');
  }
  final principalId = _id(map['principalId']);
  if (principalId == null) {
    return const AssignmentEnvelopeParse.invalid('principalId');
  }
  if (map['generation'] != 1) {
    return const AssignmentEnvelopeParse.invalid('generation');
  }
  final teams = map['teams'];
  if (teams is! Map) return const AssignmentEnvelopeParse.invalid('teams');
  final teamMap = teams.cast<Object?, Object?>();
  if (teamMap.length != 2 ||
      !teamMap.containsKey('home') ||
      !teamMap.containsKey('away')) {
    return const AssignmentEnvelopeParse.invalid('teams');
  }
  final home = _team(teamMap['home']);
  final away = _team(teamMap['away']);
  if (home == null || away == null || home.$1 == away.$1) {
    return const AssignmentEnvelopeParse.invalid('teamId');
  }
  if (!map.containsKey('participants')) {
    return const AssignmentEnvelopeParse.invalid('participants');
  }
  final participants = _participants(map['participants'], home.$1, away.$1);
  if (participants == null && map['participants'] != null) {
    return const AssignmentEnvelopeParse.invalid('participants');
  }
  final clock = map['clock'];
  if (clock is! Map) return const AssignmentEnvelopeParse.invalid('clock');
  final clockMap = clock.cast<Object?, Object?>();
  if (clockMap.length != 1 || !clockMap.containsKey('halfDurationMs')) {
    return const AssignmentEnvelopeParse.invalid('clock');
  }
  final half = clockMap['halfDurationMs'];
  if (half is! int || half <= 0 || half > 0x1fffffffffffff) {
    return const AssignmentEnvelopeParse.invalid('halfDurationMs');
  }
  if (!map.containsKey('competitionRules')) {
    return const AssignmentEnvelopeParse.invalid('competitionRules');
  }
  final rules = _rules(map['competitionRules']);
  if (rules == null && map['competitionRules'] != null) {
    return const AssignmentEnvelopeParse.invalid('competitionRules');
  }
  final document = AssignmentEnvelopeV2(
    matchId: matchId,
    recipientInstallationId: recipient,
    principalId: principalId,
    homeTeamId: home.$1,
    homeName: home.$2,
    awayTeamId: away.$1,
    awayName: away.$2,
    halfDurationMs: half,
    participants: participants,
    competitionRules: rules,
  );
  final expected = canonicalAssignmentEnvelopeV2(document);
  if (requirePortableCanonical
      ? expected != raw || !_portableHeaderStrings(map)
      : expected != raw.trim()) {
    return const AssignmentEnvelopeParse.invalid('canonical');
  }
  return AssignmentEnvelopeParse.ok(document);
}

// Called only after byte equality with the typed v2 encoder; depth and types
// are bounded by that schema. Dart and JS trim U+0085 differently.
bool _portableHeaderStrings(Object? value) {
  if (value is Map) return value.values.every(_portableHeaderStrings);
  if (value is List) return value.every(_portableHeaderStrings);
  if (value is! String) return true;
  if (value.startsWith('\u0085') || value.endsWith('\u0085')) return false;
  for (var i = 0; i < value.length; i++) {
    final unit = value.codeUnitAt(i);
    if (unit >= 0xD800 && unit <= 0xDBFF) {
      if (++i == value.length) return false;
      final next = value.codeUnitAt(i);
      if (next < 0xDC00 || next > 0xDFFF) return false;
    } else if (unit >= 0xDC00 && unit <= 0xDFFF) {
      return false;
    }
  }
  return true;
}

final _installationUuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

String? _id(Object? value) {
  if (value is! String || value.isEmpty || value.length > 128) return null;
  if (value.contains(RegExp(r'[\u0000-\u001f]')) || value != value.trim()) {
    return null;
  }
  return value;
}

(String, String)? _team(Object? value) {
  if (value is! Map) return null;
  final map = value.cast<Object?, Object?>();
  if (map.length != 2 ||
      !map.containsKey('teamId') ||
      !map.containsKey('name')) {
    return null;
  }
  final teamId = _id(map['teamId']);
  final name = map['name'];
  if (teamId == null) return null;
  final upper = teamId.toUpperCase();
  if (upper == 'HOME' || upper == 'AWAY') return null;
  if (name is! String ||
      name.isEmpty ||
      name.length > 80 ||
      name != name.trim()) {
    return null;
  }
  return (teamId, name);
}

List<AssignmentParticipantV2>? _participants(
  Object? value,
  String homeTeamId,
  String awayTeamId,
) {
  if (value == null) return null;
  if (value is! List) return null;
  final participants = <AssignmentParticipantV2>[];
  final seen = <String>{};
  for (final item in value) {
    if (item is! Map) return null;
    final map = item.cast<Object?, Object?>();
    const keys = {'participantId', 'teamId', 'name', 'shirtNumber', 'role'};
    if (map.length != keys.length || !map.keys.every(keys.contains)) {
      return null;
    }
    final participantId = _id(map['participantId']);
    final teamId = _id(map['teamId']);
    if (participantId == null || teamId == null) return null;
    if (teamId != homeTeamId && teamId != awayTeamId) return null;
    final name = map['name'];
    if (name != null &&
        (name is! String ||
            name.isEmpty ||
            name.length > 80 ||
            name != name.trim())) {
      return null;
    }
    final shirt = map['shirtNumber'];
    if (shirt != null && (shirt is! int || shirt < 1 || shirt > 99)) {
      return null;
    }
    final role = map['role'];
    if (role != null && role != 'starter' && role != 'substitute') {
      return null;
    }
    if (!seen.add(participantId)) return null;
    participants.add(
      AssignmentParticipantV2(
        participantId: participantId,
        teamId: teamId,
        name: name as String?,
        shirtNumber: shirt as int?,
        role: role as String?,
      ),
    );
  }
  return participants;
}

CompetitionRulesContext? _rules(Object? value) {
  if (value == null) return null;
  if (value is! Map) return null;
  final map = value.cast<Object?, Object?>();
  const keys = {
    'rulesetId',
    'additionalPlayingPhase',
    'penaltyShootOutAfterMatchEnd',
  };
  if (map.length != keys.length || !map.keys.every(keys.contains)) return null;
  final rulesetId = _id(map['rulesetId']);
  final phase = map['additionalPlayingPhase'];
  final kicks = map['penaltyShootOutAfterMatchEnd'];
  if (rulesetId == null || phase is! String || kicks is! bool) return null;
  final parsed = AdditionalPlayingPhaseDispositionWire.parseWire(phase);
  if (parsed == null) return null;
  return CompetitionRulesContext(
    rulesetId: rulesetId,
    additionalPlayingPhase: parsed,
    penaltyShootOutAfterMatchEnd: kicks,
  );
}
