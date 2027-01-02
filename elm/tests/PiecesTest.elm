module PiecesTest exposing (suite)

{-| Pieces.elm: whatever a value was before, its pieces one after another are what its codec
writes, and a small change to a big one gives few new bytes.
-}

import Array
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict
import ElmOs
import Expect
import Fuzz
import Kv
import LargeData
import Main
import Pieces
import SeqDict
import SeqSet
import Set
import Test exposing (Test)
import Wire
import WireFuzz


{-| So small that the values of these tests are split everywhere they can be.
-}
tiny : Pieces.Limits
tiny =
    { piece = 12, small = 6, bigItem = 8 }


{-| Saves the values one after another, as Persist.elm does, and gives for each what the host
has then, joined up, and how many bytes were new.
-}
saveAll : Pieces.Limits -> Pieces.Splitter a -> List a -> List ( Result String (List Int), Int )
saveAll limits splitter values =
    let
        step value state =
            let
                saved : Pieces.Saved
                saved =
                    splitter.split { limits = limits, old = state.old } value |> Pieces.save state.next

                stored : List ( Int, Maybe Bytes )
                stored =
                    List.map
                        (\piece ->
                            case piece of
                                Pieces.New id data ->
                                    ( id, Just data )

                                Pieces.Again id ->
                                    ( id, Dict.get id state.pieces )
                        )
                        saved.pieces

                joined : Result String (List Int)
                joined =
                    case List.foldr (\( _, data ) rest -> Maybe.map2 (::) data rest) (Just []) stored of
                        Just all ->
                            let
                                bytes =
                                    Bytes.Encode.encode (Bytes.Encode.sequence (List.map Bytes.Encode.bytes all))
                            in
                            if Bytes.width bytes == saved.width then
                                Ok (byteList bytes)

                            else
                                Err
                                    ("width "
                                        ++ String.fromInt saved.width
                                        ++ ", but "
                                        ++ String.fromInt (Bytes.width bytes)
                                        ++ " bytes"
                                    )

                        Nothing ->
                            Err "a piece the host doesn't have"

                new : Int
                new =
                    List.map
                        (\piece ->
                            case piece of
                                Pieces.New _ data ->
                                    Bytes.width data

                                Pieces.Again _ ->
                                    0
                        )
                        saved.pieces
                        |> List.sum
            in
            { old = Just ( value, saved.part )
            , next = saved.next
            , pieces = List.filterMap (\( id, data ) -> Maybe.map (Tuple.pair id) data) stored |> Dict.fromList
            , results = ( joined, new ) :: state.results
            }
    in
    List.foldl step { old = Nothing, next = 0, pieces = Dict.empty, results = [] } values
        |> .results
        |> List.reverse


byteList : Bytes -> List Int
byteList bytes =
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( left, done ) ->
                if left == 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

                else
                    Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( left - 1, byte :: done )) Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []


expectEncoded : Pieces.Splitter a -> List a -> Expect.Expectation
expectEncoded splitter values =
    saveAll tiny splitter values
        |> List.map Tuple.first
        |> Expect.equal (List.map (\value -> Ok (byteList (Bytes.Encode.encode (splitter.encode value)))) values)


int : Pieces.Splitter Int
int =
    Pieces.leaf Pieces.Keep Wire.encodeSnapshotInt


string : Pieces.Splitter String
string =
    Pieces.leaf Pieces.Keep Wire.encodeString


ints : Pieces.Splitter (List Int)
ints =
    Pieces.list Wire.encodeSnapshotInt int


{-| How many of the values' bytes were new, with the limits the program has.
-}
newBytes : Pieces.Splitter a -> List a -> List Int
newBytes splitter values =
    saveAll Pieces.limits splitter values |> List.map Tuple.second


{-| A list, and edits of it one after another: the kinds of change an app makes.
-}
editedLists : Fuzz.Fuzzer (List (List Int))
editedLists =
    let
        edit : Fuzz.Fuzzer (List Int -> List Int)
        edit =
            Fuzz.map3
                (\kind at value list ->
                    let
                        index =
                            modBy (List.length list + 1) at
                    in
                    case kind of
                        0 ->
                            value :: list

                        1 ->
                            List.take index list ++ value :: List.drop index list

                        2 ->
                            List.take index list ++ List.drop (index + 1) list

                        3 ->
                            List.take index list ++ value :: List.drop (index + 1) list

                        4 ->
                            List.drop index list

                        5 ->
                            List.take index list

                        6 ->
                            List.reverse list

                        _ ->
                            list ++ List.repeat 5 value
                )
                (Fuzz.intRange 0 7)
                (Fuzz.intRange 0 1000)
                (Fuzz.intRange 0 3)
    in
    Fuzz.map2
        (\start edits ->
            List.foldl (\change lists -> change (Maybe.withDefault [] (List.head lists)) :: lists) [ start ] edits
                |> List.reverse
        )
        (Fuzz.listOfLengthBetween 0 60 (Fuzz.intRange 0 3))
        (Fuzz.listOfLengthBetween 1 8 edit)


model : Pieces.Splitter Main.Model
model =
    Pieces.splitter Pieces.DontCompare ElmOs.codecs.encodeModel ElmOs.codecs.splitModel


big : Int -> List Int
big count =
    List.range 1000000 (1000000 + count - 1)


suite : Test
suite =
    Test.describe "Pieces"
        [ Test.fuzz editedLists "a list edited again and again" (expectEncoded ints)
        , Test.fuzz editedLists
            "lists of lists, with big items"
            (\lists ->
                expectEncoded (Pieces.list Wire.encodeSnapshotInt ints)
                    (List.indexedMap
                        (\i list -> [ list, List.repeat 20 1, List.reverse list ] ++ List.repeat (modBy 3 i) list)
                        lists
                    )
            )
        , Test.fuzz editedLists
            "the other collections"
            (\lists ->
                Expect.all
                    [ \_ -> expectEncoded (Pieces.array Wire.encodeSnapshotInt int) (List.map Array.fromList lists)
                    , \_ ->
                        expectEncoded
                            (Pieces.dict Wire.encodeSnapshotInt int string)
                            (List.map
                                (\list ->
                                    Dict.fromList (List.indexedMap (\i n -> ( i + n, String.repeat n "ab" )) list)
                                )
                                lists
                            )
                    , \_ ->
                        expectEncoded
                            (Pieces.seqDict Wire.encodeSnapshotInt string ints)
                            (List.map
                                (\list ->
                                    SeqDict.fromList
                                        (List.indexedMap (\i n -> ( String.fromInt (i + n), List.range 0 n )) list)
                                )
                                lists
                            )
                    , \_ ->
                        expectEncoded
                            (Pieces.set Wire.encodeSnapshotInt int)
                            (List.map (\list -> Set.fromList (List.indexedMap (\i n -> i * 4 + n) list)) lists)
                    , \_ ->
                        expectEncoded
                            (Pieces.seqSet Wire.encodeSnapshotInt string)
                            (List.map
                                (\list -> SeqSet.fromList (List.indexedMap (\i n -> String.fromInt (i * 4 + n)) list))
                                lists
                            )
                    , \_ ->
                        expectEncoded
                            (Pieces.kv Wire.encodeSnapshotInt string int)
                            (List.map
                                (\list ->
                                    List.indexedMap (\i n -> ( String.fromInt (i + n), n )) list
                                        |> List.foldl (\( k, v ) all -> Kv.insert k v all) Kv.empty
                                )
                                lists
                            )
                    , \_ ->
                        expectEncoded
                            (Pieces.maybe ints)
                            (Nothing :: List.concatMap (\list -> [ Just list, Nothing, Just (0 :: list) ]) lists)
                    , \_ ->
                        expectEncoded
                            (Pieces.tuple3 ints string ints)
                            (List.map (\list -> ( list, "a longer string", List.reverse list )) lists)
                    ]
                    ()
            )
        , Test.fuzz editedLists
            "items that can't be compared"
            (\lists ->
                expectEncoded
                    (Pieces.list Wire.encodeSnapshotInt (Pieces.leaf Pieces.DontCompare Wire.encodeSnapshotInt))
                    lists
            )
        , Test.fuzzWith { runs = 15, distribution = Test.noDistribution }
            (Fuzz.listOfLength 3 thisBuild)
            "random Models, one after another"
            (\encoders ->
                let
                    models : List Main.Model
                    models =
                        List.filterMap
                            (\encoder -> Bytes.Decode.decode ElmOs.codecs.modelDecoder (Bytes.Encode.encode encoder))
                            encoders
                in
                if List.length models == 3 then
                    -- Also each with a part of the one before.
                    List.map2
                        (\a b -> { a | paint = b.paint, hackerNews = b.hackerNews, uiState = b.uiState })
                        models
                        (List.drop 1 models)
                        ++ models
                        |> expectEncoded model

                else
                    Expect.fail "a random Model doesn't read back"
            )
        , Test.test "a value that didn't change has no new bytes"
            (\_ -> newBytes ints [ big 100000, big 100000 ] |> List.drop 1 |> Expect.equal [ 0 ])
        , Test.test "one change to a big collection encodes about a piece again"
            (\_ ->
                let
                    before =
                        big 300000
                in
                newBytes ints
                    [ before
                    , 7 :: before
                    , List.take 150000 before ++ 7 :: List.drop 150001 before
                    , List.take 299000 before
                    , List.take 1000 before ++ List.drop 200000 before
                    ]
                    |> List.map (\bytes -> bytes < 3 * Pieces.limits.piece)
                    |> Expect.equal [ False, True, True, True, True ]
            )
        , Test.test "an undo list that is full: one more in front, one less at the end"
            (\_ ->
                let
                    states =
                        List.map (\n -> big (30000 + n)) (List.range 1 20)
                in
                newBytes (Pieces.list Wire.encodeSnapshotInt ints) [ states, big 5000 :: List.take 19 states ]
                    |> List.drop 1
                    |> List.map (\bytes -> bytes < 100000)
                    |> Expect.equal [ True ]
            )
        , Test.test "many small changes don't leave many small pieces"
            (\_ ->
                let
                    lists =
                        List.foldl
                            (\n done -> (n :: Maybe.withDefault [] (List.head done)) :: done)
                            [ big 100000 ]
                            (List.range 1 100)
                            |> List.reverse

                    count list =
                        List.length list
                in
                List.foldl
                    (\value state ->
                        let
                            saved =
                                ints.split { limits = Pieces.limits, old = state.old } value |> Pieces.save state.next
                        in
                        { old = Just ( value, saved.part )
                        , next = saved.next
                        , most = max state.most (count saved.pieces)
                        }
                    )
                    { old = Nothing, next = 0, most = 0 }
                    lists
                    |> .most
                    |> Expect.atMost 6
            )
        , Test.test "a LargeData is reached by each snapshot, changed or not"
            (\_ ->
                let
                    data =
                        LargeData.set (Bytes.Encode.encode (Bytes.Encode.string "a LargeData in PiecesTest"))

                    encode =
                        Wire.encodeLargeData "Bytes.Bytes" 0 Wire.encodeBytes Wire.decodeBytes

                    splitter =
                        Pieces.list Wire.encodeSnapshotInt (Pieces.leaf Pieces.Keep encode)

                    snapshot value state =
                        let
                            saved =
                                splitter.split { limits = Pieces.limits, old = state.old } value
                                    |> Pieces.save state.next
                        in
                        { old = Just ( value, saved.part )
                        , next = saved.next
                        , log =
                            ( count saved.pieces
                            , Bytes.width (Wire.afterSnapshot (Wire.toBytes (Wire.encodeInt saved.width)) saved.refs)
                                // 65
                            )
                                :: state.log
                        }

                    count pieces =
                        List.filter
                            (\piece ->
                                case piece of
                                    Pieces.New _ _ ->
                                        True

                                    Pieces.Again _ ->
                                        False
                            )
                            pieces
                            |> List.length
                in
                -- How many new pieces each has, and how many files it needs. The first also has what
                -- other tests stored.
                List.foldl snapshot { old = Nothing, next = 0, log = [] } [ [], [ data ], [ data ], [] ]
                    |> .log
                    |> List.reverse
                    |> List.drop 1
                    |> Expect.equal [ ( 1, 1 ), ( 0, 1 ), ( 1, 0 ) ]
            )
        ]


thisBuild : Fuzz.Fuzzer Bytes.Encode.Encoder
thisBuild =
    WireFuzz.versions
        |> List.filter (\v -> v.version == Nothing)
        |> List.head
        |> Maybe.map .model
        |> Maybe.withDefault (Fuzz.constant (Bytes.Encode.sequence []))
