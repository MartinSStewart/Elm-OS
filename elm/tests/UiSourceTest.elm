module UiSourceTest exposing (suite)

{-| The UI Source Map (Ctrl+Shift+Q): which elements it can find, and leaving it. These run on
the copy of the program that tools/wire made, where elements know where they were made.
-}

import Coord
import Dict
import Expect
import HackerNews
import HostMessage
import Main
import SeqDict
import Set exposing (Set)
import SourceCode
import Test exposing (Test)
import Ui
import WireGen.Source
import WireGen.Syntax


{-| Ui functions that give back an element, but not one of their own: what they are given, what a
function they are given makes, or nothing to see.
-}
leftOut : Set String
leftOut =
    Set.fromList
        [ "empty"
        , "fixed2"
        , "lazy2"
        , "lazy3"
        , "lazy4"
        , "lazy5"
        , "lazy6"
        , "lazyKeyed"
        , "links"
        , "showOnHover"
        , "sourced"
        , "withOutlineColor"
        , "withTextCursor"
        ]


{-| How many arguments each function that Ui exposes takes, for those that give back an element.
-}
elementFunctions : List ( String, Int )
elementFunctions =
    case SeqDict.get "Ui" SourceCode.sourceCode |> Maybe.map WireGen.Syntax.parse of
        Just (Ok file) ->
            let
                exposed : Set String
                exposed =
                    case WireGen.Syntax.exposingList (WireGen.Syntax.value file.moduleDefinition) of
                        WireGen.Syntax.All _ ->
                            Set.empty

                        WireGen.Syntax.Explicit names ->
                            List.filterMap
                                (\name ->
                                    case WireGen.Syntax.value name of
                                        WireGen.Syntax.FunctionExpose function ->
                                            Just function

                                        _ ->
                                            Nothing
                                )
                                names
                                |> Set.fromList
            in
            List.filterMap
                (\declaration ->
                    case WireGen.Syntax.value declaration of
                        WireGen.Syntax.FunctionDeclaration function ->
                            case Maybe.map WireGen.Syntax.value function.signature of
                                Just signature ->
                                    let
                                        name : String
                                        name =
                                            WireGen.Syntax.value signature.name
                                    in
                                    case
                                        ( Set.member name exposed
                                        , elementArguments 0 (WireGen.Syntax.value signature.typeAnnotation)
                                        )
                                    of
                                        ( True, Just count ) ->
                                            Just ( name, count )

                                        _ ->
                                            Nothing

                                Nothing ->
                                    Nothing

                        _ ->
                            Nothing
                )
                file.declarations

        _ ->
            []


{-| The number of arguments, if the type is that of a function that gives back an element (or of an element).
-}
elementArguments : Int -> WireGen.Syntax.TypeAnnotation -> Maybe Int
elementArguments count annotation =
    case annotation of
        WireGen.Syntax.FunctionTypeAnnotation _ result ->
            elementArguments (count + 1) (WireGen.Syntax.value result)

        WireGen.Syntax.Typed name _ ->
            if WireGen.Syntax.value name == ( [], "Element" ) then
                Just count

            else
                Nothing

        _ ->
            Nothing


{-| The function that made the element at this place of the Hacker News window.
-}
hackerNewsAt : Int -> Int -> Maybe ( String, String )
hackerNewsAt x y =
    HackerNews.view Ui.noLazyCache (Coord.xy 900 700) HackerNews.init
        |> Ui.sourcesAt Ui.init (Coord.xy x y)
        |> List.head
        |> Maybe.map (\{ source } -> ( source.module_, source.function ))


{-| tools/wire leaves the tests as they are, so these say themselves what they are.
-}
onHover : Ui.Element Int
onHover =
    Ui.showOnHover
        1
        ( Coord.xy 50 0, Ui.sourced (madeBy "on top") (Ui.text "On top") )
        (Ui.sourced
            (madeBy "under")
            (Ui.elWithSize
                { size = Coord.xy 200 40, pad = Ui.noPadding, style = Ui.defaultElBorderAndFill }
                (\_ -> Ui.text "Under")
            )
        )


madeBy : String -> Ui.Source
madeBy function =
    { module_ = "UiSourceTest", line = 1, function = function }


onHoverAt : Int -> List String
onHoverAt x =
    Ui.sourcesAt Ui.init (Coord.xy x 8) onHover |> List.map (\{ source } -> source.function)


key : Int -> Bool -> HostMessage.ToElm
key code down =
    HostMessage.Key code down False


{-| Ctrl+Shift+Q.
-}
opened : Main.Model
opened =
    send [ key 29 True, key 42 True, key 16 True, key 16 False, key 42 False, key 29 False ] Main.persistConfig.init


send : List HostMessage.ToElm -> Main.Model -> Main.Model
send messages model =
    List.foldl
        (\message acc -> Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) acc |> Tuple.first)
        model
        messages


suite : Test
suite =
    Test.describe "UiSource"
        [ Test.test "every function of Ui that makes an element is known to the UI Source Map"
            (\_ ->
                elementFunctions
                    |> List.filter (\( name, _ ) -> not (Set.member name leftOut))
                    |> Dict.fromList
                    |> Expect.equal WireGen.Source.functions
            )
        , Test.test "the title of Hacker News can be clicked"
            (\_ -> hackerNewsAt 20 10 |> Expect.equal (Just ( "HackerNews", "customText2" )))
        , Test.test "what only shows under the mouse can be clicked"
            (\_ -> onHoverAt 60 |> Expect.equal [ "on top" ])
        , Test.test "beside what only shows under the mouse, what is behind it can be clicked"
            (\_ -> onHoverAt 8 |> Expect.equal [ "under" ])
        , Test.test "Ctrl+Shift+Q opens it, and Escape closes it"
            (\_ ->
                ( opened.showUiBorders, (send [ key 1 True, key 1 False ] opened).showUiBorders )
                    |> Expect.equal ( True, False )
            )
        ]
