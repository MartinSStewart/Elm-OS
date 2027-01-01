module NonemptySet exposing
    ( NonemptySet(..)
    , fromSeqSet
    , insert
    , member
    , singleton
    , toSeqSet
    )

import Nonempty exposing (Nonempty(..))
import SeqSet exposing (SeqSet)


{-| A SeqSet with at least one item (from at-chat, MIT, by Martin Stewart).
-}
type
    NonemptySet a
    -- id and a represent the last inserted key-value pair
    = NonemptySet a (SeqSet a)


{-| Determine if an item is in the set.
-}
member : id -> NonemptySet id -> Bool
member key (NonemptySet id set) =
    key == id || SeqSet.member key set


{-| Create a NonemptySet with one key-value pair.
-}
singleton : id -> NonemptySet id
singleton key =
    NonemptySet key SeqSet.empty


{-| Convert from a list to a NonemptySet. Returns Nothing if the list was empty
-}
fromList : List id -> Maybe (NonemptySet id)
fromList list =
    Nonempty.fromList list |> Maybe.map fromNonemptyList


{-| Convert to a normal SeqSet.
-}
toSeqSet : NonemptySet id -> SeqSet id
toSeqSet (NonemptySet id idSet) =
    SeqSet.insert id idSet


{-| Try converting from an SeqSet (Id to) a NonemptyIdSet
-}
fromSeqSet : SeqSet id -> Maybe (NonemptySet id)
fromSeqSet set =
    SeqSet.toList set |> fromList


{-| Convert an nonempty association list into a NonemptySet.
-}
fromNonemptyList : Nonempty id -> NonemptySet id
fromNonemptyList (Nonempty id rest) =
    List.foldl (\k set -> insert k set) (singleton id) rest


{-| Insert a key value pair into the NonemptySet
-}
insert : id -> NonemptySet id -> NonemptySet id
insert id (NonemptySet lastId set) =
    if id == lastId then
        NonemptySet lastId set

    else if SeqSet.member id set then
        NonemptySet lastId (SeqSet.insert id set)

    else
        NonemptySet id (SeqSet.insert lastId set)
