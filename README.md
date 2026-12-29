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
- Without ProfLevelHelper, ForeverProfit saves prices for this character's crafting items only. It also picks up full scans started by other addons. Open professions again after learning recipes, and visit vendors and trainers to record prices. Scan again after adding a profession.
- Standalone mode only knows recipes, rank requirements and difficulty that the client exposes. Missing ranks can hide unlearned recipes. Clear **Skill-ups only** to include recipes with unknown difficulty. The full reference catalog, recipe books and exact skill-up estimates still require ProfLevelHelper.
- Clear **Skill-ups only** to include lower-level crafts. Enable **Learned recipes only** to hide patterns you haven't learned. Sort by profit or return on investment (ROI).
- Select a recipe to check its current buyout. Only the crafted item is refreshed; material costs still use the snapshot. Click a blue item name to search the AH. No purchases are automated.

## Reading the estimates

Profit is the better available net return from selling the item or disenchanting it, minus the cost of one craft. Estimates use a 5% AH fee, available price tiers and known vendor prices. Materials in your bags still count toward cost. ROI is profit divided by crafting cost.

For unlearned recipes, one-time learning costs and estimated crafts to break even are shown separately when available. Rank eligibility does not guarantee access to a trainer, vendor or drop.

Buyouts are asking prices, not guaranteed sales. Check the market and scan age before buying. Disenchant estimates use approximate Classic yields for supported uncommon equipment and require Enchanting. Missing prices are not treated as free materials.

## Releases

Run **Actions → Release → Run workflow** on `main`. The workflow checks Lua syntax, builds and validates the installable ZIP, and creates the numbered GitHub release and matching Git tag.
