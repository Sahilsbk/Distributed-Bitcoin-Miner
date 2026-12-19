-module(miner_cli).
-export([main/0]).

main() ->
    try
        {ok, _} = application:ensure_all_started(crypto),
        dispatch(init:get_plain_arguments()),
        halt(0)
    catch
        Class:Reason ->
            io:format(standard_error, "ERROR ~p:~p~n", [Class, Reason]),
            usage(),
            halt(1)
    end.

dispatch(["mine", Difficulty | Args]) ->
    K = number(Difficulty, 0, 64),
    Defaults = #{difficulty => K, workers => erlang:system_info(schedulers_online),
                 chunk => 100000, limit => infinity, prefix => <<"miner">>, quiet => false},
    Opts = options(Args, Defaults, mine),
    case {maps:get(workers, Opts), node()} of
        {0, nonode@nohost} -> erlang:error(zero_workers_requires_named_node);
        _ -> miner_boss:run(Opts)
    end;
dispatch(["worker", Server | Args]) ->
    Opts = options(Args, #{workers => erlang:system_info(schedulers_online)}, worker),
    true = (node() =/= nonode@nohost),
    Node = list_to_atom(Server),
    pong = net_adm:ping(Node),
    Boss = rpc:call(Node, erlang, whereis, [boss]),
    true = is_pid(Boss),
    Refs = [begin {_, Ref} = spawn_monitor(miner_worker, run, [Boss]), Ref end
            || _ <- lists:seq(1, maps:get(workers, Opts))],
    await_workers(Refs);
dispatch(["--help"]) -> usage();
dispatch(_) -> erlang:error(invalid_arguments).

await_workers([]) -> ok;
await_workers(Refs) ->
    receive
        {'DOWN', Ref, process, _, normal} ->
            await_workers(lists:delete(Ref, Refs));
        {'DOWN', Ref, process, _, Reason} ->
            case lists:member(Ref, Refs) of
                true -> erlang:error({remote_worker_failed, Reason});
                false -> await_workers(Refs)
            end
    end.

options([], Opts, _) -> Opts;
options(["--workers", N | Rest], Opts, Mode) ->
    Min = case Mode of mine -> 0; worker -> 1 end,
    options(Rest, Opts#{workers := number(N, Min, 1024)}, Mode);
options(["--chunk", N | Rest], Opts, mine) ->
    options(Rest, Opts#{chunk := number(N, 1, 1000000)}, mine);
options(["--limit", N | Rest], Opts, mine) ->
    options(Rest, Opts#{limit := number(N, 1, infinity)}, mine);
options(["--prefix", P | Rest], Opts, mine) ->
    true = P =/= [] andalso length(P) =< 64,
    true = lists:all(fun(C) -> C >= 33 andalso C =< 126 end, P),
    options(Rest, Opts#{prefix := list_to_binary(P)}, mine);
options(["--quiet" | Rest], Opts, mine) ->
    options(Rest, Opts#{quiet := true}, mine);
options(_, _, _) -> erlang:error(invalid_options).

number(Text, Min, Max) ->
    case string:to_integer(Text) of
        {N, []} when N >= Min, (Max =:= infinity orelse N =< Max) -> N;
        _ -> erlang:error({invalid_integer, Text})
    end.

usage() ->
    io:format(standard_error,
      "Usage: ./miner mine DIFFICULTY [--limit N] [--workers N] [--chunk N] [--prefix TEXT] [--quiet]~n"
      "       MINER_NODE=worker@HOST ./miner worker server@HOST [--workers N]~n"
      "       ./miner --help~n", []).
