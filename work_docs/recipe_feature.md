# Apollo — Recipe Feature Specification
> Full spec extracted from brainstorm session. All design decisions recorded with rationale.
> Last updated: April 2026

---

## Overview

The recipe feature transforms Apollo from a calorie tracker into a **personal calorie-aware cookbook**. Instead of re-logging repeated meals from scratch each time, users build a library of recipes once and log from that library in seconds — with intelligent scaling and eventually optimizer-assisted meal suggestions.

**Design philosophy:** Amortize logging effort. Pay the data-entry tax once when you have time, then every subsequent log of that meal is near-free.

**Secondary value:** Reduces decision fatigue. The app becomes the answer to "what should I eat?" within a calorie budget.

---

## Phases

| Phase | Goal | Complexity |
|-------|------|------------|
| 1 | Core cookbook CRUD + scale + log | Medium |
| 2 | Intelligent recipe surfacing | Low (depends on P1) |
| 3 | "Close my day" LP optimizer | High (depends on P1 + Goal Gap) |

---

## Phase 1: Core Cookbook

### Entry Point

- A **Recipes button** in the top area of `ProfileView` (alongside existing navigation buttons).
- Tapping opens `RecipesView` as a sheet or full-screen navigation push.

---

### RecipesView (Browse)

- List of all saved recipes.
- Search bar at the top (filter by name, case-insensitive).
- Sort: alphabetical or by last used date (toggle).
- Each row shows:
  - Recipe name
  - Base calorie total (at full base serving)
  - Macro summary badge: `P • C • F` in grams at base
- "New Recipe" button (top-right navigation bar button).
- Empty state: prompt to add first recipe or import via CSV.

---

### RecipeDetailView (View + Edit)

- Header: recipe name + description.
- Ingredient list: each row shows name, base amount + unit, kcal, P/C/F.
- Anchor ingredient marked visually (e.g., a small star or "anchor" label).
- Summary footer card:
  - Total calories at base
  - Total protein, carbs, fat at base
- Edit button (top-right) → enters in-place edit mode for all fields.
- Delete recipe option (destructive, with confirmation).
- **Primary CTA: "Use Recipe" button** → navigates to `ScaleAndLogView`.

---

### ScaleAndLogView (Scale + Log Flow)

Two input modes (user toggles between them):

**Mode A — Target Calories:**
- Number input: "Target calories" (e.g., 500 kcal)
- Scale factor is calculated automatically: `scaleFactor = targetCalories / baseCalories`

**Mode B — Scale Multiplier:**
- Slider or stepper: 0.25x to 3.0x in 0.25 increments (or numeric input)
- Resulting calories shown in real time

**Shared display:**
- Scaled ingredient list: each ingredient shows new amount (rounded to 1 decimal).
- Macro totals at selected scale: calories, protein, carbs, fat prominently displayed.
- Optional: user can set a health score (1–10) before logging.

**"Add to Today" button:**
Creates a new `CalorieEntry` with:
- `food` = recipe name
- `calories` = scaled calorie total (rounded to nearest integer)
- `protein` = scaled protein total
- `carbs` = scaled carbs total
- `fat` = scaled fat total
- `healthScore` = user-set value (optional)
- `date` = today
- `time` = current time (formatted as "h:mm a")

Also updates `lastUsedDate` on the `Recipe` object.

After logging: dismiss all sheets → return to `TrackerView` with new entry visible.

---

### CreateRecipeView (Add New Recipe)

**Recipe-level fields:**
- Name (String, required)
- Description (String, optional — freeform "how to make" notes)

**Ingredient list** (dynamic, add/remove rows):

| Field | Type | Notes |
|-------|------|-------|
| Name | String | Required |
| Base amount | Double | Required |
| Unit | Picker | g / ml / tsp / tbsp / piece |
| Calories per 100g | Double | Required |
| Protein per 100g | Double | Required |
| Carbs per 100g | Double | Required |
| Fat per 100g | Double | Required |
| Is anchor? | Toggle | Exactly one per recipe |
| Range min % | Double | Default 50. Optimizer lower bound. |
| Range max % | Double | Default 150. Optimizer upper bound. |

**Live preview** updates as user enters values:
- Running total: kcal, protein, carbs, fat across all ingredients at base.

**Validation rules (enforced on Save):**
- At least 1 ingredient
- Exactly 1 ingredient has `isAnchor = true`
- Name is non-empty
- `baseAmount > 0`, `caloriesPer100g ≥ 0` on all ingredients
- `rangeMinPct ≥ 0`, `rangeMaxPct > rangeMinPct`

---

## Data Model

### `Recipe` (SwiftData `@Model`)

```swift
@Model
class Recipe {
    var id: UUID
    var name: String
    var recipeDescription: String   // named 'recipeDescription' to avoid 'description' keyword conflict
    var createdAt: Date
    var lastUsedDate: Date?
    @Relationship(deleteRule: .cascade) var ingredients: [RecipeIngredient]
}
```

### `RecipeIngredient` (SwiftData `@Model`)

```swift
@Model
class RecipeIngredient {
    var id: UUID
    var name: String
    var baseAmount: Double           // in the ingredient's unit
    var unit: String                 // "g", "ml", "tsp", "tbsp", "piece"
    var caloriesPer100g: Double
    var proteinPer100g: Double
    var carbsPer100g: Double
    var fatPer100g: Double
    var isAnchor: Bool               // exactly one true per recipe
    var rangeMinPct: Double          // optimizer lower bound, e.g. 50 = 50% of base
    var rangeMaxPct: Double          // optimizer upper bound, e.g. 150 = 150% of base
    var recipe: Recipe?              // back-reference
}
```

**Computed properties (not stored, added as extensions):**

```swift
extension RecipeIngredient {
    var caloriesAtBase: Double { (baseAmount / 100.0) * caloriesPer100g }
    var proteinAtBase: Double  { (baseAmount / 100.0) * proteinPer100g }
    var carbsAtBase: Double    { (baseAmount / 100.0) * carbsPer100g }
    var fatAtBase: Double      { (baseAmount / 100.0) * fatPer100g }
}

extension Recipe {
    var totalCalories: Double { ingredients.reduce(0) { $0 + $1.caloriesAtBase } }
    var totalProtein: Double  { ingredients.reduce(0) { $0 + $1.proteinAtBase } }
    var totalCarbs: Double    { ingredients.reduce(0) { $0 + $1.carbsAtBase } }
    var totalFat: Double      { ingredients.reduce(0) { $0 + $1.fatAtBase } }
    
    func scaleFactor(for targetCalories: Double) -> Double {
        guard totalCalories > 0 else { return 1.0 }
        return targetCalories / totalCalories
    }
}
```

**Registration:** Both `Recipe` and `RecipeIngredient` must be added to the `ModelContainer` schema in `apolloApp.swift`.

---

## Scaling Logic

All scaling is **linear and uniform** — the same scale factor applies to every ingredient identically.

```swift
scaleFactor = targetCalories / recipe.totalCalories

scaledAmount(ingredient) = ingredient.baseAmount * scaleFactor
scaledCalories(ingredient) = ingredient.caloriesAtBase * scaleFactor
scaledProtein(ingredient) = ingredient.proteinAtBase * scaleFactor
// etc.
```

**Design decision — no fixed ingredients:** Everything scales linearly, including spices and salt. The "fixed ingredients" model (where salt/cumin stay constant) was considered and explicitly rejected during brainstorming. Linear scaling is simpler, correct enough, and avoids a confusing UX distinction.

---

## CSV Import Schema

Recipes can be bulk-imported via two CSV files. This is the primary data-population path — user describes their recipes to an AI (Claude), the AI generates the CSVs with nutritional data pre-populated, and the user imports them.

### File 1: `recipes.csv`
```
id,name,description
R001,Palak Paneer,Creamy spinach curry with paneer
R002,Arrabbiata Pasta,Spicy tomato pasta sauce
```

### File 2: `ingredients.csv`
```
id,recipe_id,name,base_amount,unit,calories_per_100g,protein_per_100g,carbs_per_100g,fat_per_100g,is_anchor,range_min_pct,range_max_pct
I001,R001,paneer,150,g,265,18.3,1.2,20.8,true,50,150
I002,R001,spinach,200,g,23,2.9,3.6,0.4,false,70,130
I003,R001,onion,80,g,40,1.1,9.3,0.1,false,60,140
I004,R001,tomato,100,g,18,0.9,3.9,0.2,false,70,130
I005,R001,cream,30,g,345,2.1,2.8,36.0,false,30,100
I006,R001,ghee,10,g,900,0.0,0.0,100.0,false,50,120
I007,R001,garlic,8,g,149,6.4,33.1,0.5,false,70,130
I008,R001,ginger,5,g,80,1.8,17.8,0.7,false,70,130
I009,R001,cumin seeds,3,g,375,17.8,44.2,22.3,false,60,140
I010,R001,garam masala,2,g,351,12.7,50.4,14.6,false,50,150
I011,R002,penne pasta,80,g,371,13.0,72.2,1.5,true,60,150
I012,R002,canned tomatoes,200,g,24,1.1,4.5,0.2,false,70,140
I013,R002,olive oil,15,g,884,0.0,0.0,100.0,false,40,100
I014,R002,garlic,12,g,149,6.4,33.1,0.5,false,70,130
I015,R002,red chilli flakes,2,g,314,12.0,56.6,17.3,false,30,150
I016,R002,onion,60,g,40,1.1,9.3,0.1,false,60,140
I017,R002,fresh basil,5,g,23,3.1,2.7,0.6,false,50,200
I018,R002,parmesan,20,g,431,38.5,3.2,28.6,false,0,150
```

**Import validation rules:**
- Each `recipe_id` in ingredients.csv must exist in recipes.csv.
- Exactly one ingredient per `recipe_id` must have `is_anchor = true`. Reject recipe if 0 or 2+.
- `range_min_pct = 0` means the ingredient is optional (can be fully removed by optimizer). No separate `is_optional` column.
- All macro values are **per 100g** (standard nutritional labeling format).
- Import is idempotent by recipe name — if a recipe with the same name already exists, prompt the user to skip or overwrite.

**Import UI:** Reuse the existing CSV import UX pattern from `CSVImportView.swift`. Import requires selecting both files (recipes + ingredients) as a two-step flow.

---

## Phase 2: Intelligent Recipe Surfacing

**Trigger:** When user opens `RecipesView`.

**Logic:**
1. Query all recipes sorted by `lastUsedDate` ascending (oldest used first, `nil` dates treated as oldest).
2. Surface top 3 recipes not used in the last 7 days in a "Suggestions" section.
3. If Goal Gap feature is live: surface 1–2 recipes that, when scaled to `remainingCaloriesToday`, best match the user's remaining macro targets (lowest macro gap distance).

**UI:** Horizontal scroll row labeled "Suggestions" shown above the full recipe list. Each card shows recipe name + reason ("Haven't used in 2 weeks" / "Fits your 450 kcal gap").

**No new data model needed** — uses `lastUsedDate` from Phase 1 and a `CalorieEntry` @Query for today.

---

## Phase 3: "Close My Day" Optimizer

### Overview
Linear programming optimizer that finds the optimal recipe(s) + scale factor(s) to hit a remaining calorie budget while maximizing protein (or another macro objective).

### Entry Point
- **"Close My Day" button** in `TrackerView` (Log tab) — visible only when remaining calories > 0.
- Opens `CloseMyDayView` with pre-populated query based on today's remaining budget and macro gaps.

### Query Interface (Target-Based)

User specifies:
| Field | Type | Behavior |
|-------|------|----------|
| Target calories | Double | Hard constraint — must hit within tolerance |
| Target protein | Double (optional) | Soft target — maximize toward this |
| Max fat | Double (optional) | Hard ceiling — do not exceed |
| Max carbs | Double (optional) | Hard ceiling — do not exceed |
| Calorie tolerance | Double | ±kcal wiggle room, default ±20 |
| Mode | Enum | "Best Single Recipe" or "Best Combination" |

### Mode 1: Best Single Recipe (Phase 3 implementation)
- For each recipe, calculate its protein-per-kcal ratio at base.
- Filter to recipes that can be scaled to `targetCalories` within their `rangeMinPct`/`rangeMaxPct` bounds on the anchor ingredient.
- Rank by protein-per-kcal. Show top 3.
- No LP needed — this is a simple sort + filter.

### Mode 2: Combination (N recipes) — LP (Phase 3+ / Phase 4)

LP problem formulation:
- **Decision variables:** scale factor per ingredient across N selected recipes
- **Objective:** maximize total protein
- **Hard constraints:**
  - Total calories = target ± tolerance
  - Total fat ≤ max_fat (if set)
  - Total carbs ≤ max_carbs (if set)
- **Bounds per ingredient:** `[baseAmount × rangeMinPct/100, baseAmount × rangeMaxPct/100]`
- **Anchor coupling:** within each recipe, all ingredients scale together by the anchor's scale factor first (Step 1), then each can be independently nudged within their range (Step 2).

### Two-Step Optimization Logic

**Step 1 — Anchor drives base scale:**
Optimizer picks one scale factor for the anchor. All ingredients follow proportionally. This establishes a coherent, realistic version of the dish at some size.

**Step 2 — Fine-tune within ranges:**
Each ingredient can be independently nudged within its range — expressed as a `%` of the post-Step-1 amount (not the original base). This keeps wiggle room proportional at any dish size.

**Why post-step-1 ranges?**  
If ranges were relative to the original base amount, they'd become proportionally tiny at large scale factors (e.g., a 3x scale makes ±30% around the 200g original base = [140g, 260g], but the ingredient is now at 600g — the optimizer has no room to work). Post-step-1 relative ranges scale correctly.

### Output Display
- Top result (or top 3 in single-recipe mode).
- For each result: recipe name, scaled ingredient amounts, total macros.
- "Log This Meal" button → same flow as ScaleAndLogView "Add to Today."

### Implementation Note for Mode 2
Swift has no native LP solver. Recommended approach:
- **Phase 3:** Implement Mode 1 only (ranked heuristic). Fully functional, no LP library needed.
- **Phase 4:** Add Mode 2. Options: implement Simplex from scratch using `swift-numerics`, bridge to HiGHS via C interop, or call a local Swift executable.

---

## Key Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| Scaling model | Full linear uniform scaling | Simplest correct model |
| Fixed ingredients | None — spices/salt scale linearly too | "Fixed ingredient" concept was explored and rejected as overcomplicated |
| Anchor | One anchor per recipe; all others scale with it | Simpler than multi-anchor subgroups; extensible later |
| Range expression | % of post-Step-1 amount | % of original base breaks at extreme scale factors |
| Query interface | Target-based (calories + macro floors/ceilings) | More intuitive than weighted-objective for daily use |
| Optimizer modes | Single recipe (ranker) + combination (LP) | Cleanly separated; Mode 1 ships fast |
| Ingredient coupling | Not in Phase 1 | A→B→C dependency graph deferred; linear scaling covers 95% of real recipes |
| Data entry path | CSV generated by AI, imported by user | Eliminates complex manual range-entry UX |
| Recipe nesting | Not implemented | Out of scope |
| Meal templates | Not implemented | Covered by existing swipe-left "repeat to today" |

---

## What Is Explicitly Out of Scope

- **Meal templates** — covered by the existing swipe-left "Add to Today" in History
- **Recipe nesting** — a recipe containing another recipe
- **Ingredient coupling graph** — spinach following paneer's scale, not the anchor — deferred
- **Explicit `is_optional` boolean** — `range_min_pct = 0` serves the same purpose
- **External nutrition database** — all macros entered manually per ingredient (no API dependency)
- **Baking recipes** — complex fixed-ratio dependencies; out of scope for a fitness tracker
- **Weighted multi-objective query** (maximize protein, minimize fat, with weights) — simpler target-based interface chosen instead
