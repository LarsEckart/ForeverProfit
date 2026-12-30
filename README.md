# ForeverProfit

Compare crafting costs, estimated profit and skill-up chances in the **Profit** tab of the World of Warcraft Forever Auction House.

![Profit tab showing recipes sorted by profit and the cost breakdown for Green Leather Armor](docs/profit-tab.png)

## Install

1. Download the latest **ForeverProfit-vN.zip** addon package from [Releases](https://github.com/LarsEckart/ForeverProfit/releases/latest). Do not use the GitHub source archive.
2. Extract it into `_forever_/Interface/AddOns/`. Check that `ForeverProfit/ForeverProfit.toc` is directly inside the addon folder.
3. No other addon is required. **ProfLevelHelper** supplies a fuller recipe catalog and cached prices. **CheapUpgrades** can start the shared full scan. **QuestieDB** adds recipe source information when recipe item IDs are available.
4. Restart WoW and open each crafting profession before scanning.

## Use

- With ProfLevelHelper, in `/plh` → **Prices**, enable **Record other addons' full scans**. If CheapUpgrades is using another scanner, run `/cu source self`.
- Open the Auction House → **Profit** → **Scan AH**. Without ProfLevelHelper, closing the AH no longer cancels the scan. ForeverProfit keeps listening for up to 120 seconds from the request and reads listings in the background if WoW keeps them available. Without CheapUpgrades, the button requests a Blizzard full scan directly. All full scans share a 15-minute cooldown. If processing fails during cooldown and WoW still has the listings, click **Read existing scan**. It starts reading from the beginning without requesting a new scan. Keeping the AH open is safest because WoW can clear the listings when you close it.
- Without ProfLevelHelper, ForeverProfit saves prices for this character's crafting items and the Fishing list. It also picks up full scans started by other addons. Open professions again after learning recipes, and visit vendors and trainers to record prices. Scan again after adding a profession.
- Standalone mode only knows recipes, rank requirements and difficulty that the client exposes. Missing ranks can hide unlearned recipes. Clear **Skill-ups only** to include recipes with unknown difficulty. The full reference catalog, recipe books and exact skill-up estimates still require ProfLevelHelper.
- Clear **Skill-ups only** to include lower-level crafts. Enable **Learned recipes only** to hide patterns you haven't learned. Choose **All professions** above the recipe names to filter by profession. Sort by profit or return on investment (ROI).
- Click several recipes to queue their checks in order. You can keep browsing the same view. Clicking a pending recipe again selects it without adding a duplicate. Leaving the view or starting a full scan cancels unfinished checks. This also applies to fish and dishes in Fishing.
- Select a recipe in any profession to check the output and each distinct auctionable ingredient. Wait for the count to finish. Costs use the quantities required, including higher-priced listings if needed. Failed checks keep the last known price. Vendor prices stay unchanged. Click a blue item name to search the AH. No purchases are automated.

## Raid Food

Open **Profit → Crafting ▾ → Raid Food**. Opening this view or clicking **Refresh** checks the 12 foods and their 16 distinct ingredients once each, without a full scan. You don't need Cooking, Buffed or ProfLevelHelper. The list stays still during checks, then sorts by profit per craft. Leaving stops the checks.

Cost uses enough listings for one craft and known vendor prices where cheaper. Buyout is the lowest asking price, not a confirmed sale. Profit subtracts the 5% AH fee and ingredient cost. A failed search never falls back to a previous AH price. **Short** means not enough ingredients were available. **No listing** means no buyout for the dish.

## Fishing

At the AH, open **Profit**, click **Crafting** in the top left and choose **Fishing**. Run **Scan AH** once after upgrading. You don't need Cooking. Sort by price or name and scroll for more spots. Click a fish row to check its current buyout and update trip and zone values for this AH visit. This does not start a full scan. The price per 20 is the lowest unit buyout times 20, not a confirmed sale or an available stack.

Select a fish to see its **Cooking** recipes. Use **Next** for more dishes. Click the dish to check its buyout and each ingredient in turn. The count includes the dish. A failed search keeps the last known price. Vendor prices stay unchanged. Profit per craft uses the same ingredients, output quantity and AH cut as Crafting. Hover for the full food tooltip. Without ProfLevelHelper, open Cooking first; only recipes the game has shown this character are available.

Loot listed fish normally. ForeverProfit measures from the first fish taken to the last. Changing zones, reloading or going over two minutes between catches starts a new trip. The last trip includes every listed fish you took. Zone totals skip the first fish of each trip because there's no wait time for it. After five minutes of timed catches in a zone, compare hourly values at current prices. An asterisk marks missing prices. Estimates exclude other loot, travel, fees and bait costs.

## Reading the estimates

Profit is the better available net return from selling the item or disenchanting it, minus the cost of one craft. Estimates use a 5% AH fee, available price tiers and known vendor prices. Materials in your bags still count toward cost. ROI is profit divided by crafting cost.

For unlearned recipes, one-time learning costs and estimated crafts to break even are shown separately when available. Rank eligibility does not guarantee access to a trainer, vendor or drop.

Buyouts are asking prices, not guaranteed sales. Check the market and scan age before buying. Disenchant estimates use approximate Classic yields for supported uncommon equipment and require Enchanting. Missing prices are not treated as free materials.

## Releases

Run **Actions → Release → Run workflow** on `main`. The workflow checks Lua syntax, builds and validates the installable ZIP, and creates the numbered GitHub release and matching Git tag.
