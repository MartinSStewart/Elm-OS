module MsgHistory exposing (Entry, MsgHistory, empty, entries, find, isRecording, keepsLargeData, newest, newestNumber, record, setRecording, shorten, snapshotSaved)

{-| The msgs the program got lately, each with the Model from just before it, for the Code
app's Msgs tab (Replay.elm). Nothing is copied: Elm values never change, so a Model kept here shares all but what a msg
changed with the ones after it. 8,400 msgs in a minute, 3,600 of them frames, took 13 MB.

It is part of the Model but never saved (tools/wire saves it as empty), and starts empty after
a restart.

-}

import Inspect
import Time


type MsgHistory
    = MsgHistory
        { recording : Bool
        , nextNumber : Int

        -- Newest first. When `recent` is full, or a minute old, it becomes `older`, whose msgs
        -- are forgotten, so a msg doesn't cost going through the list. By age too, as a Model can
        -- hold much that no later one has, and few msgs come while nothing happens.
        , recent : List Entry
        , recentCount : Int
        , recentSince : Maybe Time.Posix
        , older : List Entry

        -- Twice this many are kept at most (`shorten`).
        , halfFull : Int

        -- The first msg after the last saved snapshot of the Model, and after the one before that.
        , afterSnapshot : Int
        , afterOlderSnapshot : Int
        }


type alias Entry =
    { number : Int
    , time : Maybe Time.Posix

    -- One of the many that come while nothing much happens: a frame, a mouse move...
    , isRoutine : Bool
    , msg : Inspect.Value

    -- What the msg doesn't say in words: which key a key code is.
    , note : String
    , changes : () -> List Inspect.Change

    -- What Main.updateModel was given, and the Model it gave.
    , updateMsg : Inspect.Value
    , before : Inspect.Value
    , after : Inspect.Value

    -- What can be called with values of those two Models.
    , callsBefore : Inspect.Calls
    , callsAfter : Inspect.Calls
    }


{-| It has room for 10,000: over a minute, with a frame and a mouse move 60 times a second.
-}
empty : MsgHistory
empty =
    MsgHistory
        { recording = True
        , nextNumber = 1
        , recent = []
        , recentCount = 0
        , recentSince = Nothing
        , older = []
        , halfFull = 5000
        , afterSnapshot = 1
        , afterOlderSnapshot = 1
        }


{-| Whether msgs that began at `since` are a minute old: no msg is kept for longer than about two.
Also when the clock was set back.
-}
isOld : Maybe Time.Posix -> Maybe Time.Posix -> Bool
isOld since now =
    Maybe.map2 (\from to -> abs (Time.posixToMillis to - Time.posixToMillis from) >= 60000) since now
        |> Maybe.withDefault False


record :
    { time : Maybe Time.Posix
    , isRoutine : Bool
    , msg : Inspect.Value
    , note : String
    , changes : () -> List Inspect.Change
    , updateMsg : Inspect.Value
    , before : Inspect.Value
    , after : Inspect.Value
    , callsBefore : Inspect.Calls
    , callsAfter : Inspect.Calls
    }
    -> MsgHistory
    -> MsgHistory
record new ((MsgHistory history) as unchanged) =
    if history.recording then
        let
            entry : Entry
            entry =
                { number = history.nextNumber
                , time = new.time
                , isRoutine = new.isRoutine
                , msg = new.msg
                , note = new.note
                , changes = new.changes
                , updateMsg = new.updateMsg
                , before = new.before
                , after = new.after
                , callsBefore = new.callsBefore
                , callsAfter = new.callsAfter
                }
        in
        if history.recentCount >= history.halfFull || isOld history.recentSince new.time then
            MsgHistory
                { history
                    | nextNumber = history.nextNumber + 1
                    , recent = [ entry ]
                    , recentCount = 1
                    , recentSince = new.time
                    , older = history.recent
                }

        else
            MsgHistory
                { history
                    | nextNumber = history.nextNumber + 1
                    , recent = entry :: history.recent
                    , recentCount = history.recentCount + 1
                    , recentSince =
                        if history.recentSince == Nothing then
                            new.time

                        else
                            history.recentSince
                }

    else
        unchanged


{-| Gives it room for a tenth of the msgs it had room for, but at least 100, and forgets the
older ones. For when memory runs low: it stays that short until the program starts again, so
that it doesn't fill the memory a second time.
-}
shorten : MsgHistory -> MsgHistory
shorten (MsgHistory history) =
    let
        halfFull : Int
        halfFull =
            max 50 (history.halfFull // 10)

        kept : List Entry
        kept =
            List.take halfFull (history.recent ++ List.take halfFull history.older)
    in
    MsgHistory { history | recent = kept, recentCount = List.length kept, older = [], halfFull = halfFull }


setRecording : Bool -> MsgHistory -> MsgHistory
setRecording recording (MsgHistory history) =
    MsgHistory { history | recording = recording }


isRecording : MsgHistory -> Bool
isRecording (MsgHistory history) =
    history.recording


{-| A snapshot of the Model was saved. The first one after a msg loses nothing of it: what the Model had at the
snapshot before the msg is stored, and what was made since is kept until the next (LargeData.afterSnapshot).
At the second one, what was made in between and left the Model again is gone, and reading that would
stop the program. Nothing tells which LargeData those are, so none in the msg is read any more.
-}
snapshotSaved : MsgHistory -> MsgHistory
snapshotSaved (MsgHistory history) =
    -- A few more, for LargeData in msgs that were waiting while the snapshot was made.
    MsgHistory { history | afterSnapshot = history.nextNumber + 20, afterOlderSnapshot = history.afterSnapshot }


{-| Whether the LargeData in the msg can be read.
-}
keepsLargeData : Int -> MsgHistory -> Bool
keepsLargeData number (MsgHistory history) =
    number >= history.afterOlderSnapshot


{-| That of the last msg there was.
-}
newestNumber : MsgHistory -> Int
newestNumber (MsgHistory history) =
    history.nextNumber - 1


{-| Newest first.
-}
entries : MsgHistory -> List Entry
entries history =
    List.map (readable history) (all history)


all : MsgHistory -> List Entry
all (MsgHistory history) =
    history.recent ++ history.older


{-| The entry without the LargeData that is gone.
-}
readable : MsgHistory -> Entry -> Entry
readable history entry =
    if keepsLargeData entry.number history then
        entry

    else
        { entry
            | msg = Inspect.withoutLargeData entry.msg
            , updateMsg = Inspect.withoutLargeData entry.updateMsg
            , before = Inspect.withoutLargeData entry.before
            , after = Inspect.withoutLargeData entry.after
            , callsBefore = Inspect.noCalls
            , callsAfter = Inspect.noCalls
            , changes =
                \() ->
                    entry.changes ()
                        |> List.map
                            (\change ->
                                { change
                                    | before = Inspect.withoutLargeData change.before
                                    , after = Inspect.withoutLargeData change.after
                                }
                            )
        }


{-| The newest `count` of them, newest first.
-}
newest : { count : Int, withRoutine : Bool } -> MsgHistory -> List Entry
newest { count, withRoutine } history =
    newestHelp count withRoutine (all history) [] |> List.map (readable history)


newestHelp : Int -> Bool -> List Entry -> List Entry -> List Entry
newestHelp count withRoutine left found =
    case left of
        entry :: rest ->
            if count <= 0 then
                List.reverse found

            else if withRoutine || not entry.isRoutine then
                newestHelp (count - 1) withRoutine rest (entry :: found)

            else
                newestHelp count withRoutine rest found

        [] ->
            List.reverse found


find : Int -> MsgHistory -> Maybe Entry
find number history =
    findHelp number (all history) |> Maybe.map (readable history)


findHelp : Int -> List Entry -> Maybe Entry
findHelp number left =
    case left of
        entry :: rest ->
            if entry.number == number then
                Just entry

            else
                findHelp number rest

        [] ->
            Nothing
