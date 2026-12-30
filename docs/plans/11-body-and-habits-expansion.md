# Plan 11: Expanding Body & Habit Tracking

**Status:** checked on 2026-12-29 (section 0); being built on `feature/body-habits`, see the progress log at the end.
**Baseline:** `main` 1.27.0+67 (post-Plan 9 [`09-body.md`](09-body.md) and Plan 10 [`10-audit-2026-12-29.md`](10-audit-2026-12-29.md), schema v18).
**Target schema:** v19 (core habits, meals, fiber, and settings) + optional v20/manifest gate for Health Connect.

**Goal:** Turn Plan 9's foundation (the 3D anatomy figure, three fixed daily habits, basic macro log, static 12-week forecast, and progress photos) into a scientifically rigorous, low-friction, privacy-preserving body composition, recovery, and habit system—deeply integrated with PlateLog's training log while respecting every existing architectural invariant.

---

## 0. Checked before building (2026-12-29)

The audit of the code in section 1 is right. These points of the plan are not, or can't be built as written; what is built instead is in the last column. Where a section below disagrees, this table wins.

| # | What the plan says | What was found | What is built |
|---|---|---|---|
| V1 | H2: the change in weight is the EWMA's last value minus its first; the rate is the slope of the EWMA | An EWMA that starts on the first weigh-in lags behind, and reports too little: simulated on a steady loss with daily noise, 59% of the real change after 2 weeks, 78% after 4, 92% after 12. The slope over 14 to 21 days has the same fault | The EWMA starts with its lag already in it, taken from the line through the first two weeks (then 101 to 106%). With that start its slope is right too, and steadier than that of the weigh-ins |
| V2 | H4: maintenance from the EWMA's difference over the window | Same fault: a 500 kcal deficit would read as about 300 in the first weeks | The slope of the trend started as in V1, over four weeks: weighing once a week is then enough |
| V3 | H2: normalised FFMI adds `6.1 × (1.8 − H)` | Kouri et al. (1995) use **6.3**, and measured men only | 6.3, shown for men; women get the plain FFMI |
| V4 | H2: RFM from the waist | RFM was fitted on NHANES waists, taken at the top of the hip bone. The app has women measure the narrowest point, about 7.5 cm less (`BODY.md` § 2): RFM would read 4 to 5 points too low | 7.5 cm are added to a woman's waist for RFM; a man's, at the navel, goes in as it is |
| V5 | H2: NICE's bands | They start at 0.4 and are for a waist halfway between rib and hip; a woman's narrowest point reads lower | The three bands, with that said in the note for women. Nothing is called healthy below 0.4 |
| V6 | H3: 1.8 g/kg is "the upper bound of Morton's 95% CI" | The interval commonly quoted for the 1.62 goes up to 2.2. 1.8 is a choice inside it | 1.8, described as a choice |
| V7 | H3: +10% on training days, the rest days pay for it | With 6 training days the one rest day would lose **60%** of its food, with 5 days 25% | A rest day never loses more than 15%: at 5 days +6%, at 6 days +2.5%. Never under the floors of H4 |
| V8 | H4: no deficit under BMI 20, "tightened from 21" | 20 is looser than 21, not tighter | 21 stays |
| V9 | H4: the weekly estimate moves by 100 kcal at most, and nothing is stored | Without a memory there is no "last week" to compare with | The estimate is replayed week by week from the logs, so it needs no stored state and a restore can't break it. It changes on Mondays only |
| V10 | H4: a day under 40% of the basal need is not counted | Forgetting dinner still leaves 60 to 70% | Also not counted: a day under half of the lifter's usual (median) day |
| V11 | H4: the forecast takes 22 to 25 kcal per kg lost **and** 5% for adaptation | Hall's rule (100 kJ, 24 kcal, a day per kg) already holds the adaptation | 24 kcal per kg only |
| V12 | H4: 1.20 as the resting multiplier, 0.035 per 1,000 steps | 0.035 × basal is about 60 kcal per 1,000 steps for a 75 kg man, net walking costs 35 to 40 | The estimate used today holds at 8,000 steps (where both formulas agree) and moves by 0.5 kcal per kg for each 1,000 steps more or less |
| V13 | Section 5: rows for water, sleep and steps are seeded in `habit_definitions` | A restore empties every table and loads the file's: a v18 backup has no such rows, so they would be gone after any restore of one | No seeded rows: a habit without a row has its defaults, as today. A row is written when the lifter changes something |
| V14 | Section 5: `habit_logs` has the primary key (`day`, `habitId`) | `BackupInspector` needs an integer `id` in every row | An `id`, and a unique index on the two |
| V15 | H5: sleep of 7.25 to 7.5 h has no answer | A gap between the ranges | Measured against the lifter's own target, without a gap |
| V16 | H6: "the primary muscle is listed first" | True for the app's own lifts. For a lift the lifter made it is the order they typed, and nothing told them it mattered | The first group the app knows; the form now says that the main one goes first |
| V17 | H6: "over 20 sets: caution, per Pelland" | They found smaller and smaller gains, not harm. The paper itself could not be opened (403), its abstract only | "Little more to gain", not a warning. The other limits are those of Schoenfeld (2017): 5 and 10 |
| V18 | Section 2: 0.4 to 0.5 kg around the period, Turicchi (2020) | That is Kanellakis et al. (2023), *Am. J. Hum. Biol.*. Turicchi is *PLOS ONE*, and found 0.35% within a week | Sources corrected in `BODY.md` |

---

## Non-Negotiable Invariants

Every milestone in this plan must preserve PlateLog's core contracts:

1. **Offline-first, zero `INTERNET` permission:** `tool/check_release_manifest.py` must continue to reject `android.permission.INTERNET`. Every formula, food catalog, adaptive TDEE calculation, and trend model runs locally in pure Dart.
2. **Coach guard stability:** The progressive-overload engine (`lib/coach/progression_engine.dart`, engine v4) and its synthetic + real-data backtests must remain byte-identical unless a milestone explicitly bumps `engineVersion`. Any bridge between habits and readiness operates at the UI pre-fill or observational analytics layer, never by silently mutating `ProgressionEngine.analyze`.
3. **Pure Dart math:** All new body, nutrition, EWMA weight trend, adaptive TDEE, and habit-scoring calculations live in `lib/body/` or `lib/food/` with zero Flutter imports, making them unit-testable and replayable from `dart run`.
4. **Full EN + IT localisation:** Every user-facing string lands in both `lib/l10n/app_en.arb` and `lib/l10n/app_it.arb`, verified by `arb_parity_test.dart` and `italian_smoke_test.dart` at 360 dp.
5. **Data safety & backward compatibility:** Every v1–v18 JSON backup must still pass `BackupInspector` and `trialRestore`. Schema v19 adds an append-only `_upgradeToV19`, a frozen migration test, and `DatabaseConsistency` checks. Body photos remain excluded from SQLite, backups, exports, logs, and Android cloud backup.
6. **Youth & psychological safety:** Under-18 safeguards (`BodySettings.isMinorIn`) remain strictly enforced (no calories, no body fat/FFMI, no adaptive deficit recommendations, no progress photos). Adult tracking avoids punitive or disordered-eating-inducing UI patterns.
7. **Frame-rate & 5-year performance budgets:** `BodyFigure` stays a single textured `drawVertices` call per frame (no save layers/blurs). Five-year SQLite queries stay inside `docs/quality-bar.md` budgets.

---

## 1. Ground-Truth Audit of v1.27.0+67

Inspecting the shipped Plan 9 implementation reveals a strong visual and architectural base alongside clear functional, scientific, and ergonomic gaps:

| Domain | What Exists Today (v1.27.0+67) | Concrete Gaps & Limitations |
|---|---|---|
| **Daily habits** (`lib/models/daily_habits.dart`, `habit_tile.dart`) | Three hardcoded enum values (`water`, `sleep`, `steps`) with fixed targets (`8 glasses`, `8 h`, `8,000 steps`) and fixed increments. | Targets and units cannot be customized (water is locked to "glasses", not mL/L/fl oz). No optional or custom habits (e.g., creatine, mobility, sunlight, alcohol-free). **No past-day editing**: `HabitTile` writes exclusively to `body.today`, so a user cannot log last night's sleep tomorrow morning or correct yesterday's steps. No habit reminders. |
| **Habit analytics & scoring** (`body_math.dart`, `progress_panel.dart`) | `DayScore` (60% planned sets + 40% habits; 100% habits on rest days). `BodyProvider` loads `diaryDays = 35` days. | **Zero habit history UI**: `ProgressPanel` shows weight, a 5-week set heatmap, muscle bars, and a 12-row girth table—no sleep, water, step, or energy charts, no rolling consistency metrics, and no CSV export for habits or food. `DayScore` has no breakdown sheet and treats partial sleep or missed days purely linearly. |
| **Readiness / energy split** (`today_panel.dart`, `lib/coach/readiness.dart`) | `daily_habits.energy` (1–5 slider) drops planned sets by 1 when `<= 2` (`setsForEnergy`). Separately, the Coach has a `readiness` table (`sleep`, `soreness`, `energy` 1–3) calibrated against e1RM. | **Split-brain UX:** Lifters enter sleep and energy in the Body screen and are prompted again before a workout in the Coach readiness check-in. The two never pre-fill or inform each other, and sleep logged in `daily_habits` has no effect on training readiness visibility. |
| **Nutrition & macros** (`lib/food/`, `macros_screen.dart`, `food_screen.dart`) | 232 offline USDA SR Legacy foods + custom foods + quick numbers; 35-day day-by-day log; Mifflin-St Jeor targets (`1.35 + 0.05 * trainingDays` PAL, flat `1.6 g/kg` protein capped at BMI 25, 30% fat). | Flat daily food list with **no meal grouping** (breakfast/lunch/dinner/snack). **No saved meals/recipes** and **no "copy yesterday"**, causing high daily logging friction. **No dietary fiber** (explicitly stripped from USDA carbs for EU net-carb display). Protein target ignores `BodyGoal` (cutting needs higher protein than maintenance). PAL ignores logged daily `steps`. **No adaptive TDEE** despite already having both daily kcal and weigh-ins on-device. No "protein-only / hide calories" mode. |
| **Weight & body composition** (`body_shape.dart`, `body_math.dart`, `progress_panel.dart`, `body_weight_tab.dart`) | Raw daily weigh-in line chart; headline computed as `entries.last.weight - entries.first.weight`; US Navy 1984 tape BF% (or ANSUR II estimate); WHtR and chest-to-waist ratio; static 12-week forecast. | Raw `last - first` weight delta is heavily distorted by ±0.5–1.5 kg day-to-day water/glycogen/sodium shifts. No EWMA trend weight or weekly rate-of-change (`% BW/week`). No Relative Fat Mass (RFM) intermediate fallback when waist+height are known without neck/hips. No **FFM / FM / FFMI** or **WHR**. Left/right arm and thigh measurements are stored separately in SQLite (`leftArm`/`rightArm`, `leftThigh`/`rightThigh`) but averaged away—hiding **limb asymmetry**. Static 12-week forecast ignores metabolic adaptation and actual logged intake. |
| **3D figure & volume** (`body_math.dart`, `training_plan.dart`, `muscle_sheet.dart`) | `GlowPeriod` (`today`, `week`, `month`) counting every exercise's working sets equally (`1.0`) for every listed muscle group; single flat `solidWeeklySets = 10` threshold. | Treating synergists as full sets inflates secondary volume (e.g., bench press gives triceps and front delts full 1.0 credit). No recovery/fatigue decay lens on the 3D figure. |
| **Progress photos** (`photos_panel.dart`) | Private local JPEGs, EXIF stripped, head-to-feet auto-aligned before/after slider, landmark width-to-girth estimator. | Before/after comparison is hardcoded to `of.first` vs `of.last`—cannot compare any two chosen dates (e.g., start of current cut vs today) or overlay trend weight/waist deltas between photos. |
| **Device sensor / OS sync** | Fully manual entry for steps, sleep, and weight. | Manual entry of steps and sleep has high long-term abandonment compared to on-device passive capture (Android Health Connect works offline without `INTERNET`, though it introduces Play Console declaration requirements). |

---

## 2. Scientific & Behavioral Evidence Base

Every proposed feature and numerical default below is anchored in peer-reviewed research or clinical consensus guidelines:

| Topic | Key Research & Guidelines | Empirical Findings | Direct Design Implication for PlateLog |
|---|---|---|---|
| **Habit automaticity & forgiving consistency** | Lally et al. (2010), *Eur. J. Soc. Psychol.*; Gardner et al. (2012), *Br. J. Gen. Pract.* | Habit automaticity plateaus at a median of **66 days** (range **18–254 days**); complex health behaviors take longer (~91 days). Crucially, **missing a single opportunity does not materially impair long-term habit formation**. Habits form via consistent **context-dependent repetition**, not willpower. | Never use punitive, brittle "day-0 reset" streaks. Emphasize rolling 7-day / 30-day adherence and weekly frequency targets (e.g., 5/7 or 6/7 days). Support optional cue prompts. |
| **Implementation intentions & emergency reserves** | Gollwitzer (1999), *Am. Psychol.*; Sharif & Shu (2017), *J. Consum. Res.* | Pre-specified **"If–Then" cue plans** significantly bridge the intention–behavior gap. Goals with **emergency reserves** (explicit, bounded slack such as 1–2 flex days/week) yield higher persistence and better outcomes than rigid daily streaks by preventing the "what-the-hell" abandonment spiral. | Allow an optional short cue field per habit ("After breakfast", "Before bed") and a weekly target (e.g., 6/7 days = 1 built-in flex day) rather than demanding 7/7 perfection. |
| **Psychological safety in nutrition & weight tracking** | Simpson & Mazzeo (2017), *Eating Behaviors* | Regular calorie-tracking app use is associated with higher dietary restraint and eating-disorder symptomatology in vulnerable users (controlling for BMI). | Keep kcal overshoot visuals neutral (never alarming red/shame alerts). Offer an opt-in **"Protein & fiber only (hide calories)"** mode. Keep all under-18 restrictions intact. Enforce safe caloric floors (≥1,200 kcal women / ≥1,500 kcal men, never recommending cuts below BMI 20). |
| **Protein targets by training goal** | Morton et al. (2018), *BJSM* (49 RCTs, N=1,863); Helms et al. (2014), *IJSNEM*; Jäger et al. (2017), *JISSN* (ISSN Position Stand) | At energy balance/surplus, resistance-training FFM gains plateau around **1.62 g/kg/day** (ISSN general range **1.4–2.0 g/kg/day**). During **caloric restriction**, lean resistance-trained lifters require **2.3–3.1 g/kg FFM** (~1.8–2.4 g/kg total BW) to preserve lean mass. Acute MPS is maximized with **0.25 g/kg** (~**20–40 g**) per meal distributed across the day. | Scale suggested protein by `BodyGoal`: `health` = 1.6 g/kg; `muscle`/`strength` = 1.8 g/kg; `leaner` = 2.0 g/kg (or 2.4 g/kg FFM when BF% is known), capped at BMI 25/FFM equivalent. Show per-meal protein on meal-grouped logs. |
| **Dietary fiber** | Reynolds et al. (2019), *The Lancet* (WHO review); IOM DRI; EFSA (2010) | **25–29 g/day** fiber yields the steepest risk reduction (**15–30% lower all-cause and CV mortality**, lower T2D and colorectal cancer). IOM sets **14 g per 1,000 kcal**; EFSA sets **25 g/day** AI. Fiber also strongly improves satiety during energy deficits. | Restore fiber from the existing USDA SR Legacy pipeline (`tool/foods/make_foods.py`) into `food_catalog.dart`, `foods`, and `food_entries`, with target `max(25 g, 14 g / 1,000 kcal)`. |
| **Hydration targets** | EFSA (2010) Scientific Opinion; ACSM Exercise & Fluid Replacement | EFSA total water AI is **2.5 L/day (men)** and **2.0 L/day (women)**, with **~20% coming from food** → **~2.0 L (men) and ~1.6 L (women)** from beverages (roughly **30–35 mL/kg** total water baseline). ACSM advises replacing sweat losses to avoid **>2% body-mass dehydration**. | Replace the fixed "8 glasses" assumption with customizable units (`mL`, `L`, `fl oz`, or customizable glass size, default 250 mL) and an optional sex/weight-based baseline (`~28 mL/kg` beverages, clamped 1.6–4.0 L, +0.5 L on training days). |
| **Dynamic energy balance & adaptive TDEE** | Hall et al. (2011), *The Lancet*; Thomas et al. (2014) | The static "3,500 kcal/lb" linear forecast fails because energy expenditure dynamically decreases as body mass drops and adaptive thermogenesis occurs (weight-loss half-time ~1 year). | Replace static-only TDEE with an optional **closed-loop empirical TDEE** derived from rolling logged energy intake and EWMA weight trend, plus step-informed PAL when steps are logged. Use a damped curvilinear model for the 12-week forecast. |
| **Optimal weight-change pace** | Garthe et al. (2011), *IJSNEM*; Slater, Iraki, Helms et al. (2019), *Front. Nutr.* | Athletes cutting at **0.7% BW/week** gained **+2.1% LBM** and improved 1RM strength, whereas **1.4% BW/week** lost that advantage. For hypertrophy surpluses, experienced lifters benefit from conservative **5–10%** surpluses (~0.15–0.25% BW/week), novices **10–20%** (~0.25–0.5% BW/week). | Display weekly trend-weight rate as `% BW/week` against goal-appropriate zones (`-0.5% to -0.7%/wk` for `leaner`; `+0.15% to +0.35%/wk` for `muscle` scaled by `isExperienced`). |
| **Daily weight noise vs. true trend** | Turicchi et al. (2020), *Eur. J. Clin. Nutr.* | Free-living weight exhibits predictable day-to-day and weekly swings driven by **glycogen-bound water (~3–4 g water/g glycogen)**, sodium, gut content, and **menstrual-cycle extracellular fluid retention (+0.4–0.5+ kg)**. | Compute and display an **EWMA trend weight** everywhere weight is charted (`ProgressPanel`, `WeightProgressTab`) and compute deltas from trend weight, not raw `last - first`. |
| **Sleep & resistance training** | Watson et al. (2015), AASM/SRS Consensus; Lamon et al. (2021), *Physiol. Rep.*; Knowles et al. (2018), *JSMS* | Adults require **≥7 hours/night** regularly. A single night of total sleep deprivation reduces **muscle protein synthesis by 18%**, raises cortisol **+21%**, and lowers testosterone **-24%** (Lamon 2021). **Consecutive sleep restriction** degrades force and power in **multi-joint compound lifts** (Knowles 2018). | Default sleep target **7.5–8.0 h** (customizable 6.0–10.0 h) with a clear 7 h clinical floor. Track 7-day average & consecutive short-sleep nights (<6.5 h) to surface recovery warnings and pre-fill workout readiness. |
| **Daily steps & NEAT** | Paluch et al. (2022), *Lancet Public Health* (N=47,471); Banach et al. (2023), *Eur. J. Prev. Cardiol.* (N=226,889) | All-cause mortality risk declines steeply and plateaus around **8,000–10,000 steps/day** for adults `<60` and **6,000–8,000 steps/day** for adults `≥60` (Paluch 2022). Each **+1,000 steps/day** is associated with **-15% all-cause mortality**; **+500 steps/day** with **-7% CV mortality** (Banach 2023). | Age-aware default step target (`8,000` for <60, `7,000` for ≥60, customizable). Feed logged average daily steps into the non-adaptive TDEE prior (NEAT adjustment). |
| **Subjective readiness monitoring** | Saw, Main & Gastin (2016), *BJSM* (56 studies) | Subjective self-reported wellness (fatigue, sleep quality, soreness, mood/energy) tracks acute and chronic training load with **superior sensitivity and consistency** compared to common objective markers (e.g., resting HR, blood biomarkers). | Validates PlateLog's lightweight subjective check-ins (`daily_habits.energy` + Coach `readiness`) over complex wearable scoring—making unifying the two high-value and low-cost. |
| **Creatine supplementation** | Kreider et al. (2017), *JISSN* (ISSN Position Stand) | **3–5 g/day** creatine monohydrate is the most extensively studied, safe, and effective ergogenic supplement for strength, lean mass, and recovery; efficacy depends on **daily saturation consistency**, not acute timing. | Include **Creatine** as a first-class opt-in boolean habit in the curated habit library (with optional reminder). |
| **Anthropometry, RFM, WHtR & FFMI** | Ashwell et al. (2012); NICE NG246 (2022); Woolcott & Bergman (2018), *Sci. Rep.*; Kouri et al. (1995), *Clin. J. Sport Med.* | **WHtR < 0.50** is the primary NICE cardiometabolic screen (`0.50–0.59` increased risk, `≥0.60` high risk). **RFM** (`64 - 20*(H/W) + 12*sex`) estimates DXA BF% using only height and waist. **FFMI** (`FFM / H²`) separates muscularity from adiposity where BMI fails. | Add WHtR risk tiers, **RFM** as an explicit intermediate fallback before ANSUR-imputed Navy BF%, and **FFM / FM / normalized FFMI** tracking (adults only). |
| **Fractional set volume** | Pelland et al. (2024/2025), *Sports Medicine* (67 studies, N=2,058); Schoenfeld et al. (2017), *J. Sports Sci.* | Bayesian meta-regression proves **fractional counting (`1.0` direct, `0.5` synergist/indirect)** predicts hypertrophy better than both total (`1.0` all) and direct-only (`0.0` indirect) counting, with a non-linear diminishing-returns curve. | Show direct + fractional effective sets per muscle in `MuscleSheet` and `ProgressPanel`, and replace flat `solidWeeklySets = 10` with goal-aware volume zones. |

---

## 3. Architectural Strategy & Key Design Decisions

| Question | Decision | Why |
|---|---|---|
| **How to keep the Body stage uncluttered while expanding habits?** | Keep **exactly 4 tiles beside the 3D figure** on the Today stage (default: Water, Sleep, Steps, Macros—the lifter can swap which 3 habits sit beside Macros), and render all additional active habits in a compact **Habits card** directly below the stage on the Today panel. | Preserves the clean studio composition tested at 360 dp (`italian_smoke_test.dart`) and keeps the 3D figure unobstructed while unlocking arbitrary habit tracking. |
| **How to store expanded habits without breaking v18 backups?** | Keep `daily_habits` (`day`, `water`, `sleep`, `steps`, `energy`) intact as the canonical store for the three core habits + energy, and add `habit_definitions` + `habit_logs` (schema v19) for customizable targets/units, optional curated habits, and user-created custom habits. Core habits (`water`, `sleep`, `steps`) have seeded rows in `habit_definitions` holding their custom target, unit, weekly goal, cue, and reminder, while their daily numbers remain in `daily_habits` (or read/written through a unified `HabitRepository` facade). | 100% lossless round-trip for every v18 backup and zero breakage to existing queries, while cleanly supporting arbitrary new habits with proper relational normalization. |
| **How to bridge `daily_habits` and Coach `readiness` without breaking the Coach guard?** | **UI pre-fill + observational analytics only.** `ProgressionEngine.analyze` and `ReadinessModel` stay untouched. When `ReadinessCheckInCard` opens, it pre-populates `sleep` and `energy` from today's `daily_habits` (editable before saving). Completing a check-in optionally backfills `daily_habits.energy` if null. | Zero risk to the 10 real-data coach baselines and CI synthetic reports; eliminates double data entry immediately. |
| **Where do adaptive TDEE & EWMA weight math live?** | Pure Dart modules: `lib/body/weight_trend.dart` and `lib/body/adaptive_tdee.dart`, with deterministic unit tests and golden-style edge-case fixtures (irregular weigh-ins, missing food days, holiday spikes, cuts/bulks). | Reuses PlateLog's exact testing discipline (`lib/coach/`, `lib/body/`, `lib/metrics/`)—fast, pure, reproducible, no UI dependency. |
| **Should Health Connect be bundled into v19?** | **No—gate it as H8 (separate milestone).** Although Health Connect runs 100% offline with zero `INTERNET` permission, adding `READ_STEPS` / `READ_SLEEP` / `READ_WEIGHT` touches `tool/check_release_manifest.py`, the hosted privacy policy, and Google Play Console's Health Apps Declaration across all active release tracks. | Prevents Play Store review delays from blocking H1–H7, which deliver massive value with zero new Android permissions. |
| **How does `BodyProvider` scale past 35 days?** | Keep `BodyProvider`'s hot in-memory window at 35 days for Today/Home fast loads, and add targeted on-demand SQL aggregation queries (`HabitRepository.getRange`, `FoodRepository.getDailyTotalsSince`) for 12-week / all-time trend charts and adaptive TDEE. | Protects startup speed and 5-year performance budgets (`test/performance/long_history_test.dart`). |

---

## 4. Detailed Milestone Roadmap (H1–H8)

### H1: Flexible Habits Engine, Past-Day Logging & Personalized Targets
- **Effort:** Medium–High | **Schema:** v19 | **Impact:** High
- **Scientific basis:** Lally et al. (2010), Gardner et al. (2012), Gollwitzer (1999), Sharif & Shu (2017), EFSA (2010), Watson et al. (2015), Paluch et al. (2022), Kreider et al. (2017).

#### Scope & Specifications
1. **Past-Day Habit Logging:**
   - Add a compact date strip / `< Yesterday · Today >` navigator at the top of the Today panel (and inside a new **Habit detail sheet**), allowing logging and editing of water, sleep, steps, energy, and custom habits for any of the last 35 days (consistent with `MacrosScreen`), plus full-history lookup via date picker.
   - Update `BodyProvider.changeHabit` and `setEnergy` to accept an optional `DateTime? day` (defaulting to `now()`).
2. **Customizable Core Targets & Units:**
   - **Water:** Choose unit (`glasses` with configurable glass size default 250 mL, `mL`, `L`, or `fl oz`). Suggested default target: `~28 mL/kg` fluid share (~80% of 35 mL/kg total water, clamped 1.6–4.0 L; EFSA fallback 2.0 L men / 1.6 L women), with an optional `+500 mL` training-day toggle.
   - **Sleep:** Customizable target (`6.0–10.0 h`, step `0.5 h`, default `7.5 h` or `8.0 h`), displaying the AASM ≥7 h healthy floor.
   - **Steps:** Customizable target (`2,000–25,000`, step `500`), age-aware default (`8,000` for `<60`, `7,000` for `≥60` per Paluch et al. 2022).
3. **Curated Optional Habits + Custom Habits:**
   - **One-tap curated presets** (off by default so new users aren't overwhelmed):
     - *Creatine* (boolean daily check, 3–5 g hint, Kreider et al. 2017)
     - *Mobility / Stretching* (minutes, default 10 min)
     - *Outdoor light / Walk* (minutes, default 15 min)
     - *Alcohol-free day* (boolean)
     - *Caffeine cutoff* (boolean, e.g., none within 8 h of bed)
     - *Morning weigh-in* (auto-checked automatically when a `WeightEntry` exists for that day!)
   - **Custom habits:** User can create habits with name, icon, kind (`check` / `count`), unit, daily target, increment step, **weekly consistency goal** (`1–7 days/week`, default `6/7` for built-in emergency reserve per Sharif & Shu 2017), and an optional **cue ("If–Then") note** (Gollwitzer 1999, e.g., *"Right after morning coffee"*). Archiving (`archivedAt`) hides a habit while preserving its history.
   - **Stage pinning:** Lifter can choose which 3 habits occupy the 3 habit tiles beside the 3D figure (Macros remains the 4th for adults); remaining active habits appear in a clean `TodayHabitsCard` below the stage with 1-tap toggle or `− / +` steppers.
4. **Habit Reminders (Zero New Permissions):**
   - Optional per-habit or single daily "Evening habit check-in" wall-clock reminder scheduled via existing `NotificationService` + `tz.local`.
5. **Transparent `DayScore` & Forgiving Consistency:**
   - Tapping the score on `TodayHeader` opens a breakdown sheet explaining sets vs. habits, and shows **weekly consistency** (`5 of 6 days this week`) + **30-day rate (%)** rather than a brittle reset-to-zero streak.
   - Optional setting to hide the numeric `0–100` score on Home/Today for users who prefer raw metrics without gamification.

#### Verification
- Pure Dart tests for target suggestions (sex/weight/age edge cases), weekly consistency with emergency reserves, and past-day mutations.
- Frozen v18 → v19 SQLite migration test + v18 backup restore test (`BackupInspector`, `trialRestore`).
- Widget tests on 360 dp phone in EN and IT (light & dark), including past-day switching and custom habit add/archive.

---

### H2: Weight Trend Smoothing (EWMA), Body Composition (FFM/FFMI/RFM) & Symmetry Analytics
- **Effort:** Medium | **Schema:** None (uses existing `weight_entries` and `body_measurements`) | **Impact:** High
- **Scientific basis:** Turicchi et al. (2020), Garthe et al. (2011), Slater/Iraki et al. (2019), Ashwell et al. (2012), NICE NG246 (2022), Woolcott & Bergman (2018), Kouri et al. (1995).

#### Scope & Specifications
1. **Gap-Aware EWMA Trend Weight (`lib/body/weight_trend.dart`):**
   - Compute a continuous trend series from irregular weigh-ins:
     $$w_0 = y_0, \qquad \alpha_i = 1 - e^{-\Delta t_i / \tau}, \qquad w_i = \alpha_i y_i + (1 - \alpha_i) w_{i-1}$$
     with time constant $\tau = 7.0\text{ days}$ (so daily weigh-ins give $\alpha \approx 0.133$, smoothing 1–2 kg glycogen/sodium/menstrual spikes without lagging true trend shifts by more than a few days; multi-day gaps naturally weight the new reading more heavily).
   - **Weekly Rate of Change:** Linear regression slope of `w_i` over the last 14–21 days (requiring ≥4 weigh-ins spanning ≥10 days), expressed in both `kg/week` (or `lb/week`) and **`% BW/week`**.
   - **Evidence-Based Pace Context:**
     - `BodyGoal.leaner`: optimal zone `-0.4% to -0.8% BW/week` (highlighting Garthe 2011's ~0.7% sweet spot; gentle note if `>1.0%/wk` sustained about lean-mass retention risk).
     - `BodyGoal.muscle`: optimal zone `+0.15% to +0.35% BW/week` for experienced lifters (`+0.25% to +0.5%` for novices, per Slater/Iraki 2019).
     - `BodyGoal.health` / `strength`: stable band `±0.25% BW/week`.
   - **Charts:** Upgrade both `ProgressPanel` (`_WeightChart`) and `WeightProgressTab` to show raw weigh-ins as subtle dots/thin trace and the **EWMA trend line** as the primary curve, with the headline showing **trend weight change** instead of raw `last - first`.
2. **Upgraded Body Composition (`lib/body/body_shape.dart`, `shape_panel.dart`):**
   - **Tiered Body Fat Priority:**
     1. Logged `MeasurementType.bodyFat` (e.g., DEXA, calipers, BIA)
     2. US Navy tape formula (when neck + waist [+ hips for women] are measured)
     3. **NEW: Relative Fat Mass (RFM, Woolcott & Bergman 2018)** when height + waist are measured (even if neck/hips aren't):
        $$\text{RFM} = 64 - 20 \cdot \frac{\text{height}}{\text{waist}} + 12 \cdot \mathbb{I}[\text{female}]$$
        Clamped to 4–55%. Clearly labeled `"RFM"` so the user knows the source.
     4. ANSUR II BMI-imputed estimate (fallback only).
   - **FFM, FM & Normalized FFMI (Adults Only):**
     - $\text{FM} = W_{\text{trend}} \cdot (\text{BF\%}/100)$, $\text{FFM} = W_{\text{trend}} - \text{FM}$
     - $\text{FFMI} = \text{FFM} / H_m^2$, height-normalized $\text{FFMI}_{\text{norm}} = \text{FFMI} + 6.1 \cdot (1.8 - H_m)$ (Kouri et al. 1995).
     - Displayed on `ShapePanel` Reading card alongside **WHtR** (with NICE NG246 bands: `<0.50` healthy, `0.50–0.59` increased central adiposity, `≥0.60` high) and **WHR** (when both waist and hips are measured).
     - All BF%, FM, and FFMI figures remain strictly hidden when `state.isMinor` is true.
3. **Limb Asymmetry & Multi-Girth Trend Charts:**
   - **Symmetry readout** in `ShapePanel` and `ProgressPanel`: whenever both `leftArm`/`rightArm` or `leftThigh`/`rightThigh` are logged within 14 days of each other, show the side-by-side difference (e.g., `L 36.2 · R 36.8 cm (+1.7%)`) instead of silently hiding it behind the symmetric 3D average.
   - **Girth trend chart** in `ProgressPanel`: selectable chip filter (`Waist`, `Chest`, `Arms L/R`, `Thighs L/R`, `Hips`, `Est. FFM`) plotting longitudinal progress over 12 weeks / 1 year / all time.
4. **Measurement Standardization Cues:**
   - In `shape_edit.dart`, add a concise 1-line protocol hint for each girth (e.g., *Waist (men): at navel, relaxed exhale, morning fasted*; *Waist (women): narrowest point*; *Arm: keep relaxed vs flexed consistent*).

#### Verification
- Unit tests for `weight_trend.dart` (single entry, daily entries, 14-day gaps, step change + oscillation rejection, rate-of-change slope accuracy).
- Unit tests for RFM against published Woolcott & Bergman (2018) reference values, FFMI/normalized FFMI, WHtR NICE bands, and minor hiding.
- Widget tests confirming `ProgressPanel` and `WeightProgressTab` render EWMA lines and symmetry readouts without overflow at 360 dp.

---

### H3: Nutrition Ergonomics — Meal Groups, Saved Meals, Copy Day, Fiber & Goal-Aware Protein
- **Effort:** Medium–High | **Schema:** v19 | **Impact:** High
- **Scientific basis:** Morton et al. (2018), Helms et al. (2014), Jäger et al. (2017), Reynolds et al. (2019), IOM DRI, EFSA (2010), Simpson & Mazzeo (2017).

#### Scope & Specifications
1. **Meal Grouping (`food_entries.mealSlot`):**
   - Optional 4-slot grouping (`breakfast`, `lunch`, `dinner`, `snacks`; `null` = ungrouped for backward compatibility with v18 entries).
   - Smart default slot based on local clock hour when adding food (editable with 1 tap on `FoodScreen`).
   - Show per-meal kcal and **per-meal protein** total in each section header (supporting the ISSN 20–40 g per-feeding MPS distribution heuristic without nagging).
2. **Saved Meals / Recipes (`meal_templates`, `meal_template_items`) & Copy Day:**
   - **"Save meal as template"** directly from any meal group on `MacrosScreen` (or build in a lightweight editor) — stores ingredient references (`catalogKey` or `foodId`), amounts, and snapshotted fallback macros so deleting a custom food never breaks a saved meal.
   - Logging a saved meal supports a serving multiplier (`0.5×`, `1×`, `1.5×`, `2×`) and writes ordinary `FoodEntry` rows (so individual items can still be tweaked afterwards).
   - **"Copy from yesterday"** (whole day or a single meal slot) as a 1-tap action when a day/meal is empty—dramatically cutting repeat logging friction.
3. **Dietary Fiber Tracking:**
   - Extend `tool/foods/make_foods.py` to pull USDA SR Legacy dietary fiber (`g / 100 g`) into `lib/food/food_catalog.dart` (keeps net carbs unchanged as EU labels print them, adds `fiber` field to `Macros`).
   - Add `fiber REAL DEFAULT 0` to `foods` and `food_entries` (optional field in custom food form).
   - Display a compact fiber bar below protein/carbs/fat in `MacrosScreen` with target `max(25, (kcalTarget * 14 / 1000).round())` g/day (EFSA 25 g floor + IOM 14 g/1,000 kcal + Reynolds 2019 25–29 g optimal zone).
4. **Goal-Aware Protein & Optional Low-Stress / Macro-Cycling Modes:**
   - Upgrade `EnergyNeeds.proteinTarget` to accept `BodyGoal` and optional `bodyFatPercent`:
     - `BodyGoal.leaner`: `2.0 g/kg` (capped at BMI 25) or `2.4 g/kg FFM` when measured/logged BF% is available (aligned with Helms et al. 2014 & ISSN 2017 `2.3–3.1 g/kg FFM`).
     - `BodyGoal.muscle` / `BodyGoal.strength`: `1.8 g/kg` (capped at BMI 25; captures the upper bound of Morton et al. 2018's 95% CI).
     - `BodyGoal.health`: `1.6 g/kg` (Morton et al. 2018 breakpoint).
   - **Optional "Hide calories (Protein & Fiber focus)" switch** (`user_profiles.hideCalories`): hides kcal numbers and kcal targets on `MacroTile`, `MacrosScreen`, `FoodScreen`, and `PlanPanel` for adult users who want muscle-supporting nutrition tracking without calorie-counting stress (Simpson & Mazzeo 2017).
   - **Optional Training-Day vs Rest-Day Carb Cycling** (`user_profiles.macroCycling`): keeps protein and fat steady while shifting `+10%` kcal (via carbs) on training days and offsetting rest days so the weekly kcal average matches the weekly goal.

#### Verification
- Pure Dart tests for `Macros` with fiber, goal-aware protein targets (with/without BF%, high-BMI cap, minor guard), and training/rest day weekly kcal conservation.
- SQLite tests for `meal_templates` CRUD, snapshot fallback when a referenced custom food is deleted, copy-yesterday idempotency, and v18 backup restore (`mealSlot = null`, `fiber = 0`).
- Performance check: `FoodScreen` first-frame budget unchanged (progressive `_FoodList` + cached `FoodIndex`).

---

### H4: Adaptive Energy Expenditure (Offline TDEE) & Dynamic 12-Week Forecast
- **Effort:** High | **Schema:** v19 (`user_profiles.adaptiveTdeeEnabled`, optional `tdee_checkins` or computed purely on-the-fly from history) | **Impact:** Very High
- **Scientific basis:** Hall et al. (2011), Thomas et al. (2014), Garthe et al. (2011), Slater/Iraki et al. (2019), Paluch et al. (2022).

#### Scope & Specifications
1. **Step-Informed Prior TDEE (Immediate Improvement Before Calibration):**
   - When the lifter has ≥7 days of logged steps in the last 14 days, refine Mifflin-St Jeor's coarse `1.35 + 0.05 * trainingDays` multiplier using average daily steps:
     - Baseline sedentary PAL `1.20` + resistance training contribution (`0.04 * trainingDays`) + step NEAT contribution (`~0.035` per 1,000 steps above 3,000, or body-mass-scaled `~0.00055 * weightKg` kcal/step), clamped to `[1.30, 2.00]`.
   - Falls back identically to current `1.35 + 0.05 * trainingDays` when steps are not logged.
2. **Closed-Loop Empirical Adaptive TDEE (`lib/body/adaptive_tdee.dart`):**
   - Pure Dart stateless algorithm (computed from `food_entries` daily totals + `weight_entries` EWMA trend—no opaque drift state to corrupt on restore!).
   - **Data Quality Gate (prevents garbage-in/garbage-out):**
     - Requires adults (`!isMinor`), ≥10 valid food-logged days and ≥4 weigh-ins within the last 21 days (with ≥14 days span).
     - Excludes obvious partial-logging days (e.g., `<40%` of prior BMR, unless the user explicitly marks a day as complete/fasted) so forgetting to log dinner doesn't artificially crater estimated TDEE.
   - **Energy-Balance Estimator:**
     - Over overlapping rolling windows (e.g., 14-day and 21-day EWMA-weighted energy balance):
       $$\text{TDEE}_{\text{raw}} = \overline{E}_{\text{in}} - \kappa \cdot \frac{W_{\text{trend}}(t) - W_{\text{trend}}(t - \Delta t)}{\Delta t}$$
       where $\kappa = 7,700\text{ kcal/kg}$ (standard adipose-predominant energy density; note that small-deficit lean-preserving cuts and modest surpluses sit near 7,000–7,700 kcal/kg, and damping handles transient glycogen shifts).
     - Blend empirical $\text{TDEE}_{\text{raw}}$ with the Mifflin-St Jeor prior via confidence weight $c = \min(1, n_{\text{valid}} / 21)$ and clamp weekly estimate updates to `±100 kcal/week` so water noise cannot whip targets around.
   - **Explicit Weekly Check-In (Human-in-the-Loop, Never Silent):**
     - On `PlanPanel` and `MacrosScreen`, show an **"Estimated expenditure"** card with confidence status (`Starting estimate` → `Calibrating (X/14 days)` → `Adapted to your logs`) and a clear visual explanation (*"Over the last 3 weeks you averaged 2,380 kcal/day and trend weight moved −0.35 kg/week → estimated maintenance ~2,760 kcal"*).
     - Once per week, if adapted target differs from current target by `≥50 kcal`, offer a 1-tap **"Apply updated target"** button (never silently overwriting user-set targets).
     - **Hard Safety Floors:** Never recommend `<1,200 kcal` (female) / `<1,500 kcal` (male) or below estimated BMR; never recommend a deficit when `BMI < 20` (tightened from 21 with clear messaging); never shown to minors.
3. **Dynamic Curvilinear 12-Week Forecast (`lib/body/body_math.dart`):**
   - Replace the static linear cut/bulk forecast with a 12-step weekly simulation incorporating Hall et al. (2011) mass-dependent expenditure damping (as body weight drops, expenditure shrinks by ~22–25 kcal/kg lost + modest ~5% adaptive thermogenesis), showing both the **Plan trajectory** and (when sufficient history exists) a muted **"At your current pace"** comparison note.

#### Verification
- Comprehensive pure Dart simulation suite (`test/body/adaptive_tdee_test.dart`): synthetic steady maintenance, true +300 kcal surplus, true -500 kcal deficit with ±1.2 kg simulated water sine noise, partial-logging days, 10-day logging vacation, and safety floor clamping.
- Confirm computation over 90 days of entries runs in `<5 ms` on a single isolate.

---

### H5: Habit–Recovery–Training Analytics & Unified Readiness Bridge
- **Effort:** Medium–High | **Schema:** None (beyond H1's v19) | **Impact:** High
- **Scientific basis:** Saw, Main & Gastin (2016), Watson et al. (2015), Lamon et al. (2021), Knowles et al. (2018), Lally et al. (2010).

#### Scope & Specifications
1. **Habit Trends & Consistency Dashboard (Progress Tab + Habit Detail Sheet):**
   - Add a **Habits & Recovery** section to `ProgressPanel` (with selectable window: `5 weeks`, `12 weeks`, `6 months`):
     - Compact 7-day rolling average cards + sparklines for **Sleep**, **Steps**, **Water**, **Energy**, and active custom habits.
     - **Sleep Debt & Consistency indicator:** 7-day mean duration, count of nights `<7 h` (Watson 2015), and a gentle recovery banner when **2+ consecutive nights `<6.5 h`** are logged (citing Knowles et al. 2018: compound lift power/output drops under consecutive sleep restriction).
     - **Habit Adherence Heatmap:** Extend the `_FiveWeeks` training heatmap with a filter pill (`Sets` | `Habits` | `Sleep` | `Protein`) so the user can visually compare training cadence against recovery habits on the exact same 35-day grid.
2. **Unifying `daily_habits` and Coach `readiness` (Coach-Guard Safe):**
   - **Pre-fill Direction A (Habits → Workout Readiness):** When `ReadinessCheckInCard` displays before a workout, if today's `daily_habits` has `sleep > 0` or `energy != null`, pre-highlight the corresponding 1–3 pill:
     - `sleep`: `<6.0 h → 1 (Poor)`, `6.0–7.25 h → 2 (OK)`, `≥7.5 h → 3 (Good)` (or relative to the lifter's custom sleep target: `<target - 1.5h`, `<target - 0.5h`, `≥target - 0.5h`).
     - `energy`: `1–2 → 1 (Low)`, `3 → 2 (OK)`, `4–5 → 3 (High)`.
     - The lifter still taps Save (and can adjust soreness or override the pre-fill).
   - **Pre-fill Direction B (Workout Readiness → Habits):** Saving a readiness check-in sets today's `daily_habits.energy` (mapping `1→2`, `2→3`, `3→4`) *only if* `daily_habits.energy` is currently `null`.
   - **Coach Guard Guarantee:** `ReadinessModel` and `ProgressionEngine` receive the exact same `ReadinessCheckIn` rows from SQLite; zero engine math changes.
3. **Observational Training × Habit Correlations ("Patterns in Your Logs"):**
   - Pure Dart analyzer (`lib/body/habit_correlations.dart`) that activates **only** once the lifter has sufficient paired history (`≥12` workouts with logged habits and `≥4` workouts in each comparison bucket):
     - Compares mean session top-set e1RM change (reusing `ReadinessModel.performances` logic) and average workout volume on:
       - `Sleep ≥ 7 h` vs `Sleep < 6.5 h`
       - `Protein ≥ 90% target` (prior day) vs `< 75% target`
       - `Energy 4–5` vs `Energy 1–2`
     - Always prints sample sizes (`"Across 18 sessions with ≥7 h sleep vs 7 under 6.5 h"`) and uses purely descriptive, non-causal language (*"In your logs so far…"*).

#### Verification
- Coach guard check: `tool/coach_backtest.dart` (all synthetic & real-data reports) byte-identical.
- Unit tests for sleep-restriction detection, pre-fill mapping, and correlation minimum-sample gates (must return empty below threshold to prevent spurious insights on tiny data).

---

### H6: 3D Body & Training Intelligence — Fractional Volume, Recovery Decay & Photo Comparison Upgrade
- **Effort:** Medium | **Schema:** None (optional exercise metadata enhancement if needed later) | **Impact:** Medium–High
- **Scientific basis:** Pelland et al. (2024/2025), Schoenfeld et al. (2017).

#### Scope & Specifications
1. **Fractional Set Counting (`1.0` Primary, `0.5` Synergist):**
   - Today, `Exercise.muscleGroups` is an ordered `List<String>` where the primary muscle is listed first (see `Movement.muscleGroups` in `lib/body/training_plan.dart`: e.g., `Bench Press -> ['Chest', 'Triceps', 'Shoulders']`).
   - Add a pure Dart helper `fractionalSetsPerRegion(byExercise, library)` in `lib/utils/body_regions.dart` crediting `1.0` to the primary region(s) and `0.5` to secondary/synergist regions (matching Pelland et al. 2024/2025's winning model).
   - **UI:** In `MuscleSheet` and `ProgressPanel` (`_MuscleBars`), show effective fractional sets (e.g., `11.5 effective sets · 8 direct + 7 indirect`) and allow toggling between `Fractional (Recommended)` and `Total` so existing users understand the difference. Keep Analytics and Coach Weekly Review untouched unless explicitly opted in, preserving existing goldens (`metrics_golden.json`).
   - **Goal-Aware Volume Landmarks:** Replace the single flat `solidWeeklySets = 10` with clear zones: `<4` below maintenance, `4–9` maintenance/low growth, `10–18` solid growth zone, `>20` high-volume caution (diminishing returns per Pelland et al. 2024).
2. **3D Figure "Recovery" Visual Lens:**
   - Add a 4th pill alongside `Today · Week · Month` on the Body stage: **`Recovery`** (or `Freshness`).
   - Pure Dart decay function (`lib/body/muscle_recovery.dart`): each muscle region's residual fatigue starts proportional to session fractional sets and decays exponentially over hours since last trained ($\tau \approx 36\text{ h}$ for small muscles like biceps/calves/forearms/abs; $\tau \approx 54\text{ h}$ for large/eccentric-heavy groups like quads/hamstrings/glutes/lats/chest), slightly slowed by logged short sleep (`<6 h`) or low energy (`≤2`).
   - Feeds directly into `BodyScene`'s existing `List<double> heat` parameter—**zero GPU/vertex cost**, same 120 fps performance! Tapping any muscle in Recovery view shows hours since last worked and estimated readiness ("Recovered" / "Recovering" / "Fatigued").
3. **Progress Photos Upgrade (`photos_panel.dart`):**
   - **Any-Date Comparison Picker:** Replace hardcoded `(of.first, of.last)` in `_CompareCard` with two date chips (`Before: [date ▾]` and `After: [date ▾]`), defaulting to earliest vs latest.
   - **Context Overlay Pill:** When weight or waist entries exist within ±3 days of each compared photo, optionally display the delta pill below the slider (e.g., `12 weeks · −3.4 kg trend · −3.5 cm waist`).
   - **Framing Consistency Tips & Tilt/Crop Check:** Improve `PhotoEditorScreen` with a translucent horizontal-horizon reference grid and optional side-by-side reference thumbnail of the lifter's *previous* photo of that same view so head/feet landmarks are placed identically across months.
   - Photos remain strictly private on-device (never in SQLite, backups, exports, or cloud backup).

#### Verification
- Unit tests for fractional set calculations, muscle recovery decay bounds (`0.0–1.0` monotonic decay), and multi-photo pair selection.
- `body_figure_test.dart` and `integration_test/body_perf_test.dart` confirm zero frame-time regression on the 3D stage.

---

### H7: Data Portability, Exports, Diagnostics & Home Glance
- **Effort:** Low–Medium | **Schema:** None | **Impact:** Medium

#### Scope & Specifications
1. **CSV Exports (`DatabaseHelper` + Settings → Export):**
   - Add `exportHabitsAsCsv()` (`day,water,waterUnit,sleepHours,steps,energy,customHabitsJson...` or tidy long format `day,habit,value,unit`) and `exportFoodAsCsv()` (`day,mealSlot,name,amount,unit,kcal,proteinG,carbsG,fatG,fiberG`) through the existing MediaStore export path (`compute()` off UI isolate).
2. **PDF Progress Report Addition:**
   - Optional checkbox on PDF export: *"Include body & habits summary"* — adds a 1-page executive summary of trend weight change, girth deltas, average sleep/steps/water, and macro averages over the selected report window.
3. **Backup, Restore & System Health Coverage:**
   - Update `BackupInspector` (`columns`, `tableSince`, `uniqueKeys`), `BackupService`, `DatabaseConsistency.check`, and `SystemHealth` counts to cover all v19 tables (`habit_definitions`, `habit_logs`, `meal_templates`, `meal_template_items`).
   - Extend `test/performance/long_history_test.dart` to seed 5 years (1,825 days) of habits and food logs and assert export, inspection, trial restore, and trend queries stay within `docs/quality-bar.md` budgets.
4. **Quick-Log Polish on `BodyHomeCard`:**
   - Keep `BodyHomeCard` clean and glanceable; optionally allow long-press or a subtle `+1` water quick action inside the card without breaking its tap-to-open-Body ergonomics.

---

### H8 (Optional / Gated): Offline On-Device Android Health Connect Sync
- **Effort:** High | **Schema:** v20 (or `source` column in v19) | **Android Manifest & Play Console Gate** | **Impact:** Very High (reduces daily friction)

#### Why This Is Explicitly Gated
- **Technical fact:** Android Health Connect (built into Android 14+ and available as a system app on Android 11–13, matching PlateLog's `minSdk 30`) communicates strictly via local Android Binder IPC and requires **zero `android.permission.INTERNET`**. PlateLog stays 100% offline.
- **Compliance gate:** Declaring `android.permission.health.READ_STEPS`, `READ_SLEEP`, and `READ_WEIGHT` requires:
  1. Updating `tool/check_release_manifest.py`'s `ALLOWED` allowlist (while keeping `INTERNET` in `FORBIDDEN`).
  2. Updating PlateLog's hosted Privacy Policy with an explicit Health Connect disclosure stating local-only processing and zero external sharing.
  3. Completing Google Play Console's **Health Apps Declaration** (*Activity and Fitness* + *Sleep Management*) across all active release tracks, and demonstrating user-facing display of every read data type.

#### Scope & Specifications (Once Owner Approves the Gate)
1. **Strictly Opt-In:** Off by default; enabled via Settings → Body & Habits → *"Import from Health Connect"* with granular per-metric toggles (`Steps`, `Sleep`, `Body Weight`).
2. **Read-First, Manual-Wins Conflict Policy:**
   - Syncs on app foreground / Body screen open for the last 7 days (no background wakeups required).
   - Tracks `source` (`manual` vs `health_connect`) per entry; **a manual edit by the user is never overwritten by a subsequent Health Connect sync**.
   - Deduplicates weight entries by date/timestamp tolerance and sums/aggregates Health Connect step intervals cleanly per local calendar day.
3. **Graceful Degradation:** On devices without Health Connect installed (Android 11–13 without the APK), the option cleanly explains how to install Health Connect or stays hidden without crashing.

---

## 5. Schema v19 Draft & Migration Safety Checklist

To minimize schema bumps, **H1, H3, and H4** share a single clean **schema v19** migration:

```sql
-- 1. User profile additions (ALTER TABLE user_profiles ADD COLUMN ...)
--    waterUnit TEXT              -- 'glass' (default), 'ml', 'l', 'oz'
--    waterGlassMl REAL           -- default 250.0
--    hideCalories INTEGER        -- 0/1 (default 0)
--    hideDayScore INTEGER        -- 0/1 (default 0)
--    macroCycling INTEGER        -- 0/1 (default 0)
--    adaptiveTdee INTEGER        -- 0/1 (default 1 for adults once calibrated)

-- 2. Habit definitions & logs
CREATE TABLE habit_definitions (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  key TEXT UNIQUE,                -- non-null for built-in/curated ('water','sleep','steps','creatine',...)
  name TEXT NOT NULL,             -- empty for built-in keys (localized via ARB)
  kind TEXT NOT NULL,             -- 'check' | 'count'
  unit TEXT,                      -- unit label for custom count habits
  target REAL NOT NULL,           -- daily numeric target (1.0 for 'check')
  step REAL NOT NULL DEFAULT 1,
  weeklyTarget INTEGER NOT NULL DEFAULT 6, -- 1..7 days/week (built-in emergency reserve)
  cue TEXT,                       -- optional Gollwitzer 'if-then' cue
  pinned INTEGER NOT NULL DEFAULT 0, -- 1 = shown on 3D stage (max 3)
  sortOrder INTEGER NOT NULL DEFAULT 0,
  archivedAt TEXT                 -- ISO-8601 timestamp when archived, null if active
);

CREATE TABLE habit_logs (
  day TEXT NOT NULL,              -- 'YYYY-MM-DD' local calendar day
  habitId INTEGER NOT NULL,
  value REAL NOT NULL,
  PRIMARY KEY (day, habitId)
);
CREATE INDEX idx_habit_logs_habit_day ON habit_logs(habitId, day);

-- 3. Food & meal upgrades (ALTER TABLE ...)
--    foods:        ADD COLUMN fiber REAL NOT NULL DEFAULT 0
--    food_entries: ADD COLUMN fiber REAL NOT NULL DEFAULT 0
--                  ADD COLUMN mealSlot TEXT  -- 'breakfast'|'lunch'|'dinner'|'snacks'|NULL

-- 4. Saved meals / recipes
CREATE TABLE meal_templates (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  sortOrder INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE meal_template_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  templateId INTEGER NOT NULL,
  catalogKey TEXT,
  foodId INTEGER,
  name TEXT NOT NULL,
  amount REAL NOT NULL,
  perPortion INTEGER NOT NULL DEFAULT 0,
  kcal REAL NOT NULL,
  protein REAL NOT NULL,
  carbs REAL NOT NULL,
  fat REAL NOT NULL,
  fiber REAL NOT NULL DEFAULT 0,
  sortOrder INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX idx_meal_template_items_tpl ON meal_template_items(templateId);
```

### Mandatory Migration & Data-Safety Checklist (per `CLAUDE.md` & `database_helper.dart`)
- [ ] Bump `_databaseVersion` 18 → 19; bake v19 DDL into `_createTables`; add append-only `_upgradeToV19` (never modify `_upgradeToV1..V18`).
- [ ] Seed built-in `habit_definitions` rows (`water`, `sleep`, `steps`, `pinned = 1`) in both `_seedDefaultData` and `_upgradeToV19` so existing users keep identical behavior on day 1.
- [ ] Add frozen v18 SQL schema test in `test/database_migration_test.dart`; verify `test/upgrade_chain_test.dart` (`schema_v8.sql`, `schema_v10.sql`) passes row-for-row.
- [ ] Update `DatabaseHelper.clearAllData` to clear `habit_logs`, `habit_definitions`, `meal_template_items`, `meal_templates` (and reseed core `habit_definitions`).
- [ ] Update `BackupInspector` (`columns`, `tableSince`, `uniqueKeys`) and verify `backup_inspector_test.dart` + v1–v18 restore compatibility.
- [ ] Add orphan checks in `DatabaseConsistency.check(db)` (`habit_logs` referencing missing `habit_definitions`, `meal_template_items` referencing missing `meal_templates`) and corresponding strings in `system_health_screen.dart`.
- [ ] Run `interrupted_change_test.dart` and `trial_restore_test.dart` (live DB untouched byte-for-byte).
- [ ] Run `long_history_test.dart` with 5 years of habits + food logs under all time budgets.

---

## 6. Sequencing & Prioritization

| Wave | Milestones | Why This Order | Schema | Effort |
|---|---|---|---|---|
| **Wave 1 (High-impact, low-risk core)** | **H2** (EWMA weight, RFM, FFMI, symmetry, girth charts) → **H1** (Flexible habits, past-day editing, custom targets/units, weekly consistency, reminders) | H2 requires **zero schema change** and immediately upgrades weight & body composition truth across Progress and Body. H1 introduces schema v19 cleanly and fixes the biggest daily-use habit gaps (no past-day edit, rigid targets). | None (H2), v19 (H1) | Medium + Med–High |
| **Wave 2 (Nutrition & energy loop)** | **H3** (Meal slots, saved meals, copy day, fiber, goal-aware protein, hide-kcal mode) → **H4** (Step-informed prior + Offline Adaptive TDEE + dynamic forecast) | H3 dramatically increases food-logging adherence, which directly feeds H4's empirical TDEE engine with cleaner, more complete daily intake data. | v19 | Med–High + High |
| **Wave 3 (Intelligence, 3D lens & portability)** | **H5** (Habit trends, sleep-restriction alerts, Coach readiness pre-fill, correlations) → **H6** (Fractional sets, 3D Recovery lens, any-date photo compare) → **H7** (CSV/PDF exports, System Health, 5-yr perf) | Connects the newly rich habit, nutrition, and weight data back into training recovery and the 3D figure, then closes the loop with full portability and diagnostics. | None | Med–High + Medium + Low–Med |
| **Wave 4 (Gated ecosystem)** | **H8** (Offline Android Health Connect sync for steps, sleep, weight) | Separate Play Console & privacy-policy review gate; can ship cleanly once Waves 1–3 are live and stable. | v20 (or `source` col in v19) | High |

---

## 7. Open Questions (Recommended Defaults Applied)

1. **Default weekly habit target (emergency reserve):** Should new habits default to `7/7` (every day) or `6/7` (1 built-in flex day per week)?
   - **Recommended default:** `6/7` for daily habits (except Creatine, `7/7` with rolling 30-day % focus), per Sharif & Shu (2017) and Lally et al. (2010). Users can adjust to `1–7` at any time.
2. **Adaptive TDEE opt-in vs. auto-display:** Should the estimated expenditure card appear automatically once calibration criteria are met (requiring manual confirmation to change targets), or stay behind a Settings switch?
   - **Recommended default:** Compute and display automatically for adults once ≥10 valid food days + ≥4 weigh-ins exist, **never auto-changing targets** without a 1-tap "Apply" confirmation, with a Settings toggle to turn it off completely.
3. **Fractional sets in `Analytics` & Coach Weekly Review:** Should H6's fractional set counting (`1.0` primary / `0.5` secondary) apply only to the Body screen first, or globally across Progress → Analytics and the Coach weekly review?
   - **Recommended default:** Body screen (`MuscleSheet`, `ProgressPanel`, 3D figure) first, with a toggle (`Fractional` / `Total`), keeping Analytics (`metrics_golden.json`) and Coach Weekly Review (`synthetic_varied_review.md`) untouched until evaluated separately.
4. **Water unit migration for existing users:** Existing `daily_habits.water` values are stored as glasses (0–40). When a user switches unit to `mL` / `L` / `fl oz`, how should historical rows display?
   - **Recommended default:** Store canonical `daily_habits.water` in **glasses** (or add `waterGlassMl`, default `250 mL`, converting at display time `glasses * waterGlassMl`), so v18 backups and existing histories convert seamlessly without mutating past rows.
5. **Menstrual cycle phase context for female lifters:** Turicchi et al. (2020) and clinical studies show +0.4–0.5+ kg pre-menstrual extracellular water shifts. Should PlateLog add full cycle tracking, or only a lightweight optional note/tag?
   - **Recommended default:** **Do not build a full period tracker** (high privacy sensitivity, scope creep, and Play Store reproductive-health policy scrutiny). Instead, let EWMA trend smoothing absorb cyclical water noise and optionally allow a neutral weight-entry note or custom habit if the user chooses.
6. **Hide-calories mode & `DayScore`:** When an adult turns on "Hide calories", how should the 4th tile and `DayScore` behave?
   - **Recommended default:** The 4th tile shows `Protein g` (and fiber if logged) with a progress ring driven purely by protein target; `DayScore` already scores only protein (`docs/BODY.md` § 4), so scoring needs no change.
7. **Health Connect (H8) go/no-go:** Is the owner willing to complete Google Play Console's Health Apps Declaration and update the Privacy Policy in exchange for automatic offline step, sleep, and weight import?
   - **Recommended default:** Defer H8 until Waves 1–3 ship and the owner approves the Play Console declaration step.

---

## 8. References

1. **Ashwell, M., Gunn, P., & Gibson, S. (2012).** Waist-to-height ratio is a better screening tool than waist circumference and BMI for adult cardiometabolic risk factors: systematic review and meta-analysis. *Obesity Reviews*, 13(3), 275–286.
2. **Banach, M., Lewek, J., Surma, S., et al. (2023).** The association between daily step count and all-cause and cardiovascular mortality: a meta-analysis. *European Journal of Preventive Cardiology*, 30(18), 1975–1985.
3. **EFSA Panel on Dietetic Products, Nutrition, and Allergies (2010).** Scientific Opinion on Dietary Reference Values for water. *EFSA Journal*, 8(3):1459. (And Scientific Opinion on Dietary Reference Values for carbohydrates and dietary fibre, *EFSA Journal*, 8(3):1462.)
4. **Gardner, B., Lally, P., & Wardle, J. (2012).** Making health habitual: the psychology of 'habit-formation' and general practice. *British Journal of General Practice*, 62(605), 664–666.
5. **Garthe, I., Raastad, T., Refsnes, P. E., Koivisto, A., & Sundgot-Borgen, J. (2011).** Effect of two different weight-loss rates on body composition and strength and power-related performance in elite athletes. *International Journal of Sport Nutrition and Exercise Metabolism*, 21(2), 97–104.
6. **Gollwitzer, P. M. (1999).** Implementation intentions: strong effects of simple plans. *American Psychologist*, 54(7), 493–503.
7. **Hall, K. D., Sacks, G., Chandramohan, D., et al. (2011).** Quantification of the effect of energy imbalance on bodyweight. *The Lancet*, 378(9793), 826–837.
8. **Helms, E. R., Zinn, C., Rowlands, D. S., & Brown, S. R. (2014).** A systematic review of dietary protein during caloric restriction in resistance trained lean athletes: a case for higher intakes. *International Journal of Sport Nutrition and Exercise Metabolism*, 24(2), 127–138.
9. **Jäger, R., Kerksick, C. M., Campbell, B. I., et al. (2017).** International Society of Sports Nutrition Position Stand: protein and exercise. *Journal of the International Society of Sports Nutrition*, 14:20.
10. **Knowles, O. E., Drinkwater, E. J., Urwin, C. S., Lamon, S., & Aisbett, B. (2018).** Inadequate sleep and muscle strength: Implications for resistance training. *Journal of Science and Medicine in Sport*, 21(9), 959–968.
11. **Kouri, E. M., Pope, H. G. Jr., Katz, D. L., & Oliva, P. (1995).** Fat-free mass index in users and nonusers of anabolic-androgenic steroids. *Clinical Journal of Sport Medicine*, 5(4), 223–228.
12. **Kreider, R. B., Kalman, D. S., Antonio, J., et al. (2017).** International Society of Sports Nutrition position stand: safety and efficacy of creatine supplementation in exercise, sport, and medicine. *Journal of the International Society of Sports Nutrition*, 14:18.
13. **Lally, P., van Jaarsveld, C. H. M., Potts, H. W. W., & Wardle, J. (2010).** How are habits formed: Modelling habit formation in the real world. *European Journal of Social Psychology*, 40(6), 998–1009.
14. **Lamon, S., Morabito, A., Arentson-Lantz, E., et al. (2021).** The effect of acute sleep deprivation on skeletal muscle protein synthesis and the hormonal environment. *Physiological Reports*, 9(1):e14660.
15. **Morton, R. W., Murphy, K. T., McKellar, S. R., et al. (2018).** A systematic review, meta-analysis and meta-regression of the effect of protein supplementation on resistance training-induced gains in muscle mass and strength in healthy adults. *British Journal of Sports Medicine*, 52(6), 376–384.
16. **NICE (2022 / updated NG246).** Overweight and obesity management: central adiposity assessment using waist-to-height ratio (<0.5 healthy threshold). National Institute for Health and Care Excellence.
17. **Paluch, A. E., Bajpai, S., Bassett, D. R., et al. (2022).** Daily steps and all-cause mortality: a meta-analysis of 15 international cohorts. *The Lancet Public Health*, 7(3), e219–e228.
18. **Pelland, J. C., Remmert, J. F., Robinson, Z. P., et al. (2024/2025).** The resistance training dose-response: Meta-regressions exploring the effects of weekly volume and frequency on muscle hypertrophy and strength gains. *Sports Medicine*.
19. **Reynolds, A., Mann, J., Cummings, J., Winter, N., Mete, E., & Te Morenga, L. (2019).** Carbohydrate quality and human health: a series of systematic reviews and meta-analyses. *The Lancet*, 393(10170), 434–445.
20. **Saw, A. E., Main, L. C., & Gastin, P. B. (2016).** Monitoring the athlete training response: subjective self-reported measures trump commonly used objective measures—a systematic review. *British Journal of Sports Medicine*, 50(5), 281–291.
21. **Schoenfeld, B. J., Ogborn, D., & Krieger, J. W. (2017).** Dose-response relationship between weekly resistance training volume and increases in muscle mass: A systematic review and meta-regression. *Journal of Sports Sciences*, 35(11), 1073–1082.
22. **Sharif, M. A., & Shu, S. B. (2017).** The benefits of emergency reserves: Greater preference and persistence for goals that have slack with a cost. *Journal of Marketing Research* / *Journal of Consumer Research*.
23. **Simpson, C. C., & Mazzeo, S. E. (2017).** Calorie counting and fitness tracking technology: Associations with eating disorder symptomatology. *Eating Behaviors*, 26, 89–92.
24. **Slater, G. J., Dieter, B. P., Marsh, D. J., Helms, E. R., Shaw, G., & Iraki, J. (2019).** Is an energy surplus required to maximize skeletal muscle hypertrophy associated with resistance training? *Frontiers in Nutrition*, 6:131.
25. **Thomas, D. M., Gonzalez, M. C., Pereira, A. Z., Redman, L. M., & Heymsfield, S. B. (2014).** Time to correctly predict the amount of weight loss with dieting. *Journal of the Academy of Nutrition and Dietetics*, 114(6), 857–861.
26. **Turicchi, J., O'Driscoll, R., Horgan, G., et al. (2020).** Weekly, seasonal and holiday body weight fluctuation patterns among individuals engaged in a European multi-centre behavioural weight loss maintenance intervention. *PLOS ONE* / *European Journal of Clinical Nutrition*.
27. **Watson, N. F., Badr, M. S., Belenky, G., et al. (2015).** Recommended amount of sleep for a healthy adult: a joint consensus statement of the American Academy of Sleep Medicine and Sleep Research Society. *Sleep*, 38(6), 843–844.
28. **Woolcott, O. O., & Bergman, R. N. (2018).** Relative fat mass (RFM) as a new estimator of whole-body fat percentage — A cross-sectional study in American adult individuals. *Scientific Reports*, 8:10980.

---

## 9. Progress log

- **H2, 1.29.0+69 (2026-12-29).** The trend, the weekly pace and what suits the goal; body fat from the waist alone, fat and fat-free mass, FFMI, waist to hips, NICE's bands; left against right; girths over time. In Body → Shape and Progress, and Progress → Body Weight. The hints for the tape (H2, 4) were there already (`bodyHow*`). Rules and sources: `docs/BODY.md` §§ 3 and 5. Fixed on the way: the empty weight goal card, whose Italian words had a column a few letters wide.
- **H1, 1.30.0+70 (2026-12-30).** Schema v19, with everything H3 and H4 need too. Targets, units, days a week and cues for water, sleep and steps; six optional habits and one's own; any day before can be filled in, from a habit's own sheet or from the Habits card under the figure; the evening reminder (Settings → Reminders, and the Habits page); what the score is made of, and a switch to hide it. Different from the plan: V13 and V14; water is stored in fixed glasses of 250 ml (question 4), or a new glass size would have rewritten the past; one reminder for all habits. Rules: `docs/BODY.md` § 6.
- **H3, 1.31.0+71 (2026-12-30).** Meals, saved meals, the day before copied, fibre (140 of the 232 common foods have some), protein by goal, "Protein and fibre only" and more carbs on training days. Different from the plan: V6 and V7. A saved meal is made from a logged one; there is no editor for it. Rules: `docs/BODY.md` § 4.
- **H4, 1.32.0+72 (2026-12-30).** The energy a lifter uses, from their own food and weight, worked out on Mondays; the target changes only on their word. The formula knows about steps, no target goes under the floors, and the figure in twelve weeks loses weight as a lighter body would. Different from the plan: V1, V2 and V8 to V12. No way to mark a day of fasting as complete: it isn't counted. Rules: `docs/BODY.md` § 7.
- **H5, 1.33.0+73 (2026-12-30).** Habits over five weeks to half a year, the five weeks' squares for habits, sleep and protein too, short nights, patterns, and the coach's check-in filled in from the day's habits and back. The coach's maths is untouched. Different from the plan: V15; a pattern also says when the difference is no larger than chance makes it. Rules: `docs/BODY.md` §§ 6 and 8.
- **H6, 1.34.0+74 (2026-12-30).** Sets for a muscle apart from sets that helped it, zones for the week, the figure's fourth view (how recovered each muscle is), and in Photos any two dates, what changed between them, level lines and the previous photo in the corner while placing the points. Different from the plan: V16 and V17; the recovery view has an icon and not a word, or the row of buttons shrinks at 360 dp. Rules: `docs/BODY.md` § 9.
- **H7, 1.35.0+75 (2026-12-30).** Habits and food as CSV, body and habits in the PDF report when ticked, five years of days in the performance test, two more counts in the diagnostics. On the Home card a habit's drawing opens the habit and the ring opens the food, instead of a long press nobody would find. The backup, restore and data check side of v19 was done with H1.
- **Phone pass, 1.35.1+76 (2026-12-30).** Everything above on the spare Redmi in Italian and English (`docs/device-checks.md`). Fixed after it: in the recovery view a muscle its sheet calls recovered was still faintly red; Add Exercise sat under the Rest Timer button in an empty workout; a habit's line began before its first day; an empty fibre line in the PDF; a few words and gaps.
- **H8 parked** by the owner on 30 Dec 2026 (question 7): maybe useful later, not now. The health permissions need Google's declaration form and a new privacy policy.
