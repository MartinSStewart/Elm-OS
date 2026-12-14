module AssetTest exposing (suite)

{-| The assets of tools/wire/test/assets, made when the test program was built and read
back from their files.
-}

import Assets.Shapes
import Bytes
import Bytes.Decode
import Expect
import LargeData
import Sub.Things exposing (Tree(..))
import Test exposing (Test)
import WireApp exposing (Kind(..))


suite : Test
suite =
    Test.describe "assets"
        [ Test.test "a list of custom types" <|
            \_ -> LargeData.get Assets.Shapes.kinds |> Expect.equal (List.map (\i -> Beta i) (List.range 1 100) ++ [ Alpha, Delta ])
        , Test.test "a string" <|
            \_ -> LargeData.get Assets.Shapes.text |> String.length |> Expect.equal 6000
        , Test.test "a file, as it is" <|
            \_ ->
                LargeData.get Assets.Shapes.raw
                    |> Bytes.Decode.decode (Bytes.Decode.string 5)
                    |> Expect.equal (Just "ELMOS")
        , Test.test "made from files" <|
            \_ -> LargeData.get Assets.Shapes.rawWidth |> Expect.equal 20
        , Test.test "a type with a type argument" <|
            \_ -> LargeData.get Assets.Shapes.tree |> Expect.equal (Node "root" [ Node "a" [ Leaf ], Leaf ])
        , Test.test "the same handle as an equal value" <|
            \_ -> Assets.Shapes.text |> Expect.equal (LargeData.set (String.repeat 1000 "asset "))
        ]
