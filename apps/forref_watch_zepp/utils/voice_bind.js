import { statSync, rmSync } from "@zos/fs";
import { codec, create, id } from "@zos/media";
import { installVoiceHost } from "./voice_capture.js";

// Binds the Bip 6 microphone. The page never imports @zos/media.
// There is no on-watch speech engine: transcribe stays absent until one is attached.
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
  });
  console.log("FORREF_VOICE attach=1 engine=none");
}
