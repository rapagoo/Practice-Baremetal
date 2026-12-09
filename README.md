# Practice-Baremetal

**STM32F411(NUCLEO-F411RE)에서 CubeMX·HAL 없이 레지스터만으로 펌웨어를 처음부터 올려 보는 실습 기록**입니다.
리셋 직후 벡터 테이블부터 링커 스크립트, 클럭, 인터럽트, UART까지 레퍼런스 매뉴얼을 보고 직접 작성합니다.

- 보드: STM32 NUCLEO-F411RE (Cortex-M4F, Flash 512KB, SRAM 128KB)
- 툴체인: `arm-none-eabi-gcc`, `make`, OpenOCD + `arm-none-eabi-gdb`
- 규칙
  - CubeMX / HAL / LL 사용하지 않음
  - 1~2단계는 CMSIS 헤더 없이 레지스터 주소를 직접 정의 (`src/reg/`)
  - 3단계부터 CMSIS 코어 헤더(`core_cm4.h`) 사용 허용

## 진행 현황

| 단계 | 주제 | 핵심 내용 | 상태 | 문서 |
|---|---|---|---|---|
| 01 | 리셋 → LED | 링커 스크립트, 벡터 테이블, `Reset_Handler`(.data 복사 / .bss 초기화), GPIO 출력 | ✅ | [docs/step1.md](docs/step1.md) |
| 02 | 버튼 인터럽트 | SYSCFG·EXTI·NVIC, weak `Default_Handler`, pending 비트 | ⬜ | [docs/step2.md](docs/step2.md) |
| 03 | SysTick · 클럭 | 1ms 틱, HSI 16MHz → PLL 100MHz, Flash latency, MCO 측정 | ⬜ | [docs/step3.md](docs/step3.md) |
| 04 | USART2 | 폴링 송신 → 인터럽트 + 링 버퍼 수신, BRR 계산, `printf` 리타깃 | ⬜ | [docs/step4.md](docs/step4.md) |
| 05 | SPI + DMA | 레지스터 기반 SPI 드라이버, DMA 연동, 파형 캡처 | ⬜ | |
| 06 | UART 부트로더 | Flash 영역 분할, 수신 → 기록 → CRC 검증 → 앱 점프 | ⬜ | |

⬜ 예정 · 🟨 진행 중 · ✅ 완료

> 이후 계획: 3~4단계 이후 이 저장소의 링커 스크립트·`startup.c`·드라이버 위에 FreeRTOS를 올리는 실습을 별도 저장소에서 진행 (SysTick·PendSV·SVC, 작업별 스택, 힙 배치 확인)

## 단계별 체크리스트

### 01. 리셋 → LED (LD2 = PA5)
- [x] 링커 스크립트: `MEMORY`(FLASH `0x08000000` 512K, RAM `0x20000000` 128K), `.isr_vector` / `.text` / `.data` / `.bss`
- [x] `.data`의 LMA(FLASH)와 VMA(RAM)를 분리하고, 경계 심볼을 `Reset_Handler`에서 사용
- [x] 벡터 테이블: [0] 초기 SP, [1] `Reset_Handler`
- [x] `Reset_Handler`: `.data` 복사 → `.bss` 0 초기화 → `main()`
- [x] RCC로 GPIOA 클럭 활성화, `MODER` 출력 설정, `BSRR`로 토글
- [x] 확인: `objdump -h`, `.map`의 VMA/LMA, GDB로 `0x08000000` 첫 8바이트 확인
- [x] 일부러 고장 내 보기: `.data` 복사 제거 시 초기화된 전역 변수 관찰

### 02. 버튼 인터럽트 (B1 = PC13, active low)
- [ ] SYSCFG 클럭 활성화, `EXTICR`로 PC13 → EXTI13 연결
- [ ] EXTI `IMR`, `FTSR` 설정
- [ ] NVIC `ISER`로 `EXTI15_10` 활성화 (벡터 위치 = IRQ 번호 + 16)
- [ ] 벡터 테이블 확장, weak 별칭으로 `Default_Handler` 연결
- [ ] 일부러 고장 내 보기: 핸들러에서 pending 비트를 지우지 않으면?

### 03. SysTick · 클럭
- [ ] HSI 16MHz 기준 SysTick 1ms 틱, `delay_ms()`
- [ ] PLL 100MHz: M/N/P 계산, PWR 전압 스케일(VOS), Flash latency, APB1 분주(≤ 50MHz)
- [ ] MCO1(PA8)로 클럭 출력 → 오실로스코프 / 로직 애널라이저로 측정, 캡처 첨부
- [ ] 일부러 고장 내 보기: latency 설정 없이 클럭을 올리면?

### 04. USART2 (ST-LINK VCP, PA2/PA3)
- [ ] GPIO 대체 기능(AF) 설정 — 번호는 데이터시트 AF 표에서 확인
- [ ] `BRR` 직접 계산 (16MHz / 100MHz 각각), 계산 과정 주석
- [ ] 폴링 송신 → RXNE 인터럽트 + 링 버퍼 수신
- [ ] `_write` 구현 + newlib-nano로 `printf` 연결 (`_sbrk`, 힙과 링커 스크립트 관계)
- [ ] [Practice-C-Cpp](https://github.com/rapagoo/Practice-C-Cpp)의 `uart_cli` hw 계층을 이 드라이버로 교체

### 05. SPI + DMA (대상: SPI NOR Flash, Winbond W25Q 시리즈)
- [ ] SPI 핀 AF 설정, `CR1`(모드·클럭 분주·마스터), 폴링 송수신으로 JEDEC ID 읽기
- [ ] RM0383 DMA 스트림·채널 매핑 표에서 SPI TX/RX 스트림 확인
- [ ] DMA로 페이지 읽기/쓰기, 전송 완료 인터럽트 처리
- [ ] 로직 애널라이저로 CS·SCK·MOSI·MISO 파형 캡처, 폴링 대비 CPU 점유 비교
- [ ] 6단계에서 펌웨어 이미지 저장소로 재사용할 수 있게 API 정리

### 06. UART 부트로더
- [ ] Flash 섹터 구성(16KB·64KB·128KB) 확인 후 부트로더 / 앱 영역 분할, 링커 스크립트 2개로 분리
- [ ] UART 수신 프로토콜 설계 (AN3155 참고): 헤더, 길이, 데이터, 응답
- [ ] Flash 지우기 / 쓰기 절차 구현 (unlock → erase → program → lock)
- [ ] 하드웨어 CRC 유닛으로 이미지 검증
- [ ] 앱 점프: MSP 설정, `VTOR` 재배치, 리셋 핸들러 호출
- [ ] 확장: 버튼으로 부트로더 진입, A/B 슬롯과 롤백

## 폴더 구조

```text
Makefile         빌드 규칙 (직접 작성)
linker.ld        링커 스크립트 (직접 작성)
src/
├─ startup.c     벡터 테이블, Reset_Handler
├─ main.c
├─ reg/          레지스터 주소·비트 정의
└─ drv/          gpio, exti, systick, rcc, uart ...
docs/
├─ stepN.md          단계별 정리 (참고한 RM 섹션, 확인 결과, 막힌 점)
└─ troubleshooting.md
```

## 참고 문서 (ST 공식)

| 문서 | 내용 |
|---|---|
| RM0383 | STM32F411 레퍼런스 매뉴얼 — 메모리 맵, RCC, GPIO, SYSCFG, EXTI, USART 등 레지스터 |
| DS10314 | STM32F411 데이터시트 — 핀 배치, 대체 기능(AF) 표, 전기적 특성 |
| PM0214 | Cortex-M4 프로그래밍 매뉴얼 — 예외 모델, NVIC, SysTick |
| UM1724 | Nucleo-64 보드 사용자 매뉴얼 — LED·버튼·ST-LINK VCP 연결 |
| AN4031 | STM32F2/F4/F7 DMA 컨트롤러 사용 가이드 (5단계) |
| AN2606 | STM32 내장 시스템 메모리 부트로더 (6단계 설계 참고) |
| AN3155 | 내장 부트로더의 USART 프로토콜 (6단계 프로토콜 설계 참고) |

## 학습 자료

| 자료 | 활용 단계 | 내용 |
|---|---|---|
| Memfault *Interrupt* 블로그 — "From Zero to main()" 연재 | 1단계 | 리셋부터 `main()`까지: 스타트업 코드, 링커 스크립트, `.data`/`.bss` 초기화 |
| Memfault *Interrupt* 블로그 — "How to Write a Bootloader from Scratch" | 6단계 | 부트로더 / 앱 분리, 점프, 벡터 테이블 재배치 |
| Miro Samek, *Modern Embedded Systems Programming* (YouTube) | 1~4단계 | 베어메탈 스타트업, 인터럽트, 레지스터 수준 설명 |
| Winbond W25Q 시리즈 데이터시트 | 5단계 | SPI NOR Flash 명령, 타이밍 |

## 배운 점

> 단계를 마칠 때마다 채웁니다.

### 01. 리셋 → LED
- CPU가 리셋 시 스스로 하는 일은 벡터 테이블 `[0]`→MSP, `[1]`→PC 로드뿐. `main()` 전의 C 환경(.data 복사, .bss 0 초기화)은 스타트업 코드의 몫
- 링커 스크립트는 섹션 배치(`*(...)`)와 위치 심볼(`이름 = .;`)로 `startup.c`와 연결됨. 이름이 한 글자만 달라도 에러 없이 잘못 배치될 수 있어 `objdump -h`로 확인하는 습관이 필요
- `.data`는 VMA(RAM)와 LMA(FLASH)가 다르고, 복사를 빼면 초기값이 RAM에 오지 않음. 리셋은 RAM을 지우지 않아 이런 버그가 개발 중엔 숨을 수 있음
- Thumb 비트: 벡터의 함수 주소 LSB = 1 → xPSR.T. 컴파일러가 자동으로 붙임
- 레지스터는 메모리 주소에 있는 스위치 판. 공유 레지스터는 `|=` / `&= ~`로 해당 비트만, `BSRR`처럼 쓰기 전용 set/reset 레지스터는 `=`로
- 결과가 기대와 같아 보여도 내 변경 때문인지 확인 (delay 값 변경, 크기·주소 변화, `0xDEADBEEF` 심기)
- 상세: [docs/step1.md](docs/step1.md), [docs/troubleshooting.md](docs/troubleshooting.md)
