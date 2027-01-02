module GoGame.Net exposing (Inputs, Network, Output, evaluate, fromBytes)

{-| KataGo's small Go network (g170-b6c96, public domain: THIRD\_PARTY.md), run in Elm: given
what is on the board, which moves it would play, how good the position is and who each point
belongs to. It is a residual convolutional network of 6 blocks of 96 channels.

One board is about 180 million multiply-adds, which takes a few tenths of a second natively,
so it runs in a worker (GoGame.Bot).

A vector of channels is a `Vec`: a chain of 8 floats to a link, as walking a list allocates in
eco, and these don't. The network's channel counts (96, 64, 32) are all multiples of 8.

elm/tests/GoGameNetTest.elm checks what it says about some positions against KataGo itself.

-}

import Bytes exposing (Bytes)
import Bytes.Decode
import FlatArray exposing (FlatArray)


{-| What the network is given (GoGame.Bot works it out from a game): for each point, the
numbers of the input planes that are set there, and the values of the 19 inputs about the
whole board.
-}
type alias Inputs =
    { planes : FlatArray (List Int)
    , global : List Float
    }


{-| All from the point of view of the side to move.
-}
type alias Output =
    { -- A score for each point, by row. The softmax of these (with `pass`) over the legal
      -- moves is how likely KataGo's best player is to play each.
      policy : List Float
    , pass : Float
    , winChance : Float
    , -- How many points ahead the side to move is.
      lead : Float
    , -- For each point, from -1 (the other side's at the end) to 1 (the side to move's).
      ownership : List Float
    }


type Network
    = Network Layers


type alias Layers =
    { -- For each of the 5x5 offsets and each of the 22 input planes.
      first : FlatArray Vec
    , globals : List Vec
    , blocks : List Block
    , tip : Affine
    , policy : PolicyHead
    , value : ValueHead
    }


type Block
    = Plain
        { entryNorm : Affine
        , entryConv : List Nine
        , exitNorm : Affine
        , exitConv : List Nine
        }
    | Pooled
        { entryNorm : Affine
        , entryConv : List Nine
        , poolConv : List Nine
        , poolNorm : Affine
        , poolMul : List Vec
        , exitNorm : Affine
        , exitConv : List Nine
        }


type alias PolicyHead =
    { conv : List Vec
    , poolConv : List Vec
    , poolNorm : Affine
    , poolMul : List Vec
    , norm : Affine
    , final : Vec
    , pass : Vec
    }


type alias ValueHead =
    { conv : List Vec
    , norm : Affine
    , hidden : List Vec
    , hiddenBias : Vec
    , outcome : List Vec
    , outcomeBias : List Float
    , score : List Vec
    , scoreBias : List Float
    , ownership : Vec
    }


{-| Batch normalization as it is applied: `x * mult + add`.
-}
type alias Affine =
    { mult : Vec
    , add : Vec
    }


size : Int
size =
    13


area : Int
area =
    size * size


planeCount : Int
planeCount =
    22



-- VECTORS


type Vec
    = Vec Float Float Float Float Float Float Float Float Vec
    | NoVec


{-| A 3x3 convolution's weights for one output channel: one Vec for each offset, by row.
-}
type Nine
    = Nine Vec Vec Vec Vec Vec Vec Vec Vec Vec


{-| Padded with zeros to a multiple of 8.
-}
vec : List Float -> Vec
vec values =
    chain (values ++ List.repeat (modBy 8 (8 - modBy 8 (List.length values))) 0)


chain : List Float -> Vec
chain values =
    case values of
        a :: b :: c :: d :: e :: f :: g :: h :: rest ->
            Vec a b c d e f g h (chain rest)

        _ ->
            NoVec


{-| `acc` plus the dot product of the two, as far as the shorter goes.
-}
dot : Vec -> Vec -> Float -> Float
dot left right acc =
    case left of
        Vec a b c d e f g h leftRest ->
            case right of
                Vec i j k l m n o p rightRest ->
                    dot leftRest rightRest (acc + a * i + b * j + c * k + d * l + e * m + f * n + g * o + h * p)

                NoVec ->
                    acc

        NoVec ->
            acc


dot9 : Nine -> Nine -> Float
dot9 (Nine a b c d e f g h i) (Nine j k l m n o p q r) =
    dot a j (dot b k (dot c l (dot d m (dot e n (dot f o (dot g p (dot h q (dot i r 0))))))))


add : Vec -> Vec -> Vec
add left right =
    case left of
        Vec a b c d e f g h leftRest ->
            case right of
                Vec i j k l m n o p rightRest ->
                    Vec (a + i) (b + j) (c + k) (d + l) (e + m) (f + n) (g + o) (h + p) (add leftRest rightRest)

                NoVec ->
                    left

        NoVec ->
            right


maxVec : Vec -> Vec -> Vec
maxVec left right =
    case left of
        Vec a b c d e f g h leftRest ->
            case right of
                Vec i j k l m n o p rightRest ->
                    Vec
                        (larger a i)
                        (larger b j)
                        (larger c k)
                        (larger d l)
                        (larger e m)
                        (larger f n)
                        (larger g o)
                        (larger h p)
                        (maxVec leftRest rightRest)

                NoVec ->
                    left

        NoVec ->
            right


larger : Float -> Float -> Float
larger a b =
    if a > b then
        a

    else
        b


scaleVec : Float -> Vec -> Vec
scaleVec by values =
    case values of
        Vec a b c d e f g h rest ->
            Vec (a * by) (b * by) (c * by) (d * by) (e * by) (f * by) (g * by) (h * by) (scaleVec by rest)

        NoVec ->
            NoVec


append : Vec -> Vec -> Vec
append left right =
    case left of
        Vec a b c d e f g h rest ->
            Vec a b c d e f g h (append rest right)

        NoVec ->
            right


{-| The normalized values, with those below zero made zero.
-}
normRelu : Affine -> Vec -> Vec
normRelu norm values =
    normReluHelp norm.mult norm.add values


normReluHelp : Vec -> Vec -> Vec -> Vec
normReluHelp mult plus values =
    case values of
        Vec a b c d e f g h rest ->
            case mult of
                Vec i j k l m n o p multRest ->
                    case plus of
                        Vec q r s t u v w x plusRest ->
                            Vec (larger 0 (a * i + q))
                                (larger 0 (b * j + r))
                                (larger 0 (c * k + s))
                                (larger 0 (d * l + t))
                                (larger 0 (e * m + u))
                                (larger 0 (f * n + v))
                                (larger 0 (g * o + w))
                                (larger 0 (h * p + x))
                                (normReluHelp multRest plusRest rest)

                        NoVec ->
                            NoVec

                NoVec ->
                    NoVec

        NoVec ->
            NoVec


{-| One output for each row of weights (a multiple of 8 of them).
-}
matVec : List Vec -> Vec -> Vec
matVec rows input =
    case rows of
        a :: b :: c :: d :: e :: f :: g :: h :: rest ->
            Vec (dot a input 0)
                (dot b input 0)
                (dot c input 0)
                (dot d input 0)
                (dot e input 0)
                (dot f input 0)
                (dot g input 0)
                (dot h input 0)
                (matVec rest input)

        _ ->
            NoVec



-- THE BOARD'S WORTH OF VECTORS


{-| The nine vectors around a point, empty (which counts as zeros) off the board.
-}
patchAt : FlatArray Vec -> Int -> Nine
patchAt tensor point =
    let
        x =
            modBy size point

        y =
            point // size

        at dx dy =
            if x + dx < 0 || x + dx >= size || y + dy < 0 || y + dy >= size then
                NoVec

            else
                case FlatArray.get (point + dy * size + dx) tensor of
                    Just values ->
                        values

                    Nothing ->
                        NoVec
    in
    Nine (at -1 -1) (at 0 -1) (at 1 -1) (at -1 0) (at 0 0) (at 1 0) (at -1 1) (at 0 1) (at 1 1)


{-| A 3x3 convolution: one output channel for each of `weights`.
-}
convolve : List Nine -> FlatArray Vec -> FlatArray Vec
convolve weights tensor =
    FlatArray.initialize area (\point -> outputs weights (patchAt tensor point))


outputs : List Nine -> Nine -> Vec
outputs weights patch =
    case weights of
        a :: b :: c :: d :: e :: f :: g :: h :: rest ->
            Vec (dot9 a patch)
                (dot9 b patch)
                (dot9 c patch)
                (dot9 d patch)
                (dot9 e patch)
                (dot9 f patch)
                (dot9 g patch)
                (dot9 h patch)
                (outputs rest patch)

        _ ->
            NoVec


addTensors : FlatArray Vec -> FlatArray Vec -> FlatArray Vec
addTensors left right =
    FlatArray.indexedMap
        (\point values ->
            case FlatArray.get point right of
                Just other ->
                    add values other

                Nothing ->
                    values
        )
        left


{-| What is said about the whole board: for each channel, its mean, its mean scaled by the
board's size, and its largest value.
-}
pool : FlatArray Vec -> Vec
pool tensor =
    let
        mean =
            meanOf tensor

        largest =
            FlatArray.foldl maxVec NoVec tensor
    in
    append mean (append (scaleVec sizeOffset mean) largest)


meanOf : FlatArray Vec -> Vec
meanOf tensor =
    scaleVec (1 / toFloat area) (FlatArray.foldl add NoVec tensor)


sizeOffset : Float
sizeOffset =
    toFloat (size - 14) / 10



-- THE NETWORK


evaluate : Network -> Inputs -> Output
evaluate (Network network) inputs =
    let
        trunk : FlatArray Vec
        trunk =
            FlatArray.map (normRelu network.tip)
                (List.foldl runBlock (firstLayer network inputs) network.blocks)

        policy : PolicyHead
        policy =
            network.policy

        pooled : Vec
        pooled =
            pool (FlatArray.map (\values -> normRelu policy.poolNorm (matVec policy.poolConv values)) trunk)

        policyBias : Vec
        policyBias =
            matVec policy.poolMul pooled

        value : ValueHead
        value =
            network.value

        features : FlatArray Vec
        features =
            FlatArray.map (\values -> normRelu value.norm (matVec value.conv values)) trunk

        mean : Vec
        mean =
            meanOf features

        hidden : Vec
        hidden =
            reluVec
                (add
                    (matVec value.hidden
                        (append mean
                            (append (scaleVec sizeOffset mean)
                                (scaleVec (sizeOffset * sizeOffset - 0.1) mean)
                            )
                        )
                    )
                    value.hiddenBias
                )

        outcome : List Float
        outcome =
            List.map2 (\row bias -> dot row hidden bias) value.outcome value.outcomeBias

        score : List Float
        score =
            List.map2 (\row bias -> dot row hidden bias) value.score value.scoreBias
    in
    { policy =
        FlatArray.toList trunk
            |> List.map
                (\values -> dot policy.final (normRelu policy.norm (add (matVec policy.conv values) policyBias)) 0)
    , pass = dot policy.pass pooled 0
    , winChance = winChanceOf outcome
    , lead =
        case List.drop 2 score of
            lead :: _ ->
                lead * 20

            [] ->
                0
    , ownership =
        FlatArray.toList features
            |> List.map (\values -> tanh (dot value.ownership values 0))
    }


{-| The softmax of win, loss and no result, a no result counting as half a win.
-}
winChanceOf : List Float -> Float
winChanceOf outcome =
    case outcome of
        [ win, loss, noResult ] ->
            let
                most =
                    larger win (larger loss noResult)

                w =
                    e ^ (win - most)

                l =
                    e ^ (loss - most)

                n =
                    e ^ (noResult - most)
            in
            (w + n / 2) / (w + l + n)

        _ ->
            0.5


tanh : Float -> Float
tanh x =
    let
        twice =
            e ^ (2 * clamp -20 20 x)
    in
    (twice - 1) / (twice + 1)


reluVec : Vec -> Vec
reluVec values =
    case values of
        Vec a b c d f g h i rest ->
            Vec
                (larger 0 a)
                (larger 0 b)
                (larger 0 c)
                (larger 0 d)
                (larger 0 f)
                (larger 0 g)
                (larger 0 h)
                (larger 0 i)
                (reluVec rest)

        NoVec ->
            NoVec


runBlock : Block -> FlatArray Vec -> FlatArray Vec
runBlock block tensor =
    case block of
        Plain layers ->
            FlatArray.map (normRelu layers.entryNorm) tensor
                |> convolve layers.entryConv
                |> FlatArray.map (normRelu layers.exitNorm)
                |> convolve layers.exitConv
                |> addTensors tensor

        Pooled layers ->
            let
                first =
                    FlatArray.map (normRelu layers.entryNorm) tensor

                bias =
                    matVec layers.poolMul
                        (pool (FlatArray.map (normRelu layers.poolNorm) (convolve layers.poolConv first)))
            in
            convolve layers.entryConv first
                |> FlatArray.map (\values -> normRelu layers.exitNorm (add values bias))
                |> convolve layers.exitConv
                |> addTensors tensor


{-| The 5x5 convolution of the input planes, plus the inputs about the whole board. The planes
are 0 or 1, so it only adds up the weights for those that are set.
-}
firstLayer : Layers -> Inputs -> FlatArray Vec
firstLayer network inputs =
    let
        global : Vec
        global =
            vec inputs.global

        everywhere : Vec
        everywhere =
            matVec network.globals global

        atOffset : Int -> Int -> Int -> Int -> Vec -> Vec
        atOffset x y dx dy sum =
            if x + dx < 0 || x + dx >= size || y + dy < 0 || y + dy >= size then
                sum

            else
                case FlatArray.get ((y + dy) * size + x + dx) inputs.planes of
                    Just planes ->
                        let
                            offset =
                                (dy + 2) * 5 + dx + 2
                        in
                        List.foldl
                            (\plane acc ->
                                case FlatArray.get (offset * planeCount + plane) network.first of
                                    Just weights ->
                                        add acc weights

                                    Nothing ->
                                        acc
                            )
                            sum
                            planes

                    Nothing ->
                        sum
    in
    FlatArray.initialize area
        (\point ->
            let
                x =
                    modBy size point

                y =
                    point // size
            in
            List.foldl
                (\offset sum -> atOffset x y (modBy 5 offset - 2) (offset // 5 - 2) sum)
                everywhere
                (List.range 0 24)
        )



-- READING THE FILE


{-| From the bytes of KataGo's model file (format version 8, not compressed). Nothing if it
isn't that network.
-}
fromBytes : Bytes -> Maybe Network
fromBytes bytes =
    Bytes.Decode.decode decoder bytes
        |> Maybe.andThen identity


decoder : Bytes.Decode.Decoder (Maybe Network)
decoder =
    token
        |> Bytes.Decode.andThen
            (\_ ->
                numbers 3
                    |> Bytes.Decode.andThen
                        (\header ->
                            if header == [ 8, planeCount, 19 ] then
                                decodeTrunk |> Bytes.Decode.map Just

                            else
                                Bytes.Decode.succeed Nothing
                        )
            )


decodeTrunk : Bytes.Decode.Decoder Network
decodeTrunk =
    -- "trunk", the number of blocks and the channel counts
    token
        |> andThen
            (\_ ->
                numbers 1
                    |> andThen
                        (\blockCount ->
                            numbers 5
                                |> andThen
                                    (\_ ->
                                        conv
                                            |> andThen
                                                (\first ->
                                                    matrix
                                                        |> andThen
                                                            (\globals ->
                                                                repeat (List.sum blockCount) decodeBlock
                                                                    |> andThen
                                                                        (\blocks ->
                                                                            tipAndHeads first globals blocks
                                                                        )
                                                            )
                                                )
                                    )
                        )
            )


tipAndHeads : Conv -> List Vec -> List Block -> Bytes.Decode.Decoder Network
tipAndHeads first globals blocks =
    batchNorm
        |> andThen
            (\tip ->
                -- the activation and "policyhead"
                repeat 2 token
                    |> andThen
                        (\_ ->
                            decodePolicy
                                |> andThen
                                    (\policy ->
                                        token
                                            |> andThen
                                                (\_ ->
                                                    decodeValue
                                                        |> Bytes.Decode.map
                                                            (\value ->
                                                                Network
                                                                    { first = firstWeights first
                                                                    , globals = globals
                                                                    , blocks = blocks
                                                                    , tip = tip
                                                                    , policy = policy
                                                                    , value = value
                                                                    }
                                                            )
                                                )
                                    )
                        )
            )


andThen : (a -> Bytes.Decode.Decoder b) -> Bytes.Decode.Decoder a -> Bytes.Decode.Decoder b
andThen =
    Bytes.Decode.andThen


decodeBlock : Bytes.Decode.Decoder Block
decodeBlock =
    token
        |> andThen
            (\kind ->
                -- the block's name
                token
                    |> andThen
                        (\_ ->
                            batchNorm
                                |> andThen
                                    (\entryNorm ->
                                        activation
                                            |> andThen
                                                (\_ ->
                                                    conv
                                                        |> andThen
                                                            (\entryConv ->
                                                                if kind == "gpool_block" then
                                                                    decodePooled entryNorm entryConv

                                                                else
                                                                    decodePlain entryNorm entryConv
                                                            )
                                                )
                                    )
                        )
            )


decodePlain : Affine -> Conv -> Bytes.Decode.Decoder Block
decodePlain entryNorm entryConv =
    secondHalf
        |> Bytes.Decode.map
            (\( exitNorm, exitConv ) ->
                Plain { entryNorm = entryNorm, entryConv = kernel entryConv, exitNorm = exitNorm, exitConv = exitConv }
            )


decodePooled : Affine -> Conv -> Bytes.Decode.Decoder Block
decodePooled entryNorm entryConv =
    conv
        |> andThen
            (\poolConv ->
                batchNorm
                    |> andThen
                        (\poolNorm ->
                            activation
                                |> andThen
                                    (\_ ->
                                        matrix
                                            |> andThen
                                                (\poolMul ->
                                                    secondHalf
                                                        |> Bytes.Decode.map
                                                            (\( exitNorm, exitConv ) ->
                                                                Pooled
                                                                    { entryNorm = entryNorm
                                                                    , entryConv = kernel entryConv
                                                                    , poolConv = kernel poolConv
                                                                    , poolNorm = poolNorm
                                                                    , poolMul = poolMul
                                                                    , exitNorm = exitNorm
                                                                    , exitConv = exitConv
                                                                    }
                                                            )
                                                )
                                    )
                        )
            )


{-| The end of every block: a normalization and a convolution.
-}
secondHalf : Bytes.Decode.Decoder ( Affine, List Nine )
secondHalf =
    batchNorm
        |> andThen
            (\exitNorm ->
                activation
                    |> andThen
                        (\_ ->
                            conv |> Bytes.Decode.map (\exitConv -> ( exitNorm, kernel exitConv ))
                        )
            )


decodePolicy : Bytes.Decode.Decoder PolicyHead
decodePolicy =
    conv
        |> andThen
            (\first ->
                conv
                    |> andThen
                        (\poolConv ->
                            batchNorm
                                |> andThen
                                    (\poolNorm ->
                                        activation
                                            |> andThen (\_ -> policyEnd first poolConv poolNorm)
                                    )
                        )
            )


policyEnd : Conv -> Conv -> Affine -> Bytes.Decode.Decoder PolicyHead
policyEnd first poolConv poolNorm =
    matrix
        |> andThen
            (\poolMul ->
                batchNorm
                    |> andThen
                        (\norm ->
                            activation
                                |> andThen
                                    (\_ ->
                                        conv
                                            |> andThen
                                                (\final ->
                                                    matrix
                                                        |> Bytes.Decode.map
                                                            (\pass ->
                                                                { conv = oneByOne first
                                                                , poolConv = oneByOne poolConv
                                                                , poolNorm = poolNorm
                                                                , poolMul = poolMul
                                                                , norm = norm
                                                                , final = firstRow (oneByOne final)
                                                                , pass = firstRow pass
                                                                }
                                                            )
                                                )
                                    )
                        )
            )


decodeValue : Bytes.Decode.Decoder ValueHead
decodeValue =
    conv
        |> andThen
            (\first ->
                batchNorm
                    |> andThen
                        (\norm ->
                            activation
                                |> andThen
                                    (\_ ->
                                        matrix
                                            |> andThen
                                                (\hidden ->
                                                    biases
                                                        |> andThen
                                                            (\hiddenBias ->
                                                                activation
                                                                    |> andThen
                                                                        (\_ -> valueEnd first norm hidden hiddenBias)
                                                            )
                                                )
                                    )
                        )
            )


valueEnd : Conv -> Affine -> List Vec -> List Float -> Bytes.Decode.Decoder ValueHead
valueEnd first norm hidden hiddenBias =
    matrix
        |> andThen
            (\outcome ->
                biases
                    |> andThen
                        (\outcomeBias ->
                            matrix
                                |> andThen
                                    (\score ->
                                        biases
                                            |> andThen
                                                (\scoreBias ->
                                                    conv
                                                        |> Bytes.Decode.map
                                                            (\ownership ->
                                                                { conv = oneByOne first
                                                                , norm = norm
                                                                , hidden = hidden
                                                                , hiddenBias = vec hiddenBias
                                                                , outcome = outcome
                                                                , outcomeBias = outcomeBias
                                                                , score = score
                                                                , scoreBias = scoreBias
                                                                , ownership = firstRow (oneByOne ownership)
                                                                }
                                                            )
                                                )
                                    )
                        )
            )


firstRow : List Vec -> Vec
firstRow rows =
    case rows of
        row :: _ ->
            row

        [] ->
            NoVec


{-| A convolution as the file has it: by row, column, input channel and output channel.
-}
type alias Conv =
    { height : Int
    , width : Int
    , inputs : Int
    , outputs : Int
    , weights : FlatArray Float
    }


weight : FlatArray Float -> Int -> Float
weight weights index =
    case FlatArray.get index weights of
        Just value ->
            value

        Nothing ->
            0


{-| For each output channel, a Vec of its weights for each input, `offset` rows of the file in.
-}
column : Conv -> Int -> Int -> Vec
column layer offset output =
    vec
        (List.map
            (\input -> weight layer.weights (((offset * layer.inputs) + input) * layer.outputs + output))
            (List.range 0 (layer.inputs - 1))
        )


kernel : Conv -> List Nine
kernel layer =
    List.map
        (\output ->
            Nine
                (column layer 0 output)
                (column layer 1 output)
                (column layer 2 output)
                (column layer 3 output)
                (column layer 4 output)
                (column layer 5 output)
                (column layer 6 output)
                (column layer 7 output)
                (column layer 8 output)
        )
        (List.range 0 (layer.outputs - 1))


{-| The rows of weights of a 1x1 convolution, one for each output channel.
-}
oneByOne : Conv -> List Vec
oneByOne layer =
    List.map (column layer 0) (List.range 0 (layer.outputs - 1))


{-| For each of the 5x5 offsets and then each input plane, the weights for every output channel.
-}
firstWeights : Conv -> FlatArray Vec
firstWeights layer =
    FlatArray.initialize (layer.height * layer.width * layer.inputs)
        (\index ->
            vec
                (List.map
                    (\output -> weight layer.weights (index * layer.outputs + output))
                    (List.range 0 (layer.outputs - 1))
                )
        )


conv : Bytes.Decode.Decoder Conv
conv =
    token
        |> andThen
            (\_ ->
                numbers 6
                    |> andThen
                        (\dimensions ->
                            case dimensions of
                                [ height, width, inputs, outputCount, _, _ ] ->
                                    floats (height * width * inputs * outputCount)
                                        |> Bytes.Decode.map
                                            (\values ->
                                                { height = height
                                                , width = width
                                                , inputs = inputs
                                                , outputs = outputCount
                                                , weights = FlatArray.fromList values
                                                }
                                            )

                                _ ->
                                    Bytes.Decode.fail
                        )
            )


{-| A matrix multiplication's weights (the file has them by input, then output), as a row for
each output.
-}
matrix : Bytes.Decode.Decoder (List Vec)
matrix =
    token
        |> andThen
            (\_ ->
                numbers 2
                    |> andThen
                        (\dimensions ->
                            case dimensions of
                                [ inputs, outputCount ] ->
                                    floats (inputs * outputCount)
                                        |> Bytes.Decode.map
                                            (\values ->
                                                let
                                                    weights =
                                                        FlatArray.fromList values
                                                in
                                                List.map
                                                    (\output ->
                                                        vec
                                                            (List.map
                                                                (\input ->
                                                                    weight weights (input * outputCount + output)
                                                                )
                                                                (List.range 0 (inputs - 1))
                                                            )
                                                    )
                                                    (List.range 0 (outputCount - 1))
                                            )

                                _ ->
                                    Bytes.Decode.fail
                        )
            )


biases : Bytes.Decode.Decoder (List Float)
biases =
    token
        |> andThen
            (\_ ->
                numbers 1
                    |> andThen (\count -> floats (List.sum count))
            )


activation : Bytes.Decode.Decoder String
activation =
    token


batchNorm : Bytes.Decode.Decoder Affine
batchNorm =
    token
        |> andThen
            (\_ ->
                -- channels, epsilon, whether it has a scale, whether it has a bias
                repeat 4 token
                    |> andThen
                        (\fields ->
                            case fields of
                                [ channels, epsilon, hasScale, hasBias ] ->
                                    let
                                        count =
                                            Maybe.withDefault 0 (String.toInt channels)

                                        part present default =
                                            if present == "1" then
                                                floats count

                                            else
                                                Bytes.Decode.succeed (List.repeat count default)
                                    in
                                    Bytes.Decode.map4
                                        (toAffine (Maybe.withDefault 0 (String.toFloat epsilon)))
                                        (floats count)
                                        (floats count)
                                        (part hasScale 1)
                                        (part hasBias 0)

                                _ ->
                                    Bytes.Decode.fail
                        )
            )


toAffine : Float -> List Float -> List Float -> List Float -> List Float -> Affine
toAffine epsilon mean variance scale bias =
    let
        mult =
            List.map2 (\s v -> s / sqrt (v + epsilon)) scale variance
    in
    { mult = vec mult
    , add = vec (List.map3 (\b m k -> b - m * k) bias mean mult)
    }


repeat : Int -> Bytes.Decode.Decoder a -> Bytes.Decode.Decoder (List a)
repeat count item =
    Bytes.Decode.loop ( count, [] )
        (\( left, done ) ->
            if left <= 0 then
                Bytes.Decode.succeed (Bytes.Decode.Done (List.reverse done))

            else
                item |> Bytes.Decode.map (\value -> Bytes.Decode.Loop ( left - 1, value :: done ))
        )


numbers : Int -> Bytes.Decode.Decoder (List Int)
numbers count =
    repeat count token
        |> Bytes.Decode.map (List.filterMap String.toInt)


{-| The next word of the file's text, past spaces and newlines.
-}
token : Bytes.Decode.Decoder String
token =
    Bytes.Decode.loop []
        (\chars ->
            Bytes.Decode.unsignedInt8
                |> Bytes.Decode.map
                    (\byte ->
                        if byte == 32 || byte == 10 then
                            if List.isEmpty chars then
                                Bytes.Decode.Loop []

                            else
                                Bytes.Decode.Done (String.fromList (List.reverse chars))

                        else
                            Bytes.Decode.Loop (Char.fromCode byte :: chars)
                    )
        )


{-| A block of 32 bit floats, after the newline and "@BIN@" that come before them.
-}
floats : Int -> Bytes.Decode.Decoder (List Float)
floats count =
    Bytes.Decode.loop ()
        (\() ->
            Bytes.Decode.unsignedInt8
                |> Bytes.Decode.map
                    (\byte ->
                        if byte == 32 || byte == 10 then
                            Bytes.Decode.Loop ()

                        else
                            Bytes.Decode.Done ()
                    )
        )
        |> andThen (\() -> Bytes.Decode.bytes 4)
        |> andThen (\_ -> repeat count (Bytes.Decode.float32 Bytes.LE))
