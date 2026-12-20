::MenuItems <- [];
::EventHandlers <- {};
::ResetHandlers <- [];
::ClassSurvivorCache <- {};

if (!("CLASSES_DEBUG" in getroottable()))
    ::CLASSES_DEBUG <- false;

function RunClassEvent(eventName, params, targetClassId = null)
{
    if (!(eventName in ::EventHandlers)) return true;

    foreach (handler in ::EventHandlers[eventName])
    {
        if (targetClassId != null && handler.classId != targetClassId)
            continue;

        if (::IsClassActive(handler.classId))
        {
            if (handler.func.call(::ClassesScope, params) == false)
                return false;
        }
    }
    return true;
}

// Functions in classes needs to have one argument, stub or argument
function RegisterClass(id, name, description, eventsTable = null)
{
    if (eventsTable == null && typeof description == "table")
    {
        eventsTable = description;
        description = "";
    }

    ::MenuItems.append({
        id = id,
        classname = name,
        description = description,
        visible = true
    });

    if (typeof eventsTable != "table")
        return;

    foreach (eventName, callback in eventsTable)
    {
        if (eventName == "AllowTakeDamage")
        {
            RegisterDamageHandler(id, callback);
            continue;
        }

        if (eventName == "ResetState")
        {
            ::ResetHandlers.append({ classId = id, func = callback });
            continue;
        }

        if (!(eventName in ::EventHandlers))
            ::EventHandlers[eventName] <- [];

        ::EventHandlers[eventName].append({ classId = id, func = callback });
    }
}

function RegisterDamageHandler(classId, entry)
{
    local phase = DMG_PHASE_MULTIPLIER;
    local func = null;

    if (typeof entry == "table")
    {
        if ("phase" in entry) phase = entry.phase;
        if ("func" in entry)  func = entry.func;
    }
    else if (typeof entry == "function")
    {
        func = entry;
    }

    if (func == null)
        return;

    if (!("AllowTakeDamage" in ::EventHandlers))
        ::EventHandlers["AllowTakeDamage"] <- [];

    local list = ::EventHandlers["AllowTakeDamage"];
    list.append({
        classId = classId,
        func    = func,
        phase   = phase,
        order   = list.len()
    });

    list.sort(function(a, b) {
        if (a.phase != b.phase)
            return (a.phase < b.phase) ? -1 : 1;
        if (a.order != b.order)
            return (a.order < b.order) ? -1 : 1;
        return 0;
    });
}

function ResetClassState(targetClassId = null)
{
    foreach (handler in ::ResetHandlers)
    {
        if (targetClassId == null || handler.classId == targetClassId)
            handler.func.call(::ClassesScope, null);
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

function EndHUDTimer()
{
    ::HUDStatus.g_bTimerDone = true;
    ::HUDStatus.g_bShowHUD = false;

    AssignRandomClasses();

    PrintSurvivorsClasses();

    PrintDescriptions();

    RunClassEvent("EndHUDTimer", null);

    SaveTable("ClassesStatus", ::ClassesStatus);
}

::IsClassActive <- function(classId)
{
    return (classId in ::ClassSurvivorCache);
}

function GetClassSurvivor(classid)
{
    return (classid in ::ClassSurvivorCache) ? ::ClassSurvivorCache[classid] : null;
}

function RefreshPlayerCache()
{
    ::ClassSurvivorCache.clear();

    local p = null;
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (!p.IsValid() || !p.IsSurvivor()) continue;

        local cid = GetPlayerClass(p);
        if (cid != null)
            ::ClassSurvivorCache[cid] <- p;
    }
}

function GetSurvivorKey(player)
{
    return GetCharacterDisplayName(player);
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

// Находит ключ и сущность выжившего, который сейчас занимает classId
function FindClassHolder(classId)
{
    foreach (key, data in ::ClassesStatus.survivors)
    {
        if (data.classid == classId)
        {
            local ent = null;
            local p = null;
            while ((p = Entities.FindByClassname(p, "player")) != null)
            {
                if (p.IsValid() && p.IsSurvivor() && GetSurvivorKey(p) == key)
                {
                    ent = p;
                    break;
                }
            }
            return { key = key, ent = ent };
        }
    }
    return null;
}

function PrintClassDescription(player, menuItem)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor() || IsPlayerABot(player))
        return;

    if (menuItem == null)
        return;

    if ("description" in menuItem && menuItem.description != null)
    {
        local desc = (typeof menuItem.description == "function")
            ? menuItem.description.call(::ClassesScope)
            : menuItem.description;

        if (desc != null && desc != "")
        {
            ClassSay(player, menuItem.classname, desc);
            return;
        }
    }

    ClassSay(player, menuItem.classname, "No description available.");
}

// Выводит описание текущего класса игрока
function PrintDescription(player)
{
    if (player == null || !player.IsValid() || !player.IsSurvivor() || IsPlayerABot(player))
        return;

    local classId = GetPlayerClass(player);
    if (classId == null)
        return;

    PrintClassDescription(player, GetMenuItemById(classId));
}

function PrintDescriptions()
{
    RefreshPlayerCache();

    local player = null;
    while ((player = Entities.FindByClassname(player, "player")) != null)
    {
        PrintDescription(player);
    }
}

function SetPlayerClass(target, menuItem, requester = null)
{
    RefreshPlayerCache();

    local targetKey = GetSurvivorKey(target);
    local oldClassId = GetPlayerClass(target);
    if (oldClassId == menuItem.id)
        return false;

    local holderEnt = GetClassSurvivor(menuItem.id);
    local swappedWith = null;

    if (holderEnt != null && holderEnt.IsValid() && holderEnt != target)
    {
        if (!IsPlayerABot(holderEnt) && holderEnt != requester)
        {
            if (requester != null && requester.IsValid())
                ClientPrint(requester, 3, "This class is already taken by " + holderEnt.GetPlayerName() + ".");
            return false;
        }

        local holderKey = GetSurvivorKey(holderEnt);
        ResetClassState(menuItem.id);

        if (oldClassId != null)
        {
            ResetClassState(oldClassId);
            ::ClassesStatus.survivors[holderKey] <- {
                name = holderEnt.GetPlayerName(),
                classid = oldClassId
            };
        }
        else
        {
            if (holderKey in ::ClassesStatus.survivors)
                delete ::ClassesStatus.survivors[holderKey];
        }

        swappedWith = holderEnt.GetPlayerName();
    }
    else if (oldClassId != null)
    {
        local oldItem = GetMenuItemById(oldClassId);
        if (oldItem != null)
            oldItem.visible = true;

        if (oldClassId != menuItem.id)
            ResetClassState(oldClassId);
    }

    menuItem.visible = false;

    if (requester != null && requester.IsValid())
    {
        if (swappedWith != null)
            ClientPrint(requester, 3, "Swapped Class with " + swappedWith + ": " + menuItem.classname);
        else if (target == requester)
            ClientPrint(requester, 3, "Chosen Class: " + menuItem.classname);
        else
            ClientPrint(requester, 3, "Chosen Class for " + target.GetPlayerName() + ": " + menuItem.classname);
    }

    ::ClassesStatus.survivors[targetKey] <- {
        name = target.GetPlayerName(),
        classid = menuItem.id
    };

    RefreshPlayerCache();

    if (swappedWith != null && oldClassId != null)
        RunClassEvent("OnRoundStart", null, oldClassId);

    RunClassEvent("OnRoundStart", null, menuItem.id);
    SaveTable("ClassesStatus", ::ClassesStatus);
}

function GetRandomAvailableClass()
{
    local pool = [];
    foreach (item in ::MenuItems)
    {
        if (item != null && item.visible)
            pool.append(item);
    }

    if (pool.len() == 0)
        return null;

    return pool[RandomInt(0, pool.len() - 1)];
}

function AssignRandomClass(player)
{
    if (GetPlayerClass(player) != null) return false;

    local chosenClass = GetRandomAvailableClass();
    if (chosenClass == null) return false;

    SetPlayerClass(player, chosenClass);
    return true;
}

// Assigns who dont have class
function AssignRandomClasses()
{
    local player = null;
    while ((player = Entities.FindByClassname(player, "player")) != null)
    {
        if (player.IsValid() && player.IsSurvivor())
        {
            AssignRandomClass(player);
        }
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

    return humanCount > 0;
}

function RunBots()
{
    RefreshPlayerCache();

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

function ToIdClass(text)
{
    if (text == null)
        return null;

    local clean = strip(text.tostring());
    if (clean == "")
        return null;

    local isDigits = true;
    for (local i = 0; i < clean.len(); i++)
    {
        if (clean[i] < '0' || clean[i] > '9')
        {
            isDigits = false;
            break;
        }
    }

    if (isDigits)
    {
        try
        {
            return clean.tointeger();
        }
        catch (e)
        {
            return null;
        }
    }

    local lower = clean.tolower();
    foreach (item in ::MenuItems)
    {
        if (item != null && "classname" in item && item.classname != null)
        {
            if (item.classname.tolower() == lower)
                return item.id;
        }
    }

    return null;
}