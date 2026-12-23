module AtChat.NonemptySet exposing
    ( NonemptySet(..)
    , fromList
    , fromNonemptyList
    , fromSeqSet
    , insert
    , singleton
    , toSeqSet
    )

import AtChat.List.Nonempty exposing (Nonempty(..))
import SeqSet exposing (SeqSet)


{-| A nonempty Set of unique values

Insert, remove, and query operations all take _O(log n)_ time.


# Set

@docs NonemptySet


# Build

@docs singleton


# Query

@docs member, get, size


# Update

@docs updateIfExists


# Lists

@docs keys, fromNonemptyList, toNonemptyList, toList, fromList


# Transform

@docs map, toSeqSet, fromSeqSet, remove

-}
type
    NonemptySet a
    -- id and a represent the last inserted key-value pair
    = NonemptySet a (SeqSet a)


{-| Create a NonemptySet with one key-value pair.
-}
singleton : id -> NonemptySet id
singleton key =
    NonemptySet key SeqSet.empty


{-| Convert from a list to a NonemptySet. Returns Nothing if the list was empty
-}
fromList : List id -> Maybe (NonemptySet id)
fromList list =
    AtChat.List.Nonempty.fromList list |> Maybe.map fromNonemptyList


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
insert id (NonemptySet id2 set) =
    if id == id2 then
        NonemptySet id2 set

    else if SeqSet.member id set then
        NonemptySet id2 (SeqSet.insert id set)

    else
        NonemptySet id (SeqSet.insert id2 set)
