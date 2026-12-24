function fib takes integer n returns integer
    if n <= 1 then
        return n
    endif
    return fib(n - 1) + fib(n - 2)
endfunction

function on_timer takes nothing returns nothing
    call Print("timer fired")
endfunction

function main takes nothing returns nothing
    call Print("Hello from JASS")
    call Print("fib(10) = " + I2S(fib(10)))
    call Print("1 / 3 = " + R2S(1.0 / 3.0))
    call Print("upper = " + StringCase("MixedCase", true))
    call TimerStart(CreateTimer(), 0.5, false, function on_timer)
    call TriggerSleepAction(0.25)
    call Print("after sleep")
endfunction
