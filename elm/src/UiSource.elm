module UiSource exposing (at1, at2, at3, at4)

{-| What tools/wire (elm/src/WireGen/Source.elm) puts in place of each Ui function that
makes an element, so that the element knows where it was made, for the outline mode's
UI Source Map (Ctrl+Shift+Q, Ui.sourcesAt). On line 12 of Main,

    Ui.text "Hello"

becomes

    UiSource.at1 "Main" 12 "text" Ui.text "Hello"

on the same line, so line numbers stay as they are. `at2`, `at3` and `at4` are the same for
functions of two, three and four arguments. Nothing in elm/src calls them.

-}

import Ui


at1 : String -> Int -> String -> (a -> Ui.Element id) -> a -> Ui.Element id
at1 module_ line function f a =
    Ui.sourced { module_ = module_, line = line, function = function } (f a)


at2 : String -> Int -> String -> (a -> b -> Ui.Element id) -> a -> b -> Ui.Element id
at2 module_ line function f a b =
    Ui.sourced { module_ = module_, line = line, function = function } (f a b)


at3 : String -> Int -> String -> (a -> b -> c -> Ui.Element id) -> a -> b -> c -> Ui.Element id
at3 module_ line function f a b c =
    Ui.sourced { module_ = module_, line = line, function = function } (f a b c)


at4 : String -> Int -> String -> (a -> b -> c -> d -> Ui.Element id) -> a -> b -> c -> d -> Ui.Element id
at4 module_ line function f a b c d =
    Ui.sourced { module_ = module_, line = line, function = function } (f a b c d)
