module Zip exposing (Entry, Method, contents, entries)

{-| Zip files: which files are in one, and what one of them holds.
-}

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Inflate


{-| A file in a zip file. `name` has the folders it is in before it, with `/` between them.
-}
type alias Entry =
    { name : String
    , method : Method
    , packedSize : Int
    , size : Int
    , -- Where its own header is.
      at : Int
    }


type Method
    = Stored
    | Deflated
    | OtherMethod


{-| The files in a zip file, by the list at its end. Nothing if there is no such list, so it isn't a zip file.
-}
entries : Bytes -> Maybe (List Entry)
entries zip =
    findEnd (Bytes.width zip - endSize) zip
        |> Maybe.andThen
            (\{ count, at } ->
                Bytes.Decode.decode
                    (Bytes.Decode.map2 (\_ found -> found)
                        (Bytes.Decode.bytes at)
                        (Bytes.Decode.loop ( count, [] )
                            (\( left, done ) ->
                                if left <= 0 then
                                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

                                else
                                    Bytes.Decode.map
                                        (\entry -> Bytes.Decode.Loop ( left - 1, entry :: done ))
                                        decodeEntry
                            )
                        )
                    )
                    zip
            )


{-| How long the part after the list is, without the comment there can be at its end.
-}
endSize : Int
endSize =
    22


{-| Where the list is and how many files are in it, which the part after it says. It is looked for from the
file's end back, as a comment of up to 64 KiB can follow it.
-}
findEnd : Int -> Bytes -> Maybe { count : Int, at : Int }
findEnd from zip =
    if from < 0 || from < Bytes.width zip - endSize - 65535 then
        Nothing

    else
        case
            Bytes.Decode.decode
                (Bytes.Decode.map5 (\_ signature _ count at -> ( signature, { count = count, at = at } ))
                    (Bytes.Decode.bytes from)
                    uint32
                    (Bytes.Decode.bytes 6)
                    uint16
                    (Bytes.Decode.map2 (\_ at -> at) uint32 uint32)
                )
                zip
        of
            Just ( signature, end ) ->
                if signature == 0x06054B50 then
                    Just end

                else
                    findEnd (from - 1) zip

            Nothing ->
                Nothing


decodeEntry : Bytes.Decode.Decoder Entry
decodeEntry =
    Bytes.Decode.map4
        (\( signature, method ) ( packedSize, size ) lengths at ->
            { signature = signature
            , lengths = lengths
            , entry = { name = "", method = method, packedSize = packedSize, size = size, at = at }
            }
        )
        (Bytes.Decode.map4
            (\signature _ method _ -> ( signature, toMethod method ))
            uint32
            (Bytes.Decode.bytes 6)
            uint16
            (Bytes.Decode.bytes 8)
        )
        (Bytes.Decode.map2 Tuple.pair uint32 uint32)
        (Bytes.Decode.map4
            (\name extra comment _ -> { name = name, others = extra + comment })
            uint16
            uint16
            uint16
            (Bytes.Decode.bytes 8)
        )
        uint32
        |> Bytes.Decode.andThen
            (\{ signature, lengths, entry } ->
                if signature == 0x02014B50 then
                    Bytes.Decode.map2
                        (\name _ -> { entry | name = name })
                        (Bytes.Decode.string lengths.name)
                        (Bytes.Decode.bytes lengths.others)

                else
                    Bytes.Decode.fail
            )


toMethod : Int -> Method
toMethod number =
    if number == 0 then
        Stored

    else if number == 8 then
        Deflated

    else
        OtherMethod


{-| What a file in a zip file (these bytes) holds. Nothing if it is broken, encrypted, or packed in one of the rarer ways.
-}
contents : Entry -> Bytes -> Maybe Bytes
contents entry zip =
    Bytes.Decode.decode
        (Bytes.Decode.map4 (\_ signature name extra -> ( signature, name + extra ))
            (Bytes.Decode.bytes entry.at)
            uint32
            (Bytes.Decode.map2 (\_ name -> name) (Bytes.Decode.bytes 22) uint16)
            uint16
            |> Bytes.Decode.andThen
                (\( signature, before ) ->
                    if signature == 0x04034B50 then
                        Bytes.Decode.map2
                            (\_ packed -> packed)
                            (Bytes.Decode.bytes before)
                            (Bytes.Decode.bytes entry.packedSize)

                    else
                        Bytes.Decode.fail
                )
        )
        zip
        |> Maybe.andThen
            (\packed ->
                case entry.method of
                    Stored ->
                        Just packed

                    Deflated ->
                        unpack entry.size packed

                    OtherMethod ->
                        Nothing
            )


{-| How many bytes are unpacked at a time.
-}
partSize : Int
partSize =
    4096


unpack : Int -> Bytes -> Maybe Bytes
unpack size packed =
    Inflate.raw partSize
        { next = \{ done } -> min partSize (size - done)
        , row =
            \row { done, parts } ->
                let
                    part : Bytes
                    part =
                        Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.unsignedInt8 row))
                in
                { done = done + Bytes.width part, parts = Bytes.Encode.bytes part :: parts }
        }
        { done = 0, parts = [] }
        packed
        |> Maybe.map (\{ parts } -> Bytes.Encode.encode (Bytes.Encode.sequence (List.reverse parts)))


uint16 : Bytes.Decode.Decoder Int
uint16 =
    Bytes.Decode.unsignedInt16 Bytes.LE


uint32 : Bytes.Decode.Decoder Int
uint32 =
    Bytes.Decode.unsignedInt32 Bytes.LE
