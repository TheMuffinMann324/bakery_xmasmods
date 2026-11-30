-- ============================================================
-- SERVER BRIDGE
-- Framework / inventory / money go through kq_link, so changing kq_link's config changes this resource too.
-- Edit any function to hook a different system.
-- ============================================================
Bridge = {}

local kq = exports.kq_link

local function safe(fn)
    local ok, a = pcall(fn)
    if not ok then
        Utils.debug(('kq_link call failed: %s'):format(a))
        return nil, false
    end
    return a, true
end

-- ---------- Identity ----------

function Bridge.getIdentifier(src)
    local id = safe(function() return kq:GetPlayerCharacterId(src) end)
    if (type(id) == 'number') or (type(id) == 'string' and id ~= '') then return tostring(id) end
    return GetPlayerIdentifierByType(src, 'license')
end

-- The character that owns the vehicle with this plate, or nil when nobody does.
function Bridge.getVehicleOwner(plate)
    local query
    if GetResourceState('ox_core') == 'started' then
        query = 'SELECT owner FROM vehicles WHERE TRIM(plate) = ? LIMIT 1'
    elseif GetResourceState('qbx_core') == 'started' or GetResourceState('qb-core') == 'started' then
        query = 'SELECT citizenid FROM player_vehicles WHERE TRIM(plate) = ? LIMIT 1'
    elseif GetResourceState('es_extended') == 'started' then
        query = 'SELECT owner FROM owned_vehicles WHERE TRIM(plate) = ? LIMIT 1'
    end
    if not query then return nil end
    local ok, owner = pcall(MySQL.scalar.await, query, { plate })
    if not ok then
        print(('^1[bakery_xmasmods] could not look up the owner of %s: %s^7'):format(plate, owner))
        return nil
    end
    return owner and tostring(owner) or nil
end

-- ---------- Items ----------

function Bridge.getItemCount(src, item)
    return tonumber((safe(function() return kq:GetPlayerItemCount(src, item) end))) or 0
end

-- Frameworks don't agree on what adding / removing returns (some return nothing), and some only count the first
-- stack. So: a plain true is trusted, anything else is settled by whether the count moved.
function Bridge.addItem(src, item, amount)
    local before = Bridge.getItemCount(src, item)
    if safe(function() return kq:AddPlayerItem(src, item, amount) end) == true then return true end
    local got = Bridge.getItemCount(src, item) - before
    if got >= amount then return true end
    if got > 0 then safe(function() return kq:RemovePlayerItem(src, item, got) end) end
    return false
end

function Bridge.removeItem(src, item, amount)
    local before = Bridge.getItemCount(src, item)
    if before < amount then return false end
    if safe(function() return kq:RemovePlayerItem(src, item, amount) end) == true then return true end
    local gone = before - Bridge.getItemCount(src, item)
    if gone >= amount then return true end
    if gone > 0 then safe(function() return kq:AddPlayerItem(src, item, gone) end) end
    return false
end

-- ---------- Money ----------

function Bridge.canAfford(src, amount)
    return safe(function() return kq:CanPlayerAfford(src, amount, Config.MoneyAccount) end) == true
end

function Bridge.removeMoney(src, amount)
    if amount <= 0 then return true end
    if not Bridge.canAfford(src, amount) then return false end
    local result, called = safe(function() return kq:RemovePlayerMoney(src, amount, Config.MoneyAccount) end)
    return called and result ~= false
end

function Bridge.addMoney(src, amount)
    if amount <= 0 then return true end
    local result, called = safe(function() return kq:AddPlayerMoney(src, amount, Config.MoneyAccount) end)
    return called and result ~= false
end

-- ---------- Usable item ----------

-- ox_inventory on Qbox / ox_core has no usable-item hook: give the item `server = { export = 'bakery_xmasmods.useKit' }`
-- instead (install/ox_items.lua already does).
function Bridge.registerUsable(item, cb)
    safe(function() return kq:RegisterUsableItem(item, function(src) cb(src) end) end)
end

-- ---------- Notifications ----------

function Bridge.notify(src, message, kind)
    TriggerClientEvent('bakery_xmasmods:client:notify', src, message, kind or 'info')
end
