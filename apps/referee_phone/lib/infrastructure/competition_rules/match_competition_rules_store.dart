import 'dart:convert';
import 'dart:io';

import 'package:forref_match_core/forref_match_core.dart';
import 'package:referee_phone/infrastructure/match_memory/configuration_frozen.dart';

/// Explicit per-match competition rules for terminal eligibility and capture.
///
/// Stored beside Match Memory, not inferred from legacy [Match] status or UI
/// labels.
/// Result of reading one match from the competition-rules file.
sealed class CompetitionRulesEvidence {
  const CompetitionRulesEvidence();
}

final class CompetitionRulesMissing extends CompetitionRulesEvidence {
  const CompetitionRulesMissing();
}

final class CompetitionRulesFound extends CompetitionRulesEvidence {
  const CompetitionRulesFound(this.rules);

  final CompetitionRulesContext rules;
}

/// The file cannot be trusted. Callers must not invent a default.
final class CompetitionRulesUncertain extends CompetitionRulesEvidence {
  const CompetitionRulesUncertain(this.reason);

  final String reason;
}

final class CompetitionRulesUnreadable implements Exception {
  CompetitionRulesUnreadable(this.reason);

  final String reason;

  @override
  String toString() => 'CompetitionRulesUnreadable($reason)';
}

final class MatchCompetitionRulesStore {
  MatchCompetitionRulesStore(Directory storageRoot)
      : _file = File('${storageRoot.path}/$fileName');

  static const fileName = 'forref_match_competition_rules.json';
  static const unresolvedDefault = CompetitionRulesContext(rulesetId: 'ifab');

  final File _file;
  Future<CompetitionRulesEvidence?> Function(String)? _readDocumentRules;
  Future<void> Function(
    String matchId,
    CompetitionRulesContext rules,
    bool ensureOnly,
    Future<void> Function() persist,
  )? _configurationCommit;

  /// Throws before the temporary rules file replaces the durable file.
  void Function()? failBeforeRulesReplaceForTest;

  /// Corrupts the temporary file after it is written and before read-back.
  bool corruptRulesReadBackForTest = false;

  /// The temporary file was renamed. The primary read-back then fails.
  bool failPrimaryReadBackForTest = false;

  /// Replaces the file read. A throw is an unreadable store.
  Future<String> Function()? readRulesTextForTest;

  /// Runs at the start of an authorized rules write. Tests use it as a barrier.
  Future<void> Function(String matchId)? beforeRulesWriteForTest;

  /// Installs the only authorization gate for rules writes.
  void bindConfigurationCommit(
    Future<void> Function(
      String matchId,
      CompetitionRulesContext rules,
      bool ensureOnly,
      Future<void> Function() persist,
    ) commit,
  ) {
    if (_configurationCommit != null) {
      throw StateError('configuration boundary already bound');
    }
    _configurationCommit = commit;
  }

  /// New document scopes own their rules in Drift. A null result means the
  /// match still uses the historical rules file, not missing document rules.
  void bindDocumentRulesReader(
    Future<CompetitionRulesEvidence?> Function(String matchId) read,
  ) {
    if (_readDocumentRules != null) {
      throw StateError('document rules reader already bound');
    }
    _readDocumentRules = read;
  }

  String fingerprintFor(CompetitionRulesContext rules) {
    return sha256Hex(jsonEncode(_encode(rules)));
  }

  Future<CompetitionRulesContext> loadForMatch(String matchId) async {
    final evidence = await readEvidence(matchId);
    if (evidence is CompetitionRulesUncertain) {
      throw CompetitionRulesUnreadable(evidence.reason);
    }
    if (evidence is CompetitionRulesFound) return evidence.rules;
    return unresolvedDefault;
  }

  /// Missing, found, or uncertain. A fingerprint may be taken only from found
  /// rules, or from [unresolvedDefault] when the file is valid and the match
  /// is absent. A missing entry is not itself a stored default.
  Future<CompetitionRulesEvidence> readEvidence(String matchId) async {
    final documentRules = await _readDocumentRules?.call(matchId);
    if (documentRules != null) return documentRules;
    final file = await readFileSnapshot();
    if (file is RulesFileUncertain) {
      return CompetitionRulesUncertain(file.reason);
    }
    if (file is RulesFileMissing) return const CompetitionRulesMissing();
    final rules = (file as RulesFileReady).rules[matchId];
    if (rules == null) return const CompetitionRulesMissing();
    return CompetitionRulesFound(rules);
  }

  /// The whole rules file. Callers that rewrite it must keep every entry.
  Future<RulesFileSnapshot> readFileSnapshot() async {
    final file = await _readFile();
    if (file is _RulesFileUncertain) return RulesFileUncertain(file.reason);
    if (file is _RulesFileMissing) return const RulesFileMissing();
    return RulesFileReady((file as _RulesFileReady).rules);
  }

  Future<void> saveForMatch(
    String matchId,
    CompetitionRulesContext rules,
  ) {
    return _commit(matchId, rules, ensureOnly: false);
  }

  /// Creates an explicit unresolved rules entry for a new match.
  Future<void> ensureForMatch(String matchId) {
    return _commit(matchId, unresolvedDefault, ensureOnly: true);
  }

  Future<void> _commit(
    String matchId,
    CompetitionRulesContext rules, {
    required bool ensureOnly,
  }) async {
    final commit = _configurationCommit;
    if (commit == null) {
      throw ConfigurationFrozen('boundary-unavailable');
    }
    var open = true;
    Future<void> persist() async {
      if (!open) {
        throw ConfigurationFrozen('authorization-expired');
      }
      open = false;
      await _writeAuthorized(matchId, rules, ensureOnly: ensureOnly);
    }

    try {
      await commit(matchId, rules, ensureOnly, persist);
    } finally {
      open = false;
    }
  }

  Future<void> _writeAuthorized(
    String matchId,
    CompetitionRulesContext rules, {
    required bool ensureOnly,
  }) async {
    final hook = beforeRulesWriteForTest;
    if (hook != null) await hook(matchId);
    final file = await _readFile();
    if (file is _RulesFileUncertain) {
      throw CompetitionRulesUnreadable(file.reason);
    }
    final all = file is _RulesFileReady
        ? Map<String, CompetitionRulesContext>.of(file.rules)
        : <String, CompetitionRulesContext>{};
    if (ensureOnly && all.containsKey(matchId)) return;
    all[matchId] = rules;
    await _replaceAll(all);
  }

  /// The production read is synchronous. The Match Memory transaction that
  /// authorizes a configuration write must not wait on a file future: that
  /// hold lets a later, unrelated operation sit behind an unfinished read.
  Future<_RulesFile> _readFile() async {
    final override = readRulesTextForTest;
    if (override != null) {
      try {
        return _parse(await override());
      } on FileSystemException {
        return const _RulesFileUncertain('unreadable');
      }
    }
    if (!_file.existsSync()) return const _RulesFileMissing();
    try {
      return _parse(_file.readAsStringSync());
    } on FileSystemException {
      return const _RulesFileUncertain('unreadable');
    }
  }

  _RulesFile _parse(String raw) {
    if (raw.trim().isEmpty) return const _RulesFileUncertain('corrupt');
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const _RulesFileUncertain('corrupt');
      final out = <String, CompetitionRulesContext>{};
      for (final entry in decoded.entries) {
        if (entry.key is! String || entry.value is! Map) {
          return const _RulesFileUncertain('corrupt');
        }
        out[entry.key as String] = _decode(entry.value as Map);
      }
      return _RulesFileReady(out);
    } on FormatException {
      return const _RulesFileUncertain('corrupt');
    }
  }

  Future<void> _replaceAll(Map<String, CompetitionRulesContext> all) async {
    if (!_file.parent.existsSync()) {
      _file.parent.createSync(recursive: true);
    }
    final encoded = <String, Object?>{};
    for (final entry in all.entries) {
      encoded[entry.key] = _encode(entry.value);
    }
    final payload = jsonEncode(encoded);
    final checked = _parse(payload);
    if (checked is! _RulesFileReady) {
      throw CompetitionRulesUnreadable('encode');
    }
    final temp = File('${_file.path}.tmp');
    temp.writeAsStringSync(payload, flush: true);
    if (corruptRulesReadBackForTest) {
      temp.writeAsStringSync('truncated', flush: true);
    }
    final readBack = temp.readAsStringSync();
    final confirmed = readBack == payload ? _parse(readBack) : null;
    if (confirmed is! _RulesFileReady || !_same(confirmed.rules, all)) {
      _deleteQuietly(temp);
      throw CompetitionRulesUnreadable('read-back');
    }
    final fail = failBeforeRulesReplaceForTest;
    if (fail != null) fail();
    try {
      temp.renameSync(_file.path);
    } catch (error) {
      _deleteQuietly(temp);
      throw CompetitionRulesUnreadable('replace: $error');
    }
    if (failPrimaryReadBackForTest) {
      throw CompetitionRulesUnreadable('primary-read-back');
    }
    final String primaryText;
    try {
      primaryText = _file.readAsStringSync();
    } on FileSystemException {
      throw CompetitionRulesUnreadable('primary-read-back');
    }
    final primary = primaryText == payload ? _parse(primaryText) : null;
    if (primary is! _RulesFileReady || !_same(primary.rules, all)) {
      throw CompetitionRulesUnreadable('primary-read-back');
    }
  }

  void _deleteQuietly(File file) {
    try {
      if (file.existsSync()) file.deleteSync();
    } on FileSystemException {
      // The durable file is unchanged. A leftover temporary file is not read.
    }
  }

  bool _same(
    Map<String, CompetitionRulesContext> left,
    Map<String, CompetitionRulesContext> right,
  ) {
    if (left.length != right.length) return false;
    for (final entry in left.entries) {
      if (right[entry.key] != entry.value) return false;
    }
    return true;
  }

  CompetitionRulesContext _decode(Map<dynamic, dynamic> json) {
    final rulesetId = json['rulesetId'];
    if (rulesetId is! String || !_rulesetId.hasMatch(rulesetId)) {
      throw FormatException('Stored rulesetId is invalid');
    }
    return CompetitionRulesContext(
      rulesetId: rulesetId,
      additionalPlayingPhase: _decodeDisposition(
        json.containsKey('additionalPlayingPhase'),
        json['additionalPlayingPhase'],
      ),
      penaltyShootOutAfterMatchEnd: _decodePenalty(
        json.containsKey('penaltyShootOutAfterMatchEnd'),
        json['penaltyShootOutAfterMatchEnd'],
      ),
    );
  }

  static final RegExp _rulesetId = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]*$');

  bool _decodePenalty(bool present, Object? value) {
    if (!present) return false;
    if (value is bool) return value;
    throw FormatException('Stored penaltyShootOutAfterMatchEnd is invalid');
  }

  AdditionalPlayingPhaseDisposition _decodeDisposition(
    bool present,
    Object? value,
  ) {
    if (!present) {
      return AdditionalPlayingPhaseDisposition.unresolved;
    }
    if (value is! String) {
      throw FormatException('Stored additionalPlayingPhase is invalid');
    }
    final parsed = AdditionalPlayingPhaseDispositionWire.parseWire(value);
    if (parsed == null) {
      throw FormatException('Stored additionalPlayingPhase is invalid');
    }
    return parsed;
  }

  Map<String, Object?> _encode(CompetitionRulesContext rules) {
    return {
      'rulesetId': rules.rulesetId,
      if (rules.additionalPlayingPhase !=
          AdditionalPlayingPhaseDisposition.unresolved)
        'additionalPlayingPhase': rules.additionalPlayingPhase.wireValue,
      if (rules.penaltyShootOutAfterMatchEnd)
        'penaltyShootOutAfterMatchEnd': true,
    };
  }
}

sealed class _RulesFile {
  const _RulesFile();
}

final class _RulesFileMissing extends _RulesFile {
  const _RulesFileMissing();
}

final class _RulesFileUncertain extends _RulesFile {
  const _RulesFileUncertain(this.reason);

  final String reason;
}

final class _RulesFileReady extends _RulesFile {
  const _RulesFileReady(this.rules);

  final Map<String, CompetitionRulesContext> rules;
}

/// Whole-file rules read. One invalid entry makes the file uncertain.
sealed class RulesFileSnapshot {
  const RulesFileSnapshot();
}

final class RulesFileMissing extends RulesFileSnapshot {
  const RulesFileMissing();
}

final class RulesFileUncertain extends RulesFileSnapshot {
  const RulesFileUncertain(this.reason);

  final String reason;
}

final class RulesFileReady extends RulesFileSnapshot {
  const RulesFileReady(this.rules);

  final Map<String, CompetitionRulesContext> rules;
}
