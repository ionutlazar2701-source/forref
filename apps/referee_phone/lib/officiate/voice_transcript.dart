import 'dart:convert';
import 'dart:typed_data';

import 'package:referee_phone/officiate/voice_opus.dart';

const maxVoiceBytes = 90000;
const maxVoiceText = 128000;

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);
final _audio = RegExp(r'^[A-Za-z0-9+/]+={0,2}$');

/// Reads one watch recording into words. It never writes a match or rehearsal.
class VoiceTranscript {
  VoiceTranscript({
    Int16List? Function(Uint8List bytes)? decode,
    this.transcribe,
  }) : decode = decode ?? decodeZeppOpus;

  final Int16List? Function(Uint8List bytes) decode;
  final Future<String?> Function(Int16List pcm, int rate)? transcribe;

  Future<Map<String, Object?>> handle(Map<String, Object?>? body) async {
    if (body == null || body['operation'] != 'voice.transcribe') {
      return _fail('message');
    }
    final matchId = body['matchId'];
    final audio = body['audio'];
    if (matchId is! String ||
        matchId.length != 36 ||
        !_uuid.hasMatch(matchId)) {
      return _fail('message');
    }
    if (audio is! String ||
        audio.length < 4 ||
        audio.length > maxVoiceText ||
        audio.length % 4 != 0 ||
        !_audio.hasMatch(audio)) {
      return _fail('message');
    }
    Uint8List bytes;
    try {
      bytes = base64Decode(audio);
    } on FormatException {
      return _fail('message');
    }
    if (bytes.isEmpty || bytes.length > maxVoiceBytes) return _fail('message');
    final framed = readZeppOpus(bytes);
    if (!framed.ok) return _fail(framed.reason!);
    final pcm = decode(bytes);
    if (pcm == null || pcm.isEmpty) return _fail('codec');
    final words = await transcribe?.call(pcm, zeppOpusRate);
    final transcript = _clean(words);
    if (transcript == null) return _fail('speech');
    return {
      'ok': true,
      'disposition': 'transcript',
      'transcript': transcript,
      'saved': false,
      'durable': false,
    };
  }
}

String? _clean(String? value) {
  if (value == null) return null;
  final transcript = value
      .replaceAll(RegExp(r'\[unk\]', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (transcript.isEmpty || transcript.length > 240) return null;
  return transcript;
}

Map<String, Object?> _fail(String reason) => {
      'ok': false,
      'disposition': 'refused',
      'reason': reason,
      'saved': false,
      'durable': false,
    };
