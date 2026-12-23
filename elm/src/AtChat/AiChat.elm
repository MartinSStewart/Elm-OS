module AtChat.AiChat exposing
    ( AiModelName(..)
    , AiResponse
    , Message(..)
    , ResponseId(..)
    , ToBackend(..)
    , ToFrontend(..)
    )

import AtChat.Effect.Http as Http


type AiModelName
    = AiModelName String


type ResponseId
    = RespondId Int


type ToBackend
    = AiMessageRequest AiModelName ResponseId (List Message)
    | AiMessageRequestSimple AiModelName ResponseId String


{-| OpaqueVariants
-}
type Message
    = TextMessage String
    | UrlMessage String


type ToFrontend
    = AiMessageResponse ResponseId (Result Http.Error AiResponse)


type alias AiResponse =
    { images : List String
    , content : String
    , reasoning : Maybe String
    , cost : Maybe Float
    }
