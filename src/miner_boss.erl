-module(miner_boss).
-export([run/1]).

%% The boss owns the range cursor and all counters. Workers never allocate work.
run(Opts) ->
    true = register(boss, self()),
    io:format(standard_error, "READY node=~p~n", [node()]),
    Started = erlang:monotonic_time(microsecond),
    Boss = self(),
    lists:foreach(fun(_) -> spawn(miner_worker, run, [Boss]) end,
                  lists:seq(1, maps:get(workers, Opts))),
    State = Opts#{next => 0, checked => 0, matches => 0, active => #{},
                  stopping => #{}, started => Started},
    loop(State).

exhausted(#{limit := infinity}) -> false;
exhausted(#{next := Next, limit := Limit}) -> Next >= Limit.

finished(#{active := Active, stopping := Stopping} = S) ->
    exhausted(S) andalso map_size(Active) =:= 0 andalso map_size(Stopping) =:= 0.

loop(S) ->
    case finished(S) of
        true ->
            Elapsed = (erlang:monotonic_time(microsecond) - maps:get(started, S)) / 1000,
            io:format("SUMMARY checked=~B matches=~B elapsed_ms=~.3f~n",
                      [maps:get(checked, S), maps:get(matches, S), Elapsed]),
            ok;
        false -> receive_message(S)
    end.

receive_message(#{active := Active, stopping := Stopping} = S) ->
    receive
        {ready, Pid} when is_pid(Pid) ->
            case maps:is_key(Pid, Active) orelse maps:is_key(Pid, Stopping) of
                true -> loop(S);
                false -> loop(assign(Pid, monitor(process, Pid), S))
            end;
        {done, Pid, Start, End, Results} ->
            case maps:find(Pid, Active) of
                {ok, {Ref, Start, End}} ->
                    case maps:get(quiet, S) of
                        true -> ok;
                        false -> lists:foreach(fun({Candidate, Hash}) ->
                                           io:format("~s\t~s~n", [Candidate, Hash])
                                       end, Results)
                    end,
                    Updated = S#{active := maps:remove(Pid, Active),
                                 checked := maps:get(checked, S) + End - Start,
                                 matches := maps:get(matches, S) + length(Results)},
                    loop(assign(Pid, Ref, Updated));
                _ -> loop(S)
            end;
        {stopped, Pid} ->
            case maps:take(Pid, Stopping) of
                {Ref, Rest} ->
                    demonitor(Ref, [flush]),
                    loop(S#{stopping := Rest});
                error -> loop(S)
            end;
        {'DOWN', Ref, process, Pid, Reason} ->
            case maps:find(Pid, Active) of
                {ok, {Ref, Start, End}} ->
                    erlang:error({worker_failed, Pid, Start, End, Reason});
                _ ->
                    case maps:find(Pid, Stopping) of
                        {ok, Ref} -> loop(S#{stopping := maps:remove(Pid, Stopping)});
                        _ -> loop(S)
                    end
            end
    end.

assign(Pid, Ref, #{next := Start, chunk := Chunk, limit := Limit,
                   difficulty := Difficulty, prefix := Prefix,
                   active := Active, stopping := Stopping} = S) ->
    case exhausted(S) of
        true ->
            Pid ! {stop, self()},
            S#{stopping := Stopping#{Pid => Ref}};
        false ->
            End = case Limit of
                infinity -> Start + Chunk;
                _ -> min(Start + Chunk, Limit)
            end,
            Pid ! {work, self(), Start, End, Difficulty, Prefix},
            S#{next := End, active := Active#{Pid => {Ref, Start, End}}}
    end.
