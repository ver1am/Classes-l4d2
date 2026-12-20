function TraceLineFast(startPos,endPos,ignoreent,mask) {
    local trace = {
        start = startPos,
        end = endPos,
        mask = mask
    };

    if (ignoreent != null)
    {
        trace.ignore <- ignoreent;
    }

    TraceLine(trace);

    return trace;
}

// CONTENTS_SOLID (1) | CONTENTS_WINDOW (2) | CONTENTS_GRATE (8) | CONTENTS_MOVEABLE (16384)
function TraceLineAtAim(player,ignoresmask, maxDist = 1000.0) {
    local startPos = player.EyePosition();

    return TraceLineFast(startPos,startPos + (player.EyeAngles().Forward() * maxDist)
						,player,ignoresmask);
}

function IsAimingAtPoint(player, targetPos, maxDist = 150.0, radius = 28.0)
{
    local eyePos = player.EyePosition();
    local eyeDir = player.EyeAngles().Forward();
    local toTarget = targetPos - eyePos;

    // Проекция на луч взгляда (насколько далеко вперёд по прицелу)
    local forwardDist = toTarget.Dot(eyeDir);
    if (forwardDist < 0.0 || forwardDist > maxDist)
        return false;

    // Ближайшая точка на луче прицела к центру объекта
    local closestPoint = eyePos + (eyeDir * forwardDist);
    return (targetPos - closestPoint).LengthSqr() <= (radius * radius);
}

// params.startPos
// params.endPos
// params.maxSteps
// params.startignoredEnt (null или CBaseEntity)
// params.targetEnt (опционально: сущность, на которой нужно остановить луч)
// params.mask (например, MASK_SHOT = 1174421507)
function TraceLinethrough(params, func)
{
    local startPos = params.startPos;
    local endPos = params.endPos;
    local ignoreEnt = ("startignoredEnt" in params) ? params.startignoredEnt : null;
    local targetEnt = ("targetEnt" in params) ? params.targetEnt : null;
    local maxSteps = ("maxSteps" in params) ? params.maxSteps : 8;
    local stepOffset = ("stepOffset" in params) ? params.stepOffset : 2.0;

    local dir = endPos - startPos;
    local totalDist = dir.Length();
    if (totalDist < 1.0) return;
    dir = dir * (1.0 / totalDist);

    for (local i = 0; i < maxSteps; i++)
    {
        local info = TraceLineFast(startPos, endPos, ignoreEnt, params.mask);

        if (!info.hit)
            break;

        if (targetEnt != null && info.enthit == targetEnt)
            break;

        if (info.enthit == null || !info.enthit.IsValid() || info.enthit.GetEntityIndex() == 0)
            break;

        if (func != null && func(info) == false)
            break;

        startPos = info.pos + (dir * stepOffset);
        ignoreEnt = info.enthit;

        if ((endPos - startPos).Dot(dir) <= 0.0)
            break;
    }
}

function GetClearSpan(origin, dir, maxHalfDist, ignoreEnt = null, inset = 0.5, mask = MASK_SHOT)
{
    local lenSq = dir.LengthSqr();
    if (lenSq < 0.0001) return null;
    dir = dir * (1.0 / sqrt(lenSq));

    local t1 = TraceLineFast(origin, origin - (dir * maxHalfDist), ignoreEnt, mask);
    local t2 = TraceLineFast(origin, origin + (dir * maxHalfDist), ignoreEnt, mask);

    local p1 = t1.hit ? (t1.pos + (dir * inset)) : (origin - (dir * (maxHalfDist - inset)));
    local p2 = t2.hit ? (t2.pos - (dir * inset)) : (origin + (dir * (maxHalfDist - inset)));

    return {
        p1 = p1,
        p2 = p2,
        center = (p1 + p2) * 0.5,
        length = (p2 - p1).Length(),
        hit1 = t1.hit,
        hit2 = t2.hit
    };
}

function GetEntitySpan(ent, heightOffset = 0.0, extraReach = 16.0, inset = 0.5, mask = MASK_SHOT)
{
    if (ent == null || !ent.IsValid()) return null;

    local mins = NetProps.GetPropVector(ent, "m_Collision.m_vecMins");
    local maxs = NetProps.GetPropVector(ent, "m_Collision.m_vecMaxs");
    if (mins == null || maxs == null) return null;

    local sizeX = fabs(maxs.x - mins.x);
    local sizeY = fabs(maxs.y - mins.y);

    local ang = ent.GetAngles();
    local dir = (sizeX >= sizeY) ? ang.Forward() : ang.Left();
    local halfLen = ((sizeX >= sizeY) ? sizeX : sizeY) * 0.5;

    dir = Vector(dir.x, dir.y, 0.0);
    if (dir.LengthSqr() < 0.0001 || halfLen <= 1.0) return null;

    local center = ent.GetCenter();
    local mid = Vector(center.x, center.y, center.z + heightOffset);

    return GetClearSpan(mid, dir, halfLen + extraReach, ent, inset, mask);
}

function NormalizeFlat(vec)
{
    local flat = Vector(vec.x, vec.y, 0.0);
    local lenSq = flat.LengthSqr();
    if (lenSq < 0.0001)
        return null;

    return flat * (1.0 / sqrt(lenSq));
}

function RotatePointZ(pt, origin, deg)
{
    local rad = deg * DEG_TO_RAD;
    local s = sin(rad);
    local c = cos(rad);
    local dx = pt.x - origin.x;
    local dy = pt.y - origin.y;
    return Vector(
        origin.x + dx * c - dy * s,
        origin.y + dx * s + dy * c,
        pt.z
    );
}