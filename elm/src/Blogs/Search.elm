module Blogs.Search exposing (decodeMedium, decodeSubstack, mediumQuery, mediumUrl, substackUrl)

{-| Finding blogs by name: Substack's search of its writers, and Medium's of its
publications and writers. Neither is documented.
-}

import Bitwise
import Blogs.Address
import Blogs.Types
import Hex
import Json.Decode
import Json.Encode


{-| Substack's search of publications answers nothing without a signed in reader, so the
people are searched, and each one's publication is listed.
-}
substackUrl : String -> String
substackUrl query =
    "https://substack.com/api/v1/profile/search?page=0&query=" ++ encodePercent query


{-| For an address: every byte of the UTF-8 text but letters and digits as `%` and two
hex digits.
-}
encodePercent : String -> String
encodePercent string =
    String.toList string
        |> List.map
            (\char ->
                if Char.isAlphaNum char then
                    String.fromChar char

                else
                    utf8 (Char.toCode char)
                        |> List.map (\byte -> "%" ++ String.padLeft 2 '0' (String.toUpper (Hex.toString byte)))
                        |> String.concat
            )
        |> String.concat


utf8 : Int -> List Int
utf8 code =
    let
        continuation : Int -> Int
        continuation shift =
            Bitwise.or 0x80 (Bitwise.and 0x3F (Bitwise.shiftRightBy shift code))
    in
    if code < 0x80 then
        [ code ]

    else if code < 0x0800 then
        [ Bitwise.or 0xC0 (Bitwise.shiftRightBy 6 code), continuation 0 ]

    else if code < 0x00010000 then
        [ Bitwise.or 0xE0 (Bitwise.shiftRightBy 12 code), continuation 6, continuation 0 ]

    else
        [ Bitwise.or 0xF0 (Bitwise.shiftRightBy 18 code), continuation 12, continuation 6, continuation 0 ]


decodeSubstack : Json.Decode.Decoder (List Blogs.Types.Found)
decodeSubstack =
    Json.Decode.field "results" (Json.Decode.list decodeWriter)
        |> Json.Decode.map (\results -> List.filterMap identity results |> unique)


{-| A writer's own publication, unless they never posted anything.
-}
decodeWriter : Json.Decode.Decoder (Maybe Blogs.Types.Found)
decodeWriter =
    Json.Decode.map4
        (\name hasPosts subscribers publications ->
            case List.filterMap identity publications of
                publication :: _ ->
                    if hasPosts then
                        Just
                            { title = publication.title
                            , source = publication.source
                            , about = about [ name, subscribers, publication.about ]
                            }

                    else
                        Nothing

                [] ->
                    Nothing
        )
        (optional "name" Json.Decode.string "")
        (optional "hasPosts" Json.Decode.bool True)
        (optional "subscriberCountString" Json.Decode.string ""
            -- Given in place of the number, when the writer hides it.
            |> Json.Decode.map
                (\count ->
                    if count == "See subscribers" then
                        ""

                    else
                        count
                )
        )
        (optional "publicationUsers" (Json.Decode.list decodePublicationUser) [])


decodePublicationUser : Json.Decode.Decoder (Maybe Blogs.Types.Found)
decodePublicationUser =
    Json.Decode.map2
        (\isPrimary publication ->
            if isPrimary then
                Just publication

            else
                Nothing
        )
        (optional "is_primary" Json.Decode.bool False)
        (Json.Decode.field "publication" decodePublication)


decodePublication : Json.Decode.Decoder Blogs.Types.Found
decodePublication =
    Json.Decode.map5
        (\name subdomain customDomain isDomainOptional hero ->
            { title = name
            , source =
                if String.isEmpty customDomain || isDomainOptional then
                    Blogs.Types.Substack (subdomain ++ ".substack.com")

                else
                    case Blogs.Address.parse customDomain of
                        Just (Blogs.Address.OpenBlog source) ->
                            source

                        _ ->
                            Blogs.Types.Substack (subdomain ++ ".substack.com")
            , about = hero
            }
        )
        (Json.Decode.field "name" Json.Decode.string)
        (Json.Decode.field "subdomain" Json.Decode.string)
        (optional "custom_domain" Json.Decode.string "")
        (optional "custom_domain_optional" Json.Decode.bool False)
        (optional "hero_text" Json.Decode.string "")


mediumUrl : String
mediumUrl =
    "https://medium.com/_/graphql"


{-| The body of the request for the publications and writers matching what was typed.
-}
mediumQuery : String -> String
mediumQuery query =
    Json.Encode.encode 0
        (Json.Encode.object
            [ ( "query"
              , Json.Encode.string
                    "query($query: String!, $paging: SearchPagingOptions!) { search(query: $query) { collections(pagingOptions: $paging) { items { ... on Collection { name slug domain description } } } people(pagingOptions: $paging) { items { ... on User { name username bio } } } } }"
              )
            , ( "variables"
              , Json.Encode.object
                    [ ( "query", Json.Encode.string query )
                    , ( "paging"
                      , Json.Encode.object [ ( "limit", Json.Encode.int 10 ), ( "page", Json.Encode.int 0 ) ]
                      )
                    ]
              )
            ]
        )


{-| Publications first, then writers.
-}
decodeMedium : Json.Decode.Decoder (List Blogs.Types.Found)
decodeMedium =
    Json.Decode.at [ "data", "search" ]
        (Json.Decode.map2
            (\publications writers -> unique (List.filterMap identity (publications ++ writers)))
            (Json.Decode.at [ "collections", "items" ] (Json.Decode.list decodeCollection))
            (Json.Decode.at [ "people", "items" ] (Json.Decode.list decodeUser))
        )


decodeCollection : Json.Decode.Decoder (Maybe Blogs.Types.Found)
decodeCollection =
    Json.Decode.map4
        (\name slug domain description ->
            if String.isEmpty name || (String.isEmpty slug && String.isEmpty domain) then
                Nothing

            else
                Just
                    { title = name
                    , source =
                        Blogs.Types.Feed
                            (if String.isEmpty domain then
                                "https://medium.com/feed/" ++ slug

                             else
                                "https://" ++ domain ++ "/feed"
                            )
                    , about = about [ description ]
                    }
        )
        (optional "name" Json.Decode.string "")
        (optional "slug" Json.Decode.string "")
        (optional "domain" Json.Decode.string "")
        (optional "description" Json.Decode.string "")


decodeUser : Json.Decode.Decoder (Maybe Blogs.Types.Found)
decodeUser =
    Json.Decode.map3
        (\name username bio ->
            if String.isEmpty username then
                Nothing

            else
                Just
                    { title = name
                    , source = Blogs.Types.Feed ("https://medium.com/feed/@" ++ username)
                    , about = about [ "@" ++ username, bio ]
                    }
        )
        (optional "name" Json.Decode.string "")
        (optional "username" Json.Decode.string "")
        (optional "bio" Json.Decode.string "")


{-| A field that may be missing or null.
-}
optional : String -> Json.Decode.Decoder a -> a -> Json.Decode.Decoder a
optional field decoder fallback =
    Json.Decode.maybe (Json.Decode.field field decoder)
        |> Json.Decode.map (Maybe.withDefault fallback)


about : List String -> String
about parts =
    List.map (\part -> String.words part |> String.join " ") parts
        |> List.filter (\part -> not (String.isEmpty part))
        |> String.join ", "
        |> String.left 160


unique : List Blogs.Types.Found -> List Blogs.Types.Found
unique found =
    List.foldl
        (\blog kept ->
            if List.any (\other -> other.source == blog.source) kept then
                kept

            else
                blog :: kept
        )
        []
        found
        |> List.reverse
