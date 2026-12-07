import { REHEARSAL_LAW12_VERSION, validateDiscipline, YELLOW, RED, PARTICIPANT } from "./rehearsal_discipline.js";

// Turns a referee's spoken card into one confirmable discipline draft.
// It does not record the card. A transcript from elsewhere is required;
// this module does not read audio.

const SANCTIONS = [
  ["yellow card", YELLOW],
  ["carton galben", YELLOW],
  ["cartonas galben", YELLOW],
  ["galben", YELLOW],
  ["yellow", YELLOW],
  ["red card", RED],
  ["carton rosu", RED],
  ["cartonas rosu", RED],
  ["rosu", RED],
  ["red", RED],
];

const REASONS = [
  ["unsporting behaviour", "P_UNSPORTING"],
  ["unsporting behavior", "P_UNSPORTING"],
  ["comportament nesportiv", "P_UNSPORTING"],
  ["delaying the restart", "P_DELAY_RESTART"],
  ["intarzierea reluarii", "P_DELAY_RESTART"],
  ["serious foul play", "P_SERIOUS_FOUL"],
  ["serious foul", "P_SERIOUS_FOUL"],
  ["fault grosolan", "P_SERIOUS_FOUL"],
  ["violent conduct", "P_VIOLENT_CONDUCT"],
  ["comportament violent", "P_VIOLENT_CONDUCT"],
  ["dissent", "P_DISSENT"],
  ["protest", "P_DISSENT"],
];

function fold(value) {
  return String(value || "")
    .toLowerCase()
    .replace(/[șş]/g, "s")
    .replace(/[țţ]/g, "t")
    .replace(/[ăâ]/g, "a")
    .replace(/î/g, "i")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .replace(/[^a-z0-9#]+/g, " ")
    .replace(/\s+/g, " ")
    .trim();
}

function take(words, phrase) {
  const needle = phrase.split(" ");
  for (let index = 0; index <= words.length - needle.length; index++) {
    if (needle.every((part, offset) => words[index + offset] === part)) {
      words.splice(index, needle.length);
      return true;
    }
  }
  return false;
}

function takeBest(words, phrases) {
  const sorted = phrases.slice().sort((left, right) => right.split(" ").length - left.split(" ").length || right.length - left.length);
  const hits = sorted.filter((phrase) => take(words.slice(), phrase));
  if (!hits.length) return null;
  const length = hits[0].split(" ").length;
  if (hits.filter((phrase) => phrase.split(" ").length === length).length !== 1) return null;
  take(words, hits[0]);
  if (hits.slice(1).some((phrase) => take(words.slice(), phrase))) return null;
  return hits[0];
}

export function interpretVoiceEvent(transcript, header) {
  if (!header) return { ok: false, reason: "scope" };
  const words = fold(transcript).split(" ").filter(Boolean);
  const sanctionPhrase = takeBest(words, SANCTIONS.map((entry) => entry[0]));
  const sanction = SANCTIONS.find((entry) => entry[0] === sanctionPhrase)?.[1] || null;
  const homeName = fold(header.homeName);
  const awayName = fold(header.awayName);
  const listed = [
    ["home", header.homeTeamId],
    ["gazda", header.homeTeamId],
    ["away", header.awayTeamId],
    ["oaspeti", header.awayTeamId],
  ];
  if (homeName && homeName !== awayName) listed.push([homeName, header.homeTeamId], [awayName, header.awayTeamId]);
  const teamOf = new Map();
  for (const [phrase, id] of listed) if (phrase && !teamOf.has(phrase)) teamOf.set(phrase, id);
  const teamPhrase = takeBest(words, [...teamOf.keys()]);
  const teamId = teamPhrase ? teamOf.get(teamPhrase) : null;
  const reasonPhrase = takeBest(words, REASONS.map((entry) => entry[0]));
  const code = REASONS.find((entry) => entry[0] === reasonPhrase)?.[1] || null;
  const numberAt = words.findIndex((word, index) => ["number", "nr", "no", "numar", "numarul"].includes(word) && /^\d{1,2}$/.test(words[index + 1] || ""));
  const hashAt = words.findIndex((word) => /^#\d{1,2}$/.test(word));
  const marked = [numberAt, hashAt].filter((index) => index >= 0);
  if (!sanction) return { ok: false, reason: "sanction" };
  if (!teamId) return { ok: false, reason: "team" };
  if (marked.length !== 1) return { ok: false, reason: "player" };
  const shirt = Number(numberAt >= 0 ? words[numberAt + 1] : words[hashAt].slice(1));
  if (shirt < 1) return { ok: false, reason: "player" };
  if (!code) return { ok: false, reason: "reason" };
  const player = (header.participants || []).find((entry) => entry.teamId === teamId && entry.shirtNumber === shirt);
  const discipline = validateDiscipline(header, teamId, {
    sanction, kind: PARTICIPANT, participantId: player ? player.participantId : null,
    code, catalogueVersion: REHEARSAL_LAW12_VERSION,
  });
  if (!discipline) return { ok: false, reason: "reason" };
  return { ok: true, ...discipline, teamId, shirt, name: player ? player.name : null };
}
