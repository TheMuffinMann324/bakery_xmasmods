-- Puts decorations on vehicles. Every client spawns its own copies (nothing is networked) for the closest decorated
-- vehicles, from the setup in the vehicle's state bag. The editor uses the same instances for its preview.
--
-- An instance is one decoration: { deco, objs = { { e, bone } }, lights = { { e, phase, index } } }
Render = { entries = {}, hidden = {} }

local floor = math.floor

-- ---------- models ----------

local known = {}

local function loadModel(name)
    local hash = joaat(name)
    if known[name] == nil then
        known[name] = IsModelInCdimage(hash) and IsModelValid(hash)
        if not known[name] then Utils.debug('missing model', name) end
    end
    if not known[name] then return nil end
    if not HasModelLoaded(hash) then
        RequestModel(hash)
        local till = GetGameTimer() + 5000
        while not HasModelLoaded(hash) and GetGameTimer() < till do Wait(0) end
        if not HasModelLoaded(hash) then return nil end
    end
    return hash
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
            inst.main = inst.main or e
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

function Render.setAlpha(inst, alpha)
    for _, o in ipairs(inst.objs) do
        if alpha >= 255 then ResetEntityAlpha(o.e) else SetEntityAlpha(o.e, alpha, false) end
    end
end

function Render.setShown(inst, on)
    if inst.shown == on then return end
    inst.shown = on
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

-- Shows / hides the bulbs of an instance for this moment. power = the vehicle's lights are on.
function Render.lights(inst, t, power)
    if #inst.lights == 0 then return end
    local deco = inst.deco
    local fn = inst.shown and power and deco.on and (PATTERN[deco.t] or PATTERN.steady)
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

local function build(veh, data)
    local entry = { v = data.v, list = {}, veh = veh }
    Render.entries[veh] = entry
    -- The bag could have been written by a client, so it is checked like anything else off the network.
    local clean = Utils.cleanList(data.d)
    if not clean then return end
    CreateThread(function()
        local function alive() return not entry.dead and Render.entries[veh] == entry end
        for _, deco in ipairs(clean) do
            if not alive() then return end
            local inst = Render.create(veh, deco, alive)
            if inst then entry.list[#entry.list + 1] = inst end
        end
    end)
end

-- Hides what sits on a door / bonnet that came off, and everything while the vehicle itself is invisible.
local function upkeep(entry)
    local veh = entry.veh
    local visible = IsEntityVisible(veh)
    for _, inst in ipairs(entry.list) do
        for slot, door in pairs(inst.doors) do
            local gone = IsVehicleDoorDamaged(veh, door) or nil
            if inst.gone[slot] ~= gone then
                inst.gone[slot] = gone
                inst.shown = nil -- redo the visibility below
            end
        end
        Render.setShown(inst, visible)
    end
end
Render.upkeep = upkeep

local glow = {}

CreateThread(function()
    while true do
        local me = GetEntityCoords(cache.ped)
        local near = {}
        for _, veh in ipairs(GetGamePool('CVehicle')) do
            if NetworkGetEntityIsNetworked(veh) and not Render.hidden[veh] then
                local d = #(GetEntityCoords(veh) - me)
                if d < Config.RenderDistance then
                    local data = Entity(veh).state.bxm
                    if type(data) == 'table' and data.v and data.d then near[#near + 1] = { veh = veh, d = d, data = data } end
                end
            end
        end
        table.sort(near, function(a, b) return a.d < b.d end)
        local keep = {}
        for i = 1, math.min(#near, Config.MaxVehicles) do keep[near[i].veh] = near[i] end
        for veh, entry in pairs(Render.entries) do
            local k = keep[veh]
            if not k or k.data.v ~= entry.v or not DoesEntityExist(veh) then remove(veh) end
        end
        for veh, k in pairs(keep) do
            if not Render.entries[veh] then build(veh, k.data) end
            local entry = Render.entries[veh]
            entry.d, entry.power = k.d, powered(veh, Entity(veh).state)
            upkeep(entry)
        end

        -- closest lit decorations get a real light
        local g = Config.Lights.glow
        glow = {}
        if g and g.max > 0 then
            local lists = {}
            for _, entry in pairs(Render.entries) do
                if (entry.d or 999.0) < g.distance then lists[#lists + 1] = entry end
            end
            if Editor and Editor.entry then lists[#lists + 1] = Editor.entry end
            table.sort(lists, function(a, b) return (a.d or 0.0) < (b.d or 0.0) end)
            for _, entry in ipairs(lists) do
                for _, inst in ipairs(entry.list) do
                    if #glow < g.max and #inst.lights > 0 and inst.deco.on then
                        local pal = Catalog.PaletteById[inst.deco.c]
                        local lit = inst.lights[floor(#inst.lights / 2) + 1]
                        glow[#glow + 1] = { inst = inst, e = lit.e, rgb = pal and pal.rgb or inst.item.rgb or { 255, 180, 120 } }
                    end
                end
            end
        end
        Wait(500)
    end
end)

CreateThread(function()
    while true do
        local t, busy = GetNetworkTime(), false
        for _, entry in pairs(Render.entries) do
            for _, inst in ipairs(entry.list) do
                if #inst.lights > 0 then
                    busy = true
                    Render.lights(inst, t, entry.power)
                end
            end
        end
        Wait(busy and 60 or 500)
    end
end)

CreateThread(function()
    while true do
        if #glow == 0 then
            Wait(250)
        else
            local g = Config.Lights.glow
            for _, l in ipairs(glow) do
                if l.inst.glowing and not l.inst.dead and DoesEntityExist(l.e) then
                    local p = GetOffsetFromEntityInWorldCoords(l.e, 0.0, 0.0, 0.18)
                    DrawLightWithRange(p.x, p.y, p.z, l.rgb[1], l.rgb[2], l.rgb[3], g.range + 0.0, g.intensity + 0.0)
                end
            end
            Wait(0)
        end
    end
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for veh in pairs(Render.entries) do remove(veh) end
end)
