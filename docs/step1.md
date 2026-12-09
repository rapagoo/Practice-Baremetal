# Step 1

## 목표
- CubeMX·HAL·CMSIS 없이 리셋 직후부터 `main()`까지의 과정을 직접 구성한다.
- 링커 스크립트(`linker.ld`)로 FLASH/RAM 배치와 `.data`/`.bss` 경계 심볼을 정의한다.
- `startup.c`에서 벡터 테이블과 `Reset_Handler`(.data 복사 → .bss 0 초기화 → `main()`)를 작성한다.
- 레지스터 직접 접근으로 LD2(PA5)를 깜빡인다.

## 참고한 문서 섹션
| 문서 | 섹션 | 확인한 내용 |
|---|---|---|
| RM0383 | 3.3, Table 4 (Flash module organization) | Main memory = Sector 0~7, `0x08000000`~`0x0807FFFF`, 512KB (16K×4 + 64K + 128K×3) → `linker.ld` FLASH |
| RM0383 | 2.3.1 Embedded SRAM | SRAM 128KB, 시작 `0x20000000` → `linker.ld` RAM, `_estack` = `0x20020000` |
| RM0383 | 6.3.9 RCC_AHB1ENR | bit 0 `GPIOAEN` = GPIOA 클럭 활성화 |
| RM0383 | 8.4.1 GPIOx_MODER | PA5 = `MODER5` bit 11:10, `01` = General purpose output. 리셋 값이 0이 아님(PA13/PA14 = SWD) → `=` 대신 `&= ~` / `|=`로 해당 비트만 변경 |
| RM0383 | 8.4.7 GPIOx_BSRR | bit 5 `BS5` = PA5 set(HIGH), bit 21 `BR5` = PA5 reset(LOW). 0을 쓴 비트는 무시되므로 `=`로 써도 다른 핀에 영향 없음 |

## 구현 메모

### linker.ld
- `MEMORY`: FLASH `0x08000000` 512K, RAM `0x20000000` 128K
- `_estack = ORIGIN(RAM) + LENGTH(RAM)` → `0x20020000` (스택은 RAM 끝에서 아래로 자람)
- 섹션 배치 (먼저 쓴 섹션이 앞에 놓임)

| 섹션 | 내용 | VMA (실행) | LMA (저장) | 경계 심볼 |
|---|---|---|---|---|
| `.isr_vector` | 벡터 테이블 (`KEEP`으로 gc 방지) | FLASH 맨 앞 | 같음 | |
| `.text` | 코드 + `.rodata`(const) | FLASH | 같음 | |
| `.data` | 초기값 있는 전역 변수 | RAM | FLASH (`> RAM AT > FLASH`) | `_sidata = LOADADDR(.data)`, `_sdata`, `_edata` |
| `.bss` | 초기값 없는 전역 변수 (+ `COMMON`) | RAM | 저장 안 함 | `_sbss`, `_ebss` |

- `*(이름)` = 컴파일러가 만든 입력 섹션을 모아 담기 / `이름 = .;` = 현재 주소에 심볼 정의 (공간 차지 안 함)
- Memfault 글은 `.data` 원본 위치로 `_etext`를 쓰지만, `.text` 바로 뒤에 `.data`가 온다는 가정이 필요해서 `LOADADDR(.data)`로 직접 구함

### startup.c
- `__attribute__((section(".isr_vector")))`로 벡터 테이블을 `.isr_vector` 섹션에 배치 → 링커 스크립트 `KEEP(*(.isr_vector))`와 이름이 정확히 일치해야 함
- 벡터 테이블: `[0] = &_estack`, `[1] = &Reset_Handler`
- `Reset_Handler`: `_sidata` → `_sdata`~`_edata` 복사, `_sbss`~`_ebss` 0 초기화, `main()` 호출, 리턴 시 무한 루프
- 링커 심볼은 값이 아니라 위치만 의미가 있으므로 항상 `&_sdata`처럼 주소로 사용
- Thumb 비트: Cortex-M은 Thumb 명령만 실행하므로 함수 주소 최하위 비트가 1이어야 함. 컴파일러가 자동으로 붙임 (`Reset_Handler` `0x08000008` → 벡터 값 `0x08000009`)

### main.c
- 순서: `RCC_AHB1ENR |= (1U << 0)` (GPIOA 클럭) → `MODER5`를 `&= ~(3U << 10)` 후 `|= (1U << 10)` (출력) → `BSRR` bit 5 / bit 21로 켜기/끄기
- 지연은 `volatile` 카운터 루프 (`-O0`, HSI 16MHz 기준 `delay(1000000)`). 정확한 시간은 3단계 SysTick에서

### Makefile
- `make`: `build/app.elf` → `build/app.bin` (+ `build/app.map`, 크기 출력)
- `make flash`: `openocd -f board/st_nucleo_f4.cfg -c "program build/app.elf verify reset exit"`
- `make clean`: `build/` 삭제
- 레시피 재료 = 명령이 읽는 파일. `build/app.bin`과 `flash`는 `build/app.elf`에 의존
- WSL 환경: 보드는 `usbipd attach --wsl --busid <id>`로 연결. `60-openocd.rules` + `plugdev` 그룹으로 sudo 없이 접근

## 확인 결과
<!-- 로그, objdump/map 출력, 파형 캡처 등 -->
<!-- 기록할 것: objdump -h (.isr_vector @ 0x08000000, .data VMA/LMA), nm 심볼 주소, GDB x/2wx 0x08000000 -->

### 보드 동작
- `make flash` 결과: `device id = 0x10006431` (F411), `flash size = 512 KiB`, `** Verified OK **`
- 바이너리 크기: text 228 B, data 0, bss 0
- LD2(PA5) 깜빡임 확인
- 공장 데모도 LD2를 깜빡이므로 `delay` 값을 바꿔 재플래시 → 깜빡임 속도가 바뀌는 것으로 직접 작성한 코드임을 확인
- 플래시 직전 이전 펌웨어 상태: `pc: 0x08002324 msp: 0x20020000` (우리 코드는 `0x080000e4`에서 끝나므로 이전 펌웨어. 초기 MSP는 동일하게 RAM 끝)

### GDB 확인
환경: 터미널 1 `openocd -f board/st_nucleo_f4.cfg`, 터미널 2 `gdb-multiarch build/app.elf` → `target extended-remote :3333`

**벡터 테이블 (칩 FLASH에서 직접 읽음)**
```
(gdb) x/2wx 0x08000000
0x8000000 <vector_table>:       0x20020000      0x08000009
```
- `[0]` = `_estack` (`0x20020000`), `[1]` = `Reset_Handler` (`0x08000008`) + Thumb 비트 → `objdump`로 파일에서 본 값과 동일

**리셋 직후 레지스터** (`monitor reset halt` 시 OpenOCD 출력)
```
xPSR: 0x01000000 pc: 0x08000008 msp: 0x20020000
```
- CPU가 벡터 테이블 `[0]`을 MSP로, `[1]`에서 Thumb 비트를 뗀 값을 PC로 로드 → `Reset_Handler` 첫 명령에서 정지
- 같은 시점 GDB `info registers`는 이전 값을 보여 줌 → [troubleshooting #5](troubleshooting.md)

**Reset_Handler → main 진입, 한 줄씩 실행**
- `break main` → `continue` → `main () at src/main.c:13`에서 정지 (`.data` 복사 / `.bss` 초기화 후 `main` 호출 확인)
- `next`로 한 줄씩 실행: 21번 줄(`BSRR = 1U << 5`) 실행 시 LD2 켜짐, 23번 줄(`BSRR = 1U << 21`) 실행 시 LD2 꺼짐 확인
- C 한 줄을 `next`할 때 `halted: PC: ...`가 여러 번 찍힘 → C 한 줄 = 기계어 명령 여러 개

**RCC_AHB1ENR**
```
(gdb) x/wx 0x40023830
0x40023830:     0x00000001
```
- bit 0 `GPIOAEN` = 1 (13번 줄 실행 후)

**스택 사용량**
- `main` → `delay` 실행 중 `sp = 0x2001ffd8` → `0x20020000 - 0x2001ffd8 = 0x28` (40바이트). 스택이 RAM 끝에서 아래로 자람

**참고 메시지 (무시 가능)**
- `Unable to match requested speed ...`: SWD 클럭 자동 조정
- `keep_alive() was not invoked ...`: `continue` 중 응답 지연 경고 (WSL + usbipd 경유). 필요 시 GDB `set remotetimeout 10`
- 실행 중에는 GDB 명령이 입력되지 않음 → `Ctrl+C`로 먼저 정지

### .data / .bss 배치 (전역 변수 추가 후)
`main.c`에 `int counter = 5;`(→ `.data`), `int zero_var;`(→ `.bss`) 추가, 루프에서 둘 다 `++`

```
$ arm-none-eabi-size build/app.elf
   text    data     bss     dec     hex
    256       4       4     264     108
```
- `int` = 4바이트(32비트 CPU) → data 4, bss 4
- FLASH 사용량 = text + data = 260 (GDB `load size 260`과 일치), RAM 사용량 = data + bss = 8 (스택 제외)

```
$ arm-none-eabi-objdump -h build/app.elf
Idx Name          Size      VMA       LMA
  2 .data         00000004  20000000  08000100   CONTENTS, ALLOC, LOAD, DATA
  3 .bss          00000004  20000004  08000104   ALLOC
```
- `.data`: VMA(RAM) ≠ LMA(FLASH) → `> RAM AT > FLASH` 결과. LMA `0x08000100` = `.text` 끝(`0x08000008 + 0xf8`)
- `.bss`: `ALLOC`만 있음(CONTENTS/LOAD 없음) → FLASH에 저장하지 않음. 표시된 LMA는 의미 없음

```
$ arm-none-eabi-nm -n build/app.elf
08000100 A _sidata
20000000 D _sdata / counter
20000004 D _edata
20000004 B _sbss / zero_var
20000008 B _ebss
```

**정상 동작 확인 (GDB)**
- `x/wx 0x08000100` → `0x00000005` (FLASH의 초기값 원본)
- `monitor reset halt` 직후 RAM: `counter = 0x51(81)`, `zero_var = 0x4c(76)` → 리셋 전 실행이 남긴 값. **리셋으로는 RAM이 지워지지 않음**
- `main` 이후 루프 12회 실행 시점: `counter = 17`, `zero_var = 12` → 차이 5 = 각각 5와 0에서 출발 (복사·초기화 정상)

## 일부러 고장 내 보기

### 실험: `Reset_Handler`에서 `.data` 복사 제거
- `startup.c`의 `.data` 복사 루프를 주석 처리 (`.bss` 0 초기화는 유지)
- 빌드 결과 text 256 → 204 (복사 코드 52바이트 제거), `.data` LMA `0x08000100` → `0x080000cc`
- 리셋해도 RAM이 남아 있어 결과가 우연히 맞을 수 있으므로, GDB로 RAM에 `0xDEADBEEF`를 심은 뒤 리셋

```
(gdb) load
(gdb) set {int}0x20000000 = 0xDEADBEEF
(gdb) set {int}0x20000004 = 0xDEADBEEF
(gdb) monitor reset halt
(gdb) continue                      # main 도착
(gdb) print/x counter
$5 = 0xdeadbeef
(gdb) print/x zero_var
$6 = 0x0
(gdb) x/wx 0x080000cc
0x80000cc:      0x00000005
```

### 결과
| | 정상 | 복사 제거 |
|---|---|---|
| `main` 도착 시 `counter` | `5` | `0xdeadbeef` (RAM 쓰레기 값 그대로) |
| `main` 도착 시 `zero_var` | `0` | `0` (.bss 초기화는 유지했으므로 정상) |
| FLASH의 초기값 원본 | `5` | `5` (원본은 그대로, 복사만 안 됨) |

### 배운 점
- `int counter = 5;`의 5는 컴파일러가 FLASH(LMA)에 넣어 둘 뿐이고, RAM(VMA)으로 옮기는 것은 `Reset_Handler`의 일. PC에서는 C 런타임(crt0)이 하던 일
- `.data`(복사)와 `.bss`(0 초기화)는 별개로 처리됨
- 리셋은 RAM을 지우지 않으므로, 복사가 빠져도 개발 중(리셋만 반복)에는 직전 값이 남아 버그가 숨을 수 있음. 전원을 껐다 켤 때만 드러날 수 있음 → 알려진 값(`0xDEADBEEF`)을 심어 검증
- 실험 후 `startup.c` 원복 (커밋된 버전과 동일), 정상 버전 재플래시

## 막힌 점
<!-- 상세 내용은 troubleshooting.md에 번호로 기록 -->
- [#1](troubleshooting.md) 벡터 테이블 섹션 이름에서 `.` 누락 → 에러 없이 FLASH 맨 앞에 코드가 배치됨
- [#2](troubleshooting.md) 링커 심볼에 `&` 누락, `_sdata`/`_edata` 혼동 → pointer/integer 비교 경고
- [#3](troubleshooting.md) 심볼 정의 자리에 섹션 수집 문법(`*(.edata*)`)을 씀
- [#4](troubleshooting.md) `*(.text)`에 와일드카드 누락
- [#5](troubleshooting.md) `monitor reset halt` 후 GDB `info registers`가 리셋 전 값을 보여 줌
- [#6](troubleshooting.md) 다음 날 OpenOCD `Error: open failed` (usbipd 연결 해제 / 윈도우는 `Attached`인데 WSL엔 없음)
- [#7](troubleshooting.md) OpenOCD 실행 중 `make flash` → `OpenOCD init failed`
- [#8](troubleshooting.md) OpenOCD 재시작 후 GDB `"monitor" command not supported by this target`
- [#9](troubleshooting.md) 소스 수정 후 `load`했는데 변화 없음 (주석 처리 누락, 빌드 전 파일)
