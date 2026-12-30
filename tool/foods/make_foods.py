#!/usr/bin/env python3
"""Writes lib/food/food_catalog.dart and the two `foodNames` strings from
foods.csv and USDA FoodData Central's SR Legacy (public domain, CC0).

    tool/foods/make_foods.py <folder with food.csv and food_nutrient.csv>

The download: https://fdc.nal.usda.gov/download-datasets ("SR Legacy", CSV).
Then: dart format lib/food && flutter gen-l10n

Carbohydrates are what European labels print, so without the fibre that the
USDA counts in.
"""
import csv
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
NUTRIENTS = {"1008": "kcal", "1003": "protein", "1005": "carbs", "1079": "fibre", "1004": "fat"}


def number(value: float) -> str:
    text = f"{value:.1f}"
    return text.removesuffix(".0")


def main() -> None:
    data = Path(sys.argv[1])
    foods = list(csv.DictReader((HERE / "foods.csv").open(encoding="utf-8")))
    keys = [food["key"] for food in foods]
    assert len(set(keys)) == len(keys), "a key twice"
    for column in ("fdc", "en", "it"):
        seen = [food[column] for food in foods]
        assert len(set(seen)) == len(seen), {v for v in seen if seen.count(v) > 1}

    wanted = {food["fdc"] for food in foods}
    known = {row["fdc_id"]: row["description"] for row in csv.DictReader((data / "food.csv").open()) if row["fdc_id"] in wanted}
    assert wanted == set(known), wanted - set(known)
    values: dict[str, dict[str, float]] = {fdc: {} for fdc in wanted}
    for row in csv.DictReader((data / "food_nutrient.csv").open()):
        if row["fdc_id"] in wanted and row["nutrient_id"] in NUTRIENTS:
            values[row["fdc_id"]][NUTRIENTS[row["nutrient_id"]]] = float(row["amount"])

    lines = [
        "// Written by tool/foods/make_foods.py from USDA FoodData Central, SR Legacy",
        "// (public domain). Don't edit: change tool/foods/foods.csv and run it.",
        "",
        "import '../models/food.dart';",
        "import 'macros.dart';",
        "",
        "/// The common foods that come with the app, per 100 g.",
        "const foodCatalog = <Food>[",
    ]
    for food in foods:
        v = values[food["fdc"]]
        carbs = max(0.0, v["carbs"] - v.get("fibre", 0.0))
        piece = f", piece: {food['piece']}" if food["piece"] else ""
        lines += [
            f"  // {known[food['fdc']]}",
            "  Food(",
            f"    key: '{food['key']}',",
            "    per: Macros(",
            f"      kcal: {number(v['kcal'])},",
            f"      protein: {number(v['protein'])},",
            f"      carbs: {number(carbs)},",
            f"      fat: {number(v['fat'])},",
            *([f"      fiber: {fibre},"] if (fibre := number(v.get("fibre", 0.0))) != "0" else []),
            "    ),",
            f"    usual: {food['usual']}{piece},",
            "  ),",
        ]
        print(f"{food['key']:20} {v['kcal']:5.0f} {v['protein']:5.1f} {carbs:5.1f} {v['fat']:5.1f}  {food['en']}  <-  {known[food['fdc']]}")
    lines += ["];", ""]
    (ROOT / "lib/food/food_catalog.dart").write_text("\n".join(lines), encoding="utf-8")

    for language in ("en", "it"):
        path = ROOT / f"lib/l10n/app_{language}.arb"
        # One string, not an ICU select: that builds all its cases on every call.
        names = "|".join(f"{food['key']}={food[language]}" for food in foods)
        assert names.count("=") == len(foods) == names.count("|") + 1
        text, count = re.subn(
            r'^  "foodNames": ".*"(,?)$',
            lambda match: f'  "foodNames": "{names}"{match[1]}',
            path.read_text(encoding="utf-8"),
            flags=re.MULTILINE,
        )
        assert count == 1, f'{path} needs a "foodNames" line'
        path.write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main()
