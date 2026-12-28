# ForeverProfit — v1

Purpose: Find crafts that can advance this character's professions and earn gold, using an existing AH snapshot.

## Workflow
- Open the native Profit tab at the bottom of the Auction House. Show the snapshot source, age, and how to refresh it. Never imply that a scan in progress is complete.
- Limit results to the current character's crafting professions. Include learned and rank-eligible unlearned recipes by default. Mark unlearned recipes, exclude one-time learning costs from per-craft profit, and offer Learned recipes only. Default Skill-ups only to on. Explain how to open a profession to populate missing recipe information. Distinguish missing data from no matching crafts.
- Show recipe, skill-up chance or difficulty, cost per craft, best sale route, expected profit and ROI. Sort by expected profit initially. Selecting a row shows reagent quantities and costs, direct AH sale vs disenchant proceeds, and missing prices. Show losses too so players can compare leveling costs.

- Hover a reagent or the crafted item in recipe details for its item tooltip. Click its row to open Buy and search by item name (not recipe name), without purchasing. Keep the recipe selected when returning to Profit. Use Blizzard's Buy button rather than writing the AH display mode; if unavailable, defer the search until the player selects Buy.

- For unlearned recipes show source information, trainer costs, searchable recipe items, cached auction/vendor prices and estimated crafts to recover the cheapest priced eligible option. Keep learning cost separate from recurring profit. Use ProfLevelHelper, optional QuestieDB and available client source text; distinguish unknown or reported sources from confirmed prices.

- Scan AH replaces the filtered search queue. Start CheapUpgrades’ native full scan, use its busy state and cooldown countdown, and refresh filtered recipes when ProfLevelHelper records a new snapshot. Never force a scan, change another addon’s settings, or write its database. Keep manual single-item checks available on cooldown.
- On explicit recipe-row clicks, request current AH buyouts for that output item without leaving Profit. Display the unit price and refresh state, recalculate profit and ROI, and retain selection. Use session-only overrides, not writes to ProfLevelHelper. Keep cached reagent and DE prices. Treat confirmed empty results as no buyout and timeouts as unknown refresh status.

## Readability
- Keep existing controls, price logic and click actions. Use native item icons, clear selection, aligned values and explicit learning and sale-route labels. Show the selected craft’s estimated profit or loss and its calculation before reagent and learning details. Keep price freshness and missing data visible. Fit the layout to the AH panel and avoid the portrait.

## Implementation outline
- Verify ProfLevelHelper's completed full-scan snapshot, market identity, price tiers and filtering before using it read-only. Refresh via CheapUpgrades `/cu scan`; do not require a separate ForeverRecipes scan. Avoid duplicate listing storage.
- Collect profession and recipe information on relevant events. Calculate on demand, not per frame. Use quantity-aware costs when available, count owned materials at replacement cost, and flag incomplete estimates. Respect output quantities, sale restrictions and AH cuts. Use expected disenchant yields only where supported; label estimates and any enchanting requirement. ROI = expected profit / craft cost for positive costs.
- Test first use, missing/stale scans, skill changes, insufficient price coverage, and calculations against known listings. Check in-game CPU and memory before/after.

## Out of scope for v1
Standalone vendor or disenchant flips, unrelated professions, automated transactions, a separate full AH scanner, edits to other addons, and a separate profession-window panel.
