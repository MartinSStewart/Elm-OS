module Nest.Inner exposing (Inner(..), hidden, leaf, one, start)

{-| test-wire's version 2 of Nest.Inner: a new variant. Version 2 copies it, and
Nest, whose Model has it, but shares Nest.Leaf with version 1. While its migration is
being written, the copy also has `start` (a value of the type that changed) and `one`,
which that uses, but not `leaf` (its type didn't change) or `hidden` (which would have
version 2 copy Nest.Leaf, for a type that version 1's copy doesn't have).
-}

import Nest.Leaf


type Inner
    = Inner Nest.Leaf.Leaf
    | Empty


start : Inner
start =
    Inner (one ())


one : () -> Nest.Leaf.Leaf
one () =
    Nest.Leaf.Leaf 1


leaf : Nest.Leaf.Leaf
leaf =
    Nest.Leaf.Leaf 2


hidden : Inner
hidden =
    case Nest.Leaf.Hidden 3 of
        Nest.Leaf.Hidden n ->
            Inner (Nest.Leaf.Leaf n)
