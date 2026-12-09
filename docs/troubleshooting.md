# Troubleshooting

막힌 지점을 **증상 → 원인 → 해결 → 배운 점** 순서로 기록합니다.

| # | 단계 | 증상 | 원인 | 해결 |
|---|---|---|---|---|
| 1 | 01 | 빌드는 성공하지만 `objdump -h`에서 `.isr_vector` 크기가 0이고, `0x08000000`에 `Reset_Handler`가 놓임. 벡터 테이블은 `isr_vector`라는 별도 섹션으로 뒤쪽에 배치됨 | `startup.c`의 `section("isr_vector")`에 `.`이 빠져 링커 스크립트의 `KEEP(*(.isr_vector))`와 이름이 달랐음. 매칭되지 않은 섹션(orphan)은 링커가 임의 위치에 둠 | `section(".isr_vector")`로 수정. 빌드 후 `objdump -h`로 `.isr_vector`가 `08000000`, 크기 8인지 확인 |
| 2 | 01 | `comparison between pointer and integer`, `makes pointer from integer without a cast` 경고 | `Reset_Handler`에서 링커 심볼을 `&` 없이 사용(`_sbss`, `_ebss`). `.data` 복사 루프의 끝 조건에 `_edata` 대신 `_sdata`를 씀 | `&_edata`, `&_sbss`, `&_ebss`로 수정. 링커 심볼은 위치만 의미가 있으므로 항상 `&`로 사용 |
| 3 | 01 | (링크 전 발견) `startup.c`에서 `_edata`, `_sbss`, `_ebss`를 쓰면 `undefined reference`가 날 상황 | 링커 스크립트에 `_edata = .;` 대신 `*(.edata*)`처럼 섹션 수집 문법을 씀. 그런 입력 섹션이 없어 아무것도 담기지 않고 심볼도 정의되지 않음 | `_edata = .;`, `_sbss = .;`, `_ebss = .;`로 수정. `*(...)` = 섹션 담기, `이름 = .;` = 심볼 정의 |
| 4 | 01 | (리뷰에서 발견) `-O2`나 `-ffunction-sections` 사용 시 일부 코드가 `.text`에 들어가지 않을 수 있음 | `*(.text)`는 이름이 정확히 `.text`인 섹션만 담음. `.text.startup`, `.text.<함수명>` 등이 빠짐 | `*(.text*)`로 수정 |
| 5 | 01 | `monitor reset halt` 직후 OpenOCD는 `pc: 0x08000008 msp: 0x20020000`을 출력했는데, GDB `info registers sp pc`는 `sp 0x2001ffd8`, `pc <delay+18>`(리셋 전 값)을 보여 줌 | `monitor` 명령은 GDB를 거치지 않고 OpenOCD에 직접 전달됨. GDB는 리셋을 모른 채 캐시해 둔 레지스터 값을 그대로 표시 | `monitor reset halt` 뒤 `maintenance flush register-cache` 후 다시 조회. 값이 이상하면 도구가 오래된 정보를 보여 주는지 먼저 의심 |
| 6 | 01 | 전날 잘 되던 OpenOCD가 `Error: open failed`로 실패. WSL에서 USB 장치가 보이지 않음 | `usbipd attach`는 보드 재연결, PC 재부팅/절전, WSL 재시작 시 해제됨 | PowerShell에서 `usbipd list`로 BUSID 확인 후 `usbipd attach --wsl --busid <id>`. `--auto-attach`를 붙이면 창을 켜 둔 동안 자동 재연결. 윈도우 `usbipd list`는 `Attached`인데 WSL에 장치가 없으면(유령 연결, WSL 재시작 후 발생) `usbipd detach --busid <id>` 후 다시 `attach`. 보드를 다른 포트에 꽂으면 BUSID가 바뀜 |
| 7 | 01 | OpenOCD를 켜 둔 상태에서 `make flash` → `in procedure 'program'`, `** OpenOCD init failed **` | ST-LINK는 한 프로그램만 사용 가능. 실행 중인 OpenOCD가 장치를 점유해 `make flash` 안의 두 번째 OpenOCD가 열지 못함 | 디버깅 중에는 GDB에서 `monitor reset halt` → `load`. GDB 없이 올릴 때는 OpenOCD를 끈 상태에서 `make flash` |
| 8 | 01 | GDB에서 `"monitor" command not supported by this target.` | OpenOCD를 재시작하면 GDB 연결이 끊김. 연결 전 GDB는 로컬 `.elf` 파일만 대상으로 하므로 `monitor`를 보낼 곳이 없음 | `target extended-remote :3333`으로 다시 연결. OpenOCD를 껐다 켤 때마다 재연결 필요 |
| 9 | 01 | `.data` 복사를 제거하는 실험에서 `load` 후에도 `counter = 5`로 정상 동작 | 소스를 실제로 수정하지 않은 상태였음. `load` 출력의 `.text size 0xf8`가 이전과 같았던 것이 단서 | 수정 → `make` → `size`로 크기 변화 확인 → GDB `file build/app.elf`로 새 파일 재로딩 → `load`. 결과가 기대와 같아도 변경이 실제로 반영됐는지(크기, 주소) 먼저 확인 |
