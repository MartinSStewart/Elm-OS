module Music.Archive exposing (Album, Track, albumUrl, decodeSearch, decodeTracks, fileName, licenceName, searchUrl)

{-| Music from the Internet Archive's netlabels collection, whose labels publish under
Creative Commons licences: searching it, and listing an album's songs.
<https://archive.org/developers/md-read.html>
-}

import AudioFile
import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Dict
import Json.Decode


type alias Album =
    { identifier : String, title : String, artist : String, licence : String }


type alias Track =
    { title : String, artist : String, url : String }


{-| The most the host downloads (host/init/src/http.rs, MAX\_BODY).
-}
maxSize : Int
maxSize =
    16 * 1024 * 1024


{-| Albums with these words in them, the most downloaded first. With no words, all of them.
-}
searchUrl : String -> String
searchUrl words =
    let
        -- Only letters, digits and spaces, so that what is typed can't change the query.
        cleaned : String
        cleaned =
            String.map
                (\char ->
                    if Char.isAlphaNum char || Char.toCode char > 127 then
                        char

                    else
                        ' '
                )
                words
                |> String.words
                |> List.filter (\word -> word /= "AND" && word /= "OR" && word /= "NOT")
                |> String.join " "

        query : String
        query =
            "mediatype:audio AND collection:netlabels AND licenseurl:*creativecommons*"
                ++ (if String.isEmpty cleaned then
                        ""

                    else
                        " AND (" ++ cleaned ++ ")"
                   )
    in
    "https://archive.org/advancedsearch.php?q="
        ++ encodePercent query
        ++ "&fl%5B%5D=identifier&fl%5B%5D=title&fl%5B%5D=creator&fl%5B%5D=licenseurl&sort%5B%5D=downloads+desc&rows=40&output=json"


albumUrl : String -> String
albumUrl identifier =
    "https://archive.org/metadata/" ++ encodePercent identifier


{-| A field that is a string, or a list of them when there are several.
-}
text : String -> Json.Decode.Decoder String
text name =
    Json.Decode.oneOf
        [ Json.Decode.field name Json.Decode.string
        , Json.Decode.field name (Json.Decode.list Json.Decode.string) |> Json.Decode.map (String.join ", ")
        , Json.Decode.succeed ""
        ]


decodeSearch : Json.Decode.Decoder (List Album)
decodeSearch =
    Json.Decode.at [ "response", "docs" ]
        (Json.Decode.list
            (Json.Decode.map4 Album
                (Json.Decode.field "identifier" Json.Decode.string)
                (text "title")
                (text "creator")
                (text "licenseurl" |> Json.Decode.map licenceName)
            )
        )


type alias File =
    { name : String, title : String, artist : String, format : String, size : Int }


decodeFile : Json.Decode.Decoder File
decodeFile =
    Json.Decode.map5 File
        (text "name")
        (text "title")
        (Json.Decode.map2
            (\artist creator ->
                if String.isEmpty artist then
                    creator

                else
                    artist
            )
            (text "artist")
            (text "creator")
        )
        (text "format")
        (text "size" |> Json.Decode.map (\size -> String.toInt size |> Maybe.withDefault 0))


{-| The songs of an album that are small enough to download. An album often has a song at
several bit rates, as MP3s and Ogg files, and the biggest that fits is taken. The archive makes the Ogg
files itself, and only the one a song was made from has its names.
-}
decodeTracks : Album -> Json.Decode.Decoder (List Track)
decodeTracks album =
    Json.Decode.field "files" (Json.Decode.list decodeFile)
        |> Json.Decode.map
            (\files ->
                List.filter
                    (\file ->
                        List.any (\ending -> String.endsWith ending (String.toLower file.name)) [ ".mp3", ".ogg" ]
                    )
                    files
                    |> List.foldl
                        (\file songs ->
                            Dict.update
                                (songKey file.name)
                                (\others -> Just (file :: Maybe.withDefault [] others))
                                songs
                        )
                        Dict.empty
                    |> Dict.values
                    |> List.filterMap
                        (\versions ->
                            List.filter (\file -> file.size <= maxSize) versions
                                |> List.sortBy .size
                                |> List.reverse
                                |> List.head
                                |> Maybe.map
                                    (\file ->
                                        toTrack album
                                            { file
                                                | title = firstNonEmpty (file.title :: List.map .title versions)
                                                , artist = firstNonEmpty (file.artist :: List.map .artist versions)
                                            }
                                    )
                        )
            )


firstNonEmpty : List String -> String
firstNonEmpty strings =
    List.filter (\string -> string /= "") strings |> List.head |> Maybe.withDefault ""


{-| A file's name without what tells its bit rates apart, as in "song\_64kb.mp3".
-}
songKey : String -> String
songKey name =
    String.toLower name
        |> String.dropRight 4
        |> (\stem ->
                List.foldl
                    (\suffix key ->
                        if String.endsWith suffix key then
                            String.dropRight (String.length suffix) key

                        else
                            key
                    )
                    stem
                    [ "_64kb", "_vbr", "_128kb" ]
           )


toTrack : Album -> File -> Track
toTrack album file =
    { title =
        if String.isEmpty file.title then
            fileName file.name

        else
            file.title
    , artist =
        if String.isEmpty file.artist then
            album.artist

        else
            file.artist
    , url =
        "https://archive.org/download/"
            ++ encodePercent album.identifier
            ++ "/"
            ++ (String.split "/" file.name |> List.map encodePercent |> String.join "/")
    }


{-| The last part of an address or a path, without the ".mp3" or so of a sound file.
-}
fileName : String -> String
fileName url =
    let
        path : String
        path =
            String.split "?" url |> List.head |> Maybe.withDefault url

        name : String
        name =
            String.split "/" path |> List.reverse |> List.head |> Maybe.withDefault url
    in
    AudioFile.withoutEnding (String.replace "%20" " " name)


{-| "<http://creativecommons.org/licenses/by-nc-sa/4.0/>" is "CC BY-NC-SA 4.0".
-}
licenceName : String -> String
licenceName url =
    case String.split "/" url |> List.filter (\part -> part /= "") of
        _ :: _ :: "licenses" :: kind :: rest ->
            String.join " " ("CC" :: String.toUpper kind :: List.take 1 rest)

        _ :: _ :: "publicdomain" :: kind :: _ ->
            if kind == "zero" then
                "CC0"

            else
                "Public domain"

        _ ->
            url


{-| Every byte of the text's UTF-8 but letters, digits and "-_.~" as %XX. (elm/url has this
too, but isn't among the program's dependencies.)
-}
encodePercent : String -> String
encodePercent string =
    let
        bytes : Bytes
        bytes =
            Bytes.Encode.encode (Bytes.Encode.string string)

        step : ( Int, String ) -> Bytes.Decode.Decoder (Bytes.Decode.Step ( Int, String ) String)
        step ( left, encoded ) =
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done encoded)

            else
                Bytes.Decode.map
                    (\byte -> Bytes.Decode.Loop ( left - 1, encoded ++ encodeByte byte ))
                    Bytes.Decode.unsignedInt8
    in
    Bytes.Decode.decode (Bytes.Decode.loop ( Bytes.width bytes, "" ) step) bytes
        |> Maybe.withDefault ""


encodeByte : Int -> String
encodeByte byte =
    let
        char : Char
        char =
            Char.fromCode byte

        hex : Int -> String
        hex digit =
            String.slice digit (digit + 1) "0123456789ABCDEF"
    in
    if (byte < 128 && Char.isAlphaNum char) || String.contains (String.fromChar char) "-_.~" then
        String.fromChar char

    else
        "%" ++ hex (byte // 16) ++ hex (modBy 16 byte)
