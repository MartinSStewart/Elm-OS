module Rules.Halts.SizeChange exposing (Call, Change(..), Function, Kind(..), Problem, problems)

{-| Finds the functions that may call themselves for ever, from what each call does to their
arguments: Lee, Jones and Ben-Amram's size-change termination.

A call makes some things smaller and leaves some as they are. Every way from a function back to
itself has to make something smaller that it only ever makes smaller or leaves alone. As
all of those are counted from 0 up, it can't go on. It may be a different thing for each way round:
in the function that merges two lists, either the first is shorter or the second.

-}

import Data.Graph
import Dict exposing (Dict)
import Rules.Ast
import Set exposing (Set)


{-| A function by its `id`, which is its name for a top level one. `inside` has those it is
defined in, whose arguments it can use too.
-}
type alias Function =
    { id : String, name : String, region : Rules.Ast.Region, inside : List { id : String, arguments : Int } }


type alias Call =
    { from : String, to : String, region : Rules.Ast.Region, changes : List Change }


{-| How something of the function that calls was, and what it is for the one called. Each is a
path: `go$0` is the first argument of `go`, and `go$0.rest.1` the second part of the tuple in its
field `rest`.
-}
type Change
    = -- The same value, but for these fields.
      Same String String (List String)
      -- At most what it was, or smaller, if these top level numbers are 1 or more.
    | Smaller Kind { from : String, to : String, strictly : Bool, ifPositive : List String }


{-| How something is measured.
-}
type Kind
    = -- How deep its constructors and lists are inside each other.
      Levels
      -- How many items or characters it has.
    | Length
    | Number
      -- How far it is from what is checked before a call: `last - index`. The path is a name for it.
    | Limit


{-| At this call, one of these functions may go on for ever.
-}
type alias Problem =
    { from : String, region : Rules.Ast.Region, functions : List String }


{-| `isPositive` is given a top level number's name.
-}
problems : (String -> Bool) -> List Function -> List Call -> List Problem
problems isPositive functions calls =
    let
        callsFrom : Dict String (List Call)
        callsFrom =
            List.map (\call -> { call | changes = List.filter (holds isPositive) call.changes }) calls
                |> List.foldr
                    (\call -> Dict.update call.from (\others -> Just (call :: Maybe.withDefault [] others)))
                    Dict.empty
    in
    List.map
        (\function -> ( function, function.id, Dict.get function.id callsFrom |> Maybe.withDefault [] |> List.map .to ))
        functions
        |> Data.Graph.stronglyConnComp
        |> List.filterMap
            (\group ->
                case group of
                    Data.Graph.AcyclicSCC _ ->
                        Nothing

                    Data.Graph.CyclicSCC first others ->
                        let
                            all : List Function
                            all =
                                first :: others

                            ids : Set String
                            ids =
                                List.map .id all |> Set.fromList
                        in
                        List.concatMap (\function -> Dict.get function.id callsFrom |> Maybe.withDefault []) all
                            |> List.filter (\call -> Set.member call.to ids)
                            |> endlessCall all
                            |> Maybe.map
                                (\call -> { from = call.from, region = call.region, functions = List.map .name all })
            )


holds : (String -> Bool) -> Change -> Bool
holds isPositive change =
    case change of
        Smaller _ { ifPositive } ->
            List.all isPositive ifPositive

        Same _ _ _ ->
            True


{-| What a call, or some after each other, do: from what is measured before and after, to 2 if it
gets smaller and 1 if it doesn't get bigger.
-}
type alias Effect =
    { from : String
    , to : String
    , arcs : Dict ( String, String ) Int

    -- The first of the calls that makes nothing smaller.
    , weakest : Call
    }


{-| The call to blame, if these functions, which can all lead to each other, may go on for ever.
-}
endlessCall : List Function -> List Call -> Maybe Call
endlessCall functions calls =
    let
        inside : Dict String (List Change)
        inside =
            List.map
                (\function ->
                    ( function.id
                    , List.concatMap
                        (\around ->
                            List.range 0 (around.arguments - 1)
                                |> List.map
                                    (\index ->
                                        Same
                                            (around.id ++ "$" ++ String.fromInt index)
                                            (around.id ++ "$" ++ String.fromInt index)
                                            []
                                    )
                        )
                        function.inside
                    )
                )
                functions
                |> Dict.fromList

        all : List Call
        all =
            List.map
                (\call -> { call | changes = call.changes ++ (Dict.get call.to inside |> Maybe.withDefault []) })
                calls

        measures : Set String
        measures =
            connected (List.length functions + 5) all (strictMeasures all)

        effects : List Effect
        effects =
            List.map (effect measures) all
    in
    closure maxEffects effects effects Dict.empty


{-| Enough for all of ours. There can be very many for functions with a lot of arguments that
call each other in a lot of ways, which people can't follow either.
-}
maxEffects : Int
maxEffects =
    3000


strictMeasures : List Call -> Set String
strictMeasures calls =
    List.concatMap .changes calls
        |> List.concatMap
            (\change ->
                case change of
                    Smaller kind { from, to, strictly } ->
                        if strictly then
                            [ measure kind from, measure kind to ]

                        else
                            []

                    Same _ _ _ ->
                        []
            )
        |> Set.fromList


measure : Kind -> String -> String
measure kind path =
    (case kind of
        Levels ->
            "levels "

        Length ->
            "length "

        Number ->
            "number "

        Limit ->
            "limit "
    )
        ++ path


{-| All that lead to these measures, or that they lead to. The others can't matter.
-}
connected : Int -> List Call -> Set String -> Set String
connected rounds calls measures =
    let
        more : Set String
        more =
            List.concatMap .changes calls
                |> List.foldl
                    (\change soFar ->
                        arcsOf measures change
                            |> List.foldl (\( from, to, _ ) found -> Set.insert from (Set.insert to found)) soFar
                    )
                    measures
    in
    if rounds <= 0 || Set.size more == Set.size measures then
        more

    else
        connected (rounds - 1) calls more


{-| What a change does to these measures, from either end.
-}
arcsOf : Set String -> Change -> List ( String, String, Int )
arcsOf measures change =
    case change of
        Smaller kind { from, to, strictly } ->
            if Set.member (measure kind from) measures || Set.member (measure kind to) measures then
                [ ( measure kind from
                  , measure kind to
                  , if strictly then
                        2

                    else
                        1
                  )
                ]

            else
                []

        Same from to except ->
            Set.toList measures
                |> List.concatMap
                    (\one ->
                        let
                            kind : String
                            kind =
                                String.split " " one |> List.head |> Maybe.withDefault ""

                            path : String
                            path =
                                String.dropLeft (String.length kind + 1) one

                            arc : String -> ( String, String, Int )
                            arc after =
                                ( kind ++ " " ++ from ++ after, kind ++ " " ++ to ++ after, 1 )
                        in
                        [ from, to ]
                            |> List.filterMap (\start -> pathAfter start path)
                            |> List.filter (\after -> not (isExcepted except after))
                            |> List.map arc
                    )


{-| What comes after `start` in a path: ".rest" in "go$0.rest" after "go$0".
-}
pathAfter : String -> String -> Maybe String
pathAfter start path =
    if path == start then
        Just ""

    else if String.startsWith (start ++ ".") path then
        Just (String.dropLeft (String.length start) path)

    else
        Nothing


isExcepted : List String -> String -> Bool
isExcepted except after =
    case ( except, String.split "." after ) of
        ( [], _ ) ->
            False

        ( _, _ :: field :: _ ) ->
            List.member field except

        _ ->
            True


effect : Set String -> Call -> Effect
effect measures call =
    { from = call.from
    , to = call.to
    , arcs =
        List.concatMap (arcsOf measures) call.changes
            |> List.foldl (\( from, to, how ) -> addArc from to how) Dict.empty
    , weakest = call
    }


addArc : String -> String -> Int -> Dict ( String, String ) Int -> Dict ( String, String ) Int
addArc from to how arcs =
    Dict.update ( from, to ) (\before -> Just (max how (Maybe.withDefault 0 before))) arcs


{-| One and then the other.
-}
followedBy : Effect -> Effect -> Effect
followedBy second first =
    let
        next : Dict String (List ( String, Int ))
        next =
            Dict.foldl
                (\( from, to ) how -> Dict.update from (\others -> Just (( to, how ) :: Maybe.withDefault [] others)))
                Dict.empty
                second.arcs
    in
    { from = first.from
    , to = second.to
    , arcs =
        Dict.foldl
            (\( from, between ) how soFar ->
                List.foldl
                    (\( to, then_ ) -> addArc from to (max how then_))
                    soFar
                    (Dict.get between next |> Maybe.withDefault [])
            )
            Dict.empty
            first.arcs
    , weakest =
        if List.member 2 (Dict.values first.arcs) then
            second.weakest

        else
            first.weakest
    }


{-| Goes through every way there is to call one after another (`waiting` has those to look at),
until one is found that leads from a function to itself, doesn't change any more when it is done
twice, and makes nothing smaller.
-}
closure : Int -> List Effect -> List Effect -> Dict String () -> Maybe Call
closure stepsLeft calls waiting done =
    case waiting of
        [] ->
            Nothing

        first :: rest ->
            if stepsLeft <= 0 || goesOn first then
                Just first.weakest

            else
                let
                    ( new, seen ) =
                        List.filter (\call -> call.from == first.to) calls
                            |> List.map (\call -> followedBy call first)
                            |> List.foldl
                                (\one ( found, soFar ) ->
                                    if Dict.member (effectName one) soFar then
                                        ( found, soFar )

                                    else
                                        ( one :: found, Dict.insert (effectName one) () soFar )
                                )
                                ( [], done )
                in
                closure (stepsLeft - 1) calls (rest ++ List.reverse new) seen


goesOn : Effect -> Bool
goesOn one =
    (one.from == one.to)
        && not (List.any (\( ( from, to ), how ) -> from == to && how == 2) (Dict.toList one.arcs))
        && ((followedBy one one).arcs == one.arcs)


effectName : Effect -> String
effectName one =
    one.from
        ++ ">"
        ++ one.to
        ++ String.concat
            (List.map
                (\( ( from, to ), how ) -> "\n" ++ from ++ ">" ++ to ++ String.fromInt how)
                (Dict.toList one.arcs)
            )
