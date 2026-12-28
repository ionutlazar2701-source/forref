/// v1 wall milliseconds, centimetres. A movement observation is an interval,
/// never an instantaneous velocity or an accelerometer measurement.
typedef Edge = ({int from, int to, int cm});
typedef Beat = ({int ms, int bpm});

bool validWords(Object? data, int width, int limit) =>
    data is String &&
    data.length <= limit &&
    data.length % width == 0 &&
    !RegExp('[^0-9a-z]').hasMatch(data);

Iterable<Edge> movementEdges(String data) sync* {
  if (!validWords(data, 12, 132000)) throw const FormatException('motion');
  for (var i = 0; i < data.length; i += 12) {
    final end = int.parse(data.substring(i, i + 6), radix: 36);
    final dt = int.parse(data.substring(i + 6, i + 9), radix: 36);
    final cm = int.parse(data.substring(i + 9, i + 12), radix: 36);
    if (dt < 1000 || dt > 15000 || dt > end || cm > (dt * 1.2).round()) {
      throw const FormatException('edge');
    }
    yield (from: end - dt, to: end, cm: cm);
  }
}

Iterable<Beat> observedPulse(String data) sync* {
  if (!validWords(data, 8, 92000)) throw const FormatException('pulse');
  for (var i = 0; i < data.length; i += 8) {
    final bpm = int.parse(data.substring(i + 6, i + 8), radix: 36);
    if (bpm < 30 || bpm > 230) throw const FormatException('bpm');
    yield (ms: int.parse(data.substring(i, i + 6), radix: 36), bpm: bpm);
  }
}

bool validDevice(Object? name) =>
    name is String &&
    name.length <= 48 &&
    !RegExp('[^a-zA-Z0-9 _.-]').hasMatch(name);
