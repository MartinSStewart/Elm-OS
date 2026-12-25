module GitTest exposing (suite)

import Expect
import Git
import Git.CommitHash
import Git.Graph
import Git.Types
import SeqDict exposing (SeqDict)
import Test exposing (Test)


hash : String -> Git.CommitHash.CommitHash
hash =
    Git.CommitHash.fromString


commit : String -> List String -> Int -> Git.Types.Commit
commit sha parents time =
    { sha = hash sha, parents = List.map hash parents, subject = sha, description = "", author = "", time = time }


rowOf : String -> List Git.Graph.Row -> Maybe Git.Graph.Row
rowOf sha rows =
    List.filter (\row -> row.commit.sha == hash sha) rows |> List.head


suite : Test
suite =
    Test.describe "Git"
        [ Test.test "a straight line stays in one lane"
            (\_ ->
                Git.Graph.layout [ commit "c" [ "b" ] 3, commit "a" [] 1, commit "b" [ "a" ] 2 ]
                    |> List.map (\row -> ( Git.CommitHash.toString row.commit.sha, row.lane ))
                    |> Expect.equal [ ( "c", 0 ), ( "b", 0 ), ( "a", 0 ) ]
            )
        , Test.test "a merge branches off, and the branch joins back at its parent"
            (\_ ->
                let
                    rows : List Git.Graph.Row
                    rows =
                        Git.Graph.layout
                            [ commit "m" [ "a2", "b1" ] 5
                            , commit "a2" [ "a1" ] 4
                            , commit "b1" [ "a1" ] 3
                            , commit "a1" [] 1
                            ]
                in
                Expect.equal
                    ( List.map (\row -> ( Git.CommitHash.toString row.commit.sha, row.lane )) rows
                    , Maybe.map (\row -> row.outgoing) (rowOf "m" rows)
                    , Maybe.map (\row -> row.outgoing) (rowOf "b1" rows)
                    )
                    ( [ ( "m", 0 ), ( "a2", 0 ), ( "b1", 1 ), ( "a1", 0 ) ]
                    , Just [ 0, 1 ]
                    , Just [ 0 ]
                    )
            )
        , Test.test "parents come after their children even when their times are newer"
            (\_ ->
                Git.Graph.order [ commit "a" [] 9, commit "b" [ "a" ] 1 ]
                    |> List.map (\ordered -> Git.CommitHash.toString ordered.sha)
                    |> Expect.equal [ "b", "a" ]
            )
        , Test.test "a commit listed twice is drawn once"
            (\_ ->
                Git.Graph.layout [ commit "a" [] 1, commit "a" [] 1 ]
                    |> List.length
                    |> Expect.equal 1
            )
        , Test.test "a parent that isn't known leaves its line running"
            (\_ ->
                Git.Graph.layout [ commit "a" [ "gone" ] 1 ]
                    |> List.map .outgoing
                    |> Expect.equal [ [ 0 ] ]
            )
        , Test.test "lanes counts the widest row"
            (\_ ->
                Git.Graph.layout [ commit "m" [ "a", "b" ] 3, commit "b" [] 2, commit "a" [] 1 ]
                    |> Git.Graph.laneCount
                    |> Expect.equal 2
            )
        , Test.test "parseTime reads GitHub's times"
            (\_ ->
                Expect.equal
                    [ Just 0, Just 1764165273 ]
                    [ Git.parseTime "1970-01-01T00:00:00Z", Git.parseTime "2025-11-26T13:54:33Z" ]
            )
        , Test.test "standing says how the running version compares with a branch, or that it can't tell"
            (\_ ->
                let
                    commits : SeqDict Git.CommitHash.CommitHash Git.Types.Commit
                    commits =
                        [ commit "new" [ "mid" ] 9
                        , commit "mid" [ "gone" ] 8
                        , commit "old" [ "older" ] 3
                        , commit "older" [] 1
                        , commit "side" [ "older" ] 4
                        ]
                            |> List.map (\c -> ( c.sha, c ))
                            |> SeqDict.fromList

                    standing : String -> String -> String
                    standing running head =
                        Git.standing commits (hash running) { name = "main", sha = hash head }
                in
                Expect.equal
                    [ "main: this is the newest"
                    , "main: 1 newer commit waiting"
                    , "main: older than this version"
                    , "main: older than this version, or on another line of commits (not enough commits are loaded to tell)"
                    , "main: newer than this version, or on another line of commits (not enough commits are loaded to tell)"
                    , "main: on another line of commits than this version"
                    ]
                    [ standing "new" "new"
                    , standing "mid" "new"
                    , standing "new" "mid"
                    , standing "new" "old"
                    , standing "old" "new"
                    , standing "side" "old"
                    ]
            )
        , Test.test "lacksRunning: only a list without the running commit, and only when that is a commit"
            (\_ ->
                let
                    lacks : List String -> Git.CommitHash.CommitHash -> Bool
                    lacks shas running =
                        let
                            git : Git.Types.Model
                            git =
                                Git.Types.init
                        in
                        Git.lacksRunning
                            { running = running
                            , base = Git.CommitHash.none
                            , uncommitted = []
                            , stashes = []
                            , now = Nothing
                            }
                            { git | commits = SeqDict.fromList (List.map (\sha -> ( hash sha, commit sha [] 1 )) shas) }
                in
                Expect.equal
                    [ True, False, False, False, False ]
                    [ lacks [ "old" ] (hash "new")
                    , lacks [ "old", "new" ] (hash "new")
                    , lacks [] (hash "new")
                    , lacks [ "old" ] Git.CommitHash.none
                    , lacks [ "old" ] Git.uncommittedSha
                    ]
            )
        , Test.test "relativeTime says how long ago"
            (\_ ->
                Expect.equal
                    [ "just now", "5 minutes ago", "1 hour ago", "2 days ago", "3 months ago" ]
                    [ Git.relativeTime 100 90
                    , Git.relativeTime 1000 700
                    , Git.relativeTime 4000 0
                    , Git.relativeTime (2 * 86400 + 5) 0
                    , Git.relativeTime (95 * 86400) 0
                    ]
            )
        ]
