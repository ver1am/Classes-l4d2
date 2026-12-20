IncludeScript("classes_core/main", this);

const MEDIC_CLASS_ID = 1
const SOLDIER_CLASS_ID = 2
const COLLECTOR_CLASS_ID = 3
const WELDER_CLASS_ID = 4
const ASSASSIN_CLASS_ID = 5
const PYRO_CLASS_ID = 6
const OFFICER_CLASS_ID = 7
const ENGINEER_CLASS_ID = 8
const BODYGUARD_CLASS_ID = 9

IncludeScript("roles/builtin/medic",this);
IncludeScript("roles/builtin/soldier",this);
IncludeScript("roles/builtin/collector",this);
IncludeScript("roles/builtin/welder",this);
IncludeScript("roles/builtin/assassin",this);
IncludeScript("roles/builtin/pyro",this);
IncludeScript("roles/builtin/officer",this);
IncludeScript("roles/builtin/engineer",this);
IncludeScript("roles/builtin/bodyguard",this);

function InitClasses() {
    RegisterClass(MEDIC_CLASS_ID, "Medic", Medic_GetDescription, {
        OnButtonPressed = Medic_check,
        BotLogic        = Medic_BotLogic
    });
    RegisterClass(SOLDIER_CLASS_ID, "Soldier", Soldier_GetDescription, {
        EveryTick                  = Soldier_Update,
        OnButtonPressed            = Soldier_OnButtonPressed,
        OnGameEvent_infected_death = Soldier_AmmosHS,
        BotLogic                   = Soldier_BotLogic,
        ResetState                 = Soldier_ResetState
    });
    RegisterClass(COLLECTOR_CLASS_ID, "Collector", Collector_GetDescription, {
        TimerOneFourth  = Collector_UpdateGascan,
        TimerOneSec     = Collector_Aurafunc,
        ResetState      = Collector_OnRoundStart,
        AllowTakeDamage = { phase = DMG_PHASE_MULTIPLIER, func = Collector_ModifyDamage }
    });
    RegisterClass(WELDER_CLASS_ID, "Welder", Welder_GetDescription, {
        OnButtonPressed         = Welder_check,
        AllowTakeDamage         = { phase = DMG_PHASE_ABSORB, func = Welder_AllowTakeDamage },
        BotLogic                = Welder_BotLogic,
        OnGameEvent_round_start = Welder_OnRoundStart,
        ResetState              = Welder_ResetState
    });
    RegisterClass(ASSASSIN_CLASS_ID, "Assassin", Assassin_GetDescription, {
        OnRoundStart                     = AssasinConfidenceStart,
        EndHUDTimer                      = function(p) { AssasinConfidenceStart(p); AssasinConfidencePrint(p); },
        EveryTick                        = Assassin_Update,
        OnButtonPressed                  = Assassin_OnButtonPressed,
        TimerOneSec                      = Assassin_buffs,
        OnGameEvent_infected_death       = AssassinGetsConfidence,
        OnGameEvent_player_death         = AssassinGetsSpecialConfidence,
        OnGameEvent_witch_killed         = AssassinGetsWitchConfidence,
        OnGameEvent_player_hurt          = AssassinHittedByZombie,
        OnGameEvent_player_incapacitated = Assasin_incap,
        PlayerGrab                       = Assassin_OnSurvivorGrabbed,
        ResetState                       = Assassin_ResetState
    });
    RegisterClass(PYRO_CLASS_ID, "Pyro", Pyro_GetDescription, {
        AllowTakeDamage = { phase = DMG_PHASE_IMMUNITY, func = Pyro_immtofire },
        OnButtonPressed = Pyro_CheckUse,
        TimerOneFourth  = Pyro_UpdateItems,
        BotLogic        = Pyro_BotLogic,
        ResetState      = Pyro_OnRoundStart
    });
    RegisterClass(OFFICER_CLASS_ID, "Officer", Officer_GetDescription, {
        EveryTick        = function(p) { Officer_Update(p); Officer_Laserhitcheck(p); },
        OnButtonPressed  = Officer_OnButtonPressed,
        OnButtonReleased = Officer_OnButtonReleased,
        OnRoundStart     = Officer_doorsparse,
        ResetState       = Officer_ResetState,
        BotLogic         = Officer_BotLogic,
        AllowTakeDamage  = { phase = DMG_PHASE_MULTIPLIER, func = Officer_ModifyDamage }
    });
    RegisterClass(ENGINEER_CLASS_ID, "Engineer", Engineer_GetDescription, {
        EveryTick       = Engineer_prosloyka,
        OnButtonPressed = Engineer_OnButtonPressed,
        TimerOneFourth  = UpdateTurretZombieAggro,
        AllowTakeDamage = { phase = DMG_PHASE_IMMUNITY, func = Turret_Allowtakedamage },
        ResetState      = Engineer_OnRoundStart,
        BotLogic        = Engineer_BotLogic
    });
    RegisterClass(BODYGUARD_CLASS_ID, "Bodyguard", Bodyguard_GetDescription, {
        EveryTick       = Bodyguard_Update,
        AllowTakeDamage = { phase = DMG_PHASE_REDIRECT, func = Bodyguard_AllowTakeDamage },
        PlayerGrab      = Bodyguard_OnSurvivorGrabbed,
        ResetState      = Bodyguard_OnRoundStart
    });

    try
    {
        IncludeScript("roles/custom/init", this);
    }
    catch (e) {
        DebugLog("Failed to load roles/custom/init: " + e, DEBUG_LEVEL_WARN, "CORE");
    }
}

InitClasses();