module Spreadsheet.Formula exposing (Error(..), Value(..), closeBrackets, columnName, columns, evaluate, indexOf, message, moved, name, rows, shortCode, wantsCell)

{-| Works out what every cell of a sheet shows. A cell's text is a formula if it starts with
"=", otherwise a number if it reads as one, otherwise words.

    =1+2*3     =A1/(B2-4)     =SUM(A1:A10)     =IF(A1>5, A1, 0)

A cell is its index: `row * columns + column`.

-}

import Dict exposing (Dict)
import Set exposing (Set)


columns : Int
columns =
    8


rows : Int
rows =
    40


columnName : Int -> String
columnName column =
    String.fromChar (Char.fromCode (Char.toCode 'A' + column))


{-| A cell's name, like "B3".
-}
name : Int -> String
name index =
    columnName (modBy columns index) ++ String.fromInt (index // columns + 1)


indexOf : Int -> Int -> Int
indexOf column row =
    row * columns + column


{-| Whether what is typed so far is a formula that goes on with a cell's name, as after
"=" or "+" or "(".
-}
wantsCell : String -> Bool
wantsCell text =
    String.startsWith "=" text
        && List.any
            (\end -> String.endsWith end (String.trimRight text))
            [ "=", "+", "-", "*", "/", "^", "(", ",", ":", "<", ">" ]


{-| A formula with the brackets left open at its end closed.
-}
closeBrackets : String -> String
closeBrackets text =
    let
        count : String -> Int
        count bracket =
            List.length (String.indexes bracket text)
    in
    if String.startsWith "=" text then
        text ++ String.repeat (count "(" - count ")") ")"

    else
        text


type Value
    = Blank
    | Number Float
    | Words String
    | Failed Error


type Error
    = Circular
    | DivideByZero
    | NotUnderstood String
    | NotANumber String
    | ErrorIn String
    | UnknownFunction String
    | NoSuchCell String
    | WrongArguments String
    | RangeAlone
    | TooBig


{-| What the cell itself shows when it has an error.
-}
shortCode : Error -> String
shortCode error =
    case error of
        Circular ->
            "#LOOP"

        DivideByZero ->
            "#DIV/0"

        NotUnderstood _ ->
            "#SYNTAX"

        NotANumber _ ->
            "#TEXT"

        ErrorIn _ ->
            "#ERROR"

        UnknownFunction _ ->
            "#NAME"

        NoSuchCell _ ->
            "#REF"

        WrongArguments _ ->
            "#ARGS"

        RangeAlone ->
            "#RANGE"

        TooBig ->
            "#NUM"


{-| What is wrong, in words.
-}
message : Error -> String
message error =
    case error of
        Circular ->
            "Circular reference: this formula depends on its own cell"

        DivideByZero ->
            "Divided by zero (or nothing to average)"

        NotUnderstood why ->
            "Can't read the formula: " ++ why

        NotANumber cell ->
            cell ++ " holds text, so it can't be calculated with"

        ErrorIn cell ->
            "Uses " ++ cell ++ ", which has an error"

        UnknownFunction function ->
            "There is no function called "
                ++ function
                ++ " (there is SUM, AVERAGE, MIN, MAX, COUNT, IF, ROUND, ABS, SQRT)"

        NoSuchCell cell ->
            cell ++ " is outside the sheet, which goes from A1 to " ++ name (columns * rows - 1)

        WrongArguments usage ->
            "Write it like " ++ usage

        RangeAlone ->
            "A range like A1:A5 only works inside a function, like SUM(A1:A5)"

        TooBig ->
            "The result isn't a number that can be shown"


{-| The value of every cell that has text in it.
-}
evaluate : Dict Int String -> Dict Int Value
evaluate cells =
    Dict.foldl
        (\index _ done -> Tuple.second (valueOf cells (Dict.size cells + 1) Set.empty index done))
        Dict.empty
        cells


{-| A cell's value. `visiting` are the cells being worked out that led here, and `done` the
values already known, so each cell is worked out once.
-}
valueOf : Dict Int String -> Int -> Set Int -> Int -> Dict Int Value -> ( Value, Dict Int Value )
valueOf cells stepsLeft visiting index done =
    case Dict.get index done of
        Just value ->
            ( value, done )

        Nothing ->
            if stepsLeft <= 0 || Set.member index visiting then
                ( Failed Circular, done )

            else
                let
                    source : String
                    source =
                        Dict.get index cells |> Maybe.withDefault "" |> String.trim

                    ( value2, done2 ) =
                        if source == "" then
                            ( Blank, done )

                        else if String.startsWith "=" source then
                            case parse (String.dropLeft 1 source) of
                                Ok expression ->
                                    case calculate cells (stepsLeft - 1) (Set.insert index visiting) expression done of
                                        ( Ok number, after ) ->
                                            if isNaN number || isInfinite number then
                                                ( Failed TooBig, after )

                                            else
                                                ( Number number, after )

                                        ( Err error, after ) ->
                                            ( Failed error, after )

                                Err error ->
                                    ( Failed error, done )

                        else
                            case String.toFloat source of
                                Just number ->
                                    if isNaN number || isInfinite number then
                                        ( Words source, done )

                                    else
                                        ( Number number, done )

                                Nothing ->
                                    ( Words source, done )
                in
                ( value2, Dict.insert index value2 done2 )



-- COPYING


{-| A formula's text as pasted `right` columns and `down` rows from where it was copied: the
cells it names move along, so "=A1+A2" one column on is "=B1+B2". A name that would leave the
sheet stays as it is. Text that isn't a formula is unchanged.
-}
moved : Int -> Int -> String -> String
moved right down source =
    if String.startsWith "=" (String.trim source) then
        String.fromList (movedHelp (String.length source) right down (String.toList source) [])

    else
        source


movedHelp : Int -> Int -> Int -> List Char -> List Char -> List Char
movedHelp stepsLeft right down chars done =
    if stepsLeft <= 0 then
        List.reverse done

    else
        case chars of
            [] ->
                List.reverse done

            char :: rest ->
                if Char.isAlphaNum char || char == '.' then
                    let
                        ( word, after ) =
                            takeWhile (\c -> Char.isAlphaNum c || c == '.') chars []
                    in
                    movedHelp
                        (stepsLeft - 1)
                        right
                        down
                        after
                        (List.foldl (::) done (String.toList (movedWord right down word)))

                else
                    movedHelp (stepsLeft - 1) right down rest (char :: done)


movedWord : Int -> Int -> String -> String
movedWord right down word =
    case cellCalled (String.toUpper word) of
        Ok index ->
            let
                column : Int
                column =
                    modBy columns index + right

                row : Int
                row =
                    index // columns + down
            in
            if column >= 0 && column < columns && row >= 0 && row < rows then
                name (indexOf column row)

            else
                word

        Err _ ->
            word



-- CALCULATING


type Expression
    = Literal Float
    | Reference Int
    | Range Int Int
    | Negate Expression
    | Binary Operator Expression Expression
    | Call String (List Expression)


type Operator
    = Add
    | Subtract
    | Multiply
    | Divide
    | Power
    | Equal
    | NotEqual
    | Less
    | LessOrEqual
    | Greater
    | GreaterOrEqual


type alias Calculation a =
    Dict Int Value -> ( Result Error a, Dict Int Value )


calculate : Dict Int String -> Int -> Set Int -> Expression -> Calculation Float
calculate cells stepsLeft visiting expression done =
    case expression of
        Literal number ->
            ( Ok number, done )

        Reference index ->
            case valueOf cells stepsLeft visiting index done of
                ( Blank, after ) ->
                    ( Ok 0, after )

                ( Number number, after ) ->
                    ( Ok number, after )

                ( Words _, after ) ->
                    ( Err (NotANumber (name index)), after )

                ( Failed error, after ) ->
                    ( Err (errorFrom index error), after )

        Range _ _ ->
            ( Err RangeAlone, done )

        Negate inner ->
            andThen (\number -> succeed (negate number)) (calculate cells stepsLeft visiting inner) done

        Binary operator left right ->
            andThen
                (\a -> andThen (\b -> succeedResult (apply operator a b)) (calculate cells stepsLeft visiting right))
                (calculate cells stepsLeft visiting left)
                done

        Call function arguments ->
            call cells stepsLeft visiting function arguments done


{-| A loop stays a loop in every cell that uses it; any other error says where it came from.
-}
errorFrom : Int -> Error -> Error
errorFrom index error =
    case error of
        Circular ->
            Circular

        DivideByZero ->
            ErrorIn (name index)

        NotUnderstood _ ->
            ErrorIn (name index)

        NotANumber _ ->
            ErrorIn (name index)

        ErrorIn _ ->
            ErrorIn (name index)

        UnknownFunction _ ->
            ErrorIn (name index)

        NoSuchCell _ ->
            ErrorIn (name index)

        WrongArguments _ ->
            ErrorIn (name index)

        RangeAlone ->
            ErrorIn (name index)

        TooBig ->
            ErrorIn (name index)


apply : Operator -> Float -> Float -> Result Error Float
apply operator a b =
    let
        truth : Bool -> Result Error Float
        truth condition =
            Ok
                (if condition then
                    1

                 else
                    0
                )
    in
    case operator of
        Add ->
            Ok (a + b)

        Subtract ->
            Ok (a - b)

        Multiply ->
            Ok (a * b)

        Divide ->
            if b == 0 then
                Err DivideByZero

            else
                Ok (a / b)

        Power ->
            Ok (a ^ b)

        Equal ->
            truth (a == b)

        NotEqual ->
            truth (a /= b)

        Less ->
            truth (a < b)

        LessOrEqual ->
            truth (a <= b)

        Greater ->
            truth (a > b)

        GreaterOrEqual ->
            truth (a >= b)


call : Dict Int String -> Int -> Set Int -> String -> List Expression -> Calculation Float
call cells stepsLeft visiting function arguments done =
    let
        overNumbers : (List Float -> Result Error Float) -> ( Result Error Float, Dict Int Value )
        overNumbers combine =
            andThen (\numbers -> succeedResult (combine numbers)) (gather cells stepsLeft visiting arguments) done

        ofOne : String -> (Float -> Float) -> ( Result Error Float, Dict Int Value )
        ofOne usage change =
            case arguments of
                [ one ] ->
                    andThen (\number -> succeed (change number)) (calculate cells stepsLeft visiting one) done

                _ ->
                    ( Err (WrongArguments usage), done )
    in
    case function of
        "SUM" ->
            overNumbers (\numbers -> Ok (List.sum numbers))

        "AVERAGE" ->
            overNumbers
                (\numbers ->
                    if List.isEmpty numbers then
                        Err DivideByZero

                    else
                        Ok (List.sum numbers / toFloat (List.length numbers))
                )

        "MIN" ->
            overNumbers (\numbers -> Ok (Maybe.withDefault 0 (List.minimum numbers)))

        "MAX" ->
            overNumbers (\numbers -> Ok (Maybe.withDefault 0 (List.maximum numbers)))

        "COUNT" ->
            overNumbers (\numbers -> Ok (toFloat (List.length numbers)))

        "ABS" ->
            ofOne "ABS(A1)" abs

        "SQRT" ->
            ofOne "SQRT(A1)" sqrt

        "ROUND" ->
            case arguments of
                [ one ] ->
                    andThen (\number -> succeed (roundTo 0 number)) (calculate cells stepsLeft visiting one) done

                [ one, places ] ->
                    andThen
                        (\number ->
                            andThen
                                (\digits -> succeed (roundTo (round digits) number))
                                (calculate cells stepsLeft visiting places)
                        )
                        (calculate cells stepsLeft visiting one)
                        done

                _ ->
                    ( Err (WrongArguments "ROUND(A1, 2)"), done )

        "IF" ->
            case arguments of
                [ condition, yes, no ] ->
                    andThen
                        (\number ->
                            calculate cells
                                stepsLeft
                                visiting
                                (if number == 0 then
                                    no

                                 else
                                    yes
                                )
                        )
                        (calculate cells stepsLeft visiting condition)
                        done

                _ ->
                    ( Err (WrongArguments "IF(A1>0, B1, C1)"), done )

        _ ->
            ( Err (UnknownFunction function), done )


roundTo : Int -> Float -> Float
roundTo places number =
    let
        scale : Float
        scale =
            10 ^ toFloat (clamp -12 12 places)

        scaled : Float
        scaled =
            number * scale
    in
    -- From 2^52 up a Float has no fraction left, and `round` may not hold it.
    if abs scaled >= 4503599627370496 then
        number

    else
        toFloat (round scaled) / scale


{-| The numbers a function's arguments stand for. In ranges and single references, blank
cells and words are left out.
-}
gather : Dict Int String -> Int -> Set Int -> List Expression -> Calculation (List Float)
gather cells stepsLeft visiting arguments done =
    case arguments of
        [] ->
            ( Ok [], done )

        first :: rest ->
            let
                numbersOfFirst : Calculation (List Float)
                numbersOfFirst =
                    case first of
                        Range from to ->
                            gatherCells cells stepsLeft visiting (cellsBetween from to)

                        Reference index ->
                            gatherCells cells stepsLeft visiting [ index ]

                        Literal _ ->
                            single

                        Negate _ ->
                            single

                        Binary _ _ _ ->
                            single

                        Call _ _ ->
                            single

                single : Calculation (List Float)
                single before =
                    andThen (\number -> succeed [ number ]) (calculate cells stepsLeft visiting first) before
            in
            andThen
                (\numbers -> andThen (\others -> succeed (numbers ++ others)) (gather cells stepsLeft visiting rest))
                numbersOfFirst
                done


gatherCells : Dict Int String -> Int -> Set Int -> List Int -> Calculation (List Float)
gatherCells cells stepsLeft visiting indexes done =
    let
        step : Int -> ( Result Error (List Float), Dict Int Value ) -> ( Result Error (List Float), Dict Int Value )
        step index ( result, before ) =
            case result of
                Err _ ->
                    ( result, before )

                Ok numbers ->
                    case valueOf cells stepsLeft visiting index before of
                        ( Blank, after ) ->
                            ( result, after )

                        ( Words _, after ) ->
                            ( result, after )

                        ( Number number, after ) ->
                            ( Ok (number :: numbers), after )

                        ( Failed error, after ) ->
                            ( Err (errorFrom index error), after )
    in
    List.foldl step ( Ok [], done ) indexes


{-| The cells of the rectangle with these two corners.
-}
cellsBetween : Int -> Int -> List Int
cellsBetween from to =
    let
        span : Int -> Int -> List Int
        span a b =
            List.range (min a b) (max a b)
    in
    List.concatMap
        (\row -> List.map (\column -> indexOf column row) (span (modBy columns from) (modBy columns to)))
        (span (from // columns) (to // columns))


succeed : a -> Calculation a
succeed value done =
    ( Ok value, done )


succeedResult : Result Error a -> Calculation a
succeedResult result done =
    ( result, done )


andThen : (a -> Calculation b) -> Calculation a -> Calculation b
andThen next first done =
    case first done of
        ( Ok value, after ) ->
            next value after

        ( Err error, after ) ->
            ( Err error, after )



-- READING FORMULAS


type Token
    = NumberToken Float
    | WordToken String
    | Symbol String


parse : String -> Result Error Expression
parse source =
    let
        chars : List Char
        chars =
            String.toList (String.toUpper source)
    in
    tokens (List.length chars) chars []
        |> Result.andThen
            (\list ->
                comparison maxDepth list
                    |> Result.andThen
                        (\( expression, rest ) ->
                            case rest of
                                [] ->
                                    Ok expression

                                token :: _ ->
                                    Err (NotUnderstood ("didn't expect " ++ tokenText token))
                        )
            )


tokenText : Token -> String
tokenText token =
    case token of
        NumberToken _ ->
            "a number there"

        WordToken word ->
            word

        Symbol symbol ->
            "\"" ++ symbol ++ "\""


isNumberChar : Char -> Bool
isNumberChar char =
    Char.isDigit char || char == '.'


tokens : Int -> List Char -> List Token -> Result Error (List Token)
tokens stepsLeft chars soFar =
    if stepsLeft <= 0 then
        Ok (List.reverse soFar)

    else
        case chars of
            [] ->
                Ok (List.reverse soFar)

            ' ' :: rest ->
                tokens (stepsLeft - 1) rest soFar

            '<' :: '=' :: rest ->
                tokens (stepsLeft - 1) rest (Symbol "<=" :: soFar)

            '>' :: '=' :: rest ->
                tokens (stepsLeft - 1) rest (Symbol ">=" :: soFar)

            '<' :: '>' :: rest ->
                tokens (stepsLeft - 1) rest (Symbol "<>" :: soFar)

            char :: rest ->
                if isNumberChar char then
                    let
                        ( word, after ) =
                            takeWhile isNumberChar chars []
                    in
                    case String.toFloat word of
                        Just number ->
                            tokens (stepsLeft - 1) after (NumberToken number :: soFar)

                        Nothing ->
                            Err (NotUnderstood (word ++ " isn't a number"))

                else if Char.isAlpha char then
                    let
                        ( word, after ) =
                            takeWhile Char.isAlphaNum chars []
                    in
                    tokens (stepsLeft - 1) after (WordToken word :: soFar)

                else if String.contains (String.fromChar char) "+-*/^():,=<>" then
                    tokens (stepsLeft - 1) rest (Symbol (String.fromChar char) :: soFar)

                else
                    Err (NotUnderstood ("didn't expect \"" ++ String.fromChar char ++ "\""))


takeWhile : (Char -> Bool) -> List Char -> List Char -> ( String, List Char )
takeWhile keep chars taken =
    case chars of
        char :: rest ->
            if keep char then
                takeWhile keep rest (char :: taken)

            else
                ( String.fromList (List.reverse taken), chars )

        [] ->
            ( String.fromList (List.reverse taken), [] )


type alias Parsed =
    Result Error ( Expression, List Token )


{-| The most brackets, signs and calls inside one another.
-}
maxDepth : Int
maxDepth =
    100


comparison : Int -> List Token -> Parsed
comparison depthLeft list =
    if depthLeft <= 0 then
        Err (NotUnderstood "too many brackets")

    else
        level
            [ ( "=", Equal )
            , ( "<>", NotEqual )
            , ( "<", Less )
            , ( "<=", LessOrEqual )
            , ( ">", Greater )
            , ( ">=", GreaterOrEqual )
            ]
            (level
                [ ( "+", Add ), ( "-", Subtract ) ]
                (level [ ( "*", Multiply ), ( "/", Divide ) ] (level [ ( "^", Power ) ] (unary (depthLeft - 1))))
            )
            list


{-| Operands read by `operand`, joined by these operators, from the left.
-}
level : List ( String, Operator ) -> (List Token -> Parsed) -> List Token -> Parsed
level operators operand list =
    operand list |> Result.andThen (\( first, rest ) -> levelHelp (List.length rest) operators operand first rest)


levelHelp : Int -> List ( String, Operator ) -> (List Token -> Parsed) -> Expression -> List Token -> Parsed
levelHelp stepsLeft operators operand left list =
    if stepsLeft <= 0 then
        Ok ( left, list )

    else
        case list of
            (Symbol symbol) :: rest ->
                case List.filter (\( text, _ ) -> text == symbol) operators of
                    ( _, operator ) :: _ ->
                        operand rest
                            |> Result.andThen
                                (\( right, after ) ->
                                    levelHelp (stepsLeft - 1) operators operand (Binary operator left right) after
                                )

                    [] ->
                        Ok ( left, list )

            _ ->
                Ok ( left, list )


unary : Int -> List Token -> Parsed
unary depthLeft list =
    case list of
        (Symbol "-") :: rest ->
            if depthLeft <= 0 then
                Err (NotUnderstood "too many signs")

            else
                Result.map (\( inner, after ) -> ( Negate inner, after )) (unary (depthLeft - 1) rest)

        (Symbol "+") :: rest ->
            if depthLeft <= 0 then
                Err (NotUnderstood "too many signs")

            else
                unary (depthLeft - 1) rest

        _ ->
            primary depthLeft list


primary : Int -> List Token -> Parsed
primary depthLeft list =
    case list of
        (NumberToken number) :: rest ->
            Ok ( Literal number, rest )

        (WordToken function) :: (Symbol "(") :: rest ->
            callArguments (List.length rest + 1) depthLeft function [] rest

        (WordToken from) :: (Symbol ":") :: (WordToken to) :: rest ->
            Result.map2 (\a b -> ( Range a b, rest )) (cellCalled from) (cellCalled to)

        (WordToken word) :: rest ->
            Result.map (\index -> ( Reference index, rest )) (cellCalled word)

        (Symbol "(") :: rest ->
            comparison depthLeft rest
                |> Result.andThen
                    (\( inner, after ) ->
                        case after of
                            (Symbol ")") :: afterBracket ->
                                Ok ( inner, afterBracket )

                            _ ->
                                Err (NotUnderstood "a \")\" is missing")
                    )

        token :: _ ->
            Err (NotUnderstood ("didn't expect " ++ tokenText token))

        [] ->
            Err (NotUnderstood "it ends too soon")


callArguments : Int -> Int -> String -> List Expression -> List Token -> Parsed
callArguments stepsLeft depthLeft function arguments list =
    if stepsLeft <= 0 then
        Err (NotUnderstood "it has too many arguments")

    else
        case list of
            (Symbol ")") :: rest ->
                Ok ( Call function (List.reverse arguments), rest )

            _ ->
                comparison depthLeft list
                    |> Result.andThen
                        (\( argument, after ) ->
                            case after of
                                (Symbol ",") :: rest ->
                                    callArguments (stepsLeft - 1) depthLeft function (argument :: arguments) rest

                                (Symbol ")") :: rest ->
                                    Ok ( Call function (List.reverse (argument :: arguments)), rest )

                                _ ->
                                    Err (NotUnderstood "a \")\" is missing")
                        )


{-| The index of the cell a word like "B3" names.
-}
cellCalled : String -> Result Error Int
cellCalled word =
    case String.uncons word of
        Just ( letter, digits ) ->
            if digits /= "" && String.all Char.isDigit digits then
                let
                    column : Int
                    column =
                        Char.toCode letter - Char.toCode 'A'
                in
                case String.toInt digits of
                    Just row ->
                        if column >= 0 && column < columns && row >= 1 && row <= rows then
                            Ok (indexOf column (row - 1))

                        else
                            Err (NoSuchCell word)

                    Nothing ->
                        Err (NoSuchCell word)

            else
                Err (NotUnderstood ("there is no cell or function " ++ word))

        Nothing ->
            Err (NotUnderstood "it ends too soon")
