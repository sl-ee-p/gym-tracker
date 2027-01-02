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
  String coachChangeUp(String percent, String span) {
    return '+$percent% in $span';
  }

  @override
  String coachChangeDown(String percent, String span) {
    return '−$percent% in $span';
  }

  @override
  String coachChangeFlat(String span) {
    return 'Invariato in $span';
  }

  @override
  String coachSpanDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count giorni',
      one: '1 giorno',
    );
    return '$_temp0';
  }

  @override
  String coachSpanWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count settimane',
      one: '1 settimana',
    );
    return '$_temp0';
  }

  @override
  String coachPlatesPerSide(String plates) {
    return '$plates per lato';
  }

  @override
  String get coachPlatesEmptyBar => 'Solo bilanciere';

  @override
  String get coachWarmupChip => 'Serie di riscaldamento';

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
  String get coachRepRangeBlock =>
      'Le ripetizioni di questa settimana vengono dal blocco lineare';

  @override
  String coachRepRangeOwn(int min, int max) {
    return 'Ripetizioni $min–$max, scelte da te';
  }

  @override
  String coachRepRangeOwnBothSides(int min, int max, int sideMin, int sideMax) {
    return 'Ripetizioni $min–$max, scelte da te: $sideMin–$sideMax per lato';
  }

  @override
  String coachTargetAtRpe(String target, String rpe) {
    return '$target a RPE $rpe';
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
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessioni registrate su $target.',
      one: '1 sessione registrata su $target.',
    );
    return '$_temp0 Andamento e controllo degli stalli partono dopo $target.';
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
  String get coachStartDeload => 'Inizia lo scarico';

  @override
  String get coachNotNow => 'Non ora';

  @override
  String get coachUse => 'Usa';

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
  String coachReasonOwnRangeLighter(String weight, int reps, int target) {
    return 'L’ultima volta hai fatto $weight × $reps. Il tuo intervallo parte da $target, quindi il carico scende a uno adatto.';
  }

  @override
  String coachReasonBlockLight(int week, int weeks) {
    return 'Settimana $week di $weeks del blocco lineare: leggera, con una ripetizione di margine.';
  }

  @override
  String coachReasonBlockBest(int week, int weeks) {
    return 'Settimana $week di $weeks del blocco lineare: al livello del tuo meglio recente.';
  }

  @override
  String coachReasonBlockPeak(int week, int weeks) {
    return 'Settimana $week di $weeks del blocco lineare: la più pesante. Prova a fare una ripetizione in più del tuo meglio.';
  }

  @override
  String get coachReasonBlockShort =>
      'Per due sessioni di fila le ripetizioni sono state meno del previsto, quindi il resto del blocco è di un gradino più leggero.';

  @override
  String coachReasonBlockDone(String weight) {
    return 'Il blocco lineare è finito, con $weight per poche ripetizioni. Con le tue ripetizioni di sempre, quella forza vale questo carico.';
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
  String coachReasonWelcomeBackReps(int days) {
    return 'Sono passati $days giorni dall\'ultima volta che hai fatto questo esercizio, quindi riparti con meno ripetizioni.';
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
  String get coachReasonLoggedEasier =>
      'Le ultime sessioni e valutazioni dicono che è stato impegnativo, quindi ora il carico sale solo quando entrambe le serie arrivano al massimo dell\'intervallo.';

  @override
  String get coachReasonLoggedHarder =>
      'Le ultime sessioni e valutazioni dicono che hai ancora margine, quindi ora il carico sale una ripetizione prima del massimo dell\'intervallo.';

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
  String get coachRateTooEasyInline => 'troppo facile';

  @override
  String get coachRateRightInline => 'giusto';

  @override
  String get coachRateTooHardInline => 'troppo difficile';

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
  String get coachConfidenceHigh => 'Affidabilità alta';

  @override
  String get coachConfidenceModerate => 'Affidabilità media';

  @override
  String get coachConfidenceLow => 'Affidabilità bassa';

  @override
  String coachConfidenceLine(String level, String reasons) {
    return '$level: $reasons.';
  }

  @override
  String get coachConfidenceUnsupported => 'ancora nessun dato su cui basarsi';

  @override
  String coachConfidenceBaseline(int sessions) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessioni registrate',
      one: '1 sessione registrata',
    );
    return 'solo $_temp0 finora';
  }

  @override
  String coachConfidenceWelcomeBack(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    return '$_temp0 di pausa, quindi si riparte con una stima prudente';
  }

  @override
  String get coachConfidenceLoggingChanged =>
      'i numeri sono cambiati di colpo, come se ora registrassi questo esercizio in modo diverso';

  @override
  String coachConfidenceSessions(int sessions, int weeks) {
    String _temp0 = intl.Intl.pluralLogic(
      sessions,
      locale: localeName,
      other: '$sessions sessioni',
      one: '1 sessione',
    );
    return '$_temp0 nelle ultime $weeks settimane';
  }

  @override
  String coachConfidenceLongGap(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    return 'ultimo allenamento $_temp0 fa';
  }

  @override
  String coachConfidenceBodyWeightOld(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    return 'l\'ultima pesata è di $_temp0 fa';
  }

  @override
  String get coachConfidenceBodyWeightUndated =>
      'nessuna pesata registrata, quindi vale il peso del tuo profilo';

  @override
  String get coachConfidenceRatingDisagrees =>
      'la tua ultima valutazione e le ripetizioni fatte dicono cose diverse';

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
  String coachLearnedContext(String percent, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count allenamenti',
      one: '1 allenamento',
    );
    return 'Le tue serie dopo altro lavoro per gli stessi muscoli sono state più deboli del $percent% a serie, su $_temp0.';
  }

  @override
  String coachLearnedReadinessLess(String percent, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count check-in',
      one: '1 check-in',
    );
    return 'Nelle giornate no hai sollevato il $percent% in meno, $_temp0.';
  }

  @override
  String coachLearnedReadinessMore(String percent, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count check-in',
      one: '1 check-in',
    );
    return 'Nelle giornate no hai sollevato il $percent% in più, $_temp0.';
  }

  @override
  String coachLearnedReadinessSame(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count check-in',
      one: '1 check-in',
    );
    return 'Nelle giornate no hai sollevato circa lo stesso, $_temp0.';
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
  String coachRestOwnWhy(String time) {
    return 'Il tuo recupero per questo esercizio: $time.';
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
  String get coachNextOrder =>
      'Questi pesi presuppongono quest\'ordine degli esercizi.';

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
  String get coachNextNoTemplatesTitle => 'Ancora nessun modello';

  @override
  String get coachNextNoTemplatesBody =>
      'Salva i tuoi allenamenti come modelli e il coach sceglierà quale fare dopo.';

  @override
  String get coachNextOpenTemplates => 'Apri i modelli';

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
  String coachReviewDeloadLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count settimane di scarico non sono contate nella tua media.',
      one: 'Una settimana di scarico non è contata nella tua media.',
    );
    return '$_temp0';
  }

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
  String coachReviewRepeatNamed(String name, String date) {
    return 'Ripeti $name ($date)';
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
  String coachReasonDeloadWeekReps(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'mancano $days giorni',
      one: 'manca 1 giorno',
      zero: 'ultimo giorno',
    );
    return 'Settimana di scarico, $_temp0: stesso peso, meno ripetizioni, circa un terzo di serie in meno, 2–3 ripetizioni di margine.';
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
  String coachReasonContextLighter(int sets, int last) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets serie',
      one: '1 serie',
    );
    return 'Un passo più leggero: $_temp0 per gli stessi muscoli prima di questo esercizio oggi, $last nella sessione su cui si basa.';
  }

  @override
  String coachReasonContextHeavier(int sets, int last) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets serie',
      one: '1 serie',
      zero: 'nessuna serie',
    );
    return 'Un passo più pesante: $_temp0 per gli stessi muscoli prima di questo esercizio oggi, $last nella sessione su cui si basa.';
  }

  @override
  String coachReasonContextIgnored(int sets, int last) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets serie',
      one: '1 serie',
      zero: 'Nessuna serie',
    );
    return '$_temp0 per gli stessi muscoli prima di questo esercizio oggi, $last nella sessione su cui si basa. Non serve un altro peso, quindi il piano resta.';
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
    return '$_temp0 dei suggerimenti per $exercise $_temp1 e il coach torna alle regole standard. I tuoi allenamenti restano. Da Impostazioni → Backup puoi annullare per 7 giorni.';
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
    return '$_temp0 e il coach torna alle regole standard. Allenamenti e check-in restano. Da Impostazioni → Backup puoi annullare per 7 giorni.';
  }

  @override
  String get coachResetNothing =>
      'Nessuna valutazione: il coach usa le regole standard.';

  @override
  String get coachResetConfirm => 'Azzera';

  @override
  String get coachResetDone => 'Il coach riparte da zero.';

  @override
  String coachResetFailed(String error) {
    return 'Azzeramento non riuscito, non è cambiato nulla: $error';
  }

  @override
  String get appLoading => 'Caricamento di PlateLog...';

  @override
  String get appInitFailed => 'Impossibile avviare l\'app';

  @override
  String get appInitRestart => 'Riavvia l\'applicazione';

  @override
  String get safeModeTitle => 'PlateLog non è riuscita ad aggiornare i dati';

  @override
  String get safeModeBody =>
      'Questa versione dell’app doveva aggiornare il modo in cui i dati sono salvati, e l’aggiornamento non è riuscito. I dati sono stati rimessi esattamente com’erano, quindi non si è perso nulla. Esporta il file del database per conservarne una copia e invia l’errore qui sotto allo sviluppatore. Aggiornare di nuovo l’app potrebbe risolvere.';

  @override
  String get safeModeBodyOpen =>
      'PlateLog non è riuscita ad aprire il file che contiene i dati. È stato lasciato com’è. Esportalo per conservarne una copia e invia l’errore qui sotto allo sviluppatore.';

  @override
  String get safeModeExport => 'Esporta il file del database';

  @override
  String safeModeExported(String location) {
    return 'Salvato in $location';
  }

  @override
  String get safeModeCopyError => 'Copia l’errore';

  @override
  String get safeModeCopied => 'Errore copiato';

  @override
  String get commonRetry => 'Riprova';

  @override
  String get navHome => 'Home';

  @override
  String get navWorkout => 'Allenamento';

  @override
  String get navExercises => 'Esercizi';

  @override
  String get navProgress => 'Progressi';

  @override
  String get homeCustomise => 'Personalizza la home';

  @override
  String homeWelcome(String name) {
    return 'Bentornato, $name!';
  }

  @override
  String homeCurrentWeight(String weight) {
    return 'Peso attuale: $weight';
  }

  @override
  String get homeActiveWorkout => 'Allenamento in corso';

  @override
  String get homeWorkoutInProgress => 'Allenamento in corso';

  @override
  String homeDuration(String duration) {
    return 'Durata: $duration';
  }

  @override
  String get commonContinueWorkout => 'Continua allenamento';

  @override
  String get homeReady => 'Pronti ad allenarsi?';

  @override
  String get homeReadyBody =>
      'Inizia un allenamento per registrare i tuoi progressi.';

  @override
  String get commonStartWorkout => 'Inizia allenamento';

  @override
  String get homeQuickActions => 'Azioni rapide';

  @override
  String get homeLogWeight => 'Registra peso';

  @override
  String get shortcutFood => 'Aggiungi cibo';

  @override
  String get homeViewProgress => 'Progressi';

  @override
  String get homeBrowseExercises => 'Esercizi';

  @override
  String get commonSettings => 'Impostazioni';

  @override
  String get commonTemplates => 'Modelli';

  @override
  String get homeRecentWorkouts => 'Allenamenti recenti';

  @override
  String get commonWorkoutUnnamed => 'Allenamento';

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String durationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get commonToday => 'Oggi';

  @override
  String get commonYesterday => 'Ieri';

  @override
  String commonDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni fa',
      one: '1 giorno fa',
    );
    return '$_temp0';
  }

  @override
  String get homeEmptyTitle => 'La tua home è vuota';

  @override
  String get homeEmptyBody =>
      'Tutte le sezioni sono nascoste. Riattivane qualcuna per vederla qui.';

  @override
  String get workoutOptions => 'Opzioni allenamento';

  @override
  String get workoutComplete => 'Termina allenamento';

  @override
  String get workoutCancel => 'Annulla allenamento';

  @override
  String get workoutNoneActive => 'Nessun allenamento in corso';

  @override
  String get workoutNoneActiveBody =>
      'Inizia un allenamento per registrare i tuoi esercizi';

  @override
  String get workoutStartFromTemplate => 'Inizia da un modello';

  @override
  String get workoutAddExerciseTooltip => 'Aggiungi esercizio';

  @override
  String get workoutAddSupersetTooltip => 'Aggiungi superserie';

  @override
  String workoutExerciseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count esercizi',
      one: '1 esercizio',
    );
    return '$_temp0';
  }

  @override
  String workoutSetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serie',
      one: '1 serie',
    );
    return '$_temp0';
  }

  @override
  String get workoutEmptyTitle => 'Aggiungi il primo esercizio';

  @override
  String get workoutEmptyBody => 'Tocca + per iniziare';

  @override
  String get workoutAddFirstExercise => 'Aggiungi esercizio';

  @override
  String get workoutSuperset => 'Superserie';

  @override
  String get restTimerTitle => 'Recupero';

  @override
  String workoutSetSaveFailed(String error) {
    return 'Impossibile salvare la serie: $error';
  }

  @override
  String workoutSetDeleteFailed(String error) {
    return 'Impossibile eliminare la serie: $error';
  }

  @override
  String workoutFinishFailed(String error) {
    return 'Impossibile terminare l’allenamento: $error';
  }

  @override
  String get workoutDiscardEmptyTitle => 'Terminare un allenamento vuoto?';

  @override
  String get workoutDiscardEmptyBody =>
      'Questo allenamento non ha serie. Vuoi scartarlo o continuare?';

  @override
  String get workoutDiscard => 'Scarta';

  @override
  String templatesDeleteFailed(String error) {
    return 'Impossibile eliminare il modello: $error';
  }

  @override
  String commonSaveFailed(String error) {
    return 'Impossibile salvare: $error';
  }

  @override
  String workoutWarmupsFailed(String error) {
    return 'Impossibile registrare il riscaldamento: $error';
  }

  @override
  String get workoutCompleteConfirm => 'Vuoi terminare questo allenamento?';

  @override
  String get commonCancel => 'Annulla';

  @override
  String get workoutCompleteConfirmButton => 'Termina';

  @override
  String get workoutBackupFailed =>
      'Backup automatico non riuscito: l\'allenamento è salvato.';

  @override
  String get commonDetails => 'Dettagli';

  @override
  String get workoutBackupFailedTitle => 'Backup non riuscito';

  @override
  String workoutBackupShrank(String what) {
    return 'Questo backup contiene molto meno del precedente: $what. Tutti i backup precedenti sono stati conservati. Vedi Impostazioni → Backup.';
  }

  @override
  String workoutBackfillHeader(String date, String time) {
    return 'Registri il $date, $time';
  }

  @override
  String get workoutBackfillDuration => 'Quanto è durato';

  @override
  String get workoutBackfillMinutes => 'min';

  @override
  String get commonUnknownError => 'Errore sconosciuto';

  @override
  String get commonOk => 'OK';

  @override
  String get workoutCancelConfirm =>
      'Vuoi annullare questo allenamento? Tutti i progressi andranno persi.';

  @override
  String get workoutKeep => 'Continua';

  @override
  String get workoutAddExercise => 'Aggiungi esercizio';

  @override
  String workoutExerciseAdded(String exercise) {
    return '$exercise aggiunto all\'allenamento';
  }

  @override
  String get workoutAddSuperset => 'Aggiungi superserie';

  @override
  String workoutSupersetAdded(int count) {
    return '$count esercizi aggiunti come superserie';
  }

  @override
  String get workoutGroupWith => 'Raggruppa con…';

  @override
  String setRpeValue(String value) {
    return 'RPE $value';
  }

  @override
  String get setAdd => 'Aggiungi serie';

  @override
  String get setRpe => 'RPE';

  @override
  String get setWarmup => 'Riscaldamento';

  @override
  String get setWeight => 'Peso';

  @override
  String get plateCalculatorTitle => 'Calcolo dischi';

  @override
  String get validationRequired => 'Obbligatorio';

  @override
  String get validationInvalid => 'Non valido';

  @override
  String get setReps => 'Ripetizioni';

  @override
  String lastSessionAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni fa',
      one: 'ieri',
      zero: 'oggi',
    );
    return 'Ultima volta · $_temp0';
  }

  @override
  String lastSessionOn(String date) {
    return 'Ultima volta · $date';
  }

  @override
  String get setPartialsShort => 'Parz.';

  @override
  String get setPartials => 'Parziali';

  @override
  String get setMinutes => 'Minuti';

  @override
  String get setSeconds => 'Secondi';

  @override
  String get validationMax59 => 'Max 59';

  @override
  String get setNotesOptional => 'Note (facoltative)';

  @override
  String get setNoteChip => 'Nota';

  @override
  String setSameAsLast(String weight) {
    return 'Come l’ultima: $weight';
  }

  @override
  String setLastTime(String weight) {
    return 'Ultima volta: $weight';
  }

  @override
  String get lastSessionFill => 'Copia nei campi';

  @override
  String setNextExercise(String exercise) {
    return 'Prossimo: $exercise';
  }

  @override
  String get oddSetTitle => 'È giusto?';

  @override
  String oddSetMost(String most) {
    return 'Il massimo finora in questo esercizio: $most';
  }

  @override
  String get oddSetCorrect => 'Correggi';

  @override
  String setRestStarted(String time) {
    return 'Recupero avviato: $time';
  }

  @override
  String get setStepOneRep => '1 rip.';

  @override
  String setStepLess(String field, String amount) {
    return '$field: $amount in meno';
  }

  @override
  String setStepMore(String field, String amount) {
    return '$field: $amount in più';
  }

  @override
  String get commonClear => 'Cancella';

  @override
  String setQuickRest(int seconds) {
    return 'Recupero breve ($seconds s)';
  }

  @override
  String get setAdded => 'Serie aggiunta!';

  @override
  String get setStartRest => 'Avvia recupero';

  @override
  String setsSupersetPosition(int position, int size) {
    return 'Superserie $position/$size';
  }

  @override
  String get setsExerciseOptions => 'Opzioni esercizio';

  @override
  String get setsSeeStats => 'Statistiche';

  @override
  String get setsAddWarmups => 'Aggiungi serie di riscaldamento';

  @override
  String get setsRemoveFromSuperset => 'Togli dalla superserie';

  @override
  String get setsRemoveFromWorkout => 'Togli dall\'allenamento';

  @override
  String get setsColumnSet => 'N.';

  @override
  String get setsColumnDuration => 'Durata';

  @override
  String get setsNone => 'Nessuna serie registrata';

  @override
  String get setsSetOptions => 'Opzioni serie';

  @override
  String get commonEdit => 'Modifica';

  @override
  String get commonDelete => 'Elimina';

  @override
  String get setsNewBest => 'Nuovo record';

  @override
  String get setsDeleteTitle => 'Elimina serie';

  @override
  String setsDeleteBody(int number) {
    return 'Vuoi eliminare la serie $number?';
  }

  @override
  String get setsRemoveExerciseTitle => 'Togli esercizio';

  @override
  String setsRemoveExerciseBody(String exercise) {
    return 'Togliere $exercise da questo allenamento?';
  }

  @override
  String get commonRemove => 'Togli';

  @override
  String durationSeconds(int seconds) {
    return '$seconds s';
  }

  @override
  String get restResume => 'Riprendi';

  @override
  String get commonClose => 'Chiudi';

  @override
  String restKeepFor(String time, String exercise) {
    return 'Usa sempre $time per $exercise';
  }

  @override
  String restOwnFor(String exercise) {
    return 'Il tuo recupero per $exercise';
  }

  @override
  String get restStart => 'Avvia';

  @override
  String get restAlertBlocked =>
      'Notifiche bloccate: nessun avviso fuori dall’app.';

  @override
  String get restAlertLate =>
      'Fuori dall’app l’avviso può arrivare tardi o mancare.';

  @override
  String get restAlertAllow => 'Consenti';

  @override
  String get restCloseKeepsRunning => 'Chiudi (il timer continua)';

  @override
  String get restChangeTime => 'Cambia tempo';

  @override
  String get restPause => 'Pausa';

  @override
  String get restStop => 'Ferma recupero';

  @override
  String get restComplete => 'Recupero finito!';

  @override
  String restFinishedBody(String duration) {
    return 'Recupero di $duration finito';
  }

  @override
  String get commonDone => 'Fatto';

  @override
  String get restStartNew => 'Nuovo recupero';

  @override
  String get rpeTitle => 'Sforzo (RPE)';

  @override
  String get rpeHint =>
      '10 = niente di più · 9 = ancora una ripetizione · 8 = ancora due';

  @override
  String get restFinished => 'Recupero finito';

  @override
  String get restDone => 'Recupero finito!';

  @override
  String get settingsPounds => 'Libbre (lbs)';

  @override
  String get settingsWidgetBody =>
      'Aggiungi l\'obiettivo settimanale e la griglia di 12 settimane alla schermata Home';

  @override
  String get commonAdd => 'Aggiungi';

  @override
  String get settingsArtworkBody =>
      'Illustrazioni anatomiche di Ryan Graves, con licenza CC BY 4.0';

  @override
  String settingsTimeYesterday(String clock) {
    return 'Ieri alle $clock';
  }

  @override
  String settingsTimeDate(String date, String clock) {
    return '$date alle $clock';
  }

  @override
  String settingsBackupMeasurements(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count misure',
      one: '1 misura',
    );
    return '$_temp0';
  }

  @override
  String get exportJson => 'Tutto (JSON)';

  @override
  String get exportJsonBody =>
      'tutte le tabelle, il formato da tenere come backup completo';

  @override
  String get exportSets => 'Serie (CSV)';

  @override
  String get exportSetsBody => 'una riga per serie';

  @override
  String get exportWorkouts => 'Allenamenti (CSV)';

  @override
  String get exportWorkoutsBody => 'una riga per allenamento completato';

  @override
  String get exportWeight => 'Peso corporeo (CSV)';

  @override
  String get exportWeightBody => 'una riga per pesata';

  @override
  String get exportMeasurements => 'Misure (CSV)';

  @override
  String get exportMeasurementsBody => 'una riga per misura';

  @override
  String get exportPdf => 'Resoconto allenamenti (PDF)';

  @override
  String get exportPdfBody => 'uno storico stampabile dei tuoi allenamenti';

  @override
  String get settingsProfile => 'Profilo';

  @override
  String get settingsName => 'Nome';

  @override
  String get settingsCurrentWeight => 'Peso attuale';

  @override
  String get commonMoreOptions => 'Altre opzioni';

  @override
  String get commonNotSet => 'Non impostato';

  @override
  String get settingsUnits => 'Unità';

  @override
  String get settingsWeightUnit => 'Unità di peso';

  @override
  String get settingsKilograms => 'Chilogrammi (kg)';

  @override
  String get settingsDefaultBar => 'Peso del bilanciere';

  @override
  String get settingsDefaultBarBody =>
      'Usato dal calcolo dischi per gli esercizi che non hanno il proprio';

  @override
  String get settingsGoals => 'Obiettivi';

  @override
  String get settingsWeeklyGoal => 'Obiettivo settimanale';

  @override
  String get settingsWeeklyGoalBody =>
      'Determina l\'anello dei progressi nella home';

  @override
  String settingsGoalPerWeek(int goal) {
    return '$goal / settimana';
  }

  @override
  String get settingsTargetWeight => 'Peso obiettivo';

  @override
  String get settingsTargetWeightBody =>
      'Mostrato in Peso corporeo e nella home';

  @override
  String get settingsWorkoutSection => 'Allenamento';

  @override
  String get settingsPartials => 'Registra ripetizioni parziali';

  @override
  String get settingsPartialsBody =>
      'Mostrate sulla serie; non contano per volume, 1RM o record';

  @override
  String get settingsRpe => 'Registra lo sforzo (RPE)';

  @override
  String get settingsRpeBody => 'Valuta ogni serie da 6 a 10';

  @override
  String get settingsReminders => 'Promemoria';

  @override
  String get settingsWorkoutReminder => 'Promemoria allenamento';

  @override
  String get settingsWeighInReminder => 'Promemoria pesata';

  @override
  String get settingsNotificationSound => 'Suono delle notifiche';

  @override
  String get settingsNotificationSoundBody =>
      'Promemoria, e timer di recupero se non ha un avviso suo. La vibrazione resta attiva.';

  @override
  String get settingsExerciseLibrary => 'Libreria esercizi';

  @override
  String get commonCategories => 'Categorie';

  @override
  String settingsCategoriesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categorie',
      one: '1 categoria',
    );
    return '$_temp0 · aggiungi, rinomina, ricolora o elimina';
  }

  @override
  String get settingsAppearance => 'Aspetto';

  @override
  String get settingsTheme => 'Tema';

  @override
  String get settingsThemeLight => 'Chiaro';

  @override
  String get settingsThemeDark => 'Scuro';

  @override
  String get settingsThemeSystem => 'Sistema';

  @override
  String get settingsColours => 'Colori';

  @override
  String get commonReset => 'Ripristina';

  @override
  String get settingsColoursBody =>
      'L\'accento genera tutta la tavolozza; l\'evidenziazione è il colore secondario. Chiaro e scuro si impostano separatamente.';

  @override
  String get settingsAccentLight => 'Accento · Chiaro';

  @override
  String get settingsHighlightLight => 'Evidenziazione · Chiaro';

  @override
  String get settingsAccentDark => 'Accento · Scuro';

  @override
  String get settingsHighlightDark => 'Evidenziazione · Scuro';

  @override
  String get settingsAbout => 'Informazioni';

  @override
  String get settingsAppVersion => 'Versione dell\'app';

  @override
  String get healthTitle => 'Stato del sistema';

  @override
  String get healthTileBody =>
      'Database, backup e permessi, con la diagnostica da copiare';

  @override
  String get healthUnknown => 'Sconosciuto';

  @override
  String get healthSchema => 'Versione del database';

  @override
  String get healthDatabaseSize => 'Dimensione del database';

  @override
  String get healthFreeStorage => 'Spazio libero';

  @override
  String get healthCheckTitle => 'Controllo dei dati';

  @override
  String get healthCheckBody =>
      'Cerca danni e residui nel database. Non modifica nulla.';

  @override
  String get healthCheckButton => 'Controlla';

  @override
  String get healthCheckClean => 'Nessun problema trovato';

  @override
  String get healthCheckFound => 'Problemi trovati';

  @override
  String healthCheckFailed(String error) {
    return 'Il controllo non è terminato: $error';
  }

  @override
  String get healthFindIntegrity => 'Il file del database è danneggiato';

  @override
  String healthFindSetWithoutWorkout(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serie senza il loro allenamento',
      one: '1 serie senza il suo allenamento',
    );
    return '$_temp0';
  }

  @override
  String healthFindSetWithoutExercise(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serie senza il loro esercizio',
      one: '1 serie senza il suo esercizio',
    );
    return '$_temp0';
  }

  @override
  String healthFindGroup(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count voci di superserie o programma senza il loro allenamento o esercizio',
      one: '1 voce di superserie o programma senza il suo allenamento o esercizio',
    );
    return '$_temp0';
  }

  @override
  String healthFindFeedback(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count valutazioni del coach senza il loro allenamento o esercizio',
      one: '1 valutazione del coach senza il suo allenamento o esercizio',
    );
    return '$_temp0';
  }

  @override
  String healthFindReadiness(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count check-in di forma senza il loro allenamento',
      one: '1 check-in di forma senza il suo allenamento',
    );
    return '$_temp0';
  }

  @override
  String healthFindTemplate(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modelli con un esercizio mancante',
      one: '1 modello con un esercizio mancante',
    );
    return '$_temp0';
  }

  @override
  String healthFindActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count allenamenti in corso insieme',
      one: '1 allenamento in corso insieme',
    );
    return '$_temp0';
  }

  @override
  String healthFindFuture(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serie con una data futura',
      one: '1 serie con una data futura',
    );
    return '$_temp0';
  }

  @override
  String healthFindDuplicate(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count numeri di serie doppi',
      one: '1 numero di serie doppio',
    );
    return '$_temp0';
  }

  @override
  String healthFindEmpty(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count allenamenti conclusi senza serie (ammesso)',
      one: '1 allenamento concluso senza serie (ammesso)',
    );
    return '$_temp0';
  }

  @override
  String get healthBackupUnchecked =>
      'Scritto prima che l’app controllasse i backup';

  @override
  String get healthCopies => 'Copie giornaliere';

  @override
  String get healthCopiesNone => 'Ancora nessuna';

  @override
  String healthCopiesValue(int recorded, int present) {
    return '$recorded registrate, $present ancora nella cartella';
  }

  @override
  String healthCopiesUnknown(int recorded) {
    return '$recorded registrate; impossibile controllare la cartella';
  }

  @override
  String healthCopiesChecking(int recorded) {
    return '$recorded registrate, controllo della cartella…';
  }

  @override
  String get healthTrial => 'Prova di ripristino';

  @override
  String get healthTrialNever => 'Mai eseguita';

  @override
  String get healthSnapshots => 'Copie di sicurezza nell’app';

  @override
  String get healthUndoNone => 'Niente da annullare';

  @override
  String get healthPhone => 'Telefono';

  @override
  String get healthNotifications => 'Notifiche';

  @override
  String get healthExactAlarms => 'Sveglie esatte';

  @override
  String get healthAllowed => 'Consentite';

  @override
  String get healthNotificationsOff =>
      'Bloccate: niente avvisi di recupero né promemoria';

  @override
  String get healthExactAlarmsOff =>
      'Non consentite: l’avviso di recupero può arrivare in ritardo';

  @override
  String get healthOn => 'Attivo';

  @override
  String get healthDiagnostics => 'Diagnostica';

  @override
  String get healthDiagnosticsBody =>
      'Copia esattamente il testo qui sotto: versioni, dimensioni, orari, esiti dei controlli e impostazioni. Nessun nome di esercizio, allenamento o nota. Non viene inviato nulla.';

  @override
  String get healthCounts => 'Includi i conteggi';

  @override
  String get healthCountsBody =>
      'Quanti allenamenti, serie, esercizi, modelli e pesate hai';

  @override
  String get healthCopy => 'Copia la diagnostica';

  @override
  String get healthCopied => 'Diagnostica copiata';

  @override
  String get settingsDataStorage => 'Archiviazione dati';

  @override
  String get settingsDataStorageBody => 'Database SQLite locale';

  @override
  String get settingsInfo => 'Info';

  @override
  String get settingsHabitsWidget => 'Widget delle abitudini';

  @override
  String get settingsHabitsWidgetBody =>
      'Aggiungi le abitudini di oggi alla schermata Home';

  @override
  String get settingsWidget => 'Widget per la schermata Home';

  @override
  String get settingsArtwork => 'Illustrazioni della mappa muscolare';

  @override
  String get settingsDataManagement => 'Gestione dati';

  @override
  String get settingsAutoBackup => 'Backup automatico';

  @override
  String get settingsAutoBackupBody =>
      'Dopo ogni allenamento, in Download/PlateLog';

  @override
  String settingsLastBackup(String time) {
    return 'Ultimo backup: $time';
  }

  @override
  String get settingsAutoBackupOff =>
      'Disattivato: solo le esportazioni manuali';

  @override
  String get backupsTitle => 'Backup';

  @override
  String get settingsBackupsBody =>
      'Copie giornaliere, backup immediato, annulla un ripristino';

  @override
  String get backupsNever => 'Ancora nessun backup automatico';

  @override
  String get backupsNow => 'Esegui backup ora';

  @override
  String get backupsSaved => 'Backup salvato';

  @override
  String backupsFailed(String error) {
    return 'Backup non riuscito: $error';
  }

  @override
  String backupsVerified(String time) {
    return 'Ultimo backup verificato: $time';
  }

  @override
  String backupsNotVerified(String time) {
    return 'Backup non verificato: $time';
  }

  @override
  String get backupLockTitle => 'Backup cifrati';

  @override
  String get backupLockOff =>
      'Proteggi i file di backup con una passphrase. Senza, li può leggere ogni app che ha accesso ai Download.';

  @override
  String get backupLockOn =>
      'Attivi. Per aprire un nuovo backup su un altro telefono serve la tua passphrase.';

  @override
  String get backupLockMissing =>
      'La chiave non è su questo telefono, come dopo un cambio di telefono. Nessun backup viene scritto finché non imposti di nuovo una passphrase o disattivi la cifratura.';

  @override
  String get backupLockTurnOn => 'Attiva';

  @override
  String get backupLockTurnOff => 'Disattiva';

  @override
  String get backupLockChange => 'Cambia passphrase';

  @override
  String get backupLockNewBody =>
      'La passphrase ti servirà per ripristinare su un altro telefono, o dopo aver reinstallato l’app. Nessuno può recuperarla: scrivila in un posto sicuro. Qualche parola è facile da ricordare e difficile da indovinare.\n\nProtegge i file di backup, non i dati dentro l’app. I file CSV, zip e PDF che esporti restano leggibili.';

  @override
  String get backupLockChangeBody =>
      'Per i backup fatti finora serve ancora la passphrase vecchia.';

  @override
  String get backupLockOffConfirm =>
      'I nuovi backup saranno di nuovo leggibili dalle altre app. Quelli cifrati restano, e serve ancora la passphrase.';

  @override
  String get backupLockDone =>
      'I backup sono cifrati. Il primo è scritto e controllato.';

  @override
  String get backupPlainTitle => 'Eliminare le copie leggibili?';

  @override
  String backupPlainBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count file di prima si possono ancora leggere senza la passphrase.',
      one: '1 file di prima si può ancora leggere senza la passphrase.',
    );
    return '$_temp0 Il backup cifrato è appena stato scritto e controllato.\n\nI file che hai esportato tu e le copie fatte prima di un ripristino restano in Download/PlateLog: se non li vuoi, eliminali con l’app File.';
  }

  @override
  String get backupPlainKeep => 'Tienile';

  @override
  String backupPlainLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count file non si sono potuti eliminare.',
      one: '1 file non si è potuto eliminare.',
    );
    return '$_temp0';
  }

  @override
  String get passphraseField => 'Passphrase';

  @override
  String get passphraseAgain => 'Ripetila';

  @override
  String get passphraseShow => 'Mostra';

  @override
  String get passphraseHide => 'Nascondi';

  @override
  String passphraseShort(int count) {
    return 'Almeno $count caratteri.';
  }

  @override
  String get passphraseDiffers => 'Le due non sono uguali.';

  @override
  String get passphraseWorking =>
      'Ci vuole qualche secondo, apposta: rallenta chi prova a indovinare.';

  @override
  String get passphraseWorkingLong =>
      'Con tante foto può volerci un minuto. Tieni l’app aperta.';

  @override
  String get passphraseEncrypt => 'Cifra';

  @override
  String get passphraseOpen => 'Apri';

  @override
  String get passphraseAskTitle => 'Questo file è cifrato';

  @override
  String get passphraseAskBody =>
      'Scrivi la passphrase con cui è stato creato.';

  @override
  String get passphraseWrong =>
      'Così non si apre. Se la passphrase è giusta, il file è danneggiato.';

  @override
  String passphraseFailed(String error) {
    return 'Non ha funzionato: $error';
  }

  @override
  String get backupsDatedTitle => 'Copie giornaliere';

  @override
  String get backupsDatedBody =>
      'In Download/PlateLog/auto: una al giorno per gli ultimi 7 giorni con un backup, più una a settimana per 8 settimane.';

  @override
  String get backupsDatedEmpty =>
      'Ancora nessuna. La prima viene scritta dopo il prossimo allenamento.';

  @override
  String get backupsMissing =>
      'Questa copia non è più in Download/PlateLog/auto.';

  @override
  String get backupsTest => 'Prova di ripristino';

  @override
  String get backupsTestBody =>
      'Carica la copia più recente in un database separato e la controlla. I tuoi dati non vengono toccati.';

  @override
  String get backupsTestButton => 'Prova';

  @override
  String backupsTestLast(String time) {
    return 'Ultima prova riuscita: $time';
  }

  @override
  String get backupsTestPassed =>
      'Prova riuscita: questa copia si può ripristinare.';

  @override
  String get backupsTestFailed => 'Prova di ripristino non riuscita';

  @override
  String get backupsUndo => 'Annulla';

  @override
  String get backupsUndoRestore => 'Annulla l’ultimo ripristino';

  @override
  String get backupsUndoClear => 'Annulla «Elimina tutti i dati»';

  @override
  String get backupsUndoMerge => 'Annulla l’ultima unione di esercizi';

  @override
  String get backupsUndoCoachReset => 'Annulla l’azzeramento del coach';

  @override
  String backupsUndoBody(String time) {
    return 'Rimette i dati com’erano prima di: $time. Disponibile per 7 giorni.';
  }

  @override
  String get backupsUndoConfirm =>
      'Tutto ciò che c’è ora nell’app viene sostituito dai dati di prima.';

  @override
  String backupsUndoDropsWorkouts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se ne vanno anche i $count allenamenti registrati da allora.',
      one: 'Se ne va anche l’allenamento registrato da allora.',
    );
    return '$_temp0';
  }

  @override
  String get backupsUndone => 'I dati precedenti sono stati ripristinati.';

  @override
  String get settingsExportData => 'Esporta dati';

  @override
  String get settingsExportDataBody => 'Esporta i tuoi allenamenti';

  @override
  String get settingsExport => 'Esporta';

  @override
  String get settingsRestore => 'Ripristina da backup';

  @override
  String get settingsRestoreBody =>
      'Sostituisce tutti i dati con un\'esportazione \"Tutto\", JSON, .zip o cifrata';

  @override
  String get settingsRestoreButton => 'Ripristina';

  @override
  String get settingsClearAll => 'Elimina tutti i dati';

  @override
  String get settingsClearAllBody =>
      'Tutti i dati di allenamento, annullabile per 7 giorni';

  @override
  String get settingsDataInfoTitle => 'Dove sono i dati';

  @override
  String get settingsDataInfoBody =>
      'I tuoi allenamenti sono salvati solo sul dispositivo, in un database SQLite. Restano privati e non serve una connessione a Internet. Conviene comunque esportarli regolarmente come backup.';

  @override
  String settingsTimeToday(String clock) {
    return 'Oggi alle $clock';
  }

  @override
  String get settingsBarWeight => 'Peso del bilanciere';

  @override
  String get settingsBarWeightHelp =>
      'Un bilanciere olimpico pesa 20 kg / 45 lbs';

  @override
  String get commonSave => 'Salva';

  @override
  String get settingsExportDone => 'Esportazione completata';

  @override
  String settingsExportedTo(String what, String location) {
    return 'Esportato $what in:\n$location';
  }

  @override
  String settingsExportFailed(String error) {
    return 'Esportazione non riuscita: $error';
  }

  @override
  String get settingsChooseBackup => 'Scegli un backup di PlateLog';

  @override
  String settingsReadFailed(String error) {
    return 'Impossibile leggere il file: $error';
  }

  @override
  String settingsBackupFrom(String time) {
    return 'Data del backup: $time.';
  }

  @override
  String settingsBackupSummary(int workouts, int sets, int weights) {
    String _temp0 = intl.Intl.pluralLogic(
      workouts,
      locale: localeName,
      other: '$workouts allenamenti',
      one: '1 allenamento',
    );
    String _temp1 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets serie',
      one: '1 serie',
    );
    String _temp2 = intl.Intl.pluralLogic(
      weights,
      locale: localeName,
      other: '$weights pesate',
      one: '1 pesata',
    );
    return '$_temp0 · $_temp1 · $_temp2';
  }

  @override
  String get settingsRestoreWarning =>
      'Sostituisce tutto ciò che c\'è nell\'app, impostazioni comprese. Prima viene salvata una copia dei dati attuali in Download/PlateLog.';

  @override
  String settingsSafetyCopyFailed(String error) {
    return 'Impossibile salvare una copia dei dati attuali, quindi non è stato ripristinato nulla: $error';
  }

  @override
  String settingsTrialFailed(String error) {
    return 'Il backup non ha superato una prova di ripristino, quindi non è stato ripristinato nulla e i dati sono rimasti com’erano. $error';
  }

  @override
  String settingsRestored(String path) {
    return 'Backup ripristinato. I dati precedenti sono in $path';
  }

  @override
  String settingsRestoreFailedBody(String error) {
    return 'Il ripristino non è riuscito e i dati sono rimasti com\'erano: $error';
  }

  @override
  String storageFull(int needed, int free) {
    return 'Spazio insufficiente sul telefono: servono $needed MB, ne sono liberi $free.';
  }

  @override
  String get settingsRestoreFailed => 'Ripristino non riuscito';

  @override
  String get settingsClearAllConfirm =>
      'Vuoi eliminare tutti i tuoi dati? Prima ne viene salvata una copia: da Impostazioni → Backup puoi annullare per 7 giorni.';

  @override
  String get settingsCleared => 'Tutti i dati sono stati eliminati';

  @override
  String settingsClearFailed(String error) {
    return 'Impossibile eliminare i dati: $error';
  }

  @override
  String settingsReminderAt(String days, String time) {
    return '$days alle $time';
  }

  @override
  String get commonOff => 'Disattivato';

  @override
  String get settingsTime => 'Ora';

  @override
  String get settingsEveryDay => 'Tutti i giorni';

  @override
  String settingsColourDefault(String hex) {
    return '$hex · predefinito';
  }

  @override
  String get exercisesMuscleMap => 'Mappa muscolare';

  @override
  String get exercisesSearchHint => 'Cerca esercizi...';

  @override
  String get exercisesFilterAll => 'Tutti';

  @override
  String get exercisesNoneFound => 'Nessun esercizio trovato';

  @override
  String get exercisesNoneFoundFiltered =>
      'Prova a cambiare la ricerca o i filtri';

  @override
  String get exercisesNoneYet => 'Aggiungi il tuo primo esercizio per iniziare';

  @override
  String get exercisesClearFilters => 'Rimuovi filtri';

  @override
  String get exercisesUnfavorite => 'Rimuovi dai preferiti';

  @override
  String get exercisesFavorite => 'Aggiungi ai preferiti';

  @override
  String get exercisesOptions => 'Opzioni esercizio';

  @override
  String get exercisesAdd => 'Aggiungi esercizio';

  @override
  String get exercisesDeleteTitle => 'Elimina esercizio';

  @override
  String get exercisesDeleteBody =>
      'Vuoi davvero eliminare questo esercizio? L\'operazione non si può annullare.';

  @override
  String exercisesDeleteFailed(String error) {
    return 'Impossibile eliminare l\'esercizio: $error';
  }

  @override
  String get progressExerciseLoadError =>
      'Impossibile caricare i progressi di questo esercizio.';

  @override
  String get progressWeightLoadError =>
      'Impossibile caricare lo storico del peso corporeo.';

  @override
  String exercisesArchiveTitle(String name) {
    return 'Archiviare $name?';
  }

  @override
  String exercisesArchiveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Le sue $count serie restano',
      one: 'La sua serie resta',
    );
    return '$_temp0 nello storico, nei record e nei grafici. Esce dalla libreria, dalla scelta degli esercizi e dal Coach. Puoi recuperarlo dal filtro Archiviati.';
  }

  @override
  String get exercisesArchive => 'Archivia';

  @override
  String exercisesArchived(String name) {
    return '$name archiviato';
  }

  @override
  String get exercisesFilterArchived => 'Archiviati';

  @override
  String get exercisesUnarchive => 'Ripristina';

  @override
  String get exercisesNoneArchived =>
      'Nessun esercizio archiviato. Eliminare un esercizio con delle serie lo archivia.';

  @override
  String get exercisesMergeInto => 'Unisci a…';

  @override
  String exercisesMergeIntoTitle(String name) {
    return 'Unisci $name a';
  }

  @override
  String exercisesMergeConfirmTitle(String source, String target) {
    return 'Unire $source a $target?';
  }

  @override
  String exercisesMergeMoves(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Le sue $count serie passano all’altro esercizio e i record vengono ricalcolati.',
      one: 'La sua serie passa all’altro esercizio e i record vengono ricalcolati.',
      zero: 'Non ha serie.',
    );
    return '$_temp0';
  }

  @override
  String exercisesMergeTemplates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vengono aggiornati $count modelli.',
      one: 'Viene aggiornato 1 modello.',
    );
    return '$_temp0';
  }

  @override
  String exercisesMergeRatings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Si spostano anche $count valutazioni del coach.',
      one: 'Si sposta anche 1 valutazione del coach.',
    );
    return '$_temp0';
  }

  @override
  String exercisesMergeLoadTypes(
    String source,
    String target,
    String sourceType,
    String targetType,
    String sourceField,
    String targetField,
  ) {
    return 'Attenzione: $source è «$sourceType» e $target è «$targetType». Le serie mantengono i loro numeri, quindi un valore di $sourceField registrato varrà come $targetField.';
  }

  @override
  String exercisesMergeEnd(String name) {
    return '$name viene poi eliminato. Da Impostazioni → Backup puoi annullare per 7 giorni.';
  }

  @override
  String get exercisesMerge => 'Unisci';

  @override
  String exercisesMerged(String source, String target) {
    return '$source unito a $target';
  }

  @override
  String exercisesMergeFailed(String error) {
    return 'Unione non riuscita, non è cambiato nulla: $error';
  }

  @override
  String get categoriesTitle => 'Categorie di esercizi';

  @override
  String categoriesExerciseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count esercizi',
      one: '1 esercizio',
    );
    return '$_temp0';
  }

  @override
  String categoriesArchivedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archiviati',
      one: '1 archiviato',
    );
    return '$_temp0';
  }

  @override
  String get categoriesOptions => 'Opzioni categoria';

  @override
  String get categoriesNew => 'Nuova categoria';

  @override
  String categoriesExists(String name) {
    return 'Esiste già una categoria chiamata \"$name\".';
  }

  @override
  String categoriesSaveError(String error) {
    return 'Impossibile salvare la categoria: $error';
  }

  @override
  String get categoriesDeleteTitle => 'Elimina categoria';

  @override
  String categoriesDeleteBody(String name) {
    return 'Eliminare \"$name\"?';
  }

  @override
  String categoriesDeleted(String name) {
    return '\"$name\" eliminata';
  }

  @override
  String categoriesDeleteError(String error) {
    return 'Impossibile eliminare la categoria: $error';
  }

  @override
  String categoriesDeleteNamed(String name) {
    return 'Elimina \"$name\"';
  }

  @override
  String categoriesMoveExercises(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count esercizi usano ancora questa categoria. Spostali in:',
      one: '1 esercizio usa ancora questa categoria. Spostalo in:',
    );
    return '$_temp0';
  }

  @override
  String categoriesMoveArchived(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Compresi $count esercizi archiviati, così il loro storico mantiene una categoria.',
      one: 'Compreso 1 esercizio archiviato, così il suo storico mantiene una categoria.',
    );
    return '$_temp0';
  }

  @override
  String get categoriesNone => 'Nessuna categoria';

  @override
  String get categoriesNoneBody =>
      'Aggiungine una per raggruppare i tuoi esercizi.';

  @override
  String get categoriesColourTitle => 'Colore della categoria';

  @override
  String get categoriesEdit => 'Modifica categoria';

  @override
  String get categoriesNameLabel => 'Nome *';

  @override
  String get categoriesNameRequired => 'Inserisci un nome';

  @override
  String get categoriesDescription => 'Descrizione';

  @override
  String get categoriesDescriptionHint => 'es. Petto, Spalle, Tricipiti';

  @override
  String get categoriesColour => 'Colore';

  @override
  String get exerciseFormUpdated => 'Esercizio aggiornato';

  @override
  String get exerciseFormEdit => 'Modifica esercizio';

  @override
  String get exerciseFormName => 'Nome esercizio *';

  @override
  String get exerciseFormNameRequired => 'Inserisci il nome dell\'esercizio';

  @override
  String exerciseFormNameExists(String name) {
    return '\"$name\" esiste già';
  }

  @override
  String exerciseFormNameArchived(String name) {
    return '\"$name\" è archiviato: ripristinalo da Esercizi → Archiviati';
  }

  @override
  String exerciseArchivedTitle(String name) {
    return '«$name» è archiviato';
  }

  @override
  String get exerciseArchivedBody =>
      'Ha mantenuto il nome e lo storico. Ripristinalo per usarlo di nuovo, con tutte le serie passate.';

  @override
  String exerciseUnarchived(String name) {
    return '$name è di nuovo nella libreria';
  }

  @override
  String get exerciseFormCategory => 'Categoria *';

  @override
  String get exerciseFormCategoryRequired => 'Scegli una categoria';

  @override
  String get exerciseFormNotes => 'Istruzioni/Note';

  @override
  String get exerciseFormType => 'Tipo di esercizio';

  @override
  String get exerciseFormWeightBased => 'Con peso';

  @override
  String get exerciseFormWeightBasedBody => 'Registra il peso sollevato';

  @override
  String get exerciseFormTimeBased => 'A tempo';

  @override
  String get exerciseFormTimeBasedBody => 'Registra la durata';

  @override
  String get exerciseFormRepsBased => 'A ripetizioni';

  @override
  String get exerciseFormRepsBasedBody => 'Registra le ripetizioni';

  @override
  String get exerciseFormPlates => 'Caricato con dischi';

  @override
  String get exerciseFormPlatesBody => 'Mostra il calcolo dischi';

  @override
  String get exerciseFormBarWeight => 'Peso del bilanciere';

  @override
  String get exerciseFormBarWeightHelp =>
      'Lascia vuoto per usare il bilanciere predefinito';

  @override
  String get exerciseFormBarWeightInvalid =>
      'Inserisci un peso positivo o lascia vuoto';

  @override
  String get exerciseFormSaveChanges => 'Salva modifiche';

  @override
  String get exerciseFormTypeRequired =>
      'Attiva almeno uno tra Con peso, A tempo o A ripetizioni';

  @override
  String get exerciseFormAdded => 'Esercizio aggiunto';

  @override
  String commonErrorDetail(String error) {
    return 'Errore: $error';
  }

  @override
  String get templatesNone => 'Ancora nessun modello';

  @override
  String get templatesNoneBody =>
      'Crea un modello per iniziare in fretta un allenamento abituale';

  @override
  String get templatesNew => 'Nuovo modello';

  @override
  String get templatesStart => 'Inizia allenamento';

  @override
  String get templatesDelete => 'Elimina modello';

  @override
  String get templatesActiveWorkout =>
      'Termina o annulla l\'allenamento in corso prima di avviare un modello';

  @override
  String get templatesDeleteTitle => 'Elimina modello';

  @override
  String templatesDeleteBody(String name) {
    return 'Vuoi davvero eliminare \"$name\"?';
  }

  @override
  String get templateAddExercise => 'Aggiungi esercizio al modello';

  @override
  String get templateAddSuperset => 'Aggiungi superserie al modello';

  @override
  String get templateNameRequired => 'Inserisci un nome per il modello';

  @override
  String get templateExerciseRequired => 'Aggiungi almeno un esercizio';

  @override
  String templateSaveError(String error) {
    return 'Impossibile salvare il modello: $error';
  }

  @override
  String get templateName => 'Nome del modello';

  @override
  String get templateCategory => 'Categoria (facoltativa)';

  @override
  String get templateCategoryNone => 'Nessuna';

  @override
  String get templateNotes => 'Note (facoltative)';

  @override
  String get templateNoExercises => 'Nessun esercizio aggiunto';

  @override
  String get templateUnknownExercise => 'Esercizio sconosciuto';

  @override
  String get templateRemoveExercise => 'Rimuovi dal modello';

  @override
  String get templatesEdit => 'Modifica modello';

  @override
  String get templatesDuplicate => 'Duplica';

  @override
  String templatesCopyName(String name) {
    return '$name (copia)';
  }

  @override
  String templatesCopied(String name) {
    return 'Salvato come \"$name\"';
  }

  @override
  String get templatesOptions => 'Opzioni modello';

  @override
  String get templatesRotation => 'Rotazione';

  @override
  String get templatesRotationBody =>
      'La scheda Coach li propone in quest\'ordine, uno dopo l\'altro. Tieni premuto e trascina per riordinarli.';

  @override
  String get detailSaveAsTemplate => 'Salva come modello';

  @override
  String templateSavedAs(String name) {
    return 'Salvato come modello \"$name\"';
  }

  @override
  String get templateNothingToSave =>
      'Questo allenamento non ha esercizi da salvare';

  @override
  String get workoutCompleteSaveTemplate => 'Salva anche come modello';

  @override
  String templateSetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serie',
      one: '1 serie',
    );
    return '$_temp0';
  }

  @override
  String get templateSetCountNone => 'Serie non indicate';

  @override
  String get templateFewerSets => 'Meno serie';

  @override
  String get templateMoreSets => 'Più serie';

  @override
  String setsPlannedProgress(int done, int planned) {
    String _temp0 = intl.Intl.pluralLogic(
      planned,
      locale: localeName,
      other: '$planned serie',
      one: '1 serie',
    );
    return '$done di $_temp0';
  }

  @override
  String coachSetsDoneTemplateWhy(int sets) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: 'Hai fatto le $sets serie previste dal modello',
      one: 'Hai fatto la serie prevista dal modello',
    );
    return '$_temp0: un\'altra è facoltativa.';
  }

  @override
  String coachTemplateSets(int sets) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: '$sets serie allenanti',
      one: '1 serie allenante',
    );
    return 'Il tuo modello prevede $_temp0 in questo esercizio.';
  }

  @override
  String get pickerSelectExercise => 'Scegli esercizio';

  @override
  String get pickerSelectExercises => 'Scegli esercizi';

  @override
  String pickerAddedToSelection(String name) {
    return '\"$name\" aggiunto alla selezione.';
  }

  @override
  String pickerAlreadyAdded(String name) {
    return '\"$name\" è già stato aggiunto.';
  }

  @override
  String get pickerSearch => 'Cerca esercizi';

  @override
  String pickerCreateNamed(String name) {
    return 'Crea \"$name\"';
  }

  @override
  String get pickerCreateNew => 'Crea nuovo esercizio';

  @override
  String get pickerNoneYet => 'Ancora nessun esercizio';

  @override
  String get pickerCreateFirst => 'Crea il primo esercizio';

  @override
  String get pickerNoMatch => 'Nessun esercizio corrisponde alla ricerca';

  @override
  String pickerAddCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Aggiungi $count esercizi',
      one: 'Aggiungi 1 esercizio',
    );
    return '$_temp0';
  }

  @override
  String pickerSelectAtLeast(int count) {
    return 'Scegline almeno $count';
  }

  @override
  String get rangeLast30 => 'Ultimi 30 giorni';

  @override
  String get rangeLast90 => 'Ultimi 90 giorni';

  @override
  String get rangeLast6Months => 'Ultimi 6 mesi';

  @override
  String get rangeLastYear => 'Ultimo anno';

  @override
  String get rangeAll => 'Da sempre';

  @override
  String get rangeLast30Short => '30g';

  @override
  String get rangeLast90Short => '90g';

  @override
  String get rangeLast6MonthsShort => '6m';

  @override
  String get rangeLastYearShort => '1a';

  @override
  String get rangeAllShort => 'Tutto';

  @override
  String get metricTopSet => 'Serie migliore';

  @override
  String get metricE1rm => '1RM stimato';

  @override
  String get metricVolume => 'Volume';

  @override
  String get metricReps => 'Ripetizioni';

  @override
  String get metricTopSetBody => 'Peso più alto sollevato nella sessione';

  @override
  String get metricE1rmBody => 'Stima di Epley dalla serie migliore';

  @override
  String get metricVolumeBody => 'Peso × ripetizioni, riscaldamento escluso';

  @override
  String get metricRepsBody => 'Ripetizioni allenanti totali della sessione';

  @override
  String get chartLine => 'Linea';

  @override
  String get chartBars => 'Barre';

  @override
  String get bandStrength => 'Forza';

  @override
  String get bandHypertrophy => 'Ipertrofia';

  @override
  String get bandEndurance => 'Resistenza';

  @override
  String get bandStrengthReps => '1–5 rip.';

  @override
  String get bandHypertrophyReps => '6–12 rip.';

  @override
  String get bandEnduranceReps => '13+ rip.';

  @override
  String get measureWaist => 'Vita';

  @override
  String get measureChest => 'Petto';

  @override
  String get measureHips => 'Fianchi';

  @override
  String get measureNeck => 'Collo';

  @override
  String get measureLeftArm => 'Braccio sinistro';

  @override
  String get measureRightArm => 'Braccio destro';

  @override
  String get measureLeftThigh => 'Coscia sinistra';

  @override
  String get measureRightThigh => 'Coscia destra';

  @override
  String get measureCalves => 'Polpacci';

  @override
  String get measureBodyFat => 'Massa grassa';

  @override
  String get homeBlockWorkout => 'Inizia / riprendi allenamento';

  @override
  String get homeBlockWelcome => 'Scheda di benvenuto';

  @override
  String get homeBlockQuickActions => 'Azioni rapide';

  @override
  String get homeBlockHeatmap => 'Costanza e traguardi';

  @override
  String get homeBlockRecent => 'Allenamenti recenti';

  @override
  String get homeBlockWeightGoal => 'Obiettivo di peso';

  @override
  String get progressTabAnalytics => 'Analisi';

  @override
  String get progressTabBodyWeight => 'Peso corporeo';

  @override
  String get progressTabHistory => 'Storico';

  @override
  String get progressTapToChoose => 'Tocca per scegliere un esercizio';

  @override
  String progressTrendDown(String weight) {
    return '$weight in calo';
  }

  @override
  String progressTrendStable(String weight) {
    return '$weight stabile';
  }

  @override
  String progressShowMore(int count) {
    return 'Mostra altri $count';
  }

  @override
  String get progressTabExercise => 'Esercizio';

  @override
  String get progressDateRange => 'Periodo';

  @override
  String get progressRepMaxes => 'Massimali per ripetizioni';

  @override
  String get progressRepMaxesBody =>
      'Peso più alto per almeno quelle ripetizioni, da sempre';

  @override
  String commonRepCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rip.',
      one: '1 rip.',
    );
    return '$_temp0';
  }

  @override
  String get progressNoExercises => 'Ancora nessun esercizio';

  @override
  String get progressSelectTitle => 'Scegli un esercizio';

  @override
  String get progressSelectBody =>
      'Scegli un esercizio qui sopra per vedere i tuoi progressi';

  @override
  String get progressNoData => 'Nessun dato sui progressi';

  @override
  String get progressNoDataBody =>
      'Completa qualche allenamento con questo esercizio per vedere i progressi';

  @override
  String get progressMaxWeight => 'PESO MASSIMO';

  @override
  String progressAllTime(String weight) {
    return 'Da sempre: $weight';
  }

  @override
  String get progressTotalVolume => 'VOLUME TOTALE';

  @override
  String get progressRecentSessions => 'Sessioni recenti';

  @override
  String get progressWorkoutGone => 'Quell\'allenamento non è più disponibile.';

  @override
  String progressNoMetricData(String metric) {
    return 'Ancora nessun dato ($metric) per questo esercizio.';
  }

  @override
  String get progressNoWeight => 'Nessun dato sul peso';

  @override
  String get progressNoWeightBody =>
      'Registra il tuo peso per seguire i progressi';

  @override
  String get progressWeightTrend => 'Andamento del peso';

  @override
  String progressTrendUp(String weight) {
    return '$weight in aumento';
  }

  @override
  String get progressWeightHistory => 'Storico del peso';

  @override
  String get progressRecentEntries => 'Voci recenti';

  @override
  String get progressGoalLine => 'Obiettivo';

  @override
  String get progressMetric => 'Metrica';

  @override
  String get achievementMilestone => 'Traguardo · ';

  @override
  String heatmapWeekProgress(int done, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      goal,
      locale: localeName,
      other: '$goal allenamenti',
      one: '1 allenamento',
    );
    return '$done di $_temp0';
  }

  @override
  String get heatmapGoalReached => 'Obiettivo raggiunto: il resto è un extra.';

  @override
  String heatmapResets(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'mancano $days giorni',
      one: 'manca 1 giorno',
    );
    return 'Si azzera lunedì · $_temp0';
  }

  @override
  String get achievementNewBest => 'Nuovo record · ';

  @override
  String achievementWorkouts(int count) {
    return '$count allenamenti';
  }

  @override
  String get achievementWorkoutsDetail => 'registrati da quando hai iniziato';

  @override
  String get relativeToday => 'oggi';

  @override
  String get relativeYesterday => 'ieri';

  @override
  String relativeDaysAgo(int days) {
    return '$days g fa';
  }

  @override
  String relativeWeeksAgo(int weeks) {
    return '$weeks sett. fa';
  }

  @override
  String get detailRepeat => 'Ripeti allenamento';

  @override
  String get detailAlreadyActiveBody =>
      'Hai già un allenamento in corso. Terminalo o annullalo prima di ripetere questo allenamento.';

  @override
  String get detailRepeatBody =>
      'Iniziare un nuovo allenamento con gli stessi esercizi di questo?';

  @override
  String get detailTitle => 'Dettagli allenamento';

  @override
  String get detailOptions => 'Opzioni allenamento';

  @override
  String get detailRename => 'Rinomina';

  @override
  String get detailChangeDate => 'Cambia data e ora';

  @override
  String get detailChangeDuration => 'Cambia durata';

  @override
  String get detailDurationHours => 'Ore';

  @override
  String get detailDurationMinutes => 'Minuti';

  @override
  String get detailDurationHint => 'Tra 1 minuto e 24 ore.';

  @override
  String get detailDurationRangeError =>
      'Inserisci una durata tra 1 minuto e 24 ore.';

  @override
  String get detailDurationEndsInFuture =>
      'Con questa durata l’allenamento finirebbe nel futuro. Sposta prima l’inizio.';

  @override
  String detailDurationShorterThanSets(String span) {
    return 'Le serie registrate coprono $span. Puoi comunque salvare questa durata.';
  }

  @override
  String get detailSetDeleted => 'Serie eliminata';

  @override
  String get detailDeleteLastSetTitle => 'Eliminare questo allenamento?';

  @override
  String get detailDeleteLastSetBody =>
      'È l’unica serie di questo allenamento. Vuoi eliminare l’allenamento?';

  @override
  String get detailEditNotes => 'Note';

  @override
  String get detailDelete => 'Elimina allenamento';

  @override
  String get detailDeleteTitle => 'Eliminare questo allenamento?';

  @override
  String detailDeleteBody(int sets, int records) {
    String _temp0 = intl.Intl.pluralLogic(
      sets,
      locale: localeName,
      other: 'Vengono eliminate anche le sue $sets serie',
      one: 'Viene eliminata anche la sua serie',
      zero: 'Non ha serie',
    );
    String _temp1 = intl.Intl.pluralLogic(
      records,
      locale: localeName,
      other:
          ', compresi $records record. Serie successive potrebbero diventare record al loro posto.',
      one: ', compreso 1 record. Serie successive potrebbero diventare record al suo posto.',
      zero: '.',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get detailDeleted => 'Allenamento eliminato';

  @override
  String get detailDateInFuture => 'Un allenamento non può essere nel futuro.';

  @override
  String get detailDateEndsInFuture =>
      'A quell’ora l’allenamento finirebbe nel futuro. Scegli un inizio precedente.';

  @override
  String get detailNothingToRepeat => 'Nessun esercizio da ripetere';

  @override
  String get detailNoExercises => 'Nessun esercizio registrato';

  @override
  String get detailDate => 'Data';

  @override
  String get detailSets => 'Serie';

  @override
  String get detailNotes => 'Note';

  @override
  String detailUnknownExercise(int id) {
    return 'Esercizio sconosciuto (ID: $id)';
  }

  @override
  String detailSaveSetError(String error) {
    return 'Impossibile salvare la serie: $error';
  }

  @override
  String dateTodayAt(String time) {
    return 'Oggi, $time';
  }

  @override
  String dateYesterdayAt(String time) {
    return 'Ieri, $time';
  }

  @override
  String dateAt(String date, String time) {
    return '$date, $time';
  }

  @override
  String get detailAlreadyActive => 'Allenamento già in corso';

  @override
  String detailAlreadyActiveNamed(String name) {
    return 'Hai già \"$name\" in corso. Terminalo o annullalo prima di ripetere questo allenamento.';
  }

  @override
  String get detailGoToActive => 'Vai all\'allenamento in corso';

  @override
  String get detailRepeatTitle => 'Ripeti allenamento';

  @override
  String detailRepeatNamed(String name) {
    return 'Iniziare un nuovo allenamento con gli stessi esercizi di \"$name\"?';
  }

  @override
  String get detailRepeatNote =>
      'Le serie non vengono copiate: si parte da zero.';

  @override
  String get commonDeletedExercise => '(esercizio eliminato)';

  @override
  String editSetTitle(int number) {
    return 'Modifica serie $number';
  }

  @override
  String get historyNone => 'Ancora nessun allenamento';

  @override
  String get historyNoneBody => 'Completa il primo allenamento per vederlo qui';

  @override
  String get historySearchHint => 'Cerca allenamenti, esercizi, note';

  @override
  String get historyClearSearch => 'Cancella ricerca';

  @override
  String get historyFilterExercise => 'Esercizio';

  @override
  String get historyFilterCategory => 'Categoria';

  @override
  String get historyFilterDates => 'Date';

  @override
  String get historyFilterRecords => 'Con record';

  @override
  String historyMonthHeader(String month, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count allenamenti',
      one: '1 allenamento',
    );
    return '$month · $_temp0';
  }

  @override
  String get historyNoMatches => 'Nessun allenamento corrisponde';

  @override
  String get historyLogPast => 'Registra un allenamento passato';

  @override
  String get historyLogPastBusy =>
      'Prima termina o annulla l’allenamento in corso.';

  @override
  String historyVolumeTotal(String weight) {
    return '$weight in totale';
  }

  @override
  String get heatmapTitle => 'Costanza negli allenamenti';

  @override
  String get heatmapLast12Months => 'Ultimi 12 mesi';

  @override
  String get heatmapRecentAchievements => 'Traguardi recenti';

  @override
  String get heatmapNoAchievements => 'Supera un tuo record e comparirà qui.';

  @override
  String analyticsVsLastWeek(int percent) {
    return '$percent% rispetto alla scorsa';
  }

  @override
  String get analyticsTrendEmpty =>
      'Registra qualche allenamento e qui comparirà l\'andamento.';

  @override
  String get analyticsByMonth => 'Per mese, nel periodo scelto';

  @override
  String get analyticsConsistencyEmpty =>
      'Completa una settimana intera di allenamenti per vedere qui la tua costanza.';

  @override
  String analyticsWeeksMet(int met, int weeks, int percent) {
    return '$met di $weeks settimane · $percent%';
  }

  @override
  String get analyticsWeightedEmpty =>
      'Registra qualche serie con peso e qui si riempirà.';

  @override
  String get analyticsBalanceEmpty =>
      'Assegna dei gruppi muscolari agli esercizi per vederlo.';

  @override
  String analyticsUnderTrained(String groups) {
    return 'Poco allenati: $groups';
  }

  @override
  String get analyticsFocusEmpty => 'Registra qualche serie e qui si riempirà.';

  @override
  String get analyticsVolumeSplitEmpty =>
      'Ancora nessuna serie con peso in questo periodo.';

  @override
  String get analyticsRecordsEmpty => 'Supera un tuo record e comparirà qui.';

  @override
  String get analyticsLoadError => 'Impossibile caricare le analisi.';

  @override
  String get analyticsWeekVsLast => 'Questa settimana e la scorsa';

  @override
  String get analyticsMondayToSunday => 'Da lunedì a domenica';

  @override
  String get analyticsWorkouts => 'Allenamenti';

  @override
  String get analyticsNoDataLastWeek => 'nessun dato la settimana scorsa';

  @override
  String analyticsLastWeekValue(String value) {
    return 'settimana scorsa: $value';
  }

  @override
  String get analyticsLastWeekWasDeload =>
      'La settimana scorsa era di scarico: il confronto non sarebbe equo.';

  @override
  String get analyticsThisWeekIsDeload =>
      'È una settimana di scarico: fare meno della scorsa è previsto.';

  @override
  String get analyticsDeloadLeftOut =>
      'Le settimane di scarico non sono contate.';

  @override
  String get analyticsOnlyDeload =>
      'In questo periodo ci sono solo settimane di scarico, che qui non contano.';

  @override
  String get analyticsTrend => 'Andamento degli allenamenti';

  @override
  String get analyticsByWeek => 'Per settimana, nel periodo scelto';

  @override
  String get analyticsWeek => 'Settimana';

  @override
  String get analyticsMonth => 'Mese';

  @override
  String analyticsWorkoutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count allenamenti',
      one: '1 allenamento',
    );
    return '$_temp0';
  }

  @override
  String get analyticsConsistency => 'Costanza rispetto all\'obiettivo';

  @override
  String analyticsConsistencyBody(int goal) {
    return 'Allenamenti completati a settimana rispetto a un obiettivo di $goal';
  }

  @override
  String get analyticsNoData => 'Ancora nessun dato';

  @override
  String analyticsOfGoal(int done, int goal) {
    return '$done di $goal';
  }

  @override
  String analyticsStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count settimane in linea',
      one: '1 settimana in linea',
    );
    return '$_temp0';
  }

  @override
  String get analyticsVolumeByGroup => 'Volume per gruppo muscolare';

  @override
  String get analyticsVolumeByGroupBody =>
      'Una serie conta per ogni muscolo che allena, quindi i segmenti superano il totale della sessione.';

  @override
  String get analyticsBalance => 'Equilibrio tra gruppi muscolari';

  @override
  String get analyticsBalanced =>
      'Sembra equilibrato tra i gruppi muscolari allenati.';

  @override
  String get analyticsBalanceBody =>
      'Serie per gruppo rispetto alla media, nel periodo scelto';

  @override
  String get analyticsFocus => 'Tipo di allenamento';

  @override
  String get analyticsFocusBody =>
      'Serie per fascia di ripetizioni, nel periodo scelto';

  @override
  String get analyticsVolumeSplit => 'Dove va il tuo volume';

  @override
  String get analyticsVolumeSplitBody =>
      'Per categoria di esercizio, nel periodo scelto';

  @override
  String get analyticsRecords => 'Record personali';

  @override
  String get analyticsShowLess => 'Mostra meno';

  @override
  String measureLoadError(String error) {
    return 'Errore nel caricare le misure: $error';
  }

  @override
  String get measureLog => 'Registra misure';

  @override
  String get measureUnitsHint =>
      'Le lunghezze seguono l\'unità di peso: cm con kg, pollici con lbs.';

  @override
  String measureSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count misure salvate',
      one: 'Misura salvata',
    );
    return '$_temp0';
  }

  @override
  String measureSaveError(String error) {
    return 'Errore nel salvare le misure: $error';
  }

  @override
  String get measureNoChange => 'invariato';

  @override
  String get measureNoEntries => 'Ancora nessuna voce';

  @override
  String get measureFillIn => 'Compila quelle che hai misurato';

  @override
  String get measureNoEntriesBody =>
      'Ancora nessuna voce. Usa \"Registra misure\" per aggiungerne una.';

  @override
  String get measureEntryOptions => 'Opzioni voce';

  @override
  String measureEditTitle(String type) {
    return 'Modifica $type';
  }

  @override
  String get measureInvalid => 'Inserisci un valore valido';

  @override
  String measureUpdateError(String error) {
    return 'Errore nell\'aggiornare la voce: $error';
  }

  @override
  String get measureDeleteTitle => 'Elimina voce';

  @override
  String measureDeleteBody(String type, String date) {
    return 'Eliminare la voce $type del $date?';
  }

  @override
  String measureDeleteError(String error) {
    return 'Errore nell\'eliminare la voce: $error';
  }

  @override
  String get weightTabWeight => 'Peso';

  @override
  String get weightTabMeasurements => 'Misure';

  @override
  String get weightDeleteBody => 'Vuoi davvero eliminare questa pesata?';

  @override
  String weightLoadError(String error) {
    return 'Errore nel caricare le pesate: $error';
  }

  @override
  String get weightTitle => 'Misure corporee';

  @override
  String get weightLogTitle => 'Registra il tuo peso';

  @override
  String get weightNone => 'Nessuna pesata';

  @override
  String get weightNoneBody => 'Aggiungi qui sopra la tua prima pesata';

  @override
  String get weightRequired => 'Inserisci un peso';

  @override
  String get weightInvalid => 'Inserisci un peso valido';

  @override
  String get weightAdded => 'Pesata aggiunta';

  @override
  String weightAddError(String error) {
    return 'Errore nell\'aggiungere la pesata: $error';
  }

  @override
  String get weightEditTitle => 'Modifica pesata';

  @override
  String get weightUpdated => 'Pesata aggiornata';

  @override
  String get weightDeleteTitle => 'Elimina pesata';

  @override
  String get weightDeleted => 'Pesata eliminata';

  @override
  String get goalNoneBody => 'Imposta un obiettivo per seguire i progressi';

  @override
  String goalToLose(String weight) {
    return '$weight da perdere';
  }

  @override
  String goalToGain(String weight) {
    return '$weight da prendere';
  }

  @override
  String get goalNone => 'Nessun obiettivo di peso';

  @override
  String get goalSet => 'Imposta un obiettivo';

  @override
  String get goalReached => 'Obiettivo raggiunto';

  @override
  String get goalLogWeight => 'Registra un peso per vedere i progressi';

  @override
  String get targetLabel => 'Obiettivo';

  @override
  String get targetHelp => 'I progressi si misurano dal peso attuale';

  @override
  String warmupRoundedStep(String step) {
    return 'Arrotondato per difetto a $step';
  }

  @override
  String warmupLogCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Registra $count serie di riscaldamento',
      one: 'Registra 1 serie di riscaldamento',
    );
    return '$_temp0';
  }

  @override
  String get muscleMapNoneDrawable =>
      'Nessuno dei gruppi muscolari di questo esercizio si può mostrare sul diagramma.';

  @override
  String get muscleMapChoose => 'Scegli esercizio';

  @override
  String get muscleMapTitle => 'Mappa muscolare';

  @override
  String get muscleMapChange => 'Cambia';

  @override
  String get muscleMapEmpty => 'Guarda cosa allena un esercizio';

  @override
  String get muscleMapEmptyBody =>
      'Scegli un esercizio per evidenziarlo sulla mappa muscolare.';

  @override
  String get exerciseDeleted => 'Questo esercizio è stato eliminato';

  @override
  String get exerciseEditTooltip => 'Modifica esercizio';

  @override
  String get exerciseInstructions => 'Istruzioni';

  @override
  String get exerciseMuscleGroups => 'Gruppi muscolari';

  @override
  String get plateTitle => 'Calcolo dischi';

  @override
  String get plateTarget => 'Peso da caricare';

  @override
  String get plateBar => 'Bilanciere';

  @override
  String get platePerSide => 'Per lato';

  @override
  String get plateEnterTarget => 'Inserisci il peso da caricare';

  @override
  String get plateNone => 'Nessun disco necessario';

  @override
  String plateBelowBar(String bar) {
    return 'Meno del bilanciere vuoto ($bar)';
  }

  @override
  String plateClosest(String achieved, String missing) {
    return 'Il più vicino possibile: $achieved (mancano $missing)';
  }

  @override
  String get plateUse => 'Usa questo peso';

  @override
  String get warmupTitle => 'Serie di riscaldamento';

  @override
  String get warmupRoundedPlates =>
      'Arrotondato per difetto a ciò che i tuoi dischi possono caricare';

  @override
  String get warmupWorking => 'Peso di lavoro';

  @override
  String get warmupEmpty =>
      'Inserisci un peso di lavoro superiore al bilanciere per vedere la progressione.';

  @override
  String get warmupLog => 'Registra riscaldamento';

  @override
  String get hexLabel => 'Colore esadecimale';

  @override
  String get hexInvalid => 'Non è un colore esadecimale';

  @override
  String get hexUse => 'Usa colore';

  @override
  String get diagramFront => 'Fronte';

  @override
  String get diagramBack => 'Retro';

  @override
  String get customiseWorkoutTitle => 'Schermata di allenamento';

  @override
  String get customiseWorkoutTile =>
      'Pulsanti − e +, ultima volta, note e cos’altro vedi mentre ti alleni';

  @override
  String get customiseWorkoutMenu => 'Personalizza la schermata';

  @override
  String get customiseWorkoutBody =>
      'Ciò che spegni viene solo nascosto: niente di ciò che hai registrato va perso.';

  @override
  String get customiseWorkoutForm => 'Aggiungere una serie';

  @override
  String get customiseWorkoutScreen => 'Sulla schermata';

  @override
  String get settingStepButtons => 'Pulsanti − e +';

  @override
  String get settingStepBoth => 'Peso e ripetizioni';

  @override
  String get settingStepWeight => 'Solo peso';

  @override
  String get settingStepReps => 'Solo ripetizioni';

  @override
  String get settingWeightStep => 'Passo del peso';

  @override
  String get settingAutomatic => 'Automatico';

  @override
  String get settingWeightStepAuto =>
      'Il passo che usi di solito in ogni esercizio';

  @override
  String get settingRepsStep => 'Passo delle ripetizioni';

  @override
  String get settingLastTime => 'Ultima volta, sopra i campi';

  @override
  String get settingLastTimeSets => 'Tutte le serie';

  @override
  String get settingLastTimeLine => 'Una riga';

  @override
  String get settingCopyLast => 'Pulsante “Come l’ultima”';

  @override
  String get settingCopyWeight => 'Copia il peso';

  @override
  String get settingCopyBoth => 'Copia peso e ripetizioni';

  @override
  String get settingNoteChip => 'Dietro un pulsante';

  @override
  String get settingNoteOpen => 'Sempre aperta';

  @override
  String get settingWarmupButton => 'Pulsante Riscaldamento';

  @override
  String get settingPlateCalculator => 'Pulsante Calcolo dischi';

  @override
  String get settingPlateCalculatorBody => 'Negli esercizi con i dischi';

  @override
  String get settingOddSet => 'Chiedi conferma per le serie insolite';

  @override
  String get settingOddSetBody =>
      'Quando peso o ripetizioni superano di molto il tuo massimo';

  @override
  String get settingCounts => 'Numero di esercizi e serie';

  @override
  String get settingMuscles => 'Muscoli sotto il nome dell’esercizio';

  @override
  String get settingRestButton => 'Pulsante Recupero in basso';

  @override
  String get settingSupersetButton => 'Pulsante superserie';

  @override
  String get settingElseInMenu => 'Se spento, è nel menu in alto';

  @override
  String get setContinues => 'Completa l’ultima serie';

  @override
  String get setContinuesBefore => 'Completa la serie prima';

  @override
  String setPartOf(int number) {
    return 'Completa la serie $number';
  }

  @override
  String setPartOfReps(int number, int reps) {
    return 'Completa la serie $number · $reps rip. in tutto';
  }

  @override
  String setsDeletePartBody(int number) {
    return 'Vuoi eliminare ciò che completa la serie $number? La serie resta.';
  }

  @override
  String get settingContinues => 'Pulsante “Completa l’ultima serie”';

  @override
  String get settingContinuesBody =>
      'Per finire una serie fallita con meno peso, o per i drop set';

  @override
  String get customiseRestTile =>
      'Tempi pronti, cosa succede dopo una serie, suono e vibrazione';

  @override
  String get customiseRestMenu => 'Personalizza il timer';

  @override
  String get customiseRestAfter => 'Avvio';

  @override
  String get customiseRestTimer => 'Nel timer';

  @override
  String get customiseRestEnd => 'Avvisi';

  @override
  String get settingRestAfterSet => 'Dopo una serie';

  @override
  String get settingRestAsk => 'Proponi il recupero';

  @override
  String get settingRestStart => 'Avvialo da solo';

  @override
  String get settingRestStartBody =>
      'Con il tempo dell’esercizio, oppure quello del coach, oppure l’ultimo usato. Non dopo un riscaldamento né tra gli esercizi di una superserie';

  @override
  String get settingRestNothing => 'Non fare niente';

  @override
  String get settingRestSuperset => 'Recupero nelle superserie';

  @override
  String get settingRestPresets => 'Tempi pronti';

  @override
  String get settingRestPresetsBody =>
      'Da tre a otto. Toccane uno per toglierlo.';

  @override
  String settingRestPresetAdd(String time) {
    return 'Aggiungi $time';
  }

  @override
  String settingRestPresetRemove(String time) {
    return 'Togli $time';
  }

  @override
  String settingRestStepsValue(int less, int more) {
    return '$less e $more s';
  }

  @override
  String settingSeconds(int seconds) {
    return '$seconds s';
  }

  @override
  String get settingRestEnd => 'Alla fine del recupero';

  @override
  String get settingRestEndAuto =>
      'Vibra, e suona se “Suono delle notifiche” è attivo';

  @override
  String get settingRestEndBoth => 'Suono e vibrazione';

  @override
  String get settingRestEndSound => 'Solo suono';

  @override
  String get settingRestEndVibration => 'Solo vibrazione';

  @override
  String get settingRestEndSilent => 'Silenzioso';

  @override
  String get settingRestEndSilentBody => 'Vedi comunque che è finito';

  @override
  String get settingRestOngoing => 'Conto alla rovescia tra le notifiche';

  @override
  String get settingRestOngoingBody => 'Mentre usi altre app';

  @override
  String get settingMessageTime => 'Messaggio dopo una serie';

  @override
  String get settingMessageShort => 'Breve';

  @override
  String get settingMessageNormal => 'Normale';

  @override
  String get settingMessageLong => 'Lungo';

  @override
  String get notifChannelRestNoVibration =>
      'Timer di recupero (senza vibrazione)';

  @override
  String get notifChannelRestQuiet =>
      'Timer di recupero (senza suono né vibrazione)';

  @override
  String get customiseWorkoutCoach => 'Coach';

  @override
  String get customiseWorkoutCoachBody =>
      'Il coach, il tuo obiettivo e la domanda su come ti senti sono nelle Impostazioni, sotto Allenamento.';

  @override
  String get settingCoachRow => 'Proposta del coach';

  @override
  String get settingCoachRowAll => 'Con i dettagli';

  @override
  String get settingCoachRowTarget => 'Solo peso e ripetizioni';

  @override
  String get settingCoachRowOff => 'La scheda Coach resta com’è';

  @override
  String get settingCoachPlates => 'Dischi per lato';

  @override
  String get settingCoachReason => 'Motivo';

  @override
  String get settingCoachReasonBody => '“Perché?” lo spiega sempre per intero';

  @override
  String get settingCoachWarmup => 'Pulsante Serie di riscaldamento';

  @override
  String get settingCoachRest => 'Recupero consigliato';

  @override
  String get settingCoachRating => 'Chiedi com’è andata';

  @override
  String get settingCoachRatingBody =>
      'Se spento, il coach impara solo dalle tue serie';

  @override
  String get settingDeloadOffer => 'Proponi lo scarico';

  @override
  String get settingDeloadOfferBody =>
      'Quando un esercizio è in stallo. La scheda Coach lo mostra comunque';

  @override
  String get customiseTitle => 'Personalizza la home';

  @override
  String get customiseBody =>
      'Trascina per riordinare. Ciò che spegni sparisce dalla home ma resta al suo posto qui, così puoi riaccenderlo senza perdere l\'ordine.';

  @override
  String get customiseAllOff =>
      'Tutte le sezioni sono spente, quindi la home è vuota.';

  @override
  String get customiseHidden => 'Nascosta';

  @override
  String get muscleMapNoGroups =>
      'Ancora nessun gruppo muscolare per questo esercizio: aggiungine con Modifica per vederli evidenziati.';

  @override
  String get muscleMapWorked => 'Muscoli allenati';

  @override
  String muscleMapNotShown(String groups) {
    return 'Non mostrati sul diagramma: $groups';
  }

  @override
  String get muscleAbs => 'Addominali';

  @override
  String get muscleBack => 'Schiena';

  @override
  String get muscleBiceps => 'Bicipiti';

  @override
  String get muscleCalves => 'Polpacci';

  @override
  String get muscleChest => 'Petto';

  @override
  String get muscleCore => 'Core';

  @override
  String get muscleForearms => 'Avambracci';

  @override
  String get muscleFullBody => 'Corpo intero';

  @override
  String get muscleGlutes => 'Glutei';

  @override
  String get muscleHamstrings => 'Femorali';

  @override
  String get muscleObliques => 'Obliqui';

  @override
  String get muscleQuadriceps => 'Quadricipiti';

  @override
  String get muscleShoulders => 'Spalle';

  @override
  String get muscleTriceps => 'Tricipiti';

  @override
  String get muscleFrontDelts => 'Deltoidi anteriori';

  @override
  String get muscleSideDelts => 'Deltoidi laterali';

  @override
  String get muscleRearDelts => 'Deltoidi posteriori';

  @override
  String get muscleLats => 'Dorsali';

  @override
  String get muscleLowerBack => 'Lombari';

  @override
  String get muscleTraps => 'Trapezi';

  @override
  String get muscleAdductors => 'Adduttori';

  @override
  String get muscleNeck => 'Collo';

  @override
  String get muscleUntagged => 'Senza gruppo';

  @override
  String get categoryPush => 'Push';

  @override
  String get categoryPull => 'Pull';

  @override
  String get categoryLegs => 'Legs';

  @override
  String get categoryArms => 'Braccia';

  @override
  String get categoryCore => 'Core';

  @override
  String get categoryFullBody => 'Corpo intero';

  @override
  String get categoryNone => 'Senza categoria';

  @override
  String get widgetThisWeek => 'SETTIMANA';

  @override
  String widgetOfGoal(int goal) {
    return 'di $goal';
  }

  @override
  String widgetDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'mancano $days giorni',
      one: 'manca 1 giorno',
    );
    return '$_temp0';
  }

  @override
  String widgetLastWeeks(int weeks) {
    return 'ULTIME $weeks SETT.';
  }

  @override
  String widgetSessions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessioni',
      one: '1 sessione',
    );
    return '$_temp0';
  }

  @override
  String widgetWorkoutsWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'allenamenti',
      one: 'allenamento',
    );
    return '$_temp0';
  }

  @override
  String get restPaused => 'in pausa';

  @override
  String get restRemaining => 'rimanenti';

  @override
  String get notifWorkoutBody => 'Oggi è in programma il tuo allenamento.';

  @override
  String get notifWeighInBody => 'Registra il tuo peso appena alzato.';

  @override
  String get notifRestDoneBody => 'Tocca alla prossima serie.';

  @override
  String get notifRestPaused => 'Recupero in pausa';

  @override
  String get notifChannelRest => 'Timer di recupero';

  @override
  String get notifChannelRestBody => 'Ti avvisa quando finisce un recupero.';

  @override
  String get notifChannelRestSilent => 'Timer di recupero (silenzioso)';

  @override
  String get notifChannelOngoing => 'Controlli del timer di recupero';

  @override
  String get notifChannelOngoingBody =>
      'Il conto alla rovescia del recupero e i suoi pulsanti, mentre il recupero è in corso.';

  @override
  String get notifChannelReminders => 'Promemoria';

  @override
  String get notifChannelRemindersBody =>
      'I promemoria per allenamento, pesata e abitudini.';

  @override
  String get notifChannelRemindersSilent => 'Promemoria (silenziosi)';

  @override
  String get notifWorkoutTitle => 'È ora di allenarsi';

  @override
  String get notifWeighInTitle => 'Pesata del mattino';

  @override
  String get notifRestDone => 'Recupero finito';

  @override
  String get notifResting => 'Recupero';

  @override
  String notifRestLeft(String time) {
    return 'Mancano $time';
  }

  @override
  String get notifPause => 'Pausa';

  @override
  String get notifResume => 'Riprendi';

  @override
  String get pdfColSet => 'Serie';

  @override
  String get pdfColNote => 'Note';

  @override
  String get pdfDocTitle => 'PlateLog — storico allenamenti';

  @override
  String get pdfTitle => 'Storico allenamenti';

  @override
  String pdfPage(int page, int pages) {
    return 'Pagina $page di $pages';
  }

  @override
  String get pdfNoWorkouts => 'Ancora nessun allenamento completato.';

  @override
  String pdfGenerated(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count allenamenti',
      one: '1 allenamento',
    );
    return 'Creato il $date · $_temp0';
  }

  @override
  String get pdfTime => 'Tempo';

  @override
  String get pdfNoSets => 'Nessuna serie registrata.';

  @override
  String get pdfColExercise => 'Esercizio';

  @override
  String get pdfWarmup => 'riscaldamento';

  @override
  String get setsColumnReps => 'Rip.';

  @override
  String get coachGoalSettingTitle => 'Obiettivo di allenamento';

  @override
  String get coachGoalBalanced => 'Equilibrato';

  @override
  String get coachGoalStrength => 'Forza';

  @override
  String get coachGoalSize => 'Massa';

  @override
  String get coachGoalMaintain => 'Mantenimento';

  @override
  String get coachGoalBalancedBody =>
      'Segue gli intervalli di ripetizioni che usi già.';

  @override
  String get coachGoalStrengthBody =>
      'Meno ripetizioni, carichi più alti, settimana di scarico prima.';

  @override
  String get coachGoalSizeBody =>
      'Almeno 10 ripetizioni a serie prima di aumentare il carico.';

  @override
  String get coachGoalMaintainBody =>
      'Mantiene i tuoi carichi: salgono solo quando ogni serie arriva in cima all\'intervallo.';

  @override
  String coachRepRangeGoal(int min, int max, String goal, int usual) {
    return 'Ripetizioni $min–$max per il tuo obiettivo ($goal), di solito arrivi a $usual';
  }

  @override
  String get coachBlockTitle => 'Blocco di allenamento';

  @override
  String get coachBlockIdleBody =>
      'Pianifica 4–6 settimane di allenamento che finiscono con una settimana di scarico.';

  @override
  String get coachBlockPlan => 'Pianifica un blocco';

  @override
  String get coachBlockSheetTitle => 'Pianifica un blocco di allenamento';

  @override
  String get coachBlockGoalLabel => 'Obiettivo';

  @override
  String get coachBlockLengthLabel => 'Durata';

  @override
  String coachBlockWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count settimane',
      one: '1 settimana',
    );
    return '$_temp0';
  }

  @override
  String coachBlockSummary(int last, int weeks, String date) {
    return 'Settimane 1–$last: allenamento normale. Settimana $weeks: scarico, da $date.';
  }

  @override
  String get coachBlockStyleLabel => 'Tipo di settimane';

  @override
  String get coachBlockStyleSteady => 'Costanti';

  @override
  String get coachBlockStyleLinear => 'Lineari';

  @override
  String get coachBlockLinearBody =>
      'Ogni settimana meno ripetizioni e più carico. Serve alla forza: lì gli studi vedono un piccolo vantaggio sull’allenamento costante, nella massa muscolare nessuno.';

  @override
  String coachBlockLinearLifts(String lifts) {
    return 'Lo seguono i tuoi esercizi principali: $lifts. Gli altri continuano come sempre.';
  }

  @override
  String get coachBlockLinearNone =>
      'Per le settimane lineari serve un esercizio principale da 12 ripetizioni o meno, con almeno 3 sessioni.';

  @override
  String get coachBlockLinearNew =>
      'Novità: i numeri vengono dagli studi e dalla pratica comune, non ancora dai tuoi allenamenti.';

  @override
  String coachBlockWeekLine(int week, String what) {
    return 'Settimana $week: $what';
  }

  @override
  String get coachBlockWeekLight => 'più ripetizioni, carico più leggero';

  @override
  String get coachBlockWeekUsual =>
      'le tue ripetizioni di sempre, vicino al tuo meglio';

  @override
  String get coachBlockWeekHeavy => 'meno ripetizioni, carico più pesante';

  @override
  String get coachBlockWeekPeak =>
      'la più pesante, per una ripetizione in più del tuo meglio';

  @override
  String coachBlockWeekDeload(String date) {
    return 'scarico, da $date';
  }

  @override
  String coachBlockThisWeek(String what) {
    return 'Questa settimana: $what.';
  }

  @override
  String coachBlockNextWeek(String what) {
    return 'La prossima: $what.';
  }

  @override
  String get coachBlockStart => 'Inizia il blocco';

  @override
  String get coachBlockNameBalanced => 'Blocco di allenamento';

  @override
  String get coachBlockNameStrength => 'Blocco di forza';

  @override
  String get coachBlockNameSize => 'Blocco di massa';

  @override
  String get coachBlockNameMaintain => 'Blocco di mantenimento';

  @override
  String coachBlockRunningTitle(String name, int week, int weeks) {
    return '$name · settimana $week di $weeks';
  }

  @override
  String coachBlockDeloadFrom(String date) {
    return 'Settimana di scarico da $date.';
  }

  @override
  String get coachBlockDeloadPill => 'Scarico';

  @override
  String get coachBlockStripLabel => 'Settimane del blocco di allenamento';

  @override
  String get coachBlockEnd => 'Termina il blocco';

  @override
  String get coachBlockEndTitle => 'Terminare il blocco di allenamento?';

  @override
  String get coachBlockEndBody =>
      'La sua settimana di scarico viene tolta dal piano. Il tuo obiettivo resta com\'è.';

  @override
  String get coachBlockEndConfirm => 'Termina';

  @override
  String get exerciseFormTargets => 'I tuoi obiettivi';

  @override
  String get exerciseFormTargetsBody =>
      'Facoltativi. Quello che lasci vuoto lo decide il coach.';

  @override
  String get exerciseFormRest => 'Recupero dopo una serie';

  @override
  String get exerciseFormTargetNone => 'Non impostato';

  @override
  String get exerciseFormRepsFrom => 'Ripetizioni da';

  @override
  String get exerciseFormRepsTo => 'Ripetizioni a';

  @override
  String get exerciseFormRepsSideHelp => 'Per lato';

  @override
  String exerciseFormRepsInvalid(int max) {
    return 'Compila tutti e due, da 1 a $max, prima il più basso';
  }

  @override
  String get exerciseFormTargetRpe => 'Sforzo a cui puntare (RPE)';

  @override
  String get exerciseFormRepsBothSides => 'Ripetizioni di entrambi i lati';

  @override
  String get exerciseFormRepsBothSidesBody =>
      'Per esercizi a un braccio o alternati registrati come totale: 16 vuol dire 8 per lato';

  @override
  String get exerciseFormLoadType => 'Cosa indica il peso';

  @override
  String get loadTypeExternal => 'Carico';

  @override
  String get loadTypeBodyweight => 'Corpo libero';

  @override
  String get loadTypeAssisted => 'Assistito';

  @override
  String get loadTypeExternalBody =>
      'Il peso che sollevi, così come lo registri';

  @override
  String get loadTypeBodyweightBody =>
      'Il tuo peso corporeo più cintura o giubbotto: registra il peso aggiunto, 0 se nessuno';

  @override
  String get loadTypeAssistedBody =>
      'Una macchina o un elastico ti aiuta: registra l’assistenza, di più è più facile';

  @override
  String get setAddedWeight => 'Peso aggiunto';

  @override
  String get setAssistance => 'Assistenza';

  @override
  String get bodyweightHintTitle => 'Sembra un esercizio a corpo libero';

  @override
  String bodyweightHintBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tutte le $count serie allenanti sono registrate sotto 1 kg.',
      one: 'La sua serie allenante è registrata sotto 1 kg.',
    );
    return '$_temp0 Segnarlo a corpo libero, così coach e grafici lo leggono bene?';
  }

  @override
  String get bodyweightHintNotNow => 'Non ora';

  @override
  String get bodyweightHintMark => 'Segna a corpo libero';

  @override
  String bodyweightHintDialogTitle(String name) {
    return 'Segnare $name a corpo libero?';
  }

  @override
  String get bodyweightHintDialogBody =>
      'D’ora in poi il peso che registri è quello aggiunto con cintura o giubbotto, 0 se nessuno. Le serie registrate sotto 1 kg possono diventare 0 kg aggiunti (prima viene salvata una copia dei dati) o restare come sono.';

  @override
  String get bodyweightHintKeep => 'Lascia i pesi';

  @override
  String get bodyweightHintRewrite => 'Portale a 0 kg';

  @override
  String bodyweightHintDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Segnato a corpo libero, $count serie portate a 0 kg',
      one: 'Segnato a corpo libero, 1 serie portata a 0 kg',
      zero: 'Segnato a corpo libero',
    );
    return '$_temp0';
  }

  @override
  String get coachLoadBody => 'Corpo';

  @override
  String coachLoadAdded(String weight) {
    return 'Corpo + $weight';
  }

  @override
  String coachLoadAssisted(String weight) {
    return 'Corpo − $weight';
  }

  @override
  String coachReasonBodyweightMoreReps(int reps, int target, int cap) {
    return '$reps ripetizioni in ogni serie: punta a $target. Il peso si aggiunge quando arrivi a $cap.';
  }

  @override
  String coachReasonBodyweightAddLoad(int reps, int cap) {
    return '$reps ripetizioni, almeno $cap: è ora di aggiungere peso con cintura o giubbotto.';
  }

  @override
  String get coachReasonAssistanceDone =>
      'Non ti serve più assistenza: imposta questo esercizio a Corpo libero.';

  @override
  String get coachUnsupportedBodyWeight =>
      'Registra il tuo peso corporeo (Progressi → Peso corporeo) e il coach potrà pianificare questo esercizio.';

  @override
  String get progressMostAdded => 'PIÙ ZAVORRA';

  @override
  String get progressLeastAssistance => 'MENO ASSISTENZA';

  @override
  String get metricAddedBody =>
      'Peso aggiunto più alto della sessione (Corpo = nessuno)';

  @override
  String get metricAssistanceBody =>
      'Assistenza più bassa della sessione: meno è meglio';

  @override
  String get metricEffectiveBody =>
      'Su peso corporeo più zavorra, o meno assistenza';

  @override
  String get progressRepMaxesAddedBody =>
      'Peso aggiunto più alto per almeno quelle ripetizioni, da sempre';

  @override
  String get progressRepMaxesAssistedBody =>
      'Assistenza più bassa per almeno quelle ripetizioni, da sempre';

  @override
  String get analyticsBodyweightBySets =>
      'Qui gli esercizi a corpo libero e assistiti contano per serie, non per peso.';

  @override
  String get backupErrorSealedNewer =>
      'Questo file cifrato è stato creato da una versione più recente di PlateLog. Aggiorna prima l’app.';

  @override
  String get backupErrorSealedDamaged => 'Il file cifrato è danneggiato.';

  @override
  String get backupErrorPhotos =>
      'Questo è un archivio di foto del corpo, non un backup.';

  @override
  String get backupFailureKeyMissing =>
      'I backup sono cifrati, ma la chiave non è su questo telefono. Imposta di nuovo la passphrase in Impostazioni → Backup.';

  @override
  String get backupErrorNotJson => 'Il file non è un JSON valido.';

  @override
  String get backupErrorNotBackup =>
      'Questo non è un backup di PlateLog (esportazione JSON \"Tutto\").';

  @override
  String get backupErrorNoVersion =>
      'Il backup non indica la versione dello schema.';

  @override
  String backupErrorNewer(int found, int known) {
    return 'Questo backup è stato creato da una versione più recente dell’app (versione dello schema $found; questa arriva alla $known). Aggiorna l’app, poi ripristina.';
  }

  @override
  String get backupErrorNoTables => 'Il backup non contiene tabelle.';

  @override
  String get backupErrorDamaged =>
      'Il backup è danneggiato: alcuni dati non hanno la forma prevista.';

  @override
  String get backupErrorTruncated =>
      'Il backup è troncato o danneggiato: non si riesce a leggerlo fino in fondo. Prova con un\'altra copia.';

  @override
  String backupErrorMissing(String names) {
    return 'Il backup è incompleto. Mancano: $names.';
  }

  @override
  String backupErrorCounts(String details) {
    return 'Il backup non contiene quello che vi era stato salvato: $details.';
  }

  @override
  String backupErrorInvalidRows(String names) {
    return 'Il backup è danneggiato. Valori mancanti o non validi in: $names.';
  }

  @override
  String backupErrorDuplicates(String names) {
    return 'Il backup è danneggiato. Voci ripetute in: $names.';
  }

  @override
  String backupFailureNotWritten(String error) {
    return 'impossibile scriverlo: $error';
  }

  @override
  String get backupFailureMissing => 'il file non c’è dopo il salvataggio.';

  @override
  String backupFailureUnreadable(String error) {
    return 'impossibile rileggerlo: $error';
  }

  @override
  String get backupFailureDamaged =>
      'il file non contiene quello che è stato salvato: è troncato o danneggiato.';

  @override
  String backupFailureNotRestorable(String error) {
    return 'il file è come è stato salvato, ma alcuni dati nell’app non sono validi e non si potrebbe ripristinare: $error';
  }

  @override
  String backupTrialFailed(String error) {
    return 'Non è stato possibile caricare il backup: $error';
  }

  @override
  String backupTrialIncomplete(String details) {
    return 'Non è stato possibile caricare tutto il backup: $details.';
  }

  @override
  String backupTrialUnsound(String error) {
    return 'Il backup si carica, ma i dati che contiene sono danneggiati: $error';
  }

  @override
  String backupCountItem(String name, int found, int expected) {
    return '$name ($found su $expected)';
  }

  @override
  String backupTableName(String table) {
    String _temp0 = intl.Intl.selectLogic(table, {
      'user_profiles': 'profilo e impostazioni',
      'exercise_categories': 'categorie',
      'exercises': 'esercizi',
      'workout_sessions': 'allenamenti',
      'exercise_sets': 'serie',
      'weight_entries': 'peso corporeo',
      'workout_templates': 'modelli',
      'workout_exercise_groups': 'superserie',
      'body_measurements': 'misure',
      'coach_feedback': 'valutazioni del coach',
      'readiness': 'check-in',
      'daily_habits': 'abitudini',
      'foods': 'i tuoi cibi',
      'food_entries': 'cibo mangiato',
      'habit_definitions': 'impostazioni delle abitudini',
      'habit_logs': 'abitudini per giorno',
      'meal_templates': 'pasti salvati',
      'meal_template_items': 'cibi dei pasti salvati',
      'other': 'altri dati',
    });
    return '$_temp0';
  }

  @override
  String get backupWarningChanged =>
      'Questo file è stato modificato dopo che PlateLog l\'ha scritto.';

  @override
  String backupWarningNoExercise(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count serie appartengono a esercizi che non sono nel file. Restano sotto “Deleted exercise”.',
      one: '1 serie appartiene a un esercizio che non è nel file. Resta sotto “Deleted exercise”.',
    );
    return '$_temp0';
  }

  @override
  String backupWarningReferences(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count voci rimandano a dati che non sono nel file e potrebbero non comparire.',
      one: '1 voce rimanda a dati che non sono nel file e potrebbe non comparire.',
    );
    return '$_temp0';
  }

  @override
  String coachRepRangeGoalBothSides(
    int min,
    int max,
    String goal,
    int sideMin,
    int sideMax,
    int usual,
  ) {
    return 'Ripetizioni $min–$max per il tuo obiettivo ($goal), $sideMin–$sideMax per lato, di solito arrivi a $usual';
  }

  @override
  String get regionChest => 'Petto';

  @override
  String get regionChestRole =>
      'Spinge le braccia in avanti e le chiude verso il centro.';

  @override
  String get regionChestCue =>
      'Tieni le scapole vicine e basse: se le spalle scivolano avanti, il lavoro passa a loro.';

  @override
  String get regionShoulders => 'Spalle';

  @override
  String get regionShouldersRole =>
      'Alzano il braccio in ogni direzione e stabilizzano l’articolazione più mobile del corpo.';

  @override
  String get regionShouldersCue =>
      'Alza i pesi leggermente in avanti rispetto al corpo, non esattamente di lato.';

  @override
  String get regionRearDelts => 'Deltoidi posteriori';

  @override
  String get regionRearDeltsRole =>
      'Portano il braccio indietro e tengono aperta la spalla.';

  @override
  String get regionRearDeltsCue =>
      'Guida con i gomiti, larghi, e lascia quasi ferme le scapole.';

  @override
  String get regionTraps => 'Trapezi';

  @override
  String get regionTrapsRole =>
      'Muovono e stabilizzano le scapole, reggono collo e postura.';

  @override
  String get regionTrapsCue =>
      'Nelle tirate pensa ad avvicinare le scapole, non ad alzare le spalle.';

  @override
  String get regionLats => 'Dorsali';

  @override
  String get regionLatsRole =>
      'Portano le braccia dall’alto verso il corpo: è la larghezza della schiena.';

  @override
  String get regionLatsCue =>
      'Tira con i gomiti, come se le mani fossero solo ganci.';

  @override
  String get regionLowerBack => 'Lombari';

  @override
  String get regionLowerBackRole =>
      'Tengono dritta la colonna quando ti pieghi o sollevi.';

  @override
  String get regionLowerBackCue =>
      'Lavorano già in stacchi e squat: schiena neutra prima del carico.';

  @override
  String get regionAbs => 'Addome';

  @override
  String get regionAbsRole =>
      'Collega torace e bacino e impedisce alla schiena di inarcarsi.';

  @override
  String get regionAbsCue =>
      'Espira tutto a fine movimento: senti la contrazione molto di più.';

  @override
  String get regionObliques => 'Obliqui';

  @override
  String get regionObliquesRole =>
      'Ruotano il busto e gli impediscono di piegarsi di lato.';

  @override
  String get regionObliquesCue =>
      'Movimenti lenti e controllati, senza slancio.';

  @override
  String get regionBiceps => 'Bicipiti';

  @override
  String get regionBicepsRole =>
      'Piegano il gomito e girano il palmo verso l’alto.';

  @override
  String get regionBicepsCue =>
      'Gomiti fermi accanto al busto, discesa in 2-3 secondi.';

  @override
  String get regionTriceps => 'Tricipiti';

  @override
  String get regionTricepsRole =>
      'Distendono il gomito: sono la parte più grande del braccio.';

  @override
  String get regionTricepsCue =>
      'Arriva a distensione completa senza bloccare di colpo.';

  @override
  String get regionForearms => 'Avambracci';

  @override
  String get regionForearmsRole =>
      'Muovono polso e dita e decidono quanto è forte la presa.';

  @override
  String get regionForearmsCue =>
      'Crescono con tirate e stacchi se non usi sempre le fasce.';

  @override
  String get regionGlutes => 'Glutei';

  @override
  String get regionGlutesRole =>
      'Estendono l’anca: camminare, salire, saltare, alzarsi.';

  @override
  String get regionGlutesCue =>
      'Fermati un secondo in alto con il bacino sotto, senza inarcare la schiena.';

  @override
  String get regionQuads => 'Quadricipiti';

  @override
  String get regionQuadsRole =>
      'Distendono il ginocchio e frenano quando scendi.';

  @override
  String get regionQuadsCue =>
      'Scendi fin dove il bacino resta fermo; le ginocchia seguono le punte.';

  @override
  String get regionHamstrings => 'Femorali';

  @override
  String get regionHamstringsRole =>
      'Piegano il ginocchio ed estendono l’anca.';

  @override
  String get regionHamstringsCue =>
      'Negli stacchi rumeni spingi indietro il bacino, non abbassare solo il busto.';

  @override
  String get regionAdductors => 'Adduttori';

  @override
  String get regionAdductorsRole =>
      'Chiudono le gambe e stabilizzano il bacino.';

  @override
  String get regionAdductorsCue =>
      'Squat e affondi profondi li allenano già bene.';

  @override
  String get regionCalves => 'Polpacci';

  @override
  String get regionCalvesRole => 'Spingono via il piede a ogni passo.';

  @override
  String get regionCalvesCue =>
      'Pausa in basso, in allungamento, e salita completa.';

  @override
  String get regionShins => 'Tibiali';

  @override
  String get regionShinsRole => 'Alzano il piede e ammortizzano ogni passo.';

  @override
  String get regionShinsCue =>
      'Cammina sui talloni o alza le punte con la schiena al muro.';

  @override
  String get bodyTitle => 'Corpo';

  @override
  String get homeBlockBody => 'Corpo e abitudini';

  @override
  String get bodyTabToday => 'Oggi';

  @override
  String get bodyTabShape => 'Figura';

  @override
  String get bodyTabPhotos => 'Foto';

  @override
  String get bodyTabPlan => 'Piano';

  @override
  String get bodyTabProgress => 'Progressi';

  @override
  String get bodyLight => 'Luce dello studio';

  @override
  String get bodyLightAuto => 'Ora del giorno';

  @override
  String get bodyLightDawn => 'Alba';

  @override
  String get bodyLightDay => 'Giorno';

  @override
  String get bodyLightSunset => 'Tramonto';

  @override
  String get bodyLightNight => 'Notte';

  @override
  String get bodyFigureLabel =>
      'La tua figura 3D. Trascina per girarla, tocca un muscolo per conoscerlo.';

  @override
  String get bodyViewFront => 'Fronte';

  @override
  String get bodyViewSide => 'Lato';

  @override
  String get bodyViewBack => 'Retro';

  @override
  String get bodyPeriodToday => 'Oggi';

  @override
  String bodyPeriodDays(int days) {
    return '$days g';
  }

  @override
  String get bodyScoreOf => 'su 100';

  @override
  String bodyScoreLabel(int points) {
    return 'Punteggio di oggi: $points su 100';
  }

  @override
  String get bodyAllDone => 'Tutto fatto';

  @override
  String get bodyRestDay => 'Giorno di riposo';

  @override
  String get bodyRestDayBody =>
      'Hai fatto gli allenamenti della settimana. Oggi contano solo le abitudini.';

  @override
  String get bodyNoWorkout => 'Nessun allenamento previsto';

  @override
  String get bodyNoWorkoutBody =>
      'Crea la settimana nella scheda Piano, o inizia un allenamento vuoto.';

  @override
  String bodySetsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mancano $count serie',
      one: 'Manca 1 serie',
    );
    return '$_temp0';
  }

  @override
  String bodySetsDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serie fatte',
      one: '1 serie fatta',
    );
    return '$_temp0';
  }

  @override
  String bodyActiveWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count settimane attive',
      one: '1 settimana attiva',
    );
    return '$_temp0';
  }

  @override
  String get bodyFeelTitle => 'Come stai?';

  @override
  String get bodyFeelUnset => 'Da indicare';

  @override
  String get bodyFeel1 => 'Scarico';

  @override
  String get bodyFeel2 => 'Stanco';

  @override
  String get bodyFeel3 => 'Normale';

  @override
  String get bodyFeel4 => 'Bene';

  @override
  String get bodyFeel5 => 'Al massimo';

  @override
  String get bodyFeelHint =>
      'Se sei stanco abbassa il cursore: il piano di oggi si alleggerisce.';

  @override
  String get bodyFeelLight =>
      'Oggi una serie in meno per esercizio: conta esserci, non strafare.';

  @override
  String get bodySetsTitle => 'Serie di oggi';

  @override
  String get bodySetsNext => 'Prossimo allenamento';

  @override
  String bodySetsOf(int done, int planned) {
    return '$done di $planned';
  }

  @override
  String get bodyHabitWater => 'Acqua';

  @override
  String get bodyHabitSleep => 'Sonno';

  @override
  String get bodyHabitSteps => 'Passi';

  @override
  String bodyHabitWaterUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'bicch.',
      one: 'bicch.',
    );
    return '$_temp0';
  }

  @override
  String bodyHabitMore(String habit) {
    return 'Più $habit';
  }

  @override
  String bodyHabitLess(String habit) {
    return 'Meno $habit';
  }

  @override
  String bodyHabitProgress(String value, String target) {
    return '$value di $target';
  }

  @override
  String bodyMuscleSets(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serie negli ultimi 7 giorni.',
      one: '1 serie negli ultimi 7 giorni.',
      zero: 'Nessuna serie negli ultimi 7 giorni.',
    );
    return '$_temp0';
  }

  @override
  String get bodyMuscleSetsGood => 'Un buon volume settimanale.';

  @override
  String get bodyMuscleFeel => 'Per sentirlo lavorare';

  @override
  String get bodyMuscleExercises => 'I tuoi esercizi';

  @override
  String get bodyMuscleNoExercises =>
      'Nessun esercizio nella tua libreria elenca questo muscolo.';

  @override
  String get bodyMusclePriority => 'Rendilo prioritario';

  @override
  String get bodyMusclePriorityOn => 'Togli dalle priorità';

  @override
  String get bodyMusclePriorityHint =>
      'I muscoli prioritari hanno una serie in più in ogni esercizio del piano che li allena per primi.';

  @override
  String bodyNumberRange(String range) {
    return 'Tra $range';
  }

  @override
  String get bodyHabitWaterHint => 'Bicchieri da circa 250 ml.';

  @override
  String get bodyShapeTitle => 'La tua figura';

  @override
  String get bodyShapeIntro =>
      'Prende le tue misure: un metro attorno al modello segna lo stesso. Quello che non hai misurato è stimato e segnato con ≈. Tocca un valore per cambiarlo.';

  @override
  String get bodyNow => 'Adesso';

  @override
  String get bodyIn12Weeks => 'Tra 12 settimane';

  @override
  String bodyForecastNote(String goal) {
    return 'Simulazione prudente per “$goal”, non una promessa.';
  }

  @override
  String get bodyBasics => 'Dati di base';

  @override
  String get bodySex => 'Figura';

  @override
  String get bodySexMale => 'Maschile';

  @override
  String get bodySexFemale => 'Femminile';

  @override
  String get bodyBirthYear => 'Anno di nascita';

  @override
  String get bodyBirthYearHint =>
      'Serve per le calorie del piano. Viene salvato solo l’anno.';

  @override
  String get bodyHeight => 'Altezza';

  @override
  String get bodyWeight => 'Peso';

  @override
  String get bodyWeightHint => 'Viene salvato come pesata di oggi.';

  @override
  String bodyAge(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years anni',
      one: '1 anno',
    );
    return '$_temp0';
  }

  @override
  String get bodyTape => 'Misure col metro';

  @override
  String get bodyTapeHint =>
      'Metro aderente ma non stretto. I nuovi valori vengono salvati con la data di oggi.';

  @override
  String get bodyEstimated => 'stima';

  @override
  String get bodyGirthArm => 'Braccio';

  @override
  String get bodyGirthThigh => 'Coscia';

  @override
  String get bodyGirthCalf => 'Polpaccio';

  @override
  String get bodyLeft => 'Sinistro';

  @override
  String get bodyRight => 'Destro';

  @override
  String get bodyLeftThigh => 'Sinistra';

  @override
  String get bodyRightThigh => 'Destra';

  @override
  String get bodyHowNeck =>
      'Appena sotto la laringe, un po’ più in basso davanti.';

  @override
  String get bodyHowChest =>
      'All’altezza dei capezzoli, braccia lungo i fianchi, dopo aver espirato.';

  @override
  String get bodyHowWaistMale => 'All’ombelico, pancia rilassata.';

  @override
  String get bodyHowWaistFemale =>
      'Nel punto più stretto, sopra l’ombelico. La formula del grasso la vuole lì.';

  @override
  String get bodyHowHips => 'Nel punto più largo dei glutei, piedi uniti.';

  @override
  String get bodyHowArm => 'A metà tra spalla e gomito, braccio rilassato.';

  @override
  String get bodyHowThigh =>
      'Subito sotto il gluteo, peso su entrambe le gambe.';

  @override
  String get bodyHowCalf => 'Nel punto più largo, in piedi.';

  @override
  String get bodyReadingTitle => 'Cosa dice il tuo corpo';

  @override
  String get bodyFat => 'grasso';

  @override
  String get bodyFatLogged => 'grasso, registrato';

  @override
  String get bodyFatTape => 'grasso, dai giri';

  @override
  String get bodyFatGuess => 'grasso, stima molto larga';

  @override
  String get bodyWaistToHeight => 'vita ÷ altezza';

  @override
  String get bodyChestToWaist => 'petto ÷ vita';

  @override
  String get bodyReadUnderweight =>
      'Il peso è sotto l’intervallo di riferimento per la tua altezza. Prima di allenarti forte parlane con un medico: la priorità è mangiare a sufficienza.';

  @override
  String get bodyReadWaistOver =>
      'La vita supera metà dell’altezza. Funzionano bene insieme: pesi 2-4 volte a settimana, passi ogni giorno, sonno regolare.';

  @override
  String get bodyReadWaistFine =>
      'La vita è sotto metà dell’altezza, il riferimento usato per la salute: puoi concentrarti su forza e muscolo.';

  @override
  String get bodyReadMeasure =>
      'Misura collo, vita e fianchi: la stima del grasso diventa più attendibile.';

  @override
  String bodyReadBehind(String muscles) {
    return 'Questa settimana hai lavorato poco: $muscles.';
  }

  @override
  String get bodyReadNote =>
      'Il grasso usa la formula col metro della US Navy, o la formula RFM quando c’è solo la vita: entrambe possono sbagliare di diversi punti. PlateLog orienta l’allenamento, non fa diagnosi.';

  @override
  String get bodyReadIncomplete =>
      'Inserisci altezza e peso per leggere i tuoi numeri.';

  @override
  String bodyCardSets(int done, int planned) {
    return '$done serie su $planned';
  }

  @override
  String get bodyPlanTitle => 'Il tuo piano';

  @override
  String get bodyPlanIntro =>
      'La figura mostra che cosa allena questa settimana.';

  @override
  String get bodyGoalTitle => 'Obiettivo';

  @override
  String get bodyGoalMuscle => 'Più muscolo';

  @override
  String get bodyGoalLeaner => 'Meno grasso';

  @override
  String get bodyGoalStrength => 'Più forza';

  @override
  String get bodyGoalHealth => 'Stare bene';

  @override
  String get bodyGoalLeanEnough =>
      'Con il tuo peso attuale non serve mangiare meno: il piano tiene le calorie stabili e punta sulla forza.';

  @override
  String get bodyDaysTitle => 'Giorni a settimana';

  @override
  String get bodyEquipmentTitle => 'Attrezzatura';

  @override
  String get bodyEquipmentGym => 'Palestra';

  @override
  String get bodyEquipmentDumbbells => 'Manubri';

  @override
  String get bodyEquipmentBands => 'Elastici';

  @override
  String get bodyEquipmentNone => 'Niente';

  @override
  String get bodyPriorityTitle => 'Muscoli su cui insistere';

  @override
  String get bodyWeekTitle => 'La settimana';

  @override
  String get bodyWeekProgress =>
      'Quando arrivi al massimo delle ripetizioni in ogni serie, aumenta il carico. In allenamento ci pensa il coach.';

  @override
  String get bodyDayFullA => 'Corpo intero A';

  @override
  String get bodyDayFullB => 'Corpo intero B';

  @override
  String get bodyDayFullC => 'Corpo intero C';

  @override
  String get bodyDayUpperA => 'Parte alta A';

  @override
  String get bodyDayUpperB => 'Parte alta B';

  @override
  String get bodyDayLowerA => 'Parte bassa A';

  @override
  String get bodyDayLowerB => 'Parte bassa B';

  @override
  String get bodyDayPush => 'Spinta';

  @override
  String get bodyDayPull => 'Tirata';

  @override
  String get bodyDayLegs => 'Gambe';

  @override
  String bodyLiftReps(int sets, int min, int max) {
    return '$sets × $min–$max';
  }

  @override
  String bodyLiftToLimit(int sets) {
    return '$sets × quasi al limite';
  }

  @override
  String bodyLiftRest(String time) {
    return 'pausa $time';
  }

  @override
  String get bodyLiftNew => 'nuovo';

  @override
  String get bodySavePlan => 'Salva come modelli';

  @override
  String get bodySavePlanTitle => 'Salvare la settimana?';

  @override
  String bodySavePlanBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modelli verranno aggiunti',
      one: '1 modello verrà aggiunto',
    );
    return '$_temp0 ai tuoi. Niente viene sostituito.';
  }

  @override
  String bodySavePlanNew(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count esercizi non sono nella tua libreria e verranno aggiunti: $names.',
      one: '1 esercizio non è nella tua libreria e verrà aggiunto: $names.',
    );
    return '$_temp0';
  }

  @override
  String bodySavePlanGoal(int days, int goal) {
    return 'Porta l’obiettivo settimanale a $days allenamenti (ora $goal)';
  }

  @override
  String bodyPlanSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modelli salvati',
      one: '1 modello salvato',
    );
    return '$_temp0';
  }

  @override
  String get bodyEatTitle => 'Quanto mangiare';

  @override
  String get bodyEatTarget => 'kcal al giorno, punto di partenza';

  @override
  String get bodyEatProtein => 'proteine al giorno';

  @override
  String get bodyEatUsed => 'kcal consumate, stima';

  @override
  String bodyEatNote(String grams) {
    return 'Stime con la formula di Mifflin-St Jeor e $grams g di proteine per kg. Con patologie, gravidanza o un rapporto difficile col cibo, lascia stare i numeri e parlane con un medico o un dietista.';
  }

  @override
  String get bodyEatIncomplete =>
      'Per vederlo inserisci figura di base, anno di nascita, altezza e peso nella scheda Figura.';

  @override
  String get bodyEatMinor => 'Gli obiettivi di calorie sono solo per adulti.';

  @override
  String get macroTitle => 'Macro';

  @override
  String get macroProtein => 'Proteine';

  @override
  String get macroCarbs => 'Carboidrati';

  @override
  String get macroFat => 'Grassi';

  @override
  String get macroAdd => 'Aggiungi cibo';

  @override
  String macroTileProtein(String grams) {
    return 'Proteine $grams g';
  }

  @override
  String macroTileValue(String kcal, String grams, String target) {
    return '$kcal kcal, $grams di $target g di proteine';
  }

  @override
  String macroSum(String kcal, String grams) {
    return '$kcal kcal · $grams g proteine';
  }

  @override
  String macroOf(String grams, String target) {
    return '$grams di $target g';
  }

  @override
  String macroLeft(String kcal) {
    return '$kcal kcal rimaste';
  }

  @override
  String macroOver(String kcal) {
    return '$kcal kcal in più';
  }

  @override
  String get macroEaten => 'Cosa hai mangiato';

  @override
  String get macroEmpty => 'Niente registrato per questo giorno.';

  @override
  String macroWeekAverage(int days, String kcal, String grams) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other:
          'Media dei $days giorni registrati: $kcal kcal, $grams g di proteine.',
      one: '1 giorno registrato: $kcal kcal, $grams g di proteine.',
    );
    return '$_temp0';
  }

  @override
  String get macroWeekEmpty => 'Niente registrato in questa settimana.';

  @override
  String get macroWeekBefore => 'Settimana precedente';

  @override
  String get macroWeekAfter => 'Settimana successiva';

  @override
  String macroDayValue(String day, String kcal) {
    return '$day: $kcal kcal';
  }

  @override
  String get macroTargets => 'Obiettivi giornalieri';

  @override
  String get macroTargetsHint =>
      'I carboidrati prendono quello che resta dopo proteine e grassi.';

  @override
  String macroTargetsCarbs(String grams) {
    return 'Carboidrati: $grams g';
  }

  @override
  String get macroTargetsTooMuch =>
      'Proteine e grassi da soli superano queste kcal.';

  @override
  String get macroTargetsSuggested => 'Usa quelli suggeriti';

  @override
  String get macroTargetsOwn => 'Questi obiettivi li hai scelti tu.';

  @override
  String get macroTargetsKcal => 'kcal al giorno, il tuo obiettivo';

  @override
  String get macroTargetsMissing =>
      'Per avere obiettivi suggeriti inserisci figura di base, anno di nascita, altezza e peso nella scheda Figura. Oppure scegli i tuoi.';

  @override
  String get foodSearch => 'Cerca un cibo';

  @override
  String get foodLately => 'Mangiati di recente';

  @override
  String get foodOwn => 'I tuoi cibi';

  @override
  String get foodCommon => 'Cibi comuni';

  @override
  String get foodNew => 'Nuovo cibo';

  @override
  String get foodNumbers => 'Solo numeri';

  @override
  String get foodNumbersHint =>
      'Per un pasto che non puoi pesare: basta quello che sai.';

  @override
  String get foodNoMatch =>
      'Nessun cibo con questo nome. Aggiungilo con “Nuovo cibo”: i numeri sono sull’etichetta.';

  @override
  String foodAddThis(String food) {
    return 'Aggiungi $food';
  }

  @override
  String foodRemoved(String food) {
    return '$food: eliminato';
  }

  @override
  String foodGrams(String amount) {
    return '$amount g';
  }

  @override
  String foodPortions(num count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$amount porzioni',
      one: '$amount porzione',
    );
    return '$_temp0';
  }

  @override
  String get foodPortionUnit => 'porzioni';

  @override
  String get foodAmount => 'Quantità';

  @override
  String get foodLess => 'Meno';

  @override
  String get foodMore => 'Più';

  @override
  String foodPiece(String grams) {
    return 'Uno pesa circa $grams g.';
  }

  @override
  String get foodNameField => 'Nome';

  @override
  String get foodNameOptional => 'Nome (facoltativo)';

  @override
  String get foodNameMissing => 'Dagli un nome';

  @override
  String get foodPer100 => 'Per 100 g o ml';

  @override
  String get foodPerPortion => 'Per porzione';

  @override
  String foodKcalFromMacros(String kcal) {
    return '≈ $kcal dai macro';
  }

  @override
  String get foodTooMuch => 'Più di 100 g su 100 g';

  @override
  String get foodEdit => 'Modifica questo cibo';

  @override
  String get foodSource =>
      'Valori dei cibi comuni: USDA FoodData Central. I carboidrati sono senza fibre, come sulle etichette europee.';

  @override
  String get foodNames =>
      'chickenBreastRaw=Petto di pollo, crudo|chickenBreastCooked=Petto di pollo, cotto|chickenThighRaw=Coscia di pollo senza pelle, cruda|chickenThighCooked=Coscia di pollo senza pelle, cotta|chickenDrumstickRaw=Fuso di pollo senza pelle, crudo|chickenLiverRaw=Fegatini di pollo, crudi|turkeyBreastRaw=Petto di tacchino, crudo|turkeyBreastCooked=Petto di tacchino, cotto|turkeySliced=Fesa di tacchino affettata|beefMince5Raw=Macinato di manzo 5% grassi, crudo|beefMince10Raw=Macinato di manzo 10% grassi, crudo|beefMince15Raw=Macinato di manzo 15% grassi, crudo|beefMince10Cooked=Macinato di manzo 10% grassi, cotto|beefSteakRaw=Bistecca di manzo magra, cruda|beefSteakCooked=Bistecca di manzo magra, cotta|beefFilletRaw=Filetto di manzo, crudo|beefLiverRaw=Fegato di manzo, crudo|vealRaw=Vitello magro, crudo|porkLoinRaw=Lonza di maiale, cruda|porkLoinCooked=Lonza di maiale, cotta|porkFilletRaw=Filetto di maiale, crudo|lambRaw=Agnello magro, crudo|horseRaw=Carne di cavallo, cruda|rabbitRaw=Coniglio, crudo|sausageRaw=Salsiccia di maiale, cruda|hotDog=Würstel|hamCooked=Prosciutto cotto|driedBeef=Bresaola, manzo essiccato|salami=Salame|mortadella=Mortadella|baconCooked=Bacon, cotto|salmonRaw=Salmone, crudo|salmonCooked=Salmone, cotto|salmonSmoked=Salmone affumicato|tunaWater=Tonno al naturale, sgocciolato|tunaOil=Tonno sott’olio, sgocciolato|tunaRaw=Tonno fresco, crudo|codRaw=Merluzzo, crudo|codCooked=Merluzzo, cotto|seaBassRaw=Branzino, crudo|troutRaw=Trota, cruda|swordfishRaw=Pesce spada, crudo|tilapiaRaw=Tilapia, cruda|mackerelRaw=Sgombro, crudo|sardinesOil=Sardine sott’olio, sgocciolate|anchoviesOil=Acciughe sott’olio, sgocciolate|prawnsRaw=Gamberi, crudi|squidRaw=Calamari, crudi|octopusRaw=Polpo, crudo|musselsRaw=Cozze, crude|fishFingers=Bastoncini di pesce, cotti|egg=Uovo|eggWhite=Albume|eggYolk=Tuorlo|milkWhole=Latte intero|milkSemi=Latte parzialmente scremato|milkSkimmed=Latte scremato|yogurtGreek0=Yogurt greco 0% grassi|yogurtGreek5=Yogurt greco 5% grassi|yogurtWhole=Yogurt bianco intero|yogurtLow=Yogurt bianco magro|yogurtFruit=Yogurt magro alla frutta|kefir=Kefir|cottageCheese=Fiocchi di latte|ricotta=Ricotta|mozzarella=Mozzarella|parmesan=Parmigiano|pecorino=Pecorino|feta=Feta|gouda=Gouda|cheddar=Cheddar|swissCheese=Emmental|provolone=Provolone|fontina=Fontina|brie=Brie|blueCheese=Formaggio erborinato, gorgonzola|goatCheese=Caprino fresco|creamCheese=Formaggio spalmabile|cream=Panna|butter=Burro|wheyProtein=Proteine del siero in polvere|soyProtein=Proteine isolate della soia|tofu=Tofu|tempeh=Tempeh|soyMilk=Bevanda di soia senza zuccheri|almondMilk=Bevanda di mandorla senza zuccheri|riceRaw=Riso bianco, crudo|riceCooked=Riso bianco, cotto|riceBrownRaw=Riso integrale, crudo|riceBrownCooked=Riso integrale, cotto|pastaRaw=Pasta, cruda|pastaCooked=Pasta, cotta|pastaWholeRaw=Pasta integrale, cruda|pastaWholeCooked=Pasta integrale, cotta|eggPastaRaw=Pasta all’uovo secca, cruda|riceNoodlesCooked=Spaghetti di riso, cotti|couscousRaw=Couscous, crudo|couscousCooked=Couscous, cotto|bulgurRaw=Bulgur, crudo|quinoaRaw=Quinoa, cruda|quinoaCooked=Quinoa, cotta|barleyRaw=Orzo perlato, crudo|speltRaw=Farro, crudo|cornmeal=Farina di mais per polenta|oats=Fiocchi d’avena|cornFlakes=Corn flakes|granola=Granola|flourWhite=Farina bianca|flourWhole=Farina integrale|breadWhite=Pane bianco|breadWhole=Pane integrale|breadRye=Pane di segale|pita=Pane pita|focaccia=Focaccia|tortillaWheat=Piadina o tortilla di grano|rusks=Fette biscottate|breadsticks=Grissini|crackers=Cracker|riceCakes=Galletta di riso|pizza=Pizza al formaggio|potatoRaw=Patate, crude|potatoBoiled=Patate, bollite|potatoBaked=Patate, al forno|fries=Patatine fritte|sweetPotatoRaw=Patata dolce, cruda|sweetPotatoCooked=Patata dolce, al forno|lentilsRaw=Lenticchie, secche|lentilsCooked=Lenticchie, cotte|chickpeasRaw=Ceci, secchi|chickpeasTin=Ceci in scatola, sgocciolati|beansTin=Fagioli in scatola, sgocciolati|blackBeansCooked=Fagioli neri, cotti|peasFrozen=Piselli, surgelati|broadBeans=Fave, fresche|edamame=Edamame|lupins=Lupini, cotti|hummus=Hummus|apple=Mela|banana=Banana|orange=Arancia|tangerine=Mandarino|pear=Pera|peach=Pesca|kiwi=Kiwi|apricot=Albicocca|plum=Prugna|strawberries=Fragole|blueberries=Mirtilli|raspberries=Lamponi|cherries=Ciliegie|grapes=Uva|pineapple=Ananas|mango=Mango|melon=Melone|watermelon=Anguria|persimmon=Caco|pomegranate=Melagrana|avocado=Avocado|dates=Dattero Medjool|raisins=Uvetta|figsDried=Fichi secchi|apricotsDried=Albicocche secche|orangeJuice=Succo d’arancia|appleJuice=Succo di mela|tomato=Pomodori|tomatoPassata=Passata di pomodoro|tomatoesTin=Pomodori pelati|courgette=Zucchine|carrot=Carote|broccoli=Broccoli|cauliflower=Cavolfiore|cabbage=Cavolo cappuccio|sprouts=Cavolini di Bruxelles|kale=Cavolo riccio|spinach=Spinaci|chard=Bietole|lettuce=Lattuga|rocket=Rucola|radicchio=Radicchio|pepper=Peperoni|aubergine=Melanzane|cucumber=Cetrioli|fennel=Finocchi|celery=Sedano|onion=Cipolla|mushrooms=Funghi|asparagus=Asparagi|greenBeans=Fagiolini|artichoke=Carciofi|pumpkin=Zucca|beetroot=Barbabietola, cotta|sweetcorn=Mais in scatola|almonds=Mandorle|walnuts=Noci|hazelnuts=Nocciole|cashews=Anacardi|pistachios=Pistacchi|peanuts=Arachidi tostate|pineNuts=Pinoli|peanutButter=Burro d’arachidi|almondButter=Burro di mandorle|chia=Semi di chia|flax=Semi di lino|sunflowerSeeds=Semi di girasole|pumpkinSeeds=Semi di zucca|oliveOil=Olio d’oliva|seedOil=Olio di semi di girasole|coconutOil=Olio di cocco|olives=Olive verdi|mayonnaise=Maionese|ketchup=Ketchup|pesto=Pesto alla genovese|soySauce=Salsa di soia|honey=Miele|sugar=Zucchero|jam=Marmellata|hazelnutSpread=Crema di nocciole e cacao|chocolateDark=Cioccolato fondente 70–85%|chocolateMilk=Cioccolato al latte|biscuits=Biscotti secchi|croissant=Cornetto|spongeCake=Pan di Spagna|iceCream=Gelato alla vaniglia|granolaBar=Barretta di cereali|crisps=Patatine in busta|popcorn=Popcorn semplici|cola=Cola|energyDrink=Bevanda energetica|beer=Birra|wineRed=Vino rosso|wineWhite=Vino bianco|espresso=Caffè espresso senza zucchero';

  @override
  String bodyProgressSince(String change, String date) {
    return '$change dal $date';
  }

  @override
  String bodyProgressSteady(String date) {
    return 'Peso stabile dal $date';
  }

  @override
  String get bodyProgressTitle => 'I tuoi progressi';

  @override
  String get bodyWeightEmpty =>
      'Registra il peso una volta a settimana e qui comparirà la curva.';

  @override
  String get bodyFiveWeeks => 'Ultime cinque settimane';

  @override
  String get bodyFiveWeeksHint =>
      'Ogni quadrato è un giorno: più è acceso, più serie hai fatto.';

  @override
  String bodyDaySets(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count serie',
      one: '1 serie',
      zero: 'nessuna serie',
    );
    return '$date: $_temp0';
  }

  @override
  String get bodySetsPerMuscle => 'Serie per muscolo, ultimi 7 giorni';

  @override
  String get bodySetsPerMuscleHint =>
      'Una serie conta per ogni muscolo elencato nell’esercizio. Toccane uno per conoscerlo.';

  @override
  String get bodyMeasuresTitle => 'Misure registrate';

  @override
  String get bodyMeasuresDate => 'Data';

  @override
  String get bodyMeasuresEmpty => 'Ancora nessuna misura.';

  @override
  String get bodyPhotosTitle => 'Dalle foto alla figura';

  @override
  String get bodyPhotosIntro =>
      'Aggiungi una foto di fronte e una di lato, metti i punti sui bordi del corpo e PlateLog calcola i giri.';

  @override
  String get bodyPhotosPrivate =>
      'Le foto restano in questa app, su questo telefono. Non vengono mai caricate online e nessun backup le contiene. Escono dall’app solo in un archivio cifrato che crei tu. Se disinstalli PlateLog vengono eliminate.';

  @override
  String get photoArchiveTitle => 'Su un altro telefono';

  @override
  String get photoArchiveBody =>
      'Metti tutte le foto e i loro punti in un file cifrato, e aggiungilo sull’altro telefono. Quello che c’è già lì non cambia.';

  @override
  String get photoArchiveMake => 'Crea un archivio';

  @override
  String get photoArchiveBring => 'Aggiungi da un archivio';

  @override
  String get photoArchiveMakeBody =>
      'La passphrase serve per aprire l’archivio sull’altro telefono. Nessuno può recuperarla.\n\nIl file va in Download/PlateLog. Eliminalo quando le foto sono arrivate.';

  @override
  String photoArchiveMade(String location) {
    return 'Le tue foto sono in un file cifrato:\n$location';
  }

  @override
  String photoArchiveIn(int added, int known) {
    String _temp0 = intl.Intl.pluralLogic(
      added,
      locale: localeName,
      other: '$added foto aggiunte',
      one: '1 foto aggiunta',
      zero: 'Nessuna foto nuova',
    );
    String _temp1 = intl.Intl.pluralLogic(
      known,
      locale: localeName,
      other: ', $known c’erano già.',
      one: ', 1 c’era già.',
      zero: '.',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get photoArchiveNotOurs =>
      'Questo non è un archivio di foto di PlateLog.';

  @override
  String get photoArchiveIsBackup =>
      'Questo è un backup, non foto. Ripristinalo in Impostazioni → Ripristina da backup.';

  @override
  String get photoArchiveDamaged =>
      'L’archivio è danneggiato. Nessuna foto è stata aggiunta.';

  @override
  String get photoArchiveNotWritten =>
      'L’archivio riletto non è uguale a quello scritto. Le tue foto sono ancora tutte qui: riprova.';

  @override
  String get bodyPhotosTips =>
      'Telefono all’altezza dell’ombelico, a 2,5-3 metri, corpo intero, vestiti aderenti, braccia un po’ staccate.';

  @override
  String get bodyPhotosMinor =>
      'Le foto del corpo sono solo per adulti. La figura e gli allenamenti funzionano comunque dalle misure.';

  @override
  String get bodyPhotoFront => 'Di fronte';

  @override
  String get bodyPhotoSide => 'Di lato';

  @override
  String get bodyPhotoBack => 'Di spalle';

  @override
  String get bodyPhotoForMeasures => 'per i giri';

  @override
  String get bodyPhotoForCompare => 'per confrontare';

  @override
  String get bodyPhotoCamera => 'Scatta una foto';

  @override
  String get bodyPhotoGallery => 'Scegli dalla galleria';

  @override
  String get bodyPhotoFailed =>
      'Non riesco ad aprire questa immagine. Prova con un JPG o un PNG.';

  @override
  String get bodyPhotoSaving => 'Preparo la foto…';

  @override
  String get bodyPhotoEditFront =>
      'Trascina ogni punto sul bordo del corpo. Testa e piedi danno la scala; poi spalle, petto, vita e fianchi.';

  @override
  String get bodyPhotoEditSide =>
      'Trascina ogni punto sul bordo del corpo. Testa e piedi danno la scala; poi petto, vita e fianchi.';

  @override
  String get bodyPhotoEditBack =>
      'Trascina ogni punto sul bordo del corpo. Testa e piedi danno la scala; poi spalle e fianchi.';

  @override
  String get bodyPhotoWidths => 'Larghezza';

  @override
  String get bodyPhotoDepths => 'Profondità';

  @override
  String get bodyPhotoNeedsHeight =>
      'Inserisci l’altezza nella scheda Figura per trasformare la foto in misure.';

  @override
  String bodyPhotoTilt(String shoulders, String hips) {
    return 'Spalle $shoulders, fianchi $hips. Pochi gradi sono comuni e dipendono anche dalla posa.';
  }

  @override
  String get bodyTiltLevel => 'in linea';

  @override
  String bodyTiltLeft(String degrees) {
    return '$degrees° più in alto a sinistra nella foto';
  }

  @override
  String bodyTiltRight(String degrees) {
    return '$degrees° più in alto a destra nella foto';
  }

  @override
  String get bodyPointHead => 'Cima della testa';

  @override
  String get bodyPointFeet => 'Pianta dei piedi';

  @override
  String get bodyPointShoulders => 'Spalle';

  @override
  String bodyPointLeft(String name) {
    return '$name, bordo sinistro';
  }

  @override
  String bodyPointRight(String name) {
    return '$name, bordo destro';
  }

  @override
  String get bodyPhotoDelete => 'Elimina foto';

  @override
  String get bodyPhotoDeleteBody => 'Questa foto viene eliminata per sempre.';

  @override
  String get bodyPhotoDeleteAll => 'Elimina tutte le foto';

  @override
  String bodyPhotoDeleteAllBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count foto vengono eliminate',
      one: '1 foto viene eliminata',
    );
    return '$_temp0 per sempre. Nessun backup le contiene.';
  }

  @override
  String get bodyPhotoResult => 'Giri ricavati dalle foto';

  @override
  String get bodyPhotoResultBoth => 'Calcolati da fronte e lato.';

  @override
  String get bodyPhotoResultFront =>
      'Senza la foto di lato la profondità è ipotizzata: aggiungila per un risultato migliore.';

  @override
  String get bodyPhotoResultNote =>
      'Vestiti, prospettiva e punti messi male possono spostare il risultato anche di 5-10 cm: verifica col metro.';

  @override
  String get bodyPhotoImplausible =>
      'Almeno una misura non è plausibile. Riapri la foto e controlla che i punti siano sui bordi del corpo.';

  @override
  String get bodyPhotoUse => 'Usali per la figura';

  @override
  String get bodyPhotoUseNote => 'Dalle foto';

  @override
  String get bodyPhotoMine => 'Le tue foto';

  @override
  String get bodyPhotoCompare => 'Prima e dopo';

  @override
  String get bodyPhotoCompareHint =>
      'Trascina sull’immagine. Le due foto sono allineate a testa e piedi.';

  @override
  String get bodyClearKeepsPhotos =>
      'Le foto del corpo non vengono toccate: eliminale da Corpo → Foto.';

  @override
  String get historyLoadError => 'Impossibile caricare gli allenamenti.';

  @override
  String get homeWelcomeUnnamed => 'Ciao!';

  @override
  String get bodyTrend => 'Tendenza';

  @override
  String get bodyWeighed => 'Pesate';

  @override
  String get bodyTrendHint =>
      'La linea toglie gli alti e bassi quotidiani di acqua e cibo.';

  @override
  String bodyRate(String change, String percent) {
    return '$change a settimana ($percent%)';
  }

  @override
  String get bodyRateNeeds =>
      'Per il ritmo settimanale servono almeno quattro pesate nelle ultime tre settimane, con dieci giorni tra la prima e l’ultima.';

  @override
  String bodyPaceGood(String goal) {
    return 'Un buon ritmo per “$goal”.';
  }

  @override
  String bodyPaceZone(String goal, String low, String high) {
    return 'Per “$goal” l’ideale è tra $low% e $high% a settimana.';
  }

  @override
  String get bodyPaceFast =>
      'Oltre l’1% a settimana, col grasso se ne va anche il muscolo: mangia un po’ di più.';

  @override
  String get bodyFatWaist => 'grasso, dalla vita';

  @override
  String get bodyWaistToHips => 'vita ÷ fianchi';

  @override
  String get bodyFatMass => 'grasso';

  @override
  String get bodyLeanMass => 'massa magra';

  @override
  String get bodyLeanIndex => 'indice di magro (FFMI)';

  @override
  String get bodyReadWaistHigh =>
      'La vita supera i sei decimi dell’altezza, la fascia che i medici considerano alta. Vale la pena fare un controllo, e contano anche pochi centimetri in meno.';

  @override
  String get bodyReadWaistSite =>
      'I medici la misurano a metà tra costole e fianchi, qualche centimetro in più del punto più stretto: lì potrebbe superare la metà.';

  @override
  String bodySides(String left, String right, String unit, String percent) {
    return 'S $left · D $right $unit ($percent%)';
  }

  @override
  String get bodySidesHint =>
      'Fino a mezzo centimetro può dipendere dal metro.';

  @override
  String get bodyGirthsTitle => 'Giri nel tempo';

  @override
  String get bodyGirthsEmpty =>
      'Misurato in due giorni diversi, qui diventa una curva.';

  @override
  String get bodyArms => 'Braccia';

  @override
  String get bodyThighs => 'Cosce';

  @override
  String get bodyLeanChoice => 'Massa magra';

  @override
  String get bodyRange12Weeks => '12 settimane';

  @override
  String get bodyRangeYear => '1 anno';

  @override
  String get bodyRangeAll => 'Tutto';

  @override
  String bodyChartSummary(
    String name,
    String first,
    String from,
    String last,
    String to,
  ) {
    return '$name: $first il $from, $last il $to';
  }

  @override
  String healthFindHabitLog(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count voci di abitudini che non ci sono più',
      one: '1 voce di un’abitudine che non c’è più',
    );
    return '$_temp0';
  }

  @override
  String healthFindMealItem(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cibi di pasti salvati che non ci sono più',
      one: '1 cibo di un pasto salvato che non c’è più',
    );
    return '$_temp0';
  }

  @override
  String get habitsTitle => 'Abitudini';

  @override
  String get habitsManage => 'Gestisci le abitudini';

  @override
  String get habitsYours => 'Le tue abitudini';

  @override
  String get habitsRemoved => 'Tolte';

  @override
  String get habitsNoMore =>
      'Le tue abitudini sono accanto alla figura. Torna indietro di un giorno per completare quello che hai dimenticato, o aggiungine un’altra.';

  @override
  String get habitsScoreNote =>
      'Nel punteggio del giorno contano tutte allo stesso modo, insieme alle proteine.';

  @override
  String get habitAdd => 'Aggiungi un’abitudine';

  @override
  String get habitNew => 'Una tua';

  @override
  String get habitSettings => 'Impostazioni dell’abitudine';

  @override
  String get habitRestore => 'Rimettila';

  @override
  String get habitRemove => 'Togli dalla lista';

  @override
  String habitRemoved(String habit) {
    return '$habit: tolta dalla lista. Quello che hai registrato resta.';
  }

  @override
  String habitDeleteTitle(String habit) {
    return 'Eliminare “$habit”?';
  }

  @override
  String get habitDeleteBody =>
      'Vengono eliminati anche tutti i giorni registrati.';

  @override
  String get habitCreatine => 'Creatina';

  @override
  String get habitMobility => 'Mobilità';

  @override
  String get habitOutdoors => 'Luce del giorno';

  @override
  String get habitNoAlcohol => 'Niente alcol';

  @override
  String get habitCaffeine => 'Niente caffè tardi';

  @override
  String get habitWeighIn => 'Pesata';

  @override
  String get habitCreatineHint =>
      'Da 3 a 5 g al giorno, a qualsiasi ora: conta la costanza. Con problemi ai reni, prima chiedi al medico.';

  @override
  String get habitCaffeineHint => 'Niente nelle otto ore prima di dormire.';

  @override
  String get habitWeighInHint => 'Si spunta da sola quando registri il peso.';

  @override
  String get habitSleepHint =>
      'Il sonno di stanotte va nel giorno in cui ti sei svegliato.';

  @override
  String get habitSleepFloor => 'Agli adulti ne servono almeno 7.';

  @override
  String get habitDone => 'Fatto';

  @override
  String get habitNotDone => 'Da fare';

  @override
  String get habitMarkDone => 'Segna come fatto';

  @override
  String habitToggle(String habit) {
    return '$habit: fatto o no';
  }

  @override
  String get habitDayBefore => 'Giorno prima';

  @override
  String get habitDayAfter => 'Giorno dopo';

  @override
  String habitTargetOf(String amount) {
    return 'Obiettivo: $amount';
  }

  @override
  String habitThisWeek(int done, int goal) {
    String _temp0 = intl.Intl.pluralLogic(
      done,
      locale: localeName,
      other: '$done giorni su $goal questa settimana',
      one: '1 giorno su $goal questa settimana',
    );
    return '$_temp0';
  }

  @override
  String habitLastDays(int done, int days, int percent) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$done degli ultimi $days giorni ($percent%)',
      one: '$done su 1 giorno ($percent%)',
    );
    return '$_temp0';
  }

  @override
  String get habitNoStreak =>
      'Un giorno saltato non cancella un’abitudine: conta quante volte la riprendi.';

  @override
  String get habitTarget => 'Al giorno';

  @override
  String get habitUnit => 'Unità';

  @override
  String get habitStep => 'Un tocco aggiunge';

  @override
  String habitSuggested(String amount) {
    return 'Suggerito: $amount';
  }

  @override
  String get habitDaysAWeek => 'Giorni a settimana';

  @override
  String get habitDaysHint =>
      'Lasciati un giorno libero: un obiettivo con un po’ di margine dura di più.';

  @override
  String get habitCue => 'Quando (facoltativo)';

  @override
  String get habitCueHint => 'Dopo colazione';

  @override
  String get habitPinned => 'Accanto alla figura';

  @override
  String get habitPinnedBody =>
      'Ce ne stanno tre. Le altre sono nella scheda sotto.';

  @override
  String get habitBesideFigure => 'accanto alla figura';

  @override
  String get habitKindCheck => 'Fatto o no';

  @override
  String get habitKindCount => 'Una quantità';

  @override
  String habitADay(String amount) {
    return '$amount al giorno';
  }

  @override
  String habitAWeek(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni a settimana',
      one: '1 giorno a settimana',
    );
    return '$_temp0';
  }

  @override
  String get habitReminder => 'Promemoria serale abitudini';

  @override
  String get notifHabitsTitle => 'Com’è andata oggi?';

  @override
  String get notifHabitsBody => 'Un minuto per completare le abitudini.';

  @override
  String get waterGlasses => 'Bicchieri';

  @override
  String get waterLitres => 'Litri';

  @override
  String get waterGlassSize => 'Il tuo bicchiere';

  @override
  String get waterTraining => 'Mezzo litro in più nei giorni di allenamento';

  @override
  String get scoreShow => 'Mostra il punteggio del giorno';

  @override
  String get scoreShowBody => 'Punti su 100, qui e nella Home';

  @override
  String get scoreSets => 'Serie';

  @override
  String get scoreHabitsEach => 'Valgono tutte uguale';

  @override
  String get scoreWeekDone =>
      'Obiettivo della settimana raggiunto: oggi è libero';

  @override
  String bodyFeelTitleOn(String day) {
    return 'Come stavi? $day';
  }

  @override
  String get mealBreakfast => 'Colazione';

  @override
  String get mealLunch => 'Pranzo';

  @override
  String get mealDinner => 'Cena';

  @override
  String get mealSnacks => 'Spuntini';

  @override
  String get mealOther => 'Senza pasto';

  @override
  String mealAddTo(String meal) {
    return 'Aggiungi a: $meal';
  }

  @override
  String get mealSave => 'Salva come pasto';

  @override
  String mealSaveHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cibi',
      one: '1 cibo',
    );
    return '$_temp0 da registrare di nuovo con un tocco.';
  }

  @override
  String mealSaved(String meal) {
    return '$meal: salvato. Lo trovi quando aggiungi cibo.';
  }

  @override
  String get mealsSaved => 'I tuoi pasti';

  @override
  String mealFoods(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cibi',
      one: '1 cibo',
    );
    return '$_temp0';
  }

  @override
  String mealLogged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cibi aggiunti',
      one: '1 cibo aggiunto',
    );
    return '$_temp0';
  }

  @override
  String get mealCopyMenu => 'Copia dal giorno prima';

  @override
  String get mealCopyDay => 'Come il giorno prima';

  @override
  String mealCopySlot(String meal) {
    return '$meal del giorno prima';
  }

  @override
  String get macroFiber => 'Fibre';

  @override
  String macroProteinGrams(String grams) {
    return '$grams g proteine';
  }

  @override
  String macroWeekProtein(int days, String grams) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Media dei $days giorni registrati: $grams g di proteine.',
      one: '1 giorno registrato: $grams g di proteine.',
    );
    return '$_temp0';
  }

  @override
  String get macroQuiet => 'Solo proteine e fibre';

  @override
  String get macroQuietBody => 'Senza calorie, ovunque';

  @override
  String get macroCycle => 'Più carboidrati nei giorni di allenamento';

  @override
  String get macroCycleBody => 'Meno negli altri: la settimana resta uguale';

  @override
  String macroCycleTraining(String kcal) {
    return 'Giorno di allenamento. Senza allenamento sarebbero $kcal kcal.';
  }

  @override
  String macroCycleRest(String kcal) {
    return 'Giorno senza allenamento. Con uno sarebbero $kcal kcal.';
  }

  @override
  String get bodyEatFiber => 'fibre al giorno';

  @override
  String bodyEatNoteLean(String grams) {
    return 'Stime con la formula di Mifflin-St Jeor e $grams g di proteine per kg di massa magra. Con patologie, gravidanza o un rapporto difficile col cibo, lascia stare i numeri e parlane con un medico o un dietista.';
  }

  @override
  String get energyTitle => 'Quanto consumi, dai tuoi dati';

  @override
  String get energyADay => 'al giorno per mantenere il peso';

  @override
  String get energyCalibrating =>
      'Il valore qui sopra viene da una formula. Con quattro settimane di cibo e pesate, PlateLog calcola il tuo.';

  @override
  String get energyFoodDays => 'giorni di cibo';

  @override
  String get energyWeighIns => 'pesate, a distanza di almeno due settimane';

  @override
  String energyWhy(int days, String kcal, String change) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other:
          'Nelle ultime quattro settimane hai registrato $days giorni completi, in media $kcal kcal, e intanto il peso è cambiato di $change a settimana.',
    );
    return '$_temp0';
  }

  @override
  String energyUse(String kcal) {
    return 'Usa $kcal kcal come obiettivo';
  }

  @override
  String energyUsed(String kcal) {
    return 'Il tuo obiettivo è $kcal kcal';
  }

  @override
  String get energyNote =>
      'Viene ricalcolato ogni lunedì, e niente cambia finché non lo decidi tu. Il cibo che non registri manca anche qui, quindi l’obiettivo va bene per come registri.';

  @override
  String get energySwitch => 'Impara dai miei dati';

  @override
  String get energySwitchBody => 'Quanto consumi, da cibo e peso';

  @override
  String bodyForecastPace(String weight) {
    return 'Al ritmo attuale: $weight.';
  }

  @override
  String get readinessFromHabits =>
      'Quello che hai registrato oggi è già inserito: correggilo se non torna.';

  @override
  String get habitNotLogged => 'non registrato';

  @override
  String get bodyFiveWeeksHabits =>
      'Più un giorno è acceso, più è vicino al tuo obiettivo.';

  @override
  String get habitTrends => 'Abitudini e recupero';

  @override
  String get habitTrendsHint =>
      'Gli ultimi sette giorni, e ogni settimana prima. Tratteggiato: il tuo obiettivo.';

  @override
  String habitDaysOf7(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni su 7',
      one: '1 giorno su 7',
    );
    return '$_temp0';
  }

  @override
  String get bodyRange5Weeks => '5 settimane';

  @override
  String get bodyRange6Months => '6 mesi';

  @override
  String sleepShortNights(int short, int nights) {
    String _temp0 = intl.Intl.pluralLogic(
      nights,
      locale: localeName,
      other: 'Meno di 7 ore in $short delle ultime $nights notti registrate.',
    );
    return '$_temp0';
  }

  @override
  String sleepWearing(int nights) {
    return '$nights notti corte di fila: i primi a risentirne sono i grandi esercizi, come lo squat. Andare a letto presto vale più di una serie in più.';
  }

  @override
  String get patternsTitle => 'Tendenze nei tuoi dati';

  @override
  String get patternsIntro =>
      'Quanto ogni esercizio è andato meglio o peggio della volta prima, in media.';

  @override
  String get patternSleep => 'Dopo una notte piena o una corta';

  @override
  String get patternSleepGood => '7 h o più';

  @override
  String get patternSleepPoor => 'meno di 6,5 h';

  @override
  String get patternProtein => 'Dopo un giorno con abbastanza proteine o poche';

  @override
  String get patternProteinGood => 'almeno il 90% dell’obiettivo';

  @override
  String get patternProteinPoor => 'meno del 75%';

  @override
  String get patternEnergy => 'In un giorno in cui stavi bene o eri stanco';

  @override
  String get patternEnergyGood => 'bene o meglio';

  @override
  String get patternEnergyPoor => 'stanco o scarico';

  @override
  String patternGroup(int count, String sets) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count allenamenti',
      one: '1 allenamento',
    );
    return '$_temp0\n$sets serie l’uno';
  }

  @override
  String get patternClear => 'Una differenza che finora si vede nei tuoi dati.';

  @override
  String get patternUnclear => 'Finora troppo vicini per distinguerli.';

  @override
  String get patternsNote =>
      'Descrive gli ultimi sei mesi dei tuoi dati. Non può dire che cosa ha causato cosa.';

  @override
  String volumeSplit(int direct, int indirect) {
    String _temp0 = intl.Intl.pluralLogic(
      direct,
      locale: localeName,
      other: '$direct serie dedicate',
      one: '1 serie dedicata',
    );
    String _temp1 = intl.Intl.pluralLogic(
      direct,
      locale: localeName,
      other: '$direct serie dedicate negli ultimi 7 giorni.',
      one: '1 serie dedicata negli ultimi 7 giorni.',
    );
    String _temp2 = intl.Intl.pluralLogic(
      indirect,
      locale: localeName,
      other:
          '$_temp0 negli ultimi 7 giorni, e $indirect in cui ha aiutato, che contano metà.',
      zero: '$_temp1',
    );
    return '$_temp2';
  }

  @override
  String volumeLittle(int sets) {
    return 'È poco: una base solida è circa $sets a settimana.';
  }

  @override
  String volumeSome(int sets) {
    return 'È già utile; una base solida è circa $sets a settimana.';
  }

  @override
  String volumePlenty(int sets) {
    return 'Oltre $sets c’è poco altro da guadagnare: conta di più riposare bene.';
  }

  @override
  String get volumeHalf => 'Aiuto conta metà';

  @override
  String get volumeWhole => 'Ogni serie intera';

  @override
  String get volumeHalfHint =>
      'Il primo muscolo elencato nell’esercizio prende la serie intera, gli altri metà. Toccane uno per conoscerlo.';

  @override
  String get exerciseFormMusclesOrder =>
      'Prima il principale: nella schermata Corpo gli altri contano metà.';

  @override
  String get recoveryTitle => 'Recupero';

  @override
  String get recoveryLegend => 'Rosso: sta ancora recuperando';

  @override
  String get recoveryDone => 'Pronto per allenarsi.';

  @override
  String get recoveryUnderway => 'Sta ancora recuperando.';

  @override
  String get recoveryTired => 'Appena allenato: dagli tempo.';

  @override
  String recoverySince(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: 'Allenato $hours ore fa.',
      one: 'Allenato un’ora fa.',
      zero: 'Allenato meno di un’ora fa.',
    );
    return '$_temp0';
  }

  @override
  String get recoveryNote =>
      'Una stima grossolana dalle serie e dalle ore passate. Conta di più come lo senti.';

  @override
  String get bodyPhotoBefore => 'Prima';

  @override
  String get bodyPhotoAfter => 'Dopo';

  @override
  String bodyPhotoDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    return '$_temp0';
  }

  @override
  String bodyPhotoWeeks(int weeks) {
    String _temp0 = intl.Intl.pluralLogic(
      weeks,
      locale: localeName,
      other: '$weeks settimane',
      one: '1 settimana',
    );
    return '$_temp0';
  }

  @override
  String bodyPhotoWaist(String change) {
    return 'vita $change';
  }

  @override
  String get bodyPhotoPrevious => 'La foto precedente';

  @override
  String get exportHabits => 'Abitudini (CSV)';

  @override
  String get exportHabitsBody => 'una riga per ogni abitudine e giorno';

  @override
  String get exportFood => 'Cibo (CSV)';

  @override
  String get exportFoodBody => 'una riga per ogni cibo mangiato';

  @override
  String get pdfWithBody => 'Includi corpo e abitudini';

  @override
  String get pdfWithBodyHint =>
      'Peso, giri, e la tua giornata media di sonno, passi, acqua e cibo.';

  @override
  String get pdfBodyTitle => 'Corpo e abitudini';

  @override
  String get pdfBodyEmpty => 'Niente registrato in questo periodo.';

  @override
  String get pdfWeightTrend => 'Peso, tendenza';

  @override
  String get pdfEnergy => 'Energia dal cibo';

  @override
  String pdfADay(String amount) {
    return '$amount al giorno';
  }

  @override
  String habitIcon(int number) {
    return 'Disegno $number';
  }

  @override
  String get setsUndoSet => 'Annulla serie';

  @override
  String energyWhyUntil(String date, int days, String kcal, String change) {
    return 'Nelle quattro settimane fino al $date hai registrato $days giorni completi, in media $kcal kcal, e intanto il peso è cambiato di $change a settimana. Da allora i dati sono troppo pochi per ricalcolarlo.';
  }

  @override
  String get energyOnMonday => 'Bastano: il tuo valore arriva lunedì prossimo.';

  @override
  String energySpan(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Mancano ancora $days giorni tra la prima e l’ultima pesata.',
      one: 'Manca ancora 1 giorno tra la prima e l’ultima pesata.',
    );
    return '$_temp0';
  }

  @override
  String get backupsUndoConfirmButton => 'Rimetti i dati di prima';

  @override
  String get exactAlarmAskTitle => 'Avviso di recupero puntuale?';

  @override
  String get exactAlarmAskBody =>
      'Quando PlateLog non è sullo schermo, Android può avvisarti della fine del recupero con qualche minuto di ritardo. Per ricevere l’avviso in orario, consenti “Sveglie e promemoria” nella prossima pagina.';

  @override
  String get exactAlarmAskOpen => 'Apri impostazioni';

  @override
  String get exerciseFormMuscleMain => 'Principale';

  @override
  String exerciseFormMuscleMainSemantics(String muscle) {
    return '$muscle, muscolo principale';
  }

  @override
  String exerciseFormMuscleMakeMain(String muscle) {
    return 'Imposta $muscle come muscolo principale';
  }

  @override
  String exerciseFormMuscleRemove(String muscle) {
    return 'Rimuovi $muscle';
  }

  @override
  String get exerciseFormMuscleTapToMakeMain =>
      'Tocca un altro muscolo selezionato per renderlo principale.';

  @override
  String get exerciseFormMuscleOther => 'Altro…';

  @override
  String get exerciseFormMuscleOtherTitle => 'Altro muscolo';

  @override
  String get exerciseFormMuscleOtherHint => 'es. Flessori dell’anca';

  @override
  String get exerciseFormFigureLabel =>
      'Anteprima dei muscoli allenati. Trascina per girarla, tocca un muscolo per aggiungerlo o toglierlo.';

  @override
  String get analyticsKeyLifts => 'Esercizi chiave';

  @override
  String get analyticsKeyLiftsSubtitleAuto =>
      'Esercizi principali · finestre di 21 giorni';

  @override
  String get analyticsKeyLiftsSubtitlePinned =>
      'Esercizi fissati · finestre di 21 giorni';

  @override
  String get analyticsKeyLiftsEmpty =>
      'Registra qualche allenamento e qui appariranno i tuoi esercizi principali.';

  @override
  String analyticsKeyLiftsPeriodMonths(int months) {
    return '$months mesi';
  }

  @override
  String analyticsKeyLiftsOpensOn(int months, String date) {
    return '$months mesi dal $date';
  }

  @override
  String analyticsKeyLiftsNoPeriodYet(String date) {
    return 'Il confronto a 3 mesi apre il $date.';
  }

  @override
  String get analyticsKeyLiftsNotEnoughThen => 'Pochi dati prima';

  @override
  String get analyticsKeyLiftsNotEnoughNow => 'Pochi dati ora';

  @override
  String get analyticsKeyLiftsNotEnoughBoth => 'Pochi dati';

  @override
  String get analyticsKeyLiftsLoggingChanged => 'Registrazione cambiata';

  @override
  String get analyticsKeyLiftsJumped =>
      'Un bel salto: il confronto vale solo se lo registri come prima.';

  @override
  String analyticsKeyLiftsE1rmLabel(String value) {
    return '1RM stim. $value';
  }

  @override
  String analyticsKeyLiftsBestLabel(String value) {
    return 'Migliore $value';
  }

  @override
  String analyticsKeyLiftsMostRepsLabel(String value) {
    return 'Max rip. $value';
  }

  @override
  String analyticsKeyLiftsThenToNow(String thenValue, String nowValue) {
    return '$thenValue → $nowValue';
  }

  @override
  String analyticsKeyLiftsSetValue(String load, String reps) {
    return '$load × $reps';
  }

  @override
  String analyticsKeyLiftsRepsPerSide(int reps) {
    return '$reps/lato';
  }

  @override
  String analyticsKeyLiftsRepsOnlyValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rip.',
      one: '1 rip.',
    );
    return '$_temp0';
  }

  @override
  String analyticsKeyLiftsRepsUp(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count rip.',
      one: '+1 rip.',
    );
    return '$_temp0';
  }

  @override
  String analyticsKeyLiftsRepsDown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '−$count rip.',
      one: '−1 rip.',
    );
    return '$_temp0';
  }

  @override
  String analyticsKeyLiftsRepsPerSideUp(int count) {
    return '+$count/lato';
  }

  @override
  String analyticsKeyLiftsRepsPerSideDown(int count) {
    return '−$count/lato';
  }

  @override
  String analyticsKeyLiftsWeightDeltaUp(String weight) {
    return '+$weight';
  }

  @override
  String analyticsKeyLiftsWeightDeltaDown(String weight) {
    return '−$weight';
  }

  @override
  String analyticsKeyLiftsE1rmDeltaUp(String weight, String percent) {
    return '+$weight (+$percent%)';
  }

  @override
  String analyticsKeyLiftsE1rmDeltaDown(String weight, String percent) {
    return '−$weight (−$percent%)';
  }

  @override
  String analyticsKeyLiftsLessAssist(String weight) {
    return '$weight di assistenza in meno';
  }

  @override
  String analyticsKeyLiftsMoreAssist(String weight) {
    return '$weight di assistenza in più';
  }

  @override
  String get analyticsKeyLiftsSteady => 'Invariato';

  @override
  String get analyticsKeyLiftsChoose => 'Scegli esercizi chiave';

  @override
  String analyticsKeyLiftsChooseSubtitle(int max) {
    return 'Fissa fino a $max esercizi, oppure lascia vuoto per usare i principali del coach.';
  }

  @override
  String analyticsKeyLiftsSelectedCount(int count, int max) {
    return '$count di $max';
  }

  @override
  String get analyticsKeyLiftsUseAuto => 'Usa automatici';

  @override
  String get setsSwapFor => 'Sostituisci con…';

  @override
  String get setsSwapHasSets => 'Solo prima di registrare serie';

  @override
  String workoutSwapTitle(String exercise) {
    return 'Sostituisci $exercise';
  }

  @override
  String workoutSwapped(String from, String to) {
    return 'Sostituito $from con $to';
  }

  @override
  String get pickerSimilarFirst => 'Prima i muscoli simili';

  @override
  String get workoutReorderExercises => 'Riordina esercizi';

  @override
  String get workoutReorderCoachNote =>
      'In un allenamento il coach segue l’ordine in cui registri le serie, quindi spostare un esercizio non cambia nulla fino ad allora. L’ordine di un modello decide i target nella scheda del prossimo allenamento.';

  @override
  String get templateReorderHint =>
      'Trascina per riordinare. L’ordine del modello decide i target del prossimo allenamento.';

  @override
  String get mealEditTitle => 'Modifica pasto';

  @override
  String mealUpdated(String meal) {
    return '$meal: salvato';
  }

  @override
  String get mealEditEmpty =>
      'Un pasto deve avere almeno un cibo. Aggiungine uno per salvare, oppure elimina il pasto dalla sua scheda.';

  @override
  String get mealEditHistoryNote =>
      'Le modifiche valgono dalla prossima volta che registri questo pasto. I giorni già registrati restano uguali.';

  @override
  String mealRemoveItem(String food) {
    return 'Rimuovi $food';
  }

  @override
  String get mealMoveUp => 'Sposta su';

  @override
  String get mealMoveDown => 'Sposta giù';

  @override
  String get energyOverTime => 'Nel tempo';

  @override
  String get energyLineUsed => 'Consumi';

  @override
  String get energyLineEaten => 'Mangi';

  @override
  String get energyOverTimeNote =>
      'Ogni punto è un lunedì, calcolato sulle quattro settimane precedenti. Un vuoto è un periodo con pochi dati. I punti più vecchi si basano di più sulla formula.';

  @override
  String weightWaist(int weeks, String weight, String waist) {
    return 'In $weeks settimane: peso $weight, vita $waist';
  }

  @override
  String changeSteady(String change) {
    return 'stabile ($change)';
  }

  @override
  String get weightWaistRecomp =>
      'Peso stabile e vita più stretta di solito vogliono dire meno grasso e più muscolo.';

  @override
  String get weightWaistGain =>
      'Prendere peso con la vita stabile di solito vuol dire che poco è grasso.';

  @override
  String get weightWaistLoss =>
      'Quando peso e vita scendono insieme, di solito si perde soprattutto grasso.';

  @override
  String proteinMeals(int count, int grams) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pasti',
      one: '1 pasto',
    );
    return '$_temp0 con almeno $grams g di proteine';
  }

  @override
  String get proteinMealsPartial =>
      'Il cibo registrato senza un pasto qui non conta.';

  @override
  String get habitTrainingTitle => 'Giorni di allenamento e di riposo';

  @override
  String habitTrainingSplit(String habit, String training, String rest) {
    return '$habit: $training nei giorni di allenamento, $rest in quelli di riposo';
  }

  @override
  String get habitTrainingNote =>
      'Medie dei giorni registrati nelle ultime 12 settimane. Non dice che cosa causa che cosa.';

  @override
  String get balanceTitle => 'Muscoli opposti, ultimi 30 giorni';

  @override
  String get balanceBack => 'Schiena';

  @override
  String get balanceShoulders => 'Spalle, davanti e lato';

  @override
  String balanceSemantics(
    String first,
    String firstSets,
    String second,
    String secondSets,
  ) {
    return '$first $firstSets, $second $secondSets';
  }

  @override
  String balanceLess(String muscle) {
    return '$muscle: meno della metà delle serie dell’altro';
  }

  @override
  String get balanceShow => 'Mostra sulla figura';

  @override
  String get balanceNote =>
      'Un muscolo che aiuta soltanto prende mezza serie. Non c’è un rapporto giusto dimostrato. Tocca una coppia per vedere il muscolo con meno serie.';

  @override
  String get bodyPhotoGhostCorner => 'La foto precedente: nell’angolo';

  @override
  String get bodyPhotoGhostOver => 'La foto precedente: sopra questa';

  @override
  String get bodyPhotoGhostOff => 'La foto precedente: nascosta';

  @override
  String get recordsTitle => 'Record';

  @override
  String get recordsAll => 'Tutti i record';

  @override
  String get recordsEmpty =>
      'I tuoi record personali e i traguardi compariranno qui, mese per mese.';

  @override
  String get recordsNote =>
      'Un traguardo appartiene all’allenamento che lo ha superato. Se aggiungi o elimini un allenamento passato, viene ricalcolato.';

  @override
  String get recordsLoadError => 'Impossibile caricare i record';

  @override
  String milestoneSets(String count) {
    return '$count serie allenanti';
  }

  @override
  String milestoneVolume(String weight) {
    return '$weight sollevati';
  }

  @override
  String get analyticsAllTime => 'Da sempre';

  @override
  String get analyticsWeeksCovered =>
      'Per settimana, al massimo le ultime 12 del periodo scelto.';

  @override
  String get contentWorkouts => 'allenamenti';

  @override
  String get contentFood => 'cibi registrati';

  @override
  String get contentHabitDays => 'giorni con abitudini';

  @override
  String get contentWeighIns => 'pesate';

  @override
  String get contentMeasurements => 'misure';

  @override
  String get healthCleanButton => 'Fai pulizia';

  @override
  String get healthCleanTitle => 'Fare pulizia?';

  @override
  String get healthCleanGoes => 'Che cosa sparisce:';

  @override
  String healthCleanTemplates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'gli esercizi mancanti di $count modelli',
      one: 'l’esercizio mancante di 1 modello',
    );
    return '$_temp0';
  }

  @override
  String healthCleanSets(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count serie senza il loro esercizio ne ricevono uno archiviato, così le rivedi.',
      one: '1 serie senza il suo esercizio ne riceve uno archiviato, così la rivedi.',
    );
    return '$_temp0';
  }

  @override
  String get healthCleanSafe =>
      'Nessun allenamento, serie o pesata viene eliminato. Puoi annullare per 7 giorni in Impostazioni → Backup.';

  @override
  String get healthCleanDone =>
      'Pulizia fatta. Per annullare: Impostazioni → Backup.';

  @override
  String healthCleanFailed(String error) {
    return 'La pulizia non è riuscita e nulla è cambiato: $error';
  }

  @override
  String healthWhereFuture(String dates) {
    return 'Allenamenti del $dates. Aprili in Progressi → Storico e correggi la data.';
  }

  @override
  String healthWhereDuplicate(String dates) {
    return 'Allenamenti del $dates. Non si perde nulla; se una serie c’è due volte, eliminane una in Progressi → Storico.';
  }

  @override
  String get healthWhereActive =>
      'Termina o annulla quello aperto, poi riavvia l’app per il successivo.';

  @override
  String get healthWhereNoWorkout =>
      'Restano come sono. Un backup di prima può avere ancora il loro allenamento.';

  @override
  String get healthWhereIntegrity =>
      'Ripristina una copia da Impostazioni → Backup.';

  @override
  String get backupsUndoRepair => 'Annulla la pulizia dei dati';

  @override
  String get backupsGone => 'Il file non c’è più, o l’app non può più leggerlo';

  @override
  String get backupsForget => 'Togli dall’elenco';

  @override
  String get exportSealed => 'Tutto (cifrato)';

  @override
  String get exportSealedBody =>
      'tutte le tabelle, protette dalla tua passphrase';

  @override
  String get exportZip => 'Tutto (.zip)';

  @override
  String get exportZipBody =>
      'il backup completo e tutti i fogli di calcolo, in un file da cui puoi anche ripristinare';

  @override
  String get exportShare => 'Condividi';

  @override
  String get exportShareFailed =>
      'Impossibile condividere il file. È ancora in Download.';

  @override
  String get pdfPeriodTitle => 'Quali allenamenti';

  @override
  String pdfPeriodDays(int days) {
    return 'Ultimi $days giorni';
  }

  @override
  String get pdfPeriodYear => 'Ultimo anno';

  @override
  String get pdfPeriodAll => 'Tutto';

  @override
  String pdfPeriodCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count allenamenti',
      one: '1 allenamento',
      zero: 'nessun allenamento',
    );
    return '$_temp0';
  }

  @override
  String pdfCovers(String from, String to) {
    return 'Dal $from al $to';
  }

  @override
  String get pdfNoneInPeriod =>
      'Nessun allenamento concluso in questo periodo.';

  @override
  String pdfHabitDays(int done, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days giorni',
      one: '1 giorno',
    );
    return '$done di $_temp0';
  }
}
