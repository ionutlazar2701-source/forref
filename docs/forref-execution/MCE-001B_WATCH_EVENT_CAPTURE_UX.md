# MCE-001B-R2 — Watch event capture contract alignment

**Incorporated from PR #102** at `c83878c45233986b91275b548d8c2ca77e793fb6`, then aligned on the integration branch to the accepted PR #103 commit `f33cb1d431cb4f25955802e4a4bfd19e47221d2d`. The application interface is `openControlledWatchCapture` in `apps/forref_watch_zepp/utils/controlled_watch_capture.js`, version `forref.controlled-watch-capture.v1`, specified in `docs/forref-development/watch-app/MCE-001A-R_CAPTURE_CONTRACT.md`.

MCE-001C alignment, before the test host:

- Import `LAW12_REPORT_CATALOGUE` from `apps/forref_watch_zepp/utils/law12_report_catalogue.js`. Do not copy its codes, sanctions, subject kinds, or `parentCode` values. Glass labels and the order of rows stay presentation.
- A verified substitution reference is `knownParticipants: { outgoingId, incomingId }`. A verified sanction reference is `knownSubject: { kind, id }`. Shirt text stays in `labels`. Reconciliation repeats a non-null known id and never replaces it.
- `SECOND_CAUTION` uses `reason: null`. The glass does not offer reason completion for that record, even when `read().reasons` says `pending`.
- A different code after a reason is `recorded` is `reason-conflict`, except a subcategory whose `parentCode` is the recorded code: that call is `reason-refinement-blocked`. The recorded reason stays. The glass does not offer a replacement.
- The glass paints `read().score` exactly. `KnownScore` uses `goalsByTeam` for the canonical team id. Any other kind paints no digits.
- `captureStorageCertified` and `authoritativeCaptureAdmitted` stay false. The host acquires one in-process owner and one port. Passing `exclusiveWriter: true` does not by itself take that ownership.

This file is not Match Memory authority. It does not change watch navigation, the clock, or any writer, and it does not modify PR #103. Pages call the application methods in section 8. They do not call `openControlledWatchMatchMemory`, and they do not read the sporting journal, witness, ledger, or frontier. The low-level `local-record-verified` result is not an application status. Codex still owns record construction, identity allocation, sequence, commit, and recovery.

No operational clock change. No official capture. No START GAME. No MATCH READY. No D1 bypass. No merge. Section 16 is the implementation plan for MCE-001C. This revision does not execute that plan.

## 1. Approved founder decisions

| Id | Decision |
| --- | --- |
| PD-01 | Record an otherwise valid sanction when its reason is still pending. |
| PD-02 | Retain an unresolved participant observation, including the observed shirt number, without fabricating an identity. |
| PD-03 | Open the player list by default. Team officials are a secondary entry on that list. |

PD-01 closes the earlier policy choice. `REASON_PENDING` is the absence of a reason annotation. It is not a Law 12 offence code. PD-02 replaces the dead-end `SUBJECT UNAVAILABLE` stop: the watch keeps the observation and shows reconciliation pending. PD-03 removes the mandatory subject-kind screen.

## 2. What the watch does today

Bip 6 square is 390×450. In Live mode A, `layoutLive` places the phase line at y=70 (20 px type) and the time at y=108 (40 px type, 48 px slot). The team controls start at y=196 and are 108 px tall. `liveTelemetrySlot` for that mode is a 16 px line at y=156, and only when it stays above the team controls. A line that does not fit is withheld and logged `FORREF_SCORE outcome=visual-pending reason=no-slot`.

The team controls open `page/gt/event/index.page`. GOAL goes to Review. YELLOW, RED, and SUB go to `page/gt/player/index.page`, whose rows are the labels `PLAYER 9`, `PLAYER 4`, and `UNKNOWN`. Review can append a local goal candidate. Its copy says the result is not a Match Record, and the live log keeps `knownScore=0`. Those numerals are the local-test presentation.

Those four routes stay as they are. This revision does not register pages in `app.json`.

## 3. Visual priority

Phase and time keep the mode A coordinates and type sizes above. The team controls paint the score object returned by `read()`. `KnownScore` shows `goalsByTeam` for that team id. `ScoreUnavailable` and `ScoreConflicted` show the existing words and no digits. A pending submission withholds `KnownScore` for every command, including a yellow, a red, and a substitution, so the glass does not keep the previous numerals. Event, player, reason, and recovery screens do not draw a second clock. The title carries the sanction and the team display name.

## 4. AR-18 — Tap counts from Live

The counts below include the team tap. A player or a reason already on the first page is the target. Pagination and the exceptional paths are extra taps, counted in the last column. Back before submit discards an unsubmitted draft. Two hits inside one gesture are one tap. The last legal selection submits. There is no extra Done after it.

| Flow | Target | Taps | Extra taps that stay legal |
| --- | --- | --- | --- |
| Goal | TEAM → GOAL → CONFIRM | 3 | None on this path. Confirm stays. |
| Yellow, listed player | TEAM → YELLOW → PLAYER → REASON or REASON LATER | 4 | One MORE for each later player page or later reason page. Unsporting detail is one further tap and is optional. |
| Direct red, listed player | TEAM → RED → PLAYER → DIRECT REASON | 4 | The fourth tap may instead be REASON LATER, on the same page. One MORE for each later page. There is no pathway screen. |
| Substitution, both listed | TEAM → SUB → OUT → IN | 4 | One MORE for each later page. |
| Yellow or direct red, team official | TEAM → sanction → TEAM OFFICIALS → official → reason | 5 | The officials row is the secondary entry. MORE still adds taps. |
| Unresolved shirt | TEAM → sanction → NUMBER NOT LISTED → shirt → reason or REASON LATER | 5 or more | This path stores an observation. It does not submit a sporting record. |
| Second caution | Offered after the fact | 2 from the offer | CONFIRM SEND-OFF is explicit. It is outside the four-tap red target. |

Essential checks that stay:

- Goal uses the provisioned `MatchTeamId` of the team control and still requires CONFIRM.
- A confirmed substitution uses two different provisioned participant ids bound to that same team.
- A direct reason is a direct-send-off code for the subject kind on screen.
- REASON LATER submits the sanction and stores no offence code.
- NUMBER NOT LISTED stores the shirt text and does not allocate `MatchParticipantId` or `MatchTeamOfficialId`.
- Send-off confirmation is offered only with two standing caution record ids from the trusted projection, and the referee still confirms.

`layoutStack` on `{ width: 390, height: 450, round: false }` was measured for this revision. Six rows are 52×374 px, title at y=68, last row bottom at y=444. Five rows are 56 px. `inside` rejects a hit shorter than 28 px or narrower than 40 px. The first reason page uses six rows, so the pending action is on that page and each hit stays 52 px. The existing button formula then draws 16 px type (`round(52 × 0.3)`). `installationLineFits` at 14 px accepts 41 characters on the 374 px row. Every glass label in section 6 is inside that limit. The specification does not shrink rows to 32 px to put more offences on page 1.

## 5. Screen flows

### 5.1 Live and the event grid

TEAM is the team control already on Live. GOAL, YELLOW, RED, and SUB stay the event grid. RED on that grid starts a direct send-off. The second-caution offer is section 10, and it is not a mode of this RED button.

### 5.2 Player list

YELLOW, RED, and SUB open the player list. The first page holds three provisioned players, TEAM OFFICIALS, NUMBER NOT LISTED, and BACK. A squad larger than three uses MORE in place of the third player, then continues three players to a page. Shirt number and display name are the label of a row whose value is the provisioned id. Two people with the same shirt are two rows when their ids differ. A shirt with no id is not a player row.

TEAM OFFICIALS opens the official list for that team. Official rows use provisioned official ids. NUMBER NOT LISTED is on the player list for a player observation. The official list has its own NUMBER NOT LISTED equivalent only as an unresolved official observation: role text and no minted official id. Substitution never offers officials.

### 5.3 Goal

TEAM → GOAL → CONFIRM. `GoalPayload` is the scoring team id and the capture intent. The screen does not ask for a scorer. CONFIRM hands the intent to the application boundary. The boundary constructs the record.

### 5.4 Yellow

TEAM → YELLOW → player → a Law 12 category, a subcategory chosen before submit, or REASON LATER. The first reason page is REASON LATER, Unsporting, Dissent, Delaying restart, MORE, BACK. REASON LATER is row 1 and submits `reason: null`. A category row submits that category code. Unsporting detail, opened before submit, submits the subcategory code instead of `P_UNSPORTING`. MORE reaches persistent offences, required distance, leaving or entering the field, the review area, the review signal, and Unsporting detail.

### 5.5 Direct red

TEAM → RED → player → one direct-send-off category, or REASON LATER. The first page is REASON LATER, Serious foul, Violent conduct, DOGSO deliberate hand, MORE, BACK. MORE reaches DOGSO by an offence, DOGSO hand outside the area, biting or spitting, offensive language, and the video room. The caution exceptions in section 6.3 are absent from these pages.

### 5.6 Substitution

TEAM → SUB → outgoing player → incoming player. The incoming list omits the outgoing id. A confirmed substitution requires two ids. NUMBER NOT LISTED on either side keeps the whole substitution as one unresolved observation.

### 5.7 Team officials

From the player list, TEAM OFFICIALS → one official → the official catalogue for that sanction. The official yellow and official direct-red catalogues are separate from the player catalogues. Official yellow page 1 is REASON LATER, Dissent, Left the area, Delayed own restart, MORE, BACK. Official direct-red page 1 is REASON LATER, Violent conduct, Physical conduct, Offensive language, MORE, BACK.

## 6. AR-19 — Provisional reason catalogue

Vocabulary id: `forref.law12-report.v1`. Governing text: IFAB Laws of the Game 2026/27, Law 12, effective 1 July 2026. The lists below were checked against that edition’s caution headings, the unsporting-behaviour circumstances, the sending-off offences, the DOGSO paragraphs, and the team-official caution and sending-off headings.

The catalogue is provisional until the founder freezes the codes. A frozen code keeps its meaning for this version. A later Laws edition that changes an offence gets a new vocabulary id. A code is not reused for a different meaning. Labels may change. Both languages ship together. English is the fallback.

A **category** is an IFAB offence heading. A **subcategory** is a FORREF reporting detail under one category. The glass can submit the category alone. The detail screen is optional and is used before submit. Player screens offer `P_` codes. Official screens offer `O_` codes.

The object passed as `catalogue` is flat. `version` is `forref.law12-report.v1`. Each entry is `{ code, sanction, subjectKinds }`. `sanction` is `YELLOW_CARD` or `SEND_OFF`. `subjectKinds` contains `PARTICIPANT`, `TEAM_OFFICIAL`, or both. The parent shown on the glass is not a field of the entry. A subcategory is its own entry. One stored reason is one code plus `catalogueVersion`. The fixture catalogue in PR #103 (`fixture-2026-01`, codes `DISSENT`, `RECKLESS`, `VIOLENT_CONDUCT`) is the contract’s shape witness. The controlled host in MCE-001C supplies this vocabulary instead of that three-code fixture.

`SECOND_CAUTION` is a `SendOffPathway`. It is not a row in these tables. Receiving a second caution is how the offer in section 10 starts. The referee still confirms the send-off.

### 6.1 Player caution categories

Legal for a yellow whose subject is a participant. Substitutes and substituted players, when the roster says so, are offered `P_DELAY_RESTART`, `P_DISSENT`, `P_ENTER`, `P_UNSPORTING`, `P_ENTER_RRA`, and `P_REVIEW_SIGNAL`. `P_LEAVE`, `P_DISTANCE`, and `P_PERSISTENT` stay on the on-field player list. The controlled bindings carry no situation, so this filter waits on a roster that can say substitute or substituted. That roster is BLOCKED in section 9.1.

| Code | Glass EN | Glass RO | Law 12 heading |
| --- | --- | --- | --- |
| `P_UNSPORTING` | Unsporting | Nesportiv | Unsporting behaviour |
| `P_DISSENT` | Dissent | Contestație | Dissent by word or action |
| `P_DELAY_RESTART` | Delaying restart | Întârzie reluarea | Delaying the restart of play |
| `P_PERSISTENT` | Persistent offences | Abateri repetate | Persistent offences |
| `P_DISTANCE` | Required distance | Distanță nerespectată | Required distance at a dropped ball, corner kick, free kick, or throw-in |
| `P_ENTER` | Entered the field | Intrare pe teren | Entering or re-entering without the referee’s permission |
| `P_LEAVE` | Left the field | A părăsit terenul | Deliberately leaving the field without permission |
| `P_ENTER_RRA` | Review area | Zona de review | Entering the referee review area |
| `P_REVIEW_SIGNAL` | Review signal | Semnal review | Excessively using the review signal |

### 6.2 Player direct send-off categories

Legal for a direct red whose subject is a participant. Pathway `DIRECT`. No caution record ids on this payload.

| Code | Glass EN | Glass RO | Law 12 heading |
| --- | --- | --- | --- |
| `P_SERIOUS_FOUL` | Serious foul | Fault grav | Serious foul play |
| `P_VIOLENT_CONDUCT` | Violent conduct | Violență | Violent conduct |
| `P_DOGSO_HAND_DELIBERATE` | DOGSO deliberate hand | DOGSO mână deliberată | DOGSO by a deliberate handball, except a goalkeeper inside their own penalty area |
| `P_DOGSO_OFFENCE` | DOGSO by an offence | DOGSO prin fault | DOGSO by an offence punishable by a free kick, outside the caution exceptions in section 6.3 |
| `P_DOGSO_HAND_OUTSIDE` | DOGSO hand outside | DOGSO mână, afară | DOGSO by a non-deliberate handball outside the offender’s own penalty area |
| `P_BITING_SPITTING` | Biting or spitting | Mușcătură sau scuipat | Biting or spitting at someone |
| `P_OFFENSIVE` | Offensive language | Limbaj ofensator | Offensive, insulting, or abusive language and/or action |
| `P_ENTER_VOR` | Video room | Camera video | Entering the video operation room |

### 6.3 FORREF subcategories under `P_UNSPORTING`

These are report details. Each one is still an unsporting-behaviour caution. The first yellow page can submit `P_UNSPORTING` without one of these.

| Code | Glass EN | Glass RO | Law 12 circumstance |
| --- | --- | --- | --- |
| `P_UB_RECKLESS` | Reckless challenge | Intrare nesăbuită | A direct free-kick offence committed in a reckless manner. Careless contact has no caution code. Excessive force is `P_SERIOUS_FOUL` or `P_VIOLENT_CONDUCT`. |
| `P_UB_SPA` | Stops an attack | Oprește atacul | An offence that interferes with or stops a promising attack, except a penalty awarded for an attempt to play the ball or a challenge for the ball. |
| `P_UB_SIMULATION` | Simulation | Simulare | Attempting to deceive the referee, including feigning injury or pretending to have been fouled. |
| `P_UB_DOGSO_CHALLENGE` | DOGSO, played ball | DOGSO, a jucat | Inside the offender’s penalty area, DOGSO by an attempt to play the ball or a challenge for the ball, punished with a penalty, is a caution. |
| `P_UB_DOGSO_HAND` | DOGSO hand, penalty | DOGSO mână, penalty | DOGSO by a non-deliberate handball punished with a penalty is a caution. |
| `P_UB_HAND_SPA` | Hand stops attack | Mâna oprește atacul | Handball that interferes with or stops a promising attack, except a penalty for a non-deliberate handball. |
| `P_UB_HAND_SCORE` | Hand towards goal | Mână spre poartă | Handball in an attempt to score, successful or not, or an unsuccessful attempt to prevent a goal. |

`P_UB_DOGSO_CHALLENGE` and `P_UB_DOGSO_HAND` are cautions. They are absent from the direct-red pages. `P_DOGSO_HAND_DELIBERATE` and `P_DOGSO_HAND_OUTSIDE` are send-offs. A non-deliberate handball that Law 12 does not caution and does not send off has no code. The watch does not offer one.

Other unsporting circumstances in the same Law (changing places with the goalkeeper, unauthorised marks, the deliberate trick to the goalkeeper, verbal distraction, a cautionable celebration, lack of respect for the game) submit as `P_UNSPORTING` until a later vocabulary version adds detail codes.

### 6.4 Team-official caution categories

Legal for a yellow whose subject is a team official. The Law says the headings include, and are not limited to, these. This version covers the named headings and adds no extra official offence.

| Code | Glass EN | Glass RO | Law 12 heading |
| --- | --- | --- | --- |
| `O_TECHNICAL_AREA` | Left the area | A părăsit zona | Clearly or persistently not respecting the technical area |
| `O_DELAY_OWN` | Delayed own restart | Reia târziu | Delaying the restart of play by their team |
| `O_OPPOSING_AREA` | Other technical area | Cealaltă zonă | Deliberately entering the opposing technical area in a non-confrontational way |
| `O_DISSENT` | Dissent | Contestație | Dissent by word or action |
| `O_ENTER_RRA` | Review area | Zona de review | Entering the referee review area |
| `O_CARD_GESTURE` | Card gesture | Gest pentru cartonaș | Excessively or persistently gesturing for a card |
| `O_REVIEW_SIGNAL` | Review signal | Semnal review | Excessively showing the review signal |
| `O_PROVOCATIVE` | Provocative act | Gest provocator | A provocative or inflammatory act |
| `O_PERSISTENT` | Persistent behaviour | Comportament repetat | Persistent unacceptable behaviour |
| `O_RESPECT` | Lack of respect | Lipsă de respect | Showing a lack of respect for the game |

Bottles kicked in dissent, and sarcastic clapping, are examples of `O_DISSENT`. They are not extra codes.

### 6.5 Team-official direct send-off categories

Legal for a direct red whose subject is a team official.

| Code | Glass EN | Glass RO | Law 12 heading |
| --- | --- | --- | --- |
| `O_DELAY_OPPONENT` | Delayed opponents | Întârzie adversarul | Delaying the restart of play by the opposing team |
| `O_LEAVE_TA` | Left to confront | Ieșire pentru confrontare | Deliberately leaving the technical area to dissent, remonstrate, or act provocatively |
| `O_OPPOSING_AGGRESSIVE` | Aggressive entry | Intrare agresivă | Entering the opposing technical area in an aggressive or confrontational manner |
| `O_THROW_OBJECT` | Threw an object | A aruncat un obiect | Deliberately throwing or kicking an object onto the field |
| `O_ENTER_FIELD` | Entered the field | A intrat pe teren | Entering the field to confront a match official or to interfere with play, an opponent, or an official |
| `O_ENTER_VOR` | Video room | Camera video | Entering the video operation room |
| `O_PHYSICAL` | Physical conduct | Comportament fizic | Physical or aggressive behaviour, including spitting or biting |
| `O_OFFENSIVE` | Offensive language | Limbaj ofensator | Offensive, insulting, or abusive language and/or action |
| `O_EQUIPMENT` | Unauthorised equipment | Echipament neautorizat | Unauthorised electronic or communication equipment, or inappropriate behaviour from using it |
| `O_VIOLENT_CONDUCT` | Violent conduct | Violență | Violent conduct |

### 6.6 Annotation alignment

`annotate(recordId, reason)` is the controlled completion of a sanction whose `read().reasons` row is `pending`. The reason object is `{ code, catalogueVersion }` with `catalogueVersion` equal to `forref.law12-report.v1`. The code’s catalogue row must match the sanction type and the subject kind.

| Call | Result |
| --- | --- |
| First `annotate` of a legal code on a pending sanction | `Confirmed`. The sanction bytes stay as they were. `read().reasons` for that record becomes `recorded`. |
| The same code and version again | `ValidReplay`. |
| A code or version the catalogue rejects | `Refused` with `reason-incompatible`. A pending row stays pending. |
| A different code after one is `recorded` | `Refused` with `reason-conflict`. The recorded code stays. |
| A subcategory whose `parentCode` is the recorded code | `Refused` with `reason-refinement-blocked`. The recorded code stays. |

A category chosen at submit is already `recorded` after `Confirmed`. A later subcategory is a different code, so `annotate` refuses it. The detail screen is only the pre-submit choice of which single code to store. The completion screen is offered only while the row is `pending`, and it submits one code. There is no editor that replaces a recorded code.

A reason passed to `submit` is stored with that submission and becomes the `recorded` row when the receipt is proven. `REASON LATER` passes `reason: null`. While the submission is still pending, `read().pending.reasonState.status` is `selected` when a code was included and `pending` when it was null.

## 7. AR-29 — Score

`read().score` is the only score the glass paints. The page keeps no score variable and does not read the journal or the witness.

| `read().score.kind` | Team controls |
| --- | --- |
| `KnownScore` | The integer in `goalsByTeam` for that canonical team id, with the controlled-test label |
| `ScoreUnavailable` | The existing no-score words. No digits, including digits from an earlier read |
| `ScoreConflicted` | The existing conflict words. No digits |

`read()` returns `ScoreUnavailable` while `pending` is set or the history cannot be proved, unless the underlying score is `ScoreConflicted`. That withhold covers a goal, a yellow, a red, and a substitution. A non-goal whose outcome is unknown does not leave the previous `KnownScore` on screen.

Both `captureStorageCertified` and `authoritativeCaptureAdmitted` are false on every application result. The controlled preview is labeled `Controlled` / `Controlat`. The official-score word stays off while either flag is false.

The controlled 0–0 appears after the fixture host has submitted `MATCH_STARTED` and `PERIOD_STARTED` through this boundary. Those two commands are fixture prerequisites inside the gated host. They are not operational START GAME and not MATCH READY. An empty history stays `ScoreUnavailable`.

| Fixture step | `read().score` |
| --- | --- |
| Both start facts, no goals | `KnownScore` 0 and 0 |
| Confirmed HOME goal | `KnownScore` 1 and 0 |
| Confirmed AWAY goal | `KnownScore` 1 and 1 |
| Restart, then `read()` | The same `KnownScore` |
| Any submission still pending, or `OutcomeUnknown` | `ScoreUnavailable`, or `ScoreConflicted` when that is what `read()` returns |

`ValidReplay` of a goal does not add a goal. Phase stays at y=70 and time at y=108 on the test surface. The test surface uses a fixed fixture phase label and a fixed `00:00` slot. It does not call the match clock.

## 8. Application methods

Import path for the host: `openControlledWatchCapture(options)` from `apps/forref_watch_zepp/utils/controlled_watch_capture.js`. Pages import the host in section 16, which owns `options` and the files.

`createDraft(command)` returns `{ matchId, captureIntentId, command }` or `Refused`. The intent id exists. Nothing is written. Dropping the object leaves nothing for `recover()`. The same draft object is reused for a repeated tap and for `OutcomeUnknown`.

Mutation and lookup statuses are `Confirmed`, `ValidReplay`, `Refused`, and `OutcomeUnknown`. Each carries `matchId`, a reason string, and both admission flags false. `Confirmed` and `ValidReplay` also carry the ids that apply: `recordId`, `observationId`, or `captureIntentId`.

| Status | Meaning on the glass |
| --- | --- |
| `Confirmed` | The controlled write and its witnesses were read back. A sporting `submit` shows `Controlled record`. An `observe` shows `Observation retained`. |
| `ValidReplay` | The same operation was already verified. No additional sporting record and no additional observation. |
| `Refused` | The operation was rejected. The verified score and discipline stay as the following `read()` reports them. |
| `OutcomeUnknown` | The bytes do not prove the outcome. The original draft is kept. The glass shows `Outcome unknown`. |

`read()` returns `version`, `matchId`, `score`, `discipline`, `observations`, `pending`, `recovery` (`ready`, `outcome-unknown`, or `closed`), `reason`, `teams`, `confirmedCaptures`, `reasons`, and both flags false. The consumer does not need raw Match Records.

## 9. Screen-to-contract map

| Screen | Calls | Status the glass uses |
| --- | --- | --- |
| Test Live | `read()` | Paint `score` exactly. `recovery: outcome-unknown` and a non-null `pending` keep the recovery row. `discipline.status` and `observations` stay visible together. |
| Open a capture | `createDraft(command)` once | The returned draft. `Refused` leaves the list and writes nothing. |
| Goal confirm | `submit(draft)` with `{ type: "GOAL", teamId }` | `Confirmed` or `ValidReplay`: controlled record, then `read()`. `Refused`: the refusal. `OutcomeUnknown`: keep that draft. |
| Yellow or direct red | `resolveSubject({ kind, id })` then `submit(draft)` | `bound` supplies the team. `unresolved` or `ambiguous` does not submit a sporting command. `reason` is `{ code, catalogueVersion }` or `null`. Direct red uses `pathway: "DIRECT"`. |
| Reason later | `submit` with `reason: null` | After `Confirmed`, `read().reasons` for that `recordId` is `pending`. |
| Reason completion | `annotate(recordId, reason)` | Only when that reasons row is `pending`. `Confirmed` or `ValidReplay` for the same code. `Refused` / `reason-conflict` leaves the stored value. |
| Unlisted shirt or unfinished substitution | `createDraft(observation)` then `observe(draft)` | `Confirmed` is observation retained, with `observationId`. It is not a sporting record. `ValidReplay` repeats that observation. |
| Reconcile | `resolveSubject` for the real id, `createDraft(sporting command)`, `reconcile(observationId, draft)` | `Confirmed` links the observation to `recordId`. The same draft replays. A new draft for that observation is `Refused`. A selected reason that disagrees with the observation reason is `Refused` / `observation-reason-conflict`. |
| Second-caution offer | `read().discipline.standingCautions` | The offer is shown only for a row with `pendingSendOff: true`. The glass uses that row’s `firstCautionRecordId` and `secondCautionRecordId`. |
| Second-caution confirm | `createDraft` then `submit` | `pathway: "SECOND_CAUTION"`, those two ids, `reason: null`. No direct-red code. |
| Substitution | `submit` with `teamId`, `outgoingId`, `incomingId` | Both ids come from `resolveSubject` `bound` on `PARTICIPANT` and the same team. |
| Restart | `read()`, then `submission(captureIntentId)` or `recover()` | `recover()` resumes the one witnessed pending submission. `submission` returns `ValidReplay` when that intent is already verified, `OutcomeUnknown` while it is unresolved, and `Refused` / `submission-absent` when the verified ledger has no such intent. |

### 9.1 Capability status

| Capability | Status |
| --- | --- |
| `createDraft`, `submit`, `read`, `submission`, `recover`, `resolveSubject`, `observe`, `reconcile`, `annotate` | AVAILABLE for the controlled fixture |
| Statuses `Confirmed`, `ValidReplay`, `Refused`, `OutcomeUnknown` | AVAILABLE |
| `KnownScore`, `ScoreUnavailable`, `ScoreConflicted`, and score withholding while a submission is pending | AVAILABLE |
| Disciplinary `pendingSendOff` and the two caution record ids | AVAILABLE on `read().discipline` |
| Flat catalogue check (`code`, `sanction`, `subjectKinds`) | AVAILABLE. The Law 12 code set in section 6 is PROVISIONAL until the founder freezes it |
| Production annotation, official reconciliation, roster transfer, Zepp D1, operational capture | BLOCKED, as stated by the capture contract |
| Page access to the journal, witness, ledger, or frontier | BLOCKED |
| Official success while either admission flag is false | BLOCKED |

`local-record-verified` remains an internal memory result. `openControlledWatchCapture` maps a verified write to `Confirmed` and an exact replay to `ValidReplay` before the page sees it. The page does not branch on the internal name.

## 10. AR-30 — Observations

An observation command is a closed object:

| Field | Sanction | Substitution |
| --- | --- | --- |
| `type` | `YELLOW_CARD` or `SEND_OFF` | `SUBSTITUTION` |
| `teamId` | Canonical team id | Canonical team id |
| `subjectKind` | `PARTICIPANT` or `TEAM_OFFICIAL` | `PARTICIPANT` |
| `labels` | `{ subject }` shirt or description | `{ outgoing, incoming }` |
| `temporalEvidence` | `{ trust: "unavailable", refs: [] }` on this watch. The boundary has no trusted clock | Same |
| `reason` | `null` or one catalogue reason | `null` |
| Extra | `pathway` of `DIRECT`, `SECOND_CAUTION`, or `unresolved` on a send-off | `completion` of `prepared`, `completed`, or `unresolved` |

`resolveSubject({ kind: "PARTICIPANT", id: "10" })` returns `{ status: "unresolved" }`. The shirt stays in `labels`. A bound teammate keeps `{ status: "bound", teamId }` and that id is the one reconciliation may submit. A substitution with one side unresolved is one observation. A bound side is `knownParticipants.outgoingId` or `knownParticipants.incomingId`; the unresolved side is `null`. A bound sanction subject is `knownSubject`. The property is omitted when neither side is verified. Reconciliation must repeat every non-null known id. `submit` of a completed `SUBSTITUTION` requires two bound participant ids.

`observe` `Confirmed` and sporting `submit` `Confirmed` use different lines: `Observation retained` / `Observație reținută` and `Controlled record` / `Înregistrare controlată`. While any observation is not `reconciled`, `read().discipline.status` is `unavailable` and `pendingSendOff` is false. The observation rows stay on the recovery list. The standing rows may still be present as partial evidence. The offer in section 11 waits for `pendingSendOff: true`.

Reconciliation submits a sporting command of the same type and team. For a sanction it also matches `subjectKind` and a pathway that the observation already set to `DIRECT` or `SECOND_CAUTION`. Pathway `unresolved` accepts the pathway on the sporting command. The operator supplies the identity through `resolveSubject`. When the observation already has a reason, the sporting command either omits a conflicting reason or repeats that reason. The link states are `unresolved`, `pending`, and `reconciled`.

## 11. AR-31 — Second caution

The offer `Confirm send-off` / `Confirmă eliminarea` is rendered from a `standingCautions` row with `pendingSendOff: true`. The row already carries `standingCount`, `standingCautionRecordIds`, `firstCautionRecordId`, and `secondCautionRecordId`. The confirm command is:

```text
type: SEND_OFF
pathway: SECOND_CAUTION
subject: that row’s subject
reason: null
firstCautionRecordId: the row’s first id
secondCautionRecordId: the row’s second id
```

One `createDraft` of that command, then `submit`. The boundary builds the send-off. The page does not create a red record, a second intent, or a `DIRECT` command, and it does not attach a direct-red catalogue code. `reason: null` can leave a generic `read().reasons` row `pending`. The completion screen skips every `SECOND_CAUTION` send-off record. The page does not call `annotate` for it.

After `Confirmed`, a fresh `read()` has `pendingSendOff: false` for that subject. `submit` of the same draft returns `ValidReplay`. `createDraft` of a new command for the same pair returns `Refused` once the caution surface is closed. The offer is not shown again.

`pendingSendOff` is also false while an observation is unresolved or a submission is pending. The recovery row for that pending intent, and the observation rows, stay visible. Restart shows the offer again when `read()` still reports `pendingSendOff: true`. An unresolved send-off intent is resumed with `recover()` or `submit` of the original draft. `submission(captureIntentId)` is `OutcomeUnknown` until that intent is verified.

## 12. Drafts and recovery

| Moment | What exists | Glass |
| --- | --- | --- |
| `createDraft` returned | Intent id in memory only | The capture screen. Back drops the object. |
| `submit` or `observe` returned `OutcomeUnknown` | The same draft. Treat the write as possible. | `Outcome unknown`. Retry uses that draft, or `recover()` after restart. |
| `submit` returned `Refused` | No new record from that attempt | The short refusal. A new sanction is a new `createDraft`. |
| `submit` returned `Confirmed` or `ValidReplay` | The controlled record or the replay of it | `Controlled record` once. |
| `observe` returned `Confirmed` or `ValidReplay` | The observation | `Observation retained`. |
| Another command while one submission is pending | The pending intent | `submit` of a different intent returns `OutcomeUnknown` with `pending-submission`. The other draft waits. |

`recover()` with no witnessed submission returns `Refused` / `no-pending-submission`. `read()` does not commit a draft.

## 13. UI state machine

```text
TestLive
  read() paints score, recovery, observations, and pendingSendOff
  team control -> Event
Event
  GOAL -> createDraft(GOAL) -> GoalConfirm
  YELLOW, RED, or SUB -> PlayerList
PlayerList
  resolveSubject bound -> ReasonPage or the substitution pick
  TEAM OFFICIALS -> OfficialList
  NUMBER NOT LISTED -> ShirtEntry
ShirtEntry or an unresolved substitution side
  createDraft(observation) -> observe -> ObservationHeld
GoalConfirm or ReasonPage
  submit(same draft) -> Confirmed | ValidReplay | Refused | OutcomeUnknown
ObservationHeld
  reconcile when a bound subject exists
  otherwise the row stays reconciliation pending
SecondCautionOffer
  only when pendingSendOff is true
  createDraft(SECOND_CAUTION) -> submit(same draft)
ReasonCompletion
  only when reasons[recordId] is pending and the record is not a SECOND_CAUTION send-off
  annotate once
  a recorded reason is not offered again
OutcomeUnknown
  keep the draft
  recover() or submit(same draft) after restart
```

RED from Event is pathway `DIRECT`. The second-caution offer is a Live row fed by `read()`, not a mode of that RED button.

## 14. Error handling

| Condition | Glass | Boundary |
| --- | --- | --- |
| `resolveSubject` unresolved or ambiguous | Number-not-listed flow | `observe`, not `submit` |
| Same participant out and in | Incoming row omitted | `submit` would be `Refused` |
| Player code on an official, or a yellow code on a send-off | Row omitted | `Refused` / `reason-incompatible` |
| `REASON LATER` | Reason line `pending` after `Confirmed` | `reason: null` |
| Recorded reason, then a different code | Recorded label stays | `annotate` `Refused` / `reason-conflict` |
| `OutcomeUnknown` | `Outcome unknown`, score from the next `read()` | Same draft |
| `Refused` | Short refusal | No replacement intent |
| `ValidReplay` | Existing controlled record or observation | No second record |
| Pending submission of any type | No numerals | `read().score` is `ScoreUnavailable` unless it is `ScoreConflicted` |
| Either admission flag false | Controlled line only | Official success word stays off |

## 15. Localization

Keys for `apps/forref_watch_zepp/utils/text.js`, both `EN` and `RO`, when MCE-001C adds them. Catalogue glass labels stay section 6.

| Key | English | Romanian |
| --- | --- | --- |
| `reasonLater` | Reason later | Motiv ulterior |
| `reasonPending` | Reason pending | Motiv în așteptare |
| `teamOfficials` | Team officials | Oficiali |
| `numberNotListed` | Number not listed | Număr nelistat |
| `unsportingDetail` | Unsporting detail | Detaliu nesportiv |
| `reasonMore` | More | Mai mult |
| `outPlayer` | Out | Iese |
| `inPlayer` | In | Intră |
| `goalConfirm` | Confirm goal | Confirmă golul |
| `confirmSendOff` | Confirm send-off | Confirmă eliminarea |
| `controlledRecord` | Controlled record | Înregistrare controlată |
| `observationRetained` | Observation retained | Observație reținută |
| `scoreUncertain` | Score uncertain | Scor incert |
| `outcomeUnknown` | Outcome unknown | Rezultat necunoscut |
| `reconciliationPending` | Reconciliation pending | Reconciliere în așteptare |
| `controlledPreview` | Controlled test | Test controlat |
| `captureTestOff` | Capture test off | Test captură oprit |
| `captureTestOn` | Capture test on | Test captură pornit |

`controlledRecord` follows sporting `Confirmed` and `ValidReplay`. `observationRetained` follows `observe` `Confirmed` and `ValidReplay`. The official success word is a separate key and is painted only when both admission flags are true.

## 16. MCE-001C implementation plan

MCE-001C is a development-only Watch Match Memory test. It is not operational Live, not the clock, and not official capture. The order below is the implementation order.

### 16.1 Host and isolation

| Item | Value |
| --- | --- |
| Fixture match id | `forref-controlled-capture-fixture` |
| Operational registry | `forref_watch_match_registry_v1.txt`, read only to refuse a collision. The host does not write it. |
| Fixture registry | `forref_watch_controlled_capture_fixture_registry_v1.txt`, read by the host’s resolver dependencies and not by `page/gt/select` |
| Capture files | `forref_watch_controlled_capture_v1.forref-controlled-capture-fixture.*`, created by the boundary |
| Bindings | Fixture rows `{ matchId, subjectKind, subjectId, teamId }` using opaque ids. Shirt text is a label, never `subjectId`. |
| Gate file | `data://forref_controlled_capture_v1.txt` containing `controlled`, written by the settings row on tap and read back. Default closed. |

The host module is `apps/forref_watch_zepp/utils/controlled_capture_host.js`. `openControlledCaptureHost(fs)` returns the port only when the gate reads `controlled`, the operational registry is readable, and neither the fixture match id nor the fixture team ids collide with it. The host claims one owner token, read back from its owner file, and constructs one `openControlledWatchCapture` port. A second call in the same process returns that port. It passes `controlled: true` and `exclusiveWriter: true` together with that ownership. The catalogue argument is the imported `LAW12_REPORT_CATALOGUE`. It also passes `allocateIntentId`, `fixtureRecordedAt`, the fixture bindings, and resolver dependencies aimed at the fixture registry. The activated Match B id, and every other id in the operational registry, is never passed as `matchId`. An unreadable collision check refuses before any fixture write. Existing fixture history is opened, not reseeded.

Pages call `createDraft`, `submit`, `read`, `submission`, `recover`, `resolveSubject`, `observe`, `reconcile`, and `annotate` on that host. They do not import `controlled_match_memory.js`, `controlled_capture_ledger.js`, or the journal, witness, ledger, or frontier paths.

### 16.2 Route

One new route, `page/gt/capture-test/index.page`, registered in `app.json` in C1. Settings keeps nine rows on the first screen, which is the Bip 6 stack limit. `settings-capture-test` is on that screen. The row is `captureTestOff` until the tap writes the gate and the read-back is `controlled`, then it pushes the route. Neutral and the on-screen Back move to `settings-more`. Operational `page/gt/live`, `event`, `player`, and `review` stay on their current routes. The test page holds its own screen state. It does not call `match_clock.js`.

The preview that contains this row is version name `1.0.38`, version code `38`, `BUILD_NAME` `capture-038`, description `FORREF CAPTURE 038`. `BUILD_REV` is the functional commit of that slice. This documentation revision does not change `app.json` or `build_stamp.js`.

### 16.3 Slices

| Slice | Behavior | Acceptance |
| --- | --- | --- |
| C1 | Gate, host, fixture start, controlled 0–0 | Gate closed: the row does not open the port. Gate on: `submit` of `MATCH_STARTED` then `PERIOD_STARTED` returns `Confirmed`, and `read().score` is `KnownScore` 0–0. Operational registry bytes are unchanged. Both flags are false. The glass says `Controlled test`. |
| C2 | Goal and reconstructed score | HOME then AWAY through `createDraft` and `submit`. `read()` is 1–0, then 1–1. The same draft returns `ValidReplay` and the totals stay. `OutcomeUnknown` keeps the draft and `read().score` has no numerals. A new process `read()` reconstructs the digits. |
| C3 | Yellow and direct red | A listed participant yellow with a `YELLOW_CARD` code returns `Confirmed` and `reasons` `recorded`. `REASON LATER` returns `reasons` `pending`. A direct red uses `pathway: "DIRECT"` and a `SEND_OFF` code. A yellow code on a send-off, or a player-only code on an official, returns `Refused`. |
| C4 | Completion and observations | `annotate` on an eligible pending row: `Confirmed`, then `ValidReplay`, then `Refused` / `reason-refinement-blocked` or `reason-conflict` for another code. A `SECOND_CAUTION` record is not eligible. `observe` of shirt `10` returns `Confirmed` with `observationId`, keeps a bound teammate in `knownParticipants` or `knownSubject`, and `resolveSubject({ kind: "PARTICIPANT", id: "10" })` is `unresolved`. `reconcile` with the same known id returns sporting `Confirmed`. A command that replaces a known id returns `Refused`. |
| C5 | Second caution and substitution | Two confirmed yellows, then a fresh `read()`, show `pendingSendOff: true` and `sendOffs` empty. Confirm uses the row’s two ids, `pathway: "SECOND_CAUTION"`, and `reason: null`. After `Confirmed`, `pendingSendOff` is false. The same draft is `ValidReplay`. A new draft of that pair is `Refused`. A substitution of two bound ids returns `Confirmed` and leaves the score unchanged. One unlisted side uses `observe` and does not `submit`. |
| C6 | Restart and diagnostics | `recover()` or `submit` of the original draft finishes an `OutcomeUnknown` intent. `submission(id)` is `ValidReplay` afterwards and `Refused` for an id that was only drafted. The diagnostics block on the test page prints, from `read()` and the result objects only: intent id, record id, `confirmedCaptures.length`, score kind and totals, each reason status, each observation reconciliation, `pendingSendOff`, and `recovery`. The host logs `FORREF_CAPTURE elapsedMs=` from the call to the returned status. |

Node tests live in `apps/forref_watch_zepp/test/controlled_capture_host.test.js` and `apps/forref_watch_zepp/test/capture_test_page.test.js`. The page test drives `session.click`, the same callback the page binds, and also asserts the page source does not import the memory, ledger, journal, witness, frontier, or clock modules. Catalogue rows are the imported `LAW12_REPORT_CATALOGUE`. Presentation order is checked against that export.

### 16.4 Hardware protocol

**LOCAL GATE REQUIRED.** This revision issues no package. The hardware slice installs the `1.0.38` / `capture-038` Bip 6 preview from the Zepp QR. The founder does not edit source and does not copy files into the watch sandbox.

1. Install the preview over the previous package. Version code 38 is what replaces 1.0.37.
2. Open Settings. The capture-test row is on the first settings screen and reads off. Tap it. The row writes `data://forref_controlled_capture_v1.txt` with `controlled`, reads it back, and opens the test page. Neutral is under More. The hardware Back key still leaves Settings.
3. Open the test page. Phase and the fixed time stay above the score. The score is controlled 0–0.
4. Confirm a home goal, then an away goal. The score is 1–0, then 1–1, each with `Controlled record`.
5. Leave the app and open it again. The test page shows the reconstructed score. The same goal is not offered for a second confirm.
6. Record a yellow with Reason later. The reason line is `Reason pending`. Complete it with one code. A second, different code stays on `Refused` and the first label remains.
7. Record shirt 10. The line is `Observation retained` and `Reconciliation pending`. The shirt is not a player id. Reconcile it to a fixture participant. The line becomes the controlled sanction.
8. Record two yellows for one fixture participant. The send-off offer shows the two record ids. Confirm once. The offer is gone after restart. A direct-red reason is not attached by that confirm.
9. Open diagnostics. Check the intent ids, the capture count, the score, the pending or recorded reasons, the observation state, the second-caution flag, and the `FORREF_CAPTURE elapsedMs` line.
10. Open the operational match list. The activated Match B admission and its files are unchanged. The fixture id is not in that list.

Force-close and power-loss rows from the capture contract’s AR-27 stay on that contract. The watch protocol above is the part the founder can run from the installed preview. Measurements are reported against the contract’s proposed targets. They are not a D1 certificate.

## 17. Stop line

Operational navigation, the clock, and the accepted PR #103 files stay as they are. MCE-001C implements section 16 on the integration branch as a gated capture test. It does not cut over Live Match and it does not merge.
