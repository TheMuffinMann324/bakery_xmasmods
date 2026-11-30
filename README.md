# Bakery Xmas Mods

Christmas decorations for FiveM vehicles. Players walk up to their car, place decorations by hand and drive off with them. Everything is saved to the vehicle.

## Features

- **83 decorations in 109 styles:** antlers, hats, wreaths, trees, a sleigh, Santa, reindeer, a penguin, a toy train, candy canes, baubles, presents, snow and more. 26 of them light up. All models are included.
- **Free placement:** click anywhere on the car, then move, rotate, mirror or duplicate. Undo is included.
- **Moves with the car:** decorations on a door, bonnet or boot open and close with it.
- **Light strings:** click from point to point and the string follows the bodywork.
- **Lights:** 4 colours, 5 patterns and an on/off key for the driver.
- **Saved setups:** players can keep a look and use it again on the same model.
- **Your economy:** decorations can be items, cost money or be free.

## Requirements

- FXServer with OneSync enabled
- [ox_lib](https://github.com/overextended/ox_lib/releases)
- [oxmysql](https://github.com/overextended/oxmysql/releases), connected to your database
- [kq_link](https://github.com/Kuzkay/kq_link/releases), set up for your framework and inventory

Your framework and inventory are whatever kq_link supports. Checking who owns a vehicle works with Qbox, QBCore, ESX and ox_core. On anything else, see [Who can decorate](#who-can-decorate).

## Install

**1. Add the resource.** Put the folder in your server's `resources` folder. It must be named `bakery_xmasmods`. If you downloaded a ZIP from GitHub, remove `-main` from the folder name.

**2. Add it to `server.cfg`,** after your framework and inventory:

```cfg
ensure ox_lib
ensure oxmysql
ensure kq_link
ensure bakery_xmasmods
```

**3. Add the items.** Skip this step if you set `Config.Cost` to `'money'` or `'free'` and only use the command.

| Inventory | Copy the contents of | Into |
| --- | --- | --- |
| ox_inventory | `install/ox_items.lua` | `ox_inventory/data/items.lua` |
| QBCore | `install/qb_items.lua` | `qb-core/shared/items.lua` |
| ESX | `install/esx_items.sql` | Run it on your database |

Then copy the pictures from `install/images` into your inventory's image folder (`ox_inventory/web/images` for ox_inventory).

**4. Restart the server.** Database tables are created automatically.

## How to use

1. Park, get out and stand next to your vehicle. Close its doors.
2. Type `/xmas` or use the decorating kit (`xmas_kit`).
3. Pick a decoration and click the car to place it.
4. Press **Save**.

| Control | What it does |
| --- | --- |
| Left click | Place or select |
| Drag a decoration | Move it |
| Drag empty space, or right-drag | Look around |
| Scroll | Turn while placing, zoom otherwise |
| Shift + click | Place several |
| Enter | Finish a light string |
| Delete | Take off the selected decoration |
| Ctrl + Z | Undo |
| Esc | Cancel, deselect or leave |
| K (while driving) | Lights on or off |

The door button next to undo opens every door, so you can check that decorations move with them.

## Settings

Everything is in `config.lua`, with a comment on each option. The main ones:

| Option | Default | What it does |
| --- | --- | --- |
| `Config.Cost` | `'item'` | `'item'` uses inventory items, `'money'` charges a price, `'free'` costs nothing |
| `Config.Access` | `'owner'` | Who can decorate a vehicle |
| `Config.NeedKit` | `false` | Require the kit to open the editor |
| `Config.Season` | off | Only show decorations between two dates |
| `Config.MaxDecorations` | `30` | Limit per vehicle |
| `Config.MaxObjects` | `1000` | Most objects shown at once, closest vehicles first |
| `Config.Lights.key` | `'K'` | Light switch key |

Choose `Config.Cost` before players start decorating. Decorations already on a car are refunded using the current setting.

### Who can decorate

- `'owner'`: only the player who owns the vehicle. Spawned and unowned vehicles can't be decorated.
- `'anyone'`: any vehicle. Whoever removes a decoration keeps it. On a vehicle nobody owns, decorations disappear with the vehicle.

### Adding and changing decorations

Names, prices, categories and light colours are in `shared/catalog.lua`. The inventory, money, ownership and notification code is in `bridge/` if you need to connect something else.

## For developers

```lua
-- client: open the editor on the closest vehicle
exports.bakery_xmasmods:open()
```

To change the interface, install Node.js and run this in the `web` folder. It rebuilds `web/dist`:

```sh
npm ci
npm run build
```

## Troubleshooting

| Problem | Fix |
| --- | --- |
| Decorations are invisible | Reconnect to the server. Models only load fully when you join |
| "This isn't your vehicle" | Use a vehicle you own, or set `Config.Access = 'anyone'` |
| "You don't have enough" | You need that decoration's item, or change `Config.Cost` |
| The kit does nothing | Check the item is named `xmas_kit` and the folder is named `bakery_xmasmods` |
| `Parts` is nil after an update | Run `refresh`, then `restart bakery_xmasmods` in the server console |
| A decoration doesn't move with its door | Select it and choose the door under **Fixed to** |

## AI disclaimer

The 3D props in this resource were generated with AI. They were modelled by Claude (Anthropic), which wrote the Blender scripts that build them. Item images and catalogue pictures are renders of those props.

## Contributors

- [TheMuffinMann324](https://github.com/TheMuffinMann324): author
- [Claude](https://claude.com/claude-code) (Anthropic): code, interface and props

## License

Copyright (C) 2026 Bakery. Licensed under the [GNU General Public License v3.0](LICENSE).

Textures use CC0 materials from [Poly Haven](https://polyhaven.com).
