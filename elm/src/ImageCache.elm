module ImageCache exposing (ImageCache, empty, place)

{-| Where in the texture atlas (Atlas.elm) the pictures and the glyphs of text on the screen are. Each frame,
`place` finds everything the frame shows a place, writing what isn't there yet into the atlas.

Image chunks (Image.elm, and the emoji of Emoji.elm), by their hashes (`emojiKey` for emoji), have
64 x 64 places for 32 x 32 chunks. When those are full, the chunk shown longest ago makes way.

Glyphs, by their keys (Fonts.elm), are drawn the first time they are shown. They go on shelves: rows of
glyphs of about the same height. When there is no room they all go, and the ones on screen are drawn again.

Like Ui's LazyCache, it is never saved (tools/wire saves it as `empty`): after a restart
the atlas may be empty (after a reboot it is), and starting afresh writes whatever is
on screen into it again.

-}

import Atlas
import Bytes exposing (Bytes)
import Dict exposing (Dict)
import Effect exposing (Effect)
import Emoji
import Fonts
import Image
import Sprite


type ImageCache
    = ImageCache
        { -- By chunk hash: its place, and the last frame that showed it.
          places : Dict ( Int, Int ) { place : Int, shown : Int }
        , frame : Int
        , unused : List Int
        , glyphs : Glyphs
        }


{-| Where the glyphs are in the atlas (`x + y * 65536`), and the shelf with room left for each height (in
steps of `shelfStep`): where the next glyph on it goes. The next shelf goes at `bottom`.
-}
type alias Glyphs =
    { places : Dict Int Int, shelves : Dict Int { x : Int, y : Int }, bottom : Int }


noGlyphs : Glyphs
noGlyphs =
    { places = Dict.empty, shelves = Dict.empty, bottom = Atlas.glyphsTop }


placesAcross : Int
placesAcross =
    Atlas.width // Image.chunkSize


placesDown : Int
placesDown =
    (Atlas.height - Atlas.picturesTop) // Image.chunkSize


empty : ImageCache
empty =
    ImageCache
        { places = Dict.empty, frame = 0, unused = List.range 0 (placesAcross * placesDown - 1), glyphs = noGlyphs }


position : Int -> ( Int, Int )
position place_ =
    ( modBy placesAcross place_ * Image.chunkSize, Atlas.picturesTop + place_ // placesAcross * Image.chunkSize )


{-| The frame's triangles (a list for each display), with the image chunks and glyphs they show
found in the atlas, and the writes that put the new ones there, which go before
the frame. A chunk that can't have a place (more than 4096 different ones in a frame)
isn't drawn.
-}
place : ImageCache -> List (List (Sprite.Triangle a)) -> ( ImageCache, List (List (Sprite.Triangle a)), List Effect )
place (ImageCache cache) scenes =
    let
        ( full, placed ) =
            placeAll (ImageCache cache) scenes
    in
    if full then
        -- Without the glyphs of other frames there is room, unless this one alone has too many.
        Tuple.second (placeAll (ImageCache { cache | glyphs = noGlyphs }) scenes)

    else
        placed


{-| `place`, leaving out the glyphs there is no room for, and whether there were any.
-}
placeAll :
    ImageCache
    -> List (List (Sprite.Triangle a))
    -> ( Bool, ( ImageCache, List (List (Sprite.Triangle a)), List Effect ) )
placeAll (ImageCache cache) scenes =
    let
        frame =
            cache.frame + 1

        placeOne triangle ( state, kept ) =
            case Sprite.unplaced triangle of
                Nothing ->
                    ( state, triangle :: kept )

                Just (Sprite.GlyphPixels key) ->
                    case Dict.get key state.glyphs.places of
                        Just found ->
                            ( state, Sprite.fromAtlas ( modBy 65536 found, found // 65536 ) triangle :: kept )

                        Nothing ->
                            case writeGlyph key state of
                                ( Just found, state2 ) ->
                                    ( state2, Sprite.fromAtlas found triangle :: kept )

                                ( Nothing, state2 ) ->
                                    ( state2, kept )

                Just (Sprite.ImageChunk chunk) ->
                    placeTriangle
                        chunk.hash
                        (\() -> [ ( chunk.hash, chunk.pixels ) ])
                        triangle
                        ( { state | seen = True }, kept )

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
                    , Sprite.fromAtlas (position found.place) triangle :: kept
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
                ( { places = cache.places
                  , unused = cache.unused
                  , oldest = Nothing
                  , writes = []
                  , seen = False
                  , glyphs = cache.glyphs
                  , full = False
                  }
                , []
                )
                scenes
    in
    ( final.full
    , ( if final.seen then
            ImageCache { places = final.places, frame = frame, unused = final.unused, glyphs = final.glyphs }

        else
            -- The images' part is kept as it was when there are none on screen, so that frames don't
            -- change it.
            ImageCache { cache | glyphs = final.glyphs }
      , List.reverse placed
      , List.reverse final.writes
      )
    )


{-| `place` on its way through a frame: `seen` is whether it has shown any image, `full` whether a glyph
didn't fit. `oldest` is the chunks that weren't shown yet when a place was first needed, shown longest ago first.
-}
type alias State =
    { places : Dict ( Int, Int ) { place : Int, shown : Int }
    , unused : List Int
    , oldest : Maybe (List ( Int, Int ))
    , writes : List Effect
    , seen : Bool
    , glyphs : Glyphs
    , full : Bool
    }


{-| How far apart the heights of shelves are.
-}
shelfStep : Int
shelfStep =
    4


{-| Draws a glyph and finds it a place in the atlas: where the top left pixel of its box is, if there was room.
-}
writeGlyph : Int -> State -> ( Maybe ( Int, Int ), State )
writeGlyph key state =
    let
        drawn : { width : Int, height : Int, pixels : Bytes }
        drawn =
            Fonts.pixels key

        glyphs : Glyphs
        glyphs =
            state.glyphs

        shelfHeight : Int
        shelfHeight =
            (drawn.height + shelfStep - 1) // shelfStep * shelfStep

        newShelf : { x : Int, y : Int }
        newShelf =
            { x = 0, y = glyphs.bottom }

        shelf : { x : Int, y : Int }
        shelf =
            case Dict.get shelfHeight glyphs.shelves of
                Just open ->
                    if open.x + drawn.width <= Atlas.width then
                        open

                    else
                        newShelf

                Nothing ->
                    newShelf

        bottom : Int
        bottom =
            max glyphs.bottom (shelf.y + shelfHeight)
    in
    if state.full || bottom > Atlas.glyphsBottom then
        ( Nothing, { state | full = True } )

    else
        -- There is an empty pixel around the box.
        ( Just ( shelf.x + 1, shelf.y + 1 )
        , { state
            | glyphs =
                { places = Dict.insert key (shelf.x + 1 + (shelf.y + 1) * 65536) glyphs.places
                , shelves = Dict.insert shelfHeight { shelf | x = shelf.x + drawn.width } glyphs.shelves
                , bottom = bottom
                }
            , writes =
                Effect.WriteTexture
                    { left = shelf.x, top = shelf.y, width = drawn.width, pixels = drawn.pixels }
                    :: state.writes
          }
        )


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
                            { left = left, top = top, width = Image.chunkSize, pixels = pixels }
                            :: state2.writes
                }

            Nothing ->
                -- Every place is taken by this frame.
                { state | oldest = Just [] }


{-| An unused place, or else the place of the chunk shown longest ago, if that wasn't
in this frame.
-}
freePlace : Int -> State -> Maybe ( Int, State )
freePlace frame state =
    case state.unused of
        first :: rest ->
            Just ( first, { state | unused = rest } )

        [] ->
            case state.oldest of
                Just oldest ->
                    oldestPlace frame oldest state

                Nothing ->
                    -- Sorted once a frame: a big picture takes the places of thousands of chunks.
                    oldestPlace
                        frame
                        (Dict.toList state.places
                            |> List.filter (\( _, found ) -> found.shown /= frame)
                            |> List.sortBy (\( _, found ) -> found.shown)
                            |> List.map Tuple.first
                        )
                        state


{-| Takes the place of the first of these chunks that hasn't been shown in this frame since they were sorted.
-}
oldestPlace : Int -> List ( Int, Int ) -> State -> Maybe ( Int, State )
oldestPlace frame oldest state =
    case oldest of
        hash :: rest ->
            case Dict.get hash state.places of
                Just found ->
                    if found.shown == frame then
                        oldestPlace frame rest state

                    else
                        Just ( found.place, { state | places = Dict.remove hash state.places, oldest = Just rest } )

                Nothing ->
                    oldestPlace frame rest state

        [] ->
            Nothing
