-module(miner_worker).
-export([run/1]).

run(Boss) ->
    Ref = monitor(process, Boss),
    Boss ! {ready, self()},
    loop(Boss, Ref).

loop(Boss, Ref) ->
    receive
        {work, Boss, Start, End, Difficulty, Prefix} ->
            Results = miner_hash:scan(Start, End, Difficulty, Prefix),
            Boss ! {done, self(), Start, End, Results},
            loop(Boss, Ref);
        {stop, Boss} ->
            Boss ! {stopped, self()},
            demonitor(Ref, [flush]),
            ok;
        {'DOWN', Ref, process, Boss, Reason} ->
            exit({boss_down, Reason})
    end.
