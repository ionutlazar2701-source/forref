import 'package:forref_match_core/forref_match_core.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';

/// Consultation only. Never include these values in assignment or document bytes.
Future<Map<String, Object?>?> watchMatchPresentation(
  LocalMatchDatabase? database,
  String headerCanonical,
) async {
  if (database == null) return null;
  try {
    final header = parseAssignmentEnvelopeV2(headerCanonical).document;
    if (header == null) return null;
    final snapshot = await database.readPreparationSnapshot(header.matchId);
    if (snapshot == null) return null;
    final match = snapshot.match;
    final prep = snapshot.preparation;
    if (match.teams.home.teamId != header.homeTeamId ||
        match.teams.away.teamId != header.awayTeamId ||
        match.teams.home.name?.trim() != header.homeName.trim() ||
        match.teams.away.name?.trim() != header.awayName.trim()) {
      return null;
    }
    Map<String, String?> kit(TeamKit value) => {
          'abbreviation': value.abbreviation?.trim(),
          'primary': value.primary,
          'secondary': value.secondary,
        };
    return {
      'matchId': header.matchId,
      'assignmentHash': header.contentHash,
      'date': match.date.split('T').first,
      'kickoffMinutes': prep?.kickoffMinutes,
      'home': kit(prep?.homeKit ?? emptyKit),
      'away': kit(prep?.awayKit ?? emptyKit),
    };
  } on Object {
    // An unavailable optional snapshot cannot invalidate an issued match.
    return null;
  }
}
