# MCE-001B — Watch event capture UX

**Documentation only.** Baseline `1ba998e997485644ad75f2020b1128be5175c857` on PR #101. This file specifies FWatch screens for the sporting-event foundation Codex is building as MCE-001A. It does not change navigation, pages, or writers.

This file is not Match Memory authority. `GoalPayload`, `YellowCardPayload`, `YellowCardPayloadV2`, `SendOffPayload`, `SubstitutionPayload`, `ScoreProjection`, and the persistence store stay as they are. MCE-001A owns those contracts. This specification does not add a production event writer and does not add a second score model.

No clock change. No MATCH READY. No official capture. No START GAME. No D1 bypass.

## 1. What the watch does today

Bip 6 square is 390×450. `layoutLive` paints the phase line, then the time, then the team controls. Time type is larger than the phase line. The detail slot under the clock is the only place a score warning may appear, and only when it fits above the next team control. A line that does not fit is withheld and logged `FORREF_SCORE outcome=visual-pending reason=no-slot`.

The team controls open `page/gt/event/index.page`. That page offers YELLOW, RED, GOAL, and SUB for the display team. GOAL goes straight to Review. The others go to `page/gt/player/index.page`, whose rows are the labels `PLAYER 9`, `PLAYER 4`, and `UNKNOWN`. Review can append a local goal candidate. Its status lines say the result is not a Match Record, and the live log keeps `knownScore=0`. The numerals on the team controls, when shown, are the local-test presentation. `KnownScore` remains the Dart projector in `score_projection.dart`.

Those four pages stay on their current routes until MCE-001A has passed Architecture Review and a later implementation slice is opened. This document does not register new pages in `app.json`.

## 2. Visual priority

On Live, phase and time keep the positions and the type sizes `layoutLive` already assigns. A proven score is digits on the team controls, under the clock. It does not replace the clock and it does not move the phase line.

Event, subject, pathway, and reason screens do not draw a second clock. The title carries the sanction and the team display name. A single secondary line may repeat the phase word and the time text already shown on Live, at no more than the current detail size. Returning to Live shows the same phase and time the clock already owns.

## 3. Proven score on Live

Numeric digits are legal only for `KnownScore`. The digits are the projector’s tally for each provisioned `MatchTeamId`. Display names come from the provisioned match. The words HOME and AWAY remain the fallback labels when a name is absent. They are not team ids.

| Projection | Team-control text | Detail slot |
| --- | --- | --- |
| `KnownScore` | Team name and that team’s integer | Empty, unless a separate warning already belongs there |
| `ScoreUnavailable` | Team name and the existing no-score words | No invented digits |
| `ScoreConflicted` | Team name and the existing conflict words | No invented digits |

The local-test journal and `knownScore=0` stay a labeled local test. A later slice may read the MCE-001A projection into this same slot. It may not paint the local-test tally as `KnownScore`.

A confirmed goal record and a proven score are different facts. Section 8 says when each may be shown.

## 4. Bip 6 reason screens

`layoutStack` on the 390×450 square, below the 64 px status bar, fits 6 rows at 48 px and 9 rows at 32 px. A deliberate reason tap uses 48 px. One page is therefore six rows: four offences, MORE, and BACK. The title carries the sanction, the team, and the subject label. MORE opens the next group of four. The last group uses the spare row for `REASON PENDING` instead of MORE.

Labels are the short Romanian and English strings in section 6. The stable code is never the visible label. Both languages ship together. English is the fallback. No reason label is hardcoded in a page.

Player offences and team-official offences are different lists. A player page does not offer an official code, and an official page does not offer a player code.

## 5. Identity

`MatchParticipantId` and `MatchTeamOfficialId` are the only subject identifiers. A shirt number, a display name, `PLAYER 9`, `PLAYER 4`, and `UNKNOWN` are not identifiers. The current Player page labels stay fixtures until a provisioned list supplies real ids.

The watch shows a shirt number and a name only as the label of a row whose hidden value is the provisioned id. Two people with the same shirt number are two rows when their ids differ. A shirt number with no provisioned id is not a row.

Subject kind is an explicit tap: PLAYER or TEAM OFFICIAL. That tap chooses which list and which reason catalogue follow. A team official never enters the substitution lists. Substitution uses participant ids only, and the outgoing id and the incoming id must differ, matching `SubstitutionPayload`.

Goal does not ask for a scorer. `GoalPayload` carries `scoringTeamId` and `captureIntentId`. The team id is the provisioned `MatchTeamId` for the control the referee already pressed. The display word HOME is not that id.

## 6. Proposed reason catalogue

These codes are a proposal for founder approval. They are not fields on the current payloads. Law 12 of the IFAB Laws of the Game is the source of the offence lists below (players, and team officials). The catalogue separates them because the Law lists are not the same. A code is legal only for the sanction and the subject kind in its table. Persistence, if MCE-001A accepts a reason at all, stores the code. It does not store the translated label.

`SECOND_CAUTION` is a `SendOffPathway`, not a row in these tables. The domain already requires that pathway to name two different standing caution record ids, and it forbids those ids on a `DIRECT` send-off. Two yellow records do not create a send-off. The watch does not add that conversion.

### 6.1 Player cautions

Legal only on a yellow card whose subject is a participant.

| Code | English | Romanian | Law 12 player caution |
| --- | --- | --- | --- |
| `P_DELAY_RESTART` | Delaying the restart | Întârzierea reluării | Delaying the restart of play |
| `P_DISSENT` | Dissent | Contestație | Dissent by word or action |
| `P_LEAVE_OR_ENTER` | Field without permission | Teren fără permisiune | Entering, re-entering, or deliberately leaving the field of play without the referee’s permission |
| `P_DISTANCE` | Not keeping the distance | Distanța nerespectată | Failing to respect the required distance at a dropped ball, corner kick, free kick, or throw-in |
| `P_PERSISTENT` | Persistent offences | Abateri repetate | Persistent offences |
| `P_UNSPORTING` | Unsporting behaviour | Comportament nesportiv | Unsporting behaviour, including a penalty-area offence that Law 12 punishes with a caution rather than a send-off |
| `P_ENTER_RRA` | Entering the review area | Intrare în zona de review | Entering the referee review area |
| `P_REVIEW_SIGNAL` | Excessive review signal | Semnal review excesiv | Excessively using the review signal |

### 6.2 Player direct send-off

Legal only on a red card whose pathway is `DIRECT` and whose subject is a participant.

| Code | English | Romanian | Law 12 player sending-off |
| --- | --- | --- | --- |
| `P_DOGSO_HANDBALL` | DOGSO by handball | DOGSO cu mâna | Denying a goal or an obvious goal-scoring opportunity by a handball offence |
| `P_DOGSO_OFFENCE` | DOGSO by an offence | DOGSO prin fault | Denying a goal or an obvious goal-scoring opportunity by an offence punishable by a free kick, where Law 12 still requires a send-off |
| `P_SERIOUS_FOUL` | Serious foul play | Fault grav | Serious foul play |
| `P_BITING_SPITTING` | Biting or spitting | Mușcătură sau scuipat | Biting or spitting at someone |
| `P_VIOLENT_CONDUCT` | Violent conduct | Violență | Violent conduct |
| `P_OFFENSIVE` | Offensive language or action | Limbaj sau gest ofensator | Offensive, insulting, or abusive language and/or action |
| `P_ENTER_VOR` | Entering the video room | Intrare în camera video | Entering the video operation room |

`P_DOGSO_OFFENCE` is not offered on the yellow pages. A caution for an attempt to play the ball is `P_UNSPORTING` because the referee already chose yellow. The watch does not reclassify that tap into a send-off.

### 6.3 Team-official cautions

Legal only on a yellow card whose subject is a team official.

| Code | English | Romanian | Law 12 team-official caution |
| --- | --- | --- | --- |
| `O_TECHNICAL_AREA` | Leaving the technical area | Ieșire din suprafața tehnică | Clearly or persistently not respecting the confines of the technical area |
| `O_DELAY_OWN` | Delaying their restart | Întârzierea propriei reluări | Delaying the restart of play by their team |
| `O_OPPOSING_AREA` | Entering the other area | Intrare în cealaltă suprafață | Deliberately entering the opposing technical area in a non-confrontational way |
| `O_DISSENT` | Dissent | Contestație | Dissent by word or action, including gestures that show a lack of respect for the match officials |
| `O_CARD_GESTURE` | Gesturing for a card | Gest pentru cartonaș | Excessively or persistently gesturing for a card |
| `O_PROVOCATIVE` | Provocative gesture | Gest provocator | A provocative or inflammatory gesture or act |
| `O_PERSISTENT` | Persistent behaviour | Comportament repetat | Persistent unacceptable behaviour |
| `O_RESPECT` | Lack of respect for the game | Lipsă de respect pentru joc | Showing a lack of respect for the game |
| `O_ENTER_RRA` | Entering the review area | Intrare în zona de review | Entering the referee review area |
| `O_REVIEW_SIGNAL` | Excessive review signal | Semnal review excesiv | Excessively showing the review signal |

### 6.4 Team-official direct send-off

Legal only on a red card whose pathway is `DIRECT` and whose subject is a team official.

| Code | English | Romanian | Law 12 team-official sending-off |
| --- | --- | --- | --- |
| `O_DELAY_OPPONENT` | Delaying the opponents’ restart | Întârzierea reluării adverse | Delaying the restart of play by the opposing team |
| `O_LEAVE_DISSENT` | Leaving to confront an official | Ieșire pentru contestare | Deliberately leaving the technical area to show dissent or to act provocatively toward a match official |
| `O_OPPOSING_AGGRESSIVE` | Aggressive entry | Intrare agresivă | Entering the opposing technical area in an aggressive or confrontational manner |
| `O_THROW_OBJECT` | Throwing an object | Aruncarea unui obiect | Deliberately throwing or kicking an object onto the field |
| `O_ENTER_FIELD` | Entering to confront or interfere | Intrare pentru confrontare | Entering the field to confront a match official or to interfere with play, an opponent, or an official |
| `O_PHYSICAL` | Physical or aggressive behaviour | Comportament fizic sau agresiv | Physical or aggressive behaviour, including spitting or biting |
| `O_OFFENSIVE` | Offensive language or action | Limbaj sau gest ofensator | Offensive, insulting, or abusive language and/or action |
| `O_EQUIPMENT` | Unauthorised equipment | Echipament neautorizat | Unauthorised electronic or communication equipment, or inappropriate behaviour from using it |
| `O_VIOLENT_CONDUCT` | Violent conduct | Violență | Violent conduct |
| `O_ENTER_VOR` | Entering the video room | Intrare în camera video | Entering the video operation room |

### 6.5 Pending mark

`REASON_PENDING` is not an IFAB offence. It is the product mark already named in `N5_GAP_MATRIX.md`: a skipped reason stays pending and the sanction, once committed, stays immutable. A later enrichment record may classify it. That enrichment is a new record. It does not rewrite the yellow or the send-off.

## 7. Flows and the number of taps

The team tap on Live is tap 1 for every flow. Back before the persistence call drops the draft and writes nothing. There is no timer that drops a draft. A second event does not wait on the first screen, and it uses its own capture intent. Two taps on the same row inside one gesture are one tap.

The last legal selection is the submit. There is no extra Done after that selection.

| Flow | Taps after the team is already chosen | Last tap submits when |
| --- | --- | --- |
| Goal | GOAL, then CONFIRM. Two taps | The team id is a provisioned `MatchTeamId` |
| Yellow | YELLOW, subject kind, subject row, one reason row. Four taps, plus one MORE for each extra reason page | The subject id is provisioned and the reason row is a legal code or `REASON_PENDING` under the policy in section 9 |
| Red, direct | RED, subject kind, subject row, DIRECT, one reason row. Five taps, plus MORE as above | Same subject rule, pathway `DIRECT`, and a player or official direct code |
| Red, second caution | RED, subject kind, subject row, SECOND CAUTION, CONFIRM PAIR. Five taps | The projection names two different standing caution record ids for that same subject |
| Substitution | SUB, outgoing row, incoming row. Three taps | Both ids are provisioned participants of that team, they differ, and each has one trusted team binding |

Changing yellow to red, or red to yellow, is a tap on the sanction before submit. A saved yellow is not converted into a red.

## 8. Success, uncertainty, and recovery

The watch shows a successful capture only after the MCE-001A persistence boundary returns a confirmed record for that capture intent. Until that return, the screen keeps the current class of wording: not a Match Record. This slice does not invent the boundary.

| Boundary result | Screen | Score |
| --- | --- | --- |
| Confirmed goal, following read is `KnownScore` | Goal recorded | Digits from that `KnownScore` |
| Confirmed goal, following read is `ScoreUnavailable` or `ScoreConflicted` | Goal recorded | The existing unavailable or conflict words. No digits |
| Confirmed yellow or send-off | Sanction recorded. The reason line is the chosen label, or `Reason pending` / `Motiv în așteptare` | Unchanged except through confirmed goals |
| Confirmed substitution | Substitution recorded | Unchanged |
| Uncertain, including a write that did not read back | Uncertain. No success word | Unchanged |
| Refused | The refusal reason in existing short words. No success word | Unchanged |
| Same capture intent submitted again after confirmation | The already confirmed record. No second write | Unchanged |

If the app is closed after confirmation, the next open reads the confirmed record and does not offer a second confirm for that intent. If it is closed before the boundary returns, the draft is not a record. Reopening Live does not replay it.

Back from a pre-submit screen discards the draft. The physical Back key does the same.

## 9. Founder decisions

These are unresolved. Implementation waits on both MCE-001A Architecture Review and an explicit choice here.

**Unavailable subject.** Yellow, red, and substitution payloads require real ids. The proposed row is `SUBJECT UNAVAILABLE` / `SUBIECT INDISPONIBIL`. Choosing it does not mint an id, does not call the persistence boundary, and does not show success. A later `CorrectionPayload` may name `repairedDisciplinarySubject` only after a real id exists, and only as a new record. The recommendation is that a subject-pending sanction is not committable. The founder can reject that recommendation. Goal is outside this decision because it has no scorer field.

**Unresolved reason.** Two policies:

- Policy A, recommended because `N5_GAP_MATRIX.md` already says a skipped reason stays pending and the sanction stays immutable. `REASON_PENDING` may be the last tap. The sanction can be confirmed by the persistence boundary. The reason line stays pending until a later enrichment record stores a catalogue code. The sanction bytes are not rewritten.
- Policy B. The watch holds the draft until the referee picks a catalogue code. `REASON_PENDING` does not submit. Nothing is confirmed.

MCE-001A has to say which of those the boundary will accept. This UX does not choose for it. The screens are drawn so either policy is the last tap or a disabled last tap, without a new route.

**Second caution.** The confirm pair is offered only when the projection supplies two distinct standing caution record ids for that subject. Otherwise the pathway screen says the pair is unavailable and does not submit. The watch does not look up a count and invent the ids.

**Catalogue.** Section 6 is the proposal. Approval freezes the codes. Labels may change. Codes may not be reused for a different Law 12 meaning.

## 10. State transitions

`Draft` is memory on the watch. It is not a Match Record.

```text
Live
  team control -> Event
Event
  GOAL -> GoalConfirm
  YELLOW or RED -> SubjectKind
  SUB -> OutList
SubjectKind
  PLAYER or TEAM OFFICIAL -> SubjectList
SubjectList
  provisioned id -> ReasonList, or Pathway when the sanction is red
  SUBJECT UNAVAILABLE -> StoppedUnavailable
Pathway
  DIRECT -> ReasonList
  SECOND CAUTION with two record ids -> PairConfirm
  SECOND CAUTION without that pair -> StoppedUnavailable
ReasonList
  legal code, or REASON_PENDING when policy A is chosen -> Submitted
  REASON_PENDING when policy B is chosen -> stays on ReasonList
GoalConfirm, PairConfirm, InList
  CONFIRM with the required ids -> Submitted
Submitted
  boundary confirmed -> Confirmed
  boundary uncertain -> Uncertain
  boundary refused -> Refused
StoppedUnavailable, Uncertain, Refused
  BACK -> Live, draft discarded, no record
Confirmed
  BACK -> Live, record kept
Any pre-submit screen
  BACK -> previous screen, or Live if the draft is dropped from Event
```

`OutList` to `InList` drops the outgoing id from the incoming rows. Substitution has no reason screen.

## 11. Error handling

| Condition | What the referee sees | What is written |
| --- | --- | --- |
| No provisioned participants for that team | Subject list contains only `SUBJECT UNAVAILABLE` and BACK | Nothing |
| No provisioned team officials | The official list contains only `SUBJECT UNAVAILABLE` and BACK | Nothing |
| Shirt number present, id absent | No row for that shirt | Nothing |
| Same participant chosen out and in | The incoming row is absent | Nothing |
| Subject’s team binding is missing or ambiguous | That row is absent. Substitution does not offer it | Nothing |
| Reason code from the other subject kind | The row is absent | Nothing |
| `DIRECT` with caution record ids, or `SECOND_CAUTION` without two different ids | The screen stays on Pathway or Pair and does not submit | Nothing |
| Boundary uncertain | `Uncertain` / `Incert` | Only what the boundary itself retained. The UX does not retry with a new intent |
| Boundary refused | The short refusal | Nothing new |
| Detail slot too small for a score warning | The clock and phase stay. The warning is withheld | Nothing |

## 12. Localization

New keys go in `apps/forref_watch_zepp/utils/text.js` for both `EN` and `RO` in the implementation slice, not in this one. The catalogue labels in section 6 are the proposed copy. Additional keys:

| Key | English | Romanian |
| --- | --- | --- |
| `subjectKind` | Who | Cine |
| `subjectPlayer` | Player | Jucător |
| `subjectOfficial` | Team official | Oficial |
| `subjectUnavailable` | Subject unavailable | Subiect indisponibil |
| `pathwayDirect` | Direct red | Roșu direct |
| `pathwaySecond` | Second caution | A doua avertizare |
| `pairUnavailable` | Caution pair unavailable | Perechea de avertismente lipsește |
| `reasonPending` | Reason pending | Motiv în așteptare |
| `reasonMore` | More | Mai mult |
| `outPlayer` | Out | Iese |
| `inPlayer` | In | Intră |
| `goalConfirm` | Confirm goal | Confirmă golul |
| `recordConfirmed` | Recorded | Înregistrat |
| `recordUncertain` | Uncertain | Incert |

`recordConfirmed` is painted only from the Confirmed state in section 8.

## 13. Proposed files for the implementation slice

Not created here.

| File | Role |
| --- | --- |
| `apps/forref_watch_zepp/utils/event_reason_catalogue.js` | The codes, the subject kind, the sanction, and the text keys. No writer |
| `apps/forref_watch_zepp/page/gt/subject/index.page.js` | Kind and id list |
| `apps/forref_watch_zepp/page/gt/pathway/index.page.js` | Direct or second caution |
| `apps/forref_watch_zepp/page/gt/reason/index.page.js` | Groups of four, MORE, BACK, pending |
| `apps/forref_watch_zepp/utils/text.js` | The keys in section 12 and the catalogue labels |
| `apps/forref_watch_zepp/app.json` | Register the three pages only in that later slice |

Live, Event, Player, and Review stay the operational routes until that slice. The later slice reads the MCE-001A boundary. It does not copy `score_projection.dart` onto the watch and it does not append a second goal journal for official goals.

Files this work must leave untouched, because they are the MCE-001A contracts or the current clock and capture path:

- `packages/forref_match_core/lib/projection/score_projection.dart`
- `packages/forref_match_core/lib/semantics/v1_semantic_payload.dart`
- `packages/forref_match_core/lib/disciplinary_subject.dart`
- `packages/forref_match_core/lib/capture/`
- `packages/forref_match_persistence/lib/sqlite_durable_match_store.dart`
- `apps/forref_watch_zepp/page/gt/live/index.page.js`
- `apps/forref_watch_zepp/page/gt/event/index.page.js`
- `apps/forref_watch_zepp/page/gt/player/index.page.js`
- `apps/forref_watch_zepp/page/gt/review/index.page.js`
- `apps/forref_watch_zepp/utils/match_clock.js` and the clock services

## 14. Test fixtures for the implementation slice

These are the cases that slice must encode. They are not added to the suite in this phase.

| Fixture | Expected |
| --- | --- |
| `KnownScore` with tallies 1 and 0 | Digits 1 and 0. Phase and time still occupy `phaseY` and `timeY` |
| `ScoreUnavailable` after a confirmed goal | Success word for the goal. No digits |
| `ScoreConflicted` | Conflict words. No digits |
| Local-test journal only | `knownScore` stays false. No `recordConfirmed` |
| Player yellow with `P_DISSENT` and a real participant id | Submitted once. Official codes are absent from that page |
| Official yellow with `O_DISSENT` | Player codes are absent |
| `P_DISSENT` offered for an official | Row absent |
| Shirt `9` with no id | No row. `SUBJECT UNAVAILABLE` does not submit |
| `UNKNOWN` and `PLAYER 9` | Not sent as `MatchParticipantId` |
| Policy A and `REASON_PENDING` | Submit is allowed. Reason line stays pending after confirmation |
| Policy B and `REASON_PENDING` | Submit does not fire |
| Second caution with two different standing ids | Pair confirm can submit |
| Second caution with one id, or two equal ids | Pair unavailable. No submit |
| Two yellows for one subject and no send-off call | No red record is created |
| Substitution with the same id out and in | Incoming row absent |
| Substitution with a missing team binding | That participant is absent |
| Boundary uncertain | No success word. The same intent is not replaced |
| Boundary confirmed, then the same intent again | One record |
| Back from Reason | No boundary call |
| Detail slot overflow | Clock and phase remain. Warning withheld |

## 15. Stop line

MCE-001A Architecture Review has not been accepted in this repository. Operational navigation stays as it is. The next watch change is a separate slice after that review and after the founder answers section 9.
