import { inspectLifecycleTicket, openActivatedLifecycle, performLifecycleCommand } from "./match_lifecycle.js";
import { CONTROLLED_MATCH_NAMESPACE } from "./controlled_match_memory.js";
import { UTC_DECLARATION_KIND, validUtcDeclaration } from "./controlled_start_declaration.js";
import { CONTROLLED_UTC_SCORE_VERSION, openControlledUtcScoreMatch } from "./controlled_watch_capture.js";
import { resolveSelectedMatch } from "./selected_match.js";

const DESIGNATION = "forref_watch_controlled_utc_score_designation_v1.txt";
const PREVIOUS_DESIGNATION = "forref_watch_controlled_designation_v1.txt";
const TERMINAL = { FULL_TIME: true, ABANDON_GAME: true };

let runtime = { matchId: "", port: null };

export function resetControlledMatchHost() {
  runtime = { matchId: "", port: null };
}

function fail(reason, uncertain) {
  return {
    ok: false,
    reason: reason,
    uncertain: !!uncertain,
    temporalProven: false,
    elapsedTime: { status: "unavailable" },
    officialMatchStarted: false,
    officialPeriodStarted: false,
    officialMatchEnded: false,
  };
}

function pathFor(name) {
  return "data://" + name;
}

function absentError(err) {
  const name = String(err && err.message ? err.message : err);
  return name.indexOf("ENOENT") >= 0 || name.indexOf("No such") >= 0 || name.indexOf("not found") >= 0;
}

function readEvidence(fs, name) {
  let text;
  try {
    text = fs.readFileSync({ path: pathFor(name), options: { encoding: "utf8" } });
  } catch (err) {
    return { status: absentError(err) ? "absent" : "unreadable" };
  }
  if (text == null) return { status: "unreadable" };
  if (text === "") return { status: "empty" };
  try {
    const value = JSON.parse(text);
    if (!value || typeof value !== "object" || Array.isArray(value)) return { status: "corrupt" };
    return { status: "ok", value: value };
  } catch (err) {
    return { status: "corrupt" };
  }
}

function writeJson(fs, name, value) {
  const text = JSON.stringify(value);
  try {
    fs.writeFileSync({ path: pathFor(name), data: text, options: { encoding: "utf8" } });
  } catch (err) {
    return false;
  }
  const back = readEvidence(fs, name);
  return back.status === "ok" && JSON.stringify(back.value) === text;
}

function declarationName(matchId) {
  return "forref_watch_controlled_utc_score_declaration_v1." + matchId + ".txt";
}

function draftName(matchId) {
  return "forref_watch_controlled_utc_score_draft_v1." + matchId + ".txt";
}

function serialOk(value) {
  return Number.isSafeInteger(value) && value >= 0;
}

function designationShape(value) {
  return !!(
    value &&
    value.v === 1 &&
    value.mode === CONTROLLED_UTC_SCORE_VERSION &&
    typeof value.matchId === "string" &&
    typeof value.contentHash === "string" &&
    serialOk(value.intentSerial) &&
    (value.state === "designated" || value.state === "score-open" || value.state === "terminal")
  );
}

export function readControlledDesignation(fs) {
  const read = readEvidence(fs, DESIGNATION);
  if (read.status === "absent") return null;
  if (read.status !== "ok" || !designationShape(read.value)) return false;
  return read.value;
}

function admissionOf(ctx) {
  return { registry: ctx.registry, installation: ctx.installation, openProvision: ctx.openProvision };
}

function lifecycleInput(ctx) {
  return {
    matchId: ctx.matchId,
    fs: ctx.lifecycleFs,
    registry: ctx.registry,
    installation: ctx.installation,
    openProvision: ctx.openProvision,
  };
}

function sportingPresent(fs, path) {
  try {
    const stat = fs.statSync({ path: path });
    if (stat == null) return "absent";
    return "present";
  } catch (err) {
    return absentError(err) ? "absent" : "unreadable";
  }
}

function foreignMode(ctx) {
  const previous = readEvidence(ctx.lifecycleFs, PREVIOUS_DESIGNATION);
  if (previous.status !== "absent" && previous.status !== "ok") return fail("lifecycle-uncertain", true);
  if (previous.status === "ok" && previous.value.matchId === ctx.matchId) return fail("cross-mode");
  const monotonic = sportingPresent(ctx.sportingFs, CONTROLLED_MATCH_NAMESPACE + ctx.matchId + ".journal");
  if (monotonic === "unreadable") return fail("lifecycle-uncertain", true);
  if (monotonic === "present") return fail("cross-mode");
  return { ok: true };
}

function ensurePort(ctx) {
  if (!ctx || !ctx.matchId || !ctx.sportingFs || typeof ctx.fixtureRecordedAt !== "function") return null;
  if (runtime.port) return runtime.matchId === ctx.matchId ? runtime.port : null;
  runtime.matchId = ctx.matchId;
  runtime.port = openControlledUtcScoreMatch({
    controlled: true,
    exclusiveWriter: true,
    matchId: ctx.matchId,
    registry: ctx.registry,
    installation: ctx.installation,
    openProvision: ctx.openProvision,
    fs: ctx.sportingFs,
    subjectBindings: [],
    allocateIntentId: () => takeIntentId(ctx),
    fixtureRecordedAt: ctx.fixtureRecordedAt,
  });
  return runtime.port;
}

function goalCount(snapshot) {
  const line = scoreLine(snapshot);
  if (line.kind !== "KnownScore") return 0;
  return line.home + line.away;
}

function allocatorFloor(snapshot) {
  const started = snapshot && snapshot.start && snapshot.start.status && snapshot.start.status !== "NotStarted";
  return (started ? 1 : 0) + goalCount(snapshot);
}

function takeIntentId(ctx) {
  const row = readControlledDesignation(ctx.lifecycleFs);
  if (!row || row.matchId !== ctx.matchId) throw new Error("designation-required");
  if (!serialOk(row.intentSerial)) throw new Error("allocator-invalid");
  const next = row.intentSerial + 1;
  if (!serialOk(next)) throw new Error("allocator-invalid");
  const saved = {
    v: 1,
    mode: CONTROLLED_UTC_SCORE_VERSION,
    matchId: row.matchId,
    contentHash: row.contentHash,
    intentSerial: next,
    state: row.state,
  };
  if (!writeJson(ctx.lifecycleFs, DESIGNATION, saved)) throw new Error("designation-uncertain");
  return "controlled-goal-" + next;
}

function selectedNow(ctx) {
  return resolveSelectedMatch({
    matchId: ctx.matchId,
    registry: ctx.registry,
    installation: ctx.installation,
    openProvision: ctx.openProvision,
  });
}

export function scoreLine(snapshot) {
  const score = snapshot && snapshot.score;
  const identity = snapshot && snapshot.identity;
  if (!score || score.kind === "ScoreUnavailable" || !identity) return { kind: "ScoreUnavailable", text: "" };
  if (score.kind === "ScoreConflicted") return { kind: "ScoreConflicted", text: "" };
  if (score.kind !== "KnownScore" || !score.goalsByTeam) return { kind: "ScoreUnavailable", text: "" };
  const home = score.goalsByTeam[identity.homeTeamId];
  const away = score.goalsByTeam[identity.awayTeamId];
  if (!Number.isSafeInteger(home) || !Number.isSafeInteger(away)) return { kind: "ScoreUnavailable", text: "" };
  return { kind: "KnownScore", home: home, away: away, text: String(home) + "–" + String(away) };
}

function declaredContext(view) {
  return {
    matchId: view.matchId,
    contentHash: view.contentHash,
  };
}

function sameDeclaration(left, right) {
  if (!left || !right) return false;
  return left.intentId === right.intentId && left.matchId === right.matchId && left.contentHash === right.contentHash &&
    left.kind === right.kind && left.capturedAtUtc === right.capturedAtUtc;
}

function readDeclaration(fs, matchId) {
  const read = readEvidence(fs, declarationName(matchId));
  if (read.status === "absent") return null;
  if (read.status !== "ok") return false;
  return read.value;
}

function verifiedStart(result) {
  return !!(result && (result.status === "VerifiedStart" || result.status === "ValidReplay") &&
    result.declarationEvidence &&
    result.declarationEvidence.kind === UTC_DECLARATION_KIND &&
    result.declarationEvidence.matchStartedRecordId &&
    result.declarationEvidence.periodStartedRecordId &&
    result.declarationEvidence.matchStartedRecordId !== result.declarationEvidence.periodStartedRecordId &&
    result.attachment == null &&
    result.elapsedTime && result.elapsedTime.status === "unavailable" &&
    result.officialFirstHalfAuthorized !== true);
}

function saveState(ctx, state) {
  const row = readControlledDesignation(ctx.lifecycleFs);
  if (!row || row.matchId !== ctx.matchId) return null;
  const saved = {
    v: 1,
    mode: CONTROLLED_UTC_SCORE_VERSION,
    matchId: row.matchId,
    contentHash: row.contentHash,
    intentSerial: row.intentSerial,
    state: state,
  };
  if (!writeJson(ctx.lifecycleFs, DESIGNATION, saved)) return null;
  const back = readControlledDesignation(ctx.lifecycleFs);
  if (!back || back.state !== state || back.intentSerial !== row.intentSerial) return null;
  return back;
}

export function designateControlledMatch(ctx) {
  const opened = openActivatedLifecycle(lifecycleInput(ctx));
  if (!opened.ok) return opened;
  if (opened.view.phase !== "READY") return fail("preview-not-promoted");
  const foreign = foreignMode(ctx);
  if (!foreign.ok) return foreign;
  const existing = readControlledDesignation(ctx.lifecycleFs);
  if (existing === false) return fail("lifecycle-uncertain", true);
  if (existing && existing.matchId !== ctx.matchId) {
    const priorPort = ensurePort(Object.assign({}, ctx, { matchId: existing.matchId }));
    if (!priorPort) return fail("writer-held");
    let prior;
    try {
      prior = priorPort.read();
    } catch (err) {
      return fail("lifecycle-uncertain", true);
    }
    if (prior.start && prior.start.status !== "NotStarted") return fail("writer-held");
    resetControlledMatchHost();
  }
  if (existing && existing.matchId === ctx.matchId) {
    return Object.assign({ ok: true, designation: existing, replay: true }, opened);
  }
  const designation = {
    v: 1,
    mode: CONTROLLED_UTC_SCORE_VERSION,
    matchId: ctx.matchId,
    contentHash: opened.view.contentHash,
    intentSerial: 0,
    state: "designated",
  };
  if (!writeJson(ctx.lifecycleFs, DESIGNATION, designation)) return fail("lifecycle-uncertain", true);
  const back = readControlledDesignation(ctx.lifecycleFs);
  if (!back || back.matchId !== ctx.matchId || back.contentHash !== designation.contentHash || back.state !== "designated") {
    return fail("lifecycle-uncertain", true);
  }
  return Object.assign({ ok: true, designation: back, replay: false }, opened);
}

function retainDeclaration(ctx, view, capturedAtUtc) {
  const retained = readDeclaration(ctx.lifecycleFs, ctx.matchId);
  if (retained === false) return fail("lifecycle-uncertain", true);
  if (retained) {
    if (!validUtcDeclaration(retained, declaredContext(view))) return fail("invalid-declaration");
    if (typeof capturedAtUtc === "string" && capturedAtUtc !== retained.capturedAtUtc) return fail("declaration-conflict");
    return { ok: true, declaration: retained };
  }
  if (typeof capturedAtUtc !== "string" || !capturedAtUtc) {
    return Object.assign(fail("temporal-evidence-unavailable", true), { blocker: "utc-absent" });
  }
  let intentId;
  try {
    intentId = takeIntentId(ctx);
  } catch (err) {
    return fail(err && err.message ? err.message : "lifecycle-uncertain", true);
  }
  const declaration = {
    intentId: intentId,
    matchId: view.matchId,
    contentHash: view.contentHash,
    kind: UTC_DECLARATION_KIND,
    capturedAtUtc: capturedAtUtc,
  };
  if (!validUtcDeclaration(declaration, declaredContext(view))) return fail("invalid-declaration");
  if (!writeJson(ctx.lifecycleFs, declarationName(ctx.matchId), declaration)) return fail("lifecycle-uncertain", true);
  const back = readDeclaration(ctx.lifecycleFs, ctx.matchId);
  if (back === false || !sameDeclaration(back, declaration)) return fail("lifecycle-uncertain", true);
  return { ok: true, declaration: back };
}

export function startControlledMatch(ctx, ticket, capturedAtUtc) {
  const inspected = inspectLifecycleTicket(ctx.lifecycleFs, ctx.matchId, ticket);
  if (!inspected.ok) return inspected;
  const opened = openActivatedLifecycle(lifecycleInput(ctx));
  if (!opened.ok) return opened;
  if (opened.view.matchId !== ticket.matchId) return fail("stale-callback");
  const foreign = foreignMode(ctx);
  if (!foreign.ok) return foreign;
  const designated = readControlledDesignation(ctx.lifecycleFs);
  if (designated === false) return fail("lifecycle-uncertain", true);
  if (!designated || designated.matchId !== ctx.matchId) return fail("not-designated");
  if (designated.state === "terminal") return fail("score-closed");
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  let current;
  try {
    current = port.read();
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  const status = current.start && current.start.status;
  const startedAlready = status && status !== "NotStarted";
  if (!startedAlready && opened.view.kickoffTeamId !== opened.view.homeTeamId && opened.view.kickoffTeamId !== opened.view.awayTeamId) {
    return fail("kickoff-required");
  }
  const retained = retainDeclaration(ctx, opened.view, typeof capturedAtUtc === "string" ? capturedAtUtc : "");
  if (!retained.ok) return retained;
  const pendingBefore = current.pendingEvent;
  let committed;
  try {
    if (status === "IntentPending" || status === "IncompleteStart" || status === "OutcomeUnknown") committed = port.recoverStart();
    else committed = port.commitKickOff(retained.declaration);
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  if (!verifiedStart(committed)) {
    return Object.assign(fail(committed.reason || committed.status || "lifecycle-uncertain", true), {
      status: committed.status,
      recovery: committed.recovery,
      declarationEvidence: null,
    });
  }
  let snapshot;
  try {
    snapshot = port.read();
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  if (!snapshot.start || snapshot.start.receiptCount !== 2) return fail("attachment-unverified", true);
  if (pendingBefore && (!snapshot.pendingEvent || snapshot.pendingEvent.captureIntentId !== pendingBefore.captureIntentId)) {
    return fail("lifecycle-uncertain", true);
  }
  const marked = designated.state === "score-open" ? designated : saveState(ctx, "score-open");
  if (!marked) return fail("lifecycle-uncertain", true);
  const score = scoreLine(snapshot);
  console.log(
    "FORREF_CONTROLLED start=" + committed.status +
      " official=false temporalProven=false elapsed=unavailable match=" + ctx.matchId
  );
  return {
    ok: true,
    reason: "",
    status: committed.status,
    uncertain: false,
    temporalProven: false,
    elapsedTime: { status: "unavailable" },
    declarationEvidence: committed.declarationEvidence,
    attachment: null,
    score: score,
    pendingEvent: snapshot.pendingEvent,
    ticket: ticket,
    view: opened.view,
    replay: committed.status === "ValidReplay",
    state: marked.state,
    officialMatchStarted: false,
    officialPeriodStarted: false,
    officialMatchEnded: false,
    captureStorageCertified: false,
    authoritativeCaptureAdmitted: false,
  };
}

export function readControlledScore(ctx) {
  const designated = readControlledDesignation(ctx.lifecycleFs);
  if (designated === false) return fail("lifecycle-uncertain", true);
  if (!designated || designated.matchId !== ctx.matchId) {
    return Object.assign(fail("not-designated"), { score: { kind: "ScoreUnavailable", text: "" }, elapsedTime: { status: "unavailable" } });
  }
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  let snapshot;
  try {
    snapshot = port.read();
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  const retained = readDraft(ctx);
  if (retained.status === "unreadable") return fail("lifecycle-uncertain", true);
  return {
    ok: true,
    reason: "",
    temporalProven: false,
    elapsedTime: { status: "unavailable" },
    officialMatchStarted: false,
    officialPeriodStarted: false,
    score: scoreLine(snapshot),
    start: snapshot.start,
    pendingEvent: snapshot.pendingEvent,
    identity: snapshot.identity,
    state: designated.state,
    draft: retained.status === "ok" ? scopedDraft(retained.value) : null,
    admission: retained.status === "ok" ? retained.value.admission : "",
  };
}

function freshGoalAdmitted(ctx, ticket) {
  const inspected = inspectLifecycleTicket(ctx.lifecycleFs, ctx.matchId, ticket);
  if (!inspected.ok) return inspected;
  const selected = selectedNow(ctx);
  if (!selected.ok || selected.context.admissionState !== "WATCH_ACTIVATED") return fail(selected.ok ? "activation-required" : selected.reason);
  const designated = readControlledDesignation(ctx.lifecycleFs);
  if (designated === false) return fail("lifecycle-uncertain", true);
  if (!designated || designated.matchId !== ctx.matchId || designated.contentHash !== selected.context.contentHash) return fail("stale-callback");
  if (ticket.matchId !== ctx.matchId) return fail("stale-callback");
  if (ticket.phase !== inspected.record.clock.phase || ticket.seq !== inspected.record.clock.seq) return fail("stale-callback");
  if (designated.state === "terminal") return fail("score-closed");
  if (designated.state !== "score-open") return fail("score-not-open");
  return { ok: true, phase: inspected.record.clock.phase, selected: selected.context, seq: inspected.record.clock.seq, designated: designated };
}

function draftAdmission(value) {
  if (!value) return "";
  if (value.admission === "open" || value.admission === "submitted" || value.admission === "settled" || value.admission === "cancelled") {
    return value.admission;
  }
  return "";
}

function scopedDraft(value) {
  return {
    matchId: value.matchId,
    contentHash: value.contentHash,
    fixtureVersion: value.fixtureVersion,
    captureIntentId: value.captureIntentId,
    command: {
      type: value.command.type,
      teamId: value.command.teamId,
    },
  };
}

function draftUsable(value) {
  return !!(
    value &&
    value.fixtureVersion === CONTROLLED_UTC_SCORE_VERSION &&
    typeof value.matchId === "string" &&
    typeof value.contentHash === "string" &&
    typeof value.captureIntentId === "string" &&
    value.captureIntentId &&
    value.command &&
    value.command.type === "GOAL" &&
    typeof value.command.teamId === "string" &&
    value.command.teamId &&
    draftAdmission(value)
  );
}

function readDraft(ctx) {
  const read = readEvidence(ctx.lifecycleFs, draftName(ctx.matchId));
  if (read.status === "absent") return { status: "absent" };
  if (read.status !== "ok" || !draftUsable(read.value)) return { status: "unreadable" };
  return { status: "ok", value: read.value };
}

function storeDraft(ctx, draft, admission) {
  const stored = Object.assign({}, scopedDraft(draft), { admission: admission });
  if (!writeJson(ctx.lifecycleFs, draftName(ctx.matchId), stored)) return null;
  const back = readDraft(ctx);
  if (back.status !== "ok" || back.value.captureIntentId !== draft.captureIntentId || back.value.fixtureVersion !== CONTROLLED_UTC_SCORE_VERSION || back.value.admission !== admission) return null;
  return back.value;
}

function paintedMatches(painted, captureIntentId, teamId) {
  return !!(
    painted &&
    painted.captureIntentId === captureIntentId &&
    painted.command &&
    painted.command.teamId === teamId
  );
}

export function beginControlledGoal(ctx, ticket, teamId) {
  const gate = freshGoalAdmitted(ctx, ticket);
  if (!gate.ok) return gate;
  if (teamId !== gate.selected.homeTeamId && teamId !== gate.selected.awayTeamId) return fail("stale-callback");
  const retained = readDraft(ctx);
  if (retained.status === "unreadable") return fail("lifecycle-uncertain", true);
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  let snapshot;
  try {
    snapshot = port.read();
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  if (snapshot.pendingEvent) {
    const pendingDraft = retained.status === "ok" ? scopedDraft(retained.value) : null;
    return Object.assign(fail("pending-event", true), {
      pendingEvent: snapshot.pendingEvent,
      draft: pendingDraft,
      admission: retained.status === "ok" ? retained.value.admission : "",
      teamId: retained.status === "ok" ? retained.value.command.teamId : "",
      score: scoreLine(snapshot),
    });
  }
  if (retained.status === "ok" && retained.value.admission !== "settled" && retained.value.admission !== "cancelled") {
    return Object.assign(fail("draft-unresolved", true), {
      draft: scopedDraft(retained.value),
      admission: retained.value.admission,
      teamId: retained.value.command.teamId,
      score: scoreLine(snapshot),
    });
  }
  const ready = allocatorFloor(snapshot);
  const row = readControlledDesignation(ctx.lifecycleFs);
  if (!row || !serialOk(row.intentSerial)) return fail("allocator-invalid", true);
  if (row.intentSerial < ready) return fail("allocator-contradiction", true);
  const draft = port.createGoalDraft(teamId);
  if (!draft || draft.status) return fail(draft && draft.reason ? draft.reason : "invalid-draft");
  if (draft.fixtureVersion !== CONTROLLED_UTC_SCORE_VERSION || draft.matchId !== ctx.matchId || !draft.command || draft.command.teamId !== teamId || draft.command.type !== "GOAL") {
    return fail("invalid-draft");
  }
  const back = storeDraft(ctx, draft, "open");
  if (!back) return fail("lifecycle-uncertain", true);
  return {
    ok: true,
    reason: "",
    draft: scopedDraft(back),
    admission: "open",
    teamId: back.command.teamId,
    temporalProven: false,
    officialMatchStarted: false,
  };
}

export function confirmControlledGoal(ctx, ticket, draft) {
  const gate = freshGoalAdmitted(ctx, ticket);
  if (!gate.ok) return gate;
  if (!draft || draft.matchId !== ctx.matchId || !draft.command || !draft.captureIntentId) return fail("stale-callback");
  if (draft.fixtureVersion && draft.fixtureVersion !== CONTROLLED_UTC_SCORE_VERSION) return fail("cross-mode");
  if (draft.command.teamId !== gate.selected.homeTeamId && draft.command.teamId !== gate.selected.awayTeamId) return fail("stale-callback");
  const retained = readDraft(ctx);
  if (retained.status === "unreadable") return fail("lifecycle-uncertain", true);
  if (retained.status === "ok" && retained.value.admission === "cancelled") return fail("draft-cancelled");
  if (retained.status === "ok" && retained.value.captureIntentId !== draft.captureIntentId) return fail("draft-unresolved", true);
  if (retained.status === "ok" && retained.value.command.teamId !== draft.command.teamId) return fail("draft-unresolved", true);
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  let before;
  try {
    before = port.read();
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  const pendingId = before.pendingEvent && before.pendingEvent.captureIntentId;
  const recovering = pendingId && pendingId === draft.captureIntentId;
  if (!recovering && gate.designated.state !== "score-open") return fail("score-closed");
  const source = retained.status === "ok" ? retained.value : draft;
  if (source.fixtureVersion !== CONTROLLED_UTC_SCORE_VERSION) return fail("cross-mode");
  const marked = storeDraft(ctx, source, "submitted");
  if (!marked) return fail("lifecycle-uncertain", true);
  const submitted = port.submitGoal(scopedDraft(marked));
  let snapshot;
  try {
    snapshot = port.read();
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  const score = scoreLine(snapshot);
  if (!submitted || (submitted.status !== "Confirmed" && submitted.status !== "ValidReplay")) {
    return Object.assign(fail(submitted && submitted.reason ? submitted.reason : "lifecycle-uncertain", true), {
      status: submitted && submitted.status,
      draft: scopedDraft(marked),
      admission: "submitted",
      score: score,
      pendingEvent: snapshot.pendingEvent,
    });
  }
  const settled = storeDraft(ctx, marked, "settled");
  if (!settled) {
    return Object.assign(fail("lifecycle-uncertain", true), {
      status: submitted.status,
      settlement: "unverified",
      draft: scopedDraft(marked),
      admission: "submitted",
      teamId: marked.command.teamId,
      score: score,
      pendingEvent: snapshot.pendingEvent,
    });
  }
  return {
    ok: true,
    reason: "",
    status: submitted.status,
    replay: submitted.status === "ValidReplay",
    settlement: "settled",
    draft: scopedDraft(settled),
    admission: "settled",
    teamId: settled.command.teamId,
    score: score,
    pendingEvent: snapshot.pendingEvent,
    temporalProven: false,
    officialMatchStarted: false,
    captureStorageCertified: false,
    authoritativeCaptureAdmitted: false,
  };
}

export function cancelControlledGoal(ctx, ticket, draft) {
  const gate = freshGoalAdmitted(ctx, ticket);
  if (!gate.ok) return gate;
  const retained = readDraft(ctx);
  if (retained.status === "unreadable") return fail("lifecycle-uncertain", true);
  if (retained.status !== "ok") return fail("draft-absent");
  if (!draft || draft.captureIntentId !== retained.value.captureIntentId || !draft.command) return fail("stale-callback");
  if (draft.command.teamId !== retained.value.command.teamId) return fail("draft-unresolved", true);
  if (retained.value.admission !== "open") return fail("draft-submitted", true);
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  const before = port.read();
  if (before.pendingEvent) return Object.assign(fail("pending-event", true), { pendingEvent: before.pendingEvent, score: scoreLine(before) });
  const beforeScore = scoreLine(before);
  const cancelled = storeDraft(ctx, retained.value, "cancelled");
  if (!cancelled) return fail("lifecycle-uncertain", true);
  const after = port.read();
  const afterScore = scoreLine(after);
  if (beforeScore.home !== afterScore.home || beforeScore.away !== afterScore.away || after.pendingEvent) {
    return fail("lifecycle-uncertain", true);
  }
  return {
    ok: true,
    reason: "",
    admission: "cancelled",
    draft: scopedDraft(cancelled),
    teamId: cancelled.command.teamId,
    score: afterScore,
    temporalProven: false,
    officialMatchStarted: false,
  };
}

export function recoverControlledEvent(ctx, ticket, painted) {
  const gate = freshGoalAdmitted(ctx, ticket);
  if (!gate.ok) return gate;
  const retained = readDraft(ctx);
  if (retained.status === "unreadable") return fail("lifecycle-uncertain", true);
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  const before = port.read();
  if (before.pendingEvent) {
    const pendingTeam = retained.status === "ok" && retained.value.captureIntentId === before.pendingEvent.captureIntentId
      ? retained.value.command.teamId
      : painted && painted.command && painted.command.teamId;
    if (!paintedMatches(painted, before.pendingEvent.captureIntentId, pendingTeam)) return fail("stale-callback");
    const recovered = port.recoverEvent();
    const snapshot = port.read();
    if (!recovered || (recovered.status !== "Confirmed" && recovered.status !== "ValidReplay")) {
      return Object.assign(fail(recovered && recovered.reason ? recovered.reason : "lifecycle-uncertain", true), {
        status: recovered && recovered.status,
        pendingEvent: snapshot.pendingEvent,
        draft: retained.status === "ok" ? scopedDraft(retained.value) : null,
        score: scoreLine(snapshot),
      });
    }
    if (retained.status === "ok" && retained.value.captureIntentId === before.pendingEvent.captureIntentId) {
      const settled = storeDraft(ctx, retained.value, "settled");
      if (!settled) {
        return Object.assign(fail("lifecycle-uncertain", true), {
          status: recovered.status,
          settlement: "unverified",
          captureIntentId: before.pendingEvent.captureIntentId,
          draft: scopedDraft(retained.value),
          admission: "submitted",
          teamId: retained.value.command.teamId,
          score: scoreLine(snapshot),
          pendingEvent: snapshot.pendingEvent,
        });
      }
    }
    return {
      ok: true,
      reason: "",
      status: recovered.status,
      replay: true,
      settlement: "settled",
      captureIntentId: before.pendingEvent.captureIntentId,
      teamId: pendingTeam,
      score: scoreLine(snapshot),
      pendingEvent: snapshot.pendingEvent,
      temporalProven: false,
      officialMatchStarted: false,
    };
  }
  if (retained.status !== "ok") return fail("no-pending-submission");
  if (!paintedMatches(painted, retained.value.captureIntentId, retained.value.command.teamId)) return fail("stale-callback");
  if (retained.value.admission === "open") {
    return Object.assign(fail("draft-open"), {
      draft: scopedDraft(retained.value),
      admission: "open",
      teamId: retained.value.command.teamId,
      score: scoreLine(before),
    });
  }
  if (retained.value.admission === "submitted") {
    return confirmControlledGoal(ctx, ticket, scopedDraft(retained.value));
  }
  return fail("no-pending-submission");
}

export function recoverControlledStart(ctx, ticket) {
  const inspected = inspectLifecycleTicket(ctx.lifecycleFs, ctx.matchId, ticket);
  if (!inspected.ok) return inspected;
  const retained = readDeclaration(ctx.lifecycleFs, ctx.matchId);
  if (!retained) return fail(retained === false ? "lifecycle-uncertain" : "declaration-retained-missing", true);
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  const before = port.read();
  const recovered = port.recoverStart();
  const after = port.read();
  if (before.pendingEvent && (!after.pendingEvent || after.pendingEvent.captureIntentId !== before.pendingEvent.captureIntentId)) {
    return fail("lifecycle-uncertain", true);
  }
  if (!recovered || (recovered.status !== "VerifiedStart" && recovered.status !== "ValidReplay")) {
    return Object.assign(fail(recovered && recovered.reason ? recovered.reason : recovered.status, true), { status: recovered && recovered.status });
  }
  return startControlledMatch(ctx, ticket, retained.capturedAtUtc);
}

function closeScore(input, designated) {
  if (input.confirmed !== true) return fail("confirm-required");
  const inspected = inspectLifecycleTicket(input.lifecycleFs, input.matchId, input.ticket);
  if (!inspected.ok) return inspected;
  const port = ensurePort(input);
  if (!port) return fail("writer-held");
  let snapshot;
  try {
    snapshot = port.read();
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  if (!snapshot.start || snapshot.start.status === "OutcomeUnknown") return fail("lifecycle-uncertain", true);
  const retained = readDraft(input);
  if (retained.status === "unreadable") return fail("lifecycle-uncertain", true);
  if (retained.status === "ok" && (retained.value.admission === "submitted" || retained.value.admission === "open")) {
    const opened = openActivatedLifecycle(lifecycleInput(input));
    return Object.assign(fail("event-unresolved", true), {
      pendingEvent: snapshot.pendingEvent,
      draft: scopedDraft(retained.value),
      view: opened.ok ? opened.view : null,
      ticket: input.ticket,
    });
  }
  if (snapshot.pendingEvent) {
    const opened = openActivatedLifecycle(lifecycleInput(input));
    return Object.assign(fail("event-unresolved", true), {
      pendingEvent: snapshot.pendingEvent,
      view: opened.ok ? opened.view : null,
      ticket: input.ticket,
    });
  }
  if (designated.state !== "terminal") {
    const saved = saveState(input, "terminal");
    if (!saved) return fail("lifecycle-uncertain", true);
  }
  const opened = openActivatedLifecycle(lifecycleInput(input));
  return {
    ok: true,
    reason: "",
    state: "terminal",
    score: scoreLine(snapshot),
    view: opened.ok ? opened.view : null,
    ticket: input.ticket,
    elapsedTime: { status: "unavailable" },
    officialMatchStarted: false,
    officialPeriodStarted: false,
    officialMatchEnded: false,
    temporalProven: false,
  };
}

export function controlledLifecycleCommand(input) {
  if (input && TERMINAL[input.intent]) {
    const designated = readControlledDesignation(input.lifecycleFs);
    if (designated === false) return fail("lifecycle-uncertain", true);
    if (designated && designated.matchId === input.matchId) return closeScore(input, designated);
  }
  return performLifecycleCommand({
    fs: input.lifecycleFs,
    matchId: input.matchId,
    intent: input.intent,
    utc: input.utc,
    ticket: input.ticket,
    confirmed: input.confirmed,
    epoch: input.epoch,
    admission: admissionOf(input),
  });
}
