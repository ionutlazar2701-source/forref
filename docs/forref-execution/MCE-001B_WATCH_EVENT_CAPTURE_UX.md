# MCE-001B-R — Watch event capture and Match Memory integration

**Documentation only.** This revision replaces the MCE-001B draft on the same file. UX baseline `0dc114bcdae4f80e1091da6536755ea03ec3e28e` (PR #102). Codex reference `dc8eb632de9a3707c2e92c29cbefdf5a50ae1567` (PR #103), conditionally accepted. Codex is correcting the application capture and recovery contracts under MCE-001A-R.

This file is not Match Memory authority. It does not change watch navigation, pages, the clock, or any writer. It does not modify the PR #103 port, fixtures, or architecture review. Pages do not call `openControlledWatchMatchMemory`. Codex owns canonical record construction, identity allocation, sequence, commit, and recovery. This specification does not add a score variable or a second score model.

No MATCH READY. No official START GAME. No D1 bypass. MCE-001C stays blocked until this PR and the corrected MCE-001A-R PR both pass Joint Architecture Review.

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

Phase and time keep the mode A coordinates and type sizes above. A controlled score, a conflict, an unavailable score, and an unresolved goal all use the team controls or the 16 px detail slot. They do not move the phase line or the time. Event, player, reason, and recovery screens do not draw a second clock. The title carries the sanction and the team display name.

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

TEAM → YELLOW → player → a Law 12 category or REASON LATER. The first reason page is REASON LATER, Unsporting, Dissent, Delaying restart, MORE, BACK. REASON LATER is row 1. Choosing a category submits that category. MORE reaches persistent offences, required distance, leaving or entering the field, the review area, the review signal, and Unsporting detail.

### 5.5 Direct red

TEAM → RED → player → one direct-send-off category, or REASON LATER. The first page is REASON LATER, Serious foul, Violent conduct, DOGSO deliberate hand, MORE, BACK. MORE reaches DOGSO by an offence, DOGSO hand outside the area, biting or spitting, offensive language, and the video room. The caution exceptions in section 6.3 are absent from these pages.

### 5.6 Substitution

TEAM → SUB → outgoing player → incoming player. The incoming list omits the outgoing id. A confirmed substitution requires two ids. NUMBER NOT LISTED on either side keeps the whole substitution as one unresolved observation.

### 5.7 Team officials

From the player list, TEAM OFFICIALS → one official → the official catalogue for that sanction. The official yellow and official direct-red catalogues are separate from the player catalogues. Official yellow page 1 is REASON LATER, Dissent, Left the area, Delayed own restart, MORE, BACK. Official direct-red page 1 is REASON LATER, Violent conduct, Physical conduct, Offensive language, MORE, BACK.

## 6. AR-19 — Provisional reason catalogue

Vocabulary id: `forref.law12-report.v1`. Governing text: IFAB Laws of the Game 2026/27, Law 12, effective 1 July 2026. The lists below were checked against that edition’s caution headings, the unsporting-behaviour circumstances, the sending-off offences, the DOGSO paragraphs, and the team-official caution and sending-off headings.

The catalogue is provisional until the founder freezes the codes. A frozen code keeps its meaning for this version. A later Laws edition that changes an offence gets a new vocabulary id. A code is not reused for a different meaning. Labels may change. Both languages ship together. English is the fallback.

A **category** is an IFAB offence heading. A **subcategory** is a FORREF reporting detail under one category. The glass can submit the category alone. The detail screen is optional. Subcategory codes are valid only under the parent named here. Player screens offer `P_` codes. Official screens offer `O_` codes.

`SECOND_CAUTION` is a `SendOffPathway`. It is not a row in these tables. Receiving a second caution is how the offer in section 10 starts. The referee still confirms the send-off.

### 6.1 Player caution categories

Legal for a yellow whose subject is a participant. Substitutes and substituted players, when the roster says so, are offered `P_DELAY_RESTART`, `P_DISSENT`, `P_ENTER`, `P_UNSPORTING`, `P_ENTER_RRA`, and `P_REVIEW_SIGNAL`. `P_LEAVE`, `P_DISTANCE`, and `P_PERSISTENT` stay on the on-field player list. The PR #103 bindings carry no situation, so this filter waits on roster situation (section 13).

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

### 6.6 Requirements for the Codex annotation contract

When Codex adds reason storage, the contract needs these facts:

- Vocabulary id `forref.law12-report.v1` and the category code.
- The subcategory code only together with its parent.
- The sanction record id the annotation completes. Completion targets that record.
- Player codes on a participant sanction, official codes on an official sanction.
- No reason field inside `v1-yellow-card`, `v2-yellow-card`, or `v1-send-off`. PR #103 already rejects a yellow payload that carries `reason`.
- A pending sanction has no annotation row. The UI does not invent a parallel store for one.

## 7. Score integration

Live reads score from the application boundary. It does not read the controlled journal or the witness file. It does not keep a mutable score variable. The boundary’s score uses the PR #103 vocabulary:

| Kind | What Live paints on the team controls |
| --- | --- |
| `KnownScore` | The integer in `goalsByTeam` for that provisioned team id, and only in the controlled preview of section 7.1 |
| `ScoreUnavailable` | The existing no-score words. No digits |
| `ScoreConflicted` | The existing conflict words. No digits |

`KnownScore` from the controlled port is a fixture score. Every result from that port carries `captureStorageCertified: false` and `authoritativeCaptureAdmitted: false`. The preview copy says the score is controlled. The official-score word stays off while either flag is false.

Empty history and a match start without the period start are `ScoreUnavailable`. The port paints 0–0 only after both start facts. A goal whose submission is outcome unknown withholds proven digits, including the previous `KnownScore` (section 11).

### 7.1 Development-only Live preview

This preview is specified for a later slice. It is not built here, and this revision issues no Bip 6 package. The slice may run only while the application boundary reports the controlled port’s read for the selected match. Suggested glass line: `Controlled` / `Controlat`.

The sequence is the one proved by the PR #103 test `A45 / B35 / C30 histories, replay, restart, and sealed score progression` on match A:

| Step | Boundary read | Team controls |
| --- | --- | --- |
| Verified start fixture, both start facts, no goals | `KnownScore` 0 and 0 | 0–0, labeled controlled |
| HOME goal verified on that history | `KnownScore` 1 and 0 | 1–0, labeled controlled |
| AWAY goal verified on that history | `KnownScore` 1 and 1 | 1–1, labeled controlled |
| Process restart, same files | The same `KnownScore` | The reconstructed digits, labeled controlled |
| A goal submission whose outcome is unknown | The boundary withholds proven digits | `Score uncertain` / `Scor incert` |

Replay of an already verified goal keeps the reconstructed score and does not add a goal. Phase stays at y=70 and time at y=108.

## 8. Capture boundary

Pages call the application boundary. They do not call `append` or `read` on `openControlledWatchMatchMemory`. Codex allocates the capture intent id, the record id, and the origin sequence. Reopening a page reuses the intent the boundary already holds.

The boundary result the screens need:

| UI state | Meaning on screen | Official success word |
| --- | --- | --- |
| Confirmed, controlled | `Controlled record` / `Înregistrare controlată` after `local-record-verified` | Off. Both flags are false on every current port result |
| Replay | The same controlled record, shown once | Off |
| Definitive refusal | The short refusal. The draft is closed | Off |
| Outcome unknown | `Outcome unknown` / `Rezultat necunoscut`. The same intent stays recoverable | Off |
| Official confirmation | The official success word | On only when the boundary reports `authoritativeCaptureAdmitted` and `captureStorageCertified` both true |

A controlled test success and an official Match Record confirmation are different lines. The official line is defined so a later certified boundary can use it. PR #103 hard-codes both flags false, including on `local-record-verified`. Until a result arrives with both flags true, the watch keeps the controlled line.

## 9. PD-01 — Reason pending

REASON LATER is row 1 of the first yellow page and of the first direct-red page, for players and for officials. The row submits an otherwise valid sanction. The reason line on the controlled confirmation is `Reason pending` / `Motiv în așteptare`.

Later completion, once the annotation contract exists:

1. Live shows the pending sanction in the recovery line when the 16 px slot fits. Otherwise the sanction remains on the recovery list reached from that same Live session.
2. The completion screen shows the team, the subject label, the sanction, and `Reason pending`.
3. The referee picks one legal category, and optionally one subcategory of that category.
4. Submit asks the boundary to attach the annotation to the original sanction record id.
5. The reason line changes when the boundary confirms that annotation.

The completion does not create another yellow, red, or substitution. This revision does not implement annotation persistence. The write is blocked in section 13.

## 10. PD-02 — Unresolved participant observation

NUMBER NOT LISTED opens a short shirt entry. The observation holds:

- the provisioned team id
- the shirt text the referee entered
- the sanction, or the substitution side (`out` or `in`)
- any further descriptive text the referee enters on that screen
- the state `reconciliation-pending`

The glass line is `Reconciliation pending` / `Reconciliere în așteptare`. The observation is not a confirmed sporting record and it is not a controlled Match Record. Shirt text is not sent as `participantId`. PR #103 rejects a yellow whose participant id is the shirt `"10"`.

A substitution with either side unresolved is one observation. The resolved side keeps its provisioned id inside the observation. The boundary does not receive a `v1-substitution` until both ids exist. Codex allocates the observation id when the observation contract is accepted. Until then the watch specifies the screen and does not invent a file for it.

Live keeps unresolved observations on the recovery list. A restart shows them again when the accepted contract retained them. A restart before that contract exists shows no fabricated record and no fabricated identity.

## 11. AR-20 — Second caution

After the trusted disciplinary projection reports two standing cautions for the same subject and the same accounting scope, Live offers `Confirm send-off` / `Confirmă eliminarea`. The offer shows the two record ids in shortened form and the subject label. The referee confirms or backs out. Back leaves both cautions as they are.

The offer is absent unless the projection supplies two different ids, the earlier caution’s origin order is the one the payload requires, and no send-off for that pair has completed. The watch does not count journal entries and does not build the red from the count.

The confirmed send-off is pathway `SECOND_CAUTION` with those two ids and their causal links. Codex builds that record. After a controlled or official completion, the offer is gone. Replay of that send-off does not offer it again.

Restart shows the offer again when the projection still reports the pair and no completed send-off. An outcome-unknown send-off for that pair shows the section 12 recovery for that same intent and does not open a second offer.

## 12. AR-21 — Interrupted capture

An unsubmitted draft has no capture intent. Back discards it. Killing the app discards it. Reopening the event grid starts a new draft only when the referee taps a sanction again.

A submitted intent has an id allocated by the boundary. Reopening Live or the event grid shows that intent’s state and does not allocate another id.

| Submitted state | Navigation |
| --- | --- |
| Outcome unknown | The recovery line opens the same intent. The action is retry through the boundary, using that id. |
| Definitive refusal | The refusal is visible. A new sanction is a new deliberate tap and a new intent. |
| Controlled confirmation or replay | The recovery line shows the controlled record. No second confirm. |
| Unresolved observation | The observation stays on the recovery list with `Reconciliation pending`. |

The recovery list also keeps reason-pending sanctions and the second-caution offer. Those rows stay visible together. A goal intent in `Outcome unknown` replaces proven digits with `Score uncertain` on both team controls. The previous 0–0, 1–0, or 1–1 is not shown as the proven score while that goal intent is unresolved. A yellow, red, or substitution intent that is unresolved leaves the last verified controlled score in place, still labeled controlled, because that intent does not claim a goal.

## 13. UI state machine

`Draft` is watch memory. It is not a Match Record and not an observation record.

```text
Live
  team control -> Event
Event
  GOAL -> GoalConfirm
  YELLOW, RED, or SUB -> PlayerList
PlayerList
  provisioned player -> ReasonPage, OutList, or InList as the sanction requires
  TEAM OFFICIALS -> OfficialList
  NUMBER NOT LISTED -> ShirtEntry
  MORE -> next player page
OfficialList
  provisioned official -> ReasonPage for the official catalogue
  unresolved official entry -> ObservationDraft
ShirtEntry
  shirt text confirmed -> ObservationDraft
GoalConfirm, ReasonPage, InList
  legal last tap -> Submitted
ObservationDraft
  last tap -> ObservationHeld
Submitted
  controlled confirmation -> ControlledConfirmed
  replay -> ControlledConfirmed
  definitive refusal -> Refused
  outcome unknown -> Unknown
ObservationHeld
  shows reconciliation pending
  BACK -> Live, observation kept on the recovery list
Unknown
  recovery row -> the same Submitted intent
ControlledConfirmed
  BACK -> Live
  reason still pending -> ReasonCompletion when the referee opens it
ReasonCompletion
  category chosen -> annotation Submitted for the original sanction id
Refused or pre-submit Back
  draft discarded, no intent
```

RED from Event enters PlayerList for a direct reason. It does not enter a pathway screen. The second-caution offer is a Live row, and its confirm enters Submitted for a send-off intent.

## 14. Screen-to-contract map

Statuses use PR #103 at `dc8eb63`:

- **AVAILABLE** — the fact is in that commit and a screen can depend on the fact as stated.
- **PROVISIONAL** — the fact exists only as the controlled experiment, or as a schema check inside it.
- **BLOCKED** — the page-facing contract is absent, or the experiment contradicts the UX, and MCE-001A-R or a later Codex contract has to supply it.

| Screen | Contract fact | Status |
| --- | --- | --- |
| Live score kinds | `KnownScore` with `goalsByTeam`, `ScoreUnavailable`, `ScoreConflicted` | AVAILABLE on the controlled port |
| Live score read | An application read the page may call, without opening the journal or the witness | BLOCKED. MCE-001A-R has not published it. The port’s `read()` is not that boundary |
| Live controlled preview | 0–0 after both start facts, HOME goal 1–0, AWAY goal 1–1, restart reconstruction | PROVISIONAL. Proved in the controlled test. Both admission flags are false |
| Live during an unresolved goal | Withhold proven digits while a goal intent is outcome unknown | BLOCKED. `read()` returns the last verified `KnownScore` and does not carry unresolved intents |
| Goal submit | Codex-built `v1-goal` for the provisioned team id | PROVISIONAL schema inside the port. BLOCKED as an application constructor. The port requires the caller to supply record id, intent id, and sequence |
| Yellow submit | `v1-yellow-card` for a participant, `v2-yellow-card` for a typed subject | PROVISIONAL schema. BLOCKED constructor. Official subjects need v2 |
| Yellow or red with REASON LATER | Sanction accepted with no reason field | PROVISIONAL for the sanction schema. BLOCKED for the pending marker, because no annotation record exists |
| Reason completion | Annotation targeted at the original sanction record id, vocabulary `forref.law12-report.v1` | BLOCKED. A `reason` field on the yellow payload is `invalid-sporting-payload` |
| Direct red | `v1-send-off`, pathway `DIRECT`, no caution links | PROVISIONAL schema. BLOCKED constructor |
| Substitution | `v1-substitution`, distinct participants, one trusted team binding each | PROVISIONAL schema. BLOCKED constructor |
| Unresolved observation | Durable observation with shirt text, team id, sanction, and reconciliation pending | BLOCKED. No observation contract. A shirt used as `participantId` is rejected |
| Second-caution offer | Trusted projection of two standing yellow record ids for that subject | BLOCKED. The port can validate a caller-supplied pair. It does not list standing cautions |
| Second-caution confirm | `SECOND_CAUTION` with both role ids and exactly those two causal links | PROVISIONAL schema. BLOCKED constructor |
| Capture confirmed, controlled | `status: local-record-verified` with both flags false | AVAILABLE on the port. PROVISIONAL as the page-facing result until the application boundary returns it |
| Replay | `status: replay` with the same bytes | AVAILABLE on the port. PROVISIONAL as a page-facing result |
| Definitive refusal | `status: refused` for identity, authority, sequence, payload, and cross-match conflicts, with `ScoreConflicted` where the port already does that | AVAILABLE on the port |
| Outcome unknown | A status that keeps the same intent recoverable and is distinct from definitive refusal | BLOCKED |
| Official confirmation | Both `authoritativeCaptureAdmitted` and `captureStorageCertified` true | BLOCKED. The port sets both false on every result |
| Roster | Production match-scoped participant and official bindings | BLOCKED. The port’s `subjectBindings` are fixture rows |

### 14.1 Mismatches for MCE-001A-R

These stay unresolved here. The watch does not paper over them with another writer or another score model.

1. Pages have no application boundary. `append` accepts a finished record and allocates nothing. Calling it from a page would put identity and sequence in the UI.
2. Outcome unknown is not a port status. A failure before any byte (`unverified-write` in `write refusal before a byte is written can retry with the same identity`) can be retried with the same bytes, and the following `read()` still returns `KnownScore`. A short journal or witness write (`short journal write survives restart as untrusted history` and the witness twin) refuses the history after restart and refuses the same `append`. AR-21 recovery needs a status that is neither of those results.
3. The failed `append` returns `ScoreUnavailable` even when a later `read()` is `KnownScore`. Live must take score from the application read, and that read must say when a goal intent is unresolved. The current `read()` would keep the old digits during that intent.
4. Standing cautions are not projected. Section 10 cannot be built by counting `entries`.
5. Reason completion has nowhere to write. Section 6.6 is the requirement. It is not a schema in this PR.
6. Unresolved shirt observations have nowhere to write. The controlled record check rejects a shirt used as `participantId`, which is the identity rule PD-02 requires, and the port leaves retention unspecified.
7. Controlled `KnownScore` is not certified operational score. The preview in section 7.1 is labeled controlled for that reason.
8. `read()` with empty `subjectBindings` returns `ScoreUnavailable` even for an intact journal. The application read has to use the binding evidence the history was witnessed with. The UI does not invent bindings.

## 15. Error handling

| Condition | Glass | Write |
| --- | --- | --- |
| Player absent from the provisioned list | NUMBER NOT LISTED | Observation only, after the contract exists |
| Official absent | The official unresolved entry | Observation only |
| Same id chosen out and in | Incoming row omitted | No substitution |
| Binding missing or ambiguous | That row omitted | No sporting record |
| Player code on an official screen, or the reverse | Row omitted | No annotation |
| REASON LATER | Sanction proceeds. Reason line stays pending | Sanction through the boundary. No offence code |
| Boundary outcome unknown | `Outcome unknown` and the recovery row | Same intent |
| Boundary definitive refusal | Short refusal | No further automatic intent |
| Boundary replay | Existing controlled record | No second record |
| Goal intent unresolved | `Score uncertain` on the team controls | No digit from the previous `KnownScore` |
| Detail slot too small | Phase and time stay. The extra line is withheld | None |
| Either admission flag false | Controlled line only | Official success word stays off |

## 16. Localization

New keys belong in `apps/forref_watch_zepp/utils/text.js` for `EN` and `RO` in the implementation slice. Catalogue glass labels are the tables in section 6. Further keys:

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
| `scoreUncertain` | Score uncertain | Scor incert |
| `outcomeUnknown` | Outcome unknown | Rezultat necunoscut |
| `reconciliationPending` | Reconciliation pending | Reconciliere în așteptare |
| `controlledPreview` | Controlled | Controlat |

`controlledRecord` is the controlled confirmation and the replay line. The official success word is a separate key, added only with the certified boundary, and it is painted only when both flags are true.

## 17. Hardware acceptance scenarios

These scenarios are for a later Bip 6 slice after Joint Architecture Review. This revision runs none of them and issues no package. Physical D1 remains **LOCAL GATE REQUIRED**.

| Scenario | Expected glass | Flags |
| --- | --- | --- |
| Verified start fixture | Phase and time unchanged. Controlled 0–0 | Both false |
| HOME goal, boundary `local-record-verified` | Controlled 1–0 and `Controlled record` | Both false |
| AWAY goal after that | Controlled 1–1 | Both false |
| Restart | Reconstructed controlled score. No second confirm | Both false |
| Goal outcome unknown | `Score uncertain` and `Outcome unknown` for the same intent | Both false |
| Yellow, REASON LATER, controlled confirmation | `Reason pending` and `Controlled record` | Both false |
| Shirt not listed | `Reconciliation pending`. No controlled record line | Both false |
| Projection offers two standing cautions | One send-off confirm. After success the offer is gone | Both false |
| Reopen during outcome unknown | Same intent. No new id | Both false |
| Any screen while either flag is false | No official success word | Both false |

## 18. Proposed files for a later implementation slice

Not created here.

| File | Role |
| --- | --- |
| `apps/forref_watch_zepp/utils/event_reason_catalogue.js` | `forref.law12-report.v1` codes, parents, and text keys |
| `apps/forref_watch_zepp/page/gt/subject/index.page.js` | Player list, officials entry, unresolved shirt |
| `apps/forref_watch_zepp/page/gt/reason/index.page.js` | Six-row reason pages, REASON LATER on page 1 |
| `apps/forref_watch_zepp/utils/text.js` | Section 16 and the catalogue labels |
| `apps/forref_watch_zepp/app.json` | Register the pages only in that slice |

The slice reads the application boundary. It does not import `controlled_match_memory.js` into a page, does not copy `score_projection.dart`, and does not append a second goal journal for official goals.

Leave untouched, in this revision and in PR #103:

- `apps/forref_watch_zepp/utils/controlled_match_memory.js`
- `apps/forref_watch_zepp/utils/controlled_match_record.js`
- `apps/forref_watch_zepp/test/controlled_match_memory.test.js`
- `apps/forref_watch_zepp/test/fixtures/controlled_match_records.json`
- `docs/forref-development/watch-app/MCE-001A_ARCHITECTURE_REVIEW.md`
- `packages/forref_match_core/lib/projection/score_projection.dart`
- `packages/forref_match_core/lib/semantics/v1_semantic_payload.dart`
- `packages/forref_match_persistence/lib/sqlite_durable_match_store.dart`
- `apps/forref_watch_zepp/page/gt/live/index.page.js`
- `apps/forref_watch_zepp/page/gt/event/index.page.js`
- `apps/forref_watch_zepp/page/gt/player/index.page.js`
- `apps/forref_watch_zepp/page/gt/review/index.page.js`
- `apps/forref_watch_zepp/utils/match_clock.js` and the clock services

## 19. Stop line

Operational navigation stays as it is. MCE-001C stays blocked until this corrected specification and the corrected MCE-001A-R contracts both pass Joint Architecture Review.
