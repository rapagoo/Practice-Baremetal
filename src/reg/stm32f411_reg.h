#ifndef STM32F411_REG_H
#define STM32F411_REG_H

#include <stdint.h>

/* RCC (RM0383 2.3 메모리 맵, 6.3.9 AHB1ENR) */
#define RCC_BASE 0x40023800UL
#define RCC_AHB1ENR (*(volatile uint32_t *)(RCC_BASE + 0x30UL))

/* GPIOA (RM0383 2.3 메모리 맵, 8.4.1 MODER, 8.4.7 BSRR) */
#define GPIOA_BASE 0x40020000UL
#define GPIOA_MODER (*(volatile uint32_t *)(GPIOA_BASE + 0x00UL))
#define GPIOA_BSRR (*(volatile uint32_t *)(GPIOA_BASE + 0x18UL))

#endif /* STM32F411_REG_H */
