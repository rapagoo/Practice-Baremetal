# Step 1

## 목표

## 참고한 문서 섹션
| 문서 | 섹션 | 확인한 내용 |
|---|---|---|
| RM0383 | 3.3, Table 4 (Flash module organization) | Main memory = Sector 0~7, `0x08000000`~`0x0807FFFF`, 512KB (16K×4 + 64K + 128K×3) → `linker.ld` FLASH |
| RM0383 | 2.3.1 Embedded SRAM | SRAM 128KB, 시작 `0x20000000` → `linker.ld` RAM, `_estack` = `0x20020000` |

## 구현 메모

## 확인 결과
<!-- 로그, objdump/map 출력, 파형 캡처 등 -->

## 일부러 고장 내 보기

## 막힌 점
<!-- 상세 내용은 troubleshooting.md에 번호로 기록 -->
