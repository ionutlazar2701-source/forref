import { getLanguage } from "@zos/settings";
import { state } from "./state";

// Only labels used by Home, the match list and loading panels. Zepp
// bundles each route independently, including the cost of literal tables.
export const EN = {
  officiate: "OFFICIATE",
  train: "TRAIN",
  settings: "SETTINGS",
  homeTrain: "Train",
  homeOfficiate: "Officiate",
  officiateTitle: "OFFICIATE",
  homeSettings: "SETTINGS",
  select: "SELECT MATCH",
  home: "HOME",
  openMatch: "OPEN MATCH",
  loadingMatch: "Loading match…",
  loadingWorkout: "Loading workout…",
  listLoading: "LOADING MATCHES",
  listEmpty: "No matches ready",
  listPrepare: "Prepare on your phone",
  listUnavailable: "Matches unavailable",
  listStorage: "Local storage could not be read",
  listMonths: "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec",
  listVersus: "vs",
  rehearsalSynchronized: "Finished & synchronized",
  configVerified: "Verified · not activated",
  admissionUnread: "Admission unread",
  matchesKept: "Stored matches kept",
  matchList: "LIST",
  homeSync: "SYNC",
};

export const RO = {
  officiate: "ARBITRAJ",
  train: "ANTRENAMENT",
  settings: "SETĂRI",
  homeTrain: "Antrenament",
  homeOfficiate: "Arbitrează",
  officiateTitle: "ARBITREAZĂ",
  homeSettings: "SETĂRI",
  select: "ALEGE MECIUL",
  home: "GAZDĂ",
  openMatch: "DESCHIDE MECIUL",
  loadingMatch: "Se încarcă meciul…",
  loadingWorkout: "Se încarcă\nantrenamentul…",
  listLoading: "SE ÎNCARCĂ MECIURILE",
  listEmpty: "Niciun meci pregătit",
  listPrepare: "Pregătește pe telefon",
  listUnavailable: "Meciuri indisponibile",
  listStorage: "Stocarea locală nu poate fi citită",
  listMonths: "ian. feb. mar. apr. mai iun. iul. aug. sept. oct. nov. dec.",
  listVersus: "vs",
  rehearsalSynchronized: "Încheiat și sincronizat",
  configVerified: "Verificat · neactivat",
  admissionUnread: "Admitere necitită",
  matchesKept: "Meciurile stocate au rămas",
  matchList: "LISTĂ",
  homeSync: "SYNC",
};

export function language() {
  try {
    return getLanguage();
  } catch (err) {
    return -1;
  }
}

export function localeChoice() {
  const code = language();
  const override = state().localeTest || "";
  if (override === "ro-RO") {
    return { lang: "ro-RO", reason: "TEST_ONLY", code: code };
  }
  if (override === "en-US") {
    return { lang: "en-US", reason: "TEST_ONLY", code: code };
  }
  const preference = state().preferences?.language;
  if (preference === "romanian" || preference === "english") {
    return { lang: preference === "romanian" ? "ro-RO" : "en-US", reason: "phone", code };
  }
  if (code === 21) {
    return { lang: "ro-RO", reason: "os", code: code };
  }
  if (code === 2) {
    return { lang: "en-US", reason: "os", code: code };
  }
  return { lang: "en-US", reason: "fallback", code: code };
}

export function t(key) {
  const table = localeChoice().lang === "ro-RO" ? RO : EN;
  return table[key] || EN[key] || key;
}
