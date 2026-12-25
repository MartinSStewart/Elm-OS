module Code.NewApp exposing (NewApp, create)

{-| Makes a new app from a template: its three modules, and everything that wires it into
Elm OS. The Code app's "New app" button and `make new-app` (tools/new-app) both use this.

An app called "Stop watch" is the module StopWatch, with its elements' ids in
StopWatch.Types and its requests in StopWatch.Url, and it shows a text box and a button, which sends the text
to a server that sends it back. The wiring is in two modules:

  - UiId: a variant for its elements' ids in `UiId`, and one for the app in `App`.
  - Main: a field in `Model` and `init`, its `AppWiring` (`stopWatchApp`), and a line or
    branch in `allApps`, `click`, `elementChanged`, `appOf`, `dragSelect`, `signalApp`,
    `appAudio` and `appConfig`. For its request, a variant in `HttpRequestId`, and a branch in
    `httpRequestIdToString`, `stringToHttpRequestId` and `step` (HttpResponse).

The new code goes after what the last app has in each place. The modules are changed line
by line, which counts on them being formatted (Formatter), and the rest of their text stays
as it is. elm/tests/CodeNewAppTest.elm runs this on Elm OS's own Main and UiId, and `make
test-new-app` compiles the result, so changing how apps are wired up without changing
this fails the tests.

-}

import Compiler.IR.Source
import Compiler.Parse.Module
import Formatter
import Set exposing (Set)


{-| The new app's module, and the text of every module that is new or changed, by name.
-}
type alias NewApp =
    { module_ : String
    , modules : List ( String, String )
    }


{-| What the app is called in the places that name it, for "Stop watch":
-}
type alias Names =
    { -- As typed, the window's title: "Stop watch"
      title : String
    , -- Its module, and its variant in UiId: "StopWatch"
      module_ : String
    , -- Its field in Main's Model: "stopWatch"
      field : String
    , -- Its variant in UiId.App: "StopWatchApp"
      app : String
    , -- Its AppWiring in Main: "stopWatchApp"
      wiring : String
    , -- Its variant in Main's HttpRequestId: "StopWatchRequest"
      request : String
    }


{-| Makes the app called `name`, given the text of Main and UiId, and the names of every
module there is, the packages' too, as an app can't have those. `changedHere` are the modules
with local changes, which a place that can't be found is likely to come from. The error says
what to do about it.
-}
create : { main : String, uiId : String, moduleNames : List String, changedHere : List String } -> String -> Result String NewApp
create modules name =
    let
        main_ : List String
        main_ =
            String.lines (Formatter.flat modules.main)

        uiId : List String
        uiId =
            String.lines (Formatter.flat modules.uiId)
    in
    namesOf name
        |> Result.andThen (checkFree modules.moduleNames main_ uiId)
        |> Result.andThen
            (\names ->
                Result.map2
                    (\newMain newUiId ->
                        { module_ = names.module_
                        , modules =
                            [ ( names.module_, formatted (appModule names) )
                            , ( names.module_ ++ ".Types", formatted (typesModule names) )
                            , ( names.module_ ++ ".Url", formatted (urlModule names) )
                            , ( "Main", newMain )
                            , ( "UiId", newUiId )
                            ]
                        }
                    )
                    (wireMain names (appIdVariants uiId) (variantsOf "App" uiId) main_ |> Result.andThen (parsed "Main") |> Result.mapError (withLocalChanges modules.changedHere))
                    (wireUiId names uiId |> Result.andThen (parsed "UiId") |> Result.mapError (withLocalChanges modules.changedHere))
            )


{-| The problem with wiring an app up, and that local changes to Main or UiId may be why: they
can be from before the way apps are wired up last changed.
-}
withLocalChanges : List String -> String -> String
withLocalChanges changedHere problem =
    case List.filter (\name -> List.member name changedHere) [ "Main", "UiId" ] of
        [] ->
            problem

        changed ->
            problem
                ++ " There are local changes to "
                ++ String.join " and " changed
                ++ ", which may be the cause. Reverting them may fix it."


{-| A new module's text, formatted (which puts its imports in order, wherever its own name comes).
-}
formatted : String -> String
formatted text =
    Formatter.format text |> Maybe.withDefault text


{-| The changed module's text, if it still parses.
-}
parsed : String -> List String -> Result String String
parsed module_ lines =
    let
        text : String
        text =
            Formatter.flat (String.join "\n" lines)
    in
    case Compiler.Parse.Module.fromByteString Compiler.Parse.Module.Application text of
        Ok (Compiler.IR.Source.Module _) ->
            Ok text

        Err _ ->
            Err (module_ ++ " doesn't parse with the app wired up in it. If it didn't before either, fix that first.")



-- NAMES


{-| The longest name whose title fits in the template's window.
-}
maxNameLength : Int
maxNameLength =
    30


namesOf : String -> Result String Names
namesOf typed =
    let
        title : String
        title =
            String.trim typed

        module_ : String
        module_ =
            String.map
                (\c ->
                    if Char.isAlphaNum c then
                        c

                    else
                        ' '
                )
                title
                |> String.words
                |> List.map (mapFirst Char.toUpper)
                |> String.concat

        field : String
        field =
            mapFirst Char.toLower module_
    in
    if title == "" then
        Err "Type the app's name first."

    else if not (String.all (\c -> Char.isAlphaNum c || c == ' ' || c == '-' || c == '_') title) then
        Err "An app's name can only have the letters A to Z, digits, spaces, - and _, as its module is named after it."

    else if not (String.any Char.isAlpha (String.left 1 module_)) then
        Err "An app's name has to start with a letter, as its module is named after it."

    else if String.length title > maxNameLength then
        Err ("An app's name can be at most " ++ String.fromInt maxNameLength ++ " characters long.")

    else if Set.member field keywords then
        Err ("An app can't be called " ++ title ++ ", as " ++ field ++ " is a word of Elm's own.")

    else
        Ok { title = title, module_ = module_, field = field, app = module_ ++ "App", wiring = field ++ "App", request = module_ ++ "Request" }


mapFirst : (Char -> Char) -> String -> String
mapFirst change text =
    case String.uncons text of
        Just ( first, rest ) ->
            String.cons (change first) rest

        Nothing ->
            text


keywords : Set String
keywords =
    Set.fromList
        [ "if", "then", "else", "case", "of", "let", "in", "type", "module", "where", "import", "exposing", "as", "port" ]


{-| Whether nothing has the app's names yet. Modules' names are compared without upper and
lower case, as some computers' file systems do.
-}
checkFree : List String -> List String -> List String -> Names -> Result String Names
checkFree moduleNames main_ uiId names =
    let
        lower : String
        lower =
            String.toLower names.module_

        sameModule : String -> Bool
        sameModule name =
            String.toLower name == lower || String.startsWith (lower ++ ".") (String.toLower name)

        -- Of all of the module's types, as no two of them can have a variant of the same name.
        variants : List String
        variants =
            List.concatMap (\type_ -> variantsOf type_ uiId) [ "UiId", "App", "LazyKey" ]

        declaresValue : String -> Bool
        declaresValue name =
            List.any (\line -> String.startsWith (name ++ " ") line) main_

        fields : List String
        fields =
            case declaration "type alias Model =" main_ of
                Just found ->
                    List.drop found.first main_
                        |> List.take (found.last - found.first)
                        |> List.map (\line -> String.trim line |> dropStart "{ " |> dropStart ", ")

                Nothing ->
                    []
    in
    case List.filter sameModule moduleNames of
        taken :: _ ->
            Err ("There is a module called " ++ taken ++ " already. Pick another name for the app.")

        [] ->
            case List.filter (\variant -> List.member variant variants) [ names.module_, names.app ] of
                taken :: _ ->
                    Err ("The module UiId has a variant called " ++ taken ++ " already. Pick another name for the app.")

                [] ->
                    if List.any (String.startsWith (names.field ++ " :")) fields then
                        Err ("Main's Model has a field called " ++ names.field ++ " already. Pick another name for the app.")

                    else
                        case List.filter declaresValue [ names.field, names.wiring ] of
                            taken :: _ ->
                                Err ("Main has a function called " ++ taken ++ " already. Pick another name for the app.")

                            [] ->
                                if List.member names.request (variantsOf "HttpRequestId" main_) then
                                    Err ("Main has a variant called " ++ names.request ++ " already. Pick another name for the app.")

                                else
                                    Ok names


dropStart : String -> String -> String
dropStart start text =
    if String.startsWith start text then
        String.dropLeft (String.length start) text

    else
        text



-- WIRING


wireUiId : Names -> List String -> Result String (List String)
wireUiId names lines =
    addImport (names.module_ ++ ".Types") lines
        |> Result.andThen
            (inDeclaration "UiId"
                "type UiId"
                (\body ->
                    lastIndex (\line -> appIdVariant line /= Nothing) body
                        |> Maybe.map (\i -> insertAt (i + 1) [ "    | " ++ names.module_ ++ " " ++ names.module_ ++ ".Types.UiId" ] body)
                )
            )
        |> Result.andThen (inDeclaration "UiId" "type App" (\body -> Just (body ++ [ "    | " ++ names.app ])))


wireMain : Names -> List String -> List String -> List String -> Result String (List String)
wireMain names uiIdVariants appVariants lines =
    let
        id : String
        id =
            "UiId." ++ names.module_

        app : String
        app =
            "UiId." ++ names.app

        beforeLast : List String -> List String -> Maybe (List String)
        beforeLast new body =
            Just (insertAt (List.length body - 1) new body)

        -- Adds branches to a `case` on a UiId, or on an App, after the last app's.
        onUiId : String -> List String -> List String -> Result String (List String)
        onUiId function new =
            inDeclaration "Main" (function ++ " ") (addBranches uiIdVariants new)

        onApp : String -> List String -> List String -> Result String (List String)
        onApp function new =
            inDeclaration "Main" (function ++ " ") (addBranches appVariants new)
    in
    addImport names.module_ lines
        |> Result.andThen (addImport (names.module_ ++ ".Types"))
        |> Result.andThen (addImport (names.module_ ++ ".Url"))
        |> Result.andThen
            (inDeclaration "Main" "type alias Model =" (beforeLast [ "    , " ++ names.field ++ " : " ++ names.module_ ++ ".Model" ]))
        |> Result.andThen (inDeclaration "Main" "allApps =" (beforeLast [ "    , " ++ app ]))
        |> Result.andThen
            (inDeclaration "Main" "init =" (beforeLast [ "    , " ++ names.field ++ " = " ++ names.module_ ++ ".init" ]))
        |> Result.andThen
            (onUiId "click"
                [ "        " ++ id ++ " appId ->"
                , "            elementApp (" ++ names.wiring ++ " model) Clicked appId model"
                ]
            )
        |> Result.andThen
            (onUiId "elementChanged"
                [ "        " ++ id ++ " appId ->"
                , "            elementApp (" ++ names.wiring ++ " model) elementEvent appId model"
                ]
            )
        |> Result.andThen
            (onUiId "appOf"
                [ "        " ++ id ++ " _ ->"
                , "            Just " ++ app
                ]
            )
        |> Result.andThen
            (onUiId "dragSelect"
                [ "        " ++ id ++ " " ++ names.module_ ++ ".Types.TextInput ->"
                , "            dragSelectSingleLine " ++ names.module_ ++ ".textInputStyle focus mouse position model"
                , ""
                , "        " ++ id ++ " _ ->"
                , "            model"
                ]
            )
        |> Result.andThen
            (onApp "signalApp"
                [ "        " ++ app ++ " ->"
                , "            runSignal (" ++ names.wiring ++ " model) signal model"
                ]
            )
        |> Result.andThen
            (onApp "appAudio"
                [ "        " ++ app ++ " ->"
                , "            wiringAudio (" ++ names.wiring ++ " model)"
                ]
            )
        |> Result.andThen
            (onApp "appConfig"
                [ "        " ++ app ++ " ->"
                , "            { name = \"" ++ names.title ++ "\""
                , "            , view = \\size -> " ++ names.module_ ++ ".view size model." ++ names.field
                , "            , sizes = " ++ names.module_ ++ ".windowSizes"
                , "            }"
                ]
            )
        |> Result.andThen
            (inDeclaration "Main" "type HttpRequestId" (\body -> Just (body ++ [ "    | " ++ names.request ])))
        |> Result.andThen
            (inDeclaration "Main"
                "httpRequestIdToString "
                (\body -> Just (body ++ [ "", "        " ++ names.request ++ " ->", "            \"app_" ++ names.field ++ "\"" ]))
            )
        |> Result.andThen
            (inDeclaration "Main"
                "stringToHttpRequestId "
                (insertBefore "        _ ->" [ "        [ \"app\", \"" ++ names.field ++ "\" ] ->", "            Just " ++ names.request, "" ])
            )
        |> Result.andThen
            (inDeclaration "Main"
                "step "
                (insertBefore "                        GeoRequest ->"
                    [ "                        " ++ names.request ++ " ->"
                    , "                            ( { model | " ++ names.field ++ " = " ++ names.module_ ++ ".gotHttpResponse result model." ++ names.field ++ " }, [] )"
                    , ""
                    ]
                )
            )
        |> Result.andThen (addWiring names)


{-| Adds the app's AppWiring after the last one.
-}
addWiring : Names -> List String -> Result String (List String)
addWiring names lines =
    let
        lastWiring : Maybe String
        lastWiring =
            List.filter (String.contains " : Model -> AppWiring ") lines
                |> List.reverse
                |> List.head
                |> Maybe.andThen (\line -> List.head (String.words line))
    in
    case lastWiring of
        Just function ->
            inDeclaration "Main" (function ++ " ") (\body -> Just (body ++ [ "", "" ] ++ wiring names)) lines

        Nothing ->
            Err "Can't find an app's AppWiring in Main, to put the new app's after."


wiring : Names -> List String
wiring names =
    String.lines
        (fill names
            """@fieldApp : Model -> AppWiring @Module.Model @Module.Types.UiId @Module.OutMsg
@fieldApp _ =
    { app = UiId.@ModuleApp
    , frame = UiId.@Module @Module.Types.AppFrame
    , ownId =
        \\uiId ->
            case uiId of
                UiId.@Module appId ->
                    Just appId

                _ ->
                    Nothing
    , get = .@field
    , set = \\@field model -> { model | @field = @field }
    , audio = @Module.audio
    , noOutMsg = @Module.NoOutMsg
    , perform =
        \\outMsg model ->
            case outMsg of
                @Module.NoOutMsg ->
                    ( model, [] )

                @Module.Fetch url ->
                    ( model, [ httpGet @ModuleRequest (@Module.Url.toHttpUrl url) ] )
    , handlers =
        { onAppOpen = @Module.onAppOpen
        , onAppClose = @Module.onAppClose
        , onClick = @Module.onClick
        , onKey = @Module.onKey
        , onSlide = @Module.onSlide
        , onTextInput = @Module.onTextInput
        }
    }"""
        )



-- THE TEMPLATE


{-| Puts the app's names into some of its code.
-}
fill : Names -> String -> String
fill names text =
    text
        |> String.replace "@Module" names.module_
        |> String.replace "@field" names.field
        |> String.replace "@title" names.title


typesModule : Names -> String
typesModule names =
    fill names
        """module @Module.Types exposing (UiId(..))

{-| The ids of the @title app's elements: here rather than in @Module.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = -- The whole window: it gets the focus when a click in it gives it to nothing else.
      AppFrame
    | TextInput
    | Button
"""


urlModule : Names -> String
urlModule names =
    fill names
        """module @Module.Url exposing (Url(..), toHttpUrl)

{-| Everything the @title app asks servers for, and the only module of it that can say where a request
goes (see HttpUrl). A variant holds what is sent along, so what leaves the computer can be read here.
-}

import HttpUrl exposing (HttpUrl)


type Url
    = -- A server for trying things out, which answers with what it was sent.
      Echo String


toHttpUrl : Url -> HttpUrl
toHttpUrl url =
    HttpUrl.on
        [ "postman-echo.com" ]
        (case url of
            Echo text ->
                "https://postman-echo.com/get?text=" ++ HttpUrl.encode text
        )
"""


appModule : Names -> String
appModule names =
    fill names
        """module @Module exposing
    ( Model
    , OutMsg(..)
    , audio
    , gotHttpResponse
    , init
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , textInputStyle
    , view
    , windowSizes
    )

{-| The @title app. So far it is what every new app starts as: a text box, and a button that
sends what was typed to a server that sends it back (@Module.Url).
-}

import @Module.Types
import @Module.Url
import App
import Coord exposing (Coord)
import Effect
import Json.Decode
import Layout
import Nonempty exposing (Nonempty(..))
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units


{-| What the app remembers, also after a restart.
-}
type alias Model =
    { -- What is in the text box now.
      typed : String
    , -- What to show below it: what the server sent back.
      shown : String
    }


{-| What the app asks of the OS. Main does what each one says (`@fieldApp`).
-}
type OutMsg
    = NoOutMsg
    | -- The answer comes to `gotHttpResponse`.
      Fetch @Module.Url.Url


init : Model
init =
    { typed = "", shown = "" }



-- EVENTS (see App.Handlers)


{-| The window opened.
-}
onAppOpen : App.Event @Module.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


{-| The window closed.
-}
onAppClose : App.Event @Module.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| One of the app's elements was clicked.
-}
onClick : App.Event @Module.Types.UiId -> @Module.Types.UiId -> Model -> ( Model, OutMsg )
onClick _ id model =
    case id of
        @Module.Types.TextInput ->
            ( model, NoOutMsg )

        @Module.Types.Button ->
            ( { model | shown = "Sending..." }, Fetch (@Module.Url.Echo model.typed) )

        @Module.Types.AppFrame ->
            ( model, NoOutMsg )


{-| A key was pressed. With `NoOutMsg` it then goes to the text box, if that has the focus.
-}
onKey : App.Event @Module.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey _ _ model =
    ( model, NoOutMsg )


{-| A slider was moved: there are none so far (Ui.slider makes one).
-}
onSlide : App.Event @Module.Types.UiId -> @Module.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


{-| The text in the text box changed.
-}
onTextInput : App.Event @Module.Types.UiId -> @Module.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ id text model =
    case id of
        @Module.Types.TextInput ->
            ( { model | typed = text }, NoOutMsg )

        @Module.Types.Button ->
            ( model, NoOutMsg )

        @Module.Types.AppFrame ->
            ( model, NoOutMsg )


{-| The server's answer to a `Fetch`, or why there is none.
-}
gotHttpResponse : Result Effect.HttpError Effect.HttpResponse -> Model -> Model
gotHttpResponse result model =
    { model
        | shown =
            case result of
                Ok response ->
                    case
                        Effect.bodyToString response.body
                            |> Maybe.map (Json.Decode.decodeString (Json.Decode.at [ "args", "text" ] Json.Decode.string))
                    of
                        Just (Ok text) ->
                            "The server got: " ++ text

                        _ ->
                            Effect.httpErrorToString (Effect.badBody response)

                Err error ->
                    Effect.httpErrorToString error
    }



-- SOUND


{-| What the app plays: nothing so far. `App.AppAudio (\\model -> ...)` plays something, and gives the
app a volume slider in the app list.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio



-- VIEW


{-| How big the window can be: one or more of Layout.Size's.
-}
windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.EighthScreen []


{-| How the text box looks (Main reads it to select text with the mouse).
-}
textInputStyle : TextInput.Style
textInputStyle =
    { font = App.sans, fontSize = App.bodySize, width = Units.ui 250, masked = False }


view : Coord Units.UiPixels -> Model -> Ui.Element UiId
view windowSize model =
    App.smallWindow
        { id = UiId.@Module @Module.Types.AppFrame, title = "@title", size = windowSize }
        (\\size ->
            Ui.column
                8
                [ Ui.row
                    8
                    [ Ui.textInput
                        { id = UiId.@Module @Module.Types.TextInput, style = textInputStyle, isValid = True }
                    , Ui.button { id = UiId.@Module @Module.Types.Button, pad = Ui.padXY 8 3 } (Ui.text "Send")
                    ]
                , Ui.text (Sprite.ellipsis App.bodySize App.sans (Coord.x size) model.shown)
                ]
        )
"""



-- LINES


{-| The lines of a top level declaration (counted from 0, without its doc comment and
annotation), found by how its first line starts.
-}
declaration : String -> List String -> Maybe { first : Int, last : Int }
declaration start lines =
    let
        name : String
        name =
            String.trim start

        isStart : String -> Bool
        isStart line =
            (line == name || String.startsWith start line) && not (String.startsWith (name ++ " :") line)

        isIndentedOrBlank : String -> Bool
        isIndentedOrBlank line =
            line == "" || String.startsWith " " line
    in
    firstIndex isStart lines
        |> Maybe.map
            (\first ->
                let
                    body : List String
                    body =
                        takeWhile isIndentedOrBlank (List.drop (first + 1) lines)
                in
                { first = first
                , last =
                    case lastIndex (\line -> line /= "") body of
                        Just i ->
                            first + 1 + i

                        Nothing ->
                            first
                }
            )


{-| Changes the lines of one declaration of `module_` (`declaration`), if `change` finds
where.
-}
inDeclaration : String -> String -> (List String -> Maybe (List String)) -> List String -> Result String (List String)
inDeclaration module_ start change lines =
    let
        changed : Maybe (List String)
        changed =
            declaration start lines
                |> Maybe.andThen
                    (\{ first, last } ->
                        change (List.take (last + 1 - first) (List.drop first lines))
                            |> Maybe.map (\body -> List.take first lines ++ body ++ List.drop (last + 1) lines)
                    )
    in
    case changed of
        Just done ->
            Ok done

        Nothing ->
            Err
                ("Can't find where the new app goes in `"
                    ++ String.trim (String.replace "=" "" start)
                    ++ "` in "
                    ++ module_
                    ++ ". If apps are wired up in another way now, Code.NewApp has to change with it."
                )


{-| Adds branches to the `case` in a function (the outermost), after the last one for one of
`variants` of UiId's types.
-}
addBranches : List String -> List String -> List String -> Maybe (List String)
addBranches variants new body =
    let
        isBranch : String -> Bool
        isBranch line =
            List.any (\variant -> String.startsWith ("        UiId." ++ variant ++ " ") line) variants
    in
    lastIndex isBranch body
        |> Maybe.map
            (\last ->
                let
                    -- The branch's own lines, and the blank one after it (but for the last).
                    rest : List String
                    rest =
                        takeWhile (\line -> line == "" || String.startsWith "         " line) (List.drop (last + 1) body)

                    end : Int
                    end =
                        last + 1 + List.length rest
                in
                if end == List.length body then
                    body ++ [ "" ] ++ new

                else
                    insertAt end (new ++ [ "" ]) body
            )


{-| Adds lines before the first one that is this.
-}
insertBefore : String -> List String -> List String -> Maybe (List String)
insertBefore line new body =
    firstIndex (\other -> other == line) body |> Maybe.map (\i -> insertAt i new body)


{-| Imports a module, keeping the imports in order.
-}
addImport : String -> List String -> Result String (List String)
addImport module_ lines =
    let
        importsAfter : String -> Bool
        importsAfter line =
            case String.words line of
                "import" :: other :: _ ->
                    other > module_

                _ ->
                    False

        new : List String
        new =
            [ "import " ++ module_ ]
    in
    case ( firstIndex importsAfter lines, lastIndex (String.startsWith "import ") lines ) of
        ( Just i, _ ) ->
            Ok (insertAt i new lines)

        ( Nothing, Just last ) ->
            Ok (insertAt (last + 1) new lines)

        ( Nothing, Nothing ) ->
            Err ("Can't find where to import " ++ module_ ++ ".")


{-| The variants of one of UiId's types.
-}
variantsOf : String -> List String -> List String
variantsOf type_ lines =
    case declaration ("type " ++ type_) lines of
        Just { first, last } ->
            List.drop (first + 1) lines
                |> List.take (last - first)
                |> List.filterMap
                    (\line ->
                        case String.words line of
                            "=" :: variant :: _ ->
                                Just variant

                            "|" :: variant :: _ ->
                                Just variant

                            _ ->
                                Nothing
                    )

        Nothing ->
            []


{-| The variants of `UiId` that hold an app's ids: `Calculator Calculator.Types.UiId`.
-}
appIdVariants : List String -> List String
appIdVariants lines =
    List.filterMap appIdVariant lines


appIdVariant : String -> Maybe String
appIdVariant line =
    case String.words line of
        [ _, variant, ids ] ->
            if ids == variant ++ ".Types.UiId" then
                Just variant

            else
                Nothing

        _ ->
            Nothing


insertAt : Int -> List a -> List a -> List a
insertAt i new list =
    List.take i list ++ new ++ List.drop i list


firstIndex : (a -> Bool) -> List a -> Maybe Int
firstIndex matches list =
    firstIndexHelp matches 0 list


firstIndexHelp : (a -> Bool) -> Int -> List a -> Maybe Int
firstIndexHelp matches i list =
    case list of
        first :: rest ->
            if matches first then
                Just i

            else
                firstIndexHelp matches (i + 1) rest

        [] ->
            Nothing


lastIndex : (a -> Bool) -> List a -> Maybe Int
lastIndex matches list =
    firstIndex matches (List.reverse list)
        |> Maybe.map (\i -> List.length list - 1 - i)


takeWhile : (a -> Bool) -> List a -> List a
takeWhile matches list =
    takeWhileHelp matches [] list


takeWhileHelp : (a -> Bool) -> List a -> List a -> List a
takeWhileHelp matches taken list =
    case list of
        first :: rest ->
            if matches first then
                takeWhileHelp matches (first :: taken) rest

            else
                List.reverse taken

        [] ->
            List.reverse taken
