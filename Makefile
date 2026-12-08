# 도구
CC      = arm-none-eabi-gcc
OBJCOPY = arm-none-eabi-objcopy
SIZE    = arm-none-eabi-size

# 옵션
CFLAGS  = -mcpu=cortex-m4 -mthumb -O0 -g -Wall -Wextra -ffreestanding -Isrc
LDFLAGS = -nostdlib -T linker.ld -Wl,-Map=build/app.map

# 소스 파일
SRCS =  src/startup.c src/main.c

# make 만 치면 이걸 만듦
all: build/app.bin

# .elf 만들기
build/app.elf: $(SRCS) linker.ld
	mkdir -p build
	$(CC) $(CFLAGS) $(LDFLAGS) $(SRCS) -o build/app.elf
	$(SIZE) build/app.elf

# .bin 만들기
build/app.bin: build/app.elf
	$(OBJCOPY) -O binary build/app.elf build/app.bin

# 정리
clean:
	rm -rf build

# 보드에 올리기
flash: build/app.elf
	openocd -f board/st_nucleo_f4.cfg -c "program build/app.elf verify reset exit"

.PHONY: all clean flash