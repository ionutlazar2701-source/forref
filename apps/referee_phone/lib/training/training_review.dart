import 'dart:math' as math;

import 'training_session.dart';
import 'training_store.dart';

int? knownTrainingDuration(Iterable<Object?> blocks) {
  var total = 0;
  for (final raw in blocks) {
    final block = raw as Map;
    if (block['role'] == 'repeat') {
      final one = knownTrainingDuration(block['blocks'] as List);
      if (one == null) return null;
      total += one * (block['repetitions'] as int);
    } else {
      final duration = block['durationMs'];
      if (duration is! int) return null;
      total += duration;
    }
  }
  return total;
}

String trainingDay(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

class TrainingRecording {
  TrainingRecording(this.execution);

  final TrainingJson execution;
  late final List<RecordedTrainingBlock> blocks =
      recordedTrainingBlocks(execution);
  late final TrainingMeasure measures = readTrainingMeasure(execution);
  late final TrainingTrack track = TrainingTrack.read(execution);

  String get id => execution['executionId'] as String;
  String get planId => execution['planId'] as String;
  String get name => execution['planName'] as String;
  int get start => execution['startedAtUtc'] as int;
  DateTime get date =>
      DateTime.fromMillisecondsSinceEpoch(start, isUtc: true).toLocal();
  bool get completed => (execution['end'] as Map)['reason'] == 'completed';
  int? get planned => knownTrainingDuration(blocks.map((block) => block.step));
  int get recorded =>
      blocks.fold(0, (total, block) => total + (block.activeMs ?? 0));

  /// Count each repetition only after all of its activities, including any
  /// recovery, complete. The snapshot can contain multiple separate groups.
  int get recordedRepetitions {
    var count = 0;
    for (var i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      final repeat = block.step['repeatIndex'];
      if (repeat == null || !block.completed) continue;
      final next =
          i + 1 == blocks.length ? null : blocks[i + 1].step['repeatIndex'];
      if (next != repeat) count++;
    }
    return count;
  }

  /// Match the exact expanded structure, ignoring local IDs and plan title.
  bool hasSameStructure(TrainingRecording other) {
    Object shape(TrainingRecording recording) => [
          for (final block in recording.blocks)
            [
              block.step['role'],
              block.step['name'],
              block.step['durationMs'],
              block.step['instruction'],
              block.step['repeatIndex'],
              block.step['repeatTotal'],
            ],
        ];
    return canonicalJson(shape(this)) == canonicalJson(shape(other));
  }

  late final TrackMovement? observedMovement = track.movement(
    0,
    ((execution['end'] as Map)['atUtc'] as int) - start,
  );

  /// A zero distance needs the same movement coverage as Performance.
  int? get recordedDistanceMeters {
    final metrics = execution['metrics'];
    final value = metrics is Map ? metrics['distanceMeters'] : null;
    return measures.distanceMeters ??
        (value is int && value == 0 && fullyCoveredMovement != null ? 0 : null);
  }

  TrackMovement? get fullyCoveredMovement {
    if (track.partial || recorded <= 0) return null;
    final movement = observedMovement;
    return movement?.observedMs == recorded ? movement : null;
  }

  final _intervals = <(int, int), TrackMovement?>{};
  TrackMovement? movementFor(RecordedTrainingBlock block) {
    final from = block.from;
    final to = block.to;
    return from == null || to == null
        ? null
        : _intervals.putIfAbsent(
            (from, to), () => track.movement(from - start, to - start));
  }
}

typedef TrainingFix = ({int time, double latitude, double longitude});
typedef TrackMovement = ({double meters, int observedMs, double speedKmh});

class TrainingTrack {
  TrainingTrack._(this.segments, this.partial);

  final List<List<TrainingFix>> segments;
  final bool partial;
  bool get hasFixes => segments.isNotEmpty;

  factory TrainingTrack.read(TrainingJson execution) {
    final raw = execution['track'];
    final metrics = execution['metrics'];
    final segments = <List<TrainingFix>>[];
    if (raw is! List) return TrainingTrack._(segments, false);
    final start = execution['startedAtUtc'] as int;
    final end = (execution['end'] as Map)['atUtc'] as int;
    final pauses = (execution['pauses'] as List).cast<Map>();
    final span = end - start;
    var partial = metrics is Map && metrics['trackTruncated'] == true;
    var count = 0;
    var lastTime = -1;
    var segment = <TrainingFix>[];
    void breakTrack() {
      if (segment.isNotEmpty) segments.add(segment);
      segment = [];
      partial = true;
    }

    for (final point in raw) {
      if (point is! List || point.length != 3) {
        breakTrack();
        continue;
      }
      final (time, lat, lon) = (point[0], point[1], point[2]);
      if (time is! int ||
          time <= lastTime ||
          time > span ||
          lat is! num ||
          !lat.isFinite ||
          lat.abs() > 90 ||
          lon is! num ||
          !lon.isFinite ||
          lon.abs() > 180) {
        breakTrack();
        continue;
      }
      final fix =
          (time: time, latitude: lat.toDouble(), longitude: lon.toDouble());
      final previous = segment.lastOrNull;
      // The Watch admits speed using unrounded fixes. A 1.6 m allowance
      // bounds the combined position rounding error at 5 decimal places.
      if (previous != null &&
          (time - previous.time > 15000 ||
              trainingFixMeters(previous, fix) >
                  12 * (time - previous.time) / 1000 + 1.6 ||
              pauses.any((pause) {
                final began = pause['atUtc'] as int;
                final resume = pause['resumedAtUtc'] as int? ?? end;
                return start + previous.time < resume && start + time > began;
              }))) {
        breakTrack();
      }
      segment.add(fix);
      lastTime = time;
      count++;
    }
    if (segment.isNotEmpty) segments.add(segment);
    if (metrics is Map &&
        metrics['trackPoints'] is int &&
        metrics['trackPoints'] != count) {
      partial = true;
    }
    return TrainingTrack._(segments, partial);
  }

  /// Use only adjacent eligible fixes within the observation window. Edges
  /// crossing a block boundary or known gap are never apportioned.
  TrackMovement? movement(int from, int to) {
    var elapsed = 0;
    var distance = 0.0;
    for (final segment in segments) {
      if (segment.length < 2 || segment.last.time < from) continue;
      if (segment.first.time > to) break;
      // Accepted fixes are strictly ordered, including across gaps. Seek
      // directly to this block instead of rescanning every earlier fix.
      var low = 0;
      var high = segment.length;
      while (low < high) {
        final mid = (low + high) ~/ 2;
        if (segment[mid].time < from) {
          low = mid + 1;
        } else {
          high = mid;
        }
      }
      for (var i = low + 1; i < segment.length; i++) {
        final first = segment[i - 1];
        final last = segment[i];
        if (last.time > to) break;
        distance += trainingFixMeters(first, last);
        elapsed += last.time - first.time;
      }
    }
    return elapsed == 0
        ? null
        : (
            meters: distance,
            observedMs: elapsed,
            speedKmh: distance * 3600 / elapsed,
          );
  }
}

double trainingFixMeters(TrainingFix a, TrainingFix b) {
  const rad = math.pi / 180;
  final lat = math.sin((b.latitude - a.latitude) * rad / 2);
  final lon = math.sin((b.longitude - a.longitude) * rad / 2);
  final h = lat * lat +
      math.cos(a.latitude * rad) * math.cos(b.latitude * rad) * lon * lon;
  return 12742000 * math.asin(math.sqrt(h.clamp(0, 1)));
}

({double absolute, double? percent})? trainingDifference(
    num? reference, num? compared) {
  if (reference == null ||
      compared == null ||
      !reference.isFinite ||
      !compared.isFinite) {
    return null;
  }
  final delta = (compared - reference).toDouble();
  return (
    absolute: delta,
    percent: reference == 0 ? null : 100 * delta / reference
  );
}
