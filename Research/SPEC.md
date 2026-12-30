# Temporary gear research

Goal: test whether level 5–25 greens differ in stats at the same required level, slot, gear type and suffix. Find the first level for each stat increase and compare with asking prices. This is data collection for analysis, not a flipping feature.

- With CheapUpgrades enabled, run /fpresearch. No AH visit required. Use /fpresearch stop to cancel. Only a completed pass replaces the last account-wide sample. /reload writes it to disk. /fpresearch clear discards the sample.
- Read CheapUpgrades' suffix catalogue and latest saved scan for this market. Use clean links for stats; match prices by base ID and suffix, excluding enchanted copies. Ask the game about base items and variants in small batches, retry missing data and report gaps. No second auction scan, transactions, crafting hooks, UI or shared price cache.
- Save compact rows in ForeverProfitResearchDB in ForeverProfit.lua. Format: item ID; suffix ID; required level; item level; slot; class ID; subclass ID; lowest observed copper (blank if absent); comma-separated stat=value pairs; localized variant name. No seller or player names. Missing rows do not imply a zero stat or an impossible combination.
- Analyze the sample offline after collection. Group by slot, type and suffix, compare individual stats by level, and check equal-level differences before inferring ceilings. Treat generated combinations as candidates, not proof they drop. Prices are asks, not sales.
- Check first run, cancellation, missing scan, uncached items, and the known level 15 Eagle cloaks (+2 Intellect/+2 Stamina). Compare CPU and memory before, during and after a run. Remove Research/ and its two manifest lines to retire the tool.
