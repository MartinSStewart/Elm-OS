module AsciiCollab.EmailAddress exposing (fromString)

{-| Reads an email address the way MartinSStewart/elm-email's EmailAddress.fromString does
(ascii-collab's server gets it in parts), in lower case.
-}

import AsciiCollab.Types


fromString : String -> Maybe AsciiCollab.Types.EmailAddress
fromString text =
    case String.split "@" (String.toLower text) of
        [ beforeAt, afterAt ] ->
            case ( String.split "+" beforeAt, String.split "." afterAt ) of
                ( localPart :: tags, domain :: tld ) ->
                    if
                        (String.length beforeAt <= 64)
                            && List.all isLocalPart (localPart :: tags)
                            && not (String.isEmpty domain)
                            && String.all (\char -> Char.isAlphaNum char || char == '-') domain
                            && not (List.isEmpty tld)
                            && List.all isTld tld
                    then
                        Just (AsciiCollab.Types.EmailAddress { localPart = localPart, tags = tags, domain = domain, tld = tld })

                    else
                        Nothing

                _ ->
                    Nothing

        _ ->
            Nothing


{-| Unlike elm-email, not an empty one.
-}
isLocalPart : String -> Bool
isLocalPart part =
    not (String.isEmpty part)
        && (String.trim part == part)
        && not (String.startsWith "." part)
        && not (String.endsWith "." part)
        && not (String.contains ".." part)
        && String.all (\char -> char /= '\\' && char /= '"') part


isTld : String -> Bool
isTld part =
    String.length part >= 2 && String.all (\char -> Char.isAlpha char || char == '-') part
