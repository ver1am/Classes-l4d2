function ClearPlayerTransientState(uid)
{
    if (uid == null)
        return;

    if (uid in ::PrevPlayerButtons)
        delete ::PrevPlayerButtons[uid];

    if (uid in HeldItems)
        delete HeldItems[uid];

    if (uid in ::SpeedRequests)
        delete ::SpeedRequests[uid];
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

function OnGameEvent_round_start(params)
{
    ::PrevPlayerButtons.clear();
    HeldItems.clear();
    ::SpeedRequests.clear();
    RunClassEvent("OnGameEvent_round_start", params);
}

function OnGameEvent_player_disconnect(params)
{
    if ("userid" in params)
        ClearPlayerTransientState(params.userid);

    RefreshPlayerCache();
    RunClassEvent("OnGameEvent_player_disconnect", params);
}

function OnGameEvent_player_bot_replace(params)
{
    if ("player" in params)
        ClearPlayerTransientState(params.player);

    RefreshPlayerCache();
    RunClassEvent("OnGameEvent_player_bot_replace", params);
}

function OnGameEvent_bot_player_replace(params)
{
    if ("bot" in params)
        ClearPlayerTransientState(params.bot);

    RefreshPlayerCache();
    RunClassEvent("OnGameEvent_bot_player_replace", params);
}

function OnGameEvent_mission_lost(params)
{
    ::ClassesStatus.isWipe = true;
    // ::ClassesStatus.chapterchoosen = false; // Если раскоментировать то оно после выбора классов и вайпа не на первой главе, НЕ предложит опять выбрать класы
    SaveTable("ClassesStatus", ::ClassesStatus);
}

function OnGameEvent_player_incapacitated(params) {
    RunClassEvent("OnGameEvent_player_incapacitated", params);
}

function OnGameEvent_tongue_grab(params) {
    RunClassEvent("OnGameEvent_tongue_grab", params);
    RunClassEvent("PlayerGrab", params);
}

function OnGameEvent_lunge_pounce(params) {
    RunClassEvent("OnGameEvent_lunge_pounce", params);
    RunClassEvent("PlayerGrab", params);
}

function OnGameEvent_jockey_ride(params) {
    RunClassEvent("OnGameEvent_jockey_ride", params);
    RunClassEvent("PlayerGrab", params);
}

function OnGameEvent_charger_carry_start(params) {
    RunClassEvent("OnGameEvent_charger_carry_start", params);
    RunClassEvent("PlayerGrab", params);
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

function OnGameEvent_player_death(params)
{
    RunClassEvent("OnGameEvent_player_death", params);
}

function OnGameEvent_witch_killed(params)
{
    RunClassEvent("OnGameEvent_witch_killed", params);
}

function OnGameEvent_weapon_reload(params)
{
    RunClassEvent("OnGameEvent_weapon_reload", params)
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

function OnGameEvent_heal_success(params)
{
    RunClassEvent("OnGameEvent_heal_success", params);
}


function OnGameEvent_player_say(params)
{
    local player = GetPlayerFromUserID(params.userid);
    if (player == null || !player.IsValid() || !("text" in params) || params.text == null)
        return;

    local text = strip(params.text);

    RunClassEvent("OnGameEvent_player_say", params);
    HandleClassChatCommand(player, text);
}

__CollectEventCallbacks(this, "OnGameEvent_", "GameEventCallbacks", RegisterScriptGameEventListener);