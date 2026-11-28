module Extra.Levenshtein exposing (distance)

{-| The edit distance eco's suggestions sort by, worked out the way the
`dasch/levenshtein` package eco uses does, so that "These names seem close" lists
the same names in the same order as eco does. That package doesn't always take
the smallest of the three ways into a cell (see `cell`), so it can be more than
the fewest edits: 2 for "a" and "xa".
-}

import Array exposing (Array)


distance : String -> String -> Int
distance a b =
    if a == b then
        0

    else
        let
            bChars : Array Char
            bChars =
                Array.fromList (String.toList b)

            firstRow : Array Int
            firstRow =
                Array.initialize (Array.length bChars + 1) identity
        in
        String.toList a
            |> List.foldl (\aChar ( i, above ) -> ( i + 1, nextRow bChars aChar i above )) ( 1, firstRow )
            |> Tuple.second
            |> Array.get (Array.length bChars)
            |> Maybe.withDefault 0


{-| Row `i` (for `a`'s `i`th character, `aChar`) from row `i - 1`, `above`.
-}
nextRow : Array Char -> Char -> Int -> Array Int -> Array Int
nextRow bChars aChar i above =
    Array.foldl
        (\bChar ( j, row ) ->
            let
                value : Int
                value =
                    cell (aChar /= bChar)
                        (Maybe.withDefault 0 (Array.get j above))
                        (Maybe.withDefault 0 (Array.get (j - 1) row))
                        (Maybe.withDefault 0 (Array.get (j - 1) above))
            in
            ( j + 1, Array.push value row )
        )
        ( 1, Array.fromList [ i ] )
        bChars
        |> Tuple.second


{-| A cell from the one above (`up`), the one to the left (`left`) and the one
diagonally before (`diagonal`), as dasch/levenshtein does it.
-}
cell : Bool -> Int -> Int -> Int -> Int
cell differ up left diagonal =
    if diagonal < up then
        if diagonal < left then
            if differ then
                diagonal + 1

            else
                diagonal

        else
            left + 1

    else if up > left then
        left + 1

    else
        up + 1
