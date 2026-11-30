module Extra.Utils exposing (dictMapKeys, dictFind, dictInsertWith, dictMapMaybe, dictUnionWith)

{-| The `Dict` helpers from eco's `Utils.Main` that Elm OS's copy of eco's type
checker uses (see tools/format/README.md).

@docs dictMapKeys, dictFind, dictInsertWith, dictMapMaybe, dictUnionWith

-}

import Data.Map as Map
import Dict exposing (Dict)
import Extra.Maybe as Maybe


{-| Returns the value under key `k`. eco's copy crashes if there is none; Elm OS's
gives `default` instead (a crash would take down Elm OS's main program).
-}
dictFind : a -> comparable -> Dict.Dict comparable a -> a
dictFind default k items =
    Maybe.withDefault default (Dict.get k items)


{-| Returns a core `Dict` holding each entry of a `Data.Map` dictionary under its
key as `f` turns it into a `comparable`.

The ordering function is ignored. When `f` gives two keys the same result, the
entry whose key comes first in the dictionary's order is kept.

-}
dictMapKeys : (k1 -> comparable) -> Map.Dict c k1 a -> Dict.Dict comparable a
dictMapKeys f =
    Map.foldl (\k x xs -> ( f k, x ) :: xs) [] >> Dict.fromList


{-| Inserts `a` under `k`. When `k` already has a value, the value stored is
`f a old`, where `old` is the value it had.
-}
dictInsertWith : (a -> a -> a) -> comparable -> a -> Dict comparable a -> Dict comparable a
dictInsertWith f k a =
    Dict.update k (Maybe.map (f a) >> Maybe.withDefault a >> Just)


{-| Returns every entry of `a` and of `b`. A key in both holds `f` applied to its
value in `a` and then its value in `b`.
-}
dictUnionWith : (a -> a -> a) -> Dict comparable a -> Dict comparable a -> Dict comparable a
dictUnionWith f a b =
    Dict.merge Dict.insert (\k va vb acc -> Dict.insert k (f va vb) acc) Dict.insert a b Dict.empty


{-| Returns the entries for which `func` gives `Just`, each holding the value in
that `Just`.
-}
dictMapMaybe : (a -> Maybe b) -> Dict comparable a -> Dict comparable b
dictMapMaybe func =
    Dict.toList
        >> List.filterMap (\( k, a ) -> Maybe.map (Tuple.pair k) (func a))
        >> Dict.fromList
