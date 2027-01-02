module BlogsTest exposing (suite)

import Blogs
import Blogs.Address
import Blogs.PostId
import Blogs.Rss
import Blogs.Search
import Blogs.Substack
import Blogs.Types
import Bytes.Encode
import Effect
import Expect
import Json.Decode
import LargeData
import Test exposing (Test)


substack : String -> Blogs.Types.Source
substack =
    Blogs.Types.Substack


feed : String -> Blogs.Types.Source
feed =
    Blogs.Types.Feed


address : String -> Blogs.Address.Target -> Test
address typed expected =
    Test.test typed (\() -> Blogs.Address.parse typed |> Expect.equal (Just expected))


suite : Test
suite =
    Test.describe "Blogs"
        [ address "astralcodexten.com" (Blogs.Address.OpenBlog (substack "www.astralcodexten.com"))
        , address
            "https://www.astralcodexten.com/p/open-thread-465?utm=1"
            (Blogs.Address.OpenPost (substack "www.astralcodexten.com") "open-thread-465")
        , address "someone" (Blogs.Address.OpenBlog (substack "someone.substack.com"))
        , address "@ev" (Blogs.Address.OpenBlog (feed "https://medium.com/feed/@ev"))
        , address
            "medium.com/netflix-techblog"
            (Blogs.Address.OpenBlog (feed "https://medium.com/feed/netflix-techblog"))
        , address
            "medium.com/@ev/a-title-1a2b3c4d5e6f"
            (Blogs.Address.OpenPost (feed "https://medium.com/feed/@ev") "1a2b3c4d5e6f")
        , address
            "netflixtechblog.com/a-title-1a2b3c4d5e6f"
            (Blogs.Address.OpenPost (feed "https://netflixtechblog.com/feed") "1a2b3c4d5e6f")
        , address "blog.rust-lang.org/feed.xml" (Blogs.Address.OpenBlog (feed "https://blog.rust-lang.org/feed.xml"))
        , Test.test "an RSS feed"
            (\() ->
                Blogs.Rss.parse
                    """<rss><channel><title><![CDATA[Stories]]></title><item><title><![CDATA[One & two]]></title><link>https://medium.com/@a/one-1a2b3c4d5e6f?source=rss</link><guid isPermaLink="false">https://medium.com/p/1a2b3c4d5e6f</guid><dc:creator><![CDATA[A]]></dc:creator><pubDate>Thu, 17 Oct 2024 16:00:00 GMT</pubDate><content:encoded><![CDATA[<p>Hi</p>]]></content:encoded></item></channel></rss>"""
                    |> Maybe.map
                        (\parsed ->
                            ( parsed.title
                            , List.map
                                (\post -> ( post.title, Blogs.PostId.toString post.id, ( post.date, post.html ) ))
                                parsed.posts
                            )
                        )
                    |> Expect.equal
                        (Just ( "Stories", [ ( "One & two", "1a2b3c4d5e6f", ( "17 Oct 2024", "<p>Hi</p>" ) ) ] ))
            )
        , Test.test "Substack's comments, with replies and a deleted one"
            (\() ->
                Json.Decode.decodeString Blogs.Substack.decodeComments
                    """{"comments":[{"name":"A","date":"2026-12-21T02:54:45.884Z","body":"Hi","reaction_count":2,"children":[{"name":null,"body":null,"date":"2026-12-21T03:00:00.000Z","children":[]}]}]}"""
                    |> Result.map
                        (List.map
                            (\(Blogs.Types.Comment comment) -> ( comment.author, comment.date, comment.descendants ))
                        )
                    |> Expect.equal (Ok [ ( "A", "2026-12-21 02:54", 1 ) ])
            )
        , Test.test "searching Substack percent encodes what is typed"
            (\() ->
                Blogs.Search.substackUrl "caf\u{00E9} & tea"
                    |> Expect.equal "https://substack.com/api/v1/profile/search?page=0&query=caf%C3%A9%20%26%20tea"
            )
        , Test.test "Substack's search: each writer's own publication, but not of those who never posted"
            (\() ->
                Json.Decode.decodeString Blogs.Search.decodeSubstack
                    """{"results":[{"name":"Ann","hasPosts":true,"subscriberCountString":"10 subscribers","publicationUsers":[{"is_primary":false,"publication":{"name":"Other","subdomain":"other"}},{"is_primary":true,"publication":{"name":"Ann's","subdomain":"ann","custom_domain":"ann.example","custom_domain_optional":false,"hero_text":null}}]},{"name":"Bo","hasPosts":false,"publicationUsers":[{"is_primary":true,"publication":{"name":"Bo's","subdomain":"bo","custom_domain":null}}]},{"name":"Cy","publicationUsers":[]}],"more":true}"""
                    |> Expect.equal
                        (Ok [ { title = "Ann's", source = substack "www.ann.example", about = "Ann, 10 subscribers" } ])
            )
        , Test.test "Medium's search: publications, then writers"
            (\() ->
                Json.Decode.decodeString Blogs.Search.decodeMedium
                    """{"data":{"search":{"collections":{"items":[{"name":"Netflix TechBlog","slug":"netflix-techblog","domain":"netflixtechblog.com","description":"Learn"},{"name":"Plain","slug":"plain","domain":null}]},"people":{"items":[{"name":"Ev","username":"ev","bio":""}]}}}}"""
                    |> Result.map (List.map .source)
                    |> Expect.equal
                        (Ok
                            [ feed "https://netflixtechblog.com/feed"
                            , feed "https://medium.com/feed/plain"
                            , feed "https://medium.com/feed/@ev"
                            ]
                        )
            )
        , Test.test "a Medium post opened by its address: the feed, the post, then its responses" mediumPost
        ]


answer : String -> Result Effect.HttpError Effect.HttpResponse
answer body =
    Ok { status = 200, body = LargeData.set (Bytes.Encode.encode (Bytes.Encode.string body)) }


mediumPost : () -> Expect.Expectation
mediumPost () =
    let
        start : Blogs.Model
        start =
            Blogs.init

        loading : Blogs.Model
        loading =
            { start
                | page = Blogs.PostsPage
                , requestCount = 1
                , blog =
                    Just
                        { number = 1
                        , opened = 1
                        , source = feed "https://medium.com/feed/@a"
                        , title = ""
                        , posts = []
                        , nextCursor = Nothing
                        , state = Blogs.ListLoading
                        , wanted = Just "1a2b3c4d5e6f"
                        , fromSearch = False
                        }
            }

        ( opened, effects ) =
            Blogs.gotHttpRequest
                (Blogs.ListRequest 1)
                (answer
                    """<rss><channel><title>Stories by A</title><item><title>One</title><link>https://medium.com/@a/one-1a2b3c4d5e6f</link><guid>https://medium.com/p/1a2b3c4d5e6f</guid><content:encoded><![CDATA[<p>Hi</p>]]></content:encoded></item></channel></rss>"""
                )
                loading

        ( done, _ ) =
            Blogs.gotHttpRequest
                (Blogs.CommentsRequest 2)
                (answer
                    """{"data":{"post":{"threadedPostResponses":{"posts":[{"creator":{"name":"B"},"createdAt":1797930000000,"clapCount":3,"content":{"bodyModel":{"paragraphs":[{"text":"Nice"}]}}}]}}}}"""
                )
                opened
    in
    Expect.equal
        ( opened.page
        , List.length effects
        , Maybe.map
            (\post ->
                case post.comments of
                    Blogs.CommentsLoaded comments ->
                        List.map
                            (\(Blogs.Types.Comment comment) -> ( comment.author, comment.date, comment.likes ))
                            comments

                    Blogs.CommentsLoading ->
                        []

                    Blogs.CommentsUnavailable _ ->
                        []
            )
            done.post
        )
        ( Blogs.PostPage, 1, Just [ ( "B", "2026-12-22", 3 ) ] )
