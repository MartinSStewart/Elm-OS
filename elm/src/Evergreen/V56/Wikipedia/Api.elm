module Evergreen.V56.Wikipedia.Api exposing (..)

{-| Wikipedia's MediaWiki API: the addresses asked for, reading the answers, and leaving
out of an article what is only of use to someone editing it or on the website.

An article is named here by its `path`: the last part of its address, percent-encoded, as
in "Elm\_(programming\_language)".

-}

import Bitwise
import Evergreen.V56.WebViewer.Types
import Json.Decode


type alias SearchResult =
    { title : String, description : String }



-- ANSWERS
-- ARTICLES
