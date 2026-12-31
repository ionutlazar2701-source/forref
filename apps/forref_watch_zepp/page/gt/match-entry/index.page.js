import { back, replace } from "@zos/router";
import { onGesture, onKey, GESTURE_RIGHT, KEY_BACK, KEY_EVENT_CLICK } from "@zos/interaction";
import { clear, metrics, paintBase } from "../../../utils/chrome";
import { dismissLoading, freezeLoading, paintLoading } from "../../../utils/navigation_loading";
import { afterPaint } from "../../../utils/screen_yield";
import { validVisualId } from "../../../utils/visual_pair_wire";
import { previewSelection } from "../../../utils/match_list_view";

// A separate Zepp page is essential here. A timeout *inside* the list
// still keeps its bytecode and native objects alive during detail evaluation.
// No document, journal, transport or match UI dependencies on this route.
Page({
  onInit(params) {
    let source;
    try { source = typeof params === "string" ? JSON.parse(params) : params; }
    catch { /* An invalid request can only return to the list. */ }
    this._match = source?.fromList === true && validVisualId(source.matchId) ? source.matchId : null;
  },
  build() {
    this._metrics = metrics();
    this.open();
  },
  open() {
    this._hidden = false;
    const pending = this._pending = {};
    const cancel = () => {
      if (this._pending === pending) this.go(null);
      return true;
    };
    onKey({ callback: (key, event) => key === KEY_BACK && event === KEY_EVENT_CLICK && cancel() });
    onGesture({ callback: gesture => gesture === GESTURE_RIGHT && cancel() });
    clear();
    try {
      paintBase(this._metrics);
      paintLoading(this, this._metrics, false);
    } catch { /* Even if the loading widget is unavailable, allow navigation. */ }
    afterPaint(() => {
      if (this._pending === pending) this.go(this._match);
    }, 32);
  },
  go(matchId) {
    this._pending = null;
    this._departing = true;
    freezeLoading(this);
    if (matchId) {
      try {
        console.log("FORREF_OPEN load-detail");
        replace({ url: "page/gt/match-rehearsal/index.page", params: JSON.stringify({ matchId, fromList: true }) });
        return;
      } catch { /* Preserve every record and return to the listing. */ }
    }
    previewSelection(null);
    try { replace({ url: "page/gt/select/index.page" }); }
    catch { back(); }
  },
  onHide() {
    this._pending = null;
    this._hidden = true;
    if (this._departing) freezeLoading(this);
    else dismissLoading(this);
  },
  onShow() {
    if (this._hidden && !this._departing && !this._closed) this.open();
  },
  onDestroy() {
    this._closed = true;
    this.onHide();
  },
});
