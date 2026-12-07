import { readFileSync, statSync, rmSync } from "@zos/fs";
import { codec, create, id } from "@zos/media";
import { installVoiceHost } from "./voice_capture.js";
import { readZeppOpus } from "./voice_opus.js";

// Binds the Bip 6 microphone. The page never imports @zos/media.
// The recording is split into Opus packets here. This runtime cannot turn
// those packets into PCM or words: there is no speech engine to attach.
export function attachVoiceCapture() {
  let recorder = null;
  installVoiceHost({
    start(path) {
      try {
        if (!recorder) recorder = create(id.RECORDER);
        recorder.setFormat(codec.OPUS, { target_file: path });
        recorder.start();
        return { ok: true };
      } catch {
        return { ok: false, reason: "unavailable" };
      }
    },
    stop() {
      try {
        if (recorder) recorder.stop();
        return { ok: true };
      } catch {
        return { ok: false, reason: "unrecorded" };
      }
    },
    size(path) {
      try {
        const info = statSync({ path });
        return info && Number.isInteger(info.size) ? info.size : 0;
      } catch {
        return 0;
      }
    },
    remove(path) {
      try { rmSync({ path }); } catch { /* The file is already gone. */ }
    },
    transcribe(capture) {
      let frames = 0;
      let reason = "framing";
      try {
        const raw = readFileSync({ path: capture.path });
        const bytes = raw instanceof ArrayBuffer ? new Uint8Array(raw) : raw;
        const framed = readZeppOpus(bytes);
        frames = framed.ok ? framed.packets.length : 0;
        reason = framed.ok ? "speech" : framed.reason;
      } catch { /* The file cannot be read. */ }
      console.log("FORREF_VOICE frames=" + frames + " codec=absent reason=" + reason);
      return { ok: false, reason: "speech" };
    },
  });
  console.log("FORREF_VOICE attach=1 engine=none");
}
