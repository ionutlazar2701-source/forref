import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:referee_phone/officiate/voice_engine.dart';
import 'package:referee_phone/officiate/voice_opus.dart';
import 'package:referee_phone/officiate/voice_transcript.dart';
import 'package:referee_phone/officiate/watch_transport_gateway.dart';

const matchId = '11111111-1111-4111-8111-111111111111';

Uint8List _frames(int count, int payload) {
  final builder = BytesBuilder();
  for (var index = 0; index < count; index += 1) {
    final header = ByteData(8)..setUint32(0, payload);
    builder.add(header.buffer.asUint8List());
    builder.add(Uint8List(payload));
  }
  return builder.toBytes();
}

void main() {
  test('the phone returns words and does not claim the card was saved',
      () async {
    final gateway = WatchTransportGateway(port: 0);
    final client = HttpClient();
    addTearDown(gateway.close);
    addTearDown(() => client.close(force: true));
    gateway.register(
      WatchTransportRoute.voiceTranscript,
      VoiceTranscript(
        decode: (_) => Int16List.fromList([1, -1, 2]),
        transcribe: (pcm, rate) async {
          if (pcm.isEmpty || rate != zeppOpusRate) return null;
          return '[unk] yellow card home number sixteen unsporting behavior';
        },
      ).handle,
    );
    expect(await gateway.start(), isTrue);

    Future<({int status, Map<String, Object?> body})> post(
      Map<String, Object?> body,
    ) async {
      final request = await client.postUrl(
        Uri.parse('http://${gateway.endpoint}$forrefWatchTransportPath'),
      );
      request.headers.contentType = ContentType.json;
      request.add(utf8.encode(jsonEncode(body)));
      final response = await request.close();
      final decoded = jsonDecode(await response.transform(utf8.decoder).join())
          as Map<String, Object?>;
      return (status: response.statusCode, body: decoded);
    }

    final audio = base64Encode(_frames(25, 900));
    expect(
        utf8
            .encode(jsonEncode({
              'protocolVersion': 1,
              'operation': 'voice.transcribe',
              'matchId': matchId,
              'audio': audio,
            }))
            .length,
        greaterThan(16384));
    final heard = await post({
      'protocolVersion': 1,
      'operation': 'voice.transcribe',
      'matchId': matchId,
      'audio': audio,
    });
    expect(heard.status, 200);
    expect(heard.body, {
      'ok': true,
      'disposition': 'transcript',
      'transcript': 'yellow card home number sixteen unsporting behavior',
      'saved': false,
      'durable': false,
    });

    final official = await post({
      'protocolVersion': 1,
      'operation': 'memory.return',
      'matchId': matchId,
    });
    expect(official.status, 409);
    expect(official.body['reason'], 'disabled');

    final sporting = await post({
      'protocolVersion': 1,
      'operation': 'pair.pending',
      'blob': 'x' * 20000,
    });
    expect(sporting.status, 409);
    expect(sporting.body['reason'], 'message');
  });

  test(
    'a recorded card phrase is read back as the confirmable words',
    () async {
      final file = File('test/fixtures/card_phrase.zepp.opus');
      final bytes = await file.readAsBytes();
      final framed = readZeppOpus(bytes);
      expect(framed.ok, isTrue);
      expect(framed.packets.length, greaterThan(100));
      final pcm = decodeZeppOpus(bytes);
      expect(pcm, isNotNull);
      var energy = 0;
      for (final sample in pcm!) {
        energy += sample * sample;
      }
      expect(energy / pcm.length, greaterThan(1000));
      final live = Platform.environment['FORREF_VOICE_PIPELINE'] == '1';
      final reply = await VoiceTranscript(
        transcribe: live
            ? readClosedCard
            : (decoded, rate) async {
                expect(decoded.length, pcm.length);
                expect(rate, zeppOpusRate);
                return '[unk] yellow card home number sixteen unsporting behavior';
              },
      ).handle({
        'operation': 'voice.transcribe',
        'matchId': matchId,
        'audio': base64Encode(bytes),
      });
      expect(reply['ok'], isTrue, reason: '$reply');
      expect(reply['saved'], isFalse);
      expect(reply['durable'], isFalse);
      final transcript = reply['transcript']! as String;
      if (live) debugPrint('FORREF_VOICE transcript=$transcript');
      expect(transcript, contains('yellow card'));
      expect(transcript, contains('home'));
      expect(transcript, contains('sixteen'));
      expect(transcript, contains('unsporting'));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
