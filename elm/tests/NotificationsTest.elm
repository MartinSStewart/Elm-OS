module NotificationsTest exposing (suite)

import About.Types
import Coord
import Duration
import Expect
import HostMessage
import Main
import Notifications
import SeqDict
import Test exposing (Test)
import Time
import UiId


run : List HostMessage.ToElm -> Main.Model
run messages =
    List.foldl
        (\message model -> Main.persistConfig.update (Main.persistConfig.fromHost (Ok message)) model |> Tuple.first)
        Main.persistConfig.init
        (HostMessage.Displays
            [ { id = 0
              , name = "eDP-1"
              , position = Coord.origin
              , size = Coord.xy 1920 1080
              , sizeMm = ( 0, 0 )
              , refreshHz = 60
              , chosenScale = Nothing
              }
            ]
            :: messages
        )


texts : Main.Model -> List String
texts model =
    List.map .text model.notifications


system : String -> HostMessage.ToElm
system build =
    HostMessage.System (systemInfo build)


systemInfo : String -> About.Types.SystemInfo
systemInfo build =
    { kernel = "", cpu = "", commit = "", build = build, restarts = [] }


displaysAgain : HostMessage.ToElm
displaysAgain =
    HostMessage.Displays
        [ { id = 0
          , name = "eDP-1"
          , position = Coord.origin
          , size = Coord.xy 1920 1080
          , sizeMm = ( 0, 0 )
          , refreshHz = 60
          , chosenScale = Nothing
          }
        ]


suite : Test
suite =
    Test.describe "Notifications"
        [ Test.test "switching to a build shows a notice, and doesn't open the System info app"
            (\_ ->
                run [ HostMessage.Switching "b2" ]
                    |> (\model -> ( texts model, SeqDict.member UiId.SystemInfoApp model.appDisplays ))
                    |> Expect.equal ( [ "Upgrade to b2 in progress" ], False )
            )
        , Test.test "the new build says it is running, for a few seconds"
            (\_ ->
                let
                    frames : List HostMessage.ToElm
                    frames =
                        List.range 0 8
                            |> List.map
                                (\second ->
                                    HostMessage.Frame (toFloat second * 1000) (Time.millisToPosix (second * 1000))
                                )

                    switched : List HostMessage.ToElm
                    switched =
                        [ system "b1", HostMessage.Switching "b2", displaysAgain, system "b2" ]
                in
                ( texts (run switched), texts (run (switched ++ frames)) )
                    |> Expect.equal ( [ "Now running b2" ], [] )
            )
        , Test.test "starting the same build again says nothing"
            (\_ -> run [ system "b1", displaysAgain, system "b1" ] |> texts |> Expect.equal [])
        , Test.test "a build that needs a reflash is said once"
            (\_ ->
                run [ HostMessage.ReflashNeeded "b2", HostMessage.ReflashNeeded "b2" ]
                    |> (\model -> ( List.length (texts model), SeqDict.member UiId.SystemInfoApp model.appDisplays ))
                    |> Expect.equal ( 1, False )
            )
        , Test.test "why an update was refused is said, the newest reason only, until another build starts"
            (\_ ->
                let
                    refused : List HostMessage.ToElm
                    refused =
                        [ HostMessage.UpdateRefused { build = "b2", why = "it didn't start" }
                        , HostMessage.UpdateRefused { build = "b3", why = "the disk is full" }
                        ]
                in
                ( texts (run refused), texts (run (refused ++ [ displaysAgain ])) )
                    |> Expect.equal ( [ "Not updating to build b3: the disk is full" ], [] )
            )
        , Test.test "low memory is said until there is enough again"
            (\_ ->
                ( List.length (texts (run [ HostMessage.Memory True ]))
                , texts (run [ HostMessage.Memory True, HostMessage.Memory False ])
                )
                    |> Expect.equal ( 1, [] )
            )
        , Test.test "the same text shows once, with its newest time"
            (\_ ->
                Notifications.init
                    |> Notifications.notify "a"
                    |> Notifications.notifyFor (Duration.seconds 1) "a"
                    |> Notifications.onFrame (Duration.seconds 2)
                    |> Expect.equal []
            )
        ]
