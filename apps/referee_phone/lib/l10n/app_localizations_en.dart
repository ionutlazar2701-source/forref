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
  String get watchRehearsalReceived => 'Match received from watch';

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
      'Offer open for five minutes. Run Sync from Watch Home.';

  @override
  String get watchDocumentAssociation =>
      'A verified visual pairing is required.';

  @override
  String get watchDocumentCapacity =>
      'Three offers are open. Run Sync on the watch or wait for an offer to expire.';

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
  String get trainingSend => 'Queue for Watch Sync';

  @override
  String get trainingStored => 'Stored on the watch';

  @override
  String get trainingWaiting =>
      'Run Sync from Watch Home. Storage is confirmed here when the watch reports it.';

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
  String get matchWatchStored =>
      'Watch confirmed storage of this match configuration';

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
  String get matchRehearsalOnly => 'Match received from watch';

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
  String get trainReceiptPending => 'Queued. Run Sync from Watch Home. Watch storage is unconfirmed.';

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
  String get trainHeartScope => 'Each point is a recorded change at the elapsed time since start.';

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
  String get trainWarmupAssociationHelp => 'Sync the watch to send this warm-up to the match menu. Choose WARM-UP on your watch. The result syncs with the match.';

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

  @override
  String get perfTitle => 'Performance';

  @override
  String get perfFour => 'Last 4 weeks';

  @override
  String get perfEight => 'Last 8 weeks';

  @override
  String get perfSeason => 'Season';

  @override
  String get perfSeasonDates => 'Set season dates';

  @override
  String get perfSeasonMissing => 'Choose the first and last day of the season to analyze it.';

  @override
  String get perfActivity => 'Your Activity';

  @override
  String get perfTimeline => 'Activity Over Time';

  @override
  String get perfTraining => 'Training Performance';

  @override
  String get perfOfficiating => 'Officiating Activity';

  @override
  String get perfMinutes => 'Minutes';

  @override
  String get perfSessions => 'Recorded training sessions';

  @override
  String get perfMatches => 'Recorded football matches';

  @override
  String get perfDuration => 'Recorded training duration';

  @override
  String get perfWarmMatches => 'Matches with a recorded warm-up';

  @override
  String get perfVolume => 'Volume';

  @override
  String get perfDistance => 'Distance';

  @override
  String get perfSpeed => 'Speed';

  @override
  String get perfHeart => 'Heart Rate';

  @override
  String get perfEvents => 'Event Statistics';

  @override
  String get perfPhysical => 'Physical';

  @override
  String get perfPreparation => 'Preparation';

  @override
  String get perfOffline => 'Read errors affect some of these records.';

  @override
  String get perfUndated => 'Some match records cannot be placed in this period or verified.';

  @override
  String get perfNoActivity => 'No recorded activity in this period.';

  @override
  String get perfNoMatches => 'No records match the selected filters.';

  @override
  String get perfUnknown => 'Unclassified';

  @override
  String get perfCategorySourceMissing => 'Training categories could not be read.';

  @override
  String get perfMeanWeek => 'Average recorded minutes per week';

  @override
  String get perfActiveWeeks => 'Weeks with a recorded training session';

  @override
  String get perfWeeklyDuration => 'Weekly recorded training duration';

  @override
  String get perfWeeklySessions => 'Weekly recorded training sessions';

  @override
  String get perfCategoryVolume => 'Recorded duration by category';

  @override
  String get perfTotalDistance => 'Total eligible distance';

  @override
  String get perfWeeklyDistance => 'Weekly eligible distance';

  @override
  String get perfDistanceSessions => 'Sessions with eligible distance';

  @override
  String get perfPlan => 'Training plan';

  @override
  String get perfStructure => 'Comparable structure';

  @override
  String get perfRevision => 'Revision';

  @override
  String get perfMeanSpeed => 'Mean session average speed';

  @override
  String get perfCombinedSpeed => 'Combined eligible distance and time speed';

  @override
  String get perfLowSpeed => 'Lowest session average speed';

  @override
  String get perfHighSpeed => 'Highest session average speed';

  @override
  String get perfFirstSpeed => 'First eligible session speed';

  @override
  String get perfLastSpeed => 'Latest eligible session speed';

  @override
  String get perfDelta => 'Change from first to latest';

  @override
  String get perfPercentDelta => 'Percentage change from first to latest';

  @override
  String get perfMeanHeart => 'Mean session average heart rate';

  @override
  String get perfLowHeart => 'Lowest session average heart rate';

  @override
  String get perfHighHeart => 'Highest session average heart rate';

  @override
  String get perfMaxHeart => 'Maximum recorded heart rate';

  @override
  String get perfHeartTrend => 'Session heart rate over time';

  @override
  String get perfSpeedTrend => 'Session average speed over time';

  @override
  String get perfPaired => 'Speed and heart rate for the same sessions';

  @override
  String get perfAllRoles => 'All roles';

  @override
  String get perfMainRole => 'Main referee';

  @override
  String get perfAssistantRole => 'Assistant referee';

  @override
  String get perfOtherRole => 'Other recorded role';

  @override
  String get perfUnknownRole => 'Unknown role';

  @override
  String get perfAllCompetitions => 'All competitions';

  @override
  String get perfUnknownCompetition => 'Unknown competition';

  @override
  String get perfCompetitionCount => 'Distinct recorded competitions';

  @override
  String get perfRoleSplit => 'Matches by role';

  @override
  String get perfCompetitionSplit => 'Matches by competition';

  @override
  String get perfPlaying => 'Eligible recorded playing time';

  @override
  String get perfMonthly => 'Recorded matches by month';

  @override
  String get perfOtherEvents => 'Other events';

  @override
  String get perfKnownEvents => 'Known accepted events';

  @override
  String get perfVerifiedEvents => 'Verified event total';

  @override
  String get perfMeanEvents => 'Average events per eligible match';

  @override
  String get perfEventCoverage => 'Verified matches for this event category';

  @override
  String get perfMeanMatchDistance => 'Mean distance per eligible match';

  @override
  String get perfMatchSpeed => 'Match average speed';

  @override
  String get perfMatchTopSpeed => 'Match maximum speed';

  @override
  String get perfMatchHeart => 'Mean recorded match heart rate';

  @override
  String get perfMatchPeak => 'Maximum recorded match heart rate';

  @override
  String get perfWarmDuration => 'Recorded warm-up duration';

  @override
  String get perfWarmCount => 'Recorded warm-up executions';

  @override
  String get perfWarmAverage => 'Average recorded warm-up duration';

  @override
  String get perfWarmRecent => 'Recent Preparation';

  @override
  String get perfKnownVsVerified => 'Known and verified event totals are separate. Match coverage says how many matches contributed a verified total.';

  @override
  String get perfPhysicalMissing => 'No compatible watch measurements were received for this selection.';

  @override
  String get perfPlayingMissing => 'An exact, admitted playing duration is unavailable. Configured duration does not contribute.';

  @override
  String get perfWarmMissing => 'A missing warm-up record leaves preparation unknown.';

  @override
  String get perfWarmPolicy => 'The denominator for average warm-up duration has not been approved.';

  @override
  String get perfComparison => 'Compare first and latest eligible sessions';

  @override
  String get perfIncomplete => 'Interrupted or incomplete';

  @override
  String get perfOfficial => 'Committed Match Memory';

  @override
  String get perfArchiveSource => 'Local match archive';

  @override
  String get perfUnknownDate => 'Date unavailable';

  @override
  String get perfMatchScope => 'Counts each recorded match once by its scheduled date. Official records take precedence over the watch journal. Unplayed fixtures are excluded.';

  @override
  String get perfTrainingScope => 'Counts each independent recorded execution once, using its local start date. Explicitly linked warm-ups are excluded.';

  @override
  String get perfDurationMethod => 'Adds recorded active duration, excluding training pauses. Planned duration does not contribute.';

  @override
  String get perfWeekMethod => 'Adds recorded active duration. The weekly average divides by the full date range in days divided by seven. The chart starts at the selected range start.';

  @override
  String get perfDistanceMethod => 'Overview adds the distances measured for the selected sources, including partial recordings. Training analysis totals include only sessions in which accepted GPS segments cover active time.';

  @override
  String get perfSpeedMethod => 'Uses average GPS speed over eligible recorded active time for sessions with the same plan and training structure. A mean gives each session equal weight.';

  @override
  String get perfCombinedMethod => 'Divides the eligible GPS distance by the corresponding observed active time across contributing sessions. Longer sessions have greater weight.';

  @override
  String get perfHeartMethod => 'Each eligible session contributes its watch-recorded mean with equal weight. The session graph shows timestamped changes when available. Identical plans do not guarantee identical coverage.';

  @override
  String get perfEventsMethod => 'Uses official records when available. Watch events contribute to recorded counts only. Verified averages require official evidence for that event type.';

  @override
  String get perfWarmMethod => 'Counts distinct recorded matches with a readable execution linked to the match. Duration sums the recorded active time of contributing warm-ups and remains separate from playing time.';

  @override
  String get perfCoveredMeaning => 'Coverage describes the known records in this selection. It does not measure activity outside the available records or sensor accuracy.';

  @override
  String get perfMethodology => 'Methodology';

  @override
  String get perfMethodVersion => 'Performance methodology v1';

  @override
  String get perfRecords => 'Records';

  @override
  String get perfCoverage => 'Coverage';

  @override
  String get perfIncluded => 'Included';

  @override
  String get perfPartial => 'Partial';

  @override
  String get perfUnavailable => 'Unavailable';

  @override
  String get perfPending => 'Verification pending';

  @override
  String get perfConflict => 'Conflicting information';

  @override
  String get perfVerifiedZero => 'Verified zero';

  @override
  String get perfIncludedOnly => 'Included records only';

  @override
  String get perfFilterContext => 'Applied filters';

  @override
  String get perfUnits => 'Distance and speed units';

  @override
  String get perfMetricUnits => 'Kilometers and km/h';

  @override
  String get perfImperialUnits => 'Miles and mph';

  @override
  String get perfScope => 'Selected date range';

  @override
  String get perfNoVerification => 'Category-specific completeness evidence is unavailable for this source.';

  @override
  String get perfTrendContext => 'Each observation is tied to a recorded session. Gaps remain unmeasured.';

  @override
  String get perfNoWarmupLink => 'No readable linked warm-up in this match.';

  @override
  String get perfMatchDurationContext => 'Role is shown alongside the result. Comparisons requiring recorded playing time need eligible temporal evidence.';

  @override
  String get perfHeartVariation => 'Variation in session average heart rate';

  @override
  String get perfRequiresPair => 'At least two eligible sessions are required.';

  @override
  String get perfSelection => 'Select a comparable set of executions.';

  @override
  String get perfRole => 'Referee role';

  @override
  String get perfGoals => 'Goals';

  @override
  String get perfYellow => 'Yellow cards';

  @override
  String get perfRed => 'Red cards';

  @override
  String get perfSubstitutions => 'Substitutions';

  @override
  String get perfActiveWeekMethod => 'Counts seven-day buckets containing at least one recorded independent session. The last bucket may contain fewer days.';

  @override
  String get perfChangeMethod => 'Subtracts the first eligible value from the latest. Percentage divides the difference by the first value. Two eligible measurements and a nonzero reference are required for percentage change.';

  @override
  String get perfCompetitionMethod => 'Counts distinct available competition labels stored with the selected matches. Unknown competitions remain visible in the distribution.';

  @override
  String get accountTitle => 'My Account';

  @override
  String get accountProfile => 'Referee Profile';

  @override
  String get accountSetUp => 'Set Up Profile';

  @override
  String get accountEdit => 'Edit Profile';

  @override
  String get accountLocal => 'Local profile';

  @override
  String get accountLegacy => 'Saved name · profile setup available';

  @override
  String get accountNoProfile => 'Profile not set up';

  @override
  String get accountPersonal => 'Personal';

  @override
  String get accountDevices => 'Devices';

  @override
  String get accountSync => 'Devices & Sync';

  @override
  String get accountWatchPrefs => 'Watch Preferences';

  @override
  String get accountDataSecurity => 'Data & Security';

  @override
  String get accountPrivacy => 'Data & Privacy';

  @override
  String get accountBackup => 'Backup & Restore';

  @override
  String get accountDiagnostics => 'Diagnostics & Recovery';

  @override
  String get accountSupport => 'Help & Support';

  @override
  String get accountGuide => 'Field Guide';

  @override
  String get accountAbout => 'About FORREF';

  @override
  String get accountAttention => 'Needs Attention';

  @override
  String get accountLimited => 'Limited Visibility';

  @override
  String get accountRecoveryRequired => 'Recovery Required';

  @override
  String get accountUnavailable => 'Not available in this build';

  @override
  String get accountReadFailed => 'Local information could not be read.';

  @override
  String get accountSaveFailed => 'Changes could not be saved.';

  @override
  String get accountSaved => 'Saved on this phone';

  @override
  String get accountFirst => 'First name';

  @override
  String get accountLast => 'Last name';

  @override
  String get accountCountry => 'Country';

  @override
  String get accountAssociation => 'Referee association';

  @override
  String get accountRole => 'Primary referee role';

  @override
  String get accountLevel => 'Competition level';

  @override
  String get accountGrassroots => 'Grassroots';

  @override
  String get accountRegional => 'Regional';

  @override
  String get accountNational => 'National';

  @override
  String get accountInternational => 'International';

  @override
  String get accountOther => 'Other';

  @override
  String get accountFourth => 'Fourth official';

  @override
  String get accountSince => 'Refereeing since';

  @override
  String get accountInvalidYear => 'Enter a valid year up to this year.';

  @override
  String get accountRequiredName => 'Enter a name.';

  @override
  String get accountNameLength => 'First and last names together may contain up to 80 characters.';

  @override
  String get accountLicence => 'Referee licence number';

  @override
  String get accountLicenceGate => 'Licence numbers require an approved data protection policy.';

  @override
  String get accountSelfDeclared => 'Your profile is self-declared and stored on this phone.';

  @override
  String get accountUnsaved => 'Discard your unsaved changes?';

  @override
  String get accountSaveProfile => 'Save Profile';

  @override
  String get accountAppearance => 'Appearance & Localization';

  @override
  String get accountTheme => 'Appearance';

  @override
  String get accountLight => 'Light';

  @override
  String get accountDark => 'Dark';

  @override
  String get accountSystem => 'System';

  @override
  String get accountTimeFormat => 'Time format';

  @override
  String get account24 => '24-hour';

  @override
  String get account12 => '12-hour';

  @override
  String get accountUnits => 'Measurement units';

  @override
  String get accountMetric => 'Metric';

  @override
  String get accountImperial => 'Imperial';

  @override
  String get accountPace => 'Pace';

  @override
  String get accountDuration => 'Duration';

  @override
  String get accountSpeed => 'Average speed';

  @override
  String get accountPreview => 'Preview';

  @override
  String get accountEmptyOption => 'Unspecified';

  @override
  String get accountYourWatch => 'Your Watch';

  @override
  String get accountAddDevice => 'Add a Device';

  @override
  String get accountManageDevice => 'Manage Device';

  @override
  String get accountCapabilities => 'Device Capabilities';

  @override
  String get accountDeviceInfo => 'Device Information';

  @override
  String get accountRename => 'Rename Device';

  @override
  String get accountNickname => 'Device nickname';

  @override
  String get accountRemove => 'Remove Device';

  @override
  String get accountRemoveGate => 'Removal requires proof that the watch is idle and that no records are unresolved. Mobile cannot verify both states.';

  @override
  String get accountTarget => 'Associated installation';

  @override
  String get accountModel => 'Watch model';

  @override
  String get accountWatchVersion => 'Watch app version';

  @override
  String get accountWatchStorage => 'Available Watch storage';

  @override
  String get accountAssociationState => 'Association';

  @override
  String get accountConnectionState => 'Current connection';

  @override
  String get accountConnectionUnknown => 'Current Watch reachability is unverified.';

  @override
  String get accountLastContact => 'Last confirmed communication';

  @override
  String get accountLastTransfer => 'Last observed transfer';

  @override
  String get accountSend => 'Prepare for Watch';

  @override
  String get accountReceive => 'Watch Results';

  @override
  String get accountTransferHistory => 'Transfer History';

  @override
  String get accountOfferPending => 'Offered · storage unconfirmed';

  @override
  String get accountPreparedReply => 'Document prepared for the Watch · Watch storage unconfirmed';

  @override
  String get accountSyncGate => 'The existing Watch exchange is available in supported debug builds.';

  @override
  String get accountRecordSource =>
      'Keep this app and Zepp open. Start Sync from the watch home screen to transfer match details, events, activity, training plans and results.';

  @override
  String get accountTrainingRetention =>
      'Sync from the training result screen to keep a copy on the watch until you choose Delete. Home Sync removes results it sends after the phone confirms receipt.';

  @override
  String get accountNoTransfers => 'No transfer evidence is available on this phone.';

  @override
  String get accountFreshSetup => 'Review the five characters on the Watch and confirm only if they match this phone.';

  @override
  String get accountDeviceWarning => 'Association establishes the device identity. Official execution and physical capabilities require separate evidence.';

  @override
  String get accountNotEstablished => 'Not Established';

  @override
  String get accountSupported => 'Supported';

  @override
  String get accountIndependentTime => 'Independent match timing';

  @override
  String get accountSportingCapture => 'Match event recording';

  @override
  String get accountDurability => 'Durable local storage';

  @override
  String get accountTrainExecution => 'Training execution';

  @override
  String get accountConfigTransfer => 'Configuration transfer';

  @override
  String get accountResultTransfer => 'Recorded result transfer';

  @override
  String get accountHaptics => 'Haptics';

  @override
  String get accountGesture => 'Gesture Capture';

  @override
  String get accountVoice => 'Voice Record';

  @override
  String get accountWatchDisplay => 'Display';

  @override
  String get accountWatchElapsed => 'Elapsed';

  @override
  String get accountWatchRemaining => 'Remaining';

  @override
  String get accountWatchSecond => 'Second Half Display';

  @override
  String get accountWatchContinuous => 'Continuous';

  @override
  String get accountWatchRelative => 'Period-relative';

  @override
  String get accountWatchTimeout => 'Screen timeout';

  @override
  String get accountWatchWrist => 'Wake on wrist';

  @override
  String get accountWatchOrientation => 'Screen orientation';

  @override
  String get accountWatchVibration => 'Vibration intensity';

  @override
  String get accountWatchTouch => 'Touch feedback';

  @override
  String get accountWatchEvent => 'Event confirmation';

  @override
  String get accountWatchAlerts => 'Alerts';

  @override
  String get accountWatchCritical => 'Critical warnings remain mandatory.';

  @override
  String get accountWatchHapticGuide => 'Interaction, saved event, reminder, critical warning and failed action are separate feedback categories.';

  @override
  String get accountWatchDraft => 'Save local draft';

  @override
  String get accountWatchDraftOnly => 'Save a draft on this phone, then apply it and start Sync on the watch for confirmation.';

  @override
  String get accountWatchApply => 'Apply to Watch';

  @override
  String get accountWatchRead => 'Read Current Watch Preferences';

  @override
  String get accountWatchBeyond => 'After the configured regulation boundary';

  @override
  String get accountWatchUncertain => 'Temporal evidence uncertain';

  @override
  String get accountWatchExample => 'Illustration: 45-minute halves · second half';

  @override
  String get accountWatchSecondary => 'Visible for elapsed time. The saved half preference is retained.';

  @override
  String get accountLocalData => 'Local Data';

  @override
  String get accountStorageMetrics => 'Physical measurements';

  @override
  String get accountStorageProfile => 'Profile and settings';

  @override
  String get accountStorageTemporary => 'Temporary data';

  @override
  String get accountEmbedded => 'Stored inside training executions and counted under Training.';

  @override
  String get accountStorageScope => 'Measured sizes cover recognized files in app storage.';

  @override
  String get accountPermissions => 'Permissions';

  @override
  String get accountNearby => 'Bluetooth / Nearby Devices';

  @override
  String get accountLocation => 'Location';

  @override
  String get accountFileAccess => 'File access';

  @override
  String get accountPermissionGranted => 'Granted';

  @override
  String get accountPermissionDenied => 'Denied';

  @override
  String get accountPermissionUnused => 'This build does not request this permission.';

  @override
  String get accountSystemSettings => 'Open System Settings';

  @override
  String get accountExport => 'Export Available Data';

  @override
  String get accountExportGate => 'No approved file export is available for this source. You can consult your records in Matches and Train.';

  @override
  String get accountClearTemp => 'Clear Temporary Data';

  @override
  String get accountClearGate => 'No eligible regenerable files have been identified.';

  @override
  String get accountLeave => 'Leave FORREF';

  @override
  String get accountRemovalPolicy => 'Permanent removal requires an approved privacy and retention policy.';

  @override
  String get accountOfflinePrivacy => 'Matches, training, profiles and settings use local application storage. Intentional Watch exchange and sharing are separate actions.';

  @override
  String get accountProtection => 'Local storage does not establish archive encryption. Review what you choose to share.';

  @override
  String get accountCreateBackup => 'Create Backup';

  @override
  String get accountRestoreBackup => 'Restore Backup';

  @override
  String get accountLastBackup => 'Last verified backup';

  @override
  String get accountFullBackup => 'Proposed full backup';

  @override
  String get accountEssentialBackup => 'Proposed essential backup';

  @override
  String get accountFullScope => 'Profile, preferences, team library, match history, training plans, results and available measurements.';

  @override
  String get accountEssentialScope => 'Profile, preferences and records needed to preserve historical integrity.';

  @override
  String get accountBackupGate => 'Archive protection, recovery password handling and verified restoration are awaiting approval. Records held only on Watch are outside a Mobile backup.';

  @override
  String get accountRestoreGate => 'Restore requires a verified empty destination and a compatible protected archive. Device credentials and current authority require separate reconciliation.';

  @override
  String get accountRunChecks => 'Run Available Checks';

  @override
  String get accountLastCheck => 'Last completed check';

  @override
  String get accountCheckRecords => 'Readable local records';

  @override
  String get accountPending => 'Pending transfer';

  @override
  String get accountWatchPending => 'Watch-only records and executions';

  @override
  String get accountReconciliation => 'Record reconciliation';

  @override
  String get accountRecoveryHistory => 'Recovery History';

  @override
  String get accountNoRecovery => 'No recoveries are recorded by this build.';

  @override
  String get accountLost => 'Lost or Unavailable Watch';

  @override
  String get accountLostHelp => 'Unreturned records may remain on the Watch. Keep historical records and re-check the device if available. A controlled retirement process is unavailable.';

  @override
  String get accountDiagnosticReport => 'Diagnostic Report';

  @override
  String get accountShare => 'Share Diagnostic Report';

  @override
  String get accountSafeReport => 'This report contains technical status and issue categories only.';

  @override
  String get accountNoIssues => 'No Known Issues';

  @override
  String get accountCheckLimit => 'Local files and existing receipt evidence were inspected. Live reachability, free storage and record completeness remain separate checks.';

  @override
  String get accountTroubleshoot => 'Troubleshooting';

  @override
  String get accountContact => 'Contact Support';

  @override
  String get accountVersion => 'Mobile app version';

  @override
  String get accountLegal => 'Terms of Use';

  @override
  String get accountLicences => 'Third-party licences';

  @override
  String get accountMotto => 'Precision. Authority. Calm.';

  @override
  String get accountBuilt => 'Built for referees.';

  @override
  String get accountMission => 'To equip referees with reliable tools that strengthen their preparation, support their authority on the field and empower their professional development.';

  @override
  String get accountGuideStart => 'Getting Started';

  @override
  String get accountGuideOfficiating => 'Officiating';

  @override
  String get accountGuideTraining => 'Training';

  @override
  String get accountGuidePerformance => 'Performance';

  @override
  String get accountGuideReliability => 'Mission Reliability';

  @override
  String get accountGuideData => 'Protecting Your Data';

  @override
  String get accountGuideStartText => 'Create a local profile in My Account. In Devices & Sync, use the visual code to associate a Watch when the existing exchange is available. Mobile prepares the match; Watch carries out the on-field workflow.';

  @override
  String get accountGuideOfficiatingText => 'Prepare teams and squads from Matches, choose your role, and use Select Myself to copy your saved name into the fixture. Offer the prepared match from Match Details and review the evidence shown there.';

  @override
  String get accountGuideTrainingText => 'In Train, build an ordered plan with timed, manual and repeat blocks. Save locally, then choose Prepare for Watch to review compatibility. Synchronized results open individually in Training History.';

  @override
  String get accountGuidePerformanceText => 'Choose an analysis period and open Metric Details to see source records, eligibility and coverage. A measured zero, partial coverage and missing data have different meanings.';

  @override
  String get accountGuideReliabilityText => 'A verified association identifies the device. Match document preparation, Watch storage and recorded results are separate evidence. Use Diagnostics & Recovery when a confirmation is missing.';

  @override
  String get accountGuideDataText => 'Review local storage and permissions in Data & Privacy. Check backup availability before relying on it. Preview any diagnostic summary before choosing to share.';

  @override
  String get accountTopSpeed => 'Top speed';

  @override
  String get homeTitle => 'Home';

  @override
  String get homeTrain => 'Train';

  @override
  String get homeMorning => 'Good morning';

  @override
  String get homeAfternoon => 'Good afternoon';

  @override
  String get homeEvening => 'Good evening';

  @override
  String get homePrimary => 'Next action';

  @override
  String get homeUpcoming => 'Upcoming Activities';

  @override
  String get homeWeek => 'This Week';

  @override
  String get homeRecent => 'Recent Activity';

  @override
  String get homeNone => 'No scheduled or recorded activity on this phone.';

  @override
  String get homeSourcesUnavailable => 'Some local information could not be verified.';

  @override
  String get homeNoUpcoming => 'No upcoming activity is scheduled.';

  @override
  String get homeNoRecent => 'No recorded activity is available.';

  @override
  String get homeWatchStatus => 'Watch Status';

  @override
  String get homeNoWatch => 'No Watch Configured';

  @override
  String get homeMatchStatus => 'View Match Status';

  @override
  String get homeViewMatch => 'View Match';

  @override
  String get homeSetup => 'Complete Match Setup';

  @override
  String get homeViewUpcoming => 'View Upcoming Matches';

  @override
  String get homeReviewTransfer => 'Review Transfer';

  @override
  String get homeScheduleMatch => 'Scheduled match';

  @override
  String get homeScheduleTrain => 'Scheduled training';

  @override
  String get homeDayOnly => 'Date set · time unavailable';

  @override
  String get homeWatchSnapshot => 'Latest Watch record available on this phone. Current match state and time are unverified.';

  @override
  String get homeInProgress => 'In progress at last record';

  @override
  String get homeUnfinished => 'Match remains unfinished in the available records';

  @override
  String get homeFullTime => 'Playing periods ended · finish unconfirmed';

  @override
  String get homeLatestEvidence => 'Latest recorded evidence';

  @override
  String get homeResultDateUnavailable => 'Recorded date unavailable';

  @override
  String get homeRecordedWarmup => 'Recorded warm-ups';

  @override
  String get homeIndependent => 'Independent training sessions';

  @override
  String get homeViewProgress => 'View Weekly Progress';

  @override
  String get homeNoDayActivity => 'No activity recorded or scheduled for this day.';

  @override
  String get homeScheduled => 'Scheduled';

  @override
  String get homeRecorded => 'Recorded';

  @override
  String get homeReviewMatch => 'Review Match Results';

  @override
  String get homeReviewTraining => 'Review Training Results';

  @override
  String get homeReviewWarmup => 'View Warm-up Results';

  @override
  String get homeReadSetUp => 'Open a draft to complete its schedule.';

  @override
  String get homePartialMeasurements => 'Distance coverage';

  @override
  String get homeTransferLimit => 'Watch storage confirmation is not available for this match document.';
  @override
  String get integrityStaleMatch =>
      'Match setup changed while this editor was open. Reopen Match Details to edit the current setup.';

  @override
  String get integrityStaleTraining =>
      'This draft no longer matches the saved plan. Open the plan to edit its current version.';

  @override
  String get integrityMatchTotal => 'Match totals';

  @override
  String get integrityIndependentTraining => 'Independent training';

  @override
  String get integrityEventLog =>
      'This timeline shows original records. Open Statistics for totals after corrections.';
  @override
  String get perfOverviewExplore => "Explore Performance";


  @override
  String get perfOverviewSources => "Data Sources & Coverage";


  @override
  String get perfOverviewMethod => "Metric Details & Methodology";


  @override
  String get perfOverviewNoHistory => "No recorded activity yet";


  @override
  String get perfOverviewNoPeriod => "No records in this period";


  @override
  String get perfOverviewLoading => "Reading local activity…";


  @override
  String get perfOverviewUnavailable => "Activity unavailable";


  @override
  String get perfOverviewTrainingTopics => "Volume · Distance · Speed · Heart rate";


  @override
  String get perfOverviewOfficiatingTopics => "Matches · Activity distribution · Preparation";


  @override
  String get perfOverviewWeeks => "7-day periods";


  @override
  String get perfOverviewSessionsShort => "Sessions";


  @override
  String get perfOverviewMatchesShort => "Matches";

  @override
  String get watchSource => 'Recorded on watch';

  @override
  String get watchInterrupted => 'Recording ended with uncertain time';

  @override
  String get watchJournal => 'Watch journal · separate from official records';

  @override
  String get watchPlayingMethod =>
      'Adds the running time of completed periods, including stoppage time. Pauses, suspensions, breaks and uncertain durations are excluded.';

  @override
  String get watchMeasuresMethod =>
      'Only measurements during play are included. Heart rate averages use recorded samples. Distance and speed use observed GPS movement. Gaps can reduce the recorded distance.';

  @override
  String get watchPeriod1 => 'First half';

  @override
  String get watchPeriod2 => 'Second half';

  @override
  String get watchPeriod3 => 'Extra time · first half';

  @override
  String get watchPeriod4 => 'Extra time · second half';

  @override
  String get watchBefore => 'Pre-match';

  @override
  String get watchAfter => 'After the period';

  @override
  String get watchInterval => 'Break';

  @override
  String get watchStoppage => 'Stoppage time';

  @override
  String get watchSelectKick => 'Kick-off team';

  @override
  String get watchChangeKick => 'Kick-off team changed';

  @override
  String get watchPaused => 'Play paused';

  @override
  String get watchResumed => 'Play resumed';

  @override
  String get watchEndRegulation => 'End of regulation';

  @override
  String get watchStartExtra => 'Start of extra time';

  @override
  String get watchEndExtra => 'End of extra time';

  @override
  String get watchOfficial => 'Team official';

  @override
  String get watchUnlisted => 'Player unidentified';

  @override
  String get watchScoreAtStop => 'Score when recording stopped';

  @override
  String get watchPulse => 'Average heart rate';

  @override
  String get watchRange => 'Heart rate range';

  @override
  String get watchSamples => 'Heart rate samples';

  @override
  String get watchDistance => 'Recorded distance';

  @override
  String get watchMovement => 'GPS moving time';

  @override
  String get watchSpeed => 'Average moving speed';

  @override
  String get watchMinute => 'By minute of play';

  @override
  String get watchNoActivity =>
      'No physical measurements were received for this match. Older watch versions only sent the event journal.';

  @override
  String get watchActivityDamaged =>
      'The activity data could not be verified. Match events remain available.';

  @override
  String watchReason(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'DISCIPLINE': 'Disciplinary',
        'SAFETY': 'Safety & Field',
        'ADMIN': 'Administrative',
        'OTHER': 'Other',
        'SURFACE': 'Playing surface',
        'EQUIPMENT': 'Equipment',
        'SECOND_CAUTION': 'Second caution in same match',
        'P_UNSPORTING': 'Unsporting behaviour',
        'P_DISSENT': 'Dissent by word or action',
        'P_DELAY_RESTART': 'Delaying the restart',
        'P_PERSISTENT': 'Persistent offences',
        'P_DISTANCE': 'Not respecting distance',
        'P_ENTER': 'Entering without permission',
        'P_LEAVE': 'Leaving without permission',
        'P_ENTER_RRA': 'Entering referee review area',
        'P_REVIEW_SIGNAL': 'Excessive VAR review signal',
        'P_SERIOUS_FOUL': 'Serious foul play',
        'P_VIOLENT_CONDUCT': 'Violent conduct',
        'P_DOGSO_HAND_DELIBERATE': 'DOGSO · deliberate handball',
        'P_DOGSO_OFFENCE': 'DOGSO · free-kick offence',
        'P_DOGSO_HAND_OUTSIDE': 'DOGSO · non-delib. handball out of PA',
        'P_BITING_SPITTING': 'Biting or spitting',
        'P_OFFENSIVE': 'Offensive or abusive words/actions',
        'P_ENTER_VOR': 'Entering video operation room',
        'P_UB_RECKLESS': 'Reckless offence',
        'P_UB_SPA': 'Foul stopping a promising attack',
        'P_UB_SIMULATION': 'Simulation',
        'P_UB_DOGSO_CHALLENGE': 'DOGSO · challenge for ball, penalty',
        'P_UB_DOGSO_HAND': 'DOGSO · non-delib. handball, penalty',
        'P_UB_HAND_SPA': 'Handball stopping a promising attack',
        'P_UB_HAND_SCORE': 'Handball attempting to score',
        'O_TECHNICAL_AREA': 'Not respecting own technical area',
        'O_DELAY_OWN': 'Delaying own team\'s restart',
        'O_OPPOSING_AREA': 'Entering opposing area peacefully',
        'O_DISSENT': 'Dissent by word or action',
        'O_ENTER_RRA': 'Entering referee review area',
        'O_CARD_GESTURE': 'Excessive gestures for a card',
        'O_REVIEW_SIGNAL': 'Excessive VAR review signal',
        'O_PROVOCATIVE': 'Provocative or inflammatory conduct',
        'O_PERSISTENT': 'Persistent unacceptable behaviour',
        'O_RESPECT': 'Lack of respect for the game',
        'O_DELAY_OPPONENT': 'Delaying opponents\' restart',
        'O_LEAVE_TA': 'Leaving own area to dissent or provoke',
        'O_OPPOSING_AGGRESSIVE': 'Entering opposing area aggressively',
        'O_THROW_OBJECT': 'Throwing/kicking object onto pitch',
        'O_ENTER_FIELD': 'Entering pitch to confront or interfere',
        'O_ENTER_VOR': 'Entering video operation room',
        'O_PHYSICAL': 'Physical or aggressive behaviour',
        'O_OFFENSIVE': 'Offensive or abusive words/actions',
        'O_EQUIPMENT': 'Unauthorised or misused equipment',
        'O_VIOLENT_CONDUCT': 'Violent conduct',
        'UNSPECIFIED': 'Reason unspecified',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get watchIntervals => 'By playing interval';

  @override
  String get watchPeakSpeed => 'Top speed';

  @override
  String get watchLocalTime => 'Local time';

  @override
  String get watchFilterPeriod => 'Match phase';

  @override
  String get watchIncidents => 'Incidents';

  @override
  String get watchPlayerOff => 'Off';

  @override
  String get watchPlayerOn => 'On';

  @override
  String get fmPulse => 'Heart rate changes';

  @override
  String get fmNoPulse =>
      'This session contains no timestamped heart rate series.';

  @override
  String get fmGpsFixes => 'Accepted GPS fixes';

  @override
  String get fmGpsGaps => 'Route breaks';

  @override
  String get fmGpsEnd => 'Track truncated on the watch. Last saved fix';

  @override
  String get fmGpsLegend =>
      'Time from start. Pauses and intervals without valid fixes stay separate.';

  @override
  String get fmFormula => 'Difference B − A relative to reference session A';

  @override
  String get fmOriginal => 'Plan used for this recording';

  @override
  String get fmFinished => 'Completed';

  @override
  String get fmTeamSearch => 'Search by name or code';

  @override
  String get fmDistinct => 'Choose different codes for the two teams.';

  @override
  String get fmReview => 'Review report';

  @override
  String get fmNotes => 'Referee notes';

  @override
  String get fmSaved => 'Notes saved on this phone';

  @override
  String get fmApprove => 'Approve this version';

  @override
  String get fmApproved => 'Approved locally by the referee';

  @override
  String get fmDraft => 'Draft';

  @override
  String get fmApprovalRule =>
      'Only finished and verified matches with reliable timing can be approved. Approval stays on this phone and applies only to this report version.';

  @override
  String get fmPdf => 'PDF preview';

  @override
  String get fmPrivacy =>
      'The PDF includes saved notes. Physical measurements are excluded.';

  @override
  String get fmChecked => 'I checked the score, timeline and notes.';

  @override
  String get fmDiscipline => 'Discipline';

  @override
  String get fmChanged => 'The data changed. Reopen the report.';

  @override
  String get fmMonth => 'This month';

  @override
  String get fmSources => 'Distance sources';

  @override
  String get fmAll => 'All activities';

  @override
  String get fmLatest => 'Latest report';

  @override
  String get fmInventory => 'On watch at last check';

  @override
  String get fmStatus => 'Last known status';

  @override
  String get fmNoStatus =>
      'The watch has not sent a status for this match yet.';

  @override
  String get fmSnapshot =>
      'Watch snapshot. Time and score do not update automatically.';

  @override
  String get fmSave => 'Save notes';

  @override
  String get fmTransfer => 'Transfer to watch';

  @override
  String get fmStored => 'Storage confirmed by watch';

  @override
  String get fmIncomplete => 'Transfer incomplete';

  @override
  String get fmWaiting => 'Open Sync on the watch.';

  @override
  String get fmExtra =>
      'On Zepp, extra time is available only after 2 × 45 min. Shoot-outs are not yet available.';

  @override
  String get fmSyncComplete => 'Sync completed';

  @override
  String get fmThisSync => 'In this sync';

  @override
  String get fmMatchSent => 'Matches stored on watch';

  @override
  String get fmPlanSent => 'Plans stored on watch';

  @override
  String get fmSessionReceived => 'Sessions received on phone';

  @override
  String get fmSessionPending => 'Sessions awaiting confirmation';

  @override
  String get fmReceived => 'Received on phone';

  @override
  String get fmAbsent => 'No data to send';

  @override
  String get fmPending => 'Unconfirmed';

  @override
  String get dashNavHome => 'Home';

  @override
  String get dashNavTraining => 'Training';

  @override
  String get dashNavPerformance => 'Performance';

  @override
  String get dashNextMatch => 'Next match';

  @override
  String get dashScheduled => 'Scheduled';

  @override
  String get dashPrepare => 'Prepare match';

  @override
  String get dashMissingRole => 'Role not set';

  @override
  String get dashMissingTeam => 'Team not selected';

  @override
  String get dashNextTraining => 'Next training';

  @override
  String get dashOpenTraining => 'View training';

  @override
  String get dashMissingPlan => 'Plan structure unavailable.';

  @override
  String get dashSnapshot => 'Last update from watch';

  @override
  String get dashRunning => 'In progress';

  @override
  String dashUpdated(Object time) {
    return 'Updated $time';
  }

  @override
  String get dashNotLive => 'Last update received; not a live feed.';

  @override
  String get dashStale => 'Last update: in progress';

  @override
  String get dashDisconnected =>
      'Watch disconnected. Current status unconfirmed.';

  @override
  String get dashFinished => 'Finished on watch';

  @override
  String get dashImportMatch => 'Report available after import from watch.';

  @override
  String get dashSyncMatch => 'Sync match';

  @override
  String get dashProgress => 'Professional activity';

  @override
  String get dashProgressTitle => 'Your progress.';

  @override
  String get dashTrainings => 'Training sessions';

  @override
  String get dashPerformance => 'View performance';

  @override
  String get dashFirst => 'First activity';

  @override
  String get dashFirstTitle => 'Preparation starts here.';

  @override
  String get dashFirstHint => 'Create a match or a training plan.';

  @override
  String get dashUnpaired => 'No watch paired · Pair a watch';

  @override
  String get dashNoReports => 'No reports yet.';

  @override
  String get dashReportReady => 'Report available for review';

  @override
  String get dashReportLoading => 'Preparing report';

  @override
  String get dashReportSoon => 'Will appear when available.';

  @override
  String get dashReportError => 'Report temporarily unavailable';

  @override
  String get dashReportSaved => 'Confirmed data is retained.';

  @override
  String get dashApproved => 'Report approved';

  @override
  String get dashPartialReport => 'Partial report available';

  @override
  String get dashWeek => 'Weekly activity';

  @override
  String get dashDistance => 'Eligible distance';

  @override
  String get dashMeasured => 'Distance recorded in recent eligible sessions.';

  @override
  String get dashNone => 'No recorded activities.';

  @override
  String get dashZero => 'No activity recorded this week.';

  @override
  String get dashNoDistance =>
      'Distance unavailable for the recorded sessions.';

  @override
  String dashPartial(Object count, Object total) {
    return 'Distance available for $count of $total sessions.';
  }

  @override
  String get dashUnavailable => 'Activity data temporarily unavailable.';

  @override
  String get dashDays => 'Mo Tu We Th Fr Sa Su';

  @override
  String get dashLoading => 'Loading';

  @override
  String get dashLoadTitle => 'Loading data.';

  @override
  String get dashLoadHint => 'Preparing your Home screen.';

  @override
  String get dashLoadWeek => 'Loading weekly activity…';

  @override
  String get dashLoadReport => 'Loading report…';

  @override
  String get dashError => 'Data unavailable';

  @override
  String get dashErrorTitle => 'Unable to load data.';

  @override
  String get dashErrorHint => 'Check data availability and try again.';

  @override
  String get dashReportRetry => 'Try again after reloading.';

  @override
  String get dashRefresh => 'Refreshing · Last available data';

  @override
  String get dashLocal => 'Watch disconnected · Local data available';

  @override
  String get dashSyncing => 'Syncing…';

  @override
  String get dashSyncFailed => 'Sync failed · Data retained';

  @override
  String get dashSyncSuccess => 'Sync successful · Data updated';

  @override
  String get dashMatchDraft => 'Match in preparation';

  @override
  String get dashNoDate => 'Date not set';

  @override
  String get dashDraft => 'Local draft';

  @override
  String get dashContinue => 'Continue preparation';

  @override
  String get dashStored => 'Stored on watch';

  @override
  String get dashTrainingDraft => 'Plan in preparation';

  @override
  String get dashNewPlan => 'New plan';

  @override
  String dashSteps(Object count) {
    return '$count main steps · Draft';
  }

  @override
  String get dashEdit => 'Continue editing';

  @override
  String get dashTrainingStored => 'Training · Stored on watch';

  @override
  String get dashUnconfirmed => 'Transfer unconfirmed · Check sync';

  @override
  String get dashPlanning => 'Planning temporarily unavailable';

  @override
  String get dashHistory => 'History totals unavailable';

  @override
  String get dashConnecting => 'Connecting to watch…';

  @override
  String get dashPast => 'Match / Unconfirmed status';

  @override
  String get dashUnknown => 'Unknown status';

  @override
  String get dashWaiting => 'Waiting for watch · Open SYNC';

  @override
  String get trnTitle => 'Training';

  @override
  String get trnBrand => 'FORREF';

  @override
  String get trnTag => 'Preparation, structure, continuity.';

  @override
  String get trnOffline => 'Offline · local data available';

  @override
  String get trnNext => 'Next training';

  @override
  String get trnNew => 'New Training';

  @override
  String get trnView => 'View training';

  @override
  String get trnPlans => 'My plans';

  @override
  String get trnEmpty => 'No saved plans yet.';

  @override
  String get trnOnWatch => 'On watch';

  @override
  String get trnLibrary => 'Training library';

  @override
  String get trnModels => 'Reusable templates';

  @override
  String get trnHistory => 'History';

  @override
  String get trnRecords => 'Recorded sessions';

  @override
  String get trnFirst => 'Your first training';

  @override
  String get trnStart => 'Create a plan or start with a template.';

  @override
  String get trnNone => 'No scheduled session';

  @override
  String get trnRemain => 'Saved plans are still available.';

  @override
  String get trnReading => 'Loading plans…';

  @override
  String get trnNotYet => 'Data is not available yet.';

  @override
  String get trnListLoading => 'Loading list';

  @override
  String get trnListPending =>
      'A temporary absence does not mean an empty list.';

  @override
  String get trnUnavailable => 'Data unavailable';

  @override
  String get trnScheduleError => 'We could not verify the schedule.';

  @override
  String get trnPlanError => 'Plans unavailable';

  @override
  String get trnRetained => 'Saved data has not been deleted.';

  @override
  String get trnRetry => 'Try again';

  @override
  String get trnActive => 'Training in progress';

  @override
  String trnLast(Object time) {
    return 'Last watch update · $time. This is not a live feed.';
  }

  @override
  String get trnUnconfirmed => 'Last status: in progress';

  @override
  String get trnDisconnected =>
      'Watch disconnected. Current status unconfirmed.';

  @override
  String get trnFinished => 'Finished on watch';

  @override
  String get trnAfter => 'Results will appear after sync is confirmed.';

  @override
  String get trnStages => 'stages';

  @override
  String get trnStage => 'Stage';

  @override
  String get trnMain => 'main stages · Draft';

  @override
  String get trnDraftError => 'stages · Save unconfirmed';

  @override
  String get trnEffort => 'Effort';

  @override
  String get trnRecovery => 'Recovery';

  @override
  String get trnRepeats => 'repetitions';

  @override
  String get trnBuilder => 'Training Builder';

  @override
  String get trnPlanned => 'Planned duration';

  @override
  String get trnName => 'Plan name';

  @override
  String get trnExample => 'E.g. Repeated sprints';

  @override
  String get trnDate => 'Scheduled date (optional)';

  @override
  String get trnStructure => 'Training structure';

  @override
  String get trnTap => 'Tap to edit';

  @override
  String get trnAddFirst => 'Add the first stage to start.';

  @override
  String get trnAdd => 'Add stage';

  @override
  String get trnSave => 'Save training';

  @override
  String get trnCheck => 'Check details';

  @override
  String get trnSaveAgain => 'Retry save';

  @override
  String get trnSaving => 'Saving…';

  @override
  String get trnMissing => 'Enter a plan name.';

  @override
  String get trnEditor => 'Stage editor';

  @override
  String get trnEditStage => 'Edit stage';

  @override
  String get trnEditRepeat => 'Edit intervals';

  @override
  String get trnType => 'Stage type';

  @override
  String get trnSeconds => 'Duration (seconds)';

  @override
  String get trnRepeat => 'Repetitions';

  @override
  String get trnWorkSeconds => 'Effort per repetition (seconds)';

  @override
  String get trnRestSeconds => 'Recovery per repetition (seconds)';

  @override
  String get trnAlternating =>
      'Alternating effort and recovery. Complex groups can be edited separately.';

  @override
  String get trnApply => 'Apply stage';

  @override
  String get trnPositive => 'Duration must be positive.';

  @override
  String get trnRepeatPositive => 'Repetitions must be positive.';

  @override
  String get trnRepeatRange => 'Choose between 2 and 30 repetitions.';

  @override
  String get trnWorkError => 'Check effort duration.';

  @override
  String get trnRestError => 'Check recovery duration.';

  @override
  String get trnRange => 'The maximum duration is 10,800 seconds.';

  @override
  String get trnPlan => 'Training plan';

  @override
  String get trnDetails => 'Plan details';

  @override
  String get trnUnscheduled => 'Unscheduled';

  @override
  String get trnLocal => 'Saved locally';

  @override
  String get trnSend => 'Send to watch';

  @override
  String get trnSending => 'Transfer in progress';

  @override
  String get trnBusy => 'Transferring…';

  @override
  String get trnNoWatch => 'Watch unavailable';

  @override
  String get trnConnect => 'Connect watch';

  @override
  String get trnFailed => 'Transfer failed';

  @override
  String get trnResend => 'Retry transfer';

  @override
  String get trnPending => 'Transfer unconfirmed';

  @override
  String get trnSync => 'Check sync';

  @override
  String get trnStored => 'Stored on watch · confirmed';

  @override
  String get trnAgain => 'Resend to watch';

  @override
  String get trnChanged => 'Local version changed';

  @override
  String get trnUpdate => 'Sync plan';

  @override
  String get trnEdit => 'Edit plan';

  @override
  String get trnExecutions => 'Execution history';

  @override
  String get trnSeparate => 'Recorded separately from the plan';

  @override
  String get trnTemplates => 'Training templates';

  @override
  String get trnBook => 'Library';

  @override
  String get trnAdapt => 'Structures you can customize.';

  @override
  String get trnExamples =>
      'Examples only. These are not training prescriptions.';

  @override
  String get trnUse => 'Use';

  @override
  String get trnNoTemplate => 'No templates available';

  @override
  String get trnCustom => 'You can create your own plan.';

  @override
  String get trnLoadingTemplates => 'Loading templates…';

  @override
  String get trnChecking => 'Availability has not been verified yet.';

  @override
  String get trnBadTemplates => 'Templates unavailable';

  @override
  String get trnLibraryError => 'We could not verify the library.';

  @override
  String get trnNoSessions => 'No recorded sessions yet';

  @override
  String get trnImport => 'Results appear after confirmed watch import.';

  @override
  String get trnLoadingHistory => 'Loading history…';

  @override
  String get trnHistoryError => 'History unavailable';

  @override
  String get trnBadSessions => 'We could not verify the recorded sessions.';

  @override
  String get trnImporting => 'Import in progress';

  @override
  String get trnKept => 'Previously confirmed sessions remain visible.';

  @override
  String get trnRecorded => 'Recorded session';

  @override
  String get trnExecution => 'Recorded execution';

  @override
  String get trnSessionLabel => 'Session';

  @override
  String get trnSession => 'Session';

  @override
  String get trnInterrupted => 'Interrupted session';

  @override
  String get trnDistance => 'Distance';

  @override
  String get trnPulse => 'Average heart rate';

  @override
  String get trnPhysical => 'Physical summary';

  @override
  String get trnChart => 'Recorded heart rate · bpm / min';

  @override
  String get trnNoProfile => 'Heart rate profile unavailable';

  @override
  String get trnNoPulse => 'No eligible heart rate samples.';

  @override
  String get trnNoData =>
      'The session exists but physical measurements are missing.';

  @override
  String get trnNoEstimate => 'No estimated or artificially filled curve.';

  @override
  String get trnInsufficient => 'Insufficient data to display a profile.';

  @override
  String get trnOriginal => 'Training plan';

  @override
  String get trnSee => 'View planned structure';

  @override
  String get trnLost => 'Original structure unavailable';

  @override
  String get trnSources => 'Sources and coverage';

  @override
  String get trnFromWatch => 'Recorded measurements';

  @override
  String get trnNoGps => 'Distance unavailable · heart rate available';

  @override
  String get trnNoHr => 'Heart rate unavailable · distance available';

  @override
  String get trnNeither => 'Physical data unavailable';

  @override
  String get trnPartial => 'Partial execution confirmed';

  @override
  String get trnInvalid => 'Unverified results';

  @override
  String get trnInvalidReason =>
      'Session identity or integrity needs verification. Unconfirmed values are hidden.';

  @override
  String get trnCompareWith => 'Compare with another session';

  @override
  String get trnComparison => 'Comparison';

  @override
  String get trnCompare => 'Compare sessions';

  @override
  String get trnSelect => 'Select session';

  @override
  String get trnChoose => 'Choose two sessions';

  @override
  String get trnBoth => 'Results appear when both sessions are available.';

  @override
  String get trnNoOther => 'No other eligible session';

  @override
  String get trnNotEnough => 'Insufficient data';

  @override
  String get trnTwo => 'Two eligible executions are required.';

  @override
  String get trnDistinct => 'Choose distinct sessions';

  @override
  String get trnSame => 'A single execution cannot show change over time.';

  @override
  String get trnMeasured => 'Measured distance';

  @override
  String get trnDelta => 'Difference B − A. No physiological assessment.';

  @override
  String get trnNoDelta => 'The difference cannot be calculated.';

  @override
  String get trnNoHearts => 'Heart rate comparison unavailable for this pair.';

  @override
  String get trnContext =>
      'Comparison of executions of the same plan. Check sources and methodology.';

  @override
  String get trnIncompatible => 'Comparison unavailable';

  @override
  String get trnMethod => 'Data or sources do not support a valid comparison.';

  @override
  String get trnLoadingPair => 'Loading sessions…';

  @override
  String get trnWait => 'Values have not been verified yet.';

  @override
  String get trnBadPair =>
      'Differences cannot be calculated without valid data.';

  @override
  String get hubProfile => 'Profile';

  @override
  String get hubName => 'Display name';

  @override
  String get hubReferee => 'Referee profile';

  @override
  String get hubUnknown => 'Profile unavailable';

  @override
  String get hubCannotRead => 'Could not read the profile';

  @override
  String get hubSpace => 'FORREF · Your professional space';

  @override
  String get hubDevices => 'Devices & Sync';

  @override
  String get hubDeviceTitle => 'Devices & Sync';

  @override
  String get hubDeviceHint => 'Watch and transfers';

  @override
  String get hubAppearance => 'Appearance and language';

  @override
  String get hubData => 'Data controls';

  @override
  String get hubBrand => 'FORREF Mobile';

  @override
  String get hubProduct => 'Athletic Precision';

  @override
  String get hubNeedName => 'Enter your display name.';

  @override
  String get hubKept => 'The entered name is still available.';

  @override
  String get hubSave => 'Save';

  @override
  String get hubSetup => 'Set up a device';

  @override
  String get hubNone => 'No watch paired';

  @override
  String get hubNoDevice => 'No device paired';

  @override
  String get hubPair => 'Pair a watch';

  @override
  String get hubUnpaired => 'Not paired';

  @override
  String get hubPaired => 'Paired watch';

  @override
  String get hubNoModel => 'Model unavailable';

  @override
  String get hubLastDevice => 'Last paired device';

  @override
  String get hubPairing => 'Connecting…';

  @override
  String get hubDisconnected => 'Disconnected';

  @override
  String get hubReconnect => 'Reconnect watch';

  @override
  String get hubCheck => 'Check connection';

  @override
  String get hubUnconfirmed => 'Connection unconfirmed';

  @override
  String get hubConfirmed => 'Last transfer confirmed';

  @override
  String get hubPartial => 'Last transfer partially confirmed';

  @override
  String get hubPending => 'Last transfer unconfirmed';

  @override
  String get hubSync => 'Sync';

  @override
  String get hubTransfers => 'Watch transfers';

  @override
  String get hubLastStored => 'Last confirmed storage';

  @override
  String get hubEmpty => '0 matches · 0 plans confirmed';

  @override
  String get hubNoInfo => 'Unconfirmed content';

  @override
  String get hubWatchPrefs => 'Watch preferences';

  @override
  String get hubPrefsHint => 'Settings and information';

  @override
  String get hubStored => 'Watch contents';

  @override
  String get hubNoContent => 'No confirmed content';

  @override
  String get hubNoContentHint => 'No matches or plans confirmed on the watch.';

  @override
  String get hubUnavailable => 'Contents unavailable';

  @override
  String get hubUnavailableHint =>
      'Unable to confirm what is stored on the watch.';

  @override
  String get hubPrevious => 'Last confirmed storage · historical';

  @override
  String get hubMissing => 'Unconfirmed transfer';

  @override
  String get hubMissingHint =>
      'Plans require explicit confirmation before they appear as stored.';

  @override
  String get hubUnavailablePrefs =>
      'Watch unavailable. Hardware settings cannot be read or changed in this state.';

  @override
  String get hubNotChecked =>
      'Preferences cannot be verified. Only the last confirmed settings are shown, if available.';

  @override
  String get hubUnreadable =>
      'Saved settings cannot be read right now. The interface retains the available configuration.';

  @override
  String get hubPrivacy =>
      'Your profile and activity history are stored locally. You can review saved data, permissions and export options.';

  @override
  String get hubPrivacyUnknown =>
      'Privacy information is currently unavailable. No consent to share is assumed.';

  @override
  String get hubNoVersion =>
      'FORREF Mobile · Athletic Precision. Version information is currently unavailable.';

  @override
  String get hubClose => 'Close';

  @override
  String get hubTo => 'Transfer to watch';

  @override
  String get hubFrom => 'Transfer from watch';

  @override
  String get hubSending => 'Send to watch';

  @override
  String get hubReceiving => 'Receive results';

  @override
  String get hubContent => 'Transfer contents';

  @override
  String get hubLocalMatch => '1 locally saved match';

  @override
  String get hubLocalPlan => '1 locally saved plan';

  @override
  String get hubResults => 'Watch results';

  @override
  String get hubBoth => 'Matches and training';

  @override
  String get hubOpen => 'Open FORREF on your watch and press SYNC.';

  @override
  String get hubWaiting => 'Waiting for the watch';

  @override
  String get hubWhen => 'Transfer starts when the watch is available.';

  @override
  String get hubVerify => 'Results will be verified before storage.';

  @override
  String get hubAcknowledging => 'Waiting for confirmation…';

  @override
  String get hubSent => 'Data sent';

  @override
  String get hubStoreHint => 'Sending does not confirm storage.';

  @override
  String get hubOutcome => 'Transfer result';

  @override
  String get hubSyncTitle => 'Sync';

  @override
  String get hubSuccess => 'Transfer successful';

  @override
  String get hubSingleMatch => '1 match stored on the watch.';

  @override
  String get hubSinglePlan => '1 plan stored on the watch.';

  @override
  String get hubAck => 'Storage confirmed.';

  @override
  String get hubReceived => 'Results received';

  @override
  String get hubReceivedMatch => '1 match saved on this phone.';

  @override
  String get hubReceivedPlan => '1 training session saved on this phone.';

  @override
  String get hubReceiveAck => 'Receipt and storage confirmed.';

  @override
  String get hubSynced => 'Sync successful';

  @override
  String get hubBothAck => 'Both directions confirmed.';

  @override
  String get hubFinished => 'Sync complete';

  @override
  String get hubZero => '0 sent · 0 received';

  @override
  String get hubNothing => 'Both devices confirm there is no new data.';

  @override
  String get hubAgain => 'Check again';

  @override
  String get hubDone => 'Done';

  @override
  String get hubNoStorage => 'Unable to confirm storage on the watch.';

  @override
  String get hubNoStorageHint => 'Items have not been marked as stored.';

  @override
  String get hubNoReceipt => 'Receipt unconfirmed';

  @override
  String get hubNoReceiptHint => 'Storage or final confirmation is unverified.';

  @override
  String get hubKeep => 'Unconfirmed source data is retained.';

  @override
  String get hubDisconnectedHint => 'Connection lost during the transfer.';

  @override
  String get hubNoConclusion => 'Final outcome unknown.';

  @override
  String get hubIncomplete => 'Sync incomplete';

  @override
  String get hubIncompleteHint => 'Each direction is confirmed separately.';

  @override
  String get hubConfirmedOnly => 'Confirmed data is retained.';

  @override
  String get hubCancel => 'Cancel';

  @override
  String get hubFillName => 'Enter your name';

  @override
  String get hubReceivedLocal => 'Data stored on the phone';

  @override
  String get hubReturning => 'Confirming receipt…';

  @override
  String get hubNotFinal => 'The end of the session is not confirmed yet.';

  @override
  String get hubDirections => 'Send and receive';

  @override
  String get hubInProgress => 'Sync in progress…';

  @override
  String get hubIndependent => 'Each direction requires explicit confirmation.';

  @override
  String get hubVerifyPair => 'Connecting…';

  @override
  String hubMatches(num n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String hubPlans(num n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n plans',
      one: '1 plan',
    );
    return '$_temp0';
  }

  @override
  String hubSessions(num n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n training sessions',
      one: '1 training session',
    );
    return '$_temp0';
  }

  @override
  String hubSentSummary(Object content) {
    return 'Sent: $content';
  }

  @override
  String hubReceivedSummary(Object content) {
    return 'Received: $content';
  }

  @override
  String hubStoredSummary(Object content) {
    return 'Confirmed: $content';
  }

  @override
  String hubSentBatch(Object content) {
    return '$content sent.';
  }

  @override
  String hubSavedBatch(Object content) {
    return '$content received.';
  }

  @override
  String get hubBatchAck => 'All items confirmed stored.';

  @override
  String get hubBatchReceipt => 'All items confirmed saved.';

  @override
  String get hubIncomingPending => 'Receipt unconfirmed';

  @override
  String hubOutgoingAck(Object content) {
    return 'Sent and confirmed: $content';
  }

  @override
  String get pViewProgress => 'Understand your progress.';

  @override
  String get pViewFirst => 'Start building your history.';

  @override
  String get pViewOverview => 'Overview';

  @override
  String get pViewFitness => 'Physical';

  @override
  String get pViewMonth => 'Month';

  @override
  String get pViewDistance => 'Measured distance';

  @override
  String get pViewEligible => 'Activities with eligible GPS';

  @override
  String get pViewSourcesLink => 'View sources and coverage';

  @override
  String get pViewImport =>
      'Measurements will appear once you import an activity.';

  @override
  String get pViewEmpty => 'No activity in the selected period';

  @override
  String get pViewConfirmed => 'No confirmed activity in this period.';

  @override
  String get pViewConfirmedPhysical =>
      'No confirmed activity in the selected period.';

  @override
  String get pViewLoading => 'Loading period data…';

  @override
  String get pViewReadError =>
      'Data temporarily unavailable. Try again after reloading.';

  @override
  String get pViewOffline => 'Offline · data saved on phone';

  @override
  String get pViewRefreshing => 'Updating · last available data';

  @override
  String get pViewOneSource => 'Aggregate distance unavailable.';

  @override
  String get pViewNoGps =>
      'Activities are recorded, but distance is unavailable.';

  @override
  String get pViewPartialGps =>
      'Some activities lack eligible GPS. The full total cannot be confirmed.';

  @override
  String get pViewPartialActivities => 'Activity data partially available';

  @override
  String get pViewProfessional => 'Professional activity';

  @override
  String get pViewPreparation => 'Physical preparation';

  @override
  String get pViewTime => 'Measured time';

  @override
  String get pViewFrequency => 'Activities / week';

  @override
  String get pViewWeek => 'W';

  @override
  String get pViewPhysical => 'Physical indicators';

  @override
  String get pViewEligibleSessions => '· eligible sessions';

  @override
  String get pViewUnavailable => '· unavailable';

  @override
  String get pViewPartial => '· partial coverage';

  @override
  String get pViewFirstPhysical => 'No eligible measurements yet.';

  @override
  String get pViewNoPhysicalGps =>
      'Distance is missing. Other measurements are still available.';

  @override
  String get pViewNoEligible => 'No eligible physical measurements.';

  @override
  String get pViewPhysicalLoading => 'Loading measurements…';

  @override
  String get pViewPhysicalError => 'Measurements cannot be read at the moment.';

  @override
  String get pViewPhysicalOffline => 'Offline · saved measurements';

  @override
  String get pViewMatches => 'Recorded matches';

  @override
  String get pViewEvents => 'Recorded events';

  @override
  String get pViewCautions => 'Cautions';

  @override
  String get pViewSendOffs => 'Send-offs';

  @override
  String get pViewDisclaimer =>
      'Recorded activity does not measure officiating quality.';

  @override
  String get pViewNoMatches => 'No matches recorded in the selected period.';

  @override
  String get pViewNoEvents => 'Event totals cannot be confirmed.';

  @override
  String get pViewAssistant => 'Events are shown only when received.';

  @override
  String get pViewMatchError => 'Data cannot be checked right now.';

  @override
  String get pViewMatchOffline => 'Offline · saved reports';

  @override
  String get pViewIncomplete => 'Some results have yet to be validated.';

  @override
  String get pViewReports => 'Match reports';

  @override
  String get pViewReportHint => 'Analyse events';

  @override
  String get pViewCoverageHint => 'Understand what the numbers include';

  @override
  String get pViewCompare => 'Analyse comparable sessions';

  @override
  String get pViewHistory => 'Activity history';

  @override
  String get pViewHistoryHint => 'See recorded sessions';

  @override
  String get pViewSources => 'Sources and methodology';

  @override
  String get pViewOrigin => 'Data sources';

  @override
  String get pViewSourceHeader => 'Sources & methodology';

  @override
  String get pViewCoverageInfo =>
      'See which sources and measurements are available for the selected period.';

  @override
  String get pViewProvenance => 'Metric sources';

  @override
  String get pViewGpsAvailable => 'GPS · eligible measurements only';

  @override
  String get pViewGpsNone => 'GPS · no eligible measurements';

  @override
  String get pViewGpsPartial => 'GPS · partial coverage';

  @override
  String get pViewGpsEmpty => 'GPS · no data';

  @override
  String get pViewHeartAvailable => 'Heart sensor · eligible intervals';

  @override
  String get pViewHeartNone => 'Heart sensor · unavailable';

  @override
  String get pViewHeartPartial => 'Heart sensor · partial coverage';

  @override
  String get pViewHeartEmpty => 'Heart sensor · no data';

  @override
  String get pViewClock => 'Time';

  @override
  String get pViewDuration =>
      'Measured duration, separate from planned duration';

  @override
  String get pViewDurationNone => 'Measured duration unavailable';

  @override
  String get pViewDurationEmpty => 'Measured duration · no data';

  @override
  String get pViewMemory => 'Accepted records from Match Memory';

  @override
  String get pViewMemoryWatch => 'Events recorded on the watch';

  @override
  String get pViewMemoryPartial => 'Match Memory · incomplete validation';

  @override
  String get pViewMemoryEmpty => 'Match Memory · no data';

  @override
  String get pViewLimits => 'Limits of interpretation';

  @override
  String get pViewLimitDetail =>
      'A missing measurement does not mean zero. Caution counts do not measure referee quality. We do not calculate fitness or professional scores without a validated method.';

  @override
  String get pViewConcept => 'Performance Insight · Concept';

  @override
  String get pViewEffort => 'Understand your effort.';

  @override
  String get pViewProposal =>
      'Proposed AI-assisted analysis with your explicit consent.';

  @override
  String get pViewExplore => 'Explore the AI concept';

  @override
  String get pViewAiHeader => 'AI analysis — concept';

  @override
  String get pViewAiStatus => 'AI concept · not implemented';

  @override
  String get pViewInsight => 'Performance Insight';

  @override
  String get pViewAiBrand => 'FORREF / AI';

  @override
  String get pViewAiTitle => 'Understand your performance.';

  @override
  String get pViewAiHint =>
      'Explain measured effort and identify possible improvements.';

  @override
  String get pViewControl => 'You control your data.';

  @override
  String get pViewSharing =>
      'In the proposed product, you can explicitly choose to share eligible metrics for analysis.';

  @override
  String get pViewDemo => 'Demo consent to share metrics';

  @override
  String get pViewSimulate => 'Simulate consent';

  @override
  String get pViewPrivacy =>
      'This prototype sends no data to ChatGPT or any other service and generates no real recommendations.';

  @override
  String get pViewInsufficient =>
      'No eligible metrics for analysis yet. No information is sent.';

  @override
  String get pViewWithdrawn =>
      'Demo consent withdrawn. No information is sent.';

  @override
  String get mViewAll => 'All';

  @override
  String get mViewScheduled => 'Scheduled';

  @override
  String get mViewSubtitle => 'Your professional register.';

  @override
  String get mViewRegister => 'Match register';

  @override
  String get mViewSingle => 'match';

  @override
  String get mViewNone => 'No matches yet';

  @override
  String get mViewNoneInfo =>
      'Prepare your first match to create a local record.';

  @override
  String get mViewNoNext => 'No scheduled matches';

  @override
  String get mViewNoNextInfo => 'Set up a new match or check your history.';

  @override
  String get mViewNoFinal => 'No finished matches';

  @override
  String get mViewNoFinalInfo =>
      'Reports appear once results arrive from the watch.';

  @override
  String get mViewLoading => 'Loading register';

  @override
  String get mViewLoadingInfo => 'Reading local data.';

  @override
  String get mViewOffline => 'Offline · local data available';

  @override
  String get mViewError => 'Register unavailable';

  @override
  String get mViewErrorInfo =>
      'Local data cannot be verified. Matches may still exist.';

  @override
  String get mViewPlanned => 'Scheduled · not sent';

  @override
  String get mViewOnWatch => 'On watch · confirmed';

  @override
  String get mViewWaiting => 'Waiting for watch results';

  @override
  String get mViewApproved => 'Approved report';

  @override
  String get mViewSetup => 'Match preparation';

  @override
  String get mViewIdentity => 'Match identity';

  @override
  String get mViewDraft => 'Local draft';

  @override
  String get mViewPrompt => 'Select teams to build the match sheet.';

  @override
  String get mViewDifferent => 'Select two different teams.';

  @override
  String get mViewRequired => 'Complete required fields';

  @override
  String get mViewReady => 'Ready to save locally.';

  @override
  String get mViewSaving => 'Saving';

  @override
  String get mViewInProgress => 'Saving the match sheet.';

  @override
  String get mViewSave => 'Saving…';

  @override
  String get mViewNotSaved => 'Save not confirmed';

  @override
  String get mViewFailure => 'Save failed. Your entries remain in the draft.';

  @override
  String get mViewRetry => 'Retry save';

  @override
  String get mViewUnsaved => 'Unsaved changes';

  @override
  String get mViewUnsavedHint =>
      'Keep editing your draft or revert to the saved version.';

  @override
  String get mViewContinue => 'Continue editing';

  @override
  String get mViewDiscard => 'Discard changes';

  @override
  String get mViewFixture => 'Match information';

  @override
  String get mViewWhen => 'Date and time';

  @override
  String get mViewSelectDate => 'Select date and time';

  @override
  String get mViewCompetition => 'Competition';

  @override
  String get mViewMissing => 'Not filled in';

  @override
  String get mViewGround => 'Ground';

  @override
  String get mViewOptional => 'Optional';

  @override
  String get mViewConfig => 'Match configuration';

  @override
  String get mViewGameRules => 'Match rules';

  @override
  String get mViewHalfShort => 'min / half';

  @override
  String get mViewNoExtra => 'No extra time';

  @override
  String get mViewTeam => 'Referee team';

  @override
  String get mViewMain => 'Referee';

  @override
  String get mViewRosters => 'Team squads';

  @override
  String get mViewParticipants => 'participants';

  @override
  String get mViewPerson => 'person';

  @override
  String get mViewPeople => 'people';

  @override
  String get mViewLocal =>
      'Saving does not automatically send data to the watch.';

  @override
  String get mViewSelect => 'Select team';

  @override
  String get mViewTeams => 'Teams';

  @override
  String get mViewSearch => 'Search library';

  @override
  String get mViewHint => 'Name or abbreviation';

  @override
  String get mViewNoTeam => 'No teams found';

  @override
  String get mViewSearchAgain => 'Check the name or add a new team.';

  @override
  String get mViewOpponent => 'The opposing team must be different.';

  @override
  String get mViewSelected => 'Team already selected';

  @override
  String get mViewNewTeam => 'Add team';

  @override
  String get mViewName => 'Name';

  @override
  String get mViewCode => 'Abbreviation (3 characters)';

  @override
  String get mViewColor => 'Colour';

  @override
  String get mViewAddSelect => 'Add and select';

  @override
  String get mViewDate => 'Date';

  @override
  String get mViewTime => 'Time';

  @override
  String get mViewExample => 'E.g. Fourth Division';

  @override
  String get mViewPlace => 'Ground / location (optional)';

  @override
  String get mViewRetain => 'These details are kept in the match draft.';

  @override
  String get mViewApply => 'Apply';

  @override
  String get mViewCheckDate => 'Check details';

  @override
  String get mViewInvalidDate => 'Enter a valid date and time before applying.';

  @override
  String get mViewRules => 'Rules';

  @override
  String get mViewDuration => 'Planned duration';

  @override
  String get mViewExplanation =>
      'Two halves. Additional time is managed on the watch.';

  @override
  String get mViewHalf => 'Half length (min)';

  @override
  String get mViewExtra => 'Extra time';

  @override
  String get mViewExtraInfo => 'Two extra periods, if required.';

  @override
  String get mViewPenalties => 'Penalty shoot-out';

  @override
  String get mViewPenaltiesInfo => 'According to competition rules.';

  @override
  String get mViewCheck => 'Confirm the applicable competition rules.';

  @override
  String get mViewInvalidHalf => 'Enter a valid half duration.';

  @override
  String get mViewCheckRules => 'Check rules';

  @override
  String get mViewCrew => 'Crew';

  @override
  String get mViewRole => 'Your role';

  @override
  String get mViewAuthority =>
      'Display identity does not confer match authority.';

  @override
  String get mViewSquads => 'Squads';

  @override
  String get mViewOfficials => 'Officials';

  @override
  String get mViewHosts => 'Home';

  @override
  String get mViewGuests => 'Away';

  @override
  String get mViewPlayers => 'Participants · optional';

  @override
  String get mViewStaff => 'Technical staff · optional';

  @override
  String get mViewNoPlayers => 'No players added.';

  @override
  String get mViewNoStaff => 'No officials added.';

  @override
  String get mViewAddPlayer => 'Add participant';

  @override
  String get mViewPlayer => 'Participant';

  @override
  String get mViewNumber => 'Number';

  @override
  String get mViewOptionalName => 'Name (optional)';

  @override
  String get mViewStatus => 'Status';

  @override
  String get mViewOfficial => 'Official';

  @override
  String get mViewJob => 'Role';

  @override
  String get mViewAdd => 'Add';

  @override
  String get mViewSaved => 'Saved locally';

  @override
  String get mViewSheet => 'Match sheet';

  @override
  String get mViewMinutes => 'minutes / half';

  @override
  String get mViewPlan => 'Training plan';

  @override
  String get mViewInfo => 'Saved information';

  @override
  String get mViewNoGround => 'No ground entered';

  @override
  String get mViewSend => 'Send to watch';

  @override
  String get mViewResend => 'Resend to watch';

  @override
  String get mViewStored => 'Stored on watch';

  @override
  String get mViewAvailable => 'Available on watch';

  @override
  String get mViewSending => 'Transferring';

  @override
  String get mViewSendingButton => 'Transferring…';

  @override
  String get mViewDisconnected => 'Watch unavailable';

  @override
  String get mViewConnect => 'Connect watch';

  @override
  String get mViewInterrupted => 'Transfer interrupted';

  @override
  String get mViewRetrySend => 'Retry transfer';

  @override
  String get mViewUnconfirmed => 'Unconfirmed status';

  @override
  String get mViewCheckSend => 'Check transfer status';

  @override
  String get mViewCheckTransfer => 'Check transfer';

  @override
  String get mViewDifferentVersions => 'Different versions';

  @override
  String get mViewUpdate => 'Update required';

  @override
  String get mViewPrevious =>
      'The watch retains the previously confirmed version.';

  @override
  String get mViewSync => 'Sync version';

  @override
  String get mViewMatchStatus => 'Match status';

  @override
  String get mViewLastKnown => 'Last known status';

  @override
  String get mViewReceived => 'Received from watch';

  @override
  String get mViewPlaying => 'In progress';

  @override
  String get mViewBreak => 'Half-time';

  @override
  String get mViewSuspended => 'Suspended';

  @override
  String get mViewEnded => 'Finished';

  @override
  String get mViewOld => 'Historical information. It may no longer be current.';

  @override
  String get mViewSnapshot => 'Last reported value. This clock is not live.';

  @override
  String get mViewWatchOnly =>
      'Official refereeing stays on the watch. The phone shows received data only.';

  @override
  String get mViewBack => 'Back to details';

  @override
  String get mViewPending => 'Official results have not arrived yet.';

  @override
  String get mViewUnknown => 'Unknown status';

  @override
  String get mViewNoStatus => 'No verified status';

  @override
  String get mViewUnknownHint => 'The current match status cannot be inferred.';

  @override
  String get mViewReceiving => 'Receiving results';

  @override
  String get mViewMemory => 'Report available after Match Memory validation.';

  @override
  String get mViewNotValidated => 'Results have not yet been validated.';

  @override
  String get mViewRetrySync => 'Retry sync';

  @override
  String get mViewConflict => 'Unverified data';

  @override
  String get mViewVerify => 'Identity or data integrity must be checked.';

  @override
  String get mViewDetails => 'View sync details';

  @override
  String get mViewReport => 'Match report';

  @override
  String get mViewPartial => 'Partial data';

  @override
  String get mViewIncomplete => 'Incomplete report';

  @override
  String get mViewNoGuess =>
      'Missing scores and events cannot be inferred. Review is blocked.';

  @override
  String get mViewCheckSync => 'Check sync';

  @override
  String get mViewDraftReport => 'Draft for review';

  @override
  String get mViewSigned => 'Approved by referee';

  @override
  String get mViewTimeline => 'Match timeline';

  @override
  String get mViewEvents => 'Received events';

  @override
  String get mViewGoals => 'Goals';

  @override
  String get mViewSubs => 'Substitutions';

  @override
  String get mViewNoneHere => 'No events in this category';

  @override
  String get mViewNoneVerified => 'Received data confirms zero events.';

  @override
  String get mViewUnavailable => 'Events unavailable';

  @override
  String get mViewNotZero =>
      'The number of events cannot be verified. This does not mean zero.';

  @override
  String get mViewAnonymous => 'Unconfirmed identity';

  @override
  String get mViewNo => 'No.';

  @override
  String get mViewPhysical => 'Physical effort';

  @override
  String get mViewMeasured => 'Recorded on watch';

  @override
  String get mViewNoMeasures => 'Measurements unavailable';

  @override
  String get mViewNoGps => 'Heart rate available · GPS ineligible';

  @override
  String get mViewDistance => 'Distance';

  @override
  String get mViewPulse => 'Average HR';

  @override
  String get mViewMeasuredTime => 'Measured time';

  @override
  String get mViewAnalysis => 'Physical analysis';

  @override
  String get mViewPerformance => 'Open Performance';

  @override
  String get mViewSources => 'Sources and coverage';

  @override
  String get mViewPreviewAction => 'Preview report';

  @override
  String get mViewReview => 'Report review';

  @override
  String get mViewSummary => 'Match summary';

  @override
  String get mViewRead =>
      'Read the report and add your notes. Official events cannot be rewritten here.';

  @override
  String get mViewData => 'Data available';

  @override
  String get mViewValidate => 'Check data before approval.';

  @override
  String get mViewNotes => 'Add personal notes…';

  @override
  String get mViewNext => 'Continue to approval';

  @override
  String get mViewBlocked => 'Data integrity unconfirmed';

  @override
  String get mViewBlockedInfo => 'Events cannot be validated yet.';

  @override
  String get mViewNoApproval => 'Approval unavailable';

  @override
  String get mViewApproval => 'Approval';

  @override
  String get mViewApproveTitle => 'Report approval';

  @override
  String get mViewFinal => 'Final review';

  @override
  String get mViewConfirm => 'Referee confirmation';

  @override
  String get mViewRule =>
      'Approval applies to the reviewed report version. It is not certification by the organiser.';

  @override
  String get mViewNoNotes => 'No notes added.';

  @override
  String get mViewAllowed => 'Approval is permitted once data is verified.';

  @override
  String get mViewEligible => 'The data required for review is available.';

  @override
  String get mViewApprove => 'Approve report';

  @override
  String get mViewApproving => 'Saving approval.';

  @override
  String get mViewProgress => 'Saving approval…';

  @override
  String get mViewNotApproved =>
      'Approval was not saved. The report remains unapproved.';

  @override
  String get mViewRetryApproval => 'Retry approval';

  @override
  String get mViewPreviewReport => 'Report preview';

  @override
  String get mViewPreview => 'Preview';

  @override
  String get mViewObservations => 'Notes';

  @override
  String get mViewDraftOnly => 'Draft — not approved by the referee.';

  @override
  String get mViewPrint => 'Print preview';

  @override
  String get mViewPrintInfo => 'Check the report before export.';

  @override
  String get mViewExporting => 'Preparing export…';

  @override
  String get mViewExportFailed => 'Export could not be confirmed.';

  @override
  String get mViewInternal => 'Internal approval · no external certification';

  @override
  String get mViewReportApproved => 'Report approved by referee.';

  @override
  String get mViewOnePlayer => 'participant';

  @override
  String get mViewNoResults => 'No results';

  @override
  String get mViewReviewed => 'Finished · review report';

  @override
  String get mViewStoredInfo => 'Watch storage acknowledgement received.';

  @override
  String get mViewCaution => 'Caution';

  @override
  String get mViewRed => 'Sending-off';

  @override
  String get mViewSub => 'Substitution';
}
