module Replay.Stepper exposing (FoundCall, Job, Level, Line, Piece, SearchFor, Stepper, about, callsAround, callsAt, current, displays, empty, foundCalls, functionName, levels, linesOf, place, shownMsg, skippedRows, spotsOf, startOver, step)

{-| Steps into the msg the Code app shows (Replay.elm): the interpreter's runs of `update` for it, and
of the calls opened inside that, one in the other. And finds the calls of a function in all the msgs.

It is part of the Model but never saved (tools/wire saves it as `empty`): `step` makes it
again from the msg and the places opened.

-}

import Dict exposing (Dict)
import ElmSyntax
import Generated.PackageSources
import Inspect
import Interpreter.Machine
import Interpreter.Native
import Interpreter.Program
import Interpreter.Shims
import Interpreter.Types
import MsgHistory
import Replay.Types
import SeqDict
import Set
import SourceCode


type Stepper
    = Stepper Stepping


type alias Stepping =
    { -- The msg it is about, by its number (MsgHistory.Entry), and what of it.
      shown : Maybe ( Int, Replay.Types.Start )
    , about : About
    , program : Interpreter.Program.Program

    -- The innermost call first.
    , levels : List Level
    , search : Maybe Search
    }


{-| What the view shows of the msg: here, as it takes a while to work out.
-}
type alias About =
    { displayCount : Int, changes : List Inspect.Change }


{-| What to look for: the calls of the function with this name, such as "Paint.onClick", in all that
the msgs up to `newest` ran, or only in those that aren't routine.
-}
type alias SearchFor =
    { function : String, withRoutine : Bool, newest : Int }


{-| Something the program ran, to look for calls in.
-}
type alias Job =
    { entry : MsgHistory.Entry, root : Replay.Types.Root }


type alias Search =
    { for : SearchFor
    , jobCount : Int
    , jobsLeft : List Job

    -- The job that is run now.
    , running : Maybe { job : Job, machine : Interpreter.Machine.Machine }

    -- From the jobs that are done, in the order they were found.
    , found : List FoundCall

    -- Why some jobs couldn't be run to the end, or none at all.
    , problem : Maybe String
    }


type alias FoundCall =
    { job : Job, call : Interpreter.Machine.Call, result : Maybe Interpreter.Types.Value }


{-| A call that is looked at.
-}
type alias Level =
    { -- How it was opened from the one around it; Nothing for the first.
      place : Maybe Replay.Types.Place
    , call : Interpreter.Machine.Call
    , machine : Interpreter.Machine.Machine

    -- What it gave, if the call around it was run that far before.
    , known : Maybe Interpreter.Types.Value
    , spots : Spots
    , lines : List Line

    -- For `update`, once it is done: how its Model differs from the real one.
    , differences : Maybe (List Inspect.Change)
    }


{-| A line of its code.
-}
type alias Line =
    { row : Int, pieces : List Piece }


{-| Part of a line, from this column on. `spot` is what it is about, if anything.
-}
type alias Piece =
    { column : Int, runs : List ( ElmSyntax.Kind, String ), spot : Maybe Replay.Types.Spot }


empty : Stepper
empty =
    Stepper
        { shown = Nothing
        , about = nothingAbout
        , program = Interpreter.Program.program source
        , levels = []
        , search = Nothing
        }


nothingAbout : About
nothingAbout =
    { displayCount = 0, changes = [] }


{-| Forgets the msg, but not the modules it has read.
-}
startOver : Stepper -> Stepper
startOver (Stepper stepper) =
    Stepper { stepper | shown = Nothing, levels = [], search = Nothing }


{-| A module's text: this program's own as it is, packages' from elm/src/Generated/PackageSources.elm.
-}
source : String -> Maybe String
source name =
    case Interpreter.Shims.source name of
        Just text ->
            Just text

        Nothing ->
            case SeqDict.get name SourceCode.sourceCode of
                Just text ->
                    Just text

                Nothing ->
                    Generated.PackageSources.source name


{-| How many steps to do in a frame: some milliseconds of work.
-}
budget : Int
budget =
    50000


{-| A frame's worth of work: on the call at the last of `places`, each of which is in the call of the one
before, or else on the search. `jobs` gives those to do for it, the one to start with first.
-}
step :
    { search : Maybe { for : SearchFor, jobs : () -> List Job }
    , call : Maybe { entry : MsgHistory.Entry, start : Replay.Types.Start, places : List Replay.Types.Place }
    }
    -> Stepper
    -> Stepper
step wanted (Stepper before) =
    let
        searching : Stepping
        searching =
            { before | search = Maybe.map (keepSearch before.search) wanted.search }
    in
    Stepper
        (case wanted.call of
            Just shown ->
                let
                    stepper : Stepping
                    stepper =
                        if searching.shown == Just ( shown.entry.number, shown.start ) then
                            { searching | levels = keepOpen shown.places (List.reverse searching.levels) }

                        else
                            { searching
                                | shown = Just ( shown.entry.number, shown.start )
                                , about =
                                    { displayCount = List.length (displays shown.entry)
                                    , changes = Inspect.refine (shown.entry.changes ())
                                    }
                                , levels = []
                            }
                in
                case stepper.levels of
                    [] ->
                        case startCall shown.entry shown.start stepper of
                            Just ( program, call ) ->
                                { stepper | program = program, levels = [ open program Nothing Nothing call ] }

                            Nothing ->
                                -- The search started over, and hasn't found it again yet.
                                stepSearch stepper

                    level :: around ->
                        stepLevel shown level around stepper

            Nothing ->
                stepSearch searching
        )


keepSearch : Maybe Search -> { for : SearchFor, jobs : () -> List Job } -> Search
keepSearch before wanted =
    let
        new : () -> Search
        new () =
            let
                jobs : List Job
                jobs =
                    wanted.jobs ()
            in
            { for = wanted.for
            , jobCount = List.length jobs
            , jobsLeft = jobs
            , running = Nothing
            , found = []
            , problem = Nothing
            }
    in
    case before of
        Just search ->
            if search.for == wanted.for then
                search

            else
                new ()

        Nothing ->
            new ()


{-| How many calls are looked for: the job that finds the last of these is the last one.
-}
enoughFound : Int
enoughFound =
    100


stepSearch : Stepping -> Stepping
stepSearch stepper =
    case stepper.search of
        Just search ->
            case search.running of
                Just { job, machine } ->
                    let
                        after : Interpreter.Machine.Machine
                        after =
                            Interpreter.Machine.advance budget machine

                        ended : Maybe String -> Stepping
                        ended problem =
                            let
                                found : List FoundCall
                                found =
                                    search.found ++ foundIn job after
                            in
                            { stepper
                                | program = after.program
                                , search =
                                    Just
                                        { search
                                            | running = Nothing
                                            , found = found
                                            , jobsLeft =
                                                if List.length found >= enoughFound then
                                                    []

                                                else
                                                    search.jobsLeft
                                            , problem =
                                                if problem == Nothing then
                                                    search.problem

                                                else
                                                    problem
                                        }
                            }
                    in
                    case after.status of
                        Interpreter.Machine.Running _ ->
                            { stepper
                                | program = after.program
                                , search = Just { search | running = Just { job = job, machine = after } }
                            }

                        Interpreter.Machine.Finished _ ->
                            ended Nothing

                        Interpreter.Machine.Stuck problem ->
                            ended (Just problem)

                Nothing ->
                    case search.jobsLeft of
                        job :: rest ->
                            case
                                ( whyNotCalled search.for.function stepper.program
                                , rootCall job.entry job.root stepper.program
                                )
                            of
                                ( Nothing, Just ( program, call ) ) ->
                                    { stepper
                                        | program = program
                                        , search =
                                            Just
                                                { search
                                                    | jobsLeft = rest
                                                    , running =
                                                        Just
                                                            { job = job
                                                            , machine =
                                                                Interpreter.Machine.find
                                                                    search.for.function
                                                                    program
                                                                    call
                                                            }
                                                }
                                    }

                                ( Nothing, Nothing ) ->
                                    { stepper | search = Just { search | jobsLeft = rest } }

                                ( Just problem, _ ) ->
                                    { stepper | search = Just { search | jobsLeft = [], problem = Just problem } }

                        [] ->
                            stepper

        Nothing ->
            stepper


{-| Why no calls of the function with this name can be found, if so.
-}
whyNotCalled : String -> Interpreter.Program.Program -> Maybe String
whyNotCalled name program =
    case List.reverse (String.split "." name) of
        function :: module_ ->
            case Interpreter.Program.global (String.join "." (List.reverse module_)) function program of
                Interpreter.Program.Known _ _ ->
                    Nothing

                Interpreter.Program.ToEvaluate _ _ ->
                    Just (name ++ " takes no arguments, so it isn't called: it is worked out once.")

                Interpreter.Program.Missing _ ->
                    Just ("The running program has no " ++ name ++ ".")

        [] ->
            Nothing


foundIn : Job -> Interpreter.Machine.Machine -> List FoundCall
foundIn job machine =
    Dict.values machine.found |> List.map (\{ call, result } -> { job = job, call = call, result = result })


allFound : Search -> List FoundCall
allFound search =
    case search.running of
        Just { job, machine } ->
            search.found ++ foundIn job machine

        Nothing ->
            search.found


stepLevel :
    { a | entry : MsgHistory.Entry, start : Replay.Types.Start, places : List Replay.Types.Place }
    -> Level
    -> List Level
    -> Stepping
    -> Stepping
stepLevel shown level around stepper =
    let
        -- A call can be stepped into as soon as it is made. The one around it goes on when it is shown again.
        next : Maybe ( Replay.Types.Place, Interpreter.Machine.Call )
        next =
            List.drop (List.length around) shown.places
                |> List.head
                |> Maybe.andThen (\wanted -> callAt wanted level.machine.opened |> Maybe.map (Tuple.pair wanted))
    in
    case ( next, level.machine.status ) of
        ( Just ( wanted, call ), _ ) ->
            { stepper | levels = open stepper.program (Just wanted) (knownResult wanted level) call :: level :: around }

        ( Nothing, Interpreter.Machine.Running _ ) ->
            let
                machine : Interpreter.Machine.Machine
                machine =
                    Interpreter.Machine.advance budget level.machine
            in
            { stepper
                | program = machine.program
                , levels =
                    { level | machine = machine, differences = compareWith shown.entry shown.start level machine }
                        :: around
            }

        ( Nothing, _ ) ->
            stepper


{-| What the call at the place gave, if it is done.
-}
knownResult : Replay.Types.Place -> Level -> Maybe Interpreter.Types.Value
knownResult wanted level =
    case ( wanted, spotAt (startOf wanted) level ) of
        ( Replay.Types.CallAt called, Just (Replay.Types.ValueAt key) ) ->
            if key == called then
                Nothing

            else
                Dict.get key level.machine.opened.values |> Maybe.andThen notFunction

        _ ->
            Nothing


startOf : Replay.Types.Place -> ( Int, Int )
startOf wanted =
    case wanted of
        Replay.Types.CallAt ( start, _ ) ->
            start

        Replay.Types.InnerCall ( start, _ ) _ ->
            start


notFunction : Interpreter.Types.Value -> Maybe Interpreter.Types.Value
notFunction value =
    case value of
        Interpreter.Types.Function _ _ ->
            Nothing

        _ ->
            Just value


startCall :
    MsgHistory.Entry
    -> Replay.Types.Start
    -> Stepping
    -> Maybe ( Interpreter.Program.Program, Interpreter.Machine.Call )
startCall entry start stepper =
    case start of
        Replay.Types.AtRoot root ->
            rootCall entry root stepper.program

        Replay.Types.AtFoundCall index ->
            stepper.search
                |> Maybe.andThen (\search -> allFound search |> List.drop index |> List.head)
                |> Maybe.map (\{ job, call } -> ( callingProgram job.entry job.root stepper.program, call ))


{-| The call that runs all of it.
-}
rootCall :
    MsgHistory.Entry
    -> Replay.Types.Root
    -> Interpreter.Program.Program
    -> Maybe ( Interpreter.Program.Program, Interpreter.Machine.Call )
rootCall entry root start =
    let
        ( before, model ) =
            withStartingValues
                (case root of
                    Replay.Types.UpdateRoot ->
                        entry.before

                    Replay.Types.DrawRoot _ ->
                        entry.after
                )
                (callingProgram entry root start)

        call : String -> List Interpreter.Types.Value -> Maybe ( Interpreter.Program.Program, Interpreter.Machine.Call )
        call name arguments =
            case Interpreter.Program.global "Main" name before of
                Interpreter.Program.Known program function ->
                    Just ( program, { function = function, arguments = arguments } )

                Interpreter.Program.ToEvaluate _ _ ->
                    Nothing

                Interpreter.Program.Missing _ ->
                    Nothing
    in
    case root of
        Replay.Types.UpdateRoot ->
            call "updateModel" [ Interpreter.Types.Shared entry.updateMsg, model ]

        Replay.Types.DrawRoot index ->
            displays entry
                |> List.drop index
                |> List.head
                |> Maybe.andThen (\display -> call "displayUi" [ model, Interpreter.Types.Shared display ])


{-| With the functions that can be called with values of the Model that the root gets.
-}
callingProgram : MsgHistory.Entry -> Replay.Types.Root -> Interpreter.Program.Program -> Interpreter.Program.Program
callingProgram entry root program =
    { program
        | calls =
            case root of
                Replay.Types.UpdateRoot ->
                    entry.callsBefore

                Replay.Types.DrawRoot _ ->
                    entry.callsAfter
    }


{-| The fields of the Model that a msg isn't kept with (Main.remember), or that can't be looked into as
they are never saved, and the name of what they start as. The interpreter gets that instead.
-}
startingValues : List { field : String, module_ : String, name : String }
startingValues =
    [ { field = "msgHistory", module_ = "MsgHistory", name = "empty" }
    , { field = "replay", module_ = "Replay", name = "init" }
    , { field = "typeCheck", module_ = "TypeCheck", name = "emptyCache" }
    , { field = "lazyCache", module_ = "Ui", name = "noLazyCache" }
    ]


withStartingValues :
    Inspect.Value
    -> Interpreter.Program.Program
    -> ( Interpreter.Program.Program, Interpreter.Types.Value )
withStartingValues model start =
    case Interpreter.Native.look (Interpreter.Types.Shared (Inspect.At [] model)) of
        Interpreter.Types.Record fields ->
            List.foldl
                (\{ field, module_, name } ( program, found ) ->
                    case Interpreter.Machine.valueOf module_ name program of
                        Just ( after, value ) ->
                            ( after, Dict.insert field value found )

                        Nothing ->
                            ( program, found )
                )
                ( start, Dict.map (\_ value -> recordsMade value) fields )
                startingValues
                |> Tuple.mapSecond Interpreter.Types.Record

        _ ->
            ( start, Interpreter.Types.Shared model )


recordsMade : Interpreter.Types.Value -> Interpreter.Types.Value
recordsMade value =
    case value of
        Interpreter.Types.Shared shared ->
            Interpreter.Types.Shared (Inspect.withRecordsMade shared)

        _ ->
            value


{-| The displays there are after the msg.
-}
displays : MsgHistory.Entry -> List Inspect.Value
displays entry =
    Inspect.children entry.after
        |> List.filter (\( name, _ ) -> name == "displays")
        |> List.concatMap (\( _, value ) -> Inspect.children value)
        |> List.map Tuple.second


open :
    Interpreter.Program.Program
    -> Maybe Replay.Types.Place
    -> Maybe Interpreter.Types.Value
    -> Interpreter.Machine.Call
    -> Level
open program openedFrom known call =
    let
        spots : Spots
        spots =
            codeOf call |> Maybe.map spotsOf |> Maybe.withDefault Dict.empty
    in
    { place = openedFrom
    , call = call
    , machine = Interpreter.Machine.open program call
    , known = known
    , spots = spots
    , lines =
        codeOf call
            |> Maybe.map (\code -> linesOf (source code.module_ |> Maybe.withDefault "") code spots)
            |> Maybe.withDefault []
    , differences = Nothing
    }


{-| The levels that are still to be shown, the innermost first. Takes them outermost first.
-}
keepOpen : List Replay.Types.Place -> List Level -> List Level
keepOpen places outermostFirst =
    case outermostFirst of
        [] ->
            []

        first :: rest ->
            keepOpenHelp places rest [ first ]


keepOpenHelp : List Replay.Types.Place -> List Level -> List Level -> List Level
keepOpenHelp places rest kept =
    case places of
        next :: morePlaces ->
            case rest of
                level :: moreLevels ->
                    if level.place == Just next then
                        keepOpenHelp morePlaces moreLevels (level :: kept)

                    else
                        kept

                [] ->
                    kept

        [] ->
            kept


callAt : Replay.Types.Place -> Interpreter.Machine.Opened -> Maybe Interpreter.Machine.Call
callAt wanted seen =
    case wanted of
        Replay.Types.CallAt key ->
            Dict.get key seen.calls

        Replay.Types.InnerCall key index ->
            Dict.get key seen.inner |> Maybe.withDefault [] |> List.reverse |> List.drop index |> List.head


{-| Whether the interpreter got the Model the program got: only the parts that either of the two changed.
-}
compareWith :
    MsgHistory.Entry
    -> Replay.Types.Start
    -> Level
    -> Interpreter.Machine.Machine
    -> Maybe (List Inspect.Change)
compareWith entry start level machine =
    case ( start == Replay.Types.AtRoot Replay.Types.UpdateRoot && level.place == Nothing, machine.status ) of
        ( True, Interpreter.Machine.Finished result ) ->
            case Interpreter.Native.look result of
                Interpreter.Types.Tuple [ after, _ ] ->
                    let
                        real : Dict String ()
                        real =
                            List.concatMap (\change -> List.take 1 change.path) (entry.changes ())
                                |> List.map (\name -> ( name, () ))
                                |> Dict.fromList

                        interpreted : Dict String ()
                        interpreted =
                            case after of
                                Interpreter.Types.Record fields ->
                                    Dict.filter (\_ value -> not (isShared value)) fields |> Dict.map (\_ _ -> ())

                                _ ->
                                    Dict.empty

                        field : String -> Interpreter.Types.Value -> Inspect.Value
                        field name model =
                            Interpreter.Native.access name model
                                |> Maybe.map Interpreter.Native.toInspect
                                |> Maybe.withDefault (Inspect.OpaqueValue "not there")
                    in
                    Dict.keys (Dict.union real interpreted)
                        |> List.filter (\name -> not (List.any (\starting -> starting.field == name) startingValues))
                        |> List.map
                            (\name ->
                                Inspect.changed
                                    name
                                    (field name (Interpreter.Types.Shared entry.after))
                                    (field name after)
                            )
                        |> Inspect.refineAll
                        |> Just

                _ ->
                    Nothing

        _ ->
            level.differences


{-| Whether it is a value of the running program, unchanged.
-}
isShared : Interpreter.Types.Value -> Bool
isShared value =
    case value of
        Interpreter.Types.Shared _ ->
            True

        _ ->
            False



-- LOOKING AT IT


{-| From `update` to the innermost.
-}
levels : Stepper -> List Level
levels (Stepper stepper) =
    List.reverse stepper.levels


{-| The calls found of the function looked for, and how far the search is, in the order they were found.
-}
foundCalls : Stepper -> Maybe { calls : List FoundCall, done : Int, total : Int, isDone : Bool, problem : Maybe String }
foundCalls (Stepper stepper) =
    Maybe.map
        (\search ->
            let
                left : Int
                left =
                    List.length search.jobsLeft
                        + (case search.running of
                            Just _ ->
                                1

                            Nothing ->
                                0
                          )
            in
            { calls = allFound search
            , done = search.jobCount - left
            , total = search.jobCount
            , isDone = left == 0
            , problem = search.problem
            }
        )
        stepper.search


{-| The number of the msg that was stepped into last. Nothing after a restart.
-}
shownMsg : Stepper -> Maybe Int
shownMsg (Stepper stepper) =
    Maybe.map Tuple.first stepper.shown


current : Stepper -> Maybe Level
current (Stepper stepper) =
    List.head stepper.levels


{-| About the msg that is looked at.
-}
about : Stepper -> About
about (Stepper stepper) =
    stepper.about


functionName : Interpreter.Machine.Call -> String
functionName call =
    case call.function of
        Interpreter.Types.Function called _ ->
            Interpreter.Native.describe called

        _ ->
            "?"


{-| The module the function is in, and the line it starts on. Nothing for one that isn't Elm code.
-}
place : Interpreter.Machine.Call -> Maybe { module_ : String, line : Int }
place call =
    case call.function of
        Interpreter.Types.Function (Interpreter.Types.Closure { code }) _ ->
            Just { module_ = code.module_, line = code.row }

        _ ->
            Nothing


codeOf : Interpreter.Machine.Call -> Maybe Interpreter.Types.Code
codeOf call =
    case call.function of
        Interpreter.Types.Function (Interpreter.Types.Closure { code }) _ ->
            Just code

        _ ->
            Nothing


{-| The function's lines, from the text of its module.
-}
linesOf : String -> Interpreter.Types.Code -> Spots -> List Line
linesOf moduleText code spots =
    let
        texts : List String
        texts =
            String.lines moduleText
                |> List.drop (code.row - 1)
                |> List.take (code.body.region.endRow - code.row + 1)
    in
    List.map2
        (\text state -> ElmSyntax.highlightLine state text |> Tuple.first)
        texts
        (ElmSyntax.startStates texts)
        |> List.foldl
            (\runs made ->
                let
                    ( pieces, here ) =
                        piecesOf made.row runs made.here
                in
                { row = made.row + 1, here = here, lines = { row = made.row, pieces = pieces } :: made.lines }
            )
            { row = code.row, here = { spot = Nothing, left = Dict.toList spots }, lines = [] }
        |> .lines
        |> List.reverse


{-| What the code is about at some place in it, and what it is about from later places on.
-}
type alias Here =
    { spot : Maybe Replay.Types.Spot, left : List ( ( Int, Int ), Maybe Replay.Types.Spot ) }


moveTo : ( Int, Int ) -> Here -> Here
moveTo position here =
    case here.left of
        ( from, spot ) :: rest ->
            if from <= position then
                moveTo position { spot = spot, left = rest }

            else
                here

        [] ->
            here


{-| A line in pieces that are each about one thing.
-}
piecesOf : Int -> List ( ElmSyntax.Kind, String ) -> Here -> ( List Piece, Here )
piecesOf row runs start =
    let
        add :
            ElmSyntax.Kind
            -> String
            -> { column : Int, here : Here, pieces : List Piece }
            -> { column : Int, here : Here, pieces : List Piece }
        add kind text { column, here, pieces } =
            let
                now : Here
                now =
                    moveTo ( row, column ) here

                spot : Maybe Replay.Types.Spot
                spot =
                    if kind == ElmSyntax.Comment || (column == 1 && String.trim text == "") then
                        Nothing

                    else
                        now.spot

                new : Piece
                new =
                    { column = column, runs = [ ( kind, text ) ], spot = spot }
            in
            { column = column + String.length text
            , here = now
            , pieces =
                case pieces of
                    last :: before ->
                        if last.spot == spot then
                            { last | runs = ( kind, text ) :: last.runs } :: before

                        else
                            new :: pieces

                    [] ->
                        [ new ]
            }

        made : { column : Int, here : Here, pieces : List Piece }
        made =
            List.foldl
                (\( kind, text ) soFar ->
                    if kind == ElmSyntax.Comment || kind == ElmSyntax.StringLiteral then
                        add kind text soFar

                    else
                        List.foldl (add kind) soFar (words text)
                )
                { column = 1, here = start, pieces = [] }
                runs
    in
    ( List.foldl (\piece found -> { piece | runs = List.reverse piece.runs } :: found) [] made.pieces, made.here )


{-| The text in parts that are each in one expression: names, spaces, and each sign by itself. `a.b` is `a`
and `.b`.
-}
words : String -> List String
words text =
    let
        kindOf : Char -> Int
        kindOf char =
            if Char.isAlphaNum char || char == '_' then
                0

            else if char == ' ' then
                1

            else
                2
    in
    String.foldr
        (\char parts ->
            case parts of
                ( kind, part ) :: rest ->
                    if (kind == kindOf char && kind < 2) || (kind == 0 && char == '.') then
                        ( kindOf char, String.cons char part ) :: rest

                    else
                        ( kindOf char, String.fromChar char ) :: parts

                [] ->
                    [ ( kindOf char, String.fromChar char ) ]
        )
        []
        text
        |> List.map Tuple.second


{-| Where the code starts to be about something else than before: about the smallest expression that is there.
The name of a function that is called is about the call.
-}
type alias Spots =
    Dict ( Int, Int ) (Maybe Replay.Types.Spot)


spotsOf : Interpreter.Types.Code -> Spots
spotsOf code =
    addSpots code.body []
        |> List.map (Tuple.mapSecond Just)
        |> (::) ( Interpreter.Machine.keyOf code.body.region |> Tuple.second, Nothing )
        |> List.reverse
        |> Dict.fromList


{-| SkipHaltCheck: an expression has only so many inside each other.

Takes and gives the last one first.
-}
addSpots :
    Interpreter.Types.Expression
    -> List ( ( Int, Int ), Replay.Types.Spot )
    -> List ( ( Int, Int ), Replay.Types.Spot )
addSpots expression before =
    let
        ( start, _ ) =
            Interpreter.Machine.keyOf expression.region

        whole : Replay.Types.Spot
        whole =
            case expression.node of
                Interpreter.Types.Lambda code ->
                    Replay.Types.FunctionAt
                        (Interpreter.Machine.keyOf expression.region)
                        (Interpreter.Machine.keyOf code.body.region)

                _ ->
                    Replay.Types.ValueAt (Interpreter.Machine.keyOf expression.region)
    in
    List.foldl
        (\part found ->
            let
                key : Interpreter.Machine.Key
                key =
                    Interpreter.Machine.keyOf part.expression.region

                inside : List ( ( Int, Int ), Replay.Types.Spot )
                inside =
                    case part.kind of
                        Called ->
                            addSpots part.expression []
                                |> List.map
                                    (Tuple.mapSecond
                                        (\spot ->
                                            if spot == Replay.Types.ValueAt key then
                                                whole

                                            else
                                                spot
                                        )
                                    )
                                |> (\added -> added ++ found)

                        After from spot ->
                            addSpots part.expression (( from, spot ) :: found)

                        Other ->
                            addSpots part.expression found
            in
            ( Tuple.second key, whole ) :: inside
        )
        (( start, whole ) :: before)
        (partsIn expression)


endOf : Interpreter.Types.Expression -> ( Int, Int )
endOf expression =
    Tuple.second (Interpreter.Machine.keyOf expression.region)


{-| An expression in another.
-}
type alias Part =
    { kind : PartKind, expression : Interpreter.Types.Expression }


type PartKind
    = -- The function of a call.
      Called
      -- The text before it, from this place on, is about this: a name in a `let` about what it is, and the
      -- pattern in a `case` about what it is compared with.
    | After ( Int, Int ) Replay.Types.Spot
    | Other


{-| What an expression is made of, in the order of the text.
-}
partsIn : Interpreter.Types.Expression -> List Part
partsIn expression =
    let
        inOrder : List Interpreter.Types.Expression -> List Part
        inOrder expressions =
            List.map (Part Other) expressions |> List.sortBy startOfPart

        startOfPart : Part -> ( Int, Int )
        startOfPart part =
            ( part.expression.region.row, part.expression.region.column )
    in
    case expression.node of
        Interpreter.Types.Call called arguments ->
            -- An operator that is called has the place of the call or of what is before it.
            if
                called.region
                    == expression.region
                    || List.any (\argument -> argument.region == called.region) arguments
            then
                inOrder arguments

            else
                Part Called called :: List.map (Part Other) arguments |> List.sortBy startOfPart

        Interpreter.Types.Let definitions body ->
            definedIn expression.region definitions ++ [ Part Other body ]

        Interpreter.Types.Lambda code ->
            -- For `.field` they are the same.
            if code.body.region == expression.region then
                []

            else
                [ Part Other code.body ]

        Interpreter.Types.Operator _ left right ->
            inOrder [ left, right ]

        Interpreter.Types.And left right ->
            inOrder [ left, right ]

        Interpreter.Types.Or left right ->
            inOrder [ left, right ]

        Interpreter.Types.If condition then_ else_ ->
            -- `else if` has the place of the whole.
            if else_.region == expression.region then
                inOrder [ condition, then_ ] ++ partsIn else_

            else
                inOrder [ condition, then_, else_ ]

        Interpreter.Types.Case value branches ->
            Part Other value
                :: (List.foldl
                        (\( _, body ) ( after, found ) ->
                            ( endOf body
                            , Part (After after (Replay.Types.ValueAt (Interpreter.Machine.keyOf value.region))) body
                                :: found
                            )
                        )
                        ( endOf value, [] )
                        branches
                        |> Tuple.second
                        |> List.reverse
                   )

        Interpreter.Types.Access record _ ->
            if record.region == expression.region then
                []

            else
                inOrder [ record ]

        Interpreter.Types.Update record fields ->
            inOrder (record :: List.map Tuple.second fields)

        Interpreter.Types.RecordOf fields ->
            inOrder (List.map Tuple.second fields)

        Interpreter.Types.TupleOf items ->
            inOrder items

        Interpreter.Types.ListOf items ->
            inOrder items

        Interpreter.Types.Literal _ ->
            []

        Interpreter.Types.Local _ ->
            []

        Interpreter.Types.Global _ ->
            []

        Interpreter.Types.Broken _ ->
            []


{-| The definitions of a `let`, which the interpreter has in the order it needs them.
-}
definedIn : Interpreter.Types.Region -> List Interpreter.Types.LetPart -> List Part
definedIn around definitions =
    List.concatMap
        (\definition ->
            case definition of
                Interpreter.Types.LetValue _ value ->
                    [ ( value, Nothing ) ]

                Interpreter.Types.LetFunctions functions ->
                    List.map (\( _, code ) -> ( code.body, Just code )) functions
        )
        definitions
        |> List.sortBy (\( { region }, _ ) -> ( region.row, region.column ))
        |> List.foldl
            (\( value, function ) ( after, found ) ->
                let
                    key : Interpreter.Machine.Key
                    key =
                        Interpreter.Machine.keyOf value.region

                    spot : Replay.Types.Spot
                    spot =
                        case function of
                            Just code ->
                                Replay.Types.FunctionAt ( ( code.row, 1 ), endOf value ) key

                            Nothing ->
                                Replay.Types.ValueAt key
                in
                ( endOf value, Part (After after spot) value :: found )
            )
            ( ( around.row, around.column + String.length "let" ), [] )
        |> Tuple.second
        |> List.reverse


{-| What the code is about at the start of an expression in it.
-}
spotAt : ( Int, Int ) -> Level -> Maybe Replay.Types.Spot
spotAt position level =
    Dict.get position level.spots |> Maybe.andThen identity


{-| The calls to step into that the part of the code makes, or that were made of the function that it is.
-}
callsAt : Replay.Types.Spot -> Level -> List ( Replay.Types.Place, Interpreter.Machine.Call )
callsAt spot level =
    case spot of
        Replay.Types.ValueAt wanted ->
            Dict.toList level.machine.opened.calls
                |> List.filter
                    (\( called, call ) ->
                        Interpreter.Machine.canOpen call
                            && (called == wanted || spotAt (Tuple.first called) level == Just spot)
                    )
                |> List.map (\( called, call ) -> ( Replay.Types.CallAt called, call ))

        Replay.Types.FunctionAt _ body ->
            Dict.get body level.machine.opened.inner
                |> Maybe.withDefault []
                |> List.reverse
                |> List.indexedMap (\i call -> ( Replay.Types.InnerCall body i, call ))


{-| The calls that were made of the innermost function that the expression is written in, if that is one inside
the function looked at. The values kept are from the first of them.
-}
callsAround : Interpreter.Machine.Key -> Level -> List Interpreter.Machine.Call
callsAround ( from, to ) level =
    Dict.toList level.machine.opened.inner
        |> List.filter (\( ( start, end ), _ ) -> start <= from && to <= end)
        |> List.reverse
        |> List.head
        |> Maybe.map Tuple.second
        |> Maybe.withDefault []


{-| The rows of what didn't run: the branches of `case` and `if` that weren't taken.
-}
skippedRows : Level -> List { from : Int, to : Int }
skippedRows level =
    case codeOf level.call of
        Just code ->
            skipped
                (\expression -> Set.member (Interpreter.Machine.keyOf expression.region) level.machine.opened.branches)
                code.body
                []

        Nothing ->
            []


skipped :
    (Interpreter.Types.Expression -> Bool)
    -> Interpreter.Types.Expression
    -> List { from : Int, to : Int }
    -> List { from : Int, to : Int }
skipped hasTaken expression found =
    let
        all : List Interpreter.Types.Expression -> List { from : Int, to : Int }
        all expressions =
            List.foldl (skipped hasTaken) found expressions
    in
    case expression.node of
        Interpreter.Types.If condition then_ else_ ->
            branchesSkipped hasTaken condition [ then_, else_ ] found

        Interpreter.Types.Case value branches ->
            branchesSkipped hasTaken value (List.map Tuple.second branches) found

        Interpreter.Types.Let parts body ->
            all
                (List.filterMap
                    (\part ->
                        case part of
                            Interpreter.Types.LetValue _ value ->
                                Just value

                            Interpreter.Types.LetFunctions _ ->
                                Nothing
                    )
                    parts
                    ++ List.concatMap
                        (\part ->
                            case part of
                                Interpreter.Types.LetValue _ _ ->
                                    []

                                Interpreter.Types.LetFunctions functions ->
                                    List.map (\( _, code ) -> code.body) functions
                        )
                        parts
                    ++ [ body ]
                )

        Interpreter.Types.Call called arguments ->
            all (called :: arguments)

        Interpreter.Types.Operator _ left right ->
            all [ left, right ]

        Interpreter.Types.And left right ->
            all [ left, right ]

        Interpreter.Types.Or left right ->
            all [ left, right ]

        Interpreter.Types.Access record _ ->
            all [ record ]

        Interpreter.Types.Update record fields ->
            all (record :: List.map Tuple.second fields)

        Interpreter.Types.RecordOf fields ->
            all (List.map Tuple.second fields)

        Interpreter.Types.TupleOf items ->
            all items

        Interpreter.Types.ListOf items ->
            all items

        Interpreter.Types.Lambda code ->
            skipped hasTaken code.body found

        Interpreter.Types.Literal _ ->
            found

        Interpreter.Types.Local _ ->
            found

        Interpreter.Types.Global _ ->
            found

        Interpreter.Types.Broken _ ->
            found


branchesSkipped :
    (Interpreter.Types.Expression -> Bool)
    -> Interpreter.Types.Expression
    -> List Interpreter.Types.Expression
    -> List { from : Int, to : Int }
    -> List { from : Int, to : Int }
branchesSkipped hasTaken decides branches found =
    List.foldl
        (\body ( previousEnd, soFar ) ->
            ( body.region.endRow
            , if hasTaken body then
                skipped hasTaken body soFar

              else
                -- With the blank line and the pattern or `else` before it.
                { from = previousEnd + 1, to = body.region.endRow } :: soFar
            )
        )
        ( decides.region.endRow, skipped hasTaken decides found )
        branches
        |> Tuple.second
