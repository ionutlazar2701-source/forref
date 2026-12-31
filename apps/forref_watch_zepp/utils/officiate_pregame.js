import * as ui from "@zos/ui";
import { Geolocation, HeartRate } from "@zos/sensor";
import { activityPulse } from "./activity_haptic.js";
import { setWidgetText } from "./chrome.js";
import { command, matchDots, matchMetrics, matchRows, matchTarget, mono, screen, sides } from "./master_watch.js";
import { formatElapsed } from "./match_clock.js";
import { t } from "./match_text.js";
import { ACCENT, TEXT_PRIMARY, TEXT_SECONDARY, TEXT_WARNING } from "./theme.js";
import { emptyTrainingBody, observePosition } from "./training_metrics.js";
import { createTrainingSensors } from "./training_sensors.js";
import { medium, regular, semibold } from "./watch_surface.js";

const aux = { color: TEXT_SECONDARY };
const duration = 15 * 60000;
const plan = [["warmEasy", 4], ["warmIntervals", 8], ["warmCool", 3]];
const fmt = ms => formatElapsed(Math.ceil(ms / 1000) * 1000);

export function previousIncident(draft) {
  if ("detail" in draft) return { type: draft.type, team: draft.team };
  if ("team" in draft) return { type: draft.type };
  return draft.type ? {} : null;
}

export function paintIncident(m, header, draft, change, save) {
  const { type, team, detail } = draft;
  const teamNames = sides(header);
  const title = !type ? "masterIncident" : team === undefined ? "incidentSubject" :
    detail === undefined ? "incidentDetails" : "incidentReview";
  const s = screen(m, !type ? t(title) : null, 25.2);
  if (type) s.line(s.lane(m.round ? 94 : 80, 46, m.round ? 300 : 350), t(title), 34, { font: semibold });
  const w = m.round ? 336 : 342;
  const list = (items, select, h, start = 104) => {
    const rows = items.map(([label, code]) => ({ label, size: 34, font: type ? regular : medium,
      action: select ? () => select(code) : null }));
    matchRows(s, { x: (s.width - w) / 2, y: m.round ? 122 : start, w, h: m.round ? (type ? h - 24 : 288) : h },
      rows, m.round ? 72 : 80, { left: !m.round, wrap: true });
  };
  if (!type) return list(["DISCIPLINE", "SAFETY", "ADMIN", "OTHER"].map(code => [t("incident" + code), code]),
    code => change({ type: code }), 320, 94);
  if (team === undefined) return list([[teamNames[0], header.homeTeamId], [teamNames[1], header.awayTeamId],
    [t("incidentUnknown"), null]], id => change({ type, team: id }), 296);
  if (detail === undefined) {
    list(["SURFACE", "EQUIPMENT", "OTHER"].map(code => [t("incident" + code), code]),
      code => change({ type, team, detail: code }), 240);
    return command(s, s.lane(389, 66, m.round ? 260 : 354), t("incidentSkip"), 34, () => change({ type, team, detail: null }));
  }
  const lines = [t("incident" + type), team ? teamNames[team === header.homeTeamId ? 0 : 1] : t("incidentUnknown")];
  if (detail) lines.push(t("incident" + detail));
  lines.push(t("incidentBefore"));
  const rows = lines.map((label, i) => i === lines.length - 1 ? { label, size: 21, color: TEXT_SECONDARY } : { label, size: 34 });
  matchRows(s, { x: (s.width - w) / 2, y: m.round ? 119 : 104, w, h: m.round ? 236 : 257 },
    rows, m.round ? 72 : 80, { left: !m.round, wrap: true });
  command(s, s.lane(397, 59, m.round ? 255 : 354), t("incidentConfirm"), 27,
    () => save(team, type + (detail ? "/" + detail : "")));
}

// W08 is isolated from Train history and the match clock. Phase changes are
// projected from elapsed time so a delayed callback may cross several blocks.
export function warmPhase(elapsed) {
  const minute = 60000;
  if (elapsed < 4 * minute) return { index: 0, name: "warmEasy", end: 4 * minute };
  if (elapsed < 12 * minute) {
    const n = Math.floor(elapsed / minute) - 4;
    return { index: n + 1, name: n % 2 ? "warmRest" : "warmWork", round: 1 + Math.floor(n / 2), end: (5 + n) * minute };
  }
  if (elapsed < duration) return { index: 9, name: "warmCool", end: duration };
  return null;
}

function preview(m, expanded, toggle, start) {
  const s = screen(m);
  s.line(s.lane(m.round ? 93 : 80, 44), t("warmup"), 34, { font: medium });
  const h = expanded || m.round ? 77 : 90;
  plan.forEach(([key, minutes], i) => {
    const y = (m.round ? 119 : 105) + i * h;
    const w = m.round ? 328 : 354;
    const x = (s.width - w) / 2;
    const label = s.line({ x, y, w: w - 80, h }, t(key), 25, { align: ui.align.LEFT });
    const time = s.line({ x: x + w - 76, y, w: 76, h }, fmt(minutes * 60000), 25, { font: mono });
    if (i !== 2) s.divider(x, y + h, w);
    if (i === 1) matchTarget(s, { x, y, w, h }, toggle, [label, time]);
  });
  if (expanded) s.line(s.lane(m.round ? 365 : 355, 33, m.round ? 294 : 354),
    "4 × [" + t("warmWork") + " 01:00 · " + t("warmRest") + " 01:00]", 19, aux);
  command(s, s.lane(m.round ? 409 : 400, expanded ? 48 : 54, m.round ? 224 : 354), t("trainStartShort"), 27, start, TEXT_PRIMARY, medium);
}

export function newWarmup() {
  return { mode: "preview", elapsed: 0, started: null, sensors: createTrainingSensors({ Geolocation, HeartRate }),
    body: emptyTrainingBody(), sheet: 1, reading: {} };
}

export function warmElapsed(w, now) {
  return w.started == null ? w.elapsed : now < w.started ? null : Math.min(duration, w.elapsed + now - w.started);
}

function sample(w, elapsed) {
  if (w.started == null || w.sampled === Math.floor(elapsed / 1000)) return w.reading;
  w.sampled = Math.floor(elapsed / 1000);
  const { bpm, fix } = w.sensors.sample();
  const gps = fix && Number.isFinite(fix.lat) && Number.isFinite(fix.lon) && Math.abs(fix.lat) <= 90 && Math.abs(fix.lon) <= 180;
  if (gps) w.body = observePosition(w.body, { ...fix, elapsedMs: elapsed }, true).body;
  w.reading = { hrFresh: Number.isFinite(bpm) && bpm >= 30 && bpm <= 230, hrBpm: bpm,
    gpsState: gps ? "READY" : "LOST", distanceKnown: w.body.trackPoints >= 2, distanceMeters: w.body.distanceMeters };
  return w.reading;
}

export function paintWarmup(m, w, active, paint, close) {
  const change = updates => {
    if (!active()) return;
    Object.assign(w, updates);
    paint();
  };
  const play = () => {
    if (!active()) return;
    w.sensors.start();
    change({ mode: "active", started: Date.now(), sheet: 1 });
  };
  if (w.mode === "preview") return preview(m, w.details, () => change({ details: !w.details }), play);
  const pause = () => {
    const elapsed = warmElapsed(w, Date.now());
    w.sensors.stop();
    w.body.anchor = null;
    w.elapsed = elapsed;
    w.started = null;
  };
  const finish = complete => {
    if (!active()) return;
    pause();
    change({ mode: "done", complete });
  };
  const s = screen(m);
  if (w.mode === "done") {
    s.line(s.lane(89, 39), t("warmup"), 28, { color: ACCENT, font: semibold });
    s.line(s.lane(184, 60), t(w.elapsed == null ? "timeUnverified" : w.complete ? "warmDone" : "warmPartial"),
      32, { color: w.elapsed == null ? TEXT_WARNING : TEXT_PRIMARY, font: semibold });
    if (w.elapsed != null) s.line(s.lane(237, 58), "15:00 " + t("warmPlanned") + " · " + fmt(w.elapsed) + " " + t("warmObserved"), 20, aux);
    return command(s, s.lane(319, 81), t("warmBack"), 34, close);
  }
  if (w.mode === "end") {
    s.line(s.lane(85, 44), t("warmEnd"), 34, { font: semibold });
    s.line(s.lane(126, 37), t("warmChoose"), 20, aux);
    [() => finish(true), () => finish(false), () => change({ mode: "active" })].forEach((fn, i) =>
      command(s, s.lane(178 + i * 64, 62), t(["warmFinish", "warmInterrupt", "back"][i]), 27, fn));
    return;
  }
  const elapsed = warmElapsed(w, Date.now());
  const phase = elapsed == null ? null : warmPhase(elapsed);
  if (!phase) return finish(elapsed === duration);
  const running = w.started != null;
  let clock, metrics;
  if (w.sheet === 0) {
    s.line(s.lane(m.round ? 94 : 77, 30), t(running ? "warmup" : "trainPaused"), 22, aux);
    command(s, s.lane(209, 80), t(running ? "trainPause" : "trainResume"), 36, () => {
      if (!active()) return;
      if (!running) return play();
      pause();
      change({ sheet: 1 });
    });
    command(s, s.lane(292, 80), t("warmStop"), 30, () => change({ mode: "end" }));
  } else {
    const shift = m.round ? 16 : 0;
    s.line(s.lane(90 + shift, 43), t(phase.name).toUpperCase() + (running ? "" : " · " + t("trainPaused")), 32, { ...aux, font: semibold });
    clock = s.line(s.lane(169 + shift, 95), fmt(phase.end - elapsed), 80, { font: mono });
    metrics = matchMetrics(s, 241 + shift, sample(w, elapsed));
    for (let i = 0; i < 10; i++) {
      s.draw(ui.widget.FILL_RECT, { x: s.width / 2 - 136 + i * 27.7, y: 281 + shift, w: 23, h: 7,
        radius: s.px(4), color: i === phase.index ? ACCENT : i < phase.index ? 0x969696 : 0x26363b });
    }
    const progress = phase.round ? t("trainRound") + " " + phase.round + " / 4" : t("warmPhase") + " " + (phase.index + 1) + " / 10";
    s.line(s.lane(305 + shift, 26), progress, 18, aux);
    s.line(s.lane(346 + shift, 24), t("trainNext"), 17, aux);
    const next = warmPhase(phase.end);
    s.line(s.lane(369 + shift, 31, 275), next ? t(next.name).toUpperCase() + " · " + fmt(next.end - phase.end) : t("finish"), 24);
  }
  matchDots(m, w.sheet, sheet => change({ sheet }), false, 2);
  if (running) return setInterval(() => {
    if (!active()) return;
    const ms = warmElapsed(w, Date.now());
    if (ms == null || ms === duration) return finish(ms === duration);
    if (ms >= phase.end) { activityPulse("period"); return paint(); }
    const reading = sample(w, ms);
    if (clock) {
      setWidgetText(clock, fmt(phase.end - ms));
      metrics(reading);
    }
  }, 500);
}
