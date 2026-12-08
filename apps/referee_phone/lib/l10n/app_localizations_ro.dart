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
}
