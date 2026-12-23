module TypeCheck.Packages exposing (interfaces)

{-| The packages' interfaces, apart from TypeCheck.Run so that the code rules' command line
(tools/rules) needs none of Elm OS's own modules.
-}

import Bytes.Decode
import Compiler.Checker
import Compiler.IR.Canonical.Interface
import Dict exposing (Dict)
import Extra.Base64
import Generated.PackageInterfaces


interfaces : Dict String Compiler.IR.Canonical.Interface.Interface
interfaces =
    List.foldl
        (\( module_, encoded ) acc ->
            case Bytes.Decode.decode Compiler.Checker.decodeInterface (Extra.Base64.toBytes encoded) of
                Just interface ->
                    Dict.insert module_ interface acc

                Nothing ->
                    acc
        )
        Dict.empty
        Generated.PackageInterfaces.interfaces
