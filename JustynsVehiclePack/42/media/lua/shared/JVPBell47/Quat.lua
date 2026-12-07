-- Rotation maths for the attitude hold. Pure Lua, no game calls.
--
-- A rotation is four numbers w, x, y, z passed and returned as plain values (no tables, so the
-- flight tick allocates nothing). Axes are Bullet's: x, y = up, z. A vehicle's own axes in that
-- frame are +x = its LEFT side, +y = up, +z = its nose.

require "JVPBell47/Config"

local Q = {}
JVPBell47.Quat = Q

local sqrt, sin, cos, abs = math.sqrt, math.sin, math.cos, math.abs
-- Kahlua has math.atan2; desktop Lua 5.3+ (the test harness) only has two-argument atan.
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
Q.atan2 = atan2

function Q.normalize(w, x, y, z)
    local l = sqrt(w * w + x * x + y * y + z * z)
    if l < 1e-6 then return 1, 0, 0, 0 end
    return w / l, x / l, y / l, z / l
end

-- a then b is mul(b, a): the product applies its right-hand factor first.
function Q.mul(aw, ax, ay, az, bw, bx, by, bz)
    return aw * bw - ax * bx - ay * by - az * bz,
           aw * bx + ax * bw + ay * bz - az * by,
           aw * by - ax * bz + ay * bw + az * bx,
           aw * bz + ax * by - ay * bx + az * bw
end

function Q.conj(w, x, y, z)
    return w, -x, -y, -z
end

-- Rotate the vector (vx, vy, vz).
function Q.rotate(w, x, y, z, vx, vy, vz)
    local tx = 2 * (y * vz - z * vy)
    local ty = 2 * (z * vx - x * vz)
    local tz = 2 * (x * vy - y * vx)
    return vx + w * tx + y * tz - z * ty,
           vy + w * ty + z * tx - x * tz,
           vz + w * tz + x * ty - y * tx
end

-- Heading about up, then pitch about the body's left axis (positive = nose DOWN), then roll
-- about the nose (positive = leaning to the RIGHT).
function Q.fromYawPitchRoll(yaw, pitch, roll)
    local cy, sy = cos(yaw / 2), sin(yaw / 2)
    local cp, sp = cos(pitch / 2), sin(pitch / 2)
    local cr, sr = cos(roll / 2), sin(roll / 2)
    return cy * cp * cr + sy * sp * sr,
           cy * sp * cr + sy * cp * sr,
           sy * cp * cr - cy * sp * sr,
           cy * cp * sr - sy * sp * cr
end

-- From the engine's forward and up vectors (both unit length, at right angles).
function Q.fromBasis(fx, fy, fz, ux, uy, uz)
    -- left = up x forward; the matrix columns are left, up, forward
    local lx, ly, lz = uy * fz - uz * fy, uz * fx - ux * fz, ux * fy - uy * fx
    local trace = lx + uy + fz
    local w, x, y, z
    if trace > 0 then
        local s = sqrt(trace + 1) * 2
        w, x, y, z = s / 4, (uz - fy) / s, (fx - lz) / s, (ly - ux) / s
    elseif lx > uy and lx > fz then
        local s = sqrt(1 + lx - uy - fz) * 2
        w, x, y, z = (uz - fy) / s, s / 4, (ux + ly) / s, (fx + lz) / s
    elseif uy > fz then
        local s = sqrt(1 + uy - lx - fz) * 2
        w, x, y, z = (fx - lz) / s, (ux + ly) / s, s / 4, (fy + uz) / s
    else
        local s = sqrt(1 + fz - lx - uy) * 2
        w, x, y, z = (ly - ux) / s, (fx + lz) / s, (fy + uz) / s, s / 4
    end
    return Q.normalize(w, x, y, z)
end

-- The rotation as axis x angle (radians), always the short way round.
function Q.rotationVector(w, x, y, z)
    local sign = 1
    if w < 0 then sign = -1 end
    local l = sqrt(x * x + y * y + z * z)
    local k = 2
    if l > 1e-5 then k = 2 * atan2(l, abs(w)) / l end
    k = k * sign
    return k * x, k * y, k * z
end

-- Average turn rate (rad/s, world axes) that carries `before` into `now` in dt seconds.
function Q.rate(nw, nx, ny, nz, bw, bx, by, bz, dt)
    local cw, cx, cy, cz = Q.conj(bw, bx, by, bz)
    local dw, dx, dy, dz = Q.mul(nw, nx, ny, nz, cw, cx, cy, cz)
    local rx, ry, rz = Q.rotationVector(dw, dx, dy, dz)
    return rx / dt, ry / dt, rz / dt
end

-- A part model's `rotate` (degrees) that makes the game draw its mesh turned `spinDeg` about an
-- axis through the part's origin that leans `cantDeg` up from the mesh's +x toward its +y - the
-- JVPBell47's tail rotor, whose axis is canted (CFG.TAIL_CANT). Turning about plain x instead would
-- make the disc wobble by the cant.
--   The turn, in the MESH frame: M = Rz(cant) Rx(spin) Rz(-cant) - lay the axis flat onto x, spin
--   about x, stand it back up. (Rz(c) turns +x toward +y.)
--   The game draws a part model with Quaternionf.rotationXYZ(x, -y, -z) of its rotate - the matrix
--   Rx(a) Ry(b) Rz(c) for rotate = (a, -b, -c) - in that same mesh frame (BaseVehicle bytecode;
--   memory pz-part-model-rotation-order). So M is split into those three angles:
--   b = asin(m02), a = atan2(-m12, m22), c = atan2(-m01, m00), and handed back as (a, -b, -c).
-- With cantDeg 0 this is (spin, 0, 0): exactly the Nightfang's tail rotor.
-- Plain numbers in and out (no tables): it runs every drawn frame.
function Q.cantedSpin(spinDeg, cantDeg)
    local c, t = math.rad(cantDeg), math.rad(spinDeg)
    local cc, sc, ct, st = cos(c), sin(c), cos(t), sin(t)
    local m00 = cc * cc + sc * sc * ct
    local m01 = cc * sc * (1 - ct)
    local m02 = sc * st
    local m12 = -cc * st
    local m22 = ct
    if m02 > 1 then m02 = 1 elseif m02 < -1 then m02 = -1 end
    local a = atan2(-m12, m22)
    local b = math.asin(m02)
    local c2 = atan2(-m01, m00)
    return math.deg(a), -math.deg(b), -math.deg(c2)
end

-- Wrap an angle into (-pi, pi]. No % here: Kahlua's modulo keeps the sign of the dividend.
function Q.wrap(a)
    local two = 2 * math.pi
    a = a - math.floor((a + math.pi) / two) * two
    return a
end

return Q
