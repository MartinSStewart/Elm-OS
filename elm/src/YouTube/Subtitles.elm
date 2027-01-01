module YouTube.Subtitles exposing (Subtitle, at, decode, request)

{-| A video's subtitles. They are what YouTube's website shows as the video's transcript: English ones if there are any, or else
those YouTube shows by default, which can be ones it made itself from the sound.

A transcript says when each paragraph starts, but not when it ends.

-}

import Base64
import Bytes.Encode
import Json.Decode
import Json.Encode
import YouTube.Api


{-| A text and when it is said, in milliseconds from the video's start.
-}
type alias Subtitle =
    { from : Int, until : Int, text : String }


request : String -> YouTube.Api.Request
request videoId =
    let
        -- A Protocol Buffers message: field 1 is the video, and field 3 is 1.
        inner : String
        inner =
            "\n" ++ String.fromChar (Char.fromCode (String.length videoId)) ++ videoId ++ "\u{0018}\u{0001}"
    in
    YouTube.Api.pageRequest
        "get_panel"
        [ ( "panelId", Json.Encode.string "PAmodern_transcript_view" )
        , ( "params"
          , -- That message is field 149 of another.
            Bytes.Encode.sequence
                [ Bytes.Encode.unsignedInt8 0xAA
                , Bytes.Encode.unsignedInt8 0x09
                , Bytes.Encode.unsignedInt8 (String.length inner)
                , Bytes.Encode.string inner
                ]
                |> Bytes.Encode.encode
                |> Base64.fromBytes
                |> Json.Encode.string
          )
        ]


{-| The subtitles in the order they are said; none if the video has none.
-}
decode : Json.Decode.Decoder (List Subtitle)
decode =
    Json.Decode.maybe (Json.Decode.field "content" Json.Decode.value)
        |> Json.Decode.andThen
            (\content ->
                case content of
                    Just _ ->
                        Json.Decode.at
                            [ "content"
                            , "engagementPanelSectionListRenderer"
                            , "content"
                            , "sectionListRenderer"
                            , "contents"
                            ]
                            (Json.Decode.list (Json.Decode.field "itemSectionRenderer" decodeSection))
                            |> Json.Decode.map
                                (\sections -> List.concat sections |> List.filterMap identity |> toSubtitles)

                    Nothing ->
                        Json.Decode.succeed []
            )


{-| A chapter's paragraphs, or all of a video without chapters. A chapter in which nothing is said has no `contents`, and
a video whose subtitles are turned off can still have its chapters, none of them with any.
-}
decodeSection : Json.Decode.Decoder (List (Maybe ( Int, String )))
decodeSection =
    Json.Decode.maybe (Json.Decode.field "contents" Json.Decode.value)
        |> Json.Decode.andThen
            (\contents ->
                case contents of
                    Just _ ->
                        Json.Decode.field "contents" (Json.Decode.list decodeParagraph)

                    Nothing ->
                        Json.Decode.succeed []
            )


{-| When it starts and its text; Nothing for the name of a chapter.
-}
decodeParagraph : Json.Decode.Decoder (Maybe ( Int, String ))
decodeParagraph =
    Json.Decode.maybe
        (Json.Decode.field "macroMarkersPanelItemViewModel"
            (Json.Decode.map2 Tuple.pair
                (Json.Decode.at [ "onTap", "innertubeCommand", "watchEndpoint", "startTimeSeconds" ] Json.Decode.float
                    |> Json.Decode.map (\seconds -> round (seconds * 1000))
                )
                (Json.Decode.at [ "item", "timelineItemViewModel", "contentItems" ]
                    (Json.Decode.list
                        (Json.Decode.at [ "transcriptSegmentViewModel", "simpleText" ] Json.Decode.string)
                    )
                    |> Json.Decode.map (String.join " ")
                )
            )
        )


{-| A paragraph lasts until the next one, but no longer than it takes to say it slowly.
-}
toSubtitles : List ( Int, String ) -> List Subtitle
toSubtitles paragraphs =
    List.foldr
        (\( from, text ) ( next, after ) ->
            let
                longest : Int
                longest =
                    from + 2000 + 80 * String.length text

                until : Int
                until =
                    case next of
                        Just nextFrom ->
                            min nextFrom longest

                        Nothing ->
                            longest
            in
            ( Just from, split { from = from, until = until, text = text } ++ after )
        )
        ( Nothing, [] )
        paragraphs
        |> Tuple.second


{-| How many characters are shown at a time, about.
-}
mostCharacters : Int
mostCharacters =
    84


{-| Paragraphs are too long to read at once: this shows their parts one after another, each for as long as its share of the text.
-}
split : Subtitle -> List Subtitle
split { from, until, text } =
    let
        length : Int
        length =
            String.length text

        enough : Int
        enough =
            length // ((length + mostCharacters - 1) // mostCharacters |> max 1)

        -- When the character at this place is said.
        time : Int -> Int
        time place =
            from + (until - from) * place // max 1 length

        ( lastStart, lastText, parts ) =
            String.words text
                |> List.foldl
                    (\word ( start, part, done ) ->
                        if String.isEmpty part then
                            ( start, word, done )

                        else if String.length part >= enough then
                            let
                                end : Int
                                end =
                                    start + String.length part + 1
                            in
                            ( end, word, { from = time start, until = time end, text = part } :: done )

                        else
                            ( start, part ++ " " ++ word, done )
                    )
                    ( 0, "", [] )
    in
    List.reverse ({ from = time lastStart, until = until, text = lastText } :: parts)


{-| What is said at this moment, if anything is.
-}
at : Int -> List Subtitle -> Maybe String
at position subtitles =
    List.filter (\subtitle -> subtitle.from <= position && position < subtitle.until) subtitles
        |> List.head
        |> Maybe.map .text
