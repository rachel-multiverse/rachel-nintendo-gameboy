# Rachel - Nintendo Game Boy Client

A Rachel card game client for the Nintendo Game Boy.

## Platform Details

- **CPU**: Sharp LR35902 @ 4.19 MHz (Z80-like)
- **RAM**: 8KB work RAM + 127B high RAM
- **VRAM**: 8KB
- **Display**: 160x144, 4 shades of gray
- **Link Port**: Serial communication
- **Platform ID**: 0x0011 (17)

## Building

Release ROMs use RGBDS 1.0.3. Asm198x 0.0.51 is also run as an independent
source-compatibility check (see [asm198x#422](https://github.com/asm198x/asm198x/issues/422)).

```bash
# Install RGBDS (macOS)
brew install rgbds

# Build
make

# Build, verify the ROM/protocol contract, and check Asm198x compatibility
make check ASM198X=/path/to/asm198x
```

Output: `build/rachel.gb` (Game Boy ROM)

Launch it with the matching Emu198x core:

```bash
tools/run-emulator
```

Set `EMU198X_ROOT` if the Emu198x workspace is not at the usual sibling
`Projects/198x/Emu198x/emu198x` path. Extra arguments are passed to the core.

## Controls

- **D-Pad Left/Right**: Move cursor
- **D-Pad Up/Down**: Choose the suit nominated by an ace
- **A**: Toggle card selection
- **B**: Play selected cards
- **Select**: Draw card
- **Start**: Begin game (title screen)

## Hardware Setup

The Game Boy link port can be adapted for serial WiFi:
- Link cable connected to an ESP8266 adapter
- The Game Boy supplies the link clock at roughly 8 kHz
- The bridge must queue ESP-AT response bytes while the Game Boy clocks them

This is a buildable bespoke bridge, not a direct ESP cable or known retail
adapter. Electrical/firmware requirements and validation status are in
[HARDWARE.md](HARDWARE.md).

## Architecture Notes

The Sharp LR35902 is NOT a true Z80:
- No IX/IY index registers
- No alternate register set
- Different opcode encoding for some instructions
- Memory-mapped I/O (no IN/OUT)

The display uses tiles (8x8 pixels) arranged in a 20x18 visible grid.
Only 4 colors are available (black, dark gray, light gray, white).

## Memory Map

```
$0000-$3FFF: ROM Bank 0 (16KB)
$4000-$7FFF: ROM Bank 1-N (switchable)
$8000-$9FFF: VRAM (8KB)
$A000-$BFFF: External RAM
$C000-$DFFF: Work RAM (8KB)
$FE00-$FE9F: OAM (sprite data)
$FF00-$FF7F: I/O registers
$FF80-$FFFE: High RAM (127 bytes)
```

## Files

- `src/main.asm` - Entry point and main loop
- `src/hardware.inc` - Hardware constants
- `src/input.asm` - Joypad reading
- `src/game.asm` - Game logic and rendering
- `src/rubp.asm` - Protocol implementation
- `src/net/serial.asm` - Link cable serial

## Protocol

Uses RUBP (Rachel Unified Binary Protocol):
- 64-byte fixed-size messages
- "RACH" magic header
- RachelSpec v1, platform ID 0x0011 (Game Boy)
- Public `GAME_STATE`; private hands arrive through `GAME_START`,
  `CARD_DRAWN`, and `HAND_SYNC`
- Up to 32 cards can be held, selected, and played

Full specification: [rachel-multiverse/protocol](https://github.com/rachel-multiverse/protocol) — also rendered at <https://rachel.stevehill.xyz/protocol>.
