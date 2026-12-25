module WorldMapTest exposing (suite)

import Coord
import Expect
import HttpUrl
import Json.Decode
import SeqDict
import Test exposing (Test)
import WorldMap
import WorldMap.Api
import WorldMap.Url


suite : Test
suite =
    Test.describe "WorldMap"
        [ Test.test "a search's text is percent encoded as UTF-8"
            (\_ ->
                Expect.equal
                    "https://photon.komoot.io/api/?limit=8&q=Caf%C3%A9%20%26%20co&lat=1.5&lon=2"
                    (HttpUrl.toString (WorldMap.Url.toHttpUrl (WorldMap.Url.Search { lat = 1.5, lon = 2 } "Café & co")))
            )
        , Test.test "reads Photon's answer"
            (\_ ->
                Expect.equal
                    (Ok
                        [ { name = "Eiffel Tower Park"
                          , detail = "Paris, Henry, Tennessee, United States"
                          , lat = 36.25
                          , lon = -88.25
                          , area = Just { west = -88.5, north = 36.5, east = -88, south = 36 }
                          }
                        ]
                    )
                    (Json.Decode.decodeString WorldMap.Api.decodePlaces
                        """{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"name":"Eiffel Tower Park","city":"Paris","county":"Henry","state":"Tennessee","country":"United States","extent":[-88.5,36.5,-88,36]},"geometry":{"type":"Point","coordinates":[-88.25,36.25]}}]}"""
                    )
            )
        , Test.test "asks for two of the tiles in sight at a time"
            (\_ ->
                let
                    ( model, effects ) =
                        WorldMap.fetchTiles 1000 (Coord.xy 900 700) WorldMap.init

                    ( _, more ) =
                        WorldMap.fetchTiles 1001 (Coord.xy 900 700) model
                in
                Expect.equal
                    ( 2, 0, 2 )
                    ( List.length effects, List.length more, SeqDict.size model.tiles )
            )
        ]
