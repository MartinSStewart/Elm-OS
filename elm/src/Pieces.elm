module Pieces exposing
    ( Before
    , Draft
    , Limits
    , Part
    , Piece(..)
    , Saved
    , Splitter
    , Unchanged(..)
    , argument
    , array
    , dict
    , field
    , fixed
    , group
    , kv
    , leaf
    , limits
    , list
    , maybe
    , save
    , seqDict
    , seqSet
    , set
    , splitter
    , tuple2
    , tuple3
    )

{-| Encodes the Model in pieces, leaving out the ones that are as they were in the last
snapshot, so that a snapshot of a big Model costs about what changed in it (Persist.elm).

The pieces one after another are the Model as its codec writes it (Wire.elm), so reading a
snapshot needs none of this: the host keeps the pieces (host/common/src/pieces.rs) and gives them
back joined up.

tools/wire writes a `w3_split_T` for each of the Model's types that can get big, out of these
functions. Such a function gets the value and, from the last snapshot, the value then and its
`Part`: which pieces it was encoded as. A part whose value is `==` to the one before is kept
whole. That is quick for what `update` didn't touch, since both are then the same object, which
`==` looks at first. Otherwise a record is gone through field by field, and a collection chunk by
chunk (`items`).

What `==` can't tell apart is saved as it was before: only 0 and -0, the way Elm has it.

-}

import Array exposing (Array)
import Bytes exposing (Bytes)
import Bytes.Encode
import Dict exposing (Dict)
import Kv exposing (Kv)
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Set exposing (Set)
import Wire


{-| How big pieces are, in bytes.
-}
type alias Limits =
    { -- About how much of a collection goes in a piece.
      piece : Int

    -- A value smaller than this isn't split.
    , small : Int

    -- An item of a collection this big (or its neighbours, on average) is split itself, rather
    -- than put in a piece with others. A piece smaller than this next to a change is
    -- encoded again with it, so changes don't leave ever more small pieces.
    , bigItem : Int
    }


limits : Limits
limits =
    { piece = 262144, small = 16384, bigItem = 65536 }


{-| What a value was encoded as in the last snapshot.
-}
type Part
    = -- One piece: its number, and its bytes.
      Leaf Int Int
      -- A record's or a variant's parts, or a tuple's. With their bytes, as below.
    | Group Int (List Part)
      -- A collection: its length, and then its items.
    | Items Int Part (List Chunk)


{-| Some of a collection's items, next to each other.
-}
type alias Chunk =
    { count : Int, part : Part }


{-| A value encoded for this snapshot, before the new pieces have numbers.
-}
type Draft
    = Kept Part
    | Fresh Bytes
    | FreshGroup (List Draft)
    | FreshItems Bytes (List ( Int, Draft ))


{-| What there was in the last snapshot in the value's place, if anything.
-}
type alias Before a =
    { limits : Limits, old : Maybe ( a, Part ) }


type Unchanged
    = -- A value that is `==` to the one before needn't be encoded.
      Keep
      -- It must be all the same, as LargeData is in it: LargeData.afterSnapshot takes the ones
      -- that weren't encoded for unused. It can be compared, to find what it was before.
    | EncodeAgain
      -- It can't even be compared: a cache is in it, which may hold functions, or a JSON value.
    | DontCompare


type alias Splitter a =
    { unchanged : Unchanged
    , encode : a -> Bytes.Encode.Encoder
    , split : Before a -> a -> Draft
    }



-- WHAT tools/wire WRITES THE SPLITTERS WITH


{-| A splitter from a type's encoder and its `w3_split_T`.
-}
splitter : Unchanged -> (a -> Bytes.Encode.Encoder) -> (Before a -> a -> Draft) -> Splitter a
splitter unchanged encode split =
    { unchanged = unchanged
    , encode = encode
    , split =
        \before value ->
            case before.old of
                Just ( old, part ) ->
                    case unchanged of
                        Keep ->
                            if old == value then
                                Kept part

                            else
                                split before value

                        EncodeAgain ->
                            split before value

                        DontCompare ->
                            split before value

                Nothing ->
                    split before value
    }


{-| For a value that isn't split: a String, say.
-}
leaf : Unchanged -> (a -> Bytes.Encode.Encoder) -> Splitter a
leaf unchanged encode =
    splitter unchanged encode (\_ value -> fixed (encode value))


{-| What is always small, such as some Ints and Bools: encoded every time.
-}
fixed : Bytes.Encode.Encoder -> Draft
fixed encoder =
    Fresh (Bytes.Encode.encode encoder)


{-| A record's or a variant's parts, in the order they are encoded in: as many each time, for
the same type (and variant).
-}
group : Before a -> List Draft -> Draft
group before drafts =
    case allFresh drafts of
        Just fresh ->
            if totalWidth fresh < before.limits.small then
                Fresh (join fresh)

            else
                FreshGroup drafts

        Nothing ->
            FreshGroup drafts


{-| Part number `index` (from 0) of a record: a field.
-}
field : Before r -> Int -> (r -> a) -> Splitter a -> r -> Draft
field before index get split record =
    split.split
        { limits = before.limits
        , old =
            case before.old of
                Just ( old, part ) ->
                    childAt index part |> Maybe.map (\child -> ( get old, child ))

                Nothing ->
                    Nothing
        }
        (get record)


{-| Part number `index` of a variant: an argument. `get` gives the argument of a value that is
this variant.
-}
argument : Before t -> Int -> (t -> Maybe a) -> Splitter a -> a -> Draft
argument before index get split value =
    split.split
        { limits = before.limits
        , old =
            case before.old of
                Just ( old, part ) ->
                    Maybe.map2 Tuple.pair (get old) (childAt index part)

                Nothing ->
                    Nothing
        }
        value


childAt : Int -> Part -> Maybe Part
childAt index part =
    case part of
        Group _ parts ->
            List.drop index parts |> List.head

        Leaf _ _ ->
            Nothing

        Items _ _ _ ->
            Nothing


maybe : Splitter a -> Splitter (Maybe a)
maybe item =
    splitter item.unchanged
        (\value ->
            case value of
                Just a ->
                    Bytes.Encode.sequence [ Bytes.Encode.unsignedInt8 1, item.encode a ]

                Nothing ->
                    Bytes.Encode.unsignedInt8 0
        )
        (\before value ->
            case value of
                Just a ->
                    group before [ fixed (Bytes.Encode.unsignedInt8 1), argument before 1 identity item a ]

                Nothing ->
                    fixed (Bytes.Encode.unsignedInt8 0)
        )


tuple2 : Splitter a -> Splitter b -> Splitter ( a, b )
tuple2 a b =
    splitter (both a.unchanged b.unchanged)
        (\( x, y ) -> Bytes.Encode.sequence [ a.encode x, b.encode y ])
        (\before value -> group before [ field before 0 Tuple.first a value, field before 1 Tuple.second b value ])


tuple3 : Splitter a -> Splitter b -> Splitter c -> Splitter ( a, b, c )
tuple3 a b c =
    splitter (both a.unchanged (both b.unchanged c.unchanged))
        (\( x, y, z ) -> Bytes.Encode.sequence [ a.encode x, b.encode y, c.encode z ])
        (\before value ->
            group before
                [ field before 0 (\( x, _, _ ) -> x) a value
                , field before 1 (\( _, y, _ ) -> y) b value
                , field before 2 (\( _, _, z ) -> z) c value
                ]
        )


both : Unchanged -> Unchanged -> Unchanged
both a b =
    case a of
        Keep ->
            b

        EncodeAgain ->
            case b of
                Keep ->
                    EncodeAgain

                EncodeAgain ->
                    EncodeAgain

                DontCompare ->
                    DontCompare

        DontCompare ->
            DontCompare


{-| The collections take how a length is encoded (Wire.encodeSnapshotInt) first.
-}
list : (Int -> Bytes.Encode.Encoder) -> Splitter a -> Splitter (List a)
list encodeLength item =
    items encodeLength Array.fromList item


array : (Int -> Bytes.Encode.Encoder) -> Splitter a -> Splitter (Array a)
array encodeLength item =
    items encodeLength identity item


set : (Int -> Bytes.Encode.Encoder) -> Splitter comparable -> Splitter (Set comparable)
set encodeLength item =
    items encodeLength (\value -> Array.fromList (Set.toList value)) item


seqSet : (Int -> Bytes.Encode.Encoder) -> Splitter a -> Splitter (SeqSet a)
seqSet encodeLength item =
    items encodeLength (\value -> Array.fromList (SeqSet.toList value)) item


dict : (Int -> Bytes.Encode.Encoder) -> Splitter comparable -> Splitter v -> Splitter (Dict comparable v)
dict encodeLength key value =
    items encodeLength (\entries -> Array.fromList (Dict.toList entries)) (tuple2 key value)


seqDict : (Int -> Bytes.Encode.Encoder) -> Splitter k -> Splitter v -> Splitter (SeqDict k v)
seqDict encodeLength key value =
    items encodeLength (\entries -> Array.fromList (SeqDict.toList entries)) (tuple2 key value)


{-| In the order Wire.encodeKv writes the entries.
-}
kv : (Int -> Bytes.Encode.Encoder) -> Splitter k -> Splitter v -> Splitter (Kv k v)
kv encodeLength key value =
    items encodeLength (\entries -> Array.fromList (Wire.kvEntries entries)) (tuple2 key value)



-- COLLECTIONS


{-| A collection's items, by their index. The functions that work on them (below) don't know
the items' type, so that eco makes them once rather than for each type of item.
-}
type alias Source =
    { count : Int
    , limits : Limits
    , unchanged : Unchanged

    -- How many items from this index in the old collection on, and this one in the new, are the
    -- same, counting up to a number of them.
    , sameRun : Int -> Int -> Int -> Int

    -- The items from this index on, this many.
    , encode : Int -> Int -> Bytes

    -- The item at the second index, split, given where it was and its part.
    , split : Maybe ( Int, Part ) -> Int -> Draft
    }


{-| Collections are encoded as their length and then their items, which are kept in chunks of
about `limits.piece` bytes. When a collection has changed, the chunks of the last snapshot are
found back in it (`match`) wherever items were added, removed or changed around them, and only
what is between them is encoded.
-}
items : (Int -> Bytes.Encode.Encoder) -> (c -> Array a) -> Splitter a -> Splitter c
items encodeLength toArray item =
    splitter item.unchanged
        (\value ->
            let
                all : Array a
                all =
                    toArray value
            in
            Bytes.Encode.sequence (encodeLength (Array.length all) :: List.map item.encode (Array.toList all))
        )
        (\before value ->
            let
                new : Array a
                new =
                    toArray value

                ( old, chunks ) =
                    case before.old of
                        Just ( oldValue, Items _ _ oldChunks ) ->
                            ( toArray oldValue, oldChunks )

                        Just ( _, Leaf _ _ ) ->
                            ( Array.empty, [] )

                        Just ( _, Group _ _ ) ->
                            ( Array.empty, [] )

                        Nothing ->
                            ( Array.empty, [] )
            in
            splitItems
                (Bytes.Encode.encode (encodeLength (Array.length new)))
                { count = Array.length new
                , limits = before.limits
                , unchanged = item.unchanged
                , sameRun = \oldStart newStart most -> sameRun old new oldStart newStart most 0
                , encode =
                    \start count ->
                        Array.slice start (start + count) new
                            |> Array.toList
                            |> List.map item.encode
                            |> Bytes.Encode.sequence
                            |> Bytes.Encode.encode
                , split =
                    \from index ->
                        case Array.get index new of
                            Just newItem ->
                                item.split
                                    { limits = before.limits
                                    , old =
                                        case from of
                                            Just ( oldIndex, part ) ->
                                                Array.get oldIndex old |> Maybe.map (\oldItem -> ( oldItem, part ))

                                            Nothing ->
                                                Nothing
                                    }
                                    newItem

                            Nothing ->
                                Fresh (join [])
                }
                chunks
        )


sameRun : Array a -> Array a -> Int -> Int -> Int -> Int -> Int
sameRun old new oldStart newStart most count =
    if count >= most then
        count

    else
        case Array.get (oldStart + count) old of
            Just a ->
                case Array.get (newStart + count) new of
                    Just b ->
                        if a == b then
                            sameRun old new oldStart newStart most (count + 1)

                        else
                            count

                    Nothing ->
                        count

            Nothing ->
                count


splitItems : Bytes -> Source -> List Chunk -> Draft
splitItems length source chunks =
    let
        drafts : List ( Int, Draft )
        drafts =
            match source (withStarts 0 chunks)
                |> List.foldl absorb { small = source.limits.bigItem, done = [] }
                |> .done
                |> List.reverse
                |> List.concatMap (segmentDrafts source)
                |> joinSmall source.limits.piece
    in
    case allFresh (List.map Tuple.second drafts) of
        Just fresh ->
            if totalWidth fresh < source.limits.small then
                Fresh (join (length :: fresh))

            else
                FreshItems length drafts

        Nothing ->
            FreshItems length drafts


{-| A chunk of the old collection, and the index of its first item there.
-}
type alias OldChunk =
    ( Int, Chunk )


withStarts : Int -> List Chunk -> List OldChunk
withStarts start chunks =
    List.foldl (\chunk ( at, done ) -> ( at + chunk.count, ( at, chunk ) :: done )) ( start, [] ) chunks
        |> Tuple.second
        |> List.reverse


{-| Some of the new collection's items.
-}
type Segment
    = -- An old chunk, whose items are now from this index on.
      Same Int OldChunk
    | -- Items to encode, from this index on and how many, and the old chunks that were there.
      Changed Int Int (List OldChunk)


{-| Goes through the old chunks and the new items together.
-}
match : Source -> List OldChunk -> List Segment
match source chunks =
    case source.unchanged of
        Keep ->
            matchFrom (2 * List.length chunks + 1) source (searchBudget source chunks) 0 chunks []

        EncodeAgain ->
            matchFrom (2 * List.length chunks + 1) source (searchBudget source chunks) 0 chunks []

        DontCompare ->
            [ Changed 0 source.count chunks ]


{-| How many items `resync` may compare in all. A collection with more changes than that finds
is encoded afresh from there on, which costs about as much.
-}
searchBudget : Source -> List OldChunk -> Int
searchBudget source chunks =
    10000 + 4 * (source.count + List.foldl (\( _, chunk ) total -> total + chunk.count) 0 chunks)


matchFrom : Int -> Source -> Int -> Int -> List OldChunk -> List Segment -> List Segment
matchFrom stepsLeft source budget at chunks done =
    if stepsLeft <= 0 then
        List.reverse (Changed at (source.count - at) chunks :: done)

    else
        case chunks of
            [] ->
                if at < source.count then
                    List.reverse (Changed at (source.count - at) [] :: done)

                else
                    List.reverse done

            ( start, chunk ) :: rest ->
                if source.sameRun start at chunk.count == chunk.count then
                    matchFrom (stepsLeft - 1) source budget (at + chunk.count) rest (Same at ( start, chunk ) :: done)

                else
                    case resync source budget at chunks of
                        Just found ->
                            matchFrom (stepsLeft - 1)
                                source
                                found.budget
                                found.at
                                (List.drop found.skipped chunks)
                                (Changed at (found.at - at) (List.take found.skipped chunks) :: done)

                        Nothing ->
                            List.reverse (Changed at (source.count - at) chunks :: done)


type alias Resynced =
    { budget : Int
    , -- Where in the new collection the chunk after the skipped ones is.
      at : Int
    , skipped : Int
    }


{-| The items at `at` aren't the first of `chunks`: finds one of the next chunks after them.
First where they would be if about as many items were changed as there are now, then anywhere.
-}
resync : Source -> Int -> Int -> List OldChunk -> Maybe Resynced
resync source budget at chunks =
    let
        next : List { skipped : Int, expected : Int, chunk : OldChunk }
        next =
            List.foldl
                (\( start, chunk ) ( expected, done ) ->
                    ( expected + chunk.count
                    , { skipped = List.length done, expected = expected, chunk = ( start, chunk ) } :: done
                    )
                )
                ( at, [] )
                (List.take 8 chunks)
                |> Tuple.second
                |> List.reverse

        nearby : List { at : Int, skipped : Int, chunk : OldChunk }
        nearby =
            List.concatMap
                (\shift -> List.map (\c -> { at = c.expected + shift, skipped = c.skipped, chunk = c.chunk }) next)
                nearbyShifts
    in
    case findIn source at budget nearby of
        Ok found ->
            Just found

        Err left ->
            findFrom source at at left (List.map (\c -> { at = 0, skipped = c.skipped, chunk = c.chunk }) next)


{-| 0, 1, -1, 2, -2 ...
-}
nearbyShifts : List Int
nearbyShifts =
    0 :: List.concatMap (\n -> [ n, -n ]) (List.range 1 16)


{-| The first of the places where the chunk said to be there is, or what is left of the budget.
-}
findIn : Source -> Int -> Int -> List { at : Int, skipped : Int, chunk : OldChunk } -> Result Int Resynced
findIn source from budget places =
    case places of
        [] ->
            Err budget

        place :: rest ->
            let
                ( start, chunk ) =
                    place.chunk
            in
            if place.at < from || place.at + chunk.count > source.count then
                findIn source from budget rest

            else
                let
                    run : Int
                    run =
                        source.sameRun start place.at chunk.count
                in
                if run == chunk.count then
                    Ok { budget = budget, at = place.at, skipped = place.skipped }

                else
                    findIn source from (budget - run - 1) rest


{-| The first index from `at` on where one of the chunks is.
-}
findFrom : Source -> Int -> Int -> Int -> List { at : Int, skipped : Int, chunk : OldChunk } -> Maybe Resynced
findFrom source from at budget chunks =
    if at >= source.count || budget <= 0 then
        Nothing

    else
        case findIn source from budget (List.map (\c -> { c | at = at }) chunks) of
            Ok found ->
                Just found

            Err left ->
                findFrom source from (at + 1) left chunks


{-| Puts small chunks that are kept in with the changed items next to them.
-}
absorb : Segment -> { small : Int, done : List Segment } -> { small : Int, done : List Segment }
absorb segment state =
    case state.done of
        [] ->
            { state | done = [ segment ] }

        last :: before ->
            case segment of
                Same at old ->
                    case last of
                        Same _ _ ->
                            { state | done = segment :: state.done }

                        Changed start count replaced ->
                            if isSmall state.small old && not (isOneForOne count replaced) then
                                { state | done = Changed start (at + (Tuple.second old).count - start) (replaced ++ [ old ]) :: before }

                            else
                                { state | done = segment :: state.done }

                Changed at count replaced ->
                    case last of
                        Same start old ->
                            if isSmall state.small old && not (isOneForOne count replaced) then
                                absorb (Changed start (at + count - start) (old :: replaced)) { state | done = before }

                            else
                                { state | done = segment :: state.done }

                        Changed start _ earlier ->
                            { state | done = Changed start (at + count - start) (earlier ++ replaced) :: before }


isSmall : Int -> OldChunk -> Bool
isSmall small ( _, chunk ) =
    partWidth chunk.part < small


{-| Whether the items were each a chunk of their own before, so each can be split like its
old one.
-}
isOneForOne : Int -> List OldChunk -> Bool
isOneForOne count replaced =
    List.length replaced == count && List.all (\( _, chunk ) -> chunk.count == 1) replaced


segmentDrafts : Source -> Segment -> List ( Int, Draft )
segmentDrafts source segment =
    case segment of
        Same at ( start, chunk ) ->
            case source.unchanged of
                Keep ->
                    [ ( chunk.count, Kept chunk.part ) ]

                EncodeAgain ->
                    changedDrafts source at chunk.count [ ( start, chunk ) ]

                DontCompare ->
                    changedDrafts source at chunk.count [ ( start, chunk ) ]

        Changed at count replaced ->
            changedDrafts source at count replaced


changedDrafts : Source -> Int -> Int -> List OldChunk -> List ( Int, Draft )
changedDrafts source at count replaced =
    if isOneForOne count replaced then
        List.indexedMap (\i ( start, chunk ) -> ( 1, source.split (Just ( start, chunk.part )) (at + i) )) replaced

    else
        freshDrafts source at (at + count) 8 []


{-| Encodes the items from `at` up to `end` in chunks of about `limits.piece` bytes, `count` in
the next one: a few at first, then as many as the size of the ones before makes it.
-}
freshDrafts : Source -> Int -> Int -> Int -> List ( Int, Draft ) -> List ( Int, Draft )
freshDrafts source at end count done =
    if at >= end then
        List.reverse done

    else
        let
            size : Int
            size =
                clamp 1 (end - at) count

            bytes : Bytes
            bytes =
                source.encode at size

            average : Int
            average =
                Bytes.width bytes // size
        in
        if average >= source.limits.bigItem then
            freshDrafts source
                (at + size)
                end
                8
                (List.foldl (\i rest -> ( 1, source.split Nothing i ) :: rest) done (List.range at (at + size - 1)))

        else if size > 1 && count > 1 && Bytes.width bytes > 4 * source.limits.piece then
            -- The items are far bigger than the ones before.
            freshDrafts source at end (min (count - 1) (size // 4)) done

        else
            freshDrafts source
                (at + size)
                end
                (clamp 1 (size * 4) (source.limits.piece // max 1 average))
                (( size, Fresh bytes ) :: done)


{-| Joins new chunks next to each other while they are at most `most` bytes together.
-}
joinSmall : Int -> List ( Int, Draft ) -> List ( Int, Draft )
joinSmall most drafts =
    let
        flush : { count : Int, width : Int, fresh : List Bytes, done : List ( Int, Draft ) } -> List ( Int, Draft )
        flush state =
            case state.fresh of
                [] ->
                    state.done

                [ one ] ->
                    ( state.count, Fresh one ) :: state.done

                _ ->
                    ( state.count, Fresh (join (List.reverse state.fresh)) ) :: state.done

        keep : ( Int, Draft ) -> { count : Int, width : Int, fresh : List Bytes, done : List ( Int, Draft ) } -> { count : Int, width : Int, fresh : List Bytes, done : List ( Int, Draft ) }
        keep draft state =
            { count = 0, width = 0, fresh = [], done = draft :: flush state }
    in
    drafts
        |> List.foldl
            (\( count, draft ) state ->
                case draft of
                    Fresh bytes ->
                        if state.width + Bytes.width bytes <= most then
                            { state
                                | count = state.count + count
                                , width = state.width + Bytes.width bytes
                                , fresh = bytes :: state.fresh
                            }

                        else
                            { count = count, width = Bytes.width bytes, fresh = [ bytes ], done = flush state }

                    Kept _ ->
                        keep ( count, draft ) state

                    FreshGroup _ ->
                        keep ( count, draft ) state

                    FreshItems _ _ ->
                        keep ( count, draft ) state
            )
            { count = 0, width = 0, fresh = [], done = [] }
        |> flush
        |> List.reverse


allFresh : List Draft -> Maybe (List Bytes)
allFresh drafts =
    List.foldr
        (\draft rest ->
            case draft of
                Fresh bytes ->
                    Maybe.map ((::) bytes) rest

                Kept _ ->
                    Nothing

                FreshGroup _ ->
                    Nothing

                FreshItems _ _ ->
                    Nothing
        )
        (Just [])
        drafts


totalWidth : List Bytes -> Int
totalWidth all =
    List.foldl (\bytes total -> total + Bytes.width bytes) 0 all


join : List Bytes -> Bytes
join all =
    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.bytes all))


partWidth : Part -> Int
partWidth part =
    case part of
        Leaf _ width ->
            width

        Group width _ ->
            width

        Items width _ _ ->
            width



-- SAVING


{-| A piece of a snapshot. The program numbers its pieces, each new one with a number it
hasn't used before.
-}
type Piece
    = New Int Bytes
      -- The same as in the snapshot before this one.
    | Again Int


{-| The pieces of a value, in order, how many bytes they are, what to give as `Before` the
next time, and the next number a piece can have.
-}
type alias Saved =
    { pieces : List Piece, width : Int, part : Part, next : Int }


{-| Numbers a value's new pieces, from `next` on.
-}
save : Int -> Draft -> Saved
save next draft =
    let
        ( part, numbered ) =
            number draft { next = next, pieces = [] }
    in
    { pieces = List.reverse numbered.pieces, width = partWidth part, part = part, next = numbered.next }


type alias Numbered =
    { next : Int
    , -- The last one first.
      pieces : List Piece
    }


number : Draft -> Numbered -> ( Part, Numbered )
number draft state =
    case draft of
        Kept part ->
            ( part, { state | pieces = again part state.pieces } )

        Fresh bytes ->
            numberBytes bytes state

        FreshGroup drafts ->
            let
                ( parts, after ) =
                    numberAll drafts state
            in
            ( Group (List.foldl (\part total -> total + partWidth part) 0 parts) parts, after )

        FreshItems length chunks ->
            let
                ( lengthPart, afterLength ) =
                    numberBytes length state

                ( parts, after ) =
                    numberAll (List.map Tuple.second chunks) afterLength
            in
            ( Items
                (List.foldl (\part total -> total + partWidth part) (partWidth lengthPart) parts)
                lengthPart
                (List.map2 (\( count, _ ) part -> { count = count, part = part }) chunks parts)
            , after
            )


numberBytes : Bytes -> Numbered -> ( Part, Numbered )
numberBytes bytes state =
    ( Leaf state.next (Bytes.width bytes), { next = state.next + 1, pieces = New state.next bytes :: state.pieces } )


numberAll : List Draft -> Numbered -> ( List Part, Numbered )
numberAll drafts state =
    List.foldl
        (\draft ( parts, before ) ->
            let
                ( part, after ) =
                    number draft before
            in
            ( part :: parts, after )
        )
        ( [], state )
        drafts
        |> Tuple.mapFirst List.reverse


{-| A kept part's pieces, onto the ones before (the last one first).
-}
again : Part -> List Piece -> List Piece
again part pieces =
    case part of
        Leaf id _ ->
            Again id :: pieces

        Group _ parts ->
            List.foldl again pieces parts

        Items _ length chunks ->
            List.foldl (\chunk done -> again chunk.part done) (again length pieces) chunks
