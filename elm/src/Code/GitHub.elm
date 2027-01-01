module Code.GitHub exposing
    ( Answer(..)
    , base64
    , containsCheck
    , containsCheckId
    , init
    , requestId
    , respond
    , start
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

import Bytes exposing (Bytes)
import Bytes.Decode
import Bytes.Encode
import Code.Types
import Duration
import Effect
import Git.CommitHash
import GithubApiKey exposing (GithubApiKey)
import Json.Decode
import Json.Encode
import LargeData exposing (LargeData)
import SeqDict exposing (SeqDict)


{-| Elm OS's repository.
-}
repository : String
repository =
    "MartinSStewart/Elm-OS"


init : Code.Types.Git
init =
    { status = Code.Types.GitIdle, requests = 0 }


{-| The request id of the check whether `deployed` has got to `commit`.
-}
containsCheckId : String
containsCheckId =
    "codecheck"


{-| A request for how the `deployed` branch stands against `commit` (the compare API): its
"status" says "ahead" or "identical" when deployed has that commit.
-}
containsCheck : Maybe GithubApiKey -> Git.CommitHash.CommitHash -> Effect.HttpRequest
containsCheck token commit =
    { id = containsCheckId
    , method = "GET"
    , url =
        "https://api.github.com/repos/"
            ++ repository
            ++ "/compare/"
            ++ Git.CommitHash.toString commit
            ++ "...deployed"
    , headers =
        ( "Accept", "application/vnd.github+json" )
            :: (case token of
                    Nothing ->
                        []

                    Just key ->
                        [ authorization key ]
               )
    , body = Effect.noBody
    , timeoutMs = Just (Duration.seconds 30)
    , maxBytes = Nothing
    }


authorization : GithubApiKey -> ( String, String )
authorization key =
    ( "Authorization", "Bearer " ++ GithubApiKey.toString key )


{-| The id of request number `n`, for Main's HttpRequestId.
-}
requestId : Int -> String
requestId n =
    "code_" ++ String.fromInt n


{-| Starts committing `modules` (names and texts), removing `removed`, and `files` (paths and
contents) with this message and token, on top of the commit `base` on `branch`: the first
request. Nothing if there's no commit to start from.
-}
start :
    { token : GithubApiKey
    , message : String
    , base : Git.CommitHash.CommitHash
    , branch : String
    , modules : SeqDict String String
    , removed : List String
    , files : List ( String, LargeData Bytes )
    }
    -> Code.Types.Git
    -> Maybe ( Code.Types.Git, Effect.HttpRequest )
start { token, message, base, branch, modules, removed, files } git =
    if base == Git.CommitHash.none then
        Nothing

    else
        let
            work : Code.Types.GitWork
            work =
                { request = git.requests + 1
                , step = Code.Types.GettingBase
                , token = token
                , message = message
                , base = base
                , branch = branch
                , modules = modules
                , removed = removed
                , files = files
                , blobs = []
                }
        in
        Just
            ( { git | status = Code.Types.GitWorking work, requests = work.request }
            , request work "GET" ("/git/commits/" ++ Git.CommitHash.toString base) Nothing
            )


{-| What happens after an answer.
-}
type Answer
    = Next Code.Types.Git Effect.HttpRequest
    | Finished Code.Types.Git


{-| GitHub's answer (status and body) to request number `n`. Answers to requests that
are no longer waited for change nothing.
-}
respond : Int -> Result String { status : Int, body : String } -> Code.Types.Git -> Answer
respond n result git =
    case git.status of
        Code.Types.GitWorking work ->
            if work.request /= n then
                Finished git

            else
                case result of
                    Ok response ->
                        answer work response git

                    Err error ->
                        Finished { git | status = Code.Types.GitFailed (stepName work.step) error }

        Code.Types.GitIdle ->
            Finished git

        Code.Types.GitPushed _ _ ->
            Finished git

        Code.Types.GitFailed _ _ ->
            Finished git


answer : Code.Types.GitWork -> { status : Int, body : String } -> Code.Types.Git -> Answer
answer work response git =
    let
        ok : Bool
        ok =
            response.status >= 200 && response.status < 300

        failed : String -> Answer
        failed why =
            Finished { git | status = Code.Types.GitFailed (stepName work.step) why }

        next : Code.Types.GitStep -> String -> String -> Maybe Json.Encode.Value -> Answer
        next step method path body =
            let
                work2 : Code.Types.GitWork
                work2 =
                    { work | request = git.requests + 1, step = step }
            in
            Next
                { git | status = Code.Types.GitWorking work2, requests = work2.request }
                (request work2 method path body)

        sha : Json.Decode.Decoder String
        sha =
            Json.Decode.field "sha" Json.Decode.string

        decoded : Json.Decode.Decoder a -> (a -> Answer) -> Answer
        decoded decoder continue =
            if ok then
                case Json.Decode.decodeString decoder response.body of
                    Ok value ->
                        continue value

                    Err error ->
                        failed ("GitHub's answer didn't make sense: " ++ Json.Decode.errorToString error)

            else
                failed (httpFailure response)

        pushed : Git.CommitHash.CommitHash -> String -> Answer
        pushed commit branch =
            Finished { git | status = Code.Types.GitPushed commit branch }

        newBranch : Git.CommitHash.CommitHash -> Answer
        newBranch commit =
            let
                name : String
                name =
                    "elmos-edits-" ++ String.left 12 (Git.CommitHash.toString commit)
            in
            next
                (Code.Types.MakingBranch commit name)
                "POST"
                "/git/refs"
                (Just
                    (Json.Encode.object
                        [ ( "ref", Json.Encode.string ("refs/heads/" ++ name) )
                        , ( "sha", Json.Encode.string (Git.CommitHash.toString commit) )
                        ]
                    )
                )

        -- The next file to send, or the tree once all are.
        sendNext : String -> List ( String, String ) -> Answer
        sendNext baseTree blobs =
            case List.drop (List.length blobs) work.files of
                ( path, file ) :: _ ->
                    let
                        sending : Code.Types.GitWork
                        sending =
                            { work
                                | request = git.requests + 1
                                , step = Code.Types.SendingFile { baseTree = baseTree, path = path }
                                , blobs = blobs
                            }
                    in
                    Next { git | status = Code.Types.GitWorking sending, requests = sending.request }
                        (request sending
                            "POST"
                            "/git/blobs"
                            (Just
                                (Json.Encode.object
                                    [ ( "content", Json.Encode.string (base64 (LargeData.get file)) )
                                    , ( "encoding", Json.Encode.string "base64" )
                                    ]
                                )
                            )
                        )

                [] ->
                    let
                        making : Code.Types.GitWork
                        making =
                            { work | request = git.requests + 1, step = Code.Types.MakingTree, blobs = blobs }
                    in
                    Next { git | status = Code.Types.GitWorking making, requests = making.request }
                        (request making
                            "POST"
                            "/git/trees"
                            (Just
                                (Json.Encode.object
                                    [ ( "base_tree", Json.Encode.string baseTree )
                                    , ( "tree"
                                      , Json.Encode.list identity
                                            (List.map treeEntry (SeqDict.toList work.modules)
                                                ++ List.map removedEntry work.removed
                                                ++ List.map blobEntry blobs
                                            )
                                      )
                                    ]
                                )
                            )
                        )
    in
    case work.step of
        Code.Types.GettingBase ->
            decoded (Json.Decode.at [ "tree", "sha" ] Json.Decode.string) (\tree -> sendNext tree [])

        Code.Types.SendingFile { baseTree, path } ->
            decoded sha (\blob -> sendNext baseTree (work.blobs ++ [ ( path, blob ) ]))

        Code.Types.MakingTree ->
            decoded sha
                (\tree ->
                    next Code.Types.MakingCommit
                        "POST"
                        "/git/commits"
                        (Just
                            (Json.Encode.object
                                [ ( "message", Json.Encode.string work.message )
                                , ( "tree", Json.Encode.string tree )
                                , ( "parents"
                                  , Json.Encode.list Json.Encode.string [ Git.CommitHash.toString work.base ]
                                  )
                                ]
                            )
                        )
                )

        Code.Types.MakingCommit ->
            decoded (Json.Decode.map Git.CommitHash.fromString sha)
                (\commit ->
                    if work.branch == "" then
                        newBranch commit

                    else
                        next (Code.Types.Pushing commit)
                            "PATCH"
                            ("/git/refs/heads/" ++ work.branch)
                            (Just
                                (Json.Encode.object
                                    [ ( "sha", Json.Encode.string (Git.CommitHash.toString commit) )
                                    , ( "force", Json.Encode.bool False )
                                    ]
                                )
                            )
                )

        Code.Types.Pushing commit ->
            if ok then
                pushed commit work.branch

            else if response.status == 422 || response.status == 409 then
                -- Not a fast-forward: someone pushed to the branch meanwhile.
                newBranch commit

            else
                failed (httpFailure response)

        Code.Types.MakingBranch commit name ->
            if ok then
                pushed commit name

            else
                failed (httpFailure response)


{-| A module the new tree hasn't (its file under elm/src), or another file by its path: with
no blob, GitHub removes it.
-}
removedEntry : String -> Json.Encode.Value
removedEntry name =
    Json.Encode.object
        [ ( "path"
          , Json.Encode.string
                (if String.contains "/" name then
                    name

                 else
                    "elm/src/" ++ String.replace "." "/" name ++ ".elm"
                )
          )
        , ( "mode", Json.Encode.string "100644" )
        , ( "type", Json.Encode.string "blob" )
        , ( "sha", Json.Encode.null )
        ]


{-| A module in the new tree: its file under elm/src, with its text.
-}
treeEntry : ( String, String ) -> Json.Encode.Value
treeEntry ( name, text ) =
    Json.Encode.object
        [ ( "path", Json.Encode.string ("elm/src/" ++ String.replace "." "/" name ++ ".elm") )
        , ( "mode", Json.Encode.string "100644" )
        , ( "type", Json.Encode.string "blob" )
        , ( "content", Json.Encode.string text )
        ]


{-| A file in the new tree: a blob sent before.
-}
blobEntry : ( String, String ) -> Json.Encode.Value
blobEntry ( path, blob ) =
    Json.Encode.object
        [ ( "path", Json.Encode.string path )
        , ( "mode", Json.Encode.string "100644" )
        , ( "type", Json.Encode.string "blob" )
        , ( "sha", Json.Encode.string blob )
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
                    [ digit (n // 262144)
                    , digit (modBy 64 (n // 4096))
                    , digit (modBy 64 (n // 64))
                    , digit (modBy 64 n)
                    ]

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
    Bytes.Decode.decode
        (Bytes.Decode.loop ( Bytes.width bytes, [] )
            (\( n, out ) ->
                if n <= 0 then
                    Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse out))

                else
                    Bytes.Decode.map (\byte -> Bytes.Decode.Loop ( n - 1, byte :: out )) Bytes.Decode.unsignedInt8
            )
        )
        bytes
        |> Maybe.withDefault []
        |> (\all -> groups all [])
        |> List.concat
        |> String.fromList


request : Code.Types.GitWork -> String -> String -> Maybe Json.Encode.Value -> Effect.HttpRequest
request work method path body =
    { id = requestId work.request
    , method = method
    , url = "https://api.github.com/repos/" ++ repository ++ path
    , headers =
        [ authorization work.token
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
                Bytes.Encode.encode (Bytes.Encode.string (Json.Encode.encode 0 value))

            Nothing ->
                Effect.noBody
    , timeoutMs = Just (Duration.seconds 30)
    , maxBytes = Nothing
    }


{-| What GitHub said when it said no: its status and its message, if it gave one.
-}
httpFailure : { status : Int, body : String } -> String
httpFailure response =
    let
        message : String
        message =
            case Json.Decode.decodeString (Json.Decode.field "message" Json.Decode.string) response.body of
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


stepName : Code.Types.GitStep -> String
stepName step =
    case step of
        Code.Types.GettingBase ->
            "Getting the commit to build on"

        Code.Types.SendingFile { path } ->
            "Sending " ++ path

        Code.Types.MakingTree ->
            "Sending the modules"

        Code.Types.MakingCommit ->
            "Making the commit"

        Code.Types.Pushing _ ->
            "Pushing"

        Code.Types.MakingBranch _ _ ->
            "Making a new branch"
