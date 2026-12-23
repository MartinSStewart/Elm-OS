module AtChat.Postmark exposing
    ( ApiKey(..)
    , PostmarkSendResponse
    , SendEmailError(..)
    )

import AtChat.EmailAddress as EmailAddress exposing (EmailAddress)


{-| OpaqueVariants. A SendGrid API key. In order to send an email you must have one of these (see the readme for how to get one).
-}
type ApiKey
    = ApiKey String


{-| Possible error codes we might get back when trying to send an email.
Some are just normal HTTP errors and others are specific to the Postmark API.
-}
type SendEmailError
    = UnknownError { statusCode : Int, body : String }
    | PostmarkError PostmarkSendResponse
    | NetworkError
    | Timeout
    | BadUrl String


type alias PostmarkSendResponse =
    { errorCode : Int
    , message : String
    , to : List EmailAddress
    }
