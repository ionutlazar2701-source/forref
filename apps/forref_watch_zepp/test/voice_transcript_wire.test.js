import assert from "node:assert/strict";
import test from "node:test";
import { dispatchSideRequest } from "../utils/provision_bridge.js";
import {
  VOICE_TRANSCRIBE,
  encodeVoiceAudio,
  voiceTranscriptPacket,
  voiceTranscriptReply,
  voiceTranscriptRequest,
} from "../utils/voice_transcript_wire.js";

const matchId = "11111111-1111-4111-8111-111111111111";
const sentence = "[unk] yellow card home number sixteen unsporting behavior";

test("a recording becomes one bounded phone request and the words come back cleaned", async () => {
  const bytes = Uint8Array.of(0, 1, 2);
  assert.equal(encodeVoiceAudio(bytes), "AAEC");
  const request = voiceTranscriptRequest(matchId, bytes);
  assert.equal(request.method, VOICE_TRANSCRIBE);
  assert.equal(request.timeout, 15000);
  assert.equal(voiceTranscriptPacket({ matchId: "match", audio: request.params.audio }), null);
  assert.equal(voiceTranscriptPacket({ ...request.params, extra: 1 }), null);
  let called = false;
  assert.deepEqual(await dispatchSideRequest({
    method: VOICE_TRANSCRIBE, protocolVersion: 1, route: "match", params: request.params,
  }, async () => { called = true; return { status: 200, text: async () => "{}" }; }), { ok: false, reason: "message" });
  assert.equal(called, false);
  const reply = await dispatchSideRequest(request, async (call) => {
    assert.equal(JSON.parse(call.body).operation, "voice.transcribe");
    return {
      status: 200,
      text: async () => JSON.stringify({
        ok: true, disposition: "transcript", transcript: sentence, saved: false,
      }),
    };
  });
  assert.deepEqual(reply, voiceTranscriptReply({
    ok: true, disposition: "transcript", transcript: sentence, saved: false,
  }));
  assert.equal(reply.transcript, "yellow card home number sixteen unsporting behavior");
  assert.deepEqual(await dispatchSideRequest(request, async () => ({
    status: 409,
    text: async () => JSON.stringify({ ok: false, disposition: "refused", reason: "speech" }),
  })), { ok: false, reason: "speech" });
});
