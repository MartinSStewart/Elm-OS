module Email exposing
    ( Account
    , Job(..)
    , Message
    , Model
    , OutMsg(..)
    , Page(..)
    , Session
    , Stage(..)
    , Summary
    , audio
    , fieldStyle
    , init
    , link
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , serverFor
    , tick
    , tlsClosed
    , tlsData
    , tlsOpened
    , view
    , windowSizes
    )

{-| The email app: link an account, then list the inbox and read messages. Read only:
nothing is sent, deleted or marked as read (it uses EXAMINE and BODY.PEEK).

It speaks IMAP over TLS (port 993) with a user name and an app password. The host only
moves bytes (Effect.TlsOpen, host/init/src/tls\_socket.rs); the protocol is here, parsed
by Email.Imap. There is no connection kept open: each refresh or message opened is a
short session that logs in, reads what it needs and leaves.

The password is kept in the Model, so it is saved with the rest of it on the data disk,
not encrypted. Gmail and Outlook only accept an app password, not the account's
own, and Outlook.com has turned that off for many accounts.

-}

import App
import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Encode
import Color exposing (Color)
import Coord exposing (Coord)
import Effect exposing (Effect)
import Email.Imap
import Email.Types
import Email.Uid
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity exposing (Quantity)
import SeqDict exposing (SeqDict)
import Sprite
import TextInput
import Ui
import UiId exposing (UiId)
import Units
import WebViewer
import WebViewer.Page
import WebViewer.Types


type alias Model =
    { account : Maybe Account
    , inbox : List Summary

    -- How many messages the inbox had when it was listed last, of which `inbox` has the
    -- newest.
    , total : Int

    -- The messages read, by UID, so that they open at once. Those that leave `inbox` go.
    , read : SeqDict Email.Uid.Uid Message
    , page : Page
    , session : Maybe Session
    , sessionCount : Int

    -- A message was opened while the inbox was being listed: list it again afterwards.
    , listDue : Bool
    , error : Maybe String
    }


type alias Account =
    { server : String
    , address : String
    , password : String
    }


type alias Summary =
    { uid : Email.Uid.Uid
    , from : String
    , subject : String
    , date : String
    , seen : Bool
    }


{-| The list, or a message in it by its UID. What was read of it is in `read`; `failed` is
why it couldn't be.
-}
type Page
    = InboxPage
    | MessagePage { uid : Email.Uid.Uid, failed : Maybe String }


{-| A message's text, as the website viewer shows a page, and the names of the files with
it. A picture is only its alternative text (`pictures`): fetching it would tell the sender
that the message was read.
-}
type alias Message =
    { blocks : List WebViewer.Types.Block
    , pictures : Array String
    , attachments : List String
    }


{-| One trip to the server: connect, log in, read, leave.
-}
type alias Session =
    { id : Effect.TlsId
    , job : Job
    , stage : Stage
    , buffer : String
    , exists : Int
    , results : List Email.Imap.Fetched
    , startedAt : Maybe Int
    }


type Job
    = ListInbox
    | ListOlder
    | ReadMessage Email.Uid.Uid


type Stage
    = Connecting
    | WaitingForGreeting
    | LoggingIn
    | Selecting
    | Fetching


init : Model
init =
    { account = Nothing
    , inbox = []
    , total = 0
    , read = SeqDict.empty
    , page = InboxPage
    , session = Nothing
    , sessionCount = 0
    , listDue = False
    , error = Nothing
    }


{-| A session that has gone this long (ms) without finishing has hung.
-}
timeoutMs : Int
timeoutMs =
    60000


{-| How many of the newest messages are listed, and how many more at a time after that.
-}
inboxSize : Int
inboxSize =
    50


{-| How much of a message's body is fetched (bytes).
-}
bodyLimit : Int
bodyLimit =
    200000


imapPort : Int
imapPort =
    993


{-| The IMAP server for an address, from the part after the @ when it is one of the
well-known providers, otherwise `imap.` and that.
-}
serverFor : String -> String
serverFor address =
    let
        domain : String
        domain =
            String.split "@" address
                |> List.drop 1
                |> List.head
                |> Maybe.withDefault ""
                |> String.trim
                |> String.toLower
    in
    case domain of
        "gmail.com" ->
            "imap.gmail.com"

        "googlemail.com" ->
            "imap.gmail.com"

        "outlook.com" ->
            "outlook.office365.com"

        "hotmail.com" ->
            "outlook.office365.com"

        "live.com" ->
            "outlook.office365.com"

        "icloud.com" ->
            "imap.mail.me.com"

        "me.com" ->
            "imap.mail.me.com"

        "yahoo.com" ->
            "imap.mail.yahoo.com"

        "gmx.com" ->
            "imap.gmx.com"

        "gmx.net" ->
            "imap.gmx.net"

        "fastmail.com" ->
            "imap.fastmail.com"

        _ ->
            "imap." ++ domain



-- UPDATE


{-| Links this account and loads its inbox.
-}
link : Account -> Model -> ( Model, List Effect )
link account model =
    startSession
        ListInbox
        { model | account = Just account, inbox = [], total = 0, read = SeqDict.empty, page = InboxPage }


{-| What the email app asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | Host (List Effect)
    | -- The form's next box takes the keys.
      FocusField Email.Types.Field


toOutMsg : ( Model, List Effect ) -> ( Model, OutMsg )
toOutMsg ( model, effects ) =
    ( model
    , if List.isEmpty effects then
        NoOutMsg

      else
        Host effects
    )


{-| The window opened: look for new mail.
-}
onAppOpen : App.Event Email.Types.UiId -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    case model.session of
        Just _ ->
            ( model, NoOutMsg )

        Nothing ->
            listInbox model |> toOutMsg


onAppClose : App.Event Email.Types.UiId -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Model
audio =
    App.NoAppAudio


{-| A click on one of the app's elements. The Link button needs the text typed in the
form's boxes, which Ui keeps.
-}
onClick : App.Event Email.Types.UiId -> Email.Types.UiId -> Model -> ( Model, OutMsg )
onClick event uiId model =
    case uiId of
        Email.Types.LinkButton ->
            linkTyped event model

        _ ->
            click uiId model |> toOutMsg


{-| In the form's boxes, Enter links the account and Tab goes to the next box. In a
message, Escape goes back to the list, and the left and right arrows to the newer and
older message. Ctrl+R looks for new mail.
-}
onKey : App.Event Email.Types.UiId -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    case model.account of
        Nothing ->
            case event.focus of
                Just (Email.Types.InputField field) ->
                    if event.ctrl then
                        ( model, NoOutMsg )

                    else if press.key == Keyboard.Enter then
                        linkTyped event model

                    else if press.key == Keyboard.Tab then
                        ( model, FocusField (nextField field) )

                    else
                        ( model, NoOutMsg )

                _ ->
                    ( model, NoOutMsg )

        Just _ ->
            if event.ctrl then
                if press.key == Keyboard.Character "r" && not press.repeat then
                    listInbox model |> toOutMsg

                else
                    ( model, NoOutMsg )

            else
                case press.key of
                    Keyboard.Escape ->
                        click Email.Types.BackButton model |> toOutMsg

                    Keyboard.ArrowLeft ->
                        click Email.Types.NewerButton model |> toOutMsg

                    Keyboard.ArrowRight ->
                        click Email.Types.OlderButton model |> toOutMsg

                    _ ->
                        ( model, NoOutMsg )


{-| There are no sliders to move.
-}
onSlide : App.Event Email.Types.UiId -> Email.Types.UiId -> Float -> Model -> ( Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Email.Types.UiId -> Email.Types.UiId -> String -> Model -> ( Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


nextField : Email.Types.Field -> Email.Types.Field
nextField field =
    case field of
        Email.Types.AddressField ->
            Email.Types.PasswordField

        Email.Types.PasswordField ->
            Email.Types.ServerField

        Email.Types.ServerField ->
            Email.Types.AddressField


{-| Links the account the form describes, if the address and password are filled in.
-}
linkTyped : App.Event Email.Types.UiId -> Model -> ( Model, OutMsg )
linkTyped event model =
    let
        typed : Email.Types.Field -> String
        typed field =
            Ui.getTextInput (UiId.Email (Email.Types.InputField field)) event |> .current |> .text |> String.trim

        address : String
        address =
            typed Email.Types.AddressField

        password : String
        password =
            Ui.getTextInput (UiId.Email (Email.Types.InputField Email.Types.PasswordField)) event
                |> .current
                |> .text
    in
    if String.contains "@" address && not (String.isEmpty password) then
        link
            { server =
                case typed Email.Types.ServerField of
                    "" ->
                        serverFor address

                    server ->
                        server
            , address = address
            , password = password
            }
            model
            |> toOutMsg

    else
        ( { model | error = Just "Type your email address and an app password." }, NoOutMsg )


{-| The style of the form's box `field`.
-}
fieldStyle : Email.Types.Field -> TextInput.Style
fieldStyle field =
    case field of
        Email.Types.PasswordField ->
            passwordStyle

        _ ->
            inputStyle


click : Email.Types.UiId -> Model -> ( Model, List Effect )
click uiId model =
    case uiId of
        Email.Types.RefreshButton ->
            listInbox model

        Email.Types.SignOutButton ->
            let
                ( model2, effects ) =
                    closeSession model
            in
            ( { model2
                | account = Nothing
                , inbox = []
                , total = 0
                , read = SeqDict.empty
                , page = InboxPage
                , listDue = False
                , error = Nothing
              }
            , effects
            )

        Email.Types.BackButton ->
            ( { model | page = InboxPage }, [] )

        Email.Types.MessageButton uid ->
            openMessage uid model

        Email.Types.OlderMessagesButton ->
            case model.session of
                Just _ ->
                    -- It is listing already, or a message is loading.
                    ( model, [] )

                Nothing ->
                    startSession ListOlder model

        Email.Types.NewerButton ->
            openNeighbour .newer model

        Email.Types.OlderButton ->
            openNeighbour .older model

        Email.Types.InputField _ ->
            ( model, [] )

        Email.Types.LinkButton ->
            ( model, [] )

        Email.Types.ListViewport ->
            ( model, [] )

        Email.Types.MessageViewport _ ->
            ( model, [] )

        Email.Types.MessageLink ->
            -- Main opens it in the website viewer.
            ( model, [] )


{-| Lists the inbox, once the message being fetched is there if one is.
-}
listInbox : Model -> ( Model, List Effect )
listInbox model =
    case Maybe.map .job model.session of
        Just (ReadMessage _) ->
            ( { model | listDue = True }, [] )

        Just ListInbox ->
            startSession ListInbox model

        Just ListOlder ->
            startSession ListInbox model

        Nothing ->
            startSession ListInbox model


{-| Shows a message, fetching it if it wasn't read before.
-}
openMessage : Email.Uid.Uid -> Model -> ( Model, List Effect )
openMessage uid model =
    let
        opened : Model
        opened =
            { model | page = MessagePage { uid = uid, failed = Nothing } }
    in
    if SeqDict.member uid model.read then
        ( opened, [] )

    else
        startSession (ReadMessage uid) opened


openNeighbour :
    ({ newer : Maybe Email.Uid.Uid, older : Maybe Email.Uid.Uid } -> Maybe Email.Uid.Uid)
    -> Model
    -> ( Model, List Effect )
openNeighbour which model =
    case model.page of
        MessagePage { uid } ->
            case which (neighbours uid model.inbox) of
                Just other ->
                    openMessage other model

                Nothing ->
                    ( model, [] )

        InboxPage ->
            ( model, [] )


{-| The messages above and below this one in the list.
-}
neighbours : Email.Uid.Uid -> List Summary -> { newer : Maybe Email.Uid.Uid, older : Maybe Email.Uid.Uid }
neighbours uid inbox =
    case inbox of
        first :: second :: rest ->
            if first.uid == uid then
                { newer = Nothing, older = Just second.uid }

            else if second.uid == uid then
                { newer = Just first.uid, older = List.head rest |> Maybe.map .uid }

            else
                neighbours uid (second :: rest)

        _ ->
            { newer = Nothing, older = Nothing }


closeSession : Model -> ( Model, List Effect )
closeSession model =
    case model.session of
        Just session ->
            ( { model | session = Nothing }, [ Effect.TlsClose session.id ] )

        Nothing ->
            ( model, [] )


startSession : Job -> Model -> ( Model, List Effect )
startSession job model =
    case model.account of
        Just account ->
            let
                -- Before it is closed.
                wasListing : Bool
                wasListing =
                    Maybe.map .job model.session == Just ListInbox

                ( model2, closing ) =
                    closeSession model

                id : Effect.TlsId
                id =
                    Effect.TlsId ("email-" ++ String.fromInt (model2.sessionCount + 1))
            in
            ( { model2
                | sessionCount = model2.sessionCount + 1
                , listDue =
                    case job of
                        ListInbox ->
                            False

                        ListOlder ->
                            model2.listDue

                        ReadMessage _ ->
                            model2.listDue || wasListing
                , error = Nothing
                , session =
                    Just
                        { id = id
                        , job = job
                        , stage = Connecting
                        , buffer = ""
                        , exists = 0
                        , results = []
                        , startedAt = Nothing
                        }
              }
            , closing ++ [ Effect.TlsOpen { id = id, host = account.server, portNumber = imapPort } ]
            )

        Nothing ->
            ( model, [] )


tlsOpened : Effect.TlsId -> Model -> Model
tlsOpened id model =
    case model.session of
        Just session ->
            if session.id == id then
                { model | session = Just { session | stage = WaitingForGreeting } }

            else
                model

        Nothing ->
            model


tlsClosed : Effect.TlsId -> String -> Model -> Model
tlsClosed id reason model =
    case model.session of
        Just session ->
            if session.id == id then
                fail ("The connection closed: " ++ reason) model

            else
                model

        Nothing ->
            model


{-| Sessions that take too long end.
-}
tick : Int -> Model -> ( Model, List Effect )
tick now model =
    case model.session of
        Just session ->
            case session.startedAt of
                Nothing ->
                    ( { model | session = Just { session | startedAt = Just now } }, [] )

                Just startedAt ->
                    if now - startedAt > timeoutMs then
                        ( fail "The server took too long to answer." model, [ Effect.TlsClose session.id ] )

                    else
                        ( model, [] )

        Nothing ->
            ( model, [] )


{-| The session ends with `error`.
-}
fail : String -> Model -> Model
fail error model =
    case model.session of
        Just session ->
            { model
                | session = Nothing
                , listDue = False
                , error = Just error
                , page =
                    case session.job of
                        ReadMessage uid ->
                            case model.page of
                                MessagePage page ->
                                    if page.uid == uid then
                                        MessagePage { page | failed = Just error }

                                    else
                                        model.page

                                InboxPage ->
                                    model.page

                        ListInbox ->
                            model.page

                        ListOlder ->
                            model.page
            }

        Nothing ->
            model


tlsData : Effect.TlsId -> Bytes -> Model -> ( Model, List Effect )
tlsData id bytes model =
    case model.session of
        Just session ->
            if session.id == id then
                process
                    { model | session = Just { session | buffer = session.buffer ++ Email.Imap.bytesToString bytes } }

            else
                ( model, [] )

        Nothing ->
            ( model, [] )


{-| Acts on each complete response in the session's buffer.
-}
process : Model -> ( Model, List Effect )
process model =
    processHelp (Maybe.map (\session -> String.length session.buffer) model.session |> Maybe.withDefault 0) model


{-| A response has at least a character.
-}
processHelp : Int -> Model -> ( Model, List Effect )
processHelp stepsLeft model =
    if stepsLeft <= 0 then
        ( model, [] )

    else
        case model.session of
            Just session ->
                case Email.Imap.nextResponse session.buffer of
                    Just ( response, rest ) ->
                        let
                            ( model2, effects ) =
                                respond response { model | session = Just { session | buffer = rest } }

                            ( model3, more ) =
                                processHelp (stepsLeft - 1) model2
                        in
                        ( model3, effects ++ more )

                    Nothing ->
                        ( model, [] )

            Nothing ->
                ( model, [] )


command : Session -> String -> Effect
command session text =
    Effect.TlsSend { id = session.id, data = Bytes.Encode.encode (Bytes.Encode.string (text ++ "\u{000D}\n")) }


respond : Email.Imap.Response -> Model -> ( Model, List Effect )
respond response model =
    case ( model.session, model.account ) of
        ( Just session, Just account ) ->
            case session.stage of
                Connecting ->
                    ( model, [] )

                WaitingForGreeting ->
                    case response of
                        Email.Imap.Untagged _ ->
                            ( { model | session = Just { session | stage = LoggingIn } }
                            , [ command
                                    session
                                    ("a1 LOGIN "
                                        ++ Email.Imap.quote account.address
                                        ++ " "
                                        ++ Email.Imap.quote account.password
                                    )
                              ]
                            )

                        _ ->
                            ( model, [] )

                LoggingIn ->
                    case response of
                        Email.Imap.Tagged "a1" Email.Imap.StatusOk _ ->
                            ( { model | session = Just { session | stage = Selecting } }
                            , [ command session "a2 EXAMINE INBOX" ]
                            )

                        Email.Imap.Tagged "a1" _ message ->
                            endWithError ("Couldn't log in: " ++ String.trim message) session model

                        _ ->
                            ( model, [] )

                Selecting ->
                    case response of
                        Email.Imap.Untagged ((Email.Imap.Text line) :: _) ->
                            case String.words line of
                                [ "*", count, "EXISTS" ] ->
                                    ( { model
                                        | session =
                                            Just
                                                { session | exists = String.toInt count |> Maybe.withDefault 0 }
                                      }
                                    , []
                                    )

                                _ ->
                                    ( model, [] )

                        Email.Imap.Tagged "a2" Email.Imap.StatusOk _ ->
                            startFetch session model

                        Email.Imap.Tagged "a2" _ message ->
                            endWithError ("Couldn't open the inbox: " ++ String.trim message) session model

                        _ ->
                            ( model, [] )

                Fetching ->
                    case response of
                        Email.Imap.Untagged pieces ->
                            case Email.Imap.fetched pieces of
                                Just fetched ->
                                    ( { model | session = Just { session | results = fetched :: session.results } }
                                    , []
                                    )

                                Nothing ->
                                    ( model, [] )

                        Email.Imap.Tagged "a3" Email.Imap.StatusOk _ ->
                            finish session model

                        Email.Imap.Tagged "a3" _ message ->
                            endWithError ("Couldn't read the message: " ++ String.trim message) session model

                        _ ->
                            ( model, [] )

        _ ->
            ( model, [] )


headerFields : String
headerFields =
    "BODY.PEEK[HEADER.FIELDS (FROM SUBJECT DATE CONTENT-TYPE CONTENT-TRANSFER-ENCODING)]"


startFetch : Session -> Model -> ( Model, List Effect )
startFetch session model =
    let
        -- The messages at these places in the inbox (from 1, the oldest).
        list : Int -> Int -> ( Model, List Effect )
        list first last =
            if last < 1 then
                finish session model

            else
                ( { model | session = Just { session | stage = Fetching } }
                , [ command session
                        ("a3 FETCH "
                            ++ String.fromInt (max 1 first)
                            ++ ":"
                            ++ String.fromInt last
                            ++ " (UID FLAGS "
                            ++ headerFields
                            ++ ")"
                        )
                  ]
                )
    in
    case session.job of
        ListInbox ->
            list (session.exists - inboxSize + 1) session.exists

        ListOlder ->
            -- Any mail that came since the list was made moved these up by as many places,
            -- so that some of them may be in the list already.
            let
                last : Int
                last =
                    session.exists - List.length model.inbox
            in
            list (last - inboxSize + 1) last

        ReadMessage uid ->
            ( { model | session = Just { session | stage = Fetching } }
            , [ command session
                    ("a3 UID FETCH "
                        ++ String.fromInt (Email.Uid.toInt uid)
                        ++ " (UID FLAGS "
                        ++ headerFields
                        ++ " BODY.PEEK[TEXT]<0."
                        ++ String.fromInt bodyLimit
                        ++ ">)"
                    )
              ]
            )


endWithError : String -> Session -> Model -> ( Model, List Effect )
endWithError error session model =
    ( fail error model, [ Effect.TlsClose session.id ] )


{-| What the session was after has all come: show it and leave.
-}
finish : Session -> Model -> ( Model, List Effect )
finish session model =
    let
        leave : List Effect
        leave =
            [ command session "a4 LOGOUT", Effect.TlsClose session.id ]
    in
    case session.job of
        ListInbox ->
            let
                inbox : List Summary
                inbox =
                    newestFirst (List.map summary session.results)
            in
            ( { model
                | session = Nothing
                , inbox = inbox
                , total = session.exists
                , read = SeqDict.filter (\uid _ -> List.any (\s -> s.uid == uid) inbox || isOpen uid model) model.read
              }
            , leave
            )

        ListOlder ->
            ( { model
                | session = Nothing
                , inbox =
                    (model.inbox
                        ++ (List.map summary session.results
                                |> List.filter (\s -> not (List.any (\other -> other.uid == s.uid) model.inbox))
                           )
                    )
                        |> newestFirst
                , total = session.exists
              }
            , leave
            )

        ReadMessage uid ->
            let
                done : Model
                done =
                    { model | session = Nothing }

                ( next, listing ) =
                    if done.listDue then
                        startSession ListInbox done

                    else
                        ( done, [] )
            in
            case List.filter (\fetched -> fetched.uid == uid) session.results of
                fetched :: _ ->
                    ( { next
                        | read =
                            SeqDict.insert
                                uid
                                (Email.Imap.decodeBody (Email.Imap.parseHeaders fetched.header) fetched.text
                                    |> toMessage
                                )
                                next.read
                      }
                    , leave ++ listing
                    )

                [] ->
                    ( if isOpen uid next then
                        { next | page = MessagePage { uid = uid, failed = Just "The message is gone." } }

                      else
                        next
                    , leave ++ listing
                    )


newestFirst : List Summary -> List Summary
newestFirst summaries =
    List.sortBy (\s -> -(Email.Uid.toInt s.uid)) summaries


isOpen : Email.Uid.Uid -> Model -> Bool
isOpen uid model =
    case model.page of
        MessagePage page ->
            page.uid == uid

        InboxPage ->
            False


{-| A message's text as blocks: a plain one keeps its lines, and the web addresses in it are
links.
-}
toMessage : Email.Imap.Body -> Message
toMessage body =
    let
        plain : String -> Message
        plain text =
            { blocks =
                String.split "\n\n" text
                    |> List.indexedMap
                        (\index paragraph ->
                            WebViewer.Types.TextBlock
                                { kind = WebViewer.Types.Paragraph
                                , spaceBefore = index > 0
                                , spans = WebViewer.Page.linkedSpans paragraph
                                }
                        )
            , pictures = Array.empty
            , attachments = body.attachments
            }
    in
    case body.text of
        Email.Imap.PlainText text ->
            plain text

        Email.Imap.Html html ->
            let
                contents : WebViewer.Page.Contents
                contents =
                    WebViewer.Page.read "https://" html
            in
            { blocks = contents.blocks
            , pictures = List.map Tuple.second contents.images |> Array.fromList
            , attachments = body.attachments
            }

        Email.Imap.NoText ->
            plain "(This message has no text.)"


summary : Email.Imap.Fetched -> Summary
summary fetched =
    let
        headers : List ( String, String )
        headers =
            Email.Imap.parseHeaders fetched.header

        value : String -> String
        value name =
            List.filter (\( n, _ ) -> n == name) headers |> List.head |> Maybe.map Tuple.second |> Maybe.withDefault ""
    in
    { uid = fetched.uid
    , from = Email.Imap.displayAddress (value "from")
    , subject = Email.Imap.displayHeader (value "subject")
    , date = Email.Imap.displayDate (value "date")
    , seen = fetched.seen
    }



-- VIEW


{-| Only room for the window's border: what is in it goes to the screen's edge.
-}
windowPadding : Int
windowPadding =
    1


gap : Int
gap =
    8


{-| The style of the form's boxes (Main reads it to handle typing and the mouse).
-}
inputStyle : TextInput.Style
inputStyle =
    { font = Sprite.Sans Sprite.Regular, fontSize = Sprite.Small, width = Units.ui 320, masked = False }


{-| The password box hides what is typed.
-}
passwordStyle : TextInput.Style
passwordStyle =
    { inputStyle | masked = True }


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.HalfScreen [ Layout.QuarterScreen, Layout.EighthScreen ]


view : Coord Units.UiPixels -> Model -> Ui.Element UiId
view windowSize model =
    let
        width : Int
        width =
            Coord.xRaw windowSize - 2 * windowPadding
    in
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.NoBorderOrFill }
        ((case model.account of
            Nothing ->
                formView width model

            Just account ->
                case model.page of
                    InboxPage ->
                        inboxView windowSize width account model

                    MessagePage page ->
                        messageView windowSize width model page
         )
            |> Ui.fixed2
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


heading : String -> Ui.Element id
heading title =
    Ui.customText
        Sprite.Small
        [ { text = title, color = Color.textColor, font = Sprite.Sans Sprite.Bold, decorations = [], link = Nothing } ]


wrapped : Int -> Color -> String -> Ui.Element id
wrapped width color text =
    Ui.customTextWrapped
        Sprite.Small
        (Units.ui width)
        [ { text = text, color = color, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing } ]


formView : Int -> Model -> Ui.Element UiId
formView width model =
    let
        field : String -> Email.Types.Field -> TextInput.Style -> Ui.Element UiId
        field label field2 style =
            Ui.column
                2
                [ Ui.colorText Color.dimTextColor label
                , Ui.textInput { id = UiId.Email (Email.Types.InputField field2), style = style, isValid = True }
                ]
    in
    Ui.column
        gap
        [ heading "Email"
        , wrapped
            width
            Color.textColor
            "Link an email account to read its messages. This app only reads: it can't send, delete or change anything."
        , field "Email address" Email.Types.AddressField inputStyle
        , field "App password" Email.Types.PasswordField passwordStyle
        , field "IMAP server (leave empty to guess from the address)" Email.Types.ServerField inputStyle
        , Ui.button { id = UiId.Email Email.Types.LinkButton, pad = Ui.padXY 6 0 } (Ui.text "Link account")
        , case model.session of
            Just _ ->
                Ui.colorText Color.dimTextColor "Connecting..."

            Nothing ->
                case model.error of
                    Just error ->
                        wrapped width Color.errorColor error

                    Nothing ->
                        Ui.empty
        , wrapped
            width
            Color.dimTextColor
            "Gmail and Outlook only accept an app password (not the account's own), which needs two-step verification turned on. The password is saved on this computer's data disk, not encrypted."
        ]


inboxView : Coord Units.UiPixels -> Int -> Account -> Model -> Ui.Element UiId
inboxView windowSize width account model =
    let
        refresh : Ui.Element UiId
        refresh =
            Ui.button { id = UiId.Email Email.Types.RefreshButton, pad = Ui.padXY 6 0 } (Ui.text "Refresh")

        signOut : Ui.Element UiId
        signOut =
            Ui.button { id = UiId.Email Email.Types.SignOutButton, pad = Ui.padXY 6 0 } (Ui.text "Unlink")

        header : Ui.Element UiId
        header =
            Ui.column
                gap
                [ Ui.row gap [ heading "Email", Ui.colorText Color.dimTextColor account.address ]
                , Ui.rowFromLeft
                    gap
                    [ Ui.fixed2 refresh, Ui.fixed2 signOut, status model ]
                    { width = Just width, height = Nothing }
                ]
    in
    Ui.column
        gap
        [ header
        , (if List.isEmpty model.inbox && model.session == Nothing && model.error == Nothing then
            Ui.text "The inbox is empty."

           else
            Ui.column
                0
                (List.map (\s -> summaryView width (s.seen || SeqDict.member s.uid model.read) s) model.inbox
                    ++ (if model.total > List.length model.inbox then
                            [ olderMessages model ]

                        else
                            []
                       )
                )
          )
            |> Ui.left (Units.ui width)
            |> scrolling (UiId.Email Email.Types.ListViewport) windowSize (Coord.yRaw (Ui.size header))
        ]


{-| Under the last message, when the inbox has more.
-}
olderMessages : Model -> Ui.Element UiId
olderMessages model =
    Ui.el
        { pad = Ui.padXY 0 gap, style = Ui.NoBorderOrFill }
        (Ui.row
            gap
            [ Ui.button
                { id = UiId.Email Email.Types.OlderMessagesButton, pad = Ui.padXY 6 0 }
                (Ui.text "Older messages")
            , Ui.colorText
                Color.dimTextColor
                (case Maybe.map .job model.session of
                    Just ListOlder ->
                        "Loading..."

                    _ ->
                        String.fromInt (List.length model.inbox) ++ " of " ++ String.fromInt model.total
                )
            ]
        )


status : Model -> Ui.TargetSize -> Ui.Element UiId
status model =
    case model.session of
        Just _ ->
            Ui.colorText2 Color.dimTextColor "Loading..."

        Nothing ->
            case model.error of
                Just error ->
                    Ui.ellipsisText2 { color = Color.errorColor, font = Sprite.Sans Sprite.Regular } error

                Nothing ->
                    Ui.fixed2 Ui.empty


{-| A message in the list, in bold until it was read: here, or anywhere else (`seen`).
-}
summaryView : Int -> Bool -> Summary -> Ui.Element UiId
summaryView width isRead summary2 =
    let
        dateWidth : Quantity Int Units.UiPixels
        dateWidth =
            Sprite.textSize Sprite.Small (Sprite.Sans Sprite.Regular) "00 May 0000" |> Coord.x

        fromWidth : Int
        fromWidth =
            min 200 (width // 4)

        font : Sprite.Font
        font =
            if isRead then
                Sprite.Sans Sprite.Regular

            else
                Sprite.Sans Sprite.Bold

        subjectWidth : Int
        subjectWidth =
            width - fromWidth - Quantity.unwrap dateWidth - 3 * gap
    in
    Ui.leftAndRight
        (Units.ui width)
        (Ui.row
            gap
            [ Ui.left (Units.ui fromWidth)
                (Ui.customText Sprite.Small
                    [ { text = Sprite.ellipsis Sprite.Small font (Units.ui fromWidth) summary2.from
                      , color = Color.textColor
                      , font = font
                      , decorations = []
                      , link = Nothing
                      }
                    ]
                )
            , Ui.customText Sprite.Small
                [ { text = Sprite.ellipsis Sprite.Small font (Units.ui subjectWidth) summary2.subject
                  , color = Color.textColor
                  , font = font
                  , decorations = []
                  , link = Nothing
                  }
                ]
            ]
        )
        (Ui.right { width = dateWidth } (Ui.colorText Color.dimTextColor summary2.date))
        |> Ui.customButton
            { id = UiId.Email (Email.Types.MessageButton summary2.uid)
            , pad = Ui.padXY 0 2
            , inFront = []
            , style = Ui.NoBorderOrFill
            , borderAndFillFocus = Ui.BorderOnly { borderWidth = 2, borderColor = Color.highlightColor }
            }


messageView : Coord Units.UiPixels -> Int -> Model -> { uid : Email.Uid.Uid, failed : Maybe String } -> Ui.Element UiId
messageView windowSize width model page =
    let
        summary2 : Maybe Summary
        summary2 =
            List.filter (\s -> s.uid == page.uid) model.inbox |> List.head

        { newer, older } =
            neighbours page.uid model.inbox

        button : Email.Types.UiId -> String -> Bool -> Ui.TargetSize -> Ui.Element UiId
        button id label enabled =
            Ui.button2
                { id = UiId.Email id, pad = Ui.padXY 6 0 }
                (Ui.colorText2
                    (if enabled then
                        Color.textColor

                     else
                        Color.dimTextColor
                    )
                    label
                )

        header : Ui.Element UiId
        header =
            Ui.column
                gap
                [ Ui.rowFromLeft
                    gap
                    [ button Email.Types.BackButton "< Inbox" True
                    , button Email.Types.NewerButton "Newer" (newer /= Nothing)
                    , button Email.Types.OlderButton "Older" (older /= Nothing)
                    , Ui.ellipsisText2
                        { color = Color.textColor, font = Sprite.Sans Sprite.Bold }
                        (Maybe.map .subject summary2 |> Maybe.withDefault "")
                    ]
                    { width = Just width, height = Nothing }
                , case summary2 of
                    Just s ->
                        Ui.colorText Color.dimTextColor (s.from ++ ", " ++ s.date)

                    Nothing ->
                        Ui.empty
                ]
    in
    Ui.column
        gap
        [ header
        , (case ( SeqDict.get page.uid model.read, page.failed ) of
            ( Just message, _ ) ->
                messageBody message { width = Just width, height = Nothing }

            ( Nothing, Just error ) ->
                wrapped width Color.errorColor error

            ( Nothing, Nothing ) ->
                Ui.colorText Color.dimTextColor "Loading..."
          )
            |> Ui.left (Units.ui width)
            |> scrolling (UiId.Email (Email.Types.MessageViewport page.uid)) windowSize (Coord.yRaw (Ui.size header))
        ]


messageBody : Message -> Ui.TargetSize -> Ui.Element UiId
messageBody message =
    let
        dim : String -> Ui.TargetSize -> Ui.Element UiId
        dim text =
            Ui.colorText2 Color.dimTextColor text

        viewBlock : WebViewer.Types.Block -> Ui.TargetSize -> Ui.Element UiId
        viewBlock block =
            case block of
                WebViewer.Types.TextBlock text ->
                    WebViewer.textBlock (UiId.Email Email.Types.MessageLink) text

                WebViewer.Types.ImageBlock index ->
                    case Array.get index message.pictures |> Maybe.withDefault "" of
                        "" ->
                            Ui.fixed2 Ui.empty

                        name ->
                            dim ("[" ++ name ++ "]")
    in
    Ui.column2
        0
        ((case message.attachments of
            [] ->
                []

            names ->
                [ dim ("Files with it, which can't be opened here: " ++ String.join ", " names)
                , Ui.fixed2 (Ui.text " ")
                ]
         )
            ++ List.map viewBlock message.blocks
        )


{-| Content in a viewport that reaches from below the header (`headerHeight` high) to
the bottom of the App.
-}
scrolling : UiId -> Coord Units.UiPixels -> Int -> Ui.Element UiId -> Ui.Element UiId
scrolling viewportId windowSize headerHeight content =
    Ui.viewport
        { id = viewportId
        , viewportHeight = Units.ui (Coord.yRaw windowSize - 2 * windowPadding - headerHeight - gap)
        }
        content
