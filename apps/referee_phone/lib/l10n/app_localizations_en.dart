// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Ref App';

  @override
  String get matchesTitle => 'Matches';

  @override
  String get newMatch => 'New Match';

  @override
  String get emptyMatches => 'No matches yet';

  @override
  String get settings => 'Settings';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get older => 'Older';

  @override
  String get statusSetup => 'Setup';

  @override
  String get statusReady => 'Ready';

  @override
  String get statusLive => 'Live';

  @override
  String get statusPaused => 'Paused';

  @override
  String get statusHalfTime => 'Half-time';

  @override
  String get statusExtraTime => 'Extra time';

  @override
  String get statusFullTime => 'Full time';

  @override
  String get statusCompleted => 'Completed';

  @override
  String get homeFallback => 'HOME';

  @override
  String get awayFallback => 'AWAY';

  @override
  String get setupTitle => 'Match setup';

  @override
  String get homeTeam => 'Home team';

  @override
  String get awayTeam => 'Away team';

  @override
  String get date => 'Date';

  @override
  String get competition => 'Competition';

  @override
  String get venue => 'Venue';

  @override
  String get halfLength => 'Half length (minutes)';

  @override
  String get competitionFormatTitle => 'Competition format';

  @override
  String get competitionFormatNoExtraTime =>
      'Standard — no additional playing periods';

  @override
  String get competitionFormatExtraTimeMayApply =>
      'Extra time or cup format may apply';

  @override
  String get penaltyShootOutAfterMatchEnd =>
      'Penalty shoot-out after match end (if required)';

  @override
  String get crewReferee => 'Referee';

  @override
  String get crewAr1 => 'Assistant 1';

  @override
  String get crewAr2 => 'Assistant 2';

  @override
  String get crewFourth => 'Fourth official';

  @override
  String get squadHome => 'Home squad';

  @override
  String get squadAway => 'Away squad';

  @override
  String get addPlayer => 'Add player';

  @override
  String get playerNumber => 'Number';

  @override
  String get playerName => 'Name';

  @override
  String get liveMatch => 'Live Match';

  @override
  String get awaitingWatch => 'Sporting events are recorded on the watch.';

  @override
  String get watchRehearsalReceived => 'Rehearsal received from Watch';

  @override
  String get kickOff => 'Kick-off';

  @override
  String get matchStarted => 'Match started';

  @override
  String get kickOffNotSaved => 'Kick-off was not saved';

  @override
  String get periodStartIncomplete => 'Period start incomplete';

  @override
  String get completePeriodStart => 'Complete period start';

  @override
  String get periodStartNotSaved => 'Period start was not saved';

  @override
  String get continuityExact => 'Continuity exact';

  @override
  String get continuityBounded => 'Continuity bounded';

  @override
  String get elapsedUnavailable => 'Elapsed unavailable';

  @override
  String get suspendMatch => 'Suspend match';

  @override
  String get matchSuspended => 'Match suspended';

  @override
  String get suspensionOngoing => 'Suspension ongoing';

  @override
  String get suspensionNotSaved => 'Suspension was not saved';

  @override
  String get resumeMatch => 'Resume match';

  @override
  String get resumeNotSaved => 'Resume was not saved';

  @override
  String get endPeriod => 'End period';

  @override
  String get endMatch => 'End match';

  @override
  String get matchEndedTerminal => 'Match ended';

  @override
  String get matchEndNotSaved => 'Match end was not saved';

  @override
  String get terminalBlockedAdditionalPlayingPhase =>
      'An additional playing period is required before the match can end';

  @override
  String get terminalBlockedPhaseDispositionUnresolved =>
      'Competition format is unresolved — normal match end is not available';

  @override
  String get terminalBlockedActivePeriod => 'A playing period is still active';

  @override
  String get terminalBlockedOpenSuspension => 'Formal suspension is still open';

  @override
  String get terminalBlockedAbandoned => 'The match was abandoned';

  @override
  String get terminalBlockedAlreadyEnded => 'The match has already ended';

  @override
  String get terminalBlockedAmbiguousLineage => 'Period lineage is ambiguous';

  @override
  String get terminalBlockedNoCompletedPlayingPhase =>
      'No playing period has been completed';

  @override
  String periodEnded(int index) {
    return 'Period $index ended';
  }

  @override
  String get periodEndNotSaved => 'Period end was not saved';

  @override
  String get interval => 'Interval';

  @override
  String periodEndedInterval(int index) {
    return 'Period $index — ended';
  }

  @override
  String get noActivePlayingPeriod => 'No active playing period';

  @override
  String get startPeriod2 => 'Start Period 2';

  @override
  String activePeriodIndex(int index) {
    return 'Period $index';
  }

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String get halfTime => 'Half-time';

  @override
  String get startSecondHalf => 'Start 2nd half';

  @override
  String get extraTime => 'Extra time';

  @override
  String get fullTime => 'Full time';

  @override
  String get summary => 'Summary';

  @override
  String get undo => 'Undo';

  @override
  String get goal => 'Goal';

  @override
  String get yellow => 'Yellow';

  @override
  String get red => 'Red';

  @override
  String get sub => 'Sub';

  @override
  String get injury => 'Injury';

  @override
  String get unknown => 'Unknown';

  @override
  String get freeNumber => 'Shirt number';

  @override
  String get playerOut => 'Out';

  @override
  String get playerIn => 'In';

  @override
  String get back => 'Back';

  @override
  String get addedTime => 'Added time';

  @override
  String get finishMatch => 'Finish match';

  @override
  String get finishAnyway => 'Finish anyway';

  @override
  String get reviewEvents => 'Review events';

  @override
  String get addEvent => 'Add event';

  @override
  String get backToMatch => 'Back to match';

  @override
  String get incomplete => 'Incomplete';

  @override
  String get language => 'Language';

  @override
  String get english => 'English';

  @override
  String get romanian => 'Romanian';

  @override
  String get period1h => '1H';

  @override
  String get period2h => '2H';

  @override
  String get periodEt1 => 'ET1';

  @override
  String get periodEt2 => 'ET2';

  @override
  String get editEvent => 'Edit';

  @override
  String get nudgeMinus => '−30 s';

  @override
  String get nudgePlus => '+30 s';

  @override
  String get ownGoal => 'Own goal';

  @override
  String get finishIncompleteBody =>
      'There are incomplete events. Finish anyway?';

  @override
  String scoreLine(String home, int homeScore, int awayScore, String away) {
    return '$home $homeScore — $awayScore $away';
  }

  @override
  String get watchActivationGate => 'Activation test';

  @override
  String get watchActivationGateClosed =>
      'Closed. Tap to write the debug gate.';

  @override
  String get watchActivationGateOpen => 'Controlled. The debug gate read back.';

  @override
  String get watchActivationGateUnverified =>
      'The debug gate did not read back.';

  @override
  String get watchProvisionTitle => 'Watch provision';

  @override
  String get watchProvisionInstallation => 'Watch installation UUID';

  @override
  String get watchProvisionPrepare => 'Prepare and listen';

  @override
  String get watchProvisionListen => 'Listen';

  @override
  String get watchProvisionInspect => 'Inspect provision';

  @override
  String get watchProvisionCancel => 'Cancel prepared';

  @override
  String get watchProvisionEnroll => 'Enroll witness';

  @override
  String get watchProvisionReadEnroll => 'Read enroll';

  @override
  String get watchProvisionNoMatch => 'No saved match selected';

  @override
  String get watchProvisionUnavailable => 'Debug bridge unavailable';

  @override
  String get watchPairConnect => 'Connect Watch';

  @override
  String get watchDocumentOffer => 'Offer Match Document';

  @override
  String get watchDocumentChoose =>
      'Select a saved match below to offer its configuration.';

  @override
  String get watchDocumentOffered =>
      'Offer open for five minutes. Find it in Match Docs on the watch.';

  @override
  String get watchDocumentAssociation =>
      'A verified visual pairing is required.';

  @override
  String get watchDocumentCapacity =>
      'Three offers are already open. Try again when one expires.';

  @override
  String get watchDocumentRecipient =>
      'This document was issued to a different watch.';

  @override
  String get watchDocumentUnavailable =>
      'This match cannot be offered as a Match Document.';

  @override
  String get watchVisualOpen => 'Choose Pair Phone on your watch.';

  @override
  String get watchVisualQuestion =>
      'Is this the same code displayed on your watch?';

  @override
  String get watchVisualYes => 'Yes, connect.';

  @override
  String get watchVisualNo => 'No, cancel.';

  @override
  String get watchVisualSaving =>
      'Waiting for the watch to confirm it saved the pairing.';

  @override
  String get watchVisualPaired => 'Visual pairing verified.';

  @override
  String get watchVisualNotAssociated => 'No active Watch association.';

  @override
  String get watchVisualEvidenceUncertain =>
      'Watch association cannot be verified.';

  @override
  String get watchVisualVerifyConnection => 'Verify connection';

  @override
  String get watchVisualVerifyOnWatch =>
      'Choose Verify connection on your watch.';

  @override
  String get watchVisualConnectionChecked => 'Peer confirmation received.';

  @override
  String get watchVisualUnpair => 'Unpair Watch';

  @override
  String get watchVisualUnpairExplanation =>
      'Revoke this Watch connection? Your matches and assigned writers will not change.';

  @override
  String get watchVisualRevoked => 'Watch connection revoked.';

  @override
  String get watchVisualRecover => 'Recover pairing';

  @override
  String get watchVisualRecoverExplanation =>
      'Start a new visual comparison. The previous pairing evidence is kept; matches will not change.';

  @override
  String get watchVisualVerify => 'Verify this watch visually';

  @override
  String get watchVisualLegacy =>
      'Existing pairing kept. Confirm it visually to upgrade.';

  @override
  String get watchVisualReplace => 'Replace associated watch';

  @override
  String get watchVisualReplaceExplanation =>
      'This changes the associated watch only. It does not change the authorized watch for any issued match.';

  @override
  String get watchVisualExpired => 'Pairing expired. Start a new session.';

  @override
  String get watchVisualCancelled => 'Pairing cancelled.';

  @override
  String get watchVisualStorage =>
      'Pairing evidence could not be verified. No new pairing confirmed.';

  @override
  String get watchPairHint => 'Then confirm pairing on the watch.';

  @override
  String get watchPairWaiting =>
      'Waiting for the watch. Open Provision and tap Confirm.';

  @override
  String watchPairVerified(String installation) {
    return 'Connected & Verified. Watch $installation. The previous match was not changed.';
  }

  @override
  String watchPairReplay(String installation) {
    return 'Connected & Verified. Watch $installation was already paired.';
  }

  @override
  String watchPairWriterKept(String stored, String request) {
    return 'Stored watch $stored was kept. This watch $request was not adopted.';
  }

  @override
  String get watchTransferSend => 'Send to Watch';

  @override
  String get watchTransferHint =>
      'Select a saved match, then send it to the paired watch.';

  @override
  String get watchTransferWaiting =>
      'Waiting for the watch to verify this match.';

  @override
  String watchTransferVerified(String home, String away, int minutes) {
    return 'Configuration Verified. $home v $away, $minutes min. Not activated.';
  }

  @override
  String watchTransferReplay(String home, String away, int minutes) {
    return 'Configuration Verified. $home v $away, $minutes min, was already saved.';
  }

  @override
  String watchTransferKept(String detail) {
    return 'Stored watch was kept ($detail).';
  }

  @override
  String get watchTransferUnpaired => 'Pair the watch before sending a match.';

  @override
  String get watchTransferFixture =>
      'This match is a pairing record. Choose a saved match.';

  @override
  String get watchTransferStarted => 'This match has already started.';

  @override
  String get watchTransferConflict =>
      'The stored match configuration was kept.';

  @override
  String watchTransferFailed(String reason) {
    return 'Transfer stopped ($reason). The stored writer was not changed.';
  }

  @override
  String get watchLinkPaired =>
      'Paired. This watch stays paired when you leave Settings.';

  @override
  String get watchLinkOffline => 'Offline. The paired watch was kept.';

  @override
  String get watchLinkReconnecting => 'Reconnecting.';

  @override
  String get watchLinkReady => 'Ready to sync.';

  @override
  String get watchSyncNotSynced => 'Not synced.';

  @override
  String get watchSyncWaiting => 'Waiting for watch.';

  @override
  String get watchSyncSyncing => 'Syncing.';

  @override
  String watchSyncVerified(String home, String away, int minutes) {
    return 'Verified on watch. $home v $away, $minutes min. Not activated.';
  }

  @override
  String get watchSyncRetry => 'Retry required. The stored match was kept.';

  @override
  String watchPairFailed(String reason) {
    return 'Pairing stopped ($reason). The stored writer was not changed.';
  }

  @override
  String clockWithAdded(String clock, int minutes) {
    return '$clock +$minutes';
  }

  @override
  String get trainingTitle => 'Training';

  @override
  String get trainingNew => 'New plan';

  @override
  String get trainingTemplate => '30-minute intervals';

  @override
  String get trainingEmpty => 'No training plans yet';

  @override
  String get trainingHistory => 'Training history';

  @override
  String get trainingPlanName => 'Plan name';

  @override
  String get trainingActivityName => 'Activity';

  @override
  String get trainingWarmup => 'Warm-up';

  @override
  String get trainingWork => 'Work';

  @override
  String get trainingRecovery => 'Recovery';

  @override
  String get trainingCooldown => 'Cooldown';

  @override
  String get trainingRepeat => 'Repeat';

  @override
  String get trainingMinutes => 'Minutes';

  @override
  String get trainingSeconds => 'Seconds';

  @override
  String get trainingRepetitions => 'Repetitions';

  @override
  String get trainingInstruction => 'Instruction';

  @override
  String get trainingAddBlock => 'Add block';

  @override
  String get trainingAddActivity => 'Add activity';

  @override
  String trainingPlanned(String clock) {
    return 'Planned $clock';
  }

  @override
  String get trainingSave => 'Save';

  @override
  String get trainingSend => 'Send to watch';

  @override
  String get trainingStored => 'Stored on the watch';

  @override
  String get trainingWaiting =>
      'Open Train on the watch. This screen confirms when the plan is stored.';

  @override
  String get trainingNotPaired => 'Pair the watch before sending a plan.';

  @override
  String get trainingNotSaved => 'Not saved';

  @override
  String get trainingOnPhone => 'On this phone';

  @override
  String get trainingHistoryEmpty => 'No training results yet';

  @override
  String get trainingCompleted => 'Completed';

  @override
  String get trainingEndedEarly => 'Ended early';

  @override
  String trainingRecorded(String clock) {
    return 'Recorded $clock';
  }

  @override
  String trainingBlocks(int done, int total) {
    return 'Blocks $done of $total';
  }

  @override
  String trainingRepetitionsDone(int done, int total) {
    return 'Repetitions $done of $total';
  }

  @override
  String get trainingSnapshot =>
      'This result keeps the plan that was executed.';

  @override
  String get trainingHeartUnavailable => 'Heart rate unavailable';

  @override
  String trainingHeartSummary(int max, int avg) {
    return 'Heart rate $max bpm max, $avg bpm average';
  }

  @override
  String get trainingRouteUnavailable => 'GPS route unavailable';

  @override
  String trainingTrackStored(int count) {
    return 'Track stored, $count points';
  }

  @override
  String trainingTrackPartial(int count) {
    return 'Track stored, $count points. The path is partial.';
  }

  @override
  String get trainingDistanceUnavailable => 'Distance unavailable';

  @override
  String trainingDistanceSummary(String km) {
    return 'Distance $km km';
  }

  @override
  String get trainingSpeedUnavailable => 'Speed unavailable';

  @override
  String trainingSpeedSummary(String speed) {
    return 'Top speed $speed km/h';
  }

  @override
  String get trainingRemove => 'Remove';

  @override
  String get trainingManual => 'Manual advance';

  @override
  String get trainingUncertain =>
      'This session cannot be shown. The stored record is uncertain.';

  @override
  String trainingSyncedCompleted(String name, String clock) {
    return '$name was completed and synchronized. Recorded $clock.';
  }

  @override
  String trainingSyncedEarly(String name, String clock) {
    return '$name was ended early and synchronized. Recorded $clock.';
  }

  @override
  String get trainingSyncedFromWatch => 'Synchronized from the watch';
}
