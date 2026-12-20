::ScheduledTasks <- [];
function ScheduleTask(func, interval = 0.25)
{
    ::ScheduledTasks.append({
        func = func,
        interval = interval.tofloat(),
        nextRun = 0.0
    });
    RebalanceSchedule();
}

function RebalanceSchedule()
{
    local count = ::ScheduledTasks.len();
    if (count == 0) return;

    local now = Time();
    for (local i = 0; i < count; i++)
    {
        local task = ::ScheduledTasks[i];
        task.nextRun = now + (task.interval / count) * i;
    }
}

::ScheduledTaskCursor <- 0;
function RunScheduledTasks()
{
    local count = ::ScheduledTasks.len();
    if (count == 0)
        return;

    local now = Time();
    for (local step = 0; step < count; step++)
    {
        local idx = (::ScheduledTaskCursor + step) % count;
        local task = ::ScheduledTasks[idx];
        if (now >= task.nextRun)
        {
            task.nextRun = now + task.interval;
            ::ScheduledTaskCursor = (idx + 1) % count;
            task.func.call(this);
            break; // не больше 1 задачи за один кадр FastThink
        }
    }
}

function FastThink() {
    EveryTick();
    return 0.033;
}

function StartEveryTick() {
    local modeScope = this;

    local world = Entities.FindByClassname(null, "worldspawn");
    if (world != null) {
        world.ValidateScriptScope();
        world.GetScriptScope().FastThink <- FastThink.bindenv(modeScope);

        AddThinkToEnt(world, "FastThink");
    } else printl("No world. Function StartEveryTick");
}

// Проверка кулдауна для произвольного ключа в таблице или ScriptScope
function CheckThrottle(holder, key, interval)
{
    local now = Time();
    if (!(key in holder) || now >= holder[key])
    {
        holder[key] <- now + interval;
        return true;
    }
    return false;
}

// Обрабатывает пул объектов по кругу (Round-Robin) с лимитом тяжёлых действий за тик.
// callback(item, idx) должен вернуть:
//   true  — выполнено тяжёлое действие (тратит 1 единицу лимита maxActions)
//   false — лёгкая проверка / ожидание кулдауна (не тратит лимит)
//   null  — объект невалиден, ядро удалит его из массива
function ProcessPoolRoundRobin(pool, state, maxActions, callback)
{
    local count = pool.len();
    if (count == 0) return;

    if (!("offset" in state)) state.offset <- 0;
    state.offset = (state.offset + 1) % count;

    local actionsDone = 0;
    for (local step = 0; step < count; step++)
    {
        local idx = (state.offset + step) % count;
        local item = pool[idx];
        local res = callback(item, idx);

        if (res == null)
        {
            if (idx < pool.len() && pool[idx] == item)
                pool.remove(idx);

            if (idx < state.offset && state.offset > 0)
                state.offset--;
            return;
        }

        if (res == true)
        {
            actionsDone++;
            if (actionsDone >= maxActions)
                break;
        }
    }
}

// Update calls every second
// function Update() {
// }