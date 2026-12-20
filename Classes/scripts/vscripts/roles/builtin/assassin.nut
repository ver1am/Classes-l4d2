RegisterConfig("assassin.conf_kill_melee",   3);
RegisterConfig("assassin.conf_kill_special", 20);
RegisterConfig("assassin.conf_loss_hit",     3);
RegisterConfig("assassin.conf_loss_special", 10);
RegisterConfig("assassin.conf_loss_grab",    25);
RegisterConfig("assassin.conf_loss_incap",   50);
RegisterConfig("assassin.hit_loss_throttle", 1.0);
RegisterConfig("assassin.max_speed_boost",   1.20);
RegisterConfig("assassin.max_confidence",    100);
RegisterConfig("assassin.hitrun_temp_hp",    2.0);
RegisterConfig("assassin.hitrun_duration",   1.5);
RegisterBind("assassin.bind_dash",           IN_ZOOM);
RegisterConfig("assassin.dash_cost",         10);
RegisterConfig("assassin.dash_cd",           7.5);
RegisterConfig("assassin.dash_force",        470.0);
RegisterConfig("assassin.regen_divisor",     100.0);

function Assassin_GetDescription()
{
    return format(
        "Melee kills grant +%d%% Confidence (+%d%% Specials/Witch), +%d temp HP & %ss no hit-slow. Up to +%d%% move speed. %s Dash (-%d%% Conf, %ss CD).",
        GetCfg("assassin.conf_kill_melee"),
        GetCfg("assassin.conf_kill_special"),
        GetCfg("assassin.hitrun_temp_hp").tointeger(),
        GetCfg("assassin.hitrun_duration").tostring(),
        ((GetCfg("assassin.max_speed_boost") - 1.0) * 100 + 0.5).tointeger(),
        GetBindsText(GetCfg("assassin.bind_dash")),
        GetCfg("assassin.dash_cost"),
        GetCfg("assassin.dash_cd").tostring()
    );
}

function Assassin_IsMeleeKill(killer, params)
{
    if ("blast" in params && params.blast)
        return false;

    if ("weapon" in params && typeof params.weapon == "string" && params.weapon != "")
    {
        local w = params.weapon.tolower();
        return (w == "melee" || w == "chainsaw");
    }

    return (IsHoldingWeaponByName(killer, "weapon_melee") ||
            IsHoldingWeaponByName(killer, "weapon_chainsaw"));
}

function Assassin_GetScope(player)
{
    return GetScopedState(player, "assassin", {
        A_HitRunEnd       = 0.0,
        A_DashCooldownEnd = 0.0,
        A_DashCdEndChat   = true
    });
}

function Assassin_GetConfidence(player)
{
    if (player == null || !player.IsValid())
        return 0;

    local key = GetSurvivorKey(player);
    if (!(key in ::ClassesStatus.survivors) || !("Confidence" in ::ClassesStatus.survivors[key]))
        return 0;

    return ::ClassesStatus.survivors[key].Confidence;
}

function Assassin_TriggerHitAndRun(player)
{
    local scope = Assassin_GetScope(player);
    scope.A_HitRunEnd = Time() + GetCfg("assassin.hitrun_duration");

    if (CheckThrottle(scope, "_nextHitRunHeal", 0.45))
        GiveTempHealth(player, GetCfg("assassin.hitrun_temp_hp"));

    ClearHitSlowdown(player);
}

function Assasin_incap(params)
{
    local victim = GetPlayerFromUserID(params.userid);
    if (victim != null && victim.IsValid() && GetPlayerClass(victim) == ASSASSIN_CLASS_ID)
        AssasinConfidenceChange(victim, -GetCfg("assassin.conf_loss_incap"));
}

function Assassin_OnSurvivorGrabbed(params)
{
    local victim = GetPlayerFromUserID(params.victim);
    if (victim != null && victim.IsValid() && GetPlayerClass(victim) == ASSASSIN_CLASS_ID)
        AssasinConfidenceChange(victim, -GetCfg("assassin.conf_loss_grab"));
}

function AssassinHittedByZombie(params)
{
    local victim = GetPlayerFromUserID(params.userid);
    if (victim == null || !victim.IsValid() || !victim.IsSurvivor())
        return;

    if (GetPlayerClass(victim) != ASSASSIN_CLASS_ID)
        return;

    local attackerEnt = ("attackerentid" in params && params.attackerentid > 0)
        ? EntIndexToHScript(params.attackerentid)
        : null;

    local attackerPlayer = ("attacker" in params && params.attacker > 0)
        ? GetPlayerFromUserID(params.attacker)
        : null;

    local isSpecialHit = false;
    local isCommonHit = false;

    if (attackerPlayer != null && attackerPlayer.IsValid() && !attackerPlayer.IsSurvivor())
    {
        isSpecialHit = true;
    }
    else if (attackerEnt != null && attackerEnt.IsValid() && IsInfectedTarget(attackerEnt))
    {
        local zType = GetInfectedType(attackerEnt);
        if (zType == "special" || zType == "tank" || zType == "witch")
            isSpecialHit = true;
        else if (zType == "common")
            isCommonHit = true;
    }

    if (!isSpecialHit && !isCommonHit)
        return;

    local scope = Assassin_GetScope(victim);
    if (!CheckThrottle(scope, "_nextConfHitLoss", GetCfg("assassin.hit_loss_throttle")))
        return;

    local loss = isSpecialHit ? GetCfg("assassin.conf_loss_special") : GetCfg("assassin.conf_loss_hit");
    AssasinConfidenceChange(victim, -loss);
}

function Assassin_OnButtonPressed(params)
{
    local player = params.player;
    if (!IsPlayerSafe(player) || !IsBindPressed(params.cur, params.pressed, GetCfg("assassin.bind_dash")))
        return;

    local scope = Assassin_GetScope(player);
    local now = Time();
    if (now < scope.A_DashCooldownEnd)
    {
        NotifyCooldown(player, "Assassin", "Dash", scope.A_DashCooldownEnd - now, "_nextDashCdMsg", 1.0);
        return;
    }

    local dashCost = GetCfg("assassin.dash_cost");
    local conf = Assassin_GetConfidence(player);
    if (conf < dashCost)
    {
        NotifyDeny(player, "Assassin", "Need \x05" + dashCost + "/" + conf + "%\x01 Confidence to dash.");
        return;
    }

    scope.A_DashCooldownEnd = now + GetCfg("assassin.dash_cd");
    scope.A_DashCdEndChat = false;
    AssasinConfidenceChange(player, -dashCost);

    local dir = NormalizeFlat(player.EyeAngles().Forward());
    if (dir == null)
        dir = player.GetForwardVector();

    local force = GetCfg("assassin.dash_force");
    local curVel = player.GetVelocity();
    local liftZ = (curVel.z < 140.0) ? 140.0 : curVel.z;
    player.SetVelocity(Vector(dir.x * force, dir.y * force, liftZ));

    EmitSoundOnClient("Player.PickupWeapon", player);
    SpawnParticle("weapon_muzzle_smoke", player.GetOrigin() + Vector(0, 0, 24), player.EyeAngles(), 0.35);
}

function Assassin_Update(stub)
{
    local player = GetClassSurvivor(ASSASSIN_CLASS_ID);
    if (!IsPlayerSafe(player))
        return;

    local scope = Assassin_GetScope(player);
    local now = Time();

    if (now < scope.A_HitRunEnd)
        ClearHitSlowdown(player);

    if (now >= scope.A_DashCooldownEnd && !scope.A_DashCdEndChat)
    {
        NotifyReady(player, "Assassin", "Dash", GetCfg("assassin.bind_dash"));
        scope.A_DashCdEndChat = true;
    }
}

function Assassin_buffs(stub)
{
    local player = GetClassSurvivor(ASSASSIN_CLASS_ID);
    if (player == null || !player.IsValid() || player.IsDead() || player.IsDying())
        return;

    local key = GetSurvivorKey(player);
    if (!(key in ::ClassesStatus.survivors) || !("Confidence" in ::ClassesStatus.survivors[key]))
        return;

    local maxConf = GetCfg("assassin.max_confidence");
    if (maxConf < 1) maxConf = 1;

    local conf = ::ClassesStatus.survivors[key].Confidence;
    if (conf > maxConf)
    {
        conf = maxConf;
        ::ClassesStatus.survivors[key].Confidence = conf;
    }

    local targetSpeed = 1.0 + (conf.tofloat() / maxConf) * (GetCfg("assassin.max_speed_boost") - 1.0);
    if (targetSpeed > 1.001)
        RequestPlayerSpeed(player, "assassin", targetSpeed);
    else
        ReleasePlayerSpeed(player, "assassin");

    local regenDiv = GetCfg("assassin.regen_divisor");
    if (regenDiv > 0.0)
    {
        local regen = conf.tofloat() / regenDiv;
        if (regen > 0.0)
            GiveTempHealth(player, regen);
    }
}

function AssasinConfidenceStart(stub)
{
    local player = GetClassSurvivor(ASSASSIN_CLASS_ID);
    if (player == null || !player.IsValid()) return;

    local key = GetSurvivorKey(player);
    if (!(key in ::ClassesStatus.survivors)) return;
    if ("Confidence" in ::ClassesStatus.survivors[key]) return;
    ::ClassesStatus.survivors[key].Confidence <- 0;
}

function AssasinConfidencePrint(stub = null)
{
    local player = GetClassSurvivor(ASSASSIN_CLASS_ID);
    if (player == null || !player.IsValid() || IsPlayerABot(player)) return;

    local key = GetSurvivorKey(player);
    if (!(key in ::ClassesStatus.survivors) || !("Confidence" in ::ClassesStatus.survivors[key])) return;

    ClassSay(player, "Assassin", "Confidence: " + ::ClassesStatus.survivors[key].Confidence + "%");
}

function AssasinConfidenceChange(victim, num)
{
    local key = GetSurvivorKey(victim);
    if (!(key in ::ClassesStatus.survivors)) return;
    if (!("Confidence" in ::ClassesStatus.survivors[key]))
        ::ClassesStatus.survivors[key].Confidence <- 0;

    local maxConf = GetCfg("assassin.max_confidence");
    if (maxConf < 0) maxConf = 0;

    local oldConf = ::ClassesStatus.survivors[key].Confidence;
    local newConf = oldConf + num;

    if (newConf < 0)
        newConf = 0;
    else if (newConf > maxConf)
        newConf = maxConf;

    ::ClassesStatus.survivors[key].Confidence = newConf;

    if (newConf != oldConf)
    {
        local oldStep = oldConf / 10;
        local newStep = newConf / 10;
        if (newStep != oldStep || newConf == 0 || newConf == maxConf || abs(num) >= GetCfg("assassin.dash_cost"))
            AssasinConfidencePrint();
    }
}

function AssassinGetsConfidence(params)
{
    local killer = ("attacker" in params) ? GetPlayerFromUserID(params.attacker) : null;
    if (killer == null || !killer.IsValid() || GetPlayerClass(killer) != ASSASSIN_CLASS_ID)
        return;

    if (!Assassin_IsMeleeKill(killer, params))
        return;

    Assassin_TriggerHitAndRun(killer);
    AssasinConfidenceChange(killer, GetCfg("assassin.conf_kill_melee"));
}

function AssassinGetsSpecialConfidence(params)
{
    local victim = ("userid" in params) ? GetPlayerFromUserID(params.userid) : null;
    local killer = ("attacker" in params) ? GetPlayerFromUserID(params.attacker) : null;

    if (killer == null || !killer.IsValid() || GetPlayerClass(killer) != ASSASSIN_CLASS_ID)
        return;

    if (victim == null || !victim.IsValid() || NetProps.GetPropInt(victim, "m_iTeamNum") != TEAM_INFECTED)
        return;

    if (!Assassin_IsMeleeKill(killer, params))
        return;

    Assassin_TriggerHitAndRun(killer);
    AssasinConfidenceChange(killer, GetCfg("assassin.conf_kill_special"));
}

function AssassinGetsWitchConfidence(params)
{
    local killer = ("userid" in params) ? GetPlayerFromUserID(params.userid) : null;
    if (killer == null || !killer.IsValid() || GetPlayerClass(killer) != ASSASSIN_CLASS_ID)
        return;

    if (!Assassin_IsMeleeKill(killer, params))
        return;

    Assassin_TriggerHitAndRun(killer);
    AssasinConfidenceChange(killer, GetCfg("assassin.conf_kill_special"));
}

function Assassin_ResetState(stub = null)
{
    local player = GetClassSurvivor(ASSASSIN_CLASS_ID);
    if (player != null && player.IsValid())
    {
        ReleasePlayerSpeed(player, "assassin");

        local scope = Assassin_GetScope(player);
        scope.A_HitRunEnd = 0.0;
        scope.A_DashCooldownEnd = 0.0;
        scope.A_DashCdEndChat = true;
        if ("_nextConfHitLoss" in scope)
            delete scope._nextConfHitLoss;

        local key = GetSurvivorKey(player);
        if (key in ::ClassesStatus.survivors && "Confidence" in ::ClassesStatus.survivors[key])
            delete ::ClassesStatus.survivors[key].Confidence;
    }
}