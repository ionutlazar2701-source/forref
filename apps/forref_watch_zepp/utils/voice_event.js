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

const ONES = {
  one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9,
  unu: 1, doi: 2, trei: 3, patru: 4, cinci: 5, sase: 6, sapte: 7, opt: 8, noua: 9,
};
const TEENS = {
  ten: 10, eleven: 11, twelve: 12, thirteen: 13, fourteen: 14, fifteen: 15, sixteen: 16,
  seventeen: 17, eighteen: 18, nineteen: 19, zece: 10, unsprezece: 11, doisprezece: 12,
  treisprezece: 13, paisprezece: 14, cincisprezece: 15, saisprezece: 16, saptesprezece: 17,
  optsprezece: 18, nouasprezece: 19,
};
const TENS = {
  twenty: 20, thirty: 30, forty: 40, fifty: 50, sixty: 60, seventy: 70, eighty: 80, ninety: 90,
  douazeci: 20, treizeci: 30, patruzeci: 40, cincizeci: 50, saizeci: 60, saptezeci: 70,
  optzeci: 80, nouazeci: 90,
};

function spokenShirt(words, index) {
  const word = words[index] || "";
  if (/^\d{1,2}$/.test(word)) {
    const shirt = Number(word);
    return shirt >= 1 ? shirt : null;
  }
  if (Object.prototype.hasOwnProperty.call(TEENS, word)) return TEENS[word];
  if (Object.prototype.hasOwnProperty.call(TENS, word)) {
    let next = words[index + 1] || "";
    if (next === "and" || next === "si") next = words[index + 2] || "";
    const ones = ONES[next];
    return ones ? TENS[word] + ones : TENS[word];
  }
  if (Object.prototype.hasOwnProperty.call(ONES, word)) return ONES[word];
  return null;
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
  const markers = ["number", "nr", "no", "numar", "numarul"];
  const spoken = [];
  for (let index = 0; index < words.length; index += 1) {
    if (!markers.includes(words[index])) continue;
    const shirt = spokenShirt(words, index + 1);
    if (shirt) spoken.push(shirt);
  }
  const hashAt = words.findIndex((word) => /^#\d{1,2}$/.test(word));
  if (!sanction) return { ok: false, reason: "sanction" };
  if (!teamId) return { ok: false, reason: "team" };
  if (spoken.length + (hashAt >= 0 ? 1 : 0) !== 1) return { ok: false, reason: "player" };
  const shirt = spoken.length === 1 ? spoken[0] : Number(words[hashAt].slice(1));
  if (!Number.isInteger(shirt) || shirt < 1) return { ok: false, reason: "player" };
  if (!code) return { ok: false, reason: "reason" };
  const player = (header.participants || []).find((entry) => entry.teamId === teamId && entry.shirtNumber === shirt);
  const discipline = validateDiscipline(header, teamId, {
    sanction, kind: PARTICIPANT, participantId: player ? player.participantId : null,
    code, catalogueVersion: REHEARSAL_LAW12_VERSION,
  });
  if (!discipline) return { ok: false, reason: "reason" };
  return { ok: true, ...discipline, teamId, shirt, name: player ? player.name : null };
}
