// Controlled vocabulary from the pinned MCE-001B PR #102, §6.
function reasonEntries(sanction, kind, parentCode, codes) {
  const subjectKinds = Object.freeze([kind]);
  return codes.map((code) => Object.freeze({ code, sanction, subjectKinds, parentCode }));
}

export const LAW12_REPORT_CATALOGUE = Object.freeze({
  version: "forref.law12-report.v1",
  entries: Object.freeze([
    ...reasonEntries("YELLOW_CARD", "PARTICIPANT", null, [
      "P_UNSPORTING",
      "P_DISSENT",
      "P_DELAY_RESTART",
      "P_PERSISTENT",
      "P_DISTANCE",
      "P_ENTER",
      "P_LEAVE",
      "P_ENTER_RRA",
      "P_REVIEW_SIGNAL",
    ]),
    ...reasonEntries("SEND_OFF", "PARTICIPANT", null, [
      "P_SERIOUS_FOUL",
      "P_VIOLENT_CONDUCT",
      "P_DOGSO_HAND_DELIBERATE",
      "P_DOGSO_OFFENCE",
      "P_DOGSO_HAND_OUTSIDE",
      "P_BITING_SPITTING",
      "P_OFFENSIVE",
      "P_ENTER_VOR",
    ]),
    ...reasonEntries("YELLOW_CARD", "PARTICIPANT", "P_UNSPORTING", [
      "P_UB_RECKLESS",
      "P_UB_SPA",
      "P_UB_SIMULATION",
      "P_UB_DOGSO_CHALLENGE",
      "P_UB_DOGSO_HAND",
      "P_UB_HAND_SPA",
      "P_UB_HAND_SCORE",
    ]),
    ...reasonEntries("YELLOW_CARD", "TEAM_OFFICIAL", null, [
      "O_TECHNICAL_AREA",
      "O_DELAY_OWN",
      "O_OPPOSING_AREA",
      "O_DISSENT",
      "O_ENTER_RRA",
      "O_CARD_GESTURE",
      "O_REVIEW_SIGNAL",
      "O_PROVOCATIVE",
      "O_PERSISTENT",
      "O_RESPECT",
    ]),
    ...reasonEntries("SEND_OFF", "TEAM_OFFICIAL", null, [
      "O_DELAY_OPPONENT",
      "O_LEAVE_TA",
      "O_OPPOSING_AGGRESSIVE",
      "O_THROW_OBJECT",
      "O_ENTER_FIELD",
      "O_ENTER_VOR",
      "O_PHYSICAL",
      "O_OFFENSIVE",
      "O_EQUIPMENT",
      "O_VIOLENT_CONDUCT",
    ]),
  ]),
});
