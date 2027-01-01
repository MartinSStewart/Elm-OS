module WorldMap.Api exposing (Place, decodePlaces, placeName, searchUrl, tileUrl, userAgent)

{-| The two free servers the World map app asks, neither of which needs a key.

Map pictures are OpenStreetMap's standard tiles. Their policy
(<https://operations.osmfoundation.org/policies/tiles/>): credit OpenStreetMap on the map,
name the app in User-Agent, keep tiles for at least 7 days, and only fetch what is being
looked at (no downloading ahead).

Search is komoot's Photon (<https://photon.komoot.io>), over OpenStreetMap's data, which is
there for occasional searches: one is only sent when Enter or Search is pressed.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Hex
import Json.Decode


userAgent : String
userAgent =
    "ElmOS-Map/1.0 (Elm OS map app)"


tileUrl : Int -> Int -> Int -> String
tileUrl zoom x y =
    "https://tile.openstreetmap.org/"
        ++ String.fromInt zoom
        ++ "/"
        ++ String.fromInt x
        ++ "/"
        ++ String.fromInt y
        ++ ".png"


{-| A search for places, the ones near `lat`, `lon` first.
-}
searchUrl : { lat : Float, lon : Float } -> String -> String
searchUrl { lat, lon } query =
    "https://photon.komoot.io/api/?limit=8&q="
        ++ encodePercent query
        ++ "&lat="
        ++ String.fromFloat lat
        ++ "&lon="
        ++ String.fromFloat lon


{-| Text as part of an address: all but letters, digits and `-_.~` as %XX of its UTF-8.
-}
encodePercent : String -> String
encodePercent text =
    let
        bytes : Bytes
        bytes =
            Bytes.Encode.encode (Bytes.Encode.string text)

        encodeByte : Int -> String
        encodeByte byte =
            let
                char =
                    Char.fromCode byte
            in
            if byte < 128 && (Char.isAlphaNum char || String.contains (String.fromChar char) "-_.~") then
                String.fromChar char

            else
                "%" ++ String.toUpper (String.padLeft 2 '0' (Hex.toString byte))
    in
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, encoded ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (String.concat (List.reverse encoded)))

                else
                    Bytes.Decode.map
                        (\byte -> Bytes.Decode.Loop ( left - 1, encodeByte byte :: encoded ))
                        Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault ""


{-| A place found. `area` is the rectangle it covers, if it is more than a point.
-}
type alias Place =
    { name : String
    , detail : String
    , lat : Float
    , lon : Float
    , area : Maybe { west : Float, north : Float, east : Float, south : Float }
    }


placeName : Place -> String
placeName place =
    if place.detail == "" then
        place.name

    else
        place.name ++ ", " ++ place.detail


decodePlaces : Json.Decode.Decoder (List Place)
decodePlaces =
    Json.Decode.field "features" (Json.Decode.list decodePlace)


decodePlace : Json.Decode.Decoder Place
decodePlace =
    let
        optional : String -> Json.Decode.Decoder (Maybe String)
        optional field =
            Json.Decode.maybe (Json.Decode.at [ "properties", field ] Json.Decode.string)
    in
    Json.Decode.map5
        (\( lon, lat ) area name street details ->
            let
                title : String
                title =
                    case ( name, street ) of
                        ( Just text, _ ) ->
                            text

                        ( Nothing, Just text ) ->
                            text

                        ( Nothing, Nothing ) ->
                            "Unnamed place"
            in
            { name = title
            , detail =
                List.filterMap identity details
                    |> List.filter (\part -> part /= title)
                    |> List.foldr
                        (\part parts ->
                            if List.member part parts then
                                parts

                            else
                                part :: parts
                        )
                        []
                    |> String.join ", "
            , lat = lat
            , lon = lon
            , area = area
            }
        )
        (Json.Decode.at [ "geometry", "coordinates" ]
            (Json.Decode.map2
                Tuple.pair
                (Json.Decode.index 0 Json.Decode.float)
                (Json.Decode.index 1 Json.Decode.float)
            )
        )
        (Json.Decode.maybe
            (Json.Decode.at [ "properties", "extent" ]
                (Json.Decode.map4 (\west north east south -> { west = west, north = north, east = east, south = south })
                    (Json.Decode.index 0 Json.Decode.float)
                    (Json.Decode.index 1 Json.Decode.float)
                    (Json.Decode.index 2 Json.Decode.float)
                    (Json.Decode.index 3 Json.Decode.float)
                )
            )
        )
        (optional "name")
        (optional "street")
        (Json.Decode.map4 (\city county state country -> [ city, county, state, country ])
            (optional "city")
            (optional "county")
            (optional "state")
            (optional "country")
        )
