import { validVisualId } from "./visual_pair_wire.js";

// The watch asks the phone to read one local recording. The reply is words
// only. It is not a match record, and the phone must not store the card.
export const VOICE_TRANSCRIBE = "WATCH_TRANSPORT_VOICE_TRANSCRIBE_V1";
export const VOICE_PAGE_TIMEOUT_MS = 15000;
export const VOICE_SIDE_DEADLINE_MS = 12000;
export const MAX_VOICE_BYTES = 90000;
export const MAX_VOICE_TEXT = 128000;
const MAX_TRANSCRIPT = 240;

function exact(value, keys) {
  return !!value && typeof value === "object" && !Array.isArray(value) &&
    Object.keys(value).length === keys.length &&
    keys.every((key) => Object.prototype.hasOwnProperty.call(value, key));
}

export function encodeVoiceAudio(bytes) {
  if (!(bytes instanceof Uint8Array) || bytes.length < 1 || bytes.length > MAX_VOICE_BYTES) return null;
  const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  let out = "";
  for (let index = 0; index < bytes.length; index += 3) {
    const a = bytes[index];
    const b = index + 1 < bytes.length ? bytes[index + 1] : 0;
    const c = index + 2 < bytes.length ? bytes[index + 2] : 0;
    const triple = (a << 16) | (b << 8) | c;
    out += alphabet[(triple >> 18) & 63] + alphabet[(triple >> 12) & 63];
    out += index + 1 < bytes.length ? alphabet[(triple >> 6) & 63] : "=";
    out += index + 2 < bytes.length ? alphabet[triple & 63] : "=";
  }
  return out.length <= MAX_VOICE_TEXT ? out : null;
}

export function voiceTranscriptPacket(params) {
  if (!exact(params, ["matchId", "audio"]) || !validVisualId(params.matchId)) return null;
  const audio = params.audio;
  if (typeof audio !== "string" || audio.length < 4 || audio.length > MAX_VOICE_TEXT || audio.length % 4 !== 0) return null;
  if (!/^[A-Za-z0-9+/]+={0,2}$/.test(audio)) return null;
  return { protocolVersion: 1, operation: "voice.transcribe", matchId: params.matchId, audio };
}

export function cleanVoiceTranscript(value) {
  if (typeof value !== "string") return null;
  const transcript = value.replace(/\[unk\]/gi, " ").replace(/\s+/g, " ").trim();
  return transcript && transcript.length <= MAX_TRANSCRIPT ? transcript : null;
}

export function voiceTranscriptReply(answer) {
  if (!answer || answer.ok !== true || answer.disposition !== "transcript") return null;
  const transcript = cleanVoiceTranscript(answer.transcript);
  if (!transcript) return null;
  return { ok: true, disposition: "transcript", transcript };
}

export function voiceTranscriptRequest(matchId, bytes) {
  const audio = encodeVoiceAudio(bytes);
  const packet = audio && voiceTranscriptPacket({ matchId, audio });
  if (!packet) return null;
  return {
    method: VOICE_TRANSCRIBE,
    protocolVersion: 1,
    route: "voice",
    params: { matchId: packet.matchId, audio: packet.audio },
    timeout: VOICE_PAGE_TIMEOUT_MS,
  };
}
