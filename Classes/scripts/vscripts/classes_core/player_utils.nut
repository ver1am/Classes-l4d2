function AddHealth(player, amount)
{
    if (player == null || !player.IsValid() || amount <= 0) return;

    local maxHp = player.GetMaxHealth();
    local newHp = player.GetHealth() + amount;
    if (newHp > maxHp) newHp = maxHp;

    player.SetHealth(newHp);

    // HealthBuffer от таблеток если шо
    local tempHp = player.GetHealthBuffer();
    if (newHp + tempHp > maxHp)
    {
        local newTemp = maxHp - newHp;
        player.SetHealthBuffer(newTemp > 0 ? newTemp.tofloat() : 0.0);
    }
}

function GiveTempHealth(player, amount)
{
    if (player == null || !player.IsValid() || amount <= 0.0)
        return;

    local hp = player.GetHealth();
    local tempHp = player.GetHealthBuffer();
    local maxHp = player.GetMaxHealth();

    if ((hp + tempHp) < maxHp)
    {
        local newTemp = tempHp + amount;
        if ((hp + newTemp) > maxHp)
            newTemp = (maxHp - hp).tofloat();

        player.SetHealthBuffer(newTemp);
    }
}

function IsHangingFromLedge(player) {
    if (player == null || !player.IsValid()) return false;
    return NetProps.GetPropInt(player, "m_isHangingFromLedge") == 1;
}

function IsStaggered(player) {
    if (player == null || !player.IsValid()) return false;
    return NetProps.GetPropInt(player, "m_isStaggering") == 1;
}

function IsSurvivorGrabbed(player)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor())
        return false;

    local ent = NetProps.GetPropEntity(player, "m_tongueOwner");    // Курильщик
    if (ent != null && ent.IsValid()) return ent;

    ent = NetProps.GetPropEntity(player, "m_pounceAttacker");        // Охотник
    if (ent != null && ent.IsValid()) return ent;

    ent = NetProps.GetPropEntity(player, "m_jockeyAttacker");        // Жокей
    if (ent != null && ent.IsValid()) return ent;

    ent = NetProps.GetPropEntity(player, "m_pummelAttacker");        // Громила (добивает)
    if (ent != null && ent.IsValid()) return ent;

    ent = NetProps.GetPropEntity(player, "m_carryAttacker");         // Громила (несёт)
    if (ent != null && ent.IsValid()) return ent;

    return null;
}

function IsPlayerSafe(player) {
    if (player == null || !player.IsValid() || player.IsDead() || player.IsDying()) return false;
    if (player.IsIncapacitated() || IsSurvivorGrabbed(player)) return false;
    if (IsHangingFromLedge(player) || IsStaggered(player)) return false;
    return true;
}

// In incap [IN_USE IN_ATTACK2] dont work
function GiveAdrenalineEffect(player, duration = 15.0, givehp = 25.0)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor() || player.IsDead())
        return;

    player.UseAdrenaline(duration);

    AddHealth(player, givehp);
}

// Слоты в L4D2:
// 0 - основное оружие
// 1 - пистолет / ближний бой / бензопила
// 2 - граната (молотов, пайпа, блевотина)
// 3 - аптечка / дефибриллятор / разрывные или зажигательные патроны
// 4 - таблетки / адреналин
// 5 - переносимый предмет (канистра, баллон, гном)
function HasInventoryItemInSlot(player, slot)
{
    return GetInventoryItemInSlot(player, slot) != null;
}

function GetInventoryItemInSlot(player, slot)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor())
        return null;

    local slotKey = (typeof slot == "integer") ? ("slot" + slot) : slot;

    local inv = {};
    GetInvTable(player, inv);

    if (slotKey in inv && inv[slotKey] != null && inv[slotKey].IsValid())
        return inv[slotKey];

    return null;
}

function IsHoldingWeaponByName(player, weaponName)
{
    return GetHoldingWeaponByName(player, weaponName) != null;
}

// Noname - GetHoldingWeapon
function GetHoldingWeaponByName(player, weaponName)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor())
        return null;

    local weapon = player.GetActiveWeapon();
    if (weapon == null || !weapon.IsValid())
        return null;

    if (weaponName == null || weaponName == "")
        return weapon;

    local cls = weapon.GetClassname().tolower();
    local search = weaponName.tolower();

    if (cls == search || cls == "weapon_" + search)
        return weapon;

    if (cls == "weapon_melee")
    {
        local meleeName = NetProps.GetPropString(weapon, "m_strMapSetScriptName").tolower();
        if (meleeName == search)
            return weapon;
    }

    return null;
}

function HasInventoryItemByName(player, itemName)
{
    return GetInventoryItemByName(player, itemName) != null;
}

function GetInventoryItemByName(player, itemName)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor())
        return null;

    if (itemName == null || itemName == "")
        return null;

    local inv = {};
    GetInvTable(player, inv);

    local search = itemName.tolower();

    foreach (slot, item in inv)
    {
        if (item == null || !item.IsValid())
            continue;

        local cls = item.GetClassname().tolower();

        if (cls == search || cls == "weapon_" + search)
            return item;

        if (cls == "weapon_melee")
        {
            local meleeName = NetProps.GetPropString(item, "m_strMapSetScriptName").tolower();
            if (meleeName == search)
                return item;
        }
    }

    return null;
}

function IsAnySurvivorNear(origin, radius, ignoreEnt = null) {
    local radiusSq = radius * radius;
    local p = null;
    while ((p = Entities.FindByClassname(p, "player")) != null) {
        if (p != ignoreEnt && p.IsValid() && p.IsSurvivor() && !p.IsDead() && !p.IsIncapacitated() && (p.GetOrigin() - origin).LengthSqr() <= radiusSq)
            return true;
    }
    return false;
}

function ClearHitSlowdown(player)
{
    if (player == null || !player.IsValid())
        return;

    if (NetProps.HasProp(player, "m_flVelocityModifier") && NetProps.GetPropFloat(player, "m_flVelocityModifier") < 1.0)
        NetProps.SetPropFloat(player, "m_flVelocityModifier", 1.0);
}