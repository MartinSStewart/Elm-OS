module AtlasTest exposing (suite)

import Atlas
import Bytes
import Bytes.Decode
import Expect
import LargeData
import Sprites
import Test exposing (Test)
import WebP


suite : Test
suite =
    Test.describe "Atlas"
        [ Test.test "every sprite's files read, the size Sprites.all says"
            (\_ ->
                Sprites.all
                    |> List.indexedMap Tuple.pair
                    |> List.concatMap
                        (\( index, ( name, s ) ) ->
                            List.map
                                (\scale ->
                                    ( "sprite " ++ String.fromInt index ++ " at " ++ String.fromInt scale ++ "x"
                                    , WebP.decode (LargeData.get (Sprites.file scale name))
                                        |> Maybe.map (\i -> ( i.width, i.height ))
                                    , Just ( scale * s.width, scale * s.height )
                                    )
                                )
                                [ 1, 2 ]
                        )
                    |> List.filter (\( _, got, want ) -> got /= want)
                    |> Expect.equal []
            )
        , Test.test "the pixel font reads: 25 glyphs of 10 x 18 to a row, 10 rows"
            (\_ ->
                Atlas.writes ()
                    |> List.head
                    |> Maybe.map (\w -> ( w.left, w.top, ( w.width, Bytes.width w.pixels ) ))
                    |> Expect.equal (Just ( 0, 0, ( 300, 300 * 200 * 4 ) ))
            )
        , Test.test "a picture's pixels: the dot grid's one dot (as Pillow reads it)"
            (\_ ->
                WebP.decode (LargeData.get (Sprites.file 1 Sprites.DotGrid))
                    |> Maybe.map (\image -> ( WebP.pixel 8 8 image, (WebP.pixel 0 0 image).alpha ))
                    |> Expect.equal (Just ( { red = 255, green = 255, blue = 255, alpha = 158 }, 0 ))
            )
        , Test.test "the writes keep out of the rows for glyphs, and the solid block is covered in the middle"
            (\_ ->
                let
                    writes =
                        Atlas.writes ()

                    solid =
                        Sprites.get 1 Sprites.Solid

                    ( x, y ) =
                        solid.fill

                    at w =
                        Bytes.Decode.decode
                            (Bytes.Decode.bytes (((y + 4 - w.top) * w.width + (x + 4 - w.left)) * 4)
                                |> Bytes.Decode.andThen (\_ -> Bytes.Decode.unsignedInt32 Bytes.BE)
                            )
                            w.pixels

                    inside w =
                        let
                            rows =
                                Bytes.width w.pixels // w.width // 4
                        in
                        x + 4 >= w.left && x + 4 < w.left + w.width && y + 4 >= w.top && y + 4 < w.top + rows
                in
                Expect.equal
                    ( List.filter
                        (\w ->
                            w.top < Atlas.glyphsBottom && w.top + Bytes.width w.pixels // w.width // 4 > Atlas.glyphsTop
                        )
                        writes
                    , writes |> List.filter inside |> List.reverse |> List.head |> Maybe.andThen at
                    )
                    ( [], Just 0xFFFFFFFF )
            )
        ]
