module VideoStream exposing (VideoStreams, noStreams, place)

{-| The videos on the screen (`Sprite.video`). Each frame, `place` works out which ones it shows and
where each is, and sends the host the compressed pictures that are needed next, about a second ahead, so that they are
decoded in time (host/init/src/video.rs). Those of a live video are sent as they come.

Like ImageCache, it is never saved (tools/wire saves it as `noStreams`): the host forgets a program's videos when it
ends, and starting afresh sends each from where it is.

-}

import Duration exposing (Duration)
import Effect exposing (Effect)
import Sprite
import VideoFile exposing (VideoFile)
import VideoFile.FileId


type VideoStreams
    = VideoStreams
        { streams : List Stream
        , -- The numbers of videos so far, so that a new one gets another.
          count : Int
        }


type alias Stream =
    { -- The host's number for it
      number : Int
    , file : VideoFile.FileId.FileId
    , -- What the last frame showed
      time : Duration
    , -- The number of the picture to send next
      next : Int
    , -- Up to when pictures have been sent
      sent : Duration
    }


noStreams : VideoStreams
noStreams =
    VideoStreams { streams = [], count = 0 }


{-| How far ahead pictures are sent, and how much of that has to be left before more are: once in a while
rather than each frame.
-}
ahead : Duration
ahead =
    Duration.milliseconds 1200


enough : Duration
enough =
    Duration.milliseconds 900


{-| Time going back by no more than this is the clock being set right: then the picture stays until its time comes.
-}
hiccup : Duration
hiccup =
    Duration.milliseconds 100


type alias Shown =
    { video : VideoFile.FileId.FileId, time : Duration }


{-| The frame's triangles (a list for each display), with those that show a video saying which of the frame's
videos it is, and the Effects that go before the frame. `files` are the videos there are: a triangle showing
another isn't drawn.
-}
place :
    List VideoFile
    -> VideoStreams
    -> List (List (Sprite.Triangle a))
    -> ( VideoStreams, List (List (Sprite.Triangle a)), List Effect )
place files (VideoStreams before) scenes =
    let
        shown : List { file : VideoFile, shown : Shown }
        shown =
            List.foldl (\triangles found -> List.foldl (addVideo files) found triangles) [] scenes |> List.reverse

        asPlaced : Sprite.Triangle a -> Maybe (Sprite.Triangle a)
        asPlaced triangle =
            case Sprite.videoIn triangle of
                Just video ->
                    indexOf video 0 shown |> Maybe.map (\index -> Sprite.asVideo index triangle)

                Nothing ->
                    Just triangle
    in
    if List.isEmpty shown then
        if
            List.isEmpty before.streams
                && not (List.any (List.any (\triangle -> Sprite.videoIn triangle /= Nothing)) scenes)
        then
            ( VideoStreams before, scenes, [] )

        else
            ( VideoStreams { before | streams = [] }
            , List.map (List.filterMap asPlaced) scenes
            , if List.isEmpty before.streams then
                []

              else
                [ Effect.ShowVideos [] ]
            )

    else
        let
            state : State
            state =
                List.foldl stream { old = before.streams, count = before.count, done = [], effects = [] } shown

            streams : List Stream
            streams =
                List.reverse state.done
        in
        ( VideoStreams { streams = streams, count = state.count }
        , List.map (List.filterMap asPlaced) scenes
        , List.reverse
            (Effect.ShowVideos
                (List.map2
                    (\{ file } { number, time } ->
                        let
                            { bt709, fullRange } =
                                VideoFile.colors file
                        in
                        { video = number, time = time, bt709 = bt709, fullRange = fullRange }
                    )
                    shown
                    streams
                )
                :: state.effects
            )
        )


{-| The same video at the same moment is decoded once, wherever it is shown.
-}
isSame : Shown -> Shown -> Bool
isSame a b =
    a.video == b.video && Duration.inMilliseconds a.time == Duration.inMilliseconds b.time


addVideo :
    List VideoFile
    -> Sprite.Triangle a
    -> List { file : VideoFile, shown : Shown }
    -> List { file : VideoFile, shown : Shown }
addVideo files triangle found =
    case Sprite.videoIn triangle of
        Just video ->
            if List.any (\other -> isSame video other.shown) found then
                found

            else
                case List.filter (\file -> VideoFile.id file == video.video) files of
                    file :: _ ->
                        { file = file, shown = video } :: found

                    [] ->
                        found

        Nothing ->
            found


indexOf : Shown -> Int -> List { file : VideoFile, shown : Shown } -> Maybe Int
indexOf video index shown =
    case shown of
        first :: rest ->
            if isSame video first.shown then
                Just index

            else
                indexOf video (index + 1) rest

        [] ->
            Nothing


type alias State =
    { old : List Stream, count : Int, done : List Stream, effects : List Effect }


{-| One video of the frame goes on with the last frame's stream of the same file, if there is one, or starts one.
-}
stream : { file : VideoFile, shown : Shown } -> State -> State
stream { file, shown } state =
    let
        time : Duration
        time =
            shown.time

        ( same, others ) =
            List.partition (\old -> old.file == VideoFile.id file) state.old

        isAt : Stream -> Bool
        isAt old =
            Duration.inMilliseconds time
                >= Duration.inMilliseconds old.time
                - Duration.inMilliseconds hiccup
                && Duration.inMilliseconds time
                <= Duration.inMilliseconds old.sent

        send : Int -> Bool -> Int -> ( Stream, List Effect )
        send number restart first =
            let
                until : Duration
                until =
                    Duration.milliseconds (Duration.inMilliseconds time + Duration.inMilliseconds ahead)

                -- A video that is still being downloaded may not be there that far.
                sent : Duration
                sent =
                    case VideoFile.readyUntil time file of
                        Just ready ->
                            Duration.milliseconds (min (Duration.inMilliseconds until) (Duration.inMilliseconds ready))

                        Nothing ->
                            until

                ( next, pictures ) =
                    VideoFile.picturesUntil until first file
            in
            ( { number = number, file = VideoFile.id file, time = time, next = next, sent = sent }
            , if List.isEmpty pictures && not restart then
                -- The end of the video.
                []

              else
                [ Effect.VideoData { video = number, restart = restart, pictures = pictures } ]
            )

        go : List Stream -> ( Stream, List Effect ) -> State
        go old ( new, effects ) =
            { old = old
            , count = max state.count (new.number + 1)
            , done = new :: state.done
            , effects = effects ++ state.effects
            }
    in
    case same of
        old :: rest ->
            if VideoFile.isLive file then
                -- Its pictures go as they come. Any that are gone by now were before one that decoding can start at.
                go (rest ++ others) (send old.number False old.next)

            else if not (isAt old) then
                go (rest ++ others) (send old.number True (VideoFile.startingAt time file))

            else if
                Duration.inMilliseconds old.sent
                    - Duration.inMilliseconds time
                    < Duration.inMilliseconds enough
            then
                go (rest ++ others) (send old.number False old.next)

            else
                { state | old = rest ++ others, done = { old | time = time } :: state.done }

        [] ->
            go others (send state.count True (VideoFile.startingAt time file))
