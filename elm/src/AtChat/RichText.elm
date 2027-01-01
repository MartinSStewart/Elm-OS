module AtChat.RichText exposing
    ( Domain(..)
    , EscapedChar(..)
    , HasLeadingLineBreak(..)
    , HeadingLevel(..)
    , Language(..)
    , Modifiers(..)
    , RichText(..)
    , allEscapedChars
    , attachedFilePrefix
    , attachedFileSuffix
    , blockQuoteToString
    , bulletContinuation
    , bulletItemConcatMap
    , bulletRevNodes
    , charCodec
    , charToEscaped
    , closeModifier
    , codec
    , collectBlockQuoteLines
    , collectBulletLines
    , collectHeadingLine
    , dateAndTimeToString
    , escapedCharCodec
    , escapedCharToString
    , extractBlockQuote
    , extractBulletPoint
    , extractHeading
    , failedToDecryptMessageText
    , finalizeResult
    , findChar
    , findLineEnd
    , findSingleBacktick
    , findSubstring
    , flushText
    , fromNonemptyString
    , hasLeadingLineBreakCodec
    , headingLevelCodec
    , headingLevelToMarker
    , headingToString
    , hyperlinks
    , isMonthStart
    , languageCodec
    , mapBulletItem
    , mentionsUser
    , mentionsUserHelper
    , modifierToSymbol
    , nonemptyCodec
    , nonemptyStringCodec
    , normalTextFromNonempty
    , normalize
    , parseBlockQuoteContent
    , parseCodeBlockContent
    , parseCustomEmojiId
    , parseCustomEmojiIdHelper
    , parseFileId
    , parseHeadingContent
    , parseInner
    , parseLoop
    , parseMarkdownLink
    , parseStickerId
    , parseStickerIdHelper
    , parseUrlBody
    , protocolCodec
    , shrugEmoticon
    , skipDigits
    , skipNormalChars
    , skipUrlChars
    , starBulletMarker
    , stringAt
    , stringAtRange
    , timeInMinutesCodec
    , toString
    , toStringHelper
    , tryMatchChannel
    , tryMatchUser
    , tryParseMonth
    , tryParseTimestamp
    , urlCodec
    )

import AtChat.CustomEmoji as CustomEmoji
import AtChat.Effect.Time as Time
import AtChat.FileStatus as FileStatus exposing (FileId)
import AtChat.Id as Id exposing (ChannelMessageId, CustomEmojiId, Id, StickerId)
import AtChat.MyUi as MyUi
import AtChat.PersonName as PersonName exposing (PersonName)
import AtChat.Serialize as Serialize
import AtChat.Sticker as Sticker
import AtChat.TimeInMinutes as TimeInMinutes exposing (TimeInMinutes)
import AtChat.Url as Url exposing (Protocol(..), Url)
import Char
import Dict exposing (Dict)
import Nonempty exposing (Nonempty(..))
import NonemptyString exposing (NonemptyString(..))
import SeqDict exposing (SeqDict)
import SeqSet exposing (SeqSet)
import Set


type RichText userId channelId
    = UserMention userId
    | ChannelMention channelId (Maybe (Id ChannelMessageId))
    | NormalText Char String
    | Bold (Nonempty (RichText userId channelId))
    | Italic (Nonempty (RichText userId channelId))
    | Underline (Nonempty (RichText userId channelId))
    | Strikethrough (Nonempty (RichText userId channelId))
    | Spoiler (Nonempty (RichText userId channelId))
    | BlockQuote HasLeadingLineBreak (List (RichText userId channelId))
    | Heading HeadingLevel HasLeadingLineBreak (Nonempty (RichText userId channelId))
    | Hyperlink Url
    | MarkdownLink NonemptyString Url
    | InlineCode Char String
    | CodeBlock Language String
    | AttachedFile (Id FileId)
    | EscapedChar EscapedChar
    | Sticker (Id StickerId)
    | CustomEmoji (Id CustomEmojiId)
    | BulletPoint HasLeadingLineBreak (Nonempty (List (RichText userId channelId)))
    | Timestamp TimeInMinutes


type HasLeadingLineBreak
    = HasLeadingLineBreak
    | NoLeadingLineBreak


type HeadingLevel
    = H1
    | H2
    | H3
    | Small


type EscapedChar
    = EscapedSquareBracket
    | EscapedBackslash
    | EscapedBacktick
    | EscapedAtSymbol
    | EscapedBold
    | EscapedItalic
      -- We don't include EscapedUnderline because it has the same start character as EscapedItalic
    | EscapedStrikethrough
    | EscapedSpoilered


allEscapedChars : List EscapedChar
allEscapedChars =
    [ EscapedSquareBracket
    , EscapedBackslash
    , EscapedBacktick
    , EscapedAtSymbol
    , EscapedBold
    , EscapedItalic
    , EscapedStrikethrough
    , EscapedSpoilered
    ]


escapedCharToString : EscapedChar -> String
escapedCharToString escaped =
    case escaped of
        EscapedSquareBracket ->
            "["

        EscapedBackslash ->
            "\\"

        EscapedBacktick ->
            "`"

        EscapedAtSymbol ->
            "@"

        EscapedBold ->
            "*"

        EscapedItalic ->
            "_"

        EscapedStrikethrough ->
            "~"

        EscapedSpoilered ->
            "|"


type Language
    = Language NonemptyString
    | NoLanguage


normalTextFromNonempty : NonemptyString -> RichText userId channelId
normalTextFromNonempty text =
    NormalText (NonemptyString.head text) (NonemptyString.tail text)


hyperlinks : Nonempty (RichText userId channelId) -> List Url
hyperlinks nonempty =
    List.concatMap
        (\richText ->
            case richText of
                Hyperlink data ->
                    [ data ]

                MarkdownLink _ url ->
                    [ url ]

                UserMention _ ->
                    []

                ChannelMention _ _ ->
                    []

                NormalText _ _ ->
                    []

                Bold nonempty2 ->
                    hyperlinks nonempty2

                Italic nonempty2 ->
                    hyperlinks nonempty2

                Underline nonempty2 ->
                    hyperlinks nonempty2

                Strikethrough nonempty2 ->
                    hyperlinks nonempty2

                Spoiler nonempty2 ->
                    hyperlinks nonempty2

                BlockQuote _ list ->
                    Nonempty.fromList list |> Maybe.map hyperlinks |> Maybe.withDefault []

                Heading _ _ nonempty2 ->
                    hyperlinks nonempty2

                InlineCode _ _ ->
                    []

                CodeBlock _ _ ->
                    []

                AttachedFile _ ->
                    []

                EscapedChar _ ->
                    []

                Sticker _ ->
                    []

                CustomEmoji _ ->
                    []

                BulletPoint _ items ->
                    List.concatMap (bulletItemConcatMap hyperlinks) (Nonempty.toList items)

                Timestamp _ ->
                    []
        )
        (Nonempty.toList nonempty)


blockQuoteToString : HasLeadingLineBreak -> String -> String
blockQuoteToString hasLeadingLineBreak inner =
    (case hasLeadingLineBreak of
        NoLeadingLineBreak ->
            ""

        HasLeadingLineBreak ->
            "\n"
    )
        ++ (String.split "\n" inner
                |> List.map
                    (\line ->
                        if String.isEmpty line then
                            "> "

                        else
                            "> " ++ line
                    )
                |> String.join "\n"
           )


headingLevelToMarker : HeadingLevel -> String
headingLevelToMarker level =
    case level of
        H1 ->
            "# "

        H2 ->
            "## "

        H3 ->
            "### "

        Small ->
            "-# "


headingToString : HasLeadingLineBreak -> HeadingLevel -> String -> String
headingToString hasLeadingLineBreak level inner =
    (case hasLeadingLineBreak of
        NoLeadingLineBreak ->
            ""

        HasLeadingLineBreak ->
            "\n"
    )
        ++ headingLevelToMarker level
        ++ inner


toString :
    Time.Zone
    -> Bool
    -> SeqDict userId { a | name : PersonName }
    -> SeqDict ( channelId, Maybe (Id ChannelMessageId) ) { b | name : String }
    -> Nonempty (RichText userId channelId)
    -> String
toString timezone emojisForStickersAndAttachments users channels nonempty =
    toStringHelper
        timezone
        (\user -> PersonName.toString user.name)
        emojisForStickersAndAttachments
        users
        channels
        (Nonempty.toList nonempty)


toStringHelper :
    Time.Zone
    -> (a -> String)
    -> Bool
    -> SeqDict userId a
    -> SeqDict ( channelId, Maybe (Id ChannelMessageId) ) { b | name : String }
    -> List (RichText userId channelId)
    -> String
toStringHelper timezone userToString emojisForStickersAndAttachments users channels list =
    List.map
        (\richText ->
            case richText of
                NormalText char rest ->
                    String.cons char rest

                UserMention userId ->
                    case SeqDict.get userId users of
                        Just user ->
                            "@" ++ userToString user

                        Nothing ->
                            "@<missing>"

                ChannelMention channel maybeThread ->
                    case SeqDict.get ( channel, maybeThread ) channels of
                        Just { name } ->
                            "#" ++ name

                        Nothing ->
                            "#<missing>"

                Bold a ->
                    "*"
                        ++ toStringHelper
                            timezone
                            userToString
                            emojisForStickersAndAttachments
                            users
                            channels
                            (Nonempty.toList a)
                        ++ "*"

                Italic a ->
                    "_"
                        ++ toStringHelper
                            timezone
                            userToString
                            emojisForStickersAndAttachments
                            users
                            channels
                            (Nonempty.toList a)
                        ++ "_"

                Underline a ->
                    "__"
                        ++ toStringHelper
                            timezone
                            userToString
                            emojisForStickersAndAttachments
                            users
                            channels
                            (Nonempty.toList a)
                        ++ "__"

                Strikethrough a ->
                    "~~"
                        ++ toStringHelper
                            timezone
                            userToString
                            emojisForStickersAndAttachments
                            users
                            channels
                            (Nonempty.toList a)
                        ++ "~~"

                Spoiler a ->
                    "||"
                        ++ toStringHelper
                            timezone
                            userToString
                            emojisForStickersAndAttachments
                            users
                            channels
                            (Nonempty.toList a)
                        ++ "||"

                BlockQuote hasLeadingLineBreak a ->
                    blockQuoteToString
                        hasLeadingLineBreak
                        (toStringHelper timezone userToString emojisForStickersAndAttachments users channels a)

                Heading level hasLeadingLineBreak a ->
                    headingToString
                        hasLeadingLineBreak
                        level
                        (toStringHelper
                            timezone
                            userToString
                            emojisForStickersAndAttachments
                            users
                            channels
                            (Nonempty.toList a)
                        )

                Hyperlink data ->
                    Url.toString data

                MarkdownLink alias url ->
                    "[" ++ NonemptyString.toString alias ++ "](" ++ Url.toString url ++ ")"

                InlineCode char rest ->
                    "`" ++ String.cons char rest ++ "`"

                CodeBlock language string ->
                    "```"
                        ++ (case language of
                                Language unknown ->
                                    NonemptyString.toString unknown ++ "\n"

                                NoLanguage ->
                                    ""
                           )
                        ++ string
                        ++ "```"

                AttachedFile fileId ->
                    if emojisForStickersAndAttachments then
                        "🖼️"

                    else
                        attachedFilePrefix ++ Id.toString fileId ++ attachedFileSuffix

                EscapedChar char ->
                    "\\" ++ escapedCharToString char

                Sticker id ->
                    if emojisForStickersAndAttachments then
                        "🖼️"

                    else
                        Sticker.idToString id

                CustomEmoji id ->
                    CustomEmoji.idToString id

                BulletPoint hasLeadingLineBreak items ->
                    (case hasLeadingLineBreak of
                        NoLeadingLineBreak ->
                            ""

                        HasLeadingLineBreak ->
                            "\n"
                    )
                        ++ (Nonempty.toList items
                                |> List.map
                                    (\item ->
                                        "* "
                                            ++ toStringHelper
                                                timezone
                                                userToString
                                                emojisForStickersAndAttachments
                                                users
                                                channels
                                                item
                                    )
                                |> String.join "\n"
                           )

                Timestamp time ->
                    dateAndTimeToString timezone time
        )
        list
        |> String.concat


fromNonemptyString :
    Time.Zone
    -> SeqDict userId { a | name : PersonName }
    -> SeqDict ( channelId, Maybe (Id ChannelMessageId) ) { b | name : String }
    -> NonemptyString
    -> Nonempty (RichText userId channelId)
fromNonemptyString timezone users channels string =
    let
        source =
            NonemptyString.toString string

        ( startIndex, startRevNodes ) =
            case extractBlockQuote source 0 of
                Just ( content, endIndex ) ->
                    ( endIndex
                    , [ BlockQuote NoLeadingLineBreak (parseBlockQuoteContent timezone users channels content) ]
                    )

                Nothing ->
                    case extractHeading source 0 of
                        Just ( level, content, endIndex ) ->
                            ( endIndex
                            , [ Heading level NoLeadingLineBreak (parseHeadingContent timezone users channels content) ]
                            )

                        Nothing ->
                            case
                                extractBulletPoint
                                    starBulletMarker
                                    (parseBlockQuoteContent timezone users channels)
                                    source
                                    0
                            of
                                Just bullet ->
                                    ( bullet.endIndex
                                    , bulletRevNodes (BulletPoint NoLeadingLineBreak bullet.items) bullet.trailing []
                                    )

                                Nothing ->
                                    ( 0, [] )

        result =
            parseLoop timezone source startIndex users channels [] "" startRevNodes
    in
    case Nonempty.fromList result.nodes of
        Just nonempty ->
            normalize nonempty

        Nothing ->
            Nonempty (normalTextFromNonempty string) []


parseBlockQuoteContent :
    Time.Zone
    -> SeqDict userId { a | name : PersonName }
    -> SeqDict ( channelId, Maybe (Id ChannelMessageId) ) { b | name : String }
    -> String
    -> List (RichText userId channelId)
parseBlockQuoteContent timezone users channels content =
    case parseLoop timezone content 0 users channels [] "" [] |> .nodes |> Nonempty.fromList of
        Just nonempty ->
            normalize nonempty |> Nonempty.toList

        Nothing ->
            []


parseHeadingContent :
    Time.Zone
    -> SeqDict userId { a | name : PersonName }
    -> SeqDict ( channelId, Maybe (Id ChannelMessageId) ) { b | name : String }
    -> NonemptyString
    -> Nonempty (RichText userId channelId)
parseHeadingContent timezone users channels content =
    case
        parseLoop timezone (NonemptyString.toString content) 0 users channels [] "" []
            |> .nodes
            |> Nonempty.fromList
    of
        Just nonempty ->
            normalize nonempty

        Nothing ->
            Nonempty (NormalText (NonemptyString.head content) (NonemptyString.tail content)) []


extractBlockQuote : String -> Int -> Maybe ( String, Int )
extractBlockQuote source index =
    case stringAtRange index 2 source of
        Just "> " ->
            let
                ( endIndex, content ) =
                    collectBlockQuoteLines source (index + 2)
            in
            Just ( content, endIndex )

        _ ->
            Nothing


extractHeading : String -> Int -> Maybe ( HeadingLevel, NonemptyString, Int )
extractHeading source index =
    case stringAtRange index 4 source of
        Just "### " ->
            collectHeadingLine H3 source (index + 4)

        _ ->
            case stringAtRange index 3 source of
                Just "## " ->
                    collectHeadingLine H2 source (index + 3)

                Just "-# " ->
                    collectHeadingLine Small source (index + 3)

                _ ->
                    case stringAtRange index 2 source of
                        Just "# " ->
                            collectHeadingLine H1 source (index + 2)

                        _ ->
                            Nothing


collectHeadingLine : HeadingLevel -> String -> Int -> Maybe ( HeadingLevel, NonemptyString, Int )
collectHeadingLine level source contentStart =
    let
        lineEnd =
            findLineEnd source contentStart
    in
    case String.slice contentStart lineEnd source |> NonemptyString.fromString of
        Just nonempty ->
            Just ( level, nonempty, lineEnd )

        Nothing ->
            Nothing


collectBlockQuoteLines : String -> Int -> ( Int, String )
collectBlockQuoteLines source index =
    let
        lineEnd =
            findLineEnd source index

        line =
            String.slice index lineEnd source
    in
    case stringAtRange lineEnd 3 source of
        Just "\n> " ->
            let
                afterGt =
                    lineEnd + 3

                ( nextEnd, nextContent ) =
                    collectBlockQuoteLines source afterGt
            in
            ( nextEnd, line ++ "\n" ++ nextContent )

        _ ->
            ( lineEnd, line )


findLineEnd : String -> Int -> Int
findLineEnd source index =
    if index >= String.length source then
        index

    else if stringAt index source == Just "\n" then
        index

    else
        findLineEnd source (index + 1)


{-| Matches a bullet point marker ("\* ") at the given index, returning the marker length.
-}
starBulletMarker : String -> Int -> Maybe Int
starBulletMarker source index =
    if stringAtRange index 2 source == Just "* " then
        Just 2

    else
        Nothing


{-| Checks if the line that ended at `lineEnd` is followed by another bullet line ("\\n" then a marker).
Returns the separator text (e.g. "\\n\* ") and the index where the next line's content starts.
-}
bulletContinuation : (String -> Int -> Maybe Int) -> String -> Int -> Maybe ( String, Int )
bulletContinuation matchMarker source lineEnd =
    if stringAt lineEnd source == Just "\n" then
        case matchMarker source (lineEnd + 1) of
            Just markerLen ->
                Just ( String.slice lineEnd (lineEnd + 1 + markerLen) source, lineEnd + 1 + markerLen )

            Nothing ->
                Nothing

    else
        Nothing


collectBulletLines :
    (String -> Int -> Maybe Int)
    -> (String -> List (RichText userId channelId))
    -> String
    -> Int
    -> String
    -> { items : List (List (RichText userId channelId)), trailing : String, endIndex : Int }
collectBulletLines matchMarker parseContent source contentStart markerPrefix =
    let
        lineEnd =
            findLineEnd source contentStart

        nodes =
            parseContent (String.slice contentStart lineEnd source)
    in
    case bulletContinuation matchMarker source lineEnd of
        Just ( nextPrefix, nextContentStart ) ->
            let
                rest =
                    collectBulletLines matchMarker parseContent source nextContentStart nextPrefix
            in
            { items = nodes :: rest.items, trailing = rest.trailing, endIndex = rest.endIndex }

        Nothing ->
            if List.isEmpty nodes then
                -- An empty bullet item at the end of the list isn't treated as a bullet. Instead the
                -- marker (and the line break before it) is left as normal text.
                { items = [], trailing = markerPrefix, endIndex = lineEnd }

            else
                { items = [ nodes ], trailing = "", endIndex = lineEnd }


extractBulletPoint :
    (String -> Int -> Maybe Int)
    -> (String -> List (RichText userId channelId))
    -> String
    -> Int
    -> Maybe { items : Nonempty (List (RichText userId channelId)), trailing : String, endIndex : Int }
extractBulletPoint matchMarker parseContent source index =
    case matchMarker source index of
        Just markerLen ->
            let
                result =
                    collectBulletLines
                        matchMarker
                        parseContent
                        source
                        (index + markerLen)
                        (String.slice index (index + markerLen) source)
            in
            case Nonempty.fromList result.items of
                Just items ->
                    Just { items = items, trailing = result.trailing, endIndex = result.endIndex }

                Nothing ->
                    Nothing

        Nothing ->
            Nothing


{-| Prepends a bullet point node (and any leftover trailing text) to the reversed node list.
-}
bulletRevNodes :
    RichText userId channelId
    -> String
    -> List (RichText userId channelId)
    -> List (RichText userId channelId)
bulletRevNodes bulletNode trailing flushed =
    case NonemptyString.fromString trailing of
        Just t ->
            NormalText (NonemptyString.head t) (NonemptyString.tail t) :: bulletNode :: flushed

        Nothing ->
            bulletNode :: flushed


{-| Applies a function to the contents of a single bullet item, preserving empty items.
-}
mapBulletItem :
    (Nonempty (RichText userId channelId) -> Nonempty (RichText userId channelId))
    -> List (RichText userId channelId)
    -> List (RichText userId channelId)
mapBulletItem f item =
    case Nonempty.fromList item of
        Just nonempty ->
            f nonempty |> Nonempty.toList

        Nothing ->
            item


{-| Collects values from the contents of a single bullet item.
-}
bulletItemConcatMap : (Nonempty (RichText userId channelId) -> List a) -> List (RichText userId channelId) -> List a
bulletItemConcatMap f item =
    case Nonempty.fromList item of
        Just nonempty ->
            f nonempty

        Nothing ->
            []


normalize : Nonempty (RichText userId channelId) -> Nonempty (RichText userId channelId)
normalize nonempty =
    List.foldl
        (\richText nonempty2 ->
            case richText of
                NormalText char rest ->
                    case Nonempty.head nonempty2 of
                        NormalText previousChar previousRest ->
                            Nonempty.replaceHead
                                (NormalText previousChar (previousRest ++ String.cons char rest))
                                nonempty2

                        _ ->
                            Nonempty.cons richText nonempty2

                Italic a ->
                    Nonempty.cons (Italic (normalize a)) nonempty2

                Bold a ->
                    Nonempty.cons (Bold (normalize a)) nonempty2

                Underline a ->
                    Nonempty.cons (Underline (normalize a)) nonempty2

                UserMention _ ->
                    Nonempty.cons richText nonempty2

                ChannelMention _ _ ->
                    Nonempty.cons richText nonempty2

                Strikethrough a ->
                    Nonempty.cons (Strikethrough (normalize a)) nonempty2

                Spoiler a ->
                    Nonempty.cons (Spoiler (normalize a)) nonempty2

                BlockQuote hasLeadingLineBreak list ->
                    Nonempty.cons
                        (BlockQuote hasLeadingLineBreak
                            (case Nonempty.fromList list of
                                Just a ->
                                    normalize a |> Nonempty.toList

                                Nothing ->
                                    list
                            )
                        )
                        nonempty2

                Heading level hasLeadingLineBreak a ->
                    Nonempty.cons (Heading level hasLeadingLineBreak (normalize a)) nonempty2

                Hyperlink data ->
                    Nonempty.cons (Hyperlink data) nonempty2

                MarkdownLink alias url ->
                    Nonempty.cons (MarkdownLink alias url) nonempty2

                InlineCode char string ->
                    Nonempty.cons (InlineCode char string) nonempty2

                CodeBlock language string ->
                    Nonempty.cons (CodeBlock language string) nonempty2

                AttachedFile fileId ->
                    Nonempty.cons (AttachedFile fileId) nonempty2

                EscapedChar char ->
                    Nonempty.cons (EscapedChar char) nonempty2

                Sticker id ->
                    Nonempty.cons (Sticker id) nonempty2

                CustomEmoji id ->
                    Nonempty.cons (CustomEmoji id) nonempty2

                BulletPoint hasLeadingLineBreak items ->
                    Nonempty.cons
                        (BulletPoint hasLeadingLineBreak (Nonempty.map (mapBulletItem normalize) items))
                        nonempty2

                Timestamp time ->
                    Nonempty.cons (Timestamp time) nonempty2
        )
        (Nonempty
            (case Nonempty.head nonempty of
                Italic a ->
                    Italic (normalize a)

                UserMention id ->
                    UserMention id

                ChannelMention channel thread ->
                    ChannelMention channel thread

                NormalText char string ->
                    NormalText char string

                Bold a ->
                    Bold (normalize a)

                Underline a ->
                    Underline (normalize a)

                Strikethrough a ->
                    Strikethrough (normalize a)

                Spoiler a ->
                    Spoiler (normalize a)

                BlockQuote hasLeadingLineBreak list ->
                    BlockQuote
                        hasLeadingLineBreak
                        (case Nonempty.fromList list of
                            Just a ->
                                normalize a |> Nonempty.toList

                            Nothing ->
                                list
                        )

                Heading level hasLeadingLineBreak a ->
                    Heading level hasLeadingLineBreak (normalize a)

                Hyperlink data ->
                    Hyperlink data

                MarkdownLink alias url ->
                    MarkdownLink alias url

                InlineCode char string ->
                    InlineCode char string

                CodeBlock language string ->
                    CodeBlock language string

                AttachedFile fileId ->
                    AttachedFile fileId

                EscapedChar char ->
                    EscapedChar char

                Sticker id ->
                    Sticker id

                CustomEmoji id ->
                    CustomEmoji id

                BulletPoint hasLeadingLineBreak items ->
                    BulletPoint hasLeadingLineBreak (Nonempty.map (mapBulletItem normalize) items)

                Timestamp time ->
                    Timestamp time
            )
            []
        )
        (Nonempty.tail nonempty)
        |> Nonempty.reverse


type Modifiers
    = IsBold
    | IsItalic
    | IsUnderlined
    | IsStrikethrough
    | IsSpoilered


modifierToSymbol : Modifiers -> NonemptyString
modifierToSymbol modifier =
    case modifier of
        IsBold ->
            NonemptyString '*' ""

        IsItalic ->
            NonemptyString '_' ""

        IsUnderlined ->
            NonemptyString '_' "_"

        IsStrikethrough ->
            NonemptyString '~' "~"

        IsSpoilered ->
            NonemptyString '|' "|"


charToEscaped : Dict String EscapedChar
charToEscaped =
    List.map (\escaped -> ( escapedCharToString escaped, escaped )) allEscapedChars |> Dict.fromList


{-| Without a special case the parser reads the backslash as escaping the first underscore and
then the second underscore as the start of italics, so the shrug loses its arm. It's common
enough that it's worth parsing as escaped characters instead, so it always shows up exactly as
it was typed.
-}
shrugEmoticon : String
shrugEmoticon =
    "¯\\_(ツ)_/¯"


attachedFilePrefix : String
attachedFilePrefix =
    "[!"


attachedFileSuffix : String
attachedFileSuffix =
    "]"


flushText : String -> List (RichText userId channelId) -> List (RichText userId channelId)
flushText text revNodes =
    case String.uncons text of
        Just ( char, rest ) ->
            NormalText char rest :: revNodes

        Nothing ->
            revNodes


finalizeResult :
    (modifier -> NonemptyString)
    -> String
    -> List (RichText userId channelId)
    -> List modifier
    -> Int
    -> { nodes : List (RichText userId channelId), nextIndex : Int }
finalizeResult modifierToString accText revNodes modifiers index =
    let
        flushed =
            flushText accText revNodes

        finalNodes =
            List.reverse flushed
    in
    { nodes =
        case modifiers of
            head :: _ ->
                let
                    (NonemptyString char rest) =
                        modifierToString head
                in
                NormalText char rest :: finalNodes

            [] ->
                finalNodes
    , nextIndex = index
    }


closeModifier :
    Int
    -> String
    -> List (RichText userId channelId)
    -> (Nonempty (RichText userId channelId) -> RichText userId channelId)
    -> NonemptyString
    -> { nodes : List (RichText userId channelId), nextIndex : Int }
closeModifier afterSymbol accText revNodes container symbol =
    let
        flushed =
            flushText accText revNodes

        finalNodes =
            List.reverse flushed
    in
    case Nonempty.fromList finalNodes of
        Just nonempty ->
            { nodes = [ container nonempty ], nextIndex = afterSymbol }

        Nothing ->
            { nodes = [ NormalText (NonemptyString.head symbol) (NonemptyString.tail symbol) ]
            , nextIndex = afterSymbol
            }


parseInner :
    Time.Zone
    -> String
    -> Int
    -> SeqDict userId { a | name : PersonName }
    -> SeqDict ( channelId, Maybe (Id ChannelMessageId) ) { b | name : String }
    -> List Modifiers
    -> { nodes : List (RichText userId channelId), nextIndex : Int }
parseInner timezone source index users channels modifiers =
    parseLoop timezone source index users channels modifiers "" []


stringAt : Int -> String -> Maybe String
stringAt index text =
    if index < String.length text then
        String.slice index (index + 1) text |> Just

    else
        Nothing


stringAtRange : Int -> Int -> String -> Maybe String
stringAtRange index count text =
    if index + count <= String.length text && count >= 0 then
        String.slice index (index + count) text |> Just

    else
        Nothing


parseStickerId : Int -> String -> ( Int, Maybe (Id StickerId) )
parseStickerId index source =
    case stringAt index source of
        Just char ->
            case char of
                "\u{200B}" ->
                    if stringAtRange (index + 1) 2 source == Just "\n\n" then
                        ( index + 3, Just (Id.fromInt 0) )

                    else
                        ( index + 1, Nothing )

                "\u{200C}" ->
                    parseStickerIdHelper 1 (index + 1) source

                "\u{200D}" ->
                    parseStickerIdHelper 2 (index + 1) source

                "\u{2060}" ->
                    parseStickerIdHelper 3 (index + 1) source

                _ ->
                    ( index, Nothing )

        Nothing ->
            ( index, Nothing )


parseStickerIdHelper : Int -> Int -> String -> ( Int, Maybe (Id StickerId) )
parseStickerIdHelper id index source =
    case stringAt index source of
        Just char ->
            case char of
                "\u{200B}" ->
                    parseStickerIdHelper (4 * id) (index + 1) source

                "\u{200C}" ->
                    parseStickerIdHelper (1 + 4 * id) (index + 1) source

                "\u{200D}" ->
                    parseStickerIdHelper (2 + 4 * id) (index + 1) source

                "\u{2060}" ->
                    parseStickerIdHelper (3 + 4 * id) (index + 1) source

                "\n" ->
                    case ( stringAt (index + 1) source, id <= 9007199254740991 ) of
                        ( Just "\n", True ) ->
                            ( index + 2, Just (Id.fromInt id) )

                        _ ->
                            ( index + 1, Nothing )

                _ ->
                    ( index, Nothing )

        Nothing ->
            ( index, Nothing )


parseCustomEmojiId : Int -> String -> ( Int, Maybe (Id CustomEmojiId) )
parseCustomEmojiId index source =
    case stringAt index source of
        Just char ->
            case char of
                "\u{200B}" ->
                    if stringAt (index + 1) source == Just "\u{FEFF}" then
                        ( index + 2, Just (Id.fromInt 0) )

                    else
                        ( index + 1, Nothing )

                "\u{200C}" ->
                    parseCustomEmojiIdHelper 1 (index + 1) source

                "\u{200D}" ->
                    parseCustomEmojiIdHelper 2 (index + 1) source

                "\u{2060}" ->
                    parseCustomEmojiIdHelper 3 (index + 1) source

                _ ->
                    ( index, Nothing )

        Nothing ->
            ( index, Nothing )


parseCustomEmojiIdHelper : Int -> Int -> String -> ( Int, Maybe (Id CustomEmojiId) )
parseCustomEmojiIdHelper id index source =
    case stringAt index source of
        Just char ->
            case char of
                "\u{200B}" ->
                    parseCustomEmojiIdHelper (4 * id) (index + 1) source

                "\u{200C}" ->
                    parseCustomEmojiIdHelper (1 + 4 * id) (index + 1) source

                "\u{200D}" ->
                    parseCustomEmojiIdHelper (2 + 4 * id) (index + 1) source

                "\u{2060}" ->
                    parseCustomEmojiIdHelper (3 + 4 * id) (index + 1) source

                "\u{FEFF}" ->
                    ( index + 1, Just (Id.fromInt id) )

                _ ->
                    ( index, Nothing )

        Nothing ->
            ( index, Nothing )


parseLoop :
    Time.Zone
    -> String
    -> Int
    -> SeqDict userId { a | name : PersonName }
    -> SeqDict ( channelId, Maybe (Id ChannelMessageId) ) { b | name : String }
    -> List Modifiers
    -> String
    -> List (RichText userId channelId)
    -> { nodes : List (RichText userId channelId), nextIndex : Int }
parseLoop timezone source index users channels modifiers accText revNodes =
    if index >= String.length source then
        finalizeResult modifierToSymbol accText revNodes modifiers index

    else
        case String.slice index (index + 1) source of
            "❓" ->
                case parseCustomEmojiId (index + 1) source of
                    ( index2, Just customEmojiId ) ->
                        parseLoop
                            timezone
                            source
                            index2
                            users
                            channels
                            modifiers
                            ""
                            (CustomEmoji customEmojiId :: flushText accText revNodes)

                    ( _, Nothing ) ->
                        parseLoop timezone source (index + 1) users channels modifiers (accText ++ "❓") revNodes

            "\n" ->
                if List.isEmpty modifiers then
                    case extractBlockQuote source (index + 1) of
                        Just ( content, endIndex ) ->
                            parseLoop timezone
                                source
                                endIndex
                                users
                                channels
                                modifiers
                                ""
                                (BlockQuote
                                    HasLeadingLineBreak
                                    (parseBlockQuoteContent timezone users channels content)
                                    :: flushText accText revNodes
                                )

                        Nothing ->
                            case extractHeading source (index + 1) of
                                Just ( level, content, endIndex ) ->
                                    parseLoop timezone
                                        source
                                        endIndex
                                        users
                                        channels
                                        modifiers
                                        ""
                                        (Heading
                                            level
                                            HasLeadingLineBreak
                                            (parseHeadingContent timezone users channels content)
                                            :: flushText accText revNodes
                                        )

                                Nothing ->
                                    case
                                        extractBulletPoint
                                            starBulletMarker
                                            (parseBlockQuoteContent timezone users channels)
                                            source
                                            (index + 1)
                                    of
                                        Just bullet ->
                                            parseLoop timezone
                                                source
                                                bullet.endIndex
                                                users
                                                channels
                                                modifiers
                                                ""
                                                (bulletRevNodes
                                                    (BulletPoint HasLeadingLineBreak bullet.items)
                                                    bullet.trailing
                                                    (flushText accText revNodes)
                                                )

                                        Nothing ->
                                            case parseStickerId (index + 1) source of
                                                ( index2, Just stickerId ) ->
                                                    parseLoop
                                                        timezone
                                                        source
                                                        index2
                                                        users
                                                        channels
                                                        modifiers
                                                        ""
                                                        (Sticker stickerId :: flushText accText revNodes)

                                                ( _, Nothing ) ->
                                                    parseLoop
                                                        timezone
                                                        source
                                                        (index + 1)
                                                        users
                                                        channels
                                                        modifiers
                                                        (accText ++ "\n")
                                                        revNodes

                else
                    -- A line break doesn't close an open modifier, so `*bold\nstill bold*` stays bold
                    -- all the way through and a code block can be spoilered. The constructs above
                    -- that start a line are skipped while a modifier is open though, since a heading
                    -- or bullet point nested inside bold text isn't something anyone means to write.
                    parseLoop timezone source (index + 1) users channels modifiers (accText ++ "\n") revNodes

            "¯" ->
                if String.slice index (index + String.length shrugEmoticon) source == shrugEmoticon then
                    parseLoop timezone
                        source
                        (index + String.length shrugEmoticon)
                        users
                        channels
                        modifiers
                        ""
                        (NormalText '¯' "\\_(ツ)_/¯" :: flushText accText revNodes)

                else
                    parseLoop timezone source (index + 1) users channels modifiers (accText ++ "¯") revNodes

            "\\" ->
                let
                    afterBackslash =
                        index + 1
                in
                case stringAt afterBackslash source of
                    Just nextChar ->
                        case Dict.get nextChar charToEscaped of
                            Just escaped ->
                                parseLoop
                                    timezone
                                    source
                                    (afterBackslash + 1)
                                    users
                                    channels
                                    modifiers
                                    ""
                                    (EscapedChar escaped :: flushText accText revNodes)

                            Nothing ->
                                -- The backslash isn't escaping anything, so only it is taken and
                                -- what follows goes back through the loop to be read the way it
                                -- would have been without it. Taking that character too meant
                                -- `\http://a.com` never reached the code that spots an address,
                                -- so a backslash in front of one quietly stopped it being a link.
                                parseLoop
                                    timezone
                                    source
                                    afterBackslash
                                    users
                                    channels
                                    modifiers
                                    (accText ++ "\\")
                                    revNodes

                    Nothing ->
                        parseLoop timezone source afterBackslash users channels modifiers (accText ++ "\\") revNodes

            "@" ->
                let
                    afterAt =
                        index + 1

                    remaining =
                        String.slice afterAt (String.length source) source
                in
                case tryMatchUser users remaining of
                    Just ( userId, matchLen ) ->
                        parseLoop
                            timezone
                            source
                            (afterAt + matchLen)
                            users
                            channels
                            modifiers
                            ""
                            (UserMention userId :: flushText accText revNodes)

                    Nothing ->
                        parseLoop timezone source afterAt users channels modifiers (accText ++ "@") revNodes

            "#" ->
                let
                    afterHash =
                        index + 1
                in
                case tryMatchChannel channels (String.slice afterHash (String.length source) source) of
                    Just ( ( channel, maybeThread ), matchLen ) ->
                        parseLoop
                            timezone
                            source
                            (afterHash + matchLen)
                            users
                            channels
                            modifiers
                            ""
                            (ChannelMention channel maybeThread :: flushText accText revNodes)

                    Nothing ->
                        parseLoop timezone source afterHash users channels modifiers (accText ++ "#") revNodes

            "*" ->
                let
                    afterSymbol =
                        index + 1
                in
                if List.head modifiers == Just IsBold then
                    closeModifier afterSymbol accText revNodes Bold (modifierToSymbol IsBold)

                else if List.member IsBold modifiers then
                    finalizeResult modifierToSymbol accText revNodes modifiers index

                else
                    let
                        nextChar =
                            String.slice afterSymbol (afterSymbol + 1) source
                    in
                    if nextChar == "*" || nextChar == " " then
                        parseLoop timezone source afterSymbol users channels modifiers (accText ++ "*") revNodes

                    else
                        let
                            flushed =
                                flushText accText revNodes

                            inner =
                                parseInner timezone source afterSymbol users channels (IsBold :: modifiers)

                            newRevNodes =
                                List.foldl (\node acc -> node :: acc) flushed inner.nodes
                        in
                        parseLoop timezone source inner.nextIndex users channels modifiers "" newRevNodes

            "_" ->
                if String.slice index (index + 4) source == "____" then
                    parseLoop timezone source (index + 4) users channels modifiers (accText ++ "____") revNodes

                else if String.slice index (index + 2) source == "__" then
                    let
                        afterSymbol =
                            index + 2
                    in
                    if List.head modifiers == Just IsUnderlined then
                        closeModifier afterSymbol accText revNodes Underline (modifierToSymbol IsUnderlined)

                    else if List.member IsUnderlined modifiers then
                        finalizeResult modifierToSymbol accText revNodes modifiers index

                    else
                        let
                            flushed =
                                flushText accText revNodes

                            inner =
                                parseInner timezone source afterSymbol users channels (IsUnderlined :: modifiers)

                            newRevNodes =
                                List.foldl (\node acc -> node :: acc) flushed inner.nodes
                        in
                        parseLoop timezone source inner.nextIndex users channels modifiers "" newRevNodes

                else
                    let
                        afterSymbol =
                            index + 1
                    in
                    if List.head modifiers == Just IsItalic then
                        closeModifier afterSymbol accText revNodes Italic (modifierToSymbol IsItalic)

                    else if List.member IsItalic modifiers then
                        finalizeResult modifierToSymbol accText revNodes modifiers index

                    else
                        let
                            flushed =
                                flushText accText revNodes

                            inner =
                                parseInner timezone source afterSymbol users channels (IsItalic :: modifiers)

                            newRevNodes =
                                List.foldl (\node acc -> node :: acc) flushed inner.nodes
                        in
                        parseLoop timezone source inner.nextIndex users channels modifiers "" newRevNodes

            "~" ->
                if (List.head modifiers /= Just IsStrikethrough) && String.slice index (index + 4) source == "~~~~" then
                    parseLoop timezone source (index + 4) users channels modifiers (accText ++ "~~~~") revNodes

                else if String.slice index (index + 2) source == "~~" then
                    let
                        afterSymbol =
                            index + 2
                    in
                    if List.head modifiers == Just IsStrikethrough then
                        closeModifier afterSymbol accText revNodes Strikethrough (modifierToSymbol IsStrikethrough)

                    else if List.member IsStrikethrough modifiers then
                        finalizeResult modifierToSymbol accText revNodes modifiers index

                    else
                        let
                            flushed =
                                flushText accText revNodes

                            inner =
                                parseInner timezone source afterSymbol users channels (IsStrikethrough :: modifiers)

                            newRevNodes =
                                List.foldl (\node acc -> node :: acc) flushed inner.nodes
                        in
                        parseLoop timezone source inner.nextIndex users channels modifiers "" newRevNodes

                else
                    parseLoop timezone source (index + 1) users channels modifiers (accText ++ "~") revNodes

            "|" ->
                if (List.head modifiers /= Just IsSpoilered) && String.slice index (index + 4) source == "||||" then
                    parseLoop timezone source (index + 4) users channels modifiers (accText ++ "||||") revNodes

                else if String.slice index (index + 2) source == "||" then
                    let
                        afterSymbol =
                            index + 2
                    in
                    if List.head modifiers == Just IsSpoilered then
                        closeModifier afterSymbol accText revNodes Spoiler (modifierToSymbol IsSpoilered)

                    else if List.member IsSpoilered modifiers then
                        finalizeResult modifierToSymbol accText revNodes modifiers index

                    else
                        let
                            flushed =
                                flushText accText revNodes

                            inner =
                                parseInner timezone source afterSymbol users channels (IsSpoilered :: modifiers)

                            newRevNodes =
                                List.foldl (\node acc -> node :: acc) flushed inner.nodes
                        in
                        parseLoop timezone source inner.nextIndex users channels modifiers "" newRevNodes

                else
                    parseLoop timezone source (index + 1) users channels modifiers (accText ++ "|") revNodes

            "`" ->
                case ( stringAtRange index 3 source, findSubstring source (index + 3) "```" ) of
                    ( Just "```", Just closeIndex ) ->
                        let
                            content =
                                String.slice (index + 3) closeIndex source

                            ( language, codeContent ) =
                                parseCodeBlockContent content
                        in
                        case NonemptyString.fromString codeContent of
                            Just _ ->
                                parseLoop
                                    timezone
                                    source
                                    (closeIndex + 3)
                                    users
                                    channels
                                    modifiers
                                    ""
                                    (CodeBlock language codeContent :: flushText accText revNodes)

                            Nothing ->
                                parseLoop
                                    timezone
                                    source
                                    (closeIndex + 3)
                                    users
                                    channels
                                    modifiers
                                    (accText ++ "``````")
                                    revNodes

                    _ ->
                        case findSingleBacktick source (index + 1) of
                            Just closeIndex ->
                                let
                                    content =
                                        String.slice (index + 1) closeIndex source
                                in
                                case ( NonemptyString.fromString content, String.contains "\n" content ) of
                                    ( Just a, False ) ->
                                        parseLoop
                                            timezone
                                            source
                                            (closeIndex + 1)
                                            users
                                            channels
                                            modifiers
                                            ""
                                            (InlineCode (NonemptyString.head a) (NonemptyString.tail a)
                                                :: flushText accText revNodes
                                            )

                                    _ ->
                                        parseLoop
                                            timezone
                                            source
                                            (index + 1)
                                            users
                                            channels
                                            modifiers
                                            (accText ++ "`")
                                            revNodes

                            Nothing ->
                                parseLoop timezone source (index + 1) users channels modifiers (accText ++ "`") revNodes

            "h" ->
                case parseUrlBody False modifierToSymbol modifiers index source of
                    Ok url ->
                        parseLoop timezone
                            source
                            (index + String.length (Url.toString url))
                            users
                            channels
                            modifiers
                            ""
                            (Hyperlink url :: flushText accText revNodes)

                    Err errText ->
                        parseLoop timezone
                            source
                            (index + String.length errText)
                            users
                            channels
                            modifiers
                            (accText ++ errText)
                            revNodes

            "[" ->
                if String.slice index (index + 2) source == "[!" then
                    case parseFileId source (index + 2) of
                        Just ( fileId, nextIndex ) ->
                            parseLoop
                                timezone
                                source
                                nextIndex
                                users
                                channels
                                modifiers
                                ""
                                (AttachedFile (Id.fromInt fileId) :: flushText accText revNodes)

                        Nothing ->
                            parseLoop timezone source (index + 1) users channels modifiers (accText ++ "[") revNodes

                else
                    case parseMarkdownLink False source (index + 1) of
                        Just ( alias, url, nextIndex ) ->
                            parseLoop
                                timezone
                                source
                                nextIndex
                                users
                                channels
                                modifiers
                                ""
                                (MarkdownLink alias url :: flushText accText revNodes)

                        Nothing ->
                            parseLoop timezone source (index + 1) users channels modifiers (accText ++ "[") revNodes

            _ ->
                -- A timestamp starts with a month name rather than a symbol, so unlike
                -- everything above it there's no single character to match on. skipNormalChars
                -- stops on the letters the twelve months start with, which is what brings the
                -- loop back here often enough for this to get a look at them.
                case tryParseTimestamp timezone source index of
                    Just ( time, timeEndIndex ) ->
                        parseLoop
                            timezone
                            source
                            timeEndIndex
                            users
                            channels
                            modifiers
                            ""
                            (Timestamp time :: flushText accText revNodes)

                    Nothing ->
                        let
                            nextIndex =
                                skipNormalChars source (index + 1)
                        in
                        parseLoop
                            timezone
                            source
                            nextIndex
                            users
                            channels
                            modifiers
                            (accText ++ String.slice index nextIndex source)
                            revNodes


{-| at-chat's own timestamp syntax, which is just how a timestamp reads:
`August 6, 2026 at 10:50`. Unlike Discord's `<t:1786013400:f>` this is what the message input
shows while the message is being written, so it has to be text a person would be happy
looking at.

The date and time are in `timezone`, and timestamps are only kept to the minute, so the
moment this names is the only one that writes itself back out as this exact string. That
makes reading it the exact inverse of `dateAndTimeToString`, which is what lets a message be
turned into text for editing and read back without its timestamps drifting.

A date that doesn't exist (`February 31`) or a time the clocks skipped over is left as text,
since writing it back out would produce something different from what was read.

-}
tryParseTimestamp : Time.Zone -> String -> Int -> Maybe ( TimeInMinutes, Int )
tryParseTimestamp timezone source index =
    let
        len : Int
        len =
            String.length source
    in
    case tryParseMonth source index of
        Just ( month, afterMonth ) ->
            let
                dayEnd : Int
                dayEnd =
                    skipDigits source afterMonth len

                yearStart : Int
                yearStart =
                    dayEnd + 2

                yearEnd : Int
                yearEnd =
                    skipDigits source yearStart len

                hourStart : Int
                hourStart =
                    yearEnd + 4
            in
            if
                (dayEnd > afterMonth)
                    && (String.slice dayEnd yearStart source == ", ")
                    && (yearEnd > yearStart)
                    && (String.slice yearEnd hourStart source == " at ")
                    && (stringAt (hourStart + 2) source == Just ":")
                    && (hourStart + 5 <= len)
            then
                case
                    ( ( String.toInt (String.slice afterMonth dayEnd source)
                      , String.toInt (String.slice yearStart yearEnd source)
                      )
                    , ( String.toInt (String.slice hourStart (hourStart + 2) source)
                      , String.toInt (String.slice (hourStart + 3) (hourStart + 5) source)
                      )
                    )
                of
                    ( ( Just day, Just year ), ( Just hour, Just minute ) ) ->
                        let
                            endIndex : Int
                            endIndex =
                                hourStart + 5

                            time : TimeInMinutes
                            time =
                                TimeInMinutes.fromDateAndTime
                                    timezone
                                    { year = year, month = month, day = day, hour = hour, minute = minute }
                        in
                        -- Writing the result back out and checking it still says the same thing
                        -- is what makes this the exact inverse of dateAndTimeToString. It's also
                        -- what rejects February 31, an hour the clocks skipped over, and a `06`
                        -- where the day is written without a leading zero: all of those name a
                        -- moment that would come back out as different text, and the message
                        -- input lines its formatting up with the text it's given, so a timestamp
                        -- of a different length there would shift everything after it.
                        if dateAndTimeToString timezone time == String.slice index endIndex source then
                            Just ( time, endIndex )

                        else
                            Nothing

                    _ ->
                        Nothing

            else
                Nothing

        Nothing ->
            Nothing


{-| The month name at `index`, along with the index just past it. No month name is the start
of another one, so the first that fits is the only one that can.
-}
tryParseMonth : String -> Int -> Maybe ( Time.Month, Int )
tryParseMonth source index =
    List.filterMap
        (\month ->
            let
                name : String
                name =
                    MyUi.monthToString month

                afterMonth : Int
                afterMonth =
                    index + String.length name + 1
            in
            if String.slice index afterMonth source == name ++ " " then
                Just ( month, afterMonth )

            else
                Nothing
        )
        MyUi.allMonths
        |> List.head


tryMatchUser : SeqDict userId { a | name : PersonName } -> String -> Maybe ( userId, Int )
tryMatchUser users remaining =
    SeqDict.toList users
        |> List.sortBy (\( _, user ) -> PersonName.toString user.name |> String.length |> negate)
        |> List.filterMap
            (\( userId, user ) ->
                let
                    name =
                        PersonName.toString user.name
                in
                if String.startsWith name remaining then
                    Just ( userId, String.length name )

                else
                    Nothing
            )
        |> List.head


tryMatchChannel :
    SeqDict ( channelId, Maybe (Id ChannelMessageId) ) { a | name : String }
    -> String
    -> Maybe ( ( channelId, Maybe (Id ChannelMessageId) ), Int )
tryMatchChannel channels remaining =
    SeqDict.toList channels
        |> List.sortBy (\( _, channel ) -> String.length channel.name |> negate)
        |> List.filterMap
            (\( key, channel ) ->
                if String.startsWith channel.name remaining then
                    Just ( key, String.length channel.name )

                else
                    Nothing
            )
        |> List.head


parseUrlBody : Bool -> (modifier -> NonemptyString) -> List modifier -> Int -> String -> Result String Url
parseUrlBody startedWithAngleBracket modifierToString modifiers index source =
    let
        protocolResult =
            if String.slice index (index + 8) source == "https://" then
                Ok ( Https, index + 8 )

            else if String.slice index (index + 7) source == "http://" then
                Ok ( Http, index + 7 )

            else
                Err ()
    in
    case protocolResult of
        Ok ( protocol, protocolEnd ) ->
            let
                urlEnd =
                    skipUrlChars source protocolEnd (String.length source)

                urlBody =
                    String.slice protocolEnd urlEnd source

                urlBodyLen =
                    String.length urlBody

                modifierChars =
                    List.map (\modifier -> modifierToString modifier |> NonemptyString.head) modifiers |> Set.fromList

                ( openParenCount, closeParenCount ) =
                    String.foldl
                        (\char ( opens, closes ) ->
                            if char == '(' then
                                ( opens + 1, closes )

                            else if char == ')' then
                                ( opens, closes + 1 )

                            else
                                ( opens, closes )
                        )
                        ( 0, 0 )
                        urlBody

                -- A url containing ( keeps trailing ) instead of treating it as surrounding punctuation, unless the url itself is wrapped in parens, in which case only the surplus ) is trimmed
                allowedParenTrims =
                    if openParenCount == 0 then
                        closeParenCount

                    else if String.slice (index - 1) index source == "(" then
                        max 0 (closeParenCount - openParenCount)

                    else
                        0

                ( trimIdx, _, _ ) =
                    String.foldr
                        (\char ( idx, parenTrims, stop ) ->
                            if stop then
                                ( idx, parenTrims, True )

                            else if char == ')' then
                                if parenTrims > 0 then
                                    ( idx - 1, parenTrims - 1, False )

                                else
                                    ( idx, parenTrims, True )

                            else if
                                char
                                    == '.'
                                    || char
                                    == ']'
                                    || char
                                    == ','
                                    || char
                                    == '"'
                                    || char
                                    == ':'
                                    || Set.member char modifierChars
                            then
                                ( idx - 1, parenTrims, False )

                            else if startedWithAngleBracket && char == '>' then
                                ( idx - 1, parenTrims, True )

                            else
                                ( idx, parenTrims, True )
                        )
                        ( urlBodyLen, allowedParenTrims, False )
                        urlBody

                protocolStr =
                    case protocol of
                        Http ->
                            "http://"

                        Https ->
                            "https://"

                urlText =
                    protocolStr ++ String.slice 0 trimIdx urlBody
            in
            case Url.fromString urlText of
                Just url ->
                    let
                        url2 =
                            { url | protocol = protocol }

                        urlNoPath =
                            { url2 | path = "" }
                    in
                    -- This is a hack to get the url decode to exactly match the user's input
                    -- Otherwise what the user is typing will get out of sync in the case they type http://google.com?query and it gets decoded to http://google.com/?query
                    if Url.toString urlNoPath == urlText then
                        Ok urlNoPath

                    else
                        Ok url2

                Nothing ->
                    Err urlText

        Err () ->
            Err "h"


skipUrlChars : String -> Int -> Int -> Int
skipUrlChars source index sourceLength =
    if index >= sourceLength then
        index

    else
        let
            c =
                String.slice index (index + 1) source
        in
        if c == " " || c == "\n" || c == "\t" || c == "<" || c == "|" then
            index

        else
            skipUrlChars source (index + 1) sourceLength


parseCodeBlockContent : String -> ( Language, String )
parseCodeBlockContent text =
    case String.split "\n" text of
        [ single ] ->
            ( NoLanguage, single )

        head :: rest ->
            if String.contains " " head then
                ( NoLanguage, text )

            else
                case NonemptyString.fromString head of
                    Just nonempty ->
                        let
                            rest2 =
                                String.join "\n" rest
                        in
                        if String.isEmpty (String.trim rest2) then
                            ( NoLanguage, text )

                        else
                            ( Language nonempty, rest2 )

                    Nothing ->
                        ( NoLanguage, text )

        [] ->
            ( NoLanguage, "" )


findSubstring : String -> Int -> String -> Maybe Int
findSubstring source index target =
    let
        targetLen =
            String.length target
    in
    if index + targetLen > String.length source then
        Nothing

    else if String.slice index (index + targetLen) source == target then
        Just index

    else
        findSubstring source (index + 1) target


findSingleBacktick : String -> Int -> Maybe Int
findSingleBacktick source index =
    if index >= String.length source then
        Nothing

    else if String.slice index (index + 1) source == "`" then
        Just index

    else
        findSingleBacktick source (index + 1)


parseMarkdownLink : Bool -> String -> Int -> Maybe ( NonemptyString, Url, Int )
parseMarkdownLink isDiscord source index =
    let
        len =
            String.length source
    in
    case findChar source index len ']' of
        Just closeBracket ->
            let
                alias =
                    String.slice index closeBracket source

                afterBracket =
                    closeBracket + 1
            in
            if String.contains "[" alias then
                Nothing

            else if afterBracket < len && String.slice afterBracket (afterBracket + 1) source == "(" then
                case findChar source (afterBracket + 1) len ')' of
                    Just closeParen ->
                        let
                            urlText =
                                String.slice (afterBracket + 1) closeParen source
                                    |> (if isDiscord then
                                            String.trim

                                        else
                                            identity
                                       )
                        in
                        case ( NonemptyString.fromString alias, Url.fromString urlText ) of
                            ( Just nonemptyAlias, Just url ) ->
                                let
                                    urlNoPath =
                                        { url | path = "" }
                                in
                                if Url.toString urlNoPath == urlText then
                                    Just ( nonemptyAlias, urlNoPath, closeParen + 1 )

                                else
                                    Just ( nonemptyAlias, url, closeParen + 1 )

                            _ ->
                                Nothing

                    Nothing ->
                        Nothing

            else
                Nothing

        Nothing ->
            Nothing


findChar : String -> Int -> Int -> Char -> Maybe Int
findChar source index len target =
    if index >= len then
        Nothing

    else if String.slice index (index + 1) source == String.fromChar target then
        Just index

    else
        findChar source (index + 1) len target


parseFileId : String -> Int -> Maybe ( Int, Int )
parseFileId source index =
    let
        len =
            String.length source

        digitEnd =
            skipDigits source index len
    in
    if digitEnd > index && digitEnd < len && String.slice digitEnd (digitEnd + 1) source == "]" then
        case String.toInt (String.slice index digitEnd source) of
            Just n ->
                Just ( n, digitEnd + 1 )

            Nothing ->
                Nothing

    else
        Nothing


skipDigits : String -> Int -> Int -> Int
skipDigits source index len =
    if index >= len then
        index

    else
        let
            c =
                String.slice index (index + 1) source
        in
        if c >= "0" && c <= "9" then
            skipDigits source (index + 1) len

        else
            index


skipNormalChars : String -> Int -> Int
skipNormalChars source index =
    if index >= String.length source then
        index

    else
        let
            c =
                String.slice index (index + 1) source
        in
        if
            c
                == "["
                || c
                == "@"
                || c
                == "#"
                || c
                == "h"
                || c
                == "`"
                || c
                == "\\"
                || c
                == "*"
                || c
                == "_"
                || c
                == "~"
                || c
                == "|"
                || c
                == "\n"
                || c
                == "❓"
                || c
                == "¯"
                || isMonthStart c
        then
            index

        else
            skipNormalChars source (index + 1)


{-| The letters the twelve month names start with. A timestamp begins with one of these
rather than a symbol, so stopping here is what gets the parser back to a position where it
can check whether a timestamp follows.
-}
isMonthStart : String -> Bool
isMonthStart c =
    c == "J" || c == "F" || c == "M" || c == "A" || c == "S" || c == "O" || c == "N" || c == "D"


mentionsUser : Nonempty (RichText userId channelId) -> SeqSet userId
mentionsUser nonempty =
    mentionsUserHelper SeqSet.empty nonempty


mentionsUserHelper : SeqSet userId -> Nonempty (RichText userId channelId) -> SeqSet userId
mentionsUserHelper set nonempty =
    Nonempty.foldl
        (\richText set2 ->
            case richText of
                NormalText _ _ ->
                    set2

                UserMention mentionedUser ->
                    SeqSet.insert mentionedUser set2

                ChannelMention _ _ ->
                    set2

                Bold nonempty2 ->
                    mentionsUserHelper set2 nonempty2

                Italic nonempty2 ->
                    mentionsUserHelper set2 nonempty2

                Underline nonempty2 ->
                    mentionsUserHelper set2 nonempty2

                Strikethrough nonempty2 ->
                    mentionsUserHelper set2 nonempty2

                Spoiler nonempty2 ->
                    mentionsUserHelper set2 nonempty2

                BlockQuote _ list ->
                    Nonempty.fromList list |> Maybe.map (mentionsUserHelper set2) |> Maybe.withDefault set2

                Heading _ _ nonempty2 ->
                    mentionsUserHelper set2 nonempty2

                Hyperlink _ ->
                    set2

                MarkdownLink _ _ ->
                    set2

                InlineCode _ _ ->
                    set2

                CodeBlock _ _ ->
                    set2

                AttachedFile _ ->
                    set2

                EscapedChar _ ->
                    set2

                Sticker _ ->
                    set2

                CustomEmoji _ ->
                    set2

                BulletPoint _ items ->
                    List.foldl
                        (\item set3 ->
                            case Nonempty.fromList item of
                                Just nonempty3 ->
                                    mentionsUserHelper set3 nonempty3

                                Nothing ->
                                    set3
                        )
                        set2
                        (Nonempty.toList items)

                Timestamp _ ->
                    set2
        )
        set
        nonempty


{-| OpaqueVariants
-}
type Domain
    = Domain String


failedToDecryptMessageText : String
failedToDecryptMessageText =
    "Failed to decrypt message"


dateAndTimeToString : Time.Zone -> TimeInMinutes -> String
dateAndTimeToString timezone time =
    let
        time2 =
            TimeInMinutes.toTime time
    in
    MyUi.datestamp timezone time2 ++ " at " ++ MyUi.timestamp time2 timezone


codec : Serialize.Codec e userId -> Serialize.Codec e channelId -> Serialize.Codec e (RichText userId channelId)
codec userIdCodec channelIdCodec =
    Serialize.customType
        (\userMentionEncoder normalTextEncoder boldEncoder italicEncoder underlineEncoder strikethroughEncoder spoilerEncoder blockQuoteEncoder headingEncoder hyperlinkEncoder markdownLinkEncoder inlineCodeEncoder codeBlockEncoder attachedFileEncoder escapedCharEncoder stickerEncoder customEmojiEncoder bulletPointEncoder timestampEncoder channelMentionEncoder value ->
            case value of
                UserMention argA ->
                    userMentionEncoder argA

                NormalText argA argB ->
                    normalTextEncoder argA argB

                Bold argA ->
                    boldEncoder argA

                Italic argA ->
                    italicEncoder argA

                Underline argA ->
                    underlineEncoder argA

                Strikethrough argA ->
                    strikethroughEncoder argA

                Spoiler argA ->
                    spoilerEncoder argA

                BlockQuote argA argB ->
                    blockQuoteEncoder argA argB

                Heading argA argB argC ->
                    headingEncoder argA argB argC

                Hyperlink argA ->
                    hyperlinkEncoder argA

                MarkdownLink argA argB ->
                    markdownLinkEncoder argA argB

                InlineCode argA argB ->
                    inlineCodeEncoder argA argB

                CodeBlock argA argB ->
                    codeBlockEncoder argA argB

                AttachedFile argA ->
                    attachedFileEncoder argA

                EscapedChar argA ->
                    escapedCharEncoder argA

                Sticker argA ->
                    stickerEncoder argA

                CustomEmoji argA ->
                    customEmojiEncoder argA

                BulletPoint argA argB ->
                    bulletPointEncoder argA argB

                Timestamp argA ->
                    timestampEncoder argA

                ChannelMention argA argB ->
                    channelMentionEncoder argA argB
        )
        |> Serialize.variant1 UserMention userIdCodec
        |> Serialize.variant2 NormalText charCodec Serialize.string
        |> Serialize.variant1 Bold (nonemptyCodec (Serialize.lazy (\() -> codec userIdCodec channelIdCodec)))
        |> Serialize.variant1 Italic (nonemptyCodec (Serialize.lazy (\() -> codec userIdCodec channelIdCodec)))
        |> Serialize.variant1 Underline (nonemptyCodec (Serialize.lazy (\() -> codec userIdCodec channelIdCodec)))
        |> Serialize.variant1 Strikethrough (nonemptyCodec (Serialize.lazy (\() -> codec userIdCodec channelIdCodec)))
        |> Serialize.variant1 Spoiler (nonemptyCodec (Serialize.lazy (\() -> codec userIdCodec channelIdCodec)))
        |> Serialize.variant2
            BlockQuote
            hasLeadingLineBreakCodec
            (Serialize.list (Serialize.lazy (\() -> codec userIdCodec channelIdCodec)))
        |> Serialize.variant3
            Heading
            headingLevelCodec
            hasLeadingLineBreakCodec
            (nonemptyCodec (Serialize.lazy (\() -> codec userIdCodec channelIdCodec)))
        |> Serialize.variant1 Hyperlink urlCodec
        |> Serialize.variant2 MarkdownLink nonemptyStringCodec urlCodec
        |> Serialize.variant2 InlineCode charCodec Serialize.string
        |> Serialize.variant2 CodeBlock languageCodec Serialize.string
        |> Serialize.variant1 AttachedFile Id.codec
        |> Serialize.variant1 EscapedChar escapedCharCodec
        |> Serialize.variant1 Sticker Id.codec
        |> Serialize.variant1 CustomEmoji Id.codec
        |> Serialize.variant2
            BulletPoint
            hasLeadingLineBreakCodec
            (nonemptyCodec (Serialize.list (Serialize.lazy (\() -> codec userIdCodec channelIdCodec))))
        |> Serialize.variant1 Timestamp timeInMinutesCodec
        |> Serialize.variant2 ChannelMention channelIdCodec (Serialize.maybe Id.codec)
        |> Serialize.finishCustomType


charCodec : Serialize.Codec e Char
charCodec =
    Serialize.map Char.fromCode Char.toCode Serialize.unsignedInt32


nonemptyCodec : Serialize.Codec e a -> Serialize.Codec e (Nonempty a)
nonemptyCodec a =
    Serialize.customType
        (\nonemptyEncoder value ->
            case value of
                Nonempty.Nonempty argA argB ->
                    nonemptyEncoder argA argB
        )
        |> Serialize.variant2 Nonempty a (Serialize.list a)
        |> Serialize.finishCustomType


hasLeadingLineBreakCodec : Serialize.Codec e HasLeadingLineBreak
hasLeadingLineBreakCodec =
    Serialize.customType
        (\hasLeadingLineBreakEncoder noLeadingLineBreakEncoder value ->
            case value of
                HasLeadingLineBreak ->
                    hasLeadingLineBreakEncoder

                NoLeadingLineBreak ->
                    noLeadingLineBreakEncoder
        )
        |> Serialize.variant0 HasLeadingLineBreak
        |> Serialize.variant0 NoLeadingLineBreak
        |> Serialize.finishCustomType


headingLevelCodec : Serialize.Codec e HeadingLevel
headingLevelCodec =
    Serialize.customType
        (\h1Encoder h2Encoder h3Encoder smallEncoder value ->
            case value of
                H1 ->
                    h1Encoder

                H2 ->
                    h2Encoder

                H3 ->
                    h3Encoder

                Small ->
                    smallEncoder
        )
        |> Serialize.variant0 H1
        |> Serialize.variant0 H2
        |> Serialize.variant0 H3
        |> Serialize.variant0 Small
        |> Serialize.finishCustomType


urlCodec : Serialize.Codec e Url
urlCodec =
    Serialize.record Url
        |> Serialize.field .protocol protocolCodec
        |> Serialize.field .host Serialize.string
        |> Serialize.field .port_ (Serialize.maybe Serialize.unsignedInt16)
        |> Serialize.field .path Serialize.string
        |> Serialize.field .query (Serialize.maybe Serialize.string)
        |> Serialize.field .fragment (Serialize.maybe Serialize.string)
        |> Serialize.finishRecord


protocolCodec : Serialize.Codec e Protocol
protocolCodec =
    Serialize.customType
        (\httpEncoder httpsEncoder value ->
            case value of
                Url.Http ->
                    httpEncoder

                Url.Https ->
                    httpsEncoder
        )
        |> Serialize.variant0 Url.Http
        |> Serialize.variant0 Url.Https
        |> Serialize.finishCustomType


nonemptyStringCodec : Serialize.Codec e NonemptyString
nonemptyStringCodec =
    Serialize.customType
        (\nonemptyStringEncoder value ->
            case value of
                NonemptyString.NonemptyString argA argB ->
                    nonemptyStringEncoder argA argB
        )
        |> Serialize.variant2 NonemptyString charCodec Serialize.string
        |> Serialize.finishCustomType


languageCodec : Serialize.Codec e Language
languageCodec =
    Serialize.customType
        (\languageEncoder noLanguageEncoder value ->
            case value of
                Language argA ->
                    languageEncoder argA

                NoLanguage ->
                    noLanguageEncoder
        )
        |> Serialize.variant1 Language nonemptyStringCodec
        |> Serialize.variant0 NoLanguage
        |> Serialize.finishCustomType


escapedCharCodec : Serialize.Codec e EscapedChar
escapedCharCodec =
    Serialize.customType
        (\escapedSquareBracketEncoder escapedBackslashEncoder escapedBacktickEncoder escapedAtSymbolEncoder escapedBoldEncoder escapedItalicEncoder escapedStrikethroughEncoder escapedSpoileredEncoder value ->
            case value of
                EscapedSquareBracket ->
                    escapedSquareBracketEncoder

                EscapedBackslash ->
                    escapedBackslashEncoder

                EscapedBacktick ->
                    escapedBacktickEncoder

                EscapedAtSymbol ->
                    escapedAtSymbolEncoder

                EscapedBold ->
                    escapedBoldEncoder

                EscapedItalic ->
                    escapedItalicEncoder

                EscapedStrikethrough ->
                    escapedStrikethroughEncoder

                EscapedSpoilered ->
                    escapedSpoileredEncoder
        )
        |> Serialize.variant0 EscapedSquareBracket
        |> Serialize.variant0 EscapedBackslash
        |> Serialize.variant0 EscapedBacktick
        |> Serialize.variant0 EscapedAtSymbol
        |> Serialize.variant0 EscapedBold
        |> Serialize.variant0 EscapedItalic
        |> Serialize.variant0 EscapedStrikethrough
        |> Serialize.variant0 EscapedSpoilered
        |> Serialize.finishCustomType


timeInMinutesCodec : Serialize.Codec e TimeInMinutes
timeInMinutesCodec =
    TimeInMinutes.codec
