import 'package:referee_phone/physical/session.dart' as physical;
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale, SizedBox, ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:forref_match_core/forref_match_core.dart';
import 'package:match_core/match_core.dart';
import 'package:referee_phone/account/watch_activity.dart';
import 'package:referee_phone/app_scope.dart';
import 'package:referee_phone/features/matches/match_review.dart';
import 'package:referee_phone/features/performance/performance_projection.dart';
import 'package:referee_phone/features/performance/performance_source.dart';
import 'package:referee_phone/infrastructure/competition_rules/match_competition_rules_store.dart';
import 'package:referee_phone/infrastructure/database/local_match_database.dart';
import 'package:referee_phone/infrastructure/match_memory/match_application_composition.dart';
import 'package:referee_phone/infrastructure/match_memory/match_configuration_boundary.dart';
import 'package:referee_phone/infrastructure/match_preparation/match_preparation.dart';
import 'package:referee_phone/match/new_match.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';
import 'package:referee_phone/officiate/watch_pairing_session.dart';
import 'package:referee_phone/officiate/watch_sync_coordinator.dart';
import 'package:referee_phone/officiate/watch_transport_gateway.dart';
import 'package:referee_phone/training/training_session.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:uuid/uuid.dart';

const phone = '11111111-1111-4111-8111-111111111111';
const watch = '22222222-2222-4222-8222-222222222222';
const other = '33333333-3333-4333-8333-333333333333';
const association = '44444444-4444-4444-8444-444444444444';
const principal = 'referee-Ș';

void main() {
  late Directory root;
  late LocalMatchDatabase db;
  late MatchApplicationComposition composition;
  late WatchSyncCoordinator sync;
  late HttpClient http;

  Future<void> start({
    int port = 0,
    void Function()? beforeRestore,
  }) async {
    sync = WatchSyncCoordinator()..provisionPort = port;
    sync.bind(
      storageRoot: root,
      database: db,
      boundary: composition.boundary,
      phoneOriginDeviceId: phone,
      principalId: principal,
    );
    beforeRestore?.call();
    await sync.restore();
  }

  void storeAssociation({String recipient = watch, String id = association}) {
    expect(
        DeviceAssociationStore(root).commit(DeviceAssociationRecord(
          associationId: id,
          phoneInstallationId: phone,
          watchInstallationId: recipient,
          paired: true,
        )),
        isTrue);
  }

  setUp(() async {
    root = Directory.systemTemp.createTempSync('forref-delivery-');
    db = LocalMatchDatabase(NativeDatabase(File('${root.path}/setup.sqlite')));
    composition = await MatchApplicationComposition.open(storageRoot: root);
    MatchConfigurationBoundary(
      database: db,
      store: composition.boundary.durableStore,
      rulesStore: MatchCompetitionRulesStore(root),
      storageRoot: root,
      localIssuerInstallationId: phone,
      localPrincipalId: principal,
    ).bind();
    http = HttpClient();
    await start();
  });

  tearDown(() async {
    http.close(force: true);
    await sync.close();
    await db.close();
    await composition.close();
    root.deleteSync(recursive: true);
  });

  Future<Match> draft(String label, int minutes) async {
    final seed = await db.createMatchDraft(DateTime.utc(2026, 12, 6));
    final match = seed.copyWith(
      teams: Teams(
        home: seed.teams.home.copyWith(name: '$label Știința ⚽\uFFFD'),
        away: seed.teams.away.copyWith(name: '$label Oaspeți'),
      ),
      settings: MatchSettings(halfDurationSeconds: minutes * 60),
    );
    await db.upsertMatch(match);
    return match;
  }

  Map<String, Object?> packet({
    String? matchId,
    String? requestId,
    String watchId = watch,
    String associationId = association,
  }) =>
      {
        'protocolVersion': 1,
        'operation':
            matchId == null ? 'configuration.list' : 'configuration.fetch',
        'requestId': requestId ?? const Uuid().v4(),
        'phoneInstallationId': phone,
        'watchInstallationId': watchId,
        'associationId': associationId,
        if (matchId != null) 'matchId': matchId,
      };

  Future<Map<String, Object?>> post(Map<String, Object?> body,
      {bool presentation = false}) async {
    final request = await http.postUrl(Uri.parse(
      'http://${sync.endpoint}$forrefWatchTransportPath',
    ));
    if (presentation) request.headers.set('X-Forref-Match-Presentation', '1');
    request.write(jsonEncode(body));
    final response = await request.close();
    final text = await response.transform(utf8.decoder).join();
    expect(text, isNot(contains('\uFFFD')));
    final reply = jsonDecode(text) as Map<String, Object?>;
    expect(response.statusCode,
        ['prepared', 'verified', 'received', 'staged', 'stored', 'duplicate']
                .contains(reply['disposition'])
            ? 200
            : 409);
    return reply;
  }

  Future<void> checkReturn(int minutes, {bool emergency = false}) async {
    storeAssociation();
    await sync.restore();
    final match = await draft('Cup', minutes);
    expect(await sync.offerMatchDocument(match.matchId), 'offered');
    expect((await post(packet(matchId: match.matchId)))['disposition'],
        'prepared');
    final issued = (await db.readIssuedMatchDocument(match.matchId))!;
    final header = parseAssignmentEnvelopeV2(issued.headerCanonical).document!;
    final steps = <String>[];
    var head = issued.documentHash;
    void append(String action, int? at,
        [String? team, Map<String, Object?>? details]) {
      final body = jsonEncode({
        'schema': 'forref.rehearsal-step.v1',
        'matchId': match.matchId,
        'watchId': watch,
        'documentHash': issued.documentHash,
        'seq': steps.length + 1,
        'previous': head,
        'action': action,
        'at': at,
        'team': team,
        ...?details,
      });
      final step =
          '${body.substring(0, body.length - 1)},"digest":"${sha256Hex(body)}"}';
      steps.add(step);
      head = sha256Hex(step);
    }

    Map<String, Object?> batch([int? offset]) => {
          ...packet(matchId: match.matchId),
          'operation': 'rehearsal.return',
          'documentHash': issued.documentHash,
          'head': head,
          'count': steps.length,
          'offset': offset ?? 0,
          'steps': offset == null ? steps : steps.skip(offset).take(6).toList(),
        };

    if (emergency) {
      append('OBSERVATION', 1700000000000, null,
          {'observation': 'SAFETY/SURFACE'});
      append('SELECT_KICKOFF', 1700000000000, header.awayTeamId);
      append('CHANGE_KICKOFF', 1700000000000, header.homeTeamId);
      append('START_GAME', 1700000000001);
      append('GOAL', 1700000000002, header.homeTeamId);
      // Legacy goals and new numbered records may coexist in one journal.
      append('GOAL', 1700000000002, header.awayTeamId, {'shirtNumber': 5});
      append('SUBSTITUTION', 1700000000002, header.homeTeamId,
          {'shirtNumber': 7, 'incomingNumber': 18});
      final beforeEmergency = head;
      append('EMERGENCY_FINISH', 1700000000003);
      expect((await post(batch()))['reason'], 'chain');
      steps.removeLast();
      head = beforeEmergency;
      for (final invalid in [0, 100, '5', null]) {
        append(
            'GOAL', 1700000000002, header.homeTeamId, {'shirtNumber': invalid});
        append('EMERGENCY_FINISH', null);
        expect((await post(batch()))['reason'], 'chain');
        steps.removeRange(steps.length - 2, steps.length);
        head = beforeEmergency;
      }
      append('EMERGENCY_FINISH', null);
      expect((await post(batch()))['disposition'], 'received');
      expect((await post(batch()))['disposition'], 'received');
      expect(await sync.hasReceivedRehearsal(match.matchId), isTrue);
      await Future<void>.delayed(Duration.zero);
      final received = sync.watchActivities!
          .read()
          .where((event) => event.kind == WatchActivityKind.rehearsalReceived);
      expect(received.single.entity, match.matchId);
      expect(received.single.revision, head);
      final report = sync.watchReport((await db.readForReview(match.matchId))!)!;
      expect(report.interrupted, isTrue);
      expect(report.playingMs, isNull);
      expect(report.events.first.observation, 'SAFETY/SURFACE');
      expect(report.events.last.at, isNull);
      expect(report.score, (1, 1));
      expect(report.events.where((e) => e.category == 'goal').map((e) => e.player),
          ['', '#5']);
      expect(
          await composition.boundary.durableStore
              .readCommittedForMatch(match.matchId),
          isEmpty);
      return;
    }

    Future<Map<String, Object?>> send() async {
      for (var offset = 0; offset < steps.length; offset += 6) {
        final reply = await post(batch(offset));
        if (offset + 6 >= steps.length || reply['disposition'] == 'received') {
          return reply;
        }
        expect(reply['disposition'], 'staged');
      }
      fail('empty journal');
    }

    Future<void> reject(List<String> actions, int at) async {
      final count = steps.length;
      final before = head;
      for (final action in actions) {
        append(action, at);
      }
      expect((await send())['reason'], 'chain');
      expect(await sync.hasReceivedRehearsal(match.matchId), isFalse);
      steps.removeRange(count, steps.length);
      head = before;
    }

    const extraSequence = [
      'START_EXTRA_TIME',
      'END_FIRST_HALF',
      'START_SECOND_HALF',
      'FULL_TIME',
      'FINISH',
    ];
    const minute = 60000;
    append('SELECT_KICKOFF', 0, header.homeTeamId);
    append('START_GAME', 0);
    append('END_FIRST_HALF', minutes * minute);
    append('START_SECOND_HALF', (minutes + 15) * minute);
    await reject(extraSequence, 105 * minute);
    append('FULL_TIME', (2 * minutes + 15) * minute);
    if (minutes == 30) {
      await reject(extraSequence, 106 * minute);
      append('FINISH', 106 * minute);
    } else {
      append('START_EXTRA_TIME', 106 * minute);
      await reject([
        'END_FIRST_HALF_AT_LIMIT',
        'START_SECOND_HALF',
        'FULL_TIME',
        'FINISH'
      ], 150 * minute);
      await reject(['FULL_TIME', 'FINISH'], 107 * minute);
      append('GOAL', 107 * minute, header.homeTeamId, {'shirtNumber': 14});
      append('DISCIPLINE', 107 * minute, header.awayTeamId, {
        'discipline': {
          'sanction': 'YELLOW_CARD',
          'kind': 'PARTICIPANT',
          'participantId': null,
          'code': 'P_DISSENT',
          'catalogueVersion': 'forref.rehearsal-law12.v1',
        },
        'shirtNumber': 7,
      });
      append('PAUSE', 108 * minute);
      append('RESUME', 109 * minute);
      append('END_FIRST_HALF', 123 * minute);
      append('START_SECOND_HALF', 125 * minute);
      append('SUSPEND_GAME', 126 * minute);
      append('RESUME_GAME', 127 * minute);
      append('SUBSTITUTION', 128 * minute, header.awayTeamId,
          {'shirtNumber': 13, 'incomingNumber': 18});
      await reject(['FULL_TIME_AT_LIMIT', 'FINISH'], 170 * minute);
      append('FULL_TIME_AT_LIMIT', 171 * minute);
      await reject(extraSequence, 172 * minute);
      append('FINISH', 172 * minute);
    }
    expect((await send())['disposition'], 'received');
    expect((await send())['disposition'], 'received');
    expect(await sync.hasReceivedRehearsal(match.matchId), isTrue);
    final entry = (await db.readForReview(match.matchId))!;
    final report = sync.watchReport(entry)!;
    expect(report.activity, isNull);
    expect(report.playingMs, (minutes == 30 ? 60 : 151) * minute);
    final locale = ValueNotifier<Locale?>(null);
    addTearDown(locale.dispose);
    final scope = AppScope(
      database: db,
      sync: sync,
      storageRoot: root,
      matchApplication: composition.boundary,
      locale: locale,
      child: const SizedBox(),
    );
    final review = (await MatchReview.detail(scope, match.matchId))!;
    expect(review.usesWatch, isTrue);
    expect(review.finalScore, isNull);
    expect(review.displayScore, minutes == 45 ? (1, 0) : (0, 0));
    expect(review.events, hasLength(steps.length));
    expect(review.canEdit, isFalse);
    if (minutes == 45) {
      expect(report.periods.map((p) => p.score), [(0, 0), (0, 0), (1, 0), (1, 0)]);
      final goal = report.events.singleWhere((e) => e.category == 'goal');
      expect(goal.clockMs, 91 * minute);
      expect(goal.player, '#14');
      final card = report.events.singleWhere((e) => e.category == 'yellow');
      expect(card.reason, 'P_DISSENT');
      expect(card.player, '#7');
      final sub = report.events.singleWhere((e) => e.category == 'substitution');
      expect(sub.clockMs, 107 * minute);
      expect([sub.player, sub.incoming], ['#13', '#18']);
      expect(report.count('goal', teamId: header.homeTeamId, period: 3), 1);
      expect(report.events.singleWhere((e) => e.action == 'RESUME_GAME').durationMs, minute);
    }
    Map<String, Object?> attachment(String raw) => {
          ...batch(),
          'steps': <String>[],
          'activity': raw,
          'activityHash': sha256Hex(raw),
        };
    const raw = '[[1,0,2,260,120,140,8000,20000,600],[2,1,1,170,170,170,0,0,0]]';
    final data = attachment(raw);
    expect((await post({...data, 'head': issued.documentHash}))['reason'],
        'replica-conflict');
    expect((await post({...data, 'activity': '[]'}))['reason'], 'activity');
    expect((await post(attachment('[[1,0,1,999,100,100,0,0,0]]')))['reason'], 'activity');
    expect(sync.watchReport(entry)!.activity, isNull);
    if (minutes == 45) {
      // Stress the complete path, including the two stops, breaks and ET.
      String word(int sec) => (sec * 1000).toRadixString(36).padLeft(6, '0');
      final pressure = List.generate(171 * 60, (i) => '${word(i)}3c').join();
      final motion = StringBuffer();
      for (final (start, end) in [
        (0, 45),
        (60, 105),
        (106, 108),
        (109, 123),
        (125, 126),
        (127, 171)
      ]) {
        for (var sec = start * 60 + 1; sec <= end * 60; sec++) {
          motion.write('${word(sec)}0rs0dw');
        }
      }
      final all = jsonEncode({
        'rows': jsonDecode(raw),
        'detail': {
          'origin': 0,
          'hr': pressure,
          'motion': motion.toString(),
          'hrPartial': false,
          'motionPartial': false,
          'model': 'Amazfit Bip 6'
        }
      });
      final digest = sha256Hex(all);
      final count = (all.length / 10000).ceil();
      expect(count, 20);
      final packets = List.generate(
          count,
          (i) => attachment(
              'P2|$digest|$i|$count|${all.substring(i * 10000, i == count - 1 ? all.length : (i + 1) * 10000)}'));
      expect((await post(packets.last))['reason'], 'activity');
      expect((await post(packets.first))['disposition'], 'staged');
      expect((await post(packets[2]))['reason'], 'activity');
      for (var attempt = 0; attempt < 2; attempt++) {
        for (final packet in packets.take(count - 1)) {
          expect((await post(packet))['disposition'], 'staged');
        }
        if (attempt == 0) expect(sync.watchReport(entry)!.activity, isNull);
        expect((await post(packets.last))['disposition'], 'received');
      }
      final session = physical.Session.match(
          match.matchId, 'Cup', sync.watchReport(entry)!);
      expect(session.beats, hasLength(171 * 60));
      expect(session.motion, hasLength(151 * 60));
      expect(session.motion.last.cm, 500);
      expect(
          session.splits.where((p) => p.label.startsWith('H1')), hasLength(3));
      expect(session.splits.where((p) => p.label.endsWith('AT')), isNotEmpty);
      expect(session.phases.where((p) => p.kind == 'play'), hasLength(4));
      expect(session.span, 171 * minute);
      expect(session.active, report.playingMs);
      expect(session.stops, hasLength(2));
    } else {
      expect((await post(data))['activityHash'], sha256Hex(raw));
      expect((await post(data))['disposition'], 'received');
    }
    expect(
        (await post(
            attachment(raw.replaceFirst('8000', '7000'))))['disposition'],
        isNot('received'));
    expect(sync.watchReport(entry, physical: false)!.activity, isNull);
    final metrics = sync.watchReport(entry)!.activity!;
    expect(metrics.total.samples, 3);
    expect(metrics.total.bpm, 143);
    expect(metrics.period(1).bpm, 130);
    expect(metrics.period(2).meters, isNull);
    expect(metrics.total.meters, 80);
    expect(metrics.total.speed, 14.4);
    expect(metrics.total.peak, closeTo(21.6, 0.001));
    final summary = (await PerformanceSource(scope).load()).matches!.single;
    expect(summary.fromWatch, isTrue);
    expect(summary.official, isFalse);
    expect(summary.events[EventCategory.goal]!.known.amount, report.score.$1);
    expect(summary.events[EventCategory.goal]!.verified.eligible, isFalse);
    expect(summary.activity!.bpm, 143);
    // A damaged optional attachment must not hide an intact match journal.
    final replica = sqlite3.open('${root.path}/forref_rehearsal_replica_v1.sqlite');
    try {
      replica.execute("UPDATE watch_activity SET payload = '[]' WHERE match_id = ?",
          [match.matchId]);
    } finally {
      replica.close();
    }
    final damaged = sync.watchReport(entry)!;
    expect(damaged.activityDamaged, isTrue);
    expect(damaged.activity, isNull);
    expect(damaged.events.length, steps.length);
    expect(damaged.score, report.score);
    expect(
        await composition.boundary.durableStore
            .readCommittedForMatch(match.matchId),
        isEmpty);
  }

  test('receives an emergency terminal rehearsal with an untimed declaration',
      () => checkReturn(30, emergency: true));
  for (final minutes in [30, 45]) {
    test(
        'checks extra time eligibility, period order and return for 2 × $minutes',
        () => checkReturn(minutes));
  }

  test('publishes match updates for offers and issuance and scopes training receipts to the paired watch',
      () async {
    storeAssociation();
    await sync.restore();
    final match = await draft('Queued', 45);
    var matchUpdates = 0;
    sync.matchUpdates.addListener(() => matchUpdates++);
    expect(await sync.offerMatchDocument(match.matchId), 'offered');
    expect(matchUpdates, 1);
    expect((await post(packet()))['matches'], hasLength(1));
    expect(matchUpdates, 1);
    expect((await post(packet(matchId: match.matchId)))['disposition'], 'prepared');
    expect(matchUpdates, 2);

    const seconds = 10800;
    final plan = {
      'schema': trainingPlanSchema,
      'planId': const Uuid().v4(),
      'revision': 1,
      'name': 'Long session',
      'blocks': [
        {'id': const Uuid().v4(), 'role': 'work', 'name': 'Run', 'durationMs': seconds * 1000},
      ],
    };
    const start = 1700000000000;
    final executionId = const Uuid().v4();
    final execution = endTraining(startTraining(plan, executionId, start)!,
        start + seconds * 1000, 'completed')!;
    final motion = List.generate(seconds, (i) =>
        '${((i + 1) * 1000).toRadixString(36).padLeft(6, "0")}0rs0dw').join();
    final pulse = (201000 + 110).toRadixString(36).padLeft(4, '0') * seconds;
    execution.addAll({
      'motionV1': motion,
      'deviceV1': 'Amazfit Bip 6',
      'motionPartial': false,
      'pulseV1': pulse,
      'pulsePartial': false
    });
    final request = {...packet(), 'operation': 'training.result.push', 'execution': execution};
    final reply = await post(request);
    expect(reply['requestId'], request['requestId']);
    expect((await post(request))['disposition'], 'duplicate');
    final stored = sync.trainingStore!.readExecutions().single;
    expect(stored['motionV1'], motion);
    expect(stored['pulseV1'], pulse);
    expect(sync.currentTrainingReceipt?.executionId, executionId);
    expect(await sync.unpairVisualWatch(association), isTrue);
    expect(sync.currentTrainingReceipt, isNull);
    expect(sync.trainingStore!.readExecutions().single['executionId'], executionId);
  });

  test('W05 sends both kits separately and keeps the legacy document intact',
      () async {
    storeAssociation();
    await sync.restore();
    final match = await draft('Madrid', 45);
    final id = match.matchId;
    const prep = MatchPreparation(
      confirmed: true,
      kickoffMinutes: 1140,
      homeKit: (abbreviation: 'RMA', primary: 'FFFFFF', secondary: 'AA53BE'),
      awayKit: (abbreviation: 'BVB', primary: '000000', secondary: 'FFD600'),
    );
    await db.savePreparation(
        match,
        prep,
        const CompetitionRulesContext(
          rulesetId: 'ifab',
          additionalPlayingPhase: AdditionalPlayingPhaseDisposition.unresolved,
        ),
        expected: (await db.readPreparationSnapshot(id))!);
    expect(await sync.offerMatchDocument(id), 'offered');
    final legacy = await post(packet(matchId: id));
    expect(legacy.containsKey('matchPresentation'), isFalse);
    final reply = await post(packet(matchId: id), presentation: true);
    final issued = (await db.readIssuedMatchDocument(id))!;
    expect(reply['canonical'], legacy['canonical']);
    expect(reply['documentHash'], issued.documentHash);
    expect(issued.canonical, isNot(contains('AA53BE')));
    expect(reply['matchPresentation'], {
      'matchId': id,
      'assignmentHash': issued.genesis.assignmentHash,
      'date': match.date.split('T').first,
      'kickoffMinutes': 1140,
      'home': {'abbreviation': 'RMA', 'primary': 'FFFFFF', 'secondary': 'AA53BE'},
      'away': {'abbreviation': 'BVB', 'primary': '000000', 'secondary': 'FFD600'},
    });
  });

  test('only read-back of the exact current fetch closes a match offer',
      () async {
    storeAssociation();
    await sync.restore();
    final match = await draft('Confirmed', 45);
    final id = match.matchId;
    final locale = ValueNotifier<Locale?>(null);
    addTearDown(locale.dispose);
    Future<MatchReview> review() => MatchReview.load(
          AppScope(
            database: db,
            sync: sync,
            storageRoot: root,
            locale: locale,
            child: const SizedBox(),
          ),
          match,
        );
    expect(await sync.offerMatchDocument(id), 'offered');
    final request = packet(matchId: id);
    final fetched = await post(request);
    final receipt = {
      ...request,
      'operation': 'configuration.stored',
      'documentHash': fetched['documentHash'],
    };
    expect((await review()).transfer, MatchTransferStatus.offered);
    for (final change in [
      {'requestId': other},
      {'associationId': other},
      {'watchInstallationId': other},
      {'phoneInstallationId': other},
      {'matchId': other},
      {'documentHash': '0' * 64},
      {'documentHash': 'wrong'},
      {'saved': true},
    ]) {
      expect((await post({...receipt, ...change}))['ok'], isFalse);
      expect(sync.hasActiveDocumentOffer(id), isTrue);
    }
    expect((await post(receipt))['disposition'], 'stored');
    expect((await post(receipt))['disposition'], 'stored');
    expect((await post(packet()))['matches'], isEmpty);
    expect(sync.hasActiveDocumentOffer(id), isFalse);
    final confirmed = await review();
    expect(confirmed.transfer, MatchTransferStatus.stored);
    expect(confirmed.canEdit, isFalse);
    expect(confirmed.isRecorded, isFalse);
    expect(
        sync.watchActivities!
            .read()
            .where((event) => event.kind == WatchActivityKind.matchStored),
        hasLength(1));
    expect(await sync.offerMatchDocument(id), 'offered');
    expect((await post(receipt))['ok'], isFalse, reason: 'previous offer');
    expect(sync.hasActiveDocumentOffer(id), isTrue);
    final next = await post(packet(matchId: id));
    expect(next['canonical'], fetched['canonical']);
    expect((await post(receipt))['ok'], isFalse, reason: 'previous fetch');
    await sync.close();
    await start();
    expect((await review()).transfer, MatchTransferStatus.stored);
    storeAssociation(id: other);
    await sync.restore();
    expect((await review()).transfer, MatchTransferStatus.issued);
    expect((await post(receipt))['ok'], isFalse);
    expect(await composition.boundary.durableStore.readCommittedForMatch(id),
        isEmpty);
  });

  test('Home Sync acknowledges a scoped inventory over HTTP and rejects replay',
      () async {
    storeAssociation();
    await sync.restore();
    final match = await draft('Cup', 45);
    expect(await sync.offerMatchDocument(match.matchId), 'offered');
    await post(packet(matchId: match.matchId));
    final issued = (await db.readIssuedMatchDocument(match.matchId))!;
    final pull = await post({...packet(), 'operation': 'training.plan.pull'});
    expect(pull['inventory'], 1);
    final inventory = {
      ...packet(),
      'operation': 'watch.snapshot',
      'seq': 1,
      'complete': false,
      'matches': [
        {'id': match.matchId, 'hash': issued.documentHash}
      ],
      'plans': [],
      'recordings': [],
      'summary': {
        'matchesStored': 1,
        'plansStored': 0,
        'sessionsReceived': 0,
        'sessionsPending': 0,
        'transfers': [
          {
            'id': match.matchId,
            'journal': 'received',
            'activity': 'pending',
            'warmup': 'pending'
          }
        ]
      }
    };
    final reply = await post(inventory);
    expect(reply['disposition'], 'received');
    expect(reply['seq'], 1);
    expect(reply['requestId'], inventory['requestId']);
    expect(sync.inventory!.snapshot?['complete'], isFalse);
    expect((await post(inventory))['ok'], isFalse);
    expect(
        await composition.boundary.durableStore
            .readCommittedForMatch(match.matchId),
        isEmpty);
  });

  test('large Unicode training queues drain in bounded acknowledged batches',
      () async {
    storeAssociation();
    await sync.restore();
    final store = sync.trainingStore!;
    final ids = <String>{};
    for (var i = 0; i < 30; i++) {
      final id = const Uuid().v4();
      ids.add(id);
      expect(
          store.savePlan({
            'schema': trainingPlanSchema,
            'planId': id,
            'revision': 1,
            'name': 'Ședință \uFFFD $i',
            'blocks': [
              for (var block = 0; block < 12; block++)
                {
                  'id': const Uuid().v4(),
                  'name': 'Ș' * 40,
                  'role': 'work',
                  'durationMs': 60000,
                  'instruction': 'Ț' * 80,
                },
            ],
          }),
          isNotNull);
      expect(store.offer(id, target: sync.trainingWatchTarget), 'offered');
    }
    Future<Map<String, Object?>> pull() =>
        post({...packet(), 'operation': 'training.plan.pull'});
    var batch = await pull();
    expect(batch['remaining'], greaterThan(0));
    expect((await pull())['plans'], batch['plans']);
    while (ids.isNotEmpty) {
      final plans = batch['plans'] as List;
      final hashes = batch['hashes'] as List;
      expect(plans, isNotEmpty);
      expect(
          utf8.encode(jsonEncode(batch).replaceAll('\uFFFD', r'\ufffd')).length,
          lessThanOrEqualTo(97 * 1024));
      for (final (index, plan) in plans.indexed) {
        final id = (plan as Map)['planId'] as String;
        expect(ids.remove(id), isTrue);
        final result = await post({
          ...packet(),
          'operation': 'training.plan.stored',
          'planId': id,
          'revision': plan['revision'],
          'planHash': hashes[index],
        });
        expect(result['stored'], isTrue);
      }
      expect(batch['remaining'], ids.length);
      batch = await pull();
    }
    expect(batch['plans'], isEmpty);
  });

  test('a full Watch GPS track survives the HTTP gateway and exact retries',
      () async {
    storeAssociation();
    await sync.restore();
    const start = 1700000000000;
    final plan = {
      'schema': trainingPlanSchema,
      'planId': const Uuid().v4(),
      'revision': 1,
      'name': 'Alergare',
      'blocks': [
        {
          'id': const Uuid().v4(),
          'role': 'work',
          'name': 'Run',
          'durationMs': 3600000
        },
      ],
    };
    final execution = endTraining(
        startTraining(plan, const Uuid().v4(), start)!,
        start + 3600000,
        'completed')!;
    final track = [
      for (var i = 0; i < 1200; i++) ...[
        if (i == 42) null,
        [i * 3000, 44.4268, 26.1025],
      ],
    ];
    final request = {
      ...packet(),
      'operation': 'training.result.push',
      'execution': {
        ...execution,
        'pulseV1': '12v612v7' * 5750,
        'pulsePartial': false,
        'metrics': {'trackPoints': 1200, 'trackTruncated': true},
        'track': track,
      },
    };
    expect(
        utf8.encode(jsonEncode(request)).length, greaterThan(maxSportingBody));
    expect((await post(request))['disposition'], 'received');
    expect((await post(request))['disposition'], 'duplicate');
    expect(sync.trainingStore!.readExecutions().single['track'], track);
    expect(sync.trainingStore!.readExecutions().single['pulseV1'],
        '12v612v7' * 5750);
    expect((await post({...request, 'operation': 'training.plan.pull'}))['ok'],
        isNot(true));
    expect(
        (await post({...request, 'padding': 'x' * 120000}))['ok'], isNot(true));
    final incomplete = {
      ...execution,
      'executionId': const Uuid().v4(),
      'metrics': {'trackPoints': 1200},
      'track': track.sublist(1),
    };
    expect((await post({...request, 'execution': incomplete}))['synced'],
        isNot(true));
    expect(sync.trainingStore!.readExecutions(), hasLength(1));
  });

  test('explicit A45/B35/C30 offers and exact local loopback delivery',
      () async {
    storeAssociation();
    await sync.restore();
    final a = await draft('A45', 45);
    final b = await draft('B35', 35);
    final c = await draft('C30', 30);
    final ids = [a.matchId, b.matchId, c.matchId];
    expect(sync.listenerBinds, 1);
    expect((await post(packet(matchId: a.matchId)))['reason'], 'not-offered');
    for (final id in ids) {
      expect(await sync.offerMatchDocument(id), 'offered');
      expect(await db.readIssuedMatchDocument(id), isNull);
    }
    final listed = (await post(packet()))['matches']! as List;
    expect(listed.map((entry) => (entry as Map)['matchId']), ids);
    final bReply = await post(packet(matchId: b.matchId));
    expect(bReply.containsKey('saved'), isFalse);
    expect(bReply.containsKey('receipt'), isFalse);
    expect(await db.readIssuedMatchDocument(a.matchId), isNull);
    expect(await db.readIssuedMatchDocument(c.matchId), isNull);
    for (final (match, minutes) in [(a, 45), (b, 35), (c, 30)]) {
      final request = packet(matchId: match.matchId);
      final received = await post(request);
      expect(received['requestId'], request['requestId']);
      expect(received['associationId'], association);
      expect(received['documentHash'],
          (await db.readIssuedMatchDocument(match.matchId))!.documentHash);
      final doc = parseMatchDocumentV1(
        received['canonical']! as String,
        expectedRecipientInstallationId: watch,
        expectedMatchId: match.matchId,
      )!;
      final header = parseAssignmentEnvelopeV2(doc.headerCanonical).document!;
      expect(header.halfDurationMs, minutes * 60000);
      expect(header.homeName, contains('Știința ⚽\uFFFD'));
      expect(doc.genesis.recordCount, 0);
      final store = composition.boundary.durableStore;
      expect(await store.readCommittedForMatch(match.matchId), isEmpty);
      expect(await store.readWatchProvisionStage(match.matchId), isNull);
      expect(await store.readGenerationOneAuthorityRoot(match.matchId), isNull);
      expect((await db.getMatch(match.matchId))!.events, isEmpty);
    }
    expect(sync.listenerBinds, 1);
    expect((await post({...packet(), 'operation': 'memory.return'}))['reason'],
        'disabled');
    expect(
        (await post({
          ...packet(matchId: a.matchId),
          'operation': 'configuration.verified'
        }))['reason'],
        'missing');
  });

  test('concurrent explicit offers never exceed the three-match catalogue',
      () async {
    storeAssociation();
    await sync.restore();
    final matches = [
      for (final label in ['A45', 'B35', 'C30', 'D25']) await draft(label, 30)
    ];
    final results = await Future.wait(
        matches.map((m) => sync.offerMatchDocument(m.matchId)));
    expect(results.where((result) => result == 'offered'), hasLength(3));
    expect(results.where((result) => result == 'capacity'), hasLength(1));
    expect((await post(packet()))['matches'], hasLength(3));
  });

  test('phone restart binds the same endpoint and syncs without pairing',
      () async {
    storeAssociation();
    await sync.restore();
    final match = await draft('C30', 30);
    final endpoint = Uri.parse('http://${sync.endpoint}');
    final associationFile = DeviceAssociationStore(root).file;
    final originalAssociation = associationFile.readAsStringSync();
    expect(await sync.offerMatchDocument(match.matchId), 'offered');
    final original = await post(packet(matchId: match.matchId));
    await sync.close();
    http.close(force: true);
    http = HttpClient();
    await start(port: endpoint.port);

    expect(sync.endpoint, endpoint.authority);
    expect(sync.visualPairing!.sessionId, isNull);
    expect(sync.visualPairing!.activeSessionId, association);
    // Temporary offers expire across process restart; the pairing and issued
    // document do not. Selecting the match again must replay the same bytes.
    expect((await post(packet()))['matches'], isEmpty);
    expect(await sync.offerMatchDocument(match.matchId), 'offered');
    final replay = await post(packet(matchId: match.matchId));
    expect(replay['canonical'], original['canonical']);
    expect(replay['documentHash'], original['documentHash']);
    expect(associationFile.readAsStringSync(), originalAssociation);
    expect(sync.listenerBinds, 1);
  });

  test('a temporarily busy startup port recovers without opening Settings',
      () async {
    storeAssociation();
    await sync.close();
    final blocker = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final port = blocker.port;
    Future<void>? release;
    try {
      await start(
        port: port,
        beforeRestore: () => sync.visualPairing!.addListener(() {
          if (sync.visualPairing!.status == 'offline') {
            release ??= blocker.close(force: true);
          }
        }),
      );
      expect(release, isNotNull);
      await release;
      expect(sync.visualPairing!.activeSessionId, association);
      expect(sync.visualPairing!.sessionId, isNull);
      expect(sync.visualPairing!.status, 'idle');
      expect(sync.listenerBinds, 1);
      expect((await post(packet()))['disposition'], 'prepared');
    } finally {
      await (release ?? blocker.close(force: true));
    }
  });

  test(
      'HW-004 synthetic roster approaches the software cap without crossing it',
      () async {
    storeAssociation();
    await sync.restore();
    TeamSquad squad(int count) => TeamSquad(players: [
          for (var n = 1; n <= count; n++)
            Player(
              playerId: const Uuid().v4(),
              shirtNumber: n,
              name:
                  '${List.filled(78, 'Ș').join()}${n.toString().padLeft(2, '0')}',
            ),
        ]);
    final near = await draft('Near', 45);
    final over = await draft('Over', 45);
    await db.upsertMatch(
        near.copyWith(squads: Squads(home: squad(24), away: squad(24))));
    await db.upsertMatch(
        over.copyWith(squads: Squads(home: squad(25), away: squad(25))));
    for (final match in [near, over]) {
      expect(await sync.offerMatchDocument(match.matchId), 'offered');
    }
    final reply = await post(packet(matchId: near.matchId));
    final size = utf8.encode(reply['canonical']! as String).length;
    expect(size, inInclusiveRange(15500, maxMatchDocumentCanonicalBytes));
    expect(
        (await post(packet(matchId: over.matchId)))['reason'], 'document-size');
    expect(await db.readIssuedMatchDocument(over.matchId), isNull);
  });

  test('wrong, missing, corrupt and stale association refuse both routes',
      () async {
    final a = await draft('A45', 45);
    final legacy = newLocalMatch(DateTime.utc(2026, 12, 6)).copyWith(
      teams: const Teams(
        home: Team(teamId: pairHomeTeamId, name: 'Legacy home'),
        away: Team(teamId: pairAwayTeamId, name: 'Legacy away'),
      ),
    );
    await db.upsertMatch(legacy);
    final legacyFile = File('${root.path}/$pairWatchCorrelationName');
    final legacyBytes = jsonEncode({'matchId': legacy.matchId});
    legacyFile.writeAsStringSync(legacyBytes, flush: true);
    expect(await sync.offerMatchDocument(a.matchId), 'association');
    final historical = File('${root.path}/forref_watch_visual_pair_v1.json');
    historical.writeAsStringSync('historical-vpc', flush: true);
    // Opening the listener can start a comparison. It does not write the
    // current association, and neither the legacy proof nor the historical
    // VPC file can admit a document.
    expect(await sync.startVisualPairing(), isTrue);
    expect((await post(packet()))['reason'], 'association-pending');
    expect(
        File('${root.path}/$deviceAssociationFileName').existsSync(), isFalse);
    expect(historical.readAsStringSync(), 'historical-vpc');
    storeAssociation();
    await sync.restore();
    expect(await sync.offerMatchDocument(a.matchId), 'offered');
    expect(
        (await post(packet(watchId: other)))['reason'], 'association-mismatch');
    expect(
        (await post(
            packet(matchId: a.matchId, associationId: other)))['reason'],
        'association-mismatch');
    expect(
        (await post({...packet(), 'matchId': a.matchId}))['reason'], 'message');
    expect(
        (await post(
            {...packet(matchId: a.matchId), 'protocolVersion': 2}))['reason'],
        'protocol-version');
    final file = DeviceAssociationStore(root).file;
    file.writeAsStringSync('{"partial":true}', flush: true);
    expect((await post(packet(matchId: a.matchId)))['reason'],
        'association-storage');
    expect(await db.readIssuedMatchDocument(a.matchId), isNull);
    expect(legacyFile.readAsStringSync(), legacyBytes);
    expect(await db.readMatchDocumentOrigin(legacy.matchId), isNull);
  });

  test('revocation survives restart; only a newly approved peer may discover',
      () async {
    storeAssociation();
    await sync.restore();
    final draftMatch = await draft('A45', 45);
    final id = draftMatch.matchId;
    expect(await sync.offerMatchDocument(id), 'offered');
    final issued = await post(packet(matchId: id));

    Map<String, Object?> reconcile(String session,
            {String candidate = watch, bool revoked = false}) =>
        {
          'protocolVersion': 2,
          'operation': 'pair.visual.reconcile',
          'sessionId': session,
          'phoneInstallationId': phone,
          'watchInstallationId': candidate,
          'revoked': revoked,
        };

    expect(await sync.unpairVisualWatch(association), isTrue);
    expect((await post(packet()))['reason'], 'association-revoked');
    await sync.close();
    await start();
    expect((await post(reconcile(association)))['revoked'], isTrue);
    expect((await post(packet(matchId: id)))['reason'], 'association-revoked');

    Future<String> approve(String candidate) async {
      expect(await sync.startVisualPairing(), isTrue);
      final preview = await post({
        'protocolVersion': 2,
        'operation': 'pair.visual.poll',
        'watchInstallationId': candidate,
      });
      final visual = (preview['visual']! as Map).cast<String, Object?>();
      expect(visual.containsKey('mode'), isFalse);
      expect(visual['phase'], 'compare');
      final session = visual['sessionId']! as String;
      expect(sync.visualPairing!.confirm(session), isTrue);
      expect(
          (await post({
            'protocolVersion': 2,
            'operation': 'pair.visual.ack',
            'sessionId': session,
            'phoneInstallationId': phone,
            'watchInstallationId': candidate,
          }))['disposition'],
          'verified');
      return session;
    }

    final same = await approve(watch);
    expect(same, isNot(association));
    expect((await post(packet()))['reason'], 'association-mismatch');
    expect((await post(reconcile(association, revoked: true)))['reason'],
        'association-mismatch');
    expect(
        (await post(
            reconcile(same, candidate: other, revoked: true)))['reason'],
        'association-mismatch');
    expect(await sync.offerMatchDocument(id), 'offered');
    expect((await post(packet(associationId: same)))['matches'], hasLength(1));
    final replay = await post(packet(matchId: id, associationId: same));
    expect(replay['canonical'], issued['canonical']);
    expect(replay['documentHash'], issued['documentHash']);

    expect((await post(reconcile(same, revoked: true)))['revoked'], isTrue);
    expect((await post(packet(associationId: same)))['reason'],
        'association-revoked');
    final replacement = await approve(other);
    expect(await sync.offerMatchDocument(id), 'recipient');
    expect(
        (await post(packet(
            matchId: id,
            watchId: other,
            associationId: replacement)))['reason'],
        'not-offered');
    expect(
        (await db.readIssuedMatchDocument(id))!.canonical, issued['canonical']);
    expect(await composition.boundary.durableStore.readCommittedForMatch(id),
        isEmpty);
    expect(sync.listenerBinds, 1);
  });

  test('interrupted seal, lost response and fresh exchange keep exact bytes',
      () async {
    storeAssociation();
    await sync.restore();
    final a = await draft('A45', 45);
    expect(await sync.offerMatchDocument(a.matchId), 'offered');
    db.beforeDocumentSealCommitForTest = () async => throw StateError('cut');
    expect((await post(packet(matchId: a.matchId)))['reason'], 'storage');
    expect(await db.readIssuedMatchDocument(a.matchId), isNull);
    expect(
        (await db.readMatchDocumentOrigin(a.matchId))!.issuanceBinding, isNull);
    final entered = Completer<void>();
    final release = Completer<void>();
    db.beforeDocumentSealCommitForTest = () async {
      entered.complete();
      await release.future;
    };
    final lost = await http.postUrl(Uri.parse(
      'http://${sync.endpoint}$forrefWatchTransportPath',
    ));
    lost.write(jsonEncode(packet(matchId: a.matchId)));
    final interrupted = expectLater(lost.close(), throwsA(isA<StateError>()));
    await entered.future;
    lost.abort(StateError('receiver disconnected'));
    release.complete();
    await interrupted;
    final retry = await post(packet(matchId: a.matchId));
    db.beforeDocumentSealCommitForTest = null;
    final exact = (await db.readIssuedMatchDocument(a.matchId))!;
    expect(retry['documentHash'], exact.documentHash);
    expect(retry['canonical'], exact.canonical);
    await sync.close();
    await start();
    expect((await post(packet(matchId: a.matchId)))['reason'], 'not-offered');
    expect(await sync.offerMatchDocument(a.matchId), 'offered');
    expect(
        (await post(packet(matchId: a.matchId)))['canonical'], exact.canonical);
  });

  test('a reused outstanding correlation cannot consume another match',
      () async {
    storeAssociation();
    await sync.restore();
    final a = await draft('A45', 45);
    final b = await draft('B35', 35);
    expect(await sync.offerMatchDocument(a.matchId), 'offered');
    expect(await sync.offerMatchDocument(b.matchId), 'offered');
    final entered = Completer<void>();
    final release = Completer<void>();
    db.beforeDocumentSealCommitForTest = () async {
      entered.complete();
      await release.future;
    };
    final request = packet(matchId: a.matchId);
    final inflight = post(request);
    await entered.future;
    try {
      final crossed = await post({...request, 'matchId': b.matchId});
      expect(crossed['reason'], 'request-conflict');
    } finally {
      release.complete();
    }
    expect((await inflight)['matchId'], a.matchId);
    expect(await db.readIssuedMatchDocument(b.matchId), isNull);
  });
}
