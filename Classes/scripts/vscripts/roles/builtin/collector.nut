RegisterConfig("collector.quest_speed",    1.25);
RegisterConfig("collector.heavy_speed",    1.15);
RegisterConfig("collector.carry_dmg_mult", 0.70);
RegisterConfig("collector.aura_radius",    750);
RegisterConfig("collector.aura_r",         188);
RegisterConfig("collector.aura_g",         200);
RegisterConfig("collector.aura_b",         240);

function Collector_GetDescription()
{
    return format(
        "Highlights items within %du. Heavy items: +%d%% speed; quest items: +%d%% speed; -%d%% incoming damage while carrying.",
        GetCfg("collector.aura_radius"),
        ((GetCfg("collector.heavy_speed") - 1.0) * 100 + 0.5).tointeger(),
        ((GetCfg("collector.quest_speed") - 1.0) * 100 + 0.5).tointeger(),
        ((1.0 - GetCfg("collector.carry_dmg_mult")) * 100 + 0.5).tointeger()
    );
}

function C_GetCarryItemType(player)
{
    if (player == null || !player.IsValid())
        return 0;

    local weapon = player.GetActiveWeapon();
    if (weapon == null || !weapon.IsValid())
        return 0;

    local cls = weapon.GetClassname();

    if (cls == "weapon_cola_bottles" || cls == "weapon_gnome")
        return 2;

    if (cls == "weapon_gascan")
    {
        local model = weapon.GetModelName().tolower();
        local skin = NetProps.GetPropInt(weapon, "m_nSkin");

        if (skin == 1 || model.find("scavenge") != null)
            return 2;

        return 1;
    }

    if (cls == "weapon_propanetank" || cls == "weapon_oxygentank" || cls == "weapon_fireworkcrate")
        return 1;

    return 0;
}

function Collector_UpdateGascan(stub)
{
    local player = GetClassSurvivor(COLLECTOR_CLASS_ID);
    if (player == null || !player.IsValid()) return;

    local carryType = C_GetCarryItemType(player);

    if (carryType == 2)
        RequestPlayerSpeed(player, "collector", GetCfg("collector.quest_speed"));
    else if (carryType == 1)
        RequestPlayerSpeed(player, "collector", GetCfg("collector.heavy_speed"));
    else
        ReleasePlayerSpeed(player, "collector");
}

function Collector_ModifyDamage(damageTable)
{
    local victim = damageTable.Victim;
    if (victim == null || !victim.IsValid())
        return;

    if (victim == GetClassSurvivor(COLLECTOR_CLASS_ID) && C_GetCarryItemType(victim) > 0)
    {
        damageTable.DamageDone = ApplyFractionalDamage(victim, damageTable.DamageDone * GetCfg("collector.carry_dmg_mult"));
    }
}

local C_highlightedItems = {};
function Collector_Filter(ent)
{
    local cls = ent.GetClassname();
    if (cls == "prop_physics") return IsExplosiveProp(ent);
    return (cls == "prop_health_cabinet" || cls == "upgrade_spawn" || cls.find("weapon_") == 0);
}

function Collector_Aurafunc(stub)
{
    local r = GetCfg("collector.aura_radius");
    local col = PackColor(GetCfg("collector.aura_r"), GetCfg("collector.aura_g"), GetCfg("collector.aura_b"));

    UpdateProximityGlow(
        C_highlightedItems,
        GetClassSurvivor(COLLECTOR_CLASS_ID),
        r,
        r,
        "collector",
        10,
        0,
        col,
        Collector_Filter
    );
}

function Collector_OnRoundStart(stub)
{
    foreach (idx, ent in C_highlightedItems)
        ReleaseEntityGlow(idx, "collector");

    C_highlightedItems.clear();
}