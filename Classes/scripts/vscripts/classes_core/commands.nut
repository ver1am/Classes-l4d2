function IsDigitsStr(s)
{
    if (s == null || s == "")
        return false;

    for (local i = 0; i < s.len(); i++)
    {
        if (s[i] < '0' || s[i] > '9')
            return false;
    }
    return true;
}

function GetCurrentDebugPrefix()
{
    if (::CURRENT_DEBUG_CLASS > 0)
    {
        local item = GetMenuItemById(::CURRENT_DEBUG_CLASS);
        if (item != null)
            return item.classname.tolower() + ".";
    }
    return "";
}

function ResolveDebugKey(rawKey)
{
    if (rawKey in ::CFG_DEFAULTS)
        return rawKey;

    local pref = GetCurrentDebugPrefix();
    if (pref != "")
    {
        local full = pref + rawKey;
        if (full in ::CFG_DEFAULTS)
            return full;
    }
    return rawKey;
}

function PrintDebugConfigList(player, prefix, page)
{
    local keys = [];
    foreach (k, _ in ::CFG_DEFAULTS)
    {
        if (prefix == "" || k.find(prefix) == 0)
            keys.append(k);
    }
    keys.sort();

    if (keys.len() == 0)
    {
        ClassSay(player, "Debug", "No settings found for prefix: \x05" + prefix);
        return;
    }

    local perPage = 6;
    local totalPages = ceil(keys.len().tofloat() / perPage).tointeger();
    if (page < 1) page = 1;
    if (page > totalPages) page = totalPages;

    local start = (page - 1) * perPage;
    local end = start + perPage;
    if (end > keys.len()) end = keys.len();

    local label = (prefix == "") ? "all" : prefix;
    ClassSay(player, "Debug", format("Settings [%s] page \x05%d/%d\x01:", label, page, totalPages));
    for (local i = start; i < end; i++)
    {
        local k = keys[i];
        ClientPrint(player, 3, format("\x05%s\x01 = \x04%s\x01 (def: %s)",
            k,
            FormatCfgValue(k, GetCfg(k)),
            FormatCfgValue(k, ::CFG_DEFAULTS[k])
        ));
    }
}

function PrintSurvivorsClasses()
{
    foreach (key, data in ::ClassesStatus.survivors)
    {
        local item = GetMenuItemById(data.classid);
        local className = (item != null) ? item.classname : "None";
        ClientPrint(null, 3, "\x03" + data.name + "\x01 — \x04" + className);
    }
}

function ResolveClassTarget(player, arg, desiredClassId = null)
{
    if (arg == "")
        return player;

    if (arg.tolower() == "bot")
    {
        local freeBots = [];
        local allBots = [];
        local survivor = null;

        while ((survivor = Entities.FindByClassname(survivor, "player")) != null)
        {
            if (survivor.IsValid() && survivor.IsSurvivor() && IsPlayerABot(survivor))
            {
                local botClass = GetPlayerClass(survivor);
                if (botClass == null)
                    freeBots.append(survivor);
                else if (desiredClassId == null || botClass != desiredClassId)
                    allBots.append(survivor);
            }
        }

        if (freeBots.len() > 0)
            return freeBots[RandomInt(0, freeBots.len() - 1)];

        if (::CLASSES_DEBUG && allBots.len() > 0)
            return allBots[RandomInt(0, allBots.len() - 1)];

        ClientPrint(player, 3, "No bots available.");
        return null;
    }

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
        return null;
    }

    if (foundTarget != player && !IsPlayerABot(foundTarget))
    {
        ClientPrint(player, 3, "You can only assign a class to yourself or a bot.");
        return null;
    }

    return foundTarget;
}

function HandleDebugCommand(player, text)
{
    if (!IsCheatsEnabled())
    {
        ClassSay(player, "Classes", "Enable \x05sv_cheats 1\x01 to use debug mode.");
        return;
    }

    local args = [];
    foreach (a in split(text, " "))
    {
        if (a != "")
            args.append(a);
    }
    if (args.len() == 0)
        return;

    if (args.len() == 1)
    {
        ::CLASSES_DEBUG = !::CLASSES_DEBUG;
        local stateStr = ::CLASSES_DEBUG ? "\x04ON" : "\x03OFF";
        ClassSay(null, "Classes", "Debug mode (mid-match swap): " + stateStr);
        return;
    }

    local sub = args[1].tolower();

    if (sub == "help")
    {
        ClassSay(player, "Debug", "!debug | !debug class <id|name> | !debug list [prefix|all] [page]");
        ClientPrint(player, 3, "\x05!debug get <key>\x01 | \x05!debug set <key> <val>\x01 | \x05!debug reset [key|prefix|all]");
        ClientPrint(player, 3, "\x05!debug save\x01 | \x05!debug load\x01 (ems/classes_l4d2_config.cfg)");
        return;
    }

    if (sub == "class" && args.len() >= 3)
    {
        local classId = ToIdClass(args[2]);
        if (classId == null)
        {
            ClassSay(player, "Debug", "Invalid class. Usage: \x05!debug class <id|name>");
            return;
        }

        local menuitem = GetMenuItemById(classId);
        if (menuitem == null)
        {
            ClassSay(player, "Debug", "Class ID not found: \x05" + classId);
            return;
        }

        ::CURRENT_DEBUG_CLASS = classId;
        ClassSay(null, "Debug", "Debug class set to: \x04" + menuitem.classname + "\x01 (prefix \x05" + menuitem.classname.tolower() + ".\x01)");
        return;
    }

    if (sub == "list")
    {
        local prefix = GetCurrentDebugPrefix();
        if (prefix == "")
            prefix = "core.";
        local page = 1;

        if (args.len() >= 3)
        {
            local a2 = args[2].tolower();
            if (IsDigitsStr(a2))
            {
                page = a2.tointeger();
            }
            else if (a2 == "all")
            {
                prefix = "";
            }
            else
            {
                local cid = ToIdClass(a2);
                local item = (cid != null) ? GetMenuItemById(cid) : null;
                prefix = (item != null) ? (item.classname.tolower() + ".") : a2;
            }
        }

        if (args.len() >= 4 && IsDigitsStr(args[3]))
            page = args[3].tointeger();

        PrintDebugConfigList(player, prefix, page);
        return;
    }

    if (sub == "get" && args.len() >= 3)
    {
        local key = ResolveDebugKey(args[2].tolower());
        if (!(key in ::CFG_DEFAULTS))
        {
            ClassSay(player, "Debug", "Unknown key: \x05" + key);
            return;
        }

        local typeName = (key in ::CFG_BINDS) ? "bind" : (typeof ::CFG_DEFAULTS[key]);
        ClassSay(player, "Debug", format("\x05%s\x01 = \x04%s\x01 (def: %s, type: %s)",
            key,
            FormatCfgValue(key, GetCfg(key)),
            FormatCfgValue(key, ::CFG_DEFAULTS[key]),
            typeName
        ));
        return;
    }

    if (sub == "set" && args.len() >= 4)
    {
        local key = ResolveDebugKey(args[2].tolower());
        local rawVal = "";
        for (local i = 3; i < args.len(); i++)
        {
            if (i > 3 && !(key in ::CFG_BINDS))
                rawVal += " ";
            rawVal += args[i];
        }

        local res = SetCfgFromString(key, rawVal);
        if (!res.ok)
        {
            ClassSay(player, "Debug", res.err);
            return;
        }

        ClassSay(null, "Debug", format("\x05%s\x01 set to \x04%s",
            res.key, FormatCfgValue(res.key, res.val)));
        return;
    }

    if (sub == "reset")
    {
        if (args.len() == 2)
        {
            local pref = GetCurrentDebugPrefix();
            if (pref == "")
            {
                ClassSay(player, "Debug", "Specify a key/prefix, \x05!debug class <id|name>\x01, or \x05!debug reset all");
                return;
            }
            local n = ResetCfg(pref);
            ClassSay(null, "Debug", format("Reset \x05%d\x01 settings for \x04%s", n, pref));
            return;
        }

        local target = args[2].tolower();
        if (target == "all")
        {
            local n = ResetCfg("");
            ClassSay(null, "Debug", format("Reset all \x05%d\x01 settings to defaults.", n));
            return;
        }

        local key = ResolveDebugKey(target);
        if (key in ::CFG_DEFAULTS)
        {
            ResetCfg(key);
            ClassSay(null, "Debug", format("Reset \x05%s\x01 to \x04%s", key, FormatCfgValue(key, GetCfg(key))));
            return;
        }

        local cid = ToIdClass(target);
        local item = (cid != null) ? GetMenuItemById(cid) : null;
        local pref = (item != null) ? (item.classname.tolower() + ".") : target;
        local n = ResetCfg(pref);
        ClassSay(null, "Debug", format("Reset \x05%d\x01 settings matching \x04%s", n, pref));
        return;
    }

    if (sub == "save")
    {
        local n = SaveConfigToFile();
        ClassSay(player, "Debug", format("Saved \x05%d\x01 settings to ems/\x04%s", n, CFG_FILE_NAME));
        return;
    }

    if (sub == "load")
    {
        local n = LoadConfigFromFile();
        if (n > 0)
            ClassSay(null, "Debug", format("Loaded \x05%d\x01 settings from ems/\x04%s", n, CFG_FILE_NAME));
        else
            ClassSay(player, "Debug", "Config file not found or empty: ems/\x05" + CFG_FILE_NAME);
        return;
    }

    ClassSay(player, "Debug", "Unknown subcommand. Type \x05!debug help");
}

function HandleClassChatCommand(player, text)
{
    if (text == null || text.len() < 2 || text[0] != '!')
        return;

    local spaceIdx = text.find(" ");
    local cmdToken = (spaceIdx != null) ? text.slice(1, spaceIdx).tolower() : text.slice(1).tolower();
    local arg = (spaceIdx != null) ? strip(text.slice(spaceIdx + 1)) : "";

    if (cmdToken == "debug")
    {
        HandleDebugCommand(player, text);
        return;
    }

    if (cmdToken == "classes" && arg == "")
    {
        PrintSurvivorsClasses();
        return;
    }

    if (cmdToken == "desc" && arg == "")
    {
        PrintDescription(player);
        return;
    }

    local menuItem = null;
    if (cmdToken == "random")
    {
        menuItem = GetRandomAvailableClass();
        if (menuItem == null)
        {
            ClassSay(player, "Classes", "No available classes left.");
            return;
        }
    }
    else
    {
        local num = ToIdClass(cmdToken);
        if (num == null)
            return;

        menuItem = GetMenuItemById(num);
        if (menuItem == null)
            return;

        if (arg.tolower() == "desc")
        {
            PrintClassDescription(player, menuItem);
            return;
        }
    }

    local target = ResolveClassTarget(player, arg, menuItem.id);
    if (target == null)
        return;

    if (GetPlayerClass(target) != null && !::CLASSES_DEBUG && !GetCfg("core.allow_midmatch_swap") && ::HUDStatus.g_bTimerDone)
    {
        ClassSay(player, "Classes", "Class selection is locked.");
        return;
    }

    try
    {
        SetPlayerClass(target, menuItem, player);
    }
    catch (e) {
        DebugLog("SetPlayerClass error: " + e, DEBUG_LEVEL_ERROR, "CMD");
    }

    if (!::HUDStatus.g_bTimerDone && PlayersChoosedClass())
        EndHUDTimer();
}

function OnStartCmds()
{
    local total = ::MenuItems.len();
    local numsStr = "";

    if (total == 0)
    {
        numsStr = "!1..";
    }
    else if (total <= 4)
    {
        for (local i = 0; i < total; i++)
        {
            if (i > 0) numsStr += " ";
            numsStr += "!" + ::MenuItems[i].id;
        }
    }
    else
    {
        numsStr = format("!%d !%d !%d.. !%d",
            ::MenuItems[0].id,
            ::MenuItems[1].id,
            ::MenuItems[2].id,
            ::MenuItems[total - 1].id
        );
    }

    local rnd1 = GetRandomAvailableClass();
    local rnd2 = GetRandomAvailableClass();

    if (rnd1 != null && rnd2 != null && rnd1 == rnd2 && total > 1)
    {
        for (local i = 0; i < 5; i++)
        {
            local candidate = GetRandomAvailableClass();
            if (candidate != null && candidate != rnd1)
            {
                rnd2 = candidate;
                break;
            }
        }
    }

    local name1 = (rnd1 != null && "classname" in rnd1) ? rnd1.classname : "medic";
    local name2 = (rnd2 != null && "classname" in rnd2) ? rnd2.classname : "soldier";

    local cmdLower = name1.tolower();
    local cmdCap   = name2.slice(0, 1).toupper() + name2.slice(1).tolower();

    // "\x04" + " обезательно
    local msg = "\x04" + "Available commands:\x01 " + numsStr + " !" + cmdLower + " !" + cmdCap + ".. !random ";
    if (IsCheatsEnabled())
        msg += "\x05(sv_cheats 1)\x01 !debug !debug help";

    ClientPrint(null, 3, msg);
}

function IsCheatsEnabled()
{
    return (Convars.GetFloat("sv_cheats") == 1.0);
}