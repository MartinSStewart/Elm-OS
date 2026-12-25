module Music.Archive exposing (Album, Track, decodeSearch, decodeTracks, fileName, licenceName)

{-| Music from the Internet Archive's netlabels collection, whose labels publish under
Creative Commons licences: searching it, and listing an album's songs.
<https://archive.org/developers/md-read.html>
-}

import AudioFile
import Dict
import HttpUrl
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
                List.filter (\file -> List.any (\ending -> String.endsWith ending (String.toLower file.name)) [ ".mp3", ".ogg" ]) files
                    |> List.foldl (\file songs -> Dict.update (songKey file.name) (\others -> Just (file :: Maybe.withDefault [] others)) songs) Dict.empty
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
            ++ HttpUrl.encode album.identifier
            ++ "/"
            ++ (String.split "/" file.name |> List.map HttpUrl.encode |> String.join "/")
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
