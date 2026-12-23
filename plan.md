# Full Code Audit & Fix Plan

Scope: all files in `source/` and `resources/` **except** the previously reviewed working-tree changes in `source/utils/field_utils.mc` and `source/menu/numberpicker/NumericInputView.mc` (note: range-separator bugs originating in `DataFieldSettingsMenu.mc` labels are included below because the fix is in the caller).

No source files have been modified. Fixes are ordered by severity and written with minimal, root-cause changes in mind.

---

## P1 — Runtime Crashes & Wrong Calculations

### 1. `Progress.mc`: `%` on a `Float` crashes time-elapsed nutrition alerts
- **Where:** `source/Progress.mc` L173–177, L502–505
- **Bug:** `getValueForField(info, FTMinutesElapsed)` returns `elapsedTime / 60000.0` (a `Float`). `getProgressForField()` casts it `as Number` (compile-time only in Monkey C) and runs `elapsedTime % timeWindow`. Modulo on a `Float` throws at runtime whenever `FTMinutesElapsed` is displayed and `alert_timeelapsed_window > 0`.
- **Fix:** Convert with `.toNumber()` before `%` (e.g., `var elapsedTime = (getValueForField(info, fieldType) as Numeric).toNumber();`).

### 2. `GoalsApp.mc`: Wrong default type for `power_per_seconds`
- **Where:** `source/GoalsApp.mc` L183–185
- **Bug:** `$.getStorageValue("power_per_seconds", $.gPowerPerSec) as Number` passes the `PowerPerSec` object instance as the fallback instead of an integer. If the key is missing, `$.gPowerPerSec.setPowerPerSec(powerPerSeconds)` crashes on `value < 1`.
- **Fix:** Pass `3` as the default value.

### 3. `DataFieldSettingsMenu.mc`: Six numeric settings use `-` instead of `~`
- **Where:** `source/menu/DataFieldSettingsMenu.mc`
  - L78: `"HSP breakpoint|0-255.0(HSP)"`
  - L100: `"Focus field count|0-10"`
  - L110: `"Focus start at ratio|0.0-5.0"`
  - L146: `"Suffer factor|0.5-2.0"`
  - L301: `"Heart rate zone|1.0-5.0"`
  - L310: `"Average heart rate zone|1.0-5.0"`
- **Bug:** `parseLabelToOptions()` splits ranges on `~` and treats `-` as "enable minus key". Using `-` turns on the `-` button for non-negative fields and leaves `hasMaxValue == false` (no upper bound enforced).
- **Fix:** Replace `-` with `~` in all six labels.

### 4. `NormPowerEngine.mc`: Normalized Power accumulates `0W` while paused
- **Where:** `source/GoalsView.mc` L180–183, `source/NormPowerEngine.mc` L17–51
- **Bug:** `mNormPowerEngine.compute(power)` runs every second even when `mPaused == true`. Paused stops feed `0` into the 30s buffer, `mSumPowerToFourth`, and `mTotalNPSamples`, steadily lowering NP, IF, and TSS.
- **Fix:** Only call `mNormPowerEngine.compute(power)` when `info.timerState == Activity.TIMER_STATE_ON` (reuse `PowerPerSec.activityOn` or check `!mPaused`).

### 5. `Progress.mc`: TSS uses `elapsedTime` instead of `timerTime`
- **Where:** `source/Progress.mc` L510–514
- **Bug:** `getValueForField(info, FTTrainingStressScore)` passes `:elapsedTime` (includes pauses) to `getTrainingStressScore(timerTime)`, inflating TSS during stops.
- **Fix:** Pass `:timerTime`.

### 6. `GoalsView.mc`: Duplicate `case FTAverageHeartRateZone:` in `getFieldLabelWide()`
- **Where:** `source/GoalsView.mc` L2725 and L2743
- **Bug:** The first case (`"AVG HEART RATE ZONE"`) shadows the second case (`"AVG HEARTRATEZONE " + $.gTargetAverageHeartRateZone.format("%0.1f")`).
- **Fix:** Remove the duplicate case (keep whichever label format you want).

### 7. `GoalsView.mc`: `drawVerticalProgressBar()` divider skip condition is inverted
- **Where:** `source/GoalsView.mc` L1954
- **Bug:** `dividerY - y` is distance from the **top**, while `fillHeight` is distance from the **bottom**. The divider disappears at the mirror fill height (e.g., 20% for an 80% divider) instead of at the divider line.
- **Fix:** Change condition to `if (y + h - fillHeight != dividerY)`.

### 8. `GoalsView.mc`: `drawSingleBubble()` swaps `maxWidth` and `maxHeight` and measures units
- **Where:** `source/GoalsView.mc` L1277–1284
- **Bug:** `$.getMatchingFont(dc, mFontsNumbers, bubbleHeight - 4 - labelHeight - unitHeight, bubbleWidth - 4, valueText)` passes the reduced height as `maxWidth` and full `valueText` (with units) even though bubbles stack `valueOnly` and `units` vertically.
- **Fix:** Pass `(dc, mFontsNumbers, bubbleWidth - 4, bubbleHeight - 4 - labelHeight - unitHeight, valueOnly)`.

### 9. `GoalsView.mc`: `drawHorizontalProgressBar()` hides values whenever labels are off
- **Where:** `source/GoalsView.mc` L2150–2220
- **Bug:** `if (showValues)` is nested inside `if (showLabel)`, so disabling labels (or having a focus field with labels off) suppresses all value rendering.
- **Fix:** Move `if (showValues)` outside `if (showLabel)`.

### 10. `Presets.mc`: Off-by-one skips `"Short and fast"` when clearing preset labels
- **Where:** `source/menu/DataFieldSettingsMenu.mc` L177–186, `source/menu/Presets.mc` L512
- **Bug:** `presetsIdx` is incremented to `8` (the last item's 0-based index, 9 items total). The loop `for (var i = 0; i < _maxMenuItemIdx; i++)` stops at `7`, so `"Short and fast"` never clears `" - applied!"`.
- **Fix:** Increment `presetsIdx` once more (or pass `_parentMenu` item count / loop `i <= _maxMenuItemIdx`).

### 11. `HeartRate.mc`: `getUserMaxHeartRate()` reads Zone 4 max instead of Zone 5 max
- **Where:** `source/HeartRate.mc` L139–146
- **Bug:** Garmin's 6-element zone array is `[Z1_min, Z1_max, Z2_max, Z3_max, Z4_max, Z5_max]`. Index `4` is Z4 max, not Max HR (index `5`). Also currently uncalled (see Dead Code), and `userProfile.birthYear` lacks a null/`has :birthYear` check.
- **Fix:** Delete if unused; otherwise check `size() >= 6`, read `mHeartRateZones[5]`, and guard `userProfile`.

---

## P2 — Logic & Edge-Case Bugs

### 12. `Progress.mc`: Nutrition alerts only fire when the bar is visible
- **Where:** `source/Progress.mc` L61–89, L172–206
- **Bug:** Alert state updates and `triggerNutritionAlert()` live inside `getProgressForField()`, which only runs for fields assigned to the active layout. Switching pages silently disables calorie/time alerts. Also:
  - When `alert_calories_window` is `21..59`, `currentRemainder < 50` overlaps `>= window - 10`, causing unstable lock resets.
  - When `alert_timeelapsed_window` is `1..2`, `window - 2 <= 0`, alerting continuously.
- **Fix:** Move alert checks into `Progress.updateProgressFieldValues(info)` (runs once/sec regardless of layout) and guard reset thresholds relative to window size.

### 13. `Progress.mc`: Calorie/time alert active check doesn't clear on wrap or stop
- **Where:** `source/Progress.mc` L530–555
- **Bug:** Low impact, but `mAlert*Active` stays `true` until the next window reset even after `gAlertDisplayTimeMillisec` expires (relies on elapsed subtraction every second).

### 14. `GoalsView.mc`: Focus field logic can match `FTUnknown` (`0`)
- **Where:** `source/GoalsView.mc` L322–374
- **Bug:** `updateFocusFields()` fills unfilled slots with `0` and sorts all 10 slots including unassigned `0`s; `isFocusField(0)` returns `true`. If `focus_field_start_at <= 0.0`, empty slots can take focus slots.
- **Fix:** Guard `if (fieldType == FTUnknown) { return false; }` in `isFocusField()` and skip `mProgressFields[i] == FTUnknown` in `updateFocusFields()`.

### 15. `GoalsView.mc`: `truncateDecimals()` wipes out whole numbers
- **Where:** `source/GoalsView.mc` L909–929
- **Bug:** If an integer value like `"250"` is slightly wider than `maxWidth`, `find(".") == null` returns `""` instead of keeping/shrinking the value.
- **Fix:** Return `truncatedText` or pick a smaller font in `getMatchingFont()`.

### 16. `GoalsView.mc`: Proportional grid can compute negative segment width/height
- **Where:** `source/GoalsView.mc` L615–668, L694–697
- **Bug:** When `count * minWidth > width` (e.g., narrow small field with many active bars), `remainingWidth - (count - 1 - i) * minWidth` becomes negative. `fillRectangle(sx + 1, sy + 1, sw - 2, sh - 2)` also assumes `sw >= 2 && sh >= 2`.
- **Fix:** Clamp `allocatedWidth`/`allocatedHeight` to `>= 0` (or cap `minWidth`/`minHeight` to `width / count`) and guard `sw > 2 && sh > 2` before `fillRectangle`.

### 17. `GoalsView.mc`: `drawVerticalProgressBar()` ignores `mFieldShowValues`
- **Where:** `source/GoalsView.mc` L2002–2065
- **Bug:** Only labels / `"EAT"` are drawn; values are never rendered in vertical layout.
- **Fix:** Either render values when enabled or document that vertical layout is label-only.

### 18. `GoalsView.mc`: `drawBubbleLayout()` ignores `x` and `y` offsets
- **Where:** `source/GoalsView.mc` L1012–1190
- **Bug:** Accepts `(dc, x, y, w, h)` and never applies `x`/`y` (called with `1, 1`, so shifted 1px).
- **Fix:** Offset bubble bounds/drawing by `x, y` or drop unused params.

### 19. `GoalsView.mc` + `utils.mc`: Unclamped `progress` can pass negative RGB to `createColor()`
- **Where:** `source/GoalsView.mc` L1557–1840, `source/utils/utils.mc` L23–45
- **Bug:** If `progress < 0.0f`, `factor = progress / 0.5f` is negative and `transitionFromTo()` passes negative channels to `Graphics.createColor()`.
- **Fix:** Clamp `progress < 0.0f` to `0.0f` in `getDynamicColor()` (and clamp RGB channels to `[0, 255]` in `transitionFromTo()`).

### 20. `GoalsView.mc`: Demo mode discrepancies & missing reset
- **Where:** `source/GoalsView.mc` L272–284, L2220
- **Bug:**
  - `drawHorizontalProgressBar()` does not check `mDemoMode`, showing real `0` values instead of demo `%` (unlike `drawProportionalGrid` and `drawBubbleLayout`).
  - `SimulateProgress()` replaces `mProgressRatios` with a new array every tick instead of mutating in place.
- **Fix:** Handle `mDemoMode` via a shared helper used by all layouts, and update `mProgressRatios[i]` in place.

### 21. `GoalsView.mc`: Inconsistent HR zone formatting in `getFieldLabel()`
- **Where:** `source/GoalsView.mc` L2672–2681
- **Bug:** `FTHeartRateZone` formats `"%0.1f"` (`Z2.5`), while `FTAverageHeartRateZone` formats `"%d"` (`øZ2`).
- **Fix:** Use `"%0.1f"` for both (or `%d` for both if 3-char width is strict).

### 22. `HeartRate.mc`: Divide-by-zero & misleading comment
- **Where:** `source/HeartRate.mc` L69–71, L130
- **Bug:** `calculateZoneProgress()` divides by `targetBpm` without checking `targetBpm > 0`. Comment on L130 says "Index 1 means we are inside Zone 2" even though index `1` returns `1.0..2.0` (Zone 1).
- **Fix:** Guard `if (targetBpm <= 0) { return 0.0f; }` and fix the comment.

### 23. `Presets.mc`: Inconsistent `sufferFactor` math and missing `target_total_work` update
- **Where:** `source/menu/Presets.mc` L176–248, L265–284, L451
- **Bug:**
  - When `adjustedSpeed` is clamped to `45.0f`, power/calories/TSS still scale by the unclamped `sufferFactor`.
  - For fixed distance (`distanceKm > 0`), calories and TSS scale by `sufferFactor` / `sufferFactor²` without accounting for the shorter duration (`target_duration` drops inversely with speed).
  - `target_total_work` is never recalculated in `generateProfileTargetsWithSuffer()`.
  - `distanceKm == 0 && durationMinutes == 0` silently writes all-zero calculated targets.
  - `generateProfileTargets()` assigns a `Float` into parameter `distanceKm as Number`, and `Presets.mc` / `GoalsApp.mc` read `target_distance` and `target_duration` `as Number` even when presets store `Float`.
  - Leftover `System.println(targets);` at L451.
- **Fix:** Recompute `target_calories`, `target_training_stress_score`, and `target_total_work` from the final `durationHrs` and adjusted power/IF; remove `System.println(targets)`.

### 24. `DataFieldSettingsMenu.mc`: Null `id` crash & undersized fallback array
- **Where:** `source/menu/DataFieldSettingsMenu.mc` L30, L468 (`Presets.mc`), L577, L760
- **Bug:**
  - `id.toString()` in `onSelect()` crashes if `menuItem.getId()` is `null`.
  - `onSelectedField()` uses a 9-element fallback array `[0,0,0,0,0,0,0,0,0]` instead of `gShowFieldsArraySize` (`17`), silently dropping edits to indices 9–16 if storage is uninitialized.
  - `target_training_stress_score` is displayed via `getStorageFloatAsString` (L339) but stored/loaded as `Number` (`GoalsApp.mc` L264, `Presets.mc` L227).
  - `target_total_work` prompts in raw Joules (`3000000`) while `GoalsView.getFormattedValue()` displays `KJ`.
  - `GeneralMenuDelegate.onSelect()` matches labels (`"Bar"`, `"Layout"`) instead of structured IDs.
- **Fix:** Guard `id instanceof String`, use `$.ensureArraySize` (or `$.setStorageValueOrArray` directly, which already exists!), align TSS formatting with `%0d`, and consider `kJ/0.001` factor on `target_total_work`.

### 25. `utils/properties_utils.mc`: Type mismatch & silent write drops
- **Where:** `source/utils/properties_utils.mc` L23–29, L69–71, L105, L115–123
- **Bug:**
  - `idx == ""` compares `Number?` (`toNumber()`) against `String`.
  - `getStorageValue()` passes `PropertyKeyType` (not guaranteed `String`) directly to `stringRight()`.
  - `setStorageValueOrArray()` silently drops updates if the stored array is missing or shorter than `idx`.
  - `getDictionaryValue()` declares `Object?` return but casts `value as Numeric`.
- **Fix:** Check `idx == null` only, guard `key instanceof String`, and drop unused helpers (`getDictionaryValue`, etc.).

### 26. `utils/string_utils.mc`: Inverted bounds check & `stringReplace` loop hazard
- **Where:** `source/utils/string_utils.mc` L12–17, L64–68
- **Bug:**
  - `stringReplaceAtInterval()` checks `if (cursor > str.length())` instead of `if (cursor + nrOfChars > str.length())`.
  - `stringReplace()` restarts `find()` from index `0`, so replacing `"a"` with `"ab"` repeats 30 times instead of once.
- **Note:** Both functions are currently unused (prefer deleting them).

### 27. `GoalsApp.mc`: Default/storage drift
- **Where:** `source/GoalsApp.mc` L44–45 vs L276, L140–142, L298, L344
- **Bug/Drift:**
  - `alert_calories_window` initializes to `700` on reset, fallback is `300`.
  - `gAlertDisplayTimeMillisec` initializes to `10` (missing `* 1000`, though `loadUserSettings()` overwrites it).
  - Removed stamina keys `target_max_w_prime` and `show_remaining_w_prime` are still written to storage.
  - Comment at L298 says `// +5` while `gPreambleFieldCount = 7`.

---

## P3 — Performance & Maintainability (Smallest Wins)

1. **Avoid per-second `getValueForField()` duplication (`Progress.mc` L16–21, L39–227):** `GoalsView.compute()` computes all 21 fields via `updateProgressFieldValues(info)`, then `getProgressForField()` recomputes the same fields (and updates avg caches twice). Read from `mProgressFieldValues[fieldType]`.
2. **Avoid per-second array allocation in `NormPowerEngine.mc` (L25–28):** Replace `slice(1, 30)` + `Math.mean()` with a fixed 30-slot ring buffer + running sum (same pattern already in `PowerPerSec.mc`).
3. **Avoid per-character `isColorLight()` / `Math.sqrt()` (`GoalsView.mc` L2070–2265):** Cache `isColorLight(trackColor)` and `isColorLight(barColor)` outside the character loops. Better: draw full label/value twice using `dc.setClip()` (track contrast outside fill, bar contrast inside fill).
4. **Reuse `calculateHSP()` inside `isColorLight()` (`utils.mc` L152–186):** Currently duplicates the HSP math verbatim.
5. **Deduplicate `calculateDistanceToDestinationProgress()` / `calculateDistanceToNextProgress()` (`Progress.mc` L315–391):** Identical except for symbol and max tracker.
6. **Deduplicate `onNumericinput` / `onAcceptNumericinput` / `onSelect` boilerplate** across `DataFieldSettingsMenuDelegate`, `GeneralMenuDelegate`, and `PresetsMenuDelegate`, and deduplicate `profileId -> profileType` switch in `Presets.mc` (L19–46, L77–105).
7. **Support device distance/speed units** (`System.getDeviceSettings().distanceUnits`) instead of hardcoded `KM` / `KM/H` if statute users are targeted.
8. **Remove stray `using Toybox.Graphics; using Toybox.Math;`** inside `class GoalsView` (`GoalsView.mc` L2513–2514) and duplicate `using Toybox.Lang;` in `Presets.mc` (L15).
9. **Remove unused `mProgress` FTP staleness:** If user edits profile FTP mid-session, `Progress.mUserFTP` is only read in `Progress.initialize()`. Refresh in `loadUserSettings()` or drop the cache.
10. **Rename `selectionMenuPicker`** only if touching it (currently violates PascalCase convention used by `SelectionMenuDelegate`).

---

#

## Suggested Execution Order

1. **Quick crash/correctness batch (P1):** items 1–11 (all small, isolated edits).
2. **Focus/layout/preset correctness (P2):** items 12, 14–16, 19–25.
3. **Cleanup & perf pass (P3 ):** switching `NormPowerEngine` to a ring buffer.
