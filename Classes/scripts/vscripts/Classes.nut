const MEDIC_CLASS_ID = 1
const SOLDIER_CLASS_ID = 2
const COLLECTOR_CLASS_ID = 3
const LUMBERJACK_CLASS_ID = 4
const ASSASIN_CLASS_ID = 5

const M_PROCENT_TOHEALER = 0.4
const M_MOREHEALPROCENT = 0.1

const S_AMMOFORHS = 1
const S_BOOSTRELOAD = 1.1 // 10%

const C_GASCAN_SPEED = 1.25;
const C_AURA_RADIUS = 300
const C_AURA_COLOR = 15773244 // R + (G * 256) + (B * 65536);
local C_auras = [
    "weapon_*",
    "prop_health_cabinet",
    "upgrade_spawn"
];
local C_highlightedItems = {};
/*
    weapon_*                weapon_smg              weapon_pumpshotgun      weapon_rifle        weapon_hunting_rifle
    weapon_shotgun_chrome                           weapon_shotgun_chrome   weapon_rifle_ak47   weapon_sniper_military
    weapon_pistol           weapon_smg_silenced     weapon_shotgun_spas     weapon_rifle_desert weapon_sniper_awp
    weapon_pistol_magnum    weapon_smg_mp5          weapon_autoshotgun      weapon_rifle_sg552  weapon_sniper_scout
                                                                            weapon_rifle_m60

    weapon_grenade_launcher weapon_first_aid_kit    weapon_adrenaline   weapon_vomitjar                 weapon_gascan        weapon_fireworkcrate
    weapon_melee            weapon_defibrillator    weapon_molotov      weapon_upgradepack_incendiary   weapon_propanetank   weapon_gnome
    weapon_chainsaw         weapon_pain_pills       weapon_pipe_bomb    weapon_upgradepack_explosive    weapon_oxygentank    weapon_cola_bottles

    weapon_spawn
    weapon_item_spawn
    weapon_ammo_spawn
    weapon_scavenge_item_spawn
    upgrade_spawn
    prop_health_cabinet
*/

const L_CHAINSAWSPEEDBOST     = 1.15 // 15%
const L_FIREAXEATTACKSPEED    = 1.50 // 50%

::MenuItems <- [
    { id = MEDIC_CLASS_ID, classname = "Medic", visible = true },
    { id = SOLDIER_CLASS_ID, classname = "Soldier", visible = true },
    { id = COLLECTOR_CLASS_ID, classname = "Collector", visible = true },
    { id = LUMBERJACK_CLASS_ID, classname = "Lumberjack", visible = true },
    { id = ASSASIN_CLASS_ID, classname = "Assasin", visible = true },
    { id = 6, classname = "Assassin", visible = true },
    { id = 7, classname = "Commander", visible = true },
    { id = 8, classname = "Technician", visible = true },
    { id = 9, classname = "Mage", visible = true }
];

if (!("ClassesStatus" in getroottable()))
{
    ::ClassesStatus <- {
        survivors = {}
    };
    RestoreTable("ClassesStatus", ::ClassesStatus);
}

const CLASSES_DEBUG = 0
const HUD_TIMETOCHOOSE = 30
::HUDStatus <- {
    g_bShowHUD      = false,
    g_nTimerTime    = 0.0,
    g_bTimerDone    = false
}

::BuildMenuChunk <- function(startIdx, endIdx)
{
    local str = "";
    for (local i = startIdx; i <= endIdx; i++)
    {
        if (::MenuItems[i].visible)
            str += ::MenuItems[i].id.tostring() + ". " + ::MenuItems[i].classname + "\n";
        else
            str += " \n";
    }
    return str;
}

function GetHUDText()
{
    if (!::HUDStatus.g_bShowHUD)
        return "";

    local text = ::BuildMenuChunk(0, 8);

    if (::HUDStatus.g_bTimerDone == false && ::HUDStatus.g_nTimerTime != 0) text += ceil(HUD_TIMETOCHOOSE - (Time() - ::HUDStatus.g_nTimerTime));

    return text;
}

function AssignRandomClass(player)
{
    if (GetPlayerClass(player) != null) return;

    local availableClasses = [];
    foreach (item in ::MenuItems)
    {
        if (item.visible)
            availableClasses.append(item);
    }

    if (availableClasses.len() > 0)
    {
        local randIdx = RandomInt(0, availableClasses.len() - 1);
        local chosenClass = availableClasses[randIdx];

        ::MenuItems[chosenClass.id - 1].visible = false;

        ::ClassesStatus.survivors[GetSurvivorKey(player)] <- {
            name = player.GetPlayerName(),
            classid = chosenClass.id
        };

        availableClasses.remove(randIdx);
    }

    SaveTable("ClassesStatus", ::ClassesStatus);
}

// Assigns who dont have class
function AssignRandomClasses() {
    local player = null;
    while ((player = Entities.FindByClassname(player, "player")) != null)
    {
        if (player.IsValid() && player.IsSurvivor())
        {
            AssignRandomClass(player);
        }
    }
}

function EndTimer()
{
    AssignRandomClasses();

    PrintSurvivorsClasses();
}

function HUDTimerfunc() {
    if (!::HUDStatus.g_bTimerDone && ::HUDStatus.g_nTimerTime != 0.0 && (Time() - ::HUDStatus.g_nTimerTime) >= HUD_TIMETOCHOOSE)
    {
        ::HUDStatus.g_bTimerDone = true;
        ::HUDStatus.g_bShowHUD = false;

        EndTimer();
    }
}

HUDTable <-
{
    Fields =
    {
        menu_1 =
        {
            slot = HUD_FAR_LEFT,
            datafunc = GetHUDText,
            flags = HUD_FLAG_ALIGN_LEFT | HUD_FLAG_NOBG
        }
    }
}

function Update() {
    C_Aurafunc();

    C_UpdateGascan();

    L_Chainsawfunc();

    HUDTimerfunc();
}

// function GetSurvivorKey(player)
// {
//     if (IsPlayerABot(player))
//         return "bot_" + GetCharacterDisplayName(player); // "bot_Ellis", "bot_Coach" и т.д.

//     local steamId = player.GetNetworkIDString(); // Для человека: "STEAM_1:0:12345678"
//     // Защита для локального сервера (если SteamID не выдался или равен "BOT" / "STEAM_ID_LAN")
//     if (steamId == "" || steamId == "BOT" || steamId == "STEAM_ID_LAN")
//         return "player_" + player.GetPlayerName();

//     return steamId;
// }

function GetSurvivorKey(player)
{
    return GetCharacterDisplayName(player);
}


function OnGameEvent_infected_hurt(params) {
    L_Fireaxefunc(params);
}

function OnGameEvent_infected_death(params)
{
    local killer = null;
    if ("attacker" in params)
        killer = GetPlayerFromUserID(params.attacker);

    if (killer != null)
    {
        if (GetPlayerClass(killer) == SOLDIER_CLASS_ID)
        {
            local weapon = GetHoldingWeaponByName(killer,null);
            local maxClip = weapon.GetMaxClip1();
            local currentClip = weapon.Clip1();

            if (maxClip > 0 && currentClip < maxClip)
            {
                local newClip = currentClip + S_AMMOFORHS;
                if (newClip > maxClip)
                    newClip = maxClip;
                NetProps.SetPropInt(weapon, "m_iClip1", newClip);
            }
        }
    }
}

::ApplyFastReload <- function(player, speedMult)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor())
        return;

    local weapon = player.GetActiveWeapon();
    if (weapon == null || !weapon.IsValid())
        return;

    if (NetProps.GetPropInt(weapon, "m_bInReload") == 0)
        return;

    local curTime = Time();
    local nextAttack = NetProps.GetPropFloat(weapon, "m_flNextPrimaryAttack");
    local remaining = nextAttack - curTime;

    if (remaining > 0.05)
    {
        local newNextAttack = curTime + (remaining / speedMult);
        NetProps.SetPropFloat(weapon, "m_flNextPrimaryAttack", newNextAttack);
        NetProps.SetPropFloat(weapon, "m_flNextSecondaryAttack", newNextAttack);
        NetProps.SetPropFloat(player, "m_flNextAttack", newNextAttack);
    }
}

function GetClassSurvivor(classid)
{
    local player = null;

    while ((player = Entities.FindByClassname(player, "player")) != null)
    {
        if (player.IsValid() && player.IsSurvivor() && !player.IsDead() && !player.IsDying())
        {
            if (GetPlayerClass(player) == classid)
            {
                return player;
            }
        }
    }

    return player;
}

function OnGameEvent_weapon_reload(params)
{
    local player = GetPlayerFromUserID(params.userid);
    if (player == null)
        return;

    if (GetPlayerClass(player) == SOLDIER_CLASS_ID) {
        DoEntFire("!activator", "RunScriptCode", "ApplyFastReload(self, " + S_BOOSTRELOAD + ")", 0.01, player, null);
    }
}

function SetItemGlow(ent, enable)
{
    if (ent == null || !ent.IsValid())
        return;

    if (enable)
    {
        NetProps.SetPropInt(ent, "m_Glow.m_iGlowType", 3);
        NetProps.SetPropInt(ent, "m_Glow.m_nGlowRange", C_AURA_RADIUS.tointeger());
        NetProps.SetPropInt(ent, "m_Glow.m_glowColorOverride", C_AURA_COLOR);
    }
    else
    {
        NetProps.SetPropInt(ent, "m_Glow.m_iGlowType", 0);
        NetProps.SetPropInt(ent, "m_Glow.m_nGlowRange", 0);
        NetProps.SetPropInt(ent, "m_Glow.m_glowColorOverride", 0);
    }
}

function PrintSurvivorsClasses()
{
    foreach (key, data in ::ClassesStatus.survivors)
    {
        local className = "None";
        local idx = data.classid - 1; // Для массива

        if (idx >= 0 && idx < ::MenuItems.len())
            className = ::MenuItems[idx].classname;

        ClientPrint(null, 3, " \x03" + data.name + "\x01 — \x04" + className);
    }
}

function PlayersChoosedClass()
{
    local humanCount = 0;
    local player = null;

    while ((player = Entities.FindByClassname(player, "player")) != null)
    {
        if (player.IsValid() && player.IsSurvivor() && !IsPlayerABot(player))
        {
            humanCount++;
            if (GetPlayerClass(player) == null)
                return false;
        }
    }

    if (humanCount > 0)
    {
        return true;
    }

    return false;
}

// Return True if peoplesneeded characters have class
function AllChoosedClass(peoplesneeded)
{
    local Count = 0;
    local player = null;

    while ((player = Entities.FindByClassname(player, "player")) != null)
    {
        if (player.IsValid() && player.IsSurvivor())
        {
            Count++;
            if (GetPlayerClass(player) == null)
                return false;
        }
    }

    if (Count >= peoplesneeded)
    {
        return true;
    }

    return false;
}

function OnGameEvent_player_say(params)
{
    local player = GetPlayerFromUserID(params.userid);
    if (!player) return;

    local text = strip(params.text);

    if (text == "!classes") {
        PrintSurvivorsClasses();
    }

    if (GetPlayerClass(player) != null && !CLASSES_DEBUG && ::HUDStatus.g_bTimerDone == true) return;
    if (text.len() == 2 && text[0] == '!')
    {
        try
        {
            local num = text.slice(1, 2).tointeger();

            if (::MenuItems.len() > 0 && num >= ::MenuItems[0].id && num <= ::MenuItems[::MenuItems.len() - 1].id && num <= ::MenuItems.len() && ::MenuItems[num - 1].visible == true)
            {
                ::MenuItems[num-1].visible = false;
                ClientPrint(player, 3, "Choosen Class: " + ::MenuItems[num - 1].classname);
                ::ClassesStatus.survivors[GetSurvivorKey(player)] <- {
                    name = player.GetPlayerName(),
                    classid = ::MenuItems[num - 1].id
                };
                SaveTable("ClassesStatus", ::ClassesStatus);
            }

        }
        catch (e) {}
    }

    // PLAYERS CHOOSED CLASS
    if (PlayersChoosedClass()) {
        ::HUDStatus.g_nTimerTime -= HUD_TIMETOCHOOSE;
        ::HUDStatus.g_bShowHUD = false;
    }
}

function C_IsHoldingQuestGascan(player)
{
    if (player == null || !player.IsValid())
        return false;

    local weapon = player.GetActiveWeapon();
    if (weapon == null || !weapon.IsValid())
        return false;

    if (weapon.GetClassname() != "weapon_gascan")
        return false;

    local model = weapon.GetModelName().tolower();
    local skin = NetProps.GetPropInt(weapon, "m_nSkin");

    if (skin == 1 || model.find("scavenge") != null)
        return true;

    return false;
}

function C_UpdateGascan() {
    local player = GetClassSurvivor(COLLECTOR_CLASS_ID);

    local targetSpeed = C_IsHoldingQuestGascan(player) ? C_GASCAN_SPEED : 1.0;

    if (NetProps.GetPropFloat(player, "m_flLaggedMovementValue") != targetSpeed)
    {
        NetProps.SetPropFloat(player, "m_flLaggedMovementValue", targetSpeed);
    }
}

function C_Aurafunc() {
    local survivor = GetClassSurvivor(COLLECTOR_CLASS_ID);
    local validSurvivor = (survivor != null && survivor.IsValid() && !survivor.IsDead() && !survivor.IsDying());
    local origin = validSurvivor ? survivor.GetOrigin() : Vector(0, 0, 0);

    local toRemove = [];
    foreach (idx, ent in C_highlightedItems)
    {
        if (ent == null || !ent.IsValid() || ent.GetOwnerEntity() != null || !validSurvivor)
        {
            if (ent != null && ent.IsValid())
                SetItemGlow(ent, false);
            toRemove.append(idx);
            continue;
        }

        local dist = (ent.GetOrigin() - origin).Length();
        if (dist > C_AURA_RADIUS)
        {
            SetItemGlow(ent, false);
            toRemove.append(idx);
        }
    }
    foreach (idx in toRemove)
    {
        delete C_highlightedItems[idx];
    }

    if (validSurvivor)
    {
        foreach (cls in C_auras)
        {
            local ent = null;
            while ((ent = Entities.FindByClassnameWithin(ent, cls, origin, C_AURA_RADIUS)) != null)
            {
                if (ent.GetOwnerEntity() != null)
                    continue;

                local idx = ent.GetEntityIndex();
                if (!(idx in C_highlightedItems))
                {
                    SetItemGlow(ent, true);
                    C_highlightedItems[idx] <- ent;
                }
            }
        }
    }
}

function IsHoldingWeaponByName(player, weaponName)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor())
        return false;

    local weapon = player.GetActiveWeapon();
    if (weapon == null || !weapon.IsValid())
        return false;

    local cls = weapon.GetClassname().tolower();
    local search = weaponName.tolower();

    if (cls == search || cls == "weapon_" + search)
        return true;

    if (cls.find(search) != null)
        return true;

    if (cls == "weapon_melee")
    {
        local meleeName = NetProps.GetPropString(weapon, "m_strMapSetScriptName").tolower();
        if (meleeName == search || meleeName.find(search) != null)
            return true;
    }

    return false;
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

function L_Chainsawfunc() {
    local player = GetClassSurvivor(LUMBERJACK_CLASS_ID);

    local targetSpeed = IsHoldingWeaponByName(player, "weapon_chainsaw") ? L_CHAINSAWSPEEDBOST : 1.0;

    if (NetProps.GetPropFloat(player, "m_flLaggedMovementValue") != targetSpeed)
    {
        NetProps.SetPropFloat(player, "m_flLaggedMovementValue", targetSpeed);
    }
}

function L_Fireaxefunc(params) {
    if (!("attacker" in params))
        return;

    local attacker = GetPlayerFromUserID(params.attacker);
    local lumberjack = GetClassSurvivor(LUMBERJACK_CLASS_ID);

    if (attacker == null || attacker != lumberjack)
        return;

    local weapon = GetHoldingWeaponByName(attacker, "fireaxe");
    if (weapon == null)
        return;

    local curTime = Time();
    local nextAttack = NetProps.GetPropFloat(weapon, "m_flNextPrimaryAttack");
    local remaining = nextAttack - curTime;

    if (remaining > 0.05)
    {
        local newNextAttack = curTime + (remaining / L_FIREAXEATTACKSPEED);
        NetProps.SetPropFloat(weapon, "m_flNextPrimaryAttack", newNextAttack);
        NetProps.SetPropFloat(weapon, "m_flNextSecondaryAttack", newNextAttack);
        NetProps.SetPropFloat(attacker, "m_flNextAttack", newNextAttack);
    }
}

function OnGameEvent_weapon_fire(params)
{
}

function OnGameEvent_game_start(params)
{
    ::ClassesStatus.survivors.clear();
    SaveTable("ClassesStatus", ::ClassesStatus);
}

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

function GetPlayerClass(player)
{
    if (player == null || !player.IsValid())
        return null;

    local key = GetSurvivorKey(player);

    if (key in ::ClassesStatus.survivors)
        return ::ClassesStatus.survivors[key].classid;

    return null;
}

function OnGameEvent_heal_success(params)
{
    local healer = GetPlayerFromUserID(params.userid);
    local target = GetPlayerFromUserID(params.subject);
    local restored = params.health_restored;

    if (healer == null || target == null || restored <= 0) return;

    if (GetPlayerClass(healer) == MEDIC_CLASS_ID)
    {
        local bonusHeal = (restored * M_MOREHEALPROCENT + 0.5).tointeger();
        AddHealth(target, bonusHeal);

        if (healer != target)
        {
            local returnHp = ((restored + bonusHeal) * M_PROCENT_TOHEALER + 0.5).tointeger();
            AddHealth(healer, returnHp);
        }
    }
}

// TODO Если игрок ничего не выбрал.
function OnGameplayStart()
{
    if (Director.IsFirstMapInScenario()) {
        ::ClassesStatus.survivors = {};
        SaveTable("ClassesStatus", ::ClassesStatus);
    } else {
        foreach (key, data in ::ClassesStatus.survivors)
        {
            local idx = data.classid - 1;
            if (idx >= 0 && idx < ::MenuItems.len())
            {
                ::MenuItems[idx].visible = false;
            }
        }

        if (::ClassesStatus.survivors.len() >= 4) return;
    }

    if (AllChoosedClass(4)) return;

    if (!::HUDStatus.g_bTimerDone && ::HUDStatus.g_nTimerTime == 0.0)
    {
        ::HUDStatus.g_nTimerTime = Time();
        ::HUDStatus.g_bShowHUD = true;
    }
    HUDSetLayout(HUDTable);
    HUDPlace(HUD_FAR_LEFT, 0.01, 0.25, 0.3, 0.5);
}

__CollectEventCallbacks(this, "OnGameEvent_", "GameEventCallbacks", RegisterScriptGameEventListener);