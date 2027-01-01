module Syncthing.Protocol exposing
    ( Block
    , Blocks
    , FileInfo
    , FileList
    , Hello
    , Message(..)
    , OfferedFolder
    , Received(..)
    , RequestId(..)
    , SharedFolder
    , Version
    , announcement
    , blockAt
    , blockCount
    , close
    , clusterConfig
    , discoveryPort
    , emptyIndex
    , hello
    , message
    , ping
    , readList
    , refuse
    , request
    )

{-| Syncthing's Block Exchange Protocol, version 1 (<https://docs.syncthing.net/specs/bep-v1.html>),
and its local discovery (<https://docs.syncthing.net/specs/localdisco-v4.html>): only what the
messages are, and not what to do about them, which is Syncthing.elm's.

A connection starts with a Hello each way, and messages follow. The host tells them apart and
unpacks the compressed ones (host/init/src/bep.rs), and writes the parts of files in them to the
disk without them coming here.

Elm OS only receives files, so the messages it can send are few: there is none here that says
that a file changed or was deleted, so it can't do either to another device's files.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import LargeData exposing (LargeData)
import Syncthing.DeviceId
import Syncthing.FolderId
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


{-| A part of a file, by its place in it, with the SHA-256 of what it holds.
-}
type alias Block =
    { offset : Int, size : Int, sha256 : Bytes }


{-| What a file is made of: blocks of `blockSize` bytes, the last of them shorter. Their SHA-256s
are one after another in `hashes`, from `start` on. A long list of files has far more of these than of
anything else, and they are only needed when a file is fetched: so they stay on the disk, those
of a whole list (`FileList`) together.
-}
type alias Blocks =
    { blockSize : Int, hashes : LargeData Bytes, start : Int }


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
    , blocks : Blocks
    }


{-| What a message with a list of files says, and how far in the device's whole list it gets.
-}
type alias FileList =
    { folder : Syncthing.FolderId.FolderId, reached : Int, files : List FileInfo }


{-| A folder in another device's ClusterConfig, with the devices that share it and what names
each one's list of files.
-}
type alias OfferedFolder =
    { id : Syncthing.FolderId.FolderId
    , label : String
    , devices : List ( Syncthing.DeviceId.DeviceId, Syncthing.Protobuf.Long )
    }


{-| A folder in ours. `indexId` and `sequence` say how far into the other device's list of
files this one has got, so that it only sends what changed since.
-}
type alias SharedFolder =
    { id : Syncthing.FolderId.FolderId, label : String, indexId : Syncthing.Protobuf.Long, sequence : Int }


type Message
    = Greeted Hello
    | ClusterConfig (List OfferedFolder)
      -- A list of files, for `readList`: with `isWhole` it is the start of all of a folder's
      -- files, otherwise more of them, or those that changed.
    | Files { isWhole : Bool, body : LargeData Bytes }
      -- The request's id, and the name and size of the part that came, unless something is wrong.
    | Response RequestId (Result String { part : String, size : Int })
    | Close String
      -- A request for a file, by its id.
    | Asked RequestId
      -- Nothing to do about: a ping, or how far the other device's downloads are.
    | Other


{-| What the host makes of what a device sends (host/protocol/src/lib.rs, PeerMessage).
-}
type Received
    = Greeting Bytes
      -- A message's type and body.
    | Body Int (LargeData Bytes)
      -- A Response, with its error code, and the name and size of the part that came.
    | Part { request : RequestId, error : Int, part : String, size : Int }



-- READING


{-| The Hello that a device starts with.
-}
greeting : Bytes -> Maybe Hello
greeting bytes =
    Syncthing.Protobuf.decode bytes |> Maybe.map (\fields -> { deviceName = Syncthing.Protobuf.getString 1 fields })


{-| What a message says, or why it can't be read.
-}
message : Received -> Result String Message
message received =
    case received of
        Greeting bytes ->
            greeting bytes |> Maybe.map Greeted |> Result.fromMaybe "its greeting is broken"

        Part came ->
            Ok
                (Response came.request
                    (case came.error of
                        0 ->
                            Ok { part = came.part, size = came.size }

                        2 ->
                            Err "The other device doesn't have it any more"

                        3 ->
                            Err "It is changing on the other device"

                        _ ->
                            Err "The other device couldn't read it"
                    )
                )

        Body kind body ->
            case kind of
                0 ->
                    fromFields (\fields -> ClusterConfig (submessages offeredFolder 1 fields)) body

                1 ->
                    Ok (Files { isWhole = True, body = body })

                2 ->
                    Ok (Files { isWhole = False, body = body })

                3 ->
                    fromFields (\fields -> Asked (RequestId (Syncthing.Protobuf.getInt 1 fields))) body

                7 ->
                    fromFields (\fields -> Close (Syncthing.Protobuf.getString 1 fields)) body

                _ ->
                    Ok Other


fromFields : (List ( Int, Syncthing.Protobuf.Value ) -> Message) -> LargeData Bytes -> Result String Message
fromFields convert body =
    Syncthing.Protobuf.decode (LargeData.get body) |> Maybe.map convert |> Result.fromMaybe "it sent a broken message"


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


submessages : (List ( Int, Syncthing.Protobuf.Value ) -> a) -> Int -> List ( Int, Syncthing.Protobuf.Value ) -> List a
submessages convert field fields =
    Syncthing.Protobuf.getMany field fields
        |> List.filterMap (\bytes -> Maybe.map convert (Syncthing.Protobuf.decode bytes))


folderIn : Int -> List ( Int, Syncthing.Protobuf.Value ) -> Syncthing.FolderId.FolderId
folderIn field fields =
    Syncthing.FolderId.fromString (Syncthing.Protobuf.getString field fields)


offeredFolder : List ( Int, Syncthing.Protobuf.Value ) -> OfferedFolder
offeredFolder fields =
    { id = folderIn 1 fields
    , label = Syncthing.Protobuf.getString 2 fields
    , devices =
        submessages
            (\device ->
                ( Syncthing.DeviceId.fromBytes (Syncthing.Protobuf.getBytes 1 device)
                , Syncthing.Protobuf.getLong 8 device
                )
            )
            16
            fields
    }


{-| Reads the body of a message with a list of files (`Files`), but only the files whose paths are
`wanted`. Such a list can have hundreds of thousands of blocks, so a worker does this (Workers.elm).
-}
readList : (String -> Bool) -> Bytes -> Maybe FileList
readList wanted body =
    Syncthing.Protobuf.decode body
        |> Maybe.map
            (\fields ->
                let
                    all : List (List ( Int, Syncthing.Protobuf.Value ))
                    all =
                        submessages identity 2 fields

                    files : List ( List ( Int, Syncthing.Protobuf.Value ), List BlockInfo )
                    files =
                        List.filter (\file -> wanted (Syncthing.Protobuf.getString 1 file)) all
                            |> List.map (\file -> ( file, submessages blockInfo 16 file ))

                    hashes : LargeData Bytes
                    hashes =
                        List.concatMap
                            (\( _, blocks ) -> List.map (\block -> Bytes.Encode.bytes block.sha256) blocks)
                            files
                            |> encode
                            |> LargeData.set
                in
                { folder = folderIn 1 fields
                , reached = List.map (Syncthing.Protobuf.getInt 10) all |> List.maximum |> Maybe.withDefault 0
                , files =
                    List.foldl
                        (\( file, blocks ) ( start, sofar ) ->
                            ( start + sha256Width * List.length blocks
                            , fileInfo { hashes = hashes, start = start } file blocks :: sofar
                            )
                        )
                        ( 0, [] )
                        files
                        |> Tuple.second
                        |> List.reverse
                }
            )


type alias BlockInfo =
    { size : Int, sha256 : Bytes }


blockInfo : List ( Int, Syncthing.Protobuf.Value ) -> BlockInfo
blockInfo fields =
    { size = Syncthing.Protobuf.getInt 2 fields, sha256 = Syncthing.Protobuf.getBytes 3 fields }


sha256Width : Int
sha256Width =
    32


fileInfo :
    { hashes : LargeData Bytes, start : Int }
    -> List ( Int, Syncthing.Protobuf.Value )
    -> List BlockInfo
    -> FileInfo
fileInfo { hashes, start } fields blockInfos =
    let
        size : Int
        size =
            Syncthing.Protobuf.getInt 3 fields

        blocks : Blocks
        blocks =
            { blockSize = List.head blockInfos |> Maybe.map .size |> Maybe.withDefault 0
            , hashes = hashes
            , start = start
            }
    in
    { path = Syncthing.Protobuf.getString 1 fields
    , isFile = Syncthing.Protobuf.getInt 2 fields == 0
    , size = size
    , modified = Syncthing.Protobuf.getInt 5 fields
    , deleted = Syncthing.Protobuf.getFlag 6 fields
    , invalid =
        Syncthing.Protobuf.getFlag 7 fields
            || (blockCount size blocks /= List.length blockInfos && not (List.isEmpty blockInfos))
            || List.any (\block -> Bytes.width block.sha256 /= sha256Width) blockInfos
    , version =
        submessages identity 9 fields
            |> List.concatMap
                (submessages
                    (\counter -> ( Syncthing.Protobuf.getLong 1 counter, Syncthing.Protobuf.getInt 2 counter ))
                    1
                )
    , sequence = Syncthing.Protobuf.getInt 10 fields
    , blocks = blocks
    }


{-| How many blocks a file of this size has.
-}
blockCount : Int -> Blocks -> Int
blockCount size blocks =
    if blocks.blockSize <= 0 then
        0

    else
        (size + blocks.blockSize - 1) // blocks.blockSize


{-| A file's block at this place among its blocks, from 0, by the file's size.
-}
blockAt : Int -> Blocks -> Int -> Block
blockAt size { blockSize, hashes, start } index =
    { offset = index * blockSize
    , size = min blockSize (size - index * blockSize)
    , sha256 = LargeData.slice (start + index * sha256Width) (start + (index + 1) * sha256Width) hashes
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
        , Syncthing.Protobuf.bytesField 6 block.sha256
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
                            |> List.filterMap
                                (\address -> Bytes.Decode.decode (Bytes.Decode.string (Bytes.width address)) address)
                            |> List.filterMap tcpPort
                            |> List.head
                            |> Maybe.map
                                (\portNumber -> { id = Syncthing.DeviceId.fromBytes id, portNumber = portNumber })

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
