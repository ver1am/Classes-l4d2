RegisterConfig("officer.max_lasers",        2);
RegisterConfig("officer.laser_max_len",     75.0);
RegisterConfig("officer.mark_duration",     15.0);
RegisterConfig("officer.alarm_cd",          4.0);
RegisterBind("officer.bind_spot",           IN_ZOOM);
RegisterBind("officer.bind_laser",          IN_DUCK | IN_USE);
RegisterConfig("officer.spot_cd",           10.0);
RegisterConfig("officer.spot_max_dist",     2500.0);
RegisterConfig("officer.marked_dmg_mult",   1.20);
RegisterConfig("officer.bot_door_radius",   100.0);
RegisterConfig("officer.bot_laser_spacing", 500.0);

const O_AUREDCOLORZOMBIES  = 10395391;
const O_AUREDCOLORSPECIALS = 255;
const O_AUREDCOLORWITCH    = 15875987;
const O_AUREDCOLORTANK     = 16226757;

::OfficerActiveLasers <- [];
::OfficerSettingLaser <- false;
::OfficerTempLaser    <- null;
::OfficerLastAlarm    <- -999.0;
::OfficerLastSpot     <- -999.0;
::Officerdoors        <- [];

function Officer_GetDescription()
{
    return format(
        "%s Place laser tripwire (max %d, highlights %ss). %s Spot Special/Witch/Tank (%ss CD). Marked enemies take +%d%% damage.",
        GetBindsText(GetCfg("officer.bind_laser")),
        GetCfg("officer.max_lasers"),
        GetCfg("officer.mark_duration").tostring(),
        GetBindsText(GetCfg("officer.bind_spot")),
        GetCfg("officer.spot_cd").tostring(),
        ((GetCfg("officer.marked_dmg_mult") - 1.0) * 100 + 0.5).tointeger()
    );
}

function Officer_AddActiveLaser(laserObj)
{
    for (local i = ::OfficerActiveLasers.len() - 1; i >= 0; i--)
    {
        local item = ::OfficerActiveLasers[i];
        if (!IsBeamValid(item))
        {
            DestroyBeam(item);
            ::OfficerActiveLasers.remove(i);
        }
    }

    local maxLasers = GetCfg("officer.max_lasers");
    if (maxLasers <= 0)
    {
        DestroyBeam(laserObj);
        return;
    }

    while (::OfficerActiveLasers.len() >= maxLasers)
    {
        local oldest = ::OfficerActiveLasers.remove(0);
        DestroyBeam(oldest);
    }

    ::OfficerActiveLasers.append(laserObj);
}

function Officer_ClearAllLasers()
{
    foreach (item in ::OfficerActiveLasers)
        DestroyBeam(item);
    ::OfficerActiveLasers.clear();
}

function Officer_PlayAlarmSound()
{
    local now = Time();
    if ((now - ::OfficerLastAlarm) < GetCfg("officer.alarm_cd"))
        return;

    ::OfficerLastAlarm = now;
    PlaySoundToTeam(TEAM_SURVIVOR, "Buttons.snd37");
}

function Officer_MarkTarget(ent, allowCommons = true, playAlarm = false)
{
    if (ent == null || !ent.IsValid())
        return false;

    local type = GetInfectedType(ent);
    if (type == null)
        return false;

    local markDur = GetCfg("officer.mark_duration");

    if (type == "common")
    {
        if (!allowCommons)
            return false;
        RequestEntityGlow(ent, "officer", 1, 0, O_AUREDCOLORZOMBIES, markDur);
    }
    else if (type == "witch")
    {
        RequestEntityGlow(ent, "officer", 1, 0, O_AUREDCOLORWITCH, markDur);
    }
    else if (type == "special")
    {
        RequestEntityGlow(ent, "officer", 1, 0, O_AUREDCOLORSPECIALS, markDur);
    }
    else if (type == "tank")
    {
        RequestEntityGlow(ent, "officer", 1, 0, O_AUREDCOLORTANK, markDur);
    }
    else
    {
        return false;
    }

    local state = GetScopedState(ent, "officer");
    state.markedUntil <- Time() + markDur;

    if (playAlarm)
        Officer_PlayAlarmSound();

    return true;
}

function Officer_TrySpotTarget(player)
{
    local now = Time();
    if ((now - ::OfficerLastSpot) < GetCfg("officer.spot_cd"))
        return;

    local eyePos = player.EyePosition();
    local endPos = eyePos + (player.EyeAngles().Forward() * GetCfg("officer.spot_max_dist"));

    TraceLinethrough({
        startPos        = eyePos,
        endPos          = endPos,
        maxSteps        = 3,
        stepOffset      = 8.0,
        startignoredEnt = player,
        mask            = MASK_SHOT
    }, function(tr) {
        local type = GetInfectedType(tr.enthit);
        if (type == "special" || type == "tank" || type == "witch")
        {
            if (Officer_MarkTarget(tr.enthit, false, false))
            {
                ::OfficerLastSpot = now;
                EmitSoundOnClient("Buttons.snd37", player);
            }
            return false;
        }
        return (type == "common");
    });
}

function Officer_doorsparse(stub)
{
    ::Officerdoors.clear();
    local maxLen = GetCfg("officer.laser_max_len");
    local ent = null;
    while ((ent = Entities.FindByClassname(ent, "prop_door_rotating")) != null)
    {
        local span = GetEntitySpan(ent, -10.0);
        if (span == null) continue;

        local hinge = ent.GetOrigin();
        local center = span.center;

        if (NetProps.HasProp(ent, "m_angRotationClosed"))
        {
            local closedAng = NetProps.GetPropVector(ent, "m_angRotationClosed");
            local curAng = ent.GetAngles();
            local deltaYaw = closedAng.y - curAng.y;
            while (deltaYaw > 180.0) deltaYaw -= 360.0;
            while (deltaYaw < -180.0) deltaYaw += 360.0;

            if (fabs(deltaYaw) > 5.0)
                center = RotatePointZ(center, hinge, deltaYaw);
        }

        local p1 = Vector(hinge.x, hinge.y, center.z);
        local p2 = Vector(
            hinge.x + (center.x - hinge.x) * 2.0,
            hinge.y + (center.y - hinge.y) * 2.0,
            center.z
        );
        local length = (p2 - p1).Length();

        if (length >= 25.0 && length <= maxLen)
        {
            ::Officerdoors.append({
                ent = ent,
                p1 = p1,
                p2 = p2,
                center = center,
                length = length,
                lastUsedTime = -999.0
            });
        }
    }
}

function Officer_BotLogic(bot)
{
    if (!IsPlayerSafe(bot))
        return;

    local now = Time();
    local botPos = bot.GetOrigin();
    local bestDoor = null;
    local bestDist = GetCfg("officer.bot_door_radius");

    foreach (i, door in ::Officerdoors)
    {
        local dist = (botPos - door.center).Length();
        if ((now - door.lastUsedTime) < 25.0) continue;

        if (door.ent != null && door.ent.IsValid())
        {
            if (NetProps.GetPropInt(door.ent, "m_eDoorState") == DOOR_STATE_CLOSED) continue;
        }

        if (dist < bestDist)
        {
            bestDist = dist;
            bestDoor = door;
        }
    }

    if (bestDoor != null)
    {
        local minSpacing = GetCfg("officer.bot_laser_spacing");
        foreach (item in ::OfficerActiveLasers)
        {
            if (item != null && IsBeamValid(item))
            {
                if ((botPos - item.beam.GetOrigin()).Length() < minSpacing)
                    return;
            }
        }
        local laserObj = SpawnBeam(bestDoor.p1, bestDoor.p2, {
            prefix   = "officer_laser_",
            color    = "255 0 0",
            width    = "2",
            texture  = LASER_BEAM_SPRITE_SPR,
            useLaser = true
        });
        if (laserObj != null)
        {
            Officer_AddActiveLaser(laserObj);
            bestDoor.lastUsedTime = now;
        }
    }
}

function Officer_OnRoundStart(stub)
{
    ::OfficerSettingLaser = false;
    ::OfficerLastAlarm = -999.0;
    ::OfficerLastSpot = -999.0;
    Officer_ClearAllLasers();
    DestroyBeam(::OfficerTempLaser);
    ::OfficerTempLaser = null;
    Officer_doorsparse(stub);
}

function Officer_OnButtonPressed(params)
{
    local player = params.player;
    if (!IsPlayerSafe(player))
        return;

    if (IsBindPressed(params.cur, params.pressed, GetCfg("officer.bind_spot")))
        Officer_TrySpotTarget(player);

    if (::OfficerSettingLaser)
    {
        if (IsBindPressed(params.cur, params.pressed, IN_DUCK))
        {
            ::OfficerSettingLaser = false;
            DestroyBeam(::OfficerTempLaser);
            ::OfficerTempLaser = null;
        }
        return;
    }

    if (IsBindPressed(params.cur, params.pressed, GetCfg("officer.bind_laser")))
    {
        local hitpos = TraceLineAtAim(player, MASK_PHYSICS).pos;
        if (hitpos != null)
        {
            local distance = (hitpos - player.EyePosition()).Length();
            if (distance <= GetCfg("officer.laser_max_len") * 2)
            {
                ::OfficerTempLaser = SpawnBeam(hitpos, hitpos, {
                    prefix   = "officer_laser_",
                    color    = "0 0 255",
                    width    = "2",
                    texture  = LASER_BEAM_SPRITE_SPR,
                    useLaser = true
                });
                if (::OfficerTempLaser != null)
                    ::OfficerSettingLaser = true;
            }
        }
    }
}

function Officer_OnButtonReleased(params)
{
    local player = params.player;
    if (!::OfficerSettingLaser || !IsPlayerSafe(player))
        return;

    local laserBind = GetCfg("officer.bind_laser");
    local releaseMask = (laserBind & IN_USE) ? IN_USE : laserBind;

    if (IsBindReleased(params.cur, params.released, releaseMask))
    {
        ::OfficerSettingLaser = false;

        local hitpos = TraceLineAtAim(player, MASK_PHYSICS).pos;
        if (hitpos != null && IsBeamValid(::OfficerTempLaser))
        {
            local startPos = ::OfficerTempLaser.beam.GetOrigin();
            local distance = (hitpos - startPos).Length();

            if (distance >= 5.0 && distance <= GetCfg("officer.laser_max_len"))
            {
                local finishedLaser = ::OfficerTempLaser;
                ::OfficerTempLaser = null;

                SetBeamEnd(finishedLaser, hitpos);
                SetBeamColor(finishedLaser, "255 0 0");
                Officer_AddActiveLaser(finishedLaser);
                return;
            }
        }

        DestroyBeam(::OfficerTempLaser);
        ::OfficerTempLaser = null;
    }
}

function Officer_Update(stub)
{
    local player = GetClassSurvivor(OFFICER_CLASS_ID);

    if (!IsPlayerSafe(player) || IsPlayerABot(player))
    {
        if (::OfficerSettingLaser)
        {
            ::OfficerSettingLaser = false;
            DestroyBeam(::OfficerTempLaser);
            ::OfficerTempLaser = null;
        }
        return;
    }

    if (IsBeamValid(::OfficerTempLaser))
    {
        local hitpos = TraceLineAtAim(player, MASK_PHYSICS).pos;
        if (hitpos != null)
        {
            local startPos = ::OfficerTempLaser.beam.GetOrigin();
            local distance = (hitpos - startPos).Length();
            local newColor = (distance >= 5.0 && distance <= GetCfg("officer.laser_max_len")) ? "0 255 0" : "0 0 255";
            SetBeamColor(::OfficerTempLaser, newColor);
            SetBeamEnd(::OfficerTempLaser, hitpos);
        }
    }
}

function Officer_handling(info)
{
    Officer_MarkTarget(info.enthit, true, true);
}

function Officer_Laserhitcheck(stub)
{
    for (local i = ::OfficerActiveLasers.len() - 1; i >= 0; i--)
    {
        local item = ::OfficerActiveLasers[i];
        if (!IsBeamValid(item))
        {
            DestroyBeam(item);
            ::OfficerActiveLasers.remove(i);
            continue;
        }

        TraceLinethrough({
            startPos        = item.beam.GetOrigin(),
            endPos          = item.endTarget.GetOrigin(),
            maxSteps        = 8,
            startignoredEnt = item.beam,
            targetEnt       = item.endTarget,
            mask            = MASK_SHOT
        }, Officer_handling);
    }
}

function Officer_ModifyDamage(damageTable)
{
    local victim = damageTable.Victim;
    if (victim == null || !victim.IsValid())
        return;

    local attacker = damageTable.Attacker;
    if (attacker == null || !attacker.IsValid() || !attacker.IsPlayer() || !attacker.IsSurvivor())
        return;

    local state = GetExistingScopedState(victim, "officer");
    if (state != null && "markedUntil" in state && Time() <= state.markedUntil)
        damageTable.DamageDone *= GetCfg("officer.marked_dmg_mult");
}

function Officer_ResetState(stub = null)
{
    ::OfficerSettingLaser = false;
    ::OfficerLastAlarm = -999.0;
    ::OfficerLastSpot = -999.0;
    Officer_ClearAllLasers();
    DestroyBeam(::OfficerTempLaser);
    ::OfficerTempLaser = null;
}