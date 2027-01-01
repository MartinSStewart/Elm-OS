module YouTube.Player exposing
    ( Player, start, videoId, info, position, length, streamed, isPlaying, isWaiting, error, qualities, quality
    , playOrPause, pause, goTo, setQuality, tryAgain, onFrame
    , Wanted, fetch, gotAnswer
    , audio
    )

{-| Plays one video of YouTube, Vimeo or bilibili while it downloads (Streamed.elm): it asks for the addresses of the video's
streams, then for the start of the pictures' and of the sound's, and then for the pieces around the moment that plays.

It doesn't play on where a piece is missing: it waits until there are a few seconds again.

@docs Player, start, videoId, info, position, length, streamed, isPlaying, isWaiting, error, qualities, quality


# What it is told

@docs playOrPause, pause, goTo, setQuality, tryAgain, onFrame


# Downloading

@docs Wanted, fetch, gotAnswer


# Sound

@docs audio

-}

import Audio exposing (Audio)
import Base64
import Bytes exposing (Bytes)
import Bytes.Encode
import Duration
import Effect
import Json.Decode
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)
import Streamed exposing (Streamed)
import Time
import YouTube.Api
import YouTube.Bilibili
import YouTube.Types
import YouTube.Vimeo


type Player
    = Player
        { id : YouTube.Types.VideoId
        , info : Maybe YouTube.Api.Info
        , -- What of `info` has come so far, for a site that takes more than one question to say it.
          asking : Asking
        , -- The addresses in `info` don't work any more, as they do only for some hours: new ones are needed.
          isStale : Bool
        , stage : Stage
        , -- The most lines the pictures should have, as the user chose.
          quality : Int
        , -- Where it is, in milliseconds, as of `playingSince` (when it last started to play), or for good if it isn't playing.
          position : Int
        , playingSince : Maybe Time.Posix
        , -- Play was pressed. It may still be waiting for a download.
          wantsToPlay : Bool
        , -- When the last frame was, which tells that the computer was off.
          lastFrame : Maybe Time.Posix
        , -- What was asked for and hasn't come yet, by the numbers of the requests.
          waitingFor : SeqDict Int Wanted
        , -- How many downloads failed since one didn't, and when to try the next.
          failures : Int
        , retryAt : Maybe Time.Posix
        , error : Maybe String
        }


{-| How far asking about the video has come.
-}
type Asking
    = AskedNothing
    | HasVimeoConfig YouTube.Vimeo.Config
    | HasBilibiliVisitor String
    | HasBilibiliDetails YouTube.Bilibili.Details


type Stage
    = -- The starts of the two streams, as they come.
      Starting { pictures : Maybe (LargeData Bytes), sound : Maybe (LargeData Bytes) }
    | Started Streamed


{-| Something to download.
-}
type Wanted
    = InfoWanted
    | StartWanted Streamed.Track
    | PieceWanted Streamed.Track Int


{-| Plays this video from this many milliseconds from its start.
-}
start : { id : YouTube.Types.VideoId, quality : Int, position : Int } -> Player
start options =
    Player
        { id = options.id
        , info = Nothing
        , asking = AskedNothing
        , isStale = False
        , stage = notStarted
        , quality = options.quality
        , position = options.position
        , playingSince = Nothing
        , wantsToPlay = True
        , lastFrame = Nothing
        , waitingFor = SeqDict.empty
        , failures = 0
        , retryAt = Nothing
        , error = Nothing
        }


notStarted : Stage
notStarted =
    Starting { pictures = Nothing, sound = Nothing }


videoId : Player -> YouTube.Types.VideoId
videoId (Player player) =
    player.id


info : Player -> Maybe YouTube.Api.Info
info (Player player) =
    player.info


{-| What to show, once its start is there.
-}
streamed : Player -> Maybe Streamed
streamed (Player player) =
    case player.stage of
        Started ready ->
            Just ready

        Starting _ ->
            Nothing


{-| In milliseconds; 0 until it is known.
-}
length : Player -> Int
length (Player player) =
    case player.stage of
        Started ready ->
            round (Duration.inMilliseconds (Streamed.duration ready))

        Starting _ ->
            case player.info of
                Just { seconds } ->
                    seconds * 1000

                Nothing ->
                    0


{-| Where it is now, in milliseconds.
-}
position : Maybe Time.Posix -> Player -> Int
position maybeNow (Player player) =
    case ( player.playingSince, maybeNow ) of
        ( Just since, Just now ) ->
            clamp 0 (length (Player player)) (player.position + Time.posixToMillis now - Time.posixToMillis since)

        _ ->
            player.position


{-| Whether pressing the button now pauses it.
-}
isPlaying : Player -> Bool
isPlaying (Player player) =
    player.wantsToPlay


{-| It should play, but what it would play isn't there yet.
-}
isWaiting : Player -> Bool
isWaiting (Player player) =
    player.wantsToPlay && player.playingSince == Nothing


{-| Why it gave up.
-}
error : Player -> Maybe String
error (Player player) =
    player.error


{-| The qualities there are, the best first: how many lines, and how many pictures a second.
-}
qualities : Player -> List { lines : Int, framesPerSecond : Int }
qualities (Player player) =
    case player.info of
        Just { formats } ->
            List.foldr
                (\format after ->
                    { lines = format.lines, framesPerSecond = format.framesPerSecond }
                        :: List.filter (\{ lines } -> lines /= format.lines) after
                )
                []
                formats

        Nothing ->
            []


{-| How many lines the one that plays has.
-}
quality : Player -> Maybe Int
quality (Player player) =
    Maybe.map (\known -> (chosen player.quality known).lines) player.info


{-| The best of the video's formats with at most this many lines, or else the one with the fewest.
-}
chosen : Int -> YouTube.Api.Info -> YouTube.Api.Format
chosen most known =
    case List.filter (\format -> format.lines <= most) known.formats of
        best :: _ ->
            best

        [] ->
            List.reverse known.formats |> List.head |> Maybe.withDefault known.sound



-- WHAT IT IS TOLD


playOrPause : Maybe Time.Posix -> Player -> Player
playOrPause now (Player player) =
    if player.wantsToPlay then
        pause now (Player player)

    else if player.position >= length (Player player) then
        Player { player | wantsToPlay = True, position = 0 }

    else
        Player { player | wantsToPlay = True }


pause : Maybe Time.Posix -> Player -> Player
pause now (Player player) =
    Player { player | position = position now (Player player), playingSince = Nothing, wantsToPlay = False }


{-| It goes to this many milliseconds from its start, and goes on playing there if it was.
-}
goTo : Int -> Player -> Player
goTo milliseconds (Player player) =
    -- `onFrame` lets it play.
    Player { player | position = clamp 0 (length (Player player)) milliseconds, playingSince = Nothing }


{-| It goes on from the same moment with other pictures.
-}
setQuality : Maybe Time.Posix -> Int -> Player -> Player
setQuality now lines (Player player) =
    if quality (Player player) == Just lines then
        Player { player | quality = lines }

    else
        Player
            { player
                | quality = lines
                , position = position now (Player player)
                , playingSince = Nothing
                , stage = notStarted
                , waitingFor = SeqDict.empty
            }


tryAgain : Player -> Player
tryAgain (Player player) =
    Player
        { player
            | error = Nothing
            , failures = 0
            , retryAt = Nothing
            , isStale = True
            , asking = AskedNothing
            , waitingFor = SeqDict.empty
        }


{-| How much has to be there before it goes on after it had to wait, in milliseconds.
-}
enough : Int
enough =
    3000


{-| A frame: it stops where there is nothing to play yet, goes on once there is, and ends at the end.
-}
onFrame : Time.Posix -> Player -> Player
onFrame now (Player before) =
    let
        ( here, player ) =
            case ( before.playingSince, before.lastFrame ) of
                ( Just _, Just last ) ->
                    if Time.posixToMillis now - Time.posixToMillis last > 2000 then
                        -- The computer was off, or asleep: it goes on from where it was.
                        let
                            then_ : Int
                            then_ =
                                position (Just last) (Player before)
                        in
                        ( then_, { before | position = then_, playingSince = Nothing, lastFrame = Just now } )

                    else
                        ( position (Just now) (Player before), { before | lastFrame = Just now } )

                _ ->
                    ( position (Just now) (Player before), { before | lastFrame = Just now } )
    in
    case player.stage of
        Starting _ ->
            Player player

        Started ready ->
            let
                end : Int
                end =
                    length (Player player)

                until : Int
                until =
                    Streamed.readyUntil (Duration.milliseconds (toFloat here)) ready |> Duration.inMilliseconds |> round
            in
            case player.playingSince of
                Just _ ->
                    if here >= end then
                        Player { player | position = end, playingSince = Nothing, wantsToPlay = False }

                    else if here >= until then
                        Player { player | position = here, playingSince = Nothing }

                    else
                        Player player

                Nothing ->
                    if player.wantsToPlay && until >= min end (here + enough) then
                        Player { player | playingSince = Just now }

                    else
                        Player player



-- DOWNLOADING


{-| How many downloads there are at a time.
-}
mostAtOnce : Int
mostAtOnce =
    3


{-| How many downloads in a row can fail before it gives up.
-}
mostFailures : Int
mostFailures =
    5


{-| What to ask for now, with numbers from `counter` on. `gotAnswer` is given the answers with their numbers.
-}
fetch : Maybe Time.Posix -> Int -> Player -> ( Player, List ( Int, YouTube.Api.Request ) )
fetch now counter (Player player) =
    let
        isTooSoon : Bool
        isTooSoon =
            case ( now, player.retryAt ) of
                ( Just time, Just retryAt ) ->
                    Time.posixToMillis time < Time.posixToMillis retryAt

                _ ->
                    False

        wanted : List ( Wanted, YouTube.Api.Request )
        wanted =
            if player.error /= Nothing || isTooSoon then
                []

            else
                wantedNow now (Player player)

        asked : List Wanted
        asked =
            SeqDict.values player.waitingFor

        new : List ( Int, ( Wanted, YouTube.Api.Request ) )
        new =
            List.filter (\( what, _ ) -> not (List.member what asked)) wanted
                |> List.take (mostAtOnce - List.length asked)
                |> List.indexedMap (\index request -> ( counter + index, request ))
    in
    ( Player
        { player
            | waitingFor = List.foldl (\( number, ( what, _ ) ) -> SeqDict.insert number what) player.waitingFor new
        }
    , List.map (\( number, ( _, request ) ) -> ( number, request )) new
    )


wantedNow : Maybe Time.Posix -> Player -> List ( Wanted, YouTube.Api.Request )
wantedNow now (Player player) =
    case ( player.info, player.isStale ) of
        ( Just known, False ) ->
            case player.stage of
                Starting starts ->
                    let
                        startOf : Streamed.Track -> Maybe (LargeData Bytes) -> List ( Wanted, YouTube.Api.Request )
                        startOf track found =
                            case found of
                                Just _ ->
                                    []

                                Nothing ->
                                    [ ( StartWanted track
                                      , YouTube.Api.startRequest (formatOf track player.quality known)
                                      )
                                    ]
                    in
                    startOf Streamed.Pictures starts.pictures ++ startOf Streamed.Sound starts.sound

                Started ready ->
                    Streamed.needed (Duration.milliseconds (toFloat (position now (Player player)))) ready
                        |> List.filterMap
                            (\{ track, piece, from, to } ->
                                YouTube.Api.partRequest { from = from, to = to } (formatOf track player.quality known)
                                    |> Maybe.map (Tuple.pair (PieceWanted track piece))
                            )

        _ ->
            [ ( InfoWanted, infoRequest player.id player.asking ) ]


{-| The next question about the video.
-}
infoRequest : YouTube.Types.VideoId -> Asking -> YouTube.Api.Request
infoRequest video asking =
    case video of
        YouTube.Types.YouTubeVideo id ->
            YouTube.Api.videoRequest id

        YouTube.Types.VimeoVideo id ->
            case asking of
                HasVimeoConfig config ->
                    YouTube.Vimeo.playlistRequest config

                AskedNothing ->
                    YouTube.Vimeo.configRequest id

                HasBilibiliVisitor _ ->
                    YouTube.Vimeo.configRequest id

                HasBilibiliDetails _ ->
                    YouTube.Vimeo.configRequest id

        YouTube.Types.BilibiliVideo id ->
            case asking of
                AskedNothing ->
                    YouTube.Bilibili.visitorRequest

                HasBilibiliVisitor visitor ->
                    YouTube.Bilibili.detailsRequest { visitor = visitor, id = id }

                HasBilibiliDetails details ->
                    YouTube.Bilibili.streamsRequest { id = id, part = details.part }

                HasVimeoConfig _ ->
                    YouTube.Bilibili.visitorRequest


formatOf : Streamed.Track -> Int -> YouTube.Api.Info -> YouTube.Api.Format
formatOf track most known =
    case track of
        Streamed.Pictures ->
            chosen most known

        Streamed.Sound ->
            known.sound


{-| The answer to one of `fetch`'s requests.
-}
gotAnswer : Maybe Time.Posix -> Int -> Result Effect.HttpError Effect.HttpResponse -> Player -> Player
gotAnswer now number result (Player before) =
    case SeqDict.get number before.waitingFor of
        Just wanted ->
            let
                player =
                    { before | waitingFor = SeqDict.remove number before.waitingFor }
            in
            case result of
                Ok response ->
                    if response.status >= 200 && response.status < 300 then
                        gotBytes now
                            wanted
                            response.body
                            (Player
                                { player
                                    | retryAt = Nothing
                                    , failures =
                                        -- YouTube can give new addresses again and again that don't work.
                                        if wanted == InfoWanted then
                                            player.failures

                                        else
                                            0
                                }
                            )

                    else if wanted == InfoWanted then
                        -- Asking again and again doesn't make a site change its mind.
                        Player { player | error = Just (refusal player.id response) }

                    else
                        -- An address that is too old gives 403.
                        failed now
                            (siteName player.id
                                ++ " answered with an error ("
                                ++ String.fromInt response.status
                                ++ ")."
                            )
                            (Player { player | isStale = True, asking = AskedNothing })

                Err httpError ->
                    failed now (Effect.httpErrorToString httpError) (Player player)

        Nothing ->
            -- It isn't needed any more.
            Player before


gotBytes : Maybe Time.Posix -> Wanted -> LargeData Bytes -> Player -> Player
gotBytes now wanted body (Player player) =
    case wanted of
        InfoWanted ->
            gotInfo (Effect.bodyToString body |> Maybe.withDefault "") (Player player)

        StartWanted track ->
            case player.stage of
                Starting starts ->
                    case player.info of
                        Just known ->
                            let
                                whole : LargeData Bytes
                                whole =
                                    wholeStart (formatOf track player.quality known) body
                            in
                            started
                                (case track of
                                    Streamed.Pictures ->
                                        { starts | pictures = Just whole }

                                    Streamed.Sound ->
                                        { starts | sound = Just whole }
                                )
                                (Player player)

                        Nothing ->
                            Player player

                Started _ ->
                    Player player

        PieceWanted track piece ->
            case player.stage of
                Started ready ->
                    Player
                        { player
                            | stage =
                                Started
                                    (Streamed.gotPiece
                                        (Duration.milliseconds (toFloat (position now (Player player))))
                                        track
                                        piece
                                        body
                                        ready
                                    )
                        }

                Starting _ ->
                    Player player


{-| The start of a stream from what `startRequest` got: Vimeo gives what is before the index with the video's details.
-}
wholeStart : YouTube.Api.Format -> LargeData Bytes -> LargeData Bytes
wholeStart format body =
    case format.source of
        YouTube.Api.OneFile _ ->
            body

        YouTube.Api.Segmented { before } ->
            case Base64.toBytes before of
                Just bytes ->
                    Bytes.Encode.sequence [ Bytes.Encode.bytes bytes, Bytes.Encode.bytes (LargeData.get body) ]
                        |> Bytes.Encode.encode
                        |> LargeData.set

                Nothing ->
                    body


{-| An answer to a question about the video.
-}
gotInfo : String -> Player -> Player
gotInfo body (Player player) =
    let
        -- What a decoder of the answer finds, or why it doesn't.
        read : Json.Decode.Decoder (Result String a) -> (a -> Player) -> Player
        read decoder use =
            case Json.Decode.decodeString decoder body of
                Ok (Ok found) ->
                    use found

                Ok (Err reason) ->
                    Player { player | error = Just reason }

                Err _ ->
                    notUnderstood

        notUnderstood : Player
        notUnderstood =
            Player
                { player
                    | error =
                        Just
                            (siteName player.id ++ "'s answer wasn't understood: it may have changed how it works.")
                }

        done : YouTube.Api.Info -> Player
        done known =
            Player { player | info = Just known, isStale = False, asking = AskedNothing }
    in
    case player.id of
        YouTube.Types.YouTubeVideo _ ->
            read YouTube.Api.decodeInfo done

        YouTube.Types.VimeoVideo _ ->
            case player.asking of
                HasVimeoConfig config ->
                    read (YouTube.Vimeo.decodePlaylist config) done

                AskedNothing ->
                    case YouTube.Vimeo.parseConfig body of
                        Ok config ->
                            Player { player | asking = HasVimeoConfig config }

                        Err reason ->
                            Player { player | error = Just reason }

                HasBilibiliVisitor _ ->
                    notUnderstood

                HasBilibiliDetails _ ->
                    notUnderstood

        YouTube.Types.BilibiliVideo _ ->
            case player.asking of
                AskedNothing ->
                    read
                        YouTube.Bilibili.decodeVisitor
                        (\visitor -> Player { player | asking = HasBilibiliVisitor visitor })

                HasBilibiliVisitor _ ->
                    read
                        YouTube.Bilibili.decodeDetails
                        (\details -> Player { player | asking = HasBilibiliDetails details })

                HasBilibiliDetails details ->
                    read (YouTube.Bilibili.decodeStreams details) done

                HasVimeoConfig _ ->
                    notUnderstood


siteName : YouTube.Types.VideoId -> String
siteName video =
    case video of
        YouTube.Types.YouTubeVideo _ ->
            "YouTube"

        YouTube.Types.VimeoVideo _ ->
            "Vimeo"

        YouTube.Types.BilibiliVideo _ ->
            "bilibili"


{-| Why a question about the video was refused.
-}
refusal : YouTube.Types.VideoId -> Effect.HttpResponse -> String
refusal video response =
    case video of
        YouTube.Types.YouTubeVideo _ ->
            YouTube.Api.errorText (Effect.badBody response)

        YouTube.Types.VimeoVideo _ ->
            if response.status == 403 then
                "Vimeo doesn't let this video be played outside its website."

            else
                "Vimeo answered with an error (" ++ String.fromInt response.status ++ ")."

        YouTube.Types.BilibiliVideo _ ->
            if response.status == 412 then
                "bilibili takes this network's requests for a bot's, and refuses them for now. Try again later."

            else
                "bilibili answered with an error (" ++ String.fromInt response.status ++ ")."


started : { pictures : Maybe (LargeData Bytes), sound : Maybe (LargeData Bytes) } -> Player -> Player
started starts (Player player) =
    case ( starts.pictures, starts.sound ) of
        ( Just pictures, Just sound ) ->
            case Streamed.fromStarts { video = pictures, sound = sound } of
                Ok ready ->
                    Player { player | stage = Started ready }

                Err reason ->
                    Player { player | error = Just ("The video can't be played: " ++ reason) }

        _ ->
            Player { player | stage = Starting starts }


{-| A download failed. The next is tried after a second, and after twice as long each time that fails too.
-}
failed : Maybe Time.Posix -> String -> Player -> Player
failed now reason (Player player) =
    let
        failures : Int
        failures =
            player.failures + 1

        -- Those that were asked for together with one that failed usually fail together with it.
        isSameFailure : Bool
        isSameFailure =
            player.retryAt /= Nothing && not (SeqDict.isEmpty player.waitingFor)
    in
    if isSameFailure then
        Player player

    else if failures >= mostFailures then
        Player { player | error = Just reason }

    else
        Player
            { player
                | failures = failures
                , retryAt = Maybe.map (\time -> Time.millisToPosix (Time.posixToMillis time + 500 * 2 ^ failures)) now
            }



-- SOUND


{-| Its sound, while it plays.
-}
audio : Player -> Audio
audio (Player player) =
    case ( player.stage, player.playingSince ) of
        ( Started ready, Just since ) ->
            Audio.audioWithConfig
                { loop = Nothing, startAt = Duration.milliseconds (toFloat player.position) }
                (Audio.fromFile (Streamed.sound ready))
                since

        _ ->
            Audio.silence
