module About.Types exposing (SystemInfo)

{-| What the host says about this computer: here rather than in About.elm, as SystemInfo.elm uses it
too.
-}


{-| `build` is the build running: "" for the one Elm OS started with, the commit's first
12 digits for a deployed one, "local-..." for one made by the Code app (host/protocol).
`restarts`: when a program hung or crashed since boot and was started again (the wall
clock, milliseconds since 1970), and how, oldest first.
-}
type alias SystemInfo =
    { kernel : String, cpu : String, commit : String, build : String, restarts : List { at : Int, why : String } }
