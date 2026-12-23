module SafeLargeDataTest exposing (all)

import Review.Test
import SafeLargeData exposing (rule)
import Test exposing (Test, describe, test)


all : Test
all =
    describe "SafeLargeData"
        [ test "allows keeping a value and reading it" <|
            \() ->
                """module A exposing (..)
import LargeData exposing (LargeData)
a : LargeData Int
a = LargeData.set 1
b = LargeData.get a
c bytes = ( LargeData.slice 0 1 bytes, LargeData.width bytes, LargeData.decodeBytes d bytes )
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectNoErrors
        , test "allows functions of the same name from elsewhere" <|
            \() ->
                """module A exposing (..)
stored = 1
a = stored
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectNoErrors
        , test "reports reading a file by its key" <|
            \() ->
                """module A exposing (..)
import LargeData
a = LargeData.stored
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors [ expected "LargeData.stored" "LargeData.stored" ]
        , test "reports it under an alias" <|
            \() ->
                """module A exposing (..)
import LargeData as L
a = L.asset
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors [ expected "LargeData.asset" "L.asset" ]
        , test "reports it exposed by the import" <|
            \() ->
                """module A exposing (..)
import LargeData exposing (afterSnapshot)
a x = afterSnapshot x
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors
                        [ expected "LargeData.afterSnapshot" "afterSnapshot"
                            |> Review.Test.atExactly { start = { row = 3, column = 7 }, end = { row = 3, column = 20 } }
                        ]
        , test "reports Wire's functions that take a type name, and not the others" <|
            \() ->
                """module A exposing (..)
import Wire
a = Wire.decodeLargeData
b = Wire.encodeInt
"""
                    |> Review.Test.run rule
                    |> Review.Test.expectErrors [ expected "Wire.decodeLargeData" "Wire.decodeLargeData" ]
        ]


expected : String -> String -> Review.Test.ExpectedError
expected name under =
    Review.Test.error
        { message = name ++ " is only for the OS"
        , details =
            [ "An app could use it to read or lose another app's data, or to turn a value into one of another type."
            , "Apps can use LargeData.decodeBytes, LargeData.get, LargeData.set, LargeData.slice, LargeData.width. A module of the OS that needs this one goes in the list in ReviewConfig.elm."
            ]
        , under = under
        }
