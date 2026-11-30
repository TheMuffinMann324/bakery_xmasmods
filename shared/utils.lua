-- Small helpers shared by the client and the server.
Utils = {}

function Utils.debug(...)
    if Config.Debug then print('[bakery_xmasmods]', ...) end
end

function Utils.trim(plate)
    return (tostring(plate or ''):gsub('^%s+', ''):gsub('%s+$', '')):upper()
end

function Utils.hash(model)
    return math.floor(tonumber(model) or 0) & 0xFFFFFFFF
end

function Utils.num(v)
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return nil end
    return v
end

function Utils.round(v, places)
    local m = 10 ^ (places or 3)
    return math.floor(v * m + 0.5) / m
end

function Utils.money(n)
    local s = ('%d'):format(math.floor(n + 0.5))
    local k
    repeat
        s, k = s:gsub('^(%d+)(%d%d%d)', '%1,%2')
    until k == 0
    return '$' .. s
end

-- One decoration as it is stored and sent about:
--   k model key, a anchor, x y z position, rx ry rz rotation (vehicle space, with everything closed)
--   on / c / t    lights: on, palette, pattern
--   s             light string instead of a position: { { x, y, z, nx, ny, nz }, ... } SegmentLength apart
-- Returns a clean copy, or nil when it isn't valid. Anything that came over the network goes through this.
local LIMIT = { x = 4.0, y = 12.0, z = 6.0 }

local function coord(v, axis)
    v = Utils.num(v)
    if not v or v < -LIMIT[axis] or v > LIMIT[axis] then return nil end
    return Utils.round(v)
end

local AXES = { 'x', 'y', 'z' }

function Utils.cleanDeco(d)
    if type(d) ~= 'table' or type(d.k) ~= 'string' then return nil end
    local ref = Catalog.ByKey[d.k]
    if not ref then return nil end
    local out = { k = d.k, a = Catalog.AnchorById[d.a] and d.a or 'body' }
    if ref.item.light then
        out.on = d.on ~= false
        out.c = ref.item.fixed and 'x' or (Catalog.PaletteById[d.c] and d.c or 'm')
        out.t = Catalog.PatternById[d.t] and d.t or 'steady'
    end
    if ref.item.string then
        if type(d.s) ~= 'table' then return nil end
        local n = #d.s
        if n < 2 or n > math.floor(Config.StringLength / Catalog.SegmentLength) + 2 then return nil end
        out.a, out.s = 'body', {}
        for i = 1, n do
            local p, q = d.s[i], {}
            if type(p) ~= 'table' then return nil end
            for j = 1, 6 do
                q[j] = coord(p[j], AXES[(j - 1) % 3 + 1])
                if not q[j] then return nil end
            end
            out.s[i] = q
            -- pieces have a fixed length: points further apart (or on top of each other) weren't laid by the editor
            local b = out.s[i - 1]
            if b then
                local d = ((q[1] - b[1]) ^ 2 + (q[2] - b[2]) ^ 2 + (q[3] - b[3]) ^ 2) ^ 0.5
                if d < Catalog.SegmentLength * 0.5 or d > Catalog.SegmentLength * 1.5 then return nil end
            end
        end
        return out
    end
    for _, f in ipairs(AXES) do
        out[f] = coord(d[f], f)
        local r = Utils.num(d['r' .. f])
        if not out[f] or not r or r < -1080 or r > 1080 then return nil end
        out['r' .. f] = Utils.round((r + 180.0) % 360.0 - 180.0, 2)
    end
    return out
end

-- Cleans a whole setup. Returns the list, or nil when any entry is bad or it's over the limits.
function Utils.cleanList(list)
    if type(list) ~= 'table' then return nil end
    local n = #list
    if n > Config.MaxDecorations then return nil end
    local out, strings = {}, 0
    for i = 1, n do
        local d = Utils.cleanDeco(list[i])
        if not d then return nil end
        if d.s then strings = strings + 1 end
        out[i] = d
    end
    if strings > Config.MaxStrings then return nil end
    return out
end

-- How many objects a setup takes to show.
function Utils.countObjects(list)
    local n = 0
    for _, d in ipairs(list) do
        local ref = Catalog.ByKey[d.k]
        if ref then n = n + (d.s and #d.s - 1 or 1) * (1 + (ref.item.light and ref.item.phases or 0)) end
    end
    return n
end

-- How many of each catalogue item a setup uses.
function Utils.countItems(list)
    local out = {}
    for _, d in ipairs(list or {}) do
        local ref = Catalog.ByKey[d.k]
        if ref then out[ref.item.id] = (out[ref.item.id] or 0) + 1 end
    end
    return out
end
