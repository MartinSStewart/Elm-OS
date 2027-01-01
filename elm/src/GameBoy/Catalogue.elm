module GameBoy.Catalogue exposing (Game, Page, archiveId, byTitle, decode, decodeArchive, homebrewHub, search)

{-| The games on Homebrew Hub (<https://hh.gbdev.io>), as the Game Boy app lists them.
-}

import Dict
import Json.Decode


type alias Game =
    { title : String
    , authors : List String
    , -- Most don't say.
      license : Maybe String
    , -- Where the game itself is.
      address : String
    , -- Where its first screenshot is.
      picture : Maybe String
    }


{-| A page of the website's search, and how many pages there are.
-}
type alias Page =
    { pages : Int, games : List Game }


{-| Only item pages, not individual file links.
-}
archiveId : String -> Maybe String
archiveId address =
    case String.split "/" (address |> String.split "?" |> List.head |> Maybe.withDefault "") of
        protocol :: "" :: "archive.org" :: section :: identifier :: rest ->
            if
                List.member protocol [ "https:", "http:" ]
                    && List.member section [ "download", "details" ]
                    && List.all String.isEmpty rest
                    && String.any Char.isAlphaNum identifier
                    && String.all (\c -> Char.isAlphaNum c || List.member c [ '-', '_', '.' ]) identifier
            then
                Just identifier

            else
                Nothing

        _ ->
            Nothing


decodeArchive : String -> Json.Decode.Decoder (List Game)
decodeArchive identifier =
    let
        game : String -> Maybe Game
        game name =
            if
                String.endsWith ".gb" (String.toLower name)
                    && not (String.contains "\\" name)
                    && not (List.any (\part -> List.member part [ "", ".", ".." ]) (String.split "/" name))
            then
                Just
                    { title = String.dropRight 3 name
                    , authors = []
                    , license = Nothing
                    , address = "https://archive.org/download/" ++ identifier ++ "/" ++ encodePath name
                    , picture = Nothing
                    }

            else
                Nothing

        file =
            Json.Decode.map2
                (\name private ->
                    if private then
                        Nothing

                    else
                        game name
                )
                (Json.Decode.field "name" Json.Decode.string)
                (Json.Decode.oneOf
                    [ Json.Decode.field "private" Json.Decode.bool
                    , Json.Decode.field "private" (Json.Decode.map ((/=) "false") Json.Decode.string)
                    , Json.Decode.succeed False
                    ]
                )
    in
    Json.Decode.field "files" (Json.Decode.list file)
        |> Json.Decode.map (\files -> byTitle (List.filterMap identity files))


homebrewHub : String
homebrewHub =
    "https://hh3.gbdev.io"


{-| The games by title, each once: the pages aren't always in the same order, so one can be in two.
-}
byTitle : List Game -> List Game
byTitle games =
    List.map (\game -> ( ( String.toLower game.title, game.address ), game )) games
        |> Dict.fromList
        |> Dict.values


{-| The games with these texts in their title and in one of their authors' names, in capitals or
not. An empty text is in all of them.
-}
search : { a | title : String, author : String } -> List Game -> List Game
search { title, author } games =
    let
        has : String -> String -> Bool
        has wanted text =
            String.contains (String.toLower (String.trim wanted)) (String.toLower text)
    in
    List.filter
        (\game ->
            has title game.title
                && (String.isEmpty (String.trim author) || List.any (has author) game.authors)
        )
        games


{-| The games in a page that have a file to play.
-}
decode : Json.Decode.Decoder Page
decode =
    Json.Decode.map2 (\pages games -> { pages = pages, games = List.filterMap identity games })
        (Json.Decode.field "page_total" Json.Decode.int)
        (Json.Decode.field "entries" (Json.Decode.list decodeGame))


optional : String -> Json.Decode.Decoder a -> Json.Decode.Decoder (Maybe a)
optional field decoder =
    Json.Decode.maybe (Json.Decode.field field decoder)


{-| Some games have a field with nothing in it.
-}
optionalText : String -> Json.Decode.Decoder (Maybe String)
optionalText field =
    optional field Json.Decode.string
        |> Json.Decode.map
            (Maybe.andThen
                (\text ->
                    if String.isEmpty (String.trim text) then
                        Nothing

                    else
                        Just (String.trim text)
                )
            )


decodeGame : Json.Decode.Decoder (Maybe Game)
decodeGame =
    Json.Decode.map8
        (\folder title authors codeLicense gameLicense typetag files pictures ->
            case ( typetag == Just "game", files ) of
                ( True, file :: _ ) ->
                    Just
                        { title = title
                        , authors = authors
                        , license =
                            if codeLicense == Nothing then
                                gameLicense

                            else
                                codeLicense
                        , address = folder ++ encodePath file
                        , picture = List.head pictures |> Maybe.map (\picture -> folder ++ encodePath picture)
                        }

                _ ->
                    Nothing
        )
        decodeFolder
        (Json.Decode.field "title" Json.Decode.string)
        decodeAuthors
        (optionalText "license")
        (optionalText "gameLicense")
        (optional "typetag" Json.Decode.string)
        decodeFiles
        decodePictures


{-| Where a game's files are, with the slash at the end.
-}
decodeFolder : Json.Decode.Decoder String
decodeFolder =
    Json.Decode.map2
        (\slug basePath ->
            String.join "/"
                [ homebrewHub, "static", Maybe.withDefault "database-gb" basePath, "entries", slug, "" ]
        )
        (Json.Decode.field "slug" Json.Decode.string)
        (optional "basepath" Json.Decode.string)


{-| A file's path as part of an address: without the characters that would end the path there. The
host takes care of the others.
-}
encodePath : String -> String
encodePath path =
    List.foldl
        (\( character, encoded ) -> String.replace character encoded)
        path
        [ ( "%", "%25" ), ( " ", "%20" ), ( "#", "%23" ), ( "?", "%3F" ) ]


{-| One name or a list of them, each either as it is or in an object with a link.
-}
decodeAuthors : Json.Decode.Decoder (List String)
decodeAuthors =
    let
        name : Json.Decode.Decoder String
        name =
            Json.Decode.oneOf [ Json.Decode.string, Json.Decode.field "name" Json.Decode.string ]
    in
    optional "developer" (Json.Decode.oneOf [ Json.Decode.map List.singleton name, Json.Decode.list name ])
        |> Json.Decode.map
            (\names ->
                Maybe.withDefault [] names
                    |> List.map String.trim
                    |> List.filter (\text -> not (String.isEmpty text))
            )


{-| Those that can be played, the main one first.
-}
decodeFiles : Json.Decode.Decoder (List String)
decodeFiles =
    Json.Decode.map3
        (\name isPlayable isDefault ->
            { name = name, isPlayable = isPlayable == Just True, isDefault = isDefault == Just True }
        )
        (Json.Decode.field "filename" Json.Decode.string)
        (optional "playable" Json.Decode.bool)
        (optional "default" Json.Decode.bool)
        |> Json.Decode.list
        |> optional "files"
        |> Json.Decode.map
            (\files ->
                Maybe.withDefault [] files
                    |> List.filter (\file -> file.isPlayable && String.endsWith ".gb" (String.toLower file.name))
                    |> List.partition .isDefault
                    |> (\( main_, others ) -> List.map .name (main_ ++ others))
            )


{-| The screenshots of a kind that WebViewer.Picture can decode, which leaves out GIFs and BMPs.
-}
decodePictures : Json.Decode.Decoder (List String)
decodePictures =
    optional "screenshots" (Json.Decode.list Json.Decode.string)
        |> Json.Decode.map
            (\names ->
                Maybe.withDefault [] names
                    |> List.filter
                        (\name ->
                            List.any
                                (\ending -> String.endsWith ending (String.toLower name))
                                [ ".png", ".jpg", ".jpeg", ".webp" ]
                        )
            )
