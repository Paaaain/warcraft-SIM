function check_ready takes nothing returns boolean
    call Print("condition")
    return true
endfunction

function on_event takes nothing returns nothing
    call Print("trigger action")
endfunction

function main takes nothing returns nothing
    local trigger t = CreateTrigger()
    call TriggerAddCondition(t, Condition(function check_ready))
    call TriggerAddAction(t, function on_event)
    call TriggerRegisterTimerEvent(t, 0.1, false)
endfunction
