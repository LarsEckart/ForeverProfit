# ForeverProfit — v1

Purpose: Find crafts that can advance this character's professions and earn gold, using a single completed AH snapshot.

## Optional providers
- Prefer ProfLevelHelper for recipes, learning, vendors and prices. Never maintain a second active cache while it is loaded.
- Without it, remember the character's profession data, trainer and merchant observations, and quantity-aware prices for relevant items only. Use client data first; fill gaps with verified reference data when available. Never invent missing ranks or costs.
- Prefer CheapUpgrades for full scans. Otherwise request Blizzard's full scan directly. Either request feeds the active price provider. Observe shared full scans without starting another request.
- No Auctionator integration, separate market addon, API replacement or changes to other addons.

## Workflow
- Open the native Profit tab at the bottom of the Auction House. Show the snapshot source, age, and how to refresh it. Never imply that a scan in progress is complete.
- Limit results to the current character's crafting professions. Include learned and rank-eligible unlearned recipes by default. Mark unlearned recipes, exclude one-time learning costs from per-craft profit, and offer Learned recipes only. Default Skill-ups only to on. Explain how to open a profession to populate missing recipe information. Distinguish missing data from no matching crafts.
- Show recipe, skill-up chance or difficulty, cost per craft, best sale route, expected profit and ROI. Sort by expected profit initially. Selecting a row shows reagent quantities and costs, direct AH sale vs disenchant proceeds, and missing prices. Show losses too so players can compare leveling costs.

- Hover a reagent or the crafted item in recipe details for its item tooltip. Click its row to open Buy and search by item name (not recipe name), without purchasing. Keep the recipe selected when returning to Profit. Use Blizzard's Buy button rather than writing the AH display mode; if unavailable, defer the search until the player selects Buy.

- For unlearned recipes show source information, trainer costs, searchable recipe items, cached auction/vendor prices and estimated crafts to recover the cheapest priced eligible option. Keep learning cost separate from recurring profit. Use the active provider, optional QuestieDB and available client source text; distinguish unknown or reported sources from confirmed prices.

- Scan AH replaces the filtered search queue. Show the active scanner’s busy state and cooldown countdown, and refresh filtered recipes on a new snapshot. Never force a scan, change another addon’s settings, or write its database. Keep manual single-item checks available on cooldown.
- Queue clicked recipes in order while the view stays open. Run one AH search at a time, show queue position and keep the latest selection. Ignore duplicate pending clicks. Continue after timeouts. Discard pending work on view exit, full scan or AH close. No automatic checks of unselected recipes.
- Use the existing status row for scan progress. Show elapsed wait time, a native bar with measured listing counts during local processing, and a brief completion summary only after prices are saved. Print one chat line after each successful standalone scan with wait, read, retry and total times. Do not guess percentages for external providers.
- Standalone: time out only while waiting for the first nonempty auction list (120s). Finish processing regardless of duration, then retry only missing rows for up to 15s. Keep previous prices on failure and show why. Report wait, processing and retry times without changing the scan cooldown.
- Closing the AH does not cancel a standalone scan. Keep listening within the original 120-second window and continue reading in the background while the listings remain available. If WoW clears the list, keep the previous prices and report the failure. Never request a replacement scan automatically.
- Process standalone listings with a repeating timer. Stop and report batch errors or 10 seconds without progress. During cooldown, offer Read existing scan for an unfinished request if Blizzard still holds listings. Start over locally, preserve the original request time, and never publish partial results.
- On explicit recipe-row clicks in any profession, check the output and each distinct auctionable ingredient in turn without leaving Profit. Skip bound items. Show progress and failed checks, then recalculate costs for the required quantities, profit and ROI, retaining selection. Use session-only overrides, not writes to ProfLevelHelper. Keep vendor prices and DE estimates; do not request extra DE searches. Treat confirmed empty results as no buyout and timeouts as unknown refresh status.

## Readability
- Keep existing controls, price logic and click actions. Use native item icons, clear selection, aligned values and explicit learning and sale-route labels. Show the selected craft’s estimated profit or loss and its calculation before reagent and learning details. Keep price freshness and missing data visible. Fit the layout to the AH panel and avoid the portrait.

## Implementation outline
- Read ProfLevelHelper snapshots without modifying them. Otherwise stage the results in batches and replace saved prices only on success. Avoid duplicate listing storage.
- Collect profession and recipe information on relevant events. Calculate on demand, not per frame. Use quantity-aware costs when available, count owned materials at replacement cost, and flag incomplete estimates. Respect output quantities, sale restrictions and AH cuts. Use expected disenchant yields only where supported; label estimates and any enchanting requirement. ROI = expected profit / craft cost for positive costs.
- Test first use, missing/stale scans, skill changes, insufficient price coverage, and calculations against known listings. Check in-game CPU and memory before/after.

## Out of scope for v1
Standalone vendor or disenchant flips, unrelated professions, automated transactions, edits to other addons, and a separate profession-window panel.
