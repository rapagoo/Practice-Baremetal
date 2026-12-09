/*
 * STM32F411RE (NUCLEO-F411RE) 링커 스크립트
 *
 * 링커 스크립트 = 링커에게 주는 "배치 설명서"
 *   1) MEMORY   : 메모리가 어디에 얼마나 있는가
 *   2) SECTIONS : 컴파일러가 만든 섹션(봉지)을 어느 메모리에 어떤 순서로 둘 것인가
 *   3) 심볼     : startup.c가 쓸 위치 이름표 (_estack, _sidata, _sdata ...)
 *
 * 문법 두 가지를 구분할 것
 *   *(.text*)    "책 꽂기"   : 모든 .o 파일(*)에서 이름이 .text로 시작하는 섹션을 모아 담음 (공간 차지)
 *   _sdata = .;  "포스트잇"  : 현재 주소(.)에 _sdata라는 이름을 붙임 (공간 차지 안 함)
 *
 * 참고: Memfault "From Zero to main(): Demystifying Firmware Linker Scripts"
 */

/* 시작 함수. 실제 MCU는 벡터 테이블 [1]을 보고 시작하므로 동작엔 영향 없고,
 * ELF 헤더에 기록되어 GDB 등 디버거가 참고함 */
ENTRY(Reset_Handler)

/*
 * 메모리 영역 선언
 *   이름 (속성) : ORIGIN = 시작 주소, LENGTH = 크기
 *   속성 r/w/x 는 설명일 뿐 실제 보호 기능은 없음
 *
 *   FLASH : 전원이 꺼져도 남음, 실행 중 쓰기 어려움  → 코드, 상수, 초기값 원본  (공책)
 *   RAM   : 전원이 꺼지면 지워짐, 자유롭게 읽고 씀    → 변수, 스택            (화이트보드)
 */
MEMORY
{
  FLASH (rx)  : ORIGIN = 0x08000000, LENGTH = 512K   /* RM0383 Table 4: Sector 0~7 = 16K*4 + 64K + 128K*3 */
  RAM   (rwx) : ORIGIN = 0x20000000, LENGTH = 128K   /* RM0383 2.3.1 Embedded SRAM */
}

/*
 * 스택 시작 = RAM 끝 (0x20020000)
 *   - 벡터 테이블 [0]에 들어가며, CPU가 리셋 직후 MSP로 로드
 *   - 스택은 아래(작은 주소)로 자람. push 시 주소를 먼저 4 줄이고 쓰므로
 *     RAM 바로 바깥 주소여도 첫 값은 0x2001FFFC에 들어감
 */
_estack = ORIGIN(RAM) + LENGTH(RAM);

SECTIONS
{
  /*
   * 벡터 테이블 (목차)
   *   - startup.c의 __attribute__((section(".isr_vector")))와 이름이 정확히 같아야 함
   *     (점 하나라도 다르면 에러 없이 엉뚱한 곳에 배치됨 → troubleshooting #1)
   *   - SECTIONS에서 가장 먼저 썼으므로 FLASH 맨 앞(0x08000000)에 놓임
   *     → CPU가 리셋 시 0x0(=0x08000000 alias)에서 SP, 0x4에서 Reset_Handler 주소를 읽음
   *   - KEEP: C 코드에서 아무도 참조하지 않아도(CPU가 직접 읽음) 링커가 지우지 않게
   */
  .isr_vector :
  {
    . = ALIGN(4);             /* 현재 주소를 4의 배수로 맞춤 */
    KEEP(*(.isr_vector))
    . = ALIGN(4);
  } > FLASH

  /*
   * 코드와 상수 → FLASH (안 바뀌고, 꺼져도 남아야 함)
   *   .text*   : 함수 코드. 별표(*)로 .text.main, .text.startup 등도 포함 (troubleshooting #4)
   *   .rodata* : const 변수, 문자열 리터럴 (read-only data, 컴파일러가 자동 생성)
   */
  .text :
  {
    . = ALIGN(4);
    *(.text*)
    *(.rodata*)
    . = ALIGN(4);
  } > FLASH

  /*
   * .data의 초기값 원본이 FLASH에 저장된 위치 (LMA)
   *   Reset_Handler가 여기서부터 읽어서 RAM으로 복사함
   *   (Memfault 글은 _etext를 쓰지만, .data가 .text 바로 뒤에 온다는 가정이 필요해서
   *    LOADADDR로 링커에게 직접 물어봄)
   */
  _sidata = LOADADDR(.data);

  /*
   * 초기값 있는 전역/정적 변수 (예: int counter = 5;)
   *   > RAM AT > FLASH
   *     VMA (실행 주소) = RAM   : 프로그램이 변수를 읽고 쓰는 곳
   *     LMA (저장 주소) = FLASH : 초기값 5가 보관되는 곳 (RAM은 꺼지면 지워지므로)
   *   → 켤 때마다 Reset_Handler가 _sidata(FLASH) → _sdata~_edata(RAM) 복사
   */
  .data :
  {
    . = ALIGN(4);
    _sdata = .;               /* 포스트잇: .data 시작 (RAM) */
    *(.data*)
    . = ALIGN(4);
    _edata = .;               /* 포스트잇: .data 끝 (RAM) */
  } > RAM AT > FLASH

  /*
   * 초기값 없는(=0) 전역/정적 변수 (예: int buffer[100];)
   *   - 0이면 되므로 FLASH에 원본을 저장하지 않음 (AT > FLASH 없음)
   *   - 켤 때마다 Reset_Handler가 _sbss~_ebss를 0으로 채움
   *   - COMMON: 초기값 없는 전역 변수를 GCC가 COMMON에 넣는 경우가 있어 함께 모음
   */
  .bss :
  {
    . = ALIGN(4);
    _sbss = .;                /* 포스트잇: .bss 시작 (RAM) */
    *(.bss*)
    *(COMMON)
    . = ALIGN(4);
    _ebss = .;                /* 포스트잇: .bss 끝 (RAM) */
  } > RAM

  /* RAM 배치 결과:
   *   0x20000000 [ .data ][ .bss ][ ...빈 공간... ][ 스택 ↓ ] 0x20020000 (_estack)
   */
}
