RegisterConfig("welder.salvage_dist",         115.0);
RegisterConfig("welder.salvage_cd",           5.0);
RegisterConfig("welder.scrap_per_salvage",    3);
RegisterConfig("welder.prop_max_cuts",        5);
RegisterConfig("welder.armor_per_scrap",      2.0);
RegisterConfig("welder.armor_per_scrap_door", 12.0);
RegisterConfig("welder.weld_dist",            200.0);
RegisterConfig("welder.max_player_armor",     60.0);
RegisterConfig("welder.max_door_armor",       300.0);
RegisterConfig("welder.bot_salvage_radius",   140.0);
RegisterConfig("welder.bot_weld_dist",        260.0);
RegisterConfig("welder.bot_min_scrap",        15);
RegisterConfig("welder.bot_max_scrap",        30);
RegisterBind("welder.bind_self",              IN_ZOOM | IN_USE | IN_DUCK);
RegisterBind("welder.bind_team",              IN_ZOOM | IN_USE);
RegisterBind("welder.bind_salvage",           IN_DUCK | IN_USE);

function Welder_GetDescription()
{
    return format(
        "%s Salvage prop (+%d Scrap, %ss CD) | %s Weld armor onto ally or closed door (%s AP/Scrap) | %s Weld armor onto self.",
        GetBindsText(GetCfg("welder.bind_salvage")),
        GetCfg("welder.scrap_per_salvage"),
        GetCfg("welder.salvage_cd").tostring(),
        GetBindsText(GetCfg("welder.bind_team")),
        GetCfg("welder.armor_per_scrap").tostring(),
        GetBindsText(GetCfg("welder.bind_self"))
    );
}

local W_BOT_WELD_ALLY_PHRASES = [
    "Welded armor plating onto {target} (+{armor} AP)!",
    "Reinforced {target}'s gear (+{armor} AP)!",
    "Extra plating on {target}, stay in the fight!"
];

local W_BOT_WELD_SELF_PHRASES = [
    "Welded +{armor} AP armor plating onto myself!",
    "Reinforced my own armor (+{armor} AP)!",
    "Armor plate welded, ready for contact!"
];

local W_BOT_WELD_DOOR_PHRASES = [
    "Reinforced the door with +{armor} AP plating!",
    "Welded armor onto the door (+{armor} AP)!",
    "Door plating reinforced!"
];

function Welder_RollBotScrapGoal()
{
    local lo = GetCfg("welder.bot_min_scrap");
    local hi = GetCfg("welder.bot_max_scrap");
    if (hi < lo) { local tmp = lo; lo = hi; hi = tmp; }
    return RandomInt(lo, hi);
}

function GetWelderScope(player)
{
    return GetScopedState(player, "welder", {
        ScrapCount      = 0,
        WelderArmor     = 0.0,
        NextSalvageTime = 0.0,
        BotTargetScrap  = Welder_RollBotScrapGoal()
    });
}

function FindSalvagePropAtAim(player)
{
    local eyePos = player.EyePosition();
    local endPos = eyePos + (player.EyeAngles().Forward() * GetCfg("welder.salvage_dist"));
    local tr = TraceLineFast(eyePos, endPos, player, MASK_SHOT);

    if ("enthit" in tr && IsPropPhysic(tr.enthit))
        return { ent = tr.enthit, pos = tr.pos };

    return null;
}

function FindClosedDoorAtAim(player)
{
    local eyePos = player.EyePosition();
    local endPos = eyePos + (player.EyeAngles().Forward() * GetCfg("welder.weld_dist"));
    local tr = TraceLineFast(eyePos, endPos, player, MASK_SHOT);

    if ("enthit" in tr && tr.enthit != null && tr.enthit.IsValid()
        && tr.enthit.GetClassname() == "prop_door_rotating")
    {
        return { ent = tr.enthit, pos = tr.pos };
    }

    return null;
}

function IsDoorClosed(door)
{
    if (door == null || !door.IsValid())
        return false;

    return (NetProps.GetPropInt(door, "m_eDoorState") == DOOR_STATE_CLOSED);
}

function SalvagePropForScrap(player, prop, hitPos, scope)
{
    local scrapGain = GetCfg("welder.scrap_per_salvage");
    local maxCuts = GetCfg("welder.prop_max_cuts");
    if (maxCuts < 1) maxCuts = 1;

    scope.NextSalvageTime = Time() + GetCfg("welder.salvage_cd");
    scope.ScrapCount += scrapGain;

    local propScope = GetScopedState(prop, "welder", { WelderCuts = 0 });

    propScope.WelderCuts++;
    local cutsLeft = maxCuts - propScope.WelderCuts;

    SpawnParticle("sparks_generic_random", hitPos, QAngle(0, 0, 0), 0.5);

    if (propScope.WelderCuts >= maxCuts && prop.IsValid())
        prop.Kill();

    if (!IsPlayerABot(player))
    {
        EmitSoundOnClient("Player.PickupWeapon", player);
        if (cutsLeft > 0)
            ClassSay(player, "Welder", format("+%d Scrap (Total: \x05%d\x01) | Prop durability: \x05%d/%d",
                scrapGain, scope.ScrapCount, cutsLeft, maxCuts));
        else
            ClassSay(player, "Welder", format("+%d Scrap (Total: \x05%d\x01) | Prop dismantled!",
                scrapGain, scope.ScrapCount));
    }
}

function WeldArmorOntoEntity(welder, target, welderScope, scrapToSpend, hitPos = null)
{
    if (scrapToSpend <= 0 || welderScope.ScrapCount < scrapToSpend)
        return 0.0;

    local targetScope = GetScopedState(target, "welder", { WelderArmor = 0.0 });

    local isDoor = (target.GetClassname() == "prop_door_rotating");
    local maxArmor = isDoor ? GetCfg("welder.max_door_armor") : GetCfg("welder.max_player_armor");
    local remainingSpace = maxArmor - targetScope.WelderArmor;

    if (remainingSpace <= 0.0)
    {
        if (!IsPlayerABot(welder))
            ClassSay(welder, "Welder", "Target armor is already at maximum (\x05" + maxArmor.tointeger() + "\x01)!");
        return 0.0;
    }

    local armorPerScrap = isDoor ? GetCfg("welder.armor_per_scrap_door") : GetCfg("welder.armor_per_scrap");
    if (armorPerScrap <= 0.0)
        return 0.0;

    local neededScrap = ceil(remainingSpace / armorPerScrap).tointeger();
    local actualScrap = (scrapToSpend < neededScrap) ? scrapToSpend : neededScrap;

    local rawAdded = actualScrap * armorPerScrap;
    local addedArmor = (rawAdded < remainingSpace) ? rawAdded : remainingSpace;

    welderScope.ScrapCount -= actualScrap;
    targetScope.WelderArmor += addedArmor;

    local sparkPos = (hitPos != null) ? hitPos : (target.GetOrigin() + Vector(0, 0, 42));
    SpawnParticle("sparks_generic_random", sparkPos, QAngle(0, 0, 0), 0.5);

    if (!IsPlayerABot(welder))
    {
        EmitSoundOnClient("Player.PickupWeapon", welder);
        if (isDoor)
        {
            ClassSay(welder, "Welder", format("Reinforced door (+\x05%d\x01, Total Armor: \x05%d\x01). Scrap left: \x05%d",
                addedArmor.tointeger(), targetScope.WelderArmor.tointeger(), welderScope.ScrapCount));
        }
        else if (target == welder)
        {
            ClassSay(welder, "Welder", format("Self armor +\x05%d\x01 (Total: \x05%d\x01). Scrap left: \x05%d",
                addedArmor.tointeger(), targetScope.WelderArmor.tointeger(), welderScope.ScrapCount));
        }
        else
        {
            ClassSay(welder, "Welder", format("Welded +\x05%d\x01 armor onto \x03%s\x01 (Total: \x05%d\x01). Scrap left: \x05%d",
                addedArmor.tointeger(), target.GetPlayerName(), targetScope.WelderArmor.tointeger(), welderScope.ScrapCount));
        }
    }

    if (!isDoor && target != welder && !IsPlayerABot(target))
    {
        ClassSay(target, "Welder", format("\x03%s\x01 welded +\x05%d\x01 armor onto you (Total: \x05%d\x01)!",
            welder.GetPlayerName(), addedArmor.tointeger(), targetScope.WelderArmor.tointeger()));
    }

    return addedArmor;
}

function FindAimedSurvivorForWeld(player)
{
    local weldDist = GetCfg("welder.weld_dist");
    local ent = null;
    while ((ent = Entities.FindByClassnameWithin(ent, "player", player.GetOrigin(), weldDist)) != null)
    {
        if (ent.IsValid() && ent != player && ent.IsSurvivor() && !ent.IsDead())
        {
            if (IsAimingAtPoint(player, ent.GetOrigin() + Vector(0, 0, 42), weldDist, 28.0))
                return ent;
        }
    }
    return null;
}

function Welder_check(params)
{
    local player = GetClassSurvivor(WELDER_CLASS_ID);
    if (!IsPlayerSafe(player) || IsPlayerABot(player))
        return;

    local scope = GetWelderScope(player);
    local bindSelf = GetCfg("welder.bind_self");
    local bindTeam = GetCfg("welder.bind_team");
    local bindSalv = GetCfg("welder.bind_salvage");

    if (IsBindPressed(params.cur, params.pressed, bindSelf))
    {
        if (scope.ScrapCount <= 0)
        {
            NotifyDeny(player, "Welder", format(
                "No scrap! Aim at a prop and press %s to salvage.",
                GetBindsText(bindSalv)
            ));
            return;
        }

        WeldArmorOntoEntity(player, player, scope, scope.ScrapCount);
        return;
    }

    if (IsBindPressed(params.cur, params.pressed, bindTeam))
    {
        if (scope.ScrapCount <= 0)
        {
            NotifyDeny(player, "Welder", format(
                "No scrap! Aim at a prop and press %s to salvage.",
                GetBindsText(bindSalv)
            ));
            return;
        }

        local aimedAlly = FindAimedSurvivorForWeld(player);
        if (aimedAlly != null)
        {
            WeldArmorOntoEntity(player, aimedAlly, scope, scope.ScrapCount);
            return;
        }

        local doorHit = FindClosedDoorAtAim(player);
        if (doorHit != null)
        {
            if (!IsDoorClosed(doorHit.ent))
            {
                NotifyDeny(player, "Welder", "Close the door first to weld armor onto it.");
                return;
            }

            WeldArmorOntoEntity(player, doorHit.ent, scope, scope.ScrapCount, doorHit.pos);
            return;
        }

        NotifyDeny(player, "Welder", format(
            "Aim at a teammate or closed door %s, or use %s for yourself.",
            GetBindsText(bindTeam), GetBindsText(bindSelf)
        ));
        return;
    }

    if (IsBindPressed(params.cur, params.pressed, bindSalv))
    {
        local salvage = FindSalvagePropAtAim(player);
        if (salvage == null)
            return;

        local now = Time();
        if (now < scope.NextSalvageTime)
        {
            NotifyCooldown(player, "Welder", "Salvage", scope.NextSalvageTime - now);
            return;
        }

        SalvagePropForScrap(player, salvage.ent, salvage.pos, scope);
    }
}

function Welder_AllowTakeDamage(damageTable)
{
    if ((damageTable.DamageType & (DMG_FALL | DMG_DROWN)) != 0)
        return true;

    local victim = damageTable.Victim;

    // Поглощение урона бронепластиной (игроки и двери)
    if (victim != null && victim.IsValid())
    {
        local isSurvivor = (victim.IsPlayer() && victim.IsSurvivor());
        local isDoor = (victim.GetClassname() == "prop_door_rotating");

        if ((isSurvivor || isDoor) && damageTable.DamageDone > 0.0)
        {
            local vScope = GetExistingScopedState(victim, "welder");
            if (vScope != null && "WelderArmor" in vScope && vScope.WelderArmor > 0.0)
            {
                local absorbed = (damageTable.DamageDone < vScope.WelderArmor) ? damageTable.DamageDone : vScope.WelderArmor;
                vScope.WelderArmor -= absorbed;
                damageTable.DamageDone -= absorbed;

                local welder = GetClassSurvivor(WELDER_CLASS_ID);

                if (CheckThrottle(vScope, "_nextArmorSpark", 0.2))
                {
                    local offset = isSurvivor ? Vector(0, 0, 42) : Vector(0, 0, 48);
                    SpawnParticle("sparks_generic_random", victim.GetOrigin() + offset, QAngle(0, 0, 0), 0.3);
                }

                if (vScope.WelderArmor <= 0.0 && isSurvivor && !IsPlayerABot(victim))
                {
                    ClassSay(victim, "Armor", "Your armor plating broke!");
                }
                else if (isSurvivor && !IsPlayerABot(victim) && CheckThrottle(vScope, "_nextArmorMsg", 1.5))
                {
                    ClassSay(victim, "Armor", "Armor hp: " + vScope.WelderArmor.tointeger());
                }

                if (welder != null && welder.IsValid() && !IsPlayerABot(welder))
                {
                    local dist = GetDistanceBetweenEntities(welder, victim).tointeger();
                    if (vScope.WelderArmor <= 0.0 && isDoor)
                    {
                        ClassSay(welder, "Armor", "Your door plating broke! (Distance: " + dist + ")");
                    }
                    else if (isDoor && CheckThrottle(vScope, "_nextArmorMsg", 1.5))
                    {
                        ClassSay(welder, "Armor", "Door Armor hp: " + vScope.WelderArmor.tointeger() + " (Distance: " + dist + ")");
                    }
                }
            }
        }
    }

    return true;
}

function GetEntityWelderArmor(ent)
{
    local sc = GetExistingScopedState(ent, "welder");
    return (sc != null && "WelderArmor" in sc) ? sc.WelderArmor : 0.0;
}

function Welder_BotLogic(bot)
{
    if (!IsPlayerSafe(bot))
        return;

    local scope = GetWelderScope(bot);
    if (!CheckThrottle(scope, "_nextBotThink", 0.4))
        return;

    local now = Time();
    local origin = bot.GetOrigin();

    if (now >= scope.NextSalvageTime)
    {
        local prop = null;
        while ((prop = Entities.FindByClassnameWithin(prop, "prop_physics*", origin, GetCfg("welder.bot_salvage_radius"))) != null)
        {
            if (IsPropPhysic(prop))
            {
                SalvagePropForScrap(bot, prop, prop.GetOrigin() + Vector(0, 0, 12), scope);
                break;
            }
        }
    }

    if (scope.ScrapCount < scope.BotTargetScrap)
        return;

    local spend = scope.BotTargetScrap;
    local botWeldDist = GetCfg("welder.bot_weld_dist");
    local maxDistSq = botWeldDist * botWeldDist;

    local anyUnarmoredHuman = false;
    local bestHumanNear = null;
    local bestHumanDistSq = maxDistSq;

    local anyUnarmoredBot = false;
    local bestBotNear = null;
    local bestBotDistSq = maxDistSq;

    local p = null;
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (!p.IsValid() || !p.IsSurvivor() || p.IsDead() || p == bot)
            continue;

        if (GetEntityWelderArmor(p) > 0.0)
            continue;

        local dSq = (p.GetOrigin() - origin).LengthSqr();

        if (!IsPlayerABot(p))
        {
            anyUnarmoredHuman = true;
            if (dSq <= bestHumanDistSq)
            {
                bestHumanDistSq = dSq;
                bestHumanNear = p;
            }
        }
        else
        {
            anyUnarmoredBot = true;
            if (dSq <= bestBotDistSq)
            {
                bestBotDistSq = dSq;
                bestBotNear = p;
            }
        }
    }

    if (anyUnarmoredHuman)
    {
        if (bestHumanNear != null)
        {
            local added = WeldArmorOntoEntity(bot, bestHumanNear, scope, spend);
            if (added > 0.0)
            {
                scope.BotTargetScrap = Welder_RollBotScrapGoal();
                BotSayTeamAbility(bot, W_BOT_WELD_ALLY_PHRASES, {
                    target = bestHumanNear.GetPlayerName(),
                    armor = added.tointeger()
                });
            }
        }
        return;
    }

    if (anyUnarmoredBot)
    {
        if (bestBotNear != null)
        {
            local added = WeldArmorOntoEntity(bot, bestBotNear, scope, spend);
            if (added > 0.0)
            {
                scope.BotTargetScrap = Welder_RollBotScrapGoal();
                BotSayTeamAbility(bot, W_BOT_WELD_ALLY_PHRASES, {
                    target = bestBotNear.GetPlayerName(),
                    armor = added.tointeger()
                });
            }
        }
        return;
    }

    if (GetEntityWelderArmor(bot) <= 0.0)
    {
        local added = WeldArmorOntoEntity(bot, bot, scope, spend);
        if (added > 0.0)
        {
            scope.BotTargetScrap = Welder_RollBotScrapGoal();
            BotSayTeamAbility(bot, W_BOT_WELD_SELF_PHRASES, {
                armor = added.tointeger()
            });
        }
        return;
    }

    local bestDoor = null;
    local bestDoorDistSq = maxDistSq;
    local door = null;
    while ((door = Entities.FindByClassnameWithin(door, "prop_door_rotating", origin, botWeldDist)) != null)
    {
        if (!door.IsValid() || !IsDoorClosed(door))
            continue;

        if (GetEntityWelderArmor(door) > 0.0)
            continue;

        local dSq = (door.GetOrigin() - origin).LengthSqr();
        if (dSq <= bestDoorDistSq)
        {
            bestDoorDistSq = dSq;
            bestDoor = door;
        }
    }

    if (bestDoor != null)
    {
        local added = WeldArmorOntoEntity(bot, bestDoor, scope, spend, bestDoor.GetOrigin() + Vector(0, 0, 48));
        if (added > 0.0)
        {
            scope.BotTargetScrap = Welder_RollBotScrapGoal();
            BotSayTeamAbility(bot, W_BOT_WELD_DOOR_PHRASES, {
                armor = added.tointeger()
            });
        }
    }
}

function Welder_OnRoundStart(stub = null)
{
    local p = null;
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (p.IsValid() && p.IsSurvivor())
        {
            local scope = GetWelderScope(p);
            scope.ScrapCount = 0;
            scope.WelderArmor = 0.0;
            scope.NextSalvageTime = 0.0;
            scope.BotTargetScrap = Welder_RollBotScrapGoal();
        }
    }
}

function Welder_ResetState(stub = null)
{
    local player = GetClassSurvivor(WELDER_CLASS_ID);
    if (player == null || !player.IsValid())
        return;

    local scope = GetWelderScope(player);
    scope.ScrapCount = 0;
    scope.NextSalvageTime = 0.0;
    scope.BotTargetScrap = Welder_RollBotScrapGoal();
}