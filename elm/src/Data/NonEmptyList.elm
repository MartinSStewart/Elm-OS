module Data.NonEmptyList exposing
    ( Nonempty(..)
    , singleton
    , toList
    , map
    )

{-| A list type for values that always have at least one element, so that code
holding one has no empty case to handle.

A `Nonempty` is a first element, the head, together with a list of the rest,
the tail, which may be empty. Because the head is a separate field rather than
the first entry of a `List`, an empty value cannot be written, and taking the
first element needs no `Maybe`.


# Type

@docs Nonempty


# Construction

@docs singleton, snoc


# Conversion

@docs toList


# Transformations

@docs map, indexedMap, mapAccuml, foldr, sortBy

-}

-- ====== LIST ======


{-| A list with at least one element: the head, then the tail.

The constructor is exposed, so a value can be built directly from a head and a
tail as well as with `singleton`. A head must always be supplied, so the list
is never empty.

-}
type Nonempty a
    = Nonempty a (List a)


{-| Creates a list whose only element is the one given.
-}
singleton : a -> Nonempty a
singleton a =
    Nonempty a []


{-| Returns the elements as an ordinary `List`, head first. The result is never
empty.
-}
toList : Nonempty a -> List a
toList (Nonempty x xs) =
    x :: xs



-- ====== INSTANCES ======


{-| Returns the list with `func` applied to every element, head included, in
the same order.
-}
map : (a -> b) -> Nonempty a -> Nonempty b
map func (Nonempty x xs) =
    Nonempty (func x) (List.map func xs)
