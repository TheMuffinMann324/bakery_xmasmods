-- Which decorations are on which vehicle. Owned vehicles are stored by plate; the server watches for them to
-- spawn and puts the setup in their state bag, which is all the clients look at (client/render.lua).
--   state bxm     { v = revision, d = decorations }
--   state bxmV    the same revision on its own, so nobody has to unpack the setup to see if it changed
--   state bxmOn   false while the lights are switched off
Vehicles = { records = {}, temp = {}, applied = {} }

local revision = os.time() % 100000

local function nextRevision()
    revision = revision + 1
    return revision
end

function Vehicles.inSeason()
    local s = Config.Season
    if not s or not s.enabled then return true end
    local t = os.date('*t')
    local now, from, to = t.month * 100 + t.day, s.from[1] * 100 + s.from[2], s.to[1] * 100 + s.to[2]
    if from <= to then return now >= from and now <= to end
    return now >= from or now <= to
end

function Vehicles.load()
    for plate, rec in pairs(DB.loadVehicles()) do
        -- An entry that left the catalogue is skipped, the rest of the setup stays.
        local list = {}
        for _, d in ipairs(rec.list) do
            local c = Utils.cleanDeco(d)
            if c then list[#list + 1] = c end
        end
        rec.list, rec.rev = list, nextRevision()
        Vehicles.records[plate] = rec
    end
end

function Vehicles.plateOf(veh)
    return Utils.trim(GetVehicleNumberPlateText(veh))
end

-- The record for a vehicle entity: its stored one, or the temporary one of an unowned vehicle.
function Vehicles.get(veh)
    local plate, model = Vehicles.plateOf(veh), Utils.hash(GetEntityModel(veh))
    local temp = Vehicles.temp[veh]
    if temp then
        if temp.plate == plate and temp.model == model then return temp end
        Vehicles.temp[veh] = nil
    end
    local rec = Vehicles.records[plate]
    if rec and rec.model == model then return rec end
end

function Vehicles.apply(veh)
    local rec = Vehicles.inSeason() and Vehicles.get(veh) or nil
    local want = rec and #rec.list > 0 and rec.rev or nil
    local mark = want and (want .. (rec.lights and '+' or '-')) or nil
    local state = Entity(veh).state
    if want then
        local cur = state.bxmV
        if Vehicles.applied[veh] == mark and cur == want then return end
        if cur ~= want then
            state:set('bxm', { v = want, d = rec.list }, true)
            state:set('bxmV', want, true)
        end
        state:set('bxmOn', rec.lights, true)
    elseif Vehicles.applied[veh] or state.bxmV ~= nil then
        state:set('bxmV', nil, true)
        state:set('bxm', nil, true)
        state:set('bxmOn', nil, true)
    end
    Vehicles.applied[veh] = mark
end

-- Stores a new setup for a vehicle. Returns false when the database write failed.
function Vehicles.set(veh, plate, model, list, owned)
    local old = Vehicles.get(veh)
    local rec = { plate = plate, model = model, lights = not old or old.lights, list = list, rev = nextRevision() }
    if owned then
        local ok, err
        if #list == 0 then ok, err = pcall(DB.deleteVehicle, plate) else ok, err = pcall(DB.saveVehicle, plate, rec) end
        if not ok or err == nil then
            print(('^1[bakery_xmasmods] could not save %s: %s^7'):format(plate, err))
            return false
        end
        Vehicles.records[plate] = #list > 0 and rec or nil
        Vehicles.temp[veh] = nil
    else
        Vehicles.temp[veh] = #list > 0 and rec or nil
    end
    if DoesEntityExist(veh) then Vehicles.apply(veh) end
    return true
end

function Vehicles.setLights(veh, on)
    local rec = Vehicles.get(veh)
    if not rec or rec.lights == on then return false end
    rec.lights = on
    if not Vehicles.temp[veh] then DB.setLights(Vehicles.plateOf(veh), on) end
    Vehicles.apply(veh)
    return true
end

function Vehicles.sync()
    if not next(Vehicles.records) and not next(Vehicles.temp) and not next(Vehicles.applied) then return end
    local seen = {}
    for _, veh in ipairs(GetAllVehicles()) do
        seen[veh] = true
        if Vehicles.applied[veh] or Vehicles.temp[veh] or Vehicles.records[Vehicles.plateOf(veh)] then
            Vehicles.apply(veh)
        end
    end
    for veh in pairs(Vehicles.applied) do
        if not seen[veh] then Vehicles.applied[veh] = nil end
    end
    for veh in pairs(Vehicles.temp) do
        if not seen[veh] then Vehicles.temp[veh] = nil end
    end
end

-- A handle can be reused by the next vehicle before the sync notices.
AddEventHandler('entityRemoved', function(entity)
    Vehicles.applied[entity] = nil
    Vehicles.temp[entity] = nil
end)

function Vehicles.clearAll()
    for veh in pairs(Vehicles.applied) do
        if DoesEntityExist(veh) then
            Entity(veh).state:set('bxmV', nil, true)
            Entity(veh).state:set('bxm', nil, true)
            Entity(veh).state:set('bxmOn', nil, true)
        end
    end
end
