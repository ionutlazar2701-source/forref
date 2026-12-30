import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ro.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ro')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Ref App'**
  String get appTitle;

  /// No description provided for @matchesTitle.
  ///
  /// In en, this message translates to:
  /// **'Matches'**
  String get matchesTitle;

  /// No description provided for @newMatch.
  ///
  /// In en, this message translates to:
  /// **'New Match'**
  String get newMatch;

  /// No description provided for @emptyMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches yet'**
  String get emptyMatches;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @older.
  ///
  /// In en, this message translates to:
  /// **'Older'**
  String get older;

  /// No description provided for @statusSetup.
  ///
  /// In en, this message translates to:
  /// **'Setup'**
  String get statusSetup;

  /// No description provided for @statusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get statusReady;

  /// No description provided for @statusLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get statusLive;

  /// No description provided for @statusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statusPaused;

  /// No description provided for @statusHalfTime.
  ///
  /// In en, this message translates to:
  /// **'Half-time'**
  String get statusHalfTime;

  /// No description provided for @statusExtraTime.
  ///
  /// In en, this message translates to:
  /// **'Extra time'**
  String get statusExtraTime;

  /// No description provided for @statusFullTime.
  ///
  /// In en, this message translates to:
  /// **'Full time'**
  String get statusFullTime;

  /// No description provided for @statusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statusCompleted;

  /// No description provided for @homeFallback.
  ///
  /// In en, this message translates to:
  /// **'HOME'**
  String get homeFallback;

  /// No description provided for @awayFallback.
  ///
  /// In en, this message translates to:
  /// **'AWAY'**
  String get awayFallback;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Match setup'**
  String get setupTitle;

  /// No description provided for @homeTeam.
  ///
  /// In en, this message translates to:
  /// **'Home team'**
  String get homeTeam;

  /// No description provided for @awayTeam.
  ///
  /// In en, this message translates to:
  /// **'Away team'**
  String get awayTeam;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @competition.
  ///
  /// In en, this message translates to:
  /// **'Competition'**
  String get competition;

  /// No description provided for @venue.
  ///
  /// In en, this message translates to:
  /// **'Venue'**
  String get venue;

  /// No description provided for @halfLength.
  ///
  /// In en, this message translates to:
  /// **'Half length (minutes)'**
  String get halfLength;

  /// No description provided for @competitionFormatTitle.
  ///
  /// In en, this message translates to:
  /// **'Competition format'**
  String get competitionFormatTitle;

  /// No description provided for @competitionFormatNoExtraTime.
  ///
  /// In en, this message translates to:
  /// **'Standard — no additional playing periods'**
  String get competitionFormatNoExtraTime;

  /// No description provided for @competitionFormatExtraTimeMayApply.
  ///
  /// In en, this message translates to:
  /// **'Extra time or cup format may apply'**
  String get competitionFormatExtraTimeMayApply;

  /// No description provided for @penaltyShootOutAfterMatchEnd.
  ///
  /// In en, this message translates to:
  /// **'Penalty shoot-out after match end (if required)'**
  String get penaltyShootOutAfterMatchEnd;

  /// No description provided for @crewReferee.
  ///
  /// In en, this message translates to:
  /// **'Referee'**
  String get crewReferee;

  /// No description provided for @crewAr1.
  ///
  /// In en, this message translates to:
  /// **'Assistant 1'**
  String get crewAr1;

  /// No description provided for @crewAr2.
  ///
  /// In en, this message translates to:
  /// **'Assistant 2'**
  String get crewAr2;

  /// No description provided for @crewFourth.
  ///
  /// In en, this message translates to:
  /// **'Fourth official'**
  String get crewFourth;

  /// No description provided for @squadHome.
  ///
  /// In en, this message translates to:
  /// **'Home squad'**
  String get squadHome;

  /// No description provided for @squadAway.
  ///
  /// In en, this message translates to:
  /// **'Away squad'**
  String get squadAway;

  /// No description provided for @addPlayer.
  ///
  /// In en, this message translates to:
  /// **'Add player'**
  String get addPlayer;

  /// No description provided for @playerNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get playerNumber;

  /// No description provided for @playerName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get playerName;

  /// No description provided for @liveMatch.
  ///
  /// In en, this message translates to:
  /// **'Live Match'**
  String get liveMatch;

  /// No description provided for @awaitingWatch.
  ///
  /// In en, this message translates to:
  /// **'Sporting events are recorded on the watch.'**
  String get awaitingWatch;

  /// No description provided for @watchRehearsalReceived.
  ///
  /// In en, this message translates to:
  /// **'Match received from watch'**
  String get watchRehearsalReceived;

  /// No description provided for @kickOff.
  ///
  /// In en, this message translates to:
  /// **'Kick-off'**
  String get kickOff;

  /// No description provided for @matchStarted.
  ///
  /// In en, this message translates to:
  /// **'Match started'**
  String get matchStarted;

  /// No description provided for @kickOffNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Kick-off was not saved'**
  String get kickOffNotSaved;

  /// No description provided for @periodStartIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Period start incomplete'**
  String get periodStartIncomplete;

  /// No description provided for @completePeriodStart.
  ///
  /// In en, this message translates to:
  /// **'Complete period start'**
  String get completePeriodStart;

  /// No description provided for @periodStartNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Period start was not saved'**
  String get periodStartNotSaved;

  /// No description provided for @continuityExact.
  ///
  /// In en, this message translates to:
  /// **'Continuity exact'**
  String get continuityExact;

  /// No description provided for @continuityBounded.
  ///
  /// In en, this message translates to:
  /// **'Continuity bounded'**
  String get continuityBounded;

  /// No description provided for @elapsedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Elapsed unavailable'**
  String get elapsedUnavailable;

  /// No description provided for @suspendMatch.
  ///
  /// In en, this message translates to:
  /// **'Suspend match'**
  String get suspendMatch;

  /// No description provided for @matchSuspended.
  ///
  /// In en, this message translates to:
  /// **'Match suspended'**
  String get matchSuspended;

  /// No description provided for @suspensionOngoing.
  ///
  /// In en, this message translates to:
  /// **'Suspension ongoing'**
  String get suspensionOngoing;

  /// No description provided for @suspensionNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Suspension was not saved'**
  String get suspensionNotSaved;

  /// No description provided for @resumeMatch.
  ///
  /// In en, this message translates to:
  /// **'Resume match'**
  String get resumeMatch;

  /// No description provided for @resumeNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Resume was not saved'**
  String get resumeNotSaved;

  /// No description provided for @endPeriod.
  ///
  /// In en, this message translates to:
  /// **'End period'**
  String get endPeriod;

  /// No description provided for @endMatch.
  ///
  /// In en, this message translates to:
  /// **'End match'**
  String get endMatch;

  /// No description provided for @matchEndedTerminal.
  ///
  /// In en, this message translates to:
  /// **'Match ended'**
  String get matchEndedTerminal;

  /// No description provided for @matchEndNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Match end was not saved'**
  String get matchEndNotSaved;

  /// No description provided for @terminalBlockedAdditionalPlayingPhase.
  ///
  /// In en, this message translates to:
  /// **'An additional playing period is required before the match can end'**
  String get terminalBlockedAdditionalPlayingPhase;

  /// No description provided for @terminalBlockedPhaseDispositionUnresolved.
  ///
  /// In en, this message translates to:
  /// **'Competition format is unresolved — normal match end is not available'**
  String get terminalBlockedPhaseDispositionUnresolved;

  /// No description provided for @terminalBlockedActivePeriod.
  ///
  /// In en, this message translates to:
  /// **'A playing period is still active'**
  String get terminalBlockedActivePeriod;

  /// No description provided for @terminalBlockedOpenSuspension.
  ///
  /// In en, this message translates to:
  /// **'Formal suspension is still open'**
  String get terminalBlockedOpenSuspension;

  /// No description provided for @terminalBlockedAbandoned.
  ///
  /// In en, this message translates to:
  /// **'The match was abandoned'**
  String get terminalBlockedAbandoned;

  /// No description provided for @terminalBlockedAlreadyEnded.
  ///
  /// In en, this message translates to:
  /// **'The match has already ended'**
  String get terminalBlockedAlreadyEnded;

  /// No description provided for @terminalBlockedAmbiguousLineage.
  ///
  /// In en, this message translates to:
  /// **'Period lineage is ambiguous'**
  String get terminalBlockedAmbiguousLineage;

  /// No description provided for @terminalBlockedNoCompletedPlayingPhase.
  ///
  /// In en, this message translates to:
  /// **'No playing period has been completed'**
  String get terminalBlockedNoCompletedPlayingPhase;

  /// No description provided for @periodEnded.
  ///
  /// In en, this message translates to:
  /// **'Period {index} ended'**
  String periodEnded(int index);

  /// No description provided for @periodEndNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Period end was not saved'**
  String get periodEndNotSaved;

  /// No description provided for @interval.
  ///
  /// In en, this message translates to:
  /// **'Interval'**
  String get interval;

  /// No description provided for @periodEndedInterval.
  ///
  /// In en, this message translates to:
  /// **'Period {index} — ended'**
  String periodEndedInterval(int index);

  /// No description provided for @noActivePlayingPeriod.
  ///
  /// In en, this message translates to:
  /// **'No active playing period'**
  String get noActivePlayingPeriod;

  /// No description provided for @startPeriod2.
  ///
  /// In en, this message translates to:
  /// **'Start Period 2'**
  String get startPeriod2;

  /// No description provided for @activePeriodIndex.
  ///
  /// In en, this message translates to:
  /// **'Period {index}'**
  String activePeriodIndex(int index);

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @halfTime.
  ///
  /// In en, this message translates to:
  /// **'Half-time'**
  String get halfTime;

  /// No description provided for @startSecondHalf.
  ///
  /// In en, this message translates to:
  /// **'Start 2nd half'**
  String get startSecondHalf;

  /// No description provided for @extraTime.
  ///
  /// In en, this message translates to:
  /// **'Extra time'**
  String get extraTime;

  /// No description provided for @fullTime.
  ///
  /// In en, this message translates to:
  /// **'Full time'**
  String get fullTime;

  /// No description provided for @summary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get summary;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @goal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get goal;

  /// No description provided for @yellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get yellow;

  /// No description provided for @red.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get red;

  /// No description provided for @sub.
  ///
  /// In en, this message translates to:
  /// **'Sub'**
  String get sub;

  /// No description provided for @injury.
  ///
  /// In en, this message translates to:
  /// **'Injury'**
  String get injury;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @freeNumber.
  ///
  /// In en, this message translates to:
  /// **'Shirt number'**
  String get freeNumber;

  /// No description provided for @playerOut.
  ///
  /// In en, this message translates to:
  /// **'Out'**
  String get playerOut;

  /// No description provided for @playerIn.
  ///
  /// In en, this message translates to:
  /// **'In'**
  String get playerIn;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @addedTime.
  ///
  /// In en, this message translates to:
  /// **'Added time'**
  String get addedTime;

  /// No description provided for @finishMatch.
  ///
  /// In en, this message translates to:
  /// **'Finish match'**
  String get finishMatch;

  /// No description provided for @finishAnyway.
  ///
  /// In en, this message translates to:
  /// **'Finish anyway'**
  String get finishAnyway;

  /// No description provided for @reviewEvents.
  ///
  /// In en, this message translates to:
  /// **'Review events'**
  String get reviewEvents;

  /// No description provided for @addEvent.
  ///
  /// In en, this message translates to:
  /// **'Add event'**
  String get addEvent;

  /// No description provided for @backToMatch.
  ///
  /// In en, this message translates to:
  /// **'Back to match'**
  String get backToMatch;

  /// No description provided for @incomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete'**
  String get incomplete;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @romanian.
  ///
  /// In en, this message translates to:
  /// **'Romanian'**
  String get romanian;

  /// No description provided for @period1h.
  ///
  /// In en, this message translates to:
  /// **'1H'**
  String get period1h;

  /// No description provided for @period2h.
  ///
  /// In en, this message translates to:
  /// **'2H'**
  String get period2h;

  /// No description provided for @periodEt1.
  ///
  /// In en, this message translates to:
  /// **'ET1'**
  String get periodEt1;

  /// No description provided for @periodEt2.
  ///
  /// In en, this message translates to:
  /// **'ET2'**
  String get periodEt2;

  /// No description provided for @editEvent.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editEvent;

  /// No description provided for @nudgeMinus.
  ///
  /// In en, this message translates to:
  /// **'−30 s'**
  String get nudgeMinus;

  /// No description provided for @nudgePlus.
  ///
  /// In en, this message translates to:
  /// **'+30 s'**
  String get nudgePlus;

  /// No description provided for @ownGoal.
  ///
  /// In en, this message translates to:
  /// **'Own goal'**
  String get ownGoal;

  /// No description provided for @finishIncompleteBody.
  ///
  /// In en, this message translates to:
  /// **'There are incomplete events. Finish anyway?'**
  String get finishIncompleteBody;

  /// No description provided for @scoreLine.
  ///
  /// In en, this message translates to:
  /// **'{home} {homeScore} — {awayScore} {away}'**
  String scoreLine(String home, int homeScore, int awayScore, String away);

  /// No description provided for @watchActivationGate.
  ///
  /// In en, this message translates to:
  /// **'Activation test'**
  String get watchActivationGate;

  /// No description provided for @watchActivationGateClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed. Tap to write the debug gate.'**
  String get watchActivationGateClosed;

  /// No description provided for @watchActivationGateOpen.
  ///
  /// In en, this message translates to:
  /// **'Controlled. The debug gate read back.'**
  String get watchActivationGateOpen;

  /// No description provided for @watchActivationGateUnverified.
  ///
  /// In en, this message translates to:
  /// **'The debug gate did not read back.'**
  String get watchActivationGateUnverified;

  /// No description provided for @watchProvisionTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch provision'**
  String get watchProvisionTitle;

  /// No description provided for @watchProvisionInstallation.
  ///
  /// In en, this message translates to:
  /// **'Watch installation UUID'**
  String get watchProvisionInstallation;

  /// No description provided for @watchProvisionPrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare and listen'**
  String get watchProvisionPrepare;

  /// No description provided for @watchProvisionListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get watchProvisionListen;

  /// No description provided for @watchProvisionInspect.
  ///
  /// In en, this message translates to:
  /// **'Inspect provision'**
  String get watchProvisionInspect;

  /// No description provided for @watchProvisionCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel prepared'**
  String get watchProvisionCancel;

  /// No description provided for @watchProvisionEnroll.
  ///
  /// In en, this message translates to:
  /// **'Enroll witness'**
  String get watchProvisionEnroll;

  /// No description provided for @watchProvisionReadEnroll.
  ///
  /// In en, this message translates to:
  /// **'Read enroll'**
  String get watchProvisionReadEnroll;

  /// No description provided for @watchProvisionNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No saved match selected'**
  String get watchProvisionNoMatch;

  /// No description provided for @watchProvisionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Debug bridge unavailable'**
  String get watchProvisionUnavailable;

  /// No description provided for @watchPairConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect Watch'**
  String get watchPairConnect;

  /// No description provided for @watchDocumentOffer.
  ///
  /// In en, this message translates to:
  /// **'Offer Match Document'**
  String get watchDocumentOffer;

  /// No description provided for @watchDocumentChoose.
  ///
  /// In en, this message translates to:
  /// **'Select a saved match below to offer its configuration.'**
  String get watchDocumentChoose;

  /// No description provided for @watchDocumentOffered.
  ///
  /// In en, this message translates to:
  /// **'Offer open for five minutes. Run Sync from Watch Home.'**
  String get watchDocumentOffered;

  /// No description provided for @watchDocumentAssociation.
  ///
  /// In en, this message translates to:
  /// **'A verified visual pairing is required.'**
  String get watchDocumentAssociation;

  /// No description provided for @watchDocumentCapacity.
  ///
  /// In en, this message translates to:
  /// **'Three offers are open. Run Sync on the watch or wait for an offer to expire.'**
  String get watchDocumentCapacity;

  /// No description provided for @watchDocumentRecipient.
  ///
  /// In en, this message translates to:
  /// **'This document was issued to a different watch.'**
  String get watchDocumentRecipient;

  /// No description provided for @watchDocumentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This match cannot be offered as a Match Document.'**
  String get watchDocumentUnavailable;

  /// No description provided for @watchVisualOpen.
  ///
  /// In en, this message translates to:
  /// **'Choose Pair Phone on your watch.'**
  String get watchVisualOpen;

  /// No description provided for @watchVisualQuestion.
  ///
  /// In en, this message translates to:
  /// **'Is this the same code displayed on your watch?'**
  String get watchVisualQuestion;

  /// No description provided for @watchVisualYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, connect.'**
  String get watchVisualYes;

  /// No description provided for @watchVisualNo.
  ///
  /// In en, this message translates to:
  /// **'No, cancel.'**
  String get watchVisualNo;

  /// No description provided for @watchVisualSaving.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the watch to confirm it saved the pairing.'**
  String get watchVisualSaving;

  /// No description provided for @watchVisualPaired.
  ///
  /// In en, this message translates to:
  /// **'Visual pairing verified.'**
  String get watchVisualPaired;

  /// No description provided for @watchVisualNotAssociated.
  ///
  /// In en, this message translates to:
  /// **'No active Watch association.'**
  String get watchVisualNotAssociated;

  /// No description provided for @watchVisualEvidenceUncertain.
  ///
  /// In en, this message translates to:
  /// **'Watch association cannot be verified.'**
  String get watchVisualEvidenceUncertain;

  /// No description provided for @watchVisualVerifyConnection.
  ///
  /// In en, this message translates to:
  /// **'Verify connection'**
  String get watchVisualVerifyConnection;

  /// No description provided for @watchVisualVerifyOnWatch.
  ///
  /// In en, this message translates to:
  /// **'Choose Verify connection on your watch.'**
  String get watchVisualVerifyOnWatch;

  /// No description provided for @watchVisualConnectionChecked.
  ///
  /// In en, this message translates to:
  /// **'Peer confirmation received.'**
  String get watchVisualConnectionChecked;

  /// No description provided for @watchVisualUnpair.
  ///
  /// In en, this message translates to:
  /// **'Unpair Watch'**
  String get watchVisualUnpair;

  /// No description provided for @watchVisualUnpairExplanation.
  ///
  /// In en, this message translates to:
  /// **'Revoke this Watch connection? Your matches and assigned writers will not change.'**
  String get watchVisualUnpairExplanation;

  /// No description provided for @watchVisualRevoked.
  ///
  /// In en, this message translates to:
  /// **'Watch connection revoked.'**
  String get watchVisualRevoked;

  /// No description provided for @watchVisualRecover.
  ///
  /// In en, this message translates to:
  /// **'Recover pairing'**
  String get watchVisualRecover;

  /// No description provided for @watchVisualRecoverExplanation.
  ///
  /// In en, this message translates to:
  /// **'Start a new visual comparison. The previous pairing evidence is kept; matches will not change.'**
  String get watchVisualRecoverExplanation;

  /// No description provided for @watchVisualVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify this watch visually'**
  String get watchVisualVerify;

  /// No description provided for @watchVisualLegacy.
  ///
  /// In en, this message translates to:
  /// **'Existing pairing kept. Confirm it visually to upgrade.'**
  String get watchVisualLegacy;

  /// No description provided for @watchVisualReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace associated watch'**
  String get watchVisualReplace;

  /// No description provided for @watchVisualReplaceExplanation.
  ///
  /// In en, this message translates to:
  /// **'This changes the associated watch only. It does not change the authorized watch for any issued match.'**
  String get watchVisualReplaceExplanation;

  /// No description provided for @watchVisualExpired.
  ///
  /// In en, this message translates to:
  /// **'Pairing expired. Start a new session.'**
  String get watchVisualExpired;

  /// No description provided for @watchVisualCancelled.
  ///
  /// In en, this message translates to:
  /// **'Pairing cancelled.'**
  String get watchVisualCancelled;

  /// No description provided for @watchVisualStorage.
  ///
  /// In en, this message translates to:
  /// **'Pairing evidence could not be verified. No new pairing confirmed.'**
  String get watchVisualStorage;

  /// No description provided for @watchPairHint.
  ///
  /// In en, this message translates to:
  /// **'Then confirm pairing on the watch.'**
  String get watchPairHint;

  /// No description provided for @watchPairWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the watch. Open Provision and tap Confirm.'**
  String get watchPairWaiting;

  /// No description provided for @watchPairVerified.
  ///
  /// In en, this message translates to:
  /// **'Connected & Verified. Watch {installation}. The previous match was not changed.'**
  String watchPairVerified(String installation);

  /// No description provided for @watchPairReplay.
  ///
  /// In en, this message translates to:
  /// **'Connected & Verified. Watch {installation} was already paired.'**
  String watchPairReplay(String installation);

  /// No description provided for @watchPairWriterKept.
  ///
  /// In en, this message translates to:
  /// **'Stored watch {stored} was kept. This watch {request} was not adopted.'**
  String watchPairWriterKept(String stored, String request);

  /// No description provided for @watchTransferSend.
  ///
  /// In en, this message translates to:
  /// **'Send to Watch'**
  String get watchTransferSend;

  /// No description provided for @watchTransferHint.
  ///
  /// In en, this message translates to:
  /// **'Select a saved match, then send it to the paired watch.'**
  String get watchTransferHint;

  /// No description provided for @watchTransferWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the watch to verify this match.'**
  String get watchTransferWaiting;

  /// No description provided for @watchTransferVerified.
  ///
  /// In en, this message translates to:
  /// **'Configuration Verified. {home} v {away}, {minutes} min. Not activated.'**
  String watchTransferVerified(String home, String away, int minutes);

  /// No description provided for @watchTransferReplay.
  ///
  /// In en, this message translates to:
  /// **'Configuration Verified. {home} v {away}, {minutes} min, was already saved.'**
  String watchTransferReplay(String home, String away, int minutes);

  /// No description provided for @watchTransferKept.
  ///
  /// In en, this message translates to:
  /// **'Stored watch was kept ({detail}).'**
  String watchTransferKept(String detail);

  /// No description provided for @watchTransferUnpaired.
  ///
  /// In en, this message translates to:
  /// **'Pair the watch before sending a match.'**
  String get watchTransferUnpaired;

  /// No description provided for @watchTransferFixture.
  ///
  /// In en, this message translates to:
  /// **'This match is a pairing record. Choose a saved match.'**
  String get watchTransferFixture;

  /// No description provided for @watchTransferStarted.
  ///
  /// In en, this message translates to:
  /// **'This match has already started.'**
  String get watchTransferStarted;

  /// No description provided for @watchTransferConflict.
  ///
  /// In en, this message translates to:
  /// **'The stored match configuration was kept.'**
  String get watchTransferConflict;

  /// No description provided for @watchTransferFailed.
  ///
  /// In en, this message translates to:
  /// **'Transfer stopped ({reason}). The stored writer was not changed.'**
  String watchTransferFailed(String reason);

  /// No description provided for @watchLinkPaired.
  ///
  /// In en, this message translates to:
  /// **'Paired. This watch stays paired when you leave Settings.'**
  String get watchLinkPaired;

  /// No description provided for @watchLinkOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline. The paired watch was kept.'**
  String get watchLinkOffline;

  /// No description provided for @watchLinkReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting.'**
  String get watchLinkReconnecting;

  /// No description provided for @watchLinkReady.
  ///
  /// In en, this message translates to:
  /// **'Ready to sync.'**
  String get watchLinkReady;

  /// No description provided for @watchSyncNotSynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced.'**
  String get watchSyncNotSynced;

  /// No description provided for @watchSyncWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for watch.'**
  String get watchSyncWaiting;

  /// No description provided for @watchSyncSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing.'**
  String get watchSyncSyncing;

  /// No description provided for @watchSyncVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified on watch. {home} v {away}, {minutes} min. Not activated.'**
  String watchSyncVerified(String home, String away, int minutes);

  /// No description provided for @watchSyncRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry required. The stored match was kept.'**
  String get watchSyncRetry;

  /// No description provided for @watchPairFailed.
  ///
  /// In en, this message translates to:
  /// **'Pairing stopped ({reason}). The stored writer was not changed.'**
  String watchPairFailed(String reason);

  /// No description provided for @clockWithAdded.
  ///
  /// In en, this message translates to:
  /// **'{clock} +{minutes}'**
  String clockWithAdded(String clock, int minutes);

  /// No description provided for @trainingTitle.
  ///
  /// In en, this message translates to:
  /// **'Training'**
  String get trainingTitle;

  /// No description provided for @trainingNew.
  ///
  /// In en, this message translates to:
  /// **'New Training'**
  String get trainingNew;

  /// No description provided for @trainingTemplate.
  ///
  /// In en, this message translates to:
  /// **'30-minute intervals'**
  String get trainingTemplate;

  /// No description provided for @trainingEmpty.
  ///
  /// In en, this message translates to:
  /// **'No training plans yet'**
  String get trainingEmpty;

  /// No description provided for @trainingHistory.
  ///
  /// In en, this message translates to:
  /// **'Training history'**
  String get trainingHistory;

  /// No description provided for @trainingPlanName.
  ///
  /// In en, this message translates to:
  /// **'Plan name'**
  String get trainingPlanName;

  /// No description provided for @trainingActivityName.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get trainingActivityName;

  /// No description provided for @trainingWarmup.
  ///
  /// In en, this message translates to:
  /// **'Warm-up'**
  String get trainingWarmup;

  /// No description provided for @trainingWork.
  ///
  /// In en, this message translates to:
  /// **'Work'**
  String get trainingWork;

  /// No description provided for @trainingRecovery.
  ///
  /// In en, this message translates to:
  /// **'Recovery'**
  String get trainingRecovery;

  /// No description provided for @trainingCooldown.
  ///
  /// In en, this message translates to:
  /// **'Cooldown'**
  String get trainingCooldown;

  /// No description provided for @trainingRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get trainingRepeat;

  /// No description provided for @trainingMinutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get trainingMinutes;

  /// No description provided for @trainingSeconds.
  ///
  /// In en, this message translates to:
  /// **'Seconds'**
  String get trainingSeconds;

  /// No description provided for @trainingRepetitions.
  ///
  /// In en, this message translates to:
  /// **'Repetitions'**
  String get trainingRepetitions;

  /// No description provided for @trainingInstruction.
  ///
  /// In en, this message translates to:
  /// **'Instruction'**
  String get trainingInstruction;

  /// No description provided for @trainingAddBlock.
  ///
  /// In en, this message translates to:
  /// **'Add block'**
  String get trainingAddBlock;

  /// No description provided for @trainingAddActivity.
  ///
  /// In en, this message translates to:
  /// **'Add activity'**
  String get trainingAddActivity;

  /// No description provided for @trainingPlanned.
  ///
  /// In en, this message translates to:
  /// **'Planned {clock}'**
  String trainingPlanned(String clock);

  /// No description provided for @trainingSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get trainingSave;

  /// No description provided for @trainingSend.
  ///
  /// In en, this message translates to:
  /// **'Queue for Watch Sync'**
  String get trainingSend;

  /// No description provided for @trainingStored.
  ///
  /// In en, this message translates to:
  /// **'Stored on the watch'**
  String get trainingStored;

  /// No description provided for @trainingWaiting.
  ///
  /// In en, this message translates to:
  /// **'Run Sync from Watch Home. Storage is confirmed here when the watch reports it.'**
  String get trainingWaiting;

  /// No description provided for @trainingNotPaired.
  ///
  /// In en, this message translates to:
  /// **'Pair the watch before sending a plan.'**
  String get trainingNotPaired;

  /// No description provided for @trainingNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get trainingNotSaved;

  /// No description provided for @trainingOnPhone.
  ///
  /// In en, this message translates to:
  /// **'On this phone'**
  String get trainingOnPhone;

  /// No description provided for @trainingHistoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No training results yet'**
  String get trainingHistoryEmpty;

  /// No description provided for @trainingCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get trainingCompleted;

  /// No description provided for @trainingEndedEarly.
  ///
  /// In en, this message translates to:
  /// **'Ended early'**
  String get trainingEndedEarly;

  /// No description provided for @trainingRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded {clock}'**
  String trainingRecorded(String clock);

  /// No description provided for @trainingBlocks.
  ///
  /// In en, this message translates to:
  /// **'Blocks {done} of {total}'**
  String trainingBlocks(int done, int total);

  /// No description provided for @trainingRepetitionsDone.
  ///
  /// In en, this message translates to:
  /// **'Repetitions {done} of {total}'**
  String trainingRepetitionsDone(int done, int total);

  /// No description provided for @trainingSnapshot.
  ///
  /// In en, this message translates to:
  /// **'This result keeps the plan that was executed.'**
  String get trainingSnapshot;

  /// No description provided for @trainingHeartUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Heart rate unavailable'**
  String get trainingHeartUnavailable;

  /// No description provided for @trainingHeartSummary.
  ///
  /// In en, this message translates to:
  /// **'Heart rate {max} bpm max, {avg} bpm average'**
  String trainingHeartSummary(int max, int avg);

  /// No description provided for @trainingRouteUnavailable.
  ///
  /// In en, this message translates to:
  /// **'GPS route unavailable'**
  String get trainingRouteUnavailable;

  /// No description provided for @trainingTrackStored.
  ///
  /// In en, this message translates to:
  /// **'Track stored, {count} points'**
  String trainingTrackStored(int count);

  /// No description provided for @trainingTrackPartial.
  ///
  /// In en, this message translates to:
  /// **'Track stored, {count} points. The path is partial.'**
  String trainingTrackPartial(int count);

  /// No description provided for @trainingDistanceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Distance unavailable'**
  String get trainingDistanceUnavailable;

  /// No description provided for @trainingDistanceSummary.
  ///
  /// In en, this message translates to:
  /// **'Distance {km} km'**
  String trainingDistanceSummary(String km);

  /// No description provided for @trainingSpeedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Speed unavailable'**
  String get trainingSpeedUnavailable;

  /// No description provided for @trainingSpeedSummary.
  ///
  /// In en, this message translates to:
  /// **'Top speed {speed} km/h'**
  String trainingSpeedSummary(String speed);

  /// No description provided for @trainingRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get trainingRemove;

  /// No description provided for @trainingManual.
  ///
  /// In en, this message translates to:
  /// **'Manual advance'**
  String get trainingManual;

  /// No description provided for @trainingUncertain.
  ///
  /// In en, this message translates to:
  /// **'This session cannot be shown. The stored record is uncertain.'**
  String get trainingUncertain;

  /// No description provided for @trainingSyncedCompleted.
  ///
  /// In en, this message translates to:
  /// **'{name} was completed and synchronized. Recorded {clock}.'**
  String trainingSyncedCompleted(String name, String clock);

  /// No description provided for @trainingSyncedEarly.
  ///
  /// In en, this message translates to:
  /// **'{name} was ended early and synchronized. Recorded {clock}.'**
  String trainingSyncedEarly(String name, String clock);

  /// No description provided for @trainingSyncedFromWatch.
  ///
  /// In en, this message translates to:
  /// **'Synchronized from the watch'**
  String get trainingSyncedFromWatch;

  /// No description provided for @matchDetails.
  ///
  /// In en, this message translates to:
  /// **'Match details'**
  String get matchDetails;

  /// No description provided for @upcomingMatches.
  ///
  /// In en, this message translates to:
  /// **'Upcoming matches'**
  String get upcomingMatches;

  /// No description provided for @recordedMatches.
  ///
  /// In en, this message translates to:
  /// **'Recorded matches'**
  String get recordedMatches;

  /// No description provided for @searchMatches.
  ///
  /// In en, this message translates to:
  /// **'Search teams, competition or venue'**
  String get searchMatches;

  /// No description provided for @noMatchingFixtures.
  ///
  /// In en, this message translates to:
  /// **'No matches match these filters'**
  String get noMatchingFixtures;

  /// No description provided for @allMatches.
  ///
  /// In en, this message translates to:
  /// **'All matches'**
  String get allMatches;

  /// No description provided for @dataUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get dataUnavailable;

  /// No description provided for @dataUncertain.
  ///
  /// In en, this message translates to:
  /// **'Data could not be verified'**
  String get dataUncertain;

  /// No description provided for @matchLoadError.
  ///
  /// In en, this message translates to:
  /// **'Match information could not be loaded'**
  String get matchLoadError;

  /// No description provided for @matchNotFound.
  ///
  /// In en, this message translates to:
  /// **'Match not found'**
  String get matchNotFound;

  /// No description provided for @retryAction.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryAction;

  /// No description provided for @matchFixture.
  ///
  /// In en, this message translates to:
  /// **'Fixture'**
  String get matchFixture;

  /// No description provided for @matchKickoffTime.
  ///
  /// In en, this message translates to:
  /// **'Scheduled kick-off'**
  String get matchKickoffTime;

  /// No description provided for @matchAbbreviation.
  ///
  /// In en, this message translates to:
  /// **'Abbreviation'**
  String get matchAbbreviation;

  /// No description provided for @matchPrimaryKit.
  ///
  /// In en, this message translates to:
  /// **'Primary kit'**
  String get matchPrimaryKit;

  /// No description provided for @matchSecondaryKit.
  ///
  /// In en, this message translates to:
  /// **'Secondary kit'**
  String get matchSecondaryKit;

  /// No description provided for @matchColourHex.
  ///
  /// In en, this message translates to:
  /// **'Colour (RRGGBB)'**
  String get matchColourHex;

  /// No description provided for @matchRuleset.
  ///
  /// In en, this message translates to:
  /// **'Ruleset'**
  String get matchRuleset;

  /// No description provided for @matchExtraTimeRequired.
  ///
  /// In en, this message translates to:
  /// **'Extra time required'**
  String get matchExtraTimeRequired;

  /// No description provided for @matchExtraTimeLength.
  ///
  /// In en, this message translates to:
  /// **'Extra-time half length (minutes)'**
  String get matchExtraTimeLength;

  /// No description provided for @matchExtraTimeLocal.
  ///
  /// In en, this message translates to:
  /// **'Extra-time duration is stored on the phone. The current Watch document carries the regulation duration.'**
  String get matchExtraTimeLocal;

  /// No description provided for @matchUnknownFormat.
  ///
  /// In en, this message translates to:
  /// **'Extra-time decision unresolved'**
  String get matchUnknownFormat;

  /// No description provided for @matchUnknownRules.
  ///
  /// In en, this message translates to:
  /// **'Ruleset unavailable or unsupported'**
  String get matchUnknownRules;

  /// No description provided for @matchCrew.
  ///
  /// In en, this message translates to:
  /// **'Referee crew'**
  String get matchCrew;

  /// No description provided for @matchMyRole.
  ///
  /// In en, this message translates to:
  /// **'My role'**
  String get matchMyRole;

  /// No description provided for @matchSelectMyself.
  ///
  /// In en, this message translates to:
  /// **'Select myself'**
  String get matchSelectMyself;

  /// No description provided for @matchProfileName.
  ///
  /// In en, this message translates to:
  /// **'Profile name'**
  String get matchProfileName;

  /// No description provided for @matchTeamLibrary.
  ///
  /// In en, this message translates to:
  /// **'Team Library'**
  String get matchTeamLibrary;

  /// No description provided for @matchUseLibraryTeam.
  ///
  /// In en, this message translates to:
  /// **'Select team from library'**
  String get matchUseLibraryTeam;

  /// No description provided for @matchSaveLibraryTeam.
  ///
  /// In en, this message translates to:
  /// **'Save team to library'**
  String get matchSaveLibraryTeam;

  /// No description provided for @matchLibrarySaved.
  ///
  /// In en, this message translates to:
  /// **'Team saved to library'**
  String get matchLibrarySaved;

  /// No description provided for @matchLibraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No saved teams yet'**
  String get matchLibraryEmpty;

  /// No description provided for @matchLibraryPlayer.
  ///
  /// In en, this message translates to:
  /// **'Select library player'**
  String get matchLibraryPlayer;

  /// No description provided for @matchLibraryOfficial.
  ///
  /// In en, this message translates to:
  /// **'Select library official'**
  String get matchLibraryOfficial;

  /// No description provided for @matchLibraryNoEntries.
  ///
  /// In en, this message translates to:
  /// **'No matching library entries'**
  String get matchLibraryNoEntries;

  /// No description provided for @matchTeamOfficials.
  ///
  /// In en, this message translates to:
  /// **'Team officials'**
  String get matchTeamOfficials;

  /// No description provided for @matchAddOfficial.
  ///
  /// In en, this message translates to:
  /// **'Add official'**
  String get matchAddOfficial;

  /// No description provided for @matchOfficialRole.
  ///
  /// In en, this message translates to:
  /// **'Official role'**
  String get matchOfficialRole;

  /// No description provided for @matchStarter.
  ///
  /// In en, this message translates to:
  /// **'Starter'**
  String get matchStarter;

  /// No description provided for @matchSubstitute.
  ///
  /// In en, this message translates to:
  /// **'Substitute'**
  String get matchSubstitute;

  /// No description provided for @matchUnspecified.
  ///
  /// In en, this message translates to:
  /// **'Unspecified'**
  String get matchUnspecified;

  /// No description provided for @matchOptionalNotSupplied.
  ///
  /// In en, this message translates to:
  /// **'Not supplied'**
  String get matchOptionalNotSupplied;

  /// No description provided for @matchSaveDraft.
  ///
  /// In en, this message translates to:
  /// **'Save draft'**
  String get matchSaveDraft;

  /// No description provided for @matchSave.
  ///
  /// In en, this message translates to:
  /// **'Save match'**
  String get matchSave;

  /// No description provided for @matchEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit match'**
  String get matchEdit;

  /// No description provided for @matchDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get matchDraft;

  /// No description provided for @matchPrepared.
  ///
  /// In en, this message translates to:
  /// **'Prepared locally'**
  String get matchPrepared;

  /// No description provided for @matchPreparation.
  ///
  /// In en, this message translates to:
  /// **'Preparation'**
  String get matchPreparation;

  /// No description provided for @matchLocked.
  ///
  /// In en, this message translates to:
  /// **'Editing is closed for this match'**
  String get matchLocked;

  /// No description provided for @matchPrepareForWatch.
  ///
  /// In en, this message translates to:
  /// **'Prepare for Watch'**
  String get matchPrepareForWatch;

  /// No description provided for @matchWatchTransfer.
  ///
  /// In en, this message translates to:
  /// **'Watch transfer'**
  String get matchWatchTransfer;

  /// No description provided for @matchWatchUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Watch storage unconfirmed'**
  String get matchWatchUnconfirmed;

  /// No description provided for @matchWatchStored.
  ///
  /// In en, this message translates to:
  /// **'Watch confirmed storage of this match configuration'**
  String get matchWatchStored;

  /// No description provided for @matchWatchIssued.
  ///
  /// In en, this message translates to:
  /// **'Document issued · Watch storage unconfirmed'**
  String get matchWatchIssued;

  /// No description provided for @matchWatchOffered.
  ///
  /// In en, this message translates to:
  /// **'Offered to Watch · storage unconfirmed'**
  String get matchWatchOffered;

  /// No description provided for @matchWatchLegacyReceipt.
  ///
  /// In en, this message translates to:
  /// **'Watch configuration receipt recorded (legacy)'**
  String get matchWatchLegacyReceipt;

  /// No description provided for @matchWatchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Watch offer unavailable'**
  String get matchWatchUnavailable;

  /// No description provided for @matchWatchSaveFirst.
  ///
  /// In en, this message translates to:
  /// **'Save a valid match before preparing it for Watch'**
  String get matchWatchSaveFirst;

  /// No description provided for @matchValidTeam.
  ///
  /// In en, this message translates to:
  /// **'Enter a team name of up to 80 characters'**
  String get matchValidTeam;

  /// No description provided for @matchDifferentTeams.
  ///
  /// In en, this message translates to:
  /// **'Choose two different teams'**
  String get matchDifferentTeams;

  /// No description provided for @matchValidDuration.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive duration in whole minutes'**
  String get matchValidDuration;

  /// No description provided for @matchValidColour.
  ///
  /// In en, this message translates to:
  /// **'Enter a six-digit hexadecimal colour'**
  String get matchValidColour;

  /// No description provided for @matchDuplicateNumber.
  ///
  /// In en, this message translates to:
  /// **'This shirt number already exists in this squad'**
  String get matchDuplicateNumber;

  /// No description provided for @matchValidNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a shirt number from 1 to 99'**
  String get matchValidNumber;

  /// No description provided for @matchPlayerRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name or shirt number'**
  String get matchPlayerRequired;

  /// No description provided for @matchOfficialRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the official\'s name and role'**
  String get matchOfficialRequired;

  /// No description provided for @matchDuplicateOfficial.
  ///
  /// In en, this message translates to:
  /// **'This official already exists for this team'**
  String get matchDuplicateOfficial;

  /// No description provided for @matchSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Changes could not be saved'**
  String get matchSaveFailed;

  /// No description provided for @matchOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get matchOverview;

  /// No description provided for @matchEvents.
  ///
  /// In en, this message translates to:
  /// **'Match events'**
  String get matchEvents;

  /// No description provided for @matchStatistics.
  ///
  /// In en, this message translates to:
  /// **'Match statistics'**
  String get matchStatistics;

  /// No description provided for @matchPhysical.
  ///
  /// In en, this message translates to:
  /// **'Physical performance'**
  String get matchPhysical;

  /// No description provided for @matchWarmup.
  ///
  /// In en, this message translates to:
  /// **'Pre-match warm-up'**
  String get matchWarmup;

  /// No description provided for @matchReport.
  ///
  /// In en, this message translates to:
  /// **'Match report'**
  String get matchReport;

  /// No description provided for @matchFinalScore.
  ///
  /// In en, this message translates to:
  /// **'Final playing score'**
  String get matchFinalScore;

  /// No description provided for @matchHalfTimeScore.
  ///
  /// In en, this message translates to:
  /// **'Half-time score'**
  String get matchHalfTimeScore;

  /// No description provided for @matchRecordedDuration.
  ///
  /// In en, this message translates to:
  /// **'Recorded duration'**
  String get matchRecordedDuration;

  /// No description provided for @matchConfiguredDuration.
  ///
  /// In en, this message translates to:
  /// **'Configured half duration'**
  String get matchConfiguredDuration;

  /// No description provided for @matchResultUnverified.
  ///
  /// In en, this message translates to:
  /// **'Result unverified'**
  String get matchResultUnverified;

  /// No description provided for @matchOfficialRecordsMissing.
  ///
  /// In en, this message translates to:
  /// **'Official Watch records are unavailable locally'**
  String get matchOfficialRecordsMissing;

  /// No description provided for @matchLegacyEvents.
  ///
  /// In en, this message translates to:
  /// **'Historical local events'**
  String get matchLegacyEvents;

  /// No description provided for @matchRehearsalOnly.
  ///
  /// In en, this message translates to:
  /// **'Match received from watch'**
  String get matchRehearsalOnly;

  /// No description provided for @matchCoverage.
  ///
  /// In en, this message translates to:
  /// **'Event counts reflect available records. Complete totals are unverified.'**
  String get matchCoverage;

  /// No description provided for @matchNoEvents.
  ///
  /// In en, this message translates to:
  /// **'No available events'**
  String get matchNoEvents;

  /// No description provided for @matchEventType.
  ///
  /// In en, this message translates to:
  /// **'Event category'**
  String get matchEventType;

  /// No description provided for @matchEventTeam.
  ///
  /// In en, this message translates to:
  /// **'Event team'**
  String get matchEventTeam;

  /// No description provided for @matchAllEvents.
  ///
  /// In en, this message translates to:
  /// **'All events'**
  String get matchAllEvents;

  /// No description provided for @matchUncertainMinute.
  ///
  /// In en, this message translates to:
  /// **'Match minute unavailable'**
  String get matchUncertainMinute;

  /// No description provided for @matchSecondCautionDismissal.
  ///
  /// In en, this message translates to:
  /// **'Dismissal after second caution'**
  String get matchSecondCautionDismissal;

  /// No description provided for @matchNoPhysical.
  ///
  /// In en, this message translates to:
  /// **'No eligible match activity data is available'**
  String get matchNoPhysical;

  /// No description provided for @matchNoWarmup.
  ///
  /// In en, this message translates to:
  /// **'No synchronized warm-up is linked to this match'**
  String get matchNoWarmup;

  /// No description provided for @matchLocalOnlyFields.
  ///
  /// In en, this message translates to:
  /// **'Fixture details, kit colours, crew and team officials are stored on Mobile. The Watch document carries teams, players, regulation duration and supported rules.'**
  String get matchLocalOnlyFields;

  /// No description provided for @matchRoleLeft.
  ///
  /// In en, this message translates to:
  /// **'Field role'**
  String get matchRoleLeft;

  /// No description provided for @matchSetProfile.
  ///
  /// In en, this message translates to:
  /// **'Set profile name'**
  String get matchSetProfile;

  /// No description provided for @matchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get matchClear;

  /// No description provided for @matchWarmupSource.
  ///
  /// In en, this message translates to:
  /// **'Training sessions cannot currently be assigned to this match.'**
  String get matchWarmupSource;

  /// No description provided for @matchRecordPeriodStart.
  ///
  /// In en, this message translates to:
  /// **'Period started'**
  String get matchRecordPeriodStart;

  /// No description provided for @matchRecordPeriodEnd.
  ///
  /// In en, this message translates to:
  /// **'Period ended'**
  String get matchRecordPeriodEnd;

  /// No description provided for @matchRecordAbandoned.
  ///
  /// In en, this message translates to:
  /// **'Match abandoned'**
  String get matchRecordAbandoned;

  /// No description provided for @matchRecordIncident.
  ///
  /// In en, this message translates to:
  /// **'Recorded incident'**
  String get matchRecordIncident;

  /// No description provided for @matchExtraTimeResult.
  ///
  /// In en, this message translates to:
  /// **'Extra-time result'**
  String get matchExtraTimeResult;

  /// No description provided for @matchShootoutResult.
  ///
  /// In en, this message translates to:
  /// **'Penalty shoot-out result'**
  String get matchShootoutResult;

  /// No description provided for @matchRecordLifecycle.
  ///
  /// In en, this message translates to:
  /// **'Match lifecycle'**
  String get matchRecordLifecycle;

  /// No description provided for @matchRulesEnabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get matchRulesEnabled;

  /// No description provided for @matchRulesDisabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get matchRulesDisabled;

  /// No description provided for @trainNext.
  ///
  /// In en, this message translates to:
  /// **'Next Session'**
  String get trainNext;

  /// No description provided for @trainWeek.
  ///
  /// In en, this message translates to:
  /// **'This Week'**
  String get trainWeek;

  /// No description provided for @trainLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest Session'**
  String get trainLatest;

  /// No description provided for @trainPlans.
  ///
  /// In en, this message translates to:
  /// **'My Plans'**
  String get trainPlans;

  /// No description provided for @trainTemplates.
  ///
  /// In en, this message translates to:
  /// **'Template Library'**
  String get trainTemplates;

  /// No description provided for @trainNoNext.
  ///
  /// In en, this message translates to:
  /// **'No upcoming training is scheduled.'**
  String get trainNoNext;

  /// No description provided for @trainNoRecord.
  ///
  /// In en, this message translates to:
  /// **'No recorded session. Activity without a Watch recording does not appear here.'**
  String get trainNoRecord;

  /// No description provided for @trainPlanned.
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get trainPlanned;

  /// No description provided for @trainRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get trainRecorded;

  /// No description provided for @trainUnknownDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration depends on manual completion'**
  String get trainUnknownDuration;

  /// No description provided for @trainSchedule.
  ///
  /// In en, this message translates to:
  /// **'Scheduled date'**
  String get trainSchedule;

  /// No description provided for @trainUnscheduled.
  ///
  /// In en, this message translates to:
  /// **'No date scheduled'**
  String get trainUnscheduled;

  /// No description provided for @trainBuilder.
  ///
  /// In en, this message translates to:
  /// **'Training Builder'**
  String get trainBuilder;

  /// No description provided for @trainCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get trainCategory;

  /// No description provided for @trainIntervals.
  ///
  /// In en, this message translates to:
  /// **'Intervals'**
  String get trainIntervals;

  /// No description provided for @trainSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get trainSpeed;

  /// No description provided for @trainEndurance.
  ///
  /// In en, this message translates to:
  /// **'Endurance'**
  String get trainEndurance;

  /// No description provided for @trainAgility.
  ///
  /// In en, this message translates to:
  /// **'Agility'**
  String get trainAgility;

  /// No description provided for @trainRecovery.
  ///
  /// In en, this message translates to:
  /// **'Recovery'**
  String get trainRecovery;

  /// No description provided for @trainFitnessTest.
  ///
  /// In en, this message translates to:
  /// **'Fitness Test'**
  String get trainFitnessTest;

  /// No description provided for @trainAllCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get trainAllCategories;

  /// No description provided for @trainSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get trainSearch;

  /// No description provided for @trainNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results match the current filters.'**
  String get trainNoResults;

  /// No description provided for @trainLocalError.
  ///
  /// In en, this message translates to:
  /// **'Local training data could not be read.'**
  String get trainLocalError;

  /// No description provided for @trainResume.
  ///
  /// In en, this message translates to:
  /// **'Resume Draft'**
  String get trainResume;

  /// No description provided for @trainDraft.
  ///
  /// In en, this message translates to:
  /// **'Save Draft'**
  String get trainDraft;

  /// No description provided for @trainDraftSaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved'**
  String get trainDraftSaved;

  /// No description provided for @trainDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard Changes'**
  String get trainDiscard;

  /// No description provided for @trainContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue Editing'**
  String get trainContinue;

  /// No description provided for @trainUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Save your draft or discard your changes before leaving.'**
  String get trainUnsaved;

  /// No description provided for @trainSaveSession.
  ///
  /// In en, this message translates to:
  /// **'Save Session'**
  String get trainSaveSession;

  /// No description provided for @trainNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get trainNameRequired;

  /// No description provided for @trainCategoryRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose a category.'**
  String get trainCategoryRequired;

  /// No description provided for @trainBlocksRequired.
  ///
  /// In en, this message translates to:
  /// **'Add at least one block.'**
  String get trainBlocksRequired;

  /// No description provided for @trainInvalidPlan.
  ///
  /// In en, this message translates to:
  /// **'The structure does not fit the supported training format.'**
  String get trainInvalidPlan;

  /// No description provided for @trainBlockRole.
  ///
  /// In en, this message translates to:
  /// **'Block type'**
  String get trainBlockRole;

  /// No description provided for @trainGroupName.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get trainGroupName;

  /// No description provided for @trainCompletion.
  ///
  /// In en, this message translates to:
  /// **'Completion method'**
  String get trainCompletion;

  /// No description provided for @trainTimed.
  ///
  /// In en, this message translates to:
  /// **'Timed'**
  String get trainTimed;

  /// No description provided for @trainDurationInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a positive duration up to 3 hours and seconds from 0 to 59.'**
  String get trainDurationInvalid;

  /// No description provided for @trainRepeatInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter between 2 and 30 repetitions.'**
  String get trainRepeatInvalid;

  /// No description provided for @trainEasyRun.
  ///
  /// In en, this message translates to:
  /// **'Easy running'**
  String get trainEasyRun;

  /// No description provided for @trainRun.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get trainRun;

  /// No description provided for @trainSprint.
  ///
  /// In en, this message translates to:
  /// **'Sprint'**
  String get trainSprint;

  /// No description provided for @trainWalk.
  ///
  /// In en, this message translates to:
  /// **'Walking'**
  String get trainWalk;

  /// No description provided for @trainMobility.
  ///
  /// In en, this message translates to:
  /// **'Dynamic mobility'**
  String get trainMobility;

  /// No description provided for @trainLateral.
  ///
  /// In en, this message translates to:
  /// **'Lateral movement'**
  String get trainLateral;

  /// No description provided for @trainBackward.
  ///
  /// In en, this message translates to:
  /// **'Backward running'**
  String get trainBackward;

  /// No description provided for @trainChangeDirection.
  ///
  /// In en, this message translates to:
  /// **'Change of direction'**
  String get trainChangeDirection;

  /// No description provided for @trainStanding.
  ///
  /// In en, this message translates to:
  /// **'Standing recovery'**
  String get trainStanding;

  /// No description provided for @trainStretch.
  ///
  /// In en, this message translates to:
  /// **'Stretching'**
  String get trainStretch;

  /// No description provided for @trainCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom activity'**
  String get trainCustom;

  /// No description provided for @trainSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get trainSaveChanges;

  /// No description provided for @trainAddGroup.
  ///
  /// In en, this message translates to:
  /// **'Add Repeat Group'**
  String get trainAddGroup;

  /// No description provided for @trainEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit Plan'**
  String get trainEdit;

  /// No description provided for @trainDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate Plan'**
  String get trainDuplicate;

  /// No description provided for @trainDuplicateBlock.
  ///
  /// In en, this message translates to:
  /// **'Duplicate Block'**
  String get trainDuplicateBlock;

  /// No description provided for @trainMoveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get trainMoveUp;

  /// No description provided for @trainMoveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get trainMoveDown;

  /// No description provided for @trainPreview.
  ///
  /// In en, this message translates to:
  /// **'Structure Preview'**
  String get trainPreview;

  /// No description provided for @trainOneRepetition.
  ///
  /// In en, this message translates to:
  /// **'One repetition'**
  String get trainOneRepetition;

  /// No description provided for @trainGroupTotal.
  ///
  /// In en, this message translates to:
  /// **'Group total'**
  String get trainGroupTotal;

  /// No description provided for @trainPlanDetails.
  ///
  /// In en, this message translates to:
  /// **'Training Plan Details'**
  String get trainPlanDetails;

  /// No description provided for @trainSort.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get trainSort;

  /// No description provided for @trainRecent.
  ///
  /// In en, this message translates to:
  /// **'Recently used'**
  String get trainRecent;

  /// No description provided for @trainAZ.
  ///
  /// In en, this message translates to:
  /// **'Name A–Z'**
  String get trainAZ;

  /// No description provided for @trainDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get trainDuration;

  /// No description provided for @trainExecutions.
  ///
  /// In en, this message translates to:
  /// **'Recorded executions'**
  String get trainExecutions;

  /// No description provided for @trainLastExecution.
  ///
  /// In en, this message translates to:
  /// **'Last execution'**
  String get trainLastExecution;

  /// No description provided for @trainViewExecutions.
  ///
  /// In en, this message translates to:
  /// **'View Executions'**
  String get trainViewExecutions;

  /// No description provided for @trainViewPlan.
  ///
  /// In en, this message translates to:
  /// **'View Plan'**
  String get trainViewPlan;

  /// No description provided for @trainArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive Plan'**
  String get trainArchive;

  /// No description provided for @trainArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get trainArchived;

  /// No description provided for @trainUseTemplate.
  ///
  /// In en, this message translates to:
  /// **'Use Template'**
  String get trainUseTemplate;

  /// No description provided for @trainTemplateIntervals.
  ///
  /// In en, this message translates to:
  /// **'Interval conditioning'**
  String get trainTemplateIntervals;

  /// No description provided for @trainTemplateIntervalsDesc.
  ///
  /// In en, this message translates to:
  /// **'Six running intervals with walking recoveries.'**
  String get trainTemplateIntervalsDesc;

  /// No description provided for @trainTemplateSprints.
  ///
  /// In en, this message translates to:
  /// **'Repeated sprints'**
  String get trainTemplateSprints;

  /// No description provided for @trainTemplateSprintsDesc.
  ///
  /// In en, this message translates to:
  /// **'Short sprints with walking between efforts.'**
  String get trainTemplateSprintsDesc;

  /// No description provided for @trainTemplateEndurance.
  ///
  /// In en, this message translates to:
  /// **'Aerobic endurance'**
  String get trainTemplateEndurance;

  /// No description provided for @trainTemplateEnduranceDesc.
  ///
  /// In en, this message translates to:
  /// **'Steady running with an easy warm-up and cooldown.'**
  String get trainTemplateEnduranceDesc;

  /// No description provided for @trainTemplateAgility.
  ///
  /// In en, this message translates to:
  /// **'Change of direction'**
  String get trainTemplateAgility;

  /// No description provided for @trainTemplateAgilityDesc.
  ///
  /// In en, this message translates to:
  /// **'Repeat changes of direction with standing recovery.'**
  String get trainTemplateAgilityDesc;

  /// No description provided for @trainTemplateRecovery.
  ///
  /// In en, this message translates to:
  /// **'Recovery session'**
  String get trainTemplateRecovery;

  /// No description provided for @trainTemplateRecoveryDesc.
  ///
  /// In en, this message translates to:
  /// **'Easy movement with walking and stretching.'**
  String get trainTemplateRecoveryDesc;

  /// No description provided for @trainTemplateFitness.
  ///
  /// In en, this message translates to:
  /// **'Fitness test preparation'**
  String get trainTemplateFitness;

  /// No description provided for @trainTemplateFitnessDesc.
  ///
  /// In en, this message translates to:
  /// **'Practice alternating timed efforts and recovery.'**
  String get trainTemplateFitnessDesc;

  /// No description provided for @trainPrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare for Watch'**
  String get trainPrepare;

  /// No description provided for @trainPrepareUpdated.
  ///
  /// In en, this message translates to:
  /// **'Prepare Updated Plan'**
  String get trainPrepareUpdated;

  /// No description provided for @trainReviewCompatibility.
  ///
  /// In en, this message translates to:
  /// **'Review Compatibility'**
  String get trainReviewCompatibility;

  /// No description provided for @trainCompatible.
  ///
  /// In en, this message translates to:
  /// **'Compatible with the current Watch training format.'**
  String get trainCompatible;

  /// No description provided for @trainTooManySteps.
  ///
  /// In en, this message translates to:
  /// **'The Watch execution format supports up to 400 expanded activities. Reduce the number of blocks or repetitions.'**
  String get trainTooManySteps;

  /// No description provided for @trainTarget.
  ///
  /// In en, this message translates to:
  /// **'Target watch'**
  String get trainTarget;

  /// No description provided for @trainPairMissing.
  ///
  /// In en, this message translates to:
  /// **'No verified watch association.'**
  String get trainPairMissing;

  /// No description provided for @trainExchangeDisabled.
  ///
  /// In en, this message translates to:
  /// **'Training exchange is unavailable in this build.'**
  String get trainExchangeDisabled;

  /// No description provided for @trainListenerReady.
  ///
  /// In en, this message translates to:
  /// **'Phone listener available. Watch connection is unconfirmed.'**
  String get trainListenerReady;

  /// No description provided for @trainListenerOffline.
  ///
  /// In en, this message translates to:
  /// **'Phone listener unavailable.'**
  String get trainListenerOffline;

  /// No description provided for @trainReceiptPending.
  ///
  /// In en, this message translates to:
  /// **'Queued. Run Sync from Watch Home. Watch storage is unconfirmed.'**
  String get trainReceiptPending;

  /// No description provided for @trainOutdated.
  ///
  /// In en, this message translates to:
  /// **'An earlier revision was confirmed on this watch.'**
  String get trainOutdated;

  /// No description provided for @trainOfferChanged.
  ///
  /// In en, this message translates to:
  /// **'The plan changed. Review the current revision before sending.'**
  String get trainOfferChanged;

  /// No description provided for @trainVersion.
  ///
  /// In en, this message translates to:
  /// **'Plan revision'**
  String get trainVersion;

  /// No description provided for @trainList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get trainList;

  /// No description provided for @trainCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get trainCalendar;

  /// No description provided for @trainDateRange.
  ///
  /// In en, this message translates to:
  /// **'Date range'**
  String get trainDateRange;

  /// No description provided for @trainPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get trainPrevious;

  /// No description provided for @trainNextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get trainNextMonth;

  /// No description provided for @trainSelectCompare.
  ///
  /// In en, this message translates to:
  /// **'Select for comparison'**
  String get trainSelectCompare;

  /// No description provided for @trainCompare.
  ///
  /// In en, this message translates to:
  /// **'Compare Sessions'**
  String get trainCompare;

  /// No description provided for @trainSelectTwo.
  ///
  /// In en, this message translates to:
  /// **'Select two distinct recorded sessions to compare.'**
  String get trainSelectTwo;

  /// No description provided for @trainDetails.
  ///
  /// In en, this message translates to:
  /// **'Session Details'**
  String get trainDetails;

  /// No description provided for @trainOverview.
  ///
  /// In en, this message translates to:
  /// **'Session Overview'**
  String get trainOverview;

  /// No description provided for @trainExecution.
  ///
  /// In en, this message translates to:
  /// **'Training Execution'**
  String get trainExecution;

  /// No description provided for @trainMovement.
  ///
  /// In en, this message translates to:
  /// **'Movement Analysis'**
  String get trainMovement;

  /// No description provided for @trainRoute.
  ///
  /// In en, this message translates to:
  /// **'GPS Route'**
  String get trainRoute;

  /// No description provided for @trainHeatmap.
  ///
  /// In en, this message translates to:
  /// **'GPS Fix Density'**
  String get trainHeatmap;

  /// No description provided for @trainRouteScope.
  ///
  /// In en, this message translates to:
  /// **'This geographic view uses recorded fixes. Gaps remain open.'**
  String get trainRouteScope;

  /// No description provided for @trainSampledSpeed.
  ///
  /// In en, this message translates to:
  /// **'Average speed over observed GPS segments'**
  String get trainSampledSpeed;

  /// No description provided for @trainSampledDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance over observed GPS segments'**
  String get trainSampledDistance;

  /// No description provided for @trainCoverage.
  ///
  /// In en, this message translates to:
  /// **'Data Sources & Coverage'**
  String get trainCoverage;

  /// No description provided for @trainSource.
  ///
  /// In en, this message translates to:
  /// **'FORREF Watch'**
  String get trainSource;

  /// No description provided for @trainPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial recording coverage'**
  String get trainPartial;

  /// No description provided for @trainGpsCoverage.
  ///
  /// In en, this message translates to:
  /// **'Distance and top speed describe accepted GPS segments.'**
  String get trainGpsCoverage;

  /// No description provided for @trainIntervalsAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Interval Analysis'**
  String get trainIntervalsAnalysis;

  /// No description provided for @trainNoIntervals.
  ///
  /// In en, this message translates to:
  /// **'No work or recovery intervals in this recording.'**
  String get trainNoIntervals;

  /// No description provided for @trainHeart.
  ///
  /// In en, this message translates to:
  /// **'Heart Rate Analysis'**
  String get trainHeart;

  /// No description provided for @trainHeartAvg.
  ///
  /// In en, this message translates to:
  /// **'Average heart rate'**
  String get trainHeartAvg;

  /// No description provided for @trainHeartMax.
  ///
  /// In en, this message translates to:
  /// **'Maximum heart rate'**
  String get trainHeartMax;

  /// No description provided for @trainHeartScope.
  ///
  /// In en, this message translates to:
  /// **'Each point is a recorded change at the elapsed time since start.'**
  String get trainHeartScope;

  /// No description provided for @trainUnobserved.
  ///
  /// In en, this message translates to:
  /// **'Unobserved'**
  String get trainUnobserved;

  /// No description provided for @trainRepeatRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded repetitions'**
  String get trainRepeatRecorded;

  /// No description provided for @trainReference.
  ///
  /// In en, this message translates to:
  /// **'Reference Session'**
  String get trainReference;

  /// No description provided for @trainComparison.
  ///
  /// In en, this message translates to:
  /// **'Comparison Session'**
  String get trainComparison;

  /// No description provided for @trainSameStructure.
  ///
  /// In en, this message translates to:
  /// **'The sessions have the same planned structure.'**
  String get trainSameStructure;

  /// No description provided for @trainDifferentStructure.
  ///
  /// In en, this message translates to:
  /// **'The sessions have different planned structures. Interval differences are unavailable.'**
  String get trainDifferentStructure;

  /// No description provided for @trainNotComparable.
  ///
  /// In en, this message translates to:
  /// **'Comparable measurement unavailable'**
  String get trainNotComparable;

  /// No description provided for @trainDifference.
  ///
  /// In en, this message translates to:
  /// **'Difference'**
  String get trainDifference;

  /// No description provided for @trainChangeSession.
  ///
  /// In en, this message translates to:
  /// **'Change Selected Session'**
  String get trainChangeSession;

  /// No description provided for @trainPercentUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Percentage unavailable for a zero reference.'**
  String get trainPercentUnavailable;

  /// No description provided for @trainWarmupAssign.
  ///
  /// In en, this message translates to:
  /// **'Assign Warm-up to Match'**
  String get trainWarmupAssign;

  /// No description provided for @trainWarmupChange.
  ///
  /// In en, this message translates to:
  /// **'Change Assigned Warm-up'**
  String get trainWarmupChange;

  /// No description provided for @trainWarmupRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove Assignment'**
  String get trainWarmupRemove;

  /// No description provided for @trainWarmupCreate.
  ///
  /// In en, this message translates to:
  /// **'Create Warm-up Plan'**
  String get trainWarmupCreate;

  /// No description provided for @trainWarmupPrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare Warm-up for Watch'**
  String get trainWarmupPrepare;

  /// No description provided for @trainWarmupLink.
  ///
  /// In en, this message translates to:
  /// **'Link Recorded Warm-up'**
  String get trainWarmupLink;

  /// No description provided for @trainWarmupNoExecution.
  ///
  /// In en, this message translates to:
  /// **'No recorded warm-up is linked to this match.'**
  String get trainWarmupNoExecution;

  /// No description provided for @trainWarmupNoEligible.
  ///
  /// In en, this message translates to:
  /// **'No unlinked recorded execution matches this exact plan revision.'**
  String get trainWarmupNoEligible;

  /// No description provided for @trainWarmupRevision.
  ///
  /// In en, this message translates to:
  /// **'The assigned revision differs from the current plan. Assign the updated plan to prepare it.'**
  String get trainWarmupRevision;

  /// No description provided for @trainAssociatedMatch.
  ///
  /// In en, this message translates to:
  /// **'Associated match'**
  String get trainAssociatedMatch;

  /// No description provided for @trainConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get trainConfirm;

  /// No description provided for @trainWeekSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} recorded sessions · {duration} recorded'**
  String trainWeekSummary(int count, String duration);

  /// No description provided for @trainWarmupAssociationHelp.
  ///
  /// In en, this message translates to:
  /// **'Sync the watch to send this warm-up to the match menu. Choose WARM-UP on your watch. The result syncs with the match.'**
  String get trainWarmupAssociationHelp;

  /// No description provided for @trainShowArchived.
  ///
  /// In en, this message translates to:
  /// **'Show archived plans'**
  String get trainShowArchived;

  /// No description provided for @trainUnknownCategory.
  ///
  /// In en, this message translates to:
  /// **'Category unavailable'**
  String get trainUnknownCategory;

  /// No description provided for @trainRouteMap.
  ///
  /// In en, this message translates to:
  /// **'Geographic view'**
  String get trainRouteMap;

  /// No description provided for @trainDurationChart.
  ///
  /// In en, this message translates to:
  /// **'Planned and recorded duration'**
  String get trainDurationChart;

  /// No description provided for @trainSpeedChart.
  ///
  /// In en, this message translates to:
  /// **'Observed GPS speed by work interval'**
  String get trainSpeedChart;

  /// No description provided for @trainReferenceSelect.
  ///
  /// In en, this message translates to:
  /// **'Select Reference Session'**
  String get trainReferenceSelect;

  /// No description provided for @trainComparisonSelect.
  ///
  /// In en, this message translates to:
  /// **'Select Comparison Session'**
  String get trainComparisonSelect;

  /// No description provided for @trainDraftRetained.
  ///
  /// In en, this message translates to:
  /// **'Session saved. The earlier draft could not be removed.'**
  String get trainDraftRetained;

  /// No description provided for @trainEditBlock.
  ///
  /// In en, this message translates to:
  /// **'Edit Block'**
  String get trainEditBlock;

  /// No description provided for @trainWatchCapacity.
  ///
  /// In en, this message translates to:
  /// **'This plan’s expanded recording exceeds Watch storage capacity. Shorten the structure or reduce repetitions.'**
  String get trainWatchCapacity;

  /// No description provided for @perfTitle.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get perfTitle;

  /// No description provided for @perfFour.
  ///
  /// In en, this message translates to:
  /// **'Last 4 weeks'**
  String get perfFour;

  /// No description provided for @perfEight.
  ///
  /// In en, this message translates to:
  /// **'Last 8 weeks'**
  String get perfEight;

  /// No description provided for @perfSeason.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get perfSeason;

  /// No description provided for @perfSeasonDates.
  ///
  /// In en, this message translates to:
  /// **'Set season dates'**
  String get perfSeasonDates;

  /// No description provided for @perfSeasonMissing.
  ///
  /// In en, this message translates to:
  /// **'Choose the first and last day of the season to analyze it.'**
  String get perfSeasonMissing;

  /// No description provided for @perfActivity.
  ///
  /// In en, this message translates to:
  /// **'Your Activity'**
  String get perfActivity;

  /// No description provided for @perfTimeline.
  ///
  /// In en, this message translates to:
  /// **'Activity Over Time'**
  String get perfTimeline;

  /// No description provided for @perfTraining.
  ///
  /// In en, this message translates to:
  /// **'Training Performance'**
  String get perfTraining;

  /// No description provided for @perfOfficiating.
  ///
  /// In en, this message translates to:
  /// **'Officiating Activity'**
  String get perfOfficiating;

  /// No description provided for @perfMinutes.
  ///
  /// In en, this message translates to:
  /// **'Minutes'**
  String get perfMinutes;

  /// No description provided for @perfSessions.
  ///
  /// In en, this message translates to:
  /// **'Recorded training sessions'**
  String get perfSessions;

  /// No description provided for @perfMatches.
  ///
  /// In en, this message translates to:
  /// **'Recorded football matches'**
  String get perfMatches;

  /// No description provided for @perfDuration.
  ///
  /// In en, this message translates to:
  /// **'Recorded training duration'**
  String get perfDuration;

  /// No description provided for @perfWarmMatches.
  ///
  /// In en, this message translates to:
  /// **'Matches with a recorded warm-up'**
  String get perfWarmMatches;

  /// No description provided for @perfVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get perfVolume;

  /// No description provided for @perfDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get perfDistance;

  /// No description provided for @perfSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get perfSpeed;

  /// No description provided for @perfHeart.
  ///
  /// In en, this message translates to:
  /// **'Heart Rate'**
  String get perfHeart;

  /// No description provided for @perfEvents.
  ///
  /// In en, this message translates to:
  /// **'Event Statistics'**
  String get perfEvents;

  /// No description provided for @perfPhysical.
  ///
  /// In en, this message translates to:
  /// **'Physical'**
  String get perfPhysical;

  /// No description provided for @perfPreparation.
  ///
  /// In en, this message translates to:
  /// **'Preparation'**
  String get perfPreparation;

  /// No description provided for @perfOffline.
  ///
  /// In en, this message translates to:
  /// **'Read errors affect some of these records.'**
  String get perfOffline;

  /// No description provided for @perfUndated.
  ///
  /// In en, this message translates to:
  /// **'Some match records cannot be placed in this period or verified.'**
  String get perfUndated;

  /// No description provided for @perfNoActivity.
  ///
  /// In en, this message translates to:
  /// **'No recorded activity in this period.'**
  String get perfNoActivity;

  /// No description provided for @perfNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No records match the selected filters.'**
  String get perfNoMatches;

  /// No description provided for @perfUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unclassified'**
  String get perfUnknown;

  /// No description provided for @perfCategorySourceMissing.
  ///
  /// In en, this message translates to:
  /// **'Training categories could not be read.'**
  String get perfCategorySourceMissing;

  /// No description provided for @perfMeanWeek.
  ///
  /// In en, this message translates to:
  /// **'Average recorded minutes per week'**
  String get perfMeanWeek;

  /// No description provided for @perfActiveWeeks.
  ///
  /// In en, this message translates to:
  /// **'Weeks with a recorded training session'**
  String get perfActiveWeeks;

  /// No description provided for @perfWeeklyDuration.
  ///
  /// In en, this message translates to:
  /// **'Weekly recorded training duration'**
  String get perfWeeklyDuration;

  /// No description provided for @perfWeeklySessions.
  ///
  /// In en, this message translates to:
  /// **'Weekly recorded training sessions'**
  String get perfWeeklySessions;

  /// No description provided for @perfCategoryVolume.
  ///
  /// In en, this message translates to:
  /// **'Recorded duration by category'**
  String get perfCategoryVolume;

  /// No description provided for @perfTotalDistance.
  ///
  /// In en, this message translates to:
  /// **'Total eligible distance'**
  String get perfTotalDistance;

  /// No description provided for @perfWeeklyDistance.
  ///
  /// In en, this message translates to:
  /// **'Weekly eligible distance'**
  String get perfWeeklyDistance;

  /// No description provided for @perfDistanceSessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions with eligible distance'**
  String get perfDistanceSessions;

  /// No description provided for @perfPlan.
  ///
  /// In en, this message translates to:
  /// **'Training plan'**
  String get perfPlan;

  /// No description provided for @perfStructure.
  ///
  /// In en, this message translates to:
  /// **'Comparable structure'**
  String get perfStructure;

  /// No description provided for @perfRevision.
  ///
  /// In en, this message translates to:
  /// **'Revision'**
  String get perfRevision;

  /// No description provided for @perfMeanSpeed.
  ///
  /// In en, this message translates to:
  /// **'Mean session average speed'**
  String get perfMeanSpeed;

  /// No description provided for @perfCombinedSpeed.
  ///
  /// In en, this message translates to:
  /// **'Combined eligible distance and time speed'**
  String get perfCombinedSpeed;

  /// No description provided for @perfLowSpeed.
  ///
  /// In en, this message translates to:
  /// **'Lowest session average speed'**
  String get perfLowSpeed;

  /// No description provided for @perfHighSpeed.
  ///
  /// In en, this message translates to:
  /// **'Highest session average speed'**
  String get perfHighSpeed;

  /// No description provided for @perfFirstSpeed.
  ///
  /// In en, this message translates to:
  /// **'First eligible session speed'**
  String get perfFirstSpeed;

  /// No description provided for @perfLastSpeed.
  ///
  /// In en, this message translates to:
  /// **'Latest eligible session speed'**
  String get perfLastSpeed;

  /// No description provided for @perfDelta.
  ///
  /// In en, this message translates to:
  /// **'Change from first to latest'**
  String get perfDelta;

  /// No description provided for @perfPercentDelta.
  ///
  /// In en, this message translates to:
  /// **'Percentage change from first to latest'**
  String get perfPercentDelta;

  /// No description provided for @perfMeanHeart.
  ///
  /// In en, this message translates to:
  /// **'Mean session average heart rate'**
  String get perfMeanHeart;

  /// No description provided for @perfLowHeart.
  ///
  /// In en, this message translates to:
  /// **'Lowest session average heart rate'**
  String get perfLowHeart;

  /// No description provided for @perfHighHeart.
  ///
  /// In en, this message translates to:
  /// **'Highest session average heart rate'**
  String get perfHighHeart;

  /// No description provided for @perfMaxHeart.
  ///
  /// In en, this message translates to:
  /// **'Maximum recorded heart rate'**
  String get perfMaxHeart;

  /// No description provided for @perfHeartTrend.
  ///
  /// In en, this message translates to:
  /// **'Session heart rate over time'**
  String get perfHeartTrend;

  /// No description provided for @perfSpeedTrend.
  ///
  /// In en, this message translates to:
  /// **'Session average speed over time'**
  String get perfSpeedTrend;

  /// No description provided for @perfPaired.
  ///
  /// In en, this message translates to:
  /// **'Speed and heart rate for the same sessions'**
  String get perfPaired;

  /// No description provided for @perfAllRoles.
  ///
  /// In en, this message translates to:
  /// **'All roles'**
  String get perfAllRoles;

  /// No description provided for @perfMainRole.
  ///
  /// In en, this message translates to:
  /// **'Main referee'**
  String get perfMainRole;

  /// No description provided for @perfAssistantRole.
  ///
  /// In en, this message translates to:
  /// **'Assistant referee'**
  String get perfAssistantRole;

  /// No description provided for @perfOtherRole.
  ///
  /// In en, this message translates to:
  /// **'Other recorded role'**
  String get perfOtherRole;

  /// No description provided for @perfUnknownRole.
  ///
  /// In en, this message translates to:
  /// **'Unknown role'**
  String get perfUnknownRole;

  /// No description provided for @perfAllCompetitions.
  ///
  /// In en, this message translates to:
  /// **'All competitions'**
  String get perfAllCompetitions;

  /// No description provided for @perfUnknownCompetition.
  ///
  /// In en, this message translates to:
  /// **'Unknown competition'**
  String get perfUnknownCompetition;

  /// No description provided for @perfCompetitionCount.
  ///
  /// In en, this message translates to:
  /// **'Distinct recorded competitions'**
  String get perfCompetitionCount;

  /// No description provided for @perfRoleSplit.
  ///
  /// In en, this message translates to:
  /// **'Matches by role'**
  String get perfRoleSplit;

  /// No description provided for @perfCompetitionSplit.
  ///
  /// In en, this message translates to:
  /// **'Matches by competition'**
  String get perfCompetitionSplit;

  /// No description provided for @perfPlaying.
  ///
  /// In en, this message translates to:
  /// **'Eligible recorded playing time'**
  String get perfPlaying;

  /// No description provided for @perfMonthly.
  ///
  /// In en, this message translates to:
  /// **'Recorded matches by month'**
  String get perfMonthly;

  /// No description provided for @perfOtherEvents.
  ///
  /// In en, this message translates to:
  /// **'Other events'**
  String get perfOtherEvents;

  /// No description provided for @perfKnownEvents.
  ///
  /// In en, this message translates to:
  /// **'Known accepted events'**
  String get perfKnownEvents;

  /// No description provided for @perfVerifiedEvents.
  ///
  /// In en, this message translates to:
  /// **'Verified event total'**
  String get perfVerifiedEvents;

  /// No description provided for @perfMeanEvents.
  ///
  /// In en, this message translates to:
  /// **'Average events per eligible match'**
  String get perfMeanEvents;

  /// No description provided for @perfEventCoverage.
  ///
  /// In en, this message translates to:
  /// **'Verified matches for this event category'**
  String get perfEventCoverage;

  /// No description provided for @perfMeanMatchDistance.
  ///
  /// In en, this message translates to:
  /// **'Mean distance per eligible match'**
  String get perfMeanMatchDistance;

  /// No description provided for @perfMatchSpeed.
  ///
  /// In en, this message translates to:
  /// **'Match average speed'**
  String get perfMatchSpeed;

  /// No description provided for @perfMatchTopSpeed.
  ///
  /// In en, this message translates to:
  /// **'Match maximum speed'**
  String get perfMatchTopSpeed;

  /// No description provided for @perfMatchHeart.
  ///
  /// In en, this message translates to:
  /// **'Mean recorded match heart rate'**
  String get perfMatchHeart;

  /// No description provided for @perfMatchPeak.
  ///
  /// In en, this message translates to:
  /// **'Maximum recorded match heart rate'**
  String get perfMatchPeak;

  /// No description provided for @perfWarmDuration.
  ///
  /// In en, this message translates to:
  /// **'Recorded warm-up duration'**
  String get perfWarmDuration;

  /// No description provided for @perfWarmCount.
  ///
  /// In en, this message translates to:
  /// **'Recorded warm-up executions'**
  String get perfWarmCount;

  /// No description provided for @perfWarmAverage.
  ///
  /// In en, this message translates to:
  /// **'Average recorded warm-up duration'**
  String get perfWarmAverage;

  /// No description provided for @perfWarmRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent Preparation'**
  String get perfWarmRecent;

  /// No description provided for @perfKnownVsVerified.
  ///
  /// In en, this message translates to:
  /// **'Known and verified event totals are separate. Match coverage says how many matches contributed a verified total.'**
  String get perfKnownVsVerified;

  /// No description provided for @perfPhysicalMissing.
  ///
  /// In en, this message translates to:
  /// **'No compatible watch measurements were received for this selection.'**
  String get perfPhysicalMissing;

  /// No description provided for @perfPlayingMissing.
  ///
  /// In en, this message translates to:
  /// **'An exact, admitted playing duration is unavailable. Configured duration does not contribute.'**
  String get perfPlayingMissing;

  /// No description provided for @perfWarmMissing.
  ///
  /// In en, this message translates to:
  /// **'A missing warm-up record leaves preparation unknown.'**
  String get perfWarmMissing;

  /// No description provided for @perfWarmPolicy.
  ///
  /// In en, this message translates to:
  /// **'The denominator for average warm-up duration has not been approved.'**
  String get perfWarmPolicy;

  /// No description provided for @perfComparison.
  ///
  /// In en, this message translates to:
  /// **'Compare first and latest eligible sessions'**
  String get perfComparison;

  /// No description provided for @perfIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Interrupted or incomplete'**
  String get perfIncomplete;

  /// No description provided for @perfOfficial.
  ///
  /// In en, this message translates to:
  /// **'Committed Match Memory'**
  String get perfOfficial;

  /// No description provided for @perfArchiveSource.
  ///
  /// In en, this message translates to:
  /// **'Local match archive'**
  String get perfArchiveSource;

  /// No description provided for @perfUnknownDate.
  ///
  /// In en, this message translates to:
  /// **'Date unavailable'**
  String get perfUnknownDate;

  /// No description provided for @perfMatchScope.
  ///
  /// In en, this message translates to:
  /// **'Counts each recorded match once by its scheduled date. Official records take precedence over the watch journal. Unplayed fixtures are excluded.'**
  String get perfMatchScope;

  /// No description provided for @perfTrainingScope.
  ///
  /// In en, this message translates to:
  /// **'Counts each independent recorded execution once, using its local start date. Explicitly linked warm-ups are excluded.'**
  String get perfTrainingScope;

  /// No description provided for @perfDurationMethod.
  ///
  /// In en, this message translates to:
  /// **'Adds recorded active duration, excluding training pauses. Planned duration does not contribute.'**
  String get perfDurationMethod;

  /// No description provided for @perfWeekMethod.
  ///
  /// In en, this message translates to:
  /// **'Adds recorded active duration. The weekly average divides by the full date range in days divided by seven. The chart starts at the selected range start.'**
  String get perfWeekMethod;

  /// No description provided for @perfDistanceMethod.
  ///
  /// In en, this message translates to:
  /// **'Overview adds the distances measured for the selected sources, including partial recordings. Training analysis totals include only sessions in which accepted GPS segments cover active time.'**
  String get perfDistanceMethod;

  /// No description provided for @perfSpeedMethod.
  ///
  /// In en, this message translates to:
  /// **'Uses average GPS speed over eligible recorded active time for sessions with the same plan and training structure. A mean gives each session equal weight.'**
  String get perfSpeedMethod;

  /// No description provided for @perfCombinedMethod.
  ///
  /// In en, this message translates to:
  /// **'Divides the eligible GPS distance by the corresponding observed active time across contributing sessions. Longer sessions have greater weight.'**
  String get perfCombinedMethod;

  /// No description provided for @perfHeartMethod.
  ///
  /// In en, this message translates to:
  /// **'Each eligible session contributes its watch-recorded mean with equal weight. The session graph shows timestamped changes when available. Identical plans do not guarantee identical coverage.'**
  String get perfHeartMethod;

  /// No description provided for @perfEventsMethod.
  ///
  /// In en, this message translates to:
  /// **'Uses official records when available. Watch events contribute to recorded counts only. Verified averages require official evidence for that event type.'**
  String get perfEventsMethod;

  /// No description provided for @perfWarmMethod.
  ///
  /// In en, this message translates to:
  /// **'Counts distinct recorded matches with a readable execution linked to the match. Duration sums the recorded active time of contributing warm-ups and remains separate from playing time.'**
  String get perfWarmMethod;

  /// No description provided for @perfCoveredMeaning.
  ///
  /// In en, this message translates to:
  /// **'Coverage describes the known records in this selection. It does not measure activity outside the available records or sensor accuracy.'**
  String get perfCoveredMeaning;

  /// No description provided for @perfMethodology.
  ///
  /// In en, this message translates to:
  /// **'Methodology'**
  String get perfMethodology;

  /// No description provided for @perfMethodVersion.
  ///
  /// In en, this message translates to:
  /// **'Performance methodology v1'**
  String get perfMethodVersion;

  /// No description provided for @perfRecords.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get perfRecords;

  /// No description provided for @perfCoverage.
  ///
  /// In en, this message translates to:
  /// **'Coverage'**
  String get perfCoverage;

  /// No description provided for @perfIncluded.
  ///
  /// In en, this message translates to:
  /// **'Included'**
  String get perfIncluded;

  /// No description provided for @perfPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get perfPartial;

  /// No description provided for @perfUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get perfUnavailable;

  /// No description provided for @perfPending.
  ///
  /// In en, this message translates to:
  /// **'Verification pending'**
  String get perfPending;

  /// No description provided for @perfConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflicting information'**
  String get perfConflict;

  /// No description provided for @perfVerifiedZero.
  ///
  /// In en, this message translates to:
  /// **'Verified zero'**
  String get perfVerifiedZero;

  /// No description provided for @perfIncludedOnly.
  ///
  /// In en, this message translates to:
  /// **'Included records only'**
  String get perfIncludedOnly;

  /// No description provided for @perfFilterContext.
  ///
  /// In en, this message translates to:
  /// **'Applied filters'**
  String get perfFilterContext;

  /// No description provided for @perfUnits.
  ///
  /// In en, this message translates to:
  /// **'Distance and speed units'**
  String get perfUnits;

  /// No description provided for @perfMetricUnits.
  ///
  /// In en, this message translates to:
  /// **'Kilometers and km/h'**
  String get perfMetricUnits;

  /// No description provided for @perfImperialUnits.
  ///
  /// In en, this message translates to:
  /// **'Miles and mph'**
  String get perfImperialUnits;

  /// No description provided for @perfScope.
  ///
  /// In en, this message translates to:
  /// **'Selected date range'**
  String get perfScope;

  /// No description provided for @perfNoVerification.
  ///
  /// In en, this message translates to:
  /// **'Category-specific completeness evidence is unavailable for this source.'**
  String get perfNoVerification;

  /// No description provided for @perfTrendContext.
  ///
  /// In en, this message translates to:
  /// **'Each observation is tied to a recorded session. Gaps remain unmeasured.'**
  String get perfTrendContext;

  /// No description provided for @perfNoWarmupLink.
  ///
  /// In en, this message translates to:
  /// **'No readable linked warm-up in this match.'**
  String get perfNoWarmupLink;

  /// No description provided for @perfMatchDurationContext.
  ///
  /// In en, this message translates to:
  /// **'Role is shown alongside the result. Comparisons requiring recorded playing time need eligible temporal evidence.'**
  String get perfMatchDurationContext;

  /// No description provided for @perfHeartVariation.
  ///
  /// In en, this message translates to:
  /// **'Variation in session average heart rate'**
  String get perfHeartVariation;

  /// No description provided for @perfRequiresPair.
  ///
  /// In en, this message translates to:
  /// **'At least two eligible sessions are required.'**
  String get perfRequiresPair;

  /// No description provided for @perfSelection.
  ///
  /// In en, this message translates to:
  /// **'Select a comparable set of executions.'**
  String get perfSelection;

  /// No description provided for @perfRole.
  ///
  /// In en, this message translates to:
  /// **'Referee role'**
  String get perfRole;

  /// No description provided for @perfGoals.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get perfGoals;

  /// No description provided for @perfYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow cards'**
  String get perfYellow;

  /// No description provided for @perfRed.
  ///
  /// In en, this message translates to:
  /// **'Red cards'**
  String get perfRed;

  /// No description provided for @perfSubstitutions.
  ///
  /// In en, this message translates to:
  /// **'Substitutions'**
  String get perfSubstitutions;

  /// No description provided for @perfActiveWeekMethod.
  ///
  /// In en, this message translates to:
  /// **'Counts seven-day buckets containing at least one recorded independent session. The last bucket may contain fewer days.'**
  String get perfActiveWeekMethod;

  /// No description provided for @perfChangeMethod.
  ///
  /// In en, this message translates to:
  /// **'Subtracts the first eligible value from the latest. Percentage divides the difference by the first value. Two eligible measurements and a nonzero reference are required for percentage change.'**
  String get perfChangeMethod;

  /// No description provided for @perfCompetitionMethod.
  ///
  /// In en, this message translates to:
  /// **'Counts distinct available competition labels stored with the selected matches. Unknown competitions remain visible in the distribution.'**
  String get perfCompetitionMethod;

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'My Account'**
  String get accountTitle;

  /// No description provided for @accountProfile.
  ///
  /// In en, this message translates to:
  /// **'Referee Profile'**
  String get accountProfile;

  /// No description provided for @accountSetUp.
  ///
  /// In en, this message translates to:
  /// **'Set Up Profile'**
  String get accountSetUp;

  /// No description provided for @accountEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get accountEdit;

  /// No description provided for @accountLocal.
  ///
  /// In en, this message translates to:
  /// **'Local profile'**
  String get accountLocal;

  /// No description provided for @accountLegacy.
  ///
  /// In en, this message translates to:
  /// **'Saved name · profile setup available'**
  String get accountLegacy;

  /// No description provided for @accountNoProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile not set up'**
  String get accountNoProfile;

  /// No description provided for @accountPersonal.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get accountPersonal;

  /// No description provided for @accountDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get accountDevices;

  /// No description provided for @accountSync.
  ///
  /// In en, this message translates to:
  /// **'Devices & Sync'**
  String get accountSync;

  /// No description provided for @accountWatchPrefs.
  ///
  /// In en, this message translates to:
  /// **'Watch Preferences'**
  String get accountWatchPrefs;

  /// No description provided for @accountDataSecurity.
  ///
  /// In en, this message translates to:
  /// **'Data & Security'**
  String get accountDataSecurity;

  /// No description provided for @accountPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Data & Privacy'**
  String get accountPrivacy;

  /// No description provided for @accountBackup.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get accountBackup;

  /// No description provided for @accountDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics & Recovery'**
  String get accountDiagnostics;

  /// No description provided for @accountSupport.
  ///
  /// In en, this message translates to:
  /// **'Help & Support'**
  String get accountSupport;

  /// No description provided for @accountGuide.
  ///
  /// In en, this message translates to:
  /// **'Field Guide'**
  String get accountGuide;

  /// No description provided for @accountAbout.
  ///
  /// In en, this message translates to:
  /// **'About FORREF'**
  String get accountAbout;

  /// No description provided for @accountAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs Attention'**
  String get accountAttention;

  /// No description provided for @accountLimited.
  ///
  /// In en, this message translates to:
  /// **'Limited Visibility'**
  String get accountLimited;

  /// No description provided for @accountRecoveryRequired.
  ///
  /// In en, this message translates to:
  /// **'Recovery Required'**
  String get accountRecoveryRequired;

  /// No description provided for @accountUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Not available in this build'**
  String get accountUnavailable;

  /// No description provided for @accountReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Local information could not be read.'**
  String get accountReadFailed;

  /// No description provided for @accountSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Changes could not be saved.'**
  String get accountSaveFailed;

  /// No description provided for @accountSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone'**
  String get accountSaved;

  /// No description provided for @accountFirst.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get accountFirst;

  /// No description provided for @accountLast.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get accountLast;

  /// No description provided for @accountCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get accountCountry;

  /// No description provided for @accountAssociation.
  ///
  /// In en, this message translates to:
  /// **'Referee association'**
  String get accountAssociation;

  /// No description provided for @accountRole.
  ///
  /// In en, this message translates to:
  /// **'Primary referee role'**
  String get accountRole;

  /// No description provided for @accountLevel.
  ///
  /// In en, this message translates to:
  /// **'Competition level'**
  String get accountLevel;

  /// No description provided for @accountGrassroots.
  ///
  /// In en, this message translates to:
  /// **'Grassroots'**
  String get accountGrassroots;

  /// No description provided for @accountRegional.
  ///
  /// In en, this message translates to:
  /// **'Regional'**
  String get accountRegional;

  /// No description provided for @accountNational.
  ///
  /// In en, this message translates to:
  /// **'National'**
  String get accountNational;

  /// No description provided for @accountInternational.
  ///
  /// In en, this message translates to:
  /// **'International'**
  String get accountInternational;

  /// No description provided for @accountOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get accountOther;

  /// No description provided for @accountFourth.
  ///
  /// In en, this message translates to:
  /// **'Fourth official'**
  String get accountFourth;

  /// No description provided for @accountSince.
  ///
  /// In en, this message translates to:
  /// **'Refereeing since'**
  String get accountSince;

  /// No description provided for @accountInvalidYear.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid year up to this year.'**
  String get accountInvalidYear;

  /// No description provided for @accountRequiredName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get accountRequiredName;

  /// No description provided for @accountNameLength.
  ///
  /// In en, this message translates to:
  /// **'First and last names together may contain up to 80 characters.'**
  String get accountNameLength;

  /// No description provided for @accountLicence.
  ///
  /// In en, this message translates to:
  /// **'Referee licence number'**
  String get accountLicence;

  /// No description provided for @accountLicenceGate.
  ///
  /// In en, this message translates to:
  /// **'Licence numbers require an approved data protection policy.'**
  String get accountLicenceGate;

  /// No description provided for @accountSelfDeclared.
  ///
  /// In en, this message translates to:
  /// **'Your profile is self-declared and stored on this phone.'**
  String get accountSelfDeclared;

  /// No description provided for @accountUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Discard your unsaved changes?'**
  String get accountUnsaved;

  /// No description provided for @accountSaveProfile.
  ///
  /// In en, this message translates to:
  /// **'Save Profile'**
  String get accountSaveProfile;

  /// No description provided for @accountAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance & Localization'**
  String get accountAppearance;

  /// No description provided for @accountTheme.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get accountTheme;

  /// No description provided for @accountLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get accountLight;

  /// No description provided for @accountDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get accountDark;

  /// No description provided for @accountSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get accountSystem;

  /// No description provided for @accountTimeFormat.
  ///
  /// In en, this message translates to:
  /// **'Time format'**
  String get accountTimeFormat;

  /// No description provided for @account24.
  ///
  /// In en, this message translates to:
  /// **'24-hour'**
  String get account24;

  /// No description provided for @account12.
  ///
  /// In en, this message translates to:
  /// **'12-hour'**
  String get account12;

  /// No description provided for @accountUnits.
  ///
  /// In en, this message translates to:
  /// **'Measurement units'**
  String get accountUnits;

  /// No description provided for @accountMetric.
  ///
  /// In en, this message translates to:
  /// **'Metric'**
  String get accountMetric;

  /// No description provided for @accountImperial.
  ///
  /// In en, this message translates to:
  /// **'Imperial'**
  String get accountImperial;

  /// No description provided for @accountPace.
  ///
  /// In en, this message translates to:
  /// **'Pace'**
  String get accountPace;

  /// No description provided for @accountDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get accountDuration;

  /// No description provided for @accountSpeed.
  ///
  /// In en, this message translates to:
  /// **'Average speed'**
  String get accountSpeed;

  /// No description provided for @accountPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get accountPreview;

  /// No description provided for @accountEmptyOption.
  ///
  /// In en, this message translates to:
  /// **'Unspecified'**
  String get accountEmptyOption;

  /// No description provided for @accountYourWatch.
  ///
  /// In en, this message translates to:
  /// **'Your Watch'**
  String get accountYourWatch;

  /// No description provided for @accountAddDevice.
  ///
  /// In en, this message translates to:
  /// **'Add a Device'**
  String get accountAddDevice;

  /// No description provided for @accountManageDevice.
  ///
  /// In en, this message translates to:
  /// **'Manage Device'**
  String get accountManageDevice;

  /// No description provided for @accountCapabilities.
  ///
  /// In en, this message translates to:
  /// **'Device Capabilities'**
  String get accountCapabilities;

  /// No description provided for @accountDeviceInfo.
  ///
  /// In en, this message translates to:
  /// **'Device Information'**
  String get accountDeviceInfo;

  /// No description provided for @accountRename.
  ///
  /// In en, this message translates to:
  /// **'Rename Device'**
  String get accountRename;

  /// No description provided for @accountNickname.
  ///
  /// In en, this message translates to:
  /// **'Device nickname'**
  String get accountNickname;

  /// No description provided for @accountRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove Device'**
  String get accountRemove;

  /// No description provided for @accountRemoveGate.
  ///
  /// In en, this message translates to:
  /// **'Removal requires proof that the watch is idle and that no records are unresolved. Mobile cannot verify both states.'**
  String get accountRemoveGate;

  /// No description provided for @accountTarget.
  ///
  /// In en, this message translates to:
  /// **'Associated installation'**
  String get accountTarget;

  /// No description provided for @accountModel.
  ///
  /// In en, this message translates to:
  /// **'Watch model'**
  String get accountModel;

  /// No description provided for @accountWatchVersion.
  ///
  /// In en, this message translates to:
  /// **'Watch app version'**
  String get accountWatchVersion;

  /// No description provided for @accountWatchStorage.
  ///
  /// In en, this message translates to:
  /// **'Available Watch storage'**
  String get accountWatchStorage;

  /// No description provided for @accountAssociationState.
  ///
  /// In en, this message translates to:
  /// **'Association'**
  String get accountAssociationState;

  /// No description provided for @accountConnectionState.
  ///
  /// In en, this message translates to:
  /// **'Current connection'**
  String get accountConnectionState;

  /// No description provided for @accountConnectionUnknown.
  ///
  /// In en, this message translates to:
  /// **'Current Watch reachability is unverified.'**
  String get accountConnectionUnknown;

  /// No description provided for @accountLastContact.
  ///
  /// In en, this message translates to:
  /// **'Last confirmed communication'**
  String get accountLastContact;

  /// No description provided for @accountLastTransfer.
  ///
  /// In en, this message translates to:
  /// **'Last observed transfer'**
  String get accountLastTransfer;

  /// No description provided for @accountSend.
  ///
  /// In en, this message translates to:
  /// **'Prepare for Watch'**
  String get accountSend;

  /// No description provided for @accountReceive.
  ///
  /// In en, this message translates to:
  /// **'Watch Results'**
  String get accountReceive;

  /// No description provided for @accountTransferHistory.
  ///
  /// In en, this message translates to:
  /// **'Transfer History'**
  String get accountTransferHistory;

  /// No description provided for @accountOfferPending.
  ///
  /// In en, this message translates to:
  /// **'Offered · storage unconfirmed'**
  String get accountOfferPending;

  /// No description provided for @accountPreparedReply.
  ///
  /// In en, this message translates to:
  /// **'Document prepared for the Watch · Watch storage unconfirmed'**
  String get accountPreparedReply;

  /// No description provided for @accountSyncGate.
  ///
  /// In en, this message translates to:
  /// **'The existing Watch exchange is available in supported debug builds.'**
  String get accountSyncGate;

  /// No description provided for @accountRecordSource.
  ///
  /// In en, this message translates to:
  /// **'Keep this app and Zepp open. Start Sync from the watch home screen to transfer match details, events, activity, training plans and results.'**
  String get accountRecordSource;

  /// No description provided for @accountTrainingRetention.
  ///
  /// In en, this message translates to:
  /// **'Sync from the training result screen to keep a copy on the watch until you choose Delete. Home Sync removes results it sends after the phone confirms receipt.'**
  String get accountTrainingRetention;

  /// No description provided for @accountNoTransfers.
  ///
  /// In en, this message translates to:
  /// **'No transfer evidence is available on this phone.'**
  String get accountNoTransfers;

  /// No description provided for @accountFreshSetup.
  ///
  /// In en, this message translates to:
  /// **'Review the five characters on the Watch and confirm only if they match this phone.'**
  String get accountFreshSetup;

  /// No description provided for @accountDeviceWarning.
  ///
  /// In en, this message translates to:
  /// **'Association establishes the device identity. Official execution and physical capabilities require separate evidence.'**
  String get accountDeviceWarning;

  /// No description provided for @accountNotEstablished.
  ///
  /// In en, this message translates to:
  /// **'Not Established'**
  String get accountNotEstablished;

  /// No description provided for @accountSupported.
  ///
  /// In en, this message translates to:
  /// **'Supported'**
  String get accountSupported;

  /// No description provided for @accountIndependentTime.
  ///
  /// In en, this message translates to:
  /// **'Independent match timing'**
  String get accountIndependentTime;

  /// No description provided for @accountSportingCapture.
  ///
  /// In en, this message translates to:
  /// **'Match event recording'**
  String get accountSportingCapture;

  /// No description provided for @accountDurability.
  ///
  /// In en, this message translates to:
  /// **'Durable local storage'**
  String get accountDurability;

  /// No description provided for @accountTrainExecution.
  ///
  /// In en, this message translates to:
  /// **'Training execution'**
  String get accountTrainExecution;

  /// No description provided for @accountConfigTransfer.
  ///
  /// In en, this message translates to:
  /// **'Configuration transfer'**
  String get accountConfigTransfer;

  /// No description provided for @accountResultTransfer.
  ///
  /// In en, this message translates to:
  /// **'Recorded result transfer'**
  String get accountResultTransfer;

  /// No description provided for @accountHaptics.
  ///
  /// In en, this message translates to:
  /// **'Haptics'**
  String get accountHaptics;

  /// No description provided for @accountGesture.
  ///
  /// In en, this message translates to:
  /// **'Gesture Capture'**
  String get accountGesture;

  /// No description provided for @accountVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice Record'**
  String get accountVoice;

  /// No description provided for @accountWatchDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get accountWatchDisplay;

  /// No description provided for @accountWatchElapsed.
  ///
  /// In en, this message translates to:
  /// **'Elapsed'**
  String get accountWatchElapsed;

  /// No description provided for @accountWatchRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get accountWatchRemaining;

  /// No description provided for @accountWatchSecond.
  ///
  /// In en, this message translates to:
  /// **'Second Half Display'**
  String get accountWatchSecond;

  /// No description provided for @accountWatchContinuous.
  ///
  /// In en, this message translates to:
  /// **'Continuous'**
  String get accountWatchContinuous;

  /// No description provided for @accountWatchRelative.
  ///
  /// In en, this message translates to:
  /// **'Period-relative'**
  String get accountWatchRelative;

  /// No description provided for @accountWatchTimeout.
  ///
  /// In en, this message translates to:
  /// **'Screen timeout'**
  String get accountWatchTimeout;

  /// No description provided for @accountWatchWrist.
  ///
  /// In en, this message translates to:
  /// **'Wake on wrist'**
  String get accountWatchWrist;

  /// No description provided for @accountWatchOrientation.
  ///
  /// In en, this message translates to:
  /// **'Screen orientation'**
  String get accountWatchOrientation;

  /// No description provided for @accountWatchVibration.
  ///
  /// In en, this message translates to:
  /// **'Vibration intensity'**
  String get accountWatchVibration;

  /// No description provided for @accountWatchTouch.
  ///
  /// In en, this message translates to:
  /// **'Touch feedback'**
  String get accountWatchTouch;

  /// No description provided for @accountWatchEvent.
  ///
  /// In en, this message translates to:
  /// **'Event confirmation'**
  String get accountWatchEvent;

  /// No description provided for @accountWatchAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get accountWatchAlerts;

  /// No description provided for @accountWatchCritical.
  ///
  /// In en, this message translates to:
  /// **'Critical warnings remain mandatory.'**
  String get accountWatchCritical;

  /// No description provided for @accountWatchHapticGuide.
  ///
  /// In en, this message translates to:
  /// **'Interaction, saved event, reminder, critical warning and failed action are separate feedback categories.'**
  String get accountWatchHapticGuide;

  /// No description provided for @accountWatchDraft.
  ///
  /// In en, this message translates to:
  /// **'Save local draft'**
  String get accountWatchDraft;

  /// No description provided for @accountWatchDraftOnly.
  ///
  /// In en, this message translates to:
  /// **'Save a draft on this phone, then apply it and start Sync on the watch for confirmation.'**
  String get accountWatchDraftOnly;

  /// No description provided for @accountWatchApply.
  ///
  /// In en, this message translates to:
  /// **'Apply to Watch'**
  String get accountWatchApply;

  /// No description provided for @accountWatchRead.
  ///
  /// In en, this message translates to:
  /// **'Read Current Watch Preferences'**
  String get accountWatchRead;

  /// No description provided for @accountWatchBeyond.
  ///
  /// In en, this message translates to:
  /// **'After the configured regulation boundary'**
  String get accountWatchBeyond;

  /// No description provided for @accountWatchUncertain.
  ///
  /// In en, this message translates to:
  /// **'Temporal evidence uncertain'**
  String get accountWatchUncertain;

  /// No description provided for @accountWatchExample.
  ///
  /// In en, this message translates to:
  /// **'Illustration: 45-minute halves · second half'**
  String get accountWatchExample;

  /// No description provided for @accountWatchSecondary.
  ///
  /// In en, this message translates to:
  /// **'Visible for elapsed time. The saved half preference is retained.'**
  String get accountWatchSecondary;

  /// No description provided for @accountLocalData.
  ///
  /// In en, this message translates to:
  /// **'Local Data'**
  String get accountLocalData;

  /// No description provided for @accountStorageMetrics.
  ///
  /// In en, this message translates to:
  /// **'Physical measurements'**
  String get accountStorageMetrics;

  /// No description provided for @accountStorageProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile and settings'**
  String get accountStorageProfile;

  /// No description provided for @accountStorageTemporary.
  ///
  /// In en, this message translates to:
  /// **'Temporary data'**
  String get accountStorageTemporary;

  /// No description provided for @accountEmbedded.
  ///
  /// In en, this message translates to:
  /// **'Stored inside training executions and counted under Training.'**
  String get accountEmbedded;

  /// No description provided for @accountStorageScope.
  ///
  /// In en, this message translates to:
  /// **'Measured sizes cover recognized files in app storage.'**
  String get accountStorageScope;

  /// No description provided for @accountPermissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get accountPermissions;

  /// No description provided for @accountNearby.
  ///
  /// In en, this message translates to:
  /// **'Bluetooth / Nearby Devices'**
  String get accountNearby;

  /// No description provided for @accountLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get accountLocation;

  /// No description provided for @accountFileAccess.
  ///
  /// In en, this message translates to:
  /// **'File access'**
  String get accountFileAccess;

  /// No description provided for @accountPermissionGranted.
  ///
  /// In en, this message translates to:
  /// **'Granted'**
  String get accountPermissionGranted;

  /// No description provided for @accountPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Denied'**
  String get accountPermissionDenied;

  /// No description provided for @accountPermissionUnused.
  ///
  /// In en, this message translates to:
  /// **'This build does not request this permission.'**
  String get accountPermissionUnused;

  /// No description provided for @accountSystemSettings.
  ///
  /// In en, this message translates to:
  /// **'Open System Settings'**
  String get accountSystemSettings;

  /// No description provided for @accountExport.
  ///
  /// In en, this message translates to:
  /// **'Export Available Data'**
  String get accountExport;

  /// No description provided for @accountExportGate.
  ///
  /// In en, this message translates to:
  /// **'No approved file export is available for this source. You can consult your records in Matches and Train.'**
  String get accountExportGate;

  /// No description provided for @accountClearTemp.
  ///
  /// In en, this message translates to:
  /// **'Clear Temporary Data'**
  String get accountClearTemp;

  /// No description provided for @accountClearGate.
  ///
  /// In en, this message translates to:
  /// **'No eligible regenerable files have been identified.'**
  String get accountClearGate;

  /// No description provided for @accountLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave FORREF'**
  String get accountLeave;

  /// No description provided for @accountRemovalPolicy.
  ///
  /// In en, this message translates to:
  /// **'Permanent removal requires an approved privacy and retention policy.'**
  String get accountRemovalPolicy;

  /// No description provided for @accountOfflinePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Matches, training, profiles and settings use local application storage. Intentional Watch exchange and sharing are separate actions.'**
  String get accountOfflinePrivacy;

  /// No description provided for @accountProtection.
  ///
  /// In en, this message translates to:
  /// **'Local storage does not establish archive encryption. Review what you choose to share.'**
  String get accountProtection;

  /// No description provided for @accountCreateBackup.
  ///
  /// In en, this message translates to:
  /// **'Create Backup'**
  String get accountCreateBackup;

  /// No description provided for @accountRestoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore Backup'**
  String get accountRestoreBackup;

  /// No description provided for @accountLastBackup.
  ///
  /// In en, this message translates to:
  /// **'Last verified backup'**
  String get accountLastBackup;

  /// No description provided for @accountFullBackup.
  ///
  /// In en, this message translates to:
  /// **'Proposed full backup'**
  String get accountFullBackup;

  /// No description provided for @accountEssentialBackup.
  ///
  /// In en, this message translates to:
  /// **'Proposed essential backup'**
  String get accountEssentialBackup;

  /// No description provided for @accountFullScope.
  ///
  /// In en, this message translates to:
  /// **'Profile, preferences, team library, match history, training plans, results and available measurements.'**
  String get accountFullScope;

  /// No description provided for @accountEssentialScope.
  ///
  /// In en, this message translates to:
  /// **'Profile, preferences and records needed to preserve historical integrity.'**
  String get accountEssentialScope;

  /// No description provided for @accountBackupGate.
  ///
  /// In en, this message translates to:
  /// **'Archive protection, recovery password handling and verified restoration are awaiting approval. Records held only on Watch are outside a Mobile backup.'**
  String get accountBackupGate;

  /// No description provided for @accountRestoreGate.
  ///
  /// In en, this message translates to:
  /// **'Restore requires a verified empty destination and a compatible protected archive. Device credentials and current authority require separate reconciliation.'**
  String get accountRestoreGate;

  /// No description provided for @accountRunChecks.
  ///
  /// In en, this message translates to:
  /// **'Run Available Checks'**
  String get accountRunChecks;

  /// No description provided for @accountLastCheck.
  ///
  /// In en, this message translates to:
  /// **'Last completed check'**
  String get accountLastCheck;

  /// No description provided for @accountCheckRecords.
  ///
  /// In en, this message translates to:
  /// **'Readable local records'**
  String get accountCheckRecords;

  /// No description provided for @accountPending.
  ///
  /// In en, this message translates to:
  /// **'Pending transfer'**
  String get accountPending;

  /// No description provided for @accountWatchPending.
  ///
  /// In en, this message translates to:
  /// **'Watch-only records and executions'**
  String get accountWatchPending;

  /// No description provided for @accountReconciliation.
  ///
  /// In en, this message translates to:
  /// **'Record reconciliation'**
  String get accountReconciliation;

  /// No description provided for @accountRecoveryHistory.
  ///
  /// In en, this message translates to:
  /// **'Recovery History'**
  String get accountRecoveryHistory;

  /// No description provided for @accountNoRecovery.
  ///
  /// In en, this message translates to:
  /// **'No recoveries are recorded by this build.'**
  String get accountNoRecovery;

  /// No description provided for @accountLost.
  ///
  /// In en, this message translates to:
  /// **'Lost or Unavailable Watch'**
  String get accountLost;

  /// No description provided for @accountLostHelp.
  ///
  /// In en, this message translates to:
  /// **'Unreturned records may remain on the Watch. Keep historical records and re-check the device if available. A controlled retirement process is unavailable.'**
  String get accountLostHelp;

  /// No description provided for @accountDiagnosticReport.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic Report'**
  String get accountDiagnosticReport;

  /// No description provided for @accountShare.
  ///
  /// In en, this message translates to:
  /// **'Share Diagnostic Report'**
  String get accountShare;

  /// No description provided for @accountSafeReport.
  ///
  /// In en, this message translates to:
  /// **'This report contains technical status and issue categories only.'**
  String get accountSafeReport;

  /// No description provided for @accountNoIssues.
  ///
  /// In en, this message translates to:
  /// **'No Known Issues'**
  String get accountNoIssues;

  /// No description provided for @accountCheckLimit.
  ///
  /// In en, this message translates to:
  /// **'Local files and existing receipt evidence were inspected. Live reachability, free storage and record completeness remain separate checks.'**
  String get accountCheckLimit;

  /// No description provided for @accountTroubleshoot.
  ///
  /// In en, this message translates to:
  /// **'Troubleshooting'**
  String get accountTroubleshoot;

  /// No description provided for @accountContact.
  ///
  /// In en, this message translates to:
  /// **'Contact Support'**
  String get accountContact;

  /// No description provided for @accountVersion.
  ///
  /// In en, this message translates to:
  /// **'Mobile app version'**
  String get accountVersion;

  /// No description provided for @accountLegal.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get accountLegal;

  /// No description provided for @accountLicences.
  ///
  /// In en, this message translates to:
  /// **'Third-party licences'**
  String get accountLicences;

  /// No description provided for @accountMotto.
  ///
  /// In en, this message translates to:
  /// **'Precision. Authority. Calm.'**
  String get accountMotto;

  /// No description provided for @accountBuilt.
  ///
  /// In en, this message translates to:
  /// **'Built for referees.'**
  String get accountBuilt;

  /// No description provided for @accountMission.
  ///
  /// In en, this message translates to:
  /// **'To equip referees with reliable tools that strengthen their preparation, support their authority on the field and empower their professional development.'**
  String get accountMission;

  /// No description provided for @accountGuideStart.
  ///
  /// In en, this message translates to:
  /// **'Getting Started'**
  String get accountGuideStart;

  /// No description provided for @accountGuideOfficiating.
  ///
  /// In en, this message translates to:
  /// **'Officiating'**
  String get accountGuideOfficiating;

  /// No description provided for @accountGuideTraining.
  ///
  /// In en, this message translates to:
  /// **'Training'**
  String get accountGuideTraining;

  /// No description provided for @accountGuidePerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get accountGuidePerformance;

  /// No description provided for @accountGuideReliability.
  ///
  /// In en, this message translates to:
  /// **'Mission Reliability'**
  String get accountGuideReliability;

  /// No description provided for @accountGuideData.
  ///
  /// In en, this message translates to:
  /// **'Protecting Your Data'**
  String get accountGuideData;

  /// No description provided for @accountGuideStartText.
  ///
  /// In en, this message translates to:
  /// **'Create a local profile in My Account. In Devices & Sync, use the visual code to associate a Watch when the existing exchange is available. Mobile prepares the match; Watch carries out the on-field workflow.'**
  String get accountGuideStartText;

  /// No description provided for @accountGuideOfficiatingText.
  ///
  /// In en, this message translates to:
  /// **'Prepare teams and squads from Matches, choose your role, and use Select Myself to copy your saved name into the fixture. Offer the prepared match from Match Details and review the evidence shown there.'**
  String get accountGuideOfficiatingText;

  /// No description provided for @accountGuideTrainingText.
  ///
  /// In en, this message translates to:
  /// **'In Train, build an ordered plan with timed, manual and repeat blocks. Save locally, then choose Prepare for Watch to review compatibility. Synchronized results open individually in Training History.'**
  String get accountGuideTrainingText;

  /// No description provided for @accountGuidePerformanceText.
  ///
  /// In en, this message translates to:
  /// **'Choose an analysis period and open Metric Details to see source records, eligibility and coverage. A measured zero, partial coverage and missing data have different meanings.'**
  String get accountGuidePerformanceText;

  /// No description provided for @accountGuideReliabilityText.
  ///
  /// In en, this message translates to:
  /// **'A verified association identifies the device. Match document preparation, Watch storage and recorded results are separate evidence. Use Diagnostics & Recovery when a confirmation is missing.'**
  String get accountGuideReliabilityText;

  /// No description provided for @accountGuideDataText.
  ///
  /// In en, this message translates to:
  /// **'Review local storage and permissions in Data & Privacy. Check backup availability before relying on it. Preview any diagnostic summary before choosing to share.'**
  String get accountGuideDataText;

  /// No description provided for @accountTopSpeed.
  ///
  /// In en, this message translates to:
  /// **'Top speed'**
  String get accountTopSpeed;

  /// No description provided for @homeTitle.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeTitle;

  /// No description provided for @homeTrain.
  ///
  /// In en, this message translates to:
  /// **'Train'**
  String get homeTrain;

  /// No description provided for @homeMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get homeMorning;

  /// No description provided for @homeAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get homeAfternoon;

  /// No description provided for @homeEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get homeEvening;

  /// No description provided for @homePrimary.
  ///
  /// In en, this message translates to:
  /// **'Next action'**
  String get homePrimary;

  /// No description provided for @homeUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming Activities'**
  String get homeUpcoming;

  /// No description provided for @homeWeek.
  ///
  /// In en, this message translates to:
  /// **'This Week'**
  String get homeWeek;

  /// No description provided for @homeRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent Activity'**
  String get homeRecent;

  /// No description provided for @homeNone.
  ///
  /// In en, this message translates to:
  /// **'No scheduled or recorded activity on this phone.'**
  String get homeNone;

  /// No description provided for @homeSourcesUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Some local information could not be verified.'**
  String get homeSourcesUnavailable;

  /// No description provided for @homeNoUpcoming.
  ///
  /// In en, this message translates to:
  /// **'No upcoming activity is scheduled.'**
  String get homeNoUpcoming;

  /// No description provided for @homeNoRecent.
  ///
  /// In en, this message translates to:
  /// **'No recorded activity is available.'**
  String get homeNoRecent;

  /// No description provided for @homeWatchStatus.
  ///
  /// In en, this message translates to:
  /// **'Watch Status'**
  String get homeWatchStatus;

  /// No description provided for @homeNoWatch.
  ///
  /// In en, this message translates to:
  /// **'No Watch Configured'**
  String get homeNoWatch;

  /// No description provided for @homeMatchStatus.
  ///
  /// In en, this message translates to:
  /// **'View Match Status'**
  String get homeMatchStatus;

  /// No description provided for @homeViewMatch.
  ///
  /// In en, this message translates to:
  /// **'View Match'**
  String get homeViewMatch;

  /// No description provided for @homeSetup.
  ///
  /// In en, this message translates to:
  /// **'Complete Match Setup'**
  String get homeSetup;

  /// No description provided for @homeViewUpcoming.
  ///
  /// In en, this message translates to:
  /// **'View Upcoming Matches'**
  String get homeViewUpcoming;

  /// No description provided for @homeReviewTransfer.
  ///
  /// In en, this message translates to:
  /// **'Review Transfer'**
  String get homeReviewTransfer;

  /// No description provided for @homeScheduleMatch.
  ///
  /// In en, this message translates to:
  /// **'Scheduled match'**
  String get homeScheduleMatch;

  /// No description provided for @homeScheduleTrain.
  ///
  /// In en, this message translates to:
  /// **'Scheduled training'**
  String get homeScheduleTrain;

  /// No description provided for @homeDayOnly.
  ///
  /// In en, this message translates to:
  /// **'Date set · time unavailable'**
  String get homeDayOnly;

  /// No description provided for @homeWatchSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Latest Watch record available on this phone. Current match state and time are unverified.'**
  String get homeWatchSnapshot;

  /// No description provided for @homeInProgress.
  ///
  /// In en, this message translates to:
  /// **'In progress at last record'**
  String get homeInProgress;

  /// No description provided for @homeUnfinished.
  ///
  /// In en, this message translates to:
  /// **'Match remains unfinished in the available records'**
  String get homeUnfinished;

  /// No description provided for @homeFullTime.
  ///
  /// In en, this message translates to:
  /// **'Playing periods ended · finish unconfirmed'**
  String get homeFullTime;

  /// No description provided for @homeLatestEvidence.
  ///
  /// In en, this message translates to:
  /// **'Latest recorded evidence'**
  String get homeLatestEvidence;

  /// No description provided for @homeResultDateUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Recorded date unavailable'**
  String get homeResultDateUnavailable;

  /// No description provided for @homeRecordedWarmup.
  ///
  /// In en, this message translates to:
  /// **'Recorded warm-ups'**
  String get homeRecordedWarmup;

  /// No description provided for @homeIndependent.
  ///
  /// In en, this message translates to:
  /// **'Independent training sessions'**
  String get homeIndependent;

  /// No description provided for @homeViewProgress.
  ///
  /// In en, this message translates to:
  /// **'View Weekly Progress'**
  String get homeViewProgress;

  /// No description provided for @homeNoDayActivity.
  ///
  /// In en, this message translates to:
  /// **'No activity recorded or scheduled for this day.'**
  String get homeNoDayActivity;

  /// No description provided for @homeScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get homeScheduled;

  /// No description provided for @homeRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get homeRecorded;

  /// No description provided for @homeReviewMatch.
  ///
  /// In en, this message translates to:
  /// **'Review Match Results'**
  String get homeReviewMatch;

  /// No description provided for @homeReviewTraining.
  ///
  /// In en, this message translates to:
  /// **'Review Training Results'**
  String get homeReviewTraining;

  /// No description provided for @homeReviewWarmup.
  ///
  /// In en, this message translates to:
  /// **'View Warm-up Results'**
  String get homeReviewWarmup;

  /// No description provided for @homeReadSetUp.
  ///
  /// In en, this message translates to:
  /// **'Open a draft to complete its schedule.'**
  String get homeReadSetUp;

  /// No description provided for @homePartialMeasurements.
  ///
  /// In en, this message translates to:
  /// **'Distance coverage'**
  String get homePartialMeasurements;

  /// No description provided for @homeTransferLimit.
  ///
  /// In en, this message translates to:
  /// **'Watch storage confirmation is not available for this match document.'**
  String get homeTransferLimit;

  /// No description provided for @integrityStaleMatch.
  ///
  /// In en, this message translates to:
  /// **'Match setup changed while this editor was open. Reopen Match Details to edit the current setup.'**
  String get integrityStaleMatch;

  /// No description provided for @integrityStaleTraining.
  ///
  /// In en, this message translates to:
  /// **'This draft no longer matches the saved plan. Open the plan to edit its current version.'**
  String get integrityStaleTraining;

  /// No description provided for @integrityMatchTotal.
  ///
  /// In en, this message translates to:
  /// **'Match totals'**
  String get integrityMatchTotal;

  /// No description provided for @integrityIndependentTraining.
  ///
  /// In en, this message translates to:
  /// **'Independent training'**
  String get integrityIndependentTraining;

  /// No description provided for @integrityEventLog.
  ///
  /// In en, this message translates to:
  /// **'This timeline shows original records. Open Statistics for totals after corrections.'**
  String get integrityEventLog;
  /// Performance Overview label.
  String get perfOverviewExplore;


  /// Performance Overview label.
  String get perfOverviewSources;


  /// Performance Overview label.
  String get perfOverviewMethod;


  /// Performance Overview label.
  String get perfOverviewNoHistory;


  /// Performance Overview label.
  String get perfOverviewNoPeriod;


  /// Performance Overview label.
  String get perfOverviewLoading;


  /// Performance Overview label.
  String get perfOverviewUnavailable;


  /// Performance Overview label.
  String get perfOverviewTrainingTopics;


  /// Performance Overview label.
  String get perfOverviewOfficiatingTopics;


  /// Performance Overview label.
  String get perfOverviewWeeks;


  /// Performance Overview label.
  String get perfOverviewSessionsShort;


  /// Performance Overview label.
  String get perfOverviewMatchesShort;

  /// No description provided for @watchSource.
  ///
  /// In en, this message translates to:
  /// **'Recorded on watch'**
  String get watchSource;

  /// No description provided for @watchInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Recording ended with uncertain time'**
  String get watchInterrupted;

  /// No description provided for @watchJournal.
  ///
  /// In en, this message translates to:
  /// **'Watch journal · separate from official records'**
  String get watchJournal;

  /// No description provided for @watchPlayingMethod.
  ///
  /// In en, this message translates to:
  /// **'Adds the running time of completed periods, including stoppage time. Pauses, suspensions, breaks and uncertain durations are excluded.'**
  String get watchPlayingMethod;

  /// No description provided for @watchMeasuresMethod.
  ///
  /// In en, this message translates to:
  /// **'Only measurements during play are included. Heart rate averages use recorded samples. Distance and speed use observed GPS movement. Gaps can reduce the recorded distance.'**
  String get watchMeasuresMethod;

  /// No description provided for @watchPeriod1.
  ///
  /// In en, this message translates to:
  /// **'First half'**
  String get watchPeriod1;

  /// No description provided for @watchPeriod2.
  ///
  /// In en, this message translates to:
  /// **'Second half'**
  String get watchPeriod2;

  /// No description provided for @watchPeriod3.
  ///
  /// In en, this message translates to:
  /// **'Extra time · first half'**
  String get watchPeriod3;

  /// No description provided for @watchPeriod4.
  ///
  /// In en, this message translates to:
  /// **'Extra time · second half'**
  String get watchPeriod4;

  /// No description provided for @watchBefore.
  ///
  /// In en, this message translates to:
  /// **'Pre-match'**
  String get watchBefore;

  /// No description provided for @watchAfter.
  ///
  /// In en, this message translates to:
  /// **'After the period'**
  String get watchAfter;

  /// No description provided for @watchInterval.
  ///
  /// In en, this message translates to:
  /// **'Break'**
  String get watchInterval;

  /// No description provided for @watchStoppage.
  ///
  /// In en, this message translates to:
  /// **'Stoppage time'**
  String get watchStoppage;

  /// No description provided for @watchSelectKick.
  ///
  /// In en, this message translates to:
  /// **'Kick-off team'**
  String get watchSelectKick;

  /// No description provided for @watchChangeKick.
  ///
  /// In en, this message translates to:
  /// **'Kick-off team changed'**
  String get watchChangeKick;

  /// No description provided for @watchPaused.
  ///
  /// In en, this message translates to:
  /// **'Play paused'**
  String get watchPaused;

  /// No description provided for @watchResumed.
  ///
  /// In en, this message translates to:
  /// **'Play resumed'**
  String get watchResumed;

  /// No description provided for @watchEndRegulation.
  ///
  /// In en, this message translates to:
  /// **'End of regulation'**
  String get watchEndRegulation;

  /// No description provided for @watchStartExtra.
  ///
  /// In en, this message translates to:
  /// **'Start of extra time'**
  String get watchStartExtra;

  /// No description provided for @watchEndExtra.
  ///
  /// In en, this message translates to:
  /// **'End of extra time'**
  String get watchEndExtra;

  /// No description provided for @watchOfficial.
  ///
  /// In en, this message translates to:
  /// **'Team official'**
  String get watchOfficial;

  /// No description provided for @watchUnlisted.
  ///
  /// In en, this message translates to:
  /// **'Player unidentified'**
  String get watchUnlisted;

  /// No description provided for @watchScoreAtStop.
  ///
  /// In en, this message translates to:
  /// **'Score when recording stopped'**
  String get watchScoreAtStop;

  /// No description provided for @watchPulse.
  ///
  /// In en, this message translates to:
  /// **'Average heart rate'**
  String get watchPulse;

  /// No description provided for @watchRange.
  ///
  /// In en, this message translates to:
  /// **'Heart rate range'**
  String get watchRange;

  /// No description provided for @watchSamples.
  ///
  /// In en, this message translates to:
  /// **'Heart rate samples'**
  String get watchSamples;

  /// No description provided for @watchDistance.
  ///
  /// In en, this message translates to:
  /// **'Recorded distance'**
  String get watchDistance;

  /// No description provided for @watchMovement.
  ///
  /// In en, this message translates to:
  /// **'GPS moving time'**
  String get watchMovement;

  /// No description provided for @watchSpeed.
  ///
  /// In en, this message translates to:
  /// **'Average moving speed'**
  String get watchSpeed;

  /// No description provided for @watchMinute.
  ///
  /// In en, this message translates to:
  /// **'By minute of play'**
  String get watchMinute;

  /// No description provided for @watchNoActivity.
  ///
  /// In en, this message translates to:
  /// **'No physical measurements were received for this match. Older watch versions only sent the event journal.'**
  String get watchNoActivity;

  /// No description provided for @watchActivityDamaged.
  ///
  /// In en, this message translates to:
  /// **'The activity data could not be verified. Match events remain available.'**
  String get watchActivityDamaged;

  /// No description provided for @watchReason.
  ///
  /// In en, this message translates to:
  /// **'{code, select, DISCIPLINE{Disciplinary} SAFETY{Safety & Field} ADMIN{Administrative} OTHER{Other} SURFACE{Playing surface} EQUIPMENT{Equipment} SECOND_CAUTION{Second caution in same match} P_UNSPORTING{Unsporting behaviour} P_DISSENT{Dissent by word or action} P_DELAY_RESTART{Delaying the restart} P_PERSISTENT{Persistent offences} P_DISTANCE{Not respecting distance} P_ENTER{Entering without permission} P_LEAVE{Leaving without permission} P_ENTER_RRA{Entering referee review area} P_REVIEW_SIGNAL{Excessive VAR review signal} P_SERIOUS_FOUL{Serious foul play} P_VIOLENT_CONDUCT{Violent conduct} P_DOGSO_HAND_DELIBERATE{DOGSO · deliberate handball} P_DOGSO_OFFENCE{DOGSO · free-kick offence} P_DOGSO_HAND_OUTSIDE{DOGSO · non-delib. handball out of PA} P_BITING_SPITTING{Biting or spitting} P_OFFENSIVE{Offensive or abusive words/actions} P_ENTER_VOR{Entering video operation room} P_UB_RECKLESS{Reckless offence} P_UB_SPA{Foul stopping a promising attack} P_UB_SIMULATION{Simulation} P_UB_DOGSO_CHALLENGE{DOGSO · challenge for ball, penalty} P_UB_DOGSO_HAND{DOGSO · non-delib. handball, penalty} P_UB_HAND_SPA{Handball stopping a promising attack} P_UB_HAND_SCORE{Handball attempting to score} O_TECHNICAL_AREA{Not respecting own technical area} O_DELAY_OWN{Delaying own team\'s restart} O_OPPOSING_AREA{Entering opposing area peacefully} O_DISSENT{Dissent by word or action} O_ENTER_RRA{Entering referee review area} O_CARD_GESTURE{Excessive gestures for a card} O_REVIEW_SIGNAL{Excessive VAR review signal} O_PROVOCATIVE{Provocative or inflammatory conduct} O_PERSISTENT{Persistent unacceptable behaviour} O_RESPECT{Lack of respect for the game} O_DELAY_OPPONENT{Delaying opponents\' restart} O_LEAVE_TA{Leaving own area to dissent or provoke} O_OPPOSING_AGGRESSIVE{Entering opposing area aggressively} O_THROW_OBJECT{Throwing/kicking object onto pitch} O_ENTER_FIELD{Entering pitch to confront or interfere} O_ENTER_VOR{Entering video operation room} O_PHYSICAL{Physical or aggressive behaviour} O_OFFENSIVE{Offensive or abusive words/actions} O_EQUIPMENT{Unauthorised or misused equipment} O_VIOLENT_CONDUCT{Violent conduct} UNSPECIFIED{Reason unspecified} other{{code}}}'**
  String watchReason(String code);

  /// No description provided for @watchIntervals.
  ///
  /// In en, this message translates to:
  /// **'By playing interval'**
  String get watchIntervals;

  /// No description provided for @watchPeakSpeed.
  ///
  /// In en, this message translates to:
  /// **'Top speed'**
  String get watchPeakSpeed;

  /// No description provided for @watchLocalTime.
  ///
  /// In en, this message translates to:
  /// **'Local time'**
  String get watchLocalTime;

  /// No description provided for @watchFilterPeriod.
  ///
  /// In en, this message translates to:
  /// **'Match phase'**
  String get watchFilterPeriod;

  /// No description provided for @watchIncidents.
  ///
  /// In en, this message translates to:
  /// **'Incidents'**
  String get watchIncidents;

  /// No description provided for @watchPlayerOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get watchPlayerOff;

  /// No description provided for @watchPlayerOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get watchPlayerOn;

  /// No description provided for @fmPulse.
  ///
  /// In en, this message translates to:
  /// **'Heart rate changes'**
  String get fmPulse;

  /// No description provided for @fmNoPulse.
  ///
  /// In en, this message translates to:
  /// **'This session contains no timestamped heart rate series.'**
  String get fmNoPulse;

  /// No description provided for @fmGpsFixes.
  ///
  /// In en, this message translates to:
  /// **'Accepted GPS fixes'**
  String get fmGpsFixes;

  /// No description provided for @fmGpsGaps.
  ///
  /// In en, this message translates to:
  /// **'Route breaks'**
  String get fmGpsGaps;

  /// No description provided for @fmGpsEnd.
  ///
  /// In en, this message translates to:
  /// **'Track truncated on the watch. Last saved fix'**
  String get fmGpsEnd;

  /// No description provided for @fmGpsLegend.
  ///
  /// In en, this message translates to:
  /// **'Time from start. Pauses and intervals without valid fixes stay separate.'**
  String get fmGpsLegend;

  /// No description provided for @fmFormula.
  ///
  /// In en, this message translates to:
  /// **'Difference B − A relative to reference session A'**
  String get fmFormula;

  /// No description provided for @fmOriginal.
  ///
  /// In en, this message translates to:
  /// **'Plan used for this recording'**
  String get fmOriginal;

  /// No description provided for @fmFinished.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get fmFinished;

  /// No description provided for @fmTeamSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by name or code'**
  String get fmTeamSearch;

  /// No description provided for @fmDistinct.
  ///
  /// In en, this message translates to:
  /// **'Choose different codes for the two teams.'**
  String get fmDistinct;

  /// No description provided for @fmReview.
  ///
  /// In en, this message translates to:
  /// **'Review report'**
  String get fmReview;

  /// No description provided for @fmNotes.
  ///
  /// In en, this message translates to:
  /// **'Referee notes'**
  String get fmNotes;

  /// No description provided for @fmSaved.
  ///
  /// In en, this message translates to:
  /// **'Notes saved on this phone'**
  String get fmSaved;

  /// No description provided for @fmApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve this version'**
  String get fmApprove;

  /// No description provided for @fmApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved locally by the referee'**
  String get fmApproved;

  /// No description provided for @fmDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get fmDraft;

  /// No description provided for @fmApprovalRule.
  ///
  /// In en, this message translates to:
  /// **'Only finished and verified matches with reliable timing can be approved. Approval stays on this phone and applies only to this report version.'**
  String get fmApprovalRule;

  /// No description provided for @fmPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF preview'**
  String get fmPdf;

  /// No description provided for @fmPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The PDF includes saved notes. Physical measurements are excluded.'**
  String get fmPrivacy;

  /// No description provided for @fmChecked.
  ///
  /// In en, this message translates to:
  /// **'I checked the score, timeline and notes.'**
  String get fmChecked;

  /// No description provided for @fmDiscipline.
  ///
  /// In en, this message translates to:
  /// **'Discipline'**
  String get fmDiscipline;

  /// No description provided for @fmChanged.
  ///
  /// In en, this message translates to:
  /// **'The data changed. Reopen the report.'**
  String get fmChanged;

  /// No description provided for @fmMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get fmMonth;

  /// No description provided for @fmSources.
  ///
  /// In en, this message translates to:
  /// **'Distance sources'**
  String get fmSources;

  /// No description provided for @fmAll.
  ///
  /// In en, this message translates to:
  /// **'All activities'**
  String get fmAll;

  /// No description provided for @fmLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest report'**
  String get fmLatest;

  /// No description provided for @fmInventory.
  ///
  /// In en, this message translates to:
  /// **'On watch at last check'**
  String get fmInventory;

  /// No description provided for @fmStatus.
  ///
  /// In en, this message translates to:
  /// **'Last known status'**
  String get fmStatus;

  /// No description provided for @fmNoStatus.
  ///
  /// In en, this message translates to:
  /// **'The watch has not sent a status for this match yet.'**
  String get fmNoStatus;

  /// No description provided for @fmSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Watch snapshot. Time and score do not update automatically.'**
  String get fmSnapshot;

  /// No description provided for @fmSave.
  ///
  /// In en, this message translates to:
  /// **'Save notes'**
  String get fmSave;

  /// No description provided for @fmTransfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer to watch'**
  String get fmTransfer;

  /// No description provided for @fmStored.
  ///
  /// In en, this message translates to:
  /// **'Storage confirmed by watch'**
  String get fmStored;

  /// No description provided for @fmIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Transfer incomplete'**
  String get fmIncomplete;

  /// No description provided for @fmWaiting.
  ///
  /// In en, this message translates to:
  /// **'Open Sync on the watch.'**
  String get fmWaiting;

  /// No description provided for @fmExtra.
  ///
  /// In en, this message translates to:
  /// **'On Zepp, extra time is available only after 2 × 45 min. Shoot-outs are not yet available.'**
  String get fmExtra;

  /// No description provided for @fmSyncComplete.
  ///
  /// In en, this message translates to:
  /// **'Sync completed'**
  String get fmSyncComplete;

  /// No description provided for @fmThisSync.
  ///
  /// In en, this message translates to:
  /// **'In this sync'**
  String get fmThisSync;

  /// No description provided for @fmMatchSent.
  ///
  /// In en, this message translates to:
  /// **'Matches stored on watch'**
  String get fmMatchSent;

  /// No description provided for @fmPlanSent.
  ///
  /// In en, this message translates to:
  /// **'Plans stored on watch'**
  String get fmPlanSent;

  /// No description provided for @fmSessionReceived.
  ///
  /// In en, this message translates to:
  /// **'Sessions received on phone'**
  String get fmSessionReceived;

  /// No description provided for @fmSessionPending.
  ///
  /// In en, this message translates to:
  /// **'Sessions awaiting confirmation'**
  String get fmSessionPending;

  /// No description provided for @fmReceived.
  ///
  /// In en, this message translates to:
  /// **'Received on phone'**
  String get fmReceived;

  /// No description provided for @fmAbsent.
  ///
  /// In en, this message translates to:
  /// **'No data to send'**
  String get fmAbsent;

  /// No description provided for @fmPending.
  ///
  /// In en, this message translates to:
  /// **'Unconfirmed'**
  String get fmPending;

  /// No description provided for @dashNavHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get dashNavHome;

  /// No description provided for @dashNavTraining.
  ///
  /// In en, this message translates to:
  /// **'Training'**
  String get dashNavTraining;

  /// No description provided for @dashNavPerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get dashNavPerformance;

  /// No description provided for @dashNextMatch.
  ///
  /// In en, this message translates to:
  /// **'Next match'**
  String get dashNextMatch;

  /// No description provided for @dashScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get dashScheduled;

  /// No description provided for @dashPrepare.
  ///
  /// In en, this message translates to:
  /// **'Prepare match'**
  String get dashPrepare;

  /// No description provided for @dashMissingRole.
  ///
  /// In en, this message translates to:
  /// **'Role not set'**
  String get dashMissingRole;

  /// No description provided for @dashMissingTeam.
  ///
  /// In en, this message translates to:
  /// **'Team not selected'**
  String get dashMissingTeam;

  /// No description provided for @dashNextTraining.
  ///
  /// In en, this message translates to:
  /// **'Next training'**
  String get dashNextTraining;

  /// No description provided for @dashOpenTraining.
  ///
  /// In en, this message translates to:
  /// **'View training'**
  String get dashOpenTraining;

  /// No description provided for @dashMissingPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan structure unavailable.'**
  String get dashMissingPlan;

  /// No description provided for @dashSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Last update from watch'**
  String get dashSnapshot;

  /// No description provided for @dashRunning.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get dashRunning;

  /// No description provided for @dashUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String dashUpdated(Object time);

  /// No description provided for @dashNotLive.
  ///
  /// In en, this message translates to:
  /// **'Last update received; not a live feed.'**
  String get dashNotLive;

  /// No description provided for @dashStale.
  ///
  /// In en, this message translates to:
  /// **'Last update: in progress'**
  String get dashStale;

  /// No description provided for @dashDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Watch disconnected. Current status unconfirmed.'**
  String get dashDisconnected;

  /// No description provided for @dashFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished on watch'**
  String get dashFinished;

  /// No description provided for @dashImportMatch.
  ///
  /// In en, this message translates to:
  /// **'Report available after import from watch.'**
  String get dashImportMatch;

  /// No description provided for @dashSyncMatch.
  ///
  /// In en, this message translates to:
  /// **'Sync match'**
  String get dashSyncMatch;

  /// No description provided for @dashProgress.
  ///
  /// In en, this message translates to:
  /// **'Professional activity'**
  String get dashProgress;

  /// No description provided for @dashProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Your progress.'**
  String get dashProgressTitle;

  /// No description provided for @dashTrainings.
  ///
  /// In en, this message translates to:
  /// **'Training sessions'**
  String get dashTrainings;

  /// No description provided for @dashPerformance.
  ///
  /// In en, this message translates to:
  /// **'View performance'**
  String get dashPerformance;

  /// No description provided for @dashFirst.
  ///
  /// In en, this message translates to:
  /// **'First activity'**
  String get dashFirst;

  /// No description provided for @dashFirstTitle.
  ///
  /// In en, this message translates to:
  /// **'Preparation starts here.'**
  String get dashFirstTitle;

  /// No description provided for @dashFirstHint.
  ///
  /// In en, this message translates to:
  /// **'Create a match or a training plan.'**
  String get dashFirstHint;

  /// No description provided for @dashUnpaired.
  ///
  /// In en, this message translates to:
  /// **'No watch paired · Pair a watch'**
  String get dashUnpaired;

  /// No description provided for @dashNoReports.
  ///
  /// In en, this message translates to:
  /// **'No reports yet.'**
  String get dashNoReports;

  /// No description provided for @dashReportReady.
  ///
  /// In en, this message translates to:
  /// **'Report available for review'**
  String get dashReportReady;

  /// No description provided for @dashReportLoading.
  ///
  /// In en, this message translates to:
  /// **'Preparing report'**
  String get dashReportLoading;

  /// No description provided for @dashReportSoon.
  ///
  /// In en, this message translates to:
  /// **'Will appear when available.'**
  String get dashReportSoon;

  /// No description provided for @dashReportError.
  ///
  /// In en, this message translates to:
  /// **'Report temporarily unavailable'**
  String get dashReportError;

  /// No description provided for @dashReportSaved.
  ///
  /// In en, this message translates to:
  /// **'Confirmed data is retained.'**
  String get dashReportSaved;

  /// No description provided for @dashApproved.
  ///
  /// In en, this message translates to:
  /// **'Report approved'**
  String get dashApproved;

  /// No description provided for @dashPartialReport.
  ///
  /// In en, this message translates to:
  /// **'Partial report available'**
  String get dashPartialReport;

  /// No description provided for @dashWeek.
  ///
  /// In en, this message translates to:
  /// **'Weekly activity'**
  String get dashWeek;

  /// No description provided for @dashDistance.
  ///
  /// In en, this message translates to:
  /// **'Eligible distance'**
  String get dashDistance;

  /// No description provided for @dashMeasured.
  ///
  /// In en, this message translates to:
  /// **'Distance recorded in recent eligible sessions.'**
  String get dashMeasured;

  /// No description provided for @dashNone.
  ///
  /// In en, this message translates to:
  /// **'No recorded activities.'**
  String get dashNone;

  /// No description provided for @dashZero.
  ///
  /// In en, this message translates to:
  /// **'No activity recorded this week.'**
  String get dashZero;

  /// No description provided for @dashNoDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance unavailable for the recorded sessions.'**
  String get dashNoDistance;

  /// No description provided for @dashPartial.
  ///
  /// In en, this message translates to:
  /// **'Distance available for {count} of {total} sessions.'**
  String dashPartial(Object count, Object total);

  /// No description provided for @dashUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Activity data temporarily unavailable.'**
  String get dashUnavailable;

  /// No description provided for @dashDays.
  ///
  /// In en, this message translates to:
  /// **'Mo Tu We Th Fr Sa Su'**
  String get dashDays;

  /// No description provided for @dashLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get dashLoading;

  /// No description provided for @dashLoadTitle.
  ///
  /// In en, this message translates to:
  /// **'Loading data.'**
  String get dashLoadTitle;

  /// No description provided for @dashLoadHint.
  ///
  /// In en, this message translates to:
  /// **'Preparing your Home screen.'**
  String get dashLoadHint;

  /// No description provided for @dashLoadWeek.
  ///
  /// In en, this message translates to:
  /// **'Loading weekly activity…'**
  String get dashLoadWeek;

  /// No description provided for @dashLoadReport.
  ///
  /// In en, this message translates to:
  /// **'Loading report…'**
  String get dashLoadReport;

  /// No description provided for @dashError.
  ///
  /// In en, this message translates to:
  /// **'Data unavailable'**
  String get dashError;

  /// No description provided for @dashErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Unable to load data.'**
  String get dashErrorTitle;

  /// No description provided for @dashErrorHint.
  ///
  /// In en, this message translates to:
  /// **'Check data availability and try again.'**
  String get dashErrorHint;

  /// No description provided for @dashReportRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again after reloading.'**
  String get dashReportRetry;

  /// No description provided for @dashRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refreshing · Last available data'**
  String get dashRefresh;

  /// No description provided for @dashLocal.
  ///
  /// In en, this message translates to:
  /// **'Watch disconnected · Local data available'**
  String get dashLocal;

  /// No description provided for @dashSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get dashSyncing;

  /// No description provided for @dashSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync failed · Data retained'**
  String get dashSyncFailed;

  /// No description provided for @dashSyncSuccess.
  ///
  /// In en, this message translates to:
  /// **'Sync successful · Data updated'**
  String get dashSyncSuccess;

  /// No description provided for @dashMatchDraft.
  ///
  /// In en, this message translates to:
  /// **'Match in preparation'**
  String get dashMatchDraft;

  /// No description provided for @dashNoDate.
  ///
  /// In en, this message translates to:
  /// **'Date not set'**
  String get dashNoDate;

  /// No description provided for @dashDraft.
  ///
  /// In en, this message translates to:
  /// **'Local draft'**
  String get dashDraft;

  /// No description provided for @dashContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue preparation'**
  String get dashContinue;

  /// No description provided for @dashStored.
  ///
  /// In en, this message translates to:
  /// **'Stored on watch'**
  String get dashStored;

  /// No description provided for @dashTrainingDraft.
  ///
  /// In en, this message translates to:
  /// **'Plan in preparation'**
  String get dashTrainingDraft;

  /// No description provided for @dashNewPlan.
  ///
  /// In en, this message translates to:
  /// **'New plan'**
  String get dashNewPlan;

  /// No description provided for @dashSteps.
  ///
  /// In en, this message translates to:
  /// **'{count} main steps · Draft'**
  String dashSteps(Object count);

  /// No description provided for @dashEdit.
  ///
  /// In en, this message translates to:
  /// **'Continue editing'**
  String get dashEdit;

  /// No description provided for @dashTrainingStored.
  ///
  /// In en, this message translates to:
  /// **'Training · Stored on watch'**
  String get dashTrainingStored;

  /// No description provided for @dashUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Transfer unconfirmed · Check sync'**
  String get dashUnconfirmed;

  /// No description provided for @dashPlanning.
  ///
  /// In en, this message translates to:
  /// **'Planning temporarily unavailable'**
  String get dashPlanning;

  /// No description provided for @dashHistory.
  ///
  /// In en, this message translates to:
  /// **'History totals unavailable'**
  String get dashHistory;

  /// No description provided for @dashConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to watch…'**
  String get dashConnecting;

  /// No description provided for @dashPast.
  ///
  /// In en, this message translates to:
  /// **'Match / Unconfirmed status'**
  String get dashPast;

  /// No description provided for @dashUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown status'**
  String get dashUnknown;

  /// No description provided for @dashWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for watch · Open SYNC'**
  String get dashWaiting;

  /// No description provided for @trnTitle.
  ///
  /// In en, this message translates to:
  /// **'Training'**
  String get trnTitle;

  /// No description provided for @trnBrand.
  ///
  /// In en, this message translates to:
  /// **'FORREF'**
  String get trnBrand;

  /// No description provided for @trnTag.
  ///
  /// In en, this message translates to:
  /// **'Preparation, structure, continuity.'**
  String get trnTag;

  /// No description provided for @trnOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline · local data available'**
  String get trnOffline;

  /// No description provided for @trnNext.
  ///
  /// In en, this message translates to:
  /// **'Next training'**
  String get trnNext;

  /// No description provided for @trnNew.
  ///
  /// In en, this message translates to:
  /// **'New Training'**
  String get trnNew;

  /// No description provided for @trnView.
  ///
  /// In en, this message translates to:
  /// **'View training'**
  String get trnView;

  /// No description provided for @trnPlans.
  ///
  /// In en, this message translates to:
  /// **'My plans'**
  String get trnPlans;

  /// No description provided for @trnEmpty.
  ///
  /// In en, this message translates to:
  /// **'No saved plans yet.'**
  String get trnEmpty;

  /// No description provided for @trnOnWatch.
  ///
  /// In en, this message translates to:
  /// **'On watch'**
  String get trnOnWatch;

  /// No description provided for @trnLibrary.
  ///
  /// In en, this message translates to:
  /// **'Training library'**
  String get trnLibrary;

  /// No description provided for @trnModels.
  ///
  /// In en, this message translates to:
  /// **'Reusable templates'**
  String get trnModels;

  /// No description provided for @trnHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get trnHistory;

  /// No description provided for @trnRecords.
  ///
  /// In en, this message translates to:
  /// **'Recorded sessions'**
  String get trnRecords;

  /// No description provided for @trnFirst.
  ///
  /// In en, this message translates to:
  /// **'Your first training'**
  String get trnFirst;

  /// No description provided for @trnStart.
  ///
  /// In en, this message translates to:
  /// **'Create a plan or start with a template.'**
  String get trnStart;

  /// No description provided for @trnNone.
  ///
  /// In en, this message translates to:
  /// **'No scheduled session'**
  String get trnNone;

  /// No description provided for @trnRemain.
  ///
  /// In en, this message translates to:
  /// **'Saved plans are still available.'**
  String get trnRemain;

  /// No description provided for @trnReading.
  ///
  /// In en, this message translates to:
  /// **'Loading plans…'**
  String get trnReading;

  /// No description provided for @trnNotYet.
  ///
  /// In en, this message translates to:
  /// **'Data is not available yet.'**
  String get trnNotYet;

  /// No description provided for @trnListLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading list'**
  String get trnListLoading;

  /// No description provided for @trnListPending.
  ///
  /// In en, this message translates to:
  /// **'A temporary absence does not mean an empty list.'**
  String get trnListPending;

  /// No description provided for @trnUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Data unavailable'**
  String get trnUnavailable;

  /// No description provided for @trnScheduleError.
  ///
  /// In en, this message translates to:
  /// **'We could not verify the schedule.'**
  String get trnScheduleError;

  /// No description provided for @trnPlanError.
  ///
  /// In en, this message translates to:
  /// **'Plans unavailable'**
  String get trnPlanError;

  /// No description provided for @trnRetained.
  ///
  /// In en, this message translates to:
  /// **'Saved data has not been deleted.'**
  String get trnRetained;

  /// No description provided for @trnRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get trnRetry;

  /// No description provided for @trnActive.
  ///
  /// In en, this message translates to:
  /// **'Training in progress'**
  String get trnActive;

  /// No description provided for @trnLast.
  ///
  /// In en, this message translates to:
  /// **'Last watch update · {time}. This is not a live feed.'**
  String trnLast(Object time);

  /// No description provided for @trnUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Last status: in progress'**
  String get trnUnconfirmed;

  /// No description provided for @trnDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Watch disconnected. Current status unconfirmed.'**
  String get trnDisconnected;

  /// No description provided for @trnFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished on watch'**
  String get trnFinished;

  /// No description provided for @trnAfter.
  ///
  /// In en, this message translates to:
  /// **'Results will appear after sync is confirmed.'**
  String get trnAfter;

  /// No description provided for @trnStages.
  ///
  /// In en, this message translates to:
  /// **'stages'**
  String get trnStages;

  /// No description provided for @trnStage.
  ///
  /// In en, this message translates to:
  /// **'Stage'**
  String get trnStage;

  /// No description provided for @trnMain.
  ///
  /// In en, this message translates to:
  /// **'main stages · Draft'**
  String get trnMain;

  /// No description provided for @trnDraftError.
  ///
  /// In en, this message translates to:
  /// **'stages · Save unconfirmed'**
  String get trnDraftError;

  /// No description provided for @trnEffort.
  ///
  /// In en, this message translates to:
  /// **'Effort'**
  String get trnEffort;

  /// No description provided for @trnRecovery.
  ///
  /// In en, this message translates to:
  /// **'Recovery'**
  String get trnRecovery;

  /// No description provided for @trnRepeats.
  ///
  /// In en, this message translates to:
  /// **'repetitions'**
  String get trnRepeats;

  /// No description provided for @trnBuilder.
  ///
  /// In en, this message translates to:
  /// **'Training Builder'**
  String get trnBuilder;

  /// No description provided for @trnPlanned.
  ///
  /// In en, this message translates to:
  /// **'Planned duration'**
  String get trnPlanned;

  /// No description provided for @trnName.
  ///
  /// In en, this message translates to:
  /// **'Plan name'**
  String get trnName;

  /// No description provided for @trnExample.
  ///
  /// In en, this message translates to:
  /// **'E.g. Repeated sprints'**
  String get trnExample;

  /// No description provided for @trnDate.
  ///
  /// In en, this message translates to:
  /// **'Scheduled date (optional)'**
  String get trnDate;

  /// No description provided for @trnStructure.
  ///
  /// In en, this message translates to:
  /// **'Training structure'**
  String get trnStructure;

  /// No description provided for @trnTap.
  ///
  /// In en, this message translates to:
  /// **'Tap to edit'**
  String get trnTap;

  /// No description provided for @trnAddFirst.
  ///
  /// In en, this message translates to:
  /// **'Add the first stage to start.'**
  String get trnAddFirst;

  /// No description provided for @trnAdd.
  ///
  /// In en, this message translates to:
  /// **'Add stage'**
  String get trnAdd;

  /// No description provided for @trnSave.
  ///
  /// In en, this message translates to:
  /// **'Save training'**
  String get trnSave;

  /// No description provided for @trnCheck.
  ///
  /// In en, this message translates to:
  /// **'Check details'**
  String get trnCheck;

  /// No description provided for @trnSaveAgain.
  ///
  /// In en, this message translates to:
  /// **'Retry save'**
  String get trnSaveAgain;

  /// No description provided for @trnSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get trnSaving;

  /// No description provided for @trnMissing.
  ///
  /// In en, this message translates to:
  /// **'Enter a plan name.'**
  String get trnMissing;

  /// No description provided for @trnEditor.
  ///
  /// In en, this message translates to:
  /// **'Stage editor'**
  String get trnEditor;

  /// No description provided for @trnEditStage.
  ///
  /// In en, this message translates to:
  /// **'Edit stage'**
  String get trnEditStage;

  /// No description provided for @trnEditRepeat.
  ///
  /// In en, this message translates to:
  /// **'Edit intervals'**
  String get trnEditRepeat;

  /// No description provided for @trnType.
  ///
  /// In en, this message translates to:
  /// **'Stage type'**
  String get trnType;

  /// No description provided for @trnSeconds.
  ///
  /// In en, this message translates to:
  /// **'Duration (seconds)'**
  String get trnSeconds;

  /// No description provided for @trnRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repetitions'**
  String get trnRepeat;

  /// No description provided for @trnWorkSeconds.
  ///
  /// In en, this message translates to:
  /// **'Effort per repetition (seconds)'**
  String get trnWorkSeconds;

  /// No description provided for @trnRestSeconds.
  ///
  /// In en, this message translates to:
  /// **'Recovery per repetition (seconds)'**
  String get trnRestSeconds;

  /// No description provided for @trnAlternating.
  ///
  /// In en, this message translates to:
  /// **'Alternating effort and recovery. Complex groups can be edited separately.'**
  String get trnAlternating;

  /// No description provided for @trnApply.
  ///
  /// In en, this message translates to:
  /// **'Apply stage'**
  String get trnApply;

  /// No description provided for @trnPositive.
  ///
  /// In en, this message translates to:
  /// **'Duration must be positive.'**
  String get trnPositive;

  /// No description provided for @trnRepeatPositive.
  ///
  /// In en, this message translates to:
  /// **'Repetitions must be positive.'**
  String get trnRepeatPositive;

  /// No description provided for @trnRepeatRange.
  ///
  /// In en, this message translates to:
  /// **'Choose between 2 and 30 repetitions.'**
  String get trnRepeatRange;

  /// No description provided for @trnWorkError.
  ///
  /// In en, this message translates to:
  /// **'Check effort duration.'**
  String get trnWorkError;

  /// No description provided for @trnRestError.
  ///
  /// In en, this message translates to:
  /// **'Check recovery duration.'**
  String get trnRestError;

  /// No description provided for @trnRange.
  ///
  /// In en, this message translates to:
  /// **'The maximum duration is 10,800 seconds.'**
  String get trnRange;

  /// No description provided for @trnPlan.
  ///
  /// In en, this message translates to:
  /// **'Training plan'**
  String get trnPlan;

  /// No description provided for @trnDetails.
  ///
  /// In en, this message translates to:
  /// **'Plan details'**
  String get trnDetails;

  /// No description provided for @trnUnscheduled.
  ///
  /// In en, this message translates to:
  /// **'Unscheduled'**
  String get trnUnscheduled;

  /// No description provided for @trnLocal.
  ///
  /// In en, this message translates to:
  /// **'Saved locally'**
  String get trnLocal;

  /// No description provided for @trnSend.
  ///
  /// In en, this message translates to:
  /// **'Send to watch'**
  String get trnSend;

  /// No description provided for @trnSending.
  ///
  /// In en, this message translates to:
  /// **'Transfer in progress'**
  String get trnSending;

  /// No description provided for @trnBusy.
  ///
  /// In en, this message translates to:
  /// **'Transferring…'**
  String get trnBusy;

  /// No description provided for @trnNoWatch.
  ///
  /// In en, this message translates to:
  /// **'Watch unavailable'**
  String get trnNoWatch;

  /// No description provided for @trnConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect watch'**
  String get trnConnect;

  /// No description provided for @trnFailed.
  ///
  /// In en, this message translates to:
  /// **'Transfer failed'**
  String get trnFailed;

  /// No description provided for @trnResend.
  ///
  /// In en, this message translates to:
  /// **'Retry transfer'**
  String get trnResend;

  /// No description provided for @trnPending.
  ///
  /// In en, this message translates to:
  /// **'Transfer unconfirmed'**
  String get trnPending;

  /// No description provided for @trnSync.
  ///
  /// In en, this message translates to:
  /// **'Check sync'**
  String get trnSync;

  /// No description provided for @trnStored.
  ///
  /// In en, this message translates to:
  /// **'Stored on watch · confirmed'**
  String get trnStored;

  /// No description provided for @trnAgain.
  ///
  /// In en, this message translates to:
  /// **'Resend to watch'**
  String get trnAgain;

  /// No description provided for @trnChanged.
  ///
  /// In en, this message translates to:
  /// **'Local version changed'**
  String get trnChanged;

  /// No description provided for @trnUpdate.
  ///
  /// In en, this message translates to:
  /// **'Sync plan'**
  String get trnUpdate;

  /// No description provided for @trnEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit plan'**
  String get trnEdit;

  /// No description provided for @trnExecutions.
  ///
  /// In en, this message translates to:
  /// **'Execution history'**
  String get trnExecutions;

  /// No description provided for @trnSeparate.
  ///
  /// In en, this message translates to:
  /// **'Recorded separately from the plan'**
  String get trnSeparate;

  /// No description provided for @trnTemplates.
  ///
  /// In en, this message translates to:
  /// **'Training templates'**
  String get trnTemplates;

  /// No description provided for @trnBook.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get trnBook;

  /// No description provided for @trnAdapt.
  ///
  /// In en, this message translates to:
  /// **'Structures you can customize.'**
  String get trnAdapt;

  /// No description provided for @trnExamples.
  ///
  /// In en, this message translates to:
  /// **'Examples only. These are not training prescriptions.'**
  String get trnExamples;

  /// No description provided for @trnUse.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get trnUse;

  /// No description provided for @trnNoTemplate.
  ///
  /// In en, this message translates to:
  /// **'No templates available'**
  String get trnNoTemplate;

  /// No description provided for @trnCustom.
  ///
  /// In en, this message translates to:
  /// **'You can create your own plan.'**
  String get trnCustom;

  /// No description provided for @trnLoadingTemplates.
  ///
  /// In en, this message translates to:
  /// **'Loading templates…'**
  String get trnLoadingTemplates;

  /// No description provided for @trnChecking.
  ///
  /// In en, this message translates to:
  /// **'Availability has not been verified yet.'**
  String get trnChecking;

  /// No description provided for @trnBadTemplates.
  ///
  /// In en, this message translates to:
  /// **'Templates unavailable'**
  String get trnBadTemplates;

  /// No description provided for @trnLibraryError.
  ///
  /// In en, this message translates to:
  /// **'We could not verify the library.'**
  String get trnLibraryError;

  /// No description provided for @trnNoSessions.
  ///
  /// In en, this message translates to:
  /// **'No recorded sessions yet'**
  String get trnNoSessions;

  /// No description provided for @trnImport.
  ///
  /// In en, this message translates to:
  /// **'Results appear after confirmed watch import.'**
  String get trnImport;

  /// No description provided for @trnLoadingHistory.
  ///
  /// In en, this message translates to:
  /// **'Loading history…'**
  String get trnLoadingHistory;

  /// No description provided for @trnHistoryError.
  ///
  /// In en, this message translates to:
  /// **'History unavailable'**
  String get trnHistoryError;

  /// No description provided for @trnBadSessions.
  ///
  /// In en, this message translates to:
  /// **'We could not verify the recorded sessions.'**
  String get trnBadSessions;

  /// No description provided for @trnImporting.
  ///
  /// In en, this message translates to:
  /// **'Import in progress'**
  String get trnImporting;

  /// No description provided for @trnKept.
  ///
  /// In en, this message translates to:
  /// **'Previously confirmed sessions remain visible.'**
  String get trnKept;

  /// No description provided for @trnRecorded.
  ///
  /// In en, this message translates to:
  /// **'Recorded session'**
  String get trnRecorded;

  /// No description provided for @trnExecution.
  ///
  /// In en, this message translates to:
  /// **'Recorded execution'**
  String get trnExecution;

  String get trnSessionLabel;

  /// No description provided for @trnSession.
  ///
  /// In en, this message translates to:
  /// **'Session'**
  String get trnSession;

  /// No description provided for @trnInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Interrupted session'**
  String get trnInterrupted;

  /// No description provided for @trnDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get trnDistance;

  /// No description provided for @trnPulse.
  ///
  /// In en, this message translates to:
  /// **'Average heart rate'**
  String get trnPulse;

  /// No description provided for @trnPhysical.
  ///
  /// In en, this message translates to:
  /// **'Physical summary'**
  String get trnPhysical;

  /// No description provided for @trnChart.
  ///
  /// In en, this message translates to:
  /// **'Recorded heart rate · bpm / min'**
  String get trnChart;

  /// No description provided for @trnNoProfile.
  ///
  /// In en, this message translates to:
  /// **'Heart rate profile unavailable'**
  String get trnNoProfile;

  /// No description provided for @trnNoPulse.
  ///
  /// In en, this message translates to:
  /// **'No eligible heart rate samples.'**
  String get trnNoPulse;

  /// No description provided for @trnNoData.
  ///
  /// In en, this message translates to:
  /// **'The session exists but physical measurements are missing.'**
  String get trnNoData;

  /// No description provided for @trnNoEstimate.
  ///
  /// In en, this message translates to:
  /// **'No estimated or artificially filled curve.'**
  String get trnNoEstimate;

  /// No description provided for @trnInsufficient.
  ///
  /// In en, this message translates to:
  /// **'Insufficient data to display a profile.'**
  String get trnInsufficient;

  /// No description provided for @trnOriginal.
  ///
  /// In en, this message translates to:
  /// **'Training plan'**
  String get trnOriginal;

  /// No description provided for @trnSee.
  ///
  /// In en, this message translates to:
  /// **'View planned structure'**
  String get trnSee;

  /// No description provided for @trnLost.
  ///
  /// In en, this message translates to:
  /// **'Original structure unavailable'**
  String get trnLost;

  /// No description provided for @trnSources.
  ///
  /// In en, this message translates to:
  /// **'Sources and coverage'**
  String get trnSources;

  /// No description provided for @trnFromWatch.
  ///
  /// In en, this message translates to:
  /// **'Recorded measurements'**
  String get trnFromWatch;

  /// No description provided for @trnNoGps.
  ///
  /// In en, this message translates to:
  /// **'Distance unavailable · heart rate available'**
  String get trnNoGps;

  /// No description provided for @trnNoHr.
  ///
  /// In en, this message translates to:
  /// **'Heart rate unavailable · distance available'**
  String get trnNoHr;

  /// No description provided for @trnNeither.
  ///
  /// In en, this message translates to:
  /// **'Physical data unavailable'**
  String get trnNeither;

  /// No description provided for @trnPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial execution confirmed'**
  String get trnPartial;

  /// No description provided for @trnInvalid.
  ///
  /// In en, this message translates to:
  /// **'Unverified results'**
  String get trnInvalid;

  /// No description provided for @trnInvalidReason.
  ///
  /// In en, this message translates to:
  /// **'Session identity or integrity needs verification. Unconfirmed values are hidden.'**
  String get trnInvalidReason;

  /// No description provided for @trnCompareWith.
  ///
  /// In en, this message translates to:
  /// **'Compare with another session'**
  String get trnCompareWith;

  /// No description provided for @trnComparison.
  ///
  /// In en, this message translates to:
  /// **'Comparison'**
  String get trnComparison;

  /// No description provided for @trnCompare.
  ///
  /// In en, this message translates to:
  /// **'Compare sessions'**
  String get trnCompare;

  /// No description provided for @trnSelect.
  ///
  /// In en, this message translates to:
  /// **'Select session'**
  String get trnSelect;

  /// No description provided for @trnChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose two sessions'**
  String get trnChoose;

  /// No description provided for @trnBoth.
  ///
  /// In en, this message translates to:
  /// **'Results appear when both sessions are available.'**
  String get trnBoth;

  /// No description provided for @trnNoOther.
  ///
  /// In en, this message translates to:
  /// **'No other eligible session'**
  String get trnNoOther;

  /// No description provided for @trnNotEnough.
  ///
  /// In en, this message translates to:
  /// **'Insufficient data'**
  String get trnNotEnough;

  /// No description provided for @trnTwo.
  ///
  /// In en, this message translates to:
  /// **'Two eligible executions are required.'**
  String get trnTwo;

  /// No description provided for @trnDistinct.
  ///
  /// In en, this message translates to:
  /// **'Choose distinct sessions'**
  String get trnDistinct;

  /// No description provided for @trnSame.
  ///
  /// In en, this message translates to:
  /// **'A single execution cannot show change over time.'**
  String get trnSame;

  /// No description provided for @trnMeasured.
  ///
  /// In en, this message translates to:
  /// **'Measured distance'**
  String get trnMeasured;

  /// No description provided for @trnDelta.
  ///
  /// In en, this message translates to:
  /// **'Difference B − A. No physiological assessment.'**
  String get trnDelta;

  /// No description provided for @trnNoDelta.
  ///
  /// In en, this message translates to:
  /// **'The difference cannot be calculated.'**
  String get trnNoDelta;

  /// No description provided for @trnNoHearts.
  ///
  /// In en, this message translates to:
  /// **'Heart rate comparison unavailable for this pair.'**
  String get trnNoHearts;

  /// No description provided for @trnContext.
  ///
  /// In en, this message translates to:
  /// **'Comparison of executions of the same plan. Check sources and methodology.'**
  String get trnContext;

  /// No description provided for @trnIncompatible.
  ///
  /// In en, this message translates to:
  /// **'Comparison unavailable'**
  String get trnIncompatible;

  /// No description provided for @trnMethod.
  ///
  /// In en, this message translates to:
  /// **'Data or sources do not support a valid comparison.'**
  String get trnMethod;

  /// No description provided for @trnLoadingPair.
  ///
  /// In en, this message translates to:
  /// **'Loading sessions…'**
  String get trnLoadingPair;

  /// No description provided for @trnWait.
  ///
  /// In en, this message translates to:
  /// **'Values have not been verified yet.'**
  String get trnWait;

  /// No description provided for @trnBadPair.
  ///
  /// In en, this message translates to:
  /// **'Differences cannot be calculated without valid data.'**
  String get trnBadPair;

  /// No description provided for @hubProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get hubProfile;

  /// No description provided for @hubName.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get hubName;

  /// No description provided for @hubReferee.
  ///
  /// In en, this message translates to:
  /// **'Referee profile'**
  String get hubReferee;

  /// No description provided for @hubUnknown.
  ///
  /// In en, this message translates to:
  /// **'Profile unavailable'**
  String get hubUnknown;

  /// No description provided for @hubCannotRead.
  ///
  /// In en, this message translates to:
  /// **'Could not read the profile'**
  String get hubCannotRead;

  /// No description provided for @hubSpace.
  ///
  /// In en, this message translates to:
  /// **'FORREF · Your professional space'**
  String get hubSpace;

  /// No description provided for @hubDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices & Sync'**
  String get hubDevices;

  /// No description provided for @hubDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'Devices & Sync'**
  String get hubDeviceTitle;

  /// No description provided for @hubDeviceHint.
  ///
  /// In en, this message translates to:
  /// **'Watch and transfers'**
  String get hubDeviceHint;

  /// No description provided for @hubAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance and language'**
  String get hubAppearance;

  /// No description provided for @hubData.
  ///
  /// In en, this message translates to:
  /// **'Data controls'**
  String get hubData;

  /// No description provided for @hubBrand.
  ///
  /// In en, this message translates to:
  /// **'FORREF Mobile'**
  String get hubBrand;

  /// No description provided for @hubProduct.
  ///
  /// In en, this message translates to:
  /// **'Athletic Precision'**
  String get hubProduct;

  /// No description provided for @hubNeedName.
  ///
  /// In en, this message translates to:
  /// **'Enter your display name.'**
  String get hubNeedName;

  /// No description provided for @hubKept.
  ///
  /// In en, this message translates to:
  /// **'The entered name is still available.'**
  String get hubKept;

  /// No description provided for @hubSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get hubSave;

  /// No description provided for @hubSetup.
  ///
  /// In en, this message translates to:
  /// **'Set up a device'**
  String get hubSetup;

  /// No description provided for @hubNone.
  ///
  /// In en, this message translates to:
  /// **'No watch paired'**
  String get hubNone;

  /// No description provided for @hubNoDevice.
  ///
  /// In en, this message translates to:
  /// **'No device paired'**
  String get hubNoDevice;

  /// No description provided for @hubPair.
  ///
  /// In en, this message translates to:
  /// **'Pair a watch'**
  String get hubPair;

  /// No description provided for @hubUnpaired.
  ///
  /// In en, this message translates to:
  /// **'Not paired'**
  String get hubUnpaired;

  /// No description provided for @hubPaired.
  ///
  /// In en, this message translates to:
  /// **'Paired watch'**
  String get hubPaired;

  /// No description provided for @hubNoModel.
  ///
  /// In en, this message translates to:
  /// **'Model unavailable'**
  String get hubNoModel;

  /// No description provided for @hubLastDevice.
  ///
  /// In en, this message translates to:
  /// **'Last paired device'**
  String get hubLastDevice;

  /// No description provided for @hubPairing.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get hubPairing;

  /// No description provided for @hubDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnected'**
  String get hubDisconnected;

  /// No description provided for @hubReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect watch'**
  String get hubReconnect;

  /// No description provided for @hubCheck.
  ///
  /// In en, this message translates to:
  /// **'Check connection'**
  String get hubCheck;

  /// No description provided for @hubUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Connection unconfirmed'**
  String get hubUnconfirmed;

  /// No description provided for @hubConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Last transfer confirmed'**
  String get hubConfirmed;

  /// No description provided for @hubPartial.
  ///
  /// In en, this message translates to:
  /// **'Last transfer partially confirmed'**
  String get hubPartial;

  /// No description provided for @hubPending.
  ///
  /// In en, this message translates to:
  /// **'Last transfer unconfirmed'**
  String get hubPending;

  /// No description provided for @hubSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get hubSync;

  /// No description provided for @hubTransfers.
  ///
  /// In en, this message translates to:
  /// **'Watch transfers'**
  String get hubTransfers;

  /// No description provided for @hubLastStored.
  ///
  /// In en, this message translates to:
  /// **'Last confirmed storage'**
  String get hubLastStored;

  /// No description provided for @hubEmpty.
  ///
  /// In en, this message translates to:
  /// **'0 matches · 0 plans confirmed'**
  String get hubEmpty;

  /// No description provided for @hubNoInfo.
  ///
  /// In en, this message translates to:
  /// **'Unconfirmed content'**
  String get hubNoInfo;

  /// No description provided for @hubWatchPrefs.
  ///
  /// In en, this message translates to:
  /// **'Watch preferences'**
  String get hubWatchPrefs;

  /// No description provided for @hubPrefsHint.
  ///
  /// In en, this message translates to:
  /// **'Settings and information'**
  String get hubPrefsHint;

  /// No description provided for @hubStored.
  ///
  /// In en, this message translates to:
  /// **'Watch contents'**
  String get hubStored;

  /// No description provided for @hubNoContent.
  ///
  /// In en, this message translates to:
  /// **'No confirmed content'**
  String get hubNoContent;

  /// No description provided for @hubNoContentHint.
  ///
  /// In en, this message translates to:
  /// **'No matches or plans confirmed on the watch.'**
  String get hubNoContentHint;

  /// No description provided for @hubUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Contents unavailable'**
  String get hubUnavailable;

  /// No description provided for @hubUnavailableHint.
  ///
  /// In en, this message translates to:
  /// **'Unable to confirm what is stored on the watch.'**
  String get hubUnavailableHint;

  /// No description provided for @hubPrevious.
  ///
  /// In en, this message translates to:
  /// **'Last confirmed storage · historical'**
  String get hubPrevious;

  /// No description provided for @hubMissing.
  ///
  /// In en, this message translates to:
  /// **'Unconfirmed transfer'**
  String get hubMissing;

  /// No description provided for @hubMissingHint.
  ///
  /// In en, this message translates to:
  /// **'Plans require explicit confirmation before they appear as stored.'**
  String get hubMissingHint;

  /// No description provided for @hubUnavailablePrefs.
  ///
  /// In en, this message translates to:
  /// **'Watch unavailable. Hardware settings cannot be read or changed in this state.'**
  String get hubUnavailablePrefs;

  /// No description provided for @hubNotChecked.
  ///
  /// In en, this message translates to:
  /// **'Preferences cannot be verified. Only the last confirmed settings are shown, if available.'**
  String get hubNotChecked;

  /// No description provided for @hubUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Saved settings cannot be read right now. The interface retains the available configuration.'**
  String get hubUnreadable;

  /// No description provided for @hubPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Your profile and activity history are stored locally. You can review saved data, permissions and export options.'**
  String get hubPrivacy;

  /// No description provided for @hubPrivacyUnknown.
  ///
  /// In en, this message translates to:
  /// **'Privacy information is currently unavailable. No consent to share is assumed.'**
  String get hubPrivacyUnknown;

  /// No description provided for @hubNoVersion.
  ///
  /// In en, this message translates to:
  /// **'FORREF Mobile · Athletic Precision. Version information is currently unavailable.'**
  String get hubNoVersion;

  /// No description provided for @hubClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get hubClose;

  /// No description provided for @hubTo.
  ///
  /// In en, this message translates to:
  /// **'Transfer to watch'**
  String get hubTo;

  /// No description provided for @hubFrom.
  ///
  /// In en, this message translates to:
  /// **'Transfer from watch'**
  String get hubFrom;

  /// No description provided for @hubSending.
  ///
  /// In en, this message translates to:
  /// **'Send to watch'**
  String get hubSending;

  /// No description provided for @hubReceiving.
  ///
  /// In en, this message translates to:
  /// **'Receive results'**
  String get hubReceiving;

  /// No description provided for @hubContent.
  ///
  /// In en, this message translates to:
  /// **'Transfer contents'**
  String get hubContent;

  /// No description provided for @hubLocalMatch.
  ///
  /// In en, this message translates to:
  /// **'1 locally saved match'**
  String get hubLocalMatch;

  /// No description provided for @hubLocalPlan.
  ///
  /// In en, this message translates to:
  /// **'1 locally saved plan'**
  String get hubLocalPlan;

  /// No description provided for @hubResults.
  ///
  /// In en, this message translates to:
  /// **'Watch results'**
  String get hubResults;

  /// No description provided for @hubBoth.
  ///
  /// In en, this message translates to:
  /// **'Matches and training'**
  String get hubBoth;

  /// No description provided for @hubOpen.
  ///
  /// In en, this message translates to:
  /// **'Open FORREF on your watch and press SYNC.'**
  String get hubOpen;

  /// No description provided for @hubWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the watch'**
  String get hubWaiting;

  /// No description provided for @hubWhen.
  ///
  /// In en, this message translates to:
  /// **'Transfer starts when the watch is available.'**
  String get hubWhen;

  /// No description provided for @hubVerify.
  ///
  /// In en, this message translates to:
  /// **'Results will be verified before storage.'**
  String get hubVerify;

  /// No description provided for @hubAcknowledging.
  ///
  /// In en, this message translates to:
  /// **'Waiting for confirmation…'**
  String get hubAcknowledging;

  /// No description provided for @hubSent.
  ///
  /// In en, this message translates to:
  /// **'Data sent'**
  String get hubSent;

  /// No description provided for @hubStoreHint.
  ///
  /// In en, this message translates to:
  /// **'Sending does not confirm storage.'**
  String get hubStoreHint;

  /// No description provided for @hubOutcome.
  ///
  /// In en, this message translates to:
  /// **'Transfer result'**
  String get hubOutcome;

  /// No description provided for @hubSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get hubSyncTitle;

  /// No description provided for @hubSuccess.
  ///
  /// In en, this message translates to:
  /// **'Transfer successful'**
  String get hubSuccess;

  /// No description provided for @hubSingleMatch.
  ///
  /// In en, this message translates to:
  /// **'1 match stored on the watch.'**
  String get hubSingleMatch;

  /// No description provided for @hubSinglePlan.
  ///
  /// In en, this message translates to:
  /// **'1 plan stored on the watch.'**
  String get hubSinglePlan;

  /// No description provided for @hubAck.
  ///
  /// In en, this message translates to:
  /// **'Storage confirmed.'**
  String get hubAck;

  /// No description provided for @hubReceived.
  ///
  /// In en, this message translates to:
  /// **'Results received'**
  String get hubReceived;

  /// No description provided for @hubReceivedMatch.
  ///
  /// In en, this message translates to:
  /// **'1 match saved on this phone.'**
  String get hubReceivedMatch;

  /// No description provided for @hubReceivedPlan.
  ///
  /// In en, this message translates to:
  /// **'1 training session saved on this phone.'**
  String get hubReceivedPlan;

  /// No description provided for @hubReceiveAck.
  ///
  /// In en, this message translates to:
  /// **'Receipt and storage confirmed.'**
  String get hubReceiveAck;

  /// No description provided for @hubSynced.
  ///
  /// In en, this message translates to:
  /// **'Sync successful'**
  String get hubSynced;

  /// No description provided for @hubBothAck.
  ///
  /// In en, this message translates to:
  /// **'Both directions confirmed.'**
  String get hubBothAck;

  /// No description provided for @hubFinished.
  ///
  /// In en, this message translates to:
  /// **'Sync complete'**
  String get hubFinished;

  /// No description provided for @hubZero.
  ///
  /// In en, this message translates to:
  /// **'0 sent · 0 received'**
  String get hubZero;

  /// No description provided for @hubNothing.
  ///
  /// In en, this message translates to:
  /// **'Both devices confirm there is no new data.'**
  String get hubNothing;

  /// No description provided for @hubAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get hubAgain;

  /// No description provided for @hubDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get hubDone;

  /// No description provided for @hubNoStorage.
  ///
  /// In en, this message translates to:
  /// **'Unable to confirm storage on the watch.'**
  String get hubNoStorage;

  /// No description provided for @hubNoStorageHint.
  ///
  /// In en, this message translates to:
  /// **'Items have not been marked as stored.'**
  String get hubNoStorageHint;

  /// No description provided for @hubNoReceipt.
  ///
  /// In en, this message translates to:
  /// **'Receipt unconfirmed'**
  String get hubNoReceipt;

  /// No description provided for @hubNoReceiptHint.
  ///
  /// In en, this message translates to:
  /// **'Storage or final confirmation is unverified.'**
  String get hubNoReceiptHint;

  /// No description provided for @hubKeep.
  ///
  /// In en, this message translates to:
  /// **'Unconfirmed source data is retained.'**
  String get hubKeep;

  /// No description provided for @hubDisconnectedHint.
  ///
  /// In en, this message translates to:
  /// **'Connection lost during the transfer.'**
  String get hubDisconnectedHint;

  /// No description provided for @hubNoConclusion.
  ///
  /// In en, this message translates to:
  /// **'Final outcome unknown.'**
  String get hubNoConclusion;

  /// No description provided for @hubIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Sync incomplete'**
  String get hubIncomplete;

  /// No description provided for @hubIncompleteHint.
  ///
  /// In en, this message translates to:
  /// **'Each direction is confirmed separately.'**
  String get hubIncompleteHint;

  /// No description provided for @hubConfirmedOnly.
  ///
  /// In en, this message translates to:
  /// **'Confirmed data is retained.'**
  String get hubConfirmedOnly;

  /// No description provided for @hubCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get hubCancel;

  /// No description provided for @hubFillName.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get hubFillName;

  /// No description provided for @hubReceivedLocal.
  ///
  /// In en, this message translates to:
  /// **'Data stored on the phone'**
  String get hubReceivedLocal;

  /// No description provided for @hubReturning.
  ///
  /// In en, this message translates to:
  /// **'Confirming receipt…'**
  String get hubReturning;

  /// No description provided for @hubNotFinal.
  ///
  /// In en, this message translates to:
  /// **'The end of the session is not confirmed yet.'**
  String get hubNotFinal;

  /// No description provided for @hubDirections.
  ///
  /// In en, this message translates to:
  /// **'Send and receive'**
  String get hubDirections;

  /// No description provided for @hubInProgress.
  ///
  /// In en, this message translates to:
  /// **'Sync in progress…'**
  String get hubInProgress;

  /// No description provided for @hubIndependent.
  ///
  /// In en, this message translates to:
  /// **'Each direction requires explicit confirmation.'**
  String get hubIndependent;

  /// No description provided for @hubVerifyPair.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get hubVerifyPair;

  /// No description provided for @hubMatches.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 match} other{{n} matches}}'**
  String hubMatches(num n);

  /// No description provided for @hubPlans.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 plan} other{{n} plans}}'**
  String hubPlans(num n);

  /// No description provided for @hubSessions.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 training session} other{{n} training sessions}}'**
  String hubSessions(num n);

  /// No description provided for @hubSentSummary.
  ///
  /// In en, this message translates to:
  /// **'Sent: {content}'**
  String hubSentSummary(Object content);

  /// No description provided for @hubReceivedSummary.
  ///
  /// In en, this message translates to:
  /// **'Received: {content}'**
  String hubReceivedSummary(Object content);

  /// No description provided for @hubStoredSummary.
  ///
  /// In en, this message translates to:
  /// **'Confirmed: {content}'**
  String hubStoredSummary(Object content);

  /// No description provided for @hubSentBatch.
  ///
  /// In en, this message translates to:
  /// **'{content} sent.'**
  String hubSentBatch(Object content);

  /// No description provided for @hubSavedBatch.
  ///
  /// In en, this message translates to:
  /// **'{content} received.'**
  String hubSavedBatch(Object content);

  /// No description provided for @hubBatchAck.
  ///
  /// In en, this message translates to:
  /// **'All items confirmed stored.'**
  String get hubBatchAck;

  /// No description provided for @hubBatchReceipt.
  ///
  /// In en, this message translates to:
  /// **'All items confirmed saved.'**
  String get hubBatchReceipt;

  /// No description provided for @hubIncomingPending.
  ///
  /// In en, this message translates to:
  /// **'Receipt unconfirmed'**
  String get hubIncomingPending;

  /// No description provided for @hubOutgoingAck.
  ///
  /// In en, this message translates to:
  /// **'Sent and confirmed: {content}'**
  String hubOutgoingAck(Object content);

  /// No description provided for @pViewProgress.
  ///
  /// In en, this message translates to:
  /// **'Understand your progress.'**
  String get pViewProgress;

  /// No description provided for @pViewFirst.
  ///
  /// In en, this message translates to:
  /// **'Start building your history.'**
  String get pViewFirst;

  /// No description provided for @pViewOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get pViewOverview;

  /// No description provided for @pViewFitness.
  ///
  /// In en, this message translates to:
  /// **'Physical'**
  String get pViewFitness;

  /// No description provided for @pViewMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get pViewMonth;

  /// No description provided for @pViewDistance.
  ///
  /// In en, this message translates to:
  /// **'Measured distance'**
  String get pViewDistance;

  /// No description provided for @pViewEligible.
  ///
  /// In en, this message translates to:
  /// **'Activities with eligible GPS'**
  String get pViewEligible;

  /// No description provided for @pViewSourcesLink.
  ///
  /// In en, this message translates to:
  /// **'View sources and coverage'**
  String get pViewSourcesLink;

  /// No description provided for @pViewImport.
  ///
  /// In en, this message translates to:
  /// **'Measurements will appear once you import an activity.'**
  String get pViewImport;

  /// No description provided for @pViewEmpty.
  ///
  /// In en, this message translates to:
  /// **'No activity in the selected period'**
  String get pViewEmpty;

  /// No description provided for @pViewConfirmed.
  ///
  /// In en, this message translates to:
  /// **'No confirmed activity in this period.'**
  String get pViewConfirmed;

  /// No description provided for @pViewConfirmedPhysical.
  ///
  /// In en, this message translates to:
  /// **'No confirmed activity in the selected period.'**
  String get pViewConfirmedPhysical;

  /// No description provided for @pViewLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading period data…'**
  String get pViewLoading;

  /// No description provided for @pViewReadError.
  ///
  /// In en, this message translates to:
  /// **'Data temporarily unavailable. Try again after reloading.'**
  String get pViewReadError;

  /// No description provided for @pViewOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline · data saved on phone'**
  String get pViewOffline;

  /// No description provided for @pViewRefreshing.
  ///
  /// In en, this message translates to:
  /// **'Updating · last available data'**
  String get pViewRefreshing;

  /// No description provided for @pViewOneSource.
  ///
  /// In en, this message translates to:
  /// **'Aggregate distance unavailable.'**
  String get pViewOneSource;

  /// No description provided for @pViewNoGps.
  ///
  /// In en, this message translates to:
  /// **'Activities are recorded, but distance is unavailable.'**
  String get pViewNoGps;

  /// No description provided for @pViewPartialGps.
  ///
  /// In en, this message translates to:
  /// **'Some activities lack eligible GPS. The full total cannot be confirmed.'**
  String get pViewPartialGps;

  /// No description provided for @pViewPartialActivities.
  ///
  /// In en, this message translates to:
  /// **'Activity data partially available'**
  String get pViewPartialActivities;

  /// No description provided for @pViewProfessional.
  ///
  /// In en, this message translates to:
  /// **'Professional activity'**
  String get pViewProfessional;

  /// No description provided for @pViewPreparation.
  ///
  /// In en, this message translates to:
  /// **'Physical preparation'**
  String get pViewPreparation;

  /// No description provided for @pViewTime.
  ///
  /// In en, this message translates to:
  /// **'Measured time'**
  String get pViewTime;

  /// No description provided for @pViewFrequency.
  ///
  /// In en, this message translates to:
  /// **'Activities / week'**
  String get pViewFrequency;

  /// No description provided for @pViewWeek.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get pViewWeek;

  /// No description provided for @pViewPhysical.
  ///
  /// In en, this message translates to:
  /// **'Physical indicators'**
  String get pViewPhysical;

  /// No description provided for @pViewEligibleSessions.
  ///
  /// In en, this message translates to:
  /// **'· eligible sessions'**
  String get pViewEligibleSessions;

  /// No description provided for @pViewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'· unavailable'**
  String get pViewUnavailable;

  /// No description provided for @pViewPartial.
  ///
  /// In en, this message translates to:
  /// **'· partial coverage'**
  String get pViewPartial;

  /// No description provided for @pViewFirstPhysical.
  ///
  /// In en, this message translates to:
  /// **'No eligible measurements yet.'**
  String get pViewFirstPhysical;

  /// No description provided for @pViewNoPhysicalGps.
  ///
  /// In en, this message translates to:
  /// **'Distance is missing. Other measurements are still available.'**
  String get pViewNoPhysicalGps;

  /// No description provided for @pViewNoEligible.
  ///
  /// In en, this message translates to:
  /// **'No eligible physical measurements.'**
  String get pViewNoEligible;

  /// No description provided for @pViewPhysicalLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading measurements…'**
  String get pViewPhysicalLoading;

  /// No description provided for @pViewPhysicalError.
  ///
  /// In en, this message translates to:
  /// **'Measurements cannot be read at the moment.'**
  String get pViewPhysicalError;

  /// No description provided for @pViewPhysicalOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline · saved measurements'**
  String get pViewPhysicalOffline;

  /// No description provided for @pViewMatches.
  ///
  /// In en, this message translates to:
  /// **'Recorded matches'**
  String get pViewMatches;

  /// No description provided for @pViewEvents.
  ///
  /// In en, this message translates to:
  /// **'Recorded events'**
  String get pViewEvents;

  /// No description provided for @pViewCautions.
  ///
  /// In en, this message translates to:
  /// **'Cautions'**
  String get pViewCautions;

  /// No description provided for @pViewSendOffs.
  ///
  /// In en, this message translates to:
  /// **'Send-offs'**
  String get pViewSendOffs;

  /// No description provided for @pViewDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Recorded activity does not measure officiating quality.'**
  String get pViewDisclaimer;

  /// No description provided for @pViewNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches recorded in the selected period.'**
  String get pViewNoMatches;

  /// No description provided for @pViewNoEvents.
  ///
  /// In en, this message translates to:
  /// **'Event totals cannot be confirmed.'**
  String get pViewNoEvents;

  /// No description provided for @pViewAssistant.
  ///
  /// In en, this message translates to:
  /// **'Events are shown only when received.'**
  String get pViewAssistant;

  /// No description provided for @pViewMatchError.
  ///
  /// In en, this message translates to:
  /// **'Data cannot be checked right now.'**
  String get pViewMatchError;

  /// No description provided for @pViewMatchOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline · saved reports'**
  String get pViewMatchOffline;

  /// No description provided for @pViewIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Some results have yet to be validated.'**
  String get pViewIncomplete;

  /// No description provided for @pViewReports.
  ///
  /// In en, this message translates to:
  /// **'Match reports'**
  String get pViewReports;

  /// No description provided for @pViewReportHint.
  ///
  /// In en, this message translates to:
  /// **'Analyse events'**
  String get pViewReportHint;

  /// No description provided for @pViewCoverageHint.
  ///
  /// In en, this message translates to:
  /// **'Understand what the numbers include'**
  String get pViewCoverageHint;

  /// No description provided for @pViewCompare.
  ///
  /// In en, this message translates to:
  /// **'Analyse comparable sessions'**
  String get pViewCompare;

  /// No description provided for @pViewHistory.
  ///
  /// In en, this message translates to:
  /// **'Activity history'**
  String get pViewHistory;

  /// No description provided for @pViewHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'See recorded sessions'**
  String get pViewHistoryHint;

  /// No description provided for @pViewSources.
  ///
  /// In en, this message translates to:
  /// **'Sources and methodology'**
  String get pViewSources;

  /// No description provided for @pViewOrigin.
  ///
  /// In en, this message translates to:
  /// **'Data sources'**
  String get pViewOrigin;

  /// No description provided for @pViewSourceHeader.
  ///
  /// In en, this message translates to:
  /// **'Sources & methodology'**
  String get pViewSourceHeader;

  /// No description provided for @pViewCoverageInfo.
  ///
  /// In en, this message translates to:
  /// **'See which sources and measurements are available for the selected period.'**
  String get pViewCoverageInfo;

  /// No description provided for @pViewProvenance.
  ///
  /// In en, this message translates to:
  /// **'Metric sources'**
  String get pViewProvenance;

  /// No description provided for @pViewGpsAvailable.
  ///
  /// In en, this message translates to:
  /// **'GPS · eligible measurements only'**
  String get pViewGpsAvailable;

  /// No description provided for @pViewGpsNone.
  ///
  /// In en, this message translates to:
  /// **'GPS · no eligible measurements'**
  String get pViewGpsNone;

  /// No description provided for @pViewGpsPartial.
  ///
  /// In en, this message translates to:
  /// **'GPS · partial coverage'**
  String get pViewGpsPartial;

  /// No description provided for @pViewGpsEmpty.
  ///
  /// In en, this message translates to:
  /// **'GPS · no data'**
  String get pViewGpsEmpty;

  /// No description provided for @pViewHeartAvailable.
  ///
  /// In en, this message translates to:
  /// **'Heart sensor · eligible intervals'**
  String get pViewHeartAvailable;

  /// No description provided for @pViewHeartNone.
  ///
  /// In en, this message translates to:
  /// **'Heart sensor · unavailable'**
  String get pViewHeartNone;

  /// No description provided for @pViewHeartPartial.
  ///
  /// In en, this message translates to:
  /// **'Heart sensor · partial coverage'**
  String get pViewHeartPartial;

  /// No description provided for @pViewHeartEmpty.
  ///
  /// In en, this message translates to:
  /// **'Heart sensor · no data'**
  String get pViewHeartEmpty;

  /// No description provided for @pViewClock.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get pViewClock;

  /// No description provided for @pViewDuration.
  ///
  /// In en, this message translates to:
  /// **'Measured duration, separate from planned duration'**
  String get pViewDuration;

  /// No description provided for @pViewDurationNone.
  ///
  /// In en, this message translates to:
  /// **'Measured duration unavailable'**
  String get pViewDurationNone;

  /// No description provided for @pViewDurationEmpty.
  ///
  /// In en, this message translates to:
  /// **'Measured duration · no data'**
  String get pViewDurationEmpty;

  /// No description provided for @pViewMemory.
  ///
  /// In en, this message translates to:
  /// **'Accepted records from Match Memory'**
  String get pViewMemory;

  /// No description provided for @pViewMemoryWatch.
  ///
  /// In en, this message translates to:
  /// **'Events recorded on the watch'**
  String get pViewMemoryWatch;

  /// No description provided for @pViewMemoryPartial.
  ///
  /// In en, this message translates to:
  /// **'Match Memory · incomplete validation'**
  String get pViewMemoryPartial;

  /// No description provided for @pViewMemoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Match Memory · no data'**
  String get pViewMemoryEmpty;

  /// No description provided for @pViewLimits.
  ///
  /// In en, this message translates to:
  /// **'Limits of interpretation'**
  String get pViewLimits;

  /// No description provided for @pViewLimitDetail.
  ///
  /// In en, this message translates to:
  /// **'A missing measurement does not mean zero. Caution counts do not measure referee quality. We do not calculate fitness or professional scores without a validated method.'**
  String get pViewLimitDetail;

  /// No description provided for @pViewConcept.
  ///
  /// In en, this message translates to:
  /// **'Performance Insight · Concept'**
  String get pViewConcept;

  /// No description provided for @pViewEffort.
  ///
  /// In en, this message translates to:
  /// **'Understand your effort.'**
  String get pViewEffort;

  /// No description provided for @pViewProposal.
  ///
  /// In en, this message translates to:
  /// **'Proposed AI-assisted analysis with your explicit consent.'**
  String get pViewProposal;

  /// No description provided for @pViewExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore the AI concept'**
  String get pViewExplore;

  /// No description provided for @pViewAiHeader.
  ///
  /// In en, this message translates to:
  /// **'AI analysis — concept'**
  String get pViewAiHeader;

  /// No description provided for @pViewAiStatus.
  ///
  /// In en, this message translates to:
  /// **'AI concept · not implemented'**
  String get pViewAiStatus;

  /// No description provided for @pViewInsight.
  ///
  /// In en, this message translates to:
  /// **'Performance Insight'**
  String get pViewInsight;

  /// No description provided for @pViewAiBrand.
  ///
  /// In en, this message translates to:
  /// **'FORREF / AI'**
  String get pViewAiBrand;

  /// No description provided for @pViewAiTitle.
  ///
  /// In en, this message translates to:
  /// **'Understand your performance.'**
  String get pViewAiTitle;

  /// No description provided for @pViewAiHint.
  ///
  /// In en, this message translates to:
  /// **'Explain measured effort and identify possible improvements.'**
  String get pViewAiHint;

  /// No description provided for @pViewControl.
  ///
  /// In en, this message translates to:
  /// **'You control your data.'**
  String get pViewControl;

  /// No description provided for @pViewSharing.
  ///
  /// In en, this message translates to:
  /// **'In the proposed product, you can explicitly choose to share eligible metrics for analysis.'**
  String get pViewSharing;

  /// No description provided for @pViewDemo.
  ///
  /// In en, this message translates to:
  /// **'Demo consent to share metrics'**
  String get pViewDemo;

  /// No description provided for @pViewSimulate.
  ///
  /// In en, this message translates to:
  /// **'Simulate consent'**
  String get pViewSimulate;

  /// No description provided for @pViewPrivacy.
  ///
  /// In en, this message translates to:
  /// **'This prototype sends no data to ChatGPT or any other service and generates no real recommendations.'**
  String get pViewPrivacy;

  /// No description provided for @pViewInsufficient.
  ///
  /// In en, this message translates to:
  /// **'No eligible metrics for analysis yet. No information is sent.'**
  String get pViewInsufficient;

  /// No description provided for @pViewWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Demo consent withdrawn. No information is sent.'**
  String get pViewWithdrawn;

  /// No description provided for @mViewAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get mViewAll;

  /// No description provided for @mViewScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get mViewScheduled;

  /// No description provided for @mViewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your professional register.'**
  String get mViewSubtitle;

  /// No description provided for @mViewRegister.
  ///
  /// In en, this message translates to:
  /// **'Match register'**
  String get mViewRegister;

  /// No description provided for @mViewSingle.
  ///
  /// In en, this message translates to:
  /// **'match'**
  String get mViewSingle;

  /// No description provided for @mViewNone.
  ///
  /// In en, this message translates to:
  /// **'No matches yet'**
  String get mViewNone;

  /// No description provided for @mViewNoneInfo.
  ///
  /// In en, this message translates to:
  /// **'Prepare your first match to create a local record.'**
  String get mViewNoneInfo;

  /// No description provided for @mViewNoNext.
  ///
  /// In en, this message translates to:
  /// **'No scheduled matches'**
  String get mViewNoNext;

  /// No description provided for @mViewNoNextInfo.
  ///
  /// In en, this message translates to:
  /// **'Set up a new match or check your history.'**
  String get mViewNoNextInfo;

  /// No description provided for @mViewNoFinal.
  ///
  /// In en, this message translates to:
  /// **'No finished matches'**
  String get mViewNoFinal;

  /// No description provided for @mViewNoFinalInfo.
  ///
  /// In en, this message translates to:
  /// **'Reports appear once results arrive from the watch.'**
  String get mViewNoFinalInfo;

  /// No description provided for @mViewLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading register'**
  String get mViewLoading;

  /// No description provided for @mViewLoadingInfo.
  ///
  /// In en, this message translates to:
  /// **'Reading local data.'**
  String get mViewLoadingInfo;

  /// No description provided for @mViewOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline · local data available'**
  String get mViewOffline;

  /// No description provided for @mViewError.
  ///
  /// In en, this message translates to:
  /// **'Register unavailable'**
  String get mViewError;

  /// No description provided for @mViewErrorInfo.
  ///
  /// In en, this message translates to:
  /// **'Local data cannot be verified. Matches may still exist.'**
  String get mViewErrorInfo;

  /// No description provided for @mViewPlanned.
  ///
  /// In en, this message translates to:
  /// **'Scheduled · not sent'**
  String get mViewPlanned;

  /// No description provided for @mViewOnWatch.
  ///
  /// In en, this message translates to:
  /// **'On watch · confirmed'**
  String get mViewOnWatch;

  /// No description provided for @mViewWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for watch results'**
  String get mViewWaiting;

  /// No description provided for @mViewApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved report'**
  String get mViewApproved;

  /// No description provided for @mViewSetup.
  ///
  /// In en, this message translates to:
  /// **'Match preparation'**
  String get mViewSetup;

  /// No description provided for @mViewIdentity.
  ///
  /// In en, this message translates to:
  /// **'Match identity'**
  String get mViewIdentity;

  /// No description provided for @mViewDraft.
  ///
  /// In en, this message translates to:
  /// **'Local draft'**
  String get mViewDraft;

  /// No description provided for @mViewPrompt.
  ///
  /// In en, this message translates to:
  /// **'Select teams to build the match sheet.'**
  String get mViewPrompt;

  /// No description provided for @mViewDifferent.
  ///
  /// In en, this message translates to:
  /// **'Select two different teams.'**
  String get mViewDifferent;

  /// No description provided for @mViewRequired.
  ///
  /// In en, this message translates to:
  /// **'Complete required fields'**
  String get mViewRequired;

  /// No description provided for @mViewReady.
  ///
  /// In en, this message translates to:
  /// **'Ready to save locally.'**
  String get mViewReady;

  /// No description provided for @mViewSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving'**
  String get mViewSaving;

  /// No description provided for @mViewInProgress.
  ///
  /// In en, this message translates to:
  /// **'Saving the match sheet.'**
  String get mViewInProgress;

  /// No description provided for @mViewSave.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get mViewSave;

  /// No description provided for @mViewNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Save not confirmed'**
  String get mViewNotSaved;

  /// No description provided for @mViewFailure.
  ///
  /// In en, this message translates to:
  /// **'Save failed. Your entries remain in the draft.'**
  String get mViewFailure;

  /// No description provided for @mViewRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry save'**
  String get mViewRetry;

  /// No description provided for @mViewUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Unsaved changes'**
  String get mViewUnsaved;

  /// No description provided for @mViewUnsavedHint.
  ///
  /// In en, this message translates to:
  /// **'Keep editing your draft or revert to the saved version.'**
  String get mViewUnsavedHint;

  /// No description provided for @mViewContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue editing'**
  String get mViewContinue;

  /// No description provided for @mViewDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get mViewDiscard;

  /// No description provided for @mViewFixture.
  ///
  /// In en, this message translates to:
  /// **'Match information'**
  String get mViewFixture;

  /// No description provided for @mViewWhen.
  ///
  /// In en, this message translates to:
  /// **'Date and time'**
  String get mViewWhen;

  /// No description provided for @mViewSelectDate.
  ///
  /// In en, this message translates to:
  /// **'Select date and time'**
  String get mViewSelectDate;

  /// No description provided for @mViewCompetition.
  ///
  /// In en, this message translates to:
  /// **'Competition'**
  String get mViewCompetition;

  /// No description provided for @mViewMissing.
  ///
  /// In en, this message translates to:
  /// **'Not filled in'**
  String get mViewMissing;

  /// No description provided for @mViewGround.
  ///
  /// In en, this message translates to:
  /// **'Ground'**
  String get mViewGround;

  /// No description provided for @mViewOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get mViewOptional;

  /// No description provided for @mViewConfig.
  ///
  /// In en, this message translates to:
  /// **'Match configuration'**
  String get mViewConfig;

  /// No description provided for @mViewGameRules.
  ///
  /// In en, this message translates to:
  /// **'Match rules'**
  String get mViewGameRules;

  /// No description provided for @mViewHalfShort.
  ///
  /// In en, this message translates to:
  /// **'min / half'**
  String get mViewHalfShort;

  /// No description provided for @mViewNoExtra.
  ///
  /// In en, this message translates to:
  /// **'No extra time'**
  String get mViewNoExtra;

  /// No description provided for @mViewTeam.
  ///
  /// In en, this message translates to:
  /// **'Referee team'**
  String get mViewTeam;

  /// No description provided for @mViewMain.
  ///
  /// In en, this message translates to:
  /// **'Referee'**
  String get mViewMain;

  /// No description provided for @mViewRosters.
  ///
  /// In en, this message translates to:
  /// **'Team squads'**
  String get mViewRosters;

  /// No description provided for @mViewParticipants.
  ///
  /// In en, this message translates to:
  /// **'participants'**
  String get mViewParticipants;

  /// No description provided for @mViewPerson.
  ///
  /// In en, this message translates to:
  /// **'person'**
  String get mViewPerson;

  /// No description provided for @mViewPeople.
  ///
  /// In en, this message translates to:
  /// **'people'**
  String get mViewPeople;

  /// No description provided for @mViewLocal.
  ///
  /// In en, this message translates to:
  /// **'Saving does not automatically send data to the watch.'**
  String get mViewLocal;

  /// No description provided for @mViewSelect.
  ///
  /// In en, this message translates to:
  /// **'Select team'**
  String get mViewSelect;

  /// No description provided for @mViewTeams.
  ///
  /// In en, this message translates to:
  /// **'Teams'**
  String get mViewTeams;

  /// No description provided for @mViewSearch.
  ///
  /// In en, this message translates to:
  /// **'Search library'**
  String get mViewSearch;

  /// No description provided for @mViewHint.
  ///
  /// In en, this message translates to:
  /// **'Name or abbreviation'**
  String get mViewHint;

  /// No description provided for @mViewNoTeam.
  ///
  /// In en, this message translates to:
  /// **'No teams found'**
  String get mViewNoTeam;

  /// No description provided for @mViewSearchAgain.
  ///
  /// In en, this message translates to:
  /// **'Check the name or add a new team.'**
  String get mViewSearchAgain;

  /// No description provided for @mViewOpponent.
  ///
  /// In en, this message translates to:
  /// **'The opposing team must be different.'**
  String get mViewOpponent;

  /// No description provided for @mViewSelected.
  ///
  /// In en, this message translates to:
  /// **'Team already selected'**
  String get mViewSelected;

  /// No description provided for @mViewNewTeam.
  ///
  /// In en, this message translates to:
  /// **'Add team'**
  String get mViewNewTeam;

  /// No description provided for @mViewName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get mViewName;

  /// No description provided for @mViewCode.
  ///
  /// In en, this message translates to:
  /// **'Abbreviation (3 characters)'**
  String get mViewCode;

  /// No description provided for @mViewColor.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get mViewColor;

  /// No description provided for @mViewAddSelect.
  ///
  /// In en, this message translates to:
  /// **'Add and select'**
  String get mViewAddSelect;

  /// No description provided for @mViewDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get mViewDate;

  /// No description provided for @mViewTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get mViewTime;

  /// No description provided for @mViewExample.
  ///
  /// In en, this message translates to:
  /// **'E.g. Fourth Division'**
  String get mViewExample;

  /// No description provided for @mViewPlace.
  ///
  /// In en, this message translates to:
  /// **'Ground / location (optional)'**
  String get mViewPlace;

  /// No description provided for @mViewRetain.
  ///
  /// In en, this message translates to:
  /// **'These details are kept in the match draft.'**
  String get mViewRetain;

  /// No description provided for @mViewApply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get mViewApply;

  /// No description provided for @mViewCheckDate.
  ///
  /// In en, this message translates to:
  /// **'Check details'**
  String get mViewCheckDate;

  /// No description provided for @mViewInvalidDate.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid date and time before applying.'**
  String get mViewInvalidDate;

  /// No description provided for @mViewRules.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get mViewRules;

  /// No description provided for @mViewDuration.
  ///
  /// In en, this message translates to:
  /// **'Planned duration'**
  String get mViewDuration;

  /// No description provided for @mViewExplanation.
  ///
  /// In en, this message translates to:
  /// **'Two halves. Additional time is managed on the watch.'**
  String get mViewExplanation;

  /// No description provided for @mViewHalf.
  ///
  /// In en, this message translates to:
  /// **'Half length (min)'**
  String get mViewHalf;

  /// No description provided for @mViewExtra.
  ///
  /// In en, this message translates to:
  /// **'Extra time'**
  String get mViewExtra;

  /// No description provided for @mViewExtraInfo.
  ///
  /// In en, this message translates to:
  /// **'Two extra periods, if required.'**
  String get mViewExtraInfo;

  /// No description provided for @mViewPenalties.
  ///
  /// In en, this message translates to:
  /// **'Penalty shoot-out'**
  String get mViewPenalties;

  /// No description provided for @mViewPenaltiesInfo.
  ///
  /// In en, this message translates to:
  /// **'According to competition rules.'**
  String get mViewPenaltiesInfo;

  /// No description provided for @mViewCheck.
  ///
  /// In en, this message translates to:
  /// **'Confirm the applicable competition rules.'**
  String get mViewCheck;

  /// No description provided for @mViewInvalidHalf.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid half duration.'**
  String get mViewInvalidHalf;

  /// No description provided for @mViewCheckRules.
  ///
  /// In en, this message translates to:
  /// **'Check rules'**
  String get mViewCheckRules;

  /// No description provided for @mViewCrew.
  ///
  /// In en, this message translates to:
  /// **'Crew'**
  String get mViewCrew;

  /// No description provided for @mViewRole.
  ///
  /// In en, this message translates to:
  /// **'Your role'**
  String get mViewRole;

  /// No description provided for @mViewAuthority.
  ///
  /// In en, this message translates to:
  /// **'Display identity does not confer match authority.'**
  String get mViewAuthority;

  /// No description provided for @mViewSquads.
  ///
  /// In en, this message translates to:
  /// **'Squads'**
  String get mViewSquads;

  /// No description provided for @mViewOfficials.
  ///
  /// In en, this message translates to:
  /// **'Officials'**
  String get mViewOfficials;

  /// No description provided for @mViewHosts.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get mViewHosts;

  /// No description provided for @mViewGuests.
  ///
  /// In en, this message translates to:
  /// **'Away'**
  String get mViewGuests;

  /// No description provided for @mViewPlayers.
  ///
  /// In en, this message translates to:
  /// **'Participants · optional'**
  String get mViewPlayers;

  /// No description provided for @mViewStaff.
  ///
  /// In en, this message translates to:
  /// **'Technical staff · optional'**
  String get mViewStaff;

  /// No description provided for @mViewNoPlayers.
  ///
  /// In en, this message translates to:
  /// **'No players added.'**
  String get mViewNoPlayers;

  /// No description provided for @mViewNoStaff.
  ///
  /// In en, this message translates to:
  /// **'No officials added.'**
  String get mViewNoStaff;

  /// No description provided for @mViewAddPlayer.
  ///
  /// In en, this message translates to:
  /// **'Add participant'**
  String get mViewAddPlayer;

  /// No description provided for @mViewPlayer.
  ///
  /// In en, this message translates to:
  /// **'Participant'**
  String get mViewPlayer;

  /// No description provided for @mViewNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get mViewNumber;

  /// No description provided for @mViewOptionalName.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get mViewOptionalName;

  /// No description provided for @mViewStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get mViewStatus;

  /// No description provided for @mViewOfficial.
  ///
  /// In en, this message translates to:
  /// **'Official'**
  String get mViewOfficial;

  /// No description provided for @mViewJob.
  ///
  /// In en, this message translates to:
  /// **'Role'**
  String get mViewJob;

  /// No description provided for @mViewAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get mViewAdd;

  /// No description provided for @mViewSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved locally'**
  String get mViewSaved;

  /// No description provided for @mViewSheet.
  ///
  /// In en, this message translates to:
  /// **'Match sheet'**
  String get mViewSheet;

  /// No description provided for @mViewMinutes.
  ///
  /// In en, this message translates to:
  /// **'minutes / half'**
  String get mViewMinutes;

  /// No description provided for @mViewPlan.
  ///
  /// In en, this message translates to:
  /// **'Training plan'**
  String get mViewPlan;

  /// No description provided for @mViewInfo.
  ///
  /// In en, this message translates to:
  /// **'Saved information'**
  String get mViewInfo;

  /// No description provided for @mViewNoGround.
  ///
  /// In en, this message translates to:
  /// **'No ground entered'**
  String get mViewNoGround;

  /// No description provided for @mViewSend.
  ///
  /// In en, this message translates to:
  /// **'Send to watch'**
  String get mViewSend;

  /// No description provided for @mViewResend.
  ///
  /// In en, this message translates to:
  /// **'Resend to watch'**
  String get mViewResend;

  /// No description provided for @mViewStored.
  ///
  /// In en, this message translates to:
  /// **'Stored on watch'**
  String get mViewStored;

  /// No description provided for @mViewAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available on watch'**
  String get mViewAvailable;

  /// No description provided for @mViewSending.
  ///
  /// In en, this message translates to:
  /// **'Transferring'**
  String get mViewSending;

  /// No description provided for @mViewSendingButton.
  ///
  /// In en, this message translates to:
  /// **'Transferring…'**
  String get mViewSendingButton;

  /// No description provided for @mViewDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Watch unavailable'**
  String get mViewDisconnected;

  /// No description provided for @mViewConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect watch'**
  String get mViewConnect;

  /// No description provided for @mViewInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Transfer interrupted'**
  String get mViewInterrupted;

  /// No description provided for @mViewRetrySend.
  ///
  /// In en, this message translates to:
  /// **'Retry transfer'**
  String get mViewRetrySend;

  /// No description provided for @mViewUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Unconfirmed status'**
  String get mViewUnconfirmed;

  /// No description provided for @mViewCheckSend.
  ///
  /// In en, this message translates to:
  /// **'Check transfer status'**
  String get mViewCheckSend;

  /// No description provided for @mViewCheckTransfer.
  ///
  /// In en, this message translates to:
  /// **'Check transfer'**
  String get mViewCheckTransfer;

  /// No description provided for @mViewDifferentVersions.
  ///
  /// In en, this message translates to:
  /// **'Different versions'**
  String get mViewDifferentVersions;

  /// No description provided for @mViewUpdate.
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get mViewUpdate;

  /// No description provided for @mViewPrevious.
  ///
  /// In en, this message translates to:
  /// **'The watch retains the previously confirmed version.'**
  String get mViewPrevious;

  /// No description provided for @mViewSync.
  ///
  /// In en, this message translates to:
  /// **'Sync version'**
  String get mViewSync;

  /// No description provided for @mViewMatchStatus.
  ///
  /// In en, this message translates to:
  /// **'Match status'**
  String get mViewMatchStatus;

  /// No description provided for @mViewLastKnown.
  ///
  /// In en, this message translates to:
  /// **'Last known status'**
  String get mViewLastKnown;

  /// No description provided for @mViewReceived.
  ///
  /// In en, this message translates to:
  /// **'Received from watch'**
  String get mViewReceived;

  /// No description provided for @mViewPlaying.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get mViewPlaying;

  /// No description provided for @mViewBreak.
  ///
  /// In en, this message translates to:
  /// **'Half-time'**
  String get mViewBreak;

  /// No description provided for @mViewSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get mViewSuspended;

  /// No description provided for @mViewEnded.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get mViewEnded;

  /// No description provided for @mViewOld.
  ///
  /// In en, this message translates to:
  /// **'Historical information. It may no longer be current.'**
  String get mViewOld;

  /// No description provided for @mViewSnapshot.
  ///
  /// In en, this message translates to:
  /// **'Last reported value. This clock is not live.'**
  String get mViewSnapshot;

  /// No description provided for @mViewWatchOnly.
  ///
  /// In en, this message translates to:
  /// **'Official refereeing stays on the watch. The phone shows received data only.'**
  String get mViewWatchOnly;

  /// No description provided for @mViewBack.
  ///
  /// In en, this message translates to:
  /// **'Back to details'**
  String get mViewBack;

  /// No description provided for @mViewPending.
  ///
  /// In en, this message translates to:
  /// **'Official results have not arrived yet.'**
  String get mViewPending;

  /// No description provided for @mViewUnknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown status'**
  String get mViewUnknown;

  /// No description provided for @mViewNoStatus.
  ///
  /// In en, this message translates to:
  /// **'No verified status'**
  String get mViewNoStatus;

  /// No description provided for @mViewUnknownHint.
  ///
  /// In en, this message translates to:
  /// **'The current match status cannot be inferred.'**
  String get mViewUnknownHint;

  /// No description provided for @mViewReceiving.
  ///
  /// In en, this message translates to:
  /// **'Receiving results'**
  String get mViewReceiving;

  /// No description provided for @mViewMemory.
  ///
  /// In en, this message translates to:
  /// **'Report available after Match Memory validation.'**
  String get mViewMemory;

  /// No description provided for @mViewNotValidated.
  ///
  /// In en, this message translates to:
  /// **'Results have not yet been validated.'**
  String get mViewNotValidated;

  /// No description provided for @mViewRetrySync.
  ///
  /// In en, this message translates to:
  /// **'Retry sync'**
  String get mViewRetrySync;

  /// No description provided for @mViewConflict.
  ///
  /// In en, this message translates to:
  /// **'Unverified data'**
  String get mViewConflict;

  /// No description provided for @mViewVerify.
  ///
  /// In en, this message translates to:
  /// **'Identity or data integrity must be checked.'**
  String get mViewVerify;

  /// No description provided for @mViewDetails.
  ///
  /// In en, this message translates to:
  /// **'View sync details'**
  String get mViewDetails;

  /// No description provided for @mViewReport.
  ///
  /// In en, this message translates to:
  /// **'Match report'**
  String get mViewReport;

  /// No description provided for @mViewPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial data'**
  String get mViewPartial;

  /// No description provided for @mViewIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete report'**
  String get mViewIncomplete;

  /// No description provided for @mViewNoGuess.
  ///
  /// In en, this message translates to:
  /// **'Missing scores and events cannot be inferred. Review is blocked.'**
  String get mViewNoGuess;

  /// No description provided for @mViewCheckSync.
  ///
  /// In en, this message translates to:
  /// **'Check sync'**
  String get mViewCheckSync;

  /// No description provided for @mViewDraftReport.
  ///
  /// In en, this message translates to:
  /// **'Draft for review'**
  String get mViewDraftReport;

  /// No description provided for @mViewSigned.
  ///
  /// In en, this message translates to:
  /// **'Approved by referee'**
  String get mViewSigned;

  /// No description provided for @mViewTimeline.
  ///
  /// In en, this message translates to:
  /// **'Match timeline'**
  String get mViewTimeline;

  /// No description provided for @mViewEvents.
  ///
  /// In en, this message translates to:
  /// **'Received events'**
  String get mViewEvents;

  /// No description provided for @mViewGoals.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get mViewGoals;

  /// No description provided for @mViewSubs.
  ///
  /// In en, this message translates to:
  /// **'Substitutions'**
  String get mViewSubs;

  /// No description provided for @mViewNoneHere.
  ///
  /// In en, this message translates to:
  /// **'No events in this category'**
  String get mViewNoneHere;

  /// No description provided for @mViewNoneVerified.
  ///
  /// In en, this message translates to:
  /// **'Received data confirms zero events.'**
  String get mViewNoneVerified;

  /// No description provided for @mViewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Events unavailable'**
  String get mViewUnavailable;

  /// No description provided for @mViewNotZero.
  ///
  /// In en, this message translates to:
  /// **'The number of events cannot be verified. This does not mean zero.'**
  String get mViewNotZero;

  /// No description provided for @mViewAnonymous.
  ///
  /// In en, this message translates to:
  /// **'Unconfirmed identity'**
  String get mViewAnonymous;

  /// No description provided for @mViewNo.
  ///
  /// In en, this message translates to:
  /// **'No.'**
  String get mViewNo;

  /// No description provided for @mViewPhysical.
  ///
  /// In en, this message translates to:
  /// **'Physical effort'**
  String get mViewPhysical;

  /// No description provided for @mViewMeasured.
  ///
  /// In en, this message translates to:
  /// **'Recorded on watch'**
  String get mViewMeasured;

  /// No description provided for @mViewNoMeasures.
  ///
  /// In en, this message translates to:
  /// **'Measurements unavailable'**
  String get mViewNoMeasures;

  /// No description provided for @mViewNoGps.
  ///
  /// In en, this message translates to:
  /// **'Heart rate available · GPS ineligible'**
  String get mViewNoGps;

  /// No description provided for @mViewDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get mViewDistance;

  /// No description provided for @mViewPulse.
  ///
  /// In en, this message translates to:
  /// **'Average HR'**
  String get mViewPulse;

  /// No description provided for @mViewMeasuredTime.
  ///
  /// In en, this message translates to:
  /// **'Measured time'**
  String get mViewMeasuredTime;

  /// No description provided for @mViewAnalysis.
  ///
  /// In en, this message translates to:
  /// **'Physical analysis'**
  String get mViewAnalysis;

  /// No description provided for @mViewPerformance.
  ///
  /// In en, this message translates to:
  /// **'Open Performance'**
  String get mViewPerformance;

  /// No description provided for @mViewSources.
  ///
  /// In en, this message translates to:
  /// **'Sources and coverage'**
  String get mViewSources;

  /// No description provided for @mViewPreviewAction.
  ///
  /// In en, this message translates to:
  /// **'Preview report'**
  String get mViewPreviewAction;

  /// No description provided for @mViewReview.
  ///
  /// In en, this message translates to:
  /// **'Report review'**
  String get mViewReview;

  /// No description provided for @mViewSummary.
  ///
  /// In en, this message translates to:
  /// **'Match summary'**
  String get mViewSummary;

  /// No description provided for @mViewRead.
  ///
  /// In en, this message translates to:
  /// **'Read the report and add your notes. Official events cannot be rewritten here.'**
  String get mViewRead;

  /// No description provided for @mViewData.
  ///
  /// In en, this message translates to:
  /// **'Data available'**
  String get mViewData;

  /// No description provided for @mViewValidate.
  ///
  /// In en, this message translates to:
  /// **'Check data before approval.'**
  String get mViewValidate;

  /// No description provided for @mViewNotes.
  ///
  /// In en, this message translates to:
  /// **'Add personal notes…'**
  String get mViewNotes;

  /// No description provided for @mViewNext.
  ///
  /// In en, this message translates to:
  /// **'Continue to approval'**
  String get mViewNext;

  /// No description provided for @mViewBlocked.
  ///
  /// In en, this message translates to:
  /// **'Data integrity unconfirmed'**
  String get mViewBlocked;

  /// No description provided for @mViewBlockedInfo.
  ///
  /// In en, this message translates to:
  /// **'Events cannot be validated yet.'**
  String get mViewBlockedInfo;

  /// No description provided for @mViewNoApproval.
  ///
  /// In en, this message translates to:
  /// **'Approval unavailable'**
  String get mViewNoApproval;

  /// No description provided for @mViewApproval.
  ///
  /// In en, this message translates to:
  /// **'Approval'**
  String get mViewApproval;

  /// No description provided for @mViewApproveTitle.
  ///
  /// In en, this message translates to:
  /// **'Report approval'**
  String get mViewApproveTitle;

  /// No description provided for @mViewFinal.
  ///
  /// In en, this message translates to:
  /// **'Final review'**
  String get mViewFinal;

  /// No description provided for @mViewConfirm.
  ///
  /// In en, this message translates to:
  /// **'Referee confirmation'**
  String get mViewConfirm;

  /// No description provided for @mViewRule.
  ///
  /// In en, this message translates to:
  /// **'Approval applies to the reviewed report version. It is not certification by the organiser.'**
  String get mViewRule;

  /// No description provided for @mViewNoNotes.
  ///
  /// In en, this message translates to:
  /// **'No notes added.'**
  String get mViewNoNotes;

  /// No description provided for @mViewAllowed.
  ///
  /// In en, this message translates to:
  /// **'Approval is permitted once data is verified.'**
  String get mViewAllowed;

  /// No description provided for @mViewEligible.
  ///
  /// In en, this message translates to:
  /// **'The data required for review is available.'**
  String get mViewEligible;

  /// No description provided for @mViewApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve report'**
  String get mViewApprove;

  /// No description provided for @mViewApproving.
  ///
  /// In en, this message translates to:
  /// **'Saving approval.'**
  String get mViewApproving;

  /// No description provided for @mViewProgress.
  ///
  /// In en, this message translates to:
  /// **'Saving approval…'**
  String get mViewProgress;

  /// No description provided for @mViewNotApproved.
  ///
  /// In en, this message translates to:
  /// **'Approval was not saved. The report remains unapproved.'**
  String get mViewNotApproved;

  /// No description provided for @mViewRetryApproval.
  ///
  /// In en, this message translates to:
  /// **'Retry approval'**
  String get mViewRetryApproval;

  /// No description provided for @mViewPreviewReport.
  ///
  /// In en, this message translates to:
  /// **'Report preview'**
  String get mViewPreviewReport;

  /// No description provided for @mViewPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get mViewPreview;

  /// No description provided for @mViewObservations.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get mViewObservations;

  /// No description provided for @mViewDraftOnly.
  ///
  /// In en, this message translates to:
  /// **'Draft — not approved by the referee.'**
  String get mViewDraftOnly;

  /// No description provided for @mViewPrint.
  ///
  /// In en, this message translates to:
  /// **'Print preview'**
  String get mViewPrint;

  /// No description provided for @mViewPrintInfo.
  ///
  /// In en, this message translates to:
  /// **'Check the report before export.'**
  String get mViewPrintInfo;

  /// No description provided for @mViewExporting.
  ///
  /// In en, this message translates to:
  /// **'Preparing export…'**
  String get mViewExporting;

  /// No description provided for @mViewExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export could not be confirmed.'**
  String get mViewExportFailed;

  /// No description provided for @mViewInternal.
  ///
  /// In en, this message translates to:
  /// **'Internal approval · no external certification'**
  String get mViewInternal;

  /// No description provided for @mViewReportApproved.
  ///
  /// In en, this message translates to:
  /// **'Report approved by referee.'**
  String get mViewReportApproved;

  /// No description provided for @mViewOnePlayer.
  ///
  /// In en, this message translates to:
  /// **'participant'**
  String get mViewOnePlayer;

  /// No description provided for @mViewNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get mViewNoResults;

  /// No description provided for @mViewReviewed.
  ///
  /// In en, this message translates to:
  /// **'Finished · review report'**
  String get mViewReviewed;

  /// No description provided for @mViewStoredInfo.
  ///
  /// In en, this message translates to:
  /// **'Watch storage acknowledgement received.'**
  String get mViewStoredInfo;

  /// No description provided for @mViewCaution.
  ///
  /// In en, this message translates to:
  /// **'Caution'**
  String get mViewCaution;

  /// No description provided for @mViewRed.
  ///
  /// In en, this message translates to:
  /// **'Sending-off'**
  String get mViewRed;

  /// No description provided for @mViewSub.
  ///
  /// In en, this message translates to:
  /// **'Substitution'**
  String get mViewSub;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ro'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ro':
      return AppLocalizationsRo();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
