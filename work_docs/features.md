# Apollo — Feature Specifications
> Extracted from brainstorm session. Actionable specs ready for implementation.
> Last updated: April 2026

---

## 1. Favorites / Recents Quick-Add

**Problem:** Adding a new meal is tedious — every new food requires manually typing name, calories, and macros.

**Status:** Repeat-to-today for existing entries already exists (swipe-left in History). This feature targets *net-new* first-time entries that are repeated often.

**Spec:**
- A "Recents" section at the top of the Add Entry form (`EntryFormView`) showing the last 5–10 distinct meals logged (deduplicated by food name).
- Tapping a recent meal pre-fills the entire form (food name, calories, protein, carbs, fat, health score).
- User can adjust values before saving — it is not a one-tap add.
- Persistence: Derived from `CalorieEntry` history — no new data model needed.
- UI placement: Above the manual entry form fields, collapsible section with "Recents" header.

**Out of scope:** Explicit "favorites" pinning (can be added later).

---

## 2. Trending Analytics (Week / Month View)

**Problem:** Current analytics shows a single day's breakdown. No way to see if protein is trending up or down, or which days of the week are consistently over-budget.

**Spec:**
- New section in `AnalyticsView` (or a new tab within Analytics) showing 7-day and 30-day macro trends.
- Line chart: Daily protein, carbs, fat over rolling window — using Swift Charts (already used in app).
- Highlight stat: "You've hit your protein target X of the last 7 days."
- Calendar heatmap on week view: color-coded by day score (green = high score, red = low).
- Data source: Query `CalorieEntry` via SwiftData — no new model needed.
- Timeframe toggle: 7 days / 30 days / 90 days.

**Key charts to add:**
- Protein / carbs / fat trend lines per day
- Health score trend line
- Budget adherence bar (days over/under in the window)

---

## 3. Goal Gap View

**Problem:** App tells you what you ate, not what you're missing. No actionable feedback on hitting macro goals.

**Spec:**
- Daily summary widget on `TrackerView` (Log tab) showing gaps vs. daily targets.
- Display: "You need Xg more protein to hit your daily goal" or "You've hit your fat ceiling."
- Requires user to set per-macro daily targets in `SettingsView` — new `@AppStorage` fields.
- New settings section: "Macro Targets" with optional fields (user can leave any blank).
- When a target is set, the Log tab shows: today's macro vs. target, color-coded:
  - Green = on track
  - Orange = falling short
  - Red = exceeded
- The gap numbers are also surfaced in Analytics → Goal Gap sub-view for historical days.

**Data model changes:** No new SwiftData model. New `@AppStorage` keys:
- `dailyProteinTarget` (`Double`, 0 = disabled)
- `dailyFatCeiling` (`Double`, 0 = disabled)
- `dailyCarbTarget` (`Double`, 0 = disabled)

---

## 4. Flexible Streaks

**Problem:** One missed day breaks the streak, creating an anxiety spiral and potentially making users abandon the app after a miss.

**Spec:**
- Add a "Flex Passes" concept: up to 1 missed day per rolling 7-day window is forgiven.
- Streak display shows standard streak count but adds a small badge: "1 flex pass used this week" or "1 flex pass available."
- Longest streak calculation is unchanged — still uses strict rules for integrity.
- New setting in `SettingsView`: toggle "Flexible Streaks" on/off (default: off, opt-in).
- Streak logic lives in `WidgetDataStore.swift` — modification needed there and in `StreaksView`.

---

## 5. Milestone Badges

**Problem:** Streaks alone are the only gamification. No recognition for nutrition-specific achievements.

**Spec:**
- Badge system with defined milestone events:
  - **"Week Warrior"** — Logged 7 consecutive days
  - **"Protein King"** — Hit protein target 5 days in a row (requires Goal Gap feature)
  - **"Budget Master"** — Stayed under calorie budget 7 days in a row
  - **"Iron Discipline"** — 30-day streak
  - **"Centurion"** — 100 total logged days
  - **"Clean Eater"** — Average day score ≥ 8.0 for 7 consecutive days (uses existing `healthScore`)
- Badges displayed in `ProfileView` — a new horizontal scroll row of earned badges.
- Badge data stored in `@AppStorage` as a JSON-encoded array of earned badge IDs + dates earned.
- No new SwiftData model needed.
- Badges are evaluated lazily on app launch and on every entry save — no background processing.

---

## 6. Recipe Feature (Phase 1 — Core Cookbook)

> See `recipe_feature.md` for the full detailed specification including data schema, scaling logic, CSV import format, and all design decisions.

**Phase 1 deliverable: A personal calorie-aware cookbook integrated into the app.**

**Entry point:** Recipes button in `ProfileView` (top area alongside existing nav) → opens `RecipesView`.

**Core flows:**
1. **Browse:** List of all saved recipes, searchable by name, sorted alphabetically or by last used.
2. **Create:** Form to add a new recipe with name, description, and ingredients (name, base amount, unit, macros per 100g, anchor flag, range min/max %).
3. **View / Edit:** Full recipe card showing all ingredients with calculated totals; full edit mode.
4. **Scale & Log:** User inputs target calories → app scales all ingredients linearly → user confirms → creates a `CalorieEntry` for today.

**New SwiftData models:** `Recipe` and `RecipeIngredient` — see `recipe_feature.md`.

**CSV Import:** Recipes can be bulk-imported via two CSV files (recipes.csv + ingredients.csv). This enables AI-generated recipe data to be imported without manual data entry.

---

## 7. Recipe Feature (Phase 2 — Intelligent Surfacing)

> Depends on Phase 1.

**Spec:**
- Track `lastUsedDate` per `Recipe` (updated whenever a recipe is logged as an entry).
- In `RecipesView`, show a "Suggestions" horizontal scroll row above the full list:
  - Recipes not used in the last 7 days (variety surfacing).
  - Recipes that, when scaled to fit remaining calories today, best match remaining macro gaps (requires Goal Gap feature).
- Each suggestion shows reason: "Haven't used in 2 weeks" or "Fits your remaining 450 kcal."

---

## 8. Recipe Feature (Phase 3 — Close the Day Optimizer)

> Depends on Phase 1 + Goal Gap feature. See `recipe_feature.md` for full optimizer spec.

**Spec:**
- "Close My Day" button in `TrackerView` (Log tab) — visible when remaining calories > 0.
- Input: today's remaining calorie budget + macro gaps (auto-populated from Goal Gap).
- Output: The best recipe + scale, or combination of recipes, that minimizes the gap to daily goals.
- Two modes: "Best Single Recipe" (ranked list) and "Best Combination" (LP solver, user picks N).
- The optimizer math uses Linear Programming.

---

## 9. Embedded AI Logging (Future / Optional)

> Low priority. Discussed but not committed.

**Potential spec:**
- A "Describe your meal" text field on the Log screen — user types or pastes a description.
- App calls an AI API (Anthropic or OpenAI), parses response into pre-filled entry form.
- Alternative: share sheet extension so text/image from any app can be shared directly into Apollo.
- Defer until Recipe Phases 1–3 are complete.

---

## Implementation Priority Order

| Priority | Feature | Depends On |
|----------|---------|------------|
| 1 | Recipe Feature — Phase 1 (Cookbook) | — |
| 2 | Goal Gap View + Macro Targets Setting | — |
| 3 | Favorites / Recents Quick-Add | — |
| 4 | Trending Analytics | — |
| 5 | Recipe Feature — Phase 2 (Surfacing) | Recipe P1 + Goal Gap |
| 6 | Flexible Streaks | — |
| 7 | Milestone Badges | Goal Gap (optional) |
| 8 | Recipe Feature — Phase 3 (Optimizer) | Recipe P1 + Goal Gap |
| 9 | Embedded AI Logging | Deferred |

---

## Files to Modify per Feature

| Feature | Files Affected |
|---------|---------------|
| Recents Quick-Add | `Views/Tracker/EntryFormView.swift` |
| Trending Analytics | `Views/Analytics/AnalyticsView.swift` + new `TrendingAnalyticsView.swift` |
| Goal Gap | `Views/Settings/SettingsView.swift`, `Views/Tracker/TrackerView.swift` |
| Flexible Streaks | `Utilities/WidgetDataStore.swift`, `Views/Streaks/StreaksView.swift`, `Views/Settings/SettingsView.swift` |
| Milestone Badges | `Views/Profile/ProfileView.swift` + new `BadgesView.swift` |
| Recipe Phase 1 | New: `Models/Recipe.swift`, `Models/RecipeIngredient.swift`, `Views/Recipes/` folder with 4 views; modified: `apolloApp.swift`, `Views/Profile/ProfileView.swift` |
