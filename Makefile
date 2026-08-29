# Nintendo Game Boy Rachel Client Makefile
# Uses RGBDS assembler suite

RGBASM = rgbasm
RGBLINK = rgblink
RGBFIX = rgbfix
ASM198X ?= asm198x
PYTHON ?= python3

SRC_DIR = src
BUILD_DIR = build
TARGET = $(BUILD_DIR)/rachel.gb

SOURCES = $(SRC_DIR)/main.asm
OBJECTS = $(BUILD_DIR)/main.o

.PHONY: all clean check asm198x-check

all: $(BUILD_DIR) $(TARGET)

check: all asm198x-check
	$(PYTHON) tests/verify_rom.py $(TARGET)

# Asm198x's RGBASM frontend is an independent compatibility check. RGBDS
# remains the release builder until asm198x/asm198x#422 provides RGBLINK-
# compatible section placement, cartridge padding and header finalisation.
asm198x-check: $(BUILD_DIR)
	$(ASM198X) --dialect rgbasm -I $(SRC_DIR) $(SRC_DIR)/main.asm -o $(BUILD_DIR)/asm198x-check.gb
	test -s $(BUILD_DIR)/asm198x-check.gb

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(BUILD_DIR)/main.o: $(SOURCES) $(SRC_DIR)/hardware.inc $(SRC_DIR)/input.asm \
                     $(SRC_DIR)/game.asm $(SRC_DIR)/rubp.asm $(SRC_DIR)/net/serial.asm
	$(RGBASM) -o $@ -i $(SRC_DIR)/ $(SRC_DIR)/main.asm

$(TARGET): $(OBJECTS)
	$(RGBLINK) -o $@ $(OBJECTS)
	$(RGBFIX) -v -p 0xFF $@

clean:
	rm -rf $(BUILD_DIR)
