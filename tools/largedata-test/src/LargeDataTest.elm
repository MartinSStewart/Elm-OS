module LargeDataTest exposing (main)

{-| Checks of eco/system's LargeData (tools/eco-patched/0001-large-data.patch), run by
`make test-largedata` natively and in JS: what each check finds is printed, one line
each, "ok" or "FAIL".
-}

import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Bytes.Encode as BE
import LargeData exposing (LargeData)


encodeText : String -> Bytes
encodeText s =
    BE.encode (BE.sequence [ BE.unsignedInt32 Bytes.BE (BE.getStringWidth s), BE.string s ])


textDecoder : BD.Decoder String
textDecoder =
    BD.unsignedInt32 Bytes.BE |> BD.andThen BD.string


encodeRec : { n : Int, s : String } -> Bytes
encodeRec r =
    BE.encode (BE.sequence [ BE.unsignedInt32 Bytes.BE r.n, BE.unsignedInt32 Bytes.BE (BE.getStringWidth r.s), BE.string r.s ])


recDecoder : BD.Decoder { n : Int, s : String }
recDecoder =
    BD.map2 (\n s -> { n = n, s = s }) (BD.unsignedInt32 Bytes.BE) textDecoder


type Wrapped
    = Wrapped String Int


check : String -> (() -> Bool) -> String
check name ok =
    (if ok () then
        "ok   "

     else
        "FAIL "
    )
        ++ name


storeText : LargeData String -> String
storeText =
    LargeData.store "Text" 7 encodeText textDecoder


{-| Each check runs in turn (the kernel's table changes as they go, so their order
matters): a check stores what it needs itself, which gives the same key each time.
-}
run : () -> List String
run () =
    let
        a =
            LargeData.set ("hel" ++ String.fromInt 1 ++ "lo")

        c =
            LargeData.set "other"

        big =
            LargeData.set (String.repeat 100000 "x")

        recs () =
            List.map (\i -> LargeData.set { n = i, s = String.repeat 1000 (String.fromInt i) }) (List.range 1 50)

        keyA () =
            storeText a

        readA typeName current =
            LargeData.stored { typeName = typeName, current = current } (BD.decode textDecoder) (keyA ())

        -- What a migration does: the value passed on to a newer type, unread.
        migratedKey () =
            readA "OldText" False
                |> Maybe.map (LargeData.migrate >> LargeData.migrate)
                |> Maybe.map (LargeData.store "Wrapped" 8 (\_ -> encodeText "never") BD.fail)

        -- ... and the newer types' codec reading it, with the migration for format 7.
        upgraded () =
            migratedKey ()
                |> Maybe.andThen
                    (LargeData.stored { typeName = "Wrapped", current = False }
                        (BD.decode textDecoder >> Maybe.map (\s -> Wrapped (String.toUpper s) (String.length s)))
                    )
    in
    -- foldl, which runs them first to last (List.map runs them last first in JS).
    List.foldl (\( name, ok ) done -> check name ok :: done) []
        [ ( "equal values give equal handles", \() -> a == LargeData.set ("hel" ++ "1lo") )
        , ( "different values give different handles", \() -> a /= c )
        , ( "get gives what set was given", \() -> LargeData.get a == "hel1lo" && LargeData.get c == "other" )
        , ( "a key names its format", \() -> LargeData.keyFormat (keyA ()) == Just 7 )
        , ( "a key with no format is the host's", \() -> LargeData.keyFormat (String.repeat 64 "0" ++ "-h-0") == Nothing )

        -- A value stored already isn't encoded again: this encoder would give other bytes.
        , ( "storing again gives the same key, without encoding again", \() -> keyA () == LargeData.store "Text" 7 (\_ -> encodeText "never") textDecoder a )
        , ( "stored finds the same value", \() -> readA "Text" True == Just a )
        , ( "the same file as another type is another value", \() -> readA "Other" True /= Just a && Maybe.map LargeData.get (readA "Other" True) == Just "hel1lo" )
        , ( "a big value reads back", \() -> String.length (LargeData.get big) == 100000 )
        , ( "evict drops stored values from memory (none in JS), and get reads them back"
          , \() ->
                let
                    -- Each step uses the one before, so they run in this order.
                    resident =
                        String.length (storeText big) + String.length (LargeData.get big)

                    freed =
                        if resident > 0 then
                            LargeData.evict 0

                        else
                            -1

                    again =
                        if freed >= 0 then
                            LargeData.evict 0

                        else
                            -1

                    after =
                        if again >= 0 then
                            String.length (LargeData.get big)

                        else
                            0
                in
                (freed == 0 || freed >= 100000) && again == 0 && after == 100000
          )
        , ( "records intern", \() -> recs () == recs () )
        , ( "records read back (evicted, with ECO_LARGE_DATA_RAM=1)"
          , \() ->
                let
                    stored =
                        recs ()

                    keys =
                        List.map (LargeData.store "Rec" 1 encodeRec recDecoder) stored
                in
                List.length keys == 50 && List.map (LargeData.get >> .n) stored == List.range 1 50
          )
        , ( "a missing file is Nothing", \() -> LargeData.stored { typeName = "Text", current = True } (BD.decode textDecoder) (String.repeat 64 "0" ++ "-x-1@7") == Nothing )
        , ( "a migrated value keeps its file and format, with its hash not known"
          , \() -> Maybe.map (String.split "-" >> List.drop 1) (migratedKey ()) == Just [ "u", "0@7" ] && Maybe.map (String.left 64) (migratedKey ()) == Just (String.left 64 (keyA ()))
          )
        , ( "the newer codec reads a migrated value with the migrations", \() -> Maybe.map LargeData.get (upgraded ()) == Just (Wrapped "HEL1LO" 6) )
        , ( "once read, an equal set is the same value", \() -> Just (LargeData.set (Wrapped "HEL1LO" 6)) == upgraded () )
        , ( "afterSnapshot lists the files stored"
          , \() ->
                let
                    files =
                        LargeData.afterSnapshot (encodeText (keyA () ++ storeText big))
                in
                List.member (String.left 64 (keyA ())) files && List.member (String.left 64 (storeText big)) files
          )
        ]
        |> List.reverse


main : Program () () ()
main =
    Platform.worker
        { init = \_ -> ( Debug.log (String.join "\n" ("" :: run ())) (), Cmd.none )
        , update = \_ m -> ( m, Cmd.none )
        , subscriptions = \_ -> Sub.none
        }
