module SpreadsheetTest exposing (suite)

import Dict
import Expect
import Spreadsheet.Formula
import Test exposing (Test)


{-| What B1 shows when A1, A2... hold `column` and B1 holds `formula`.
-}
b1 : List String -> String -> Maybe Spreadsheet.Formula.Value
b1 column formula =
    Dict.get 1
        (Spreadsheet.Formula.evaluate
            (Dict.fromList
                (( 1, formula )
                    :: List.indexedMap (\row text -> ( Spreadsheet.Formula.indexOf 0 row, text )) column
                )
            )
        )


number : Float -> Maybe Spreadsheet.Formula.Value
number value =
    Just (Spreadsheet.Formula.Number value)


failed : Spreadsheet.Formula.Error -> Maybe Spreadsheet.Formula.Value
failed error =
    Just (Spreadsheet.Formula.Failed error)


check : String -> List String -> String -> Maybe Spreadsheet.Formula.Value -> Test
check description column formula expected =
    Test.test description (\_ -> Expect.equal expected (b1 column formula))


suite : Test
suite =
    Test.describe "Spreadsheet.Formula"
        [ check "arithmetic" [] "=1+2*3-4/2" (number 5)
        , check "brackets and signs" [] "= -(1+2) ^ 2" (number 9)
        , check "a number" [] " 12.5 " (number 12.5)
        , check "words" [] "Rent" (Just (Spreadsheet.Formula.Words "Rent"))
        , check "references, either case" [ "2", "3" ] "=a1*A2" (number 6)
        , check "a blank cell is 0" [] "=A5+1" (number 1)
        , check "SUM skips words" [ "1", "x", "", "4" ] "=SUM(A1:A4)" (number 5)
        , check "AVERAGE" [ "1", "2", "6" ] "=average(A1:A3)" (number 3)
        , check "MIN, MAX and a range backwards" [ "1", "2", "6" ] "=MAX(A3:A1)-MIN(A1, A2, 0)" (number 6)
        , check "COUNT" [ "1", "x", "3" ] "=COUNT(A1:A3)" (number 2)
        , check "IF takes one branch" [ "7" ] "=IF(A1>5, A1, 1/0)" (number 7)
        , check "ROUND" [] "=ROUND(2/3, 2)" (number 0.67)
        , check "divide by zero" [] "=1/0" (failed Spreadsheet.Formula.DivideByZero)
        , check "text in arithmetic" [ "x" ] "=A1+1" (failed (Spreadsheet.Formula.NotANumber "A1"))
        , check "its own cell" [] "=B1+1" (failed Spreadsheet.Formula.Circular)
        , check "a loop through another cell" [ "=B1" ] "=A1" (failed Spreadsheet.Formula.Circular)
        , check "an error in a used cell" [ "=1/0" ] "=A1" (failed (Spreadsheet.Formula.ErrorIn "A1"))
        , check "off the sheet" [] "=Z1" (failed (Spreadsheet.Formula.NoSuchCell "Z1"))
        , check "unknown function" [] "=FOO(1)" (failed (Spreadsheet.Formula.UnknownFunction "FOO"))
        , check "a range on its own" [] "=A1:A2" (failed Spreadsheet.Formula.RangeAlone)
        , Test.test "a pasted formula names cells further along"
            (\_ ->
                Expect.equal
                    "=SUM(B3:B4)+B3*2.5"
                    (Spreadsheet.Formula.moved 1 2 "=SUM(a1:A2)+A1*2.5")
            )
        , Test.test "a name that would leave the sheet, and words, stay"
            (\_ ->
                Expect.equal
                    [ "=A1+B1", "A1" ]
                    [ Spreadsheet.Formula.moved -1 0 "=A1+C1", Spreadsheet.Formula.moved 1 1 "A1" ]
            )
        , Test.test "which formulas wait for a cell's name"
            (\_ ->
                Expect.equal
                    [ True, True, True, False, False, False ]
                    (List.map Spreadsheet.Formula.wantsCell [ "=", "=A1+ ", "=SUM(A1:", "=A1", "a+", "=2)" ])
            )
        , Test.test "open brackets are closed, in formulas only"
            (\_ ->
                Expect.equal
                    [ "=SUM(A1:A2)", "=((1))", "=1)", "see (below" ]
                    (List.map Spreadsheet.Formula.closeBrackets [ "=SUM(A1:A2", "=((1", "=1)", "see (below" ])
            )
        , Test.test "unfinished formulas are syntax errors"
            (\_ ->
                Expect.equal
                    (List.repeat 6 (Just True))
                    (List.map
                        (\formula -> Maybe.map isSyntaxError (b1 [] formula))
                        [ "=", "=1+", "=(1", "=1 2", "=SUM(1", "=1$" ]
                    )
            )
        , Test.test "a long doubling chain is quick"
            (\_ ->
                Expect.equal (number (2 ^ 39))
                    (Dict.get (Spreadsheet.Formula.indexOf 0 39)
                        (Spreadsheet.Formula.evaluate
                            (Dict.fromList (( 0, "1" ) :: List.map doubles (List.range 1 39)))
                        )
                    )
            )
        ]


isSyntaxError : Spreadsheet.Formula.Value -> Bool
isSyntaxError value =
    case value of
        Spreadsheet.Formula.Failed (Spreadsheet.Formula.NotUnderstood _) ->
            True

        _ ->
            False


{-| A cell in column A holding twice the one above it, added up.
-}
doubles : Int -> ( Int, String )
doubles row =
    let
        above : String
        above =
            Spreadsheet.Formula.name (Spreadsheet.Formula.indexOf 0 (row - 1))
    in
    ( Spreadsheet.Formula.indexOf 0 row, "=" ++ above ++ "+" ++ above )
