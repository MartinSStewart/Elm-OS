module OnlyOwnUiIdsTest exposing (all)

import Expect exposing (Expectation)
import OnlyOwnUiIds
import Review.Rule exposing (Rule)
import Review.Test
import Test exposing (Test)


rule : Rule
rule =
    OnlyOwnUiIds.rule
        [ { moduleName = "Pictures", variants = [ "SaveButton" ] }
        , { moduleName = "Debug2", variants = [ "MuteButton" ] }
        ]


uiId : String
uiId =
    """module UiId exposing (App(..), UiId(..))

import Code.Types
import Debug2.Types
import Paint.Types


type UiId
    = Code Code.Types.UiId
    | Paint Paint.Types.UiId
    | Debug2 Debug2.Types.UiId
    | SaveButton
    | MuteButton
    | PowerOffButton


type App
    = CodeApp
    | PaintApp
"""


types : String -> String
types app =
    "module " ++ app ++ ".Types exposing (UiId(..))\n\n\ntype UiId\n    = Button\n"


project : List String
project =
    [ uiId, types "Code", types "Paint", types "Debug2" ]


otherApps : { app : String, under : String } -> Review.Test.ExpectedError
otherApps { app, under } =
    Review.Test.error
        { message = "`UiId." ++ app ++ "` makes an id of the " ++ app ++ " app, which only its own modules can do"
        , details =
            [ "An element with another app's id acts as that app's element: a click on it does what a click in the other app does."
            , "Use this app's own ids, or take the id as an argument."
            ]
        , under = under
        }


systems : String -> Review.Test.ExpectedError
systems name =
    Review.Test.error
        { message = "`UiId." ++ name ++ "` isn't one of this module's own ids"
        , details =
            [ "It is the system's, and an element with it acts as the system's element, wherever it is shown."
            , "Use this app's own ids, or take the id as an argument. A part of the system that needs it is added to OnlyOwnUiIds in elm/review/src/ReviewConfig.elm."
            ]
        , under = "UiId." ++ name
        }


indirect : { function : String, apps : String } -> Review.Test.ExpectedError
indirect { function, apps } =
    Review.Test.error
        { message = "`" ++ function ++ "` makes ids of another app (" ++ apps ++ "), which only its own modules can do"
        , details =
            [ "It uses that app's variant of UiId, itself or through a function it uses, so what it gives can act as that app's elements."
            , "Use this app's own ids, or have the function take the id as an argument."
            ]
        , under = function
        }


all : Test
all =
    Test.describe "OnlyOwnUiIds"
        [ Test.test "an app can make its own ids"
            (\() ->
                [ """module Paint exposing (a, b)

import Paint.Types
import UiId


a =
    UiId.Paint Paint.Types.Button


b =
    List.map UiId.Paint [ Paint.Types.Button ]
"""
                , """module Paint.Canvas exposing (a)

import Paint.Types
import UiId


a =
    UiId.Paint Paint.Types.Button
"""
                ]
                    |> check []
            )
        , Test.test "an app can use an id it is given, match on any, and name an App"
            (\() ->
                [ """module Paint exposing (a, b, c)

import UiId


a id =
    { id = id }


b focus =
    case focus of
        Just (UiId.Code _) ->
            True

        Just UiId.PowerOffButton ->
            True

        _ ->
            False


c =
    UiId.CodeApp
"""
                ]
                    |> check []
            )
        , Test.test "an app can't make another app's ids"
            (\() ->
                [ """module Paint exposing (a)

import Code.Types
import UiId


a =
    UiId.Code Code.Types.Button
"""
                ]
                    |> check [ ( "Paint", [ otherApps { app = "Code", under = "UiId.Code" } ] ) ]
            )
        , Test.test "nor with the variant as a function, an alias or an exposed name"
            (\() ->
                [ """module Paint exposing (a)

import UiId as Ids


a =
    Ids.Code
"""
                , """module Paint.Canvas exposing (a)

import UiId exposing (UiId(..))


a =
    List.map Code
"""
                ]
                    |> check
                        [ ( "Paint", [ otherApps { app = "Code", under = "Ids.Code" } ] )
                        , ( "Paint.Canvas", [ otherApps { app = "Code", under = "Code" } ] )
                        ]
            )
        , Test.test "only the modules given can make the system's ids"
            (\() ->
                [ """module Paint exposing (a, b)

import UiId


a =
    UiId.PowerOffButton


b =
    UiId.SaveButton
"""
                , """module Pictures exposing (a)

import UiId


a =
    UiId.SaveButton
"""
                ]
                    |> check [ ( "Paint", [ systems "PowerOffButton", systems "SaveButton" ] ) ]
            )
        , Test.test "a module that isn't an app has no ids of its own"
            (\() ->
                [ """module Helper exposing (a)

import Code.Types
import UiId


a =
    UiId.Code Code.Types.Button
"""
                ]
                    |> check [ ( "Helper", [ otherApps { app = "Code", under = "UiId.Code" } ] ) ]
            )
        , Test.test "a generated decoder of UiId can't be used"
            (\() ->
                [ """module Paint exposing (a)

import UiId


a =
    UiId.w3_decode_UiId
"""
                ]
                    |> check [ ( "Paint", [ systems "w3_decode_UiId" ] ) ]
            )
        , Test.test "an app can't make another app's ids through that app's functions"
            (\() ->
                [ """module Code exposing (fixed, uiId, view, given)

import Code.Types
import UiId


uiId =
    UiId.Code


view model =
    { child = button model }


button model =
    { id = uiId Code.Types.Button, text = model }


given id =
    { id = id }


fixed =
    1
"""
                , """module Paint exposing (a, b, c, d)

import Code
import Code.Types


a =
    Code.uiId Code.Types.Button


b =
    Code.view "Paint"


c id =
    Code.given id


d =
    Code.fixed
"""
                ]
                    |> check
                        [ ( "Paint"
                          , [ indirect { function = "Code.uiId", apps = "Code" }
                            , indirect { function = "Code.view", apps = "Code" }
                            ]
                          )
                        ]
            )
        , Test.test "nor through a system id that only another app makes"
            (\() ->
                [ """module Debug2 exposing (mute)

import UiId


mute =
    UiId.MuteButton
"""
                , """module Paint exposing (a)

import Debug2


a =
    Debug2.mute
"""
                ]
                    |> check [ ( "Paint", [ indirect { function = "Debug2.mute", apps = "Debug2" } ] ) ]
            )
        , Test.test "an app can use the system's functions that make the system's ids"
            (\() ->
                [ """module Pictures exposing (saveable)

import UiId


saveable picture =
    { id = UiId.SaveButton, child = picture }
"""
                , """module Paint exposing (a)

import Pictures


a =
    Pictures.saveable "picture"
"""
                ]
                    |> check []
            )
        ]


check : List ( String, List Review.Test.ExpectedError ) -> List String -> Expectation
check expected modules =
    Review.Test.runOnModules rule (project ++ modules)
        |> Review.Test.expectErrorsForModules expected
