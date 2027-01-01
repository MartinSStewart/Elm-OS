module Git exposing
    ( OutMsg(..)
    , Request
    , audio
    , baseRequestId
    , checkedOut
    , checkoutFileRequestId
    , checkoutTreeRequestId
    , clearCheckout
    , detailRequestId
    , gotBase
    , gotCheckoutFile
    , gotCheckoutTree
    , gotDetail
    , gotResponse
    , lacksRunning
    , onAppClose
    , onAppOpen
    , onClick
    , onKey
    , onSlide
    , onTextInput
    , parseTime
    , refresh
    , relativeTime
    , requestId
    , standing
    , startCheckout
    , testFact
    , uncommittedSha
    , view
    , windowSizes
    )

{-| The Git app: Elm OS's commits drawn as a graph, like a git GUI does, to see which
version this computer runs and whether newer ones are waiting.

The computer has no git history, only the commit its build was made from
(BuildInfo.commit). The commits come from GitHub's API (the repository is public, so no
token), for each branch that matters: `main`, `deployed` (the newest build CI has tested
and published, which computers follow, see host/init/src/update.rs), `dev` and
`claude/shared` (where Claude's work waits to be merged), and the branch the Code app
pushed its edits to, if any. The edits it has saved but not pushed
are drawn as a commit on top, "Uncommitted changes".

Git.Graph lays the commits out in lanes.

-}

import App
import Code.Module
import Code.StashId
import Code.Types
import Color exposing (Color)
import Coord exposing (Coord)
import Date
import DiffView
import Duration
import Effect exposing (Effect)
import Git.CommitHash
import Git.Diff
import Git.Graph
import Git.Types
import GithubApiKey exposing (GithubApiKey)
import Json.Decode
import Json.Encode
import Keyboard
import Layout
import Nonempty exposing (Nonempty(..))
import Quantity
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Sprite
import Time
import Ui
import UiId exposing (UiId)
import Units


repository : String
repository =
    "MartinSStewart/Elm-OS"


{-| How many commits are asked for of each branch.
-}
perBranch : Int
perBranch =
    50


{-| How many commits a request for older ones asks for: the most GitHub gives at once.
-}
perOlderRequest : Int
perOlderRequest =
    100


{-| The id of the request for the branch in place `i` of refresh `generation`, for Main's
HttpRequestId.
-}
requestId : Int -> Int -> String
requestId generation i =
    "git_" ++ String.fromInt generation ++ "_" ++ String.fromInt i


{-| What the Git app asks of the OS.
-}
type OutMsg
    = NoOutMsg
    | -- The elements' state (where the viewports are scrolled) is now this, and the host
      -- effects to do.
      Changed (Ui.Model UiId) (List Effect)
      -- Apply or delete the Code app's stash with this id (Code.applyStash, Code.dropStash).
    | ApplyStash Code.StashId.StashId (Ui.Model UiId)
    | DropStash Code.StashId.StashId (Ui.Model UiId)


{-| The elements' state as the Ui module has it, for the functions that change it. Main keeps its own
`mouseStill`, and its focus if that is elsewhere (Main.changeUiState).
-}
uiModel : App.Event Git.Types.UiId -> Ui.Model UiId
uiModel event =
    { focus = Maybe.map UiId.Git event.focus, uiState = event.uiState, mouseStill = Ui.init.mouseStill }


{-| The window opened: ask for the branches again.
-}
onAppOpen : Request -> App.Event Git.Types.UiId -> Git.Types.Model -> ( Git.Types.Model, OutMsg )
onAppOpen request event model =
    refresh request model |> Tuple.mapSecond (Changed (uiModel event))


onAppClose : App.Event Git.Types.UiId -> Git.Types.Model -> ( Git.Types.Model, OutMsg )
onAppClose _ model =
    ( model, NoOutMsg )


{-| It makes no sound.
-}
audio : App.AppAudio Git.Types.Model
audio =
    App.NoAppAudio


onClick : Request -> App.Event Git.Types.UiId -> Git.Types.UiId -> Git.Types.Model -> ( Git.Types.Model, OutMsg )
onClick request event id model =
    case stashAction id of
        Just action ->
            ( { model | selected = Nothing }, action (uiModel event) )

        Nothing ->
            let
                ( clicked, effects ) =
                    click id request model
            in
            ( clicked, Changed (detailFromTop model clicked (uiModel event)) effects )


{-| What a click on a stash's buttons asks the Code app for.
-}
stashAction : Git.Types.UiId -> Maybe (Ui.Model UiId -> OutMsg)
stashAction id =
    case id of
        Git.Types.ApplyStashButton stash ->
            Just (ApplyStash stash)

        Git.Types.DropStashButton stash ->
            Just (DropStash stash)

        Git.Types.RefreshButton ->
            Nothing

        Git.Types.PullButton ->
            Nothing

        Git.Types.ListViewport ->
            Nothing

        Git.Types.RowButton _ ->
            Nothing

        Git.Types.CheckoutButton _ ->
            Nothing

        Git.Types.DetailViewport ->
            Nothing

        Git.Types.OlderButton ->
            Nothing


{-| Up and Down go through the commits, showing what each changed, and Escape closes that.
Holding a key down goes no further: each commit is a request to GitHub, which allows only 60
an hour without a token.
-}
onKey : Request -> App.Event Git.Types.UiId -> App.KeyPress -> Git.Types.Model -> ( Git.Types.Model, OutMsg )
onKey request event press model =
    let
        shas : List Git.CommitHash.CommitHash
        shas =
            (if List.isEmpty request.uncommitted then
                []

             else
                [ uncommittedSha ]
            )
                ++ List.map .sha (Git.Graph.order (SeqDict.values model.commits))

        at : Maybe Int
        at =
            Maybe.andThen
                (\selected ->
                    List.indexedMap Tuple.pair shas
                        |> List.filter (\( _, sha ) -> sha == selected)
                        |> List.head
                        |> Maybe.map Tuple.first
                )
                model.selected

        goTo : Int -> ( Git.Types.Model, OutMsg )
        goTo row =
            case List.drop row shas of
                sha :: _ ->
                    let
                        ( selected, effects ) =
                            select request sha model
                    in
                    ( selected
                    , Changed
                        (detailFromTop model selected (uiModel event)
                            |> Ui.scrollViewportTo
                                (UiId.Git Git.Types.ListViewport)
                                ((row - rowsAboveSelected) * rowHeight)
                        )
                        effects
                    )

                [] ->
                    ( model, NoOutMsg )
    in
    if press.repeat then
        ( model, NoOutMsg )

    else
        case press.key of
            Keyboard.ArrowDown ->
                goTo (Maybe.map (\row -> row + 1) at |> Maybe.withDefault 0)

            Keyboard.ArrowUp ->
                goTo (Maybe.map (\row -> max 0 (row - 1)) at |> Maybe.withDefault 0)

            Keyboard.Escape ->
                ( { model | selected = Nothing }, NoOutMsg )

            _ ->
                ( model, NoOutMsg )


{-| How many commits stay in view above the one Up and Down picked.
-}
rowsAboveSelected : Int
rowsAboveSelected =
    4


{-| Another commit's changes show from their top, not from where the last one's were
scrolled to.
-}
detailFromTop : Git.Types.Model -> Git.Types.Model -> Ui.Model UiId -> Ui.Model UiId
detailFromTop before after uiState =
    if before.selected == after.selected then
        uiState

    else
        Ui.scrollViewportTo (UiId.Git Git.Types.DetailViewport) 0 uiState


{-| There are no sliders to move.
-}
onSlide : App.Event Git.Types.UiId -> Git.Types.UiId -> Float -> Git.Types.Model -> ( Git.Types.Model, OutMsg )
onSlide _ _ _ model =
    ( model, NoOutMsg )


onTextInput : App.Event Git.Types.UiId -> Git.Types.UiId -> String -> Git.Types.Model -> ( Git.Types.Model, OutMsg )
onTextInput _ _ _ model =
    ( model, NoOutMsg )


click : Git.Types.UiId -> Request -> Git.Types.Model -> ( Git.Types.Model, List Effect )
click id request model =
    case id of
        Git.Types.PullButton ->
            let
                ( model2, effects ) =
                    refresh request model
            in
            ( { model2 | asked = True }, Effect.FollowDeployed :: effects )

        Git.Types.RefreshButton ->
            refresh request model

        Git.Types.OlderButton ->
            loadOlder request.token model

        Git.Types.ListViewport ->
            ( model, [] )

        Git.Types.DetailViewport ->
            ( model, [] )

        Git.Types.CheckoutButton sha ->
            startCheckout request.token Nothing sha model

        Git.Types.ApplyStashButton _ ->
            ( model, [] )

        Git.Types.DropStashButton _ ->
            ( model, [] )

        Git.Types.RowButton sha ->
            if model.selected == Just sha then
                ( { model | selected = Nothing }, [] )

            else
                select request sha model


{-| Shows what a commit (or the uncommitted changes) changed, asking GitHub for it if it isn't
known.
-}
select : Request -> Git.CommitHash.CommitHash -> Git.Types.Model -> ( Git.Types.Model, List Effect )
select request sha model =
    if model.selected == Just sha then
        ( model, [] )

    else if sha == uncommittedSha then
        fetchBases request { model | selected = Just sha }

    else if isStashSha sha then
        ( { model | selected = Just sha }, [] )

    else
        case SeqDict.get sha model.details of
            Just (Git.Types.DetailFiles _) ->
                ( { model | selected = Just sha }, [] )

            Just Git.Types.DetailLoading ->
                ( { model | selected = Just sha }, [] )

            Just (Git.Types.DetailFailed _) ->
                fetchDetail request.token sha { model | selected = Just sha }

            Nothing ->
                fetchDetail request.token sha { model | selected = Just sha }


{-| What a refresh needs: branches besides the usual four, and a GitHub token (if one is
saved). Without one GitHub allows only 60 requests an hour per IP address, and each refresh
makes one request per branch; with one, 5000.
-}
type alias Request =
    { branches : List String
    , token : Maybe GithubApiKey

    -- The commit the uncommitted changes are on top of, and the modules changed.
    , base : Git.CommitHash.CommitHash
    , uncommitted : List String
    }


{-| Whether commits are loaded, but not the one the running program was made from. A new
version starting does this: the list is kept from the version before it.
-}
lacksRunning : Git.Types.Context -> Git.Types.Model -> Bool
lacksRunning context model =
    (context.running /= Git.CommitHash.none)
        && (context.running /= uncommittedSha)
        && not (SeqDict.isEmpty model.commits)
        && not (SeqDict.member context.running model.commits)


{-| Asks GitHub for the newest commits of each branch. What is shown stays until the
answers come.
-}
refresh : Request -> Git.Types.Model -> ( Git.Types.Model, List Effect )
refresh request model =
    refreshWith request.branches request.token model


refreshWith : List String -> Maybe GithubApiKey -> Git.Types.Model -> ( Git.Types.Model, List Effect )
refreshWith branches token model =
    let
        allBranches : List String
        allBranches =
            List.foldl
                (\branch sofar ->
                    if branch == "" || List.member branch sofar then
                        sofar

                    else
                        sofar ++ [ branch ]
                )
                [ "main", "deployed", "dev", "claude/shared" ]
                branches

        generation : Int
        generation =
            model.generation + 1
    in
    ( { model
        | generation = generation
        , asked = False
        , waiting = List.indexedMap (\i branch -> ( i, branch )) allBranches
        , error = Nothing
      }
    , List.indexedMap (\i branch -> commitsRequest token (requestId generation i) perBranch branch) allBranches
    )


{-| Asks for the newest `count` commits of a branch, or the commit with that hash and those
before it.
-}
commitsRequest : Maybe GithubApiKey -> String -> Int -> String -> Effect
commitsRequest token id count start =
    Effect.Http
        { id = id
        , method = "GET"
        , url =
            "https://api.github.com/repos/"
                ++ repository
                ++ "/commits?per_page="
                ++ String.fromInt count
                ++ "&sha="
                ++ start
        , headers = githubHeaders token
        , body = Effect.noBody
        , timeoutMs = Just (Duration.seconds 30)
        , maxBytes = Nothing
        }


{-| Stands for a branch's name in `waiting` for a request for older commits. No branch can be
called this, as it has a space.
-}
olderCommits : String
olderCommits =
    "older commits"


{-| The commits that aren't known but that a known one is on top of, those under the newest
ones first: where the list stops.
-}
missingParents : SeqDict Git.CommitHash.CommitHash Git.Types.Commit -> List Git.CommitHash.CommitHash
missingParents commits =
    SeqDict.values commits
        |> List.sortBy (\commit -> negate commit.time)
        |> List.concatMap .parents
        |> List.filter (\parent -> not (SeqDict.member parent commits))
        |> List.foldl
            (\parent sofar ->
                if List.member parent sofar then
                    sofar

                else
                    parent :: sofar
            )
            []
        |> List.reverse


{-| Asks GitHub for the commits before the oldest known ones, for up to three of the lines
that stop.
-}
loadOlder : Maybe GithubApiKey -> Git.Types.Model -> ( Git.Types.Model, List Effect )
loadOlder token model =
    if List.isEmpty model.waiting then
        let
            generation : Int
            generation =
                model.generation + 1

            starts : List Git.CommitHash.CommitHash
            starts =
                missingParents model.commits |> List.take 3
        in
        ( { model
            | generation = generation
            , asked = False
            , waiting = List.indexedMap (\i _ -> ( i, olderCommits )) starts
            , error = Nothing
          }
        , List.indexedMap
            (\i start -> commitsRequest token (requestId generation i) perOlderRequest (Git.CommitHash.toString start))
            starts
        )

    else
        ( model, [] )


githubHeaders : Maybe GithubApiKey -> List ( String, String )
githubHeaders token =
    ( "Accept", "application/vnd.github+json" )
        :: (case token of
                Nothing ->
                    []

                Just key ->
                    [ ( "Authorization", "Bearer " ++ GithubApiKey.toString key ) ]
           )


{-| The id of the request for what a commit changed.
-}
detailRequestId : Git.CommitHash.CommitHash -> String
detailRequestId sha =
    "gitdetail_" ++ Git.CommitHash.toString sha


fetchDetail : Maybe GithubApiKey -> Git.CommitHash.CommitHash -> Git.Types.Model -> ( Git.Types.Model, List Effect )
fetchDetail token sha model =
    ( { model | details = SeqDict.insert sha Git.Types.DetailLoading model.details }
    , [ Effect.Http
            { id = detailRequestId sha
            , method = "GET"
            , url = "https://api.github.com/repos/" ++ repository ++ "/commits/" ++ Git.CommitHash.toString sha
            , headers = githubHeaders token
            , body = Effect.noBody
            , timeoutMs = Just (Duration.seconds 30)
            , maxBytes = Nothing
            }
      ]
    )


{-| GitHub's answer for what commit `sha` changed.
-}
gotDetail :
    Git.CommitHash.CommitHash
    -> Result Effect.HttpError Effect.HttpResponse
    -> Git.Types.Model
    -> Git.Types.Model
gotDetail sha result model =
    { model
        | details =
            SeqDict.insert sha
                (case answerWith decodeFiles result of
                    Ok files ->
                        Git.Types.DetailFiles files

                    Err why ->
                        Git.Types.DetailFailed why
                )
                model.details
    }


decodeFiles : Json.Decode.Decoder (List Git.Types.FileChange)
decodeFiles =
    Json.Decode.field "files"
        (Json.Decode.list
            (Json.Decode.map3 Git.Types.FileChange
                (Json.Decode.field "filename" Json.Decode.string)
                (Json.Decode.field "status" Json.Decode.string)
                (Json.Decode.oneOf [ Json.Decode.field "patch" Json.Decode.string, Json.Decode.succeed "" ])
            )
        )


{-| The path of a module's file in the repository.
-}
modulePath : String -> String
modulePath name =
    "elm/src/" ++ String.replace "." "/" name ++ ".elm"


{-| The id of the request for a module's text in the base commit, in round `generation`
of asking, `i`th of the modules.
-}
baseRequestId : Int -> Int -> String
baseRequestId generation i =
    "gitbase_" ++ String.fromInt generation ++ "_" ++ String.fromInt i


{-| Asks GitHub's file server for the changed modules as the base commit has them.
-}
fetchBases : Request -> Git.Types.Model -> ( Git.Types.Model, List Effect )
fetchBases request model =
    let
        generation : Int
        generation =
            model.baseGeneration + 1
    in
    if request.base == Git.CommitHash.none then
        ( model, [] )

    else
        ( { model
            | baseGeneration = generation
            , baseCommit = request.base
            , bases =
                if model.baseCommit == request.base then
                    model.bases

                else
                    SeqDict.empty
            , baseWaiting = List.indexedMap (\i name -> ( i, name )) request.uncommitted
          }
        , List.indexedMap
            (\i name ->
                Effect.Http
                    { id = baseRequestId generation i
                    , method = "GET"
                    , url =
                        "https://raw.githubusercontent.com/"
                            ++ repository
                            ++ "/"
                            ++ Git.CommitHash.toString request.base
                            ++ "/"
                            ++ modulePath name
                    , headers = []
                    , body = Effect.noBody
                    , timeoutMs = Just (Duration.seconds 30)
                    , maxBytes = Nothing
                    }
            )
            request.uncommitted
        )


{-| The file server's answer for the module in place `i` of round `generation`.
-}
gotBase : Int -> Int -> Result Effect.HttpError Effect.HttpResponse -> Git.Types.Model -> Git.Types.Model
gotBase generation i result model =
    if generation /= model.baseGeneration then
        model

    else
        case List.filter (\( j, _ ) -> j == i) model.baseWaiting of
            ( _, name ) :: _ ->
                let
                    model2 : Git.Types.Model
                    model2 =
                        { model | baseWaiting = List.filter (\( j, _ ) -> j /= i) model.baseWaiting }
                in
                case result of
                    Ok response ->
                        if response.status == 404 then
                            { model2 | bases = SeqDict.insert name Nothing model2.bases }

                        else if response.status >= 200 && response.status < 300 then
                            case Effect.bodyToString response.body of
                                Just text ->
                                    { model2 | bases = SeqDict.insert name (Just text) model2.bases }

                                Nothing ->
                                    model2

                        else
                            model2

                    Err _ ->
                        model2

            [] ->
                model



-- GOING TO A COMMIT


{-| How many of a commit's files are asked for at once.
-}
checkoutBatch : Int
checkoutBatch =
    12


checkoutTreeRequestId : Int -> String
checkoutTreeRequestId generation =
    "gittree_" ++ String.fromInt generation


checkoutFileRequestId : Int -> Int -> String
checkoutFileRequestId generation i =
    "gitfile_" ++ String.fromInt generation ++ "_" ++ String.fromInt i


{-| Asks GitHub for the list of commit `sha`'s files, to fetch its modules.
-}
startCheckout :
    Maybe GithubApiKey
    -> Maybe Code.StashId.StashId
    -> Git.CommitHash.CommitHash
    -> Git.Types.Model
    -> ( Git.Types.Model, List Effect )
startCheckout token forStash sha model =
    let
        generation : Int
        generation =
            Maybe.map (\c -> c.generation + 1) model.checkout |> Maybe.withDefault 1
    in
    ( { model
        | checkout =
            Just
                { sha = sha
                , generation = generation
                , todo = []
                , waiting = []
                , files = SeqDict.empty
                , error = Nothing
                , forStash = forStash
                }
      }
    , [ Effect.Http
            { id = checkoutTreeRequestId generation
            , method = "GET"
            , url =
                "https://api.github.com/repos/"
                    ++ repository
                    ++ "/git/trees/"
                    ++ Git.CommitHash.toString sha
                    ++ "?recursive=1"
            , headers = githubHeaders token
            , body = Effect.noBody
            , timeoutMs = Just (Duration.seconds 30)
            , maxBytes = Nothing
            }
      ]
    )


{-| GitHub's list of the commit's files: its modules are asked for, a few at a time.
-}
gotCheckoutTree :
    Int
    -> Result Effect.HttpError Effect.HttpResponse
    -> Git.Types.Model
    -> ( Git.Types.Model, List Effect )
gotCheckoutTree generation result model =
    case model.checkout of
        Just checkout ->
            if checkout.generation /= generation then
                ( model, [] )

            else
                case
                    answerWith
                        (Json.Decode.field
                            "tree"
                            (Json.Decode.list
                                (Json.Decode.map2
                                    Tuple.pair
                                    (Json.Decode.field "path" Json.Decode.string)
                                    (Json.Decode.field "type" Json.Decode.string)
                                )
                            )
                        )
                        result
                of
                    Ok entries ->
                        let
                            paths : List String
                            paths =
                                List.filterMap
                                    (\( path, kind ) ->
                                        if
                                            kind
                                                == "blob"
                                                && String.startsWith "elm/src/" path
                                                && String.endsWith ".elm" path
                                        then
                                            Just (String.dropLeft 8 path)

                                        else
                                            Nothing
                                    )
                                    entries
                        in
                        if List.isEmpty paths then
                            ( { model
                                | checkout = Just { checkout | error = Just "The commit has no Elm sources (elm/src)." }
                              }
                            , []
                            )

                        else
                            askFiles { checkout | todo = List.indexedMap Tuple.pair paths } model

                    Err why ->
                        ( { model
                            | checkout = Just { checkout | error = Just ("Couldn't list the commit's files: " ++ why) }
                          }
                        , []
                        )

        Nothing ->
            ( model, [] )


askFiles : Git.Types.Checkout -> Git.Types.Model -> ( Git.Types.Model, List Effect )
askFiles checkout model =
    let
        room : Int
        room =
            checkoutBatch - List.length checkout.waiting

        asked : List ( Int, String )
        asked =
            List.take room checkout.todo
    in
    ( { model
        | checkout = Just { checkout | todo = List.drop room checkout.todo, waiting = checkout.waiting ++ asked }
      }
    , List.map
        (\( i, path ) ->
            Effect.Http
                { id = checkoutFileRequestId checkout.generation i
                , method = "GET"
                , url =
                    "https://raw.githubusercontent.com/"
                        ++ repository
                        ++ "/"
                        ++ Git.CommitHash.toString checkout.sha
                        ++ "/elm/src/"
                        ++ path
                , headers = []
                , body = Effect.noBody
                , timeoutMs = Just (Duration.seconds 30)
                , maxBytes = Nothing
                }
        )
        asked
    )


{-| The file server's answer for file `i` of the commit being fetched.
-}
gotCheckoutFile :
    Int
    -> Int
    -> Result Effect.HttpError Effect.HttpResponse
    -> Git.Types.Model
    -> ( Git.Types.Model, List Effect )
gotCheckoutFile generation i result model =
    case model.checkout of
        Just checkout ->
            case
                ( checkout.generation == generation && checkout.error == Nothing
                , List.filter (\( j, _ ) -> j == i) checkout.waiting
                )
            of
                ( True, ( _, path ) :: _ ) ->
                    let
                        rest : Git.Types.Checkout
                        rest =
                            { checkout | waiting = List.filter (\( j, _ ) -> j /= i) checkout.waiting }

                        failed : String -> ( Git.Types.Model, List Effect )
                        failed why =
                            ( { model
                                | checkout = Just { rest | error = Just ("Couldn't fetch " ++ path ++ ": " ++ why) }
                              }
                            , []
                            )
                    in
                    case result of
                        Ok response ->
                            if response.status >= 200 && response.status < 300 then
                                case Effect.bodyToString response.body of
                                    Just text ->
                                        askFiles { rest | files = SeqDict.insert path text rest.files } model

                                    Nothing ->
                                        failed "it isn't text"

                            else
                                failed ("status " ++ String.fromInt response.status)

                        Err _ ->
                            failed "no answer"

                _ ->
                    ( model, [] )

        Nothing ->
            ( model, [] )


{-| A commit's modules, once all have come: its hash, and each module's path under
elm/src and its text.
-}
checkedOut :
    Git.Types.Model
    -> Maybe { sha : Git.CommitHash.CommitHash, files : SeqDict String String, forStash : Maybe Code.StashId.StashId }
checkedOut model =
    case model.checkout of
        Just checkout ->
            if
                checkout.error
                    == Nothing
                    && List.isEmpty checkout.todo
                    && List.isEmpty checkout.waiting
                    && not (SeqDict.isEmpty checkout.files)
            then
                Just { sha = checkout.sha, files = checkout.files, forStash = checkout.forStash }

            else
                Nothing

        Nothing ->
            Nothing


clearCheckout : Git.Types.Model -> Git.Types.Model
clearCheckout model =
    { model | checkout = Nothing }


{-| GitHub's answer to request `i` of refresh `generation`. Answers to an older refresh
change nothing.
-}
gotResponse : Int -> Int -> Result Effect.HttpError Effect.HttpResponse -> Git.Types.Model -> Git.Types.Model
gotResponse generation i result model =
    if generation /= model.generation then
        model

    else
        case List.filter (\( j, _ ) -> j == i) model.waiting of
            ( _, branch ) :: _ ->
                let
                    model2 : Git.Types.Model
                    model2 =
                        { model | waiting = List.filter (\( j, _ ) -> j /= i) model.waiting }
                in
                case answer result of
                    Ok commits ->
                        { model2
                            | heads =
                                case commits of
                                    newest :: _ ->
                                        if branch == olderCommits then
                                            model2.heads

                                        else
                                            List.filter (\head -> head.name /= branch) model2.heads
                                                ++ [ { name = branch, sha = newest.sha } ]

                                    [] ->
                                        model2.heads
                            , commits =
                                List.foldl (\commit all -> SeqDict.insert commit.sha commit all) model2.commits commits
                        }

                    Err why ->
                        { model2
                            | error =
                                case model2.error of
                                    Just earlier ->
                                        Just earlier

                                    Nothing ->
                                        Just ("Couldn't load " ++ branch ++ ": " ++ why)
                        }

            [] ->
                model


answer : Result Effect.HttpError Effect.HttpResponse -> Result String (List Git.Types.Commit)
answer =
    answerWith decodeCommits


answerWith : Json.Decode.Decoder a -> Result Effect.HttpError Effect.HttpResponse -> Result String a
answerWith decoder result =
    case result of
        Ok response ->
            if response.status >= 200 && response.status < 300 then
                case Effect.bodyToString response.body of
                    Just text ->
                        Json.Decode.decodeString decoder text |> Result.mapError Json.Decode.errorToString

                    Nothing ->
                        Err "the answer isn't text"

            else if response.status == 403 || response.status == 429 then
                Err
                    "GitHub's limit on requests was reached (60 an hour without a token, 5000 with one). Save a GitHub token in the Code app's options, or try again in up to an hour."

            else
                Err ("GitHub said " ++ String.fromInt response.status)

        Err (Effect.NetworkError why) ->
            -- What the host said, which tells a missing network from a refused one.
            Err ("couldn't reach GitHub (" ++ why ++ "). Is Elm OS online? The Network app connects it.")

        Err error ->
            Err (Effect.httpErrorToString error)


decodeCommits : Json.Decode.Decoder (List Git.Types.Commit)
decodeCommits =
    Json.Decode.list
        (Json.Decode.map5
            (\sha parents message author date ->
                let
                    ( subject, description ) =
                        splitMessage message
                in
                { sha = sha
                , parents = parents
                , subject = subject
                , description = description
                , author = author
                , time = Maybe.withDefault 0 (parseTime date)
                }
            )
            (Json.Decode.field "sha" commitHash)
            (Json.Decode.field "parents" (Json.Decode.list (Json.Decode.field "sha" commitHash)))
            (Json.Decode.at [ "commit", "message" ] Json.Decode.string)
            (Json.Decode.at [ "commit", "author", "name" ] Json.Decode.string)
            (Json.Decode.at [ "commit", "committer", "date" ] Json.Decode.string)
        )


commitHash : Json.Decode.Decoder Git.CommitHash.CommitHash
commitHash =
    Json.Decode.map Git.CommitHash.fromString Json.Decode.string


{-| A commit message's first line, and the rest of it.
-}
splitMessage : String -> ( String, String )
splitMessage message =
    case String.lines (String.trim message) of
        [] ->
            ( "", "" )

        first :: rest ->
            ( first, String.join "\n" rest |> String.trim |> String.left maxDescription )


{-| The most characters of a commit's description that are kept.
-}
maxDescription : Int
maxDescription =
    5000


{-| Seconds since 1970 of a time as GitHub writes it: "2026-11-26T13:54:33Z".
-}
parseTime : String -> Maybe Int
parseTime text =
    case Date.fromIsoString (String.left 10 text) of
        Ok date ->
            Maybe.map3
                (\hours minutes seconds ->
                    (Date.toRataDie date - 719163) * 86400 + hours * 3600 + minutes * 60 + seconds
                )
                (String.toInt (String.slice 11 13 text))
                (String.toInt (String.slice 14 16 text))
                (String.toInt (String.slice 17 19 text))

        Err _ ->
            Nothing


{-| How long before `now` (in seconds since 1970) a time was, in words.
-}
relativeTime : Int -> Int -> String
relativeTime now then_ =
    let
        seconds : Int
        seconds =
            max 0 (now - then_)

        unit : Int -> String -> String
        unit count name =
            String.fromInt count
                ++ " "
                ++ name
                ++ (if count == 1 then
                        ""

                    else
                        "s"
                   )
                ++ " ago"
    in
    if seconds < 60 then
        "just now"

    else if seconds < 3600 then
        unit (seconds // 60) "minute"

    else if seconds < 86400 then
        unit (seconds // 3600) "hour"

    else if seconds < 30 * 86400 then
        unit (seconds // 86400) "day"

    else if seconds < 365 * 86400 then
        unit (seconds // (30 * 86400)) "month"

    else
        unit (seconds // (365 * 86400)) "year"



-- WHAT THE COMMITS SAY


{-| The hashes of a commit and everything before it, among the commits known. A history that takes more
than `maxSteps` to walk is cut short: its oldest commits are left out.
-}
ancestors :
    SeqDict Git.CommitHash.CommitHash Git.Types.Commit
    -> Git.CommitHash.CommitHash
    -> SeqSet Git.CommitHash.CommitHash
ancestors commits start =
    collect maxSteps commits [ start ] SeqSet.empty


{-| A step looks at one parent of a commit.
-}
maxSteps : Int
maxSteps =
    100000


collect :
    Int
    -> SeqDict Git.CommitHash.CommitHash Git.Types.Commit
    -> List Git.CommitHash.CommitHash
    -> SeqSet Git.CommitHash.CommitHash
    -> SeqSet Git.CommitHash.CommitHash
collect stepsLeft commits todo seen =
    case todo of
        [] ->
            seen

        sha :: rest ->
            if stepsLeft <= 0 then
                seen

            else if SeqSet.member sha seen then
                collect (stepsLeft - 1) commits rest seen

            else
                case SeqDict.get sha commits of
                    Just commit ->
                        collect (stepsLeft - 1) commits (commit.parents ++ rest) (SeqSet.insert sha seen)

                    Nothing ->
                        collect (stepsLeft - 1) commits rest seen


{-| Whether what is known can't rule out that `sha`, which wasn't found among `found` (the
known commits before some commit), is before that commit too: one of them has a parent that
isn't known, and isn't older than `sha`.
-}
mayBeBefore :
    SeqDict Git.CommitHash.CommitHash Git.Types.Commit
    -> SeqSet Git.CommitHash.CommitHash
    -> Git.CommitHash.CommitHash
    -> Bool
mayBeBefore commits found sha =
    let
        time : Int
        time =
            SeqDict.get sha commits |> Maybe.map .time |> Maybe.withDefault 0
    in
    SeqSet.foldl
        (\known unsure ->
            unsure
                || (case SeqDict.get known commits of
                        Just commit ->
                            commit.time
                                >= time
                                && List.any (\parent -> not (SeqDict.member parent commits)) commit.parents

                        Nothing ->
                            False
                   )
        )
        False
        found


{-| Where the running version stands against a branch.
-}
standing : SeqDict Git.CommitHash.CommitHash Git.Types.Commit -> Git.CommitHash.CommitHash -> Git.Types.Head -> String
standing commits running head =
    let
        fromHead : SeqSet Git.CommitHash.CommitHash
        fromHead =
            ancestors commits head.sha

        fromRunning : SeqSet Git.CommitHash.CommitHash
        fromRunning =
            ancestors commits running
    in
    if head.sha == running then
        head.name ++ ": this is the newest"

    else if SeqSet.member running fromHead then
        let
            newer : Int
            newer =
                SeqSet.size (SeqSet.diff fromHead fromRunning)
        in
        head.name ++ ": " ++ String.fromInt newer ++ " newer commit" ++ plural newer ++ " waiting"

    else if SeqSet.member head.sha fromRunning then
        head.name ++ ": older than this version"

    else if mayBeBefore commits fromRunning head.sha then
        head.name ++ ": older than this version, or on another line of commits (not enough commits are loaded to tell)"

    else if mayBeBefore commits fromHead running then
        head.name ++ ": newer than this version, or on another line of commits (not enough commits are loaded to tell)"

    else
        head.name ++ ": on another line of commits than this version"


plural : Int -> String
plural count =
    if count == 1 then
        ""

    else
        "s"


short : Git.CommitHash.CommitHash -> String
short sha =
    String.left 7 (Git.CommitHash.toString sha)


summary : Git.Types.Context -> Git.Types.Model -> List ( String, Color )
summary context model =
    let
        nowSeconds : Maybe Int
        nowSeconds =
            Maybe.map (\now -> Time.posixToMillis now // 1000) context.now

        running : List ( String, Color )
        running =
            if context.running == Git.CommitHash.none then
                [ ( "This build was made from code that isn't committed, so its version isn't known."
                  , Color.dimTextColor
                  )
                ]

            else if context.running == uncommittedSha then
                [ ( "Running a build made here, with changes no commit has"
                        ++ (if context.base == Git.CommitHash.none then
                                "."

                            else
                                ", on top of " ++ short context.base ++ "."
                           )
                  , Color.textColor
                  )
                ]

            else
                case SeqDict.get context.running model.commits of
                    Just commit ->
                        ( "Running "
                            ++ short commit.sha
                            ++ ": "
                            ++ commit.subject
                            ++ ", "
                            ++ timeText nowSeconds commit.time
                        , Color.textColor
                        )
                            :: List.filterMap
                                (\name ->
                                    List.filter (\head -> head.name == name) model.heads
                                        |> List.head
                                        |> Maybe.map
                                            (\head ->
                                                ( standing model.commits context.running head, Color.dimTextColor )
                                            )
                                )
                                [ "deployed", "main" ]

                    Nothing ->
                        [ ( "Running " ++ short context.running
                          , Color.textColor
                          )
                        , ( if not (lacksRunning context model) then
                                ""

                            else
                                "That commit isn't in the list. Refresh loads the newest commits, and \"Load older commits\", under the list, older ones."
                          , Color.dimTextColor
                          )
                        ]

        status : List ( String, Color )
        status =
            case model.error of
                Just error ->
                    [ ( error, Color.errorColor ) ]

                Nothing ->
                    if model.asked then
                        [ ( "Asked the host to check for a newer deployed build. If there is one, Elm OS switches to it."
                          , Color.dimTextColor
                          )
                        ]

                    else if List.isEmpty model.waiting then
                        []

                    else
                        [ ( "Loading from GitHub…", Color.dimTextColor ) ]

        checkoutStatus : List ( String, Color )
        checkoutStatus =
            case model.checkout of
                Just checkout ->
                    case checkout.error of
                        Just error ->
                            [ ( error, Color.errorColor ) ]

                        Nothing ->
                            [ ( "Fetching "
                                    ++ short checkout.sha
                                    ++ "'s modules for the Code app: "
                                    ++ String.fromInt (SeqDict.size checkout.files)
                                    ++ " of "
                                    ++ String.fromInt
                                        (SeqDict.size checkout.files
                                            + List.length checkout.todo
                                            + List.length checkout.waiting
                                        )
                              , Color.dimTextColor
                              )
                            ]

                Nothing ->
                    []
    in
    List.filter (\( text, _ ) -> text /= "") (running ++ status ++ checkoutStatus)


timeText : Maybe Int -> Int -> String
timeText nowSeconds then_ =
    case nowSeconds of
        Just now ->
            relativeTime now then_

        Nothing ->
            ""



-- VIEW


windowSizes : Nonempty Layout.Size
windowSizes =
    Nonempty Layout.FullScreen [ Layout.HalfScreen, Layout.QuarterScreen ]


view : Ui.LazyCache UiId -> Git.Types.Context -> Git.Types.Model -> Coord Units.UiPixels -> Ui.Element UiId
view lazyCache context model size =
    App.smallWindow2
        "Git"
        (body lazyCache context model)
        { width = Just (Coord.xRaw size), height = Just (Coord.yRaw size) }


small : Ui.Padding
small =
    Ui.padXY 6 3


body : Ui.LazyCache UiId -> Git.Types.Context -> Git.Types.Model -> Ui.TargetSize -> Ui.Element UiId
body lazyCache context model =
    let
        list : Ui.TargetSize -> Ui.Element UiId
        list =
            if SeqDict.isEmpty model.commits && List.isEmpty context.uncommitted && List.isEmpty context.stashes then
                Ui.text2 "No commits yet."

            else
                Ui.viewport2 (UiId.Git Git.Types.ListViewport) (graph context model)
    in
    Ui.columnFromTop
        8
        [ Ui.rowFromRight
            8
            ([ Ui.column2
                2
                (List.map
                    (\( text, color ) -> Ui.ellipsisText2 { color = color, font = App.sans } text)
                    (summary context model)
                )
             , Ui.button2 { id = UiId.Git Git.Types.PullButton, pad = small } (Ui.text2 "Pull latest")
             ]
                ++ (case model.selected of
                        Just sha ->
                            if sha == uncommittedSha then
                                []

                            else
                                case stashOf context sha of
                                    Just stash ->
                                        [ Ui.button2
                                            { id = UiId.Git (Git.Types.ApplyStashButton stash.id), pad = small }
                                            (Ui.text2 "Apply stash")
                                        , Ui.button2
                                            { id = UiId.Git (Git.Types.DropStashButton stash.id), pad = small }
                                            (Ui.text2 "Delete stash")
                                        ]

                                    Nothing ->
                                        if isStashSha sha then
                                            []

                                        else
                                            [ Ui.button2
                                                { id = UiId.Git (Git.Types.CheckoutButton sha), pad = small }
                                                (Ui.text2 "Go to this commit")
                                            ]

                        Nothing ->
                            []
                   )
                ++ [ Ui.button2 { id = UiId.Git Git.Types.RefreshButton, pad = small } (Ui.text2 "Refresh") ]
            )
        , case model.selected of
            Just sha ->
                -- The list and the selected commit share the height evenly.
                \target ->
                    Ui.columnFromTop
                        8
                        [ \listTarget ->
                            list { listTarget | height = Maybe.map (\height -> (height - 8) // 2) target.height }
                        , Ui.viewport2
                            (UiId.Git Git.Types.DetailViewport)
                            (\targetSize ->
                                Ui.lazy6
                                    lazyCache
                                    detailView
                                    context
                                    model.bases
                                    model.commits
                                    model.details
                                    sha
                                    targetSize
                            )
                        ]
                        target

            Nothing ->
                list
        ]


{-| The commits at the top of the list: uncommitted changes, as a commit nothing is on
top of.
-}
uncommittedSha : Git.CommitHash.CommitHash
uncommittedSha =
    Git.CommitHash.fromString "uncommitted"


{-| A stash of the Code app's, drawn as a commit on top of the one it was made on.
-}
stashSha : Code.StashId.StashId -> Git.CommitHash.CommitHash
stashSha id =
    Git.CommitHash.fromString ("stash-" ++ String.fromInt (Code.StashId.toInt id))


isStashSha : Git.CommitHash.CommitHash -> Bool
isStashSha sha =
    String.startsWith "stash-" (Git.CommitHash.toString sha)


stashOf : Git.Types.Context -> Git.CommitHash.CommitHash -> Maybe Code.Types.Stash
stashOf context sha =
    List.filter (\stash -> stashSha stash.id == sha) context.stashes |> List.head


graph : Git.Types.Context -> Git.Types.Model -> Ui.TargetSize -> Ui.Element UiId
graph context model target =
    let
        uncommitted : List Git.Types.Commit
        uncommitted =
            if List.isEmpty context.uncommitted then
                []

            else
                [ { sha = uncommittedSha
                  , parents =
                        if context.base /= Git.CommitHash.none then
                            [ context.base ]

                        else if context.running /= Git.CommitHash.none && context.running /= uncommittedSha then
                            [ context.running ]

                        else
                            []
                  , subject = "Uncommitted changes"
                  , description = String.join ", " (List.map Tuple.first context.uncommitted)
                  , author = ""
                  , time = 9999999999
                  }
                ]

        -- Each stash just above its commit (or at the top, when that isn't loaded).
        stashes : List Git.Types.Commit
        stashes =
            List.indexedMap
                (\i stash ->
                    { sha = stashSha stash.id
                    , parents =
                        if stash.commit == Git.CommitHash.none then
                            []

                        else
                            [ stash.commit ]
                    , subject = "Stash: " ++ stash.reason
                    , description = String.join ", " (SeqDict.keys stash.saved ++ stash.removed)
                    , author = ""
                    , time =
                        case SeqDict.get stash.commit model.commits of
                            Just commit ->
                                commit.time + 1

                            Nothing ->
                                9999999990 - i
                    }
                )
                context.stashes

        rows : List Git.Graph.Row
        rows =
            Git.Graph.layout (uncommitted ++ stashes ++ SeqDict.values model.commits)

        lanes : Int
        lanes =
            Git.Graph.laneCount rows

        nowSeconds : Maybe Int
        nowSeconds =
            Maybe.map (\now -> Time.posixToMillis now // 1000) context.now
    in
    Ui.column2 0
        (List.map (\row -> rowView context model nowSeconds lanes row) rows
            ++ (if List.isEmpty model.waiting && not (List.isEmpty (missingParents model.commits)) then
                    [ \_ ->
                        Ui.el { pad = Ui.padXY 4 6, style = Ui.NoBorderOrFill }
                            (Ui.button
                                { id = UiId.Git Git.Types.OlderButton, pad = small }
                                (Ui.text "Load older commits")
                            )
                    ]

                else
                    []
               )
        )
        target


rowHeight : Int
rowHeight =
    26


laneWidth : Int
laneWidth =
    16


refsWidth : Int
refsWidth =
    180


timeWidth : Int
timeWidth =
    120


rowView : Git.Types.Context -> Git.Types.Model -> Maybe Int -> Int -> Git.Graph.Row -> Ui.TargetSize -> Ui.Element UiId
rowView context model nowSeconds lanes row =
    let
        commit : Git.Types.Commit
        commit =
            row.commit

        isRunning : Bool
        isRunning =
            commit.sha == context.running

        textTop : Int
        textTop =
            (rowHeight - Quantity.unwrap (Sprite.lineHeight Sprite.Small)) // 2

        padded : Ui.Element UiId -> Ui.Element UiId
        padded =
            Ui.el { pad = { top = textTop, bottom = 0, left = 0, right = 0 }, style = Ui.NoBorderOrFill }
    in
    \rowTarget ->
        Ui.elWithId (UiId.Git (Git.Types.RowButton commit.sha))
            { pad = Ui.noPadding
            , style =
                if model.selected == Just commit.sha then
                    Ui.FillOnly Color.gitSelectedRowColor

                else if isRunning then
                    Ui.FillOnly Color.gitRunningRowColor

                else
                    Ui.NoBorderOrFill
            }
            (Ui.rowFromLeft 8
                [ \_ -> Ui.left (Units.ui refsWidth) (padded (tags context model row))
                , \_ -> graphCell lanes row
                , Ui.rowFromRight 8
                    [ \target -> Ui.fixed2 (padded (messageCell commit target)) target
                    , \_ ->
                        Ui.right { width = Units.ui timeWidth }
                            (padded
                                (Ui.colorText Color.dimTextColor
                                    (if commit.sha == uncommittedSha || isStashSha commit.sha then
                                        ""

                                     else
                                        timeText nowSeconds commit.time
                                    )
                                )
                            )
                    ]
                ]
                rowTarget
            )


{-| The branch names at a commit, and "running" and "uncommitted". The branch names are cut
short when they don't all fit in `refsWidth`, so the graph beside them stays in its column.
-}
tags : Git.Types.Context -> Git.Types.Model -> Git.Graph.Row -> Ui.Element UiId
tags context model row =
    let
        sha : Git.CommitHash.CommitHash
        sha =
            row.commit.sha

        laneColor : Color
        laneColor =
            Color.gitLaneColor row.lane

        tag : Color -> String -> Ui.Element UiId
        tag color name =
            Ui.el
                { pad = Ui.padXY 4 0
                , style = Ui.BorderAndFill { borderWidth = 1, borderColor = color, fillColor = Color.fillColor }
                }
                (Ui.colorText color name)

        gap : Int
        gap =
            3

        states : List (Ui.Element UiId)
        states =
            (if sha == context.running then
                [ tag Color.successColor "running" ]

             else
                []
            )
                ++ (if sha == uncommittedSha then
                        [ tag Color.errorColor "uncommitted" ]

                    else if isStashSha sha then
                        [ tag Color.dimTextColor "stash" ]

                    else
                        []
                   )

        branches : List String
        branches =
            List.filter (\head -> head.sha == sha) model.heads |> List.map .name

        -- What the names of the branches share: the rest of the column, besides the gaps
        -- and the tags' own borders and padding.
        left : Int
        left =
            refsWidth
                - List.sum (List.map (\state -> Coord.xRaw (Ui.size state) + gap) states)
                - List.length branches
                * (Coord.xRaw (Ui.size (tag laneColor "")) + gap)

        nameWidth : String -> Int
        nameWidth name =
            Coord.xRaw (Sprite.textSize Sprite.Small App.sans name)

        fitted : List String
        fitted =
            if List.sum (List.map nameWidth branches) <= left then
                branches

            else
                List.map
                    (Sprite.ellipsis Sprite.Small App.sans (Units.ui (max 0 left // max 1 (List.length branches))))
                    branches
    in
    Ui.row gap (List.map (tag laneColor) fitted ++ states)


{-| The subject, and the rest of the message dimmer after it, cut to fit.
-}
messageCell : Git.Types.Commit -> Ui.TargetSize -> Ui.Element UiId
messageCell commit target =
    let
        width : Int
        width =
            Maybe.withDefault 400 target.width

        subject : String
        subject =
            Sprite.ellipsis Sprite.Small App.sans (Units.ui width) commit.subject

        left : Int
        left =
            width - Coord.xRaw (Sprite.textSize Sprite.Small App.sans subject) - 10

        description : String
        description =
            if subject /= commit.subject || commit.description == "" || left < 40 then
                ""

            else
                -- One line can't show more than the first few hundred characters.
                Sprite.ellipsis
                    Sprite.Small
                    App.sans
                    (Units.ui left)
                    (String.left 300 commit.description |> String.words |> String.join " ")
    in
    Ui.customText
        Sprite.Small
        [ { text = subject, color = Color.textColor, font = App.sans, decorations = [], link = Nothing }
        , { text = "   " ++ description, color = Color.dimTextColor, font = App.sans, decorations = [], link = Nothing }
        ]


{-| This row's piece of the graph: lines through, into and out of the commit, and its dot.
-}
graphCell : Int -> Git.Graph.Row -> Ui.Element UiId
graphCell lanes row =
    let
        x : Int -> Float
        x n =
            toFloat (n * laneWidth + laneWidth // 2)

        height : Float
        height =
            toFloat rowHeight

        middle : Float
        middle =
            height / 2

        isUncommitted : Bool
        isUncommitted =
            row.commit.sha == uncommittedSha || isStashSha row.commit.sha

        dot : List (Sprite.Triangle Units.UiPixels)
        dot =
            Sprite.circle (Color.gitLaneColor row.lane) 1 ( x row.lane, middle ) 5
                ++ (if isUncommitted || List.length row.commit.parents > 1 then
                        -- A hole: nothing was committed, or this commit merges lines.
                        Sprite.circle Color.fillColor 1 ( x row.lane, middle ) 2.5

                    else
                        []
                   )
    in
    Ui.triangles
        { size = Coord.xy (lanes * laneWidth) rowHeight
        , triangles =
            List.concatMap
                (\through -> segment (Color.gitLaneColor through) ( x through, 0 ) ( x through, height ))
                row.through
                ++ List.concatMap
                    (\from -> segment (Color.gitLaneColor from) ( x from, 0 ) ( x row.lane, middle ))
                    row.incoming
                ++ List.concatMap
                    (\to -> segment (Color.gitLaneColor to) ( x row.lane, middle ) ( x to, height ))
                    row.outgoing
                ++ dot
        }


{-| A line two pixels thick, as two triangles.
-}
segment : Color -> ( Float, Float ) -> ( Float, Float ) -> List (Sprite.Triangle Units.UiPixels)
segment color ( startX, startY ) ( endX, endY ) =
    let
        dx : Float
        dx =
            endX - startX

        dy : Float
        dy =
            endY - startY

        length : Float
        length =
            sqrt (dx * dx + dy * dy)

        -- Half the thickness along the line's normal.
        nx : Float
        nx =
            -dy / length

        ny : Float
        ny =
            dx / length
    in
    if length == 0 then
        []

    else
        [ Sprite.triangle color ( startX + nx, startY + ny ) ( startX - nx, startY - ny ) ( endX - nx, endY - ny )
        , Sprite.triangle color ( startX + nx, startY + ny ) ( endX - nx, endY - ny ) ( endX + nx, endY + ny )
        ]


testFact : Git.Types.Model -> Json.Encode.Value
testFact model =
    Json.Encode.object
        [ ( "commits", Json.Encode.int (SeqDict.size model.commits) )
        , ( "heads"
          , Json.Encode.list
                (\head -> Json.Encode.string (head.name ++ " " ++ Git.CommitHash.toString head.sha))
                model.heads
          )
        , ( "loading", Json.Encode.bool (not (List.isEmpty model.waiting)) )
        , ( "error", Json.Encode.string (Maybe.withDefault "" model.error) )
        ]



-- WHAT A COMMIT CHANGED


detailView :
    Git.Types.Context
    -> SeqDict String (Maybe String)
    -> SeqDict Git.CommitHash.CommitHash Git.Types.Commit
    -> SeqDict Git.CommitHash.CommitHash Git.Types.Detail
    -> Git.CommitHash.CommitHash
    -> Ui.TargetSize
    -> Ui.Element UiId
detailView context bases commits details sha target =
    let
        heading : String -> Ui.TargetSize -> Ui.Element UiId
        heading text =
            Ui.ellipsisText2 { color = Color.textColor, font = App.sans } text
    in
    Ui.column2 2
        (case stashOf context sha of
            Just stash ->
                heading ("Stash: " ++ stash.reason)
                    :: DiffView.row
                        ( Color.dimTextColor
                        , "On "
                            ++ (if stash.commit == Git.CommitHash.none then
                                    "code that wasn't committed"

                                else
                                    "commit " ++ short stash.commit
                               )
                            ++ (if stash.baseKnown then
                                    ". Apply stash merges it into the Code app's modules as they are now."

                                else
                                    ". It's from before stashes, so its modules show whole: Apply stash first fetches the commit's, to merge only what it changed."
                               )
                        )
                    :: List.concatMap
                        (\( name, module_ ) ->
                            let
                                text : String
                                text =
                                    Code.Module.text module_
                            in
                            case SeqDict.get name stash.base |> Maybe.map Code.Module.text of
                                Just before ->
                                    DiffView.file name "modified" (String.join "\n" (Git.Diff.diff before text))

                                Nothing ->
                                    DiffView.file name "added" (String.join "\n" (Git.Diff.diff "" text))
                        )
                        (SeqDict.toList stash.saved)
                    ++ List.concatMap
                        (\name ->
                            DiffView.file
                                name
                                "removed"
                                (String.join
                                    "\n"
                                    (Git.Diff.diff
                                        (SeqDict.get name stash.base
                                            |> Maybe.map Code.Module.text
                                            |> Maybe.withDefault ""
                                        )
                                        ""
                                    )
                                )
                        )
                        stash.removed

            Nothing ->
                detailRows context bases commits details sha
        )
        target


detailRows :
    Git.Types.Context
    -> SeqDict String (Maybe String)
    -> SeqDict Git.CommitHash.CommitHash Git.Types.Commit
    -> SeqDict Git.CommitHash.CommitHash Git.Types.Detail
    -> Git.CommitHash.CommitHash
    -> List (Ui.TargetSize -> Ui.Element UiId)
detailRows context bases commits details sha =
    let
        heading : String -> Ui.TargetSize -> Ui.Element UiId
        heading text =
            Ui.ellipsisText2 { color = Color.textColor, font = App.sans } text
    in
    if sha == uncommittedSha then
        heading "Uncommitted changes"
            :: (if List.isEmpty context.uncommitted then
                    [ DiffView.row ( Color.dimTextColor, "Nothing is changed." ) ]

                else if context.base == Git.CommitHash.none then
                    [ DiffView.row
                        ( Color.errorColor
                        , "This build wasn't made from a commit, so there is nothing to compare with."
                        )
                    ]

                else
                    List.concatMap
                        (\( name, text ) ->
                            case SeqDict.get name bases of
                                Just (Just before) ->
                                    DiffView.file name "modified" (String.join "\n" (Git.Diff.diff before text))

                                Just Nothing ->
                                    DiffView.file name "added" (String.join "\n" (Git.Diff.diff "" text))

                                Nothing ->
                                    [ DiffView.fileHeading name "loading…" "" ]
                        )
                        context.uncommitted
               )

    else
        case ( SeqDict.get sha commits, SeqDict.get sha details ) of
            ( Just commit, Just (Git.Types.DetailFiles files) ) ->
                commitHeading context.now commit files
                    ++ (if List.isEmpty files then
                            [ DiffView.row ( Color.dimTextColor, "No file changed." ) ]

                        else
                            List.concatMap
                                (\change ->
                                    if change.patch == "" then
                                        [ DiffView.fileHeading change.filename change.status ""
                                        , DiffView.row
                                            ( Color.dimTextColor
                                            , "No changes to show (too big, or not text)."
                                            )
                                        ]

                                    else
                                        DiffView.file change.filename change.status change.patch
                                )
                                files
                       )

            ( _, Just (Git.Types.DetailFailed why) ) ->
                [ DiffView.row ( Color.errorColor, "Couldn't load the changes: " ++ why ) ]

            ( _, Just Git.Types.DetailLoading ) ->
                [ DiffView.row ( Color.dimTextColor, "Loading the changes…" ) ]

            ( _, Just (Git.Types.DetailFiles _) ) ->
                []

            ( _, Nothing ) ->
                []


{-| A commit's whole message, who made it and when, and how much it changes.
-}
commitHeading :
    Maybe Time.Posix
    -> Git.Types.Commit
    -> List Git.Types.FileChange
    -> List (Ui.TargetSize -> Ui.Element UiId)
commitHeading now commit files =
    let
        ( added, removed ) =
            List.foldl
                (\change ( addedSoFar, removedSoFar ) ->
                    let
                        ( a, r ) =
                            DiffView.changeCounts change.patch
                    in
                    ( addedSoFar + a, removedSoFar + r )
                )
                ( 0, 0 )
                files

        fileCount : Int
        fileCount =
            List.length files
    in
    Ui.customText2
        Sprite.Small
        [ { text = commit.subject
          , color = Color.textColor
          , font = Sprite.Sans Sprite.Bold
          , decorations = []
          , link = Nothing
          }
        ]
        :: Ui.customText2
            Sprite.Small
            (DiffView.plain Color.dimTextColor
                (String.join ", "
                    [ short commit.sha
                    , commit.author
                    , timeText (Maybe.map (\time -> Time.posixToMillis time // 1000) now) commit.time
                    , String.fromInt fileCount ++ " file" ++ plural fileCount ++ " changed  "
                    ]
                )
                :: DiffView.countSegments added removed
            )
        :: (if commit.description == "" then
                []

            else
                [ Ui.colorText2 Color.textColor ("\n" ++ commit.description ++ "\n") ]
           )
