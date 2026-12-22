module ImageCache exposing (ImageCache, empty, place, textureSize)

{-| Where image chunks (Image.elm, and the emoji of Emoji.elm) are in the image texture (2048 x 2048, so 64 x 64
places for 32 x 32 chunks), by their hashes (`emojiKey` for emoji). Each frame, `place` finds every chunk the
frame shows a place, writing the ones that aren't there yet into the texture; when the
texture is full, the chunk shown longest ago makes way.

Like Ui's LazyCache, it is never saved (tools/wire saves it as `empty`): after a restart
the texture may be empty (after a reboot it is), and starting afresh writes whatever is
on screen into it again.

-}

import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Effect exposing (Effect)
import Emoji
import Image
import Sprite


type ImageCache
    = ImageCache
        { -- By chunk hash: its place, and the last frame that showed it.
          places : Dict ( Int, Int ) { place : Int, shown : Int }
        , frame : Int
        , unused : List Int
        }


{-| The image texture is this many pixels across, and down.
-}
textureSize : Int
textureSize =
    2048


placesAcross : Int
placesAcross =
    textureSize // Image.chunkSize


empty : ImageCache
empty =
    ImageCache { places = Dict.empty, frame = 0, unused = List.range 0 (placesAcross * placesAcross - 1) }


position : Int -> ( Int, Int )
position place_ =
    ( modBy placesAcross place_ * Image.chunkSize, place_ // placesAcross * Image.chunkSize )


{-| The frame's triangles (a list for each display), with the image chunks they show
found in the image texture, and the writes that put the new ones there, which go before
the frame. A chunk that can't have a place (more than 4096 different ones in a frame)
isn't drawn.
-}
place : ImageCache -> List (List (Sprite.Triangle a)) -> ( ImageCache, List (List (Sprite.Triangle a)), List Effect )
place (ImageCache cache) scenes =
    let
        frame =
            cache.frame + 1

        placeOne triangle ( state, kept ) =
            case Sprite.colorPicture triangle of
                Nothing ->
                    ( state, triangle :: kept )

                Just (Sprite.ImageChunk chunk) ->
                    placeTriangle chunk.hash (\() -> [ ( chunk.hash, chunk.pixels ) ]) triangle ( { state | seen = True }, kept )

                Just (Sprite.EmojiPart part) ->
                    placeTriangle
                        (emojiKey part)
                        -- The whole emoji's, as the picture has to be read for any of them.
                        (\() -> List.map (Tuple.mapFirst emojiKey) (Emoji.chunks part.emoji part.size))
                        triangle
                        ( { state | seen = True }, kept )

        -- `make` makes the chunk with this key, and any others worth writing with it.
        placeTriangle key make triangle ( state, kept ) =
            let
                state2 : State
                state2 =
                    if Dict.member key state.places then
                        state

                    else
                        List.foldl (writeChunk frame) state (make ())
            in
            case Dict.get key state2.places of
                Just found ->
                    ( if found.shown == frame then
                        state2

                      else
                        { state2 | places = Dict.insert key { found | shown = frame } state2.places }
                    , Sprite.fromImageTexture (position found.place) triangle :: kept
                    )

                Nothing ->
                    ( state2, kept )

        ( final, placed ) =
            List.foldl
                (\triangles ( state, done ) ->
                    let
                        ( state2, kept ) =
                            List.foldl placeOne ( state, [] ) triangles
                    in
                    ( state2, List.reverse kept :: done )
                )
                ( { places = cache.places, unused = cache.unused, writes = [], seen = False }, [] )
                scenes
    in
    ( if final.seen then
        ImageCache { places = final.places, frame = frame, unused = final.unused }

      else
        -- Kept as it was when no image is on screen, so that frames don't change it.
        ImageCache cache
    , List.reverse placed
    , List.reverse final.writes
    )


{-| `place` on its way through a frame: `seen` is whether it has shown any image.
-}
type alias State =
    { places : Dict ( Int, Int ) { place : Int, shown : Int }, unused : List Int, writes : List Effect, seen : Bool }


{-| A key for a chunk of an emoji. No image chunk's hash has a negative number in it.
-}
emojiKey : Emoji.Part -> ( Int, Int )
emojiKey part =
    ( -part.size, part.emoji * 256 + part.chunk )


{-| Finds a chunk a place, if it hasn't one and there is one, and writes it there.
-}
writeChunk : Int -> ( ( Int, Int ), Bytes ) -> State -> State
writeChunk frame ( key, pixels ) state =
    if Dict.member key state.places then
        state

    else
        case freePlace frame state of
            Just ( place_, state2 ) ->
                let
                    ( left, top ) =
                        position place_
                in
                { state2
                    | places = Dict.insert key { place = place_, shown = frame } state2.places
                    , writes =
                        Effect.WriteTexture
                            { texture = Effect.ImageTexture, left = left, top = top, width = Image.chunkSize, pixels = pixels }
                            :: state2.writes
                }

            Nothing ->
                state


{-| An unused place, or else the place of the chunk shown longest ago, if that wasn't
in this frame.
-}
freePlace : Int -> { a | places : Dict ( Int, Int ) { place : Int, shown : Int }, unused : List Int } -> Maybe ( Int, { a | places : Dict ( Int, Int ) { place : Int, shown : Int }, unused : List Int } )
freePlace frame state =
    case state.unused of
        first :: rest ->
            Just ( first, { state | unused = rest } )

        [] ->
            Dict.foldl
                (\hash found oldest ->
                    case oldest of
                        Just ( _, best ) ->
                            if found.shown < best.shown then
                                Just ( hash, found )

                            else
                                oldest

                        Nothing ->
                            Just ( hash, found )
                )
                Nothing
                state.places
                |> Maybe.andThen
                    (\( hash, found ) ->
                        if found.shown == frame then
                            Nothing

                        else
                            Just ( found.place, { state | places = Dict.remove hash state.places } )
                    )
