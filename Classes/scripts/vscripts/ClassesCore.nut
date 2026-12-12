::MenuItems <- [];
::EventHandlers <- {};

::TimerLastTick <- 0.0;
::TimerTicks <- 0;

const CLASSES_DEBUG = 0 // Can change classes in match
const HUD_TIMETOCHOOSE = 45
::HUDStatus <- {
    g_bShowHUD      = false,
    g_nTimerTime    = 0.0,
    g_bTimerDone    = false
}

if (!("ClassesStatus" in getroottable()))
{
    ::ClassesStatus <- {
        survivors      = {},
        fromTransition = false,
        isWipe         = false,
        chapterchoosen = false
    };
}

// Functions in classes needs to have one argument, stub or argument
function RegisterClass(id, name, eventsTable)
{
    ::MenuItems.append({ id = id, classname = name, visible = true });

    foreach (eventName, callback in eventsTable)
    {
        if (!(eventName in ::EventHandlers))
            ::EventHandlers[eventName] <- [];

        ::EventHandlers[eventName].append({ classId = id, func = callback });
    }
}

function GetMenuItemById(id)
{
    foreach (item in ::MenuItems)
    {
        if (item.id == id)
            return item;
    }
    return null;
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

function GetHUDText1()
{
    if (!::HUDStatus.g_bShowHUD || ::MenuItems.len() == 0)
        return "";

    local endIdx = (::MenuItems.len() > 5) ? 4 : (::MenuItems.len() - 1);
    return ::BuildMenuChunk(0, endIdx);
}

function GetHUDText2()
{
    if (!::HUDStatus.g_bShowHUD)
        return "";

    local text = "";
    if (::MenuItems.len() > 5)
        text += ::BuildMenuChunk(5, ::MenuItems.len() - 1);

    if (!::HUDStatus.g_bTimerDone && ::HUDStatus.g_nTimerTime != 0)
        text += ceil(HUD_TIMETOCHOOSE - (Time() - ::HUDStatus.g_nTimerTime));

    return text;
}

HUDTable <-
{
    Fields =
    {
        // 127 bytes for one field
        menu_1 =
        {
            slot = HUD_FAR_LEFT,
            datafunc = GetHUDText1,
            flags = HUD_FLAG_ALIGN_LEFT | HUD_FLAG_NOBG
        },
        menu_2 =
        {
            slot = HUD_LEFT_TOP,
            datafunc = GetHUDText2,
            flags = HUD_FLAG_ALIGN_LEFT | HUD_FLAG_NOBG
        }
    }
}

function EndHUDTimer()
{
    AssignRandomClasses();

    PrintSurvivorsClasses();

    RunClassEvent("EndHUDTimer", null);

    SaveTable("ClassesStatus", ::ClassesStatus);
}

function HUDTimerfunc() {
    if (!::HUDStatus.g_bTimerDone && ::HUDStatus.g_nTimerTime != 0.0 && (Time() - ::HUDStatus.g_nTimerTime) >= HUD_TIMETOCHOOSE)
    {
        ::HUDStatus.g_bTimerDone = true;
        ::HUDStatus.g_bShowHUD = false;

        EndHUDTimer();
    }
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

        chosenClass.visible = false;

        ::ClassesStatus.survivors[GetSurvivorKey(player)] <- {
            name = player.GetPlayerName(),
            classid = chosenClass.id
        };

        RunClassEvent("OnRoundStart", null, chosenClass.id);

        availableClasses.remove(randIdx);
    }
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

//#region
const IN_ATTACK     = 1;        // (1 << 0)  ЛКМ (стрельба)
const IN_JUMP       = 2;        // (1 << 1)  Space (прыжок)
const IN_DUCK       = 4;        // (1 << 2)  Ctrl (приседание)
const IN_FORWARD    = 8;        // (1 << 3)  W (вперед)
const IN_BACK       = 16;       // (1 << 4)  S (назад)
const IN_USE        = 32;       // (1 << 5)  E (использовать)
const IN_CANCEL     = 64;       // (1 << 6)  Отмена
const IN_LEFT       = 128;      // (1 << 7)  Поворот влево
const IN_RIGHT      = 256;      // (1 << 8)  Поворот вправо
const IN_MOVELEFT   = 512;      // (1 << 9)  A (шаг влево)
const IN_MOVERIGHT  = 1024;     // (1 << 10) D (шаг вправо)
const IN_ATTACK2    = 2048;     // (1 << 11) ПКМ (приклад / вторичная атака)
const IN_RUN        = 4096;     // (1 << 12) Бег (+run)
const IN_RELOAD     = 8192;     // (1 << 13) R (перезарядка)
const IN_ALT1       = 16384;    // (1 << 14) +alt1
const IN_ALT2       = 32768;    // (1 << 15) +alt2
const IN_SCORE      = 65536;    // (1 << 16) Tab (счет)
const IN_SPEED      = 131072;   // (1 << 17) Shift (медленный шаг)
const IN_WALK       = 262144;   // (1 << 18) Ходьба (+walk)
const IN_ZOOM       = 524288;   // (1 << 19) СКМ (зум снайперки)
const IN_WEAPON1    = 1048576;  // (1 << 20) Сигнал оружия 1
const IN_WEAPON2    = 2097152;  // (1 << 21) Сигнал оружия 2
const IN_BULLRUSH   = 4194304;  // (1 << 22) Рывок
const IN_GRENADE1   = 8388608;  // (1 << 23) +grenade1
const IN_GRENADE2   = 16777216; // (1 << 24) +grenade2
const IN_LOOKSPIN   = 33554432; // (1 << 25) Разворот на 180 (+lookspin)
//#endregion
::PrevPlayerButtons <- {};
function WasButtonJustPressed(player, mask)
{
    if (player == null || !player.IsValid()) return false;
    local cur = player.GetButtonMask();
    local uid = player.GetPlayerUserId();
    local prev = (uid in ::PrevPlayerButtons) ? ::PrevPlayerButtons[uid] : 0;

    return ((cur & mask) == mask) && ((prev & mask) != mask);
}

::IsClassActive <- function(classId) {
    foreach (key, data in ::ClassesStatus.survivors) {
        if (data.classid == classId)
            return true;
    }
    return false;
}

::RunClassEvent <- function(eventName, params, targetClassId = null)
{
    if (!(eventName in ::EventHandlers)) return true;

    foreach (handler in ::EventHandlers[eventName])
    {
        if (targetClassId != null && handler.classId != targetClassId)
            continue;

        if (::IsClassActive(handler.classId))
        {
            if (handler.func.call(this, params) == false)
                return false;
        }
    }
    return true;
}

// 0.25
function TimerOneFourth() {
    if (::TimerLastTick == 0) {
        ::TimerLastTick = Time();
        return;
    }

    if ((Time() - ::TimerLastTick) >= 0.25) {
        ::TimerLastTick = Time();
        ::TimerTicks += 1;

        RunClassEvent("TimerOneFourth", null);
        RunBots();
        DroppedEntity();
        if (::TimerTicks == 4) {
            ::TimerTicks = 0;
        }
    }
}

function StartEveryTick() {
    local modeScope = this;

    local world = Entities.FindByClassname(null, "worldspawn");
    if (world != null) {
        world.ValidateScriptScope();
        world.GetScriptScope().FastThink <- function() {
            EveryTick();
            return 0.033;
        }.bindenv(modeScope); // without bindenv, functions needed to be global

        AddThinkToEnt(world, "FastThink");
    } else printl("No world. Function StartEveryTick");
}

function EveryTick() {
    RunClassEvent("EveryTick", null);
    TimerOneFourth();

    local p = null;
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (p.IsValid() && p.IsSurvivor() && !IsPlayerABot(p))
            ::PrevPlayerButtons[p.GetPlayerUserId()] <- p.GetButtonMask();
    }
}

function RunBots() {
    local ent = null;

    while ((ent = Entities.FindByClassname(ent, "player")) != null)
    {
        if (ent.IsValid() &&
            ent.IsSurvivor() &&
            !ent.IsDead() &&
            GetPlayerClass(ent) != null &&
            IsPlayerABot(ent))
        {
            RunClassEvent("BotLogic", ent, GetPlayerClass(ent));
        }
    }
}

// Update calls every second
function Update() {
    RunClassEvent("TimerOneSec", null);
    HUDTimerfunc();

    foreach (idx, _ in clone ::GlowRequests) ApplyBestEntityGlow(idx); // Clean proxies
}

function GetSurvivorKey(player)
{
    return GetCharacterDisplayName(player);
}

function AllowTakeDamage(damageTable)
{
    if (!RunClassEvent("AllowTakeDamage", damageTable))
        return false;

    return true;
}

function OnGameEvent_map_transition(params)
{
    ::ClassesStatus.fromTransition <- true;
    ::ClassesStatus.isWipe <- false;
    ::ClassesStatus.chapterchoosen <- false;
    SaveTable("ClassesStatus", ::ClassesStatus);
}

function OnGameEvent_mission_lost(params)
{
    ::ClassesStatus.isWipe = true;
    SaveTable("ClassesStatus", ::ClassesStatus);
}

function OnGameEvent_player_incapacitated(params) {
    RunClassEvent("OnGameEvent_player_incapacitated", params);
}

function OnGameEvent_tongue_grab(params) {
    RunClassEvent("OnGameEvent_tongue_grab", params);
}

function OnGameEvent_lunge_pounce(params) {
    RunClassEvent("OnGameEvent_lunge_pounce", params);
}

function OnGameEvent_jockey_ride(params) {
    RunClassEvent("OnGameEvent_jockey_ride", params);
}

function OnGameEvent_charger_carry_start(params) {
    RunClassEvent("OnGameEvent_charger_carry_start", params);
}

function OnGameEvent_player_hurt(params)
{
    RunClassEvent("OnGameEvent_player_hurt", params);
}


function OnGameEvent_infected_hurt(params) {
    RunClassEvent("OnGameEvent_infected_hurt", params);
}

function OnGameEvent_infected_death(params)
{
    RunClassEvent("OnGameEvent_infected_death", params)
}

function GetClassSurvivor(classid)
{
    local player = null;

    while ((player = Entities.FindByClassname(player, "player")) != null)
    {
        if (player.IsValid() && player.IsSurvivor())
        {
            if (GetPlayerClass(player) == classid)
            {
                return player;
            }
        }
    }

    return player;
}

// Zombies Specials Witches Tanks
function CountZombiesAround(ent,radius) {
    if (ent == null || !ent.IsValid())
        return 0;

    local entPos = ent.GetOrigin();
    local count = 0;

    local zombie = null;
    while ((zombie = Entities.FindByClassnameWithin(zombie, "infected", entPos, radius)) != null)
    {
        if (zombie.IsValid() && zombie.GetHealth() > 0 && NetProps.GetPropInt(zombie, "m_lifeState") == 0)
        {
            count++;
        }
    }

    local si = null;
    while ((si = Entities.FindByClassnameWithin(si, "player", entPos, radius)) != null)
    {
        if (si.IsValid() && !si.IsSurvivor() && !si.IsDead() && !si.IsDying())
        {
            count++;
        }
    }

    local witch = null;
    while ((witch = Entities.FindByClassnameWithin(witch, "witch", entPos, radius)) != null)
    {
        if (witch.IsValid() && witch.GetHealth() > 0 && NetProps.GetPropInt(witch, "m_lifeState") == 0)
        {
            count++;
        }
    }

    return count;
}

// TakeDamage(100.0, 64, attacker); BOTS CANT EXPLODE if initiator is bot!! I wasted an hour trying to understand that.

function IsItemCarried(ent)
{
    if (ent == null || !ent.IsValid())
        return true;

    // Если предмет прикреплён к рукам игрока
    if (ent.GetMoveParent() != null)
        return true;

    // Для weapon_* проверяем состояние оружия (0 = лежит на земле, 1/2 = в инвентаре/руках)
    if (NetProps.HasProp(ent, "m_iState") && NetProps.GetPropInt(ent, "m_iState") != 0)
        return true;

    // m_hOwner (в отличие от m_hOwnerEntity / GetOwnerEntity) очищается при выбрасывании
    if (NetProps.HasProp(ent, "m_hOwner") && NetProps.GetPropEntity(ent, "m_hOwner") != null)
        return true;

    return false;
}

function OnGameEvent_weapon_reload(params)
{
    RunClassEvent("OnGameEvent_weapon_reload", params)
}

function PrintSurvivorsClasses()
{
    foreach (key, data in ::ClassesStatus.survivors)
    {
        local item = GetMenuItemById(data.classid);
        local className = (item != null) ? item.classname : "None";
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
    if (player == null || !player.IsValid() || !("text" in params) || params.text == null)
        return;

    local text = strip(params.text);

    if (text == "!classes") {
        PrintSurvivorsClasses();
    }

    RunClassEvent("OnGameEvent_player_say", params);

    if (text.len() < 2 || text[0] != '!' || text[1] < '1' || text[1] > '9')
        return;

    if (text.len() > 2 && text[2] != ' ')
        return;

    local num = text.slice(1, 2).tointeger();

    // Проверяем валидность и доступность пункта меню
    local menuItem = GetMenuItemById(num);
    if (menuItem == null || !menuItem.visible)
        return;

    local target = null;

    // Если команда с аргументом (например: "!1 bot" или "!1 Nick")
    if (text.len() > 3)
    {
        local arg = strip(text.slice(3));

        if (arg.tolower() == "bot")
        {
            local freeBots = [];
            local allBots = [];
            local survivor = null;

            while ((survivor = Entities.FindByClassname(survivor, "player")) != null)
            {
                if (survivor.IsValid() && survivor.IsSurvivor() && IsPlayerABot(survivor))
                {
                    allBots.append(survivor);
                    if (GetPlayerClass(survivor) == null)
                        freeBots.append(survivor);
                }
            }

            // Приоритет ботам без класса; если у всех уже есть класс — берём любого (в дебаге или пока таймер идёт)
            if (freeBots.len() == 0)
            {
                ClientPrint(player, 3, "No bots available.");
                return;
            }

            target = freeBots[RandomInt(0, freeBots.len() - 1)];
        }
        else if (arg != "")
        {
            local foundTarget = null;
            local searchName = arg.tolower();
            local survivor = null;

            while ((survivor = Entities.FindByClassname(survivor, "player")) != null)
            {
                if (survivor.IsValid() && survivor.IsSurvivor())
                {
                    if (survivor.GetPlayerName().tolower().find(searchName) != null)
                    {
                        foundTarget = survivor;
                        break;
                    }
                }
            }

            if (foundTarget == null)
            {
                ClientPrint(player, 3, "Player or bot not found.");
                return;
            }

            // Запрещаем выдавать класс другим реальным игрокам
            if (foundTarget != player && !IsPlayerABot(foundTarget))
            {
                ClientPrint(player, 3, "You can only assign a class to yourself or a bot.");
                return;
            }

            target = foundTarget;
        }
    }
    else
    {
        // Обычный выбор для себя ("!1")
        target = player;
    }

    if (target == null)
        return;

    // Проверяем, можно ли менять класс выбранной цели (тебе или боту)
    if (GetPlayerClass(target) != null && !CLASSES_DEBUG && ::HUDStatus.g_bTimerDone == true)
        return;

    // Выдаём класс цели
    try
    {
        menuItem.visible = false;

        if (target == player)
            ClientPrint(player, 3, "Choosen Class: " + menuItem.classname);
        else
            ClientPrint(player, 3, "Choosen Class for " + target.GetPlayerName() + ": " + menuItem.classname);

        ::ClassesStatus.survivors[GetSurvivorKey(target)] <- {
            name = target.GetPlayerName(),
            classid = menuItem.id
        };

        RunClassEvent("OnRoundStart", null, menuItem.id);
        SaveTable("ClassesStatus", ::ClassesStatus);
    }
    catch (e) {}

    // PLAYERS CHOOSED CLASS
    if (!::HUDStatus.g_bTimerDone && PlayersChoosedClass()) {
        ::HUDStatus.g_bTimerDone = true;
        ::HUDStatus.g_bShowHUD = false;
        EndHUDTimer();
    }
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

// function OnGameEvent_weapon_fire(params)
// {
// }

// function OnGameEvent_game_start(params)
// {
// }

function OnGameEvent_item_pickup(params)
{
    RunClassEvent("OnGameEvent_item_pickup", params);
}

function IsScavengeEntity(ent)
{
    if (ent == null || !ent.IsValid())
        return false;

    if (ent.GetClassname() == "weapon_scavenge_item_spawn")
        return true;

    if (NetProps.HasProp(ent, "m_nSkin") && NetProps.GetPropInt(ent, "m_nSkin") == 1)
    {
        local model = ent.GetModelName().tolower();
        if (model.find("gascan") != null || model.find("scavenge") != null)
            return true;
    }

    return false;
}

// When player takes item, engine saves m_Glow.m_iGlowType for future weapon_*
local heldItems = {}; // [userid] = handle канистры или пропа
function IsExplosiveProp(ent)
{
    if (ent == null || !ent.IsValid())
        return false;

    local model = ent.GetModelName().tolower();
    return (model.find("gascan") != null ||
            model.find("propane") != null ||
            model.find("oxygen") != null ||
            model.find("explosive_box") != null);
}

function GetPlayerHeldExplosive(player)
{
    local prop = NetProps.GetPropEntity(player, "m_hUseEntity");
    if (prop != null && prop.IsValid() && prop.GetClassname() == "prop_physics" && IsExplosiveProp(prop))
    {
        return prop;
    }

    local weapon = GetHoldingWeaponByName(player, "weapon_gascan");
    if (weapon != null)
        return weapon;

    return null;
}

function DroppedEntity()
{
    local player = null;
    while ((player = Entities.FindByClassname(player, "player")) != null)
    {
        if (!player.IsSurvivor()) continue;

        local uid = player.GetPlayerUserId();
        local currentItem = GetPlayerHeldExplosive(player);
        local prevItem = (uid in heldItems) ? heldItems[uid] : null;

        if (prevItem != null && prevItem.IsValid() && currentItem != prevItem)
        {
            CleanupDroppedEntity(prevItem);
            RunClassEvent("OnExplosiveDropped", { player = player, item = prevItem});
        }

        heldItems[uid] <- currentItem;
    }
}

function GetInfectedType(ent)
{
    if (ent == null || !ent.IsValid()) return null;

    local cls = ent.GetClassname();

    // Обычные зомби
    if (cls == "infected")
    {
        return NetProps.GetPropInt(ent, "m_lifeState") == 0 ? "common" : null;
    }

    // Ведьма
    if (cls == "witch")
    {
        return NetProps.GetPropInt(ent, "m_lifeState") == 0 ? "witch" : null;
    }

    // Особые заражённые и Танк
    if (cls == "player")
    {
        if (NetProps.GetPropInt(ent, "m_iTeamNum") == 3 && NetProps.GetPropInt(ent, "m_lifeState") == 0)
        {
            local zClass = NetProps.GetPropInt(ent, "m_zombieClass");

            if (zClass == 8) return "tank";    // Танк
            if (zClass >= 1 && zClass <= 6) return "special"; // Охотник, Курильщик, Толстяк, Плевальщица, Жокей, Громила
        }
    }

    return null;
}

function IsInfectedTarget(ent) {
    if (ent == null || !ent.IsValid()) return false;
    local cls = ent.GetClassname();
    return cls == "infected" || cls == "witch" || (cls == "player" && NetProps.GetPropInt(ent, "m_iTeamNum") == 3);
}

// New era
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

function NeedsGlowProxy(ent) {
    local cls = ent.GetClassname();
    return cls == "player" || cls == "infected" || cls == "witch";
}

function ApplyBestEntityGlow(idx)
{
    if (!(idx in ::GlowRequests))
        return;

    local entry = ::GlowRequests[idx];
    local ent = entry.ent;

    if (ent == null || !ent.IsValid() || (NeedsGlowProxy(ent) && NetProps.GetPropInt(ent, "m_lifeState") != 0)) {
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

    if (entry.activeSource == bestSource)
        return;

    entry.activeSource = bestSource;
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

::SpeedRequests <- {}; // [userid] = { [source] = mult }
function ApplyBestPlayerSpeed(player)
{
    if (player == null || !player.IsValid() || player.IsDead() || player.IsDying())
        return;

    local uid = player.GetPlayerUserId();
    local finalSpeed = 1.0;

    if (uid in ::SpeedRequests)
    {
        foreach (src, mult in ::SpeedRequests[uid])
            finalSpeed *= mult;
    }

    if (fabs(NetProps.GetPropFloat(player, "m_flLaggedMovementValue") - finalSpeed) > 0.001)
        NetProps.SetPropFloat(player, "m_flLaggedMovementValue", finalSpeed);
}

function RequestPlayerSpeed(player, source, mult)
{
    if (player == null || !player.IsValid()) return;
    local uid = player.GetPlayerUserId();

    if (!(uid in ::SpeedRequests))
        ::SpeedRequests[uid] <- {};

    if (!(source in ::SpeedRequests[uid]) || fabs(::SpeedRequests[uid][source] - mult) > 0.001)
    {
        ::SpeedRequests[uid][source] <- mult;
        ApplyBestPlayerSpeed(player);
    }
}

function ReleasePlayerSpeed(player, source)
{
    if (player == null || !player.IsValid()) return;
    local uid = player.GetPlayerUserId();

    if (uid in ::SpeedRequests && source in ::SpeedRequests[uid])
    {
        delete ::SpeedRequests[uid][source];
        if (::SpeedRequests[uid].len() == 0)
            delete ::SpeedRequests[uid];
        ApplyBestPlayerSpeed(player);
    }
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

function IsSurvivorGrabbed(player)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor())
        return false;

    local ent = NetProps.GetPropEntity(player, "m_tongueOwner");    // Курильщик
    if (ent != null && ent.IsValid()) return true;

    ent = NetProps.GetPropEntity(player, "m_pounceAttacker");        // Охотник
    if (ent != null && ent.IsValid()) return true;

    ent = NetProps.GetPropEntity(player, "m_jockeyAttacker");        // Жокей
    if (ent != null && ent.IsValid()) return true;

    ent = NetProps.GetPropEntity(player, "m_pummelAttacker");        // Громила (добивает)
    if (ent != null && ent.IsValid()) return true;

    ent = NetProps.GetPropEntity(player, "m_carryAttacker");         // Громила (несёт)
    if (ent != null && ent.IsValid()) return true;

    return false;
}

// In incap [IN_USE IN_ATTACK2] dont work
function GiveAdrenalineEffect(player, duration = 15.0, givehp = 25.0)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor() || player.IsDead())
        return;

    player.UseAdrenaline(duration);

    local hp = player.GetHealth();
    local maxHp = player.GetMaxHealth();
    local newTemp = player.GetHealthBuffer() + givehp;

    if (hp + newTemp > maxHp)
        newTemp = (maxHp - hp).tofloat();

    player.SetHealthBuffer(newTemp > 0.0 ? newTemp : 0.0);
}

// CONTENTS_SOLID (1) | CONTENTS_WINDOW (2) | CONTENTS_GRATE (8) | CONTENTS_MOVEABLE (16384)
function TraceLineAtAim(player,ignoresmask, maxDist = 1000.0) {
    local startPos = player.EyePosition();
    local trace = {
        start = startPos,
        end = startPos + (player.EyeAngles().Forward() * maxDist),
        ignore = player,
        mask = ignoresmask
    };
    TraceLine(trace);

    return trace.pos;
}

function TraceLineFast(startPos,endPos,ignoreent,ignoresmask) {
    local hit = null;

    local trace = {
        start = startPos,
        end = endPos,
        mask = ignoresmask
    };

    if (ignoreent != null)
    {
        trace.ignore <- ignoreent;
    }

    TraceLine(trace);

    return {
        hit = trace.hit,
        pos = trace.pos,
        ent = ("enthit" in trace ? trace.enthit : null)
    };
}

// params.startPos
// params.endPos
// params.maxSteps
// params.startignoredEnt (null или CBaseEntity)
// params.targetEnt (опционально: сущность, на которой нужно остановить луч)
// params.mask (например, 33636363 — MASK_SHOT)
function TraceLinethrough(params, func) {
    local startPos = params.startPos;
    local endPos = params.endPos;
    local ignoreEnt = ("startignoredEnt" in params) ? params.startignoredEnt : null;
    local targetEnt = ("targetEnt" in params) ? params.targetEnt : null;
    local maxSteps = ("maxSteps" in params) ? params.maxSteps : 8;

    local dir = endPos - startPos;
    local totalDist = dir.Length();
    if (totalDist < 1.0) return;
    dir = dir * (1.0 / totalDist);

    for (local i = 0; i < maxSteps; i++) {
        local info = TraceLineFast(startPos, endPos, ignoreEnt, params.mask);

        if (!info.hit) {
            break;
        }

        if (targetEnt != null && info.ent == targetEnt) {
            break;
        }

        if (info.ent == null || info.ent.GetEntityIndex() == 0) {
            break;
        }

        if (func != null) {
            func(info);
        }

        startPos = info.pos + (dir * 2.0);
        ignoreEnt = info.ent;

        if ((endPos - startPos).Dot(dir) <= 0.0) {
            break;
        }
    }
}

function GetClearSpan(origin, dir, maxHalfDist, ignoreEnt = null, inset = 0.5, mask = 33636363)
{
    local lenSq = dir.LengthSqr();
    if (lenSq < 0.0001) return null;
    dir = dir * (1.0 / sqrt(lenSq));

    local t1 = TraceLineFast(origin, origin - (dir * maxHalfDist), ignoreEnt, mask);
    local t2 = TraceLineFast(origin, origin + (dir * maxHalfDist), ignoreEnt, mask);

    local p1 = t1.hit ? (t1.pos + (dir * inset)) : (origin - (dir * (maxHalfDist - inset)));
    local p2 = t2.hit ? (t2.pos - (dir * inset)) : (origin + (dir * (maxHalfDist - inset)));

    return {
        p1 = p1,
        p2 = p2,
        center = (p1 + p2) * 0.5,
        length = (p2 - p1).Length(),
        hit1 = t1.hit,
        hit2 = t2.hit
    };
}

function GetEntitySpan(ent, heightOffset = 0.0, extraReach = 16.0, inset = 0.5, mask = 33636363)
{
    if (ent == null || !ent.IsValid()) return null;

    local mins = NetProps.GetPropVector(ent, "m_Collision.m_vecMins");
    local maxs = NetProps.GetPropVector(ent, "m_Collision.m_vecMaxs");
    if (mins == null || maxs == null) return null;

    local sizeX = fabs(maxs.x - mins.x);
    local sizeY = fabs(maxs.y - mins.y);

    local ang = ent.GetAngles();
    local dir = (sizeX >= sizeY) ? ang.Forward() : ang.Left();
    local halfLen = ((sizeX >= sizeY) ? sizeX : sizeY) * 0.5;

    dir = Vector(dir.x, dir.y, 0.0);
    if (dir.LengthSqr() < 0.0001 || halfLen <= 1.0) return null;

    local center = ent.GetCenter();
    local mid = Vector(center.x, center.y, center.z + heightOffset);

    return GetClearSpan(mid, dir, halfLen + extraReach, ent, inset, mask);
}

function OnGameEvent_heal_success(params)
{
    RunClassEvent("OnGameEvent_heal_success", params);
}

function OnGameplayStart()
{
    StartEveryTick(); // Think timer

    ::TimerLastTick = 0.0;
    ::TimerTicks = 0;

    ::GlowRequests.clear();
    ::SpeedRequests.clear();
    ::PrevPlayerButtons.clear();
    heldItems.clear();

    RestoreTable("ClassesStatus", ::ClassesStatus);

    local fromTransition = ("fromTransition" in ::ClassesStatus && ::ClassesStatus.fromTransition);
    local isWipe = ("isWipe" in ::ClassesStatus && ::ClassesStatus.isWipe);

    if (!fromTransition && !isWipe) {
        ::ClassesStatus.chapterchoosen <- true;
    }

    local isChapterChosen = ("chapterchoosen" in ::ClassesStatus && ::ClassesStatus.chapterchoosen);

    if (isChapterChosen)
    {
        ::ClassesStatus.survivors = {};
        ::ClassesStatus.fromTransition <- false;
        ::ClassesStatus.isWipe <- false;
        ::ClassesStatus.chapterchoosen <- true;
        SaveTable("ClassesStatus", ::ClassesStatus);

        foreach (item in ::MenuItems)
        {
            item.visible = true;
        }

        ::HUDStatus.g_bTimerDone = false;
        ::HUDStatus.g_nTimerTime = Time();
        ::HUDStatus.g_bShowHUD = true;

        HUDSetLayout(HUDTable);
        HUDPlace(HUD_FAR_LEFT, 0.01, 0.25, 0.3, 0.5);
        HUDPlace(HUD_LEFT_TOP, 0.01, 0.34, 0.3, 0.5);
    } else {
        ::ClassesStatus.fromTransition <- false;
        ::ClassesStatus.isWipe <- false;
        ::ClassesStatus.chapterchoosen <- false;
        SaveTable("ClassesStatus", ::ClassesStatus);

        ::HUDStatus.g_bTimerDone = true;
        ::HUDStatus.g_bShowHUD = false;

        PrintSurvivorsClasses();

        foreach (key, data in ::ClassesStatus.survivors)
        {
            local item = GetMenuItemById(data.classid);
            if (item != null)
                item.visible = false;
        }
    }

    RunClassEvent("OnGameplayStart", null);
    RunClassEvent("OnRoundStart", null);
}

__CollectEventCallbacks(this, "OnGameEvent_", "GameEventCallbacks", RegisterScriptGameEventListener);