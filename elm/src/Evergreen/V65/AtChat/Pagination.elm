module Evergreen.V65.AtChat.Pagination exposing (..)

import Array exposing (Array)
import Evergreen.V65.AtChat.Id as Id exposing (Id)
import SeqDict exposing (SeqDict)


{-| OpaqueVariants
-}
type PageStatus a
    = PageLoading
    | PageLoaded (Array a)


{-| OpaqueVariants
-}
type PageId
    = PageId Never


type alias Pagination a =
    { pages : SeqDict (Id PageId) (PageStatus a)
    , currentPage : Id PageId
    , previousPage : Id PageId
    , totalItems : Int
    }
