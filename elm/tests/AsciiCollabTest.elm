module AsciiCollabTest exposing (suite)

{-| ascii-collab's messages in Lamdera's bytes (WireCodecs, as tools/wire writes it),
and its grid's rules.
-}

import App
import Array
import AsciiCollab
import AsciiCollab.Grid
import AsciiCollab.Hyperlink
import AsciiCollab.LocalGrid
import AsciiCollab.Types
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Coord exposing (Coord)
import Dict
import Effect exposing (Effect)
import Expect
import Keyboard
import SeqSet
import Test exposing (Test)
import TestEvent
import Time
import Units
import Wire
import WireCodecs


bytesToList : Bytes -> List Int
bytesToList bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, acc ) ->
                if left <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse acc))

                else
                    Bytes.Decode.map (\b -> Bytes.Decode.Loop ( left - 1, b :: acc )) Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []


listToBytes : List Int -> Bytes
listToBytes list =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 list))


toBackend : AsciiCollab.Types.ToBackend -> List Int
toBackend message =
    Wire.toBytes (WireCodecs.encodeToBackend message) |> bytesToList


bounds : ( Int, Int ) -> ( Int, Int ) -> AsciiCollab.Types.Bounds unit
bounds ( minX, minY ) ( maxX, maxY ) =
    AsciiCollab.Types.Bounds { min = Coord.xy minX minY, max = Coord.xy maxX maxY }


loadingData : AsciiCollab.Types.LoadingData_
loadingData =
    { user = AsciiCollab.Types.UserId 7
    , grid = AsciiCollab.Types.Grid Dict.empty
    , hiddenUsers = SeqSet.empty
    , adminHiddenUsers = SeqSet.empty
    , undoHistory = []
    , redoHistory = []
    , undoCurrent = Dict.empty
    , viewBounds = bounds ( -1, -1 ) ( 1, 1 )
    }


{-| What a cell shows, as text.
-}
cellText : AsciiCollab.LocalGrid.LocalModel -> ( Int, Int ) -> String
cellText local key =
    let
        (AsciiCollab.Types.Grid cells) =
            (AsciiCollab.LocalGrid.localGrid local).grid
    in
    case Dict.get key cells of
        Just cell ->
            AsciiCollab.Grid.flatten SeqSet.empty cell
                |> Array.toList
                |> List.map (\( _, ascii ) -> AsciiCollab.Grid.toChar ascii)
                |> String.fromList
                |> String.trimRight

        Nothing ->
            ""


typed : Char -> Int -> AsciiCollab.Types.LocalChange
typed char localPosition =
    AsciiCollab.Types.LocalGridChange
        { cellPosition = Coord.xy 0 0
        , localPosition = localPosition
        , change =
            AsciiCollab.Types.Nonempty
                (AsciiCollab.Grid.fromChar char |> Maybe.withDefault AsciiCollab.Grid.space)
                []
        }


{-| Connected, with an empty grid. In the tests' window the start point, (123, 44), is under
the mouse at `middle`.
-}
loaded : AsciiCollab.Model
loaded =
    let
        init : AsciiCollab.Model
        init =
            AsciiCollab.init
    in
    { init
        | connection = AsciiCollab.Connected
        , state =
            AsciiCollab.Loaded
                (AsciiCollab.LocalGrid.init { loadingData | viewBounds = bounds ( -100, -100 ) ( 100, 100 ) })
    }


middle : Coord Units.UiPixels
middle =
    Coord.xy 500 400


focused : App.Event AsciiCollab.Types.UiId
focused =
    let
        event : App.Event AsciiCollab.Types.UiId
        event =
            TestEvent.event
    in
    { event | hasFocus = True, focus = Just AsciiCollab.Types.GridArea }


press : App.Event AsciiCollab.Types.UiId -> Keyboard.Key -> AsciiCollab.Model -> AsciiCollab.Model
press event key model =
    AsciiCollab.onKey "" event { key = key, repeat = False } model |> Tuple.first


paste : String -> AsciiCollab.Model -> AsciiCollab.Model
paste text model =
    AsciiCollab.onKey text { focused | ctrl = True } { key = Keyboard.Character "v", repeat = False } model
        |> Tuple.first


moveBy : Coord Units.UiPixels -> AsciiCollab.Model -> AsciiCollab.Model
moveBy by model =
    AsciiCollab.mouseMoved focused { over = Nothing, by = by } model |> Tuple.first


clickAt :
    App.Event AsciiCollab.Types.UiId
    -> Coord Units.UiPixels
    -> AsciiCollab.Model
    -> ( AsciiCollab.Model, AsciiCollab.OutMsg )
clickAt event position model =
    AsciiCollab.mouseDown event position model |> AsciiCollab.mouseUp event


dragBy : Coord Units.UiPixels -> AsciiCollab.Model -> AsciiCollab.Model
dragBy by model =
    AsciiCollab.mouseDown focused middle model |> moveBy by |> AsciiCollab.mouseUp focused |> Tuple.first


{-| The characters of the grid inside these corners.
-}
shown : ( Int, Int ) -> ( Int, Int ) -> AsciiCollab.Model -> String
shown from to model =
    case model.state of
        AsciiCollab.Loaded local ->
            let
                grid : AsciiCollab.LocalGrid.LocalGrid
                grid =
                    AsciiCollab.LocalGrid.localGrid local
            in
            AsciiCollab.Grid.textIn (bounds from to) grid.hiddenUsers grid.grid

        AsciiCollab.NotLoaded ->
            "not loaded"


{-| Someone else, user 3, writes at the start point.
-}
writtenByOther : String -> AsciiCollab.Model -> AsciiCollab.Model
writtenByOther text model =
    case model.state of
        AsciiCollab.Loaded local ->
            { model
                | state =
                    AsciiCollab.Grid.textToChanges (Coord.xy 123 44) [ text ]
                        |> List.foldl
                            (\{ cellPosition, localPosition, change } ->
                                AsciiCollab.LocalGrid.fromBackend
                                    (AsciiCollab.Types.Nonempty
                                        (AsciiCollab.Types.ServerChange
                                            (AsciiCollab.Types.ServerGridChange
                                                { cellPosition = cellPosition
                                                , localPosition = localPosition
                                                , change = change
                                                , userId = AsciiCollab.Types.UserId 3
                                                }
                                            )
                                        )
                                        []
                                    )
                            )
                            local
                        |> AsciiCollab.Loaded
            }

        AsciiCollab.NotLoaded ->
            model


linkIn : String -> Int -> Maybe ( Int, Int, AsciiCollab.Hyperlink.Route )
linkIn row index =
    AsciiCollab.Hyperlink.at (Coord.xy index 0) { start = Coord.origin, row = row }
        |> Maybe.map (\{ position, length, route } -> ( Coord.xRaw position, length, route ))


{-| The headers the app connects with.
-}
connectHeaders : ( AsciiCollab.Model, List Effect ) -> List (List ( String, String ))
connectHeaders ( _, effects ) =
    List.filterMap
        (\effect ->
            case effect of
                Effect.WebSocketOpen { headers } ->
                    Just headers

                _ ->
                    Nothing
        )
        effects


suite : Test
suite =
    Test.describe "ascii-collab"
        [ Test.test
            "ConnectToBackend is the bytes ascii-collab.app answered (tag 1, Bounds' fields max then min, Quantities tagged 0)"
            (\_ ->
                toBackend (AsciiCollab.Types.ConnectToBackend (bounds ( 0, 0 ) ( 3, 3 )) Nothing)
                    |> Expect.equal [ 1, 0, 0, 6, 0, 6, 0, 0, 0, 0, 0 ]
            )
        , Test.test
            "GridChange: tag 3, then a Nonempty of LocalGridChange (tag 1 of LocalChange), fields cellPosition, change, localPosition"
            (\_ ->
                toBackend
                    (AsciiCollab.Types.GridChange
                        (AsciiCollab.Types.Nonempty
                            (AsciiCollab.Types.LocalGridChange
                                { cellPosition = Coord.xy -1 2
                                , localPosition = 17
                                , change = AsciiCollab.Types.Nonempty (AsciiCollab.Types.Ascii 36) []
                                }
                            )
                            [ AsciiCollab.Types.LocalAddUndo ]
                        )
                    )
                    |> Expect.equal [ 3, 0, 1, 0, 1, 0, 4, 0, 0, 72, 0, 34, 2, 0 ]
            )
        , Test.test "a ToFrontend reads"
            (\_ ->
                -- ChangeBroadcast (tag 2): one ServerChange (tag 2 of Change) ServerToggleUserVisibilityForAll (tag 1) (UserId 5)
                Wire.fromBytes WireCodecs.decodeToFrontend (listToBytes [ 2, 0, 2, 1, 0, 10, 0 ])
                    |> Expect.equal
                        (Just
                            (AsciiCollab.Types.ChangeBroadcast
                                (AsciiCollab.Types.Nonempty
                                    (AsciiCollab.Types.ServerChange
                                        (AsciiCollab.Types.ServerToggleUserVisibilityForAll
                                            (AsciiCollab.Types.UserId 5)
                                        )
                                    )
                                    []
                                )
                            )
                        )
            )
        , Test.test "characters left of and above 0 are in cell -1"
            (\_ ->
                [ Coord.xy -1 -1, Coord.xy -16 0, Coord.xy -17 15, Coord.xy 16 33 ]
                    |> List.map
                        (\coord -> AsciiCollab.Grid.asciiToCellAndLocalCoord coord |> Tuple.mapFirst Coord.toTuple)
                    |> Expect.equal [ ( ( -1, -1 ), 255 ), ( ( -1, 0 ), 0 ), ( ( -2, 0 ), 255 ), ( ( 1, 2 ), 16 ) ]
            )
        , Test.test "the grid's characters are Elm OS's pixel font's"
            (\_ ->
                List.map
                    (\char -> AsciiCollab.Grid.fromChar char |> Maybe.map AsciiCollab.Grid.toChar)
                    [ 'a', '║', '█', ' ', '€' ]
                    |> Expect.equal [ Just 'a', Just '║', Just '█', Just ' ', Nothing ]
            )
        , Test.test "typing shows at once, and the server sending it back doesn't apply it twice"
            (\_ ->
                let
                    local =
                        AsciiCollab.LocalGrid.init loadingData
                            |> AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange (typed 'h' 0))
                            |> AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange (typed 'i' 1))

                    confirmed =
                        AsciiCollab.LocalGrid.fromBackend
                            (AsciiCollab.Types.Nonempty (AsciiCollab.Types.LocalChange (typed 'h' 0)) [])
                            local
                in
                ( cellText local ( 0, 0 ), cellText confirmed ( 0, 0 ), List.length confirmed.localMsgs )
                    |> Expect.equal ( "hi", "hi", 1 )
            )
        , Test.test "undo takes back the changes since the last undo point, and redo puts them back"
            (\_ ->
                let
                    local =
                        AsciiCollab.LocalGrid.init loadingData
                            |> AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange (typed 'a' 0))
                            |> AsciiCollab.LocalGrid.update
                                (AsciiCollab.Types.LocalChange AsciiCollab.Types.LocalAddUndo)
                            |> AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange (typed 'b' 1))

                    undone =
                        AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange AsciiCollab.Types.LocalUndo) local
                in
                ( cellText local ( 0, 0 )
                , cellText undone ( 0, 0 )
                , cellText
                    (AsciiCollab.LocalGrid.update (AsciiCollab.Types.LocalChange AsciiCollab.Types.LocalRedo) undone)
                    ( 0, 0 )
                )
                    |> Expect.equal ( "ab", "a", "ab" )
            )
        , Test.test "someone else's change shows"
            (\_ ->
                AsciiCollab.LocalGrid.init loadingData
                    |> AsciiCollab.LocalGrid.fromBackend
                        (AsciiCollab.Types.Nonempty
                            (AsciiCollab.Types.ServerChange
                                (AsciiCollab.Types.ServerGridChange
                                    { cellPosition = Coord.xy 0 0
                                    , localPosition = 2
                                    , change =
                                        AsciiCollab.Types.Nonempty
                                            (AsciiCollab.Types.Ascii
                                                (AsciiCollab.Grid.fromChar 'x'
                                                    |> Maybe.map (\(AsciiCollab.Types.Ascii i) -> i)
                                                    |> Maybe.withDefault 0
                                                )
                                            )
                                            []
                                    , userId = AsciiCollab.Types.UserId 3
                                    }
                                )
                            )
                            []
                        )
                    |> (\local -> cellText local ( 0, 0 ))
                    |> Expect.equal "  x"
            )
        , Test.describe "the mouse"
            [ Test.test "dragging moves the view with the mouse, and leaves the cursor"
                (\_ ->
                    let
                        dragged : AsciiCollab.Model
                        dragged =
                            dragBy (Coord.xy -100 180) loaded
                    in
                    ( dragged.viewPoint, dragged.cursor )
                        |> Expect.equal
                            ( { x = loaded.viewPoint.x + 100, y = loaded.viewPoint.y - 180 }, loaded.cursor )
                )
            , Test.test "zoomed in, a drag moves the view less far on the grid"
                (\_ ->
                    let
                        zoomed : AsciiCollab.Model
                        zoomed =
                            AsciiCollab.onClick focused (AsciiCollab.Types.ZoomButton 2) loaded |> Tuple.first
                    in
                    (dragBy (Coord.xy -100 0) zoomed).viewPoint.x
                        |> Expect.within (Expect.Absolute 0.001) (loaded.viewPoint.x + 50)
                )
            , Test.test "a click puts the cursor on the character"
                (\_ ->
                    clickAt focused (Coord.plus (Coord.xy 20 18) middle) loaded
                        |> Tuple.first
                        |> .cursor
                        |> Expect.equal (AsciiCollab.setTextCursor (Coord.xy 125 45))
                )
            , Test.test "the select tool selects what is dragged over, both corners included, and Ctrl+C copies it"
                (\_ ->
                    paste "abcd\nefgh" loaded
                        |> AsciiCollab.onClick focused (AsciiCollab.Types.ToolButton AsciiCollab.Types.SelectTool)
                        |> Tuple.first
                        |> dragBy (Coord.xy 20 18)
                        |> AsciiCollab.onKey
                            ""
                            { focused | ctrl = True }
                            { key = Keyboard.Character "c", repeat = False }
                        |> Tuple.second
                        |> Expect.equal (AsciiCollab.Copy "abc\nefg")
                )
            , Test.test "far from what it has, it asks the server for more"
                (\_ ->
                    AsciiCollab.mouseDown focused middle loaded
                        |> AsciiCollab.mouseMoved focused { over = Nothing, by = Coord.xy 0 -30000 }
                        |> Tuple.second
                        |> List.length
                        |> Expect.equal 1
                )
            , Test.test "a double click on a link follows it, a single one doesn't"
                (\_ ->
                    let
                        ( once, first ) =
                            writtenByOther "x=-5&y=7" loaded |> clickAt focused middle

                        ( twice, _ ) =
                            clickAt focused middle once
                    in
                    ( once.viewPoint, first, twice.viewPoint )
                        |> Expect.equal ( loaded.viewPoint, AsciiCollab.NoOutMsg, { x = -50, y = 7 * 18 } )
                )
            , Test.test "ctrl+click opens a page"
                (\_ ->
                    writtenByOther "ellie-app.com/abc" loaded
                        |> clickAt { focused | ctrl = True } middle
                        |> Tuple.second
                        |> Expect.equal (AsciiCollab.OpenPage "https://ellie-app.com/abc")
                )
            , Test.test "a right click on someone's writing offers to hide them, and hiding them hides it"
                (\_ ->
                    let
                        asked : AsciiCollab.Model
                        asked =
                            writtenByOther "hi" loaded |> AsciiCollab.rightMouseDown focused middle

                        at : { userId : AsciiCollab.Types.UserId, at : Coord AsciiCollab.Types.AsciiUnit }
                        at =
                            { userId = AsciiCollab.Types.UserId 3, at = Coord.xy 123 44 }

                        hidden : AsciiCollab.Model
                        hidden =
                            AsciiCollab.onClick focused (AsciiCollab.Types.HideButton at) asked |> Tuple.first

                        unhidden : AsciiCollab.Model
                        unhidden =
                            AsciiCollab.onClick focused (AsciiCollab.Types.UnhideButton at.userId) hidden |> Tuple.first
                    in
                    ( asked.contextMenu
                    , [ asked, hidden, unhidden ] |> List.map (shown ( 123, 44 ) ( 124, 44 ))
                    , hidden.contextMenu
                    )
                        |> Expect.equal ( Just at, [ "hi", "  ", "hi" ], Nothing )
                )
            ]
        , Test.describe "the keyboard"
            [ Test.test
                "text pasted goes line by line under the cursor, over the edges of cells, with a space for what the font hasn't"
                (\_ ->
                    paste "one two\u{000D}\nab€d" loaded
                        |> shown ( 122, 44 ) ( 130, 45 )
                        |> Expect.equal " one two \n ab d    "
                )
            , Test.test "Enter goes to the column typing started in"
                (\_ ->
                    List.foldl (press focused)
                        loaded
                        [ Keyboard.Character "a", Keyboard.Character "b", Keyboard.Enter, Keyboard.Character "c" ]
                        |> shown ( 123, 44 ) ( 124, 45 )
                        |> Expect.equal "ab\nc "
                )
            , Test.test "Backspace clears the character before the cursor and goes there"
                (\_ ->
                    let
                        model : AsciiCollab.Model
                        model =
                            paste "ab" loaded |> press focused Keyboard.Backspace
                    in
                    ( shown ( 123, 44 ) ( 124, 44 ) model, Coord.toTuple model.cursor.position )
                        |> Expect.equal ( "a ", ( 124, 44 ) )
                )
            , Test.test "shift and the arrow keys select, and Delete clears the selection and keeps it"
                (\_ ->
                    let
                        selected : AsciiCollab.Model
                        selected =
                            paste "abcd" loaded
                                |> press focused Keyboard.ArrowLeft
                                |> press { focused | shift = True } Keyboard.ArrowLeft

                        deleted : AsciiCollab.Model
                        deleted =
                            press focused Keyboard.Delete selected
                    in
                    ( AsciiCollab.cursorBounds selected.cursor, shown ( 123, 44 ) ( 126, 44 ) deleted, deleted.cursor )
                        |> Expect.equal ( bounds ( 125, 44 ) ( 126, 44 ), "ab  ", selected.cursor )
                )
            , Test.test "Ctrl+Z takes back what was pasted"
                (\_ ->
                    { loaded | now = 10000 }
                        |> paste "abcd"
                        |> press { focused | ctrl = True } (Keyboard.Character "z")
                        |> shown ( 123, 44 ) ( 126, 44 )
                        |> Expect.equal "    "
                )
            , Test.test "nothing is typed with the highlight tool"
                (\_ ->
                    { loaded | tool = AsciiCollab.Types.HighlightTool }
                        |> press focused (Keyboard.Character "a")
                        |> .pendingChanges
                        |> Expect.equal []
                )
            ]
        , Test.describe "links"
            [ Test.test "a place, from any character of it"
                (\_ ->
                    List.map (linkIn "to x=10&y=-20 ") [ 2, 3, 12, 13 ]
                        |> Expect.equal
                            [ Nothing
                            , Just ( 3, 10, AsciiCollab.Hyperlink.Coordinate (Coord.xy 10 -20) )
                            , Just ( 3, 10, AsciiCollab.Hyperlink.Coordinate (Coord.xy 10 -20) )
                            , Nothing
                            ]
                )
            , Test.test "the site's own address to a place, and to the notification form"
                (\_ ->
                    [ linkIn "https://ascii-collab.app/?x=1&y=2" 9, linkIn "ascii-collab.app/notify-me" 0 ]
                        |> Expect.equal
                            [ Just ( 0, 33, AsciiCollab.Hyperlink.Coordinate (Coord.xy 1 2) )
                            , Just ( 0, 26, AsciiCollab.Hyperlink.NotifyMe )
                            ]
                )
            , Test.test "pages of sites the website trusts, and no others"
                (\_ ->
                    [ linkIn "http://meetdown.app/a/b." 0, linkIn "https://example.com/" 0 ]
                        |> Expect.equal
                            [ Just ( 0, 23, AsciiCollab.Hyperlink.External "http://meetdown.app/a/b" ), Nothing ]
                )
            ]
        , Test.test "an email address goes to the server in parts, and one that isn't valid doesn't go"
            (\_ ->
                List.map
                    AsciiCollab.parseEmailAddress
                    [ "Bob+a+b@example.co.uk", "bob", "bob@example", "@example.com", "a@b@c.com" ]
                    |> Expect.equal
                        [ Just
                            (AsciiCollab.Types.EmailAddress
                                { localPart = "bob", tags = [ "a", "b" ], domain = "example", tld = [ "co", "uk" ] }
                            )
                        , Nothing
                        , Nothing
                        , Nothing
                        , Nothing
                        ]
            )
        , Test.test "the session cookie goes back to the server on the next connection, so this stays the same user"
            (\_ ->
                { loaded | clientId = Just (String.repeat 16 "ab") }
                    |> AsciiCollab.webSocketOpened
                        (Coord.xy 1000 800)
                        [ ( "Set-Cookie", "__Host-sid=abc; Path=/; Secure" ) ]
                    |> Tuple.first
                    |> AsciiCollab.webSocketClosed "gone"
                    |> Tuple.first
                    |> AsciiCollab.tick True (Time.millisToPosix 100000)
                    |> connectHeaders
                    |> Expect.equal [ [ ( "Cookie", "__Host-sid=abc" ) ] ]
            )
        , Test.test "a message from a newer version isn't read, and stops the app until Elm OS starts again"
            (\_ ->
                let
                    ( outdated, effects ) =
                        AsciiCollab.webSocketMessage (Coord.xy 1000 800) (listToBytes [ 0, 172, 99 ]) loaded
                in
                ( ( outdated.connection, List.length effects )
                , outdated |> AsciiCollab.tick True (Time.millisToPosix 100000) |> Tuple.mapFirst .connection
                , outdated |> AsciiCollab.webSocketsOpen [] |> Tuple.first |> .connection
                )
                    |> Expect.equal
                        ( ( AsciiCollab.Outdated 86, 1 )
                        , ( AsciiCollab.Outdated 86, [] )
                        , AsciiCollab.Disconnected { reason = "", retryAt = 0 }
                        )
            )
        ]
