module Layout exposing (Row(..), Side(..), Size(..), Slot(..), Window, arrange, bounds)

{-| Where the apps' windows go on a display. An app says which `Size`s its window can be,
and each window fills a `Slot`: the whole screen, a half, a quarter or an eighth of it.

    +-------+-------+
    |   |   |       |
    |   |   |       |      two eighths over a quarter in the left half,
    +---+---+       |      and a window filling the right half
    |       |       |
    |       |       |
    +-------+-------+

Everything here counts in eighths of the screen, `cells`: any windows that add up to at
most 8 cells can be put side by side, as each size is half the next.

-}

import Bitwise
import Bounds exposing (Bounds)
import Coord exposing (Coord)
import Nonempty exposing (Nonempty)
import Units


{-| How much of the screen a window fills. A half is the left or the right one, as tall as
the screen; a quarter is a half's top or bottom; an eighth is a quarter's left or right half.
-}
type Size
    = FullScreen
    | HalfScreen
    | QuarterScreen
    | EighthScreen


{-| A place on the screen that a window can fill.
-}
type Slot
    = Full
    | Half Side
    | Quarter Side Row
    | -- The left or right half (the last one) of a quarter.
      Eighth Side Row Side


type Side
    = Left
    | Right


type Row
    = Top
    | Bottom


{-| An open app: the sizes its window can be (in any order), and the slot it was in last, if
it had one.
-}
type alias Window a =
    { app : a, sizes : Nonempty Size, slot : Maybe Slot }


{-| A window in a slot. `age` is its place in the order the windows were opened.
-}
type alias Placed a =
    { app : a, sizes : Nonempty Size, slot : Slot, age : Int }


{-| Finds a slot for each window, given oldest first. In this order of importance:

1.  The newest window always shows, and older ones do as long as they fit at their
    smallest sizes. The ones that don't are left out of the result.
2.  Windows stay in the slot they had. When there is no free slot for a new window, the
    biggest windows shrink to make one, where they are. They move only if there is room but
    not in one piece.
3.  Windows are as big as they can be, so when a window is gone the ones beside it grow.

-}
arrange : List (Window a) -> List ( a, Slot )
arrange windows =
    let
        -- Newest first, so that of two windows with the same slot (a display was unplugged,
        -- and its windows show on another one) the newest keeps it.
        ( settled, waiting ) =
            windowsThatFit windows
                |> List.foldr
                    (\( age, window ) ( placed, others ) ->
                        case window.slot of
                            Just slot ->
                                if Nonempty.member (sizeOf slot) window.sizes && isFree slot placed then
                                    ( { app = window.app, sizes = window.sizes, slot = slot, age = age } :: placed
                                    , others
                                    )

                                else
                                    ( placed, ( age, window ) :: others )

                            Nothing ->
                                ( placed, ( age, window ) :: others )
                    )
                    ( [], [] )
    in
    List.foldl (place screenCells) settled waiting
        |> grow
        |> List.sortBy .age
        |> List.map (\window -> ( window.app, window.slot ))


{-| The windows there is room for, with their ages: the newest, and then each older one that
still fits when all are at their smallest.
-}
windowsThatFit : List (Window a) -> List ( Int, Window a )
windowsThatFit windows =
    List.indexedMap Tuple.pair windows
        |> List.foldr
            (\( age, window ) ( room, fitting ) ->
                let
                    smallest : Int
                    smallest =
                        Nonempty.toList window.sizes
                            |> List.foldl (\size soFar -> min (cellCount size) soFar) screenCells
                in
                if smallest <= room then
                    ( room - smallest, ( age, window ) :: fitting )

                else
                    ( room, fitting )
            )
            ( screenCells, [] )
        |> Tuple.second


{-| Puts one more window among the others.
-}
place : Int -> ( Int, Window a ) -> List (Placed a) -> List (Placed a)
place stepsLeft ( age, window ) placed =
    if stepsLeft <= 0 then
        placed

    else
        let
            inSlot : Slot -> Placed a
            inSlot slot =
                { app = window.app, sizes = window.sizes, slot = slot, age = age }

            room : Int
            room =
                screenCells - List.foldl (\other sum -> sum + cellCount (sizeOf other.slot)) 0 placed
        in
        case firstJust (\size -> freeSlot size placed) (biggestFirst window.sizes) of
            Just slot ->
                inSlot slot :: placed

            Nothing ->
                case List.filter (\size -> cellCount size <= room) (biggestFirst window.sizes) of
                    size :: _ ->
                        List.map
                            (\other ->
                                { size = sizeOf other.slot
                                , before = Just other.slot
                                , inSlot = \slot -> { other | slot = slot }
                                }
                            )
                            placed
                            ++ [ { size = size, before = Nothing, inSlot = inSlot } ]
                            |> List.sortBy (\moving -> -(cellCount moving.size))
                            |> moveTogether []

                    [] ->
                        case shrinkBiggest placed of
                            Just smaller ->
                                place (stepsLeft - 1) ( age, window ) smaller

                            Nothing ->
                                -- Doesn't happen: `windowsThatFit` left only windows that fit.
                                placed


{-| The free slot of a size that leaves the most of the other free slots free: so an eighth
goes beside another eighth rather than in an empty half.
-}
freeSlot : Size -> List (Placed a) -> Maybe Slot
freeSlot size placed =
    let
        free : List Slot
        free =
            List.concatMap slotsOf [ FullScreen, HalfScreen, QuarterScreen, EighthScreen ]
                |> List.filter (\slot -> isFree slot placed)
    in
    List.filter (\slot -> sizeOf slot == size) free
        |> List.sortBy (\slot -> List.length (List.filter (overlaps slot) free))
        |> List.head


{-| A window to find a slot of this size for, perhaps the one it was in before.
-}
type alias Moving a =
    { size : Size, before : Maybe Slot, inSlot : Slot -> Placed a }


{-| Places all of these windows, which there must be room for, biggest first: then there is
always a slot for the next one, however the windows were spread out before. Each stays where
it was if it can, and otherwise takes the slot that is least in the way of the ones to come.
-}
moveTogether : List (Placed a) -> List (Moving a) -> List (Placed a)
moveTogether placed windows =
    case windows of
        window :: rest ->
            let
                inTheWay : Slot -> Int
                inTheWay slot =
                    List.filterMap .before rest
                        |> List.map (\before -> countCells (Bitwise.and (cells slot) (cells before)))
                        |> List.sum

                stays : List Slot
                stays =
                    case window.before of
                        Just before ->
                            [ before ]

                        Nothing ->
                            []
            in
            case List.filter (\slot -> isFree slot placed) (stays ++ List.sortBy inTheWay (slotsOf window.size)) of
                slot :: _ ->
                    moveTogether (window.inSlot slot :: placed) rest

                [] ->
                    -- Doesn't happen, with room for them all.
                    moveTogether placed rest

        [] ->
            placed


{-| Makes the biggest window that can be smaller (the oldest, if several are as big) its next
smaller size, in a part of the slot it has. Nothing if they are all at their smallest.
-}
shrinkBiggest : List (Placed a) -> Maybe (List (Placed a))
shrinkBiggest placed =
    let
        smallerSlot : Placed a -> Maybe Slot
        smallerSlot window =
            biggestFirst window.sizes
                |> List.filter (\size -> cellCount size < cellCount (sizeOf window.slot))
                |> firstJust (\size -> List.filter (\slot -> isInside window.slot slot) (slotsOf size) |> List.head)
    in
    List.sortBy (\window -> ( -(cellCount (sizeOf window.slot)), window.age )) placed
        |> firstJust (\window -> Maybe.map (\slot -> ( window.age, slot )) (smallerSlot window))
        |> Maybe.map
            (\( age, slot ) ->
                List.map
                    (\window ->
                        if window.age == age then
                            { window | slot = slot }

                        else
                            window
                    )
                    placed
            )


{-| Each window, oldest first, as big as it can be without another moving: a bigger slot
with the one it has in it.
-}
grow : List (Placed a) -> List (Placed a)
grow placed =
    List.foldl
        (\age soFar ->
            let
                others : List (Placed a)
                others =
                    List.filter (\window -> window.age /= age) soFar

                bigger : Placed a -> Slot
                bigger window =
                    biggestFirst window.sizes
                        |> List.concatMap slotsOf
                        |> List.filter (\slot -> isInside slot window.slot && isFree slot others)
                        |> List.head
                        |> Maybe.withDefault window.slot
            in
            List.map
                (\window ->
                    if window.age == age then
                        { window | slot = bigger window }

                    else
                        window
                )
                soFar
        )
        placed
        (List.sort (List.map .age placed))


{-| Where a slot is in an area this big, in UI pixels from its top left corner, with `gap`
between the slots.
-}
bounds : Int -> Coord Units.UiPixels -> Slot -> Bounds Units.UiPixels
bounds gap area slot =
    let
        whole : Bounds Units.UiPixels
        whole =
            Bounds.fromTopLeftAndSize Coord.origin area
    in
    case slot of
        Full ->
            whole

        Half side ->
            sideOf gap side whole

        Quarter side row ->
            sideOf gap side whole |> rowOf gap row

        Eighth side row half ->
            sideOf gap side whole |> rowOf gap row |> sideOf gap half


sideOf : Int -> Side -> Bounds Units.UiPixels -> Bounds Units.UiPixels
sideOf gap side { topLeft, bottomRight } =
    let
        width : Int
        width =
            (Coord.xRaw bottomRight - Coord.xRaw topLeft - gap) // 2
    in
    case side of
        Left ->
            { topLeft = topLeft, bottomRight = Coord.xy (Coord.xRaw topLeft + width) (Coord.yRaw bottomRight) }

        Right ->
            { topLeft = Coord.xy (Coord.xRaw bottomRight - width) (Coord.yRaw topLeft), bottomRight = bottomRight }


rowOf : Int -> Row -> Bounds Units.UiPixels -> Bounds Units.UiPixels
rowOf gap row { topLeft, bottomRight } =
    let
        height : Int
        height =
            (Coord.yRaw bottomRight - Coord.yRaw topLeft - gap) // 2
    in
    case row of
        Top ->
            { topLeft = topLeft, bottomRight = Coord.xy (Coord.xRaw bottomRight) (Coord.yRaw topLeft + height) }

        Bottom ->
            { topLeft = Coord.xy (Coord.xRaw topLeft) (Coord.yRaw bottomRight - height), bottomRight = bottomRight }



-- SLOTS


sizeOf : Slot -> Size
sizeOf slot =
    case slot of
        Full ->
            FullScreen

        Half _ ->
            HalfScreen

        Quarter _ _ ->
            QuarterScreen

        Eighth _ _ _ ->
            EighthScreen


{-| Every slot of a size, in the order they fill up.
-}
slotsOf : Size -> List Slot
slotsOf size =
    let
        quarters : List ( Side, Row )
        quarters =
            [ ( Left, Top ), ( Left, Bottom ), ( Right, Top ), ( Right, Bottom ) ]
    in
    case size of
        FullScreen ->
            [ Full ]

        HalfScreen ->
            [ Half Left, Half Right ]

        QuarterScreen ->
            List.map (\( side, row ) -> Quarter side row) quarters

        EighthScreen ->
            List.concatMap (\( side, row ) -> [ Eighth side row Left, Eighth side row Right ]) quarters


screenCells : Int
screenCells =
    8


cellCount : Size -> Int
cellCount size =
    case size of
        FullScreen ->
            screenCells

        HalfScreen ->
            4

        QuarterScreen ->
            2

        EighthScreen ->
            1


{-| The eighths of the screen a slot fills, a bit for each.
-}
cells : Slot -> Int
cells slot =
    let
        side : Side -> Int -> Int
        side which width =
            case which of
                Left ->
                    0

                Right ->
                    width

        row : Row -> Int
        row which =
            case which of
                Top ->
                    0

                Bottom ->
                    2
    in
    case slot of
        Full ->
            0xFF

        Half left ->
            Bitwise.shiftLeftBy (side left 4) 0x0F

        Quarter left top ->
            Bitwise.shiftLeftBy (side left 4 + row top) 0x03

        Eighth left top half ->
            Bitwise.shiftLeftBy (side left 4 + row top + side half 1) 0x01


countCells : Int -> Int
countCells bits =
    List.filter (\bit -> Bitwise.and (Bitwise.shiftLeftBy bit 1) bits /= 0) (List.range 0 (screenCells - 1))
        |> List.length


overlaps : Slot -> Slot -> Bool
overlaps a b =
    Bitwise.and (cells a) (cells b) /= 0


{-| Whether the second slot is a part of the first, or the same.
-}
isInside : Slot -> Slot -> Bool
isInside outer inner =
    Bitwise.or (cells outer) (cells inner) == cells outer


isFree : Slot -> List (Placed a) -> Bool
isFree slot placed =
    not (List.any (\window -> overlaps slot window.slot) placed)


biggestFirst : Nonempty Size -> List Size
biggestFirst sizes =
    Nonempty.toList sizes |> List.sortBy (\size -> -(cellCount size))


firstJust : (a -> Maybe b) -> List a -> Maybe b
firstJust function list =
    case list of
        first :: rest ->
            case function first of
                Just found ->
                    Just found

                Nothing ->
                    firstJust function rest

        [] ->
            Nothing
