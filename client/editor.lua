-- The decorating screen: an orbit camera round the vehicle, with the mouse driven from the UI (the UI covers the screen
-- and passes on clicks, drags and the wheel). Lua owns the setup being edited; the UI shows what it is sent and asks
-- for changes with { op = ... }. Nothing is saved until 'save', which the server checks.
--
-- Positions are in vehicle space with everything closed (see render.lua).
Editor = { open = false, entry = nil }

local RES = GetCurrentResourceName()
local T = Config.Text
local rad, sin, cos, tan, max, min, floor = math.rad, math.sin, math.cos, math.tan, math.max, math.min, math.floor
local UP = vector3(0.0, 0.0, 1.0)

local S          -- the running session

local function send(action, data)
    SendNUIMessage({ action = action, data = data })
end

local function sound(name)
    PlaySoundFrontend(-1, name, 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
end

local function call(name, ...)
    local ok, res = pcall(lib.callback.await, ('%s:%s'):format(RES, name), false, ...)
    if ok and type(res) == 'table' then return res end
    Utils.debug(name, res)
    return { ok = false, error = T.failed }
end

local function copy(v)
    if type(v) ~= 'table' then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

-- ---------- the setup ----------
-- S.list = { { id, deco, inst } }

local function find(id)
    for i, it in ipairs(S.list) do
        if it.id == id then return it, i end
    end
end

local function decos()
    local out = {}
    for i, it in ipairs(S.list) do out[i] = it.deco end
    return out
end

local function push()
    if not S then return end
    local items = {}
    for i, it in ipairs(S.list) do
        local d = it.deco
        items[i] = { id = it.id, k = d.k, a = d.a, on = d.on, c = d.c, t = d.t, string = d.s ~= nil, length = d.s and (#d.s - 1) * Catalog.SegmentLength or nil }
    end
    send('editor', {
        items = items, selected = S.selected, dirty = S.dirty, undo = #S.undo > 0, power = S.power,
        mode = S.mode, placing = S.ghost and S.ghost.deco.k or (S.mode == 'string' and S.stringKey) or nil,
        points = S.points and #S.points or 0, length = S.length and Utils.round(S.length, 2) or 0,
        bad = S.ghostBad or false, doors = S.doors or false, anchors = S.anchors,
    })
end

local function remember()
    S.undo[#S.undo + 1] = copy(decos())
    if #S.undo > 40 then table.remove(S.undo, 1) end
    S.dirty = true
end

-- (Re)spawns an item's objects. Loading models waits, so it's done on a thread; newer calls win.
local function respawn(it)
    local session, old = S, it.inst
    it.build = (it.build or 0) + 1
    local build = it.build
    local deco = copy(it.deco)
    CreateThread(function()
        local inst = Render.create(session.veh, deco, function() return S == session and not it.gone and it.build == build end)
        Render.destroy(old)
        if not inst then return end
        if it.inst and it.inst ~= old then Render.destroy(it.inst) end
        inst.deco = it.deco
        it.inst = inst
        Render.place(inst)
    end)
end

local function add(deco)
    S.nextId = S.nextId + 1
    local it = { id = S.nextId, deco = deco }
    S.list[#S.list + 1] = it
    respawn(it)
    return it
end

local function drop(it)
    it.gone = true
    Render.destroy(it.inst)
    it.inst = nil
end

local function replaceAll(list)
    for _, it in ipairs(S.list) do drop(it) end
    S.list, S.selected = {}, nil
    for _, d in ipairs(list) do add(copy(d)) end
end

local function room(key)
    if #S.list >= Config.MaxDecorations then return false, ('%d decorations is the most a vehicle can hold.'):format(Config.MaxDecorations) end
    if Catalog.ByKey[key].item.string then
        local n = 0
        for _, it in ipairs(S.list) do if it.deco.s then n = n + 1 end end
        if n >= Config.MaxStrings then return false, ('%d light strings is the most a vehicle can hold.'):format(Config.MaxStrings) end
    end
    return true
end

-- ---------- camera and mouse ----------

local FOV = 45.0

local function camera(dt)
    local c = S.cam
    local k = 1.0 - math.exp(-dt * 12.0)
    c.yaw = c.yaw + (c.toYaw - c.yaw) * k
    c.pitch = c.pitch + (c.toPitch - c.pitch) * k
    c.dist = c.dist + (c.toDist - c.dist) * k
    local focus = Space.toWorld(S.veh, vector3(0.0, 0.0, S.lo.z + (S.hi.z - S.lo.z) * 0.5))
    local yaw, pitch = rad(S.heading + c.yaw), rad(c.pitch)
    local pos = focus + vector3(-sin(yaw) * cos(pitch), cos(yaw) * cos(pitch), sin(pitch)) * c.dist
    -- stay above the ground
    local found, ground = GetGroundZFor_3dCoord(pos.x, pos.y, pos.z + 2.0, false)
    if found and pos.z < ground + 0.25 then pos = vector3(pos.x, pos.y, ground + 0.25) end
    c.pos, c.fwd = pos, Space.norm(focus - pos)
    SetCamCoord(c.handle, pos.x, pos.y, pos.z)
    PointCamAtCoord(c.handle, focus.x, focus.y, focus.z)
end

-- World direction under the mouse (0..1 across the screen).
local function mouseRay()
    local c = S.cam
    local right = Space.norm(Space.cross(c.fwd, UP))
    local up = Space.cross(right, c.fwd)
    local h = tan(rad(FOV) / 2)
    local w = h * GetAspectRatio(false)
    return c.pos, Space.norm(c.fwd + right * ((S.mouse.x * 2 - 1) * w) + up * ((1 - S.mouse.y * 2) * h))
end

-- Casts at this vehicle only. Returns position and normal in vehicle space.
local function cast(from, to)
    local h = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 2, cache.ped, 4)
    local _, hit, coords, normal, ent = GetShapeTestResult(h)
    if hit ~= 1 or ent ~= S.veh then return nil end
    local p = Space.toLocal(S.veh, coords)
    local n = Space.toLocal(S.veh, coords + normal) - p
    n = Space.norm(n)
    return p, n
end

local function castMouse()
    local from, dir = mouseRay()
    return cast(from, from + dir * 30.0)
end

local function inside(p)
    local m = Config.Margin
    local lo, hi = S.lo, S.hi
    return p.x > lo.x - m and p.x < hi.x + m and p.y > lo.y - m and p.y < hi.y + m and p.z > lo.z - m and p.z < hi.z + m
end

-- Opens / closes every door, the bonnet and the boot, to see that decorations move with them.
local function setDoors(on)
    if not S or S.doors == on then return end
    S.doors = on
    local veh = S.veh
    if not NetworkHasControlOfEntity(veh) then NetworkRequestControlOfEntity(veh) end
    for i = 0, 5 do
        if not IsVehicleDoorDamaged(veh, i) then
            -- straight shut when placing: positions only make sense with everything closed
            if on then SetVehicleDoorOpen(veh, i, false, false) else SetVehicleDoorShut(veh, i, true) end
        end
    end
end

-- ---------- placing ----------

-- Ends placing. Something that was picked up to be moved goes back where it was, it is never lost.
local function stopPlacing()
    local back = S.moving
    if S.mode == 'drag' and S.grab then
        -- cut short halfway: what it was before the drag has to be on the undo list
        S.undo[#S.undo + 1] = S.grab.before
        S.dirty = true
    end
    S.grab = nil
    if S.ghost then
        S.ghost.gone = true
        Render.destroy(S.ghost.inst)
    end
    S.ghost, S.points, S.length, S.ghostBad, S.moving = nil, nil, nil, nil, nil
    S.tipLine, S.tipFrom, S.tipAt = nil, nil, nil
    S.mode = 'idle'
    if back then
        S.undo[#S.undo] = nil
        replaceAll(back)
    end
end

local function beginPlacing(key)
    stopPlacing()
    setDoors(false)
    local ref = Catalog.ByKey[key]
    if not ref then return end
    local ok, why = room(key)
    if not ok then return why end
    S.selected = nil
    if ref.item.string then
        S.mode, S.stringKey, S.points, S.length = 'string', key, {}, 0.0
        return
    end
    S.mode, S.turn = 'place', 0.0
    S.ghost = { deco = Utils.cleanDeco({ k = key, a = 'body', x = 0, y = 0, z = 0, rx = 0, ry = 0, rz = 0, c = S.lastPalette, t = S.lastPattern }) }
    respawn(S.ghost)
end

local function put(deco, p, n, turn)
    local ref = Catalog.ByKey[deco.k]
    local x, y, z = Space.surface(n, p, ref.item.align == 'up', turn)
    deco.x, deco.y, deco.z = Utils.round(p.x), Utils.round(p.y), Utils.round(p.z)
    deco.rx, deco.ry, deco.rz = Space.toEuler(x, y, z)
    deco.a = Parts.find(S.veh, p, n)
end

-- Lays the cable between two clicked points over the bodywork.
local function drape(a, b, out)
    local len = #(b.p - a.p)
    local steps = max(1, floor(len / 0.06))
    for i = 1, steps do
        local t = i / steps
        local p, n = a.p + (b.p - a.p) * t, Space.norm(a.n + (b.n - a.n) * t)
        local hit, hn = cast(Space.toWorld(S.veh, p + n * 0.5), Space.toWorld(S.veh, p - n * 0.5))
        if hit then p, n = hit, hn end
        out[#out + 1] = { p = p + n * 0.004, n = n }
    end
end

local function polyline(points)
    local out = { points[1] }
    for i = 2, #points do drape(points[i - 1], points[i], out) end
    return out
end

local function lengthOf(line)
    local total = 0.0
    for i = 2, #line do total = total + #(line[i].p - line[i - 1].p) end
    return total
end

-- Cuts the cable into pieces one segment model long.
local function segments(line)
    local L = Catalog.SegmentLength
    local out = { line[1] }
    local most = floor(Config.StringLength / L) + 1
    local last, i = line[1], 2
    while i <= #line and #out < most do
        local q = line[i]
        local d = #(q.p - last.p)
        if d >= L then
            -- the point on the way to q that is exactly one segment from the last one
            local prev = line[i - 1]
            if #(prev.p - last.p) > L then prev = last end
            local lo, hi = 0.0, 1.0
            for _ = 1, 12 do
                local m = (lo + hi) / 2
                if #(prev.p + (q.p - prev.p) * m - last.p) < L then lo = m else hi = m end
            end
            last = { p = prev.p + (q.p - prev.p) * hi, n = Space.norm(prev.n + (q.n - prev.n) * hi) }
            out[#out + 1] = last
            line[i - 1] = last
        else
            i = i + 1
        end
    end
    local tail = line[#line]
    if #out < most and #(tail.p - last.p) > L * 0.55 then
        out[#out + 1] = { p = last.p + Space.norm(tail.p - last.p) * L, n = tail.n }
    end
    local s = {}
    for k, v in ipairs(out) do
        s[k] = { Utils.round(v.p.x), Utils.round(v.p.y), Utils.round(v.p.z), Utils.round(v.n.x), Utils.round(v.n.y), Utils.round(v.n.z) }
    end
    return s
end

local function finishString()
    local pts, key = S.points, S.stringKey
    stopPlacing()
    if not pts or #pts < 2 then return end
    local s = segments(polyline(pts))
    if #s < 2 then return end
    local deco = Utils.cleanDeco({ k = key, a = 'body', s = s, on = true, c = S.lastPalette, t = S.lastPattern })
    if not deco then return end
    remember()
    S.selected = add(deco).id
    sound('SELECT')
end

local function stringTotal(extra)
    local total = 0.0
    for i = 2, #S.points do total = total + #(S.points[i].p - S.points[i - 1].p) end
    if extra and #S.points > 0 then total = total + #(extra.p - S.points[#S.points].p) end
    return total
end

-- ---------- picking ----------

local function centre(it)
    local d = it.deco
    if d.s then
        local m = d.s[floor(#d.s / 2) + 1]
        return vector3(m[1], m[2], m[3]), 0.12
    end
    local lo, hi = GetModelDimensions(joaat(Catalog.ByKey[d.k].model.model))
    local x, y, z = Space.toBasis(d.rx, d.ry, d.rz)
    local c = (lo + hi) / 2
    return vector3(d.x, d.y, d.z) + x * c.x + y * c.y + z * c.z, max(0.07, #(hi - lo) * 0.32)
end

local function pick()
    local from, dir = mouseRay()
    local wall = 99.0
    local p = castMouse()
    if p then wall = #(Space.toWorld(S.veh, p) - from) + 0.45 end
    local best, bestScore
    local function try(it, c, r)
        local w = Space.toWorld(S.veh, c)
        local t = Space.dot(w - from, dir)
        if t < 0.1 or t - r > wall then return end
        local off = #(from + dir * t - w)
        if off < r and (not bestScore or off / r < bestScore) then best, bestScore = it, off / r end
    end
    for _, it in ipairs(S.list) do
        if it.deco.s then
            for _, q in ipairs(it.deco.s) do try(it, vector3(q[1], q[2], q[3]), 0.14) end
        else
            try(it, centre(it))
        end
    end
    return best
end

-- ---------- drawing on the world ----------

local function box(it, r, g, b, a)
    local d = it.deco
    local lo, hi = GetModelDimensions(joaat(Catalog.ByKey[d.k].model.model))
    local x, y, z = Space.toBasis(d.rx, d.ry, d.rz)
    local o = vector3(d.x, d.y, d.z)
    local c = {}
    for i = 0, 7 do
        local v = o + x * ((i & 1) == 0 and lo.x or hi.x) + y * ((i & 2) == 0 and lo.y or hi.y) + z * ((i & 4) == 0 and lo.z or hi.z)
        c[i] = Space.toWorld(S.veh, v)
    end
    for _, e in ipairs({ { 0, 1 }, { 2, 3 }, { 4, 5 }, { 6, 7 }, { 0, 2 }, { 1, 3 }, { 4, 6 }, { 5, 7 }, { 0, 4 }, { 1, 5 }, { 2, 6 }, { 3, 7 } }) do
        local p, q = c[e[1]], c[e[2]]
        DrawLine(p.x, p.y, p.z, q.x, q.y, q.z, r, g, b, a)
    end
end

local function cable(a, b, r, g, bl, al)
    local p, q = Space.toWorld(S.veh, a), Space.toWorld(S.veh, b)
    DrawLine(p.x, p.y, p.z, q.x, q.y, q.z, r, g, bl, al)
end

local function drawSelected()
    local it = S.selected and find(S.selected)
    if not it then return end
    if it.deco.s then
        for i = 2, #it.deco.s do
            local p, q = it.deco.s[i - 1], it.deco.s[i]
            local n, m = vector3(p[4], p[5], p[6]) * 0.02, vector3(q[4], q[5], q[6]) * 0.02
            cable(vector3(p[1], p[2], p[3]) + n, vector3(q[1], q[2], q[3]) + m, 255, 255, 255, 220)
        end
    else
        box(it, 255, 255, 255, 170)
    end
end

-- ---------- frame ----------

local function frame(dt)
    camera(dt)
    DisableAllControlActions(0)
    EnableControlAction(0, 249, true)   -- push to talk
    SetEntityLocallyInvisible(cache.ped)
    HideHudAndRadarThisFrame()

    if S.mode == 'place' and S.ghost then
        local p, n = castMouse()
        local bad = not p or not inside(p)
        if p then
            put(S.ghost.deco, p, n, S.turn)
            if S.ghost.inst then
                Render.place(S.ghost.inst)
                Render.setShown(S.ghost.inst, true)
            end
        elseif S.ghost.inst then
            Render.setShown(S.ghost.inst, false)
        end
        if bad ~= S.ghostBad then
            S.ghostBad = bad
            push()
        end
    elseif S.mode == 'string' then
        local p, n = castMouse()
        local tip = p and { p = p, n = n }
        -- the part already laid is draped once per point and kept
        for i = 2, #S.points do
            local seg = S.points[i].line
            for j = 2, #seg do cable(seg[j - 1].p + seg[j - 1].n * 0.01, seg[j].p + seg[j].n * 0.01, 74, 222, 128, 255) end
        end
        if tip then
            local w = Space.toWorld(S.veh, p)
            DrawMarker(28, w.x, w.y, w.z, 0, 0, 0, 0, 0, 0, 0.018, 0.018, 0.018, 255, 255, 255, 220, false, false, 2, false, nil, nil, false)
            local total = stringTotal(tip)
            local long = total > Config.StringLength
            if #S.points > 0 then
                local last = S.points[#S.points]
                -- laid again only when the mouse is on another spot
                local line = S.tipLine
                if not line or S.tipFrom ~= last or #(S.tipAt - p) > 0.002 then
                    line = { last }
                    drape(last, tip, line)
                    S.tipLine, S.tipFrom, S.tipAt = line, last, p
                end
                for j = 2, #line do
                    cable(line[j - 1].p + line[j - 1].n * 0.01, line[j].p + line[j].n * 0.01, long and 248 or 255, long and 113 or 255, long and 113 or 255, 220)
                end
            end
            if math.abs(total - (S.length or 0)) > 0.05 or long ~= S.ghostBad then
                S.length, S.ghostBad = total, long
                push()
            end
        end
    elseif S.mode == 'drag' then
        local it = find(S.selected)
        local p, n = castMouse()
        if it and p and inside(p) then
            put(it.deco, p, n, S.turn)
            if it.inst then Render.place(it.inst) end
        end
    end

    drawSelected()
    if S.mode == 'idle' and S.hover then
        local it = find(S.hover)
        if it and it.id ~= S.selected and not it.deco.s then box(it, 255, 255, 255, 60) end
    end
end

local function lights()
    local t = GetNetworkTime()
    for _, it in ipairs(S.list) do
        if it.inst then Render.lights(it.inst, t, S.power) end
    end
    if S.ghost and S.ghost.inst then Render.lights(S.ghost.inst, t, S.power) end
end

-- What turn was this put down with? So dragging keeps the rotation it has on its surface.
local function turnOf(deco)
    local _, y, z = Space.toBasis(deco.rx, deco.ry, deco.rz)
    local ref = Catalog.ByKey[deco.k]
    local _, by, bz = Space.surface(z, vector3(deco.x, deco.y, deco.z), ref.item.align == 'up', 0.0)
    local a = math.deg(math.atan(Space.dot(Space.cross(by, y), bz), Space.dot(by, y)))
    return a
end

-- ---------- operations from the UI ----------

local Ops = {}

function Ops.mouse(d)
    S.mouse = { x = d.x, y = d.y }
end

function Ops.hover()
    if S.mode ~= 'idle' then return end
    local it = pick()
    S.hover = it and it.id or nil
    return { ok = true, over = S.hover ~= nil }
end

function Ops.orbit(d)
    S.cam.toYaw = S.cam.toYaw - d.dx * 0.28
    S.cam.toPitch = max(-8.0, min(80.0, S.cam.toPitch + d.dy * 0.22))
end

function Ops.wheel(d)
    local dir = d.dir > 0 and 1 or -1
    if S.mode == 'place' or S.mode == 'drag' then
        S.turn = (S.turn + dir * (d.fine and 3.0 or 15.0)) % 360.0
    else
        S.cam.toDist = max(S.minDist, min(S.maxDist, S.cam.toDist - dir * 0.5))
    end
end

function Ops.zoom(d)
    S.cam.toDist = max(S.minDist, min(S.maxDist, S.cam.toDist - (d.dir > 0 and 0.5 or -0.5)))
end

local VIEWS = { front = { 0.0, 12.0 }, right = { -90.0, 12.0 }, back = { 180.0, 12.0 }, left = { 90.0, 12.0 }, top = { 0.0, 78.0 }, corner = { 35.0, 22.0 } }

function Ops.view(d)
    local v = VIEWS[d.view]
    if not v then return end
    -- take the short way round
    local diff = (v[1] - S.cam.toYaw + 180.0) % 360.0 - 180.0
    S.cam.toYaw, S.cam.toPitch = S.cam.toYaw + diff, v[2]
end

function Ops.place(d)
    local why = beginPlacing(d.key)
    push()
    if why then return { ok = false, error = why } end
    sound('NAV_UP_DOWN')
end

function Ops.cancel()
    if S.mode == 'string' and S.points and #S.points > 0 then
        table.remove(S.points)
        S.length = stringTotal()
    else
        stopPlacing()
    end
    push()
end

function Ops.finish()
    if S.mode == 'string' then
        finishString()
        push()
    end
end

-- Left button down on the world.
function Ops.down()
    if S.mode == 'place' then
        local g = S.ghost
        if not g or S.ghostBad or not castMouse() then
            sound('ERROR')
            return
        end
        local deco = Utils.cleanDeco(copy(g.deco))
        if not deco then
            sound('ERROR')
            return
        end
        local moving = S.moving ~= nil
        local key, turn = deco.k, S.turn
        if moving then
            -- Ops.move already put the setup from before on the undo list
            S.moving, S.dirty = nil, true
        else
            remember()
        end
        local it = add(deco)
        sound('SELECT')
        stopPlacing()
        S.selected = it.id
        -- holding shift keeps placing the same decoration
        if S.again and not moving then
            beginPlacing(key)
            if S.mode == 'place' then S.turn = turn end
        end
    elseif S.mode == 'string' then
        local p, n = castMouse()
        if not p or not inside(p) then
            sound('ERROR')
            return
        end
        local pt = { p = p, n = n }
        if stringTotal(pt) > Config.StringLength then
            sound('ERROR')
            return
        end
        local last = S.points[#S.points]
        if last and #(p - last.p) < 0.05 then return end
        if last then
            pt.line = { last }
            drape(last, pt, pt.line)
        end
        S.points[#S.points + 1] = pt
        S.length = stringTotal()
        sound('NAV_UP_DOWN')
    else
        local it = pick()
        S.selected = it and it.id or nil
        if it and not it.deco.s and not S.doors then
            S.mode, S.turn, S.grab = 'grab', turnOf(it.deco), { x = S.mouse.x, y = S.mouse.y, before = copy(decos()) }
        end
    end
    push()
end

-- Mouse moved with the left button held: past a few pixels, the picked decoration follows the mouse.
function Ops.drag()
    if S.mode == 'grab' and (math.abs(S.mouse.x - S.grab.x) > 0.006 or math.abs(S.mouse.y - S.grab.y) > 0.01) then
        S.mode = 'drag'
        push()
    end
end

function Ops.up()
    if S.mode == 'drag' then
        S.undo[#S.undo + 1] = S.grab.before
        S.dirty = true
        if #S.undo > 40 then table.remove(S.undo, 1) end
        sound('SELECT')
    end
    if S.mode == 'drag' or S.mode == 'grab' then
        S.mode, S.grab = 'idle', nil
        push()
    end
end

function Ops.again(d)
    S.again = d.on == true
end

function Ops.select(d)
    if S.mode ~= 'idle' then stopPlacing() end
    S.selected = find(d.id) and d.id or nil
    push()
end

-- Pick it up and carry it with the mouse again.
function Ops.move(d)
    if S.mode ~= 'idle' then stopPlacing() end
    local it, i = find(d.id)
    if not it or it.deco.s then return push() end
    setDoors(false)
    local before = copy(decos())
    local deco = copy(it.deco)
    drop(it)
    table.remove(S.list, i)
    S.mode, S.selected, S.turn = 'place', nil, turnOf(deco)
    S.moving = before
    S.undo[#S.undo + 1] = before
    S.ghost = { deco = deco }
    respawn(S.ghost)
    push()
end

function Ops.nudge(d)
    local it = find(d.id)
    if not it or it.deco.s or S.mode ~= 'idle' then return end
    local amount = Utils.num(d.by)
    if not amount then return end
    local deco = it.deco
    local p = vector3(deco.x, deco.y, deco.z)
    if d.axis == 'depth' then
        local _, _, z = Space.toBasis(deco.rx, deco.ry, deco.rz)
        p = p + z * amount
    else
        p = p + vector3(d.axis == 'x' and amount or 0.0, d.axis == 'y' and amount or 0.0, d.axis == 'z' and amount or 0.0)
    end
    if not inside(p) then
        sound('ERROR')
        return
    end
    if not d.held then remember() end
    deco.x, deco.y, deco.z = Utils.round(p.x), Utils.round(p.y), Utils.round(p.z)
    if it.inst then Render.place(it.inst) end
    S.dirty = true
    push()
end

-- Turns it about its own axes: turn (round the surface normal), tilt (forward / back), lean (side to side).
function Ops.rotate(d)
    local it = find(d.id)
    local by = Utils.num(d.by)
    if not it or it.deco.s or not by or S.mode ~= 'idle' then return end
    if not d.held then remember() end
    local deco = it.deco
    local x, y, z = Space.toBasis(deco.rx, deco.ry, deco.rz)
    local k = d.axis == 'tilt' and x or d.axis == 'lean' and y or z
    deco.rx, deco.ry, deco.rz = Space.toEuler(Space.spin(x, k, by), Space.spin(y, k, by), Space.spin(z, k, by))
    if it.inst then Render.place(it.inst) end
    S.dirty = true
    push()
end

function Ops.remove(d)
    if S.mode ~= 'idle' then stopPlacing() end
    local it, i = find(d.id)
    if not it then return push() end
    remember()
    drop(it)
    table.remove(S.list, i)
    if S.selected == d.id then S.selected = nil end
    sound('CANCEL')
    push()
end

function Ops.duplicate(d)
    if S.mode ~= 'idle' then stopPlacing() end
    local it = find(d.id)
    if not it then return end
    local ok, why = room(it.deco.k)
    if not ok then return { ok = false, error = why } end
    if it.deco.s then return end
    local deco = copy(it.deco)
    local turn = turnOf(deco)
    stopPlacing()
    setDoors(false)
    S.mode, S.selected, S.turn = 'place', nil, turn
    S.ghost = { deco = deco }
    respawn(S.ghost)
    push()
end

-- A copy on the other side of the car.
function Ops.mirror(d)
    if S.mode ~= 'idle' then stopPlacing() end
    local it = find(d.id)
    if not it then return end
    local ok, why = room(it.deco.k)
    if not ok then return { ok = false, error = why } end
    local deco = copy(it.deco)
    if deco.s then
        for _, p in ipairs(deco.s) do p[1], p[4] = -p[1], -p[4] end
    else
        local a = Catalog.AnchorById[deco.a]
        if a and a.mirror then deco.a = a.mirror end
        deco.x = -deco.x
        deco.rx, deco.ry, deco.rz = Space.mirror(deco.rx, deco.ry, deco.rz)
    end
    deco = Utils.cleanDeco(deco)
    if not deco then return end
    remember()
    S.selected = add(deco).id
    sound('SELECT')
    push()
end

-- Stands it upright / lays it flat again: back to how it would be put down here.
function Ops.level(d)
    if S.mode ~= 'idle' then stopPlacing() end
    local it = find(d.id)
    if not it or it.deco.s then return end
    remember()
    local deco = it.deco
    local x, y = Space.surface(vector3(0.0, 0.0, 1.0), vector3(deco.x, deco.y, deco.z), true, turnOf(deco))
    deco.rx, deco.ry, deco.rz = Space.toEuler(x, y, vector3(0.0, 0.0, 1.0))
    if it.inst then Render.place(it.inst) end
    push()
end

-- Look, anchor and light settings.
function Ops.set(d)
    if S.mode ~= 'idle' then stopPlacing() end
    local it = find(d.id)
    if not it then return end
    local deco, rebuild = it.deco, false
    local ref = Catalog.ByKey[deco.k]
    local nextRef = d.key and Catalog.ByKey[d.key]
    remember()
    if nextRef and nextRef.item == ref.item and d.key ~= deco.k then deco.k, rebuild = d.key, true end
    if d.anchor and Catalog.AnchorById[d.anchor] and not deco.s then deco.a = d.anchor end
    if ref.item.light then
        if type(d.on) == 'boolean' then deco.on = d.on end
        if d.palette and Catalog.PaletteById[d.palette] and not ref.item.fixed and deco.c ~= d.palette then
            deco.c, S.lastPalette, rebuild = d.palette, d.palette, true
        end
        if d.pattern and Catalog.PatternById[d.pattern] then deco.t, S.lastPattern = d.pattern, d.pattern end
    end
    if rebuild then respawn(it) elseif it.inst then Render.place(it.inst) end
    push()
end

-- The same light setting for everything that lights up.
function Ops.setAll(d)
    if S.mode ~= 'idle' then stopPlacing() end
    remember()
    for _, it in ipairs(S.list) do
        local deco, ref = it.deco, Catalog.ByKey[it.deco.k]
        if ref.item.light then
            if type(d.on) == 'boolean' then deco.on = d.on end
            if d.pattern and Catalog.PatternById[d.pattern] then deco.t, S.lastPattern = d.pattern, d.pattern end
            if d.palette and Catalog.PaletteById[d.palette] and not ref.item.fixed and deco.c ~= d.palette then
                deco.c, S.lastPalette = d.palette, d.palette
                respawn(it)
            end
        end
    end
    push()
end

-- Preview only: the vehicle's light switch isn't part of the setup.
function Ops.power(d)
    S.power = d.on == true
    push()
end

-- Preview: open and close everything.
function Ops.doors()
    if S.mode ~= 'idle' then stopPlacing() end
    local session, veh = S, S.veh
    if not S.doors and not NetworkHasControlOfEntity(veh) then
        -- someone else's client runs this vehicle: ask for it first, or the doors just snap shut again
        NetworkRequestControlOfEntity(veh)
        local till = GetGameTimer() + 600
        while DoesEntityExist(veh) and not NetworkHasControlOfEntity(veh) and GetGameTimer() < till do Wait(0) end
    end
    if S ~= session then return end
    setDoors(not S.doors)
    push()
end

function Ops.clear()
    stopPlacing()
    remember()
    replaceAll({})
    sound('CANCEL')
    push()
end

function Ops.undo()
    if S.mode ~= 'idle' then
        Ops.cancel()
        return
    end
    local last = table.remove(S.undo)
    if not last then return end
    replaceAll(last)
    S.dirty = true
    push()
end

function Ops.load(d)
    for _, p in ipairs(S.presets) do
        if p.id == d.id and p.list then
            stopPlacing()
            remember()
            replaceAll(p.list)
            sound('SELECT')
            push()
            return
        end
    end
end

function Ops.presetAdd(d)
    local session = S
    if S.mode ~= 'idle' then stopPlacing() push() end
    local res = call('presetAdd', d.name, decos())
    if S == session and res.ok then S.presets = res.presets end
    return res
end

function Ops.presetDelete(d)
    local session = S
    local res = call('presetDelete', d.id)
    if S == session and res.ok then S.presets = res.presets end
    return res
end

function Ops.save()
    if S.saving then return { ok = false, error = T.failed } end
    local session = S
    stopPlacing()
    S.saving = true
    local res = call('save', decos())
    session.saving = false
    if S ~= session then return res end
    if res.ok then
        S.dirty, S.undo = false, {}
        Bridge.notify(T.saved, 'success')
        Editor.close()
    else
        push()
    end
    return res
end

function Ops.close()
    Editor.close()
end

RegisterNUICallback('ed', function(d, cb)
    local fn = S and type(d) == 'table' and Ops[d.op]
    if not fn then return cb({ ok = false, error = T.failed }) end
    local ok, res = pcall(fn, d)
    if not ok then
        print(('^1[bakery_xmasmods] %s failed: %s^7'):format(d.op, res))
        return cb({ ok = false, error = T.failed })
    end
    cb(res or { ok = true })
end)

-- ---------- opening and closing ----------

local function startAnim()
    local a = Config.Anim
    if not a then return end
    RequestAnimDict(a.dict)
    local till = GetGameTimer() + 2000
    while not HasAnimDictLoaded(a.dict) and GetGameTimer() < till do Wait(0) end
    if S and HasAnimDictLoaded(a.dict) then
        TaskPlayAnim(cache.ped, a.dict, a.clip, 4.0, -4.0, -1, 1, 0.0, false, false, false)
        RemoveAnimDict(a.dict)
    end
end

function Editor.close()
    local s = S
    if not s then return end
    if DoesEntityExist(s.veh) then setDoors(false) end
    S = nil
    Editor.open, Editor.entry = false, nil
    if s.ghost then
        s.ghost.gone = true
        Render.destroy(s.ghost.inst)
    end
    for _, it in ipairs(s.list) do drop(it) end
    SetNuiFocus(false, false)
    send('close')
    RenderScriptCams(false, true, 500, true, true)
    DestroyCam(s.cam.handle, false)
    FreezeEntityPosition(cache.ped, false)
    if Config.Anim then StopAnimTask(cache.ped, Config.Anim.dict, Config.Anim.clip, 2.0) end
    TriggerServerEvent('bakery_xmasmods:server:close')
    -- the render loop puts back what is saved
    Render.hidden[s.veh] = nil
    Render.rescan = true
end

local function catalogue()
    local items = {}
    for i, it in ipairs(Catalog.Items) do
        local models = {}
        for j, m in ipairs(it.models) do models[j] = { key = m.key, label = m.label } end
        items[i] = { id = it.id, cat = it.cat, label = it.label, price = it.price, light = it.light or false, fixed = it.fixed or false, string = it.string or false, models = models }
    end
    return items
end

function Editor.start(veh)
    if Editor.open or not DoesEntityExist(veh) then return end
    for i = 0, 5 do
        if GetVehicleDoorAngleRatio(veh, i) > 0.1 then return Bridge.notify(T.closeDoors, 'error') end
    end
    Editor.open = true
    local net = NetworkGetNetworkIdFromEntity(veh)
    local res = call('open', net)
    if not res.ok or not DoesEntityExist(veh) then
        Editor.open = false
        if res.ok then TriggerServerEvent('bakery_xmasmods:server:close') end
        return Bridge.notify(res.error or T.failed, 'error')
    end

    local lo, hi = GetModelDimensions(GetEntityModel(veh))
    local size = max(hi.y - lo.y, 3.0)
    local anchors = {}
    for _, a in ipairs(Catalog.Anchors) do
        if not a.bone or GetEntityBoneIndexByName(veh, a.bone) ~= -1 then anchors[#anchors + 1] = { id = a.id, label = a.label } end
    end
    S = {
        veh = veh, list = {}, undo = {}, nextId = 0, mode = 'idle', mouse = { x = 0.5, y = 0.5 }, turn = 0.0, power = true,
        lo = lo, hi = hi, heading = GetEntityHeading(veh), start = GetEntityCoords(veh), presets = res.presets or {},
        minDist = size * 0.45 + 0.4, maxDist = size * 1.9 + 2.0, anchors = anchors, dirty = false, lastPalette = 'm', lastPattern = 'steady',
        cam = { yaw = 60.0, pitch = 30.0, dist = size * 1.5 + 1.5, toYaw = 35.0, toPitch = 20.0, toDist = size * 1.1 + 1.6 },
    }
    local session = S
    Render.hidden[veh] = true
    Render.remove(veh)
    Editor.entry = { list = {}, d = 0.0 }
    for _, d in ipairs(res.list) do
        local clean = Utils.cleanDeco(d)
        if clean then add(clean) end
    end
    if res.stale then S.dirty = true end

    S.cam.handle = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamFov(S.cam.handle, FOV)
    camera(0.0)
    RenderScriptCams(true, true, 500, true, true)
    FreezeEntityPosition(cache.ped, true)
    SetNuiFocus(true, true)
    send('open', {
        catalog = catalogue(), categories = Catalog.Categories, palettes = Catalog.Palettes, patterns = Catalog.Patterns,
        cost = res.cost, refund = res.refund, stock = res.stock, presets = S.presets, base = Utils.countItems(res.list),
        limits = { decorations = Config.MaxDecorations, strings = Config.MaxStrings, length = Config.StringLength, presets = Config.MaxPresets },
        vehicle = GetLabelText(GetDisplayNameFromVehicleModel(GetEntityModel(veh))), plate = Utils.trim(GetVehicleNumberPlateText(veh)),
        stale = res.stale,
    })
    push()
    CreateThread(startAnim)

    CreateThread(function()
        local last = GetGameTimer()
        local nextLights, nextCheck = 0, 0
        while S == session do
            local now = GetGameTimer()
            if now > nextCheck then
                nextCheck = now + 250
                -- gone, dead, or taken somewhere else (teleported, arrested)
                if not DoesEntityExist(veh) or IsEntityDead(cache.ped) or #(GetEntityCoords(cache.ped) - session.start) > Config.Distance + 12.0 then
                    Editor.close()
                    break
                end
                if #(GetEntityCoords(veh) - session.start) > 2.5 then
                    Bridge.notify(T.moved, 'error')
                    Editor.close()
                    break
                end
                session.heading = GetEntityHeading(veh)
                local list = {}
                for _, it in ipairs(session.list) do
                    if it.inst then list[#list + 1] = it.inst end
                end
                Editor.entry = { list = list, d = 0.0 }
            end
            frame(min(0.1, (now - last) / 1000))
            last = now
            if now > nextLights then
                nextLights = now + 60
                lights()
            end
            Wait(0)
        end
    end)
end

AddEventHandler('onResourceStop', function(name)
    if name == RES then Editor.close() end
end)
