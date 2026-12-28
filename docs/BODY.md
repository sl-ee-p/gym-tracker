# The 3D body

A figure built from the lifter's own measurements, whose muscles glow with the sets they log. The plan is in [`plans/09-body.md`](plans/09-body.md); this file holds the maths and where each number comes from. The code is pure Dart in `lib/body/`, drawn by `lib/widgets/body/`.

## 1. The figure

- About fifty ellipsoids and capsules (bones and muscles) are blended into one surface. Each part is scaled until a tape round the model reads the lifter's own girths. The tape follows the convex hull of the section, as a real one bridges hollows.
- **Checked** on 280 bodies (both sexes, 150 to 200 cm, BMI 17 to 44, girths mixed by ±12%): 0.01% off at the median, 0.84% at worst. `test/body/body_mesh_test.dart` holds it under 1.5%.
- A 1 cm grid gives about 25,000 vertices. The canvas has no depth buffer, so triangles are sorted from far to near each frame.
- Light is baked into pictures of a lit sphere (`MetalAtlas`): camera and lamps stand still while the body turns, so a vertex looks like the sphere does at the same normal.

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

Clamped to 4–55%. A test compares it with the inch form the US military publishes: they agree within a point. It can be several points off for one person, and reads low at high body fat. A logged body fat wins over it.
