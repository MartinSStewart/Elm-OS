module AtChat.OneToOne exposing
    ( OneToOne(..)
    , empty
    , first
    , fromList
    , insert
    , removeFirst
    , removeSecond
    , second
    )

import SeqDict exposing (SeqDict)


{-| OpaqueVariants. Represents a one-to-one mapping between values. So a `OneToOne String Int` is
a one-to-one mapping that lets you look up a `String` and find the associated
`Int` and vice versa.
-}
type OneToOne a b
    = OneToOne (SeqDict a b) (SeqDict b a)


{-| Create an empty one-to-one mapping.

    empty --> fromList []

-}
empty : OneToOne a b
empty =
    OneToOne SeqDict.empty SeqDict.empty


{-| Insert a pair of values into a one-to-one mapping. Removes overlapping
pairs when there is a collision.

    oneToOne : OneToOne Int Int
    oneToOne =
        empty
            |> insert 1 1
            |> insert 2 1

    oneToOne --> fromList [ ( 2, 1 ) ]

-}
insert :
    keyA
    -> keyB
    -> OneToOne keyA keyB
    -> OneToOne keyA keyB
insert a b oneToOne =
    oneToOne
        |> removeFirst a
        |> removeSecond b
        |> (\(OneToOne firstToSecond secondToFirst) ->
                OneToOne
                    (SeqDict.insert a b firstToSecond)
                    (SeqDict.insert b a secondToFirst)
           )


{-| Remove a pair from a one-to-one mapping by the first value. If the pair is
not found, no changes are made.

    animalNamesToNumbers : OneToOne String Int
    animalNamesToNumbers =
        fromList [ ( "Tom", 1 ), ( "Jerry", 2 ) ]

    removeFirst "Tom" animalNamesToNumbers --> fromList [ ( "Jerry", 2 ) ]

    removeFirst "Quacker" animalNamesToNumbers --> fromList [ ( "Tom", 1 ), ( "Jerry", 2 ) ]

-}
removeFirst :
    keyA
    -> OneToOne keyA keyB
    -> OneToOne keyA keyB
removeFirst a (OneToOne firstToSecond secondToFirst) =
    OneToOne
        (SeqDict.remove a firstToSecond)
        (SeqDict.get a firstToSecond
            |> Maybe.map (\b -> SeqDict.remove b secondToFirst)
            |> Maybe.withDefault secondToFirst
        )


{-| Remove a pair from a one-to-one mapping by the second value. If the pair is
not found, no changes are made.

    animalNamesToNumbers : OneToOne String Int
    animalNamesToNumbers =
        fromList [ ( "Tom", 1 ), ( "Jerry", 2 ) ]

    removeSecond 1 animalNamesToNumbers --> fromList [ ( "Jerry", 2 ) ]

    removeSecond 3 animalNamesToNumbers --> fromList [ ( "Tom", 1 ), ( "Jerry", 2 ) ]

-}
removeSecond :
    keyB
    -> OneToOne keyA keyB
    -> OneToOne keyA keyB
removeSecond b (OneToOne firstToSecond secondToFirst) =
    OneToOne
        (SeqDict.get b secondToFirst
            |> Maybe.map (\a -> SeqDict.remove a firstToSecond)
            |> Maybe.withDefault firstToSecond
        )
        (SeqDict.remove b secondToFirst)


{-| Extract the first value associated with a second value. If the second value
is not found, return `Nothing`.

    animalNamesToNumbers : OneToOne String Int
    animalNamesToNumbers =
        fromList [ ( "Tom", 1 ), ( "Jerry", 2 ) ]

    first 1 animalNamesToNumbers --> Just "Tom"
    first 2 animalNamesToNumbers --> Just "Jerry"
    first 3 animalNamesToNumbers --> Nothing

-}
first : keyB -> OneToOne a keyB -> Maybe a
first b (OneToOne _ secondToFirst) =
    SeqDict.get b secondToFirst


{-| Extract the second value associated with a first value. If the first value
is not found, return `Nothing`.

    animalNamesToNumbers : OneToOne String Int
    animalNamesToNumbers =
        fromList [ ( "Tom", 1 ), ( "Jerry", 2 ) ]

    second "Tom" animalNamesToNumbers --> Just 1
    second "Jerry" animalNamesToNumbers --> Just 2
    second "Quacker" animalNamesToNumbers --> Nothing

-}
second : keyA -> OneToOne keyA b -> Maybe b
second a (OneToOne firstToSecond _) =
    SeqDict.get a firstToSecond


{-| Convert an association list into a one-to-one mapping.

    fromList [ ( "tomato", "cabbage" ) ] --> (singleton "tomato" "cabbage")

-}
fromList : List ( keyA, keyB ) -> OneToOne keyA keyB
fromList associations =
    List.foldl (\( a, b ) oneToOne -> insert a b oneToOne)
        empty
        associations
