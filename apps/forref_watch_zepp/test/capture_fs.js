import { closeSync, constants, fsyncSync, mkdirSync, openSync, readFileSync, statSync, writeFileSync, writeSync } from "node:fs";
import { join } from "node:path";

export function nodeCaptureFs(dir) {
  mkdirSync(dir, { recursive: true });
  function full(path) {
    return join(dir, String(path).replace(/^data:\/\//, ""));
  }
  return {
    ...constants,
    statSync({ path }) {
      return statSync(full(path));
    },
    readFileSync({ path }) {
      return readFileSync(full(path), "utf8");
    },
    writeFileSync({ path, data }) {
      writeFileSync(full(path), data);
    },
    openSync({ path, flag }) {
      return openSync(full(path), flag);
    },
    writeSync({ fd, buffer }) {
      return writeSync(fd, new Uint8Array(buffer));
    },
    closeSync({ fd }) {
      fsyncSync(fd);
      closeSync(fd);
      return 0;
    },
  };
}
