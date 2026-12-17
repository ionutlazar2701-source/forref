import * as ui from "@zos/ui";
import { blue, bold, command, disabled, matchDots, matchRows, matchTarget, mono, muted, practice, result, ro, score,
  screen, sides, stripe, teamLabel } from "./master_watch.js";
import { PARTICIPANT, teamParticipants, YELLOW } from "./rehearsal_discipline.js";
import { t } from "./text.js";
import { ACCENT, TEXT_PRIMARY, TEXT_SECONDARY, TEXT_WARNING } from "./theme.js";
import { medium, regular, semibold, textWidth } from "./watch_surface.js";

const aux = { color: TEXT_SECONDARY };
const yellow = 0xffd600;
const red = 0xff3b30;
const categories = new Map([["GOAL", "breakGoals"], ["CARD", "masterDiscipline"], ["SUBSTITUTION", "masterSubstitutions"]]);

export function paintPreMatch(m, header, actions, note) {
  const s = screen(m);
  const r = m.round;
  const size = r ? 26.4 : 24;
  command(s, s.lane(r ? 113 : 97, r ? 70 : 66, r ? 260 : 342), t("masterIncident"), size, actions.incident, TEXT_SECONDARY, medium);
  const names = sides(header);
  const teamText = names.join(header.presentation ? " vs " : " – ");
  const font = /^[A-Z0-9ĂÂÎȘȚ –]+ vs [A-Z0-9ĂÂÎȘȚ –]+$/.test(teamText) ? bold : semibold;
  const cy = r ? 194 : 177;
  const maxWidth = r ? 370 : 308;
  const width = typeof ui.getTextLayout === "function" ?
    Math.min(maxWidth, Math.ceil(textWidth(teamText, r ? 50 : 48, font)) + 3) : maxWidth;
  s.line(s.lane(cy, 66, width), teamText, r ? 50 : 48, { font });
  if (header.presentation) {
    stripe(s, header, 0, (s.width - width) / 2 - 17, cy);
    stripe(s, header, 1, (s.width + width) / 2 + 5, cy);
  }
  command(s, s.lane(r ? 282 : 272.5, r ? 86 : 95, r ? 406 : 342), ro() ? "LOVITURĂ DE ÎNCEPERE" : "KICK-OFF",
    ro() ? (r ? 34 : 28) : r ? 50 : 48, actions.kickoff, TEXT_PRIMARY, bold);
  command(s, s.lane(r ? 369 : 358, r ? 74 : 76, r ? 260 : 342), t("warmup"), size, actions.warmup, TEXT_SECONDARY, medium);
  if (note) practice(s, r ? 421 : 412, note);
}

export function paintWarmup(m, face, label, action) {
  const s = screen(m);
  s.line(s.lane(m.round ? 111 : 89, 46), t("warmup"), 32, { color: TEXT_SECONDARY, font: semibold });
  const clock = s.line(s.lane(m.round ? 190 : 169, 100), face, 80, { font: mono });
  command(s, s.lane(318, 76), label, ro() ? 27 : 32, action);
  return clock;
}

export function paintIncident(m) {
  const s = screen(m, t("masterIncident"), 25.2);
  s.line(s.lane(238, 92), t("recordingUnavailable"), 30, { font: semibold, wrap: true });
}

function board(s, header, current, select = [], start = false) {
  const r = s.round;
  const toss = !current;
  const y = toss ? (r ? 218 : 188) : start ? (r ? 231 : 227) : (r ? 249 : 235);
  const bottom = toss ? 388 : r ? 399 : 393;
  const cy = toss ? (r ? 342 : 310) : start ? (r ? 309 : 304) : (r ? 318 : 308);
  const half = r ? 192 : 177;
  s.draw(ui.widget.IMG, { x: s.width / 2, y, w: 5, h: bottom - y,
    src: "ui/brand-divider-vertical.png", auto_scale: true });
  for (let i = 0; i < 2; i++) {
    const cx = s.width / 2 + (i - 0.5) * half;
    const x = cx - half / 2;
    const label = ro() ? (i ? "OASPEȚI" : "GAZDE") : t(i ? "away" : "home");
    s.line({ x, y: cy - 53, w: half, h: 28 }, label, 18,
      { font: medium, color: toss || start ? TEXT_SECONDARY : muted });
    teamLabel(s, header, i, cx, cy);
    if (current) s.line({ x: cx - 60, y: cy + 25, w: 120, h: 65 }, String(i ? current.away : current.home), 56, { font: mono });
    if (select[i]) {
      const top = toss ? (r ? 219 : 155) : y;
      matchTarget(s, { x, y: top, w: half, h: (toss ? 430 : bottom) - top }, select[i]);
    }
  }
}

export function paintCoinToss(m, header, choose) {
  const s = screen(m, t("masterToss"), 28, m.round ? 98 : 83);
  s.line(s.lane(m.round ? 180 : 137, 74, m.round ? 378 : 338), t("masterFirstKickoff"),
    m.round ? 26 : 25, { ...aux, wrap: true });
  board(s, header, null, choose);
}

export function paintStartMatch(m, header, current, start, warning) {
  const s = screen(m);
  command(s, s.lane(m.round ? 146 : 138, m.round ? 96 : 100, m.round ? 384 : 354),
    ro() ? "ÎNCEPE MECIUL" : t("startGame"), 44, start);
  const kick = sides(header)[current.kickoffTeamId === header.homeTeamId ? 0 : 1];
  s.line(s.lane(m.round ? 211 : 206, 34), t("masterKickoffTeam") + " · " + kick, 22.8, aux);
  board(s, header, current, [], true);
  practice(s, 405, warning);
  matchDots(m, 1, null, true);
}

// The authority returns the regulation mark and elapsed added time, never a recommendation.
export function liveDigits(face) {
  const parts = face.split(" + ");
  return parts.length === 2 ? { mark: parts[0], digits: "+" + parts[1] } : { mark: null, digits: face };
}

export function paintMatchRun(m, header, current, { phase, face, condition, select, swipeTo, warning }) {
  const s = screen(m);
  const { mark, digits } = liveDigits(face);
  const running = phase === t("period1") || phase === t("period2");
  const after = (ro() ? "DUPĂ " : "AFTER ") + mark;
  const heading = !mark ? phase : running ? after : phase + " · " + after;
  s.line(s.lane(m.round ? 93 : 78, 28), heading, 21.6, { font: semibold });
  const clock = s.line(s.lane(m.round ? 161 : 144, 102, m.round ? 380 : 354), digits, 94.6,
    { font: /^[0-9:+]+$/.test(digits) ? mono : semibold });
  const metrics = s.line(s.lane(m.round ? 229 : 214, 30, m.round ? 400 : 354), condition, 19, aux);
  board(s, header, current, select);
  practice(s, m.round ? 406 : 399, warning);
  matchDots(m, 1, swipeTo);
  return { clock, metrics, mark };
}

export function paintCautions(m, header, current, { select, swipeTo, recent }) {
  const s = screen(m, t("masterCautions"), 22, m.round ? 99 : 80);
  const y = m.round ? 121 : 98;
  const w = m.round ? 186 : 171;
  s.divider(s.width / 2, y, 3, blue, 219);
  const cards = current.cards.filter(({ discipline }) => discipline.sanction === YELLOW);
  for (const [i, id] of [header.homeTeamId, header.awayTeamId].entries()) {
    const cx = s.width / 2 + w * (i - 0.5);
    const x = cx - w / 2;
    teamLabel(s, header, i, cx, y + 23, 30);
    if (select[i]) matchTarget(s, { x, y, w, h: 49 }, select[i]);
    const roster = teamParticipants(header, id);
    const entries = cards.filter(({ teamId }) => teamId === id).map(card => {
      const person = roster.find(({ participantId }) => participantId === card.discipline.participantId);
      return { label: person?.shirtNumber == null ? "—" : String(person.shirtNumber),
        detail: card.time || t("timeUnverified"), size: 40, font: person?.shirtNumber == null ? medium : mono };
    });
    if (entries.length) matchRows(s, { x: x + 3, y: y + 55, w: w - 6, h: 155 }, entries, 73);
  }
  if (!current.cards.length) s.line(s.lane(228, 45), t("sanctionsNone"), 20, aux);
  if (recent) s.line(s.lane(371, 61, m.round ? 318 : 352), recent, 17, { ...aux, wrap: true });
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
    matchTarget(s, { x: (i % 2) * s.width / 2, y: top, w: s.width / 2, h: bottom - top }, action);
  });
}

export function paintRoster(m, title, rows) {
  const s = screen(m, title, 22);
  // The existing controller omits telemetry for rosters of nine rows or more.
  const telemetry = rows.find(row => row.onText);
  const context = rows.find(row => !row.action && !row.onText);
  const options = rows.filter(row => row.action);
  const back = options.pop();
  if (telemetry) telemetry.onText(s.line(s.lane(116, 28), telemetry.label, 18, aux));
  s.line(s.lane(telemetry ? 147 : 122, 30), context.label, 20, { font: medium });
  const w = m.round ? 348 : 350;
  const y = telemetry ? 166 : 144;
  matchRows(s, { x: (s.width - w) / 2, y, w, h: 364 - y },
    options.map(row => ({ ...row, size: 34, font: semibold })), telemetry ? 66 : 55);
  command(s, s.lane(397, 59, m.round ? 244 : w), back.label, 22, back.action, TEXT_SECONDARY);
}

export function paintReason(m, side, recipient, sanction, entries, save) {
  const s = screen(m);
  const r = m.round;
  const y = r ? 94 : 80;
  const name = side + " · " + recipient;
  const w = Math.min(256, Math.ceil(textWidth(name, 23, regular)) + 6);
  s.line({ x: (s.width - w) / 2 + 11, y: y - 15, w, h: 30 }, name, 23);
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
  command(s, { x: s.width / 2 - half, y: footer, w: half, h: 61 }, t("masterSkip"), 24, null);
  command(s, { x: s.width / 2, y: footer, w: half, h: 61 }, t("masterSave"), 24, save, ACCENT, regular);
}

export function paintControls(m, status, controls) {
  const s = screen(m, t("masterControls"), 22);
  if (status) s.line(s.lane(117, 36), status, 19, { color: TEXT_WARNING });
  const y = status ? 146 : 116;
  matchRows(s, s.lane((395 + y) / 2, 395 - y), controls.map(row => ({ ...row, size: 35, font: semibold })),
    84, { centered: true });
}

export function paintHalfTime(m, face, { start, events, clock, warning, summary }) {
  const s = screen(m, t("masterHalfTime"));
  const node = s.line(s.lane(m.round ? 180 : 160, 98), face, 80, { font: /^[0-9:]+$/.test(face) ? mono : medium });
  s.line(s.lane(238, 26), clock, 18, aux);
  s.line(s.lane(267, 30), summary, 21, aux);
  practice(s, 294, warning);
  command(s, s.lane(337, 62, m.round ? 330 : 354), t("startSecond"), 27, start, TEXT_PRIMARY, medium);
  command(s, s.lane(399, 62, m.round ? 270 : 354), t("masterMatchEvents"), 21.6, events, muted, medium);
  return node;
}

export function paintMatchDecision(m, header, current, finish, warning) {
  const s = screen(m, t("masterSecondEnded"));
  const summary = result(header, current);
  const y = m.round ? 133 : 116;
  const width = Math.min(304, Math.ceil(textWidth(summary, 24, regular)) + 4);
  s.line(s.lane(y, 35, width), summary, 24);
  if (header.presentation) {
    stripe(s, header, 0, (s.width - width) / 2 - 15, y);
    stripe(s, header, 1, (s.width + width) / 2 + 3, y);
  }
  command(s, s.lane(m.round ? 206 : 186, m.round ? 88 : 96, m.round ? 300 : 354), t("finish"), 30, finish);
  s.line(s.lane(m.round ? 293 : 282, 64), t("masterExtraTime"), 30, { color: disabled, font: semibold });
  s.line(s.lane(373, 77, m.round ? 285 : 350), t("masterPenalties"), 30, { color: disabled, font: semibold, wrap: ro() });
  practice(s, 425, warning);
}

export function paintFinalMatch(m, header, current, { events, sync, warning }) {
  const s = screen(m, t("masterFullTime"));
  const names = sides(header);
  const cy = m.round ? 140 : 132;
  names.forEach((name, i) => s.line({ x: s.width / 2 + (i ? 18 : -166), y: cy - 21, w: 148, h: 42 },
    name, 28, { font: medium }));
  s.line(s.lane(cy, 32, 34), "vs", 18, { color: muted });
  s.line(s.lane(m.round ? 211 : 202, 97), score(current).replace(/ /g, ""), 78, { font: mono });
  practice(s, 266, warning);
  command(s, s.lane(m.round ? 310 : 317, 72, m.round ? 280 : 354), t("masterMatchEvents"), m.round ? 25 : 30, events, TEXT_PRIMARY, medium);
  command(s, s.lane(m.round ? 382 : 389, 72, m.round ? 280 : 354), t("masterSync"), m.round ? 25 : 30, sync, TEXT_PRIMARY, medium, ro());
}

export function paintMatchSync(m, { message, detail, action, invoke, remove }) {
  const s = screen(m, t("masterSync"));
  const cy = m.round ? 223 : 213;
  const long = textWidth(message, 32, semibold) > 335;
  s.line(s.lane(long ? cy - 28 : cy, long ? 120 : 54), message, long ? 23 : 32, { font: semibold, wrap: true });
  s.line(s.lane(cy + 63, 58), detail, 21, { ...aux, wrap: true });
  command(s, s.lane(remove ? 334 : 399, 62, m.round ? 260 : 344), action, ro() && m.round ? 20 : 27, invoke, remove ? ACCENT : TEXT_PRIMARY, medium);
  if (remove) command(s, s.lane(398, 57, m.round ? 260 : 344), t("rehearsalRemove"), 20, remove, TEXT_SECONDARY);
}

export function paintMatchEvents(m, verified, category, select) {
  const top = m.round ? 85 : 74;
  const s = screen(m, t("masterMatchEvents"), 14.336, top);
  const rows = [];
  if (!verified?.ok) {
    rows.push({ label: t("masterNotRecorded"), color: TEXT_WARNING });
  } else {
    const { header, current } = verified;
    const events = current.events;
    if (!category) {
      s.line(s.lane(top + 22, 21), result(header, current), m.round ? 14.08 : 13.44, aux);
      for (const [kind, label] of categories) {
        rows.push({ label: t(label), detail: kind === "SUBSTITUTION" ? "—" : events.filter((event) => event.kind === kind).length,
          size: m.round ? 28.8 : 27.2, action: () => select(kind) });
      }
    } else {
      s.line(s.lane(top + 22, 21), t(categories.get(category)), 14.336, { color: muted });
      for (const [index, teamId] of [header.homeTeamId, header.awayTeamId].entries()) {
        rows.push({ label: t(index ? "away" : "home") + " · " + sides(header)[index], size: 18, color: muted, kit: { header, index } });
        const teamEvents = events.filter((event) => event.teamId === teamId && event.kind === category);
        if (!teamEvents.length) rows.push({ label: t(category === "SUBSTITUTION" ? "masterNotRecorded" : "breakNoEvents"), size: 19 });
        for (const event of teamEvents) {
          const time = event.time || t("timeUnverified");
          if (!event.discipline) {
            rows.push({ label: time + " · " + t("goal") });
            continue;
          }
          const { kind, sanction, participantId, code } = event.discipline;
          const person = teamParticipants(header, teamId).find((entry) => entry.participantId === participantId);
          const recipient = person ? [person.shirtNumber == null ? "" : "#" + person.shirtNumber, person.name].filter(Boolean).join(" ") :
            t(kind === PARTICIPANT ? "unlistedPlayer" : "unnamedOfficial");
          rows.push({ label: time + " · " + t(sanction === YELLOW ? "yellowCard" : "redCard"), size: 20,
            color: sanction === YELLOW ? yellow : red });
          rows.push({ label: recipient, detail: t(code) });
        }
      }
    }
  }
  const width = m.round ? 348 : 354;
  matchRows(s, { x: (s.width - width) / 2, y: top + 35, w: width, h: m.round ? 268 : 313 },
    rows, category ? 51 : m.round ? 85 : 82, { left: !category });
}
