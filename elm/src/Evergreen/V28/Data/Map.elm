module Evergreen.V28.Data.Map exposing (..)

{-| Elm's core `Dict` accepts only `comparable` keys, which rules out custom
types and records; this module is a dictionary whose keys can be of any type.

The caller supplies a _key projection_: a function `k -> comparable` that turns
a key into a value core `Dict` can order. The dictionary files each entry under
the projection of its key, and keeps the original key with the value so that
it can hand the key back. The dictionary's first type parameter is the
comparable type the projection produces.

Three facts follow from that.

Two keys are the same key exactly when their projections are equal. A
projection that gives two different keys the same value makes them collide,
and the later insert replaces the earlier one.

Entries are ordered by their projected keys: `keys`, `values`, `toList` and
`foldl` go lowest first, `foldr` highest first. That is neither the order of
insertion nor the order of any `k -> k -> Order` function: all five take such a
function and ignore it.

Nothing records which projection a dictionary was built with. Every call on
one dictionary must pass the same projection; a different one files and looks
up entries under different keys, and no error is reported.

`memberKeyed` and `insertKeyed` take a key that the caller has already
projected, so that testing for a key and then inserting it projects the key
once rather than twice.


# Dictionaries

@docs Dict


# Build

@docs empty, singleton, insert


# Query

@docs isEmpty, member, get, size


# Lists

@docs keys, values, toList, fromList


# Transform

@docs map, foldl, foldr, filter


# Combine

@docs union, diff

-}

import Dict


{-| A dictionary from keys of type `k` to values of type `v`, where `c` is the
comparable type that the key projection produces.

It holds at most one entry for each projected key. A dictionary is made with
`empty`, `singleton` or `fromList`. Adding an entry under a projected key that
already has one replaces it, except in `union`, which keeps the first
dictionary's entry.

-}
type Dict c k v
    = D (Dict.Dict c ( k, v ))



-- ====== COMBINE ======
-- ====== LISTS ======
