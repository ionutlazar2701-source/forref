let nextId = 1;
let currentId = 0;

export function resetPageSessionsForTests() {
  nextId = 1;
  currentId = 0;
}

export function openPageSession() {
  currentId = nextId;
  nextId += 1;
  return currentId;
}

export function closePageSession(id) {
  if (id != null && id === currentId) currentId = 0;
}

export function pageSessionCurrent(id) {
  return id != null && id === currentId;
}
