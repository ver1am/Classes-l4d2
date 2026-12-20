::ClassesScope <- this;

IncludeScript("classes_core/consts", this);
IncludeScript("classes_core/config", this);
IncludeScript("classes_core/scheduler", this);
IncludeScript("classes_core/math_trace", this);
IncludeScript("classes_core/entity_utils", this);
IncludeScript("classes_core/player_utils", this);
IncludeScript("classes_core/input", this);
IncludeScript("classes_core/speed_system", this);
IncludeScript("classes_core/glow_system", this);
IncludeScript("classes_core/chat_utils", this);
IncludeScript("classes_core/class_manager", this);
IncludeScript("classes_core/commands", this);
IncludeScript("classes_core/hud_menu", this);
IncludeScript("classes_core/weapon_data", this);
IncludeScript("classes_core/ballistics", this);
IncludeScript("classes_core/events", this);

RegisterConfig("core.debug_level",DEBUG_LEVEL_NONE);
RegisterConfig("core.hud_time",45);
RegisterConfig("core.allow_midmatch_swap", false);

function EveryTick()
{
    RunClassEvent("EveryTick", null);
    RunScheduledTasks();

    RefreshPlayersButtons();
}

function TimerOneSec()
{
    RunClassEvent("TimerOneSec", null);
    CleanExpiredGlows();
    HUDTimerfunc();
}

function TimerOneFourth() {
    RunClassEvent("TimerOneFourth", null);
}

function TimerOneTenth() {
    RunClassEvent("TimerOneTenth", null);
}

function OnGameplayStart()
{
    StartEveryTick(); // Think timer

    ::GlowRequests.clear();
    ::SpeedRequests.clear();
    ::PrevPlayerButtons.clear();
    HeldItems.clear();

    // Reset before
    ResetClassState();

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

        OnStartCmds();

        LoadConfigFromFile();
        SaveConfig();

        HUDSetLayout(HUDTable);
        HUDPlace(HUD_FAR_LEFT, 0.01, 0.25, 0.16, 0.5);
        HUDPlace(HUD_LEFT_TOP, 0.17, 0.25, 0.16, 0.5);
        HUDPlace(HUD_LEFT_BOT, 0.33, 0.25, 0.16, 0.5);
    } else {
        ::ClassesStatus.fromTransition <- false;
        ::ClassesStatus.isWipe <- false;
        ::ClassesStatus.chapterchoosen <- false;
        SaveTable("ClassesStatus", ::ClassesStatus);

        ::HUDStatus.g_bTimerDone = true;
        ::HUDStatus.g_bShowHUD = false;

        LoadConfig();
        PrintSurvivorsClasses();

        foreach (key, data in ::ClassesStatus.survivors)
        {
            local item = GetMenuItemById(data.classid);
            if (item != null)
                item.visible = false;
        }
    }

    RebalanceSchedule();
    RefreshPlayerCache();

    RunClassEvent("OnGameplayStart", null);
    RunClassEvent("OnRoundStart", null);
}

ScheduleTask(TimerOneTenth, 0.1);
ScheduleTask(TimerOneFourth, 0.25);
ScheduleTask(TimerOneSec, 1.0);
ScheduleTask(RunBots, 0.25);
ScheduleTask(DroppedEntity, 0.25);