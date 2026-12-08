// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Romanian Moldavian Moldovan (`ro`).
class AppLocalizationsRo extends AppLocalizations {
  AppLocalizationsRo([String locale = 'ro']) : super(locale);

  @override
  String get appTitle => 'Ref App';

  @override
  String get matchesTitle => 'Meciuri';

  @override
  String get newMatch => 'Meci nou';

  @override
  String get emptyMatches => 'Niciun meci';

  @override
  String get settings => 'Setări';

  @override
  String get today => 'Azi';

  @override
  String get yesterday => 'Ieri';

  @override
  String get older => 'Mai vechi';

  @override
  String get statusSetup => 'Pregătire';

  @override
  String get statusReady => 'Gata';

  @override
  String get statusLive => 'Live';

  @override
  String get statusPaused => 'Pauză';

  @override
  String get statusHalfTime => 'Pauză de jumătate';

  @override
  String get statusExtraTime => 'Prelungiri';

  @override
  String get statusFullTime => 'Final';

  @override
  String get statusCompleted => 'Încheiat';

  @override
  String get homeFallback => 'ACASĂ';

  @override
  String get awayFallback => 'DEPLASARE';

  @override
  String get setupTitle => 'Pregătire meci';

  @override
  String get homeTeam => 'Echipa gazdă';

  @override
  String get awayTeam => 'Echipa oaspete';

  @override
  String get date => 'Dată';

  @override
  String get competition => 'Competiție';

  @override
  String get venue => 'Stadion';

  @override
  String get halfLength => 'Durata reprizei (minute)';

  @override
  String get competitionFormatTitle => 'Format competiție';

  @override
  String get competitionFormatNoExtraTime =>
      'Standard — fără perioade suplimentare de joc';

  @override
  String get competitionFormatExtraTimeMayApply =>
      'Prelungiri sau format cupe — posibil';

  @override
  String get penaltyShootOutAfterMatchEnd =>
      'Lovituri de departajare după final (dacă e cazul)';

  @override
  String get crewReferee => 'Arbitru';

  @override
  String get crewAr1 => 'Asistent 1';

  @override
  String get crewAr2 => 'Asistent 2';

  @override
  String get crewFourth => 'Al 4-lea oficial';

  @override
  String get squadHome => 'Lot gazde';

  @override
  String get squadAway => 'Lot oaspeți';

  @override
  String get addPlayer => 'Adaugă jucător';

  @override
  String get playerNumber => 'Număr';

  @override
  String get playerName => 'Nume';

  @override
  String get liveMatch => 'Meci live';

  @override
  String get awaitingWatch => 'Evenimentele de joc se înregistrează pe ceas.';

  @override
  String get watchRehearsalReceived => 'Simulare primită de pe ceas';

  @override
  String get kickOff => 'Start';

  @override
  String get matchStarted => 'Meci început';

  @override
  String get kickOffNotSaved => 'Startul nu a fost salvat';

  @override
  String get periodStartIncomplete => 'Startul reprizei este incomplet';

  @override
  String get completePeriodStart => 'Finalizează startul reprizei';

  @override
  String get periodStartNotSaved => 'Startul reprizei nu a fost salvat';

  @override
  String get continuityExact => 'Continuitate exactă';

  @override
  String get continuityBounded => 'Continuitate mărginită';

  @override
  String get elapsedUnavailable => 'Timpul nu este disponibil';

  @override
  String get suspendMatch => 'Suspendă meciul';

  @override
  String get matchSuspended => 'Meci suspendat';

  @override
  String get suspensionOngoing => 'Suspendare în curs';

  @override
  String get suspensionNotSaved => 'Suspendarea nu a fost salvată';

  @override
  String get resumeMatch => 'Reia meciul';

  @override
  String get resumeNotSaved => 'Reluarea nu a fost salvată';

  @override
  String get endPeriod => 'Încheie repriza';

  @override
  String get endMatch => 'Încheie meciul';

  @override
  String get matchEndedTerminal => 'Meci încheiat';

  @override
  String get matchEndNotSaved => 'Încheierea meciului nu a fost salvată';

  @override
  String get terminalBlockedAdditionalPlayingPhase =>
      'Este necesară o perioadă suplimentară de joc înainte de încheiere';

  @override
  String get terminalBlockedPhaseDispositionUnresolved =>
      'Formatul competiției este nerezolvat — încheierea normală nu este disponibilă';

  @override
  String get terminalBlockedActivePeriod =>
      'O perioadă de joc este încă activă';

  @override
  String get terminalBlockedOpenSuspension =>
      'Suspendarea formală este încă deschisă';

  @override
  String get terminalBlockedAbandoned => 'Meciul a fost abandonat';

  @override
  String get terminalBlockedAlreadyEnded => 'Meciul s-a încheiat deja';

  @override
  String get terminalBlockedAmbiguousLineage =>
      'Linia temporală a reprizelor este ambiguă';

  @override
  String get terminalBlockedNoCompletedPlayingPhase =>
      'Nicio perioadă de joc nu a fost încheiată';

  @override
  String periodEnded(int index) {
    return 'Repriza $index — încheiată';
  }

  @override
  String get periodEndNotSaved => 'Încheierea reprizei nu a fost salvată';

  @override
  String get interval => 'Pauză';

  @override
  String periodEndedInterval(int index) {
    return 'Repriza $index — încheiată';
  }

  @override
  String get noActivePlayingPeriod => 'Nicio perioadă activă de joc';

  @override
  String get startPeriod2 => 'Începe repriza 2';

  @override
  String activePeriodIndex(int index) {
    return 'Repriza $index';
  }

  @override
  String get pause => 'Pauză';

  @override
  String get resume => 'Reluare';

  @override
  String get halfTime => 'Pauză de jumătate';

  @override
  String get startSecondHalf => 'Start repriza 2';

  @override
  String get extraTime => 'Prelungiri';

  @override
  String get fullTime => 'Final';

  @override
  String get summary => 'Sumar';

  @override
  String get undo => 'Anulează';

  @override
  String get goal => 'Gol';

  @override
  String get yellow => 'Galben';

  @override
  String get red => 'Roșu';

  @override
  String get sub => 'Schimbare';

  @override
  String get injury => 'Accidentare';

  @override
  String get unknown => 'Necunoscut';

  @override
  String get freeNumber => 'Număr tricou';

  @override
  String get playerOut => 'Iese';

  @override
  String get playerIn => 'Intră';

  @override
  String get back => 'Înapoi';

  @override
  String get addedTime => 'Timp adițional';

  @override
  String get finishMatch => 'Închide meciul';

  @override
  String get finishAnyway => 'Închide oricum';

  @override
  String get reviewEvents => 'Vezi evenimentele';

  @override
  String get addEvent => 'Adaugă eveniment';

  @override
  String get backToMatch => 'Înapoi la meci';

  @override
  String get incomplete => 'Incomplet';

  @override
  String get language => 'Limbă';

  @override
  String get english => 'Engleză';

  @override
  String get romanian => 'Română';

  @override
  String get period1h => '1R';

  @override
  String get period2h => '2R';

  @override
  String get periodEt1 => 'PR1';

  @override
  String get periodEt2 => 'PR2';

  @override
  String get editEvent => 'Editează';

  @override
  String get nudgeMinus => '−30 s';

  @override
  String get nudgePlus => '+30 s';

  @override
  String get ownGoal => 'Autogol';

  @override
  String get finishIncompleteBody =>
      'Există evenimente incomplete. Închizi oricum?';

  @override
  String scoreLine(String home, int homeScore, int awayScore, String away) {
    return '$home $homeScore — $awayScore $away';
  }

  @override
  String get watchActivationGate => 'Test de activare';

  @override
  String get watchActivationGateClosed =>
      'Închis. Atinge pentru a scrie poarta de depanare.';

  @override
  String get watchActivationGateOpen =>
      'Controlat. Poarta de depanare s-a citit înapoi.';

  @override
  String get watchActivationGateUnverified =>
      'Poarta de depanare nu s-a citit înapoi.';

  @override
  String get watchProvisionTitle => 'Provizionare ceas';

  @override
  String get watchProvisionInstallation => 'UUID instalare ceas';

  @override
  String get watchProvisionPrepare => 'Pregătește și ascultă';

  @override
  String get watchProvisionListen => 'Ascultă';

  @override
  String get watchProvisionInspect => 'Inspectează provizionarea';

  @override
  String get watchProvisionCancel => 'Anulează pregătirea';

  @override
  String get watchProvisionEnroll => 'Înscrie martorul';

  @override
  String get watchProvisionReadEnroll => 'Citește înscrierea';

  @override
  String get watchProvisionNoMatch => 'Niciun meci salvat selectat';

  @override
  String get watchProvisionUnavailable => 'Puntea de depanare nu e disponibilă';

  @override
  String get watchPairConnect => 'Conectează ceasul';

  @override
  String get watchDocumentOffer => 'Oferă documentul meciului';

  @override
  String get watchDocumentChoose =>
      'Selectează mai jos un meci salvat pentru a oferi configurația.';

  @override
  String get watchDocumentOffered =>
      'Oferta este deschisă timp de cinci minute. O găsești în Documente meci pe ceas.';

  @override
  String get watchDocumentAssociation =>
      'Este necesară o asociere vizuală verificată.';

  @override
  String get watchDocumentCapacity =>
      'Sunt deja trei oferte deschise. Încearcă din nou după ce expiră una.';

  @override
  String get watchDocumentRecipient =>
      'Acest document a fost emis pentru alt ceas.';

  @override
  String get watchDocumentUnavailable =>
      'Acest meci nu poate fi oferit ca document de meci.';

  @override
  String get watchVisualOpen => 'Alege Asociază telefonul pe ceas.';

  @override
  String get watchVisualQuestion => 'Este același cod afișat pe ceas?';

  @override
  String get watchVisualYes => 'Da, conectează.';

  @override
  String get watchVisualNo => 'Nu, anulează.';

  @override
  String get watchVisualSaving =>
      'Se așteaptă confirmarea salvării asocierii pe ceas.';

  @override
  String get watchVisualPaired => 'Asociere vizuală verificată.';

  @override
  String get watchVisualNotAssociated => 'Nicio asociere activă cu ceasul.';

  @override
  String get watchVisualEvidenceUncertain =>
      'Asocierea cu ceasul nu poate fi verificată.';

  @override
  String get watchVisualVerifyConnection => 'Verifică conexiunea';

  @override
  String get watchVisualVerifyOnWatch => 'Alege Verifică conexiunea pe ceas.';

  @override
  String get watchVisualConnectionChecked =>
      'Confirmarea de la ceas a fost primită.';

  @override
  String get watchVisualUnpair => 'Dezasociază ceasul';

  @override
  String get watchVisualUnpairExplanation =>
      'Revoci conexiunea cu acest ceas? Meciurile și dispozitivele desemnate pentru înregistrare nu se vor modifica.';

  @override
  String get watchVisualRevoked => 'Conexiunea cu ceasul a fost revocată.';

  @override
  String get watchVisualRecover => 'Recuperează asocierea';

  @override
  String get watchVisualRecoverExplanation =>
      'Începe o nouă verificare vizuală. Dovezile asocierii anterioare sunt păstrate, iar meciurile nu se modifică.';

  @override
  String get watchVisualVerify => 'Verifică vizual acest ceas';

  @override
  String get watchVisualLegacy =>
      'Asocierea existentă este păstrată. Confirm-o vizual pentru actualizare.';

  @override
  String get watchVisualReplace => 'Înlocuiește ceasul asociat';

  @override
  String get watchVisualReplaceExplanation =>
      'Se schimbă doar ceasul asociat. Ceasul autorizat pentru meciurile deja emise nu se schimbă.';

  @override
  String get watchVisualExpired =>
      'Asocierea a expirat. Începe o sesiune nouă.';

  @override
  String get watchVisualCancelled => 'Asociere anulată.';

  @override
  String get watchVisualStorage =>
      'Dovada asocierii nu a putut fi verificată. Nicio asociere nouă nu a fost confirmată.';

  @override
  String get watchPairHint => 'Apoi confirmă asocierea pe ceas.';

  @override
  String get watchPairWaiting =>
      'Așteaptă ceasul. Deschide Provizionare și atinge Confirmă.';

  @override
  String watchPairVerified(String installation) {
    return 'Conectat și verificat. Ceas $installation. Meciul anterior nu a fost schimbat.';
  }

  @override
  String watchPairReplay(String installation) {
    return 'Conectat și verificat. Ceasul $installation era deja asociat.';
  }

  @override
  String watchPairWriterKept(String stored, String request) {
    return 'Ceasul stocat $stored a rămas. Acest ceas $request nu a fost preluat.';
  }

  @override
  String get watchTransferSend => 'Trimite către ceas';

  @override
  String get watchTransferHint =>
      'Alege un meci salvat, apoi trimite-l către ceasul asociat.';

  @override
  String get watchTransferWaiting =>
      'Așteaptă ca ceasul să verifice acest meci.';

  @override
  String watchTransferVerified(String home, String away, int minutes) {
    return 'Configurație verificată. $home – $away, $minutes min. Neactivat.';
  }

  @override
  String watchTransferReplay(String home, String away, int minutes) {
    return 'Configurație verificată. $home – $away, $minutes min, era deja salvat.';
  }

  @override
  String watchTransferKept(String detail) {
    return 'Ceasul stocat a rămas ($detail).';
  }

  @override
  String get watchTransferUnpaired =>
      'Asociază ceasul înainte să trimiți un meci.';

  @override
  String get watchTransferFixture =>
      'Acest meci este o înregistrare de asociere. Alege un meci salvat.';

  @override
  String get watchTransferStarted => 'Acest meci a început deja.';

  @override
  String get watchTransferConflict => 'Configurația stocată a rămas.';

  @override
  String watchTransferFailed(String reason) {
    return 'Transferul s-a oprit ($reason). Scriitorul stocat nu a fost schimbat.';
  }

  @override
  String get watchLinkPaired =>
      'Asociat. Ceasul rămâne asociat când ieși din Setări.';

  @override
  String get watchLinkOffline => 'Deconectat. Ceasul asociat a rămas.';

  @override
  String get watchLinkReconnecting => 'Se reconectează.';

  @override
  String get watchLinkReady => 'Gata de sincronizare.';

  @override
  String get watchSyncNotSynced => 'Nesincronizat.';

  @override
  String get watchSyncWaiting => 'Așteaptă ceasul.';

  @override
  String get watchSyncSyncing => 'Se sincronizează.';

  @override
  String watchSyncVerified(String home, String away, int minutes) {
    return 'Verificat pe ceas. $home – $away, $minutes min. Neactivat.';
  }

  @override
  String get watchSyncRetry => 'Reîncearcă. Meciul stocat a rămas.';

  @override
  String watchPairFailed(String reason) {
    return 'Asocierea s-a oprit ($reason). Scriitorul stocat nu a fost schimbat.';
  }

  @override
  String clockWithAdded(String clock, int minutes) {
    return '$clock +$minutes';
  }

  @override
  String get trainingTitle => 'Antrenament';

  @override
  String get trainingNew => 'Plan nou';

  @override
  String get trainingTemplate => 'Intervale de 30 de minute';

  @override
  String get trainingEmpty => 'Niciun plan de antrenament';

  @override
  String get trainingHistory => 'Istoric antrenament';

  @override
  String get trainingPlanName => 'Numele planului';

  @override
  String get trainingActivityName => 'Activitate';

  @override
  String get trainingWarmup => 'Încălzire';

  @override
  String get trainingWork => 'Efort';

  @override
  String get trainingRecovery => 'Refacere';

  @override
  String get trainingCooldown => 'Revenire';

  @override
  String get trainingRepeat => 'Repetă';

  @override
  String get trainingMinutes => 'Minute';

  @override
  String get trainingSeconds => 'Secunde';

  @override
  String get trainingRepetitions => 'Repetări';

  @override
  String get trainingInstruction => 'Indicație';

  @override
  String get trainingAddBlock => 'Adaugă bloc';

  @override
  String get trainingAddActivity => 'Adaugă activitate';

  @override
  String trainingPlanned(String clock) {
    return 'Planificat $clock';
  }

  @override
  String get trainingSave => 'Salvează';

  @override
  String get trainingSend => 'Trimite către ceas';

  @override
  String get trainingStored => 'Salvat pe ceas';

  @override
  String get trainingWaiting =>
      'Deschide Antrenament pe ceas. Acest ecran confirmă când planul este salvat.';

  @override
  String get trainingNotPaired => 'Asociază ceasul înainte să trimiți un plan.';

  @override
  String get trainingNotSaved => 'Nesalvat';

  @override
  String get trainingOnPhone => 'Pe acest telefon';

  @override
  String get trainingHistoryEmpty => 'Niciun rezultat de antrenament';

  @override
  String get trainingCompleted => 'Complet';

  @override
  String get trainingEndedEarly => 'Încheiat devreme';

  @override
  String trainingRecorded(String clock) {
    return 'Înregistrat $clock';
  }

  @override
  String trainingBlocks(int done, int total) {
    return 'Blocuri $done din $total';
  }

  @override
  String trainingRepetitionsDone(int done, int total) {
    return 'Repetări $done din $total';
  }

  @override
  String get trainingSnapshot =>
      'Rezultatul păstrează planul care a fost executat.';

  @override
  String get trainingHeartUnavailable => 'Puls indisponibil';

  @override
  String trainingHeartSummary(int max, int avg) {
    return 'Puls maxim $max bpm, medie $avg bpm';
  }

  @override
  String get trainingRouteUnavailable => 'Traseu GPS indisponibil';

  @override
  String trainingTrackStored(int count) {
    return 'Traseu stocat, $count puncte';
  }

  @override
  String trainingTrackPartial(int count) {
    return 'Traseu stocat, $count puncte. Traseul este parțial.';
  }

  @override
  String get trainingDistanceUnavailable => 'Distanță indisponibilă';

  @override
  String trainingDistanceSummary(String km) {
    return 'Distanță $km km';
  }

  @override
  String get trainingSpeedUnavailable => 'Viteză indisponibilă';

  @override
  String trainingSpeedSummary(String speed) {
    return 'Viteză maximă $speed km/h';
  }

  @override
  String get trainingRemove => 'Elimină';

  @override
  String get trainingManual => 'Avans manual';

  @override
  String get trainingUncertain =>
      'Sesiunea nu poate fi afișată. Înregistrarea stocată este nesigură.';

  @override
  String trainingSyncedCompleted(String name, String clock) {
    return '$name a fost completat și sincronizat. Înregistrat $clock.';
  }

  @override
  String trainingSyncedEarly(String name, String clock) {
    return '$name a fost încheiat devreme și sincronizat. Înregistrat $clock.';
  }

  @override
  String get trainingSyncedFromWatch => 'Sincronizat de pe ceas';

  @override
  String get matchDetails => 'Detalii meci';

  @override
  String get upcomingMatches => 'Meciuri viitoare';

  @override
  String get recordedMatches => 'Meciuri înregistrate';

  @override
  String get searchMatches => 'Caută echipe, competiții sau terenuri';

  @override
  String get noMatchingFixtures => 'Niciun meci nu corespunde filtrelor';

  @override
  String get allMatches => 'Toate meciurile';

  @override
  String get dataUnavailable => 'Indisponibil';

  @override
  String get dataUncertain => 'Datele nu au putut fi verificate';

  @override
  String get matchLoadError => 'Informațiile meciului nu au putut fi încărcate';

  @override
  String get matchNotFound => 'Meciul nu a fost găsit';

  @override
  String get retryAction => 'Reîncearcă';

  @override
  String get matchFixture => 'Programarea meciului';

  @override
  String get matchKickoffTime => 'Ora programată';

  @override
  String get matchAbbreviation => 'Abreviere';

  @override
  String get matchPrimaryKit => 'Primul echipament';

  @override
  String get matchSecondaryKit => 'Al doilea echipament';

  @override
  String get matchColourHex => 'Culoare (RRGGBB)';

  @override
  String get matchRuleset => 'Regulament';

  @override
  String get matchExtraTimeRequired => 'Prelungiri obligatorii';

  @override
  String get matchExtraTimeLength => 'Durata unei reprize de prelungiri (minute)';

  @override
  String get matchExtraTimeLocal => 'Durata prelungirilor este stocată pe telefon. Documentul actual pentru ceas include durata regulamentară.';

  @override
  String get matchUnknownFormat => 'Decizia privind prelungirile este neclară';

  @override
  String get matchUnknownRules => 'Regulament indisponibil sau neacceptat';

  @override
  String get matchCrew => 'Brigadă de arbitri';

  @override
  String get matchMyRole => 'Rolul meu';

  @override
  String get matchSelectMyself => 'Selectează-mă pe mine';

  @override
  String get matchProfileName => 'Numele de profil';

  @override
  String get matchTeamLibrary => 'Biblioteca de echipe';

  @override
  String get matchUseLibraryTeam => 'Selectează echipa din bibliotecă';

  @override
  String get matchSaveLibraryTeam => 'Salvează echipa în bibliotecă';

  @override
  String get matchLibrarySaved => 'Echipa a fost salvată în bibliotecă';

  @override
  String get matchLibraryEmpty => 'Nu există echipe salvate';

  @override
  String get matchLibraryPlayer => 'Selectează jucător din bibliotecă';

  @override
  String get matchLibraryOfficial => 'Selectează oficial din bibliotecă';

  @override
  String get matchLibraryNoEntries => 'Nu există înregistrări în bibliotecă';

  @override
  String get matchTeamOfficials => 'Oficialii echipelor';

  @override
  String get matchAddOfficial => 'Adaugă oficial';

  @override
  String get matchOfficialRole => 'Rolul oficialului';

  @override
  String get matchStarter => 'Titular';

  @override
  String get matchSubstitute => 'Rezervă';

  @override
  String get matchUnspecified => 'Nespecificat';

  @override
  String get matchOptionalNotSupplied => 'Nefurnizat';

  @override
  String get matchSaveDraft => 'Salvează ciorna';

  @override
  String get matchSave => 'Salvează meciul';

  @override
  String get matchEdit => 'Editează meciul';

  @override
  String get matchDraft => 'Ciornă';

  @override
  String get matchPrepared => 'Pregătit local';

  @override
  String get matchPreparation => 'Pregătire';

  @override
  String get matchLocked => 'Editarea este închisă pentru acest meci';

  @override
  String get matchPrepareForWatch => 'Pregătește pentru ceas';

  @override
  String get matchWatchTransfer => 'Transfer către ceas';

  @override
  String get matchWatchUnconfirmed => 'Stocarea pe ceas nu este confirmată';

  @override
  String get matchWatchIssued => 'Document emis · stocare pe ceas neconfirmată';

  @override
  String get matchWatchOffered => 'Ofertat ceasului · stocare neconfirmată';

  @override
  String get matchWatchLegacyReceipt => 'Confirmarea configurației de pe ceas a fost înregistrată (sistem vechi)';

  @override
  String get matchWatchUnavailable => 'Oferta către ceas este indisponibilă';

  @override
  String get matchWatchSaveFirst => 'Salvează un meci valid înainte de a-l pregăti pentru ceas';

  @override
  String get matchValidTeam => 'Introdu un nume de echipă de maximum 80 de caractere';

  @override
  String get matchDifferentTeams => 'Alege două echipe diferite';

  @override
  String get matchValidDuration => 'Introdu o durată pozitivă în minute întregi';

  @override
  String get matchValidColour => 'Introdu o culoare hexazecimală de șase cifre';

  @override
  String get matchDuplicateNumber => 'Acest număr de tricou există deja în lot';

  @override
  String get matchValidNumber => 'Introdu un număr de tricou între 1 și 99';

  @override
  String get matchPlayerRequired => 'Introdu un nume sau un număr de tricou';

  @override
  String get matchOfficialRequired => 'Introdu numele și rolul oficialului';

  @override
  String get matchDuplicateOfficial => 'Acest oficial există deja la echipă';

  @override
  String get matchSaveFailed => 'Modificările nu au putut fi salvate';

  @override
  String get matchOverview => 'Prezentare';

  @override
  String get matchEvents => 'Evenimente';

  @override
  String get matchStatistics => 'Statistici';

  @override
  String get matchPhysical => 'Date fizice';

  @override
  String get matchWarmup => 'Încălzire înainte de meci';

  @override
  String get matchReport => 'Raportul meciului';

  @override
  String get matchFinalScore => 'Scor final din joc';

  @override
  String get matchHalfTimeScore => 'Scor la pauză';

  @override
  String get matchRecordedDuration => 'Durată înregistrată';

  @override
  String get matchConfiguredDuration => 'Durată configurată pe repriză';

  @override
  String get matchResultUnverified => 'Rezultat neverificat';

  @override
  String get matchOfficialRecordsMissing => 'Înregistrările oficiale ale ceasului sunt indisponibile local';

  @override
  String get matchLegacyEvents => 'Evenimente locale istorice';

  @override
  String get matchRehearsalOnly => 'Repetiție primită · rezultate oficiale indisponibile';

  @override
  String get matchCoverage => 'Numerele reflectă înregistrările disponibile. Totalurile complete nu sunt verificate.';

  @override
  String get matchNoEvents => 'Nu există evenimente disponibile';

  @override
  String get matchEventType => 'Categorie de eveniment';

  @override
  String get matchEventTeam => 'Echipa evenimentului';

  @override
  String get matchAllEvents => 'Toate evenimentele';

  @override
  String get matchUncertainMinute => 'Minutul de joc este indisponibil';

  @override
  String get matchSecondCautionDismissal => 'Eliminare după al doilea avertisment';

  @override
  String get matchNoPhysical => 'Nu sunt disponibile date eligibile despre activitatea din meci';

  @override
  String get matchNoWarmup => 'Nicio încălzire sincronizată nu este asociată acestui meci';

  @override
  String get matchLocalOnlyFields => 'Detaliile meciului, culorile, brigada și oficialii sunt stocate pe telefon. Documentul ceasului include echipele, jucătorii, durata regulamentară și regulile acceptate.';

  @override
  String get matchRoleLeft => 'Rol în teren';

  @override
  String get matchSetProfile => 'Setează numele de profil';

  @override
  String get matchClear => 'Șterge valoarea';

  @override
  String get matchWarmupSource => 'Sesiunile de antrenament nu pot fi asociate momentan cu acest meci.';

  @override
  String get matchRecordPeriodStart => 'Repriza a început';

  @override
  String get matchRecordPeriodEnd => 'Repriza s-a încheiat';

  @override
  String get matchRecordAbandoned => 'Meci abandonat';

  @override
  String get matchRecordIncident => 'Incident înregistrat';

  @override
  String get matchExtraTimeResult => 'Rezultat după prelungiri';

  @override
  String get matchShootoutResult => 'Rezultat la loviturile de departajare';

  @override
  String get matchRecordLifecycle => 'Desfășurarea meciului';

  @override
  String get matchRulesEnabled => 'Activată';

  @override
  String get matchRulesDisabled => 'Dezactivată';
}
