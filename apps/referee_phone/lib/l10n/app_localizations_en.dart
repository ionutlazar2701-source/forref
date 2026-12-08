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
  String get trainingNew => 'New Training';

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

  @override
  String get matchDetails => 'Match details';

  @override
  String get upcomingMatches => 'Upcoming matches';

  @override
  String get recordedMatches => 'Recorded matches';

  @override
  String get searchMatches => 'Search teams, competition or venue';

  @override
  String get noMatchingFixtures => 'No matches match these filters';

  @override
  String get allMatches => 'All matches';

  @override
  String get dataUnavailable => 'Unavailable';

  @override
  String get dataUncertain => 'Data could not be verified';

  @override
  String get matchLoadError => 'Match information could not be loaded';

  @override
  String get matchNotFound => 'Match not found';

  @override
  String get retryAction => 'Retry';

  @override
  String get matchFixture => 'Fixture';

  @override
  String get matchKickoffTime => 'Scheduled kick-off';

  @override
  String get matchAbbreviation => 'Abbreviation';

  @override
  String get matchPrimaryKit => 'Primary kit';

  @override
  String get matchSecondaryKit => 'Secondary kit';

  @override
  String get matchColourHex => 'Colour (RRGGBB)';

  @override
  String get matchRuleset => 'Ruleset';

  @override
  String get matchExtraTimeRequired => 'Extra time required';

  @override
  String get matchExtraTimeLength => 'Extra-time half length (minutes)';

  @override
  String get matchExtraTimeLocal => 'Extra-time duration is stored on the phone. The current Watch document carries the regulation duration.';

  @override
  String get matchUnknownFormat => 'Extra-time decision unresolved';

  @override
  String get matchUnknownRules => 'Ruleset unavailable or unsupported';

  @override
  String get matchCrew => 'Referee crew';

  @override
  String get matchMyRole => 'My role';

  @override
  String get matchSelectMyself => 'Select myself';

  @override
  String get matchProfileName => 'Profile name';

  @override
  String get matchTeamLibrary => 'Team Library';

  @override
  String get matchUseLibraryTeam => 'Select team from library';

  @override
  String get matchSaveLibraryTeam => 'Save team to library';

  @override
  String get matchLibrarySaved => 'Team saved to library';

  @override
  String get matchLibraryEmpty => 'No saved teams yet';

  @override
  String get matchLibraryPlayer => 'Select library player';

  @override
  String get matchLibraryOfficial => 'Select library official';

  @override
  String get matchLibraryNoEntries => 'No matching library entries';

  @override
  String get matchTeamOfficials => 'Team officials';

  @override
  String get matchAddOfficial => 'Add official';

  @override
  String get matchOfficialRole => 'Official role';

  @override
  String get matchStarter => 'Starter';

  @override
  String get matchSubstitute => 'Substitute';

  @override
  String get matchUnspecified => 'Unspecified';

  @override
  String get matchOptionalNotSupplied => 'Not supplied';

  @override
  String get matchSaveDraft => 'Save draft';

  @override
  String get matchSave => 'Save match';

  @override
  String get matchEdit => 'Edit match';

  @override
  String get matchDraft => 'Draft';

  @override
  String get matchPrepared => 'Prepared locally';

  @override
  String get matchPreparation => 'Preparation';

  @override
  String get matchLocked => 'Editing is closed for this match';

  @override
  String get matchPrepareForWatch => 'Prepare for Watch';

  @override
  String get matchWatchTransfer => 'Watch transfer';

  @override
  String get matchWatchUnconfirmed => 'Watch storage unconfirmed';

  @override
  String get matchWatchIssued => 'Document issued · Watch storage unconfirmed';

  @override
  String get matchWatchOffered => 'Offered to Watch · storage unconfirmed';

  @override
  String get matchWatchLegacyReceipt => 'Watch configuration receipt recorded (legacy)';

  @override
  String get matchWatchUnavailable => 'Watch offer unavailable';

  @override
  String get matchWatchSaveFirst => 'Save a valid match before preparing it for Watch';

  @override
  String get matchValidTeam => 'Enter a team name of up to 80 characters';

  @override
  String get matchDifferentTeams => 'Choose two different teams';

  @override
  String get matchValidDuration => 'Enter a positive duration in whole minutes';

  @override
  String get matchValidColour => 'Enter a six-digit hexadecimal colour';

  @override
  String get matchDuplicateNumber => 'This shirt number already exists in this squad';

  @override
  String get matchValidNumber => 'Enter a shirt number from 1 to 99';

  @override
  String get matchPlayerRequired => 'Enter a name or shirt number';

  @override
  String get matchOfficialRequired => 'Enter the official\'s name and role';

  @override
  String get matchDuplicateOfficial => 'This official already exists for this team';

  @override
  String get matchSaveFailed => 'Changes could not be saved';

  @override
  String get matchOverview => 'Overview';

  @override
  String get matchEvents => 'Match events';

  @override
  String get matchStatistics => 'Match statistics';

  @override
  String get matchPhysical => 'Physical performance';

  @override
  String get matchWarmup => 'Pre-match warm-up';

  @override
  String get matchReport => 'Match report';

  @override
  String get matchFinalScore => 'Final playing score';

  @override
  String get matchHalfTimeScore => 'Half-time score';

  @override
  String get matchRecordedDuration => 'Recorded duration';

  @override
  String get matchConfiguredDuration => 'Configured half duration';

  @override
  String get matchResultUnverified => 'Result unverified';

  @override
  String get matchOfficialRecordsMissing => 'Official Watch records are unavailable locally';

  @override
  String get matchLegacyEvents => 'Historical local events';

  @override
  String get matchRehearsalOnly => 'Rehearsal received · official results unavailable';

  @override
  String get matchCoverage => 'Event counts reflect available records. Complete totals are unverified.';

  @override
  String get matchNoEvents => 'No available events';

  @override
  String get matchEventType => 'Event category';

  @override
  String get matchEventTeam => 'Event team';

  @override
  String get matchAllEvents => 'All events';

  @override
  String get matchUncertainMinute => 'Match minute unavailable';

  @override
  String get matchSecondCautionDismissal => 'Dismissal after second caution';

  @override
  String get matchNoPhysical => 'No eligible match activity data is available';

  @override
  String get matchNoWarmup => 'No synchronized warm-up is linked to this match';

  @override
  String get matchLocalOnlyFields => 'Fixture details, kit colours, crew and team officials are stored on Mobile. The Watch document carries teams, players, regulation duration and supported rules.';

  @override
  String get matchRoleLeft => 'Field role';

  @override
  String get matchSetProfile => 'Set profile name';

  @override
  String get matchClear => 'Clear';

  @override
  String get matchWarmupSource => 'Training sessions cannot currently be assigned to this match.';

  @override
  String get matchRecordPeriodStart => 'Period started';

  @override
  String get matchRecordPeriodEnd => 'Period ended';

  @override
  String get matchRecordAbandoned => 'Match abandoned';

  @override
  String get matchRecordIncident => 'Recorded incident';

  @override
  String get matchExtraTimeResult => 'Extra-time result';

  @override
  String get matchShootoutResult => 'Penalty shoot-out result';

  @override
  String get matchRecordLifecycle => 'Match lifecycle';

  @override
  String get matchRulesEnabled => 'Enabled';

  @override
  String get matchRulesDisabled => 'Disabled';

  @override
  String get trainNext => 'Next Session';

  @override
  String get trainWeek => 'This Week';

  @override
  String get trainLatest => 'Latest Session';

  @override
  String get trainPlans => 'My Plans';

  @override
  String get trainTemplates => 'Template Library';

  @override
  String get trainNoNext => 'No upcoming training is scheduled.';

  @override
  String get trainNoRecord => 'No recorded session. Activity without a Watch recording does not appear here.';

  @override
  String get trainPlanned => 'Planned';

  @override
  String get trainRecorded => 'Recorded';

  @override
  String get trainUnknownDuration => 'Duration depends on manual completion';

  @override
  String get trainSchedule => 'Scheduled date';

  @override
  String get trainUnscheduled => 'No date scheduled';

  @override
  String get trainBuilder => 'Training Builder';

  @override
  String get trainCategory => 'Category';

  @override
  String get trainIntervals => 'Intervals';

  @override
  String get trainSpeed => 'Speed';

  @override
  String get trainEndurance => 'Endurance';

  @override
  String get trainAgility => 'Agility';

  @override
  String get trainRecovery => 'Recovery';

  @override
  String get trainFitnessTest => 'Fitness Test';

  @override
  String get trainAllCategories => 'All categories';

  @override
  String get trainSearch => 'Search';

  @override
  String get trainNoResults => 'No results match the current filters.';

  @override
  String get trainLocalError => 'Local training data could not be read.';

  @override
  String get trainResume => 'Resume Draft';

  @override
  String get trainDraft => 'Save Draft';

  @override
  String get trainDraftSaved => 'Draft saved';

  @override
  String get trainDiscard => 'Discard Changes';

  @override
  String get trainContinue => 'Continue Editing';

  @override
  String get trainUnsaved => 'Save your draft or discard your changes before leaving.';

  @override
  String get trainSaveSession => 'Save Session';

  @override
  String get trainNameRequired => 'Enter a name.';

  @override
  String get trainCategoryRequired => 'Choose a category.';

  @override
  String get trainBlocksRequired => 'Add at least one block.';

  @override
  String get trainInvalidPlan => 'The structure does not fit the supported training format.';

  @override
  String get trainBlockRole => 'Block type';

  @override
  String get trainGroupName => 'Group name';

  @override
  String get trainCompletion => 'Completion method';

  @override
  String get trainTimed => 'Timed';

  @override
  String get trainDurationInvalid => 'Enter a positive duration up to 3 hours and seconds from 0 to 59.';

  @override
  String get trainRepeatInvalid => 'Enter between 2 and 30 repetitions.';

  @override
  String get trainEasyRun => 'Easy running';

  @override
  String get trainRun => 'Running';

  @override
  String get trainSprint => 'Sprint';

  @override
  String get trainWalk => 'Walking';

  @override
  String get trainMobility => 'Dynamic mobility';

  @override
  String get trainLateral => 'Lateral movement';

  @override
  String get trainBackward => 'Backward running';

  @override
  String get trainChangeDirection => 'Change of direction';

  @override
  String get trainStanding => 'Standing recovery';

  @override
  String get trainStretch => 'Stretching';

  @override
  String get trainCustom => 'Custom activity';

  @override
  String get trainSaveChanges => 'Save Changes';

  @override
  String get trainAddGroup => 'Add Repeat Group';

  @override
  String get trainEdit => 'Edit Plan';

  @override
  String get trainDuplicate => 'Duplicate Plan';

  @override
  String get trainDuplicateBlock => 'Duplicate Block';

  @override
  String get trainMoveUp => 'Move up';

  @override
  String get trainMoveDown => 'Move down';

  @override
  String get trainPreview => 'Structure Preview';

  @override
  String get trainOneRepetition => 'One repetition';

  @override
  String get trainGroupTotal => 'Group total';

  @override
  String get trainPlanDetails => 'Training Plan Details';

  @override
  String get trainSort => 'Sort by';

  @override
  String get trainRecent => 'Recently used';

  @override
  String get trainAZ => 'Name A–Z';

  @override
  String get trainDuration => 'Duration';

  @override
  String get trainExecutions => 'Recorded executions';

  @override
  String get trainLastExecution => 'Last execution';

  @override
  String get trainViewExecutions => 'View Executions';

  @override
  String get trainViewPlan => 'View Plan';

  @override
  String get trainArchive => 'Archive Plan';

  @override
  String get trainArchived => 'Archived';

  @override
  String get trainUseTemplate => 'Use Template';

  @override
  String get trainTemplateIntervals => 'Interval conditioning';

  @override
  String get trainTemplateIntervalsDesc => 'Six running intervals with walking recoveries.';

  @override
  String get trainTemplateSprints => 'Repeated sprints';

  @override
  String get trainTemplateSprintsDesc => 'Short sprints with walking between efforts.';

  @override
  String get trainTemplateEndurance => 'Aerobic endurance';

  @override
  String get trainTemplateEnduranceDesc => 'Steady running with an easy warm-up and cooldown.';

  @override
  String get trainTemplateAgility => 'Change of direction';

  @override
  String get trainTemplateAgilityDesc => 'Repeat changes of direction with standing recovery.';

  @override
  String get trainTemplateRecovery => 'Recovery session';

  @override
  String get trainTemplateRecoveryDesc => 'Easy movement with walking and stretching.';

  @override
  String get trainTemplateFitness => 'Fitness test preparation';

  @override
  String get trainTemplateFitnessDesc => 'Practice alternating timed efforts and recovery.';

  @override
  String get trainPrepare => 'Prepare for Watch';

  @override
  String get trainPrepareUpdated => 'Prepare Updated Plan';

  @override
  String get trainReviewCompatibility => 'Review Compatibility';

  @override
  String get trainCompatible => 'Compatible with the current Watch training format.';

  @override
  String get trainTooManySteps => 'The Watch execution format supports up to 400 expanded activities. Reduce the number of blocks or repetitions.';

  @override
  String get trainTarget => 'Target watch';

  @override
  String get trainPairMissing => 'No verified watch association.';

  @override
  String get trainExchangeDisabled => 'Training exchange is unavailable in this build.';

  @override
  String get trainListenerReady => 'Phone listener available. Watch connection is unconfirmed.';

  @override
  String get trainListenerOffline => 'Phone listener unavailable.';

  @override
  String get trainReceiptPending => 'Offered. Watch storage is unconfirmed.';

  @override
  String get trainOutdated => 'An earlier revision was confirmed on this watch.';

  @override
  String get trainOfferChanged => 'The plan changed. Review the current revision before sending.';

  @override
  String get trainVersion => 'Plan revision';

  @override
  String get trainList => 'List';

  @override
  String get trainCalendar => 'Calendar';

  @override
  String get trainDateRange => 'Date range';

  @override
  String get trainPrevious => 'Previous month';

  @override
  String get trainNextMonth => 'Next month';

  @override
  String get trainSelectCompare => 'Select for comparison';

  @override
  String get trainCompare => 'Compare Sessions';

  @override
  String get trainSelectTwo => 'Select two distinct recorded sessions to compare.';

  @override
  String get trainDetails => 'Session Details';

  @override
  String get trainOverview => 'Session Overview';

  @override
  String get trainExecution => 'Training Execution';

  @override
  String get trainMovement => 'Movement Analysis';

  @override
  String get trainRoute => 'GPS Route';

  @override
  String get trainHeatmap => 'GPS Fix Density';

  @override
  String get trainRouteScope => 'This geographic view uses recorded fixes. Gaps remain open.';

  @override
  String get trainSampledSpeed => 'Average speed over observed GPS segments';

  @override
  String get trainSampledDistance => 'Distance over observed GPS segments';

  @override
  String get trainCoverage => 'Data Sources & Coverage';

  @override
  String get trainSource => 'FORREF Watch';

  @override
  String get trainPartial => 'Partial recording coverage';

  @override
  String get trainGpsCoverage => 'Distance and top speed describe accepted GPS segments.';

  @override
  String get trainIntervalsAnalysis => 'Interval Analysis';

  @override
  String get trainNoIntervals => 'No work or recovery intervals in this recording.';

  @override
  String get trainHeart => 'Heart Rate Analysis';

  @override
  String get trainHeartAvg => 'Average heart rate';

  @override
  String get trainHeartMax => 'Maximum heart rate';

  @override
  String get trainHeartScope => 'Heart-rate averages and maxima describe recorded samples. This format has no timestamps or per-block heart-rate measurements.';

  @override
  String get trainUnobserved => 'Unobserved';

  @override
  String get trainRepeatRecorded => 'Recorded repetitions';

  @override
  String get trainReference => 'Reference Session';

  @override
  String get trainComparison => 'Comparison Session';

  @override
  String get trainSameStructure => 'The sessions have the same planned structure.';

  @override
  String get trainDifferentStructure => 'The sessions have different planned structures. Interval differences are unavailable.';

  @override
  String get trainNotComparable => 'Comparable measurement unavailable';

  @override
  String get trainDifference => 'Difference';

  @override
  String get trainChangeSession => 'Change Selected Session';

  @override
  String get trainPercentUnavailable => 'Percentage unavailable for a zero reference.';

  @override
  String get trainWarmupAssign => 'Assign Warm-up to Match';

  @override
  String get trainWarmupChange => 'Change Assigned Warm-up';

  @override
  String get trainWarmupRemove => 'Remove Assignment';

  @override
  String get trainWarmupCreate => 'Create Warm-up Plan';

  @override
  String get trainWarmupPrepare => 'Prepare Warm-up for Watch';

  @override
  String get trainWarmupLink => 'Link Recorded Warm-up';

  @override
  String get trainWarmupNoExecution => 'No recorded warm-up is linked to this match.';

  @override
  String get trainWarmupNoEligible => 'No unlinked recorded execution matches this exact plan revision.';

  @override
  String get trainWarmupRevision => 'The assigned revision differs from the current plan. Assign the updated plan to prepare it.';

  @override
  String get trainAssociatedMatch => 'Associated match';

  @override
  String get trainConfirm => 'Confirm';

  @override
  String trainWeekSummary(int count, String duration) {
    return '$count recorded sessions · $duration recorded';
  }

  @override
  String get trainWarmupAssociationHelp => 'The current Watch format records the training plan. Select the execution that you performed as this match’s warm-up.';

  @override
  String get trainShowArchived => 'Show archived plans';

  @override
  String get trainUnknownCategory => 'Category unavailable';

  @override
  String get trainRouteMap => 'Geographic view';

  @override
  String get trainDurationChart => 'Planned and recorded duration';

  @override
  String get trainSpeedChart => 'Observed GPS speed by work interval';

  @override
  String get trainReferenceSelect => 'Select Reference Session';

  @override
  String get trainComparisonSelect => 'Select Comparison Session';

  @override
  String get trainDraftRetained => 'Session saved. The earlier draft could not be removed.';

  @override
  String get trainEditBlock => 'Edit Block';

  @override
  String get trainWatchCapacity => 'This plan’s expanded recording exceeds Watch storage capacity. Shorten the structure or reduce repetitions.';
}
