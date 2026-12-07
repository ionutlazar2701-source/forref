import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

// Zepp recordings are 16 kHz mono Opus. Each packet is a big-endian length,
// four ignored bytes, then the Opus packet. This splits that file and, when
// libopus is present, returns 16-bit PCM. It does not recognize speech.

const zeppOpusRate = 16000;
const _header = 8;
const _maxPacket = 1275;
const _maxPackets = 1500;
const _maxBytes = 256 * 1024;
const _maxSamples = zeppOpusRate * 30;

class ZeppFrames {
  ZeppFrames.ok(this.packets) : reason = null;
  ZeppFrames.bad(this.reason) : packets = const [];

  final List<Uint8List> packets;
  final String? reason;
  bool get ok => reason == null;
}

int _u32be(Uint8List bytes, int pos) =>
    (bytes[pos] << 24) |
    (bytes[pos + 1] << 16) |
    (bytes[pos + 2] << 8) |
    bytes[pos + 3];

({int length, int next})? _frameLength(Uint8List bytes, int index, int end) {
  if (index >= end) return null;
  final first = bytes[index];
  if (first < 252) return (length: first, next: index + 1);
  if (index + 1 >= end) return null;
  return (length: first + bytes[index + 1] * 4, next: index + 2);
}

bool _validPacket(Uint8List bytes) {
  final size = bytes.length;
  if (size < 1 || size > _maxPacket) return false;
  final code = bytes[0] & 3;
  if (code == 0) return true;
  if (code == 1) return (size - 1) % 2 == 0;
  if (code == 2) {
    final first = _frameLength(bytes, 1, size);
    return first != null && first.next + first.length <= size;
  }
  if (size < 2) return false;
  final count = bytes[1] & 0x3f;
  final padding = (bytes[1] & 0x40) != 0;
  final vbr = (bytes[1] & 0x80) != 0;
  if (count < 1) return false;
  var index = 2;
  var pad = 0;
  if (padding) {
    for (;;) {
      if (index >= size) return false;
      final piece = bytes[index];
      index += 1;
      pad += piece == 255 ? 254 : piece;
      if (piece != 255) break;
    }
  }
  if (index + pad > size) return false;
  final audioEnd = size - pad;
  if (!vbr) return (audioEnd - index) % count == 0;
  for (var frame = 0; frame < count - 1; frame += 1) {
    final coded = _frameLength(bytes, index, audioEnd);
    if (coded == null || coded.next + coded.length > audioEnd) return false;
    index = coded.next + coded.length;
  }
  return index <= audioEnd;
}

ZeppFrames readZeppOpus(Uint8List bytes) {
  if (bytes.length < _header || bytes.length > _maxBytes) {
    return ZeppFrames.bad('framing');
  }
  final packets = <Uint8List>[];
  var pos = 0;
  while (pos < bytes.length) {
    if (pos + _header > bytes.length) return ZeppFrames.bad('framing');
    final length = _u32be(bytes, pos);
    if (length < 1 || length > _maxPacket) return ZeppFrames.bad('framing');
    final start = pos + _header;
    final end = start + length;
    if (end > bytes.length) return ZeppFrames.bad('framing');
    final packet = Uint8List.sublistView(bytes, start, end);
    if (!_validPacket(packet)) return ZeppFrames.bad('packet');
    packets.add(packet);
    if (packets.length > _maxPackets) return ZeppFrames.bad('framing');
    pos = end;
  }
  if (packets.isEmpty) return ZeppFrames.bad('framing');
  return ZeppFrames.ok(packets);
}

class _Opus {
  _Opus(DynamicLibrary lib)
      : create = lib.lookupFunction<
            Pointer<Void> Function(Int32, Int32, Pointer<Int32>),
            Pointer<Void> Function(int, int, Pointer<Int32>)>(
          'opus_decoder_create',
        ),
        decode = lib.lookupFunction<
            Int32 Function(
              Pointer<Void>,
              Pointer<Uint8>,
              Int32,
              Pointer<Int16>,
              Int32,
              Int32,
            ),
            int Function(
              Pointer<Void>,
              Pointer<Uint8>,
              int,
              Pointer<Int16>,
              int,
              int,
            )>('opus_decode'),
        destroy = lib.lookupFunction<Void Function(Pointer<Void>),
            void Function(Pointer<Void>)>('opus_decoder_destroy');

  final Pointer<Void> Function(int, int, Pointer<Int32>) create;
  final int Function(
      Pointer<Void>, Pointer<Uint8>, int, Pointer<Int16>, int, int) decode;
  final void Function(Pointer<Void>) destroy;
}

_Opus? _opus;
bool _opusMissed = false;

_Opus? _library() {
  if (_opus != null) return _opus;
  if (_opusMissed) return null;
  try {
    _opus = _Opus(DynamicLibrary.open('libopus.so.0'));
  } on ArgumentError {
    _opusMissed = true;
    return null;
  }
  return _opus;
}

/// PCM from a Zepp Opus file, or null when the frames or libopus fail.
Int16List? decodeZeppOpus(Uint8List bytes) {
  final framed = readZeppOpus(bytes);
  if (!framed.ok) return null;
  final opus = _library();
  if (opus == null) return null;
  final err = calloc<Int32>();
  final decoder = opus.create(zeppOpusRate, 1, err);
  if (decoder == nullptr || err.value != 0) {
    calloc.free(err);
    if (decoder != nullptr) opus.destroy(decoder);
    return null;
  }
  // 120 ms at 16 kHz. A larger buffer is rejected by a decoder opened at 16 kHz.
  final pcm = calloc<Int16>(1920);
  final out = <int>[];
  try {
    for (final packet in framed.packets) {
      final data = calloc<Uint8>(packet.length);
      data.asTypedList(packet.length).setAll(0, packet);
      final count = opus.decode(decoder, data, packet.length, pcm, 1920, 0);
      calloc.free(data);
      if (count < 1) return null;
      out.addAll(pcm.asTypedList(count));
      if (out.length > _maxSamples) return null;
    }
  } finally {
    calloc.free(pcm);
    calloc.free(err);
    opus.destroy(decoder);
  }
  return out.isEmpty ? null : Int16List.fromList(out);
}
