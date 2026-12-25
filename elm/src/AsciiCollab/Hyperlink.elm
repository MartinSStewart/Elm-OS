module AsciiCollab.Hyperlink exposing (Hyperlink, Route(..), at)

{-| Links written on the grid, as ascii-collab's Hyperlink.elm finds them: places on the
grid (`x=10&y=-20`), the form for email notifications, and pages of the few sites that
ascii-collab.app trusts.
-}

import AsciiCollab.Types
import Coord exposing (Coord)


type alias Hyperlink =
    { position : Coord AsciiCollab.Types.AsciiUnit, length : Int, route : Route }


type Route
    = External String
    | Coordinate (Coord AsciiCollab.Types.AsciiUnit)
    | NotifyMe


{-| The sites ascii-collab.app makes links of (its `hyperlinkWhitelist` setting, read from
the site on 2026-12-22).
-}
whitelist : List String
whitelist =
    [ "at-chat.app"
    , "patorjk.com/software/taag"
    , "www.patorjk.com/software/taag"
    , "ro-box.netlify.app"
    , "the-best-color.lamdera.app"
    , "agirg.com"
    , "yourworldoftext.com"
    , "meetdown.app"
    , "ellie-app.com"
    , "github.com/MartinSStewart/ascii-collab"
    ]


{-| The pictures on ascii-collab.app that can be linked to.
-}
resources : List String
resources =
    [ "poster.png", "poster-color.png", "poster-irl.jpg", "mug-front.jpg", "mug-back.jpg" ]


{-| The link that covers a character, given the row of characters around it, which starts
at `start`.
-}
at : Coord AsciiCollab.Types.AsciiUnit -> { start : Coord AsciiCollab.Types.AsciiUnit, row : String } -> Maybe Hyperlink
at position { start, row } =
    search (Coord.xRaw position - Coord.xRaw start) 0 row
        |> Maybe.map
            (\{ index, length, route } ->
                { position = Coord.plus (Coord.xy index 0) start, length = length, route = route }
            )


{-| Looks for a link from left to right, until one covers `target` or starts after it.
-}
search : Int -> Int -> String -> Maybe { index : Int, length : Int, route : Route }
search target index rest =
    if index > target || String.isEmpty rest then
        Nothing

    else
        case parse rest of
            Just { length, route } ->
                if target < index + length then
                    Just { index = index, length = length, route = route }

                else
                    search target (index + length) (String.dropLeft (max 1 length) rest)

            Nothing ->
                search target (index + 1) (String.dropLeft 1 rest)


{-| A link at the start of the text, and how many characters it takes.
-}
parse : String -> Maybe { length : Int, route : Route }
parse text =
    let
        ( scheme, schemeLength ) =
            if String.startsWith "https://" text then
                ( "https://", 8 )

            else if String.startsWith "http://" text then
                ( "http://", 7 )

            else
                ( "https://", 0 )

        afterScheme : String
        afterScheme =
            String.dropLeft schemeLength text
    in
    case List.filter (\site -> String.startsWith site afterScheme) whitelist of
        site :: _ ->
            let
                afterSite : String
                afterSite =
                    String.dropLeft (String.length site) afterScheme

                path : String
                path =
                    if String.startsWith "/" afterSite then
                        takeWhile (\char -> char /= '.' && char /= ',' && char /= ' ' && char /= '\\') afterSite

                    else
                        ""
            in
            Just
                { length = schemeLength + String.length site + String.length path
                , route = External (scheme ++ site ++ path)
                }

        [] ->
            if String.startsWith ownSite afterScheme then
                parseOwnSite (String.dropLeft (String.length ownSite) afterScheme)
                    |> Maybe.map (\link -> { link | length = link.length + schemeLength + String.length ownSite })

            else
                parseCoordinate text


ownSite : String
ownSite =
    "ascii-collab.app/"


{-| What comes after `ascii-collab.app/`.
-}
parseOwnSite : String -> Maybe { length : Int, route : Route }
parseOwnSite text =
    if String.startsWith "?" text then
        parseCoordinate (String.dropLeft 1 text)
            |> Maybe.map (\link -> { link | length = link.length + 1 })

    else
        ( "notify-me", NotifyMe )
            :: List.map (\name -> ( name, External ("https://" ++ ownSite ++ name) )) resources
            |> List.filter (\( name, _ ) -> String.startsWith name text)
            |> List.head
            |> Maybe.map
                (\( name, route ) ->
                    { length =
                        if String.startsWith (name ++ "/") text then
                            String.length name + 1

                        else
                            String.length name
                    , route = route
                    }
                )


{-| `x=10&y=-20`
-}
parseCoordinate : String -> Maybe { length : Int, route : Route }
parseCoordinate text =
    parseInt "x=" text
        |> Maybe.andThen
            (\x ->
                parseInt "&y=" (String.dropLeft x.length text)
                    |> Maybe.map
                        (\y -> { length = x.length + y.length, route = Coordinate (Coord.xy x.value y.value) })
            )


{-| A whole number of at most 8 digits after `prefix`.
-}
parseInt : String -> String -> Maybe { length : Int, value : Int }
parseInt prefix text =
    if String.startsWith prefix text then
        let
            afterPrefix : String
            afterPrefix =
                String.dropLeft (String.length prefix) text

            sign : String
            sign =
                if String.startsWith "-" afterPrefix then
                    "-"

                else
                    ""

            digits : String
            digits =
                takeWhile Char.isDigit (String.dropLeft (String.length sign) afterPrefix)
        in
        if String.length digits > 8 then
            Nothing

        else
            String.toInt (sign ++ digits)
                |> Maybe.map
                    (\value ->
                        { length = String.length prefix + String.length sign + String.length digits, value = value }
                    )

    else
        Nothing


takeWhile : (Char -> Bool) -> String -> String
takeWhile isGood text =
    takeWhileHelper isGood (String.toList text) []


takeWhileHelper : (Char -> Bool) -> List Char -> List Char -> String
takeWhileHelper isGood chars taken =
    case chars of
        char :: rest ->
            if isGood char then
                takeWhileHelper isGood rest (char :: taken)

            else
                String.fromList (List.reverse taken)

        [] ->
            String.fromList (List.reverse taken)
