-- Puts decorations on vehicles. Every client spawns its own copies (nothing is networked) for the closest decorated
-- vehicles, from the setup in the vehicle's state bag. The editor uses the same instances for its preview.
--
-- An instance is one decoration: { deco, objs = { { e, bone } }, lights = { { e, phase, index } } }
Render = { entries = {}, hidden = {} }

local floor = math.floor

-- ---------- models ----------

local retryAt = {}    -- models that couldn't be loaded, and when to try again

local function loadModel(name)
    local hash = joaat(name)
    if HasModelLoaded(hash) then return hash end
    local now = GetGameTimer()
    if retryAt[name] and now < retryAt[name] then return nil end
    if IsModelInCdimage(hash) and IsModelValid(hash) then
        RequestModel(hash)
        while not HasModelLoaded(hash) and GetGameTimer() < now + 5000 do Wait(0) end
        if HasModelLoaded(hash) then
            retryAt[name] = nil
            return hash
        end
    end
    -- one model that doesn't download must not hold up everything after it
    Utils.debug('could not load model', name)
    retryAt[name] = GetGameTimer() + 60000
    return nil
end

local function spawn(name, veh)
    local hash = loadModel(name)
    if not hash or not DoesEntityExist(veh) then return nil end
    local c = GetEntityCoords(veh)
    local e = CreateObjectNoOffset(hash, c.x, c.y, c.z - 8.0, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    if e == 0 then return nil end
    SetEntityCollision(e, false, false)
    SetEntityInvincible(e, true)
    SetEntityLodDist(e, 150)
    return e
end

local function delete(e)
    if e and DoesEntityExist(e) then
        SetEntityAsMissionEntity(e, true, true)
        DeleteEntity(e)
    end
end

-- ---------- attaching ----------

local function attach(e, veh, bone, x, y, z, rx, ry, rz)
    AttachEntityToEntity(e, veh, bone, x + 0.0, y + 0.0, z + 0.0, rx + 0.0, ry + 0.0, rz + 0.0, false, false, false, false, 2, true)
end

-- Where each piece of the instance goes: one transform for a normal decoration, one per segment for a light string.
local function transforms(deco)
    if not deco.s then return { deco } end
    local out = {}
    for i = 1, #deco.s - 1 do
        local p, q = deco.s[i], deco.s[i + 1]
        local a, b = vector3(p[1], p[2], p[3]), vector3(q[1], q[2], q[3])
        local y = Space.norm(b - a)
        local n = vector3(p[4] + q[4], p[5] + q[5], p[6] + q[6])
        local z = n - y * Space.dot(n, y)
        z = #z > 0.01 and Space.norm(z) or Space.norm(Space.cross(vector3(1.0, 0.0, 0.0), y))
        local rx, ry, rz = Space.toEuler(Space.cross(y, z), y, z)
        local m = (a + b) / 2
        out[i] = { x = m.x, y = m.y, z = m.z, rx = rx, ry = ry, rz = rz }
    end
    return out
end

-- Moves an instance to where its deco says (editor, or after changing the anchor). Each piece is attached to the bone
-- of the part it sits on, so a light string that runs over two doors opens with both.
function Render.place(inst)
    local deco, veh = inst.deco, inst.veh
    local list = transforms(deco)
    local bones = {}
    inst.doors = {}
    for slot, t in ipairs(list) do
        local _, _, z = Space.toBasis(t.rx, t.ry, t.rz)
        local id = Parts.resolve(veh, deco.a, vector3(t.x, t.y, t.z), z)
        local bone, pivot, anchor = Parts.bone(veh, id)
        bones[slot] = { bone, pivot }
        inst.doors[slot] = anchor and anchor.door or nil
    end
    for _, o in ipairs(inst.objs) do
        local t, b = list[o.slot], bones[o.slot]
        if t and DoesEntityExist(o.e) then
            attach(o.e, veh, b[1], t.x - b[2].x, t.y - b[2].y, t.z - b[2].z, t.rx, t.ry, t.rz)
        end
    end
end

-- Spawns a decoration. Waits for models. alive() false cancels it.
function Render.create(veh, deco, alive)
    local ref = Catalog.ByKey[deco.k]
    if not ref then return nil end
    local inst = { veh = veh, deco = deco, objs = {}, lights = {}, gone = {}, doors = {}, item = ref.item, shown = true }
    local base = ref.model.model
    local function cancelled()
        if (alive and not alive()) or not DoesEntityExist(veh) then
            Render.destroy(inst)
            return true
        end
    end
    local count = #transforms(deco)
    for slot = 1, count do
        local e = spawn(base, veh)
        if cancelled() then delete(e) return nil end
        if e then
            inst.objs[#inst.objs + 1] = { e = e, slot = slot }
        end
        if ref.item.light then
            for phase = 1, ref.item.phases do
                local l = spawn(('%s_l%s%d'):format(base, deco.c or 'm', phase), veh)
                if cancelled() then delete(l) return nil end
                if l then
                    inst.objs[#inst.objs + 1] = { e = l, slot = slot }
                    inst.lights[#inst.lights + 1] = { e = l, slot = slot, phase = deco.s and (slot - 1) % 2 + 1 or phase, index = deco.s and slot or phase, on = false }
                    SetEntityVisible(l, false, false)
                end
            end
        end
    end
    Render.place(inst)
    return inst
end

function Render.destroy(inst)
    if not inst then return end
    inst.dead = true
    for _, o in ipairs(inst.objs) do delete(o.e) end
    inst.objs, inst.lights = {}, {}
end

function Render.setShown(inst, on)
    if inst.shown == on then return end
    inst.shown, inst.nextLight = on, 0
    for _, o in ipairs(inst.objs) do SetEntityVisible(o.e, on and not inst.gone[o.slot], false) end
    -- bulbs stay off until Render.lights says otherwise
    for _, l in ipairs(inst.lights) do
        l.on = false
        SetEntityVisible(l.e, false, false)
    end
end

-- ---------- lights ----------

local function noise(a, b)
    local v = math.sin(a * 12.9898 + b * 78.233) * 43758.5453
    return v - floor(v)
end

local PATTERN = {
    steady = function() return true end,
    alternate = function(t, l) return floor(t / 550) % 2 == l.phase - 1 end,
    twinkle = function(t, l) return noise(floor((t + l.index * 137) / 240), l.index + l.phase * 7) > 0.35 end,
    chase = function(t, l) return (floor(t / 160) - l.index) % 4 < 2 end,
    flash = function(t) return floor(t / 480) % 2 == 0 end,
}

-- How long each pattern holds still. Nothing is recalculated before the next change (steady never changes).
local STEP = { alternate = 550, chase = 160, flash = 480, twinkle = 240 }

local function nextChange(inst, t)
    local step = STEP[inst.deco.t]
    if not step then return math.huge end
    if inst.deco.t ~= 'twinkle' then return (floor(t / step) + 1) * step end
    local soonest = math.huge
    for _, l in ipairs(inst.lights) do
        local shift = l.index * 137
        soonest = math.min(soonest, (floor((t + shift) / step) + 1) * step - shift)
    end
    return soonest
end

-- Shows / hides the bulbs of an instance for this moment. power = the vehicle's lights are on.
-- Returns true while it is animating.
function Render.lights(inst, t, power)
    if #inst.lights == 0 then return false end
    local deco = inst.deco
    local active = inst.shown and power and deco.on or false
    -- t < lastLight: the network clock was adjusted backwards
    if active == inst.wasActive and deco.t == inst.wasPattern and t < (inst.nextLight or 0) and t >= inst.lastLight then
        return active and STEP[deco.t] ~= nil
    end
    inst.wasActive, inst.wasPattern, inst.lastLight = active, deco.t, t
    inst.nextLight = active and nextChange(inst, t) or math.huge
    local fn = active and (PATTERN[deco.t] or PATTERN.steady)
    local any = false
    for _, l in ipairs(inst.lights) do
        local on = fn and not inst.gone[l.slot] and fn(t, l) or false
        if on then any = true end
        if on ~= l.on then
            l.on = on
            SetEntityVisible(l.e, on, false)
        end
    end
    inst.glowing = any
    return active and STEP[deco.t] ~= nil
end

-- ---------- vehicles ----------

local function powered(veh, state)
    if state.bxmOn == false then return false end
    return not Config.Lights.needEngine or GetIsVehicleEngineRunning(veh)
end

local function remove(veh)
    local entry = Render.entries[veh]
    if not entry then return end
    Render.entries[veh] = nil
    entry.dead = true
    for _, inst in ipairs(entry.list) do Render.destroy(inst) end
end
Render.remove = remove

local function build(veh, v, clean)
    local entry = { v = v, list = {}, lit = {}, veh = veh }
    Render.entries[veh] = entry
    CreateThread(function()
        local function alive() return not entry.dead and Render.entries[veh] == entry end
        for _, deco in ipairs(clean) do
            if not alive() then return end
            local inst = Render.create(veh, deco, alive)
            if inst then
                entry.list[#entry.list + 1] = inst
                if #inst.lights > 0 then entry.lit[#entry.lit + 1] = inst end
            end
        end
    end)
end

-- Hides what sits on a door / bonnet that came off, and everything while the vehicle itself is invisible.
local function upkeep(entry)
    local veh = entry.veh
    local visible = IsEntityVisible(veh)
    local damaged = {}      -- each door is asked about once, however many pieces are on it
    for _, inst in ipairs(entry.list) do
        for slot, door in pairs(inst.doors) do
            if damaged[door] == nil then damaged[door] = IsVehicleDoorDamaged(veh, door) and true or false end
            local gone = damaged[door] or nil
            if inst.gone[slot] ~= gone then
                inst.gone[slot] = gone
                inst.shown = nil -- redo the visibility below
            end
        end
        Render.setShown(inst, visible)
    end
end

-- closest lit decorations get a real light: { { veh, radius, lights = { { inst, e, rgb, moves } } } }
local glow = {}

local function pickGlow()
    local g = Config.Lights.glow
    glow = {}
    if not g or g.max <= 0 then return end
    local lists = {}
    for _, entry in pairs(Render.entries) do
        if (entry.d or 999.0) < g.distance then lists[#lists + 1] = entry end
    end
    if Editor and Editor.entry then lists[#lists + 1] = Editor.entry end
    table.sort(lists, function(a, b) return (a.d or 0.0) < (b.d or 0.0) end)
    local n = 0
    for _, entry in ipairs(lists) do
        local group
        for _, inst in ipairs(entry.lit or entry.list) do
            if n < g.max and #inst.lights > 0 and inst.deco.on then
                if not group then
                    local lo, hi = GetModelDimensions(GetEntityModel(inst.veh))
                    group = { veh = inst.veh, radius = math.max(#lo, #hi) + 2.0 + g.range, lights = {},
                        -- on a flatbed or a tow truck its own speed says nothing
                        carried = IsEntityAttached(inst.veh) }
                    glow[#glow + 1] = group
                end
                n = n + 1
                local pal = Catalog.PaletteById[inst.deco.c]
                local lit = inst.lights[floor(#inst.lights / 2) + 1]
                group.lights[#group.lights + 1] = {
                    inst = inst, e = lit.e, rgb = pal and pal.rgb or inst.item.rgb or { 255, 180, 120 },
                    -- on a door, or being edited: it can move while the vehicle stands still
                    moves = inst.doors[lit.slot] ~= nil or not entry.lit,
                }
            end
        end
    end
end

local setups = {}     -- vehicle -> { v, list, objects }: unpacked setups of the vehicles in range

-- Finds decorated vehicles. Only the small revision is read here; the setup itself is only unpacked when it changed.
local function scan()
    local me = GetEntityCoords(cache.ped)
    local near = {}
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if not Render.hidden[veh] then
            local d = #(GetEntityCoords(veh) - me)
            if d < Config.RenderDistance and NetworkGetEntityIsNetworked(veh) then
                local v = Entity(veh).state.bxmV
                if v then near[#near + 1] = { veh = veh, d = d, v = v } end
            end
        end
    end
    table.sort(near, function(a, b) return a.d < b.d end)

    -- closest first, until the vehicle or object limit is reached
    local keep, seen, shown, objects = {}, {}, 0, 0
    for _, k in ipairs(near) do
        local veh = k.veh
        local s = setups[veh]
        if not s or s.v ~= k.v then
            local data = Entity(veh).state.bxm
            -- the setup and its revision travel separately: until they match, what was there stays
            if type(data) == 'table' and data.v == k.v then
                -- The bag could have been written by a client, so it is checked like anything else off the network.
                local clean = Utils.cleanList(data.d) or {}
                s = { v = k.v, list = clean, objects = Utils.countObjects(clean) }
            end
        end
        seen[veh] = s
        if s and shown < Config.MaxVehicles and objects + s.objects <= (Config.MaxObjects or 1000) then
            shown, objects = shown + 1, objects + s.objects
            keep[veh] = s
        end
    end
    setups = seen
    for veh in pairs(Render.entries) do
        if not keep[veh] or not DoesEntityExist(veh) then remove(veh) end
    end
    for veh, s in pairs(keep) do
        local entry = Render.entries[veh]
        if not entry or entry.v ~= s.v then
            remove(veh)
            build(veh, s.v, s.list)
        end
    end
end

-- A setup arrived or changed: look right away instead of at the next scan. (The bag still holds the old value
-- inside the handler, so the work is left to the loop.)
AddStateBagChangeHandler('bxmV', nil, function(bag)
    if bag:sub(1, 7) == 'entity:' then Render.rescan = true end
end)

CreateThread(function()
    local lastScan, lastCare = -10000, -10000
    while true do
        local now = GetGameTimer()
        local scanned = Render.rescan or now - lastScan >= 1000
        if scanned then
            Render.rescan, lastScan = false, now
            scan()
        end
        if scanned or now - lastCare >= 500 then
            lastCare = now
            if next(Render.entries) or (Editor and Editor.entry) then
                local me = GetEntityCoords(cache.ped)
                for veh, entry in pairs(Render.entries) do
                    if DoesEntityExist(veh) then
                        entry.d, entry.power = #(GetEntityCoords(veh) - me), powered(veh, Entity(veh).state)
                        upkeep(entry)
                    else
                        remove(veh)
                    end
                end
                pickGlow()
            elseif #glow > 0 then
                glow = {}
            end
        end
        Wait(250)
    end
end)

CreateThread(function()
    while true do
        local t, animating = nil, false
        for _, entry in pairs(Render.entries) do
            for _, inst in ipairs(entry.lit) do
                t = t or GetNetworkTime()
                if Render.lights(inst, t, entry.power) then animating = true end
            end
        end
        Wait(animating and 60 or t and 120 or 500)
    end
end)

CreateThread(function()
    while true do
        local g = Config.Lights.glow
        local lit = false
        for _, group in ipairs(glow) do
            local any = false
            for _, l in ipairs(group.lights) do
                if l.inst.glowing and not l.inst.dead then
                    any = true
                    break
                end
            end
            if any and DoesEntityExist(group.veh) then
                lit = true
                local c = GetEntityCoords(group.veh)
                -- nothing it could light up is on screen: skip the whole vehicle
                if IsSphereVisible(c.x, c.y, c.z, group.radius) then
                    local parked = not group.carried and GetEntitySpeed(group.veh) < 0.01
                    for _, l in ipairs(group.lights) do
                        if l.inst.glowing and not l.inst.dead then
                            local p = l.p
                            if not p or not parked or l.moves then
                                p = GetOffsetFromEntityInWorldCoords(l.e, 0.0, 0.0, 0.18)
                                l.p = p
                            end
                            DrawLightWithRange(p.x, p.y, p.z, l.rgb[1], l.rgb[2], l.rgb[3], g.range + 0.0, g.intensity + 0.0)
                        end
                    end
                end
            end
        end
        Wait(lit and 0 or #glow > 0 and 30 or 250)
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for veh in pairs(Render.entries) do remove(veh) end
end)
