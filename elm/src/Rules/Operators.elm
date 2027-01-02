module Rules.Operators exposing (rule)

{-| Reports `<|`, `<<` and `>>`, and operators given only one argument whose order matters, such as
`(-) 1`, which takes away from 1 and doesn't take 1 away. The fix for `<|` is a call.
-}

import Rules.Ast
import Rules.Local


rule : Rules.Local.LocalRule ()
rule =
    Rules.Local.inExpressions "Operators" change


change :
    Rules.Ast.Expr Rules.Ast.Region ()
    -> Maybe { region : Rules.Ast.Region, message : String, details : List String, new : Maybe Rules.Ast.NewExpr }
change (Rules.Ast.Expr data) =
    case data.node of
        Rules.Ast.Operators _ first rest ->
            case List.filter (\{ operator } -> isForbidden operator) rest of
                part :: _ ->
                    Just
                        { region = part.region
                        , message = "`" ++ part.operator ++ "` isn't used in Elm OS"
                        , details = [ insteadOf part.operator ]
                        , new =
                            if part.operator == "<|" then
                                Just (toCalls data.region first rest)

                            else
                                Nothing
                        }

                [] ->
                    Nothing

        Rules.Ast.OperatorFunction operator ->
            if isForbidden operator then
                Just
                    { region = data.region
                    , message = "`" ++ operator ++ "` isn't used in Elm OS"
                    , details = [ insteadOf operator ]
                    , new = Nothing
                    }

            else
                Nothing

        Rules.Ast.Call _ (Rules.Ast.Expr function) [ _ ] ->
            case function.node of
                Rules.Ast.OperatorFunction operator ->
                    if List.member operator [ "-", "/", "//", "^", "<", ">", "<=", ">=", "++", "|>" ] then
                        Just
                            { region = function.region
                            , message = "`(" ++ operator ++ ")` with one argument is easy to read the wrong way round"
                            , details =
                                [ "The argument goes on its left. Write a function: `\\a -> a "
                                    ++ operator
                                    ++ " b`."
                                ]
                            , new = Nothing
                            }

                    else
                        Nothing

                _ ->
                    Nothing

        _ ->
            Nothing


isForbidden : String -> Bool
isForbidden operator =
    List.member operator [ "<|", "<<", ">>" ]


insteadOf : String -> String
insteadOf operator =
    if operator == "<|" then
        "Put the argument in parentheses, or use `|>`."

    else
        "Write a function with an argument: `\\a -> ...`."


{-| `f a <| g <| x` as `f a (g x)`. Nothing binds less than `<|`.
-}
toCalls :
    Rules.Ast.Region
    -> Rules.Ast.Expr Rules.Ast.Region ()
    -> List { region : Rules.Ast.Region, operator : String, right : Rules.Ast.Expr Rules.Ast.Region () }
    -> Rules.Ast.NewExpr
toCalls region first rest =
    let
        layout : Rules.Ast.CallLayout
        layout =
            if region.start.row == region.end.row then
                Rules.Ast.AllOnOneLine

            else
                Rules.Ast.AllBelow

        -- The parts between the `<|`s, each with its first operand and the operators after it.
        ( firstPart, otherParts ) =
            List.foldr
                (\{ operator, right } ( operators, parts ) ->
                    if operator == "<|" then
                        ( [], Rules.Ast.operators Rules.Ast.OneLine (Rules.Ast.uncheck right) operators :: parts )

                    else
                        ( ( operator, Rules.Ast.uncheck right ) :: operators, parts )
                )
                ( [], [] )
                rest
                |> Tuple.mapFirst (Rules.Ast.operators Rules.Ast.OneLine (Rules.Ast.uncheck first))

        apply : Rules.Ast.NewExpr -> Rules.Ast.NewExpr -> Rules.Ast.NewExpr
        apply ((Rules.Ast.Expr function) as whole) argument =
            case function.node of
                Rules.Ast.Call _ inner arguments ->
                    Rules.Ast.new (Rules.Ast.Call layout inner (arguments ++ [ argument ]))

                _ ->
                    Rules.Ast.new (Rules.Ast.Call layout whole [ argument ])
    in
    case List.reverse (firstPart :: otherParts) of
        last :: before ->
            List.foldl apply last before

        [] ->
            firstPart
