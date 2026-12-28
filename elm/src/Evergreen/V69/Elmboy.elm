module Evergreen.V69.Elmboy exposing (..)

{-| A Game Boy emulator: elmboy (<https://github.com/Malax/elmboy>) by Manuel Fuchs (Malax).

Unlike the rest of Elm OS this module is not under the MIT license but elmboy's own, the GNU
Affero General Public License, version 3 or later (licenses/elmboy-LICENSE; see THIRD\_PARTY.md).

Changed for Elm OS in December 2026: elmboy's modules are merged into this one (each is a section
below; a name that two of them had got its section's name in front), what only its web page used
is left out, the RAM's first contents don't come from elm/random, a cartridge has as much RAM as
its header says, cartridges that rumble work (without rumbling), the window layer is drawn from
its own first column, with every line as long as the screen is wide, and the timer and the sound
channels follow the hardware more closely (the timer's restart value, the divider, the wave
channel's pitch and sample order, noise that gets louder, short noise, volume changes during a note).

It is written for speed in places, such as the functions that set one field by listing them all.
The PPU, the timer and the sound are moved on only when something happens in them, not after
every instruction (catchUp), a halted CPU skips to the next such moment, lines are drawn from
pixels packed 16 to an Int, and running an opcode builds no functions.

-}

import Array exposing (Array)
import Bitwise



-- CONSTANTS
-- TYPES
-- UTIL
-- RAM


type RAM
    = RAM (Array Int)


ramInit : Int -> RAM
ramInit size =
    -- Real hardware starts with arbitrary values here. They are made up without Random, so
    -- that Elm OS needs no package for it.
    Array.initialize size (\i -> Bitwise.and 0xFF (Bitwise.shiftRightZfBy 3 ((i + 1) * 40503))) |> RAM


initZero : Int -> RAM
initZero size =
    Array.repeat size 0x00 |> RAM



-- CPU FLAGREGISTER
-- Internal
-- ALU
-- APU CONSTANTS
-- APU NOISECHANNEL


type WidthMode
    = FifteenBit
    | SevenBit


type alias NoiseChannel =
    { bits : Int
    , width : WidthMode
    , clockShift : Int
    , divisor : Int
    , timerCounter : Int
    , enabled : Bool
    , volume : Int
    , lastShiftRegisterOutput : Float

    -- Volume Envelope
    , envelopeStartingVolume : Int
    , envelopeAdd : Bool
    , envelopePeriod : Int
    , envelopeCounter : Int

    -- Length
    , lengthCounter : Int
    , lengthEnabled : Bool
    }


noiseInit : NoiseChannel
noiseInit =
    { bits = 0xFFFF
    , width = FifteenBit
    , clockShift = 0
    , divisor = 8
    , timerCounter = 0
    , enabled = False
    , volume = 0
    , lastShiftRegisterOutput = 0
    , envelopeStartingVolume = 0
    , envelopeAdd = False
    , envelopePeriod = 0
    , envelopeCounter = 0
    , lengthCounter = 0
    , lengthEnabled = False
    }



-- Internal
-- Perf
-- APU DUTYCYCLE


type DutyCycle
    = DutyZero
    | DutyOne
    | DutyTwo
    | DutyThree



-- APU PULSECHANNEL


type alias PulseChannel =
    { dutyCycle : DutyCycle
    , wavePosition : Int
    , volume : Int
    , enabled : Bool
    , frequency : Int
    , timerValue : Int

    -- Frequency Sweep
    , sweepPeriod : Int
    , sweepNegate : Bool
    , sweepShift : Int
    , sweepShadowFrequency : Int
    , sweepCounter : Int
    , sweepEnabled : Bool

    -- Volume Envelope
    , envelopeStartingVolume : Int
    , envelopeAdd : Bool
    , envelopePeriod : Int
    , envelopeCounter : Int

    -- Length
    , lengthCounter : Int
    , lengthEnabled : Bool
    }


pulseInit : PulseChannel
pulseInit =
    { dutyCycle = DutyZero
    , wavePosition = 0
    , volume = 0
    , enabled = False
    , frequency = 0
    , sweepPeriod = 0
    , sweepNegate = False
    , sweepShift = 0
    , envelopeStartingVolume = 0
    , envelopeAdd = False
    , envelopePeriod = 0
    , envelopeCounter = 0
    , timerValue = 0
    , sweepShadowFrequency = 0
    , sweepCounter = 0
    , sweepEnabled = False
    , lengthCounter = 0
    , lengthEnabled = False
    }



-- Internal
-- Internal performance setters
-- APU WAVECHANNEL


type alias WaveChannel =
    { waveRam : RAM
    , frequency : Int
    , wavePosition : Int
    , timerValue : Int
    , dacPower : Bool
    , enabled : Bool
    , volume : Int

    -- Length
    , lengthCounter : Int
    , lengthEnabled : Bool
    }


waveInit : WaveChannel
waveInit =
    { waveRam = ramInit sampleCount
    , frequency = 0
    , wavePosition = 0
    , timerValue = 0
    , dacPower = False
    , enabled = False
    , volume = 0
    , lengthCounter = 0
    , lengthEnabled = False
    }



-- Internal


sampleCount : Int
sampleCount =
    32



-- Perf
-- APU


type alias APU =
    { channel1 : PulseChannel
    , channel2 : PulseChannel
    , channel3 : WaveChannel
    , channel4 : NoiseChannel
    , sampleBuffer : List ( Float, Float )
    , cycleAccumulator : Int
    , frameSequencerCounter : Int
    , frameSequence : Int
    , enabled : Bool
    , powerOn : Bool
    , leftVolume : Int
    , rightVolume : Int
    , vinLeftEnable : Bool
    , vinRightEnable : Bool
    , enabledChannels :
        { channel1Left : Bool
        , channel2Left : Bool
        , channel3Left : Bool
        , channel4Left : Bool
        , channel1Right : Bool
        , channel2Right : Bool
        , channel3Right : Bool
        , channel4Right : Bool
        }
    }



-- Internal
-- CPU


type alias CPU =
    { af : Int
    , bc : Int
    , de : Int
    , hl : Int
    , pc : Int
    , sp : Int
    , halted : Bool
    , interruptFlag : Int
    , interruptEnable : Int
    , interruptMasterEnable : Bool
    }


cpuInit : CPU
cpuInit =
    { af = 0x01B0
    , bc = 0x13
    , de = 0xD8
    , hl = 0x014D
    , pc = 0x0100
    , sp = 0xFFFE
    , halted = False
    , interruptFlag = 0xE1
    , interruptEnable = 0x00
    , interruptMasterEnable = True
    }



-- CPU CONDITION
-- CARTRIDGE CARTRIDGETYPE
-- ROMMETADATA
-- CARTRIDGE


type alias Cartridge =
    { bytes : Array Int
    , ram : RAM
    , selectedRomBank : Int
    , selectedRamBank : Int
    , ramEnabled : Bool
    , mbc1BankingMode : MBC1BankingMode
    , memoryBankController : MemoryBankController
    }


type MemoryBankController
    = ROM
    | MBC1
    | MBC3
    | MBC5


type MBC1BankingMode
    = ROMBanking
    | RAMBanking



-- Internal
-- JOYPAD


type alias Joypad =
    { selectDirectionKeys : Bool
    , selectButtonKeys : Bool
    , upPressed : Bool
    , downPressed : Bool
    , leftPressed : Bool
    , rightPressed : Bool
    , aPressed : Bool
    , bPressed : Bool
    , startPressed : Bool
    , selectPressed : Bool
    , triggeredInterrupt : Bool
    }


joypadInit : Joypad
joypadInit =
    { selectDirectionKeys = False
    , selectButtonKeys = False
    , upPressed = False
    , downPressed = False
    , leftPressed = False
    , rightPressed = False
    , aPressed = False
    , bPressed = False
    , startPressed = False
    , selectPressed = False
    , triggeredInterrupt = False
    }



-- Performance Optimized Setters
-- Utilities
-- PPU CONSTANTS
-- PPU PIXEL
-- PPU GAMEBOYSCREEN


type GameBoyScreen
    = GameBoyScreen (List Int) Int Int


screenEmpty : GameBoyScreen
screenEmpty =
    GameBoyScreen [] 0 0x00



-- PPU TYPES


type alias Sprite =
    { y : Int
    , x : Int
    , tileId : Int
    , flags : Int
    }


type alias PPU =
    { mode : Mode
    , vram : RAM
    , line : Int
    , lineCompare : Int
    , scrollX : Int
    , scrollY : Int
    , windowX : Int
    , windowY : Int
    , lcdc : Int
    , sprites : Array Sprite
    , screen : GameBoyScreen
    , lastCompleteFrame : Maybe GameBoyScreen
    , cyclesSinceLastCompleteFrame : Int
    , backgroundPalette : Int
    , objectPalette0 : Int
    , objectPalette1 : Int
    , triggeredInterrupt : PPUInterrupt
    , lcdStatus : Int

    {-
       We omit every other frame to increase emulation performance. Omitted frames are still emulated, but no pixels will be
       produced - speeding up the emulation at the cost of halved refresh rate (30fps). Omitted frames will use the same pixels as the
       previous frame.
    -}
    , omitFrame : Bool
    }


type Mode
    = OamSearch
    | PixelTransfer
    | HBlank
    | VBlank


type PPUInterrupt
    = VBlankInterrupt
    | HBlankInterrupt
    | LineCompareInterrupt
    | OamInterrupt
    | NoInterrupt



-- Performance Optimized Setters
-- PPU LINEDRAWING
-- PPU


ppuInit : PPU
ppuInit =
    { mode = VBlank
    , vram = initZero 0x2000
    , line = 0
    , lineCompare = 0
    , scrollX = 0
    , scrollY = 0
    , windowX = 0
    , windowY = 0
    , sprites = Array.empty
    , lcdc = 0x91
    , lcdStatus = 0x80
    , backgroundPalette = 0xE4
    , objectPalette0 = 0xFF
    , objectPalette1 = 0xFF
    , screen = screenEmpty
    , lastCompleteFrame = Nothing
    , cyclesSinceLastCompleteFrame = 0
    , triggeredInterrupt = NoInterrupt
    , omitFrame = False
    }



-- Register Reads
-- RAM Reads
-- Register Writes
-- RAM Writes
-- Emulation
-- TIMER


type alias Timer =
    { divider : Int
    , tac : Int
    , tima : Int
    , tma : Int
    , triggeredInterrupt : Bool
    }


timerInit : Timer
timerInit =
    { divider = 0
    , tac = 0
    , tima = 0
    , tma = 0
    , triggeredInterrupt = False
    }



-- Internals
-- GAMEBOY


type alias GameBoy =
    { cpu : CPU
    , ppu : PPU
    , timer : Timer
    , apu : APU
    , workRamBank0 : RAM
    , workRamBank1 : RAM
    , hram : RAM
    , bootRomDisabled : Bool
    , cartridge : Cartridge
    , joypad : Joypad
    , lastInstructionCycles : Int
    , -- Cycles run that the PPU, the timer and the sound haven't been moved on by yet, as
      -- nothing happens in them that the CPU or the speakers could notice (catchUp).
      unappliedCycles : Int
    , -- When unappliedCycles gets this high, something happens. 0 to see at once.
      cyclesToNextEvent : Int
    }



-- Performance Optimized Setters
-- MMU
-- Helpers
-- EFFECT READER
-- EFFECT WRITER
-- EFFECT
-- EFFECT OPERAND
-- CPU OPCODE
-- 8-bit Arithmetic and Logic Instructions
-- 16-bit Arithmetic Instructions
-- Bit Operations Instructions
-- Bit Shift Instructions
-- Load Instructions
-- Jumps and Subroutines
-- Stack Operations Instructions
-- Miscellaneous Instructions
-- Helpers
-- CPU OPCODEMAPPER
-- Internal
-- EMULATOR
-- Internal
