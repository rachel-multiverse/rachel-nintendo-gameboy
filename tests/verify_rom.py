#!/usr/bin/env python3
"""Small, dependency-free checks for the release ROM and RUBP contract."""

from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[1]
# SerialReadByte borrows BC for its timeout. WaitResponse and NetRecv both
# keep their loop counts in B, so success and timeout must both restore BC.
serial = (ROOT / "src/net/serial.asm").read_text()
reader = serial.split("SerialReadByte:", 1)[1].split("WaitResponse:", 1)[0]
ops = [line.partition(";")[0].strip() for line in reader.splitlines()]
ops = [op for op in ops if op]
timeout_load = next(i for i, op in enumerate(ops) if op.startswith("ld bc,"))
assert "push bc" in ops[:timeout_load], (
    "SerialReadByte overwrites the caller's byte count"
)
assert ops.count("ret") == 1 and ops[-2:] == ["pop bc", "ret"], (
    "SerialReadByte must restore BC on every return"
)
assert ops[ops.index("scf") + 1] == "jr " + ops[-3].rstrip(":"), (
    "timeout must keep carry set and use the common return"
)

rom = Path(sys.argv[1]).read_bytes()

assert len(rom) == 32 * 1024, f"expected a 32 KiB ROM, got {len(rom)} bytes"
assert rom[0x104:0x134] == bytes.fromhex(
    "CEED6666CC0D000B03730083000C000D0008111F8889000EDCCC"
    "6EE6DDDDD999BBBB67636E0EECCCDDDC999FBBB9333E"
), "Nintendo logo is missing or corrupt"
assert rom[0x134:0x13A] == b"RACHEL", "unexpected cartridge title"
assert rom[0x147:0x14A] == b"\0\0\0", "expected ROM-only 32 KiB cartridge"

header_checksum = 0
for byte in rom[0x134:0x14D]:
    header_checksum = (header_checksum - byte - 1) & 0xFF
assert rom[0x14D] == header_checksum, "invalid Game Boy header checksum"

hardware = (ROOT / "src/hardware.inc").read_text()
expected_constants = {
    "RUBP_VERSION": 1,
    "MSG_HELLO": 0x01,
    "MSG_WELCOME": 0x02,
    "MSG_GAME_START": 0x03,
    "MSG_PLAY_CARD": 0x04,
    "MSG_DRAW_CARD": 0x05,
    "MSG_CARD_DRAWN": 0x06,
    "MSG_GAME_STATE": 0x07,
    "MSG_HAND_SYNC": 0x0F,
    "PLATFORM_ID_HI": 0x00,
    "PLATFORM_ID_LO": 0x11,
}
for name, expected in expected_constants.items():
    match = re.search(rf"DEF\s+{name}\s+EQU\s+\$([0-9A-Fa-f]+)|DEF\s+{name}\s+EQU\s+(\d+)", hardware)
    assert match, f"missing {name}"
    actual = int(match.group(1), 16) if match.group(1) else int(match.group(2))
    assert actual == expected, f"{name}: expected {expected:#x}, got {actual:#x}"

rubp = (ROOT / "src/rubp.asm").read_text()
required_wire_fields = (
    "PAYLOAD_START + 16",  # HELLO platform
    "PAYLOAD_START + 18",  # HELLO spec version
    "PAYLOAD_START + 33",  # PLAY_CARD nominated suit
    "PAYLOAD_START + 34",  # PLAY_CARD spec version
    "PAYLOAD_START + 36",  # PLAY_CARD observed-hash flag
    "PAYLOAD_START + 37",  # PLAY_CARD observed state hash
    "PAYLOAD_START + 4",   # DRAW_CARD observed-hash flag
    "PAYLOAD_START + 5",   # DRAW_CARD observed state hash
    "PAYLOAD_START + 23",  # GAME_STATE hash flag
    "PAYLOAD_START + 24",  # GAME_STATE state hash
)
for field in required_wire_fields:
    assert field in rubp, f"missing canonical wire field {field}"

print("ROM header, checksums, platform identity, and RUBP fields verified")
