import { readStoredText } from "./goal_journal.js";
import { inspectLifecycleTicket, openActivatedLifecycle, performLifecycleCommand, startControlledPreview } from "./match_lifecycle.js";
import { validDeclaration } from "./controlled_start_declaration.js";
import { openControlledWatchMatch } from "./controlled_watch_capture.js";
import { resolveSelectedMatch } from "./selected_match.js";

const DESIGNATION = "forref_watch_controlled_designation_v1.txt";
const GOAL_PHASES = {
  FIRST_HALF_RUNNING: true,
  FIRST_HALF_PAUSED: true,
  SECOND_HALF_RUNNING: true,
  SECOND_HALF_PAUSED: true,
};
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
    officialMatchStarted: false,
    officialPeriodStarted: false,
    officialMatchEnded: false,
  };
}

function pathFor(name) {
  return "data://" + name;
}

function readJson(fs, name) {
  const read = readStoredText(fs, pathFor(name));
  if (read.status === "absent") return { status: "absent" };
  if (read.status !== "ok") return { status: "unreadable" };
  try {
    const value = JSON.parse(read.text);
    return value && typeof value === "object" ? { status: "ok", value: value } : { status: "unreadable" };
  } catch (err) {
    return { status: "unreadable" };
  }
}

function writeJson(fs, name, value) {
  const text = JSON.stringify(value);
  try {
    fs.writeFileSync({ path: pathFor(name), data: text, options: { encoding: "utf8" } });
  } catch (err) {
    return false;
  }
  const back = readStoredText(fs, pathFor(name));
  return back.status === "ok" && back.text === text;
}

function declarationName(matchId) {
  return "forref_watch_controlled_declaration_v1." + matchId + ".txt";
}

function draftName(matchId) {
  return "forref_watch_controlled_goal_draft_v1." + matchId + ".txt";
}

export function readControlledDesignation(fs) {
  const read = readJson(fs, DESIGNATION);
  if (read.status === "absent") return null;
  if (read.status !== "ok" || read.value.v !== 1 || typeof read.value.matchId !== "string") return false;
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

function ensurePort(ctx) {
  if (!ctx || !ctx.matchId || !ctx.sportingFs || typeof ctx.fixtureRecordedAt !== "function") return null;
  if (runtime.port) return runtime.matchId === ctx.matchId ? runtime.port : null;
  runtime.matchId = ctx.matchId;
  runtime.port = openControlledWatchMatch({
    controlled: true,
    exclusiveWriter: true,
    matchId: ctx.matchId,
    registry: ctx.registry,
    installation: ctx.installation,
    openProvision: ctx.openProvision,
    fs: ctx.sportingFs,
    subjectBindings: [],
    allocateIntentId: () => takeIntentId(ctx.lifecycleFs),
    fixtureRecordedAt: ctx.fixtureRecordedAt,
  });
  return runtime.port;
}

function takeIntentId(fs) {
  const row = readControlledDesignation(fs);
  if (!row) throw new Error("designation-required");
  const next = (row.intentSerial || 0) + 1;
  const saved = {
    v: 1,
    matchId: row.matchId,
    contentHash: row.contentHash,
    intentSerial: next,
  };
  if (!writeJson(fs, DESIGNATION, saved)) throw new Error("designation-uncertain");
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
    principalId: view.principalId,
    writerDeviceId: view.writerDeviceId,
    generation: view.generation,
    halfDurationMs: view.halfDurationMs,
  };
}

function declarationFrom(view, sample) {
  return {
    intentId: sample.intentId,
    matchId: view.matchId,
    contentHash: view.contentHash,
    anchor: {
      kind: "START_GAME_DECLARATION",
      capturedAt: sample.capturedAt,
      continuityDomainId: sample.continuityDomainId,
      monotonicElapsedMs: sample.monotonicElapsedMs,
    },
  };
}

function sameDeclaration(left, right) {
  if (!left || !right) return false;
  return left.intentId === right.intentId && left.matchId === right.matchId && left.contentHash === right.contentHash &&
    left.anchor && right.anchor &&
    left.anchor.kind === right.anchor.kind &&
    left.anchor.capturedAt === right.anchor.capturedAt &&
    left.anchor.continuityDomainId === right.anchor.continuityDomainId &&
    left.anchor.monotonicElapsedMs === right.anchor.monotonicElapsedMs;
}

function readDeclaration(fs, matchId) {
  const read = readJson(fs, declarationName(matchId));
  if (read.status === "absent") return null;
  if (read.status !== "ok") return false;
  return read.value;
}

function attachmentMatches(snapshot, declaration) {
  const identity = snapshot && snapshot.identity;
  const start = snapshot && snapshot.start;
  const attachment = start && start.attachment;
  if (!identity || !attachment || !declaration) return false;
  if (identity.matchId !== declaration.matchId || identity.contentHash !== declaration.contentHash) return false;
  if (attachment.matchId !== identity.matchId || attachment.contentHash !== identity.contentHash) return false;
  if (attachment.principalId !== identity.principalId || attachment.writerDeviceId !== identity.writerDeviceId) return false;
  if (attachment.generation !== identity.generation) return false;
  if (typeof attachment.matchStartedRecordId !== "string" || !attachment.matchStartedRecordId) return false;
  if (typeof attachment.periodStartedRecordId !== "string" || !attachment.periodStartedRecordId) return false;
  if (attachment.matchStartedRecordId === attachment.periodStartedRecordId) return false;
  const anchor = attachment.anchor || {};
  if (anchor.capturedAt !== declaration.anchor.capturedAt) return false;
  if (anchor.continuityDomainId !== declaration.anchor.continuityDomainId) return false;
  if (anchor.monotonicElapsedMs !== declaration.anchor.monotonicElapsedMs) return false;
  if (attachment.temporalTrust !== "controlled-declaration-verified") return false;
  if (attachment.continuity !== "unassessed") return false;
  if (attachment.halfDurationMs !== identity.halfDurationMs) return false;
  if (snapshot.officialFirstHalfAuthorized === true) return false;
  return true;
}

function anchorUtc(declaration) {
  const parsed = Date.parse(declaration.anchor.capturedAt);
  return Number.isSafeInteger(parsed) ? parsed : null;
}

function sportingStarted(status) {
  return status === "VerifiedStart" || status === "ValidReplay" || status === "IntentPending" ||
    status === "IncompleteStart" || status === "OutcomeUnknown";
}

export function designateControlledMatch(ctx) {
  const opened = openActivatedLifecycle(lifecycleInput(ctx));
  if (!opened.ok) return opened;
  if (opened.view.phase !== "READY") return fail("preview-not-promoted");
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
  const designation = { v: 1, matchId: ctx.matchId, contentHash: opened.view.contentHash, intentSerial: 0 };
  if (!writeJson(ctx.lifecycleFs, DESIGNATION, designation)) return fail("lifecycle-uncertain", true);
  const back = readControlledDesignation(ctx.lifecycleFs);
  if (!back || back.matchId !== ctx.matchId || back.contentHash !== designation.contentHash) return fail("lifecycle-uncertain", true);
  return Object.assign({ ok: true, designation: back, replay: false }, opened);
}

function retainDeclaration(ctx, view, sample) {
  const retained = readDeclaration(ctx.lifecycleFs, ctx.matchId);
  if (retained === false) return fail("lifecycle-uncertain", true);
  if (retained) {
    if (sample && sample.available === true && !sameDeclaration(retained, declarationFrom(view, sample))) {
      return fail("declaration-conflict");
    }
    if (!validDeclaration(retained, declaredContext(view))) return fail("invalid-declaration");
    return { ok: true, declaration: retained };
  }
  if (!sample || sample.available !== true) {
    return Object.assign(fail("temporal-evidence-unavailable", true), { blocker: sample && sample.blocker ? sample.blocker : "zepp-monotonic-absent" });
  }
  const declaration = declarationFrom(view, sample);
  if (!validDeclaration(declaration, declaredContext(view))) return fail("invalid-declaration");
  if (!writeJson(ctx.lifecycleFs, declarationName(ctx.matchId), declaration)) return fail("lifecycle-uncertain", true);
  const back = readDeclaration(ctx.lifecycleFs, ctx.matchId);
  if (!sameDeclaration(back, declaration)) return fail("lifecycle-uncertain", true);
  return { ok: true, declaration: back };
}

function attachClock(ctx, ticket, declaration, view) {
  if (view.phase !== "READY") {
    return { ok: true, attached: true, replay: true, ticket: ticket, view: view };
  }
  const utc = anchorUtc(declaration);
  if (utc == null) return fail("clock-anchor-unreadable", true);
  const started = startControlledPreview(ctx.lifecycleFs, ctx.matchId, utc, ticket, admissionOf(ctx));
  if (!started.ok) return started;
  if (started.view.openStartUtc !== utc) return fail("clock-anchor-conflict", true);
  return Object.assign({ attached: true, utc: utc }, started);
}

export function startControlledMatch(ctx, ticket, sample) {
  const inspected = inspectLifecycleTicket(ctx.lifecycleFs, ctx.matchId, ticket);
  if (!inspected.ok) return inspected;
  const opened = openActivatedLifecycle(lifecycleInput(ctx));
  if (!opened.ok) return opened;
  if (opened.view.matchId !== ticket.matchId) return fail("stale-callback");
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  let current;
  try {
    current = port.read();
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  const status = current.start && current.start.status;
  if (!sportingStarted(status) && opened.view.phase !== "READY") return fail("preview-not-promoted");
  if (!sportingStarted(status) && opened.view.kickoffTeamId !== opened.view.homeTeamId && opened.view.kickoffTeamId !== opened.view.awayTeamId) {
    return fail("kickoff-required");
  }
  const retained = retainDeclaration(ctx, opened.view, sample);
  if (!retained.ok) return retained;
  let committed;
  try {
    if (status === "IntentPending" || status === "IncompleteStart" || status === "OutcomeUnknown") committed = port.recoverStart();
    else committed = port.commitKickOff(retained.declaration);
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  const verified = committed.status === "VerifiedStart" || committed.status === "ValidReplay";
  if (!verified) {
    return Object.assign(fail(committed.reason || committed.status, true), {
      status: committed.status,
      recovery: committed.recovery,
      temporalProven: false,
    });
  }
  let snapshot;
  try {
    snapshot = port.read();
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  if (!attachmentMatches(snapshot, retained.declaration)) {
    return Object.assign(fail("attachment-unverified", true), { status: committed.status, score: scoreLine(snapshot) });
  }
  const clock = attachClock(ctx, ticket, retained.declaration, opened.view);
  const score = scoreLine(snapshot);
  console.log(
    "FORREF_CONTROLLED start=" + committed.status +
      " official=false temporalProven=false continuity=unassessed match=" + ctx.matchId
  );
  if (!clock.ok) {
    return Object.assign(clock, { status: committed.status, score: score, temporalProven: false, attachment: snapshot.start.attachment });
  }
  return {
    ok: true,
    reason: "",
    status: committed.status,
    uncertain: false,
    temporalProven: false,
    continuity: "unassessed",
    temporalTrust: "controlled-declaration-verified",
    attachment: snapshot.start.attachment,
    score: score,
    ticket: clock.ticket || ticket,
    view: clock.view || opened.view,
    replay: committed.status === "ValidReplay" || clock.replay === true,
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
  if (!designated || designated.matchId !== ctx.matchId) return Object.assign(fail("not-designated"), { score: { kind: "ScoreUnavailable", text: "" } });
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  let snapshot;
  try {
    snapshot = port.read();
  } catch (err) {
    return fail("lifecycle-uncertain", true);
  }
  return {
    ok: true,
    reason: "",
    temporalProven: false,
    officialMatchStarted: false,
    score: scoreLine(snapshot),
    start: snapshot.start,
    pendingEvent: snapshot.pendingEvent,
    identity: snapshot.identity,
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
  return { ok: true, phase: inspected.record.clock.phase, selected: selected.context, seq: inspected.record.clock.seq };
}

function draftAdmission(value) {
  if (!value) return "";
  if (value.admission === "open" || value.admission === "submitted" || value.admission === "settled" || value.admission === "cancelled") {
    return value.admission;
  }
  return "";
}

function draftUsable(value) {
  return !!(
    value &&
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
  const read = readJson(ctx.lifecycleFs, draftName(ctx.matchId));
  if (read.status === "absent") return { status: "absent" };
  if (read.status !== "ok" || !draftUsable(read.value)) return { status: "unreadable" };
  return { status: "ok", value: read.value };
}

function draftBody(value) {
  return {
    matchId: value.matchId,
    contentHash: value.contentHash,
    captureIntentId: value.captureIntentId,
    command: value.command,
  };
}

function storeDraft(ctx, draft, admission) {
  const stored = Object.assign({}, draftBody(draft), { admission: admission });
  if (!writeJson(ctx.lifecycleFs, draftName(ctx.matchId), stored)) return null;
  const back = readDraft(ctx);
  if (back.status !== "ok" || back.value.captureIntentId !== draft.captureIntentId || back.value.admission !== admission) return null;
  return back.value;
}

export function beginControlledGoal(ctx, ticket, teamId) {
  const gate = freshGoalAdmitted(ctx, ticket);
  if (!gate.ok) return gate;
  if (teamId !== gate.selected.homeTeamId && teamId !== gate.selected.awayTeamId) return fail("stale-callback");
  const retained = readDraft(ctx);
  if (retained.status === "unreadable") return fail("lifecycle-uncertain", true);
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  const snapshot = port.read();
  if (snapshot.pendingEvent) {
    const pendingDraft = retained.status === "ok" ? draftBody(retained.value) : null;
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
      draft: draftBody(retained.value),
      admission: retained.value.admission,
      teamId: retained.value.command.teamId,
      score: scoreLine(snapshot),
    });
  }
  if (!GOAL_PHASES[gate.phase]) return fail("goal-phase");
  const draft = port.createGoalDraft(teamId);
  if (!draft || draft.status) return fail(draft && draft.reason ? draft.reason : "invalid-draft");
  if (draft.matchId !== ctx.matchId || !draft.command || draft.command.teamId !== teamId || draft.command.type !== "GOAL") return fail("invalid-draft");
  const back = storeDraft(ctx, draft, "open");
  if (!back) return fail("lifecycle-uncertain", true);
  return {
    ok: true,
    reason: "",
    draft: draftBody(back),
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
  if (draft.command.teamId !== gate.selected.homeTeamId && draft.command.teamId !== gate.selected.awayTeamId) return fail("stale-callback");
  const retained = readDraft(ctx);
  if (retained.status === "unreadable") return fail("lifecycle-uncertain", true);
  if (retained.status === "ok" && retained.value.admission === "cancelled") return fail("draft-cancelled");
  if (retained.status === "ok" && retained.value.captureIntentId !== draft.captureIntentId) return fail("draft-unresolved", true);
  if (retained.status === "ok" && retained.value.command && retained.value.command.teamId !== draft.command.teamId) return fail("draft-unresolved", true);
  if (retained.status === "ok" && draft.command.teamId !== retained.value.command.teamId) return fail("draft-unresolved", true);
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  const before = port.read();
  const pendingId = before.pendingEvent && before.pendingEvent.captureIntentId;
  const recovering = pendingId && pendingId === draft.captureIntentId;
  if (!recovering && !GOAL_PHASES[gate.phase]) return fail("goal-phase");
  const marked = storeDraft(ctx, draft, "submitted");
  if (!marked) return fail("lifecycle-uncertain", true);
  const submitted = port.submitGoal(draftBody(marked));
  const snapshot = port.read();
  const score = scoreLine(snapshot);
  if (!submitted || (submitted.status !== "Confirmed" && submitted.status !== "ValidReplay")) {
    return Object.assign(fail(submitted && submitted.reason ? submitted.reason : "lifecycle-uncertain", true), {
      status: submitted && submitted.status,
      draft: draftBody(marked),
      score: score,
      pendingEvent: snapshot.pendingEvent,
    });
  }
  const settled = storeDraft(ctx, marked, "settled");
  if (!settled) {
    return Object.assign(fail("lifecycle-uncertain", true), {
      status: submitted.status,
      settlement: "unverified",
      draft: draftBody(marked),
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
    draft: draftBody(settled),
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
    draft: draftBody(cancelled),
    teamId: cancelled.command.teamId,
    score: afterScore,
    temporalProven: false,
    officialMatchStarted: false,
  };
}

export function recoverControlledEvent(ctx, ticket) {
  const gate = freshGoalAdmitted(ctx, ticket);
  if (!gate.ok) return gate;
  const retained = readDraft(ctx);
  if (retained.status === "unreadable") return fail("lifecycle-uncertain", true);
  const port = ensurePort(ctx);
  if (!port) return fail("writer-held");
  const before = port.read();
  if (before.pendingEvent) {
    const recovered = port.recoverEvent();
    const snapshot = port.read();
    if (!recovered || (recovered.status !== "Confirmed" && recovered.status !== "ValidReplay")) {
      return Object.assign(fail(recovered && recovered.reason ? recovered.reason : "lifecycle-uncertain", true), {
        status: recovered && recovered.status,
        pendingEvent: snapshot.pendingEvent,
        draft: retained.status === "ok" ? draftBody(retained.value) : null,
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
          draft: draftBody(retained.value),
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
      teamId: retained.status === "ok" ? retained.value.command.teamId : "",
      score: scoreLine(snapshot),
      pendingEvent: snapshot.pendingEvent,
      temporalProven: false,
      officialMatchStarted: false,
    };
  }
  if (retained.status === "ok" && retained.value.admission === "open") {
    return Object.assign(fail("draft-open"), {
      draft: draftBody(retained.value),
      admission: "open",
      teamId: retained.value.command.teamId,
      score: scoreLine(before),
    });
  }
  if (retained.status === "ok" && retained.value.admission === "submitted") {
    return confirmControlledGoal(ctx, ticket, draftBody(retained.value));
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
  const recovered = port.recoverStart();
  if (!recovered || (recovered.status !== "VerifiedStart" && recovered.status !== "ValidReplay")) {
    return Object.assign(fail(recovered && recovered.reason ? recovered.reason : recovered.status, true), { status: recovered && recovered.status });
  }
  return startControlledMatch(ctx, ticket, null);
}

export function controlledLifecycleCommand(input) {
  if (input && TERMINAL[input.intent]) {
    const designated = readControlledDesignation(input.lifecycleFs);
    if (designated === false) return fail("lifecycle-uncertain", true);
    if (designated && designated.matchId === input.matchId) {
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
      if (retained.status === "ok" && retained.value.admission === "submitted") {
        const opened = openActivatedLifecycle(lifecycleInput(input));
        return Object.assign(fail("event-unresolved", true), {
          pendingEvent: snapshot.pendingEvent,
          draft: draftBody(retained.value),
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
    }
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
