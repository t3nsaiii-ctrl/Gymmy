# tools/

Helper scripts used to create data and art; not part of the app build.

- `program_data/extract.py` + `build_json.py`: extract the Get Lean tables from the PDF (pdfplumber) into `assets/get_lean.json`.
- `program_data/build_ascension.py`: the Ascension plan, typed in from the PDF, generates `assets/ascension.json`. Edit here when phase 3–4 sets/reps arrive.
- `icons/`: icon generators (current set: `bigger_art.py` → `current_icon_D1_big.svg`, all `assets/icon` PNGs; then `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`) (SVG → PNG with `rsvg-convert`) and `current_icon_D1.svg` (the app icon source). `glyph_G.txt` is the Barlow Condensed Bold "G" outline.

Paths inside the scripts point to the original build sandbox (`/home/claude/...`); change them before running.

- `afcd/build_foods_au.py`: merges FSANZ AUSNUT 2023 (food details, nutrient profiles, food measures) and the Australian Food Composition Database Release 3 (nutrient profiles) into `assets/foods_au.json`: kcal from kJ with fibre, protein, available carbs, fat; drinks per 100 mL; portions from the measures file. Sources: foodstandards.gov.au AUSNUT and AFCD data files.
