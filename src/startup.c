#include <stdint.h>

extern uint32_t _estack;
void Reset_Handler(void);

__attribute__((section(".isr_vector")))
const uint32_t vector_table[] = {
    (uint32_t)&_estack,
    (uint32_t)&Reset_Handler,
};

extern uint32_t _sidata, _sdata, _edata, _sbss, _ebss;   /* 포스트잇들 */
int main(void);                                          /* main.c에 만들 함수 */

void Reset_Handler(void)
{
    /* 1. .data 베끼기: 공책 → 화이트보드 */
    uint32_t *src = &_sidata;
    uint32_t *dst = &_sdata;
    while (dst < &_edata) {
        *dst = *src;
        dst++;
        src++;
    }

    /* 2. .bss 닦기: 0으로 */
    dst = &_sbss;
    while (dst < &_ebss) {
        *dst = 0;
        dst++;
    }

    /* 3. main 시작 */
    main();

    while (1) { }   /* main이 혹시 끝나면 여기서 멈춤 */
}