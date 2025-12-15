#include <stdio.h>
#include "platform.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "xil_io.h"
#include "sleep.h"

// ==========================================================
// DEFINICIONES
// ==========================================================
// Asegúrate de que este nombre sea correcto (PEPINO_0)
#define DAC_BASE_ADDR       XPAR_PEPINO_0_S00_AXI_BASEADDR

// Offsets de los registros
#define REG_CONTROL_OFFSET  0x00 // Reg 0: Control (Start, WriteEnable)
#define REG_ADDR_OFFSET     0x04 // Reg 1: Dirección RAM
#define REG_DATA_OFFSET     0x08 // Reg 2: Dato para RAM (DAC)
#define REG_ADC_OFFSET      0x0C // Reg 3: Lectura del ADC (NUEVO)

// Máscaras de Bits para el REG_CONTROL
#define MASK_START          0x01  // Bit 0
#define MASK_WREN           0x02  // Bit 1

// ==========================================================
// FUNCIONES AUXILIARES
// ==========================================================

/**
 * Función para escribir un valor en la RAM del DAC (ATÓMICA).
 * Descomentada y corregida para que funcione correctamente.
 */
void DAC_WriteRAM(u32 address, u32 data) {
    // 1. Establecer Dirección y Dato
    Xil_Out32(DAC_BASE_ADDR + REG_ADDR_OFFSET, address);
    Xil_Out32(DAC_BASE_ADDR + REG_DATA_OFFSET, data);

    // 2. Generar pulso de escritura (WREN = 1)
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, MASK_WREN);

    // 3. Terminar pulso de escritura (WREN = 0)
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, 0x00);
}

/**
 * Función para iniciar la secuencia del DAC
 */
void DAC_StartSequence() {
    // Pulso de START para la FSM
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, MASK_START);
    usleep(1);
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, 0x00);
}

/**
 * NUEVA: Función para leer del ADC
 * Lee el Registro 3 (0x0C) donde el VHDL ha puesto el cable 'adc_val_wire'
 */
u32 ADC_Read() {
    // Leemos los 32 bits del registro
    u32 raw_data = Xil_In32(DAC_BASE_ADDR + REG_ADC_OFFSET);

    // El ADC es de 12 bits, aplicamos máscara por seguridad (0xFFF)
    return (raw_data & 0x0FFF);
}

// ==========================================================
// MAIN
// ==========================================================
int main() {
    init_platform();
    xil_printf("\n\r--- Test Sistema Completo: DAC Generando + ADC Leyendo ---\n\r");

    // ------------------------------------------------------
    // 1. Configurar DAC (Diente de Sierra)
    // ------------------------------------------------------
    xil_printf("1. Cargando RAM del DAC...\n\r");

    u32 ram_size = 16384;
    u32 val = 0;

    // NOTA: He quitado el Xil_Out32(MASK_WREN) de aquí fuera porque
    // la función DAC_WriteRAM ya se encarga de hacerlo pulso a pulso.

    for (u32 addr = 0; addr < ram_size; addr++) {
        // Generamos diente de sierra (0 a 4095)
        val = addr % 4096;
        DAC_WriteRAM(addr, val);
    }
    xil_printf("   -> RAM Cargada.\n\r");

    // ------------------------------------------------------
    // 2. Arrancar DAC
    // ------------------------------------------------------
    xil_printf("2. Disparando DAC (Salida Analogica Activa)...\n\r");
    DAC_StartSequence();

    // ------------------------------------------------------
    // 3. Bucle Principal: Leer ADC
    // ------------------------------------------------------
    xil_printf("3. Iniciando captura de ADC. Conecta DAC->ADC con un cable.\n\r");

    u32 adc_sample;
    u32 voltage_mv; // Para mostrar en milivoltios (aprox)

    while(1) {
        // A. Leer una muestra del ADC
        adc_sample = ADC_Read();

        // B. (Opcional) Convertir a milivoltios para que sea legible
        // Vref = 3.3V (3300mV), Resolución = 12 bits (4096 pasos)
        // mV = (sample * 3300) / 4096
        voltage_mv = (adc_sample * 3300) / 4096;

        // C. Imprimir por consola
        // Usamos \r para sobreescribir la linea o \n para nueva linea
        xil_printf("ADC Raw: %04d | Voltaje Aprox: %04d mV\r\n", adc_sample, voltage_mv);

        // D. Esperar un poco para no saturar la consola
        usleep(100000); // 100ms
    };

    cleanup_platform();
    return 0;
}
