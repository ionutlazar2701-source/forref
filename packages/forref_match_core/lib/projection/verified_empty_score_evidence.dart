import 'dart:convert';

import '../authority_root.dart';
import '../match_authority_mode.dart';
import '../match_team.dart';
import '../provision/assignment_envelope_v2.dart';
import '../provision/sha256_hex.dart';
import 'score_completeness_proof.dart';

const _schema = 'forref.empty-match-memory.v1';

/// Score evidence for an independently verified empty Match Memory.
///
/// The storage adapter supplies a current, coherent read of the verified
/// assignment and empty frontier. An absent, uncertain or superseded read must
/// supply no evidence. Matching bytes validate the binding, but cannot prove
/// that storage retained every record.
final class VerifiedEmptyScoreEvidence {
  const VerifiedEmptyScoreEvidence._({
    required this.root,
    required this.homeTeamId,
    required this.awayTeamId,
  });

  final GenerationOneAuthorityRoot root;
  final MatchTeamId homeTeamId;
  final MatchTeamId awayTeamId;

  /// Checks the exact MM-01 pair against the already verified assignment hash.
  static VerifiedEmptyScoreEvidence? verify({
    required String assignmentCanonical,
    required String verifiedAssignmentHash,
    required String memoryWitness,
    required String emptyFrontier,
  }) {
    final assignment = parseAssignmentEnvelopeV2(assignmentCanonical).document;
    if (assignment == null ||
        assignment.canonical != assignmentCanonical ||
        assignment.contentHash != verifiedAssignmentHash) {
      return null;
    }
    final root = GenerationOneAuthorityRoot(
      matchId: assignment.matchId,
      principalId: assignment.principalId,
      deviceId: assignment.recipientInstallationId,
    );
    final expected = _asciiJson({
      'schema': _schema,
      'identity': {
        'matchId': root.matchId,
        'assignmentHash': verifiedAssignmentHash,
        'writerInstallationId': root.deviceId,
        'principalId': root.principalId,
        'generation': root.generation,
      },
      'frontier': {'originSequence': 0, 'recordCount': 0},
    });
    if (emptyFrontier != expected ||
        memoryWitness !=
            _asciiJson({'schema': _schema, 'memoryId': sha256Hex(expected)})) {
      return null;
    }

    return VerifiedEmptyScoreEvidence._(
      root: root,
      homeTeamId: MatchTeamId(assignment.homeTeamId),
      awayTeamId: MatchTeamId(assignment.awayTeamId),
    );
  }

  /// Refuses a contradiction when the caller also supplies history proof.
  bool agreesWith(ScoreCompletenessProof proof) {
    if (proof.matchAuthorityMode != MatchAuthorityMode.matchMemory ||
        proof.generationOneRoot != root) {
      return false;
    }
    final teamIds = {
      for (final binding in proof.teamBindings)
        if (binding.matchId == root.matchId) binding.teamId,
    };
    return teamIds.length == 2 &&
        teamIds.contains(homeTeamId) &&
        teamIds.contains(awayTeamId);
  }
}

// MM-01 uses ASCII JSON, including one escape per non-ASCII UTF-16 code unit.
String _asciiJson(Map<String, Object?> value) {
  return jsonEncode(value).replaceAllMapped(
    RegExp(r'[^\x00-\x7f]'),
    (match) =>
        '\\u${match[0]!.codeUnitAt(0).toRadixString(16).padLeft(4, '0')}',
  );
}
