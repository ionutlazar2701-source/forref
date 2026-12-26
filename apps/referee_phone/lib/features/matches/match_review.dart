import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart' as core;
import 'package:match_core/match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/identity/phone_capture_identity.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:referee_phone/l10n/app_localizations.dart';
import 'package:referee_phone/l10n/match_labels.dart';
import 'package:referee_phone/officiate/watch_transfer_registry.dart';

import '../../officiate/watch_match_report.dart';
import '../performance/performance_match_events.dart';
import '../performance/performance_projection.dart';

enum MatchTransferStatus {
  unconfirmed,
  offered,
  issued,
  stored,
  legacyReceipt,
  uncertain
}

enum ReviewEventKind { goal, yellow, red, substitution, incident, lifecycle }

typedef ReviewEvent = ({
  ReviewEventKind kind,
  String? teamId,
  int? minute,
  core.V1SemanticTypeCode? transition,
  List<String> details,
  WatchEvent? watch,
  bool secondCaution,
  bool incomplete,
});

class MatchReview {
  const MatchReview({
    required this.match,
    required this.preparation,
    required this.rules,
    required this.transfer,
    required this.canEdit,
    required this.rehearsal,
    this.watch,
    required this.events,
    required this.officialHistory,
    required this.uncertainHistory,
    required this.temporal,
    required this.abandoned,
    required this.finalScore,
    required this.hasDocumentScope,
    this.committedStart = false,
    this.recordConflict = false,
    this.activeScore,
    this.teamStatistics = const {},
    this.eventStatistics = const {},
    this.latestRecordedAt,
  });

  final Match match;
  final MatchPreparation? preparation;
  final CompetitionRulesEvidence rules;
  final MatchTransferStatus transfer;
  final bool canEdit;
  final bool rehearsal;
  final WatchMatchReport? watch;
  bool get usesWatch => watch != null && !officialHistory && !uncertainHistory;
  WatchScore? get displayScore =>
      usesWatch && !watch!.interrupted ? watch!.score : finalScore;
  final List<ReviewEvent> events;
  final bool officialHistory;
  final bool uncertainHistory;
  final core.TemporalMatchProjection temporal;
  final bool abandoned;
  final (int, int)? finalScore;
  final bool hasDocumentScope;
  final bool committedStart;
  final bool recordConflict;
  final (int, int)? activeScore;
  final DateTime? latestRecordedAt;
  final Map<String, Map<EventCategory, EventEvidence>> teamStatistics;
  final Map<EventCategory, EventEvidence> eventStatistics;

  bool get hasRecordedParticipation =>
      usesWatch ||
      hasMatchParticipation(match,
          hasDocumentScope: hasDocumentScope,
          committedStart: committedStart,
          hasOfficialHistory: officialHistory || uncertainHistory);

  bool get isRecorded =>
      officialHistory ||
      rehearsal ||
      match.events.isNotEmpty ||
      match.status != MatchStatus.setup && match.status != MatchStatus.ready;
  bool get prepared => preparation?.confirmed ?? false;

  static Future<
      ({
        List<core.MatchRecord> records,
        core.MatchProjectionState projection
      })?> readHistory(
          AppScope scope, Match match) async =>
      scope.matchApplication?.readProjectedHistory(
        matchId: match.matchId,
        evaluatedAuthorityGeneration:
            PhoneCaptureIdentity.initialAuthorityGeneration,
        homeTeamId: core.MatchTeamId(match.teams.home.teamId),
        awayTeamId: core.MatchTeamId(match.teams.away.teamId),
      );

  static Future<MatchReview?> detail(AppScope scope, String id) async {
    final entry = await scope.database.readForReview(id);
    return entry == null
        ? null
        : _load(scope, entry.match, details: true, entry: entry);
  }

  static Future<MatchReview> load(
    AppScope scope,
    Match match, {
    bool details = false,
    MatchListEntry? entry,
  }) async {
    if (entry != null && (details || !identical(entry.match, match))) {
      throw ArgumentError('List evidence only applies to its own summary');
    }
    return _load(scope, match, details: details, entry: entry);
  }

  static Future<MatchReview> _load(
    AppScope scope,
    Match match, {
    required bool details,
    required MatchListEntry? entry,
  }) async {
    final db = scope.database;
    final id = match.matchId;
    final preparation =
        entry == null ? await db.readPreparation(id) : entry.preparation;
    final hasDocumentScope = entry == null
        ? await db.hasMatchDocumentScope(id)
        : entry.hasDocumentScope;
    core.MatchDocumentV1? issued;
    var transfer = MatchTransferStatus.unconfirmed;
    try {
      issued = entry == null
          ? await db.readIssuedMatchDocument(id)
          : entry.issuance?.document;
      if (scope.sync.hasActiveDocumentOffer(id)) {
        transfer = MatchTransferStatus.offered;
      } else if (issued != null) {
        transfer = scope.sync.hasDocumentStorageReport(
                id, issued.documentHash, issued.genesis.writerInstallationId)
            ? MatchTransferStatus.stored
            : MatchTransferStatus.issued;
      } else if (!hasDocumentScope && scope.storageRoot != null) {
        final registry = WatchTransferRegistry(
          File('${scope.storageRoot!.path}/${WatchTransferRegistry.fileName}'),
        );
        final evidence = registry.resolveUnique(id);
        if (evidence is WatchTransferUnique &&
            evidence.entry.phase == 'verified') {
          transfer = MatchTransferStatus.legacyReceipt;
        } else if (evidence is WatchTransferUnreadable ||
            evidence is WatchTransferAmbiguous) {
          transfer = MatchTransferStatus.uncertain;
        }
      }
    } catch (_) {
      transfer = MatchTransferStatus.uncertain;
    }

    var officialHistory = false;
    var uncertainHistory = false;
    var temporal = core.TemporalMatchProjection.empty;
    var abandoned = false;
    var committedStart = false;
    var recordConflict = false;
    DateTime? latestRecordedAt;
    (int, int)? activeScore;
    (int, int)? finalScore;
    final events = <ReviewEvent>[];
    final teamStatistics = <String, Map<EventCategory, EventEvidence>>{};
    Map<EventCategory, EventEvidence> eventStatistics = const {};
    final boundary = scope.matchApplication;
    if (boundary != null) {
      try {
        final home = core.MatchTeamId(match.teams.home.teamId);
        final away = core.MatchTeamId(match.teams.away.teamId);
        final history = (await readHistory(scope, match))!;
        officialHistory = history.records.isNotEmpty;
        if (officialHistory) {
          final projection = history.projection;
          temporal = core.TemporalMatchProjection.derive(
            projection: projection,
            records: history.records,
          );
          uncertainHistory =
              projection.trustFor(core.ProjectionFacet.temporal) !=
                  core.ProjectionTrust.trusted;
          abandoned = temporal.matchStarted &&
              history.records.any(
                (record) => core.isTemporalTransition(
                  record,
                  core.V1SemanticTypeCode.matchAbandoned,
                ),
              );
          committedStart = history.records.any((record) =>
              core.isTemporalTransition(
                  record, core.V1SemanticTypeCode.matchStarted));
          uncertainHistory = uncertainHistory || !committedStart;
          recordConflict = projection.scoreProjection is core.ScoreConflicted ||
              projection.facetTrust.values.any(
                  (facet) => facet.trust == core.ProjectionTrust.conflicted);
          for (final record in history.records) {
            if (latestRecordedAt == null ||
                record.recordedAt.isAfter(latestRecordedAt)) {
              latestRecordedAt = record.recordedAt;
            }
          }
          final score = projection.scoreProjection;
          if (!abandoned && score is core.KnownScore) {
            final h = score.goalsByTeam[home];
            final a = score.goalsByTeam[away];
            if (h != null && a != null) {
              activeScore = (h, a);
              if (temporal.matchNormallyEnded) finalScore = (h, a);
            }
          }
          if (details) {
            events.addAll(_recordedEvents(history.records, issued));
            final participants = _assignedParticipants(issued);
            eventStatistics = projectEventEvidence(history.records, projection,
                ended: temporal.matchNormallyEnded);
            for (final team in [home, away]) {
              teamStatistics[team.value] = projectEventEvidence(
                history.records,
                projection,
                ended: temporal.matchNormallyEnded,
                team: team,
                teamOfSubject: (subject) =>
                    subject is core.ParticipantDisciplinarySubject
                        ? participants[subject.rawId]?.teamId
                        : null,
              );
            }
          }
        }
      } on CommittedRecordQuarantineException {
        uncertainHistory = true;
        recordConflict = true;
      } catch (_) {
        uncertainHistory = true;
      }
    }
    if (details && !hasDocumentScope && !officialHistory && !uncertainHistory) {
      events.addAll(_legacyEvents(match.events));
    }
    if (!hasDocumentScope && !officialHistory && !uncertainHistory) {
      final times = [
        for (final event in match.events) event.createdAt,
        for (final period in match.periods)
          if (period.endedAt ?? period.startedAt case final date?) date,
      ]..sort();
      latestRecordedAt = times.lastOrNull;
    }
    WatchMatchReport? watch;
    if (issued != null) {
      try {
        final source = entry ?? await db.readForReview(id);
        if (source != null) {
          watch = scope.sync.watchReport(source, physical: details);
        }
      } catch (_) {
        if (!officialHistory) uncertainHistory = true;
        recordConflict = true;
      }
    }
    if (watch != null && !officialHistory && !uncertainHistory) {
      latestRecordedAt = watch.lastAt;
      if (details) events.addAll(watch.events.map(watchReviewEvent));
    }
    final rules = details
        ? await _readRules(scope, id, entry)
        : const CompetitionRulesMissing();
    return MatchReview(
      match: match,
      preparation: preparation,
      rules: rules,
      transfer: transfer,
      canEdit: watch == null &&
          !officialHistory &&
          !uncertainHistory &&
          transfer != MatchTransferStatus.uncertain &&
          (entry == null ? await db.canEditPreparation(match) : entry.canEdit),
      rehearsal: watch != null,
      watch: watch,
      events: events,
      officialHistory: officialHistory,
      uncertainHistory: uncertainHistory,
      temporal: temporal,
      abandoned: abandoned,
      finalScore: finalScore,
      hasDocumentScope: hasDocumentScope,
      committedStart: committedStart,
      recordConflict: recordConflict,
      activeScore: activeScore,
      latestRecordedAt: latestRecordedAt,
      teamStatistics: teamStatistics,
      eventStatistics: eventStatistics,
    );
  }
}

/// The same participation rule applies to Home and Performance.
bool hasMatchParticipation(
  Match match, {
  required bool hasDocumentScope,
  required bool committedStart,
  required bool hasOfficialHistory,
}) =>
    committedStart ||
    !hasDocumentScope &&
        !hasOfficialHistory &&
        (match.events.isNotEmpty ||
            match.periods.any((period) => period.startedAt != null));

Future<CompetitionRulesEvidence> _readRules(
    AppScope scope, String id, MatchListEntry? entry) async {
  try {
    return (entry == null
            ? await scope.database.readDocumentRules(id)
            : entry.rules) ??
        await scope.matchCaptureContext?.rulesStore.readEvidence(id) ??
        const CompetitionRulesMissing();
  } catch (_) {
    return const CompetitionRulesUncertain('read');
  }
}

Map<String, core.AssignmentParticipantV2> _assignedParticipants(
    core.MatchDocumentV1? issued) {
  final header = issued == null
      ? null
      : core.parseAssignmentEnvelopeV2(issued.headerCanonical).document;
  return {
    for (final player
        in header?.participants ?? <core.AssignmentParticipantV2>[])
      player.participantId: player
  };
}

Iterable<ReviewEvent> _recordedEvents(
  List<core.MatchRecord> records,
  core.MatchDocumentV1? issued,
) sync* {
  final participants = _assignedParticipants(issued);
  (String?, String?) participant(String id) {
    final player = participants[id];
    if (player == null) return (null, null);
    final label = [
      if (player.shirtNumber != null) '#${player.shirtNumber}',
      if (player.name != null) player.name!,
    ].join(' ');
    return (player.teamId, label.isEmpty ? null : label);
  }

  (String?, String?) subject(core.DisciplinarySubjectRef value) =>
      switch (value) {
        core.ParticipantDisciplinarySubject() => participant(value.rawId),
        core.TeamOfficialDisciplinarySubject() => (null, null),
      };

  final sorted = [...records]..sort((a, b) {
      final date = a.recordedAt.compareTo(b.recordedAt);
      return date == 0 ? core.deterministicRecordOrder(a, b) : date;
    });
  final seen = <String>{};
  for (final record in sorted) {
    if (!seen.add(record.recordId)) continue;
    final payload = record.payload;
    final (kind, team, names, secondCaution) = switch (payload) {
      core.GoalPayload() => (
          ReviewEventKind.goal,
          payload.scoringTeamId.value,
          <String?>[],
          false,
        ),
      core.YellowCardPayload() => (
          ReviewEventKind.yellow,
          participant(payload.participantId.value).$1,
          [participant(payload.participantId.value).$2],
          false,
        ),
      core.YellowCardPayloadV2() => (
          ReviewEventKind.yellow,
          subject(payload.disciplinarySubject).$1,
          [subject(payload.disciplinarySubject).$2],
          false,
        ),
      core.SendOffPayload() => (
          ReviewEventKind.red,
          subject(payload.disciplinarySubject).$1,
          [subject(payload.disciplinarySubject).$2],
          payload.pathway == core.SendOffPathway.secondCaution,
        ),
      core.SubstitutionPayload() => (
          ReviewEventKind.substitution,
          payload.teamId.value,
          [
            participant(payload.outgoingParticipantId.value).$2,
            participant(payload.incomingParticipantId.value).$2,
          ],
          false,
        ),
      core.TemporalTransitionPayload() => (
          ReviewEventKind.lifecycle,
          null,
          <String?>[],
          false,
        ),
      _ => (ReviewEventKind.incident, null, <String?>[], false),
    };
    yield (
      kind: kind,
      teamId: team,
      minute: null,
      watch: null,
      secondCaution: secondCaution,
      transition:
          payload is core.V1SemanticPayload ? payload.semanticType : null,
      details: names.whereType<String>().toList(growable: false),
      incomplete: names.contains(null),
    );
  }
}

Iterable<ReviewEvent> _legacyEvents(List<MatchEvent> records) sync* {
  final chronological = [...records]..sort((a, b) {
      final time = a.matchTime.compareTo(b.matchTime);
      return time == 0 ? a.createdAt.compareTo(b.createdAt) : time;
    });
  final seen = <String>{};
  for (final event in chronological) {
    if (!seen.add(event.eventId)) continue;
    final data = event.data;
    yield (
      kind: switch (event.type) {
        EventType.goal => ReviewEventKind.goal,
        EventType.yellowCard => ReviewEventKind.yellow,
        EventType.redCard => ReviewEventKind.red,
        EventType.substitution => ReviewEventKind.substitution,
        EventType.injury => ReviewEventKind.incident,
      },
      teamId: data.teamId,
      minute: event.matchTime < 0 ? null : event.matchTime ~/ 60,
      transition: null,
      details: [
        for (final ref in [data.player, data.out, data.inPlayer])
          if (ref != null &&
              ref.playerId != null &&
              !ref.isUnknown &&
              ref.name != null)
            ref.name!,
        if (data.reason != null) data.reason!,
        if (data.note != null) data.note!,
      ],
      watch: null,
      secondCaution: false,
      incomplete: event.status == EventStatus.incomplete,
    );
  }
}

String transferLabel(MatchTransferStatus status, AppLocalizations l10n) =>
    switch (status) {
      MatchTransferStatus.issued => l10n.matchWatchIssued,
      MatchTransferStatus.stored => l10n.matchWatchStored,
      MatchTransferStatus.offered => l10n.matchWatchOffered,
      MatchTransferStatus.legacyReceipt => l10n.matchWatchLegacyReceipt,
      MatchTransferStatus.uncertain => l10n.dataUncertain,
      MatchTransferStatus.unconfirmed => l10n.matchWatchUnconfirmed,
    };

ReviewEvent watchReviewEvent(WatchEvent event) => (
      kind: switch (event.category) {
        'goal' => ReviewEventKind.goal,
        'yellow' => ReviewEventKind.yellow,
        'red' => ReviewEventKind.red,
        'substitution' => ReviewEventKind.substitution,
        'other' => ReviewEventKind.incident,
        _ => ReviewEventKind.lifecycle,
      },
      watch: event,
      teamId: event.teamId,
      minute: event.clockMs == null ? null : event.clockMs! ~/ 60000,
      transition: null,
      details: const <String>[],
      secondCaution: event.reason == 'SECOND_CAUTION',
      incomplete: false,
    );

String reviewStatus(MatchReview review, AppLocalizations l10n) {
  if (review.usesWatch) {
    return review.watch!.interrupted ? l10n.watchInterrupted : l10n.watchSource;
  }
  if (review.abandoned) return l10n.matchRecordAbandoned;
  if (review.temporal.matchNormallyEnded) return l10n.matchEndedTerminal;
  if (review.temporal.formallySuspended) return l10n.matchSuspended;
  if (review.temporal.intervalActive) return l10n.statusHalfTime;
  if (review.temporal.activePeriod != null) return l10n.statusLive;
  if (review.temporal.matchStarted) return l10n.matchStarted;
  if (review.officialHistory || review.uncertainHistory) {
    return l10n.matchResultUnverified;
  }
  if (review.isRecorded) return matchStatusLabel(review.match, l10n);
  return review.prepared ? l10n.matchPrepared : l10n.matchDraft;
}
