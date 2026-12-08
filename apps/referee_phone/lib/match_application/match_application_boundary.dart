import 'package:forref_match_core/forref_match_core.dart';
import 'package:forref_match_persistence/forref_match_persistence.dart';

import 'authoritative_capture_command.dart';
import 'kick_off_authority.dart';
import 'match_commit_port.dart';
import 'match_projection_read_port.dart';

/// Phone application boundary over new FORREF Match Core authority.
///
/// Commit delegates only to [SqliteDurableMatchStore]. Projection is rebuilt
/// from committed records through [ProductionSemanticsResolver] and
/// [DeterministicMatchProjector]. This type does not mutate or notify UI state.
final class MatchApplicationBoundary
    implements MatchCommitPort, MatchProjectionReadPort {
  MatchApplicationBoundary({
    required SqliteDurableMatchStore store,
    AuthoritativeRecordBuilder? recordBuilder,
    DeterministicMatchProjector? projector,
  })  : _store = store,
        _recordBuilder = recordBuilder ??
            AuthoritativeRecordBuilder(
              identityGenerator: const _RequiredIdentityGenerator(),
            ),
        _projector = projector ??
            DeterministicMatchProjector(ProductionSemanticsResolver());

  final SqliteDurableMatchStore _store;
  final AuthoritativeRecordBuilder _recordBuilder;
  final DeterministicMatchProjector _projector;

  /// Separate durable store from legacy Drift. Not for legacy match flows.
  SqliteDurableMatchStore get durableStore => _store;

  AuthoritativeRecordBuilder get recordBuilder => _recordBuilder;

  /// FMobile does not author kick-off. No record is written.
  Future<KickOffAuthorityResult> commitKickOff(
    CaptureContext context, {
    required PeriodIdentity period,
    Future<TemporalContext> Function()? periodAnchor,
  }) async {
    return _refuseKickOff();
  }

  /// Rebuilds [ScoreProjection] from committed Match Memory and match team ids.
  Future<ScoreProjection> readScoreProjection({
    required String matchId,
    required int evaluatedAuthorityGeneration,
    required MatchTeamId homeTeamId,
    required MatchTeamId awayTeamId,
  }) async {
    try {
      final history = await readProjectedHistory(
        matchId: matchId,
        evaluatedAuthorityGeneration: evaluatedAuthorityGeneration,
        homeTeamId: homeTeamId,
        awayTeamId: awayTeamId,
      );
      return history.projection.scoreProjection;
    } on CommittedRecordQuarantineException {
      return const ScoreUnavailable();
    }
  }

  /// One committed record snapshot for read-only match consultation.
  Future<({List<MatchRecord> records, MatchProjectionState projection})>
  readProjectedHistory({
    required String matchId,
    required int evaluatedAuthorityGeneration,
    required MatchTeamId homeTeamId,
    required MatchTeamId awayTeamId,
  }) async {
    final root = await _store.readGenerationOneAuthorityRoot(matchId);
    final records = await _store.readCommittedForMatch(matchId);
    final proof = root == null
        ? null
        : ScoreCompletenessProof(
            matchAuthorityMode: MatchAuthorityMode.matchMemory,
            teamBindings: [
              MatchTeamBinding(matchId: matchId, teamId: homeTeamId),
              MatchTeamBinding(matchId: matchId, teamId: awayTeamId),
            ],
            generationOneRoot: root,
          );
    final state = _projector.projectRecords(
      matchId: matchId,
      records: records,
      context: ProjectionContext(
        evaluatedAuthorityGeneration: evaluatedAuthorityGeneration,
        scoreCompletenessProof: proof,
      ),
    );
    return (records: List<MatchRecord>.unmodifiable(records), projection: state);
  }

  /// FMobile does not author a goal. No record is written.
  Future<DurableCommitResult> commitGoal(
    CaptureContext context, {
    required MatchTeamId scoringTeamId,
    required String captureIntentId,
  }) async {
    return _refuseCommit();
  }

  /// FMobile does not author match start.
  Future<DurableCommitResult> commitMatchStarted(CaptureContext context) async {
    return _refuseCommit();
  }

  /// FMobile does not author period start.
  Future<DurableCommitResult> commitPeriodStarted(
    CaptureContext context, {
    required PeriodIdentity period,
    required String matchStartedRecordId,
    TemporalContext? temporalContext,
  }) async {
    return _refuseCommit();
  }

  /// FMobile does not author the next period.
  Future<DurableCommitResult> commitNextPeriodStarted(
    CaptureContext context, {
    required PeriodIdentity period,
    required String periodEndedRecordId,
    required TemporalContext temporalContext,
  }) async {
    return _refuseCommit();
  }

  /// FMobile does not author suspension.
  Future<DurableCommitResult> commitTemporarySuspensionStarted(
    CaptureContext context, {
    required PeriodIdentity period,
    required String periodStartedRecordId,
    required TemporalContext temporalContext,
  }) async {
    return _refuseCommit();
  }

  /// FMobile does not author match end.
  Future<DurableCommitResult> commitMatchEnded(
    CaptureContext context, {
    required String periodEndedRecordId,
  }) async {
    return _refuseCommit();
  }

  /// FMobile does not author period end.
  Future<DurableCommitResult> commitPeriodEnded(
    CaptureContext context, {
    required PeriodIdentity period,
    required String periodStartedRecordId,
    required TemporalContext temporalContext,
  }) async {
    return _refuseCommit();
  }

  /// FMobile does not author resumption.
  Future<DurableCommitResult> commitTemporarySuspensionEnded(
    CaptureContext context, {
    required PeriodIdentity period,
    required String suspensionStartedRecordId,
    required TemporalContext temporalContext,
  }) async {
    return _refuseCommit();
  }

  /// FMobile does not author a capture command.
  Future<DurableCommitResult> captureAndCommit(
    AuthoritativeCaptureCommand command,
  ) async {
    return _refuseCommit();
  }

  @override
  Future<DurableCommitResult> commit(MatchRecord record) async {
    return _refuseCommit(record.recordId);
  }

  KickOffAuthorityResult _refuseKickOff() {
    return const KickOffAuthorityRejected(
      reason: SqliteDurableMatchStore.sportingAuthoringRefusedReason,
    );
  }

  DurableCommitResult _refuseCommit([String recordId = '']) {
    return DurableCommitFailure(
      recordId: recordId,
      reason: SqliteDurableMatchStore.sportingAuthoringRefusedReason,
    );
  }

  @override
  Future<MatchProjectionState> project(
    String matchId, {
    required int evaluatedAuthorityGeneration,
  }) {
    return _projector.project(
      _store,
      matchId,
      ProjectionContext(
          evaluatedAuthorityGeneration: evaluatedAuthorityGeneration),
    );
  }

  /// Stores CONFIG_PREPARED. Does not insert the generation-1 authority root.
  Future<WatchProvisionDecision> prepareWatchOperatedMatch({
    required String canonicalMessage,
    required String phoneOriginDeviceId,
  }) async {
    final decision = await _phoneProvisionDecision(
      canonicalMessage: canonicalMessage,
      phoneOriginDeviceId: phoneOriginDeviceId,
    );
    if (decision.state != WatchProvisionState.configPrepared) return decision;
    final document = parseWatchProvisionV1(canonicalMessage).document;
    if (document == null) return decision;
    final saved = await _store.saveWatchProvisionPrepared(
      WatchProvisionPhoneStage(
        matchId: document.matchId,
        canonical: document.canonical,
        contentHash: document.contentHash,
        stage: WatchProvisionState.configPrepared.wire,
        writerDeviceId: document.writerDeviceId,
        principalId: document.principalId,
      ),
    );
    if (saved is WatchProvisionStageRefused) {
      final fields = saved.changed.join(' ');
      return WatchProvisionDecision(
        state: WatchProvisionState.authorityConflict,
        trace: const [WatchProvisionState.authorityConflict],
        reason: fields.isEmpty ? saved.reason : '${saved.reason} $fields',
        canonical: decision.canonical,
        contentHash: decision.contentHash,
      );
    }
    return decision;
  }

  /// Reads the stored stage identity. Does not write and does not return a
  /// canonical document.
  Future<WatchProvisionInspection> inspectWatchProvision({
    required String matchId,
    required String requestedContentHash,
    required String requestedWriterDeviceId,
    required String requestedPrincipalId,
  }) {
    return _store.inspectWatchProvision(
      matchId: matchId,
      requestedContentHash: requestedContentHash,
      requestedWriterDeviceId: requestedWriterDeviceId,
      requestedPrincipalId: requestedPrincipalId,
    );
  }

  /// Drops CONFIG_PREPARED. Does not create or restore a phone authority root.
  Future<WatchProvisionDecision> cancelPreparedWatchMatch({
    required String matchId,
    required String contentHash,
  }) async {
    final outcome = await _store.cancelPreparedWatchProvision(
      matchId: matchId,
      contentHash: contentHash,
    );
    if (outcome is WatchProvisionStageCancelled) {
      return const WatchProvisionDecision(
        state: WatchProvisionState.unprovisioned,
        trace: [WatchProvisionState.unprovisioned],
        reason: 'cancelled',
      );
    }
    final refused = outcome as WatchProvisionStageRefused;
    return WatchProvisionDecision(
      state: WatchProvisionState.authorityConflict,
      trace: const [WatchProvisionState.authorityConflict],
      reason: refused.reason,
    );
  }

  /// Commits the watch root only after a verified receipt and available transport.
  Future<WatchProvisionDecision> lockWatchAuthority({
    required String canonicalMessage,
    required String phoneOriginDeviceId,
    required WatchConfigVerifiedReceipt? receipt,
    required bool transportAvailable,
  }) async {
    final facts = await _phoneProvisionFacts(
      canonicalMessage: canonicalMessage,
      phoneOriginDeviceId: phoneOriginDeviceId,
    );
    final decision = decidePhoneAuthorityLock(
      message: canonicalMessage,
      facts: facts,
      receipt: receipt,
      transportAvailable: transportAvailable,
    );
    final root = decision.rootToCommit;
    if (root == null) return decision;
    final outcome = await _store.lockPreparedWatchAuthority(
      matchId: root.matchId,
      contentHash: decision.contentHash,
      writerDeviceId: root.deviceId,
      principalId: root.principalId,
    );
    if (outcome is GenerationOneRootCommitFailure) {
      return WatchProvisionDecision(
        state: WatchProvisionState.authorityConflict,
        trace: const [WatchProvisionState.authorityConflict],
        reason: outcome.reason,
        canonical: decision.canonical,
        contentHash: decision.contentHash,
      );
    }
    return decision;
  }

  Future<WatchProvisionDecision> _phoneProvisionDecision({
    required String canonicalMessage,
    required String phoneOriginDeviceId,
  }) async {
    return decidePhoneWatchProvision(
      message: canonicalMessage,
      facts: await _phoneProvisionFacts(
        canonicalMessage: canonicalMessage,
        phoneOriginDeviceId: phoneOriginDeviceId,
      ),
    );
  }

  Future<PhoneProvisionFacts> _phoneProvisionFacts({
    required String canonicalMessage,
    required String phoneOriginDeviceId,
  }) async {
    final document = parseWatchProvisionV1(canonicalMessage).document;
    if (document == null) {
      return PhoneProvisionFacts(
        committedSportingRecords: 0,
        phoneOriginDeviceId: phoneOriginDeviceId,
      );
    }
    final records = await _store.readCommittedForMatch(document.matchId);
    final root = await _store.readGenerationOneAuthorityRoot(document.matchId);
    return PhoneProvisionFacts(
      committedSportingRecords: records.length,
      phoneOriginDeviceId: phoneOriginDeviceId,
      rootDeviceId: root?.deviceId,
      rootPrincipalId: root?.principalId,
    );
  }

  Future<void> close() => _store.close();
}

/// Forces explicit [RecordIdentityGenerator] injection at composition root.
final class _RequiredIdentityGenerator implements RecordIdentityGenerator {
  const _RequiredIdentityGenerator();

  @override
  String newRecordId() {
    throw StateError(
      'RecordIdentityGenerator must be supplied through MatchApplicationComposition',
    );
  }
}
