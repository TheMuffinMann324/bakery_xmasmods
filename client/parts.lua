-- Which part of the vehicle (door, bonnet, boot) a spot belongs to, and the bone to attach to so the decoration moves
-- with that part. Everything is in vehicle space with the parts closed.
Parts = {}

local abs = math.abs
local pivots = {}   -- model -> anchor id -> where the bone is while closed

-- Bone, its closed position and the anchor. Bone 0 is the body.
function Parts.bone(veh, id)
    local a = Catalog.AnchorById[id]
    if not a or not a.bone then return 0, vector3(0.0, 0.0, 0.0), nil end
    local bone = GetEntityBoneIndexByName(veh, a.bone)
    if bone == -1 then return 0, vector3(0.0, 0.0, 0.0), nil end
    local model = GetEntityModel(veh)
    local known = pivots[model]
    if not known then
        known = {}
        pivots[model] = known
    end
    local closed = GetVehicleDoorAngleRatio(veh, a.door) < 0.01
    if known[id] and (known[id].closed or not closed) then return bone, known[id].p, a end
    -- A hinge stays put when the part swings, so even an open door gives a usable answer. A sliding door's bone does
    -- travel, which is why the closed position wins as soon as it has been seen.
    local p = Space.toLocal(veh, GetWorldPositionOfEntityBone(veh, bone))
    known[id] = { p = p, closed = closed }
    return bone, p, a
end

local function boneAt(veh, name)
    local i = GetEntityBoneIndexByName(veh, name)
    return i ~= -1 and Space.toLocal(veh, GetWorldPositionOfEntityBone(veh, i)) or nil
end

local layouts = {}

-- Where each part of this model is.
local function layout(veh)
    local model = GetEntityModel(veh)
    local L = layouts[model]
    if L then return L end
    local lo, hi = GetModelDimensions(model)
    L = { lo = lo, hi = hi, doors = {}, barn = {} }
    local at, closed = {}, true
    for _, a in ipairs(Catalog.Anchors) do
        if a.bone then
            local bone, p = Parts.bone(veh, a.id)
            if bone ~= 0 then
                at[a.id] = p
                if GetVehicleDoorAngleRatio(veh, a.door) > 0.01 then closed = false end
            end
        end
    end
    L.bonnet, L.boot = at.bonnet, at.boot
    for _, s in ipairs({ { 'door_fl', 'door_rl', 'dside' }, { 'door_fr', 'door_rr', 'pside' } }) do
        local front, rear = at[s[1]], at[s[2]]
        -- rear doors hinged at the very back are a van's barn doors, they close off the back instead of the side
        if rear and rear.y < lo.y + 0.45 then
            L.barn[#L.barn + 1] = { id = s[2], p = rear }
            rear = nil
        end
        if front then
            local handle = boneAt(veh, ('handle_%s_f'):format(s[3]))
            local back = rear and rear.y < front.y - 0.4 and rear.y + 0.02
                or (handle and handle.y < front.y - 0.4 and handle.y - 0.2) or front.y - 1.25
            L.doors[#L.doors + 1] = { id = s[1], p = front, front = front.y + 0.04, back = back }
        end
        if rear then
            local handle = boneAt(veh, ('handle_%s_r'):format(s[3]))
            local back = handle and handle.y < rear.y - 0.3 and handle.y - 0.2 or rear.y - 1.0
            L.doors[#L.doors + 1] = { id = s[2], p = rear, front = rear.y + 0.02, back = back }
        end
    end
    if closed then layouts[model] = L end
    return L
end

-- The anchor id for a spot. p = position, n = direction it faces. 'chassis' when it isn't on anything that opens.
function Parts.find(veh, p, n)
    local L = layout(veh)
    local roof = L.hi.z - 0.12

    for _, d in ipairs(L.barn) do
        local s = d.p.x < 0 and -1 or 1
        if p.x * s >= 0 and p.y < d.p.y + 0.18 and n.y < 0.5 and abs(n.x) < 0.6 and p.z < roof then return d.id end
    end

    for _, d in ipairs(L.doors) do
        local s = d.p.x < 0 and -1 or 1
        local hx = abs(d.p.x)
        if p.x * s > 0 and p.y <= d.front and p.y >= d.back and p.z > L.lo.z + 0.12 then
            local sideways = n.x * s > 0.35
            -- windows lean in towards the roof, so facing sideways allows more room than something lying flat
            if sideways and p.x * s > hx - 0.5 and p.z < L.hi.z + 0.02 then return d.id end
            if not sideways and p.x * s > hx - 0.16 and p.z < math.min(roof, d.p.z + 0.5) and n.z < 0.99 then return d.id end
        end
    end

    local b = L.bonnet
    if b and abs(b.y) > 0.2 then
        local s = b.y > 0 and 1 or -1
        if (p.y - b.y) * s > 0.02 and n.z > 0.5 and p.z < b.z + 0.25 and abs(p.x) < L.hi.x * 0.82 then return 'bonnet' end
    end

    local t = L.boot
    if t and abs(t.y) > 0.2 then
        local s = t.y > 0 and 1 or -1
        -- a hatchback's boot is hinged up at the roof and reaches much further down than a saloon's lid
        local drop = t.z > L.hi.z - 0.4 and 0.95 or 0.4
        if (p.y - t.y) * s > 0.02 and p.z < t.z + 0.25 and abs(n.x) < 0.6 and abs(p.x) < L.hi.x * 0.85
            and (n.z > 0.5 or p.z > t.z - drop) then
            return 'boot'
        end
    end
    return 'chassis'
end

-- What an anchor setting comes down to: 'body' means work it out from where it is.
function Parts.resolve(veh, id, p, n)
    if id == 'body' then return Parts.find(veh, p, n) end
    return id
end
