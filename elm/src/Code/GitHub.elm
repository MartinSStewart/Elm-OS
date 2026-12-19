module Code.GitHub exposing
    ( Answer(..)
    , base64
    , containsCheck
    , containsCheckId
    , init
    , requestId
    , respond
    , start
    , startingPoint
    )

{-| Commits the Code app's saved modules to Elm OS's repository on GitHub and pushes
them, with GitHub's REST API (its "Git database" part), so no git is needed here:

1.  GET the commit to build on, for its tree;
2.  POST each file that isn't text (the pictures for elm/assets/Drawings) as a blob, base64;
3.  POST a tree: that tree with the modules' new text and the blobs in it;
4.  POST a commit of the new tree, on top of that commit;
5.  PATCH the branch to the new commit, as a fast-forward only. If the branch has moved
    on meanwhile, GitHub refuses, and
6.  POST a new branch, elmos-edits-<commit>, for the commit instead.

Each step is one request with the token in it; its answer gives the next.

-}

import BuildInfo
import Bytes exposing (Bytes)
import Bytes.Decode as BD
import Bytes.Encode as BE
import Code.Types exposing (Git, GitStatus(..), GitStep(..), GitWork)
import Duration
import Effect exposing (HttpRequest)
import Json.Decode as D
import Json.Encode as E
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)


{-| Elm OS's repository.
-}
repository : String
repository =
    "MartinSStewart/Elm-OS"


init : Git
init =
    { base = "", branch = "", from = "", pushed = SeqDict.empty, status = GitIdle, requests = 0 }


{-| The commit the next one goes on top of, and its branch: the last push's while Elm
OS runs a build of the same commit as then, otherwise the one this build was made from.
"" for the commit when there is none (the build was made from code that wasn't
committed).
-}
startingPoint : Git -> ( String, String )
startingPoint git =
    if git.base /= "" && git.from == BuildInfo.commit then
        ( git.base, git.branch )

    else
        ( BuildInfo.commit, BuildInfo.branch )


{-| The request id of the check whether `deployed` has got to `commit`.
-}
containsCheckId : String
containsCheckId =
    "codecheck"


{-| A request for how the `deployed` branch stands against `commit` (the compare API): its
"status" says "ahead" or "identical" when deployed has that commit.
-}
containsCheck : String -> String -> HttpRequest
containsCheck token commit =
    { id = containsCheckId
    , method = "GET"
    , url = "https://api.github.com/repos/" ++ repository ++ "/compare/" ++ commit ++ "...deployed"
    , headers =
        ( "Accept", "application/vnd.github+json" )
            :: (if token == "" then
                    []

                else
                    [ ( "Authorization", "Bearer " ++ token ) ]
               )
    , body = Effect.noBody
    , timeoutMs = Just (Duration.seconds 30)
    }


{-| The id of request number `n`, for Main's HttpRequestId.
-}
requestId : Int -> String
requestId n =
    "code_" ++ String.fromInt n


{-| Starts committing `modules` (names and texts) and `files` (paths and contents) with this
message and token: the first request. Nothing if there's no commit to start from.
-}
start : { token : String, message : String, modules : SeqDict String String, files : List ( String, LargeData Bytes ) } -> Git -> Maybe ( Git, HttpRequest )
start { token, message, modules, files } git =
    case startingPoint git of
        ( "", _ ) ->
            Nothing

        ( base, branch ) ->
            let
                work : GitWork
                work =
                    { request = git.requests + 1
                    , step = GettingBase
                    , token = token
                    , message = message
                    , base = base
                    , branch = branch
                    , modules = modules
                    , files = files
                    , blobs = []
                    }
            in
            Just
                ( { git | status = GitWorking work, requests = work.request }
                , request work "GET" ("/git/commits/" ++ base) Nothing
                )


{-| What happens after an answer.
-}
type Answer
    = Next Git HttpRequest
    | Finished Git


{-| GitHub's answer (status and body) to request number `n`. Answers to requests that
are no longer waited for change nothing.
-}
respond : Int -> Result String { status : Int, body : String } -> Git -> Answer
respond n result git =
    case git.status of
        GitWorking work ->
            if work.request /= n then
                Finished git

            else
                case result of
                    Ok response ->
                        answer work response git

                    Err error ->
                        Finished { git | status = GitFailed (stepName work.step) error }

        GitIdle ->
            Finished git

        GitPushed _ _ ->
            Finished git

        GitFailed _ _ ->
            Finished git


answer : GitWork -> { status : Int, body : String } -> Git -> Answer
answer work response git =
    let
        ok : Bool
        ok =
            response.status >= 200 && response.status < 300

        failed : String -> Answer
        failed why =
            Finished { git | status = GitFailed (stepName work.step) why }

        next : GitStep -> String -> String -> Maybe E.Value -> Answer
        next step method path body =
            let
                work2 : GitWork
                work2 =
                    { work | request = git.requests + 1, step = step }
            in
            Next { git | status = GitWorking work2, requests = work2.request } (request work2 method path body)

        sha : D.Decoder String
        sha =
            D.field "sha" D.string

        decoded : D.Decoder a -> (a -> Answer) -> Answer
        decoded decoder continue =
            if ok then
                case D.decodeString decoder response.body of
                    Ok value ->
                        continue value

                    Err error ->
                        failed ("GitHub's answer didn't make sense: " ++ D.errorToString error)

            else
                failed (httpFailure response)

        pushed : String -> String -> Answer
        pushed commit branch =
            Finished
                { git
                    | base = commit
                    , branch = branch
                    , from = BuildInfo.commit
                    , pushed = work.modules
                    , status = GitPushed commit branch
                }

        newBranch : String -> Answer
        newBranch commit =
            let
                name : String
                name =
                    "elmos-edits-" ++ String.left 12 commit
            in
            next
                (MakingBranch commit name)
                "POST"
                "/git/refs"
                (Just (E.object [ ( "ref", E.string ("refs/heads/" ++ name) ), ( "sha", E.string commit ) ]))

        -- The next file to send, or the tree once all are.
        sendNext : String -> List ( String, String ) -> Answer
        sendNext baseTree blobs =
            case List.drop (List.length blobs) work.files of
                ( path, file ) :: _ ->
                    let
                        sending : GitWork
                        sending =
                            { work | request = git.requests + 1, step = SendingFile { baseTree = baseTree, path = path }, blobs = blobs }
                    in
                    Next { git | status = GitWorking sending, requests = sending.request }
                        (request sending
                            "POST"
                            "/git/blobs"
                            (Just (E.object [ ( "content", E.string (base64 (LargeData.get file)) ), ( "encoding", E.string "base64" ) ]))
                        )

                [] ->
                    let
                        making : GitWork
                        making =
                            { work | request = git.requests + 1, step = MakingTree, blobs = blobs }
                    in
                    Next { git | status = GitWorking making, requests = making.request }
                        (request making
                            "POST"
                            "/git/trees"
                            (Just
                                (E.object
                                    [ ( "base_tree", E.string baseTree )
                                    , ( "tree"
                                      , E.list identity
                                            (List.map treeEntry (SeqDict.toList work.modules) ++ List.map blobEntry blobs)
                                      )
                                    ]
                                )
                            )
                        )
    in
    case work.step of
        GettingBase ->
            decoded (D.at [ "tree", "sha" ] D.string) (\tree -> sendNext tree [])

        SendingFile { baseTree, path } ->
            decoded sha (\blob -> sendNext baseTree (work.blobs ++ [ ( path, blob ) ]))

        MakingTree ->
            decoded sha
                (\tree ->
                    next MakingCommit
                        "POST"
                        "/git/commits"
                        (Just
                            (E.object
                                [ ( "message", E.string work.message )
                                , ( "tree", E.string tree )
                                , ( "parents", E.list E.string [ work.base ] )
                                ]
                            )
                        )
                )

        MakingCommit ->
            decoded sha
                (\commit ->
                    if work.branch == "" then
                        newBranch commit

                    else
                        next (Pushing commit)
                            "PATCH"
                            ("/git/refs/heads/" ++ work.branch)
                            (Just (E.object [ ( "sha", E.string commit ), ( "force", E.bool False ) ]))
                )

        Pushing commit ->
            if ok then
                pushed commit work.branch

            else if response.status == 422 || response.status == 409 then
                -- Not a fast-forward: someone pushed to the branch meanwhile.
                newBranch commit

            else
                failed (httpFailure response)

        MakingBranch commit name ->
            if ok then
                pushed commit name

            else
                failed (httpFailure response)


{-| A module in the new tree: its file under elm/src, with its text.
-}
treeEntry : ( String, String ) -> E.Value
treeEntry ( name, text ) =
    E.object
        [ ( "path", E.string ("elm/src/" ++ String.replace "." "/" name ++ ".elm") )
        , ( "mode", E.string "100644" )
        , ( "type", E.string "blob" )
        , ( "content", E.string text )
        ]


{-| A file in the new tree: a blob sent before.
-}
blobEntry : ( String, String ) -> E.Value
blobEntry ( path, blob ) =
    E.object
        [ ( "path", E.string path )
        , ( "mode", E.string "100644" )
        , ( "type", E.string "blob" )
        , ( "sha", E.string blob )
        ]


{-| The bytes in base64, which is how GitHub takes a blob that isn't text.
-}
base64 : Bytes -> String
base64 bytes =
    let
        digit : Int -> Char
        digit n =
            String.slice n (n + 1) "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
                |> String.toList
                |> List.head
                |> Maybe.withDefault '='

        group : List Int -> List Char
        group three =
            case three of
                [ a, b, c ] ->
                    let
                        n =
                            a * 65536 + b * 256 + c
                    in
                    [ digit (n // 262144), digit (modBy 64 (n // 4096)), digit (modBy 64 (n // 64)), digit (modBy 64 n) ]

                [ a, b ] ->
                    let
                        n =
                            a * 65536 + b * 256
                    in
                    [ digit (n // 262144), digit (modBy 64 (n // 4096)), digit (modBy 64 (n // 64)), '=' ]

                [ a ] ->
                    let
                        n =
                            a * 65536
                    in
                    [ digit (n // 262144), digit (modBy 64 (n // 4096)), '=', '=' ]

                _ ->
                    []

        groups : List Int -> List (List Char) -> List (List Char)
        groups left done =
            case left of
                a :: b :: c :: rest ->
                    groups rest (group [ a, b, c ] :: done)

                _ ->
                    List.reverse (group left :: done)
    in
    BD.decode
        (BD.loop ( Bytes.width bytes, [] )
            (\( n, out ) ->
                if n <= 0 then
                    BD.succeed (BD.Done (List.reverse out))

                else
                    BD.map (\byte -> BD.Loop ( n - 1, byte :: out )) BD.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []
        |> (\all -> groups all [])
        |> List.concat
        |> String.fromList


request : GitWork -> String -> String -> Maybe E.Value -> HttpRequest
request work method path body =
    { id = requestId work.request
    , method = method
    , url = "https://api.github.com/repos/" ++ repository ++ path
    , headers =
        [ ( "Authorization", "Bearer " ++ work.token )
        , ( "Accept", "application/vnd.github+json" )
        , ( "X-GitHub-Api-Version", "2022-11-28" )

        -- GitHub wants a User-Agent too: the host sends one ("ElmOS").
        ]
            ++ (case body of
                    Just _ ->
                        [ ( "Content-Type", "application/json" ) ]

                    Nothing ->
                        []
               )
    , body =
        case body of
            Just value ->
                BE.encode (BE.string (E.encode 0 value))

            Nothing ->
                Effect.noBody
    , timeoutMs = Just (Duration.seconds 30)
    }


{-| What GitHub said when it said no: its status and its message, if it gave one.
-}
httpFailure : { status : Int, body : String } -> String
httpFailure response =
    let
        message : String
        message =
            case D.decodeString (D.field "message" D.string) response.body of
                Ok text ->
                    text

                Err _ ->
                    String.left 300 response.body

        hint : String
        hint =
            case response.status of
                401 ->
                    " (the token is wrong or has expired)"

                403 ->
                    " (the token may not be allowed to write to " ++ repository ++ ")"

                404 ->
                    " (the token may not be allowed to see " ++ repository ++ ", or the commit isn't on GitHub)"

                _ ->
                    ""
    in
    "GitHub answered " ++ String.fromInt response.status ++ ": " ++ message ++ hint


stepName : GitStep -> String
stepName step =
    case step of
        GettingBase ->
            "Getting the commit to build on"

        SendingFile { path } ->
            "Sending " ++ path

        MakingTree ->
            "Sending the modules"

        MakingCommit ->
            "Making the commit"

        Pushing _ ->
            "Pushing"

        MakingBranch _ _ ->
            "Making a new branch"
