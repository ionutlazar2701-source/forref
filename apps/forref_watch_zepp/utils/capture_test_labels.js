import { LAW12_REPORT_CATALOGUE } from "./law12_report_catalogue.js";

/// Presentation only. Codes, sanctions, subject kinds, and parent links come
/// from LAW12_REPORT_CATALOGUE. This module does not copy that vocabulary.
const GLASS = {
  P_UNSPORTING: ["Unsporting", "Nesportiv"],
  P_DISSENT: ["Dissent", "Contestație"],
  P_DELAY_RESTART: ["Delaying restart", "Întârzie reluarea"],
  P_PERSISTENT: ["Persistent offences", "Abateri repetate"],
  P_DISTANCE: ["Required distance", "Distanță nerespectată"],
  P_ENTER: ["Entered the field", "Intrare pe teren"],
  P_LEAVE: ["Left the field", "A părăsit terenul"],
  P_ENTER_RRA: ["Review area", "Zona de review"],
  P_REVIEW_SIGNAL: ["Review signal", "Semnal review"],
  P_SERIOUS_FOUL: ["Serious foul", "Fault grav"],
  P_VIOLENT_CONDUCT: ["Violent conduct", "Violență"],
  P_DOGSO_HAND_DELIBERATE: ["DOGSO deliberate hand", "DOGSO mână deliberată"],
  P_DOGSO_OFFENCE: ["DOGSO by an offence", "DOGSO prin fault"],
  P_DOGSO_HAND_OUTSIDE: ["DOGSO hand outside", "DOGSO mână, afară"],
  P_BITING_SPITTING: ["Biting or spitting", "Mușcătură sau scuipat"],
  P_OFFENSIVE: ["Offensive language", "Limbaj ofensator"],
  P_ENTER_VOR: ["Video room", "Camera video"],
  P_UB_RECKLESS: ["Reckless challenge", "Intrare nesăbuită"],
  P_UB_SPA: ["Stops an attack", "Oprește atacul"],
  P_UB_SIMULATION: ["Simulation", "Simulare"],
  P_UB_DOGSO_CHALLENGE: ["DOGSO, played ball", "DOGSO, a jucat"],
  P_UB_DOGSO_HAND: ["DOGSO hand, penalty", "DOGSO mână, penalty"],
  P_UB_HAND_SPA: ["Hand stops attack", "Mâna oprește atacul"],
  P_UB_HAND_SCORE: ["Hand towards goal", "Mână spre poartă"],
  O_TECHNICAL_AREA: ["Left the area", "A părăsit zona"],
  O_DELAY_OWN: ["Delayed own restart", "Reia târziu"],
  O_OPPOSING_AREA: ["Other technical area", "Cealaltă zonă"],
  O_DISSENT: ["Dissent", "Contestație"],
  O_ENTER_RRA: ["Review area", "Zona de review"],
  O_CARD_GESTURE: ["Card gesture", "Gest pentru cartonaș"],
  O_REVIEW_SIGNAL: ["Review signal", "Semnal review"],
  O_PROVOCATIVE: ["Provocative act", "Gest provocator"],
  O_PERSISTENT: ["Persistent behaviour", "Comportament repetat"],
  O_RESPECT: ["Lack of respect", "Lipsă de respect"],
  O_DELAY_OPPONENT: ["Delayed opponents", "Întârzie adversarul"],
  O_LEAVE_TA: ["Left to confront", "Ieșire pentru confrontare"],
  O_OPPOSING_AGGRESSIVE: ["Aggressive entry", "Intrare agresivă"],
  O_THROW_OBJECT: ["Threw an object", "A aruncat un obiect"],
  O_ENTER_FIELD: ["Entered the field", "A intrat pe teren"],
  O_ENTER_VOR: ["Video room", "Camera video"],
  O_PHYSICAL: ["Physical conduct", "Comportament fizic"],
  O_OFFENSIVE: ["Offensive language", "Limbaj ofensator"],
  O_EQUIPMENT: ["Unauthorised equipment", "Echipament neautorizat"],
  O_VIOLENT_CONDUCT: ["Violent conduct", "Violență"],
};

const YELLOW_PLAYER = ["P_UNSPORTING", "P_DISSENT", "P_DELAY_RESTART", "P_PERSISTENT", "P_DISTANCE", "P_ENTER", "P_LEAVE", "P_ENTER_RRA", "P_REVIEW_SIGNAL"];
const YELLOW_PLAYER_DETAIL = ["P_UB_RECKLESS", "P_UB_SPA", "P_UB_SIMULATION", "P_UB_DOGSO_CHALLENGE", "P_UB_DOGSO_HAND", "P_UB_HAND_SPA", "P_UB_HAND_SCORE"];
const RED_PLAYER = ["P_SERIOUS_FOUL", "P_VIOLENT_CONDUCT", "P_DOGSO_HAND_DELIBERATE", "P_DOGSO_OFFENCE", "P_DOGSO_HAND_OUTSIDE", "P_BITING_SPITTING", "P_OFFENSIVE", "P_ENTER_VOR"];
const YELLOW_OFFICIAL = ["O_TECHNICAL_AREA", "O_DELAY_OWN", "O_OPPOSING_AREA", "O_DISSENT", "O_ENTER_RRA", "O_CARD_GESTURE", "O_REVIEW_SIGNAL", "O_PROVOCATIVE", "O_PERSISTENT", "O_RESPECT"];
const RED_OFFICIAL = ["O_DELAY_OPPONENT", "O_LEAVE_TA", "O_OPPOSING_AGGRESSIVE", "O_THROW_OBJECT", "O_ENTER_FIELD", "O_ENTER_VOR", "O_PHYSICAL", "O_OFFENSIVE", "O_EQUIPMENT", "O_VIOLENT_CONDUCT"];

export function glassLabel(code, lang) {
  const row = GLASS[code];
  if (!row) return "";
  return lang === "ro" ? row[1] : row[0];
}

export function catalogueCoversLabels() {
  return LAW12_REPORT_CATALOGUE.entries.every((entry) => {
    const row = GLASS[entry.code];
    return row && row[0] && row[1];
  });
}

function catalogueCodes(sanction, kind, parent) {
  return LAW12_REPORT_CATALOGUE.entries
    .filter((entry) => entry.sanction === sanction && entry.subjectKinds.indexOf(kind) >= 0 && entry.parentCode === parent)
    .map((entry) => entry.code);
}

export function presentationOrder(sanction, kind) {
  if (sanction === "YELLOW_CARD" && kind === "PARTICIPANT") return { codes: YELLOW_PLAYER.slice(), detail: YELLOW_PLAYER_DETAIL.slice() };
  if (sanction === "SEND_OFF" && kind === "PARTICIPANT") return { codes: RED_PLAYER.slice(), detail: [] };
  if (sanction === "YELLOW_CARD" && kind === "TEAM_OFFICIAL") return { codes: YELLOW_OFFICIAL.slice(), detail: [] };
  if (sanction === "SEND_OFF" && kind === "TEAM_OFFICIAL") return { codes: RED_OFFICIAL.slice(), detail: [] };
  return { codes: [], detail: [] };
}

export function presentationMatchesCatalogue() {
  const groups = [
    ["YELLOW_CARD", "PARTICIPANT", null, YELLOW_PLAYER],
    ["YELLOW_CARD", "PARTICIPANT", "P_UNSPORTING", YELLOW_PLAYER_DETAIL],
    ["SEND_OFF", "PARTICIPANT", null, RED_PLAYER],
    ["YELLOW_CARD", "TEAM_OFFICIAL", null, YELLOW_OFFICIAL],
    ["SEND_OFF", "TEAM_OFFICIAL", null, RED_OFFICIAL],
  ];
  const seen = [];
  for (let i = 0; i < groups.length; i += 1) {
    const expected = catalogueCodes(groups[i][0], groups[i][1], groups[i][2]);
    const order = groups[i][3];
    if (order.length !== expected.length) return false;
    for (let n = 0; n < order.length; n += 1) {
      if (expected.indexOf(order[n]) < 0 || seen.indexOf(order[n]) >= 0) return false;
      seen.push(order[n]);
    }
  }
  return seen.length === LAW12_REPORT_CATALOGUE.entries.length;
}
