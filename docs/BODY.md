# The 3D body

A figure built from the lifter's own measurements, whose muscles turn red with the sets they log. The plan is in [`plans/09-body.md`](plans/09-body.md); this file holds the maths and where each number comes from. The code is pure Dart in `lib/body/`, drawn by `lib/widgets/body/`.

## 1. The figure

**Source.** Two sculpts, "Body Male - Realistic" and "Body Female - Realistic" by Dan Ulrich, from Blender Studio's Human Base Meshes 1.4.1 (`download.blender.org/demo/asset-bundles/human-base-meshes/`). The licence written in the file itself is **CC0**: free for any use, no credit needed. Both have the same vertices in the same places, so whatever is painted on one fits the other.

**What is made of them** (`tool/body_figure/`, all in `assets/body/`, about 1.5 MB):

- `<sex>.bin`: the left half of the body, 175 cm tall, arms at its sides; the app mirrors it (some 23,770 vertices drawn). 34 muscles were traced by eye on the sculpt (`muscles.py`), and each belongs to one of the 17 areas the app can colour. Each vertex also carries how far the muscles stand out on a lean body.
- `<sex>_lean.webp` and `<sex>_soft.webp`: the body as rendered by Blender's Cycles, a matte stone figure in training clothes, its eyes and mouth closed. At rest the skin is plain, on the lean body a little darker in the hollows where two muscles meet; a worked muscle is red, with fibres on the lean body and none on the soft one, and plain skin between it and the next. The left half of the picture is the body at rest, the right half the same with every muscle worked. The light in it is a soft room, a little brighter above, **the same from every side**: the figure only turns around its own axis, so the shadows stay right. It is baked by itself on one plain tone and multiplied with the colours afterwards, so dark cloth leaves no noise. The shape comes from the app's own lamps: a stronger baked light would shade everything twice.

**Rebuild it** with `tool/body_figure/make.sh <bundle.blend> <build folder>`: under an hour, nearly all of it baking, and it carries on after a stop. It needs the official Blender 4.5 (Debian's lacks the denoiser). To change only the colours (`bake_light.py`), delete `ok_colour_*` in the build folder and run it again: a few minutes. The exposure is in `write_texture.py`. The sculpt's eye sockets are open; `drum()` in `figure.py` pulls them flat and `lid()` puts a closed eye there. Its lips are a few millimetres apart: `close_lips()` joins them. The fingers are bent to a hand at rest (`curl_hands()`).

**How defined it looks at rest** is two things. The relief (`rel` and the numbers above `relief` in `figure.py`) shapes the mesh, but a triangle is a centimetre wide: past the present strength it gives streaks, not muscles. The rest is the shade in the hollows (`HOLLOW` in `fine_figure.py`, its strength in `bake_light.py`), wide and blurred, half as strong on the woman. Narrow, or along edges with no muscle next to them, it looks drawn on.

**Three rules the picture has to keep**, each learnt from a figure that broke it:

- *A muscle's red ends before the app's fade begins.* The app fades a worked muscle out over whole triangles, from 0.45 cm outside its outline and where two areas meet. Red out there shows the triangles as a ragged edge. So the red is painted from 0.3 cm outside inwards (0.4 on the soft body), and kept off the border between two areas (`material()` in `studio.py`, the end of `build()` in `fine_figure.py`).
- *No edge of the clothes follows a value kept on the coarse mesh*, such as the arm's weight: it frays. They are plain curves on the posed figure (`clothes()`), and the bra's armhole stops below the fold of the armpit, clear of the arm.
- *The fine figure has no holes.* Its left half is picked by the sculpt's own faces: one quad missing on the woman's midline let the dark inside of the body into the baked light, as a black dot on her belly.

**The lifter's shape** (`body_mesh.dart`). Torso, neck, arms and legs are widened or narrowed until a tape round the finished surface reads the lifter's own girths. The tape follows the convex hull of the section, as a real one bridges hollows. A waist grows forward from the spine, thighs press against each other, and the arms open until they clear the body. Body fat decides how far the muscles stand out, and how much of the lean and of the soft picture the figure wears.

- **Checked** on 280 bodies (both sexes, 150 to 200 cm, BMI 17 to 44, girths mixed by up to ±12%): 0.10% off at worst. `test/body/body_mesh_test.dart` holds it under 0.3%.

**Drawing it** (`body_figure.dart`). One textured `drawVertices` call per frame. The canvas has no depth buffer, so triangles are sorted from far to near. The lamps that stand still while the body turns (key, fill, one on each edge, in the theme's colours) are a small table by surface direction (`BodyLighting`), looked up per vertex. Four vertices are worked on at a time, since a phone may run this on its slow cores. A worked muscle is drawn once more on top from the right half of the picture, fading out across the triangles it shares with its neighbours.

**Keeping it smooth.** A phone sets its clocks by how busy it was: after a quiet page, a turning figure starts on the slow cores and drops frames, and doing *less* work per frame makes the phone slower still. So while it moves, `FrameHints` (`frame_hints.dart`) tells Android how long the frames take and may take (its performance hints, Android 13 and later, where the phone has them). Breathing runs at 30 frames a second. A page under another one is not built again. Measure with `integration_test/body_perf_test.dart` on a real phone, under another application id; without hints, look at the gaps, not at the build times.

## 2. Girths that weren't measured

Estimated from sex, height and weight: `(a + b × (BMI − 22)) × (½ + ½ × height / reference)`, with references 176 cm for men and 164 cm for women. Fitted on the public ANSUR II survey (4,082 men and 1,986 women of the US Army, 2012).

| Girth | Men a, b | Typical miss | Women a, b | Typical miss |
|---|---|---|---|---|
| Neck | 36.9, 0.51 | 1.0 cm | 31.7, 0.39 | 0.8 cm |
| Chest | 94.9, 1.94 | 2.1 cm | 88.2, 1.95 | 2.8 cm |
| Waist | 80.1, 2.48 | 2.9 cm | 71.0, 2.25 | not measured this way there |
| Hips | 92.6, 1.67 | 1.7 cm | 96.0, 1.85 | 2.0 cm |
| Thigh | 55.3, 1.28 | 1.5 cm | 57.0, 1.38 | 1.4 cm |
| Calf | 35.9, 0.59 | 1.1 cm | 35.4, 0.60 | 1.1 cm |
| Arm, relaxed | 30.5, 0.70 | flexed there | 26.6, 0.76 | flexed there |

- **A woman's waist is the narrowest point, a man's is at the navel.** The body fat formula needs them so. At the navel, women in the survey measure about 7.5 cm more, which would overstate their body fat.
- The survey's arm is flexed. The figure's hangs relaxed: 1.4 cm less, an assumption.

## 3. Body fat

The US Navy tape formula (Hodgdon and Beckett, 1984), in cm:

- men: `495 / (1.0324 − 0.19077 log₁₀(waist − neck) + 0.15456 log₁₀ height) − 450`
- women: `495 / (1.29579 − 0.35004 log₁₀(waist + hips − neck) + 0.22100 log₁₀ height) − 450`

Clamped to 4–55%. A test compares it with the inch form the US military publishes: they agree within a point. It can be several points off for one person, and reads low at high body fat.

**Which one is used** (`BodyFatSource`), and the app says which: a logged body fat; the tape formula with every girth it needs measured; with only the waist, the relative fat mass, `64 − 20 × height / waist`, plus 12 for women (Woolcott and Bergman 2018, fitted on DXA scans of 12,581 Americans); else the tape formula on estimated girths, a rough guess. The RFM's waists were taken at the top of the hip bone: 7.5 cm are added to a woman's, measured here at the narrowest point (§ 2).

**Fat, fat-free mass and FFMI** use the weight's trend (§ 5) and are shown for adults with a body fat better than a guess. FFMI is the fat-free kilos over the height squared; for a man `6.3 × (1.80 − height)` is added (Kouri 1995, who measured men only).

**Waist to height** has NICE's bands (NG246): under 0.5, 0.5 to 0.59, 0.6 and over. They are for a waist halfway between rib and hip; a woman's narrowest point reads less, and she is told so when that decides it.

**Left and right** are compared when they were measured within two weeks of each other. The figure itself stays symmetric.

## 4. Food

The fourth square beside the figure is the macro tracker (`macros_screen.dart`): kcal, protein, carbs and fat, a day at a time, five weeks back.

- **Targets.** Energy and protein are the Plan tab's: Mifflin-St Jeor with the goal, and the protein below. Fat is 30% of the energy, the middle of the 20–35% EFSA recommends to adults, and carbs are what is left, so the four always add up. The lifter can set their own energy, protein and fat (from 1,200 kcal). Not for under 18s, who see three squares.
- **Protein by goal** (`ProteinNeed`), counting no more than the weight at BMI 25: 1.6 g per kg to feel well (Morton 2018: past 1.62 g more brought no more muscle, on average), 1.8 for muscle and strength (a choice inside that figure's wide margin, commonly given as 1.0 to 2.2, and inside the 1.4 to 2.0 of the ISSN, Jäger 2017), 2.0 to lose fat; 2.4 per kg of fat-free mass instead when the body fat was logged or comes from the tape (Helms 2014: 2.3 to 3.1 for lean lifters on a diet). Someone already slim who picks "less fat" gets the muscle figure.
- **Protein by meal** (`protein_meals.dart`): how many of the day's meals have 0.4 g per kg, which over four meals makes the 1.6 g a day (Schoenfeld and Aragon 2018, a review; one meal can use more, so this is no ceiling). To 5 g, between 20 and 40, on the weight at BMI 25 at most. Food logged without a meal is left out, and the line says so when that is most of the protein. No meal with enough: no line.
- **Fibre** is the USDA's, 0 where it has none, and what was logged before 1.31.0 has none. The target is 14 g per 1,000 kcal and at least 25 (EFSA 2010; Reynolds 2019: the most benefit at 25 to 29 g). Energy worked out from the grams counts 2 kcal for each, as European labels do.
- **Meals** (`food_entries.mealSlot`): what was logged before there were any stays without one. The hour picks today's meal, the first empty one a day before. The day before can be copied, whole or a meal, only onto an empty one: checked inside the transaction, so two taps copy once.
- **Saved meals** go by the food as it is now, if it is still there and still counted the same way, else by the numbers it had when the meal was saved.
- **A saved meal can be edited** (`meal_edit_screen.dart`): days already logged keep their own numbers.
- **Protein and fibre only** hides every kcal: counting calories goes with more worry about food in some people (Simpson and Mazzeo 2017). The energy is still worked out and stored.
- **More carbs on training days**: a tenth more energy on days with a workout, all of it carbs; the other days pay for it, so the week stays the same. The more training days, the fewer days to pay: a rest day never loses more than 15%, nor goes under the floor (1,200 kcal for women, 1,500 for men, or the basal rate if higher), and the training days get less instead: at five days 6%, at six 2.5%.
- **The day's score** still counts protein only: eating more or less than the energy target gains and loses nothing.
- **Common foods.** 232 of them in `lib/food/food_catalog.dart`, with values from USDA FoodData Central, SR Legacy (public domain). The list, the names in both languages, the usual amounts and the weight of a piece are in `tool/foods/foods.csv`; `tool/foods/make_foods.py <folder>` writes the Dart file and the `foodNames` strings from it. Carbs are without fibre, as European labels print them: the USDA counts it in. A brand can differ: its label wins, as a food of one's own.
- **What was eaten keeps its own numbers** (`food_entries`), so correcting or deleting a food changes nothing already logged.
- **No barcodes:** looking one up needs the internet, and the app has no permission for it.

## 5. The weight's trend

`lib/body/weight_trend.dart`, used in Body → Progress and in Progress → Body Weight.

- **Why:** weight swings by half a kilo to a kilo and a half from day to day with water, salt and food: 0.35% within a week on average (Turicchi 2020), about 0.45 kg around menstruation (Kanellakis 2023).
- **The trend** is an exponential average that knows about gaps: after `n` days without a weigh-in the next one counts `1 − e^(−n/7)`, 13% after a day and 86% after two weeks. The last weigh-in of a day counts.
- **Its start.** Such an average runs a week behind a steady change. Started on the first weigh-in it has to fall behind first, and shows only 59% of the change after two weeks and 78% after four (simulated). So it starts as far behind as it will be, by the line through the first two weeks.
- **The pace a week** is the trend's slope over the last three weeks: with that start as right as the slope of the weigh-ins, and half as shaky (simulated: ±0.07 kg against ±0.11, and ±0.21 with a kilo of water). It needs four weigh-ins over ten days.
- **What suits the goal**, in percent of body weight a week: −0.8 to −0.4 to lose fat (Garthe 2011: at 0.7% athletes kept, and gained, muscle; at 1.4% they didn't), +0.25 to +0.5 to gain muscle, +0.15 to +0.35 after a year of training (Iraki 2019, Slater 2019), ±0.25 otherwise. Losing over 1% is pointed out whatever the goal. Nothing of this is shown under 18.
- **Against the waist** (`recomposition.dart`, in the girths card): the trend at the first and the last waist in the range, when they are at least six weeks apart and each has a weigh-in within a week. Steady is under 1% of the weight, and under 2 cm: who measures their own waist at home twice is 1.9 cm out (Barrios 2016, 41 women), and the smallest change that is one is 1.7 to 2.2 cm in lean and overweight adults, more in obese ones (Wang 2010, in Verweij 2013). Plan 13 had said 1.5. Three cases get a sentence with "usually"; the others show the figures only. Not under 18.

## 6. Habits

`habit_definitions` and `habit_logs` (schema v19), `lib/body/habit_math.dart`, `lib/models/habit_definition.dart`.

- **Water, sleep and steps** stay in `daily_habits` and need no definition: without a row they have their defaults (8 glasses, 8 h, 8,000 steps), so a backup from before v19 restores as it was. A row appears when the lifter changes something of them. The optional ones (creatine, mobility, daylight, no alcohol, no late caffeine, the weigh-in) and the lifter's own have a row and their days in `habit_logs`.
- **Water is stored in glasses of 250 ml** whatever it is counted in, so changing the glass or the unit changes no day.
- **A day further back than five weeks** is read before it is changed (`BodyProvider.reachBack`): the row of a day is written whole.
- **No streak.** Missing one day doesn't harm a habit in the making (Lally 2010: 66 days in the middle, 18 to 254), and goals with a little slack are kept for longer (Sharif and Shu 2017). So a habit has days a week, 6 to start with, and shows the days done this week and out of the last 30, today only once it is done.
- **In the day's score** all habits in use and protein count the same. A habit whose goal for the week is reached counts in full on the days left.
- **Suggested targets**, never applied by themselves: water 28 ml per kg, between 1.6 and 4 l (35 ml of all water, less the fifth that food brings; EFSA 2010: 2.0 l for women and 2.5 for men, all sources); steps 8,000, or 7,000 from sixty (Paluch 2022: the benefit levels off at 8,000 to 10,000, and at 6,000 to 8,000 from sixty). Sleep can be set from 6 to 10 h, with the 7 h adults need (Watson 2015) said there.
- **Creatine** is 3 to 5 g a day at any time (Kreider 2017).
- **Over weeks** (Progress, `habit_trends.dart`): the average of the logged days of each seven, with at least three of them; a day that wasn't logged is not a 0. A tick counts days out of seven. Up to half a year, read when asked for.
- **Nights:** those under 7 h in the last week (Watson 2015), and a note after two or more in a row under 6.5 h: short nights one after another show in heavy compound lifts (Knowles 2018).
- **Training days against rest days:** sleep and steps over the last twelve weeks, today left out, with eight logged days of each kind at least. The lifter's own averages, not a cause. Water isn't there: its target already asks for more on training days.
- **The coach's check-in** (`docs/COACH.md` § 14) starts from the day's habits: sleep under the lifter's target by more than an hour and a half is 1, by more than half an hour 2, else 3; energy 1 and 2 are 1, 3 is 2, 4 and 5 are 3. The lifter changes or saves it: the coach sees what is saved and nothing else. The other way round, the check-in's energy becomes the day's when that has none.

## 7. The energy a lifter uses

`lib/body/adaptive_energy.dart`; the card is in Body → Plan and in Macros. For adults, with "Learn from my logs" on (the targets' settings) and kcal not hidden.

- **To start from**, the formula: Mifflin-St Jeor times 1.35 and 0.05 for each training day. That holds at 8,000 steps a day; when seven of the last fourteen days before this week have steps, each 1,000 more or less count 0.5 kcal per kg, inside 1.3 to 2 times the basal rate.
- **From the logs:** the average day's kcal, less the kcal that went into the body's weight or came out of it: 7,700 for each kilo of the trend (§ 5), over the last four weeks. It needs ten days of food and four weigh-ins, two weeks apart at least. Under 21 days of food the formula counts for the rest.
- **Days that look unfinished don't count:** under four tenths of the basal rate, or under half of the usual day.
- **Every Monday, and by 100 kcal at most from one week to the next**: a kilo of water isn't energy. Nothing is stored: half a year of Mondays is worked out again each time (under 5 ms), so a restore or a corrected day can't leave it wrong. Four weeks without enough logged are bridged, then it is dropped. It stays between 0.6 and 1.5 times the formula.
- **How good it is** (made-up lifters whose real figure is known, `adaptive_energy_test.dart`): exact on steady logs; through 1.2 kg of weekly water, 0.4 kg of other noise and days of ±250 kcal, within 260 kcal in all of 40.
- **Over time:** the estimates of the Mondays gone through on the way (`energyHistory`), with what was eaten, from three of them on. A Monday without enough logged is a gap in the lines, not a guess. The oldest lean on the formula, because the replay starts there.
- **What it means:** food left out of the log is missing from the figure too, so it fits the lifter's way of logging and may differ from what a laboratory would find.
- **The target** changes only with "Make … my target", offered when it would move by 50 kcal or more. No target is under the basal rate, 1,200 kcal for women or 1,500 for men, and nobody under BMI 21 is told to eat less.
- **In twelve weeks**, for "less fat": each week's deficit by the best figure there is, 24 kcal a day less used for each kilo lost (Hall 2011's 100 kJ, which already holds the body's adaptation). A 500 kcal deficit takes off 4.8 kg, not the 5.5 of a straight line. The weight "at your present pace" slows down in the same way. Gaining muscle is still what beginners gain in studies: food isn't what limits it.

## 8. Patterns

`lib/body/habit_patterns.dart`, in Progress: workouts after a night of 7 h or more against those after under 6.5; after a day with 90% of the protein target against one under 75%; on a day at energy 4 or 5 against 1 or 2. Over the last half year, for adults.

- **How a workout went** is the coach's own measure (`ReadinessModel.performances`): the mean change of each lift's estimated 1RM against its time before.
- **Nothing is said** with fewer than twelve workouts whose habit was logged, or fewer than four in either group.
- **"Too close to tell apart"** unless the two averages are more than twice the standard error of their difference apart. Chance alone gets past that about one time in fifteen with so few workouts, which is why the card also says what it can't know: what caused what.

## 9. Sets and recovery

- **A set counts whole for the muscle it is for, half for one that helped** (`setCountsPerRegion`, `SetCount.effective`): on the Body screen only, in the figure's red, a muscle's sheet, the bars in Progress (where "Every set whole" gives the old count) and what was "worked little". Analytics and the coach's review count as before. Of three ways to count, this one went best with growth in the largest analysis there is (Pelland 2025, *Sports Medicine*; the paper itself wasn't open to us, only its abstract and summaries).
- **What an exercise is for** is the first muscle group it lists that the app knows. The app's own lifts are written so; the form for one's own says so.
- **A week's zones:** under 5, 5 to 9, from 10 (more growth at each step: Schoenfeld 2017), and over 20, where there is little more to gain.
- **Recovery** (`muscle_recovery.dart`): each workout tires a muscle by its sets, fully from eight on, and two thirds of it are gone after 36 hours, 54 for the large ones (chest, lats, lower back, glutes, thighs), 15% later after a night under 6 h or on a drained day. Under a quarter it reads as recovered: after eight sets about two days, three for the large ones. **No study gives these numbers**; they follow the usual two to three days between hard sessions for a muscle. The app calls it a rough estimate, and the coach doesn't use it.
- **Photos** are compared between any two dates of a view, with the trend's weight and the waist when they were measured within three days of both.
- **Opposite muscles** (`muscle_balance.dart`, 30 days): chest and back, quads and hamstrings, front and side shoulders and rear ones. The sets of each as above, deload weeks included: it is what was done. The back is the larger of lats and traps, as an exercise for the "back" is for both. No ratio is proven right, so there is no target; a quiet note when one side has less than half the sets of the other, with ten in all.

