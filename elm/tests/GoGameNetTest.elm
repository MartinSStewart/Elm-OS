module GoGameNetTest exposing (suite)

{-| The Go app's neural network (GoGame.Net, fed by GoGame.Bot), against what KataGo itself
(version 1.19) said about the same positions: the raw network output, under Chinese and
Japanese rules. They are the same up to rounding.
-}

import Assets.GoGame
import Expect
import GoGame.Bot
import GoGame.Rules
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Go: the neural network says what KataGo says"
        (List.map position
            [ { name = "after three moves"
              , rules = GoGame.Rules.Chinese
              , komi = 7.5
              , handicap = 0
              , moves = "d12 k10 d4"
              , blackWins = 0.4037
              , blackLead = -3.332
              , policy = [ ( "k4", 0.6617 ), ( "k3", 0.1025 ), ( "l4", 0.0855 ), ( "d10", 0.0303 ), ( "c10", 0.0251 ) ]
              , ownership =
                    [ 43
                    , 46
                    , 47
                    , 54
                    , 30
                    , 28
                    , 17
                    , 2
                    , -4
                    , -7
                    , -11
                    , -11
                    , -11
                    , 36
                    , 35
                    , 37
                    , 62
                    , 39
                    , 27
                    , 18
                    , 5
                    , -8
                    , -13
                    , -17
                    , -8
                    , -8
                    , 18
                    , 23
                    , 17
                    , 19
                    , 21
                    , 12
                    , 6
                    , -6
                    , -27
                    , -34
                    , -12
                    , -12
                    , -10
                    , 13
                    , 14
                    , 7
                    , 14
                    , 8
                    , -1
                    , -2
                    , -13
                    , -22
                    , -73
                    , -37
                    , -17
                    , -8
                    , 7
                    , 8
                    , 10
                    , 9
                    , 7
                    , 4
                    , -1
                    , -13
                    , -16
                    , -28
                    , -31
                    , -11
                    , -9
                    , 7
                    , 6
                    , 11
                    , 6
                    , 6
                    , 3
                    , 0
                    , -5
                    , -13
                    , -16
                    , -11
                    , -5
                    , -9
                    , 9
                    , 10
                    , 20
                    , 15
                    , 9
                    , 6
                    , 2
                    , 0
                    , -4
                    , -11
                    , -7
                    , -8
                    , -6
                    , 15
                    , 13
                    , 20
                    , 21
                    , 10
                    , 9
                    , 6
                    , 2
                    , -4
                    , -6
                    , -5
                    , -7
                    , -4
                    , 20
                    , 22
                    , 27
                    , 39
                    , 21
                    , 12
                    , 7
                    , 1
                    , -15
                    , -21
                    , -17
                    , -10
                    , -2
                    , 22
                    , 25
                    , 42
                    , 85
                    , 36
                    , 18
                    , 14
                    , 0
                    , -16
                    , -35
                    , -26
                    , -7
                    , 3
                    , 20
                    , 27
                    , 27
                    , 41
                    , 32
                    , 11
                    , 15
                    , -1
                    , -12
                    , -26
                    , -6
                    , -8
                    , 6
                    , 19
                    , 18
                    , 26
                    , 21
                    , 21
                    , 10
                    , 11
                    , 4
                    , -7
                    , -8
                    , -6
                    , -6
                    , 1
                    , 22
                    , 23
                    , 21
                    , 15
                    , 14
                    , 11
                    , 8
                    , 6
                    , 5
                    , 5
                    , 6
                    , 3
                    , 5
                    ]
              }
            , { name = "in the opening"
              , rules = GoGame.Rules.Chinese
              , komi = 7.5
              , handicap = 0
              , moves = "k10 e5 n8 l4 d10 h2 d4 n6 f10 e6 a3 c10 k6 h13 a7 b1 k1 m4 d13 j3 c9 b3"
              , blackWins = 0.5108
              , blackLead = 2.586
              , policy = [ ( "b4", 0.5901 ), ( "g3", 0.0655 ), ( "c5", 0.0495 ), ( "c6", 0.0447 ), ( "l8", 0.0281 ) ]
              , ownership =
                    [ 58
                    , 57
                    , 53
                    , 44
                    , 43
                    , 38
                    , 41
                    , 13
                    , 26
                    , 16
                    , 22
                    , 38
                    , 31
                    , 53
                    , 56
                    , 47
                    , 61
                    , 38
                    , 39
                    , 40
                    , 32
                    , 29
                    , 19
                    , 27
                    , 32
                    , 33
                    , 54
                    , 61
                    , 53
                    , 48
                    , 52
                    , 46
                    , 42
                    , 20
                    , 34
                    , 41
                    , 22
                    , 32
                    , 35
                    , 48
                    , 55
                    , 27
                    , 84
                    , 53
                    , 88
                    , 33
                    , 28
                    , 37
                    , 89
                    , 43
                    , 38
                    , 28
                    , 44
                    , 49
                    , 73
                    , 24
                    , 36
                    , 35
                    , 28
                    , 22
                    , 34
                    , 34
                    , 35
                    , 33
                    , 35
                    , 51
                    , 38
                    , 14
                    , 18
                    , 14
                    , 9
                    , 11
                    , 9
                    , 25
                    , 27
                    , 22
                    , 14
                    , 17
                    , 37
                    , 24
                    , 7
                    , -2
                    , -16
                    , -6
                    , -1
                    , 4
                    , 19
                    , 25
                    , 5
                    , -8
                    , -6
                    , 25
                    , 5
                    , 9
                    , -16
                    , -76
                    , -28
                    , -9
                    , -1
                    , 2
                    , 56
                    , -9
                    , -20
                    , -64
                    , 25
                    , 10
                    , 7
                    , -11
                    , -75
                    , -38
                    , -25
                    , -23
                    , -13
                    , -12
                    , -28
                    , -57
                    , -61
                    , 22
                    , 35
                    , -2
                    , 38
                    , -27
                    , -37
                    , -32
                    , -26
                    , -40
                    , -54
                    , -95
                    , -94
                    , -75
                    , 4
                    , -50
                    , -24
                    , -13
                    , -22
                    , -32
                    , -33
                    , -50
                    , -91
                    , -78
                    , -81
                    , -84
                    , -82
                    , -6
                    , -33
                    , -10
                    , -31
                    , -30
                    , -44
                    , -43
                    , -86
                    , -75
                    , -70
                    , -76
                    , -81
                    , -81
                    , -51
                    , -54
                    , -35
                    , -35
                    , -36
                    , -43
                    , -52
                    , -65
                    , -67
                    , -64
                    , -73
                    , -80
                    , -77
                    ]
              }
            , { name = "late in a long game"
              , rules = GoGame.Rules.Chinese
              , komi = 7.5
              , handicap = 0
              , moves = "k10 b10 d4 k4 d11 d10 c11 e10 c10 b7 c9 d7 b11 b4 h3 f3 f4 e3 e4 l6 l5 k5 d3 h11 f1 k12 l7 l1 e2 m6 l11 l12 m7 n13 k6 m5 j6 e11 l3 k3 l4 k13 m4 c2 b3 c3 c4 b2 b5 n10 a4 g5 h5 g4 g3 h4 g6 a1 e8 d8 f7 d9 b9 f5 m12 m11 m10 n12 n11 l2"
              , blackWins = 0.9994
              , blackLead = 60.703
              , policy = [ ( "n6", 0.3199 ), ( "n5", 0.3071 ), ( "m2", 0.2497 ), ( "n4", 0.0469 ), ( "m3", 0.0264 ) ]
              , ownership =
                    [ 83
                    , 79
                    , 53
                    , 32
                    , -10
                    , -42
                    , -49
                    , -68
                    , -58
                    , -81
                    , -17
                    , -9
                    , -35
                    , 83
                    , 88
                    , 76
                    , 14
                    , -27
                    , -52
                    , -51
                    , -51
                    , -46
                    , -73
                    , -83
                    , 36
                    , -2
                    , 93
                    , 99
                    , 98
                    , 96
                    , -73
                    , -50
                    , -40
                    , -67
                    , 15
                    , -19
                    , 81
                    , 8
                    , 12
                    , 87
                    , 86
                    , 97
                    , -68
                    , -70
                    , -25
                    , -8
                    , 2
                    , 5
                    , 95
                    , 62
                    , 76
                    , 33
                    , 72
                    , 99
                    , 98
                    , -73
                    , -12
                    , -10
                    , -2
                    , 3
                    , 21
                    , 60
                    , 74
                    , 71
                    , 70
                    , 20
                    , -1
                    , -10
                    , -70
                    , 65
                    , 27
                    , 10
                    , 29
                    , 49
                    , 65
                    , 86
                    , 87
                    , 84
                    , 3
                    , -64
                    , -17
                    , -78
                    , -14
                    , 91
                    , 49
                    , 45
                    , 68
                    , 94
                    , 100
                    , 100
                    , 95
                    , 25
                    , 18
                    , 0
                    , -3
                    , -10
                    , 14
                    , 94
                    , 72
                    , 99
                    , 99
                    , 86
                    , 93
                    , 97
                    , 66
                    , 99
                    , 54
                    , 36
                    , 20
                    , -34
                    , -46
                    , 83
                    , 42
                    , 37
                    , 98
                    , 96
                    , 95
                    , 97
                    , 92
                    , 99
                    , 99
                    , 99
                    , 99
                    , -36
                    , 12
                    , 42
                    , 13
                    , 97
                    , 98
                    , 69
                    , 80
                    , 97
                    , 69
                    , 100
                    , 96
                    , 94
                    , 98
                    , 95
                    , 27
                    , 16
                    , 93
                    , 56
                    , 63
                    , 80
                    , 67
                    , 76
                    , 90
                    , 100
                    , 97
                    , 90
                    , 57
                    , 15
                    , 22
                    , 15
                    , 33
                    , 40
                    , 62
                    , 87
                    , 81
                    , 76
                    , 87
                    , 99
                    , 78
                    , 51
                    , 38
                    , 38
                    , 21
                    , 26
                    , 33
                    ]
              }
            , { name = "with little left to play"
              , rules = GoGame.Rules.Chinese
              , komi = 7.5
              , handicap = 0
              , moves = "k10 d10 k4 d4 c11 c10 d11 e10 m9 e11 l5 h3 c3 c4 d3 e4 e3 f4 f3 k1 g4 l3 n7 k3 g11 f12 g12 g3 b4 b5 h4 d7 b3 g9 m4 m3 d12 e12 b10 b9 b12 a10 b11 c13 d13 a11 a12 a3 a9 a4 a2 a5 b1 a10 b13 l4 k5 j11 h10 f11 h9 k11 l10 m11 l11 l12 m12 m13 k6 n12 c6 c5 d6 e6 a8 b8 a7 b7 a11 g8 f6 f7 e5 e7 f5 d5 b6 c7 a6 j7 m5 k8 l8 j10 j9 k9 h7 h8 j8 k7 l7 g10 j5 g2 n2 n3 f2 j3 g7 h6 g6 j6 h5 h11 m10 n4 n5 g1 e13 f13"
              , blackWins = 0.0015
              , blackLead = -6.418
              , policy = [ ( "f1", 0.3535 ), ( "n10", 0.2394 ), ( "l9", 0.1759 ), ( "j9", 0.0449 ), ( "j4", 0.0235 ) ]
              , ownership =
                    [ 99
                    , 100
                    , 99
                    , 100
                    , 100
                    , -99
                    , -99
                    , -99
                    , -99
                    , -100
                    , -100
                    , -100
                    , -100
                    , 100
                    , 100
                    , 99
                    , 100
                    , -100
                    , -100
                    , -99
                    , -99
                    , -99
                    , -99
                    , -100
                    , -100
                    , -99
                    , 99
                    , 100
                    , 100
                    , 100
                    , -100
                    , -100
                    , -98
                    , -100
                    , -100
                    , -100
                    , 99
                    , -99
                    , -42
                    , 99
                    , 99
                    , -100
                    , -100
                    , -100
                    , -100
                    , -100
                    , -99
                    , -100
                    , 99
                    , 100
                    , 100
                    , 50
                    , 99
                    , -100
                    , -100
                    , -99
                    , -100
                    , -100
                    , -100
                    , -100
                    , -100
                    , -99
                    , 56
                    , 100
                    , 96
                    , 100
                    , -100
                    , -100
                    , -100
                    , -99
                    , -100
                    , -100
                    , -100
                    , -100
                    , -100
                    , 100
                    , 97
                    , 98
                    , 100
                    , -100
                    , -100
                    , -100
                    , -100
                    , -100
                    , 100
                    , 100
                    , -100
                    , -100
                    , 99
                    , 98
                    , 99
                    , 100
                    , 100
                    , 100
                    , 100
                    , -100
                    , 100
                    , 100
                    , -100
                    , -100
                    , 100
                    , 99
                    , 99
                    , 99
                    , 99
                    , 99
                    , 99
                    , 98
                    , 99
                    , 100
                    , 99
                    , 100
                    , 100
                    , 100
                    , 99
                    , 100
                    , 100
                    , 99
                    , 100
                    , 99
                    , 98
                    , 98
                    , 98
                    , 100
                    , 100
                    , -13
                    , 100
                    , -100
                    , 100
                    , -100
                    , 99
                    , 100
                    , 100
                    , 100
                    , 100
                    , 100
                    , -100
                    , -100
                    , -99
                    , -99
                    , -100
                    , -100
                    , -100
                    , 100
                    , 99
                    , 98
                    , 97
                    , 98
                    , 100
                    , -99
                    , -100
                    , -99
                    , -99
                    , -99
                    , -99
                    , -98
                    , 99
                    , 100
                    , 99
                    , 98
                    , 96
                    , 11
                    , -99
                    , -100
                    , -98
                    , -100
                    , -98
                    , -99
                    , -99
                    ]
              }
            , { name = "Japanese rules, a head start of two"
              , rules = GoGame.Rules.Japanese
              , komi = 0.5
              , handicap = 2
              , moves = "f3 g8 d10 n7 n5 k3 c2 n3 h4 f7 k5 e3 e2 f4 n4 l1 a5 b9 c6 g3 g12 k7 b11 m1 j2 d3 d8 c12 j13 b6 g13 e12 f13 g11 f11 j10 a13 m13 m9 k13 b1 c11 j4 l5 m2"
              , blackWins = 0.9977
              , blackLead = 63.536
              , policy = [ ( "m3", 0.1948 ), ( "l4", 0.1941 ), ( "l6", 0.1259 ), ( "k4", 0.0906 ), ( "m4", 0.0589 ) ]
              , ownership =
                    [ 28
                    , 67
                    , 62
                    , 64
                    , 52
                    , 10
                    , -3
                    , 41
                    , 8
                    , 48
                    , 51
                    , 48
                    , 43
                    , 65
                    , 60
                    , 77
                    , 63
                    , 68
                    , 34
                    , 13
                    , 39
                    , 34
                    , 28
                    , 47
                    , 48
                    , 51
                    , 61
                    , 20
                    , 84
                    , 22
                    , 31
                    , 9
                    , 54
                    , 34
                    , 54
                    , 54
                    , 57
                    , 47
                    , 49
                    , 56
                    , 57
                    , 10
                    , -28
                    , 37
                    , 39
                    , 42
                    , 58
                    , 96
                    , 97
                    , 60
                    , 52
                    , 45
                    , 40
                    , 58
                    , 15
                    , 16
                    , 31
                    , 47
                    , 57
                    , 67
                    , 74
                    , 71
                    , 55
                    , 20
                    , 29
                    , 4
                    , 16
                    , 14
                    , -7
                    , 34
                    , 53
                    , 95
                    , 65
                    , 63
                    , 67
                    , 59
                    , 43
                    , 35
                    , -1
                    , -11
                    , 20
                    , 19
                    , 19
                    , 88
                    , 53
                    , 48
                    , 54
                    , 89
                    , 45
                    , 21
                    , 37
                    , -1
                    , 28
                    , -29
                    , 13
                    , 40
                    , 42
                    , 24
                    , 26
                    , 29
                    , 33
                    , 21
                    , 31
                    , 51
                    , -38
                    , -4
                    , 2
                    , 17
                    , 44
                    , 48
                    , 27
                    , 26
                    , 33
                    , -17
                    , 69
                    , 35
                    , 3
                    , -8
                    , -8
                    , 10
                    , 75
                    , 66
                    , 87
                    , 2
                    , -44
                    , -42
                    , 15
                    , -10
                    , 36
                    , 19
                    , -29
                    , -9
                    , -2
                    , 69
                    , 80
                    , 5
                    , 69
                    , 8
                    , 8
                    , 43
                    , 24
                    , 16
                    , 41
                    , -52
                    , -40
                    , -54
                    , 6
                    , -18
                    , -2
                    , 18
                    , 21
                    , -35
                    , 0
                    , 30
                    , 7
                    , 15
                    , -52
                    , -57
                    , -27
                    , -8
                    , -14
                    , 17
                    , 12
                    , 18
                    , 10
                    , 17
                    , 41
                    , 21
                    , 25
                    ]
              }
            , { name = "Japanese rules, late in a game"
              , rules = GoGame.Rules.Japanese
              , komi = 6.5
              , handicap = 0
              , moves = "d1 h2 k4 k10 n5 h6 m13 m5 m4 f10 a7 c13 m7 g13 l12 l1 e4 g4 h13 j3 n10 b13 d3 f3 k11 a13 d11 c4 a12 e1 k1 e3 c10 n11 b9 m8 l11 l6 n12 e8 j4 l7 l3 m2 c9 f2 c8 f9 l2 m10 d4 k3 b4 b10 f8 c3 b5 j13 n1 g1 e13 h7 k6 g5 e10 l5 a1 k5 d2 f12 e9 m1 g11 h3 d13 c7 g3 k7 d5 h8 h11 n2 d12 g8 f4 j9 g9 j2 a5 a2 m9 h5 g6 k9 j6 m6 c6 e12 l13 a9"
              , blackWins = 0.9575
              , blackLead = 8.272
              , policy = [ ( "f7", 0.5027 ), ( "f11", 0.1889 ), ( "l10", 0.1174 ), ( "m11", 0.0725 ), ( "n3", 0.0303 ) ]
              , ownership =
                    [ 96
                    , 97
                    , 96
                    , 99
                    , 98
                    , 85
                    , 76
                    , 85
                    , 76
                    , 92
                    , 99
                    , 99
                    , 97
                    , 98
                    , 97
                    , 98
                    , 99
                    , 64
                    , 61
                    , 92
                    , 73
                    , 92
                    , 87
                    , 99
                    , 90
                    , 97
                    , 90
                    , 97
                    , 94
                    , 99
                    , 78
                    , 66
                    , 97
                    , 94
                    , 31
                    , 98
                    , 93
                    , 61
                    , 31
                    , 91
                    , 79
                    , 99
                    , 92
                    , 99
                    , 14
                    , 52
                    , 6
                    , -15
                    , -95
                    , 28
                    , -65
                    , 24
                    , 88
                    , 99
                    , 99
                    , 81
                    , 98
                    , -39
                    , 33
                    , -52
                    , -99
                    , -99
                    , -61
                    , -8
                    , -47
                    , 98
                    , 95
                    , 98
                    , 65
                    , -8
                    , 43
                    , -93
                    , -99
                    , -95
                    , -93
                    , -81
                    , -95
                    , -57
                    , 99
                    , 94
                    , 62
                    , 50
                    , 21
                    , 49
                    , -49
                    , -100
                    , -97
                    , -100
                    , -100
                    , -92
                    , -94
                    , 96
                    , 96
                    , 98
                    , 62
                    , 13
                    , 10
                    , -18
                    , -100
                    , -94
                    , -93
                    , -100
                    , -100
                    , -93
                    , 99
                    , 100
                    , 94
                    , 99
                    , 60
                    , -6
                    , -99
                    , -100
                    , -98
                    , -100
                    , -99
                    , -100
                    , -91
                    , 97
                    , 99
                    , 92
                    , 99
                    , 99
                    , 97
                    , -100
                    , -96
                    , -95
                    , -95
                    , -97
                    , -91
                    , -92
                    , 93
                    , 95
                    , 93
                    , 99
                    , -95
                    , -98
                    , -97
                    , -100
                    , -100
                    , -99
                    , -90
                    , -92
                    , -95
                    , 90
                    , 93
                    , 93
                    , 98
                    , 17
                    , -99
                    , -96
                    , -100
                    , -100
                    , -96
                    , -88
                    , -95
                    , -92
                    , 95
                    , 87
                    , 92
                    , 98
                    , -70
                    , -84
                    , -100
                    , -97
                    , -94
                    , -91
                    , -95
                    , -96
                    , -94
                    ]
              }
            ]
        )


type alias Case =
    { name : String
    , rules : GoGame.Rules.Ruleset
    , komi : Float
    , handicap : Int
    , -- Such as "d4 k10 pass", the first move first.
      moves : String
    , blackWins : Float
    , blackLead : Float
    , -- The likeliest moves and how likely they are.
      policy : List ( String, Float )
    , -- For each point, by row, from -100 (White's) to 100 (Black's).
      ownership : List Int
    }


position : Case -> Test
position expected =
    Test.test expected.name
        (\() ->
            case GoGame.Bot.judge Assets.GoGame.katago_b6c96_bin (job expected) of
                Just analysis ->
                    let
                        probability : String -> Float
                        probability text =
                            List.filterMap
                                (\( found, chance ) ->
                                    if found == move text then
                                        Just chance

                                    else
                                        Nothing
                                )
                                analysis.moves
                                |> List.sum

                        worstOwnership : Float
                        worstOwnership =
                            List.map2 (\found wanted -> abs (found * 100 - toFloat wanted))
                                analysis.ownership
                                expected.ownership
                                |> List.maximum
                                |> Maybe.withDefault 100
                    in
                    Expect.all
                        [ \_ -> Expect.within (Expect.Absolute 0.005) expected.blackWins analysis.blackWins
                        , \_ -> Expect.within (Expect.Absolute 0.05) expected.blackLead analysis.blackLead
                        , \_ ->
                            Expect.within (Expect.Absolute 0.005)
                                (List.sum (List.map Tuple.second expected.policy))
                                (List.sum (List.map (\( text, _ ) -> probability text) expected.policy))
                        , \_ ->
                            List.map (\( text, _ ) -> move text) expected.policy
                                |> Expect.equal
                                    (List.take (List.length expected.policy) (List.map Tuple.first analysis.moves))
                        , \_ -> List.length analysis.ownership |> Expect.equal (List.length expected.ownership)
                        , \_ -> worstOwnership |> Expect.lessThan 1.5
                        ]
                        ()

                Nothing ->
                    Expect.fail "The network's file couldn't be read."
        )


job : Case -> GoGame.Bot.Job
job expected =
    { rules = expected.rules
    , handicap = expected.handicap
    , moves = List.map move (String.words expected.moves)
    , komi = expected.komi
    }


{-| From "d4" or "pass".
-}
move : String -> GoGame.Rules.Move
move text =
    case String.uncons text of
        Just ( letter, row ) ->
            case String.toInt row of
                Just number ->
                    let
                        code =
                            Char.toCode letter - Char.toCode 'a'

                        -- The columns' letters skip i.
                        column =
                            if code > 8 then
                                code - 1

                            else
                                code
                    in
                    GoGame.Rules.Play (GoGame.Rules.point column (GoGame.Rules.size - number))

                Nothing ->
                    GoGame.Rules.Pass

        Nothing ->
            GoGame.Rules.Pass
