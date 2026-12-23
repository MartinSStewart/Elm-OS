module AtChat.SafeJson exposing (SafeJson(..))

import AtChat.SafeFloat as SafeFloat exposing (SafeFloat)
import Dict exposing (Dict)


type SafeJson
    = JsonString String
    | JsonNumber SafeFloat
    | JsonBool Bool
    | JsonObject (Dict String SafeJson)
    | JsonArray (List SafeJson)
    | JsonNull
