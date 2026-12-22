module NonemptyArray exposing
    ( NonemptyArray
    , append
    , foldl
    , foldr
    , fromList
    , get
    , head
    , indexedMap
    , last
    , length
    , map
    , push
    , singleton
    , toList
    )

import Array exposing (Array)


type NonemptyArray a
    = NonemptyArray a (Array a)


singleton : a -> NonemptyArray a
singleton first =
    NonemptyArray first Array.empty


fromList : List a -> Maybe (NonemptyArray a)
fromList values =
    case values of
        [] ->
            Nothing

        first :: rest ->
            Just (NonemptyArray first (Array.fromList rest))


toList : NonemptyArray a -> List a
toList (NonemptyArray first rest) =
    first :: Array.toList rest


head : NonemptyArray a -> a
head (NonemptyArray first _) =
    first


last : NonemptyArray a -> a
last (NonemptyArray first rest) =
    case Array.get (Array.length rest - 1) rest of
        Just value ->
            value

        Nothing ->
            first


length : NonemptyArray a -> Int
length (NonemptyArray _ rest) =
    1 + Array.length rest


get : Int -> NonemptyArray a -> Maybe a
get index (NonemptyArray first rest) =
    if index < 0 then
        Nothing

    else if index == 0 then
        Just first

    else
        Array.get (index - 1) rest


map : (a -> b) -> NonemptyArray a -> NonemptyArray b
map transform (NonemptyArray first rest) =
    NonemptyArray
        (transform first)
        (Array.map transform rest)


indexedMap : (Int -> a -> b) -> NonemptyArray a -> NonemptyArray b
indexedMap transform (NonemptyArray first rest) =
    NonemptyArray
        (transform 0 first)
        (Array.indexedMap (\index value -> transform (index + 1) value) rest)


foldl : (a -> b -> b) -> b -> NonemptyArray a -> b
foldl combine initial (NonemptyArray first rest) =
    Array.foldl combine (combine first initial) rest


foldr : (a -> b -> b) -> b -> NonemptyArray a -> b
foldr combine initial (NonemptyArray first rest) =
    combine first (Array.foldr combine initial rest)


{-| Adds a value at the end.
-}
push : a -> NonemptyArray a -> NonemptyArray a
push value (NonemptyArray first rest) =
    NonemptyArray first (Array.push value rest)


append : NonemptyArray a -> NonemptyArray a -> NonemptyArray a
append (NonemptyArray first rest) right =
    NonemptyArray
        first
        (Array.append rest (Array.fromList (toList right)))
