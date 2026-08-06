TARGET := build/kernel.bin
ISO := "Kestrel OS 26.0.iso"

# Toolchain (přepsat při volání make: make CC=gcc CXX=g++)
CC ?= x86_64-elf-gcc
CXX ?= x86_64-elf-g++
LD ?= x86_64-elf-ld
AS ?= as
NASM ?= nasm

CFLAGS := -O2 -nostdlib -ffreestanding -fno-builtin -Wall -Wextra -m64
CXXFLAGS := $(CFLAGS)
ASFLAGS :=
LDFLAGS := -T kernel/link.ld

KERNEL_OBJS = \
	kernel/arch/x86_64/boot.o \
	kernel/arch/x86_64/multiboot_header.o \
	kernel/core/kmain.o \
	kernel/core/kmain_c.o \
	kernel/core/framebuffer.o \
	kernel/core/serial.o

KERNEL_BIN := build/kernel.bin

all: kernel

# build rules for local build objects
build/start.o: src/kernel/start.S
	mkdir -p $(dir $@)
	$(CC) -c $(ASFLAGS) $< -o $@

build/kernel.o: src/kernel/kernel.c
	mkdir -p $(dir $@)
	$(CC) $(CFLAGS) -c $< -o $@

# assemble NASM-style sources into ELF64 objects
kernel/arch/x86_64/boot.o: kernel/arch/x86_64/boot.S
	$(NASM) -f elf64 $< -o $@

# assemble GAS-style multiboot header with gcc/as
kernel/arch/x86_64/multiboot_header.o: kernel/arch/x86_64/multiboot_header.S
	$(CC) -c -x assembler-with-cpp $(ASFLAGS) $< -o $@

# C++ sources (compile in-place)
kernel/core/kmain.o: kernel/core/kmain.cpp
	$(CXX) $(CXXFLAGS) -c $< -o $@

kernel/core/framebuffer.o: kernel/core/framebuffer.cpp
	$(CXX) $(CXXFLAGS) -c $< -o $@

kernel/core/kmain_c.o: kernel/core/kmain_c.cpp
	$(CXX) $(CXXFLAGS) -c $< -o $@

kernel/core/serial.o: kernel/core/serial.cpp
	$(CXX) $(CXXFLAGS) -c $< -o $@

# kernel image that includes both build/ objects and kernel/ objects
kernel: $(KERNEL_BIN)

$(KERNEL_BIN): build/kernel.o $(KERNEL_OBJS) initramfs
	@mkdir -p $(dir $@)
	@# remove duplicate object filenames so symbols are not defined twice
	@$(LD) $(LDFLAGS) $(sort build/kernel.o $(KERNEL_OBJS)) -o $(KERNEL_BIN)

initramfs:
	@./scripts/build-initramfs.sh ./build pro

clean:
	rm -rf $(KERNEL_BIN) $(ISO) iso_root build kernel/arch/x86_64/*.o kernel/core/*.o

.PHONY: iso run

# vytvoří ISO z existujícího iso/grub.cfg, použije build/kernel.bin a build/initramfs-pro.cpio.gz
iso: $(KERNEL_BIN) initramfs iso/grub.cfg
	mkdir -p iso_root/boot/grub
	cp $(KERNEL_BIN) iso_root/boot/kestrel.bin
	cp build/initramfs-pro.cpio.gz iso_root/boot/initramfs-pro.cpio.gz
	cp iso/grub.cfg iso_root/boot/grub/grub.cfg
	# create installed.cfg so GRUB's search --file finds a config
	cp iso/grub.cfg iso_root/boot/grub/installed.cfg
	@grub-mkrescue -o $(ISO) iso_root
