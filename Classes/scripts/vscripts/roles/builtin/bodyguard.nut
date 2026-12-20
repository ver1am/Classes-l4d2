RegisterConfig("bodyguard.armor_pct",      0.35);
RegisterConfig("bodyguard.spread_pct",     0.35);
RegisterConfig("bodyguard.protect_radius", 150.0);
RegisterConfig("bodyguard.cover_dmg_mult", 0.70);
RegisterConfig("bodyguard.breakfree_cd",   35.0);
RegisterConfig("bodyguard.min_hp_noslow",  40.0);

function Bodyguard_GetDescription()
{
    return format(
        "Absorbs %d%% ally damage within %du, prevents zombie hit slowdown in formation, -%d%% damage & no common interrupt while reviving/healing, auto-breaks Special grabs (%ss CD).",
        (GetCfg("bodyguard.spread_pct") * 100 + 0.5).tointeger(),
        GetCfg("bodyguard.protect_radius").tointeger(),
        ((1.0 - GetCfg("bodyguard.cover_dmg_mult")) * 100 + 0.5).tointeger(),
        GetCfg("bodyguard.breakfree_cd").tostring()
    );
}

local B_BOT_BREAKFREE_PHRASES = [
    "Got you, {target}!",
    "{target} is clear!",
    "Saved {target}!",
    "Get off {target}!"
];

::BodyguardPendingDmg <- [];
::BodyguardBreakFreeNext <- 0.0;
::BodyguardIsRedirecting <- false;

::FlushBodyguardDamage <- function()
{
    if (::BodyguardIsRedirecting)
        return;

    ::BodyguardIsRedirecting = true;
    try
    {
        while (::BodyguardPendingDmg.len() > 0)
        {
            local item = ::BodyguardPendingDmg.remove(0);
            local bg = item.target;
            if (bg != null && bg.IsValid() && !bg.IsDead() && !bg.IsDying())
            {
                local attacker = (item.attacker != null && item.attacker.IsValid()) ? item.attacker : null;
                bg.TakeDamage(item.dmg, item.dmgType, attacker);
            }
        }
    }
    catch (e)
    {
        DebugLog("FlushBodyguardDamage error: " + e, DEBUG_LEVEL_ERROR, "BODYGUARD");
    }
    ::BodyguardIsRedirecting = false;
}

function Bodyguard_OnRoundStart(stub = null)
{
    ::BodyguardPendingDmg.clear();
    ::BodyguardBreakFreeNext = 0.0;
    ::BodyguardIsRedirecting = false;

    local player = null;
    while ((player = Entities.FindByClassname(player, "player")) != null)
        ResetFractionalDamage(player);
}

function Bodyguard_GetCoverTarget(bodyguard)
{
    if (bodyguard == null || !bodyguard.IsValid() || !IsPlayerSafe(bodyguard))
        return null;

    if (NetProps.HasProp(bodyguard, "m_reviveTarget"))
    {
        local revTarget = NetProps.GetPropEntity(bodyguard, "m_reviveTarget");
        if (revTarget != null && revTarget.IsValid() && revTarget != bodyguard && revTarget.IsPlayer() && revTarget.IsSurvivor() && !revTarget.IsDead())
            return revTarget;
    }

    if (NetProps.HasProp(bodyguard, "m_useActionTarget"))
    {
        local useTarget = NetProps.GetPropEntity(bodyguard, "m_useActionTarget");
        if (useTarget != null && useTarget.IsValid() && useTarget != bodyguard && useTarget.IsPlayer() && useTarget.IsSurvivor() && !useTarget.IsDead())
        {
            if (!NetProps.HasProp(bodyguard, "m_iCurrentUseAction") || NetProps.GetPropInt(bodyguard, "m_iCurrentUseAction") == 1)
                return useTarget;
        }
    }

    return null;
}

function Bodyguard_Update(stub = null)
{
    local bodyguard = GetClassSurvivor(BODYGUARD_CLASS_ID);
    if (!IsPlayerSafe(bodyguard))
        return;

    if (bodyguard.GetHealth() <= GetCfg("bodyguard.min_hp_noslow"))
        return;

    local rad = GetCfg("bodyguard.protect_radius");
    local radiusSq = rad * rad;
    local bgOrigin = bodyguard.GetOrigin();
    local hasAllyNear = false;

    local p = null;
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (p == bodyguard || !p.IsValid() || !p.IsSurvivor() || p.IsDead() || p.IsDying())
            continue;

        if ((p.GetOrigin() - bgOrigin).LengthSqr() <= radiusSq)
        {
            hasAllyNear = true;
            ClearHitSlowdown(p);
        }
    }

    if (hasAllyNear)
        ClearHitSlowdown(bodyguard);
}

function Bodyguard_FindGrabber(victim)
{
    return IsSurvivorGrabbed(victim);
}

function Bodyguard_OnSurvivorGrabbed(params)
{
    local victim = ("victim" in params) ? GetPlayerFromUserID(params.victim) : null;
    if (victim == null || !victim.IsValid() || !victim.IsSurvivor())
        return;

    local bodyguard = GetClassSurvivor(BODYGUARD_CLASS_ID);
    if (bodyguard == null || victim == bodyguard || !IsPlayerSafe(bodyguard))
        return;

    local rad = GetCfg("bodyguard.protect_radius");
    local bgOrigin = bodyguard.GetOrigin();
    if ((victim.GetOrigin() - bgOrigin).LengthSqr() > (rad * rad))
        return;

    local now = Time();
    if (now < ::BodyguardBreakFreeNext)
        return;

    local attacker = ("userid" in params) ? GetPlayerFromUserID(params.userid) : null;
    if (attacker == null || !attacker.IsValid())
        attacker = Bodyguard_FindGrabber(victim);

    if (attacker == null || !attacker.IsValid() || attacker.IsDead() || attacker.IsDying())
        return;

    local cd = GetCfg("bodyguard.breakfree_cd");
    ::BodyguardBreakFreeNext = now + cd;

    attacker.Stagger(bgOrigin);

    if (NetProps.HasProp(attacker, "m_zombieClass") && NetProps.GetPropInt(attacker, "m_zombieClass") == 6)
        attacker.TakeDamage(1.0, DMG_BLAST, bodyguard);

    EmitSoundOn("Player.Shove", bodyguard);
    SpawnParticle("sparks_generic_random", victim.GetOrigin() + Vector(0, 0, 42), QAngle(0, 0, 0), 0.4);

    if (IsPlayerABot(bodyguard))
    {
        BotSayTeamAbility(bodyguard, B_BOT_BREAKFREE_PHRASES, {
            target = victim.GetPlayerName()
        });
    }
    else
    {
        ClassSay(bodyguard, "Bodyguard", format("Broke \x03%s\x01 free! (Cooldown: \x05%ss\x01)",
            victim.GetPlayerName(), cd.tostring()));
    }

    if (!IsPlayerABot(victim))
    {
        ClassSay(victim, "Bodyguard", format("\x03%s\x01 broke you free from a Special Infected!",
            bodyguard.GetPlayerName()));
    }
}

function Bodyguard_AllowTakeDamage(damageTable)
{
    if (::BodyguardIsRedirecting)
        return true;

    local dmg = damageTable.DamageDone;
    if (dmg <= 0.0)
        return true;

    local dmgType = damageTable.DamageType;
    if ((dmgType & DMG_FALL) || (dmgType & DMG_DROWN))
        return true;

    local victim = damageTable.Victim;
    if (victim == null || !victim.IsValid() || !victim.IsPlayer() || !victim.IsSurvivor())
        return true;

    local bodyguard = GetClassSurvivor(BODYGUARD_CLASS_ID);
    if (bodyguard == null || !IsPlayerSafe(bodyguard))
        return true;

    local attacker = damageTable.Attacker;

    // Прикрытие при поднятии и лечении: снижение урона обоим и защита от сбивания обычными зомби
    local coverTarget = Bodyguard_GetCoverTarget(bodyguard);
    if (coverTarget != null && (victim == bodyguard || victim == coverTarget))
    {
        dmg *= GetCfg("bodyguard.cover_dmg_mult");
        damageTable.DamageDone = dmg;

        if (attacker != null && attacker.IsValid() && attacker.GetClassname() == "infected")
        {
            local world = Entities.FindByClassname(null, "worldspawn");
            if (world != null && world.IsValid())
            {
                damageTable.Attacker = world;
                damageTable.DamageType = DMG_GENERIC;
                attacker = world;
                dmgType = DMG_GENERIC;
            }
            damageTable.DamageType = DMG_GENERIC;
        }
    }

    if (victim == bodyguard)
        return true;

    local rad = GetCfg("bodyguard.protect_radius");
    if ((victim.GetOrigin() - bodyguard.GetOrigin()).LengthSqr() > (rad * rad))
        return true;

    local spreadDmg    = dmg * GetCfg("bodyguard.spread_pct");
    local teammateDmg  = ApplyFractionalDamage(victim, dmg - spreadDmg);
    local bodyguardDmg = ApplyFractionalDamage(bodyguard, spreadDmg * (1.0 - GetCfg("bodyguard.armor_pct")));

    damageTable.DamageDone = teammateDmg;

    if (bodyguardDmg >= 1.0)
    {
        local dmgSource = (attacker != null && attacker.IsValid() && (!attacker.IsPlayer() || !attacker.IsSurvivor()))
            ? attacker
            : null;

        ::BodyguardPendingDmg.append({
            target   = bodyguard,
            dmg      = bodyguardDmg,
            dmgType  = dmgType,
            attacker = dmgSource
        });
        FlushBodyguardDamage();
    }

    return true;
}