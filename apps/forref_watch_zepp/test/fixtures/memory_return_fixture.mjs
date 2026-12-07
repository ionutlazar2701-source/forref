import { parseAssignmentEnvelopeV2 } from "../../utils/assignment_envelope.js";
import { sealFixtureMemory } from "../../utils/fixture_memory_return.js";

// Explicit test fixture: no Watch file access and no translation of rehearsal
// actions. The timestamp is fixture evidence, not a reading from the device.
export function completedFixture({ canonical, phoneInstallationId, watchInstallationId, variant }) {
  const { document: header } = parseAssignmentEnvelopeV2(JSON.parse(canonical).header, true);
  const records = [];
  const evidence = [];
  function add(semanticType, { target, periodIndex, team, advance = 1000 } = {}) {
    const originSequence = records.length + 1;
    const recordId = `r-${originSequence}`;
    const evidenceId = `e-${String(originSequence).padStart(2, "0")}`;
    const recordedAt = new Date(Date.UTC(2026, 11, 6, 9) + advance).toISOString();
    records.push({
      storageEncoding: "adapter-local-v1",
      recordId,
      matchId: header.matchId,
      recordKind: team ? "humanDetermination" : "temporalFact",
      schemaVersion: 1,
      recordedAt,
      originDeviceId: watchInstallationId,
      originSequence,
      temporalContext: { evidenceIds: [evidenceId], domainClockPolicyVersion: "fixture-clock-v1" },
      authorityContext: {
        scope: "MAIN_REFEREE",
        principalId: header.principalId,
        activeCaptureDeviceId: watchInstallationId,
        generation: 1,
      },
      relationships: target ? [{ kind: "CAUSAL", targetRecordId: target }] : [],
      payload: team ?
        { type: "v1-goal", semanticType, scoringTeamId: team, captureIntentId: `intent-${originSequence}` } :
        { type: "v1-temporal-transition", semanticType, ...(periodIndex && { periodIndex }) },
      integrity: { evidenceRefs: [evidenceId] },
    });
    evidence.push({
      schema: "forref.fixture-temporal-evidence.v1",
      evidenceId, recordId, capturedAt: recordedAt,
      continuityDomainId: "fixture-domain-1",
      monotonicMicros: advance * 1000,
    });
    return recordId;
  }
  const half = header.halfDurationMs;
  const start = add("MATCH_STARTED");
  const first = add("PERIOD_STARTED", { target: start, periodIndex: 1 });
  if (variant !== "goalless") add("GOAL", { team: header.homeTeamId, target: first, advance: half / 2 });
  const firstEnd = add("PERIOD_ENDED", { target: first, periodIndex: 1, advance: half + 1000 });
  const second = add("PERIOD_STARTED", { target: firstEnd, periodIndex: 2, advance: half + 3000 });
  if (variant !== "goalless") add("GOAL", { team: variant === "conflict" ? header.homeTeamId : header.awayTeamId, target: second, advance: half * 1.5 });
  const secondEnd = add("PERIOD_ENDED", { target: second, periodIndex: 2, advance: 2 * half + 3000 });
  add("MATCH_ENDED", { target: variant === "not-complete" ? firstEnd : secondEnd, advance: 2 * half + 5000 });
  if (variant === "full-time") {
    records.pop();
    evidence.pop();
  }
  if (variant === "gap") records[2].originSequence += 1;
  if (variant === "wrong-record-match") records[2].matchId = "77777777-7777-4777-8777-777777777777";
  if (variant === "wrong-record-writer") records[2].authorityContext.activeCaptureDeviceId = phoneInstallationId;
  if (variant === "bad-evidence") evidence[2].monotonicMicros = 0;
  if (variant === "absent-evidence") records[2].integrity.evidenceRefs = ["missing-evidence"];
  if (variant === "duplicate-intent") records[5].payload.captureIntentId = records[2].payload.captureIntentId;
  if (variant === "unknown-team") records[2].payload.scoringTeamId = "not-on-match";
  if (variant === "duplicate-record") records[5].recordId = records[2].recordId;
  const sealed = sealFixtureMemory({
    canonical, phoneInstallationId, watchInstallationId,
    records: records.map((record) => JSON.stringify(record)),
    evidence: evidence.map((item) => JSON.stringify(item)),
  });
  if (variant === "tampered-hash" && sealed) {
    const envelope = JSON.parse(sealed.raw);
    const artifact = JSON.parse(envelope.evidence[2]);
    artifact.monotonicMicros += 1;
    envelope.evidence[2] = JSON.stringify(artifact);
    return { ...sealed, raw: JSON.stringify(envelope) };
  }
  return sealed;
}
