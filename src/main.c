#include <stdint.h>
#include "reg/stm32f411_reg.h"

int counter = 5;
int zero_var;

/* 아무 일 없이 숫자만 세면서 시간 끌기 */
static void delay(volatile uint32_t count)
{
    while (count--) { }
}

int main(void)
{
    /* 1. GPIOA 전원 켜기 */
    RCC_AHB1ENR |= (1U << 0);

    /* 2. PA5를 출력 모드(01)로: 지우고 → 넣기 */
    GPIOA_MODER &= ~(3U << 10);
    GPIOA_MODER |=  (1U << 10);

    /* 3. 깜빡이기 */
    while (1) {
        counter++;
        zero_var++;
        GPIOA_BSRR = (1U << 5);   /* 켜기 */
        delay(1000000);
        GPIOA_BSRR = (1U << 21);   /* 끄기 */
        delay(1000000);
    }
}