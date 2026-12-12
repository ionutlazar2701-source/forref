import { widget } from "@zos/ui";
import { paintBrandDivider } from "./brand_divider.js";
import { masterAction, masterRows, masterSplit, masterText, masterTitle, masterTouch, MASTER_MONO,
  MASTER_SECONDARY, MASTER_RED_CARD, MASTER_YELLOW_CARD } from "./master_watch.js";
import { drawScreenWidget, paintBase } from "./chrome.js";
import { place } from "./geometry.js";
import { PARTICIPANT, teamParticipants, YELLOW } from "./rehearsal_discipline.js";
import { t } from "./text.js";
import { TEXT_WARNING } from "./theme.js";

const teamNames = (header) => [header.homeName, header.awayName];
const score = (current) => current.home + " – " + current.away;
const teams = (header) => teamNames(header).join(" – ");
const categories = new Map([["GOAL", "breakGoals"], ["CARD", "masterDiscipline"], ["SUBSTITUTION", "masterSubstitutions"]]);
const practice = (m, y, warning) => masterText(m, y, 30, t(warning || "rehearsalOnly"), 16, { color: TEXT_WARNING });

export function paintPreMatch(m, header, actions, note) {
  paintBase(m);
  const height = m.round ? 76 : 67;
  masterAction(m, m.round ? 83 : 70, height, t("masterIncident"), m.round ? 26.4 : 24, actions.incident,
    { color: MASTER_SECONDARY, name: "pregame-incident" });
  masterText(m, m.round ? 163 : 141, 54, teams(header), 32);
  masterAction(m, m.round ? 224 : 207, 80, t("kickOff"), m.round ? 50 : 48, actions.kickoff, { name: "pregame-kickoff" });
  masterAction(m, m.round ? 317 : 307, height, t("warmup"), m.round ? 26.4 : 24, actions.warmup,
    { color: MASTER_SECONDARY, name: "pregame-warmup" });
  if (note) practice(m, 402, note);
}

export function paintCoinToss(m, header, choose) {
  masterTitle(m, t("masterToss"), 28);
  masterText(m, 125, 58, t("masterFirstKickoff"), m.round ? 26.4 : 25.2,
    { color: MASTER_SECONDARY });
  paintBrandDivider(m, 193);
  const boxes = masterSplit(m, 205, 137, 1);
  teamNames(header).forEach((name, i) => {
    masterText(m, 208, 32, t(i === 0 ? "home" : "away"), 17, { box: boxes[i], color: MASTER_SECONDARY });
    masterText(m, 239, 97, name, 32, { box: boxes[i] });
    masterTouch(boxes[i].x, 205, boxes[i].w, 137, choose[i]);
  });
}

function board(m, header, current, y, select = []) {
  const box = masterSplit(m, y, 128, 3, { colored: true });
  teamNames(header).forEach((value, index) => {
    const target = box[index];
    masterText(m, y, 27, t(index === 0 ? "home" : "away"), 18, { box: target, color: MASTER_SECONDARY });
    masterText(m, y + 26, 38, value, 34, { box: target });
    masterText(m, y + 65, 61, String(index === 0 ? current.home : current.away), 56, { box: target, font: MASTER_MONO });
    masterTouch(target.x, y, target.w, 128, select[index]);
  });
}

export function paintStartMatch(m, header, current, start, warning) {
  paintBase(m);
  masterAction(m, 89, 84, t("startGame"), 44, start, { name: "master-start-game" });
  const kick = current.kickoffTeamId === header.homeTeamId ? header.homeName : header.awayName;
  masterText(m, 177, 42, t("masterKickoffTeam") + " · " + kick, 22.8, { color: MASTER_SECONDARY });
  paintBrandDivider(m, 227);
  board(m, header, current, 240);
  practice(m, 372, warning);
  matchDots(m, 1);
}

export function paintMatchRun(m, header, current, { phase, face, condition, select, swipeTo, warning }) {
  masterTitle(m, phase, 21.6);
  const clock = masterText(m, 101, 105, face, 94.6, { font: MASTER_MONO });
  const metrics = masterText(m, 210, 32, condition, 21, { color: MASTER_SECONDARY });
  paintBrandDivider(m, 246);
  board(m, header, current, 252, select);
  practice(m, 380, warning);
  matchDots(m, 1, swipeTo);
  return { clock, metrics };
}

export function paintCautions(m, header, current, { select, swipeTo, recent }) {
  masterTitle(m, t("masterCautions"), 22);
  paintBrandDivider(m, 105);
  const boxes = masterSplit(m, 114, 198, 3, { colored: true });
  const cards = current.cards.filter(({ discipline }) => discipline.sanction === YELLOW);
  for (const [i, id] of [header.homeTeamId, header.awayTeamId].entries()) {
    masterAction(m, 116, 48, teamNames(header)[i], 27, select[i], { box: boxes[i] });
    const roster = teamParticipants(header, id);
    const cautions = cards.filter(({ teamId }) => teamId === id).map((card) => {
      const person = roster.find(({ participantId }) => participantId === card.discipline.participantId);
      return {
        label: person?.shirtNumber == null ? "—" : String(person.shirtNumber),
        detail: card.time || t("timeUnverified"), size: 25,
      };
    });
    if (cautions.length) masterRows(m, 170, cautions, { box: boxes[i], bottom: 312, rowHeight: 55 });
  }
  if (!current.cards.length) masterText(m, 206, 45, t("sanctionsNone"), 20, { color: MASTER_SECONDARY });
  if (recent) masterText(m, 328, 62, recent, 17, { color: MASTER_SECONDARY });
  matchDots(m, 2, swipeTo);
}

export function matchDots(m, active, select) {
  const y = m.round ? 421 : 409;
  for (let index = 0; index < 3; index++) {
    const size = index === active ? 10 : 8;
    const x = m.width / 2 - 60 + index * 40;
    drawScreenWidget(widget.IMG, {
      x: x + (40 - size) / 2, y: y + (30 - size) / 2, w: size, h: size,
      src: index === active ? "ui/training-dot-current.png" : "ui/training-dot-previous.png",
    });
    if (select) masterTouch(x, y, 40, 30, () => select(index));
  }
}

export function paintMatchSelector(m, entries) {
  paintBase(m);
  [m.round ? 104 : 92, m.round ? 247 : 235].forEach((top, row) => {
    const { x, w } = place(m, top, 136, m.round ? 290 : 342);
    for (let col = 0; col < 2; col++) {
      const { name, action } = entries[row * 2 + col];
      const left = x + w * col / 2;
      const size = 101.2;
      drawScreenWidget(widget.IMG, {
        x: left + (w / 2 - size) / 2, y: top + (136 - size) / 2, w: size, h: size,
        src: "ui/master-event-" + name + ".png", alpha: action ? 255 : 96, auto_scale: true,
      });
      masterTouch(left, top, w / 2, 136, action);
    }
  });
}

export function paintHalfTime(m, face, { start, events, clock, warning }) {
  masterTitle(m, t("masterHalfTime"), 22.4);
  const node = masterText(m, 114, 91, face, 80, { font: MASTER_MONO });
  masterText(m, 210, 31, clock, 18, { color: MASTER_SECONDARY });
  masterAction(m, 251, 64, t("startSecond"), 27, start, { name: "master-start-second" });
  masterAction(m, 323, 63, t("masterMatchEvents"), 21.6, events, { color: MASTER_SECONDARY, name: "master-match-events" });
  practice(m, 397, warning);
  return node;
}

export function paintMatchDecision(m, header, current, finish, warning) {
  masterTitle(m, t("masterSecondEnded"), 22.4);
  masterText(m, 115, 55, header.homeName + " " + score(current) + " " + header.awayName, 24);
  masterAction(m, 183, 70, t("finish"), 30, finish, { name: "master-finish" });
  masterText(m, 259, 55, t("masterExtraTime"), 30, { color: MASTER_SECONDARY });
  masterText(m, 322, 55, t("masterPenalties"), 30, { color: MASTER_SECONDARY });
  practice(m, 398, warning);
}

export function paintFinalMatch(m, header, current, { events, sync, warning }) {
  masterTitle(m, t("masterFullTime"), 22.4);
  masterText(m, 106, 44, teams(header), 28);
  masterText(m, 148, 88, score(current), 78, { font: MASTER_MONO });
  masterAction(m, 255, 66, t("masterMatchEvents"), 30, events, { name: "master-match-events" });
  masterAction(m, 323, 66, t("masterSync"), 30, sync, { name: "master-match-sync" });
  practice(m, 397, warning);
}

export function paintMatchSync(m, { message, detail, action, invoke, remove }) {
  masterTitle(m, t("masterSync"), 22.4);
  masterText(m, 146, 72, message, 32);
  masterText(m, 233, 58, detail, m.round ? 22 : 21, { color: MASTER_SECONDARY });
  masterAction(m, remove ? 302 : 326, 62, action, 27, invoke);
  if (remove) masterAction(m, 367, 50, t("rehearsalRemove"), 20, remove, { color: MASTER_SECONDARY });
}

export function paintMatchEvents(m, verified, category, select) {
  const top = m.round ? 62 : m.originY;
  masterTitle(m, t("masterMatchEvents"), 14.336, top);
  const rows = [];
  if (!verified?.ok) {
    rows.push({ label: t("masterNotRecorded"), color: TEXT_WARNING });
  } else {
    const { header, current } = verified;
    const events = current.events;
    if (!category) {
      masterText(m, top + 35, 29, header.homeName + " " + score(current) + " " + header.awayName, m.round ? 14.08 : 13.44);
      for (const [kind, label] of categories) {
        rows.push({ label: t(label), count: kind === "SUBSTITUTION" ? "—" : events.filter((event) => event.kind === kind).length,
          size: m.round ? 28.8 : 27.2, action: () => select(kind) });
      }
    } else {
      masterText(m, top + 35, 29, t(categories.get(category)), 14.336, { color: MASTER_SECONDARY });
      for (const [teamId, name] of [[header.homeTeamId, header.homeName], [header.awayTeamId, header.awayName]]) {
        rows.push({ label: name, size: 18, color: MASTER_SECONDARY });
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
            color: sanction === YELLOW ? MASTER_YELLOW_CARD : MASTER_RED_CARD });
          rows.push({ label: recipient, detail: t(code) });
        }
      }
    }
  }
  masterRows(m, top + 70, rows, { width: m.round ? 280 : undefined, rowHeight: category ? 43 : 68 });
}
