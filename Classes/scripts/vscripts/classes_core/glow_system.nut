::GlowRequests <- {}; // [entIndex] = { ent = handle, activeSource = null, sources = {} }
function ResetEntityGlowProps(ent)
{
    if (ent == null || !ent.IsValid() || !NetProps.HasProp(ent, "m_Glow.m_iGlowType"))
        return;

    NetProps.SetPropInt(ent, "m_Glow.m_iGlowType", 0);
    NetProps.SetPropInt(ent, "m_Glow.m_nGlowRange", 0);
    NetProps.SetPropInt(ent, "m_Glow.m_nGlowRangeMin", 0);
    NetProps.SetPropInt(ent, "m_Glow.m_glowColorOverride", 0);
}

function IsAliveEnt(ent) {
    local cls = ent.GetClassname();
    return cls == "player" || cls == "infected" || cls == "witch";
}

function ApplyBestEntityGlow(idx)
{
    if (!(idx in ::GlowRequests))
        return;

    local entry = ::GlowRequests[idx];
    local ent = entry.ent;

    if (ent == null || !ent.IsValid() || (IsAliveEnt(ent) && NetProps.GetPropInt(ent, "m_lifeState") != 0)) {
        if (ent != null && ent.IsValid() && !IsScavengeEntity(ent))
            ResetEntityGlowProps(ent);
        delete ::GlowRequests[idx];
        return;
    }

    local bestSource = null;
    local bestData = null;

    local now = Time();
    local expired = [];
    foreach (src, data in entry.sources) {
        if ("expire" in data && now >= data.expire) {
            expired.append(src);
            continue;
        }
        if (bestData == null || data.priority > bestData.priority) {
            bestSource = src;
            bestData = data;
        }
    }
    foreach (src in expired) {
        delete entry.sources[src];
        if (entry.activeSource == src) entry.activeSource = null;
    }

    if (bestData == null) {
        if (!IsScavengeEntity(ent)) ResetEntityGlowProps(ent);
        delete ::GlowRequests[idx];
        return;
    }

    if (entry.activeSource == bestSource && entry.appliedColor == bestData.color)
        return;

    entry.activeSource = bestSource;
    entry.appliedColor = bestData.color;
    NetProps.SetPropInt(ent, "m_Glow.m_iGlowType", 3);
    NetProps.SetPropInt(ent, "m_Glow.m_nGlowRange", bestData.radius.tointeger());
    NetProps.SetPropInt(ent, "m_Glow.m_nGlowRangeMin", 0);
    NetProps.SetPropInt(ent, "m_Glow.m_glowColorOverride", bestData.color);
}

function RequestEntityGlow(ent, source, priority, radius, color, duration = 0.0)
{
    if (ent == null || !ent.IsValid() || IsScavengeEntity(ent))
        return;

    if (!NetProps.HasProp(ent, "m_Glow.m_iGlowType"))
        return;

    local idx = ent.GetEntityIndex();
    if (!(idx in ::GlowRequests)) {
        ::GlowRequests[idx] <- {
            ent = ent,
            activeSource = null,
            appliedColor = null,
            sources = {}
        };
    }

    ::GlowRequests[idx].sources[source] <- {
        priority = priority,
        radius = radius,
        color = color
    };

    if (duration > 0.0) {
        ::GlowRequests[idx].sources[source].expire <- Time() + duration;
    }

    ApplyBestEntityGlow(idx);
}

function ReleaseEntityGlow(entOrIdx, source)
{
    local idx = (typeof entOrIdx == "integer")
        ? entOrIdx
        : ((entOrIdx != null && entOrIdx.IsValid()) ? entOrIdx.GetEntityIndex() : null);

    if (idx == null || !(idx in ::GlowRequests))
        return;

    local entry = ::GlowRequests[idx];
    if (source in entry.sources)
        delete entry.sources[source];

    if (entry.activeSource == source)
        entry.activeSource = null;

    ApplyBestEntityGlow(idx);
}

function CleanupDroppedEntity(ent)
{
    if (ent == null || !ent.IsValid() || IsItemCarried(ent) || IsScavengeEntity(ent))
        return;

    if (!NetProps.HasProp(ent, "m_Glow.m_iGlowType"))
        return;

    local idx = ent.GetEntityIndex();
    if (idx in ::GlowRequests)
    {
        ::GlowRequests[idx].activeSource = null;
        ApplyBestEntityGlow(idx);
        return;
    }

    NetProps.SetPropInt(ent, "m_Glow.m_iGlowType", 0); // Clean for type 3
}

function UpdateProximityGlow(trackedTable, player, scanRadius, keepRadius, source, priority, glowRange, color, filterFunc)
{
    local validPlayer = (player != null && player.IsValid() && !player.IsDead() && !player.IsDying());
    local origin = validPlayer ? player.GetOrigin() : Vector(0, 0, 0);
    local keepDistSq = keepRadius * keepRadius;

    local toRemove = [];
    foreach (idx, ent in trackedTable)
    {
        if (!validPlayer || ent == null || !ent.IsValid() || IsItemCarried(ent) || (ent.GetOrigin() - origin).LengthSqr() > keepDistSq)
        {
            ReleaseEntityGlow(idx, source);
            toRemove.append(idx);
        }
    }

    foreach (idx in toRemove)
        delete trackedTable[idx];

    if (!validPlayer) return;

    local ent = null;
    while ((ent = Entities.FindInSphere(ent, origin, scanRadius)) != null)
    {
        if (!ent.IsValid() || !filterFunc(ent))
            continue;

        if (IsItemCarried(ent) || IsScavengeEntity(ent))
            continue;

        local idx = ent.GetEntityIndex();
        if (!(idx in trackedTable))
        {
            trackedTable[idx] <- ent;
            RequestEntityGlow(ent, source, priority, glowRange, color);
        }
    }
}

function CleanExpiredGlows()
{
    local now = Time();
    local toRemove = [];
    local toUpdate = [];

    foreach (idx, entry in ::GlowRequests)
    {
        local ent = entry.ent;
        if (ent == null || !ent.IsValid() || (IsAliveEnt(ent) && NetProps.GetPropInt(ent, "m_lifeState") != 0))
        {
            if (ent != null && ent.IsValid() && !IsScavengeEntity(ent))
                ResetEntityGlowProps(ent);
            toRemove.append(idx);
            continue;
        }

        foreach (src, data in entry.sources)
        {
            if ("expire" in data && now >= data.expire)
            {
                toUpdate.append(idx);
                break;
            }
        }
    }

    foreach (idx in toRemove)
        delete ::GlowRequests[idx];

    foreach (idx in toUpdate)
        ApplyBestEntityGlow(idx);
}