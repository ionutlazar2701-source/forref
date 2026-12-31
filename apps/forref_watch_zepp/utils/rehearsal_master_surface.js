import * as ui from "@zos/ui";
import { bindTrainingPress } from "./training_press.js";
import { blue, bold, command, disabled, matchDots, matchRows, matchTarget, mono, muted, matchWarning, matchMetrics, result, ro, score,
  screen, sides, stripe, teamLabel, teamLine } from "./master_watch.js";
import { teamParticipants, YELLOW } from "./rehearsal_discipline.js";
import { t } from "./match_text.js";
import { ACCENT, TEXT_PRIMARY, TEXT_SECONDARY, TEXT_WARNING } from "./theme.js";
import { medium, regular, semibold, textWidth } from "./watch_surface.js";

const aux = { color: TEXT_SECONDARY };
const yellow = 0xffd600;
const red = 0xff3b30;
export function minute(time) {
  if (!time) return t("timeUnverified");
  const parts = time.split(" + ");
  const [minutes, seconds] = parts[parts.length - 1].split(":").map(Number);
  const elapsed = Math.max(1, minutes + (seconds ? 1 : 0));
  return (parts.length === 2 ? parts[0] + "+" : "") + elapsed + "’";
}

export function paintPreMatch(m, header, actions, note) {
  const s = screen(m);
  const r = m.round;
  const size = r ? 26.4 : 24;
  command(s, s.lane(r ? 113 : 97, r ? 70 : 66, r ? 260 : 342), t("masterIncident"), size, actions.incident, TEXT_PRIMARY, medium);
  const names = sides(header);
  const teamText = names.join(header.presentation ? " vs " : " – ");
  const font = /^[A-Z0-9ĂÂÎȘȚ –]+ vs [A-Z0-9ĂÂÎȘȚ –]+$/.test(teamText) ? bold : semibold;
  const cy = r ? 194 : 177;
  const maxWidth = r ? 370 : 308;
  const { span: width } = teamLine(s, s.lane(cy, 66, maxWidth), teamText, r ? 50 : 48, font);
  if (header.presentation) {
    stripe(s, header, 0, (s.width - width) / 2 - 17, cy);
    stripe(s, header, 1, (s.width + width) / 2 + 5, cy);
  }
  command(s, s.lane(r ? 282 : 272.5, r ? 86 : 95, r ? 406 : 342), t("kickLabel"),
    ro() ? 34 : r ? 50 : 48, actions.kickoff, TEXT_PRIMARY, bold, ro() && !r);
  command(s, s.lane(r ? 369 : 358, r ? 74 : 76, r ? 260 : 342), t("warmup"), size, actions.warmup, TEXT_PRIMARY, medium);
  matchWarning(s, r ? 421 : 412, note);
}

function board(s, header, current, select = [], start = false) {
  const r = s.round;
  const toss = !current;
  const y = toss ? (r ? 186 : 188) : start ? (r ? 231 : 227) : (r ? 249 : 235);
  const bottom = toss ? (r ? 398 : 388) : start ? (r ? 397 : 393) : r ? 417 : 412;
  const cy = toss ? (r || ro() ? 326 : 310) : start ? (r ? 280 : 267) : (r ? 318 : 308);
  const half = r ? 192 : 177;
  s.divider(s.width / 2, y, r && !start && !toss ? 3 : 5, blue, bottom - y);
  for (let i = 0; i < 2; i++) {
    const cx = s.width / 2 + (i - 0.5) * half;
    const x = cx - half / 2;
    const labels = [teamLabel(s, header, i, cx, cy)];
    if (current) labels.push(s.line({ x: cx - 60, y: cy + (start ? 40 : 25), w: 120, h: 65 },
      String(i ? current.away : current.home), 56, { font: mono }));
    if (select[i]) matchTarget(s, { x, y, w: half, h: (toss ? 422 : bottom - 8) - y }, select[i], labels);
  }
}

export function paintCoinToss(m, header, choose) {
  const s = screen(m, t("masterToss"), 28, m.round ? 98 : 75);
  s.line(s.lane(m.round || ro() ? 155 : 124, 66, m.round ? 378 : 354), t("masterFirstKickoff"),
    m.round ? 26 : 25, { ...aux, wrap: true });
  board(s, header, null, choose);
}

export function paintStartMatch(m, header, current, start, warning) {
  const s = screen(m);
  command(s, s.lane(m.round ? 146 : 138, m.round ? 96 : 100, m.round ? 384 : 354),
    t("startMatch"), 44, start);
  const kick = sides(header)[current.kickoffTeamId === header.homeTeamId ? 0 : 1];
  s.line(s.lane(m.round ? 211 : 206, 34), t("masterKickoffTeam") + " · " + kick, 22.8, aux);
  board(s, header, current, [], true);
  matchWarning(s, 405, warning);
  matchDots(m, 1, null, true);
}

// The authority returns the regulation mark and elapsed added time, never a recommendation.
export function liveDigits(face) {
  const parts = face.split(" + ");
  if (parts.length !== 2) return { mark: null, digits: face };
  const [minutes, seconds] = parts[1].split(":");
  return { mark: parts[0], digits: String(Number(parts[0]) + Number(minutes)).padStart(2, "0") + ":" + seconds };
}

export function paintMatchRun(m, header, current, { phase, face, condition, select, swipeTo, warning }) {
  const s = screen(m);
  const { mark, digits } = liveDigits(face);
  const running = current.clock.phase.endsWith("_RUNNING");
  const after = t("afterMark") + " " + mark;
  const heading = !mark ? phase : running ? after : phase + " · " + after;
  s.line(s.lane(m.round ? 93 : 75, 28), heading, 21.6, { font: semibold });
  const clock = s.line(s.lane(m.round ? 161 : 144, 102, m.round ? 380 : 354), digits, current.extraTime ? 86 : 94.6,
    { font: /^[0-9:+]+$/.test(digits) ? mono : semibold });
  const metrics = matchMetrics(s, m.round ? 229 : 214, condition);
  board(s, header, current, select);
  matchWarning(s, m.round ? 406 : 399, warning);
  matchDots(m, 1, swipeTo);
  return { clock, metrics, mark };
}

export function paintCautions(m, header, current, { select, swipeTo }) {
  const s = screen(m, t("masterCautions"), 22, m.round ? 99 : 80);
  const y = m.round ? 121 : 98;
  const w = m.round ? 186 : 171;
  s.divider(s.width / 2, y, 3, blue, current.cards.some(c => c.discipline.sanction === YELLOW) ? 219 : 60);
  const cards = current.cards.filter(({ discipline }) => discipline.sanction === YELLOW);
  for (const [i, id] of [header.homeTeamId, header.awayTeamId].entries()) {
    const cx = s.width / 2 + w * (i - 0.5);
    const x = cx - w / 2;
    const name = teamLabel(s, header, i, cx, y + 23, 30);
    if (select[i]) matchTarget(s, { x, y, w, h: 49 }, select[i], [name]);
    const roster = teamParticipants(header, id);
    const entries = cards.filter(({ teamId }) => teamId === id).map(card => {
      const person = roster.find(({ participantId }) => participantId === card.discipline.participantId);
      const number = card.shirtNumber ?? person?.shirtNumber;
      return { label: number == null ? "—" : String(number).padStart(2, "0"),
        detail: minute(card.time), size: 40, font: number == null ? medium : mono };
    });
    if (entries.length) matchRows(s, { x: x + 3, y: y + 55, w: w - 6, h: 155 }, entries, 73);
  }
  if (!cards.length) s.line(s.lane(285, 45), t("noCautions"), 32, { font: semibold });
  matchDots(m, 2, swipeTo);
}

export function paintMatchSelector(m, entries) {
  const s = screen(m);
  const r = m.round;
  entries.forEach(({ name, action }, i) => {
    const cx = r ? (i % 2 ? 348 : 132) : (i % 2 + 0.5) * s.width / 2;
    const cy = i < 2 ? (r ? 185 : 153) : (r ? 349 : 351);
    s.draw(ui.widget.IMG, { x: cx - 51, y: cy - 51, w: 102, h: 102,
      src: "ui/master-event-" + name + ".png", alpha: action ? 255 : 96, auto_scale: true });
    if (!action) return;
    const top = r ? (i < 2 ? 78 : 267) : (i < 2 ? 64 : 252);
    const bottom = r ? (i < 2 ? 267 : 456) : (i < 2 ? 252 : 450);
    const frame = s.draw(ui.widget.STROKE_RECT, { x: cx - 80, y: cy - 80, w: 160, h: 160,
      line_width: s.px(5), color: ACCENT, radius: 0 });
    frame.setProperty(ui.prop.VISIBLE, false);
    const target = matchTarget(s, { x: (i % 2) * s.width / 2, y: top, w: s.width / 2, h: bottom - top }, action);
    bindTrainingPress(target, down => frame.setProperty(ui.prop.VISIBLE, down));
  });
}

export function paintReason(m, side, recipient, sanction, entries, save, skip) {
  const s = screen(m);
  const r = m.round;
  const y = r ? 94 : 80;
  const name = side + "  " + recipient;
  const { span: w } = teamLine(s, { ...s.lane(y, 30, 256), x: s.width / 2 - 117 }, name, 23, regular);
  s.divider((s.width - w) / 2 - 10, y - 11, 15, sanction === YELLOW ? yellow : red, 22);
  s.line(s.lane(y + 31, 30), t("masterReason"), 22, { color: muted, font: semibold });
  const width = r ? 370 : 354;
  const top = y + 47;
  const footer = r ? 364 : 370;
  matchRows(s, { x: (s.width - width) / 2, y: top, w: width, h: footer - top }, entries, 80,
    { left: true, reasons: true });
  const half = r ? 135 : 177;
  s.divider(s.width / 2 - half, footer, half * 2, blue);
  s.divider(s.width / 2, footer, 1, blue, 62);
  command(s, { x: s.width / 2 - half, y: footer, w: half, h: 61 }, t("masterSkip"), 24, skip, TEXT_PRIMARY, regular);
  const saveBox = { x: s.width / 2, y: footer, w: half, h: 61 };
  if (save) command(s, saveBox, t("masterSave"), 24, save, ACCENT, regular);
  else s.line(saveBox, t("masterSave"), 24, { color: ACCENT });
}

export function paintControls(m, status, controls) {
  const s = screen(m, t("masterControls"), 22);
  if (status) s.line(s.lane(117, 36), status, 19, { color: TEXT_WARNING });
  // W12 keeps the two period controls at 209 and 293. The clock
  // pause/resume command stays reachable by scrolling the same surface.
  const y = status ? 146 : 116;
  const bottom = controls.length > 2 ? 335 : 395;
  matchRows(s, s.lane((bottom + y) / 2, bottom - y), controls.map(row => ({ ...row, size: 35, font: semibold })),
    84, { inset: status ? 20 : 51 });
}

export function paintHalfTime(m, face, { start, events, warning, summary, extraTime }) {
  const s = screen(m, t(extraTime ? "extraBreak" : "masterHalfTime"));
  const node = s.line(s.lane(m.round ? 180 : 160, 98), face, 80, { font: /^[0-9:]+$/.test(face) ? mono : medium });
  s.line(s.lane(255, 30), summary, 21, aux);
  matchWarning(s, 294, warning);
  command(s, s.lane(337, 62, m.round ? 330 : 354), t("startSecond"), 27, start, TEXT_PRIMARY, medium);
  command(s, s.lane(399, 62, m.round ? 270 : 354), t("masterMatchEvents"), 21.6, events, TEXT_PRIMARY, medium);
  return node;
}

// FWATCH 08 · Universal Confirmation (210:328). Each entire half is a
// target. Only its foreground changes while held.
export function paintMatchConfirmation(m, confirm, back) {
  const s = screen(m);
  const half = m.round ? 240 : 225;
  const size = m.round ? 56 : 54;
  const option = (y, key, action) => {
    const box = s.lane(y + half / 2, Math.ceil(size * 1.1), s.width);
    const label = s.line(box, t(key), size, { font: semibold, fit: false });
    matchTarget(s, { x: 0, y, w: s.width, h: half }, action, [label]);
  };
  option(0, "confirmStep", confirm);
  option(half, "back", back);
}

export function paintMatchDecision(m, header, current, { finish, startExtra, warning }) {
  const s = screen(m, t(current.extraTime ? "extraEnded" : "masterSecondEnded"));
  const summary = result(header, current).replace(" – ", "–");
  const y = m.round ? 133 : 116;
  const { span: width } = teamLine(s, s.lane(y, 35, 304), summary, 24, regular);
  if (header.presentation) {
    stripe(s, header, 0, (s.width - width) / 2 - 15, y);
    stripe(s, header, 1, (s.width + width) / 2 + 3, y);
  }
  command(s, s.lane(m.round ? 206 : 186, m.round ? 88 : 96, m.round ? 300 : 354),
    t(current.extraTime ? "masterFullTime" : "finish"), 30, finish);
  if (startExtra) command(s, s.lane(m.round ? 293 : 282, 64), t("masterExtraTime"), 30, startExtra);
  // Shoot-outs are intentionally unavailable and have no touch target.
  const penaltyY = startExtra ? 373 : 304;
  s.line(s.lane(penaltyY, 77, m.round ? 285 : 350), t("masterPenalties"), 30, { color: disabled, font: semibold, wrap: ro() });
  matchWarning(s, 425, warning);
}

export function paintFinalMatch(m, header, current, { events, sync, warning }) {
  const s = screen(m, t("masterFullTime"));
  const names = sides(header);
  const cy = m.round ? 140 : 132;
  names.forEach((name, i) => teamLine(s, { x: s.width / 2 + (i ? 18 : -166), y: cy - 21, w: 148, h: 42 }, name, 28));
  s.line(s.lane(cy, 32, 34), "vs", 18, { color: muted });
  s.line(s.lane(m.round ? 211 : 202, 97), score(current).replace(/ /g, ""), 78, { font: mono });
  matchWarning(s, 266, warning);
  command(s, s.lane(m.round ? 310 : 317, 72, m.round ? 280 : 354), t("masterMatchEvents"), m.round ? 25 : 30, events, TEXT_PRIMARY, medium);
  command(s, s.lane(m.round ? 382 : 389, 72, m.round ? 280 : 354), t("masterSync"), m.round ? 25 : 30, sync, TEXT_PRIMARY, medium, ro());
}

export function paintMatchSync(m, { message, detail, action, invoke, remove }) {
  const s = screen(m, t("masterSync"));
  const cy = m.round ? 223 : 213;
  const long = textWidth(message, 32, semibold) > 354;
  s.line(s.lane(long ? cy - 28 : cy, long ? 120 : 54), message, long ? 23 : 32, { font: semibold, wrap: true });
  s.line(s.lane(cy + 44, 44), detail, 21, { ...aux, wrap: true });
  if (remove) {
    // Cleanup remains an explicit, independently verified option below Back.
    const box = s.lane(380, 98, m.round ? 260 : 344);
    const body = s.viewport(box, 155);
    command(body, { x: 0, y: 36, w: box.w, h: 62 }, action, 27, invoke);
    command(body, { x: 0, y: 99, w: box.w, h: 56 }, t("rehearsalRemove"), 20, remove);
  } else {
    const size = m.round ? (ro() ? 20 : 25) : 27;
    command(s, s.lane(399, 62, m.round ? 260 : 344), action, size, invoke, TEXT_PRIMARY, medium);
  }
}

export function paintMatchStatus(m, finish, retry) {
  const s = screen(m, t("matchStatus"));
  s.line(s.lane(220, 72), t(finish ? "finishUnknown" : "periodUnknown"), 30, { font: semibold });
  s.line(s.lane(289, 68), t(finish ? "finishPending" : "periodPending"), 21, { ...aux, wrap: true });
  command(s, s.lane(395, 62, m.round ? 265 : 354), t("matchCheck"), 24, retry);
}
