module OpusTest exposing (suite)

{-| Opus packets from a real at-chat call, against what libopus 1.5.2 (opus_decode_float) made of them.
-}

import Bytes exposing (Bytes)
import Bytes.Encode
import Expect
import Hex
import Opus
import Test exposing (Test)


fromHex : String -> Bytes
fromHex hex =
    String.toList hex
        |> pairs
        |> List.map
            (\pair -> Hex.fromString (String.fromList pair) |> Result.withDefault 0 |> Bytes.Encode.unsignedInt8)
        |> Bytes.Encode.sequence
        |> Bytes.Encode.encode


pairs : List Char -> List (List Char)
pairs chars =
    case chars of
        a :: b :: rest ->
            [ a, b ] :: pairs rest

        _ ->
            []


{-| Each packet, the loudness libopus decoded it to (root mean square), and four of its samples.
-}
packets : List { packet : String, rms : Float, samples : List Float }
packets =
    [ { packet = "f86fee115901678aa140c1bea1c1057fe65580beb7abb3c581f8cc750142e7ad1bee271b6948ad50f82a0b6b862e3cb44d3cd5c8503244c98ef170c618494b3cf6d6275501455d31316bdcb5ff5c91472ab9adc4ec5db2acc0ef36bf89a89a9b33ac6b5cc209bbed20e944063b2dc1ef031433c5bcdb2a85ce992a23cdaf8313631ee5fa68d4d17cff4d4135c267898c1dcbd6d4365ad9cf1b10fdafd634efa4a5ead0"
      , rms = 2.1187340601975447e-07
      , samples = [ 3.7481801516692226e-12, -2.6359003868492437e-07, -1.882243338968692e-07, 1.2891437961570773e-07 ]
      }
    , { packet = "f8ff52f192ea3045b366079afb2dd3add1fd33c34c3828dda05b78351a8ae977ff84ada454d48436ececc7ed7ecca588eeb41791eae049540088071a352777957fd7155a2a3d4f4b20288edeee148c51e937fdb329a0ebe381ee7d591b4caef79cc63c1fbc1292c1009e633b04b3d7c32241011edcc7061ae74e398f02bf9e51c0d88d1bd5c42db110979e175070fbcfefc956508cebc467abea204cabbf2c"
      , rms = 1.303053825774514e-07
      , samples = [ 1.2968625640041864e-07, 1.4852710705781647e-07, -2.2072630656566616e-07, 7.243828292757826e-08 ]
      }
    , { packet = "f87fdea35c620dd0f497a7d6cfd1ce58ae28e2bc82dbf1c7f8060bfdd380d24ebb4f502f12b9bb0e8af3946fdb39afa4826239b51518288233877112589c0d206def027df9411db20e0d7fd023d55ee45fbd0bd2d94efd4797d091845dc6ac000009bb6bce1b937b7bb898c6e055d8813f242f2909fadb87e12adf5fcb30b69aa5742f46630e3954b0c33c4e67bedf023984a53b3d3fa714c38868ed9dd344c954d9305b79cfa3b3"
      , rms = 4.470116603813965e-06
      , samples = [ 7.181922256904727e-08, -2.4754015726102807e-08, 5.079812126496108e-08, -2.320549901924096e-05 ]
      }
    , { packet = "f8bff9c0efe99c69ee4b128333e8c6d22669d7d41907bcc6625ff4f4156141006921e5d41072ef6e11e69f04b91d0dfa9caf984e7c9fad136bf55ea3e7c187f6c6a86c146dec930e576895d50288ae142eac52aeb9c07f09f3125c4436b684deb4457381ec81f0ac67374874b1f96354358091aa2202a4b6da92528bb2d9d6837c591f1a744b5e7efa1be21c679499bd9d5b02c1331d2ca5fe40af0d94576b19e2eea3dedd92467471e0f683b9"
      , rms = 0.35981382430026115
      , samples = [ -1.872223765531089e-05, -9.21766877581831e-06, 0.5704604983329773, 0.5963518619537354 ]
      }
    , { packet = "f8bfc76c6b3aa5db045caa7a93d089698e52a84641b3eb4d33a0161db1fefba66cde6e598ea67727ecf004353f9fc7b14b28cf73bc9d68610b473c18d344083683c1aa132bfdfb591c4985abdc20a7a537a560520ef5758e2d7935013370b7a2a9d064648ba0fe171ef3b48ee712f00fc1be8497042190566b191ebdf5e1648ca9734e59a1555d99e08698d0c5c891baa590c1daa6a653d481eec8edae80f7dae3b152d7cc75b32e64520ec792cac7ffece08f39"
      , rms = 0.2921174397733399
      , samples = [ 0.6372396945953369, -0.22530552744865417, 0.11345271021127701, 0.14744676649570465 ]
      }
    , { packet = "f8ff08d4f33ef07f8f9e783c18f0c01470640de906615d4d0dc6f7aac75b2068f52ecc4689b4e51472cdcafff2aec15ef5382beb50f279a93c68d412c126424a69a0858c1cb460b14ced011db7322022bcc465c6dce8eb778b86b06a7d1a52be683ba9644c4a70f888c720f296fff8326af6038058d2c3c7783c8c008342bc339c1f929186b6f1e5e8a0589e3da787ec4d13e41b8d8da9ced8295c32efded65e1f68b869bbfe3c1184c6d93d2e81db45bd7c635b2a7d121f9d2f8d09b4e014ed59ceccb08e8539749136c91bcbeb7453c544eae56674039565015fca9c13f43e289e97999b22e2f9271dc50e65b31d4be086a722ef5a0f11b63d9ee7"
      , rms = 0.05688222364662352
      , samples = [ 0.14761003851890564, 0.09265340864658356, -0.044892169535160065, -4.0860497392714024e-05 ]
      }
    , { packet = "f8fec7a64184151a087d97e5b02b41bbd8c80dd1f11bfa8767bd8115df9548a7532564c1b4786b75baa3d1e469973d277dbdbc6abdb729d458a837c1ad36221ac769c1fc5525d232977d87d1c47032fa129022b39e769b389cd38e00000c0daddb7ec03af5a3bee9423707bbc88b5a7bf15aea690fcdb9c1294ec8eab07458b0d027dc952779d7d5061cb714867920f5a7d3a3e00e42ea033677068059bd59f7172aca9b8c3856142ef95273fd0685f92456861de53755256ac75071b5935f2c"
      , rms = 0.022502007262767295
      , samples = [ 0.00026067125145345926, -0.02704041451215744, 0.009703547693789005, -0.013807396404445171 ]
      }
    , { packet = "f8fe27322db9a3eaa94baf9047a671abc56a0d821f788ce2b0951092aa14392a9495e084cabc5217a688295ec824e936490a5f7b3e666f5c8b3fd42c6fa30ac889c9475eb60d926db88496c0f86510de7a23daffc739a9096951566fa4f518d8d4144da0ca5194d8e06e4328834b17e52574934dea74c0f92f9ad7ec3e8c324124ce6d41a019ef56d53f916308c0a26c3e8d8cc4c2504e66da8f58fba3f9215f32"
      , rms = 0.015666358089642535
      , samples = [ -0.014244213700294495, -0.030110782012343407, 0.021774355322122574, -0.007980309426784515 ]
      }
    , { packet = "f8ff2b9433d92ea113ee990b90f220aa57cac01e058225d7b0a01ff1e2c6b7327db28a48d131861d3087346c23c9096766d3e323364e7e875a7154ee333f378b96da23885cf7526cd9602c208006c8c432ef77b5ace7aeb3a3052b9ffe99bf61e08ce8821d07bc80e189b72e64070bfeede41cdfeb5757df2df54673bd5896d833bd95c6f42fc9638b25bc4412ee69bbce456ef3909fddad9a760b19eafe8d7f28"
      , rms = 0.009292874536917775
      , samples = [ -0.007821951992809772, 0.0002804284158628434, 0.001395427156239748, 1.6560705262236297e-05 ]
      }
    , { packet = "f8ff37a1883f1fdfb20bd9275b9ba0945d8c7344bd98c9d1ca60a532c07cbb7ae5db21d4146e860cb5d5eb9e90c11d77b5bcaf4d9a85f8fde7f0e78576775c842aabe3a9e9baa76c0ee3c802375b827987e1327c5ebf3439901fa95b9ae09a9b6a16fe3f0825533b9c6017f6891e493a3a08addaa9e95e38ebbc81aea7880635b790682fcf24"
      , rms = 0.006686041472838552
      , samples = [ -4.3845757318194956e-06, 0.007261375896632671, -0.0019510340644046664, 0.011936512775719166 ]
      }
    , { packet = "f8ff37e8a29f97d7f08d65bcedd442cc5936c0ac99e8e2b3298d526d35071de2e6ba542a256ba74a35b9e738703e0b78875295f9f51d9c1c8cf9fdd2b126207b5b18c64ffa99641ad0705265c2db3eb43c579249f887f79779be022b2ea4abebaaf878112be552e7b795ec466aeaba1567fd617db6044bdca66df5c7e16d62fd771b5f29367d1eb5924b12b5a4c00ddd45134ba040e91e24f74110cc948cc87f30"
      , rms = 0.004287694567078339
      , samples = [ 0.011791394092142582, 0.007525026798248291, -0.006304847542196512, 0.0012583284405991435 ]
      }
    , { packet = "f8ff403dea7f5c85e5279fecc05d60c4a2b67ba688bc2b61c28cfc959553d13a70a83ef5bbf6c3b44bb1a2f05a0e8b9e9b8d2e44fa9684e97a54ad0babbf51b5f895091b74661373bf29a71edc68a5ba277a6cb474369f264ae355381aaeddf5e486e80448d1d31b9887ca0a115c82684f93667a1fc5da46467a6e2da8ca993d43cf7d4a9d748224b43460c56320b2524a7e31daf0420c39369063fa386217890aa502fd20e57a3dfd04d2f7da6c7b3041e96883df44835b43139f25"
      , rms = 0.002574383689961499
      , samples = [ 0.0011035612551495433, -0.0012588633690029383, 0.0018395069055259228, -0.0022259498946368694 ]
      }
    ]


suite : Test
suite =
    Test.test "decodes CELT packets like libopus"
        (\_ ->
            List.foldl
                (\expected ( results, decoder ) ->
                    let
                        ( samples, next ) =
                            Opus.decode (fromHex expected.packet) decoder

                        rms : Float
                        rms =
                            sqrt (List.sum (List.map (\s -> s * s) samples) / toFloat (max 1 (List.length samples)))

                        picked : List Float
                        picked =
                            List.filterMap (\i -> List.head (List.drop i samples)) [ 0, 100, 480, 959 ]

                        close : Bool
                        close =
                            List.length samples
                                == 960
                                && abs (rms - expected.rms)
                                <= 0.001
                                * expected.rms
                                + 1.0e-6
                                && List.all identity (List.map2 (\a b -> abs (a - b) <= 1.0e-4) picked expected.samples)
                    in
                    ( { count = List.length samples, got = rms, want = expected.rms, close = close } :: results, next )
                )
                ( [], Opus.init )
                packets
                |> Tuple.first
                |> List.reverse
                |> (\results ->
                        Expect.equal (List.map (\_ -> True) results) (List.map .close results)
                            |> Expect.onFail
                                (String.join
                                    "; "
                                    (List.map
                                        (\r ->
                                            String.fromInt r.count
                                                ++ " samples, rms "
                                                ++ String.fromFloat r.got
                                                ++ " not "
                                                ++ String.fromFloat r.want
                                        )
                                        results
                                    )
                                )
                   )
        )
