// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get coachTitle => 'Coach';

  @override
  String get coachStatusBaseline => 'Base';

  @override
  String get coachStatusProgressing => 'In crescita';

  @override
  String get coachStatusHolding => 'Stabile';

  @override
  String get coachStatusStalled => 'In stallo';

  @override
  String get coachStatusDeloading => 'Scarico';

  @override
  String get coachEstimatedOneRepMax => '1RM stimato';

  @override
  String get coachLastTopSet => 'Ultima serie migliore';

  @override
  String coachChangeUp(String percent) {
    return '+$percent% in 4 settimane';
  }

  @override
  String coachChangeDown(String percent) {
    return '−$percent% in 4 settimane';
  }

  @override
  String get coachChangeFlat => 'Invariato in 4 settimane';

  @override
  String get coachNextSession => 'Prossima sessione';

  @override
  String coachWeightTimesReps(String weight, String reps) {
    return '$weight × $reps';
  }

  @override
  String coachRepsRange(int min, int max) {
    return '$min–$max';
  }

  @override
  String coachSecondSet(int reps) {
    return 'Serie 2: punta a $reps+';
  }

  @override
  String coachRepRangeLearned(int min, int max) {
    return 'Ripetizioni $min–$max, ricavate dalle tue sessioni';
  }

  @override
  String coachRepRangeDefault(int min, int max) {
    return 'Ripetizioni $min–$max finché non hai 3 sessioni';
  }

  @override
  String coachWeightStepLearned(String step) {
    return 'Incremento di $step, dai carichi che usi';
  }

  @override
  String coachWeightStepPlates(String step) {
    return 'Incremento di $step, la coppia di dischi più piccola';
  }

  @override
  String get coachWhy => 'Perché?';

  @override
  String get coachWhyTitle => 'Perché questo suggerimento';

  @override
  String coachTrendOneRepMax(int count) {
    return '1RM stimato, ultime $count sessioni';
  }

  @override
  String coachTrendIndex(int count) {
    return 'Andamento della forza, ultime $count sessioni';
  }

  @override
  String get coachTrendAverage =>
      'La linea è la media delle tue ultime 3 sessioni.';

  @override
  String get coachEmptyTitle => 'Ancora nessuna sessione';

  @override
  String get coachEmptyBody =>
      'Registra questo esercizio in un allenamento e il coach ti suggerirà carico e ripetizioni per la prossima volta.';

  @override
  String get coachBaselineTitle => 'Stiamo costruendo la tua base';

  @override
  String coachBaselineBody(int count, int target) {
    return '$count sessioni registrate su $target. Andamento e controllo degli stalli partono dopo $target.';
  }

  @override
  String get coachUnsupported =>
      'Il coach funziona con esercizi a carico × ripetizioni. Questo è a tempo, senza carico o registrato senza un carico reale.';

  @override
  String coachStalledBanner(int sessions) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessioni',
      one: '1 sessione',
    );
    return 'Nessun progresso da $_temp0';
  }

  @override
  String coachRegressedBanner(String percent) {
    return 'Le ultime sessioni sono calate del $percent%';
  }

  @override
  String coachDeloadAdvice(String weight, int reps, int sessions) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessioni',
      one: '1 sessione',
    );
    return 'Consigliato uno scarico: $weight × $reps per $_temp0, tenendo 2–3 ripetizioni di riserva.';
  }

  @override
  String coachDeloadInProgress(int done, int total) {
    return 'Sessione di scarico $done di $total';
  }

  @override
  String get coachStartDeload => 'Inizia lo scarico';

  @override
  String get coachNotNow => 'Non ora';

  @override
  String get coachUse => 'Usa';

  @override
  String get coachLoadError =>
      'Impossibile caricare il coach. Riprova più tardi.';

  @override
  String get coachReasonBaselineSessions =>
      'Si comincia: aggiungi una ripetizione a quelle dell\'ultima volta.';

  @override
  String coachReasonHitTopOfRange(String weight, int reps) {
    return 'L\'ultima volta hai fatto $weight × $reps, il massimo del tuo intervallo. È ora di aumentare il carico.';
  }

  @override
  String coachReasonSecondSetShort(int target) {
    return 'La prima serie ha raggiunto il massimo dell\'intervallo, ma la serie 2 deve arrivare a $target ripetizioni prima di aumentare il carico.';
  }

  @override
  String coachReasonClimbingReps(int reps, int target) {
    return 'L\'ultima volta hai fatto $reps ripetizioni. Aggiungine una prima di aumentare il carico; il tuo intervallo arriva a $target.';
  }

  @override
  String coachReasonBelowRange(int reps, int target) {
    return 'L\'ultima volta hai fatto $reps ripetizioni, sotto il tuo intervallo. Tieni lo stesso carico e punta a $target.';
  }

  @override
  String coachReasonMissedTwice(int target) {
    return 'Due sessioni di fila sotto le $target ripetizioni con questo carico. Scendi di un gradino e risali.';
  }

  @override
  String coachReasonBigStepRepsFirst(String step, int target) {
    return 'Il carico successivo è un salto grande ($step), quindi arriva prima a $target ripetizioni.';
  }

  @override
  String coachReasonStalled(int sessions) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessioni',
      one: '1 sessione',
    );
    return 'Nessun nuovo record da $_temp0.';
  }

  @override
  String coachReasonRegressed(String percent) {
    return 'Le tue ultime sessioni sono del $percent% sotto il tuo meglio con questo carico.';
  }

  @override
  String coachReasonDeloadContinue(int sessions, int target) {
    return 'Sessione di scarico $sessions di $target completata. Tieni leggera anche questa.';
  }

  @override
  String coachReasonDeloadDone(String weight) {
    return 'Scarico completato. Riparti appena sotto i $weight di prima.';
  }

  @override
  String coachReasonLightSessionIgnored(String weight) {
    return 'La tua ultima sessione ($weight) sembrava una giornata leggera, quindi il suggerimento parte da quella precedente.';
  }

  @override
  String coachReasonWelcomeBack(int days, String percent) {
    return 'Sono passati $days giorni dall\'ultima volta che hai fatto questo esercizio, quindi riparti più leggero del $percent%.';
  }

  @override
  String get coachRowTopSet => 'Coach · serie principale';

  @override
  String coachRowSet(int number) {
    return 'Coach · serie $number';
  }

  @override
  String get coachRowDeload => 'Coach · scarico';

  @override
  String coachUseSemantics(String weight, int reps) {
    return 'Inserisci $weight per $reps ripetizioni';
  }

  @override
  String get coachSettingTitle => 'Coach';

  @override
  String get coachSettingSubtitle =>
      'Suggerisce carichi e ripetizioni in base al tuo storico';

  @override
  String coachReasonFeedbackEasier(int agreeing, int sessions) {
    return 'Hai valutato troppo difficili $agreeing degli ultimi $sessions suggerimenti, quindi ora il carico sale solo quando entrambe le serie arrivano al massimo dell\'intervallo.';
  }

  @override
  String coachReasonFeedbackHarder(int agreeing, int sessions) {
    return 'Hai valutato troppo facili $agreeing degli ultimi $sessions suggerimenti, quindi ora il carico sale una ripetizione prima del massimo dell\'intervallo.';
  }

  @override
  String get coachReasonPriorEasier =>
      'Spesso valuti troppo difficili gli altri esercizi, quindi anche qui il carico sale con prudenza.';

  @override
  String get coachReasonPriorHarder =>
      'Spesso valuti troppo facili gli altri esercizi, quindi anche qui il carico sale prima.';

  @override
  String coachReasonLastTooHard(String weight, int reps) {
    return 'L\'ultima volta hai fatto $weight × $reps, il massimo del tuo intervallo, ma l\'hai valutato troppo difficile. Il carico resta lo stesso finché non ti sembra giusto.';
  }

  @override
  String coachReasonLastTooEasy(String weight, int reps) {
    return 'L\'ultima volta hai fatto $weight × $reps e l\'hai valutato troppo facile, quindi ora il carico sale.';
  }

  @override
  String coachRateQuestion(String target) {
    return 'Com\'è andata con $target?';
  }

  @override
  String get coachRateTooEasy => 'Troppo facile';

  @override
  String get coachRateRight => 'Giusto';

  @override
  String get coachRateTooHard => 'Troppo difficile';

  @override
  String coachRateSemantics(String target, String rating) {
    return 'Valuta $target: $rating';
  }

  @override
  String coachRatedNoted(String rating) {
    return 'Annotato: $rating. Il coach ne terrà conto dalla prossima sessione.';
  }

  @override
  String get coachRateChange => 'Cambia';

  @override
  String get coachLearnedTitle => 'Cosa ha imparato il coach';

  @override
  String get coachLearnedNone =>
      'Dopo le tue serie, valuta il suggerimento (troppo facile, giusto o troppo difficile) e il coach si adatterà a te.';

  @override
  String coachLearnedCareful(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count valutazioni di questo esercizio',
      one: '1 valutazione di questo esercizio',
    );
    return '$_temp0 finora. Per te il carico sale con più prudenza.';
  }

  @override
  String coachLearnedStandard(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count valutazioni di questo esercizio',
      one: '1 valutazione di questo esercizio',
    );
    return '$_temp0 finora. Ancora nessuna tendenza chiara, quindi valgono le regole standard; la tua ultima valutazione conta comunque.';
  }

  @override
  String coachLearnedPush(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count valutazioni di questo esercizio',
      one: '1 valutazione di questo esercizio',
    );
    return '$_temp0 finora. Per te il carico sale prima.';
  }

  @override
  String get coachTunedToRatings => 'Adattato alle tue valutazioni';

  @override
  String coachReasonMissedEaseOff(int reps, int target) {
    return 'L\'ultima volta hai fatto $reps ripetizioni, sotto l\'obiettivo di $target. Le tue valutazioni dicono di andarci piano, quindi scendi di un gradino e risali.';
  }

  @override
  String get settingsLanguage => 'Lingua';

  @override
  String get settingsLanguageSystem => 'Sistema';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageItalian => 'Italiano';

  @override
  String coachRowSetOptional(int number) {
    return 'Coach · serie $number (facoltativa)';
  }

  @override
  String coachRepsAtLeast(int reps) {
    return '$reps+';
  }

  @override
  String coachSetOnPlan(int set) {
    return 'La serie $set è andata come previsto: continua così.';
  }

  @override
  String coachSetFatigue(int set, int reps) {
    String _temp0 = intl.Intl.pluralLogic(
      reps,
      locale: localeName,
      other: '$reps ripetizioni',
      one: '1 ripetizione',
    );
    return 'Serie $set: $_temp0. Stesso carico, meno il tuo calo abituale.';
  }

  @override
  String coachSetFatigueLighter(int target) {
    String _temp0 = intl.Intl.pluralLogic(
      target,
      locale: localeName,
      other: '$target ripetizioni',
      one: '1 ripetizione',
    );
    return 'Con questo carico la prossima serie arriverebbe a circa $_temp0, quindi alleggerisci.';
  }

  @override
  String coachSetFeltEasy(int set) {
    return 'La serie $set è stata facile: resta qui e punta al massimo dell\'intervallo.';
  }

  @override
  String coachSetStepUp(int set) {
    return 'La serie $set è stata facile, quindi annulla la riduzione prudente di oggi.';
  }

  @override
  String coachSetFeltHard(int set) {
    return 'La serie $set è stata più dura del solito, quindi prevedi una ripetizione in meno.';
  }

  @override
  String coachSetShortHold(int set, int reps, int target) {
    return 'La serie $set ha fatto $reps su $target: stesso carico, obiettivo realistico.';
  }

  @override
  String coachSetShortLighter(int set, int reps, int target) {
    return 'La serie $set ha fatto $reps su $target, quindi alleggerisci.';
  }

  @override
  String coachSetFailedHold(int set, int reps) {
    String _temp0 = intl.Intl.pluralLogic(
      reps,
      locale: localeName,
      other: '$reps ripetizioni',
      one: '1 ripetizione',
    );
    return 'La serie $set si è fermata a $_temp0. Recupera di più e tieni il carico.';
  }

  @override
  String coachSetFailedLighter(int set, int reps) {
    String _temp0 = intl.Intl.pluralLogic(
      reps,
      locale: localeName,
      other: '$reps ripetizioni',
      one: '1 ripetizione',
    );
    return 'La serie $set si è fermata a $_temp0, quindi alleggerisci e recupera di più.';
  }

  @override
  String get coachWhySetTitle => 'Perché questa serie';

  @override
  String get coachSessionPlanTitle => 'Piano di oggi';

  @override
  String coachSetStepDownWhy(String step, String weight) {
    return '$step in meno, a $weight.';
  }

  @override
  String coachSetStepUpWhy(String weight) {
    return 'Torna a $weight.';
  }

  @override
  String coachFatigueLearned(int count, String drop) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'circa $drop ripetizioni',
      one: 'circa 1 ripetizione',
    );
    return 'In questo esercizio di solito perdi $_temp0 da una serie all\'altra.';
  }

  @override
  String coachFatigueDefault(int count, String drop) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'circa $drop ripetizioni',
      one: 'circa 1 ripetizione',
    );
    return 'Lo storico non basta ancora, quindi il coach presume un calo di $_temp0 per serie.';
  }

  @override
  String coachUsualSets(int sets) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets serie allenanti',
      one: '1 serie allenante',
    );
    return 'Di solito fai $_temp0 in questo esercizio.';
  }

  @override
  String coachSetsDoneWhy(int sets) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: 'Hai fatto le tue solite $sets serie',
      one: 'Hai fatto la tua solita serie',
    );
    return '$_temp0: un\'altra è facoltativa.';
  }

  @override
  String coachRestWhy(String time) {
    return 'Recupero consigliato: $time. Esercizi multiarticolari e serie dure ne richiedono di più.';
  }

  @override
  String coachRestButton(String time) {
    return 'Recupero $time';
  }

  @override
  String coachRestSemantics(String time) {
    return 'Avvia un recupero di $time';
  }

  @override
  String coachRpeChip(int set) {
    return 'RPE serie $set';
  }

  @override
  String coachRpeChipValue(int set, String rpe) {
    return 'Serie $set · RPE $rpe';
  }

  @override
  String get coachTabOffTitle => 'Il coach è disattivato';

  @override
  String get coachTabOffBody =>
      'Attivalo nelle Impostazioni per avere il prossimo allenamento consigliato e un quadro dei tuoi esercizi.';

  @override
  String get coachTabOpenSettings => 'Apri Impostazioni';

  @override
  String get coachNextWorkout => 'Prossimo allenamento';

  @override
  String coachNextLastDone(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni fa',
      one: 'ieri',
      zero: 'oggi',
    );
    return 'Ultima volta $_temp0';
  }

  @override
  String get coachNextNotRecent => 'Non fatto nelle ultime 8 settimane';

  @override
  String coachNextRested(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    return 'I suoi muscoli riposano in media da $_temp0';
  }

  @override
  String get coachNextNoTarget => 'Ancora nessun obiettivo';

  @override
  String coachNextMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count altri esercizi',
      one: '+1 altro esercizio',
    );
    return '$_temp0';
  }

  @override
  String get coachNextStart => 'Inizia allenamento';

  @override
  String get coachNextContinue => 'Continua allenamento';

  @override
  String get coachNextNoTemplatesTitle => 'Ancora nessuna scheda';

  @override
  String get coachNextNoTemplatesBody =>
      'Salva i tuoi allenamenti come schede e il coach sceglierà quale fare dopo.';

  @override
  String get coachNextOpenTemplates => 'Apri le schede';

  @override
  String get coachBoardTitle => 'I tuoi esercizi';

  @override
  String get coachBoardSubtitle =>
      'Allenati nelle ultime 8 settimane, prima quelli da seguire';

  @override
  String get coachBoardEmpty =>
      'Qui compaiono gli esercizi con peso e ripetizioni che alleni.';

  @override
  String get coachStatusDeloadDue => 'Scarico consigliato';

  @override
  String get coachStatusWelcomeBack => 'Rientro da una pausa';

  @override
  String coachBoardChangeUp(String percent) {
    return '+$percent%';
  }

  @override
  String coachBoardChangeDown(String percent) {
    return '−$percent%';
  }

  @override
  String get progressLogWeight => 'Registra peso';

  @override
  String get coachNextStartFailed => 'Impossibile avviare l\'allenamento.';

  @override
  String get coachReviewTitle => 'Questa settimana';

  @override
  String coachReviewWeekOf(String date, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'ancora $days giorni',
      one: 'ultimo giorno',
    );
    return 'Settimana del $date · $_temp0';
  }

  @override
  String get coachReviewWorkouts => 'Allenamenti';

  @override
  String coachReviewUsually(String count) {
    return 'di solito $count';
  }

  @override
  String get coachReviewNewBests => 'Nuovi record';

  @override
  String get coachReviewStalled => 'In stallo';

  @override
  String get coachReviewNoHistory =>
      'Il riepilogo confronta questa settimana con la tua media quando avrai allenamenti in almeno due delle ultime quattro settimane.';

  @override
  String get coachReviewAllGood => 'Niente da correggere questa settimana.';

  @override
  String get coachReviewGroupsTitle => 'Serie per gruppo muscolare';

  @override
  String coachReviewGroupSets(int sets, String usual) {
    return '$sets / $usual';
  }

  @override
  String get coachReviewGuideline =>
      'Una linea guida comune è 10–20 serie a settimana per gruppo muscolare. Conta di più la tua media.';

  @override
  String get coachReviewShowAll => 'Mostra tutti';

  @override
  String get coachReviewShowLess => 'Mostra meno';

  @override
  String coachReviewRecord(String exercise, String set) {
    return 'Nuovo record · $exercise $set';
  }

  @override
  String coachReviewVolumeTitle(String group) {
    return '$group è indietro questa settimana';
  }

  @override
  String coachReviewVolumeBody(int sets, String usual) {
    return '$sets delle solite $usual serie finora';
  }

  @override
  String coachReviewAlso(String groups) {
    return 'Indietro anche: $groups';
  }

  @override
  String coachReviewSessionsTitle(int done, String usual) {
    return '$done dei soliti $usual allenamenti';
  }

  @override
  String coachReviewSessionsBody(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Ancora $days giorni questa settimana',
      one: 'Oggi è l\'ultimo giorno della settimana',
    );
    return '$_temp0';
  }

  @override
  String coachReviewDeloadTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count esercizi richiedono uno scarico',
      one: '1 esercizio richiede uno scarico',
    );
    return '$_temp0';
  }

  @override
  String coachReviewDeloadBody(String exercise, int sessions) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessioni',
      one: '1 sessione',
    );
    return '$exercise è in stallo da $_temp0';
  }

  @override
  String coachReviewRepeat(String date) {
    return 'Ripeti l\'allenamento del $date';
  }

  @override
  String coachReviewStartTemplate(String template) {
    return 'Inizia $template';
  }

  @override
  String coachReviewOpenExercise(String exercise) {
    return 'Apri $exercise';
  }

  @override
  String get coachReviewDismiss => 'Nascondi fino alla prossima settimana';

  @override
  String coachReasonDeloadWeek(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'mancano $days giorni',
      one: 'manca 1 giorno',
      zero: 'ultimo giorno',
    );
    return 'Settimana di scarico, $_temp0: 10% più leggero, circa un terzo di serie in meno, 2–3 ripetizioni di margine.';
  }

  @override
  String coachReasonDeloadWeekDone(String weight) {
    return 'Settimana di scarico finita. Si torna a $weight.';
  }

  @override
  String get coachDeloadWeekTitle => 'Settimana di scarico';

  @override
  String coachDeloadWeekBody(String date) {
    return 'Ogni esercizio 10% più leggero, circa un terzo di serie in meno, 2–3 ripetizioni di margine. La progressione normale riprende $date.';
  }

  @override
  String get coachDeloadWeekEnd => 'Termina lo scarico';

  @override
  String get coachDeloadWeekEndTitle =>
      'Terminare oggi la settimana di scarico?';

  @override
  String get coachDeloadWeekEndBody =>
      'Da oggi il coach torna alla progressione normale.';

  @override
  String get coachDeloadWeekEndConfirm => 'Termina';

  @override
  String coachDeloadAdviceTitle(int stalled, int main) {
    return '$stalled dei tuoi $main esercizi principali sono in stallo';
  }

  @override
  String coachDeloadAdviceBody(String lifts) {
    return '$lifts. Una settimana 10% più leggera, con circa un terzo di serie in meno, di solito li rimette in moto.';
  }

  @override
  String get coachDeloadAdviceStart => 'Inizia la settimana di scarico';

  @override
  String get coachDeloadStripLabel =>
      'Giorni di scarico, poi si torna alla normalità';

  @override
  String get coachReasonReadinessSleep =>
      'Hai dormito male, quindi parti un passo più leggero.';

  @override
  String get coachReasonReadinessSoreness =>
      'Muscoli ancora indolenziti, quindi parti un passo più leggero.';

  @override
  String get coachReasonReadinessEnergy =>
      'Poca energia, quindi parti un passo più leggero.';

  @override
  String get coachReasonReadinessSeveral =>
      'Giornata no, quindi parti un passo più leggero.';

  @override
  String coachReasonReadinessIgnored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count finora',
      one: '1 finora',
    );
    return 'Non sei al meglio, ma le tue giornate no di solito vanno bene ($_temp0), quindi il piano resta.';
  }

  @override
  String get readinessTitle => 'Come ti senti oggi?';

  @override
  String get readinessSubtitle =>
      'Tre tocchi. Nelle giornate no il coach ti fa partire un passo più leggero.';

  @override
  String get readinessSleep => 'Sonno';

  @override
  String get readinessSleepBad => 'Male';

  @override
  String get readinessSleepOk => 'Così così';

  @override
  String get readinessSleepGood => 'Bene';

  @override
  String get readinessSoreness => 'Indolenzimento';

  @override
  String get readinessSorenessBad => 'Molto';

  @override
  String get readinessSorenessOk => 'Un po\'';

  @override
  String get readinessSorenessGood => 'Per niente';

  @override
  String get readinessEnergy => 'Energia';

  @override
  String get readinessEnergyBad => 'Poca';

  @override
  String get readinessEnergyOk => 'Normale';

  @override
  String get readinessEnergyGood => 'Tanta';

  @override
  String get readinessSkip => 'Salta';

  @override
  String get readinessSave => 'Salva';

  @override
  String get readinessSettingTitle => 'Chiedi come mi sento prima di allenarmi';

  @override
  String get readinessSettingSubtitle =>
      'Sonno, indolenzimento, energia: in una giornata no si parte un passo più leggeri';

  @override
  String get coachResetTitle => 'Azzera ciò che il coach ha imparato';

  @override
  String get coachResetAllSubtitle =>
      'Elimina le tue valutazioni dei suggerimenti';

  @override
  String get coachResetConfirmTitle => 'Azzerare ciò che il coach ha imparato?';

  @override
  String coachResetExerciseBody(int count, String exercise) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Le tue $count valutazioni',
      one: 'La tua valutazione',
    );
    String _temp1 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'verranno eliminate',
      one: 'verrà eliminata',
    );
    return '$_temp0 dei suggerimenti per $exercise $_temp1 e il coach torna alle regole standard. I tuoi allenamenti restano.';
  }

  @override
  String coachResetAllBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Tutte le $count valutazioni dei suggerimenti del coach verranno eliminate',
      one: 'La tua valutazione dei suggerimenti del coach verrà eliminata',
    );
    return '$_temp0 e il coach torna alle regole standard. Allenamenti e check-in restano.';
  }

  @override
  String get coachResetNothing =>
      'Nessuna valutazione: il coach usa le regole standard.';

  @override
  String get coachResetConfirm => 'Azzera';

  @override
  String get coachResetDone => 'Il coach riparte da zero.';
}
