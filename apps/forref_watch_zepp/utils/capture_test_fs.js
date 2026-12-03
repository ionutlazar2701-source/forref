import { closeSync, openSync, readFileSync, statSync, writeFileSync, writeSync, O_APPEND, O_CREAT, O_WRONLY } from "@zos/fs";
import { durablePath } from "./installation_continuity.js";

function pathOf(path) {
  const name = String(path);
  return name.indexOf("data://") === 0 ? name : durablePath(name);
}

/// Zepp filesystem adapter for the controlled capture port.
/// Pages pass this object. They do not read the capture files themselves.
export function deviceCaptureFs() {
  return {
    O_WRONLY: O_WRONLY,
    O_CREAT: O_CREAT,
    O_APPEND: O_APPEND,
    statSync({ path }) {
      return statSync({ path: pathOf(path) });
    },
    readFileSync({ path, options }) {
      return readFileSync({ path: pathOf(path), options: options });
    },
    writeFileSync({ path, data, options }) {
      return writeFileSync({ path: pathOf(path), data: data, options: options });
    },
    openSync({ path, flag }) {
      return openSync({ path: pathOf(path), flag: flag });
    },
    writeSync(request) {
      return writeSync(request);
    },
    closeSync(request) {
      return closeSync(request);
    },
  };
}
