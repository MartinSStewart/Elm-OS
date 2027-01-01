module Reddit.Messages exposing
    ( ChatLogin
    , ChatMessage
    , Conversation
    , Event
    , EventId
    , MailBox(..)
    , MessageId
    , PrivateMessage
    , Room
    , RoomId
    , UserId
    , chatTokenBody
    , chatTokenUrl
    , conversations
    , csrfToken
    , decodeChatLogin
    , decodeChatToken
    , decodeHistory
    , decodeMailBox
    , decodeSync
    , historyUrl
    , loginBody
    , loginUrl
    , mailBoxUrl
    , mergeHistory
    , mergeSync
    , messageBlocks
    , roomTitle
    , sortedRooms
    , syncUrl
    , userName
    )

{-| A person's messages on Reddit, of both kinds. Read only.

  - The private messages of before 2025, when Reddit replaced them with chat: its JSON
    still has them in the boxes `messages` and `sent`, for the login cookie.
  - Chat, which is a Matrix server of Reddit's own. The cookie gets a token from
    reddit.com (as its chat page does), the chat server takes that token for a login of
    its own, and then Matrix's "sync" gives the chats.

See <https://spec.matrix.org/latest/client-server-api/>

-}

import Json.Decode
import Json.Encode
import Links
import SeqDict exposing (SeqDict)
import SeqSet
import WebViewer.Page
import WebViewer.Types



-- PRIVATE MESSAGES


type MessageId
    = MessageId String


type MailBox
    = -- Conversations with messages received, their replies with them.
      ReceivedBox
      -- What the person sent.
    | SentBox


type alias PrivateMessage =
    { id : MessageId

    -- The first message of the conversation this one is in (its own id for that one).
    , first : MessageId
    , subject : String

    -- Names of users, or "r/name" for a subreddit's.
    , from : String
    , to : String
    , created : Int
    , body : List WebViewer.Types.Block
    }


type alias Conversation =
    { id : MessageId
    , other : String
    , subject : String

    -- The oldest first.
    , messages : List PrivateMessage
    , latest : Int
    }


oldHost : String
oldHost =
    "https://old.reddit.com"


{-| A page of one of the boxes; `after` is the last page's, for the next one.
-}
mailBoxUrl : MailBox -> Maybe String -> String
mailBoxUrl box after =
    oldHost
        ++ (case box of
                ReceivedBox ->
                    "/message/messages.json"

                SentBox ->
                    "/message/sent.json"
           )
        ++ "?raw_json=1&limit=100"
        ++ (case after of
                Just name ->
                    "&after=" ++ queryValue name

                Nothing ->
                    ""
           )


decodeMailBox : Json.Decode.Decoder { messages : List PrivateMessage, after : Maybe String }
decodeMailBox =
    Json.Decode.field "data"
        (Json.Decode.map2 (\messages after -> { messages = messages, after = after })
            decodeThings
            (Json.Decode.maybe (Json.Decode.field "after" Json.Decode.string))
        )


{-| SkipHaltCheck: the JSON it reads has only so many messages inside each other. The
private messages in a listing's "children", each with the replies under it.
-}
decodeThings : Json.Decode.Decoder (List PrivateMessage)
decodeThings =
    Json.Decode.field "children"
        (Json.Decode.list
            (Json.Decode.field "kind" Json.Decode.string
                |> Json.Decode.andThen
                    (\kind ->
                        -- "t4" is a message; anything else there is a comment.
                        if kind == "t4" then
                            Json.Decode.field "data"
                                (Json.Decode.map2 (::)
                                    decodePrivateMessage
                                    -- "" when there are none.
                                    (Json.Decode.oneOf
                                        [ Json.Decode.at [ "replies", "data" ] (Json.Decode.lazy (\() -> decodeThings))
                                        , Json.Decode.succeed []
                                        ]
                                    )
                                )

                        else
                            Json.Decode.succeed []
                    )
            )
        )
        |> Json.Decode.map List.concat


decodePrivateMessage : Json.Decode.Decoder PrivateMessage
decodePrivateMessage =
    Json.Decode.map7
        (\name first subject author subreddit ( to, created ) body ->
            { id = MessageId name
            , first = MessageId (Maybe.withDefault name first)
            , subject = subject
            , from =
                case author of
                    Just user ->
                        user

                    Nothing ->
                        "r/" ++ Maybe.withDefault "?" subreddit
            , to = to
            , created = created
            , body = body
            }
        )
        (Json.Decode.field "name" Json.Decode.string)
        (Json.Decode.maybe (Json.Decode.field "first_message_name" Json.Decode.string))
        (Json.Decode.oneOf [ Json.Decode.field "subject" Json.Decode.string, Json.Decode.succeed "" ])
        (Json.Decode.maybe (Json.Decode.field "author" Json.Decode.string))
        (Json.Decode.maybe (Json.Decode.field "subreddit" Json.Decode.string))
        (Json.Decode.map2 Tuple.pair
            (Json.Decode.oneOf [ Json.Decode.field "dest" Json.Decode.string, Json.Decode.succeed "" ])
            (Json.Decode.field "created_utc" (Json.Decode.map round Json.Decode.float))
        )
        (Json.Decode.oneOf [ Json.Decode.field "body_html" Json.Decode.string, Json.Decode.succeed "" ]
            |> Json.Decode.map
                (\html ->
                    if String.isEmpty html then
                        []

                    else
                        (WebViewer.Page.read "https://www.reddit.com/" html).blocks
                )
        )


{-| The messages as conversations, the one with the latest message first. `me` is the
logged in person's name, so that the other is named.
-}
conversations : Maybe String -> SeqDict MessageId PrivateMessage -> List Conversation
conversations me messages =
    let
        add : PrivateMessage -> SeqDict MessageId (List PrivateMessage) -> SeqDict MessageId (List PrivateMessage)
        add message grouped =
            SeqDict.update message.first
                (\group -> Just (message :: Maybe.withDefault [] group))
                grouped

        isMe : String -> Bool
        isMe name =
            Maybe.map String.toLower me == Just (String.toLower name)

        conversation : ( MessageId, List PrivateMessage ) -> Maybe Conversation
        conversation ( id, group ) =
            case List.sortBy .created group of
                first :: rest ->
                    Just
                        { id = id
                        , other =
                            if isMe first.from then
                                first.to

                            else
                                first.from
                        , subject = first.subject
                        , messages = first :: rest
                        , latest = List.foldl (\message newest -> max message.created newest) first.created rest
                        }

                [] ->
                    Nothing
    in
    SeqDict.values messages
        |> List.foldl add SeqDict.empty
        |> SeqDict.toList
        |> List.filterMap conversation
        |> List.sortBy (\each -> negate each.latest)



-- CHAT


type RoomId
    = RoomId String


type UserId
    = UserId String


type EventId
    = EventId String


{-| What the chat server gave for the token: kept, so that each look doesn't log in anew.
-}
type alias ChatLogin =
    { accessToken : String, userId : UserId }


type alias ChatMessage =
    { id : EventId
    , sender : UserId

    -- Seconds since 1970.
    , sent : Int
    , text : String
    }


type alias Room =
    { name : Maybe String
    , members : SeqDict UserId String

    -- Who else is in it, when the server says so without listing the members.
    , heroes : List UserId

    -- The oldest first.
    , messages : List ChatMessage

    -- What gets the messages before these; Nothing when these are from the start.
    , before : Maybe String

    -- A message request, not accepted yet.
    , invited : Bool
    }


{-| Reddit's chat page gets its token with this, and a token against forgery that the
cookie and the body both hold: any one will do for a client that isn't a web page. A login
that has run out gets a token too, which the chat's own login then refuses.
-}
csrfToken : String
csrfToken =
    "c4f1e2a9b7d35086a1c9e4f07b2d6358"


chatTokenUrl : String
chatTokenUrl =
    "https://www.reddit.com/svc/shreddit/token"


chatTokenBody : String
chatTokenBody =
    Json.Encode.encode 0 (Json.Encode.object [ ( "csrf_token", Json.Encode.string csrfToken ) ])


decodeChatToken : Json.Decode.Decoder String
decodeChatToken =
    Json.Decode.field "token" Json.Decode.string


chatHost : String
chatHost =
    "https://matrix.redditspace.com/_matrix/client/v3"


loginUrl : String
loginUrl =
    chatHost ++ "/login"


loginBody : String -> String
loginBody token =
    Json.Encode.encode 0
        (Json.Encode.object
            [ ( "type", Json.Encode.string "com.reddit.token" )
            , ( "token", Json.Encode.string token )
            , ( "initial_device_display_name", Json.Encode.string "Elm OS" )
            ]
        )


decodeChatLogin : Json.Decode.Decoder ChatLogin
decodeChatLogin =
    Json.Decode.map2 ChatLogin
        (Json.Decode.field "access_token" Json.Decode.string)
        (Json.Decode.field "user_id" (Json.Decode.map UserId Json.Decode.string))


{-| All the chats, each with its latest 30 messages and the members who wrote them. The
filter is this JSON, percent-encoded:

    {"presence":{"types":[]},"room":{"timeline":{"limit":30},"state":{"lazy_load_members":true}}}

-}
syncUrl : String
syncUrl =
    chatHost
        ++ "/sync?timeout=0&filter=%7B%22presence%22%3A%7B%22types%22%3A%5B%5D%7D%2C%22room%22%3A%7B%22timeline%22%3A%7B%22limit%22%3A30%7D%2C%22state%22%3A%7B%22lazy_load_members%22%3Atrue%7D%7D%7D"


{-| The messages before `from` of a chat.
-}
historyUrl : RoomId -> String -> String
historyUrl (RoomId room) from =
    -- A room's id ("!abc:reddit.com") is fine in an address as it is.
    chatHost ++ "/rooms/" ++ room ++ "/messages?dir=b&limit=50&from=" ++ queryValue from


{-| A value to put in an address after "?", with the characters that would end it or be
read as others percent-encoded.
-}
queryValue : String -> String
queryValue value =
    value
        |> String.replace "%" "%25"
        |> String.replace "+" "%2B"
        |> String.replace "&" "%26"
        |> String.replace "=" "%3D"
        |> String.replace "#" "%23"
        |> String.replace " " "%20"


{-| What one event of a chat says.
-}
type Event
    = Said ChatMessage
    | Joined UserId String
    | Named String
    | Another


decodeEvent : Json.Decode.Decoder Event
decodeEvent =
    Json.Decode.field "type" Json.Decode.string
        |> Json.Decode.andThen
            (\kind ->
                if kind == "m.room.message" then
                    Json.Decode.map4
                        (\id sender sent text -> Said { id = id, sender = sender, sent = sent, text = text })
                        (Json.Decode.field "event_id" (Json.Decode.map EventId Json.Decode.string))
                        (Json.Decode.field "sender" (Json.Decode.map UserId Json.Decode.string))
                        (Json.Decode.field
                            "origin_server_ts"
                            (Json.Decode.map (\ms -> floor (ms / 1000)) Json.Decode.float)
                        )
                        (Json.Decode.field "content"
                            (Json.Decode.map2 saidText
                                (Json.Decode.oneOf
                                    [ Json.Decode.field "msgtype" Json.Decode.string, Json.Decode.succeed "" ]
                                )
                                -- A deleted message has none, and is left out.
                                (Json.Decode.field "body" Json.Decode.string)
                            )
                        )

                else if kind == "m.room.member" then
                    Json.Decode.map2 Joined
                        (Json.Decode.field "state_key" (Json.Decode.map UserId Json.Decode.string))
                        (Json.Decode.at [ "content", "displayname" ] Json.Decode.string)

                else if kind == "m.room.name" then
                    Json.Decode.map Named (Json.Decode.at [ "content", "name" ] Json.Decode.string)

                else
                    Json.Decode.succeed Another
            )


{-| Pictures and files aren't shown, but it says one was sent.
-}
saidText : String -> String -> String
saidText kind body =
    if kind == "m.image" then
        "[picture] " ++ body

    else if kind == "m.video" then
        "[video] " ++ body

    else if kind == "m.audio" then
        "[sound] " ++ body

    else if kind == "m.file" then
        "[file] " ++ body

    else
        body


{-| The events in a list, leaving out any that can't be read.
-}
decodeEvents : List String -> Json.Decode.Decoder (List Event)
decodeEvents path =
    Json.Decode.oneOf
        [ Json.Decode.at path (Json.Decode.list (Json.Decode.oneOf [ decodeEvent, Json.Decode.succeed Another ]))
        , Json.Decode.succeed []
        ]


emptyRoom : Room
emptyRoom =
    { name = Nothing, members = SeqDict.empty, heroes = [], messages = [], before = Nothing, invited = False }


{-| The room with these events added, as events that come after what it has.
-}
addEvents : List Event -> Room -> Room
addEvents events room =
    let
        add : Event -> Room -> Room
        add event soFar =
            case event of
                Said message ->
                    { soFar | messages = message :: soFar.messages }

                Joined user name ->
                    { soFar | members = SeqDict.insert user name soFar.members }

                Named name ->
                    if name == "" then
                        { soFar | name = Nothing }

                    else
                        { soFar | name = Just name }

                Another ->
                    soFar

        -- Its messages are the newest first while the events are added.
        added : Room
        added =
            List.foldl add { room | messages = List.reverse room.messages } events
    in
    { added | messages = unique (List.reverse added.messages) }


unique : List ChatMessage -> List ChatMessage
unique messages =
    List.foldr
        (\message ( seen, kept ) ->
            if SeqSet.member message.id seen then
                ( seen, kept )

            else
                ( SeqSet.insert message.id seen, message :: kept )
        )
        ( SeqSet.empty, [] )
        messages
        |> Tuple.second


{-| What a "sync" says of one room: its events, what gets older messages when it left some
out, who else is in it, and whether it is a request.
-}
type alias SentAs =
    { room : RoomId
    , events : List Event
    , before : Maybe String
    , heroes : List UserId
    , invited : Bool
    }


decodeSync : Json.Decode.Decoder (List SentAs)
decodeSync =
    let
        rooms : String -> Json.Decode.Decoder a -> Json.Decode.Decoder (List ( String, a ))
        rooms kind room =
            Json.Decode.oneOf
                [ Json.Decode.at [ "rooms", kind ] (Json.Decode.keyValuePairs room)
                , Json.Decode.succeed []
                ]

        joined : Json.Decode.Decoder { events : List Event, before : Maybe String, heroes : List UserId }
        joined =
            Json.Decode.map4
                (\state timeline before heroes -> { events = state ++ timeline, before = before, heroes = heroes })
                (decodeEvents [ "state", "events" ])
                (decodeEvents [ "timeline", "events" ])
                (Json.Decode.oneOf
                    [ Json.Decode.at [ "timeline", "limited" ] Json.Decode.bool
                        |> Json.Decode.andThen
                            (\limited ->
                                if limited then
                                    Json.Decode.maybe (Json.Decode.at [ "timeline", "prev_batch" ] Json.Decode.string)

                                else
                                    Json.Decode.succeed Nothing
                            )
                    , Json.Decode.succeed Nothing
                    ]
                )
                (Json.Decode.oneOf
                    [ Json.Decode.at
                        [ "summary", "m.heroes" ]
                        (Json.Decode.list (Json.Decode.map UserId Json.Decode.string))
                    , Json.Decode.succeed []
                    ]
                )
    in
    Json.Decode.map2
        (\join invite ->
            List.map
                (\( id, room ) ->
                    { room = RoomId id
                    , events = room.events
                    , before = room.before
                    , heroes = room.heroes
                    , invited = False
                    }
                )
                join
                ++ List.map
                    (\( id, events ) ->
                        { room = RoomId id, events = events, before = Nothing, heroes = [], invited = True }
                    )
                    invite
        )
        (rooms "join" joined)
        (rooms "invite" (decodeEvents [ "invite_state", "events" ]))


{-| The chats after a "sync" (a whole one, so chats it doesn't have are gone). What
older messages had been loaded is kept when it joins on to the new ones.
-}
mergeSync : List SentAs -> SeqDict RoomId Room -> SeqDict RoomId Room
mergeSync sent old =
    List.foldl
        (\each rooms ->
            let
                fresh : Room
                fresh =
                    addEvents
                        each.events
                        { emptyRoom | heroes = each.heroes, before = each.before, invited = each.invited }

                room : Room
                room =
                    case SeqDict.get each.room old of
                        Just kept ->
                            if
                                List.any
                                    (\message -> List.any (\other -> other.id == message.id) kept.messages)
                                    fresh.messages
                            then
                                { fresh
                                    | messages = unique (kept.messages ++ fresh.messages)
                                    , members = SeqDict.union fresh.members kept.members
                                    , before = kept.before
                                }

                            else
                                fresh

                        Nothing ->
                            fresh
            in
            SeqDict.insert each.room room rooms
        )
        SeqDict.empty
        sent


{-| The answer to `historyUrl`: its events (newest first), the members' among them, and
what gets the ones before these.
-}
decodeHistory : Json.Decode.Decoder { events : List Event, before : Maybe String }
decodeHistory =
    Json.Decode.map3
        (\state chunk end ->
            { events = state ++ List.reverse chunk
            , before =
                if List.isEmpty chunk then
                    Nothing

                else
                    end
            }
        )
        (decodeEvents [ "state" ])
        (decodeEvents [ "chunk" ])
        (Json.Decode.maybe (Json.Decode.field "end" Json.Decode.string))


mergeHistory : { events : List Event, before : Maybe String } -> Room -> Room
mergeHistory history room =
    let
        older : Room
        older =
            addEvents history.events { emptyRoom | members = room.members }
    in
    { room
        | messages = unique (older.messages ++ room.messages)
        , members = older.members
        , before = history.before
    }


{-| Chats with the latest message first.
-}
sortedRooms : SeqDict RoomId Room -> List ( RoomId, Room )
sortedRooms rooms =
    SeqDict.toList rooms
        |> List.sortBy
            (\( _, room ) ->
                case List.reverse room.messages of
                    latest :: _ ->
                        negate latest.sent

                    [] ->
                        0
            )


{-| A user's name, or their id's first part when no name has come.
-}
userName : Room -> UserId -> String
userName room (UserId id) =
    case SeqDict.get (UserId id) room.members of
        Just name ->
            name

        Nothing ->
            String.split ":" id |> List.head |> Maybe.withDefault id |> String.replace "@" ""


{-| What a chat is called: its name, or who else is in it.
-}
roomTitle : Maybe UserId -> Room -> String
roomTitle me room =
    case room.name of
        Just name ->
            name

        Nothing ->
            let
                others : List UserId
                others =
                    SeqDict.keys room.members
                        ++ room.heroes
                        ++ List.map .sender room.messages
                        |> List.filter (\user -> Just user /= me)
                        -- Each once, in the order first seen.
                        |> SeqSet.fromList
                        |> SeqSet.toList
            in
            if List.isEmpty others then
                "Chat"

            else
                String.join ", " (List.map (userName room) (List.take 4 others))


{-| A chat message's plain text as the blocks posts are drawn with, its addresses links.
-}
messageBlocks : String -> List WebViewer.Types.Block
messageBlocks text =
    String.lines text
        |> List.filter (\line -> String.trim line /= "")
        |> List.map
            (\line ->
                WebViewer.Types.TextBlock
                    { kind = WebViewer.Types.Paragraph
                    , spaceBefore = False
                    , spans =
                        List.map
                            (\piece -> { text = piece.text, style = WebViewer.Types.Plain, link = piece.link })
                            (Links.inText line)
                    }
            )
