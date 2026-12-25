module Syncthing.Protocol exposing
    ( Block
    , FileInfo
    , Hello
    , Incoming
    , Message(..)
    , OfferedFolder
    , RequestId(..)
    , SharedFolder
    , Version
    , announcement
    , close
    , clusterConfig
    , discoveryPort
    , emptyIndex
    , fed
    , hello
    , incoming
    , ping
    , refuse
    , request
    )

{-| Syncthing's Block Exchange Protocol, version 1 (<https://docs.syncthing.net/specs/bep-v1.html>),
and its local discovery (<https://docs.syncthing.net/specs/localdisco-v4.html>): only what the
messages are, and not what to do about them, which is Syncthing.elm's.

A connection starts with a Hello each way. After that each message has a header before it, which
says its type and whether it is compressed.

Elm OS only receives files, so the messages it can send are few: there is none here that says
that a file changed or was deleted, so it can't do either to another device's files.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Syncthing.DeviceId
import Syncthing.FolderId
import Syncthing.Lz4
import Syncthing.Protobuf


type alias Hello =
    { deviceName : String }


{-| How often each device has changed a file: a version that has counted at least as far as
another for every device is as new or newer.
-}
type alias Version =
    List ( Syncthing.Protobuf.Long, Int )


{-| A block asked for, by the number the answer comes with.
-}
type RequestId
    = RequestId Int


type alias Block =
    { offset : Int, size : Int, hash : Bytes }


type alias FileInfo =
    { path : String
    , isFile : Bool
    , size : Int
    , -- Seconds since 1970.
      modified : Int
    , deleted : Bool
    , -- The device can't give this file.
      invalid : Bool
    , version : Version
    , sequence : Int
    , blocks : List Block
    }


{-| A folder in another device's ClusterConfig, with the devices that share it and what names
each one's list of files.
-}
type alias OfferedFolder =
    { id : Syncthing.FolderId.FolderId, label : String, devices : List ( Syncthing.DeviceId.DeviceId, Syncthing.Protobuf.Long ) }


{-| A folder in ours. `indexId` and `sequence` say how far into the other device's list of
files this one has got, so that it only sends what changed since.
-}
type alias SharedFolder =
    { id : Syncthing.FolderId.FolderId, label : String, indexId : Syncthing.Protobuf.Long, sequence : Int }


type Message
    = ClusterConfig (List OfferedFolder)
      -- All of a folder's files.
    | Index Syncthing.FolderId.FolderId (List FileInfo)
      -- Those that changed.
    | IndexUpdate Syncthing.FolderId.FolderId (List FileInfo)
      -- The request's id, and the bytes unless something is wrong.
    | Response RequestId (Result String Bytes)
    | Close String
      -- A request for a file, by its id.
    | Asked RequestId
      -- Nothing to do about: a ping, or how far the other device's downloads are.
    | Other



-- READING


{-| What has come and isn't read yet: the chunks (newest first), how long they are together,
and how long they have to be before there is a whole message.
-}
type alias Incoming =
    { chunks : List Bytes, size : Int, needed : Int, greeted : Bool }


incoming : Incoming
incoming =
    { chunks = [], size = 0, needed = 6, greeted = False }


{-| Longer messages than this break the connection. Syncthing sends lists of files in parts of
up to about a MB, and blocks are at most 16 MiB.
-}
maxMessage : Int
maxMessage =
    32 * 1024 * 1024


{-| More bytes came: what is left over after them, and the messages they completed. The first is
the Hello.
-}
fed : Bytes -> Incoming -> Result String { left : Incoming, hello : Maybe Hello, messages : List Message }
fed bytes before =
    let
        size : Int
        size =
            before.size + Bytes.width bytes

        chunks : List Bytes
        chunks =
            bytes :: before.chunks
    in
    if size < before.needed then
        Ok { left = { before | chunks = chunks, size = size }, hello = Nothing, messages = [] }

    else
        read (before.size + Bytes.width bytes + 1) before.greeted Nothing [] (Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.bytes (List.reverse chunks))))


read : Int -> Bool -> Maybe Hello -> List Message -> Bytes -> Result String { left : Incoming, hello : Maybe Hello, messages : List Message }
read stepsLeft greeted greeting messages buffer =
    let
        waitFor : Int -> Result String { left : Incoming, hello : Maybe Hello, messages : List Message }
        waitFor needed =
            Ok
                { left = { chunks = [ buffer ], size = Bytes.width buffer, needed = needed, greeted = greeted }
                , hello = greeting
                , messages = List.reverse messages
                }

        width : Int
        width =
            Bytes.width buffer
    in
    if stepsLeft <= 0 then
        waitFor 6

    else if not greeted then
        case at 0 (Bytes.Decode.map2 Tuple.pair (Bytes.Decode.unsignedInt32 Bytes.BE) (Bytes.Decode.unsignedInt16 Bytes.BE)) buffer of
            Just ( found, length ) ->
                if found /= magic then
                    Err "it doesn't speak Syncthing's protocol"

                else if width < 6 + length then
                    waitFor (6 + length)

                else
                    case part 6 length buffer |> Syncthing.Protobuf.decode of
                        Just fields ->
                            read (stepsLeft - 1) True (Just { deviceName = Syncthing.Protobuf.getString 1 fields }) messages (part (6 + length) (width - 6 - length) buffer)

                        Nothing ->
                            Err "its greeting is broken"

            Nothing ->
                waitFor 6

    else
        case at 0 (Bytes.Decode.unsignedInt16 Bytes.BE) buffer of
            Just headerLength ->
                case at (2 + headerLength) (Bytes.Decode.unsignedInt32 Bytes.BE) buffer of
                    Just length ->
                        let
                            start : Int
                            start =
                                2 + headerLength + 4
                        in
                        if length > maxMessage then
                            Err "it sent too long a message"

                        else if width < start + length then
                            waitFor (start + length)

                        else
                            case decodeMessage (part 2 headerLength buffer) (part start length buffer) of
                                Just message ->
                                    read (stepsLeft - 1) True greeting (message :: messages) (part (start + length) (width - start - length) buffer)

                                Nothing ->
                                    Err "it sent a broken message"

                    Nothing ->
                        waitFor (2 + headerLength + 4)

            Nothing ->
                waitFor 2


at : Int -> Bytes.Decode.Decoder a -> Bytes -> Maybe a
at offset decoder =
    Bytes.Decode.decode (Bytes.Decode.andThen (\_ -> decoder) (Bytes.Decode.bytes offset))


part : Int -> Int -> Bytes -> Bytes
part offset length bytes =
    at offset (Bytes.Decode.bytes length) bytes |> Maybe.withDefault nothing


nothing : Bytes
nothing =
    Bytes.Encode.encode (Bytes.Encode.sequence [])


magic : Int
magic =
    0x2EA7D90B


decodeMessage : Bytes -> Bytes -> Maybe Message
decodeMessage headerBytes body =
    case Syncthing.Protobuf.decode headerBytes of
        Just header ->
            (if Syncthing.Protobuf.getInt 2 header == 0 then
                Just body

             else
                at 0 (Bytes.Decode.unsignedInt32 Bytes.BE) body
                    |> Maybe.andThen
                        (\size ->
                            if size > maxMessage then
                                Nothing

                            else
                                Syncthing.Lz4.decompress size (part 4 (Bytes.width body - 4) body)
                        )
            )
                |> Maybe.andThen Syncthing.Protobuf.decode
                |> Maybe.map (toMessage (Syncthing.Protobuf.getInt 1 header))

        Nothing ->
            Nothing


toMessage : Int -> List ( Int, Syncthing.Protobuf.Value ) -> Message
toMessage kind fields =
    case kind of
        0 ->
            ClusterConfig (submessages offeredFolder 1 fields)

        1 ->
            Index (folderIn 1 fields) (submessages fileInfo 2 fields)

        2 ->
            IndexUpdate (folderIn 1 fields) (submessages fileInfo 2 fields)

        3 ->
            Asked (RequestId (Syncthing.Protobuf.getInt 1 fields))

        4 ->
            Response (RequestId (Syncthing.Protobuf.getInt 1 fields))
                (case Syncthing.Protobuf.getInt 3 fields of
                    0 ->
                        Ok (Syncthing.Protobuf.getBytes 2 fields)

                    2 ->
                        Err "the other device doesn't have it any more"

                    3 ->
                        Err "it is changing on the other device"

                    _ ->
                        Err "the other device couldn't read it"
                )

        7 ->
            Close (Syncthing.Protobuf.getString 1 fields)

        _ ->
            Other


submessages : (List ( Int, Syncthing.Protobuf.Value ) -> a) -> Int -> List ( Int, Syncthing.Protobuf.Value ) -> List a
submessages convert field fields =
    Syncthing.Protobuf.getMany field fields |> List.filterMap (\bytes -> Maybe.map convert (Syncthing.Protobuf.decode bytes))


folderIn : Int -> List ( Int, Syncthing.Protobuf.Value ) -> Syncthing.FolderId.FolderId
folderIn field fields =
    Syncthing.FolderId.fromString (Syncthing.Protobuf.getString field fields)


offeredFolder : List ( Int, Syncthing.Protobuf.Value ) -> OfferedFolder
offeredFolder fields =
    { id = folderIn 1 fields
    , label = Syncthing.Protobuf.getString 2 fields
    , devices =
        submessages
            (\device -> ( Syncthing.DeviceId.fromBytes (Syncthing.Protobuf.getBytes 1 device), Syncthing.Protobuf.getLong 8 device ))
            16
            fields
    }


fileInfo : List ( Int, Syncthing.Protobuf.Value ) -> FileInfo
fileInfo fields =
    { path = Syncthing.Protobuf.getString 1 fields
    , isFile = Syncthing.Protobuf.getInt 2 fields == 0
    , size = Syncthing.Protobuf.getInt 3 fields
    , modified = Syncthing.Protobuf.getInt 5 fields
    , deleted = Syncthing.Protobuf.getFlag 6 fields
    , invalid = Syncthing.Protobuf.getFlag 7 fields
    , version =
        submessages identity 9 fields
            |> List.concatMap (submessages (\counter -> ( Syncthing.Protobuf.getLong 1 counter, Syncthing.Protobuf.getInt 2 counter )) 1)
    , sequence = Syncthing.Protobuf.getInt 10 fields
    , blocks =
        submessages
            (\block -> { offset = Syncthing.Protobuf.getInt 1 block, size = Syncthing.Protobuf.getInt 2 block, hash = Syncthing.Protobuf.getBytes 3 block })
            16
            fields
    }



-- WRITING


hello : String -> Bytes
hello deviceName =
    let
        body : Bytes
        body =
            encode
                [ Syncthing.Protobuf.string 1 deviceName
                , Syncthing.Protobuf.string 2 "ElmOS"
                , Syncthing.Protobuf.string 3 "v1.0.0"
                ]
    in
    encode
        [ Bytes.Encode.unsignedInt32 Bytes.BE magic
        , Bytes.Encode.unsignedInt16 Bytes.BE (Bytes.width body)
        , Bytes.Encode.bytes body
        ]


encode : List Bytes.Encode.Encoder -> Bytes
encode parts =
    Bytes.Encode.encode (Bytes.Encode.sequence parts)


{-| A message of this type, uncompressed.
-}
framed : Int -> List Bytes.Encode.Encoder -> Bytes
framed kind fields =
    let
        header : Bytes
        header =
            encode [ Syncthing.Protobuf.int 1 kind ]

        body : Bytes
        body =
            encode fields
    in
    encode
        [ Bytes.Encode.unsignedInt16 Bytes.BE (Bytes.width header)
        , Bytes.Encode.bytes header
        , Bytes.Encode.unsignedInt32 Bytes.BE (Bytes.width body)
        , Bytes.Encode.bytes body
        ]


{-| The first message after the Hello: the folders this device (`us`) shares with that one
(`them`).
-}
clusterConfig : { us : Syncthing.DeviceId.DeviceId, them : Syncthing.DeviceId.DeviceId } -> List SharedFolder -> Bytes
clusterConfig { us, them } folders =
    framed 0
        (List.map
            (\folder ->
                Syncthing.Protobuf.message 1
                    [ Syncthing.Protobuf.string 1 (Syncthing.FolderId.toString folder.id)
                    , Syncthing.Protobuf.string 2 folder.label
                    , Syncthing.Protobuf.message 16
                        [ Syncthing.Protobuf.bytesField 1 (Syncthing.DeviceId.toBytes us) ]
                    , Syncthing.Protobuf.message 16
                        [ Syncthing.Protobuf.bytesField 1 (Syncthing.DeviceId.toBytes them)
                        , Syncthing.Protobuf.int 6 folder.sequence
                        , Syncthing.Protobuf.long 8 folder.indexId
                        ]
                    ]
            )
            folders
        )


{-| Our files in a folder: none, as far as the other devices are told. They don't ask for any
then, and have nothing to take over.
-}
emptyIndex : Syncthing.FolderId.FolderId -> Bytes
emptyIndex folderId =
    framed 1 [ Syncthing.Protobuf.string 1 (Syncthing.FolderId.toString folderId) ]


{-| Asks for a block. The other device checks that it still has this hash.
-}
request : { id : RequestId, folder : Syncthing.FolderId.FolderId, path : String, block : Block } -> Bytes
request { id, folder, path, block } =
    let
        (RequestId number) =
            id
    in
    framed 3
        [ Syncthing.Protobuf.int 1 number
        , Syncthing.Protobuf.string 2 (Syncthing.FolderId.toString folder)
        , Syncthing.Protobuf.string 3 path
        , Syncthing.Protobuf.int 4 block.offset
        , Syncthing.Protobuf.int 5 block.size
        , Syncthing.Protobuf.bytesField 6 block.hash
        ]


{-| The answer to `Asked`: there is no such file here.
-}
refuse : RequestId -> Bytes
refuse (RequestId id) =
    framed 4 [ Syncthing.Protobuf.int 1 id, Syncthing.Protobuf.int 3 2 ]


ping : Bytes
ping =
    framed 6 []


close : String -> Bytes
close reason =
    framed 7 [ Syncthing.Protobuf.string 1 reason ]



-- DISCOVERY


{-| Where devices announce themselves on the local network, twice a minute.
-}
discoveryPort : Int
discoveryPort =
    21027


{-| An announcement: the device's id, and the port it takes connections on. The addresses in it
are mostly 0.0.0.0, which stands for the one the announcement came from.
-}
announcement : Bytes -> Maybe { id : Syncthing.DeviceId.DeviceId, portNumber : Int }
announcement bytes =
    if at 0 (Bytes.Decode.unsignedInt32 Bytes.BE) bytes == Just magic then
        Syncthing.Protobuf.decode (part 4 (Bytes.width bytes - 4) bytes)
            |> Maybe.andThen
                (\fields ->
                    let
                        id : Bytes
                        id =
                            Syncthing.Protobuf.getBytes 1 fields
                    in
                    if Bytes.width id == 32 then
                        Syncthing.Protobuf.getMany 2 fields
                            |> List.filterMap (\address -> Bytes.Decode.decode (Bytes.Decode.string (Bytes.width address)) address)
                            |> List.filterMap tcpPort
                            |> List.head
                            |> Maybe.map (\portNumber -> { id = Syncthing.DeviceId.fromBytes id, portNumber = portNumber })

                    else
                        Nothing
                )

    else
        Nothing


{-| The port in an address like tcp://0.0.0.0:22000.
-}
tcpPort : String -> Maybe Int
tcpPort address =
    if String.startsWith "tcp" address then
        String.split ":" address |> List.reverse |> List.head |> Maybe.andThen String.toInt

    else
        Nothing
