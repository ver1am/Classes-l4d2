RegisterConfig("soldier.hs_ammo",         1);
RegisterConfig("soldier.duration",        7.0);
RegisterConfig("soldier.cooldown",        40.0);
RegisterConfig("soldier.hs_cd_reduce",    1.5);
RegisterConfig("soldier.firerate_mult",   0.70);
RegisterConfig("soldier.bot_min_zombies", 10);
RegisterConfig("soldier.bot_radius",      550.0);
RegisterBind("soldier.bind_overdrive",    IN_USE | IN_ZOOM);

function Soldier_GetDescription()
{
    local frMult = GetCfg("soldier.firerate_mult");
    if (frMult < 0.1) frMult = 0.1;
    local bonusPct = ((1.0 / frMult - 1.0) * 100.0 + 0.5).tointeger();

    return format(
        "%s Bullet Storm: %ss bottomless clip & +%d%% fire rate (%ss CD). Headshots: +%d ammo & -%ss CD.",
        GetBindsText(GetCfg("soldier.bind_overdrive")),
        GetCfg("soldier.duration").tostring(),
        bonusPct,
        GetCfg("soldier.cooldown").tostring(),
        GetCfg("soldier.hs_ammo"),
        GetCfg("soldier.hs_cd_reduce").tostring()
    );
}

function Soldier_GetScope(player)
{
    return GetScopedState(player, "soldier", {
        S_OverdriveEnd = 0.0,
        S_CooldownEnd = 0.0,
        S_OverdriveActive = false,
        S_CdNotified = true,
        S_LastScaledAtk = 0.0
    });
}

function Soldier_ResetState(stub = null)
{
    local player = GetClassSurvivor(SOLDIER_CLASS_ID);
    if (player == null || !player.IsValid()) return;

    local scope = Soldier_GetScope(player);
    scope.S_OverdriveActive = false;
    scope.S_OverdriveEnd = 0.0;
    scope.S_CooldownEnd = 0.0;
    scope.S_CdNotified = true;
    scope.S_LastScaledAtk = 0.0;
}

function Soldier_ActivateOverdrive(player, scope)
{
    local weapon = GetInventoryItemInSlot(player, 0);
    if (weapon == null || !weapon.IsValid())
    {
        NotifyDeny(player, "Soldier");
        return false;
    }

    local dur = GetCfg("soldier.duration");
    local cd = GetCfg("soldier.cooldown");
    local now = Time();
    scope.S_OverdriveActive = true;
    scope.S_OverdriveEnd = now + dur;
    scope.S_CooldownEnd = now + cd;
    scope.S_CdNotified = false;
    scope.S_LastScaledAtk = 0.0;

    local maxClip = weapon.GetMaxClip1();
    if (maxClip > 0)
        NetProps.SetPropInt(weapon, "m_iClip1", maxClip);

    if (!IsPlayerABot(player))
    {
        SpawnParticle("electrical_arc_01_system", player.GetOrigin(), QAngle(0, 0, 0), 0.5);
        EmitSoundOnClient("Player.AwardUpgrade", player);
        ClassSay(player, "Soldier", "Bullet Storm activated! (\x05" + dur.tostring() + "s\x01)");
    }

    return true;
}

function Soldier_OnButtonPressed(params)
{
    local player = params.player;
    if (!IsPlayerSafe(player) || !IsBindPressed(params.cur, params.pressed, GetCfg("soldier.bind_overdrive")))
        return;

    local scope = Soldier_GetScope(player);
    local now = Time();
    if (!scope.S_OverdriveActive)
    {
        if (now >= scope.S_CooldownEnd)
            Soldier_ActivateOverdrive(player, scope);
        else
            NotifyCooldown(player, "Soldier", "Ability", scope.S_CooldownEnd - now);
    }
}

function Soldier_Update(stub)
{
    local player = GetClassSurvivor(SOLDIER_CLASS_ID);
    if (player == null || !player.IsValid()) return;

    local scope = Soldier_GetScope(player);
    local now = Time();

    if (!scope.S_OverdriveActive && !scope.S_CdNotified && now >= scope.S_CooldownEnd)
    {
        scope.S_CdNotified = true;
        if (!IsPlayerABot(player) && !player.IsDead())
        {
            EmitSoundOnClient("Player.PickupWeapon", player);
            ClassSay(player, "Soldier", format(
                "Bullet Storm ready! %s",
                GetBindsText(GetCfg("soldier.bind_overdrive"))
            ));
        }
    }

    if (!scope.S_OverdriveActive)
        return;

    if (now >= scope.S_OverdriveEnd || !IsPlayerSafe(player))
    {
        scope.S_OverdriveActive = false;
        if (!IsPlayerABot(player) && !player.IsDead())
            ClassSay(player, "Soldier", "Bullet Storm ended.");
        return;
    }

    local activeWep = GetHoldingWeaponByName(player, null);
    local primaryWep = GetInventoryItemInSlot(player, 0);

    if (activeWep != null && activeWep == primaryWep)
    {
        local cls = activeWep.GetClassname();

        if (cls != "weapon_grenade_launcher" && cls != "weapon_rifle_m60")
        {
            local maxClip = activeWep.GetMaxClip1();
            if (maxClip > 0 && activeWep.Clip1() < maxClip)
                NetProps.SetPropInt(activeWep, "m_iClip1", maxClip);
        }

        local nextAtk = NetProps.GetPropFloat(activeWep, "m_flNextPrimaryAttack");
        if (nextAtk > now && nextAtk != scope.S_LastScaledAtk)
        {
            local frMult = GetCfg("soldier.firerate_mult");
            if (frMult < 0.1) frMult = 0.1;
            local delay = nextAtk - now;
            local scaledNext = now + (delay * frMult);
            NetProps.SetPropFloat(activeWep, "m_flNextPrimaryAttack", scaledNext);
            scope.S_LastScaledAtk = scaledNext;
        }
    }
}

function Soldier_AmmosHS(params)
{
    local killer = ("attacker" in params) ? GetPlayerFromUserID(params.attacker) : null;
    if (killer == null || !killer.IsValid() || GetPlayerClass(killer) != SOLDIER_CLASS_ID)
        return;

    if (!("headshot" in params) || !params.headshot)
        return;

    local scope = Soldier_GetScope(killer);
    local now = Time();

    if (!scope.S_OverdriveActive && scope.S_CooldownEnd > now)
    {
        scope.S_CooldownEnd -= GetCfg("soldier.hs_cd_reduce");
        if (scope.S_CooldownEnd < now)
            scope.S_CooldownEnd = now;
    }

    local weapon = GetHoldingWeaponByName(killer, null);
    if (weapon == null || !weapon.IsValid())
        return;

    local ammoGain = GetCfg("soldier.hs_ammo");
    local maxClip = weapon.GetMaxClip1();
    local currentClip = weapon.Clip1();

    if (maxClip > 0)
    {
        if (currentClip < maxClip)
        {
            local newClip = currentClip + ammoGain;
            if (newClip > maxClip)
                newClip = maxClip;
            NetProps.SetPropInt(weapon, "m_iClip1", newClip);
        }
        else
        {
            local ammoType = NetProps.GetPropInt(weapon, "m_iPrimaryAmmoType");
            if (ammoType >= 0)
            {
                local curReserve = NetProps.GetPropIntArray(killer, "m_iAmmo", ammoType);
                NetProps.SetPropIntArray(killer, "m_iAmmo", curReserve + ammoGain, ammoType);
            }
        }
    }
}

function Soldier_BotLogic(bot)
{
    if (!IsPlayerSafe(bot)) return;

    local scope = Soldier_GetScope(bot);
    local now = Time();
    if (scope.S_OverdriveActive || now < scope.S_CooldownEnd)
        return;

    local primaryWep = GetInventoryItemInSlot(bot, 0);
    if (primaryWep == null || GetHoldingWeaponByName(bot, null) != primaryWep)
        return;

    if (CountZombiesAround(bot, GetCfg("soldier.bot_radius")) >= GetCfg("soldier.bot_min_zombies"))
        Soldier_ActivateOverdrive(bot, scope);
}