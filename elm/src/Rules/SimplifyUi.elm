module Rules.SimplifyUi exposing (rule)

{-| Finds Ui elements that can be written more simply, and fixes them:

  - A `Ui.el` with no padding and no border or fill does nothing, so its child can be used directly.

        Ui.el { pad = Ui.noPadding, style = Ui.NoBorderOrFill } child
        --> child

  - A `Ui.el` with no border or fill, directly inside another `Ui.el` (or `Ui.elWithId`, or a
    button), only adds padding, so its padding can be added to the outer one's.

        Ui.el { pad = Ui.padXY 8 8, style = Ui.defaultElBorderAndFill }
            (Ui.el { pad = Ui.padXY 4 0, style = Ui.NoBorderOrFill } child)
        --> Ui.el { pad = Ui.padXY 12 8, style = Ui.defaultElBorderAndFill } child

  - A `Ui.row` or `Ui.column` with one child is that child.

        Ui.row 8 [ child ]
        --> child

Only what the code shows is checked: a padding or style held in a variable is left alone, since
the rule can't tell what it is.

-}

import Rules.Ast
import Rules.Local


type alias Expr =
    Rules.Ast.Expr Rules.Ast.Region ()


type alias Change =
    { region : Rules.Ast.Region, message : String, details : List String, new : Maybe Rules.Ast.NewExpr }


rule : Rules.Local.LocalRule ()
rule =
    Rules.Local.inExpressions "SimplifyUi"
        (\expr ->
            toCall expr
                |> Maybe.andThen
                    (\call ->
                        case ( call.name, call.arguments ) of
                            ( "row", [ _, children ] ) ->
                                onlyChild call.region "row" children

                            ( "rowTop", [ _, children ] ) ->
                                onlyChild call.region "rowTop" children

                            ( "column", [ _, children ] ) ->
                                onlyChild call.region "column" children

                            ( "el", [ record, child ] ) ->
                                if onlyPads record && (Maybe.map isZero (padOf record) == Just True) then
                                    Just
                                        { region = call.region
                                        , message = "This Ui.el does nothing"
                                        , details = [ "It has no padding and no border or fill. Use its child directly." ]
                                        , new = Just (Rules.Ast.uncheck child)
                                        }

                                else
                                    padsTwice call record child

                            ( "elWithId", [ _, record, child ] ) ->
                                padsTwice call record child

                            ( "button", [ record, child ] ) ->
                                padsTwice call record child

                            ( "customButton", [ record, child ] ) ->
                                padsTwice call record child

                            ( "selectableButton", [ record, _, child ] ) ->
                                padsTwice call record child

                            _ ->
                                Nothing
                    )
        )


{-| A call of a function of Ui, or the same with its last argument before a `|>`. `region` is the
function's.
-}
type alias Call =
    { name : String, region : Rules.Ast.Region, arguments : List Expr }


toCall : Expr -> Maybe Call
toCall (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.Call _ (Rules.Ast.Expr function) arguments ->
            case function.node of
                Rules.Ast.Name { qualifier, name } ->
                    if qualifier == "Ui" then
                        Just { name = name, region = function.region, arguments = arguments }

                    else
                        Nothing

                _ ->
                    Nothing

        Rules.Ast.Operators _ child [ { operator, right } ] ->
            if operator == "|>" then
                case right of
                    Rules.Ast.Expr rightData ->
                        case rightData.node of
                            Rules.Ast.Call _ (Rules.Ast.Expr function) arguments ->
                                case function.node of
                                    Rules.Ast.Name { qualifier, name } ->
                                        if qualifier == "Ui" then
                                            Just
                                                { name = name
                                                , region = function.region
                                                , arguments = arguments ++ [ child ]
                                                }

                                        else
                                            Nothing

                                    _ ->
                                        Nothing

                            _ ->
                                Nothing

            else
                Nothing

        _ ->
            Nothing


onlyChild : Rules.Ast.Region -> String -> Expr -> Maybe Change
onlyChild region name (Rules.Ast.Expr children) =
    case children.node of
        Rules.Ast.ListLiteral _ [ child ] _ ->
            Just
                { region = region
                , message = "This Ui." ++ name ++ " has only one child"
                , details = [ "It is laid out and drawn just like the child alone. Use the child directly." ]
                , new = Just (Rules.Ast.uncheck child)
                }

        _ ->
            Nothing


{-| An element with a padding around its child, which only adds more.
-}
padsTwice : Call -> Expr -> Expr -> Maybe Change
padsTwice outer record child =
    case toCall child of
        Just inner ->
            case ( inner.name, inner.arguments ) of
                ( "el", [ innerRecord, innerChild ] ) ->
                    if onlyPads innerRecord then
                        Maybe.map2
                            (\outerPad innerPad ->
                                { region = inner.region
                                , message = "This Ui.el only adds padding to the Ui." ++ outer.name ++ " around it"
                                , details = [ "Add its padding to that one's." ]
                                , new = Just (merged outer record (addPads outerPad innerPad) innerChild)
                                }
                            )
                            (padOf record)
                            (padOf innerRecord)

                    else
                        Nothing

                _ ->
                    Nothing

        Nothing ->
            Nothing


{-| The outer element with another padding and child.
-}
merged : Call -> Expr -> Rules.Ast.NewExpr -> Expr -> Rules.Ast.NewExpr
merged outer record pad child =
    let
        withPad : Rules.Ast.NewExpr
        withPad =
            case Rules.Ast.uncheck record of
                Rules.Ast.Expr data ->
                    case data.node of
                        Rules.Ast.RecordLiteral layout fields comments ->
                            Rules.Ast.new
                                (Rules.Ast.RecordLiteral layout
                                    (List.map
                                        (\field ->
                                            if field.name == "pad" then
                                                { field | value = pad }

                                            else
                                                field
                                        )
                                        fields
                                    )
                                    comments
                                )

                        _ ->
                            Rules.Ast.Expr data
    in
    Rules.Ast.new
        (Rules.Ast.Call Rules.Ast.FirstOnFunctionLine
            (Rules.Ast.value "Ui" outer.name)
            (List.map
                (\argument ->
                    if argument == record then
                        withPad

                    else
                        Rules.Ast.uncheck argument
                )
                (List.take (List.length outer.arguments - 1) outer.arguments)
                ++ [ Rules.Ast.uncheck child ]
            )
        )


{-| A field of a record written out in the code.
-}
fieldOf : String -> Expr -> Maybe Expr
fieldOf name (Rules.Ast.Expr { node }) =
    case node of
        Rules.Ast.RecordLiteral _ fields _ ->
            List.filter (\field -> field.name == name) fields |> List.head |> Maybe.map .value

        _ ->
            Nothing


onlyPads : Expr -> Bool
onlyPads record =
    case fieldOf "style" record of
        Just (Rules.Ast.Expr { node }) ->
            node == Rules.Ast.Name { qualifier = "Ui", name = "NoBorderOrFill" }

        Nothing ->
            False



-- PADDING


{-| One side of a padding.
-}
type Side
    = Number Int
    | Code Rules.Ast.NewExpr


type alias Pad =
    { top : Side, bottom : Side, left : Side, right : Side }


padOf : Expr -> Maybe Pad
padOf record =
    fieldOf "pad" record |> Maybe.andThen toPad


toPad : Expr -> Maybe Pad
toPad ((Rules.Ast.Expr { node }) as expr) =
    case node of
        Rules.Ast.Name { qualifier, name } ->
            if qualifier == "Ui" && name == "noPadding" then
                Just { top = Number 0, bottom = Number 0, left = Number 0, right = Number 0 }

            else
                Nothing

        Rules.Ast.Call _ (Rules.Ast.Expr function) [ x, y ] ->
            if function.node == Rules.Ast.Name { qualifier = "Ui", name = "padXY" } then
                Just { top = toSide y, bottom = toSide y, left = toSide x, right = toSide x }

            else
                Nothing

        Rules.Ast.RecordLiteral _ _ _ ->
            Maybe.map4
                (\top bottom left right ->
                    { top = toSide top, bottom = toSide bottom, left = toSide left, right = toSide right }
                )
                (fieldOf "top" expr)
                (fieldOf "bottom" expr)
                (fieldOf "left" expr)
                (fieldOf "right" expr)

        _ ->
            Nothing


toSide : Expr -> Side
toSide ((Rules.Ast.Expr { node }) as expr) =
    case node of
        Rules.Ast.IntLiteral number _ ->
            Number number

        Rules.Ast.Negate (Rules.Ast.Expr inner) ->
            case inner.node of
                Rules.Ast.IntLiteral number _ ->
                    Number (negate number)

                _ ->
                    Code (Rules.Ast.uncheck expr)

        _ ->
            Code (Rules.Ast.uncheck expr)


isZero : Pad -> Bool
isZero pad =
    List.all (\side -> side == Number 0) [ pad.top, pad.bottom, pad.left, pad.right ]


addPads : Pad -> Pad -> Rules.Ast.NewExpr
addPads a b =
    let
        top : Side
        top =
            addSides a.top b.top

        bottom : Side
        bottom =
            addSides a.bottom b.bottom

        left : Side
        left =
            addSides a.left b.left

        right : Side
        right =
            addSides a.right b.right

        field : String -> Side -> Rules.Ast.Field () ()
        field name side =
            { region = ()
            , comments = Rules.Ast.noComments
            , layout = Rules.Ast.OneLine
            , name = name
            , nameComments = []
            , value = fromSide side
            }
    in
    if top == bottom && left == right then
        Rules.Ast.call (Rules.Ast.value "Ui" "padXY") [ fromSide left, fromSide top ]

    else
        Rules.Ast.new
            (Rules.Ast.RecordLiteral Rules.Ast.OneLine
                [ field "top" top, field "bottom" bottom, field "left" left, field "right" right ]
                []
            )


addSides : Side -> Side -> Side
addSides a b =
    case a of
        Number x ->
            case b of
                Number y ->
                    Number (x + y)

                Code _ ->
                    if x == 0 then
                        b

                    else
                        Code (Rules.Ast.operators Rules.Ast.OneLine (fromSide a) [ ( "+", fromSide b ) ])

        Code _ ->
            if b == Number 0 then
                a

            else
                Code (Rules.Ast.operators Rules.Ast.OneLine (fromSide a) [ ( "+", fromSide b ) ])


fromSide : Side -> Rules.Ast.NewExpr
fromSide side =
    case side of
        Number number ->
            if number < 0 then
                Rules.Ast.new
                    (Rules.Ast.Negate
                        (Rules.Ast.new (Rules.Ast.IntLiteral (negate number) (String.fromInt (negate number))))
                    )

            else
                Rules.Ast.new (Rules.Ast.IntLiteral number (String.fromInt number))

        Code expr ->
            expr
