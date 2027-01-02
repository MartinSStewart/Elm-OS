module BlueskyTest exposing (tests)

import Bluesky.Api
import Bluesky.PostUri
import Expect
import Json.Decode
import Test exposing (Test)


author : String -> String
author handle =
    """{"did":"did:plc:abc","handle":\""""
        ++ handle
        ++ """","avatar":"https://cdn.bsky.app/img/avatar/plain/did:plc:abc/pic","labels":[]}"""


post : String -> String -> Int -> String
post uri text likes =
    "{\"uri\":\""
        ++ uri
        ++ "\",\"author\":"
        ++ author "a.bsky.social"
        ++ ",\"record\":{\"text\":\""
        ++ text
        ++ "\",\"createdAt\":\"2026-12-21T12:59:00.122Z\"},\"likeCount\":"
        ++ String.fromInt likes
        ++ "}"


tests : Test
tests =
    Test.describe "Bluesky"
        [ Test.test "A link's place is counted in UTF-8 bytes"
            (\_ ->
                -- "é " is 3 bytes and "🎉 " is 5.
                Bluesky.Api.facetSpans "é 🎉 see it now" [ { start = 8, end = 14, url = "https://example.com" } ]
                    |> Expect.equal
                        [ { text = "é 🎉 ", link = Nothing }
                        , { text = "see it", link = Just "https://example.com" }
                        , { text = " now", link = Nothing }
                        ]
            )
        , Test.test "What is typed in the box"
            (\_ ->
                List.map
                    Bluesky.Api.screenFromTyped
                    [ "@Alice", "bob.example.com", "did:plc:xyz", "bsky.app/profile/c.test/post/3k", "two words", "" ]
                    |> Expect.equal
                        [ Just (Bluesky.Api.ProfileScreen "alice.bsky.social")
                        , Just (Bluesky.Api.ProfileScreen "bob.example.com")
                        , Just (Bluesky.Api.ProfileScreen "did:plc:xyz")
                        , Just
                            (Bluesky.Api.ThreadScreen (Bluesky.PostUri.fromString "at://c.test/app.bsky.feed.post/3k"))
                        , Nothing
                        , Nothing
                        ]
            )
        , Test.test "Links elsewhere aren't the app's"
            (\_ ->
                Bluesky.Api.linkedScreen "https://example.com/profile/a"
                    |> Expect.equal Nothing
            )
        , Test.test "A feed, with avatars asked for small and as JPEG"
            (\_ ->
                Json.Decode.decodeString Bluesky.Api.decodeFeed
                    ("{\"feed\":[{\"post\":" ++ post "at://1" "hello" 3 ++ "}],\"cursor\":\"next\"}")
                    |> Result.map
                        (\page ->
                            ( page.cursor
                            , List.map
                                (\entry -> ( entry.post.date, entry.post.author.avatar, entry.post.likes ))
                                page.entries
                            )
                        )
                    |> Expect.equal
                        (Ok
                            ( Just "next"
                            , [ ( Just 1797857940
                                , Just "https://cdn.bsky.app/img/avatar_thumbnail/plain/did:plc:abc/pic@jpeg"
                                , 3
                                )
                              ]
                            )
                        )
            )
        , Test.test "A thread is a list: parents, the post, then replies with the most liked first"
            (\_ ->
                Json.Decode.decodeString Bluesky.Api.decodeThread
                    ("{\"thread\":{\"post\":"
                        ++ post "at://middle" "b" 0
                        ++ ",\"parent\":{\"post\":"
                        ++ post "at://top" "a" 0
                        ++ "},\"replies\":[{\"post\":"
                        ++ post "at://few" "c" 1
                        ++ "},{\"$type\":\"app.bsky.feed.defs#notFoundPost\",\"notFound\":true},{\"post\":"
                        ++ post "at://many" "d" 9
                        ++ ",\"replies\":[{\"post\":"
                        ++ post "at://deeper" "e" 0
                        ++ "}]}]}}"
                    )
                    |> Result.map (List.map (\entry -> ( Bluesky.PostUri.toString entry.post.uri, entry.depth )))
                    |> Expect.equal
                        (Ok
                            [ ( "at://top", 0 )
                            , ( "at://middle", 0 )
                            , ( "at://many", 1 )
                            , ( "at://deeper", 2 )
                            , ( "at://few", 1 )
                            ]
                        )
            )
        ]
