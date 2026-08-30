# Game Boy link-to-network bridge contract

Status: **software protocol implemented; bespoke bridge and hardware evidence pending**.

The Game Boy is the serial clock master. Every transmitted byte simultaneously
receives one byte, and the bridge cannot initiate a transfer when an asynchronous
network reply arrives. It must therefore queue replies until the ROM clocks
dummy `$FF` bytes. `src/net/serial.asm` implements that behaviour.

The bridge connects link-port serial out, serial in, clock and ground to an MCU.
It must:

- sample and shift on the Game Boy link-clock edges in the correct modes;
- queue at least two 64-byte frames plus modem status/prompt traffic;
- proxy ESP-AT exactly as expected by the ROM, or emulate that interface while
  owning raw TCP to port 6502;
- keep RUBP frames ordered and never drop queued bytes while the Game Boy is
  rendering or awaiting input;
- use explicit bidirectional level translation appropriate to the exact DMG,
  Pocket, Color or Advance model tested; never assume every link port has the
  same voltage tolerance;
- avoid drawing WiFi peak current from the link-port supply pin; use a measured
  independent supply and common ground.

The current ROM uses a hard-coded server address, so configuration remains a
software blocker. A sellable bridge also needs a robust connector/cable,
enclosure, update/recovery path and documented WiFi provisioning.

Validation requires captures of the first AT command and a 64-byte transfer,
queue-overflow testing, at least one original Game Boy-family unit, bridge and
firmware revisions, HELLO through GAME_STATE, a play/draw, and PLAYER_WON.
