# Makefile for the RV32I bare-metal demo program
# Produces: program.elf, program.bin, program.hex, program.dump

CROSS   ?= riscv64-unknown-elf-
CC      := $(CROSS)gcc
OBJCOPY := $(CROSS)objcopy
OBJDUMP := $(CROSS)objdump

ARCH    := -march=rv32i -mabi=ilp32
CFLAGS  := $(ARCH) -O2 -Wall -Wextra -ffreestanding -nostdlib -nostartfiles \
           -fno-builtin -fno-pic -mcmodel=medlow
LDFLAGS := $(ARCH) -nostdlib -nostartfiles -T link.ld -Wl,-Map=program.map

SRCS    := start.S main.c
OBJS    := $(SRCS:.c=.o)
OBJS    := $(OBJS:.S=.o)

TARGET  := program

all: $(TARGET).hex $(TARGET).dump

$(TARGET).elf: $(OBJS) link.ld
	$(CC) $(CFLAGS) $(OBJS) -o $@ $(LDFLAGS)

%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

%.o: %.S
	$(CC) $(CFLAGS) -c $< -o $@

$(TARGET).bin: $(TARGET).elf
	$(OBJCOPY) -O binary $< $@

$(TARGET).hex: $(TARGET).bin
	@# Convert raw binary to 32-bit little-endian word-per-line hex for $readmemh
	python3 ../scripts/bin2hex.py $< $@ 1024

$(TARGET).dump: $(TARGET).elf
	$(OBJDUMP) -d -M numeric $< > $@

clean:
	rm -f *.o *.elf *.bin *.dump *.map
	# keep the prebuilt program.hex so simulation works without a toolchain

.PHONY: all clean
