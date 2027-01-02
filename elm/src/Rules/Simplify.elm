module Rules.Simplify exposing (rule)

{-| Reports code that can be written shorter and does the same, and fixes it: `if a then True
else False`, `List.concat (List.map f a)`, `a ++ []`... These are the ones that came up in Elm OS's
code or are likely to. To add one, see `call` (for functions), `operator` and `other`.

It looks at the code as written, so a function is told by its name (`List.map`), and works for
`a |> List.map f` as for `List.map f a`.

-}

import Rules.Ast
import Rules.Local


type alias Expr =
    Rules.Ast.Expr Rules.Ast.Region ()


{-| What is wrong, and what to write in its place.
-}
type alias Change =
    { message : String, new : Rules.Ast.NewExpr }


rule : Rules.Local.LocalRule ()
rule =
    Rules.Local.inExpressions "Simplify"
        (\((Rules.Ast.Expr { region, node }) as expr) ->
            case node of
                Rules.Ast.Operators layout _ _ ->
                    toTree expr
                        |> Maybe.andThen (inTree layout)
                        |> Maybe.map
                            (\found ->
                                { region = found.region
                                , message = found.message
                                , details = []
                                , new = Just (fromTree layout found.new)
                                }
                            )

                _ ->
                    (case toCall expr of
                        Just { name, arguments } ->
                            call (applied region) name arguments

                        Nothing ->
                            other node
                    )
                        |> Maybe.map
                            (\{ message, new } -> { region = region, message = message, details = [], new = Just new })
        )



-- FUNCTIONS


{-| A function's name and all it is given, last what comes before the `|>`.
-}
type alias Call =
    { name : String, arguments : List Expr }


toCall : Expr -> Maybe Call
toCall ((Rules.Ast.Expr { node }) as expr) =
    case node of
        Rules.Ast.Call _ (Rules.Ast.Expr function) arguments ->
            case function.node of
                Rules.Ast.Name reference ->
                    Just { name = fullName reference, arguments = arguments }

                _ ->
                    Nothing

        Rules.Ast.Operators layout _ _ ->
            case toTree expr of
                Just (Both { operator, left, right }) ->
                    if operator == "|>" then
                        piped layout left right

                    else
                        Nothing

                _ ->
                    Nothing

        _ ->
            Nothing


{-| `left |> right`
-}
piped : Rules.Ast.Layout -> Tree Rules.Ast.Region -> Tree Rules.Ast.Region -> Maybe Call
piped layout left right =
    case right of
        One (Rules.Ast.Expr { node }) ->
            case node of
                Rules.Ast.Name reference ->
                    Just { name = fullName reference, arguments = [ treeExpr layout left ] }

                Rules.Ast.Call _ (Rules.Ast.Expr function) arguments ->
                    case function.node of
                        Rules.Ast.Name reference ->
                            Just { name = fullName reference, arguments = arguments ++ [ treeExpr layout left ] }

                        _ ->
                            Nothing

                _ ->
                    Nothing

        Both _ ->
            Nothing


fullName : Rules.Ast.Reference -> String
fullName { qualifier, name } =
    if qualifier == "" || qualifier == "Basics" then
        name

    else
        qualifier ++ "." ++ name


{-| How to write a new call: the function's module and name, its arguments but the last, and that.
-}
type alias Apply =
    String -> String -> List Expr -> Expr -> Rules.Ast.NewExpr


{-| `f a b`
-}
applied : Rules.Ast.Region -> Apply
applied region qualifier name arguments last =
    Rules.Ast.new
        (Rules.Ast.Call
            (if region.start.row == region.end.row then
                Rules.Ast.AllOnOneLine

             else
                Rules.Ast.AllBelow
            )
            (Rules.Ast.value qualifier name)
            (List.map Rules.Ast.uncheck (arguments ++ [ last ]))
        )


{-| `b |> f a`
-}
pipedInto : Rules.Ast.Layout -> Apply
pipedInto layout qualifier name arguments last =
    Rules.Ast.operators layout
        (Rules.Ast.uncheck last)
        [ ( "|>"
          , case arguments of
                [] ->
                    Rules.Ast.value qualifier name

                _ ->
                    Rules.Ast.call (Rules.Ast.value qualifier name) (List.map Rules.Ast.uncheck arguments)
          )
        ]


call : Apply -> String -> List Expr -> Maybe Change
call apply name arguments =
    case ( name, arguments ) of
        ( "identity", [ a ] ) ->
            same "`identity` changes nothing" a

        ( "not", [ a ] ) ->
            inNot a

        ( "List.map", [ function, list ] ) ->
            if isName "identity" function then
                same "`List.map identity` changes nothing" list

            else if isEmptyList list then
                same "This is always `[]`" list

            else
                Nothing

        ( "List.filterMap", [ function, list ] ) ->
            case ( isName "identity" function, toCall list ) of
                ( True, Just inner ) ->
                    case ( inner.name, inner.arguments ) of
                        ( "List.map", [ toMaybe, items ] ) ->
                            Just
                                { message = "`List.map` and `List.filterMap identity` are one `List.filterMap`"
                                , new = apply "List" "filterMap" [ toMaybe ] items
                                }

                        _ ->
                            Nothing

                _ ->
                    Nothing

        ( "List.concat", [ lists ] ) ->
            case ( listItems lists, toCall lists ) of
                ( Just [ only ], _ ) ->
                    same "This is only the list inside" only

                ( _, Just inner ) ->
                    case ( inner.name, inner.arguments ) of
                        ( "List.map", [ toList, items ] ) ->
                            Just
                                { message = "`List.map` and `List.concat` are `List.concatMap`"
                                , new = apply "List" "concatMap" [ toList ] items
                                }

                        _ ->
                            Nothing

                _ ->
                    Nothing

        ( "List.concatMap", [ function, list ] ) ->
            if isName "identity" function then
                Just { message = "`List.concatMap identity` is `List.concat`", new = apply "List" "concat" [] list }

            else
                Nothing

        ( "List.head", [ list ] ) ->
            case Maybe.map (\inner -> ( inner.name, inner.arguments )) (toCall list) of
                Just ( "List.map", [ function, items ] ) ->
                    Just
                        { message = "This changes every item to take one: write `Maybe.map` after `List.head`"
                        , new =
                            Rules.Ast.operators Rules.Ast.OneLine
                                (Rules.Ast.call (Rules.Ast.value "List" "head") [ Rules.Ast.uncheck items ])
                                [ ( "|>"
                                  , Rules.Ast.call (Rules.Ast.value "Maybe" "map") [ Rules.Ast.uncheck function ]
                                  )
                                ]
                        }

                _ ->
                    Nothing

        ( "List.reverse", [ list ] ) ->
            case Maybe.map (\inner -> ( inner.name, inner.arguments )) (toCall list) of
                Just ( "List.reverse", [ items ] ) ->
                    same "Reversed twice, this is the list itself" items

                _ ->
                    Nothing

        ( "List.foldl", [ function, start, list ] ) ->
            if isOperator "::" function && isEmptyList start then
                Just { message = "This is `List.reverse`", new = apply "List" "reverse" [] list }

            else
                inFold apply "foldr" function start list

        ( "List.foldr", [ function, start, list ] ) ->
            inFold apply "foldl" function start list

        ( "Array.initialize", [ length, function ] ) ->
            case Maybe.map (\inner -> ( inner.name, inner.arguments )) (toCall function) of
                Just ( "always", [ item ] ) ->
                    Just { message = "This is `Array.repeat`", new = apply "Array" "repeat" [ length ] item }

                _ ->
                    Nothing

        ( "String.join", [ between, texts ] ) ->
            if isEmptyString between then
                Just { message = "`String.join \"\"` is `String.concat`", new = apply "String" "concat" [] texts }

            else
                Nothing

        ( "String.fromInt", [ Rules.Ast.Expr { node } ] ) ->
            case node of
                Rules.Ast.IntLiteral number _ ->
                    Just
                        { message = "Write the text itself"
                        , new =
                            Rules.Ast.new
                                (Rules.Ast.StringLiteral { text = String.fromInt number, tripleQuoted = False })
                        }

                _ ->
                    Nothing

        ( "Maybe.withDefault", [ default, maybe ] ) ->
            if isName "Nothing" maybe then
                same "This is always the default" default

            else
                case Maybe.map (\inner -> ( inner.name, inner.arguments )) (toCall maybe) of
                    Just ( "Just", [ a ] ) ->
                        same "The default is never used" a

                    _ ->
                        Nothing

        ( "Maybe.map", [ function, maybe ] ) ->
            if isName "identity" function then
                same "`Maybe.map identity` changes nothing" maybe

            else
                Nothing

        ( "Cmd.batch", [ list ] ) ->
            inBatch "Cmd" list

        ( "Sub.batch", [ list ] ) ->
            inBatch "Sub" list

        ( "Tuple.first", [ Rules.Ast.Expr { node } ] ) ->
            case node of
                Rules.Ast.Tuple _ first _ [] ->
                    same "Write the first part alone" first

                _ ->
                    Nothing

        ( "Tuple.second", [ Rules.Ast.Expr { node } ] ) ->
            case node of
                Rules.Ast.Tuple _ _ second [] ->
                    same "Write the second part alone" second

                _ ->
                    Nothing

        _ ->
            Nothing


same : String -> Expr -> Maybe Change
same message expr =
    Just { message = message, new = Rules.Ast.uncheck expr }


inNot : Expr -> Maybe Change
inNot expr =
    case Maybe.map (\inner -> ( inner.name, inner.arguments )) (toCall expr) of
        Just ( "not", [ a ] ) ->
            same "`not` twice changes nothing" a

        _ ->
            if isName "True" expr then
                Just { message = "This is `False`", new = Rules.Ast.value "" "False" }

            else if isName "False" expr then
                Just { message = "This is `True`", new = Rules.Ast.value "" "True" }

            else
                case toTree expr of
                    Just (Both { region, operator, left, right }) ->
                        let
                            opposite : String -> Maybe Change
                            opposite new =
                                Just
                                    { message = "Write `" ++ new ++ "`"
                                    , new =
                                        fromTree
                                            Rules.Ast.OneLine
                                            (Both { region = region, operator = new, left = left, right = right })
                                    }
                        in
                        -- Not `<`: a NaN isn't smaller or bigger than anything.
                        if operator == "==" then
                            opposite "/="

                        else if operator == "/=" then
                            opposite "=="

                        else
                            Nothing

                    _ ->
                        Nothing


inFold : Apply -> String -> Expr -> Expr -> Expr -> Maybe Change
inFold apply otherWay function start list =
    case Maybe.map (\inner -> ( inner.name, inner.arguments )) (toCall list) of
        Just ( "List.reverse", [ items ] ) ->
            Just
                { message = "Instead of reversing the list, use `List." ++ otherWay ++ "`"
                , new = apply "List" otherWay [ function, start ] items
                }

        _ ->
            Nothing


inBatch : String -> Expr -> Maybe Change
inBatch module_ list =
    case listItems list of
        Just [] ->
            Just { message = "This is `" ++ module_ ++ ".none`", new = Rules.Ast.value module_ "none" }

        Just [ only ] ->
            same "A batch of one is that one" only

        _ ->
            Nothing



-- OPERATORS


{-| Operators with what is on each side, as they are worked out: `a + b * c` has `*` inside `+`.
-}
type Tree region
    = One (Rules.Ast.Expr region ())
    | Both { region : region, operator : String, left : Tree region, right : Tree region }


{-| Nothing if there is an operator of a package's here, as what goes first isn't known.
-}
toTree : Rules.Ast.Expr region () -> Maybe (Tree region)
toTree (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.Operators _ first rest ->
            if List.all (\{ operator } -> precedence operator /= Nothing) rest then
                Just (split first rest)

            else
                Nothing

        _ ->
            Nothing


type alias After region =
    { region : region, operator : String, right : Rules.Ast.Expr region () }


{-| SkipHaltCheck: both sides are shorter than the whole.

The operator worked out last is at the top: of those that bind least, the last one, or the
first if they go from right to left.

-}
split : Rules.Ast.Expr region () -> List (After region) -> Tree region
split first rest =
    let
        strength : After region -> Int
        strength { operator } =
            precedence operator |> Maybe.withDefault 0

        lowest : Int
        lowest =
            List.map strength rest |> List.minimum |> Maybe.withDefault 0

        places : List Int
        places =
            List.indexedMap Tuple.pair rest
                |> List.filter (\( _, part ) -> strength part == lowest)
                |> List.map Tuple.first

        place : Maybe Int
        place =
            if List.member lowest [ 2, 3, 5, 8 ] then
                List.minimum places

            else
                List.maximum places
    in
    case Maybe.map (\index -> ( index, List.drop index rest )) place of
        Just ( index, part :: after ) ->
            Both
                { region = part.region
                , operator = part.operator
                , left = split first (List.take index rest)
                , right = split part.right after
                }

        _ ->
            One first


{-| As elm/core has it, without those Rules.Operators reports. 2, 3, 5 and 8 go from right to left.
-}
precedence : String -> Maybe Int
precedence operator =
    case operator of
        "|>" ->
            Just 0

        "||" ->
            Just 2

        "&&" ->
            Just 3

        "==" ->
            Just 4

        "/=" ->
            Just 4

        "<" ->
            Just 4

        ">" ->
            Just 4

        "<=" ->
            Just 4

        ">=" ->
            Just 4

        "++" ->
            Just 5

        "::" ->
            Just 5

        "+" ->
            Just 6

        "-" ->
            Just 6

        "*" ->
            Just 7

        "/" ->
            Just 7

        "//" ->
            Just 7

        "^" ->
            Just 8

        _ ->
            Nothing


{-| The operators in the order they are written.
-}
fromTree : Rules.Ast.Layout -> Tree region -> Rules.Ast.NewExpr
fromTree layout tree =
    let
        ( first, rest ) =
            flatten tree
    in
    Rules.Ast.operators layout first (List.map (\( _, operator, right ) -> ( operator, right )) rest)


flatten : Tree region -> ( Rules.Ast.NewExpr, List ( region, String, Rules.Ast.NewExpr ) )
flatten tree =
    case tree of
        One expr ->
            ( Rules.Ast.uncheck expr, [] )

        Both { region, operator, left, right } ->
            let
                ( first, before ) =
                    flatten left

                ( middle, after ) =
                    flatten right
            in
            ( first, before ++ ( region, operator, middle ) :: after )


{-| The same as code again, to look at as the argument of a `|>`.
-}
treeExpr : Rules.Ast.Layout -> Tree Rules.Ast.Region -> Expr
treeExpr layout tree =
    case tree of
        One expr ->
            expr

        Both { region } ->
            let
                parts : Tree Rules.Ast.Region -> ( Expr, List (After Rules.Ast.Region) )
                parts part =
                    case part of
                        One expr ->
                            ( expr, [] )

                        Both inside ->
                            let
                                ( first, before ) =
                                    parts inside.left

                                ( middle, after ) =
                                    parts inside.right
                            in
                            ( first
                            , before ++ { region = inside.region, operator = inside.operator, right = middle } :: after
                            )

                ( start, rest ) =
                    parts tree
            in
            Rules.Ast.Expr
                { region = region
                , info = ()
                , comments = Rules.Ast.noComments
                , node = Rules.Ast.Operators layout start rest
                }


type alias Found =
    { region : Rules.Ast.Region, message : String, new : Tree () }


{-| The first thing to change in it.
-}
inTree : Rules.Ast.Layout -> Tree Rules.Ast.Region -> Maybe Found
inTree layout tree =
    case tree of
        One _ ->
            Nothing

        Both { region, operator, left, right } ->
            case both layout operator left right of
                Just { message, new } ->
                    Just { region = region, message = message, new = newTree new }

                Nothing ->
                    case inTree layout left of
                        Just found ->
                            Just
                                { found
                                    | new =
                                        Both
                                            { region = ()
                                            , operator = operator
                                            , left = found.new
                                            , right = uncheckTree right
                                            }
                                }

                        Nothing ->
                            inTree layout right
                                |> Maybe.map
                                    (\found ->
                                        { found
                                            | new =
                                                Both
                                                    { region = ()
                                                    , operator = operator
                                                    , left = uncheckTree left
                                                    , right = found.new
                                                    }
                                        }
                                    )


{-| New operators are looked into, so that they get no parentheses they don't need.
-}
newTree : Rules.Ast.NewExpr -> Tree ()
newTree expr =
    toTree expr |> Maybe.withDefault (One expr)


uncheckTree : Tree region -> Tree ()
uncheckTree tree =
    case tree of
        One expr ->
            One (Rules.Ast.uncheck expr)

        Both { operator, left, right } ->
            Both { region = (), operator = operator, left = uncheckTree left, right = uncheckTree right }


{-| `left operator right`
-}
both : Rules.Ast.Layout -> String -> Tree Rules.Ast.Region -> Tree Rules.Ast.Region -> Maybe Change
both layout operator left right =
    let
        keep : String -> Tree Rules.Ast.Region -> Maybe Change
        keep message tree =
            Just { message = message, new = fromTree layout tree }

        is : (Expr -> Bool) -> Tree Rules.Ast.Region -> Bool
        is check tree =
            case tree of
                One expr ->
                    check expr

                Both _ ->
                    False

        isTrue : Expr -> Bool
        isTrue =
            isName "True"

        isFalse : Expr -> Bool
        isFalse =
            isName "False"

        not_ : Tree Rules.Ast.Region -> Maybe Change
        not_ tree =
            Just
                { message = "Write `not`"
                , new = Rules.Ast.call (Rules.Ast.value "" "not") [ fromTree Rules.Ast.OneLine tree ]
                }
    in
    case operator of
        "|>" ->
            piped layout left right |> Maybe.andThen (\{ name, arguments } -> call (pipedInto layout) name arguments)

        "&&" ->
            if is isTrue left then
                keep "`True &&` changes nothing" right

            else if is isTrue right then
                keep "`&& True` changes nothing" left

            else if is isFalse left then
                keep "This is always `False`" left

            else if is isFalse right then
                keep "This is always `False`" right

            else
                Nothing

        "||" ->
            if is isFalse left then
                keep "`False ||` changes nothing" right

            else if is isFalse right then
                keep "`|| False` changes nothing" left

            else if is isTrue left then
                keep "This is always `True`" left

            else if is isTrue right then
                keep "This is always `True`" right

            else
                Nothing

        "==" ->
            if is isTrue right then
                keep "`== True` changes nothing" left

            else if is isTrue left then
                keep "`True ==` changes nothing" right

            else if is isFalse right then
                not_ left

            else if is isFalse left then
                not_ right

            else if is isEmptyList right then
                Just
                    { message = "Write `List.isEmpty`"
                    , new = Rules.Ast.call (Rules.Ast.value "List" "isEmpty") [ fromTree Rules.Ast.OneLine left ]
                    }

            else
                Nothing

        "/=" ->
            if is isFalse right then
                keep "`/= False` changes nothing" left

            else if is isTrue right then
                not_ left

            else
                Nothing

        "++" ->
            if is isEmptyList left || is isEmptyString left then
                keep "Adding nothing changes nothing" right

            else if is isEmptyList right || is isEmptyString right then
                keep "Adding nothing changes nothing" left

            else
                Nothing

        "+" ->
            if is (isInt 0) left then
                keep "Adding 0 changes nothing" right

            else if is (isInt 0) right then
                keep "Adding 0 changes nothing" left

            else
                Nothing

        "-" ->
            if is (isInt 0) right then
                keep "Taking away 0 changes nothing" left

            else
                Nothing

        "*" ->
            if is (isInt 1) left then
                keep "Multiplying by 1 changes nothing" right

            else if is (isInt 1) right then
                keep "Multiplying by 1 changes nothing" left

            else
                Nothing

        "//" ->
            if is (isInt 1) right then
                keep "Dividing by 1 changes nothing" left

            else
                Nothing

        _ ->
            Nothing



-- OTHER CODE


other : Rules.Ast.ExprNode Rules.Ast.Region () -> Maybe Change
other node =
    case node of
        Rules.Ast.If { condition, then_ } [] else_ ->
            inIf condition then_ else_

        Rules.Ast.Case _ subject [ first, second ] ->
            case ( patternName first.pattern, patternName second.pattern ) of
                ( "True", _ ) ->
                    Just { message = "Write this with `if`", new = newIf subject first.body second.body }

                ( "False", _ ) ->
                    Just { message = "Write this with `if`", new = newIf subject second.body first.body }

                _ ->
                    Nothing

        Rules.Ast.Let definitions body ->
            inLet definitions body

        Rules.Ast.RecordUpdate layout ((Rules.Ast.Expr recordData) as record) fields comments ->
            let
                changesNothing : Rules.Ast.Field Rules.Ast.Region () -> Bool
                changesNothing field =
                    let
                        (Rules.Ast.Expr value) =
                            field.value
                    in
                    case ( value.node, recordData.node ) of
                        ( Rules.Ast.Access (Rules.Ast.Expr from) { name }, Rules.Ast.Name updated ) ->
                            name == field.name && from.node == Rules.Ast.Name updated

                        _ ->
                            False
            in
            if List.any changesNothing fields then
                Just
                    { message = "A field is set to what it already is"
                    , new =
                        case List.filter (\field -> not (changesNothing field)) fields of
                            [] ->
                                Rules.Ast.uncheck record

                            left ->
                                Rules.Ast.uncheck
                                    (Rules.Ast.Expr
                                        { region = recordData.region
                                        , info = ()
                                        , comments = Rules.Ast.noComments
                                        , node = Rules.Ast.RecordUpdate layout record left comments
                                        }
                                    )
                    }

            else
                Nothing

        _ ->
            Nothing


inIf : Expr -> Expr -> Expr -> Maybe Change
inIf condition then_ else_ =
    if isName "True" condition then
        same "The condition is always true" then_

    else if isName "False" condition then
        same "The condition is never true" else_

    else if isName "True" then_ && isName "False" else_ then
        same "Write the condition alone" condition

    else if isName "False" then_ && isName "True" else_ then
        Just
            { message = "Write `not` and the condition"
            , new = Rules.Ast.call (Rules.Ast.value "" "not") [ Rules.Ast.uncheck condition ]
            }

    else if Rules.Ast.uncheck then_ == Rules.Ast.uncheck else_ then
        same "Both branches are the same" then_

    else
        Nothing


newIf : Expr -> Expr -> Expr -> Rules.Ast.NewExpr
newIf condition then_ else_ =
    Rules.Ast.new
        (Rules.Ast.If { condition = Rules.Ast.uncheck condition, then_ = Rules.Ast.uncheck then_ }
            []
            (Rules.Ast.uncheck else_)
        )


{-| A `let` that ends with a name it only just gave.
-}
inLet : List (Rules.Ast.LetDefinition Rules.Ast.Region ()) -> Expr -> Maybe Change
inLet definitions body =
    case List.reverse definitions of
        (Rules.Ast.LetDefinition { definition }) :: before ->
            if List.isEmpty definition.arguments && isName definition.name body then
                Just
                    { message = "Write what `" ++ definition.name ++ "` is after `in`, without the name"
                    , new =
                        if List.isEmpty before then
                            Rules.Ast.uncheck definition.body

                        else
                            Rules.Ast.uncheck
                                (Rules.Ast.Expr
                                    { region = definition.region
                                    , info = ()
                                    , comments = Rules.Ast.noComments
                                    , node = Rules.Ast.Let (List.reverse before) definition.body
                                    }
                                )
                    }

            else
                Nothing

        _ ->
            Nothing



-- LOOKING AT CODE


patternName : Rules.Ast.Pattern region info -> String
patternName (Rules.Ast.Pattern { node }) =
    case node of
        Rules.Ast.ConstructorPattern { name } [] ->
            name

        _ ->
            ""


isName : String -> Rules.Ast.Expr region info -> Bool
isName wanted (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.Name reference ->
            fullName reference == wanted

        _ ->
            False


isOperator : String -> Rules.Ast.Expr region info -> Bool
isOperator wanted (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.OperatorFunction operator ->
            operator == wanted

        _ ->
            False


isInt : Int -> Rules.Ast.Expr region info -> Bool
isInt wanted (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.IntLiteral number _ ->
            number == wanted

        _ ->
            False


isEmptyString : Rules.Ast.Expr region info -> Bool
isEmptyString (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.StringLiteral { text } ->
            text == ""

        _ ->
            False


isEmptyList : Rules.Ast.Expr region info -> Bool
isEmptyList expr =
    case listItems expr of
        Just [] ->
            True

        _ ->
            False


listItems : Rules.Ast.Expr region info -> Maybe (List (Rules.Ast.Expr region info))
listItems (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.ListLiteral _ items _ ->
            Just items

        _ ->
            Nothing
