let view = null;

export function recallMatchList() {
  return view;
}

export function rememberMatchList(assigned, received) {
  view = { assigned: assigned, received: received };
}

export function forgetMatchList() {
  view = null;
}
