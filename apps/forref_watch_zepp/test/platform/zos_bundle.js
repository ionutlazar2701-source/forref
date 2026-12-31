import {
  closeSync,
  O_APPEND,
  O_CREAT,
  O_RDWR,
  O_WRONLY,
  openSync,
  readFileSync,
  readdirSync,
  rmSync,
  statSync,
  writeFileSync,
  writeSync,
} from "./fs_backend.js";

const live = [];

export function resetWidgets() {
  live.splice(0, live.length);
  gestureHandler = null;
  wristHandler = null;
  keyHandler = null;
  backs.splice(0, backs.length);
}

export function liveWidgets() {
  const hidden = new Set();
  for (const node of live) {
    if (node.type === "group" && node.visible === false) {
      hidden.add(node);
      for (const child of node.children) hidden.add(child);
    }
  }
  return live.filter(node => !hidden.has(node));
}

export function createTimer(delay, repeat, callback) {
  globalThis.forrefTimerCalls = (globalThis.forrefTimerCalls || 0) + 1;
  if (globalThis.forrefTimerUnavailable) throw new Error("No native timer");
  if (globalThis.forrefDeferTimers === true) {
    globalThis.forrefDeferredTimer = callback;
    return 7;
  }
  if (typeof callback === "function") callback();
  return 1;
}

export function createSysTimer(periodic, delay, callback) {
  return globalThis.forrefSysTimer?.(periodic, delay, callback);
}
export function exit() { globalThis.forrefServiceExit?.(); }
export function stopTimer() {}
export function set(option) { return globalThis.forrefAlarm?.set(option) ?? 0; }
export function cancel(id) { return globalThis.forrefAlarm?.cancel(id) ?? 0; }

export function getAllAppServices() { return []; }
export function queryPermission() { return [1]; }
export function requestPermission() { return 1; }
export function start() { return 5; }
export function stop() { return 5; }

export class Vibrator {
  setMode(mode) { this.mode = mode; }
  getType() { return globalThis.forrefVibratorTypes; }
  start(pattern) {
    if (Array.isArray(pattern)) globalThis.forrefVibrationPatterns?.push(pattern);
    globalThis.forrefVibrations = (globalThis.forrefVibrations || 0) + 1;
    globalThis.forrefHapticModes?.push(this.mode);
  }
  stop() {}
}

export const VIBRATOR_SCENE_SHORT_LIGHT = 1;
export const VIBRATOR_SCENE_SHORT_STRONG = 2;
export const VIBRATOR_SCENE_NOTIFICATION = 3;
export const VIBRATOR_SCENE_DURATION = 4;

export function createWidget(type, props) {
  if (globalThis.forrefRejectWidget?.(type, props)) throw new Error("Native widget unavailable");
  const listeners = new Map();
  const node = {
    addEventListener(type, handler) { listeners.set(type, handler); },
    emit(type) {
      // Model Zepp's built-in BUTTON paint independently from click_func.
      if (this.type === "button" && this.props.press_color != null) {
        if (type === event.CLICK_DOWN) this.pressed = true;
        if (type === event.CLICK_UP || type === event.MOVE_OUT) delete this.pressed;
      }
      listeners.get(type)?.();
    },
    type: type,
    props: props,
    children: [],
    setProperty(property, value) {
      if (property === prop.VISIBLE) this.visible = value;
      if (property === prop.MORE) Object.assign(this.props, value);
      if (prop.SRC && property === prop.SRC) this.props.src = value;
      if (property === prop.TEXT) this.props.text = value;
      if (property === prop.COLOR) this.props.color = value;
      return true;
    },
    createWidget(kind, properties) {
      const child = createWidget(kind, properties);
      this.children.push(child);
      return child;
    },
  };
  live.push(node);
  if (type === "scroll-list" && Array.isArray(props.data_array)) {
    props.data_array.forEach((item, index) => {
      const press = item && item.press === "1" && typeof props.item_click_func === "function";
      const child = {
        type: "button",
        props: {
          text: item.text,
          click_func: press ? () => props.item_click_func(node, index) : undefined,
        },
        setProperty() {
          return true;
        },
      };
      node.children.push(child);
      live.push(child);
    });
  }
  return node;
}

export function deleteWidget(node) {
  const extras = node && Array.isArray(node.children) ? node.children : [];
  extras.forEach((child) => {
    const childIndex = live.indexOf(child);
    if (childIndex >= 0) live.splice(childIndex, 1);
  });
  const index = live.indexOf(node);
  if (index >= 0) live.splice(index, 1);
}

export const widget = {
  GROUP: "group",
  FILL_RECT: "fill",
  TEXT: "text",
  BUTTON: "button",
  SCROLL_LIST: "scroll-list",
  VIEW_CONTAINER: "view-container",
  STROKE_RECT: "stroke",
  ARC: "arc",
  IMG: "image",
};

export const align = { LEFT: "left", RIGHT: "right", CENTER_H: "center-h", CENTER_V: "center-v" };
export const text_style = { WRAP: "wrap", ELLIPSIS: "ellipsis" };
export const prop = { VISIBLE: "visible", TEXT: "text", COLOR: "color", MORE: "more" };
export const event = { CLICK_DOWN: "down", CLICK_UP: "up", MOVE_OUT: "out" };

export const SCREEN_SHAPE_ROUND = 1;
export const KEY_BACK = 1;
export const KEY_EVENT_CLICK = 1;
export const KEY_EVENT_LONG_PRESS = 2;
export const KEY_SHORTCUT = 4;
export const id = { PLAYER: "player", RECORDER: "recorder" };
export const codec = { OPUS: "opus" };

export function create() {
  return {
    event: { START: 1, STOP: 2 },
    state: { IDLE: 0, RECORDING: 3 },
    setFormat() {},
    start() {},
    stop() {},
    getStatus() { return 0; },
    addEventListener() {},
  };
}
export const GESTURE_UP = "up";
export const GESTURE_DOWN = "down";
export const GESTURE_LEFT = "left";
export const GESTURE_RIGHT = "right";

let gestureHandler = null;
let wristHandler = null;
let keyHandler = null;

export const WRIST_MOTION_LIFT = 1;
export function onWristMotion({ callback }) {
  wristHandler = callback;
}
export function emitWrist(event) {
  if (wristHandler) wristHandler(event);
}

export function onGesture(options) {
  gestureHandler = options && options.callback ? options.callback : null;
}

export function emitGesture(event) {
  return gestureHandler ? gestureHandler(event) === true : false;
}

export function getDeviceInfo() {
  return globalThis.testDeviceInfo ?? {
    width: 390,
    height: 450,
    screenShape: 0,
    deviceName: "Amazfit Bip 6",
    keyNumber: 1,
    keyType: 1,
    deviceSource: 9765120,
  };
}

export function getLanguage() {
  return 2;
}

export function setWakeUpRelaunch() {}
export function setPageBrightTime({ brightTime }) {
  return globalThis.forrefDisplayCall?.("page", brightTime) ?? 0;
}
export function pauseDropWristScreenOff({ duration }) {
  return globalThis.forrefDisplayCall?.("wrist", duration) ?? 0;
}
export function resetDropWristScreenOff() {
  return globalThis.forrefDisplayCall?.("resetWrist") ?? 0;
}
export function resetPageBrightTime() {
  return globalThis.forrefDisplayCall?.("resetPage") ?? 0;
}
export function getSettings() {
  return { screen: { status: globalThis.forrefScreenStatus ?? 1 } };
}

export class Geolocation {
  start() {}
  stop() {}
  onChange() {}
  offChange() {}
  onGnssChange() {}
  offGnssChange() {}
  getStatus() { return ""; }
  getLatitude() { return null; }
  getLongitude() { return null; }
  getEnabled() { return true; }
}

export class HeartRate {
  start() {}
  stop() {}
  onCurrentChange() {}
  offCurrentChange() {}
  getCurrent() { return null; }
  getLast() { return null; }
}

export class Time {
  getTime() {
    return globalThis.forrefDeviceNow ? globalThis.forrefDeviceNow() : 1700000000;
  }
  onPhoneTimeSetting(callback) { globalThis.forrefPhoneTimeCallback = callback; }
}

export class LocalStorage {
  setItem() {}
  getItem() {
    return "";
  }
}

export function onKey(options) {
  keyHandler = options && options.callback ? options.callback : null;
}

export function emitKey(key, event) {
  return keyHandler ? keyHandler(key, event) === true : false;
}

export function appPlugin() {
  return globalThis.testAppPlugin?.() ?? null;
}

export const pushes = [];
export const replaces = [];
export const backs = [];

export function push(url) {
  pushes.push(url);
}

export function replace(url) {
  if (globalThis.forrefRejectReplace) throw new Error("Router unavailable");
  replaces.push(url);
}

export function back() {
  backs.push(true);
}

export {
  closeSync,
  O_APPEND,
  O_CREAT,
  O_RDWR,
  O_WRONLY,
  openSync,
  readFileSync,
  readdirSync,
  rmSync,
  statSync,
  writeFileSync,
  writeSync,
};
