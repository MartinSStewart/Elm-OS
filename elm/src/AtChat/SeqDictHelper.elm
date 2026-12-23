module AtChat.SeqDictHelper exposing (addToSet)

import AtChat.NonemptySet as NonemptySet exposing (NonemptySet)
import SeqDict exposing (SeqDict)


addToSet : a -> b -> SeqDict a (NonemptySet b) -> SeqDict a (NonemptySet b)
addToSet key item dict =
    SeqDict.update
        key
        (\maybe ->
            case maybe of
                Just nonempty ->
                    NonemptySet.insert item nonempty |> Just

                Nothing ->
                    NonemptySet.singleton item |> Just
        )
        dict
