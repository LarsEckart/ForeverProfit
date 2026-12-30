# Fishing — first version

Help players decide where to fish. Only show results at the AH under Profit.
Use the existing provider's lowest unit buyout and scan controls. Include a small
fish list in standalone scans even without a crafting profession. Show example
locations and price per fish and per 20. These are asking prices, not sales.

Record fish taken from fishing loot per character. Measure first to last catch,
splitting on zone changes, reloads or gaps over two minutes. Keep the latest
session and totals by zone, not a log of every catch. Reprice both from current
quotes. Wait for five minutes of fishing per zone before ranking hourly returns.
Flag missing quotes. No new dependencies, fixed catch rates,
sales tracking, extra full scans or UI outside the AH.

## Cooking from a selected fish

Keep trip and zone stats visible. Show matching Cooking recipes from the active
provider, including unlearned recipes if available. Use the existing crafting
calculation for profit per craft and the game tooltip for the food's effect.
Queue fish and dish clicks in order, even when paging through dishes. Click a dish to check its buyout and each distinct ingredient in turn. Use
existing AH throttling, show progress and flag failed checks. Keep vendor prices
and the Crafting tab unchanged. Don't assume the character knows the recipe or
treat missing prices as zero.
