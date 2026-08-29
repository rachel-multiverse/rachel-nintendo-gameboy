; =============================================================================
; GAME BOY RUBP PROTOCOL MODULE
; =============================================================================

SECTION "RUBP", ROM0

; =============================================================================
; Initialize RUBP
; =============================================================================
RubpInit:
    xor a
    ld [wMsgSequence], a
    ld [wMsgSequence + 1], a
    ld [wGameId], a
    ld [wGameId + 1], a
    ld [wNominatedSuit], a
    ld [wSelectedCount], a
    ld [wStateHashValid], a
    dec a
    ld [wPlayerId], a       ; $FFFF means unassigned in HELLO
    ld [wPlayerId + 1], a
    ret

; =============================================================================
; Build header (A = message type)
; =============================================================================
BuildHeader:
    push af
    ld hl, wNetBufferTx
    ld b, 64
    xor a
.clearMessage:
    ld [hl+], a
    dec b
    jr nz, .clearMessage

    ld hl, wNetBufferTx

    ; Magic "RACH"
    ld a, $52
    ld [hl+], a
    ld a, $41
    ld [hl+], a
    ld a, $43
    ld [hl+], a
    ld a, $48
    ld [hl+], a

    ; Version
    ld a, RUBP_VERSION
    ld [hl+], a

    ; Message type
    pop af
    ld [hl+], a

    ; Sequence, player ID and game ID are 16-bit big-endian on the wire.
    ld a, [wMsgSequence + 1]
    ld [hl+], a
    ld a, [wMsgSequence]
    ld [hl+], a
    inc a
    ld [wMsgSequence], a
    jr nz, .noSequenceCarry
    ld a, [wMsgSequence + 1]
    inc a
    ld [wMsgSequence + 1], a
.noSequenceCarry:

    ld a, [wPlayerId + 1]
    ld [hl+], a
    ld a, [wPlayerId]
    ld [hl+], a
    ld a, [wGameId + 1]
    ld [hl+], a
    ld a, [wGameId]
    ld [hl+], a
    ; Timestamp bytes 12-15 remain zero from the clear above.
    ret

; =============================================================================
; Clear payload
; =============================================================================
ClearPayload:
    ld hl, wNetBufferTx + PAYLOAD_START
    ld b, PAYLOAD_SIZE
    xor a
.clearLoop:
    ld [hl+], a
    dec b
    jr nz, .clearLoop
    ret

; =============================================================================
; Send HELLO
; =============================================================================
SendHello:
    ld a, MSG_HELLO
    call BuildHeader
    call ClearPayload

    ; Copy player name
    ld hl, PlayerName
    ld de, wNetBufferTx + PAYLOAD_START
    ld b, 16
.copyName:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .copyName

    ; Platform ID
    ld a, PLATFORM_ID_HI
    ld [wNetBufferTx + PAYLOAD_START + 16], a
    ld a, PLATFORM_ID_LO
    ld [wNetBufferTx + PAYLOAD_START + 17], a

    ; RachelSpec v1
    xor a
    ld [wNetBufferTx + PAYLOAD_START + 18], a
    inc a
    ld [wNetBufferTx + PAYLOAD_START + 19], a

    call NetSend
    ret

; =============================================================================
; Send DRAW
; =============================================================================
SendDraw:
    ld a, MSG_DRAW_CARD
    call BuildHeader
    call ClearPayload
    ; reason=0, count=1, RachelSpec v1
    ld a, 1
    ld [wNetBufferTx + PAYLOAD_START + 1], a
    xor a
    ld [wNetBufferTx + PAYLOAD_START + 2], a
    inc a
    ld [wNetBufferTx + PAYLOAD_START + 3], a
    call AddObservedHashToDraw
    call NetSend
    ret

; =============================================================================
; Send PLAY_CARD (A = nominated suit, $FF for none)
; =============================================================================
SendPlayCard:
    push af
    ld a, MSG_PLAY_CARD
    call BuildHeader
    call ClearPayload
    pop af
    ld [wNetBufferTx + PAYLOAD_START + 33], a
    xor a
    ld [wNetBufferTx + PAYLOAD_START + 34], a
    inc a
    ld [wNetBufferTx + PAYLOAD_START + 35], a
    call AddObservedHashToPlay

    xor a
    ld [wSelectedCount], a
    ld c, 0
    ld a, [wHandCount]
    ld b, a
.copySelected:
    ld a, b
    or a
    jr z, .selectedDone
    ld hl, wHandSelected
    ld a, l
    add c
    ld l, a
    jr nc, .noSelectionCarry
    inc h
.noSelectionCarry:
    ld a, [hl]
    or a
    jr z, .nextCard

    ld hl, wHandCards
    ld a, l
    add c
    ld l, a
    jr nc, .noSourceCarry
    inc h
.noSourceCarry:
    ld a, [hl]
    push af

    ld hl, wNetBufferTx + PAYLOAD_START + 1
    ld a, [wSelectedCount]
    ld c, a
    ld a, l
    add c
    ld l, a
    jr nc, .noDestCarry
    inc h
.noDestCarry:
    pop af
    ld [hl], a
    ld a, [wSelectedCount]
    inc a
    ld [wSelectedCount], a
.nextCard:
    ; Restore the source index after C was borrowed for the output offset.
    ld a, [wHandCount]
    sub b
    inc a
    ld c, a
    dec b
    jr .copySelected
.selectedDone:
    ld a, [wSelectedCount]
    ld [wNetBufferTx + PAYLOAD_START], a
    call NetSend
    ret

; Add the last authoritative GAME_STATE hash when one has been received.
AddObservedHashToPlay:
    ld a, [wStateHashValid]
    or a
    ret z
    ld a, 1
    ld [wNetBufferTx + PAYLOAD_START + 36], a
    ld hl, wStateHash
    ld de, wNetBufferTx + PAYLOAD_START + 37
    jr CopyStateHash

AddObservedHashToDraw:
    ld a, [wStateHashValid]
    or a
    ret z
    ld a, 1
    ld [wNetBufferTx + PAYLOAD_START + 4], a
    ld hl, wStateHash
    ld de, wNetBufferTx + PAYLOAD_START + 5
    ; fall through
CopyStateHash:
    ld b, 8
.copy:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .copy
    ret

; =============================================================================
; Validate RUBP (returns A=0 if valid)
; =============================================================================
RubpValidate:
    ld hl, wNetBufferRx
    ld a, [hl+]
    cp $52
    jr nz, .invalid
    ld a, [hl+]
    cp $41
    jr nz, .invalid
    ld a, [hl+]
    cp $43
    jr nz, .invalid
    ld a, [hl]
    cp $48
    jr nz, .invalid
    ld a, [wNetBufferRx + 4]
    cp RUBP_VERSION
    jr nz, .invalid
    xor a
    ret
.invalid:
    ld a, 1
    ret

; =============================================================================
; Get message type (returns A)
; =============================================================================
GetMessageType:
    ld a, [wNetBufferRx + 5]
    ret

; =============================================================================
; Incoming payload parsers
; =============================================================================
ParseWelcome:
    ld a, [wNetBufferRx + PAYLOAD_START]
    ld [wPlayerId + 1], a
    ld a, [wNetBufferRx + PAYLOAD_START + 1]
    ld [wPlayerId], a
    ld [wMyIndex], a
    ld a, [wNetBufferRx + PAYLOAD_START + 2]
    ld [wGameId + 1], a
    ld a, [wNetBufferRx + PAYLOAD_START + 3]
    ld [wGameId], a
    ret

ParseGameState:
    ld a, [wNetBufferRx + PAYLOAD_START]
    ld [wCurrentTurn], a
    ld a, [wNetBufferRx + PAYLOAD_START + 2]
    ld [wDiscardTop], a
    ld a, [wNetBufferRx + PAYLOAD_START + 3]
    ld [wCurrentSuit], a
    ld a, [wNetBufferRx + PAYLOAD_START + 4]
    ld [wDrawCount], a
    xor a
    ld [wStateHashValid], a
    ld a, [wNetBufferRx + PAYLOAD_START + 23]
    and 1
    ret z
    ld hl, wNetBufferRx + PAYLOAD_START + 24
    ld de, wStateHash
    ld b, 8
.copyHash:
    ld a, [hl+]
    ld [de], a
    inc de
    dec b
    jr nz, .copyHash
    ld a, 1
    ld [wStateHashValid], a
    ret

ParseHandReplace:
    xor a
    ld [wHandCount], a
    ld [wHandCursor], a
    ld hl, wHandSelected
    ld c, 32
.clearSelection:
    ld [hl+], a
    dec c
    jr nz, .clearSelection
    ; fall through
ParseCardDrawn:
    ld a, [wNetBufferRx + PAYLOAD_START]
    ld b, a
    ld hl, wNetBufferRx + PAYLOAD_START + 1
.appendLoop:
    ld a, b
    or a
    ret z
    ld a, [wHandCount]
    cp 32
    ret nc
    ld e, a
    ld d, 0
    push hl
    ld hl, wHandCards
    add hl, de
    ld d, h
    ld e, l
    pop hl
    ld a, [hl+]
    ld [de], a
    ld a, [wHandCount]
    inc a
    ld [wHandCount], a
    dec b
    jr .appendLoop

; =============================================================================
; Data
; =============================================================================
PlayerName:
    DB "GAME BOY", 0, 0, 0, 0, 0, 0, 0, 0
