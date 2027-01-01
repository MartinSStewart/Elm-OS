module CodeTreeTest exposing (names, wholeProgram)

import Code.Tree
import Dict
import Expect
import SeqDict exposing (SeqDict)
import SourceCode
import Test exposing (Test)
import TypeCheck.Packages


isPackage : String -> Bool
isPackage name =
    Dict.member name TypeCheck.Packages.interfaces


read : List ( String, String ) -> ( SeqDict String Code.Tree.Module, Code.Tree.Names )
read modules =
    Code.Tree.fromTexts isPackage modules SeqDict.empty Code.Tree.noNames


write : ( SeqDict String Code.Tree.Module, Code.Tree.Names ) -> List ( String, String )
write ( trees, current ) =
    SeqDict.toList trees |> List.map (Tuple.mapSecond (Code.Tree.text current))


{-| Some of Elm OS's own modules, of each kind of code there is.
-}
wholeProgram : Test
wholeProgram =
    Test.test "Modules of Elm OS are trees, and print as they were"
        (\() ->
            let
                modules : List ( String, String )
                modules =
                    SeqDict.toList SourceCode.sourceCode
                        |> List.filter
                            (\( name, _ ) ->
                                List.any (\start -> String.startsWith start name) [ "AtChat.", "Code.", "Rules.", "Ui" ]
                            )

                ( trees, current ) =
                    read modules

                unparsed : List String
                unparsed =
                    SeqDict.toList trees
                        |> List.filterMap
                            (\( name, tree ) ->
                                case tree of
                                    Code.Tree.Unparsed _ ->
                                        Just name

                                    Code.Tree.Parsed _ ->
                                        Nothing
                            )

                different : List String
                different =
                    List.map2
                        (\( name, before ) ( _, after ) ->
                            if before == after then
                                Nothing

                            else
                                Just name
                        )
                        modules
                        (write ( trees, current ))
                        |> List.filterMap identity
            in
            ( unparsed, different ) |> Expect.equal ( [], [] )
        )


names : Test
names =
    let
        shapes : String
        shapes =
            "module Shapes exposing (Shape(..), Size, area, scale)\n\n\ntype Shape\n    = Circle Float\n    | Box Size\n\n\ntype alias Size =\n    { width : Float, height : Float }\n\n\narea : Shape -> Float\narea shape =\n    case shape of\n        Circle radius ->\n            scale radius\n\n        Box size ->\n            size.width * size.height\n\n\nscale : Float -> Float\nscale number =\n    number * 2\n"

        page : String
        page =
            "module Page exposing (view)\n\nimport Shapes exposing (Size)\n\n\nview : Size -> Float\nview area =\n    -- The area\n    Shapes.area (Shapes.Box area) + Shapes.area (Shapes.Box (Size 1 2)) + String.toFloat \"area\"\n"

        code : ( SeqDict String Code.Tree.Module, Code.Tree.Names )
        code =
            read [ ( "Page", page ), ( "Shapes", shapes ) ]

        renamed : String -> String -> Result String (List ( String, String ))
        renamed name newName =
            Code.Tree.rename
                { module_ = "Shapes", name = name, newName = newName }
                (Tuple.first code)
                (Tuple.second code)
                |> Result.map (\after -> write ( Tuple.first code, after ))
    in
    Test.describe "Names"
        [ Test.test "A function is renamed where it is used, and nothing else is"
            (\() ->
                renamed "area" "surface"
                    |> Expect.equal
                        (Ok
                            [ ( "Page", String.replace "Shapes.area" "Shapes.surface" page )
                            , ( "Shapes"
                              , shapes
                                    |> String.replace "area :" "surface :"
                                    |> String.replace "area shape" "surface shape"
                                    |> String.replace "Size, area, scale" "Size, scale, surface"
                              )
                            ]
                        )
            )
        , Test.test "A record alias is renamed with its constructor and in exposing lists"
            (\() ->
                renamed "Size" "Dimensions"
                    |> Expect.equal
                        (Ok
                            [ ( "Page", String.replace "Size" "Dimensions" page )
                            , ( "Shapes"
                              , String.replace "Size" "Dimensions" shapes
                                    |> String.replace "Shape(..), Dimensions" "Dimensions, Shape(..)"
                              )
                            ]
                        )
            )
        , Test.test "A name that is taken is refused"
            (\() -> renamed "area" "scale" |> Expect.equal (Err "Shapes has a scale already."))
        , Test.test "A local's name is refused"
            (\() ->
                renamed "area" "radius"
                    |> Expect.equal
                        (Err "Something in Shapes is called radius already, which the new name would clash with.")
            )
        , Test.test "Renaming back keeps what changed since"
            (\() ->
                case
                    Code.Tree.rename
                        { module_ = "Shapes", name = "area", newName = "surface" }
                        (Tuple.first code)
                        (Tuple.second code)
                of
                    Ok after ->
                        let
                            ( modules, withEdit ) =
                                Code.Tree.fromTexts isPackage
                                    [ ( "Page"
                                      , "module Page exposing (view)\n\nimport Shapes\n\n\nview : Float\nview =\n    Shapes.surface (Shapes.Circle 3)\n"
                                      )
                                    ]
                                    (Tuple.first code)
                                    after
                        in
                        Code.Tree.rename { module_ = "Shapes", name = "surface", newName = "area" } modules withEdit
                            |> Result.map (\back -> write ( modules, back ))
                            |> Expect.equal
                                (Ok
                                    [ ( "Page"
                                      , "module Page exposing (view)\n\nimport Shapes\n\n\nview : Float\nview =\n    Shapes.area (Shapes.Circle 3)\n"
                                      )
                                    , ( "Shapes", shapes )
                                    ]
                                )

                    Err problem ->
                        Expect.fail problem
            )
        ]
