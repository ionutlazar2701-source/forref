import * as ui from "@zos/ui";
import { blue, command, matchDots, matchRows, matchTarget, mono, muted, result, screen, sides, stripe, symbols, teamLabel, teamLine } from "./master_watch.js";
import { minute, paintMatchSelector, paintReason } from "./rehearsal_master_surface.js";
import { disciplineReasons, PARTICIPANT, RED, REHEARSAL_LAW12_VERSION, TEAM_OFFICIAL, teamParticipants, YELLOW } from "./rehearsal_discipline.js";
import { t } from "./match_text.js";
import { TEXT_PRIMARY, TEXT_SECONDARY } from "./theme.js";
import { medium, regular, semibold, textWidth } from "./watch_surface.js";

const green = 0x60dc8a;
const red = 0xff504f;
const pad = n => String(n).padStart(2, "0");
const categories = new Map([["GOAL", "breakGoals"], ["CARD", "masterDiscipline"], ["SUBSTITUTION", "masterSubstitutions"]]);
const nameOf = (header, team) => sides(header)[team === header.homeTeamId ? 0 : 1];

export function eventNumber(header, event) {
  return event.shirtNumber ?? teamParticipants(header, event.teamId)
    .find(p => p.participantId === event.discipline?.participantId)?.shirtNumber;
}

function icon(s, name, x, y, d) {
  s.draw(ui.widget.IMG, { x: x - d / 2, y: y - d / 2, w: d, h: d,
    src: "ui/master-event-" + name + ".png", auto_scale: true });
}

function keypad(m, team, event, cautions, active, accept, officials) {
  const s = screen(m);
  const r = m.round;
  const { digits, kind, outgoing } = event;
  const cy = r ? 105 : 81;
  const field = kind === "sub" ? t(outgoing ? "subIn" : "subOut") : "";
  const teamWidth = Math.min(field ? 100 : 138, Math.max(96, team.length * 22 + 10));
  const fieldWidth = field ? Math.max(textWidth(field, 26, regular), field.length * 20) + 10 : 0;
  const left = (s.width - 34 - teamWidth - fieldWidth - 52) / 2;
  icon(s, kind, left + 14, cy, 34);
  teamLine(s, { x: left + 34, y: cy - 19, w: teamWidth, h: 38 }, team, 27, regular);
  if (field) s.line({ x: left + 34 + teamWidth, y: cy - 19, w: fieldWidth, h: 38 },
    field, 26, { color: outgoing ? green : red });
  const value = s.line({ x: left + 34 + teamWidth + fieldWidth, y: cy - 22, w: 52, h: 44 },
    digits || "—", 36, { font: "fonts/training-mono.ttf" });
  // Only update the number on keypress. Do not rebuild twelve native targets.
  const prior = officials && cautions.length ? s.line(s.lane(r ? 135 : 117, 24), t("priorCaution"), 17, { color: 0xffd600 }) : null;
  const updateCaution = () => {
    if (prior) prior.setProperty(ui.prop.VISIBLE, cautions.includes(Number(event.digits)));
  };
  updateCaution();
  const key = label => {
    if (!active()) return;
    const entered = event.digits;
    if (label === "✓") {
      const n = Number(entered);
      if (n > 0 && n !== outgoing) accept(n);
      return;
    }
    const next = label === "⌫" ? entered.slice(0, -1) : (entered + label).slice(0, 2);
    if (next === entered) return;
    event.digits = next;
    updateCaution();
    value.setProperty(ui.prop.TEXT, next || "—");
  };
  const top = (r ? 131 : 107) + (prior ? 22 : 0);
  const h = (r || officials ? 73 : 82.8) - (prior ? 5.5 : 0);
  const labels = "123456789⌫0✓";
  for (let row = 0; row < 4; row++) {
    const w = r ? [109, 143, 137, 90][row] : 116.7;
    const y = top + row * h;
    if (row) {
      const width = r ? [0, 427, 408, 268][row] : 350;
      s.divider((s.width - width) / 2, y, width, blue);
    }
    for (let i = 0; i < 3; i++) {
      const label = labels[row * 3 + i];
      const x = s.width / 2 + (i - 1.5) * w;
      if (i) s.divider(x, y, 1, blue, h);
      command(s, { x: x + 1, y: y + 1, w: w - 2, h: h - 2 }, label, label === "⌫" ? 33 : 48,
        () => key(label), TEXT_PRIMARY, /[0-9]/.test(label) ? mono : symbols);
    }
  }
  if (officials) matchDots(m, 0, index => { if (index === 1) officials(); }, false, 2);
}

function substitutions(m, header, current, event, next, done, save) {
  const { team, mode, outgoing, incoming } = event;
  const title = t("subTitle");
  if (mode === "review") return eventList(m, header, current.events, "SUBSTITUTION", title);
  if (mode === "confirm") {
    const s = screen(m, nameOf(header, team), 27);
    for (const [i, number] of [outgoing, incoming].entries()) {
      const y = 194 + i * 74;
      s.line({ x: s.width / 2 - 88, y: y - 36, w: 62, h: 72 }, i ? "→" : "←", 57, { font: symbols, color: i ? green : red });
      s.line({ x: s.width / 2 - 23, y: y - 36, w: 109, h: 72 }, pad(number), 60, { font: semibold });
    }
    return command(s, s.lane(396, 65, m.round ? 260 : 354), t("subConfirm"), 28,
      () => save("SUBSTITUTION", team, undefined, { shirtNumber: outgoing, incomingNumber: incoming }));
  }
  const s = screen(m, title, 21);
  const subs = current.events.filter(e => e.kind === "SUBSTITUTION");
  s.line(s.lane(m.round ? 122 : 103, 27), t("subSame"), 18, { color: TEXT_SECONDARY });
  const y = m.round ? 145 : 119;
  s.divider(s.width / 2, y, 5, blue, 330 - y);
  [header.homeTeamId, header.awayTeamId].forEach((id, i) => {
    const cx = s.width / 2 + (i - 0.5) * 177;
    const labels = [teamLabel(s, header, i, cx, 194, 30)];
    labels.push(s.line({ x: cx - 60, y: 215, w: 120, h: 51 }, String(subs.filter(e => e.teamId === id).length), 48, { font: mono }));
    labels.push(s.line({ x: cx - 40, y: 265, w: 80, h: 32 }, "+", 22));
    matchTarget(s, { x: cx - 88, y, w: 176, h: 330 - y }, () => next({ team: id, kind: "sub", digits: "", selectorTeam: event.selectorTeam }), labels);
  });
  command(s, s.lane(355, 48), t("subView") + " (" + subs.length + ")", 22, () => next({ ...event, mode: "review" }));
  command(s, s.lane(405, 50, 262), t("masterDone"), 24, done);
}

export function paintEvent(m, header, current, event, actions, active, next, save) {
  const { team, kind, mode, subject, reason, digits, outgoing } = event;
  const side = nameOf(header, team);
  if (!kind) {
    return paintMatchSelector(m, ["sub", "red", "yellow", "goal"].map(name => {
      const action = name === "goal" ? "GOAL" : name === "sub" ? "SUBSTITUTION" : "DISCIPLINE";
      return { name, action: actions.includes(action) ?
        () => next({ team, kind: name, mode: name === "sub" ? "summary" : null, digits: "", selectorTeam: team }) : null };
    }));
  }
  if (kind === "sub" && mode) return substitutions(m, header, current, event, next, () => next(null), save);
  const card = kind === "red" || kind === "yellow";
  const sanction = kind === "red" ? RED : YELLOW;
  if (mode === "officials") {
    const s = screen(m, side + "  " + t("matchOfficials"));
    // The verified envelope has no named team officials. Do not turn a player
    // into an official or insert the example roster from the design.
    command(s, s.lane(224, 96), t("unnamedOfficial"), 25, () =>
      next({ ...event, subject: { kind: TEAM_OFFICIAL, participantId: null }, mode: "reason" }), TEXT_PRIMARY, medium, true);
    return matchDots(m, 1, i => { if (!i) next({ ...event, mode: null }); }, false, 2);
  }
  if (subject) {
    const codes = disciplineReasons(sanction, subject.kind);
    const recipient = subject.kind === TEAM_OFFICIAL ? t("matchOfficials") : pad(digits);
    const record = code => save("DISCIPLINE", team, { ...subject, sanction, code, catalogueVersion: REHEARSAL_LAW12_VERSION },
      subject.kind === TEAM_OFFICIAL ? {} : { shirtNumber: Number(digits) });
    return paintReason(m, side, recipient, sanction, codes.map(code => ({
      label: t(code), selected: code === reason, size: 34, action: () => next({ ...event, reason: code }),
    })), codes.includes(reason) ? () => record(reason) : null, () => record("UNSPECIFIED"));
  }
  const cautions = card ? current.cards.filter(c => c.teamId === team && c.discipline.sanction === YELLOW)
    .map(c => eventNumber(header, c)) : [];
  keypad(m, side, event, cautions, active, number => {
    if (kind === "goal") return save("GOAL", team, undefined, { shirtNumber: number });
    if (kind === "sub") return next(outgoing ? { ...event, mode: "confirm", incoming: number } :
      { ...event, outgoing: number, digits: "" });
    const matches = teamParticipants(header, team).filter(p => p.shirtNumber === number);
    next({ ...event, subject: { kind: PARTICIPANT, participantId: matches.length === 1 ? matches[0].participantId : null } });
  }, card ? () => next({ ...event, mode: "officials" }) : null);
}

export function previousEvent(event) {
  const { team, kind, mode, subject, outgoing } = event;
  if (!kind) return null;
  // A fresh substitutions summary has a selector behind it. The summary
  // shown after recording a substitution must never reopen its confirmation.
  if (mode === "summary") return event.selectorTeam ? { team: event.selectorTeam } : null;
  if (subject) return { ...event, subject: null, reason: null, mode: subject.kind === TEAM_OFFICIAL ? "officials" : null };
  if (mode === "officials" || mode === "confirm") return { ...event, mode: null };
  if (kind !== "sub") return { team };
  if (outgoing) return { team, kind, digits: String(outgoing), selectorTeam: event.selectorTeam };
  return { team, kind, mode: "summary", selectorTeam: event.selectorTeam };
}

function eventList(m, header, events, category, title) {
  const s = screen(m, title || t("masterMatchEvents"), title ? 21 : 14.336, m.round ? 87 : 75);
  if (!title) s.line(s.lane(m.round ? 109 : 96, 22), t(categories.get(category)), 14.336, { color: muted, font: semibold });
  const w = m.round ? 330 : 354;
  const rows = [];
  for (const [i, id] of [header.homeTeamId, header.awayTeamId].entries()) {
    const group = events.filter(e => e.teamId === id && e.kind === category);
    rows.push({ team: sides(header)[i], i, h: 40 });
    if (group.length) for (const event of group) rows.push({ event, h: 58 });
    else rows.push({ h: 58 });
  }
  const y0 = m.round ? 124 : 110;
  const body = s.viewport({ x: (s.width - w) / 2, y: y0, w, h: m.round ? 262 : 302 }, rows.reduce((v, row) => v + row.h, 0));
  let y = 0;
  for (const { team, i, event, h } of rows) {
    const line = (cx, width, text, size, color = TEXT_PRIMARY, font = regular) =>
      body.line({ x: w / 2 + cx - width / 2, y, w: width, h }, text, size, { color, font });
    if (team) {
      const { span } = teamLine(body, { x: w / 2 - 98, y, w: 196, h }, team, 17, medium, muted);
      if (header.presentation) stripe(body, header, i, (w - span) / 2 - 17, y + h / 2);
    } else if (!event) line(0, w, t("breakNoEvents"), 19, muted);
    else {
      const sub = event.kind === "SUBSTITUTION";
      line(sub ? -88 : -47, 106, minute(event.time), 17, muted);
      if (sub) {
        line(-18, 30, "→", 24, green, symbols);
        line(12, 42, pad(event.incomingNumber), 27);
        line(43, 30, "←", 24, red, symbols);
        line(75, 42, pad(event.shirtNumber), 27);
      } else {
        const number = eventNumber(header, event);
        icon(body, event.kind === "GOAL" ? "goal" : event.discipline.sanction === YELLOW ? "yellow" : "red", w / 2 + 16, y + h / 2, 32);
        line(52, 46, number == null ? "—" : pad(number), 27);
      }
    }
    y += h;
  }
}

export function paintMatchEvents(m, verified, category, select) {
  const { header, current } = verified;
  if (category) return eventList(m, header, current.events, category);
  const top = m.round ? 87 : 75;
  const s = screen(m, t("masterMatchEvents"), 14.336, top);
  s.line(s.lane(top + 22, 21), result(header, current), m.round ? 14.08 : 13.44, { color: TEXT_SECONDARY });
  const rows = [];
  for (const [kind, label] of categories) {
    rows.push({ label: t(label), detail: current.events.filter(e => e.kind === kind).length,
      size: m.round ? 28.8 : 27.2, action: () => select(kind) });
  }
  matchRows(s, s.lane(top + 166, 262, m.round ? 348 : 354), rows, m.round ? 85 : 82, { left: true });
}
