#
# The xPack GNU RISC-V Embedded GCC
# https://github.com/xpack-dev-tools/riscv-none-elf-gcc-xpack
#
TARGET_ELF = firmware.elf
TARGET_BIN = firmware.bin

# Match the number of bytes the FPGA copies from flash at boot.
FIRMWARE_SIZE ?= 262144

# Resolve sources relative to this file for out-of-tree builds.
SRC := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
XPACK := $(SRC)/toolchain/xpack-riscv-none-elf-gcc-15.2.0-1/bin/riscv-none-elf
RISCV ?= $(if $(wildcard $(XPACK)-gcc),$(XPACK),riscv-none-elf)
CC = $(RISCV)-gcc

OBJCOPY = $(RISCV)-objcopy
OBJDUMP = $(RISCV)-objdump
CFLAGS  = -Wall -Os -mabi=ilp32 -march=rv32i -ffreestanding -I$(SRC) -MMD -MP
BACKUP_MAX_SIZE ?= 131072
CFLAGS += -DBACKUP_MAX_SIZE=$(BACKUP_MAX_SIZE)
# Set to 0 to hide the Select core entry from the main menu.
ENABLE_CORE_MENU ?= 0
CFLAGS += -DENABLE_CORE_MENU=$(ENABLE_CORE_MENU)
LFLAGS  = -mabi=ilp32 -march=rv32i -Wl,--build-id=none,-Bstatic,-T,$(SRC)/baremetal.ld,--strip-debug -nostdlib
LIBS    = -lgcc

SRCS := start.S firmware.c picorv32.c spi_sd.c spiflash.c \
	fatfs/diskio.c fatfs/ff.c fatfs/ffunicode.c
OBJS := $(SRCS:.c=.o)
OBJS := $(OBJS:.S=.o)

ifeq ($(VERBOSE),1)
  Q =
else
  Q = @
endif

default: $(TARGET_BIN)
all: default

test:
	python3 $(SRC)/tests/run_tests.py

$(filter-out start.o,$(OBJS)): %.o: $(SRC)/%.c
	@mkdir -p $(@D)
ifneq ($(VERBOSE),1)
	@echo CC $@
endif
	$(Q)$(CC) $(CFLAGS) -c $< -o $@

start.o: $(SRC)/start.S
ifneq ($(VERBOSE),1)
	@echo CC $@
endif
	$(Q)$(CC) $(CFLAGS) -c $< -o $@

.PRECIOUS: $(TARGET_ELF) $(OBJS)
.DELETE_ON_ERROR:

$(TARGET_ELF): $(OBJS) $(SRC)/baremetal.ld
ifneq ($(VERBOSE),1)
	@echo CC $@
endif
	$(Q)$(CC) $(LFLAGS) $(OBJS) $(LIBS) -o $@

# Recheck the size even when only FIRMWARE_SIZE changed.
$(TARGET_BIN): $(TARGET_ELF) FORCE
ifneq ($(VERBOSE),1)
	@echo OBJCOPY $@
endif
	$(Q)$(OBJCOPY) $(TARGET_ELF) $(TARGET_BIN) -O binary
	@size=$$(wc -c < "$@"); \
	if [ "$$size" -gt "$(FIRMWARE_SIZE)" ]; then \
		echo "$@: $$size bytes exceeds FIRMWARE_SIZE=$(FIRMWARE_SIZE)" >&2; \
		exit 1; \
	fi

clean:
	$(Q)rm -f $(OBJS) $(OBJS:.o=.d) $(TARGET_ELF) $(TARGET_BIN)

.PHONY: default all clean test FORCE

-include $(OBJS:.o=.d)
