module Shapes exposing (kinds, raw, rawWidth, text, tree)

{-| tools/wire's test assets: values made when the program is built (see
elm/src/WireGen/Generate.elm, "ASSETS"), read back by tests/AssetTest.elm.
-}

import AssetFiles
import Bytes exposing (Bytes)
import Sub.Things exposing (Tree(..))
import WireApp exposing (Kind(..))


kinds : List Kind
kinds =
    List.map (\i -> Beta i) (List.range 1 100) ++ [ Alpha, Delta ]


text : String
text =
    String.repeat 1000 "asset "


raw : Bytes
raw =
    AssetFiles.data_bin


rawWidth : Int
rawWidth =
    Bytes.width AssetFiles.data_bin + Bytes.width AssetFiles.more_note_1_txt


tree : Tree String
tree =
    Node "root" [ Node "a" [ Leaf ], Leaf ]
