module Evergreen.V64.Spreadsheet.Types exposing (..)

{-| The ids of the Spreadsheet app's elements: here rather than in Spreadsheet.elm, as UiId.elm
imports them and can't import a module that imports it.
-}


type UiId
    = AppFrame
    | FormulaBar
      -- A cell, by its index (Spreadsheet.Formula).
    | Cell Int
    | Rows
