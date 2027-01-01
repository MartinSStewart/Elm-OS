module EmailTest exposing (suite)

import Bytes exposing (Bytes)
import Bytes.Encode
import Effect exposing (Effect)
import Email
import Email.Imap
import Email.Types
import Email.Uid
import Expect
import Keyboard
import SeqDict
import Test exposing (Test)
import TestEvent


bytes : String -> Bytes
bytes text =
    Bytes.Encode.encode (Bytes.Encode.string text)


crlf : String -> String
crlf =
    String.replace "\n" "\u{000D}\n"


account : Email.Account
account =
    { server = "imap.example.com", address = "me@example.com", password = "p\"w" }


{-| What the program sent on the connection, as text.
-}
sent : List Effect -> List String
sent effects =
    List.filterMap
        (\effect ->
            case effect of
                Effect.TlsSend { data } ->
                    Just (String.trim (Email.Imap.bytesToString data))

                _ ->
                    Nothing
        )
        effects


{-| Feeds the server's text to the session, a few bytes at a time.
-}
feed : String -> ( Email.Model, List Effect ) -> ( Email.Model, List Effect )
feed text ( model, effects ) =
    let
        chunks : List String
        chunks =
            chunk 7 text
    in
    List.foldl
        (\piece ( model2, effects2 ) ->
            Email.tlsData (Effect.TlsId "email-1") (bytes piece) model2 |> Tuple.mapSecond (\more -> effects2 ++ more)
        )
        ( model, effects )
        chunks


chunk : Int -> String -> List String
chunk size text =
    if String.isEmpty text then
        []

    else
        String.left size text :: chunk size (String.dropLeft size text)


press : Email.Types.UiId -> Email.Model -> Email.Model
press uiId model =
    Email.onClick TestEvent.event uiId model |> Tuple.first


{-| An account whose inbox was listed, with these messages.
-}
inboxOf : List Int -> Email.Model
inboxOf uids =
    Email.link account Email.init
        |> Tuple.first
        |> serve (List.map (\uid -> fetchedMessage uid "") uids)
        |> Tuple.first


{-| The server's side of the session going on: it logs in, and answers the fetch with this.
-}
serve : List String -> Email.Model -> ( Email.Model, List Effect )
serve responses model =
    serveExists (List.length responses) responses model


serveExists : Int -> List String -> Email.Model -> ( Email.Model, List Effect )
serveExists exists responses model =
    let
        id : Effect.TlsId
        id =
            Maybe.map .id model.session |> Maybe.withDefault (Effect.TlsId "")
    in
    List.foldl
        (\text ( model2, effects ) ->
            Email.tlsData id (Bytes.Encode.encode (Bytes.Encode.string text)) model2
                |> Tuple.mapSecond (\more -> effects ++ more)
        )
        ( Email.tlsOpened id model, [] )
        [ crlf "* OK ready\n"
        , crlf "a1 OK logged in\n"
        , crlf ("* " ++ String.fromInt exists ++ " EXISTS\na2 OK done\n")
        , String.concat responses ++ crlf "a3 OK done\n"
        ]


fetchedMessage : Int -> String -> String
fetchedMessage uid text =
    crlf
        ("* 1 FETCH (UID "
            ++ String.fromInt uid
            ++ " FLAGS () BODY[HEADER.FIELDS (FROM)] {"
            ++ String.fromInt (String.length header2)
            ++ "}\n"
        )
        ++ header2
        ++ crlf (" BODY[TEXT]<0> {" ++ String.fromInt (String.length text) ++ "}\n")
        ++ text
        ++ crlf ")\n"


{-| How many connections are opened.
-}
opens : List Effect -> Int
opens effects =
    List.filter
        (\effect ->
            case effect of
                Effect.TlsOpen _ ->
                    True

                _ ->
                    False
        )
        effects
        |> List.length


header1 : String
header1 =
    crlf
        "From: =?UTF-8?Q?Bj=C3=B6rn?= <bjorn@example.com>\nSubject: =?UTF-8?B?SGVsbG8gd29ybGQ=?=\nDate: Wed, 19 Nov 2026 10:03:00 +0000\n\n"


header2 : String
header2 =
    crlf "From: \"Ann\" <ann@example.com>\nSubject: Second\n  line\nDate: Tue, 18 Nov 2026 09:00:00 +0000\n\n"


suite : Test
suite =
    Test.describe "Email"
        [ Test.test "lists the inbox over a session that arrives in pieces"
            (\_ ->
                let
                    ( model, effects ) =
                        Email.link account Email.init
                            |> (\( m, e ) -> ( Email.tlsOpened (Effect.TlsId "email-1") m, e ))
                            |> feed (crlf "* OK ready\n")
                            |> feed (crlf "* CAPABILITY IMAP4rev1\na1 OK logged in\n")
                            |> feed (crlf "* 2 EXISTS\na2 OK [READ-ONLY] done\n")
                            |> feed
                                ("* 1 FETCH (UID 11 FLAGS (\\Seen) BODY[HEADER.FIELDS (FROM SUBJECT DATE)] {"
                                    ++ String.fromInt (String.length header2)
                                    ++ "}\u{000D}\n"
                                    ++ header2
                                    ++ ")\u{000D}\n"
                                    ++ "* 2 FETCH (UID 12 FLAGS () BODY[HEADER.FIELDS (FROM SUBJECT DATE)] {"
                                    ++ String.fromInt (String.length header1)
                                    ++ "}\u{000D}\n"
                                    ++ header1
                                    ++ ")\u{000D}\n"
                                    ++ "a3 OK done\u{000D}\n"
                                )
                in
                Expect.equal
                    ( sent effects
                    , List.map
                        (\s -> { uid = s.uid, from = s.from, subject = s.subject, date = s.date, seen = s.seen })
                        model.inbox
                    , model.session
                    )
                    ( [ "a1 LOGIN \"me@example.com\" \"p\\\"w\""
                      , "a2 EXAMINE INBOX"
                      , "a3 FETCH 1:2 (UID FLAGS BODY.PEEK[HEADER.FIELDS (FROM SUBJECT DATE CONTENT-TYPE CONTENT-TRANSFER-ENCODING)])"
                      , "a4 LOGOUT"
                      ]
                    , [ { uid = Email.Uid.fromInt 12
                        , from = "Björn"
                        , subject = "Hello world"
                        , date = "19 Nov 2026"
                        , seen = False
                        }
                      , { uid = Email.Uid.fromInt 11
                        , from = "Ann"
                        , subject = "Second line"
                        , date = "18 Nov 2026"
                        , seen = True
                        }
                      ]
                    , Nothing
                    )
            )
        , Test.test "a wrong password shows the server's reason"
            (\_ ->
                let
                    ( model, _ ) =
                        Email.link account Email.init
                            |> (\( m, e ) -> ( Email.tlsOpened (Effect.TlsId "email-1") m, e ))
                            |> feed (crlf "* OK ready\n")
                            |> feed (crlf "a1 NO [AUTHENTICATIONFAILED] Invalid credentials\n")
                in
                Expect.equal
                    ( model.error, model.session )
                    ( Just "Couldn't log in: [AUTHENTICATIONFAILED] Invalid credentials", Nothing )
            )
        , Test.test "a session that hangs ends"
            (\_ ->
                let
                    ( model, _ ) =
                        Email.link account Email.init

                    ( model2, _ ) =
                        Email.tick 1000 model |> (\( m, _ ) -> Email.tick 100000 m)
                in
                Expect.equal ( model2.session, model2.error ) ( Nothing, Just "The server took too long to answer." )
            )
        , Test.test "a message opened while the inbox is listed comes first, then the list"
            (\_ ->
                let
                    ( reading, effects ) =
                        inboxOf [ 11, 12 ]
                            |> Email.onAppOpen TestEvent.event
                            |> Tuple.first
                            |> press (Email.Types.MessageButton (Email.Uid.fromInt 12))
                            |> serve [ fetchedMessage 12 "Hello" ]
                in
                ( List.map Email.Uid.toInt (SeqDict.keys reading.read), Maybe.map .job reading.session, opens effects )
                    |> Expect.equal ( [ 12 ], Just Email.ListInbox, 1 )
            )
        , Test.test "looking for new mail doesn't stop a message being fetched"
            (\_ ->
                inboxOf [ 11, 12 ]
                    |> press (Email.Types.MessageButton (Email.Uid.fromInt 12))
                    |> press Email.Types.RefreshButton
                    |> .session
                    |> Maybe.map .job
                    |> Expect.equal (Just (Email.ReadMessage (Email.Uid.fromInt 12)))
            )
        , Test.test "a message read before opens without the server"
            (\_ ->
                let
                    ( model, outMsg ) =
                        inboxOf [ 11, 12 ]
                            |> press (Email.Types.MessageButton (Email.Uid.fromInt 12))
                            |> serve [ fetchedMessage 12 "Hello" ]
                            |> Tuple.first
                            |> press Email.Types.BackButton
                            |> Email.onClick TestEvent.event (Email.Types.MessageButton (Email.Uid.fromInt 12))
                in
                ( model.page, outMsg )
                    |> Expect.equal
                        ( Email.MessagePage { uid = Email.Uid.fromInt 12, failed = Nothing }, Email.NoOutMsg )
            )
        , Test.test "the arrows go to the messages beside the one shown"
            (\_ ->
                let
                    pageAfter : Keyboard.Key -> Email.Page
                    pageAfter key =
                        inboxOf [ 11, 12, 13 ]
                            |> press (Email.Types.MessageButton (Email.Uid.fromInt 12))
                            |> Email.onKey TestEvent.event { key = key, repeat = False }
                            |> Tuple.first
                            |> .page
                in
                List.map pageAfter [ Keyboard.ArrowLeft, Keyboard.ArrowRight, Keyboard.Escape ]
                    |> Expect.equal
                        [ Email.MessagePage { uid = Email.Uid.fromInt 13, failed = Nothing }
                        , Email.MessagePage { uid = Email.Uid.fromInt 11, failed = Nothing }
                        , Email.InboxPage
                        ]
            )
        , Test.test "older messages go under the ones listed, without those that are there already"
            (\_ ->
                let
                    ( model, effects ) =
                        inboxOf [ 11, 12 ]
                            |> press Email.Types.OlderMessagesButton
                            -- One came since the list was made.
                            |> serveExists 61 [ fetchedMessage 10 "", fetchedMessage 11 "" ]
                in
                ( List.map (\summary -> Email.Uid.toInt summary.uid) model.inbox
                , model.total
                , List.filter (String.contains "FETCH 10:59 ") (sent effects) |> List.length
                )
                    |> Expect.equal ( [ 12, 11, 10 ], 61, 1 )
            )
        , Test.test "the server for an address"
            (\_ ->
                Expect.equal
                    (List.map Email.serverFor [ "a@gmail.com", "a@Fastmail.com", "a@mycompany.org" ])
                    [ "imap.gmail.com", "imap.fastmail.com", "imap.mycompany.org" ]
            )
        , Test.describe "Imap"
            [ Test.test "a literal waits for all its bytes"
                (\_ ->
                    Expect.equal
                        ( Email.Imap.nextResponse "* 1 FETCH (BODY[TEXT] {5}\u{000D}\nhel"
                        , Email.Imap.nextResponse "* 1 FETCH (BODY[TEXT] {5}\u{000D}\nhello)\u{000D}\nrest"
                        )
                        ( Nothing
                        , Just
                            ( Email.Imap.Untagged
                                [ Email.Imap.Text "* 1 FETCH (BODY[TEXT] "
                                , Email.Imap.Literal "hello"
                                , Email.Imap.Text ")"
                                ]
                            , "rest"
                            )
                        )
                )
            , Test.test "a tagged response"
                (\_ ->
                    Email.Imap.nextResponse "a2 NO nope\u{000D}\n"
                        |> Expect.equal (Just ( Email.Imap.Tagged "a2" Email.Imap.StatusNo "nope", "" ))
                )
            , Test.test "plain text body"
                (\_ ->
                    Email.Imap.decodeBody [] "Hello\u{000D}\nthere\u{000D}\n"
                        |> Expect.equal { text = Email.Imap.PlainText "Hello\nthere", attachments = [] }
                )
            , Test.test "quoted-printable UTF-8 body"
                (\_ ->
                    Email.Imap.decodeBody
                        [ ( "content-type", "text/plain; charset=utf-8" )
                        , ( "content-transfer-encoding", "quoted-printable" )
                        ]
                        "Gr=C3=BC=C3=9Fe, a long =\nline"
                        |> Expect.equal { text = Email.Imap.PlainText "Grüße, a long line", attachments = [] }
                )
            , Test.test "the plain part of a multipart message, base64"
                (\_ ->
                    Email.Imap.decodeBody
                        [ ( "content-type", "multipart/alternative; boundary=\"XX\"" ) ]
                        (crlf
                            "preamble\n--XX\nContent-Type: text/plain; charset=utf-8\nContent-Transfer-Encoding: base64\n\nSGVsbG8gd29ybGQh\n--XX\nContent-Type: text/html\n\n<p>Other</p>\n--XX--\n"
                        )
                        |> Expect.equal { text = Email.Imap.PlainText "Hello world!", attachments = [] }
                )
            , Test.test "the files with a message, and the HTML when the plain part is empty"
                (\_ ->
                    Email.Imap.decodeBody
                        [ ( "content-type", "multipart/mixed; boundary=\"XX\"" ) ]
                        (crlf
                            "--XX\nContent-Type: text/plain\n\n \n--XX\nContent-Type: text/html\n\n<p>Hi</p>\n--XX\nContent-Type: application/pdf\nContent-Disposition: attachment; filename=\"report.pdf\"\nContent-Transfer-Encoding: base64\n\nAAAA\n--XX\nContent-Type: image/png; name=logo.png\n\nAAAA\n--XX--\n"
                        )
                        |> Expect.equal
                            { text = Email.Imap.Html "<p>Hi</p>", attachments = [ "report.pdf", "logo.png" ] }
                )
            , Test.test "HTML only"
                (\_ ->
                    Email.Imap.decodeBody
                        [ ( "content-type", "text/html" ) ]
                        "<html><p>Two</p></html>"
                        |> Expect.equal { text = Email.Imap.Html "<html><p>Two</p></html>", attachments = [] }
                )
            ]
        ]
