-module(miner_hash).
-export([candidate/2, digest/1, qualifies/2, scan/4]).

candidate(Prefix, N) ->
    <<Prefix/binary, ";", (integer_to_binary(N))/binary>>.

digest(Candidate) ->
    binary:encode_hex(crypto:hash(sha256, Candidate), lowercase).

qualifies(Hash, Difficulty) when Difficulty >= 0, Difficulty =< 64 ->
    Prefix = binary:copy(<<"0">>, Difficulty),
    binary:part(Hash, 0, Difficulty) =:= Prefix.

scan(Start, End, Difficulty, Prefix) ->
    Target = binary:copy(<<"0">>, Difficulty),
    scan_range(Start, End, Target, Prefix, []).

scan_range(N, End, _Target, _Prefix, Acc) when N >= End ->
    lists:reverse(Acc);
scan_range(N, End, Target, Prefix, Acc) ->
    Candidate = candidate(Prefix, N),
    Hash = digest(Candidate),
    NewAcc = case binary:part(Hash, 0, byte_size(Target)) =:= Target of
        true -> [{Candidate, Hash} | Acc];
        false -> Acc
    end,
    scan_range(N + 1, End, Target, Prefix, NewAcc).
