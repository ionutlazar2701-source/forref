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
  String get watchRehearsalReceived => 'Meci primit de pe ceas';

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
      'Oferta este valabilă cinci minute. Pornește sincronizarea din ecranul principal al ceasului.';

  @override
  String get watchDocumentAssociation =>
      'Este necesară o asociere vizuală verificată.';

  @override
  String get watchDocumentCapacity =>
      'Sunt trei oferte deschise. Pornește sincronizarea pe ceas sau așteaptă să expire o ofertă.';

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
  String get trainingNew => 'Antrenament nou';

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
  String get trainingSend => 'Pregătește pentru sincronizarea cu ceasul';

  @override
  String get trainingStored => 'Salvat pe ceas';

  @override
  String get trainingWaiting =>
      'Pornește sincronizarea din ecranul principal al ceasului. Stocarea se confirmă aici când ceasul o raportează.';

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
  String get matchWatchStored =>
      'Ceasul a confirmat stocarea configurației acestui meci';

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
  String get matchRehearsalOnly => 'Meci primit de pe ceas';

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

  @override
  String get trainNext => 'Următoarea sesiune';

  @override
  String get trainWeek => 'Săptămâna aceasta';

  @override
  String get trainLatest => 'Ultima sesiune';

  @override
  String get trainPlans => 'Planurile mele';

  @override
  String get trainTemplates => 'Bibliotecă de șabloane';

  @override
  String get trainNoNext => 'Nu există sesiuni de antrenament programate.';

  @override
  String get trainNoRecord => 'Nicio sesiune înregistrată. Activitatea fără o înregistrare pe ceas nu apare aici.';

  @override
  String get trainPlanned => 'Planificat';

  @override
  String get trainRecorded => 'Înregistrat';

  @override
  String get trainUnknownDuration => 'Durata depinde de finalizarea manuală';

  @override
  String get trainSchedule => 'Dată programată';

  @override
  String get trainUnscheduled => 'Fără dată programată';

  @override
  String get trainBuilder => 'Editor de antrenament';

  @override
  String get trainCategory => 'Categorie';

  @override
  String get trainIntervals => 'Intervale';

  @override
  String get trainSpeed => 'Viteză';

  @override
  String get trainEndurance => 'Rezistență';

  @override
  String get trainAgility => 'Agilitate';

  @override
  String get trainRecovery => 'Recuperare';

  @override
  String get trainFitnessTest => 'Test fizic';

  @override
  String get trainAllCategories => 'Toate categoriile';

  @override
  String get trainSearch => 'Caută';

  @override
  String get trainNoResults => 'Niciun rezultat nu corespunde filtrelor.';

  @override
  String get trainLocalError => 'Datele locale de antrenament nu au putut fi citite.';

  @override
  String get trainResume => 'Continuă schița';

  @override
  String get trainDraft => 'Salvează schița';

  @override
  String get trainDraftSaved => 'Schița a fost salvată';

  @override
  String get trainDiscard => 'Renunță la modificări';

  @override
  String get trainContinue => 'Continuă editarea';

  @override
  String get trainUnsaved => 'Salvează schița sau renunță la modificări înainte de a ieși.';

  @override
  String get trainSaveSession => 'Salvează sesiunea';

  @override
  String get trainNameRequired => 'Introdu un nume.';

  @override
  String get trainCategoryRequired => 'Alege o categorie.';

  @override
  String get trainBlocksRequired => 'Adaugă cel puțin un bloc.';

  @override
  String get trainInvalidPlan => 'Structura nu respectă formatul de antrenament acceptat.';

  @override
  String get trainBlockRole => 'Tip de bloc';

  @override
  String get trainGroupName => 'Numele grupului';

  @override
  String get trainCompletion => 'Metodă de finalizare';

  @override
  String get trainTimed => 'Cu cronometru';

  @override
  String get trainDurationInvalid => 'Introdu o durată pozitivă de cel mult 3 ore și secunde între 0 și 59.';

  @override
  String get trainRepeatInvalid => 'Introdu între 2 și 30 de repetări.';

  @override
  String get trainEasyRun => 'Alergare ușoară';

  @override
  String get trainRun => 'Alergare';

  @override
  String get trainSprint => 'Sprint';

  @override
  String get trainWalk => 'Mers';

  @override
  String get trainMobility => 'Mobilitate dinamică';

  @override
  String get trainLateral => 'Deplasare laterală';

  @override
  String get trainBackward => 'Alergare cu spatele';

  @override
  String get trainChangeDirection => 'Schimbare de direcție';

  @override
  String get trainStanding => 'Recuperare în picioare';

  @override
  String get trainStretch => 'Stretching';

  @override
  String get trainCustom => 'Activitate personalizată';

  @override
  String get trainSaveChanges => 'Salvează modificările';

  @override
  String get trainAddGroup => 'Adaugă grup cu repetări';

  @override
  String get trainEdit => 'Editează planul';

  @override
  String get trainDuplicate => 'Duplică planul';

  @override
  String get trainDuplicateBlock => 'Duplică blocul';

  @override
  String get trainMoveUp => 'Mută mai sus';

  @override
  String get trainMoveDown => 'Mută mai jos';

  @override
  String get trainPreview => 'Previzualizarea structurii';

  @override
  String get trainOneRepetition => 'O repetare';

  @override
  String get trainGroupTotal => 'Total grup';

  @override
  String get trainPlanDetails => 'Detaliile planului';

  @override
  String get trainSort => 'Sortează după';

  @override
  String get trainRecent => 'Folosite recent';

  @override
  String get trainAZ => 'Nume A–Z';

  @override
  String get trainDuration => 'Durată';

  @override
  String get trainExecutions => 'Execuții înregistrate';

  @override
  String get trainLastExecution => 'Ultima execuție';

  @override
  String get trainViewExecutions => 'Vezi execuțiile';

  @override
  String get trainViewPlan => 'Vezi planul';

  @override
  String get trainArchive => 'Arhivează planul';

  @override
  String get trainArchived => 'Arhivat';

  @override
  String get trainUseTemplate => 'Folosește șablonul';

  @override
  String get trainTemplateIntervals => 'Pregătire cu intervale';

  @override
  String get trainTemplateIntervalsDesc => 'Șase intervale de alergare cu recuperare prin mers.';

  @override
  String get trainTemplateSprints => 'Sprinturi repetate';

  @override
  String get trainTemplateSprintsDesc => 'Sprinturi scurte cu mers între eforturi.';

  @override
  String get trainTemplateEndurance => 'Rezistență aerobă';

  @override
  String get trainTemplateEnduranceDesc => 'Alergare constantă cu încălzire și revenire ușoară.';

  @override
  String get trainTemplateAgility => 'Schimbare de direcție';

  @override
  String get trainTemplateAgilityDesc => 'Repetă schimbări de direcție cu recuperare în picioare.';

  @override
  String get trainTemplateRecovery => 'Sesiune de recuperare';

  @override
  String get trainTemplateRecoveryDesc => 'Mișcare ușoară cu mers și stretching.';

  @override
  String get trainTemplateFitness => 'Pregătire pentru testul fizic';

  @override
  String get trainTemplateFitnessDesc => 'Exersează alternarea efortului cronometrat cu recuperarea.';

  @override
  String get trainPrepare => 'Pregătește pentru ceas';

  @override
  String get trainPrepareUpdated => 'Pregătește planul actualizat';

  @override
  String get trainReviewCompatibility => 'Verifică compatibilitatea';

  @override
  String get trainCompatible => 'Compatibil cu formatul actual de antrenament al ceasului.';

  @override
  String get trainTooManySteps => 'Formatul de execuție al ceasului acceptă cel mult 400 de activități după extindere. Redu numărul de blocuri sau de repetări.';

  @override
  String get trainTarget => 'Ceas selectat';

  @override
  String get trainPairMissing => 'Nicio asociere verificată cu un ceas.';

  @override
  String get trainExchangeDisabled => 'Transferul antrenamentelor nu este disponibil în această versiune.';

  @override
  String get trainListenerReady => 'Serviciul de pe telefon este disponibil. Conexiunea cu ceasul nu este confirmată.';

  @override
  String get trainListenerOffline => 'Serviciul de pe telefon nu este disponibil.';

  @override
  String get trainReceiptPending => 'În așteptare. Pornește sincronizarea din ecranul principal al ceasului. Stocarea pe ceas nu este confirmată.';

  @override
  String get trainOutdated => 'O versiune anterioară a fost confirmată pe acest ceas.';

  @override
  String get trainOfferChanged => 'Planul s-a modificat. Verifică versiunea curentă înainte de trimitere.';

  @override
  String get trainVersion => 'Versiunea planului';

  @override
  String get trainList => 'Listă';

  @override
  String get trainCalendar => 'Calendar';

  @override
  String get trainDateRange => 'Interval de date';

  @override
  String get trainPrevious => 'Luna anterioară';

  @override
  String get trainNextMonth => 'Luna următoare';

  @override
  String get trainSelectCompare => 'Selectează pentru comparație';

  @override
  String get trainCompare => 'Compară sesiunile';

  @override
  String get trainSelectTwo => 'Selectează două sesiuni înregistrate distincte pentru comparație.';

  @override
  String get trainDetails => 'Detaliile sesiunii';

  @override
  String get trainOverview => 'Prezentare generală';

  @override
  String get trainExecution => 'Execuția antrenamentului';

  @override
  String get trainMovement => 'Analiza deplasării';

  @override
  String get trainRoute => 'Traseu GPS';

  @override
  String get trainHeatmap => 'Densitatea pozițiilor GPS';

  @override
  String get trainRouteScope => 'Această reprezentare folosește pozițiile GPS înregistrate. Golurile rămân vizibile.';

  @override
  String get trainSampledSpeed => 'Viteză medie pe segmentele GPS observate';

  @override
  String get trainSampledDistance => 'Distanță pe segmentele GPS observate';

  @override
  String get trainCoverage => 'Surse și acoperire';

  @override
  String get trainSource => 'Ceas FORREF';

  @override
  String get trainPartial => 'Acoperire parțială a înregistrării';

  @override
  String get trainGpsCoverage => 'Distanța și viteza maximă descriu segmentele GPS acceptate.';

  @override
  String get trainIntervalsAnalysis => 'Analiza intervalelor';

  @override
  String get trainNoIntervals => 'Această înregistrare nu conține intervale de efort sau recuperare.';

  @override
  String get trainHeart => 'Analiza pulsului';

  @override
  String get trainHeartAvg => 'Puls mediu';

  @override
  String get trainHeartMax => 'Puls maxim';

  @override
  String get trainHeartScope => 'Fiecare punct reprezintă o schimbare înregistrată, la timpul scurs de la start.';

  @override
  String get trainUnobserved => 'Neobservat';

  @override
  String get trainRepeatRecorded => 'Repetări înregistrate';

  @override
  String get trainReference => 'Sesiune de referință';

  @override
  String get trainComparison => 'Sesiune comparată';

  @override
  String get trainSameStructure => 'Sesiunile au aceeași structură planificată.';

  @override
  String get trainDifferentStructure => 'Sesiunile au structuri planificate diferite. Diferențele dintre intervale nu sunt disponibile.';

  @override
  String get trainNotComparable => 'Măsurătoare comparabilă indisponibilă';

  @override
  String get trainDifference => 'Diferență';

  @override
  String get trainChangeSession => 'Schimbă sesiunea selectată';

  @override
  String get trainPercentUnavailable => 'Procent indisponibil pentru o valoare de referință zero.';

  @override
  String get trainWarmupAssign => 'Asociază încălzirea cu meciul';

  @override
  String get trainWarmupChange => 'Schimbă încălzirea asociată';

  @override
  String get trainWarmupRemove => 'Elimină asocierea';

  @override
  String get trainWarmupCreate => 'Creează plan de încălzire';

  @override
  String get trainWarmupPrepare => 'Pregătește încălzirea pentru ceas';

  @override
  String get trainWarmupLink => 'Asociază încălzirea înregistrată';

  @override
  String get trainWarmupNoExecution => 'Nicio încălzire înregistrată nu este asociată acestui meci.';

  @override
  String get trainWarmupNoEligible => 'Nicio execuție înregistrată neasociată nu corespunde acestei versiuni a planului.';

  @override
  String get trainWarmupRevision => 'Versiunea asociată diferă de planul curent. Asociază planul actualizat pentru a-l pregăti.';

  @override
  String get trainAssociatedMatch => 'Meci asociat';

  @override
  String get trainConfirm => 'Confirmă';

  @override
  String trainWeekSummary(int count, String duration) {
    return '$count sesiuni înregistrate · $duration înregistrate';
  }

  @override
  String get trainWarmupAssociationHelp => 'Sincronizează ceasul pentru a trimite încălzirea în meniul meciului. Pe ceas, alege ÎNCĂLZIRE. Rezultatul se sincronizează odată cu meciul.';

  @override
  String get trainShowArchived => 'Arată planurile arhivate';

  @override
  String get trainUnknownCategory => 'Categorie indisponibilă';

  @override
  String get trainRouteMap => 'Reprezentare geografică';

  @override
  String get trainDurationChart => 'Durată planificată și înregistrată';

  @override
  String get trainSpeedChart => 'Viteza GPS observată pe intervale de efort';

  @override
  String get trainReferenceSelect => 'Alege sesiunea de referință';

  @override
  String get trainComparisonSelect => 'Alege sesiunea comparată';

  @override
  String get trainDraftRetained => 'Sesiunea a fost salvată. Schița anterioară nu a putut fi eliminată.';

  @override
  String get trainEditBlock => 'Editează blocul';

  @override
  String get trainWatchCapacity => 'Înregistrarea extinsă a planului depășește capacitatea de stocare a ceasului. Redu structura sau numărul de repetări.';

  @override
  String get perfTitle => 'Performanță';

  @override
  String get perfFour => 'Ultimele 4 săptămâni';

  @override
  String get perfEight => 'Ultimele 8 săptămâni';

  @override
  String get perfSeason => 'Sezon';

  @override
  String get perfSeasonDates => 'Stabilește datele sezonului';

  @override
  String get perfSeasonMissing => 'Alege prima și ultima zi a sezonului pentru analiză.';

  @override
  String get perfActivity => 'Activitatea ta';

  @override
  String get perfTimeline => 'Activitate în timp';

  @override
  String get perfTraining => 'Performanță la antrenament';

  @override
  String get perfOfficiating => 'Activitate de arbitraj';

  @override
  String get perfMinutes => 'Minute';

  @override
  String get perfSessions => 'Antrenamente înregistrate';

  @override
  String get perfMatches => 'Meciuri de fotbal înregistrate';

  @override
  String get perfDuration => 'Durata înregistrată a antrenamentelor';

  @override
  String get perfWarmMatches => 'Meciuri cu încălzire înregistrată';

  @override
  String get perfVolume => 'Volum';

  @override
  String get perfDistance => 'Distanță';

  @override
  String get perfSpeed => 'Viteză';

  @override
  String get perfHeart => 'Puls';

  @override
  String get perfEvents => 'Statistici de joc';

  @override
  String get perfPhysical => 'Activitate fizică';

  @override
  String get perfPreparation => 'Pregătire';

  @override
  String get perfOffline => 'Unele înregistrări nu au putut fi citite.';

  @override
  String get perfUndated => 'Unele înregistrări de meci nu pot fi plasate în această perioadă sau verificate.';

  @override
  String get perfNoActivity => 'Nu există activitate înregistrată în această perioadă.';

  @override
  String get perfNoMatches => 'Nicio înregistrare nu corespunde filtrelor.';

  @override
  String get perfUnknown => 'Neclasificat';

  @override
  String get perfCategorySourceMissing => 'Categoriile de antrenament nu au putut fi citite.';

  @override
  String get perfMeanWeek => 'Media minutelor înregistrate pe săptămână';

  @override
  String get perfActiveWeeks => 'Săptămâni cu antrenamente înregistrate';

  @override
  String get perfWeeklyDuration => 'Durata săptămânală a antrenamentelor înregistrate';

  @override
  String get perfWeeklySessions => 'Antrenamente înregistrate pe săptămână';

  @override
  String get perfCategoryVolume => 'Durata înregistrată pe categorii';

  @override
  String get perfTotalDistance => 'Distanța totală eligibilă';

  @override
  String get perfWeeklyDistance => 'Distanța eligibilă pe săptămână';

  @override
  String get perfDistanceSessions => 'Sesiuni cu distanță eligibilă';

  @override
  String get perfPlan => 'Plan de antrenament';

  @override
  String get perfStructure => 'Structură comparabilă';

  @override
  String get perfRevision => 'Versiune';

  @override
  String get perfMeanSpeed => 'Media vitezelor medii pe sesiune';

  @override
  String get perfCombinedSpeed => 'Viteza pentru distanța și timpul eligibile cumulate';

  @override
  String get perfLowSpeed => 'Cea mai mică viteză medie pe sesiune';

  @override
  String get perfHighSpeed => 'Cea mai mare viteză medie pe sesiune';

  @override
  String get perfFirstSpeed => 'Viteza primei sesiuni eligibile';

  @override
  String get perfLastSpeed => 'Viteza ultimei sesiuni eligibile';

  @override
  String get perfDelta => 'Diferența dintre prima și ultima valoare';

  @override
  String get perfPercentDelta => 'Diferența procentuală dintre prima și ultima valoare';

  @override
  String get perfMeanHeart => 'Media pulsului mediu pe sesiune';

  @override
  String get perfLowHeart => 'Cel mai mic puls mediu pe sesiune';

  @override
  String get perfHighHeart => 'Cel mai mare puls mediu pe sesiune';

  @override
  String get perfMaxHeart => 'Pulsul maxim înregistrat';

  @override
  String get perfHeartTrend => 'Pulsul pe sesiune în timp';

  @override
  String get perfSpeedTrend => 'Viteza medie pe sesiune în timp';

  @override
  String get perfPaired => 'Viteza și pulsul pentru aceleași sesiuni';

  @override
  String get perfAllRoles => 'Toate rolurile';

  @override
  String get perfMainRole => 'Arbitru central';

  @override
  String get perfAssistantRole => 'Arbitru asistent';

  @override
  String get perfOtherRole => 'Alt rol înregistrat';

  @override
  String get perfUnknownRole => 'Rol necunoscut';

  @override
  String get perfAllCompetitions => 'Toate competițiile';

  @override
  String get perfUnknownCompetition => 'Competiție necunoscută';

  @override
  String get perfCompetitionCount => 'Competiții înregistrate distincte';

  @override
  String get perfRoleSplit => 'Meciuri pe roluri';

  @override
  String get perfCompetitionSplit => 'Meciuri pe competiții';

  @override
  String get perfPlaying => 'Timp de joc înregistrat eligibil';

  @override
  String get perfMonthly => 'Meciuri înregistrate pe lună';

  @override
  String get perfOtherEvents => 'Alte evenimente';

  @override
  String get perfKnownEvents => 'Evenimente cunoscute și acceptate';

  @override
  String get perfVerifiedEvents => 'Total verificat de evenimente';

  @override
  String get perfMeanEvents => 'Media evenimentelor pe meci eligibil';

  @override
  String get perfEventCoverage => 'Meciuri verificate pentru această categorie';

  @override
  String get perfMeanMatchDistance => 'Distanța medie pe meci eligibil';

  @override
  String get perfMatchSpeed => 'Viteza medie pe meci';

  @override
  String get perfMatchTopSpeed => 'Viteza maximă pe meci';

  @override
  String get perfMatchHeart => 'Pulsul mediu înregistrat în meciuri';

  @override
  String get perfMatchPeak => 'Pulsul maxim înregistrat în meciuri';

  @override
  String get perfWarmDuration => 'Durata încălzirilor înregistrate';

  @override
  String get perfWarmCount => 'Încălziri înregistrate';

  @override
  String get perfWarmAverage => 'Durata medie a încălzirilor înregistrate';

  @override
  String get perfWarmRecent => 'Pregătire recentă';

  @override
  String get perfKnownVsVerified => 'Totalurile de evenimente cunoscute și verificate sunt separate. Acoperirea arată câte meciuri au contribuit cu un total verificat.';

  @override
  String get perfPhysicalMissing => 'Nu s-au primit măsurători compatibile de pe ceas pentru această selecție.';

  @override
  String get perfPlayingMissing => 'Durata exactă a jocului cu dovezi acceptate este indisponibilă. Durata configurată nu contribuie.';

  @override
  String get perfWarmMissing => 'O încălzire fără înregistrare lasă pregătirea necunoscută.';

  @override
  String get perfWarmPolicy => 'Numitorul pentru durata medie a încălzirilor nu a fost aprobat.';

  @override
  String get perfComparison => 'Compară prima și ultima sesiune eligibilă';

  @override
  String get perfIncomplete => 'Întrerupt sau incomplet';

  @override
  String get perfOfficial => 'Memoria oficială a meciului';

  @override
  String get perfArchiveSource => 'Arhiva locală de meciuri';

  @override
  String get perfUnknownDate => 'Dată indisponibilă';

  @override
  String get perfMatchScope => 'Fiecare meci înregistrat se numără o singură dată, după data programată. Înregistrările oficiale au prioritate față de jurnalul ceasului. Meciurile nejucate sunt excluse.';

  @override
  String get perfTrainingScope => 'Numără o singură dată fiecare execuție independentă, după data locală de început. Încălzirile asociate explicit sunt excluse.';

  @override
  String get perfDurationMethod => 'Adună durata activă înregistrată, fără pauzele antrenamentului. Durata planificată nu contribuie.';

  @override
  String get perfWeekMethod => 'Adună durata activă înregistrată. Media săptămânală împarte durata la numărul de zile din interval împărțit la șapte. Graficul începe la prima zi selectată.';

  @override
  String get perfDistanceMethod => 'Prezentarea generală adună distanțele măsurate din sursele selectate, inclusiv cele parțiale. În analiza antrenamentelor, totalul include doar sesiunile în care segmentele GPS acceptate acoperă timpul activ.';

  @override
  String get perfSpeedMethod => 'Folosește viteza GPS medie pe timpul activ eligibil, pentru sesiuni cu același plan și aceeași structură. Media acordă fiecărei sesiuni aceeași pondere.';

  @override
  String get perfCombinedMethod => 'Împarte distanța GPS eligibilă la timpul activ observat corespunzător din sesiunile incluse. Sesiunile mai lungi au pondere mai mare.';

  @override
  String get perfHeartMethod => 'Media folosește valorile agregate de ceas și acordă fiecărei sesiuni eligibile aceeași pondere. Graficul sesiunii arată schimbările cu timp înregistrat, dacă au fost primite. Structura identică nu garantează aceeași acoperire.';

  @override
  String get perfEventsMethod => 'Se folosesc înregistrările oficiale când există. Evenimentele de pe ceas contribuie doar la totalurile înregistrate. Mediile verificate cer confirmare oficială pentru acel tip de eveniment.';

  @override
  String get perfWarmMethod => 'Numără meciurile înregistrate cu o execuție lizibilă asociată. Durata însumează timpul activ al încălzirilor incluse și rămâne separată de timpul de joc.';

  @override
  String get perfCoveredMeaning => 'Acoperirea descrie înregistrările cunoscute din selecție. Nu măsoară activitatea din afara înregistrărilor disponibile sau precizia senzorului.';

  @override
  String get perfMethodology => 'Metodologie';

  @override
  String get perfMethodVersion => 'Metodologia Performanță v1';

  @override
  String get perfRecords => 'Înregistrări';

  @override
  String get perfCoverage => 'Acoperire';

  @override
  String get perfIncluded => 'Inclus';

  @override
  String get perfPartial => 'Parțial';

  @override
  String get perfUnavailable => 'Indisponibil';

  @override
  String get perfPending => 'Verificare în așteptare';

  @override
  String get perfConflict => 'Informații contradictorii';

  @override
  String get perfVerifiedZero => 'Zero verificat';

  @override
  String get perfIncludedOnly => 'Doar înregistrările incluse';

  @override
  String get perfFilterContext => 'Filtre aplicate';

  @override
  String get perfUnits => 'Unități pentru distanță și viteză';

  @override
  String get perfMetricUnits => 'Kilometri și km/h';

  @override
  String get perfImperialUnits => 'Mile și mph';

  @override
  String get perfScope => 'Intervalul selectat';

  @override
  String get perfNoVerification => 'Dovezile de exhaustivitate pentru categorie nu sunt disponibile în această sursă.';

  @override
  String get perfTrendContext => 'Fiecare observație corespunde unei sesiuni înregistrate. Golurile rămân nemăsurate.';

  @override
  String get perfNoWarmupLink => 'Meciul nu are o încălzire asociată care să poată fi citită.';

  @override
  String get perfMatchDurationContext => 'Rolul este afișat împreună cu rezultatul. Comparațiile care depind de timpul de joc necesită dovezi temporale eligibile.';

  @override
  String get perfHeartVariation => 'Variația pulsului mediu pe sesiune';

  @override
  String get perfRequiresPair => 'Sunt necesare cel puțin două sesiuni eligibile.';

  @override
  String get perfSelection => 'Selectează un grup comparabil de execuții.';

  @override
  String get perfRole => 'Rolul arbitrului';

  @override
  String get perfGoals => 'Goluri';

  @override
  String get perfYellow => 'Cartonașe galbene';

  @override
  String get perfRed => 'Cartonașe roșii';

  @override
  String get perfSubstitutions => 'Înlocuiri';

  @override
  String get perfActiveWeekMethod => 'Numără intervalele de șapte zile cu cel puțin o sesiune independentă înregistrată. Ultimul interval poate conține mai puține zile.';

  @override
  String get perfChangeMethod => 'Scade prima valoare eligibilă din ultima. Procentul împarte diferența la prima valoare. Variația procentuală necesită două măsurători eligibile și o referință nenulă.';

  @override
  String get perfCompetitionMethod => 'Numără denumirile distincte disponibile ale competițiilor din meciurile selectate. Competițiile necunoscute rămân vizibile în distribuție.';

  @override
  String get accountTitle => 'Contul meu';

  @override
  String get accountProfile => 'Profilul arbitrului';

  @override
  String get accountSetUp => 'Configurează profilul';

  @override
  String get accountEdit => 'Editează profilul';

  @override
  String get accountLocal => 'Profil local';

  @override
  String get accountLegacy => 'Nume salvat · configurează profilul';

  @override
  String get accountNoProfile => 'Profil neconfigurat';

  @override
  String get accountPersonal => 'Personal';

  @override
  String get accountDevices => 'Dispozitive';

  @override
  String get accountSync => 'Dispozitive și sincronizare';

  @override
  String get accountWatchPrefs => 'Preferințele ceasului';

  @override
  String get accountDataSecurity => 'Date și securitate';

  @override
  String get accountPrivacy => 'Date și confidențialitate';

  @override
  String get accountBackup => 'Copiere și restaurare';

  @override
  String get accountDiagnostics => 'Diagnostic și recuperare';

  @override
  String get accountSupport => 'Ajutor și asistență';

  @override
  String get accountGuide => 'Ghid practic';

  @override
  String get accountAbout => 'Despre FORREF';

  @override
  String get accountAttention => 'Necesită atenție';

  @override
  String get accountLimited => 'Vizibilitate limitată';

  @override
  String get accountRecoveryRequired => 'Recuperare necesară';

  @override
  String get accountUnavailable => 'Indisponibil în această versiune';

  @override
  String get accountReadFailed => 'Informațiile locale nu au putut fi citite.';

  @override
  String get accountSaveFailed => 'Modificările nu au putut fi salvate.';

  @override
  String get accountSaved => 'Salvat pe acest telefon';

  @override
  String get accountFirst => 'Prenume';

  @override
  String get accountLast => 'Nume';

  @override
  String get accountCountry => 'Țară';

  @override
  String get accountAssociation => 'Asociația de arbitri';

  @override
  String get accountRole => 'Rolul principal';

  @override
  String get accountLevel => 'Nivel competițional';

  @override
  String get accountGrassroots => 'De bază';

  @override
  String get accountRegional => 'Regional';

  @override
  String get accountNational => 'Național';

  @override
  String get accountInternational => 'Internațional';

  @override
  String get accountOther => 'Altul';

  @override
  String get accountFourth => 'Al patrulea oficial';

  @override
  String get accountSince => 'Arbitrează din';

  @override
  String get accountInvalidYear => 'Introdu un an valid, până la anul curent.';

  @override
  String get accountRequiredName => 'Introdu un nume.';

  @override
  String get accountNameLength => 'Numele și prenumele pot avea împreună cel mult 80 de caractere.';

  @override
  String get accountLicence => 'Numărul licenței de arbitru';

  @override
  String get accountLicenceGate => 'Numărul licenței necesită o politică aprobată de protecție a datelor.';

  @override
  String get accountSelfDeclared => 'Profilul este declarat de tine și stocat pe acest telefon.';

  @override
  String get accountUnsaved => 'Renunți la modificările nesalvate?';

  @override
  String get accountSaveProfile => 'Salvează profilul';

  @override
  String get accountAppearance => 'Aspect și localizare';

  @override
  String get accountTheme => 'Aspect';

  @override
  String get accountLight => 'Luminos';

  @override
  String get accountDark => 'Întunecat';

  @override
  String get accountSystem => 'Sistem';

  @override
  String get accountTimeFormat => 'Format orar';

  @override
  String get account24 => '24 de ore';

  @override
  String get account12 => '12 ore';

  @override
  String get accountUnits => 'Unități de măsură';

  @override
  String get accountMetric => 'Metric';

  @override
  String get accountImperial => 'Imperial';

  @override
  String get accountPace => 'Ritm';

  @override
  String get accountDuration => 'Durată';

  @override
  String get accountSpeed => 'Viteză medie';

  @override
  String get accountPreview => 'Previzualizare';

  @override
  String get accountEmptyOption => 'Nespecificat';

  @override
  String get accountYourWatch => 'Ceasul tău';

  @override
  String get accountAddDevice => 'Adaugă un dispozitiv';

  @override
  String get accountManageDevice => 'Gestionează dispozitivul';

  @override
  String get accountCapabilities => 'Capabilitățile dispozitivului';

  @override
  String get accountDeviceInfo => 'Informații despre dispozitiv';

  @override
  String get accountRename => 'Redenumește dispozitivul';

  @override
  String get accountNickname => 'Porecla dispozitivului';

  @override
  String get accountRemove => 'Elimină dispozitivul';

  @override
  String get accountRemoveGate => 'Eliminarea necesită dovada că ceasul este inactiv și că nicio înregistrare nu este nerezolvată. Telefonul nu poate verifica ambele stări.';

  @override
  String get accountTarget => 'Instalare asociată';

  @override
  String get accountModel => 'Modelul ceasului';

  @override
  String get accountWatchVersion => 'Versiunea aplicației ceasului';

  @override
  String get accountWatchStorage => 'Spațiu disponibil pe ceas';

  @override
  String get accountAssociationState => 'Asociere';

  @override
  String get accountConnectionState => 'Conexiune curentă';

  @override
  String get accountConnectionUnknown => 'Accesibilitatea curentă a ceasului nu este verificată.';

  @override
  String get accountLastContact => 'Ultima comunicare confirmată';

  @override
  String get accountLastTransfer => 'Ultimul transfer observat';

  @override
  String get accountSend => 'Pregătește pentru ceas';

  @override
  String get accountReceive => 'Rezultate de pe ceas';

  @override
  String get accountTransferHistory => 'Istoricul transferurilor';

  @override
  String get accountOfferPending => 'Oferit · stocare neconfirmată';

  @override
  String get accountPreparedReply => 'Document pregătit pentru ceas · stocare neconfirmată';

  @override
  String get accountSyncGate => 'Schimbul existent cu ceasul este disponibil în versiunile de depanare compatibile.';

  @override
  String get accountRecordSource =>
      'Ține deschise FMobile și Zepp. Pornește sincronizarea din ecranul principal al ceasului pentru a transfera detalii de meci, evenimente, activitate fizică, planuri și rezultate de antrenament.';

  @override
  String get accountTrainingRetention =>
      'Sincronizează din ecranul rezultatului antrenamentului pentru a păstra o copie pe ceas până când alegi Șterge. Sincronizarea din ecranul principal șterge rezultatele pe care le trimite după confirmarea primirii pe telefon.';

  @override
  String get accountNoTransfers => 'Nu există dovezi de transfer pe acest telefon.';

  @override
  String get accountFreshSetup => 'Verifică cele cinci caractere de pe ceas și confirmă doar dacă se potrivesc cu cele de pe telefon.';

  @override
  String get accountDeviceWarning => 'Asocierea stabilește identitatea dispozitivului. Execuția oficială și capabilitățile fizice necesită dovezi separate.';

  @override
  String get accountNotEstablished => 'Nestabilit';

  @override
  String get accountSupported => 'Compatibil';

  @override
  String get accountIndependentTime => 'Cronometrare independentă a meciului';

  @override
  String get accountSportingCapture => 'Înregistrarea evenimentelor de meci';

  @override
  String get accountDurability => 'Stocare locală durabilă';

  @override
  String get accountTrainExecution => 'Execuția antrenamentului';

  @override
  String get accountConfigTransfer => 'Transfer de configurații';

  @override
  String get accountResultTransfer => 'Transfer de rezultate';

  @override
  String get accountHaptics => 'Feedback haptic';

  @override
  String get accountGesture => 'Captură prin gesturi';

  @override
  String get accountVoice => 'Înregistrare vocală';

  @override
  String get accountWatchDisplay => 'Afișaj';

  @override
  String get accountWatchElapsed => 'Timp scurs';

  @override
  String get accountWatchRemaining => 'Timp rămas';

  @override
  String get accountWatchSecond => 'Afișaj în repriza a doua';

  @override
  String get accountWatchContinuous => 'Continuu';

  @override
  String get accountWatchRelative => 'Relativ la repriză';

  @override
  String get accountWatchTimeout => 'Timp de stingere a ecranului';

  @override
  String get accountWatchWrist => 'Activare la ridicarea încheieturii';

  @override
  String get accountWatchOrientation => 'Orientarea ecranului';

  @override
  String get accountWatchVibration => 'Intensitatea vibrațiilor';

  @override
  String get accountWatchTouch => 'Feedback la atingere';

  @override
  String get accountWatchEvent => 'Confirmarea evenimentelor';

  @override
  String get accountWatchAlerts => 'Alerte';

  @override
  String get accountWatchCritical => 'Avertizările critice rămân obligatorii.';

  @override
  String get accountWatchHapticGuide => 'Interacțiunea, evenimentul salvat, mementoul, avertizarea critică și eșecul sunt categorii separate.';

  @override
  String get accountWatchDraft => 'Salvează schița locală';

  @override
  String get accountWatchDraftOnly => 'Salvarea păstrează o schiță pe telefon. Aplică apoi preferințele și pornește sincronizarea pe ceas pentru confirmare.';

  @override
  String get accountWatchApply => 'Aplică pe ceas';

  @override
  String get accountWatchRead => 'Citește preferințele actuale ale ceasului';

  @override
  String get accountWatchBeyond => 'După limita timpului regulamentar configurat';

  @override
  String get accountWatchUncertain => 'Dovezi temporale incerte';

  @override
  String get accountWatchExample => 'Exemplu: reprize de 45 de minute · repriza a doua';

  @override
  String get accountWatchSecondary => 'Disponibil pentru timpul scurs. Preferința salvată pentru repriză este păstrată.';

  @override
  String get accountLocalData => 'Date locale';

  @override
  String get accountStorageMetrics => 'Măsurători fizice';

  @override
  String get accountStorageProfile => 'Profil și setări';

  @override
  String get accountStorageTemporary => 'Date temporare';

  @override
  String get accountEmbedded => 'Stocate în execuțiile de antrenament și contorizate la Antrenament.';

  @override
  String get accountStorageScope => 'Dimensiunile măsurate acoperă fișierele recunoscute din stocarea aplicației.';

  @override
  String get accountPermissions => 'Permisiuni';

  @override
  String get accountNearby => 'Bluetooth / Dispozitive din apropiere';

  @override
  String get accountLocation => 'Locație';

  @override
  String get accountFileAccess => 'Acces la fișiere';

  @override
  String get accountPermissionGranted => 'Acordată';

  @override
  String get accountPermissionDenied => 'Refuzată';

  @override
  String get accountPermissionUnused => 'Această versiune nu solicită această permisiune.';

  @override
  String get accountSystemSettings => 'Deschide setările sistemului';

  @override
  String get accountExport => 'Exportă datele disponibile';

  @override
  String get accountExportGate => 'Nu există export aprobat pentru această sursă. Poți consulta înregistrările în Meciuri și Antrenament.';

  @override
  String get accountClearTemp => 'Șterge datele temporare';

  @override
  String get accountClearGate => 'Nu au fost identificate fișiere regenerabile eligibile.';

  @override
  String get accountLeave => 'Părăsește FORREF';

  @override
  String get accountRemovalPolicy => 'Ștergerea permanentă necesită o politică aprobată de confidențialitate și retenție.';

  @override
  String get accountOfflinePrivacy => 'Meciurile, antrenamentele, profilurile și setările folosesc stocarea locală. Schimbul cu ceasul și partajarea sunt acțiuni separate și deliberate.';

  @override
  String get accountProtection => 'Stocarea locală nu confirmă criptarea arhivei. Verifică informațiile pe care alegi să le partajezi.';

  @override
  String get accountCreateBackup => 'Creează copie de siguranță';

  @override
  String get accountRestoreBackup => 'Restaurează copia de siguranță';

  @override
  String get accountLastBackup => 'Ultima copie verificată';

  @override
  String get accountFullBackup => 'Copie completă propusă';

  @override
  String get accountEssentialBackup => 'Copie esențială propusă';

  @override
  String get accountFullScope => 'Profil, preferințe, bibliotecă de echipe, istoric de meci, planuri, rezultate și măsurători disponibile.';

  @override
  String get accountEssentialScope => 'Profil, preferințe și înregistrări necesare păstrării integrității istorice.';

  @override
  String get accountBackupGate => 'Protecția arhivei, gestionarea parolei de recuperare și restaurarea verificată necesită aprobare. Înregistrările aflate doar pe ceas nu fac parte din copia telefonului.';

  @override
  String get accountRestoreGate => 'Restaurarea necesită o destinație verificată și goală și o arhivă protejată compatibilă. Datele de autentificare și autoritatea necesită reconciliere separată.';

  @override
  String get accountRunChecks => 'Rulează verificările disponibile';

  @override
  String get accountLastCheck => 'Ultima verificare finalizată';

  @override
  String get accountCheckRecords => 'Înregistrări locale lizibile';

  @override
  String get accountPending => 'Transfer în așteptare';

  @override
  String get accountWatchPending => 'Înregistrări și execuții aflate doar pe ceas';

  @override
  String get accountReconciliation => 'Reconcilierea înregistrărilor';

  @override
  String get accountRecoveryHistory => 'Istoricul recuperării';

  @override
  String get accountNoRecovery => 'Această versiune nu înregistrează recuperări.';

  @override
  String get accountLost => 'Ceas pierdut sau indisponibil';

  @override
  String get accountLostHelp => 'Pe ceas pot rămâne înregistrări nereturnate. Păstrează istoricul și verifică din nou ceasul dacă este disponibil. Retragerea controlată nu este disponibilă.';

  @override
  String get accountDiagnosticReport => 'Raport de diagnostic';

  @override
  String get accountShare => 'Partajează raportul de diagnostic';

  @override
  String get accountSafeReport => 'Acest raport conține doar stări tehnice și categorii de probleme.';

  @override
  String get accountNoIssues => 'Nicio problemă cunoscută';

  @override
  String get accountCheckLimit => 'Au fost verificate fișierele locale și dovezile primirii. Accesibilitatea în timp real, spațiul liber și exhaustivitatea rămân verificări separate.';

  @override
  String get accountTroubleshoot => 'Depanare';

  @override
  String get accountContact => 'Contactează asistența';

  @override
  String get accountVersion => 'Versiunea aplicației mobile';

  @override
  String get accountLegal => 'Termeni de utilizare';

  @override
  String get accountLicences => 'Licențe pentru componente terțe';

  @override
  String get accountMotto => 'Precizie. Autoritate. Calm.';

  @override
  String get accountBuilt => 'Construit pentru arbitri.';

  @override
  String get accountMission => 'Să le oferim arbitrilor instrumente fiabile pentru pregătire, autoritate pe teren și dezvoltare profesională.';

  @override
  String get accountGuideStart => 'Primii pași';

  @override
  String get accountGuideOfficiating => 'Arbitraj';

  @override
  String get accountGuideTraining => 'Antrenament';

  @override
  String get accountGuidePerformance => 'Performanță';

  @override
  String get accountGuideReliability => 'Fiabilitate operațională';

  @override
  String get accountGuideData => 'Protejarea datelor';

  @override
  String get accountGuideStartText => 'Creează un profil local în Contul meu. În Dispozitive și sincronizare, folosește codul vizual pentru asocierea ceasului când schimbul este disponibil. Telefonul pregătește meciul; ceasul gestionează activitatea de pe teren.';

  @override
  String get accountGuideOfficiatingText => 'Pregătește echipele și loturile din Meciuri, alege rolul, apoi folosește Selectează-mă pentru a copia numele salvat. Oferă meciul pregătit din Detalii și verifică dovezile afișate.';

  @override
  String get accountGuideTrainingText => 'În Antrenament, construiește un plan ordonat cu blocuri cronometrate, manuale și repetări. Salvează local și alege Pregătește pentru ceas ca să verifici compatibilitatea. Rezultatele sincronizate se deschid individual în Istoric.';

  @override
  String get accountGuidePerformanceText => 'Alege perioada de analiză și deschide detaliile indicatorului pentru surse, eligibilitate și acoperire. Zero măsurat, acoperirea parțială și lipsa datelor au semnificații diferite.';

  @override
  String get accountGuideReliabilityText => 'Asocierea verificată identifică dispozitivul. Pregătirea documentului de meci, stocarea pe ceas și rezultatele înregistrate sunt dovezi separate. Folosește Diagnostic și recuperare când lipsește o confirmare.';

  @override
  String get accountGuideDataText => 'Verifică stocarea locală și permisiunile în Date și confidențialitate. Verifică disponibilitatea copiei de siguranță înainte de a te baza pe ea. Consultă raportul de diagnostic înainte de a-l partaja.';

  @override
  String get accountTopSpeed => 'Viteză maximă';

  @override
  String get homeTitle => 'Acasă';

  @override
  String get homeTrain => 'Antrenament';

  @override
  String get homeMorning => 'Bună dimineața';

  @override
  String get homeAfternoon => 'Bună ziua';

  @override
  String get homeEvening => 'Bună seara';

  @override
  String get homePrimary => 'Următoarea acțiune';

  @override
  String get homeUpcoming => 'Activități viitoare';

  @override
  String get homeWeek => 'Săptămâna aceasta';

  @override
  String get homeRecent => 'Activitate recentă';

  @override
  String get homeNone => 'Pe acest telefon nu există activități programate sau înregistrate.';

  @override
  String get homeSourcesUnavailable => 'Unele informații locale nu au putut fi verificate.';

  @override
  String get homeNoUpcoming => 'Nu există activități viitoare programate.';

  @override
  String get homeNoRecent => 'Nu există activități înregistrate disponibile.';

  @override
  String get homeWatchStatus => 'Starea ceasului';

  @override
  String get homeNoWatch => 'Niciun ceas configurat';

  @override
  String get homeMatchStatus => 'Vezi starea meciului';

  @override
  String get homeViewMatch => 'Vezi meciul';

  @override
  String get homeSetup => 'Finalizează configurarea meciului';

  @override
  String get homeViewUpcoming => 'Vezi meciurile viitoare';

  @override
  String get homeReviewTransfer => 'Verifică transferul';

  @override
  String get homeScheduleMatch => 'Meci programat';

  @override
  String get homeScheduleTrain => 'Antrenament programat';

  @override
  String get homeDayOnly => 'Dată stabilită · oră indisponibilă';

  @override
  String get homeWatchSnapshot => 'Ultima înregistrare de pe ceas disponibilă pe acest telefon. Starea actuală și timpul meciului nu sunt verificate.';

  @override
  String get homeInProgress => 'În desfășurare la ultima înregistrare';

  @override
  String get homeUnfinished => 'Meciul rămâne nefinalizat în înregistrările disponibile';

  @override
  String get homeFullTime => 'Reprize încheiate · finalizare neconfirmată';

  @override
  String get homeLatestEvidence => 'Ultima dovadă înregistrată';

  @override
  String get homeResultDateUnavailable => 'Data înregistrării este indisponibilă';

  @override
  String get homeRecordedWarmup => 'Încălziri înregistrate';

  @override
  String get homeIndependent => 'Sesiuni independente de antrenament';

  @override
  String get homeViewProgress => 'Vezi progresul săptămânal';

  @override
  String get homeNoDayActivity => 'Nicio activitate înregistrată sau programată pentru această zi.';

  @override
  String get homeScheduled => 'Programate';

  @override
  String get homeRecorded => 'Înregistrate';

  @override
  String get homeReviewMatch => 'Consultă rezultatele meciului';

  @override
  String get homeReviewTraining => 'Consultă rezultatele antrenamentului';

  @override
  String get homeReviewWarmup => 'Vezi rezultatele încălzirii';

  @override
  String get homeReadSetUp => 'Deschide o schiță pentru a-i completa programarea.';

  @override
  String get homePartialMeasurements => 'Acoperirea distanței';

  @override
  String get homeTransferLimit => 'Confirmarea stocării pe ceas nu este disponibilă pentru acest document de meci.';
  @override
  String get integrityStaleMatch =>
      'Configurația meciului s-a schimbat între timp. Redeschide detaliile meciului pentru a edita configurația curentă.';

  @override
  String get integrityStaleTraining =>
      'Această ciornă nu mai corespunde planului salvat. Deschide planul pentru a edita versiunea curentă.';

  @override
  String get integrityMatchTotal => 'Totaluri meci';

  @override
  String get integrityIndependentTraining => 'Antrenament individual';

  @override
  String get integrityEventLog =>
      'Cronologia afișează înregistrările originale. Consultă Statisticile pentru totalurile după corecturi.';
  @override
  String get perfOverviewExplore => "Explorează performanța";


  @override
  String get perfOverviewSources => "Surse de date și acoperire";


  @override
  String get perfOverviewMethod => "Detalii și metodologie";


  @override
  String get perfOverviewNoHistory => "Nicio activitate înregistrată încă";


  @override
  String get perfOverviewNoPeriod => "Nicio înregistrare în această perioadă";


  @override
  String get perfOverviewLoading => "Se citesc activitățile locale…";


  @override
  String get perfOverviewUnavailable => "Activitate indisponibilă";


  @override
  String get perfOverviewTrainingTopics => "Volum · Distanță · Viteză · Puls";


  @override
  String get perfOverviewOfficiatingTopics => "Meciuri · Distribuția activității · Pregătire";


  @override
  String get perfOverviewWeeks => "Perioade de 7 zile";


  @override
  String get perfOverviewSessionsShort => "Sesiuni";


  @override
  String get perfOverviewMatchesShort => "Meciuri";

  @override
  String get watchSource => 'Înregistrat pe ceas';

  @override
  String get watchInterrupted => 'Înregistrare încheiată cu timp incert';

  @override
  String get watchJournal =>
      'Jurnalul ceasului · separat de înregistrările oficiale';

  @override
  String get watchPlayingMethod =>
      'Se adună timpul cronometrat în reprizele încheiate, inclusiv minutele adiționale. Se exclud întreruperile, suspendările, pauzele și duratele incerte.';

  @override
  String get watchMeasuresMethod =>
      'Sunt incluse doar măsurătorile din timpul jocului. Pulsul mediu folosește valorile înregistrate. Distanța și viteza folosesc deplasările detectate prin GPS. Lipsa semnalului poate reduce distanța înregistrată.';

  @override
  String get watchPeriod1 => 'Repriza 1';

  @override
  String get watchPeriod2 => 'Repriza 2';

  @override
  String get watchPeriod3 => 'Prelungiri · repriza 1';

  @override
  String get watchPeriod4 => 'Prelungiri · repriza 2';

  @override
  String get watchBefore => 'Înainte de meci';

  @override
  String get watchAfter => 'După repriză';

  @override
  String get watchInterval => 'Pauză';

  @override
  String get watchStoppage => 'Timp adițional';

  @override
  String get watchSelectKick => 'Echipa care începe';

  @override
  String get watchChangeKick => 'Schimbarea echipei care începe';

  @override
  String get watchPaused => 'Joc întrerupt';

  @override
  String get watchResumed => 'Joc reluat';

  @override
  String get watchEndRegulation => 'Finalul timpului regulamentar';

  @override
  String get watchStartExtra => 'Începutul prelungirilor';

  @override
  String get watchEndExtra => 'Finalul prelungirilor';

  @override
  String get watchOfficial => 'Oficial al echipei';

  @override
  String get watchUnlisted => 'Jucător neidentificat';

  @override
  String get watchScoreAtStop => 'Scor la întreruperea înregistrării';

  @override
  String get watchPulse => 'Puls mediu';

  @override
  String get watchRange => 'Puls minim și maxim';

  @override
  String get watchSamples => 'Măsurători de puls';

  @override
  String get watchDistance => 'Distanță înregistrată';

  @override
  String get watchMovement => 'Timp în mișcare GPS';

  @override
  String get watchSpeed => 'Viteză medie în mișcare';

  @override
  String get watchMinute => 'Pe minute de joc';

  @override
  String get watchNoActivity =>
      'Nu s-au primit măsurători fizice pentru acest meci. Versiunile mai vechi ale ceasului trimiteau doar jurnalul de evenimente.';

  @override
  String get watchActivityDamaged =>
      'Datele fizice nu au putut fi verificate. Evenimentele meciului rămân disponibile.';

  @override
  String watchReason(String code) {
    String _temp0 = intl.Intl.selectLogic(
      code,
      {
        'DISCIPLINE': 'Disciplinar',
        'SAFETY': 'Siguranță și teren',
        'ADMIN': 'Administrativ',
        'OTHER': 'Altele',
        'SURFACE': 'Suprafață de joc',
        'EQUIPMENT': 'Echipament',
        'SECOND_CAUTION': 'Al doilea avertisment în același meci',
        'P_UNSPORTING': 'Comportament nesportiv',
        'P_DISSENT': 'Proteste prin vorbe sau gesturi',
        'P_DELAY_RESTART': 'Întârzierea reluării jocului',
        'P_PERSISTENT': 'Abateri repetate',
        'P_DISTANCE': 'Nerespectarea distanței',
        'P_ENTER': 'Intrare fără permisiune',
        'P_LEAVE': 'Ieșire fără permisiune',
        'P_ENTER_RRA': 'Intrare în zona de analiză (RRA)',
        'P_REVIEW_SIGNAL': 'Semnal VAR excesiv',
        'P_SERIOUS_FOUL': 'Fault grosolan',
        'P_VIOLENT_CONDUCT': 'Comportament violent',
        'P_DOGSO_HAND_DELIBERATE': 'DOGSO · henț deliberat',
        'P_DOGSO_OFFENCE': 'DOGSO · abatere cu lovitură liberă',
        'P_DOGSO_HAND_OUTSIDE': 'DOGSO · henț nedeliberat în afara zonei',
        'P_BITING_SPITTING': 'Mușcare sau scuipare',
        'P_OFFENSIVE': 'Limbaj sau gesturi jignitoare',
        'P_ENTER_VOR': 'Intrare în camera VAR (VOR)',
        'P_UB_RECKLESS': 'Abatere comisă imprudent',
        'P_UB_SPA': 'Fault care oprește un atac promițător',
        'P_UB_SIMULATION': 'Simulare',
        'P_UB_DOGSO_CHALLENGE': 'DOGSO · disputarea mingii, penalty',
        'P_UB_DOGSO_HAND': 'DOGSO · henț nedeliberat, penalty',
        'P_UB_HAND_SPA': 'Henț care oprește un atac promițător',
        'P_UB_HAND_SCORE': 'Henț în încercarea de a marca',
        'O_TECHNICAL_AREA': 'Nerespectarea propriei zone tehnice',
        'O_DELAY_OWN': 'Întârzierea reluării propriei echipe',
        'O_OPPOSING_AREA': 'Intrare neagresivă în zona adversă',
        'O_DISSENT': 'Proteste prin vorbe sau gesturi',
        'O_ENTER_RRA': 'Intrare în zona de analiză (RRA)',
        'O_CARD_GESTURE': 'Gesturi excesive pentru cartonaș',
        'O_REVIEW_SIGNAL': 'Semnal VAR excesiv',
        'O_PROVOCATIVE': 'Comportament provocator sau instigator',
        'O_PERSISTENT': 'Comportament inacceptabil repetat',
        'O_RESPECT': 'Lipsă de respect față de joc',
        'O_DELAY_OPPONENT': 'Întârzierea reluării adversarilor',
        'O_LEAVE_TA': 'Ieșire din zonă pentru protest/provocare',
        'O_OPPOSING_AGGRESSIVE': 'Intrare agresivă în zona adversă',
        'O_THROW_OBJECT': 'Aruncarea/lovirea unui obiect pe teren',
        'O_ENTER_FIELD': 'Intrare pe teren: conflict / intervenție',
        'O_ENTER_VOR': 'Intrare în camera VAR (VOR)',
        'O_PHYSICAL': 'Comportament fizic sau agresiv',
        'O_OFFENSIVE': 'Limbaj sau gesturi jignitoare',
        'O_EQUIPMENT': 'Echipament neautorizat sau folosit abuziv',
        'O_VIOLENT_CONDUCT': 'Comportament violent',
        'UNSPECIFIED': 'Motiv neprecizat',
        'other': '$code',
      },
    );
    return '$_temp0';
  }

  @override
  String get watchIntervals => 'Pe intervale de joc';

  @override
  String get watchPeakSpeed => 'Viteză maximă';

  @override
  String get watchLocalTime => 'Ora locală';

  @override
  String get watchFilterPeriod => 'Faza meciului';

  @override
  String get watchIncidents => 'Incidente';

  @override
  String get watchPlayerOff => 'Iese';

  @override
  String get watchPlayerOn => 'Intră';

  @override
  String get fmPulse => 'Schimbări ale pulsului';

  @override
  String get fmNoPulse =>
      'Sesiunea nu conține o serie de puls cu marcaje de timp.';

  @override
  String get fmGpsFixes => 'Puncte GPS acceptate';

  @override
  String get fmGpsGaps => 'Întreruperi ale traseului';

  @override
  String get fmGpsEnd => 'Traseu scurtat pe ceas. Ultimul punct salvat';

  @override
  String get fmGpsLegend =>
      'Timpi de la start. Pauzele și intervalele fără poziții valide rămân separate.';

  @override
  String get fmFormula => 'Diferența B − A față de sesiunea de referință A';

  @override
  String get fmOriginal => 'Planul folosit la înregistrare';

  @override
  String get fmFinished => 'Finalizate';

  @override
  String get fmTeamSearch => 'Caută după nume sau cod';

  @override
  String get fmDistinct => 'Alege coduri diferite pentru cele două echipe.';

  @override
  String get fmReview => 'Verifică raportul';

  @override
  String get fmNotes => 'Observațiile arbitrului';

  @override
  String get fmSaved => 'Observații salvate pe acest telefon';

  @override
  String get fmApprove => 'Aprobă această versiune';

  @override
  String get fmApproved => 'Aprobat local de arbitru';

  @override
  String get fmDraft => 'Ciornă';

  @override
  String get fmApprovalRule =>
      'Poți aproba doar un meci finalizat și verificat, fără timp incert. Aprobarea rămâne pe telefon și privește doar această versiune a raportului.';

  @override
  String get fmPdf => 'Previzualizare PDF';

  @override
  String get fmPrivacy =>
      'PDF-ul include observațiile salvate. Datele fizice sunt excluse.';

  @override
  String get fmChecked =>
      'Am verificat rezultatul, cronologia și observațiile.';

  @override
  String get fmDiscipline => 'Disciplină';

  @override
  String get fmChanged => 'Datele s-au schimbat. Redeschide raportul.';

  @override
  String get fmMonth => 'Luna curentă';

  @override
  String get fmSources => 'Sursele distanței';

  @override
  String get fmAll => 'Toate activitățile';

  @override
  String get fmLatest => 'Ultimul raport';

  @override
  String get fmInventory => 'Pe ceas la ultima verificare';

  @override
  String get fmStatus => 'Ultima stare primită';

  @override
  String get fmNoStatus => 'Ceasul nu a trimis încă o stare pentru acest meci.';

  @override
  String get fmSnapshot =>
      'Instantaneu de pe ceas. Ora și scorul nu se actualizează automat.';

  @override
  String get fmSave => 'Salvează observațiile';

  @override
  String get fmTransfer => 'Transfer către ceas';

  @override
  String get fmStored => 'Stocare confirmată de ceas';

  @override
  String get fmIncomplete => 'Transfer incomplet';

  @override
  String get fmWaiting => 'Deschide Sincronizare pe ceas.';

  @override
  String get fmExtra =>
      'Pe Zepp, prelungirile sunt disponibile doar după 2 × 45 min. Loviturile de departajare nu sunt încă disponibile.';

  @override
  String get fmSyncComplete => 'Sincronizare încheiată';

  @override
  String get fmThisSync => 'În această sincronizare';

  @override
  String get fmMatchSent => 'Meciuri stocate pe ceas';

  @override
  String get fmPlanSent => 'Planuri stocate pe ceas';

  @override
  String get fmSessionReceived => 'Sesiuni primite pe telefon';

  @override
  String get fmSessionPending => 'Sesiuni în așteptarea confirmării';

  @override
  String get fmReceived => 'Primit pe telefon';

  @override
  String get fmAbsent => 'Fără date de trimis';

  @override
  String get fmPending => 'Neconfirmat';

  @override
  String get dashNavHome => 'Home';

  @override
  String get dashNavTraining => 'Training';

  @override
  String get dashNavPerformance => 'Performance';

  @override
  String get dashNextMatch => 'Următorul meci';

  @override
  String get dashScheduled => 'Programat';

  @override
  String get dashPrepare => 'Pregătește meciul';

  @override
  String get dashMissingRole => 'Rol neprecizat';

  @override
  String get dashMissingTeam => 'Echipă nealeasă';

  @override
  String get dashNextTraining => 'Următorul antrenament';

  @override
  String get dashOpenTraining => 'Vezi antrenamentul';

  @override
  String get dashMissingPlan => 'Structura planului nu este disponibilă.';

  @override
  String get dashSnapshot => 'Ultima stare primită de la ceas';

  @override
  String get dashRunning => 'În desfășurare';

  @override
  String dashUpdated(Object time) {
    return 'Actualizat $time';
  }

  @override
  String get dashNotLive => 'Ultima stare primită; nu este transmisie live.';

  @override
  String get dashStale => 'Ultima stare: în curs';

  @override
  String get dashDisconnected =>
      'Ceas deconectat. Starea actuală nu este confirmată.';

  @override
  String get dashFinished => 'Finalizat pe ceas';

  @override
  String get dashImportMatch => 'Raportul apare după importul de pe ceas.';

  @override
  String get dashSyncMatch => 'Sincronizează meciul';

  @override
  String get dashProgress => 'Activitate profesională';

  @override
  String get dashProgressTitle => 'Progresul tău.';

  @override
  String get dashTrainings => 'Antrenamente';

  @override
  String get dashPerformance => 'Vezi performanța';

  @override
  String get dashFirst => 'Prima activitate';

  @override
  String get dashFirstTitle => 'Pregătirea începe aici.';

  @override
  String get dashFirstHint => 'Creează un meci sau un plan de antrenament.';

  @override
  String get dashUnpaired => 'Niciun ceas asociat · Asociază un ceas';

  @override
  String get dashNoReports => 'Nu există încă rapoarte.';

  @override
  String get dashReportReady => 'Raport disponibil pentru verificare';

  @override
  String get dashReportLoading => 'Raport în pregătire';

  @override
  String get dashReportSoon => 'Va fi afișat când este disponibil.';

  @override
  String get dashReportError => 'Raport indisponibil temporar';

  @override
  String get dashReportSaved => 'Datele confirmate rămân păstrate.';

  @override
  String get dashApproved => 'Raport aprobat';

  @override
  String get dashPartialReport => 'Raport parțial disponibil';

  @override
  String get dashWeek => 'Activitatea săptămânii';

  @override
  String get dashDistance => 'Distanță eligibilă';

  @override
  String get dashMeasured =>
      'Distanță înregistrată în ultimele sesiuni eligibile.';

  @override
  String get dashNone => 'Nu există activități înregistrate.';

  @override
  String get dashZero => 'Nicio activitate înregistrată în această săptămână.';

  @override
  String get dashNoDistance =>
      'Distanța nu este disponibilă pentru sesiunile înregistrate.';

  @override
  String dashPartial(Object count, Object total) {
    return 'Distanță disponibilă pentru $count din $total sesiuni.';
  }

  @override
  String get dashUnavailable =>
      'Datele de activitate sunt indisponibile temporar.';

  @override
  String get dashDays => 'L Ma Mi J V S D';

  @override
  String get dashLoading => 'Încărcare';

  @override
  String get dashLoadTitle => 'Se încarcă datele.';

  @override
  String get dashLoadHint => 'Pregătim informațiile pentru Home.';

  @override
  String get dashLoadWeek => 'Se încarcă activitatea săptămânii…';

  @override
  String get dashLoadReport => 'Se încarcă raportul…';

  @override
  String get dashError => 'Date indisponibile';

  @override
  String get dashErrorTitle => 'Datele nu pot fi încărcate.';

  @override
  String get dashErrorHint =>
      'Verifică disponibilitatea datelor și reîncearcă.';

  @override
  String get dashReportRetry => 'Încearcă din nou după reîncărcare.';

  @override
  String get dashRefresh => 'Se actualizează · Ultimele date disponibile';

  @override
  String get dashLocal => 'Ceas deconectat · Date locale disponibile';

  @override
  String get dashSyncing => 'Sincronizare în curs…';

  @override
  String get dashSyncFailed => 'Sincronizare nereușită · Datele sunt păstrate';

  @override
  String get dashSyncSuccess => 'Sincronizare reușită · Date actualizate';

  @override
  String get dashMatchDraft => 'Meci în pregătire';

  @override
  String get dashNoDate => 'Dată neprogramată';

  @override
  String get dashDraft => 'Ciornă locală';

  @override
  String get dashContinue => 'Continuă pregătirea';

  @override
  String get dashStored => 'Stocat pe ceas';

  @override
  String get dashTrainingDraft => 'Plan în pregătire';

  @override
  String get dashNewPlan => 'Plan nou';

  @override
  String dashSteps(Object count) {
    return '$count etape principale · Ciornă';
  }

  @override
  String get dashEdit => 'Continuă editarea';

  @override
  String get dashTrainingStored => 'Antrenament · Stocat pe ceas';

  @override
  String get dashUnconfirmed => 'Transfer neconfirmat · Verifică sincronizarea';

  @override
  String get dashPlanning => 'Planificarea este indisponibilă temporar';

  @override
  String get dashHistory => 'Totalurile istoricului sunt indisponibile';

  @override
  String get dashConnecting => 'Conectare la ceas în curs…';

  @override
  String get dashPast => 'Meci / Stare neconfirmată';

  @override
  String get dashUnknown => 'Stare necunoscută';

  @override
  String get dashWaiting => 'În așteptarea ceasului · Deschide SYNC';

  @override
  String get trnTitle => 'Training';

  @override
  String get trnBrand => 'FORREF';

  @override
  String get trnTag => 'Pregătire, structură, continuitate.';

  @override
  String get trnOffline => 'Offline · date disponibile local';

  @override
  String get trnNext => 'Următorul antrenament';

  @override
  String get trnNew => 'Antrenament nou';

  @override
  String get trnView => 'Vezi antrenamentul';

  @override
  String get trnPlans => 'Planurile mele';

  @override
  String get trnEmpty => 'Nu ai încă planuri salvate.';

  @override
  String get trnOnWatch => 'Pe ceas';

  @override
  String get trnLibrary => 'Biblioteca de antrenamente';

  @override
  String get trnModels => 'Modele reutilizabile';

  @override
  String get trnHistory => 'Istoric';

  @override
  String get trnRecords => 'Sesiuni înregistrate';

  @override
  String get trnFirst => 'Primul tău antrenament';

  @override
  String get trnStart => 'Creează un plan sau pornește de la un model.';

  @override
  String get trnNone => 'Nicio sesiune programată';

  @override
  String get trnRemain => 'Planurile salvate rămân disponibile.';

  @override
  String get trnReading => 'Se încarcă planurile…';

  @override
  String get trnNotYet => 'Datele nu sunt încă disponibile.';

  @override
  String get trnListLoading => 'Se încarcă lista';

  @override
  String get trnListPending => 'Nu interpretăm lipsa temporară ca listă goală.';

  @override
  String get trnUnavailable => 'Date indisponibile';

  @override
  String get trnScheduleError => 'Nu putem verifica planificarea.';

  @override
  String get trnPlanError => 'Planuri indisponibile';

  @override
  String get trnRetained => 'Datele salvate nu sunt șterse.';

  @override
  String get trnRetry => 'Reîncearcă';

  @override
  String get trnActive => 'Antrenament în curs';

  @override
  String trnLast(Object time) {
    return 'Ultima stare primită de la ceas · $time. Nu este transmisie live.';
  }

  @override
  String get trnUnconfirmed => 'Ultima stare: în curs';

  @override
  String get trnDisconnected =>
      'Ceas deconectat. Starea actuală nu este confirmată.';

  @override
  String get trnFinished => 'Finalizat pe ceas';

  @override
  String get trnAfter =>
      'Rezultatele vor apărea după sincronizarea confirmată.';

  @override
  String get trnStages => 'etape';

  @override
  String get trnStage => 'Etapa';

  @override
  String get trnMain => 'etape principale · Ciornă';

  @override
  String get trnDraftError => 'etape · Salvare neconfirmată';

  @override
  String get trnEffort => 'Efort';

  @override
  String get trnRecovery => 'Recuperare';

  @override
  String get trnRepeats => 'repetări';

  @override
  String get trnBuilder => 'Training Builder';

  @override
  String get trnPlanned => 'Durată planificată';

  @override
  String get trnName => 'Numele planului';

  @override
  String get trnExample => 'Ex. Repeated sprints';

  @override
  String get trnDate => 'Data programată (opțional)';

  @override
  String get trnStructure => 'Structura antrenamentului';

  @override
  String get trnTap => 'Apasă pentru editare';

  @override
  String get trnAddFirst => 'Adaugă prima etapă pentru a începe.';

  @override
  String get trnAdd => 'Adaugă etapă';

  @override
  String get trnSave => 'Salvează antrenamentul';

  @override
  String get trnCheck => 'Verifică datele';

  @override
  String get trnSaveAgain => 'Reîncearcă salvarea';

  @override
  String get trnSaving => 'Se salvează…';

  @override
  String get trnMissing => 'Completează numele planului.';

  @override
  String get trnEditor => 'Editor etapă';

  @override
  String get trnEditStage => 'Editează etapa';

  @override
  String get trnEditRepeat => 'Editează intervalele';

  @override
  String get trnType => 'Tipul etapei';

  @override
  String get trnSeconds => 'Durata (secunde)';

  @override
  String get trnRepeat => 'Număr de repetări';

  @override
  String get trnWorkSeconds => 'Efort per repetare (secunde)';

  @override
  String get trnRestSeconds => 'Recuperare per repetare (secunde)';

  @override
  String get trnAlternating =>
      'Alternanță efort / recuperare. Grupurile complexe pot fi rafinate separat.';

  @override
  String get trnApply => 'Aplică etapa';

  @override
  String get trnPositive => 'Durata trebuie să fie pozitivă.';

  @override
  String get trnRepeatPositive => 'Numărul de repetări trebuie să fie pozitiv.';

  @override
  String get trnRepeatRange => 'Alege între 2 și 30 de repetări.';

  @override
  String get trnWorkError => 'Verifică durata efortului.';

  @override
  String get trnRestError => 'Verifică durata recuperării.';

  @override
  String get trnRange => 'Durata maximă este de 10 800 de secunde.';

  @override
  String get trnPlan => 'Plan de antrenament';

  @override
  String get trnDetails => 'Plan details';

  @override
  String get trnUnscheduled => 'Neprogramat';

  @override
  String get trnLocal => 'Salvat local';

  @override
  String get trnSend => 'Trimite pe ceas';

  @override
  String get trnSending => 'Transfer în curs';

  @override
  String get trnBusy => 'Se transferă…';

  @override
  String get trnNoWatch => 'Ceas indisponibil';

  @override
  String get trnConnect => 'Conectează ceasul';

  @override
  String get trnFailed => 'Transfer nereușit';

  @override
  String get trnResend => 'Reîncearcă transferul';

  @override
  String get trnPending => 'Transfer neconfirmat';

  @override
  String get trnSync => 'Verifică sincronizarea';

  @override
  String get trnStored => 'Stocat pe ceas · confirmat';

  @override
  String get trnAgain => 'Retrimite pe ceas';

  @override
  String get trnChanged => 'Versiunea locală a fost modificată';

  @override
  String get trnUpdate => 'Sincronizează planul';

  @override
  String get trnEdit => 'Editează planul';

  @override
  String get trnExecutions => 'Istoricul execuțiilor';

  @override
  String get trnSeparate => 'Date înregistrate separat de plan';

  @override
  String get trnTemplates => 'Training templates';

  @override
  String get trnBook => 'Bibliotecă';

  @override
  String get trnAdapt => 'Modele de structură pe care le poți adapta.';

  @override
  String get trnExamples =>
      'Exemple demonstrative, nu prescripții de antrenament.';

  @override
  String get trnUse => 'Folosește';

  @override
  String get trnNoTemplate => 'Niciun model disponibil';

  @override
  String get trnCustom => 'Poți crea un plan personalizat.';

  @override
  String get trnLoadingTemplates => 'Se încarcă modelele…';

  @override
  String get trnChecking => 'Disponibilitatea nu este încă verificată.';

  @override
  String get trnBadTemplates => 'Modele indisponibile';

  @override
  String get trnLibraryError => 'Nu putem verifica biblioteca.';

  @override
  String get trnNoSessions => 'Nu ai încă sesiuni înregistrate';

  @override
  String get trnImport =>
      'Rezultatele apar după importul confirmat de pe ceas.';

  @override
  String get trnLoadingHistory => 'Se încarcă istoricul…';

  @override
  String get trnHistoryError => 'Istoric indisponibil';

  @override
  String get trnBadSessions => 'Nu putem confirma sesiunile înregistrate.';

  @override
  String get trnImporting => 'Import în curs';

  @override
  String get trnKept => 'Sesiunile confirmate anterior rămân afișate.';

  @override
  String get trnRecorded => 'Sesiune înregistrată';

  @override
  String get trnExecution => 'Execuție înregistrată';

  @override
  String get trnSessionLabel => 'Sesiunea';

  @override
  String get trnSession => 'Sesiune';

  @override
  String get trnInterrupted => 'Sesiune întreruptă';

  @override
  String get trnDistance => 'Distanță';

  @override
  String get trnPulse => 'Puls mediu';

  @override
  String get trnPhysical => 'Rezumat fizic';

  @override
  String get trnChart => 'Profil cardiac înregistrat · bpm / min';

  @override
  String get trnNoProfile => 'Profil cardiac indisponibil';

  @override
  String get trnNoPulse => 'Nu există eșantioane cardiace eligibile.';

  @override
  String get trnNoData => 'Sesiunea există, însă măsurătorile fizice lipsesc.';

  @override
  String get trnNoEstimate => 'Fără curbă estimată sau completată artificial.';

  @override
  String get trnInsufficient =>
      'Datele disponibile nu permit afișarea profilului.';

  @override
  String get trnOriginal => 'Planul antrenamentului';

  @override
  String get trnSee => 'Vezi structura planificată';

  @override
  String get trnLost => 'Structura originală nu este disponibilă';

  @override
  String get trnSources => 'Surse și acoperire';

  @override
  String get trnFromWatch => 'Măsurători înregistrate';

  @override
  String get trnNoGps => 'Distanță indisponibilă · puls disponibil';

  @override
  String get trnNoHr => 'Puls indisponibil · distanță disponibilă';

  @override
  String get trnNeither => 'Date fizice indisponibile';

  @override
  String get trnPartial => 'Execuție parțială confirmată';

  @override
  String get trnInvalid => 'Rezultate nevalidate';

  @override
  String get trnInvalidReason =>
      'Identitatea sau integritatea sesiunii trebuie verificată. Nu afișăm valori neconfirmate.';

  @override
  String get trnCompareWith => 'Compară cu o altă sesiune';

  @override
  String get trnComparison => 'Comparație';

  @override
  String get trnCompare => 'Compară sesiuni';

  @override
  String get trnSelect => 'Selectează sesiunea';

  @override
  String get trnChoose => 'Alege două sesiuni';

  @override
  String get trnBoth =>
      'Rezultatele vor apărea când ambele sesiuni sunt disponibile.';

  @override
  String get trnNoOther => 'Nicio altă sesiune eligibilă';

  @override
  String get trnNotEnough => 'Date insuficiente';

  @override
  String get trnTwo => 'Sunt necesare două execuții eligibile.';

  @override
  String get trnDistinct => 'Alege sesiuni distincte';

  @override
  String get trnSame => 'Aceeași execuție nu reprezintă o comparație în timp.';

  @override
  String get trnMeasured => 'Distanță măsurată';

  @override
  String get trnDelta => 'Diferență B − A, nu evaluare fiziologică.';

  @override
  String get trnNoDelta => 'Diferența nu poate fi calculată.';

  @override
  String get trnNoHearts =>
      'Comparația pulsului nu este disponibilă pentru ambele sesiuni.';

  @override
  String get trnContext =>
      'Comparație între execuții ale aceluiași plan. Verifică sursele și metodologia.';

  @override
  String get trnIncompatible => 'Comparație indisponibilă';

  @override
  String get trnMethod => 'Datele sau sursele nu permit o comparație validă.';

  @override
  String get trnLoadingPair => 'Se încarcă sesiunile…';

  @override
  String get trnWait => 'Valorile nu sunt încă verificate.';

  @override
  String get trnBadPair => 'Nu putem calcula diferențele fără date valide.';

  @override
  String get hubProfile => 'Profil';

  @override
  String get hubName => 'Nume de afișare';

  @override
  String get hubReferee => 'Profil arbitru';

  @override
  String get hubUnknown => 'Profil indisponibil';

  @override
  String get hubCannotRead => 'Datele profilului nu pot fi citite';

  @override
  String get hubSpace => 'FORREF · Spațiul tău profesional';

  @override
  String get hubDevices => 'Dispozitive și Sync';

  @override
  String get hubDeviceTitle => 'Dispozitive & Sync';

  @override
  String get hubDeviceHint => 'Ceas și transferuri';

  @override
  String get hubAppearance => 'Aspect și limbă';

  @override
  String get hubData => 'Controlul datelor';

  @override
  String get hubBrand => 'FORREF Mobile';

  @override
  String get hubProduct => 'Athletic Precision';

  @override
  String get hubNeedName => 'Completează numele de afișare.';

  @override
  String get hubKept => 'Numele introdus rămâne disponibil.';

  @override
  String get hubSave => 'Salvează';

  @override
  String get hubSetup => 'Configurează un dispozitiv';

  @override
  String get hubNone => 'Niciun ceas asociat';

  @override
  String get hubNoDevice => 'Niciun dispozitiv asociat';

  @override
  String get hubPair => 'Asociază un ceas';

  @override
  String get hubUnpaired => 'Neasociat';

  @override
  String get hubPaired => 'Ceas asociat';

  @override
  String get hubNoModel => 'Model indisponibil';

  @override
  String get hubLastDevice => 'Ultimul dispozitiv asociat';

  @override
  String get hubPairing => 'Conectare în curs…';

  @override
  String get hubDisconnected => 'Deconectat';

  @override
  String get hubReconnect => 'Reconectează ceasul';

  @override
  String get hubCheck => 'Verifică conexiunea';

  @override
  String get hubUnconfirmed => 'Conexiune neconfirmată';

  @override
  String get hubConfirmed => 'Ultimul transfer: confirmat';

  @override
  String get hubPartial => 'Ultimul transfer: parțial confirmat';

  @override
  String get hubPending => 'Ultimul transfer: neconfirmat';

  @override
  String get hubSync => 'Sincronizează';

  @override
  String get hubTransfers => 'Transferuri pe ceas';

  @override
  String get hubLastStored => 'Ultima stocare confirmată';

  @override
  String get hubEmpty => '0 meciuri · 0 planuri confirmate';

  @override
  String get hubNoInfo => 'Conținut neconfirmat';

  @override
  String get hubWatchPrefs => 'Preferințe ceas';

  @override
  String get hubPrefsHint => 'Setări și informații';

  @override
  String get hubStored => 'Conținut pe ceas';

  @override
  String get hubNoContent => 'Niciun conținut confirmat';

  @override
  String get hubNoContentHint =>
      'Nu există meciuri sau planuri confirmate pe ceas.';

  @override
  String get hubUnavailable => 'Conținut indisponibil';

  @override
  String get hubUnavailableHint => 'Nu putem confirma ce este stocat pe ceas.';

  @override
  String get hubPrevious => 'Ultima stocare confirmată · istoric';

  @override
  String get hubMissing => 'Transfer neconfirmat';

  @override
  String get hubMissingHint => 'Nu afișăm planul ca stocat fără confirmare.';

  @override
  String get hubUnavailablePrefs =>
      'Ceasul nu este disponibil. Preferințele hardware nu pot fi citite sau modificate în această stare.';

  @override
  String get hubNotChecked =>
      'Preferințele nu pot fi verificate. Se afișează numai ultima configurație confirmată, dacă există.';

  @override
  String get hubUnreadable =>
      'Preferințele salvate nu pot fi citite momentan. Interfața păstrează configurația disponibilă.';

  @override
  String get hubPrivacy =>
      'Profilul și istoricul activităților sunt stocate local. Poți verifica datele salvate, permisiunile și opțiunile de export.';

  @override
  String get hubPrivacyUnknown =>
      'Informațiile de confidențialitate nu sunt disponibile momentan. Nu presupunem existența unui acord de partajare.';

  @override
  String get hubNoVersion =>
      'FORREF Mobile · Athletic Precision. Informația despre versiune nu este disponibilă în acest moment.';

  @override
  String get hubClose => 'Închide';

  @override
  String get hubTo => 'Transfer către ceas';

  @override
  String get hubFrom => 'Transfer de pe ceas';

  @override
  String get hubSending => 'Trimite pe ceas';

  @override
  String get hubReceiving => 'Primește rezultate';

  @override
  String get hubContent => 'Conținutul transferului';

  @override
  String get hubLocalMatch => '1 meci salvat local';

  @override
  String get hubLocalPlan => '1 plan salvat local';

  @override
  String get hubResults => 'Rezultate de pe ceas';

  @override
  String get hubBoth => 'Meciuri și antrenamente';

  @override
  String get hubOpen => 'Deschide FORREF pe ceas și apasă SYNC.';

  @override
  String get hubWaiting => 'În așteptarea ceasului';

  @override
  String get hubWhen => 'Transferul începe când ceasul este disponibil.';

  @override
  String get hubVerify => 'Rezultatele vor fi verificate înainte de salvare.';

  @override
  String get hubAcknowledging => 'Așteptăm confirmarea…';

  @override
  String get hubSent => 'Date transmise';

  @override
  String get hubStoreHint =>
      'Transmiterea nu echivalează cu stocarea confirmată.';

  @override
  String get hubOutcome => 'Rezultat transfer';

  @override
  String get hubSyncTitle => 'Sincronizare';

  @override
  String get hubSuccess => 'Transfer reușit';

  @override
  String get hubSingleMatch => '1 meci stocat pe ceas.';

  @override
  String get hubSinglePlan => '1 plan stocat pe ceas.';

  @override
  String get hubAck => 'Stocare confirmată.';

  @override
  String get hubReceived => 'Rezultate primite';

  @override
  String get hubReceivedMatch => '1 meci salvat pe telefon.';

  @override
  String get hubReceivedPlan => '1 antrenament salvat pe telefon.';

  @override
  String get hubReceiveAck => 'Recepție și salvare confirmate.';

  @override
  String get hubSynced => 'Sincronizare reușită';

  @override
  String get hubBothAck => 'Ambele direcții confirmate.';

  @override
  String get hubFinished => 'Sincronizare încheiată';

  @override
  String get hubZero => '0 trimise · 0 primite';

  @override
  String get hubNothing => 'Ambele dispozitive confirmă lipsa datelor noi.';

  @override
  String get hubAgain => 'Verifică din nou';

  @override
  String get hubDone => 'Gata';

  @override
  String get hubNoStorage => 'Nu putem confirma stocarea pe ceas.';

  @override
  String get hubNoStorageHint => 'Nu marcăm elementele ca stocate.';

  @override
  String get hubNoReceipt => 'Recepție neconfirmată';

  @override
  String get hubNoReceiptHint =>
      'Salvarea sau confirmarea finală nu este verificată.';

  @override
  String get hubKeep => 'Nu ștergem datele sursă neconfirmate.';

  @override
  String get hubDisconnectedHint =>
      'Conexiunea s-a întrerupt în timpul transferului.';

  @override
  String get hubNoConclusion => 'Rezultatul final nu poate fi dedus.';

  @override
  String get hubIncomplete => 'Sincronizare incompletă';

  @override
  String get hubIncompleteHint => 'Rezultatele direcțiilor sunt independente.';

  @override
  String get hubConfirmedOnly => 'Datele confirmate rămân salvate.';

  @override
  String get hubCancel => 'Anulează';

  @override
  String get hubFillName => 'Completează numele';

  @override
  String get hubReceivedLocal => 'Date salvate pe telefon';

  @override
  String get hubReturning => 'Se confirmă recepția…';

  @override
  String get hubNotFinal => 'Încheierea sesiunii nu este încă confirmată.';

  @override
  String get hubDirections => 'Trimite și primește';

  @override
  String get hubInProgress => 'Sincronizare în curs…';

  @override
  String get hubIndependent =>
      'Fiecare direcție necesită confirmare explicită.';

  @override
  String get hubVerifyPair => 'Se conectează…';

  @override
  String hubMatches(num n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n de meciuri',
      few: '$n meciuri',
      one: '1 meci',
    );
    return '$_temp0';
  }

  @override
  String hubPlans(num n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n de planuri',
      few: '$n planuri',
      one: '1 plan',
    );
    return '$_temp0';
  }

  @override
  String hubSessions(num n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n de antrenamente',
      few: '$n antrenamente',
      one: '1 antrenament',
    );
    return '$_temp0';
  }

  @override
  String hubSentSummary(Object content) {
    return 'Trimise: $content';
  }

  @override
  String hubReceivedSummary(Object content) {
    return 'Primite: $content';
  }

  @override
  String hubStoredSummary(Object content) {
    return 'Confirmate: $content';
  }

  @override
  String hubSentBatch(Object content) {
    return '$content trimise.';
  }

  @override
  String hubSavedBatch(Object content) {
    return '$content primite.';
  }

  @override
  String get hubBatchAck => 'Toate stocările sunt confirmate.';

  @override
  String get hubBatchReceipt => 'Toate salvările sunt confirmate.';

  @override
  String get hubIncomingPending => 'Primire: neconfirmată';

  @override
  String hubOutgoingAck(Object content) {
    return 'Trimise și confirmate: $content';
  }

  @override
  String get pViewProgress => 'Înțelege-ți evoluția.';

  @override
  String get pViewFirst => 'Începe să construiești istoricul tău.';

  @override
  String get pViewOverview => 'Overview';

  @override
  String get pViewFitness => 'Fizic';

  @override
  String get pViewMonth => 'Lună';

  @override
  String get pViewDistance => 'Distanță măsurată';

  @override
  String get pViewEligible => 'Activități cu GPS eligibil';

  @override
  String get pViewSourcesLink => 'Vezi sursele și acoperirea';

  @override
  String get pViewImport =>
      'Primele măsurători vor apărea după importul unei activități.';

  @override
  String get pViewEmpty => 'Nicio activitate în perioada selectată';

  @override
  String get pViewConfirmed =>
      'Nicio activitate confirmată în această perioadă.';

  @override
  String get pViewConfirmedPhysical =>
      'Nicio activitate confirmată în perioada selectată.';

  @override
  String get pViewLoading => 'Se încarcă datele perioadei…';

  @override
  String get pViewReadError =>
      'Date indisponibile temporar. Revino după reîncărcare.';

  @override
  String get pViewOffline => 'Offline · date salvate pe telefon';

  @override
  String get pViewRefreshing => 'Actualizare · ultimele date disponibile';

  @override
  String get pViewOneSource => 'Distanța agregată nu este disponibilă.';

  @override
  String get pViewNoGps =>
      'Activitățile sunt înregistrate, dar distanța nu este disponibilă.';

  @override
  String get pViewPartialGps =>
      'Unele activități nu au GPS eligibil. Totalul complet nu poate fi confirmat.';

  @override
  String get pViewPartialActivities => 'Date de activitate parțial disponibile';

  @override
  String get pViewProfessional => 'Activitate profesională';

  @override
  String get pViewPreparation => 'Pregătire fizică';

  @override
  String get pViewTime => 'Timp măsurat';

  @override
  String get pViewFrequency => 'Activități / săpt.';

  @override
  String get pViewWeek => 'S';

  @override
  String get pViewPhysical => 'Indicatori fizici';

  @override
  String get pViewEligibleSessions => '· sesiuni eligibile';

  @override
  String get pViewUnavailable => '· indisponibil';

  @override
  String get pViewPartial => '· acoperire parțială';

  @override
  String get pViewFirstPhysical => 'Nu există încă măsurători eligibile.';

  @override
  String get pViewNoPhysicalGps =>
      'Distanța lipsește. Celelalte măsurători rămân disponibile.';

  @override
  String get pViewNoEligible => 'Nicio măsurătoare fizică eligibilă.';

  @override
  String get pViewPhysicalLoading => 'Se încarcă măsurătorile…';

  @override
  String get pViewPhysicalError => 'Măsurătorile nu pot fi citite momentan.';

  @override
  String get pViewPhysicalOffline => 'Offline · măsurători salvate';

  @override
  String get pViewMatches => 'Meciuri înregistrate';

  @override
  String get pViewEvents => 'Evenimente înregistrate';

  @override
  String get pViewCautions => 'Avertismente';

  @override
  String get pViewSendOffs => 'Eliminări';

  @override
  String get pViewDisclaimer =>
      'Activitate documentată, nu scor al calității arbitrajului.';

  @override
  String get pViewNoMatches => 'Niciun meci înregistrat în perioada selectată.';

  @override
  String get pViewNoEvents => 'Numărul evenimentelor nu poate fi confirmat.';

  @override
  String get pViewAssistant =>
      'Evenimentele sunt afișate numai dacă au fost primite.';

  @override
  String get pViewMatchError => 'Datele nu pot fi verificate momentan.';

  @override
  String get pViewMatchOffline => 'Offline · rapoarte salvate';

  @override
  String get pViewIncomplete => 'Unele rezultate nu sunt încă validate.';

  @override
  String get pViewReports => 'Rapoarte de meci';

  @override
  String get pViewReportHint => 'Analizează evenimentele';

  @override
  String get pViewCoverageHint => 'Înțelege ce includ cifrele';

  @override
  String get pViewCompare => 'Analiză între execuții comparabile';

  @override
  String get pViewHistory => 'Istoric activități';

  @override
  String get pViewHistoryHint => 'Vezi sesiunile înregistrate';

  @override
  String get pViewSources => 'Surse și metodologie';

  @override
  String get pViewOrigin => 'Proveniența datelor';

  @override
  String get pViewSourceHeader => 'Surse & metodologie';

  @override
  String get pViewCoverageInfo =>
      'Aici vezi sursele datelor din perioada selectată și ce măsurători sunt disponibile.';

  @override
  String get pViewProvenance => 'Proveniența metricilor';

  @override
  String get pViewGpsAvailable => 'GPS · doar măsurători eligibile';

  @override
  String get pViewGpsNone => 'GPS · nicio măsurătoare eligibilă';

  @override
  String get pViewGpsPartial => 'GPS · acoperire parțială';

  @override
  String get pViewGpsEmpty => 'GPS · fără date';

  @override
  String get pViewHeartAvailable => 'Senzor cardiac · intervale eligibile';

  @override
  String get pViewHeartNone => 'Senzor cardiac · date indisponibile';

  @override
  String get pViewHeartPartial => 'Senzor cardiac · acoperire parțială';

  @override
  String get pViewHeartEmpty => 'Senzor cardiac · fără date';

  @override
  String get pViewClock => 'Timp';

  @override
  String get pViewDuration => 'Durată măsurată distinct de durata planificată';

  @override
  String get pViewDurationNone => 'Durată măsurată indisponibilă';

  @override
  String get pViewDurationEmpty => 'Durată măsurată · fără date';

  @override
  String get pViewMemory => 'Înregistrări admise din Match Memory';

  @override
  String get pViewMemoryWatch => 'Evenimente înregistrate pe ceas';

  @override
  String get pViewMemoryPartial => 'Match Memory · validare incompletă';

  @override
  String get pViewMemoryEmpty => 'Match Memory · fără date';

  @override
  String get pViewLimits => 'Ce nu putem concluziona';

  @override
  String get pViewLimitDetail =>
      'Lipsa unei măsurători nu înseamnă zero. Numărul de avertismente nu măsoară calitatea arbitrului. Nu calculăm un scor de pregătire fizică sau profesională fără metodologie validată.';

  @override
  String get pViewConcept => 'Performance Insight · Concept';

  @override
  String get pViewEffort => 'Înțelege efortul.';

  @override
  String get pViewProposal =>
      'Analiză asistată de AI, cu acordul tău explicit. Funcționalitate propusă.';

  @override
  String get pViewExplore => 'Explorează conceptul AI';

  @override
  String get pViewAiHeader => 'Analiză AI — concept';

  @override
  String get pViewAiStatus => 'Concept AI · neimplementat';

  @override
  String get pViewInsight => 'Performance Insight';

  @override
  String get pViewAiBrand => 'FORREF / AI';

  @override
  String get pViewAiTitle => 'Înțelege-ți performanța.';

  @override
  String get pViewAiHint =>
      'Explicarea efortului măsurat și identificarea unor direcții de îmbunătățire.';

  @override
  String get pViewControl => 'Controlul datelor îți aparține.';

  @override
  String get pViewSharing =>
      'În produsul propus, poți alege explicit să partajezi metricile eligibile pentru analiză.';

  @override
  String get pViewDemo => 'Acord demonstrativ pentru partajarea metricilor';

  @override
  String get pViewSimulate => 'Simulează acordul';

  @override
  String get pViewPrivacy =>
      'Prototipul nu trimite date către ChatGPT sau alt serviciu și nu generează recomandări reale.';

  @override
  String get pViewInsufficient =>
      'Nu există încă metrici eligibile pentru analiză. Nicio informație nu este transmisă.';

  @override
  String get pViewWithdrawn =>
      'Acordul demonstrativ este retras. Nicio informație nu este transmisă.';

  @override
  String get mViewAll => 'Toate';

  @override
  String get mViewScheduled => 'Programate';

  @override
  String get mViewSubtitle => 'Registrul tău profesional.';

  @override
  String get mViewRegister => 'Registru meciuri';

  @override
  String get mViewSingle => 'meci';

  @override
  String get mViewNone => 'Nu ai încă meciuri';

  @override
  String get mViewNoneInfo =>
      'Pregătește primul meci pentru a crea fișa locală.';

  @override
  String get mViewNoNext => 'Niciun meci programat';

  @override
  String get mViewNoNextInfo =>
      'Poți configura un meci nou sau consulta istoricul.';

  @override
  String get mViewNoFinal => 'Niciun meci finalizat';

  @override
  String get mViewNoFinalInfo =>
      'Rapoartele apar după primirea rezultatelor de pe ceas.';

  @override
  String get mViewLoading => 'Se încarcă registrul';

  @override
  String get mViewLoadingInfo => 'Datele locale sunt în curs de citire.';

  @override
  String get mViewOffline => 'Offline · date disponibile local';

  @override
  String get mViewError => 'Registru indisponibil';

  @override
  String get mViewErrorInfo =>
      'Nu putem verifica datele locale. Nu înseamnă că nu există meciuri.';

  @override
  String get mViewPlanned => 'Programat · netransmis';

  @override
  String get mViewOnWatch => 'Pe ceas · confirmat';

  @override
  String get mViewWaiting => 'Rezultate așteptate de pe ceas';

  @override
  String get mViewApproved => 'Raport aprobat';

  @override
  String get mViewSetup => 'Pregătire meci';

  @override
  String get mViewIdentity => 'Identitatea meciului';

  @override
  String get mViewDraft => 'Ciornă locală';

  @override
  String get mViewPrompt =>
      'Selectează echipele pentru a construi fișa meciului.';

  @override
  String get mViewDifferent => 'Selectează două echipe diferite.';

  @override
  String get mViewRequired => 'Completează datele obligatorii';

  @override
  String get mViewReady => 'Fișă pregătită pentru salvare locală.';

  @override
  String get mViewSaving => 'Salvare în curs';

  @override
  String get mViewInProgress => 'Fișa este în curs de salvare.';

  @override
  String get mViewSave => 'Se salvează…';

  @override
  String get mViewNotSaved => 'Salvare neconfirmată';

  @override
  String get mViewFailure =>
      'Salvarea a eșuat. Datele introduse rămân în ciornă.';

  @override
  String get mViewRetry => 'Reîncearcă salvarea';

  @override
  String get mViewUnsaved => 'Modificări nesalvate';

  @override
  String get mViewUnsavedHint =>
      'Păstrează ciorna sau revino la versiunea salvată.';

  @override
  String get mViewContinue => 'Continuă editarea';

  @override
  String get mViewDiscard => 'Renunță la modificări';

  @override
  String get mViewFixture => 'Datele meciului';

  @override
  String get mViewWhen => 'Data și ora';

  @override
  String get mViewSelectDate => 'Selectează data și ora';

  @override
  String get mViewCompetition => 'Competiție';

  @override
  String get mViewMissing => 'Necompletat';

  @override
  String get mViewGround => 'Teren';

  @override
  String get mViewOptional => 'Opțional';

  @override
  String get mViewConfig => 'Configurația meciului';

  @override
  String get mViewGameRules => 'Regulile meciului';

  @override
  String get mViewHalfShort => 'min / repriză';

  @override
  String get mViewNoExtra => 'Fără prelungiri';

  @override
  String get mViewTeam => 'Brigada de arbitri';

  @override
  String get mViewMain => 'Arbitru central';

  @override
  String get mViewRosters => 'Loturile echipelor';

  @override
  String get mViewParticipants => 'participanți';

  @override
  String get mViewPerson => 'persoană';

  @override
  String get mViewPeople => 'persoane';

  @override
  String get mViewLocal => 'Salvarea nu trimite automat datele pe ceas.';

  @override
  String get mViewSelect => 'Selectare echipă';

  @override
  String get mViewTeams => 'Echipe';

  @override
  String get mViewSearch => 'Caută în bibliotecă';

  @override
  String get mViewHint => 'Nume sau abreviere';

  @override
  String get mViewNoTeam => 'Nicio echipă găsită';

  @override
  String get mViewSearchAgain => 'Verifică numele sau adaugă o echipă nouă.';

  @override
  String get mViewOpponent => 'Echipa adversă trebuie să fie diferită.';

  @override
  String get mViewSelected => 'Echipa deja aleasă';

  @override
  String get mViewNewTeam => 'Adaugă echipă';

  @override
  String get mViewName => 'Nume';

  @override
  String get mViewCode => 'Abreviere (3 caractere)';

  @override
  String get mViewColor => 'Culoare';

  @override
  String get mViewAddSelect => 'Adaugă și selectează';

  @override
  String get mViewDate => 'Data';

  @override
  String get mViewTime => 'Ora';

  @override
  String get mViewExample => 'Ex. Liga a IV-a';

  @override
  String get mViewPlace => 'Teren / locație (opțional)';

  @override
  String get mViewRetain =>
      'Aceste informații sunt păstrate în ciorna meciului.';

  @override
  String get mViewApply => 'Aplică';

  @override
  String get mViewCheckDate => 'Verifică datele';

  @override
  String get mViewInvalidDate =>
      'Introdu o dată și o oră valide înainte de aplicare.';

  @override
  String get mViewRules => 'Reguli';

  @override
  String get mViewDuration => 'Durata planificată';

  @override
  String get mViewExplanation =>
      'Două reprize. Timpul suplimentar se gestionează pe ceas.';

  @override
  String get mViewHalf => 'Durata unei reprize (min)';

  @override
  String get mViewExtra => 'Prelungiri';

  @override
  String get mViewExtraInfo => 'Două reprize suplimentare, dacă sunt necesare.';

  @override
  String get mViewPenalties => 'Lovituri de departajare';

  @override
  String get mViewPenaltiesInfo => 'Conform regulamentului competiției.';

  @override
  String get mViewCheck => 'Confirmă regulile aplicabile competiției.';

  @override
  String get mViewInvalidHalf => 'Durata unei reprize trebuie să fie validă.';

  @override
  String get mViewCheckRules => 'Verifică regulile';

  @override
  String get mViewCrew => 'Brigada';

  @override
  String get mViewRole => 'Rolul tău';

  @override
  String get mViewAuthority =>
      'Identitatea de afișare nu acordă autoritate asupra meciului.';

  @override
  String get mViewSquads => 'Loturi';

  @override
  String get mViewOfficials => 'Oficiali';

  @override
  String get mViewHosts => 'Gazde';

  @override
  String get mViewGuests => 'Oaspeți';

  @override
  String get mViewPlayers => 'Participanți · opțional';

  @override
  String get mViewStaff => 'Personal tehnic · opțional';

  @override
  String get mViewNoPlayers => 'Nu ai adăugat jucători.';

  @override
  String get mViewNoStaff => 'Nu ai adăugat oficiali.';

  @override
  String get mViewAddPlayer => 'Adaugă participant';

  @override
  String get mViewPlayer => 'Participant';

  @override
  String get mViewNumber => 'Număr';

  @override
  String get mViewOptionalName => 'Nume (opțional)';

  @override
  String get mViewStatus => 'Statut';

  @override
  String get mViewOfficial => 'Oficial';

  @override
  String get mViewJob => 'Rol';

  @override
  String get mViewAdd => 'Adaugă';

  @override
  String get mViewSaved => 'Salvat local';

  @override
  String get mViewSheet => 'Fișa meciului';

  @override
  String get mViewMinutes => 'minute / repriză';

  @override
  String get mViewPlan => 'Plan de antrenament';

  @override
  String get mViewInfo => 'Informații salvate';

  @override
  String get mViewNoGround => 'Teren necompletat';

  @override
  String get mViewSend => 'Trimite pe ceas';

  @override
  String get mViewResend => 'Retrimite pe ceas';

  @override
  String get mViewStored => 'Stocat pe ceas';

  @override
  String get mViewAvailable => 'Disponibil pe ceas';

  @override
  String get mViewSending => 'Transfer în curs';

  @override
  String get mViewSendingButton => 'Se transferă…';

  @override
  String get mViewDisconnected => 'Ceas indisponibil';

  @override
  String get mViewConnect => 'Conectează ceasul';

  @override
  String get mViewInterrupted => 'Transfer întrerupt';

  @override
  String get mViewRetrySend => 'Reîncearcă transferul';

  @override
  String get mViewUnconfirmed => 'Stare neconfirmată';

  @override
  String get mViewCheckSend => 'Verifică starea transferului';

  @override
  String get mViewCheckTransfer => 'Verifică transferul';

  @override
  String get mViewDifferentVersions => 'Versiuni diferite';

  @override
  String get mViewUpdate => 'Actualizare necesară';

  @override
  String get mViewPrevious => 'Ceasul păstrează versiunea confirmată anterior.';

  @override
  String get mViewSync => 'Sincronizează versiunea';

  @override
  String get mViewMatchStatus => 'Stare meci';

  @override
  String get mViewLastKnown => 'Ultima stare cunoscută';

  @override
  String get mViewReceived => 'Primit de la ceas';

  @override
  String get mViewPlaying => 'În desfășurare';

  @override
  String get mViewBreak => 'Pauză';

  @override
  String get mViewSuspended => 'Suspendat';

  @override
  String get mViewEnded => 'Finalizat';

  @override
  String get mViewOld => 'Informație istorică. Poate să nu mai fie actuală.';

  @override
  String get mViewSnapshot =>
      'Ultima valoare raportată. Nu este cronometru live.';

  @override
  String get mViewWatchOnly =>
      'Arbitrajul oficial rămâne pe ceas. Telefonul afișează numai date primite.';

  @override
  String get mViewBack => 'Înapoi la detalii';

  @override
  String get mViewPending => 'Rezultatele oficiale nu au fost încă primite.';

  @override
  String get mViewUnknown => 'Stare necunoscută';

  @override
  String get mViewNoStatus => 'Nu există stare verificată';

  @override
  String get mViewUnknownHint => 'Nu deducem starea actuală a meciului.';

  @override
  String get mViewReceiving => 'Se primesc rezultatele';

  @override
  String get mViewMemory => 'Raportul apare după validarea Match Memory.';

  @override
  String get mViewNotValidated => 'Rezultatele nu sunt încă validate.';

  @override
  String get mViewRetrySync => 'Reîncearcă sincronizarea';

  @override
  String get mViewConflict => 'Date nevalidate';

  @override
  String get mViewVerify =>
      'Identitatea sau integritatea datelor trebuie verificată.';

  @override
  String get mViewDetails => 'Vezi detalii sincronizare';

  @override
  String get mViewReport => 'Raport de meci';

  @override
  String get mViewPartial => 'Date parțiale';

  @override
  String get mViewIncomplete => 'Raport incomplet';

  @override
  String get mViewNoGuess =>
      'Nu deducem scorul sau evenimentele lipsă. Verificarea este blocată.';

  @override
  String get mViewCheckSync => 'Verifică sincronizarea';

  @override
  String get mViewDraftReport => 'Ciornă pentru verificare';

  @override
  String get mViewSigned => 'Aprobat de arbitru';

  @override
  String get mViewTimeline => 'Cronologia meciului';

  @override
  String get mViewEvents => 'Evenimente primite';

  @override
  String get mViewGoals => 'Goluri';

  @override
  String get mViewSubs => 'Înlocuiri';

  @override
  String get mViewNoneHere => 'Niciun eveniment în această categorie';

  @override
  String get mViewNoneVerified =>
      'Zero evenimente confirmate de datele primite.';

  @override
  String get mViewUnavailable => 'Evenimente indisponibile';

  @override
  String get mViewNotZero =>
      'Nu putem confirma numărul de evenimente. Nu înseamnă zero.';

  @override
  String get mViewAnonymous => 'Identitate neconfirmată';

  @override
  String get mViewNo => 'Nr.';

  @override
  String get mViewPhysical => 'Efort fizic';

  @override
  String get mViewMeasured => 'Înregistrat pe ceas';

  @override
  String get mViewNoMeasures => 'Măsurători indisponibile';

  @override
  String get mViewNoGps => 'Puls disponibil · GPS neeligibil';

  @override
  String get mViewDistance => 'Distanță';

  @override
  String get mViewPulse => 'Puls mediu';

  @override
  String get mViewMeasuredTime => 'Timp măsurat';

  @override
  String get mViewAnalysis => 'Analiză fizică';

  @override
  String get mViewPerformance => 'Deschide Performance';

  @override
  String get mViewSources => 'Surse și acoperire';

  @override
  String get mViewPreviewAction => 'Previzualizează raportul';

  @override
  String get mViewReview => 'Verificare raport';

  @override
  String get mViewSummary => 'Rezumat meci';

  @override
  String get mViewRead =>
      'Citește raportul și adaugă observațiile tale. Evenimentele oficiale nu pot fi rescrise aici.';

  @override
  String get mViewData => 'Date disponibile';

  @override
  String get mViewValidate => 'Verifică datele înainte de aprobare.';

  @override
  String get mViewNotes => 'Adaugă observații personale…';

  @override
  String get mViewNext => 'Continuă către aprobare';

  @override
  String get mViewBlocked => 'Integritatea datelor neconfirmată';

  @override
  String get mViewBlockedInfo => 'Evenimentele nu se pot valida încă.';

  @override
  String get mViewNoApproval => 'Aprobare indisponibilă';

  @override
  String get mViewApproval => 'Aprobare';

  @override
  String get mViewApproveTitle => 'Aprobare raport';

  @override
  String get mViewFinal => 'Revizuire finală';

  @override
  String get mViewConfirm => 'Confirmarea arbitrului';

  @override
  String get mViewRule =>
      'Aprobarea privește versiunea verificată a raportului. Nu este certificare a organizatorului.';

  @override
  String get mViewNoNotes => 'Nicio observație adăugată.';

  @override
  String get mViewAllowed => 'Aprobarea este permisă după verificarea datelor.';

  @override
  String get mViewEligible => 'Datele necesare verificării sunt disponibile.';

  @override
  String get mViewApprove => 'Aprobă raportul';

  @override
  String get mViewApproving => 'Aprobarea este în curs de salvare.';

  @override
  String get mViewProgress => 'Se salvează aprobarea…';

  @override
  String get mViewNotApproved =>
      'Aprobarea nu a fost salvată. Raportul rămâne neaprobat.';

  @override
  String get mViewRetryApproval => 'Reîncearcă aprobarea';

  @override
  String get mViewPreviewReport => 'Previzualizare raport';

  @override
  String get mViewPreview => 'Previzualizare';

  @override
  String get mViewObservations => 'Observații';

  @override
  String get mViewDraftOnly => 'Ciornă — neaprobată de arbitru.';

  @override
  String get mViewPrint => 'Tipărește previzualizarea';

  @override
  String get mViewPrintInfo => 'Verifică raportul înainte de export.';

  @override
  String get mViewExporting => 'Se pregătește exportul…';

  @override
  String get mViewExportFailed => 'Exportul nu a putut fi confirmat.';

  @override
  String get mViewInternal => 'Aprobare internă · fără certificare externă';

  @override
  String get mViewReportApproved => 'Raport aprobat de arbitru.';

  @override
  String get mViewOnePlayer => 'participant';

  @override
  String get mViewNoResults => 'Niciun rezultat';

  @override
  String get mViewReviewed => 'Finalizat · raport de verificat';

  @override
  String get mViewStoredInfo => 'Confirmare de stocare primită de la ceas.';

  @override
  String get mViewCaution => 'Avertisment';

  @override
  String get mViewRed => 'Eliminare';

  @override
  String get mViewSub => 'Înlocuire';
}
