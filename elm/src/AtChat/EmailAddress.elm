module AtChat.EmailAddress exposing (EmailAddress(..), fromString, toString)

{-| MartinSStewart/elm-email's `EmailAddress`, with the same structure, so the Wire3 bytes
match. `fromString` is written without elm/parser: it accepts what a person types as an
address and leaves the real check to at-chat's server.
-}


type EmailAddress
    = EmailAddress
        { localPart : String
        , tags : List String
        , domain : String
        , tld : List String
        }


fromString : String -> Maybe EmailAddress
fromString string =
    case String.split "@" (String.trim string) of
        [ local, host ] ->
            case ( String.split "+" local, String.split "." host ) of
                ( localPart :: tags, domain :: ((_ :: _) as tld) ) ->
                    if
                        List.any
                            (\part -> part == "" || String.contains " " part)
                            (localPart :: domain :: tld ++ tags)
                    then
                        Nothing

                    else
                        Just (EmailAddress { localPart = localPart, tags = tags, domain = domain, tld = tld })

                _ ->
                    Nothing

        _ ->
            Nothing


toString : EmailAddress -> String
toString (EmailAddress { localPart, tags, domain, tld }) =
    String.join ""
        [ localPart
        , case tags of
            [] ->
                ""

            _ ->
                "+" ++ String.join "+" tags
        , "@"
        , domain
        , "."
        , String.join "." tld
        ]
