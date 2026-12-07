const HOST = "__FORREF_VOICE_HOST__";

export function installVoiceHost(host) {
  globalThis[HOST] = host || null;
}

export function voiceHost() {
  return globalThis[HOST] || null;
}

// The recording is acknowledged only after the file is on the watch and
// non-empty. A transcript, when the host can make one, is a separate step.
export function createVoiceSession(host = voiceHost()) {
  let path = null;
  return {
    listening() { return path != null; },
    start(target) {
      if (!host || typeof host.start !== "function") return { ok: false, reason: "unavailable" };
      if (path) return { ok: false, reason: "busy" };
      const started = host.start(target);
      if (!started || started.ok !== true) return { ok: false, reason: started && started.reason || "unavailable" };
      path = target;
      return { ok: true, path };
    },
    stop() {
      if (!path) return { ok: false, reason: "idle" };
      const target = path;
      path = null;
      const stopped = host.stop ? host.stop() : { ok: true };
      const size = host.size ? host.size(target) : 0;
      if (!stopped || stopped.ok !== true || !Number.isInteger(size) || size < 1) {
        if (host.remove) host.remove(target);
        return { ok: false, reason: "unrecorded" };
      }
      return { ok: true, path: target, bytes: size };
    },
    discard(target) {
      if (host && host.remove) host.remove(target);
    },
  };
}

export function readTranscript(capture) {
  const host = voiceHost();
  if (!host || typeof host.transcribe !== "function") return { ok: false, reason: "transcript" };
  const result = host.transcribe(capture);
  if (!result || result.ok !== true || typeof result.transcript !== "string" || !result.transcript.trim()) {
    return { ok: false, reason: "transcript" };
  }
  return { ok: true, transcript: result.transcript };
}
