import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/officiate/minimal_watch_association.dart';

void main() {
  test('explicit local unpair drops an already approved replacement', () async {
    final root = await Directory.systemTemp.createTemp('forref-unpair-');
    addTearDown(() => root.delete(recursive: true));
    const phone = '11111111-1111-4111-8111-111111111111';
    const watch = '22222222-2222-4222-8222-222222222222';
    const old = '33333333-3333-4333-8333-333333333333';
    final store = DeviceAssociationStore(root);
    final pairing = MinimalWatchAssociation(
      store: store,
      phoneInstallationId: phone,
    );
    addTearDown(pairing.dispose);
    expect(
      store.commit(const DeviceAssociationRecord(
        associationId: old,
        phoneInstallationId: phone,
        watchInstallationId: watch,
        paired: true,
      )),
      isTrue,
    );

    expect(pairing.start(), isTrue);
    expect(
      pairing.handle({
        'protocolVersion': 2,
        'operation': 'pair.visual.poll',
        'watchInstallationId': watch,
      })['ok'],
      isTrue,
    );
    final proposed = pairing.sessionId!;
    expect(pairing.confirm(proposed), isTrue);

    expect(pairing.unpair(sessionId: old), isTrue);
    expect(
      pairing.handle({
        'protocolVersion': 2,
        'operation': 'pair.visual.ack',
        'sessionId': proposed,
        'watchInstallationId': watch,
        'phoneInstallationId': phone,
      })['ok'],
      isFalse,
    );
    expect(store.read(phoneInstallationId: phone).revoked, isTrue);
    expect(pairing.readVerifiedAssociation(), isNull);
  });
}
