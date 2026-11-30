-- Editing sessions. One player edits a vehicle at a time. Nothing the client sends is trusted: the setup is
-- cleaned, compared with what is really on the car, and paid for before anything is saved.
Editing = { byVehicle = {}, bySource = {} }

local T = Config.Text

local function fail(message)
    return { ok = false, error = message or T.failed }
end

local function nearEnough(src, veh)
    local ped = GetPlayerPed(src)
    if ped == 0 or not DoesEntityExist(veh) then return false end
    return #(GetEntityCoords(ped) - GetEntityCoords(veh)) < Config.Distance + 8.0
        and GetPlayerRoutingBucket(src) == GetEntityRoutingBucket(veh)
end

local function occupied(veh)
    for seat = -1, 14 do
        local ped = GetPedInVehicleSeat(veh, seat)
        if ped ~= 0 and IsPedAPlayer(ped) then return true end
    end
    return false
end

function Editing.stop(src)
    local s = Editing.bySource[src]
    if not s then return end
    Editing.bySource[src] = nil
    if Editing.byVehicle[s.veh] == s then Editing.byVehicle[s.veh] = nil end
end

local function session(src)
    local s = Editing.bySource[src]
    if not s or not DoesEntityExist(s.veh) or NetworkGetNetworkIdFromEntity(s.veh) ~= s.net
        or Vehicles.plateOf(s.veh) ~= s.plate then
        return nil
    end
    return s
end

local function hasKit(src)
    return not Config.NeedKit or Config.KitItem == '' or Bridge.getItemCount(src, Config.KitItem) > 0
end

-- What the player carries, for the shop. Empty unless decorations are items.
local function stock(src)
    local out = {}
    if Config.Cost ~= 'item' then return out end
    for _, it in ipairs(Catalog.Items) do
        out[it.id] = Bridge.getItemCount(src, it.item)
    end
    return out
end

-- Setups saved for this model only: positions don't carry over to another car.
local function presetsFor(src, model)
    local out = {}
    for _, p in ipairs(DB.presets(Bridge.getIdentifier(src))) do
        local list = {}
        for _, d in ipairs(p.list) do
            local c = Utils.cleanDeco(d)
            if c then list[#list + 1] = c end
        end
        out[#out + 1] = { id = p.id, name = p.name, count = #list, usable = p.model == model, list = p.model == model and list or nil }
    end
    return out
end

local function open(src, net)
    net = Utils.num(net)
    if not net then return fail(T.noVehicle) end
    Editing.stop(src)
    if not Vehicles.inSeason() then return fail(T.offSeason) end
    local veh = NetworkGetEntityFromNetworkId(math.floor(net))
    if not veh or veh == 0 or not DoesEntityExist(veh) or GetEntityType(veh) ~= 2 then return fail(T.noVehicle) end
    if not nearEnough(src, veh) then return fail(T.tooFar) end
    if not hasKit(src) then return fail(T.noKit) end
    if occupied(veh) then return fail(T.occupied) end

    -- Claim it before the first wait, so two players can't open the same car at once.
    local other = Editing.byVehicle[veh]
    if other and GetPlayerPed(other.src) ~= 0 and Editing.bySource[other.src] == other then return fail(T.busy) end
    local plate = Vehicles.plateOf(veh)
    for _, s in pairs(Editing.bySource) do
        if s.plate == plate then return fail(T.busy) end
    end
    local s = { src = src, veh = veh, net = math.floor(net), plate = plate, model = Utils.hash(GetEntityModel(veh)) }
    Editing.byVehicle[veh], Editing.bySource[src] = s, s

    local owner = Bridge.getVehicleOwner(plate)
    if Config.Access ~= 'anyone' and owner ~= Bridge.getIdentifier(src) then
        Editing.stop(src)
        return fail(T.notOwner)
    end
    local rec = Vehicles.get(veh)
    -- The plate moved to a different model: the old setup can't be shown on it, but its items aren't lost. They
    -- count as "on the car", so saving gives them back.
    local stale = not rec and Vehicles.records[plate] or nil
    s.stale = stale ~= nil
    local result = {
        ok = true, list = rec and rec.list or {}, lights = not rec or rec.lights, stock = stock(src),
        presets = presetsFor(src, s.model), cost = Config.Cost, refund = Config.RefundPercent,
        stale = stale and Utils.countItems(stale.list) or nil,
    }
    if Editing.bySource[src] ~= s then return fail() end
    return result
end

function Editing.open(src, net)
    local ok, result = pcall(open, src, net)
    -- whatever went wrong, the vehicle must not stay reserved for someone who isn't editing it
    if not ok or not result.ok then Editing.stop(src) end
    if ok then return result end
    print(('^1[bakery_xmasmods] open failed: %s^7'):format(result))
    return fail()
end

-- Takes / gives everything the change needs. Returns true, or nil + the reason with everything put back.
local function settle(src, before, after)
    if Config.Cost == 'free' then return true, nil, function() end end
    local take, give = {}, {}
    for _, it in ipairs(Catalog.Items) do
        local diff = (after[it.id] or 0) - (before[it.id] or 0)
        if diff > 0 then take[#take + 1] = { it, diff } elseif diff < 0 then give[#give + 1] = { it, -diff } end
    end

    if Config.Cost == 'money' then
        local pay, back = 0, 0
        for _, t in ipairs(take) do pay = pay + t[1].price * t[2] end
        for _, g in ipairs(give) do back = back + math.floor(g[1].price * g[2] * Config.RefundPercent / 100) end
        local net = pay - back
        if net > 0 then
            if not Bridge.removeMoney(src, net) then return nil, T.noMoney:format(Utils.money(net)) end
            return true, nil, function() Bridge.addMoney(src, net) end
        elseif net < 0 then
            if not Bridge.addMoney(src, -net) then return nil, T.failed end
            return true, nil, function() Bridge.removeMoney(src, -net) end
        end
        return true, nil, function() end
    end

    local missing = {}
    for _, t in ipairs(take) do
        local have = Bridge.getItemCount(src, t[1].item)
        if have < t[2] then missing[#missing + 1] = ('%dx %s'):format(t[2] - have, t[1].label) end
    end
    if #missing > 0 then return nil, T.missing:format(table.concat(missing, ', ')) end
    local undo = {}
    local function rollback()
        for i = #undo, 1, -1 do undo[i]() end
        undo = {}
    end
    for _, t in ipairs(take) do
        if not Bridge.removeItem(src, t[1].item, t[2]) then
            rollback()
            return nil, T.missing:format(t[1].label)
        end
        undo[#undo + 1] = function() Bridge.addItem(src, t[1].item, t[2]) end
    end
    for _, g in ipairs(give) do
        if not Bridge.addItem(src, g[1].item, g[2]) then
            rollback()
            return nil, T.noRoom
        end
        undo[#undo + 1] = function() Bridge.removeItem(src, g[1].item, g[2]) end
    end
    return true, nil, rollback
end

function Editing.save(src, list)
    local s = session(src)
    if not s then return fail() end
    if s.saving then return fail() end
    if not nearEnough(src, s.veh) then return fail(T.tooFar) end
    list = Utils.cleanList(list)
    if not list then return fail(T.invalid) end

    s.saving = true
    local ok, result = pcall(function()
        -- Ownership may have changed while the editor was open (sold, transferred).
        local owner = Bridge.getVehicleOwner(s.plate)
        if Config.Access ~= 'anyone' and owner ~= Bridge.getIdentifier(src) then return fail(T.notOwner) end
        -- A setup that is already stored stays stored, even if nobody owns the car any more. Otherwise what is taken
        -- off now would be back on it the next time it spawns.
        local owned = owner ~= nil or Vehicles.records[s.plate] ~= nil
        local rec = Vehicles.get(s.veh) or (s.stale and Vehicles.records[s.plate]) or nil
        local paid, reason, rollback = settle(src, Utils.countItems(rec and rec.list), Utils.countItems(list))
        if not paid then return fail(reason) end
        if not DoesEntityExist(s.veh) or Vehicles.plateOf(s.veh) ~= s.plate
            or not Vehicles.set(s.veh, s.plate, s.model, list, owned) then
            rollback()
            return fail()
        end
        s.stale = false
        return { ok = true, stock = stock(src) }
    end)
    s.saving = false
    if not ok then
        print(('^1[bakery_xmasmods] save failed: %s^7'):format(result))
        return fail()
    end
    return result
end

function Editing.addPreset(src, name, list)
    local s = session(src)
    if not s or s.presetBusy then return fail() end
    list = Utils.cleanList(list)
    if not list or #list == 0 then return fail(T.invalid) end
    name = type(name) == 'string' and name:gsub('[%c<>]', ''):gsub('^%s+', ''):gsub('%s+$', '') or ''
    if name == '' then name = 'My setup' end
    local cut = utf8.offset(name, 31)
    if cut then name = name:sub(1, cut - 1) end
    s.presetBusy = true
    local ok, result = pcall(function()
        local owner = Bridge.getIdentifier(src)
        if DB.countPresets(owner) >= Config.MaxPresets then return fail(('You can save %d setups at most.'):format(Config.MaxPresets)) end
        if not DB.addPreset(owner, name, s.model, list) then return fail() end
        return { ok = true, presets = presetsFor(src, s.model) }
    end)
    s.presetBusy = false
    return ok and result or fail()
end

function Editing.deletePreset(src, id)
    local s = session(src)
    id = Utils.num(id)
    if not s or not id then return fail() end
    DB.deletePreset(Bridge.getIdentifier(src), math.floor(id))
    return { ok = true, presets = presetsFor(src, s.model) }
end
