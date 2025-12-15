#include <stdio.h>
#include "platform.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "xil_io.h"
#include "sleep.h"

// ==========================================================
// 1. DEFINICIONES DE HARDWARE
// ==========================================================
// Asegúrate de que XPAR_PEPINO_0... coincide con tu xparameters.h
#define DAC_BASE_ADDR       XPAR_PEPINO_0_S00_AXI_BASEADDR

// Offsets de registros AXI
#define REG_CONTROL_OFFSET  0x00
#define REG_ADDR_OFFSET     0x04
#define REG_DATA_OFFSET     0x08
#define REG_READ_OFFSET     0x0C

// Máscaras de Bits (Registro de Control)
#define MASK_START          0x01
#define MASK_WREN           0x02

// Máscaras para el Multiplexor de Lectura (Bits 5 y 4)
#define MUX_SEL_ADC         0x00        // "00" -> ADC Raw
#define MUX_SEL_MAV         0x10        // "01" -> MAV
#define MUX_SEL_FREQ        0x20        // "10" -> Frecuencia
#define MASK_MUX_BITS       0x30        // Limpia bits 4 y 5

// ==========================================================
// 2. FUNCIONES AUXILIARES
// ==========================================================

// Escribir en la RAM del DAC (Dirección + Dato + Pulso Write)
void DAC_WriteRAM(u32 address, u32 data) {
    Xil_Out32(DAC_BASE_ADDR + REG_ADDR_OFFSET, address);
    Xil_Out32(DAC_BASE_ADDR + REG_DATA_OFFSET, data);

    // Read-Modify-Write para no tocar otros bits
    u32 ctrl = Xil_In32(DAC_BASE_ADDR + REG_CONTROL_OFFSET);
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl | MASK_WREN);
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl & ~MASK_WREN);
}

// Iniciar la secuencia de disparo del DAC
void DAC_StartSequence() {
    u32 ctrl = Xil_In32(DAC_BASE_ADDR + REG_CONTROL_OFFSET);
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl | MASK_START);
    usleep(1);
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl & ~MASK_START);
}

// Leer valor del DSP seleccionando el canal (Multiplexor)
u32 Read_DSP_Value(u32 mode_selector) {
    u32 ctrl = Xil_In32(DAC_BASE_ADDR + REG_CONTROL_OFFSET);

    // Cambiamos solo los bits del multiplexor
    ctrl &= ~MASK_MUX_BITS;
    ctrl |= mode_selector;

    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl);

    // Leemos el registro 3 que ahora tiene el dato que pedimos
    return Xil_In32(DAC_BASE_ADDR + REG_READ_OFFSET);
}

// ==========================================================
// 3. MAIN
// ==========================================================
int main() {
    init_platform();
    xil_printf("\n\r=== Sistema Final DSP: DAC + ADC + MAV + Freq ===\n\r");

    // ------------------------------------------------------------------
    // A. CARGA DE ONDA: CUADRADA ESTABLE (Medium Speed)
    // ------------------------------------------------------------------
    // Usamos el bit 0x40 (64). Cambia cada 64 muestras.
    // Periodo = 128 muestras.
    // Frecuencia aprox = 6000 Hz.
    // Esto asegura que en la ventana de 1024 muestras entren ~8 ciclos.
    // RESULTADO: Frecuencia siempre visible (nunca 0) y MAV estable.
    // ------------------------------------------------------------------
    xil_printf("Cargando Onda Cuadrada Optima (64 samples/edge)...\n\r");

    u32 ram_size = 16384;
    u32 val = 0;

    for (u32 addr = 0; addr < ram_size; addr++) {
        if ( (addr & 0x40) == 0 ) {
            val = 4095; // 3.3V
        } else {
            val = 0;    // 0V
        }
        DAC_WriteRAM(addr, val);
    }
    xil_printf("RAM Cargada.\n\r");

    // ------------------------------------------------------------------
    // B. ARRANCAR HARDWARE
    // ------------------------------------------------------------------
    DAC_StartSequence();
    xil_printf("Hardware en marcha. Monitorizando...\n\r");

    // ------------------------------------------------------------------
    // C. BUCLE INFINITO DE LECTURA
    // ------------------------------------------------------------------
    u32 adc_raw, mav_raw, freq_count;
    u32 adc_mv, mav_mv, freq_hz;

    while(1) {
        // 1. Leer datos crudos del Hardware
        adc_raw    = Read_DSP_Value(MUX_SEL_ADC) & 0xFFF;
        mav_raw    = Read_DSP_Value(MUX_SEL_MAV) & 0xFFF;
        freq_count = Read_DSP_Value(MUX_SEL_FREQ) & 0xFFFF;

        // 2. Conversión a Milivoltios (ADC y MAV)
        // Regla de tres: (Valor * 3300mV) / 4096 pasos
        adc_mv = (adc_raw * 3300) / 4096;
        mav_mv = (mav_raw * 3300) / 4096;

        // 3. Conversión de Frecuencia a Hz
        // NOTA: Si NO cambiaste el VHDL (Window=1024), usa 763.
        // Si cambiaste el VHDL a 16384, usa 48.
        // Asumo Window=1024 por tus logs anteriores:
        freq_hz = freq_count * 763;

        // 4. Imprimir resultados
        // \r permite sobreescribir la línea si usas una terminal compatible,
        // si no, usa \n para nueva línea.
        xil_printf("ADC: %04d (%04d mV) | MAV: %04d (%04d mV) | Freq: %d Hz\r\n",
                   adc_raw, adc_mv, mav_raw, mav_mv, freq_hz);

        usleep(200000); // Refresco cada 200ms
    };

    cleanup_platform();
    return 0;
}

