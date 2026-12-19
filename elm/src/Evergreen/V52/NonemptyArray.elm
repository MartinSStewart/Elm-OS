module Evergreen.V52.NonemptyArray exposing (..)

import Array exposing (Array)


type NonemptyArray a
    = NonemptyArray a (Array a)
