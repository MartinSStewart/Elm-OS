module Evergreen.V59.AtChat.Effect.Http exposing (..)

{-| A `Request` can fail in a couple ways:

  - `BadUrl` means you did not provide a valid URL.
  - `Timeout` means it took too long to get a response.
  - `NetworkError` means the user turned off their wifi, went in a cave, etc.
  - `BadStatus` means you got a response back, but the status code indicates failure.
  - `BadBody` means you got a response back with a nice status code, but the body
    of the response was something unexpected. The `String` in this case is a
    debugging message that explains what went wrong with your JSON decoder or
    whatever.

**Note:** You can use [`expectStringResponse`](#expectStringResponse) and
[`expectBytesResponse`](#expectBytesResponse) to get more flexibility on this.

-}


type Error
    = BadUrl String
    | Timeout
    | NetworkError
    | BadStatus Int
    | BadBody String
