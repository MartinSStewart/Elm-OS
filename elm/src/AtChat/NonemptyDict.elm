module AtChat.NonemptyDict exposing
    ( NonemptyDict(..)
    , fromList
    , fromNonemptyList
    , fromSeqDict
    , get
    , insert
    , singleton
    , toSeqDict
    , updateIfExists
    , updateOrInsert
    )

import AtChat.List.Nonempty exposing (Nonempty(..))
import SeqDict exposing (SeqDict)


{-| A dictionary mapping unique keys to values.

Insert, remove, and query operations all take _O(log n)_ time.


# Dictionaries

@docs NonemptyDict


# Build

@docs singleton


# Query

@docs member, get, size


# Update

@docs updateIfExists


# Lists

@docs keys, values, fromNonemptyList, toNonemptyList, toList, fromList


# Transform

@docs map, toSeqDict, fromSeqDict

-}
type
    NonemptyDict id a
    -- id and a represent the last inserted key-value pair
    = NonemptyDict id a (SeqDict id a)


{-| Get the value associated with a key. If the key is not found, return
`Nothing`. This is useful when you are not sure if a key will be in the
dictionary.

    animals = fromList [ ("Tom", Cat), ("Jerry", Mouse) ]

    get "Tom"   animals == Just Cat
    get "Jerry" animals == Just Mouse
    get "Spike" animals == Nothing

-}
get : id -> NonemptyDict id v -> Maybe v
get targetKey (NonemptyDict id a dict) =
    if targetKey == id then
        Just a

    else
        SeqDict.get targetKey dict


{-| Create a dictionary with one key-value pair.
-}
singleton : id -> v -> NonemptyDict id v
singleton key value =
    NonemptyDict key value SeqDict.empty


{-| -}
updateIfExists : id -> (v -> v) -> NonemptyDict id v -> NonemptyDict id v
updateIfExists targetKey alter (NonemptyDict id a dict) =
    if targetKey == id then
        NonemptyDict id (alter a) dict

    else
        SeqDict.updateIfExists targetKey alter dict |> NonemptyDict id a


{-| Update the value if it exists, otherwise insert a new value.
-}
updateOrInsert : id -> (Maybe v -> v) -> NonemptyDict id v -> NonemptyDict id v
updateOrInsert targetKey alter dict =
    case get targetKey dict of
        Just value ->
            updateIfExists targetKey (\_ -> alter (Just value)) dict

        Nothing ->
            insert targetKey (alter Nothing) dict


{-| Convert from a list to a NonemptyDict. Returns Nothing if the list was empty
-}
fromList : List ( id, v ) -> Maybe (NonemptyDict id v)
fromList list =
    AtChat.List.Nonempty.fromList list |> Maybe.map fromNonemptyList


{-| Convert to a normal SeqDict.
-}
toSeqDict : NonemptyDict id v -> SeqDict id v
toSeqDict (NonemptyDict id a idDict) =
    SeqDict.insert id a idDict


{-| Try converting from an SeqDict (Id to) a NonemptyIdDict
-}
fromSeqDict : SeqDict id v -> Maybe (NonemptyDict id v)
fromSeqDict dict =
    SeqDict.toList dict |> fromList


{-| Convert an nonempty association list into a dictionary.
-}
fromNonemptyList : Nonempty ( id, v ) -> NonemptyDict id v
fromNonemptyList (Nonempty ( id, a ) rest) =
    List.foldl (\( k, v ) dict -> insert k v dict) (singleton id a) rest


{-| Insert a key-value pair into the dictionary. Replaces value when there is
a collision.
-}
insert : id -> v -> NonemptyDict id v -> NonemptyDict id v
insert id value (NonemptyDict id2 a dict) =
    if id == id2 then
        NonemptyDict id2 value dict

    else if SeqDict.member id dict then
        NonemptyDict id2 a (SeqDict.insert id value dict)

    else
        NonemptyDict id value (SeqDict.insert id2 a dict)
