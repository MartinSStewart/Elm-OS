module GameBoy.Rom exposing (cartridge, fromBytes, unsupported)

{-| Reads the files Game Boy games come in. Apart from GameBoy.elm because Workers.elm needs it, and
what that imports can't import UiId.elm.
-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Decode
import Elmboy


{-| The biggest Game Boy games there are.
-}
maxRomBytes : Int
maxRomBytes =
    8 * 1024 * 1024


{-| A game from its file, or why it can't be played. Slow for a big one.
-}
fromBytes : Bytes -> Result String (Array Int)
fromBytes bytes =
    if Bytes.width bytes > maxRomBytes then
        Err "it is too big for a Game Boy game."

    else
        case Bytes.Decode.decode (decodeRom (Bytes.width bytes)) bytes of
            Just rom ->
                if Array.slice 0 2 rom == Array.fromList [ 0x50, 0x4B ] then
                    Err "it is a zip file. The address has to be of the game itself (a .gb file)."

                else if not (hasHeader rom) then
                    Err "it isn't a Game Boy game."

                else if Array.get 0x0143 rom == Just 0xC0 then
                    Err "it only works on a Game Boy Color."

                else if cartridge rom == Nothing then
                    Err unsupported

                else
                    Ok rom

            Nothing ->
                Err "it isn't a Game Boy game."


decodeRom : Int -> Bytes.Decode.Decoder (Array Int)
decodeRom size =
    Bytes.Decode.loop ( size, Array.empty )
        (\( left, rom ) ->
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done rom)

            else
                Bytes.Decode.map
                    (\byte -> Bytes.Decode.Loop ( left - 1, Array.push byte rom ))
                    Bytes.Decode.unsignedInt8
        )


{-| Whether the checksum in a game's header (the byte at 0x14D) is right, as the Game Boy
itself checks before it starts one.
-}
hasHeader : Array Int -> Bool
hasHeader rom =
    let
        sum : Int
        sum =
            Array.foldl (\byte total -> modBy 256 (total - byte - 1)) 0 (Array.slice 0x0134 0x014D rom)
    in
    Array.get 0x014D rom == Just sum


{-| Said of a game that has no `cartridge`.
-}
unsupported : String
unsupported =
    "The emulator can't play this kind of cartridge."


{-| The cartridge that a game came on, if the emulator can play that kind.
-}
cartridge : Array Int -> Maybe Elmboy.Cartridge
cartridge rom =
    if Array.length rom < 0x0150 then
        -- Not even a whole header.
        Nothing

    else
        Elmboy.cartridgeFromBytes rom
