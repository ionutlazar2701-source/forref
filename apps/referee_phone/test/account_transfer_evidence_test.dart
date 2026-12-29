import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/account/account_store.dart';
import 'package:referee_phone/features/account/transfer_evidence.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';
import 'package:referee_phone/officiate/watch_snapshot.dart';

void main() {
  const peer = VerifiedWatchAssociation(
      associationId: 'a',
      phoneInstallationId: 'phone',
      watchInstallationId: 'watch');
  const other = VerifiedWatchAssociation(
      associationId: 'a',
      phoneInstallationId: 'phone',
      watchInstallationId: 'other');
  const id = '12345678-0000-0000-0000-000000000001';
  const second = '12345678-0000-0000-0000-000000000002';
  final hash = 'a' * 64;
  final complete = <String, dynamic>{
    'associationId': 'a',
    'phoneInstallationId': 'phone',
    'watchInstallationId': 'watch',
    'seq': 6,
    'requestId': second,
    'complete': true,
    'matches': [
      {'id': id, 'hash': hash}
    ],
    'plans': [
      [id, hash]
    ],
    'recordings': [],
    'preferences': const WatchPreferenceDraft().toJson(),
    'summary': {
      'matchesStored': 1,
      'plansStored': 1,
      'sessionsPending': 0,
      'sessionsReceived': 0,
      'transfers': []
    }
  };
  final plan = TransferEvidence(peer, 5, planId: id, planHash: hash);
  const match = TransferEvidence(peer, 5, matchId: id);
  const receive = TransferEvidence(peer, 5);
  const preferences =
      TransferEvidence(peer, 5, preferences: WatchPreferenceDraft());
  test('No confirmation from an existing, older, malformed or absent report',
      () {
    for (final attempt in [plan, match, receive, preferences]) {
      expect(attempt.read(peer, null), TransferState.waiting);
      for (final seq in [4, 5]) {
        expect(attempt.read(peer, {...complete, 'seq': seq}),
            TransferState.waiting);
      }
      expect(attempt.read(peer, {...complete, 'requestId': ''}),
          TransferState.waiting);
      expect(attempt.read(peer, {...complete, 'complete': false}),
          TransferState.partial);
    }
  });
  test(
      'Revocation, stale peer and reports belonging to another peer fail closed',
      () {
    expect(plan.read(null, complete), TransferState.disconnected);
    expect(plan.read(other, complete), TransferState.disconnected);
    for (final field in [
      'associationId',
      'phoneInstallationId',
      'watchInstallationId'
    ]) {
      expect(plan.read(peer, {...complete, field: 'changed'}),
          TransferState.disconnected);
    }
    expect(const TransferEvidence(null, 0).read(peer, complete),
        TransferState.disconnected);
  });
  test(
      'Complete report must name the exact plan revision, match or applied preferences',
      () {
    expect(
        plan.read(peer, {
          ...complete,
          'plans': [
            [id, 'b' * 64]
          ]
        }),
        TransferState.missing);
    expect(
        plan.read(peer, {
          ...complete,
          'plans': [
            [second, hash]
          ]
        }),
        TransferState.missing);
    expect(
        match.read(peer, {
          ...complete,
          'matches': [
            {'id': second, 'hash': hash}
          ]
        }),
        TransferState.missing);
    expect(
        preferences.read(peer, {
          ...complete,
          'preferences':
              const WatchPreferenceDraft(time: WatchTimeMode.remaining).toJson()
        }),
        TransferState.missing);
    expect(receive.read(peer, {...complete, 'summary': null}),
        TransferState.missing);
    expect(
        receive.read(peer, {
          ...complete,
          'summary': {...complete['summary'] as Map, 'sessionsPending': 1}
        }),
        TransferState.waiting);
  });
  test(
      'Only a fresh verified inventory completes the attempt, including after reload',
      () {
    final root = Directory.systemTemp.createTempSync('account-inventory-');
    addTearDown(() => root.deleteSync(recursive: true));
    final store = WatchSnapshotStore(root, peer);
    expect(store.accept(complete), isTrue);
    expect(store.accept(complete), isFalse);
    final persisted = WatchSnapshotStore(root, peer).snapshot;
    for (final attempt in [plan, match, receive, preferences]) {
      expect(attempt.read(peer, persisted), TransferState.confirmed);
    }
    expect(const TransferEvidence(peer, 6).read(peer, persisted),
        TransferState.waiting);
  });
}
