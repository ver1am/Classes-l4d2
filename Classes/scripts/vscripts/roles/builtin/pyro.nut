RegisterConfig("pyro.fire_reduction",     1.0);
RegisterConfig("pyro.burning_dmg_mult",   1.30);
RegisterConfig("pyro.ignite_chance",      15);
RegisterConfig("pyro.ignite_duration",    4.0);
RegisterConfig("pyro.detonate_aim_radius", 36.0);
RegisterConfig("pyro.detonate_max_dist",  2500.0);
RegisterConfig("pyro.aura_r",             255);
RegisterConfig("pyro.aura_g",             165);
RegisterConfig("pyro.aura_b",             0);
RegisterConfig("pyro.tag_radius",         150.0);
RegisterConfig("pyro.bot_explode_radius", 400.0);
RegisterConfig("pyro.bot_min_zombies",    10);
RegisterConfig("pyro.bot_safe_radius",    250.0);
RegisterBind("pyro.bind_detonate",        IN_DUCK | IN_USE);

function Pyro_GetDescription()
{
    local fireRed = GetCfg("pyro.fire_reduction");
    local fireTxt = (fireRed >= 1.0)
        ? "Fire immunity"
        : format("%d%% fire resist", (fireRed * 100.0 + 0.5).tointeger());

    return format(
        "%s, +%d%% damage to burning enemies, %d%% ignite chance with Shotguns/SMGs (%ss), %s remote detonate.",
        fireTxt,
        ((GetCfg("pyro.burning_dmg_mult") - 1.0) * 100 + 0.5).tointeger(),
        GetCfg("pyro.ignite_chance"),
        GetCfg("pyro.ignite_duration").tostring(),
        GetBindsText(GetCfg("pyro.bind_detonate"))
    );
}

::Pyro_markedItems <- {};

local P_IGNITE_WEAPONS = {
    weapon_smg              = false,
    weapon_smg_silenced     = false,
    weapon_smg_mp5          = false,
    weapon_pumpshotgun      = true,
    weapon_shotgun_chrome   = true,
    weapon_autoshotgun      = true,
    weapon_shotgun_spas     = true
};

function Pyro_BotLogic(bot)
{
    if (!IsPlayerSafe(bot) || GetPlayerClass(bot) != PYRO_CLASS_ID)
        return;

    local safeRad = GetCfg("pyro.bot_safe_radius");
    local expRad = GetCfg("pyro.bot_explode_radius");
    local minZ = GetCfg("pyro.bot_min_zombies");

    local toDetonate = [];
    foreach (idx, ent in ::Pyro_markedItems)
    {
        if (ent == null || !ent.IsValid())
            continue;

        if (!IsAnySurvivorNear(ent.GetOrigin(), safeRad) && CountZombiesAround(ent, expRad) >= minZ)
            toDetonate.append(ent);
    }

    foreach (ent in toDetonate)
        Pyro_DetonateEntity(ent, bot);
}

function Pyro_OnRoundStart(stub)
{
    foreach (idx, ent in ::Pyro_markedItems)
        ReleaseEntityGlow(idx, "pyro");

    ::Pyro_markedItems.clear();
}

function Pyro_DetonateEntity(ent, player)
{
    if (ent == null || !ent.IsValid() || IsItemCarried(ent))
        return;

    local idx = ent.GetEntityIndex();
    if (idx in ::Pyro_markedItems)
        delete ::Pyro_markedItems[idx];

    ReleaseEntityGlow(idx, "pyro");

    if (player != null && player.IsValid())
        ent.TakeDamage(100.0, DMG_BLAST, IsPlayerABot(player) ? null : player);
}

function Pyro_CheckUse(params)
{
    if (!IsBindPressed(params.cur, params.pressed, GetCfg("pyro.bind_detonate")))
        return;

    local player = GetClassSurvivor(PYRO_CLASS_ID);
    if (!IsPlayerSafe(player))
        return;

    local eyePos = player.EyePosition();
    local maxDist = GetCfg("pyro.detonate_max_dist");
    local aimRad = GetCfg("pyro.detonate_aim_radius");
    local bestEnt = null;
    local bestDistSq = 0.0;

    foreach (idx, ent in ::Pyro_markedItems)
    {
        if (ent == null || !ent.IsValid() || IsItemCarried(ent))
            continue;

        local center = ent.GetCenter();
        if (!IsAimingAtPoint(player, center, maxDist, aimRad))
            continue;

        local distSq = (center - eyePos).LengthSqr();
        if (bestEnt == null || distSq < bestDistSq)
        {
            bestDistSq = distSq;
            bestEnt = ent;
        }
    }

    if (bestEnt != null)
        Pyro_DetonateEntity(bestEnt, player);
}

function Pyro_Filter(ent)
{
    local cls = ent.GetClassname();
    if (cls == "prop_physics") return IsExplosiveProp(ent);
    return (cls == "weapon_gascan" || cls == "weapon_propanetank" ||
            cls == "weapon_oxygentank" || cls == "weapon_fireworkcrate");
}

function Pyro_UpdateItems(stub)
{
    local maxDist = GetCfg("pyro.detonate_max_dist");
    local col = PackColor(GetCfg("pyro.aura_r"), GetCfg("pyro.aura_g"), GetCfg("pyro.aura_b"));

    UpdateProximityGlow(
        ::Pyro_markedItems,
        GetClassSurvivor(PYRO_CLASS_ID),
        GetCfg("pyro.tag_radius"),
        maxDist,
        "pyro",
        100,
        maxDist,
        col,
        Pyro_Filter
    );
}

function Pyro_TryIgniteTarget(attacker, victim, damageTable)
{
    if (IsEntityOnFire(victim))
        return;

    if (victim.GetHealth() <= damageTable.DamageDone)
        return;

    local wep = ("Weapon" in damageTable && damageTable.Weapon != null && damageTable.Weapon.IsValid())
        ? damageTable.Weapon
        : null;

    if (wep == null && !(damageTable.DamageType & (DMG_FIRE | DMG_BLAST)))
        wep = attacker.GetActiveWeapon();

    if (wep == null || !wep.IsValid())
        return;

    local cls = wep.GetClassname();
    if (!(cls in P_IGNITE_WEAPONS))
        return;

    if (P_IGNITE_WEAPONS[cls])
    {
        victim.ValidateScriptScope();
        local vScope = victim.GetScriptScope();
        local now = Time();
        if ("_pyroNextShotRoll" in vScope && now < vScope._pyroNextShotRoll)
            return;

        vScope._pyroNextShotRoll <- now + 0.08;
    }

    if (RandomInt(1, 100) <= GetCfg("pyro.ignite_chance"))
        IgniteEntity(victim, GetCfg("pyro.ignite_duration"), attacker);
}

function Pyro_immtofire(damageTable)
{
    local victim = damageTable.Victim;
    local attacker = damageTable.Attacker;
    local damageType = damageTable.DamageType;

    if ((damageType & DMG_FIRE) && victim != null && victim.IsValid() && victim.GetClassname() == "player"
        && victim.IsSurvivor() && GetPlayerClass(victim) == PYRO_CLASS_ID)
    {
        local fireRed = GetCfg("pyro.fire_reduction");
        if (fireRed >= 1.0) return false;
        damageTable.DamageDone = damageTable.DamageDone * (1.0 - fireRed);
    }

    if (attacker != null && attacker.IsValid() && attacker.IsPlayer()
        && attacker.IsSurvivor() && GetPlayerClass(attacker) == PYRO_CLASS_ID)
    {
        if (victim != null && victim.IsValid() && GetInfectedType(victim) != null)
        {
            if (IsEntityOnFire(victim))
                damageTable.DamageDone = damageTable.DamageDone * GetCfg("pyro.burning_dmg_mult");
            else
                Pyro_TryIgniteTarget(attacker, victim, damageTable);
        }
    }

    return true;
}