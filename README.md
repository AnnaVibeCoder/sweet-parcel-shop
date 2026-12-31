# Sweet Parcel Shop

A cozy packing game. Scoop candies, match each colour to a treat, pack the box, tape it,
label it and ship it for coins. Coins buy new treats and upgrades.

## Play it

1. In this folder, run `rojo build -o sweet-parcel-shop.rbxlx`
2. Open `sweet-parcel-shop.rbxlx` in Roblox Studio and press Play.

To see code changes live, run `rojo serve` and connect with the Rojo plugin in Studio.
Play tests in Studio start with 500 coins and do not save. Published servers save for real.

## Change it

- Treats and their prices: `src/shared/Config/Sweets.luau` (each needs a model with the name of its key)
- Upgrades: `src/shared/Config/Upgrades.luau`, with what each Studio level brings and its gift
  (their window: `src/client/UpgradeView.luau`; what new players are led to buy: `suggestion` in it)
- The room behind the shelves, which grows with the Studio: `src/server/ExtensionBuilder.luau` (what stands in it; how deep it
  gets at each level: `deeper` in `src/shared/Config/Upgrades.luau`)
- What players carry in their hands: `src/server/Carrier.luau`. The mailboxes, one
  design for each house: `src/server/MailboxBuilder.luau` (where they stand: `MAILBOX` in `src/server/StudioBuilder.luau`)
- After how many orders helpers and pets open: `UnlockOrders` in `src/shared/Config/GameConfig.luau`
- The tutorial's words: `src/client/TutorialView.luau`. The question about hints: `src/client/HintsView.luau`.
  The gear and its switches: `src/client/SettingsView.luau`. Arrows and the pink path: `src/client/StationHighlight.luau`
- Boxes, paper, tape, room lights, roof and wall paint: `src/shared/Config/Styles.luau`
- The packing screen: `src/client/PackView.luau` (paper, lid, tape, label and camera: `src/shared/ParcelModels.luau`)
- The helper, her levels, pay and prices: `src/shared/Config/Helpers.luau` (time away: `GameConfig.luau`)
- What the helper does, and where she walks: `src/shared/HelperPath.luau`. Her packing table, there from the start: `HELPER_SPOT` in
  `src/server/StudioBuilder.luau`. How she moves: `src/shared/HelperModels.luau`. The girl:
  `art/blender/helpergirl.py`, with her table from `art/sculta/helper/helperdesk.sculta`
- The packing table of each house, its colours and what stands on it: `src/shared/Config/Workbenches.luau`
  (models: `art/sculta/bench/`; `src/server/WorkbenchBuilder.luau` puts them up)
- Who orders: friends on Roblox and players on the same server, see `src/server/CustomerService.luau`. When there
  are none left, `Customers` in `src/shared/Config/GameConfig.luau`
- Columns, doors, lanterns, signs, chimneys and fences of the houses: `art/sculta/house/`
- Garden and houses: `src/server/GardenBuilder.luau`, `src/server/HouseBuilder.luau` (names and
  first colours: `src/shared/Config/Houses.luau`, one for each player on a server; size: `SCALE` in `HouseBuilder.luau`)
- Picking a house: the buttons are in `src/client/HouseView.luau`, the camera in `src/client/HouseTour.luau`
- Decorations inside the shops: `src/server/InteriorBuilder.luau`
- Where the packing table, desk, bead cup and pet tower stand: `TABLE`, `DESK`, `SCOOP` and `PET_TOWER` in `src/server/StudioBuilder.luau`
- The pet tower with the cat and dog on top: `art/blender/pettower.py` (where the pet sits: `src/server/PerchBuilder.luau`)
- The desk and computer: `src/server/ComputerBuilder.luau` (what is on its screen: `src/client/BoardView.luau`)
- The cup of beads and the spoon: `src/server/ScoopBuilder.luau` (sizes and camera: `src/shared/ScoopLayout.luau`;
  stirring: `src/client/ScoopView.luau` and `src/shared/Stir.luau`)
- Pets, their traits, odds and growth: `src/shared/Config/Pets.luau` (shapes: `src/shared/PetModels.luau`,
  free-roll time: `GameConfig.luau`; where they walk: `src/shared/PetPath.luau`)
- What the shop window sells: the tabs in `src/shared/Config/ShopTabs.luau` (empty for now)
- The Collection window: `src/client/CollectionView.luau` (empty for now)
- Pictures in the shop window: `src/client/ShopPictures.luau`
- Fresh deals: the `Fresh` numbers in `GameConfig.luau`; rarity odds are in `src/shared/Stock.luau`
- Pay, streaks, customer names: `src/shared/Config/GameConfig.luau`
- Coin picture: `art/coin.png`. To change it, upload a new one to Roblox and put its number in
  `src/shared/CoinIcon.luau`
- Detailed models: the Blender scripts in `art/blender/`, one per model. How to run one is written at
  its top. `tools/take-model.luau` says how to get a model into the game. The finished ones are in
  `assets/models/`, and the cottage's tiles, frames and flowers in `assets/Cottage.rbxm`
- Garden models: `art/sculta/`, made with Sculta (https://github.com/wrong-nebula/sculta). Draw one with
  `sculta eval --scene --render tree.png --view quad tree.sculta`. `tools/pack-models.luau`
  joins them into one file for Studio; the finished ones are in `assets/Garden.rbxm`
- The blossom trees, grass tufts, fallen petals and stepping stones: `lune run tools/grow-garden` makes
  `tree.glb`, `nature.glb` and `stones.glb` in `art/nature/` (colours and shapes are in that script; where they stand:
  `src/server/GardenBuilder.luau`). The old tree, `art/sculta/tree.sculta`, is no longer used
- Petals that fall from the trees now and then: `src/client/PetalFall.luau` (how many, how often, how big)
- Treats, the parcel, café table, plants, lamps, gifts and the helper: `art/sculta/shop/`, made the
  same way; newer ones are in `art/sculta/extra/`. The finished ones are in `assets/Shop.rbxm`, and `src/shared/ShopModels.luau` copies them
- The icons of the main menu: models in `art/sculta/menu/`, joined by `tools/pack-models.luau menu` and drawn as
  smooth pictures into `art/icons/` by `lune run tools/draw-icons`. Import `art/icons/icons.glb` in an empty place in
  Studio to upload them; each card's `TextureID` is the number for `src/client/MenuView.luau`, which also has the
  colours and places of the buttons
- The candy look of the menu and the daily bonus: `src/client/Candy.luau`. The bonus window: `src/client/DailyView.luau`
- Sounds: `src/client/Sounds.luau`

## Check it

`stylua --check src tests`, `selene src` and `lune run tests/run`

## Server size

There are 8 houses, so 8 players fit on a server. Studio takes this from `default.project.json`, but
the published game has its own setting: in the Creator Hub, open the game's place, then Access, and
set the maximum number of players to 8. With more, somebody would get no house.

## Sell pet rolls

1. Publish the game, then create a developer product for 25 Robux in the Creator Hub
   (Monetization, Developer Products). Leave it unlisted, so nobody can buy it without first
   seeing the chances in the game.
2. Put its id in `PetRollProductId` in `src/shared/Config/GameConfig.luau`, and publish again.

Until then, players only get their free roll every 6 days. If you change the price, change
`PetRollRobux` too.
