-- Rotation maths in vehicle space. A basis is three unit vectors: x (right), y (front / top of the decoration) and
-- z (away from the surface). Angles are GTA rotation order 2 (yaw Z, then pitch X, then roll Y), the order
-- AttachEntityToEntity is given in render.lua.
Space = {}

local sin, cos, rad, deg, asin, atan = math.sin, math.cos, math.rad, math.deg, math.asin, math.atan

function Space.dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end

function Space.cross(a, b)
    return vector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end

function Space.norm(v)
    local l = #v
    return l > 0.00001 and v / l or vector3(0.0, 0.0, 1.0)
end

local dot, cross, norm = Space.dot, Space.cross, Space.norm

function Space.toBasis(rx, ry, rz)
    local p, r, w = rad(rx), rad(ry), rad(rz)
    local sp, cp, sr, cr, sw, cw = sin(p), cos(p), sin(r), cos(r), sin(w), cos(w)
    return vector3(cw * cr - sw * sp * sr, sw * cr + cw * sp * sr, -cp * sr),
        vector3(-sw * cp, cw * cp, sp),
        vector3(cw * sr + sw * sp * cr, sw * sr - cw * sp * cr, cp * cr)
end

function Space.toEuler(x, y, z)
    local s = math.max(-1.0, math.min(1.0, y.z))
    if s > 0.9999999 or s < -0.9999999 then
        -- pointing straight up or down: yaw and roll turn about the same axis, so roll is 0
        return s > 0 and 90.0 or -90.0, 0.0, deg(atan(x.y, x.x))
    end
    return deg(asin(s)), deg(atan(-x.z, z.z)), deg(atan(-y.x, y.y))
end

-- Turns v round the unit axis k.
function Space.spin(v, k, angle)
    local a = rad(angle)
    local c, s = cos(a), sin(a)
    return v * c + cross(k, v) * s + k * (dot(k, v) * (1 - c))
end

-- The basis of something put on a surface with this normal. The top points up on the sides of the car; on flat parts
-- it points away from the nearest end, so it reads the right way from where people look at it.
function Space.surface(normal, pos, upright, turn)
    local z = upright and vector3(0.0, 0.0, 1.0) or norm(normal)
    local ref
    if upright then ref = vector3(0.0, 1.0, 0.0)
    elseif math.abs(z.z) > 0.6 then ref = vector3(0.0, pos.y > 0.25 and -1.0 or 1.0, 0.0)
    else ref = vector3(0.0, 0.0, 1.0) end
    local y = norm(ref - z * dot(ref, z))
    if turn and turn ~= 0.0 then y = Space.spin(y, z, turn) end
    return cross(y, z), y, z
end

-- Mirror image across the car's centre line.
function Space.mirror(rx, ry, rz)
    local _, y, z = Space.toBasis(rx, ry, rz)
    y, z = vector3(-y.x, y.y, y.z), vector3(-z.x, z.y, z.z)
    return Space.toEuler(cross(y, z), y, z)
end

function Space.toLocal(veh, p)
    return GetOffsetFromEntityGivenWorldCoords(veh, p.x, p.y, p.z)
end

function Space.toWorld(veh, p)
    return GetOffsetFromEntityInWorldCoords(veh, p.x, p.y, p.z)
end
