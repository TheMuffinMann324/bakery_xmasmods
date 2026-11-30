Config = {}

-- ============================================================
-- Debug
-- ============================================================
Config.Debug = false

-- ============================================================
-- Opening the editor
-- ============================================================
Config.Command  = 'xmas'                -- chat command, opens the editor on the closest vehicle ('' = off)
Config.KitItem  = 'xmas_kit'            -- usable item that opens it ('' = off). Never consumed
Config.NeedKit  = false                 -- true: the kit has to be carried to open the editor, also with the command
Config.Distance = 6.0                   -- how close the vehicle has to be

-- Who can decorate a vehicle:
--   'owner'   its owner only (player_vehicles / owned_vehicles / ox vehicles, see bridge/server.lua)
--   'anyone'  any vehicle. Taking decorations off a car gives them to whoever takes them
-- Decorations on vehicles nobody owns disappear with the vehicle.
Config.Access = 'owner'

-- Vehicle classes that can't be decorated (13 = bicycles, 14 = boats, 15 / 16 = aircraft, 21 = trains)
Config.BlockedClasses = { [13] = true, [14] = true, [15] = true, [16] = true, [21] = true }

-- ============================================================
-- What decorations cost (inventory and money go through kq_link)
-- ============================================================
--   'item'   every decoration is an inventory item (see install/). Placing uses it, taking it off gives it back
--   'money'  every decoration has a price (shared/catalog.lua). Taking it off refunds RefundPercent
--   'free'   no cost
-- Pick one before players start decorating: what's already on a car is refunded by whatever is set now.
Config.Cost          = 'item'
Config.MoneyAccount  = 'cash'           -- 'cash' or 'bank'
Config.RefundPercent = 50

-- ============================================================
-- Season
-- ============================================================
-- With this on, decorations only show (and the editor only opens) between the two dates. They stay saved
-- and come back next year. { month, day }, server time, both days included.
Config.Season = {
    enabled = false,
    from = { 12, 1 },
    to   = { 1, 6 },
}

-- ============================================================
-- Limits
-- ============================================================
Config.MaxDecorations = 30              -- per vehicle, a light string counts as one
Config.MaxStrings     = 3               -- light strings per vehicle
Config.StringLength   = 8.0             -- metres per light string
Config.MaxPresets     = 10              -- saved setups per character
Config.Margin         = 0.6             -- how far outside the bodywork a decoration may sit (metres)

-- ============================================================
-- Display
-- ============================================================
Config.RenderDistance = 70.0            -- decorations are spawned on each client (not networked) within this range
Config.MaxVehicles    = 14              -- closest decorated vehicles shown at once
Config.MaxObjects     = 1000            -- objects spawned at once over all vehicles, closest first. Keeps GTA's object pool from filling up
Config.SyncInterval   = 3000            -- ms, how often the server looks for decorated vehicles that just spawned

Config.Lights = {
    key         = 'K',                  -- the driver turns all lights on / off ('' = unbound, players can set it in GTA's key bindings)
    command     = 'xmaslights',
    needEngine  = false,                -- true: lights only work while the engine runs
    -- soft light cast on the bodywork by lit decorations. max = 0 turns it off
    glow = { max = 10, range = 1.5, intensity = 0.9, distance = 30.0 },
}

-- Played by the player while decorating (other players see it). false for none.
Config.Anim = { dict = 'mini@repair', clip = 'fixing_a_ped' }

Config.Text = {
    noVehicle   = 'There is no vehicle close enough to decorate.',
    blocked     = 'This vehicle can\'t be decorated.',
    notOwner    = 'This isn\'t your vehicle.',
    busy        = 'Someone is already decorating this vehicle.',
    occupied    = 'Everyone has to get out first.',
    getOut      = 'Get out of the vehicle first.',
    noKit       = 'You need a decorating kit.',
    offSeason   = 'It\'s not Christmas time.',
    tooFar      = 'The vehicle is too far away.',
    missing     = 'You don\'t have enough: %s',
    noMoney     = 'You can\'t afford that (%s).',
    noRoom      = 'You have no room to carry what you took off.',
    failed      = 'Something went wrong, nothing was changed.',
    invalid     = 'This setup isn\'t valid.',
    saved       = 'Decorations saved.',
    lightsOn    = 'Christmas lights on',
    lightsOff   = 'Christmas lights off',
    moved       = 'The vehicle moved, decorating stopped.',
    closeDoors  = 'Close the doors, bonnet and boot first.',
}
