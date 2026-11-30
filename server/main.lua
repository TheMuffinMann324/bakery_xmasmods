local RES = GetCurrentResourceName()
local ready = false

local function callback(name, fn)
    lib.callback.register(('%s:%s'):format(RES, name), function(src, ...)
        if not ready then return { ok = false, error = Config.Text.failed } end
        local ok, result = pcall(fn, src, ...)
        if ok then return result end
        print(('^1[bakery_xmasmods] %s failed: %s^7'):format(name, result))
        return { ok = false, error = Config.Text.failed }
    end)
end

callback('open', function(src, net) return Editing.open(src, net) end)
callback('save', function(src, list) return Editing.save(src, list) end)
callback('presetAdd', function(src, name, list) return Editing.addPreset(src, name, list) end)
callback('presetDelete', function(src, id) return Editing.deletePreset(src, id) end)

RegisterNetEvent('bakery_xmasmods:server:close', function()
    Editing.stop(source)
end)

AddEventHandler('playerDropped', function()
    Editing.stop(source)
end)

-- ---------- lights ----------

local lastToggle = {}

RegisterNetEvent('bakery_xmasmods:server:toggleLights', function()
    local src = source
    local now = GetGameTimer()
    if lastToggle[src] and now - lastToggle[src] < 400 then return end
    lastToggle[src] = now
    local ped = GetPlayerPed(src)
    local veh = ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return end
    local rec = Vehicles.get(veh)
    if not rec then return end
    local has = false
    for _, d in ipairs(rec.list) do
        if d.on ~= nil then has = true break end
    end
    if not has then return end
    local on = not rec.lights
    if Vehicles.setLights(veh, on) then
        Bridge.notify(src, on and Config.Text.lightsOn or Config.Text.lightsOff, 'info')
    end
end)

AddEventHandler('playerDropped', function() lastToggle[source] = nil end)

-- ---------- kit ----------

local function useKit(src)
    if Bridge.getItemCount(src, Config.KitItem) > 0 then
        TriggerClientEvent('bakery_xmasmods:client:open', src)
    end
end

-- ox_inventory: server = { export = 'bakery_xmasmods.useKit' }
exports('useKit', function(event, _, inventory)
    if event ~= 'usingItem' then return end
    local src = type(inventory) == 'table' and inventory.id or nil
    if src then useKit(src) end
    return false -- never consumed
end)

-- ---------- start / stop ----------

MySQL.ready(function()
    DB.init()
    Vehicles.load()
    ready = true
    if Config.KitItem ~= '' then Bridge.registerUsable(Config.KitItem, useKit) end
    while true do
        local ok, err = pcall(Vehicles.sync)
        if not ok then Utils.debug('sync failed', err) end
        Wait(math.max(500, Config.SyncInterval))
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name == RES then Vehicles.clearAll() end
end)
