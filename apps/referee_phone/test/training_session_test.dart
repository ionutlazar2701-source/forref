import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/features/training/training_pages.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';
import 'package:referee_phone/officiate/training_exchange.dart';
import 'package:referee_phone/officiate/watch_transport_gateway.dart';
import 'package:referee_phone/routing/app_router.dart';
import 'package:referee_phone/training/training_session.dart';
import 'package:referee_phone/training/training_store.dart';

const _t0 = 1700000000000;
const _planId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _executionA = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
const _executionB = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';

Map<String, Object?> acceptancePlan() => {
      'schema': trainingPlanSchema,
      'planId': _planId,
      'revision': 1,
      'name': 'Interval',
      'blocks': [
        {
          'id': '11111111-1111-4111-8111-111111111111',
          'role': 'warmup',
          'name': 'Warm-up',
          'durationMs': 600000,
        },
        {
          'id': '22222222-2222-4222-8222-222222222222',
          'role': 'repeat',
          'name': 'Intervals',
          'repetitions': 6,
          'blocks': [
            {
              'id': '33333333-3333-4333-8333-333333333333',
              'role': 'work',
              'name': 'Work',
              'durationMs': 60000,
            },
            {
              'id': '44444444-4444-4444-8444-444444444444',
              'role': 'recovery',
              'name': 'Recovery',
              'durationMs': 90000,
            },
          ],
        },
        {
          'id': '55555555-5555-4555-8555-555555555555',
          'role': 'cooldown',
          'name': 'Cooldown',
          'durationMs': 300000,
        },
      ],
    };

void main() {
  test('a new training plan opens without treating the request as a match id', () {
    const request = TrainingEditRequest(template: true);
    final route = AppRouter.onGenerateRoute(
      const RouteSettings(name: AppRouter.trainingEditPath, arguments: request),
    );
    expect(route, isNotNull);
    expect(route!.settings.arguments, same(request));

    final named = AppRouter.onGenerateRoute(
      const RouteSettings(name: AppRouter.trainingPath),
    );
    expect(named, isNotNull);
    final history = AppRouter.onGenerateRoute(
      const RouteSettings(name: AppRouter.trainingHistoryPath),
    );
    expect(history, isNotNull);
  });

  test('the 30 minute plan projects through sleep, pause, and completion', () {
    final plan = parseTrainingPlan(acceptancePlan());
    expect(plan, isNotNull);
    expect(trainingHash(plan!), 'a5f6d7869dee2cfc42de40b41e402e3ae6d7154a800801a662d9d2d242c378b8');
    expect(plannedDurationMs(plan), 30 * 60 * 1000);
    expect(formatTrainingClock(plannedDurationMs(plan)), '30:00');
    expect(expandTrainingPlan(plan), hasLength(14));
    expect(parseTrainingPlan({...acceptancePlan(), 'name': '   '}), isNull);

    final session = startTraining(plan, _executionA, _t0)!;
    final slept = projectTraining(session, _t0 + 601000);
    expect(slept['ok'], isTrue);
    expect(slept['uncertain'], isFalse);
    expect((slept['step'] as Map)['name'], 'Work');
    expect((slept['step'] as Map)['repeatIndex'], 1);
    expect((slept['step'] as Map)['repeatTotal'], 6);
    expect(slept['remainingMs'], 59000);
    expect((slept['next'] as Map)['name'], 'Recovery');
    expect((slept['next'] as Map)['durationMs'], 90000);

    final paused = pauseTraining(session, _t0 + 60000)!;
    final resumed = resumeTraining(paused, _t0 + 180000)!;
    final afterPause = projectTraining(resumed, _t0 + 720000);
    expect((afterPause['step'] as Map)['name'], 'Work');
    expect(afterPause['remainingMs'], 60000);

    final early = endTraining(resumed, _t0 + 14 * 60 * 1000, 'ended-early')!;
    final earlyView = projectTraining(early, (early['end'] as Map)['atUtc'] as int);
    expect(earlyView['status'], 'ended-early');
    expect(earlyView['finished'], isFalse);
    expect(earlyView['completedSteps'], 2);
    expect((earlyView['step'] as Map)['role'], 'recovery');
    expect(earlyView['activeMs'], 12 * 60 * 1000);
    expect(endTraining(early, _t0 + 30 * 60 * 1000, 'completed'), isNull);

    final done = endTraining(session, _t0 + 30 * 60 * 1000, 'completed')!;
    final doneView = projectTraining(done, (done['end'] as Map)['atUtc'] as int);
    expect(doneView['status'], 'completed');
    expect(doneView['finished'], isTrue);
    expect(doneView['activeMs'], 30 * 60 * 1000);
    expect(doneView['completedSteps'], 14);

    final second = startTraining(plan, _executionB, _t0 + 100)!;
    expect(second['planHash'], session['planHash']);
    expect(second['executionId'], isNot(session['executionId']));
    final edited = parseTrainingPlan({...plan, 'name': 'Changed', 'revision': 2})!;
    expect(trainingHash(edited), isNot(session['planHash']));
    expect(session['planName'], 'Interval');

    final measured = {
      ...done,
      'metrics': {
        'hrSamples': 2,
        'hrSum': 300,
        'hrMax': 160,
        'distanceMeters': 1234,
        'maxSpeedMps': 3.2,
        'trackPoints': 2,
        'trackTruncated': false,
      },
      'track': [
        [0, 44.4268, 26.1025],
        null,
        [5000, 44.4271, 26.1025],
      ],
    };
    final reading = readTrainingMeasure(measured);
    expect(reading.hrMax, 160);
    expect(reading.hrAvg, 150);
    expect(reading.distanceKm, '1.23');
    expect(reading.speedKmh, '11.5');
    expect(reading.trackPoints, 2);
    expect(reading.hasTrack, isTrue);
    final blank = readTrainingMeasure(done);
    expect(blank.hrMax, isNull);
    expect(blank.distanceKm, isNull);
    expect(blank.speedKmh, isNull);
    expect(blank.hasTrack, isFalse);
  });

  test('match warm-up uses the pinned plan outside the Train queue', () async {
    final root = await Directory.systemTemp.createTemp('forref_match_warmup_');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = TrainingStore(root);
    final plan = store.savePlan(acceptancePlan())!;
    const match = '77777777-7777-4777-8777-777777777777';
    const other = '88888888-8888-4888-8888-888888888888';
    expect(store.assignWarmup(match, _planId), isTrue);
    final edited = store.savePlan({...acceptancePlan(), 'name': 'New plan'})!;
    const pair = VerifiedWatchAssociation(
      associationId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
      phoneInstallationId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      watchInstallationId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
    );
    final exchange = TrainingExchange(store: store, pairing: _Pair(pair));
    final scope = {
      'protocolVersion': 1,
      'requestId': 'dddddddd-dddd-4ddd-8ddd-ddddddddddd1',
      'associationId': pair.associationId,
      'phoneInstallationId': pair.phoneInstallationId,
      'watchInstallationId': pair.watchInstallationId,
      'operation': 'training.plan.pull',
    };
    final reply = exchange.handle({...scope, 'warmupMatches': [match, other]});
    expect(reply['plans'], isEmpty);
    expect(reply['warmups'], {match: trainingHash(plan), other: null});
    expect(exchange.handle({...scope, 'warmupMatches': [42]})['ok'], isFalse);
    final query = {...scope, 'warmupMatchId': match, 'planHash': trainingHash(plan)};
    final gateway = WatchTransportGateway(port: 0);
    gateway.register(WatchTransportRoute.training, (body) async => exchange.handle(body));
    expect(await gateway.start(), isTrue);
    addTearDown(gateway.close);
    final client = HttpClient();
    addTearDown(client.close);
    Future<Map<String, dynamic>> send(Map<String, Object?> packet) async {
      final request = await client.post('127.0.0.1',
          int.parse(gateway.endpoint.split(':').last), forrefWatchTransportPath);
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(packet));
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      expect(response.statusCode, 200);
      return jsonDecode(body) as Map<String, dynamic>;
    }

    final saved = await send(query);
    expect(saved['warmupMatchId'], match);
    expect(saved['requestId'], scope['requestId']);
    expect((saved['plans'] as List).single, trainingWirePlan(plan));
    expect(exchange.handle({...query, 'planHash': trainingHash(edited)})['ok'], isFalse);
    expect(exchange.handle({...query, 'warmupMatchId': other})['ok'], isFalse);
    expect(exchange.handle({...query, 'phoneInstallationId': other})['ok'], isFalse);
    expect(store.assignWarmup(other, _planId), isTrue);
    final ended = endTraining(startTraining(plan, _executionA, _t0)!,
        _t0 + 30000, 'ended-early')!;
    final result = {
      ...scope,
      'operation': 'training.result.push',
      'warmupMatchId': match,
      'execution': ended,
    };
    expect(exchange.handle({...result, 'warmupMatchId': other})['ok'], isFalse);
    expect(exchange.handle({...result, 'execution': {...ended, 'steps': []}})['ok'], isFalse);
    expect(store.readExecutions(), isEmpty);
    final confirmed = await send(result);
    expect(confirmed['warmupMatchId'], match);
    expect(confirmed['synced'], isTrue);
    expect(TrainingStore(root).warmup(match)?.executionId, _executionA);
    expect(exchange.handle(result)['disposition'], 'duplicate');
    expect(exchange.handle({...result, 'execution': {...ended, 'executionId': _executionB}})['ok'], isFalse);
    expect(store.readExecutions(), hasLength(1));
    expect(store.removeWarmup(other), isTrue);
    expect(exchange.handle({...scope, 'warmupMatches': [other]})['warmups'], {other: null});
  });

  test('transfer stores one plan and one execution, and a repeat is not a second result', () async {
    final root = await Directory.systemTemp.createTemp('forref_training_');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = TrainingStore(root);
    final plan = store.savePlan(acceptancePlan())!;
    expect(store.watchState(_planId), 'local');
    final pair = _Pair(
      const VerifiedWatchAssociation(
        associationId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
        phoneInstallationId: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        watchInstallationId: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
      ),
    );
    final target = (association: pair.current!.associationId, installation: pair.current!.watchInstallationId);
    expect(store.offer(_planId, target: target), 'offered');
    expect(store.offeredPlans(target: target), hasLength(1));
    final exchange = TrainingExchange(store: store, pairing: pair);
    final scope = {
      'protocolVersion': 1,
      'requestId': 'dddddddd-dddd-4ddd-8ddd-ddddddddddd1',
      'associationId': pair.current!.associationId,
      'phoneInstallationId': pair.current!.phoneInstallationId,
      'watchInstallationId': pair.current!.watchInstallationId,
    };
    final pulled = exchange.handle({...scope, 'operation': 'training.plan.pull'});
    expect(pulled['ok'], isTrue);
    expect(pulled['requestId'], scope['requestId']);
    final wired = (pulled['plans'] as List).single as Map;
    expect(wired.containsKey('instruction'), isFalse);
    expect((pulled['hashes'] as List).single, trainingHash(plan));
    expect(exchange.handle({...scope, 'operation': 'training.plan.stored', 'planId': _planId, 'revision': 1, 'planHash': 'ab'}), {'ok': false, 'reason': 'message'});
    expect(store.watchState(_planId), 'offered');
    final stored = exchange.handle({
      ...scope,
      'operation': 'training.plan.stored',
      'planId': _planId,
      'revision': 1,
      'planHash': trainingHash(plan),
    });
    expect(stored['ok'], isTrue);
    expect(stored['requestId'], scope['requestId']);
    expect(stored['planHash'], trainingHash(plan));
    expect(store.watchState(_planId), 'stored');
    expect(store.offeredPlans(target: target), isEmpty);

    final session = startTraining(plan, _executionA, _t0)!;
    final ended = endTraining(session, _t0 + 30 * 60 * 1000, 'completed')!;
    final other = startTraining(plan, _executionB, _t0 + 100)!;
    final otherEnded = endTraining(other, _t0 + 100 + 14 * 60 * 1000, 'ended-early')!;
    ended['pulseV1'] = '003a12v6!000001fp7d';
    ended['pulsePartial'] = false;
    expect(validRecordedTraining({...ended, 'pulseV1': '12?'}), isFalse);
    expect(validRecordedTraining({...ended, 'pulseV1': '!zzzzzzzzzz'}), isFalse);
    final received = exchange.handle({...scope, 'operation': 'training.result.push', 'execution': ended});
    final pulse = store.readExecutions().single['pulseV1'] as String;
    expect(trainingPulseChanges(pulse).toList(), [
      (elapsedMs: 0, bpm: 148),
      (elapsedMs: 250, bpm: 150),
      (elapsedMs: 12250, bpm: 151),
    ]);
    expect(received['disposition'], 'received');
    expect(received['synced'], isTrue);
    expect(received['planName'], 'Interval');
    expect(received['reason'], 'completed');
    expect(received['activeMs'], 30 * 60 * 1000);
    expect(received['planHash'], trainingHash(plan));
    expect(received['executionId'], _executionA);
    expect(received['requestId'], scope['requestId']);
    final duplicate = exchange.handle({...scope, 'operation': 'training.result.push', 'execution': ended});
    expect(duplicate['disposition'], 'duplicate');
    expect(duplicate['synced'], isTrue);
    expect(duplicate['executionId'], _executionA);
    expect(duplicate['requestId'], scope['requestId']);
    final early = exchange.handle({...scope, 'operation': 'training.result.push', 'execution': otherEnded});
    expect(early['disposition'], 'received');
    expect(early['reason'], 'ended-early');
    expect(early['synced'], isTrue);
    expect(store.readExecutions(), hasLength(2));
    final changed = Map<String, Object?>.from(ended)..['planName'] = 'Other';
    expect(exchange.handle({...scope, 'operation': 'training.result.push', 'execution': changed})['reason'], 'conflict');
    expect(store.readExecutions().first['planName'], 'Interval');

    final revised = store.savePlan({...plan, 'name': 'Changed'})!;
    expect(revised['revision'], 2);
    expect(store.watchState(_planId), 'local');
    expect(store.readExecutions().first['planName'], 'Interval');
    expect(store.readExecutions().first['planHash'], trainingHash(plan));

    final file = File('${root.path}/forref_training_executions_v1.json');
    file.writeAsStringSync('{incomplete');
    expect(exchange.handle({...scope, 'operation': 'training.result.push', 'execution': ended})['reason'], 'storage');
    expect(file.readAsStringSync(), '{incomplete');

    File('${root.path}/forref_training_plans_v1.json').writeAsStringSync('{');
    expect(store.readPlans(), isEmpty);
    expect(store.readExecutions, throwsFormatException);
    expect(projectTraining(const {}, _t0)['uncertain'], isTrue);

    final gateway = WatchTransportGateway(port: 0);
    gateway.register(WatchTransportRoute.training, (body) async => exchange.handle(body));
    expect(await gateway.start(), isTrue);
    addTearDown(gateway.close);
    final port = gateway.endpoint.split(':').last;
    final client = HttpClient();
    addTearDown(client.close);
    final request = await client.post('127.0.0.1', int.parse(port), forrefWatchTransportPath);
    request.headers.contentType = ContentType.json;
    request.write('{"protocolVersion":1,"operation":"memory.return"}');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    expect(response.statusCode, 409);
    expect(body.contains('disabled'), isTrue);
  });
}

class _Pair implements ActiveWatchAssociation {
  _Pair(this.current);

  VerifiedWatchAssociation? current;

  @override
  VerifiedWatchAssociation? readVerifiedAssociation() => current;

  @override
  String get associationFailure => 'association-absent';
}
