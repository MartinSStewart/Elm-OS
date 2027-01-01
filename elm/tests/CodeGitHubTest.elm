module CodeGitHubTest exposing (suite)

import Bytes
import Bytes.Decode
import Bytes.Encode
import Code.GitHub
import Code.Types
import Effect
import Expect
import Git.CommitHash
import GithubApiKey
import Json.Decode
import LargeData
import SeqDict exposing (SeqDict)
import Test exposing (Test)


{-| A commit of the Code app's saved modules, step by step, with GitHub's answers made
up here: what each request asks for, and what happens after each answer.
-}
suite : Test
suite =
    Test.describe "Committing to GitHub"
        [ Test.test "the first request gets the commit to build on, with the token"
            (\_ ->
                case started of
                    Just ( _, request ) ->
                        Expect.equal
                            ( request.method
                            , request.url
                            , List.member ( "Authorization", "Bearer " ++ secret ) request.headers
                            )
                            ( "GET", api ++ "/git/commits/base1", True )

                    Nothing ->
                        Expect.fail "didn't start"
            )
        , Test.test "without a commit to build on, it doesn't start"
            (\_ ->
                Maybe.andThen
                    (\token ->
                        Code.GitHub.start
                            { token = token
                            , message = "m"
                            , base = Git.CommitHash.fromString ""
                            , branch = "dev"
                            , modules = modules
                            , removed = []
                            , files = []
                            }
                            git
                    )
                    (GithubApiKey.fromString secret)
                    |> Maybe.map Tuple.second
                    |> Expect.equal Nothing
            )
        , Test.test "the tree has the modules under elm/src, on the base's tree"
            (\_ ->
                case answers [ ok """{"sha":"base1","tree":{"sha":"tree1"}}""" ] of
                    ( _, Just request ) ->
                        Expect.equal ( request.method, request.url, bodyOf request )
                            ( "POST"
                            , api ++ "/git/trees"
                            , Just
                                """{"base_tree":"tree1","tree":[{"path":"elm/src/Code/Types.elm","mode":"100644","type":"blob","content":"module Code.Types\\n"}]}"""
                            )

                    _ ->
                        Expect.fail "no request"
            )
        , Test.test "files go first, as blobs in base64, and then in the tree beside the modules"
            (\_ ->
                let
                    withFile =
                        Maybe.andThen startWithFile (GithubApiKey.fromString secret)

                    startWithFile token =
                        Code.GitHub.start
                            { token = token
                            , message = "Change it"
                            , base = Git.CommitHash.fromString "base1"
                            , branch = "dev"
                            , modules = modules
                            , removed = [ "elm/assets/Drawings/sprite_b.json" ]
                            , files =
                                [ ( "elm/assets/Drawings/sprite_a.png"
                                  , LargeData.set (Bytes.Encode.encode (Bytes.Encode.string "Man"))
                                  )
                                ]
                            }
                            git

                    go answered =
                        Maybe.andThen
                            (\( waiting, _ ) ->
                                case Code.GitHub.respond waiting.requests (Ok answered) waiting of
                                    Code.GitHub.Next next request ->
                                        Just ( next, request )

                                    Code.GitHub.Finished _ ->
                                        Nothing
                            )

                    blob =
                        withFile |> go (ok baseAnswer)

                    tree =
                        blob |> go (ok """{"sha":"blob1"}""")
                in
                Expect.equal
                    ( Maybe.map (\( _, request ) -> ( request.url, bodyOf request )) blob
                    , Maybe.map (\( _, request ) -> ( request.url, bodyOf request )) tree
                    )
                    ( Just ( api ++ "/git/blobs", Just """{"content":"TWFu","encoding":"base64"}""" )
                    , Just
                        ( api ++ "/git/trees"
                        , Just
                            """{"base_tree":"tree1","tree":[{"path":"elm/src/Code/Types.elm","mode":"100644","type":"blob","content":"module Code.Types\\n"},{"path":"elm/assets/Drawings/sprite_b.json","mode":"100644","type":"blob","sha":null},{"path":"elm/assets/Drawings/sprite_a.png","mode":"100644","type":"blob","sha":"blob1"}]}"""
                        )
                    )
            )
        , Test.test "base64"
            (\_ ->
                Expect.equal
                    (List.map
                        (\text -> Code.GitHub.base64 (Bytes.Encode.encode (Bytes.Encode.string text)))
                        [ "Man", "Ma", "M", "", "hello world!!" ]
                    )
                    [ "TWFu", "TWE=", "TQ==", "", "aGVsbG8gd29ybGQhIQ==" ]
            )
        , Test.test "the commit is on top of the base, with the message"
            (\_ ->
                case answers [ ok baseAnswer, ok """{"sha":"tree2"}""" ] of
                    ( _, Just request ) ->
                        Expect.equal ( request.method, request.url, bodyOf request )
                            ( "POST"
                            , api ++ "/git/commits"
                            , Just """{"message":"Change it","tree":"tree2","parents":["base1"]}"""
                            )

                    _ ->
                        Expect.fail "no request"
            )
        , Test.test "the branch is moved on to the commit, never forced"
            (\_ ->
                case answers [ ok baseAnswer, ok """{"sha":"tree2"}""", ok """{"sha":"commit2"}""" ] of
                    ( _, Just request ) ->
                        Expect.equal ( request.method, request.url, bodyOf request )
                            ( "PATCH", api ++ "/git/refs/heads/dev", Just """{"sha":"commit2","force":false}""" )

                    _ ->
                        Expect.fail "no request"
            )
        , Test.test "once the branch is moved on, the commit is pushed"
            (\_ ->
                case answers [ ok baseAnswer, ok """{"sha":"tree2"}""", ok """{"sha":"commit2"}""", ok "{}" ] of
                    ( git2, Nothing ) ->
                        Expect.equal git2.status (Code.Types.GitPushed (Git.CommitHash.fromString "commit2") "dev")

                    _ ->
                        Expect.fail "another request"
            )
        , Test.test "if the branch moved on, a new branch gets the commit"
            (\_ ->
                case
                    answers
                        [ ok baseAnswer
                        , ok """{"sha":"tree2"}"""
                        , ok """{"sha":"commit2"}"""
                        , answer 422 """{"message":"Update is not a fast forward"}"""
                        ]
                of
                    ( _, Just request ) ->
                        Expect.equal ( request.method, request.url, bodyOf request )
                            ( "POST"
                            , api ++ "/git/refs"
                            , Just """{"ref":"refs/heads/elmos-edits-commit2","sha":"commit2"}"""
                            )

                    _ ->
                        Expect.fail "no request"
            )
        , Test.test "and further commits go to that branch"
            (\_ ->
                answers
                    [ ok baseAnswer
                    , ok """{"sha":"tree2"}"""
                    , ok """{"sha":"commit2"}"""
                    , answer 422 "{}"
                    , answer 201 "{}"
                    ]
                    |> Tuple.first
                    |> .status
                    |> Expect.equal (Code.Types.GitPushed (Git.CommitHash.fromString "commit2") "elmos-edits-commit2")
            )
        , Test.test "a refusal says why"
            (\_ ->
                answers [ answer 401 """{"message":"Bad credentials"}""" ]
                    |> Tuple.first
                    |> .status
                    |> Expect.equal
                        (Code.Types.GitFailed
                            "Getting the commit to build on"
                            "GitHub answered 401: Bad credentials (the token is wrong or has expired)"
                        )
            )
        , Test.test "an answer to an older request changes nothing"
            (\_ ->
                case started of
                    Just ( waiting, _ ) ->
                        case
                            Code.GitHub.respond
                                (waiting.requests - 1)
                                (Ok { status = 200, body = baseAnswer })
                                waiting
                        of
                            Code.GitHub.Finished after ->
                                Expect.equal after waiting

                            Code.GitHub.Next _ _ ->
                                Expect.fail "it went on"

                    Nothing ->
                        Expect.fail "didn't start"
            )
        ]


api : String
api =
    "https://api.github.com/repos/MartinSStewart/Elm-OS"


baseAnswer : String
baseAnswer =
    """{"sha":"base1","tree":{"sha":"tree1"}}"""


modules : SeqDict String String
modules =
    SeqDict.fromList [ ( "Code.Types", "module Code.Types\n" ) ]


{-| Five requests before.
-}
git : Code.Types.Git
git =
    { status = Code.Types.GitIdle, requests = 5 }


started : Maybe ( Code.Types.Git, Effect.HttpRequest )
started =
    Maybe.andThen
        (\token ->
            Code.GitHub.start
                { token = token
                , message = "Change it"
                , base = Git.CommitHash.fromString "base1"
                , branch = "dev"
                , modules = modules
                , removed = []
                , files = []
                }
                git
        )
        (GithubApiKey.fromString secret)


{-| A token as GitHub could have given it.
-}
secret : String
secret =
    "ghp_" ++ String.repeat 36 "s"


ok : String -> { status : Int, body : String }
ok =
    answer 200


answer : Int -> String -> { status : Int, body : String }
answer status body =
    { status = status, body = body }


{-| The state after these answers, one per request, and the request waiting for one.
-}
answers : List { status : Int, body : String } -> ( Code.Types.Git, Maybe Effect.HttpRequest )
answers list =
    case started of
        Just ( git2, request ) ->
            List.foldl
                (\response ( g, _ ) ->
                    case Code.GitHub.respond g.requests (Ok response) g of
                        Code.GitHub.Next g2 next ->
                            ( g2, Just next )

                        Code.GitHub.Finished g2 ->
                            ( g2, Nothing )
                )
                ( git2, Just request )
                list

        Nothing ->
            ( git, Nothing )


bodyOf : Effect.HttpRequest -> Maybe String
bodyOf request =
    Bytes.Decode.decode (Bytes.Decode.string (Bytes.width request.body)) request.body
        |> Maybe.andThen
            (\text -> Json.Decode.decodeString Json.Decode.value text |> Result.toMaybe |> Maybe.map (\_ -> text))
