module NoKvFoldTest exposing (all)

import NoKvFold exposing (rule)
import Review.Test
import Test exposing (Test, describe, test)


all : Test
all =
    describe "NoKvFold"
        [ test "allows the rest of Kv, and folds of other modules" <|
            \() ->
                """module A exposing (..)
import Kv
import SeqDict
a = Kv.map
b = SeqDict.foldl
foldUnordered = 1
c = foldUnordered
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectNoErrors
        , test "reports Kv.foldUnordered, under an alias too" <|
            \() ->
                """module A exposing (..)
import Kv as K
a = K.foldUnordered
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ Review.Test.error
                            { message = "Kv.foldUnordered gives the entries in an order that can change"
                            , details =
                                [ "The order comes from the keys' hashes, so renaming or reordering a type's variants can change it, and it differs between the native and JavaScript builds."
                                , "Use a SeqDict to go through the entries. A module where the order can't matter goes in the list in ReviewConfig.elm."
                                ]
                            , under = "K.foldUnordered"
                            }
                        ]
        ]
