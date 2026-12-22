module Email exposing
    ( Account
    , Job(..)
    , Message
    , MessageState(..)
    , Model
    , OutMsg(..)
    , Page(..)
    , Session
    , Stage(..)
    , Summary
    , fieldStyle
    , init
    , link
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onTextInput
    , serverFor
    , tick
    , tlsClosed
    , tlsData
    , tlsOpened
    , view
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
import Keyboard
import Quantity exposing (Quantity)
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
    , page : Page
    , session : Maybe Session
    , sessionCount : Int
    , error : Maybe String
    }


type alias Account =
    { server : String
    , address : String
    , password : String
    }


type alias Summary =
    { uid : Int
    , from : String
    , subject : String
    , date : String
    , seen : Bool
    }


type Page
    = InboxPage
    | MessagePage { uid : Int, state : MessageState }


type MessageState
    = MessageLoading
    | MessageLoaded Message
    | MessageFailed String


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
    { id : String
    , job : Job
    , stage : Stage
    , buffer : String
    , exists : Int
    , results : List Email.Imap.Fetched
    , startedAt : Maybe Int
    }


type Job
    = ListInbox
    | ReadMessage Int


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
    , page = InboxPage
    , session = Nothing
    , sessionCount = 0
    , error = Nothing
    }


{-| A session that has gone this long (ms) without finishing has hung.
-}
timeoutMs : Int
timeoutMs =
    60000


{-| How many of the newest messages the list shows.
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
            String.split "@" address |> List.drop 1 |> List.head |> Maybe.withDefault "" |> String.trim |> String.toLower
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
    startSession ListInbox { model | account = Just account, inbox = [], page = InboxPage }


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


onAppOpen : App.Event -> Model -> ( Model, OutMsg )
onAppOpen _ model =
    ( model, NoOutMsg )


onAppClose : App.Event -> Model -> ( Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| A click on one of the app's elements. The Link button needs the text typed in the
form's boxes, which Ui keeps.
-}
onClick : App.Event -> Email.Types.UiId -> Model -> ( Model, OutMsg )
onClick event uiId model =
    case uiId of
        Email.Types.LinkButton ->
            linkTyped event model

        _ ->
            click uiId model |> toOutMsg


{-| A key typed in the form's box that has the focus: Enter links the account, Tab goes
to the next box.
-}
onKey : App.Event -> App.KeyPress -> Model -> ( Model, OutMsg )
onKey event press model =
    case event.uiState.focus of
        Just (UiId.Email (Email.Types.InputField field)) ->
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


onTextInput : App.Event -> Email.Types.UiId -> String -> Model -> ( Model, OutMsg )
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
linkTyped : App.Event -> Model -> ( Model, OutMsg )
linkTyped event model =
    let
        typed : Email.Types.Field -> String
        typed field =
            Ui.getTextInput (UiId.Email (Email.Types.InputField field)) event.uiState |> .current |> .text |> String.trim

        address : String
        address =
            typed Email.Types.AddressField

        password : String
        password =
            Ui.getTextInput (UiId.Email (Email.Types.InputField Email.Types.PasswordField)) event.uiState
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
            startSession ListInbox { model | page = InboxPage }

        Email.Types.SignOutButton ->
            let
                ( model2, effects ) =
                    closeSession model
            in
            ( { model2 | account = Nothing, inbox = [], page = InboxPage, error = Nothing }, effects )

        Email.Types.BackButton ->
            ( { model | page = InboxPage }, [] )

        Email.Types.MessageButton uid ->
            startSession (ReadMessage uid) { model | page = MessagePage { uid = uid, state = MessageLoading } }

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
                ( model2, closing ) =
                    closeSession model

                id : String
                id =
                    "email-" ++ String.fromInt (model2.sessionCount + 1)
            in
            ( { model2
                | sessionCount = model2.sessionCount + 1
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


tlsOpened : String -> Model -> Model
tlsOpened id model =
    case model.session of
        Just session ->
            if session.id == id then
                { model | session = Just { session | stage = WaitingForGreeting } }

            else
                model

        Nothing ->
            model


tlsClosed : String -> String -> Model -> Model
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
                , error = Just error
                , page =
                    case ( session.job, model.page ) of
                        ( ReadMessage uid, MessagePage page ) ->
                            if page.uid == uid then
                                MessagePage { page | state = MessageFailed error }

                            else
                                model.page

                        _ ->
                            model.page
            }

        Nothing ->
            model


tlsData : String -> Bytes -> Model -> ( Model, List Effect )
tlsData id bytes model =
    case model.session of
        Just session ->
            if session.id == id then
                process { model | session = Just { session | buffer = session.buffer ++ Email.Imap.bytesToString bytes } }

            else
                ( model, [] )

        Nothing ->
            ( model, [] )


{-| Acts on each complete response in the session's buffer.
-}
process : Model -> ( Model, List Effect )
process model =
    case model.session of
        Just session ->
            case Email.Imap.nextResponse session.buffer of
                Just ( response, rest ) ->
                    let
                        ( model2, effects ) =
                            respond response { model | session = Just { session | buffer = rest } }

                        ( model3, more ) =
                            process model2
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
                            , [ command session ("a1 LOGIN " ++ Email.Imap.quote account.address ++ " " ++ Email.Imap.quote account.password) ]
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
                                    ( { model | session = Just { session | exists = String.toInt count |> Maybe.withDefault 0 } }, [] )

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
                                    ( { model | session = Just { session | results = fetched :: session.results } }, [] )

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
    case session.job of
        ListInbox ->
            if session.exists == 0 then
                finish session model

            else
                ( { model | session = Just { session | stage = Fetching } }
                , [ command session
                        ("a3 FETCH "
                            ++ String.fromInt (max 1 (session.exists - inboxSize + 1))
                            ++ ":"
                            ++ String.fromInt session.exists
                            ++ " (UID FLAGS "
                            ++ headerFields
                            ++ ")"
                        )
                  ]
                )

        ReadMessage uid ->
            ( { model | session = Just { session | stage = Fetching } }
            , [ command session
                    ("a3 UID FETCH "
                        ++ String.fromInt uid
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
            ( { model
                | session = Nothing
                , inbox = List.map summary session.results |> List.sortBy (\s -> -s.uid)
              }
            , leave
            )

        ReadMessage uid ->
            let
                state : MessageState
                state =
                    case List.filter (\fetched -> fetched.uid == uid) session.results of
                        fetched :: _ ->
                            Email.Imap.decodeBody (Email.Imap.parseHeaders fetched.header) fetched.text
                                |> toMessage
                                |> MessageLoaded

                        [] ->
                            MessageFailed "The message is gone."
            in
            ( { model
                | session = Nothing
                , page =
                    case model.page of
                        MessagePage page ->
                            if page.uid == uid then
                                MessagePage { page | state = state }

                            else
                                model.page

                        InboxPage ->
                            model.page
              }
            , leave
            )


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


windowPadding : Int
windowPadding =
    4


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


view : UiId -> Coord Units.UiPixels -> Model -> Ui.Element UiId
view closeApp windowSize model =
    let
        width : Int
        width =
            Coord.xRaw windowSize - 2 * windowPadding
    in
    Ui.el2
        { pad = Ui.padXY windowPadding windowPadding, style = Ui.windowBorderAndFill }
        ((case model.account of
            Nothing ->
                formView closeApp width model

            Just account ->
                case model.page of
                    InboxPage ->
                        inboxView closeApp windowSize width account model

                    MessagePage page ->
                        messageView windowSize width model page
         )
            |> Ui.fixed2
        )
        { width = Just (Coord.xRaw windowSize), height = Just (Coord.yRaw windowSize) }


heading : String -> Ui.Element id
heading title =
    Ui.customText Sprite.Small [ { text = title, color = Color.textColor, font = Sprite.Sans Sprite.Bold, decorations = [], link = Nothing } ]


wrapped : Int -> Color -> String -> Ui.Element id
wrapped width color text =
    Ui.customTextWrapped
        Sprite.Small
        (Units.ui width)
        [ { text = text, color = color, font = Sprite.Sans Sprite.Regular, decorations = [], link = Nothing } ]


formView : UiId -> Int -> Model -> Ui.Element UiId
formView closeApp width model =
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
        [ closeRow closeApp width "Email" Nothing
        , wrapped width Color.textColor "Link an email account to read its messages. This app only reads: it can't send, delete or change anything."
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


{-| The title with the window's Close button at the right, and `extra` to the left of it.
-}
closeRow : UiId -> Int -> String -> Maybe (Ui.Element UiId) -> Ui.Element UiId
closeRow closeApp width title extra =
    let
        close : Ui.Element UiId
        close =
            Ui.button { id = closeApp, pad = Ui.padXY 6 0 } (Ui.text "Close")
    in
    Ui.leftAndRight
        (Units.ui width)
        (Ui.row gap [ heading title, Maybe.withDefault Ui.empty extra ])
        (Ui.right { width = Coord.x (Ui.size close) } close)


inboxView : UiId -> Coord Units.UiPixels -> Int -> Account -> Model -> Ui.Element UiId
inboxView closeApp windowSize width account model =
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
                [ closeRow closeApp width "Email" (Just (Ui.colorText Color.dimTextColor account.address))
                , Ui.row gap [ refresh, signOut, status model ]
                ]
    in
    Ui.column
        gap
        [ header
        , (if List.isEmpty model.inbox && model.session == Nothing && model.error == Nothing then
            Ui.text "The inbox is empty."

           else
            Ui.column 0 (List.map (summaryView width) model.inbox)
          )
            |> Ui.left (Units.ui width)
            |> scrolling (UiId.Email Email.Types.ListViewport) windowSize (Coord.yRaw (Ui.size header))
        ]


status : Model -> Ui.Element UiId
status model =
    case model.session of
        Just _ ->
            Ui.colorText Color.dimTextColor "Loading..."

        Nothing ->
            case model.error of
                Just error ->
                    Ui.colorText Color.errorColor error

                Nothing ->
                    Ui.empty


summaryView : Int -> Summary -> Ui.Element UiId
summaryView width summary2 =
    let
        dateWidth : Quantity Int Units.UiPixels
        dateWidth =
            Sprite.textSize Sprite.Small (Sprite.Sans Sprite.Regular) "00 May 0000" |> Coord.x

        fromWidth : Int
        fromWidth =
            min 200 (width // 4)

        font : Sprite.Font
        font =
            if summary2.seen then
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


messageView : Coord Units.UiPixels -> Int -> Model -> { uid : Int, state : MessageState } -> Ui.Element UiId
messageView windowSize width model page =
    let
        summary2 : Maybe Summary
        summary2 =
            List.filter (\s -> s.uid == page.uid) model.inbox |> List.head

        back : Ui.Element UiId
        back =
            Ui.button { id = UiId.Email Email.Types.BackButton, pad = Ui.padXY 6 0 } (Ui.text "< Inbox")

        header : Ui.Element UiId
        header =
            Ui.column
                gap
                [ Ui.row
                    gap
                    [ back
                    , heading
                        (Sprite.ellipsis
                            Sprite.Small
                            (Sprite.Sans Sprite.Bold)
                            (Units.ui (width - Coord.xRaw (Ui.size back) - gap))
                            (Maybe.map .subject summary2 |> Maybe.withDefault "")
                        )
                    ]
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
        , (case page.state of
            MessageLoading ->
                Ui.colorText Color.dimTextColor "Loading..."

            MessageLoaded message ->
                messageBody message { width = Just width, height = Nothing }

            MessageFailed error ->
                wrapped width Color.errorColor error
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
