import assert from "node:assert/strict";
import test from "node:test";
import { interpretVoiceEvent } from "../utils/voice_event.js";
import { createVoiceSession, installVoiceHost, readTranscript } from "../utils/voice_capture.js";

const home = "home-team";
const away = "away-team";
const header = {
  homeTeamId: home, awayTeamId: away, homeName: "Știința", awayName: "Oaspeți",
  participants: [{ participantId: "h16", teamId: home, name: "Ionescu", shirtNumber: 16, role: "starter" }],
};

test("the spoken yellow card becomes one confirmable home player draft", () => {
  const draft = interpretVoiceEvent("yellow Card, home, number 16, unsporting behaviour", header);
  assert.equal(draft.ok, true);
  assert.equal(draft.sanction, "YELLOW_CARD");
  assert.equal(draft.teamId, home);
  assert.equal(draft.participantId, "h16");
  assert.equal(draft.code, "P_UNSPORTING");
  assert.equal(draft.shirt, 16);
  assert.equal(draft.name, "Ionescu");
});

test("a closed-vocabulary reading of sixteen is the same home player", () => {
  const draft = interpretVoiceEvent("[unk] yellow card home number sixteen unsporting behavior", header);
  assert.equal(draft.ok, true);
  assert.equal(draft.sanction, "YELLOW_CARD");
  assert.equal(draft.teamId, home);
  assert.equal(draft.shirt, 16);
  assert.equal(draft.participantId, "h16");
  assert.equal(draft.code, "P_UNSPORTING");
  const romanian = interpretVoiceEvent("cartonas galben, gazda, numarul saisprezece, comportament nesportiv", header);
  assert.equal(romanian.ok, true);
  assert.equal(romanian.shirt, 16);
  assert.equal(romanian.participantId, "h16");
});

test("Romanian card speech uses the same draft", () => {
  const draft = interpretVoiceEvent("cartonaș galben, gazdă, numărul 16, comportament nesportiv", header);
  assert.equal(draft.ok, true);
  assert.equal(draft.participantId, "h16");
  assert.equal(draft.code, "P_UNSPORTING");
});

test("a missing player stays unlisted and a mixed card is not guessed", () => {
  const unlisted = interpretVoiceEvent("red card away number 7 serious foul play", header);
  assert.equal(unlisted.ok, true);
  assert.equal(unlisted.participantId, null);
  assert.equal(unlisted.teamId, away);
  assert.equal(unlisted.code, "P_SERIOUS_FOUL");
  assert.equal(interpretVoiceEvent("yellow red home number 16 unsporting behaviour", header).reason, "sanction");
  assert.equal(interpretVoiceEvent("yellow card home 16 unsporting behaviour", header).reason, "player");
  assert.equal(interpretVoiceEvent("yellow card home number 16", header).reason, "reason");
});

test("a recording is acknowledged only after a non-empty file, and the transcript is separate", () => {
  const files = new Map();
  installVoiceHost({
    start(path) { files.set(path, "opus-bytes"); return { ok: true }; },
    stop() { return { ok: true }; },
    size(path) { return files.has(path) ? files.get(path).length : 0; },
    remove(path) { files.delete(path); },
    transcribe(capture) { return { ok: true, transcript: "heard " + capture.bytes }; },
  });
  const session = createVoiceSession();
  assert.equal(session.start("data://forref_voice_v1.match.opus").ok, true);
  assert.equal(session.start("data://other.opus").reason, "busy");
  const saved = session.stop();
  assert.equal(saved.ok, true);
  assert.equal(saved.bytes, "opus-bytes".length);
  assert.equal(readTranscript(saved).transcript, "heard " + saved.bytes);
  session.discard(saved.path);
  assert.equal(files.size, 0);
  const empty = createVoiceSession();
  installVoiceHost({
    start() { return { ok: true }; },
    stop() { return { ok: true }; },
    size() { return 0; },
    remove() {},
  });
  const quiet = createVoiceSession();
  quiet.start("data://empty.opus");
  assert.equal(quiet.stop().reason, "unrecorded");
  assert.equal(empty.stop().reason, "idle");
  installVoiceHost(null);
});
