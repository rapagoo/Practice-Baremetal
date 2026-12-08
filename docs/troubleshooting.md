# Troubleshooting

막힌 지점을 **증상 → 원인 → 해결 → 배운 점** 순서로 기록합니다.

| # | 단계 | 증상 | 원인 | 해결 |
|---|---|---|---|---|
| 1 | 01 | 빌드는 성공하지만 `objdump -h`에서 `.isr_vector` 크기가 0이고, `0x08000000`에 `Reset_Handler`가 놓임. 벡터 테이블은 `isr_vector`라는 별도 섹션으로 뒤쪽에 배치됨 | `startup.c`의 `section("isr_vector")`에 `.`이 빠져 링커 스크립트의 `KEEP(*(.isr_vector))`와 이름이 달랐음. 매칭되지 않은 섹션(orphan)은 링커가 임의 위치에 둠 | `section(".isr_vector")`로 수정. 빌드 후 `objdump -h`로 `.isr_vector`가 `08000000`, 크기 8인지 확인 |
| 2 | 01 | `comparison between pointer and integer`, `makes pointer from integer without a cast` 경고 | `Reset_Handler`에서 링커 심볼을 `&` 없이 사용(`_sbss`, `_ebss`). `.data` 복사 루프의 끝 조건에 `_edata` 대신 `_sdata`를 씀 | `&_edata`, `&_sbss`, `&_ebss`로 수정. 링커 심볼은 위치만 의미가 있으므로 항상 `&`로 사용 |
| 3 | 01 | (링크 전 발견) `startup.c`에서 `_edata`, `_sbss`, `_ebss`를 쓰면 `undefined reference`가 날 상황 | 링커 스크립트에 `_edata = .;` 대신 `*(.edata*)`처럼 섹션 수집 문법을 씀. 그런 입력 섹션이 없어 아무것도 담기지 않고 심볼도 정의되지 않음 | `_edata = .;`, `_sbss = .;`, `_ebss = .;`로 수정. `*(...)` = 섹션 담기, `이름 = .;` = 심볼 정의 |
| 4 | 01 | (리뷰에서 발견) `-O2`나 `-ffunction-sections` 사용 시 일부 코드가 `.text`에 들어가지 않을 수 있음 | `*(.text)`는 이름이 정확히 `.text`인 섹션만 담음. `.text.startup`, `.text.<함수명>` 등이 빠짐 | `*(.text*)`로 수정 |
