const files = new Map();
const fds = new Map();
let nextFd = 1;
let failJournal = false;
let failSettled = false;
let openOverride = null;
let directoryReads = 0;
let fileWrites = 0;
export function fileWriteCount() { return fileWrites; }
let removeFailure = null;
let writeFailure = null;
let nextReadFailure = null;

export function resetPlatformFiles() {
  files.clear();
  fds.clear();
  nextFd = 1;
  failJournal = false;
  failSettled = false;
  openOverride = null;
  directoryReads = 0;
  fileWrites = 0;
  removeFailure = null;
  writeFailure = null;
  nextReadFailure = null;
}

export function directoryReadCount() {
  return directoryReads;
}

export function setFailJournal(value) {
  failJournal = !!value;
}

export function setFailSettled(value) {
  failSettled = !!value;
}

export function setOpenOverride(value) {
  openOverride = value;
}

export function platformFile(path) {
  return files.has(path) ? files.get(path) : null;
}

export function platformPaths() {
  return [...files.keys()];
}

export function readdirSync(request) {
  directoryReads += 1;
  const prefix = request && request.path ? String(request.path) : "";
  const names = [];
  for (const path of files.keys()) {
    if (prefix && !path.startsWith(prefix)) continue;
    const rest = path.slice(prefix.length);
    if (!rest || rest.includes("/")) continue;
    names.push(rest);
  }
  return names;
}

export function failNextRead(path) {
  nextReadFailure = path;
}

export function readFileSync(request) {
  const path = request && request.path;
  if (nextReadFailure && nextReadFailure === path) {
    nextReadFailure = null;
    throw new Error("EIO");
  }
  if (!files.has(path)) {
    throw new Error("ENOENT: " + path);
  }
  return files.get(path);
}

export function setWriteFailure(path) {
  writeFailure = path;
}

export function writeFileSync(request) {
  if (writeFailure && request.path === writeFailure) throw new Error("write denied");
  fileWrites++;
  if (failSettled && String(request.data).indexOf("\"admission\":\"settled\"") >= 0) throw new Error("lost-ack");
  files.set(request.path, String(request.data));
}

export function statSync(request) {
  if (!files.has(request.path)) throw new Error("ENOENT: " + request.path);
  return { size: Buffer.byteLength(files.get(request.path)) };
}

export function setRemoveFailure(path) {
  removeFailure = path;
}

export function rmSync(request) {
  if (request.path === removeFailure) throw new Error("interrupted");
  return files.delete(request.path) ? 0 : -1;
}

export function openSync(request) {
  const override = openOverride?.(request);
  if (override !== undefined) return override;
  if (failJournal && String(request.path).endsWith(".journal")) throw new Error("interrupted");
  const fd = nextFd;
  nextFd += 1;
  if (!files.has(request.path)) files.set(request.path, "");
  fds.set(fd, request.path);
  return fd;
}

export function writeSync(request) {
  const path = fds.get(request.fd);
  if (!path) throw new Error("EBADF");
  const text = new TextDecoder().decode(request.buffer);
  files.set(path, files.get(path) + text);
  return request.buffer.byteLength;
}

export function closeSync() {
  return 0;
}

export const O_WRONLY = 1;
export const O_CREAT = 2;
export const O_APPEND = 4;
export const O_RDWR = 8;
