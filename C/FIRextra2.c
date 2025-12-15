#include <stdio.h>
#include <math.h>
#include "platform.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "xil_io.h"
#include "sleep.h"
#include "xuartps_hw.h"

// ==========================================================
// 1. DEFINICIONES DE HARDWARE
// ==========================================================
#define DAC_BASE_ADDR       XPAR_PEPINO_0_S00_AXI_BASEADDR

// Offsets
#define REG_CONTROL_OFFSET  0x00
#define REG_ADDR_OFFSET     0x04
#define REG_DATA_OFFSET     0x08
#define REG_READ_OFFSET     0x0C

// Máscaras
#define MASK_START          0x01
#define MASK_WREN           0x02

// --- SELECTORES DEL MULTIPLEXOR ---
#define MUX_SEL_ADC         0x00        // ADC Crudo (Ruido)
#define MUX_SEL_MAV         0x10        // MAV
#define MUX_SEL_FREQ        0x20        // Frecuencia
#define MUX_SEL_FIR         0x30        // <--- NUEVO: FILTRO FIR HARDWARE
#define MASK_MUX_BITS       0x30

#define PI 3.14159265

// ==========================================================
// 2. FUNCIONES AUXILIARES
// ==========================================================

void DAC_WriteRAM(u32 address, u32 data) {
    Xil_Out32(DAC_BASE_ADDR + REG_ADDR_OFFSET, address);
    Xil_Out32(DAC_BASE_ADDR + REG_DATA_OFFSET, data);
    u32 ctrl = Xil_In32(DAC_BASE_ADDR + REG_CONTROL_OFFSET);
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl | MASK_WREN);
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl & ~MASK_WREN);
}

void DAC_StartSequence() {
    u32 ctrl = Xil_In32(DAC_BASE_ADDR + REG_CONTROL_OFFSET);
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl | MASK_START);
    usleep(1);
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl & ~MASK_START);
}

u32 Read_DSP_Value(u32 mode_selector) {
    u32 ctrl = Xil_In32(DAC_BASE_ADDR + REG_CONTROL_OFFSET);
    // Limpiamos los bits de selección y ponemos los nuevos
    ctrl &= ~MASK_MUX_BITS;
    ctrl |= mode_selector;
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl);

    // Leemos el resultado
    return Xil_In32(DAC_BASE_ADDR + REG_READ_OFFSET);
}

// ==========================================================
// 3. GENERADOR DE ONDAS
// ==========================================================
void Update_Waveform(int tipo, int periodo_muestras, float amplitud) {
    u32 ram_size = 16384;
    u32 val = 0;

    xil_printf("\n\r>>> ONDA NUEVA: Tipo %d | Periodo %d | Amp %.2f <<<\n\r",
               tipo, periodo_muestras, amplitud);

    for (u32 addr = 0; addr < ram_size; addr++) {
        int pos_ciclo = addr % periodo_muestras;

        if (tipo == 1) { // CUADRADA
            if (pos_ciclo < (periodo_muestras / 2)) val = 4095; else val = 0;
        }
        else if (tipo == 2) { // SENOIDAL
            double angulo = (double)pos_ciclo * 2.0 * PI / (double)periodo_muestras;
            val = (u32)(2047.0 + (2047.0 * sin(angulo)));
        }
        else if (tipo == 3) { // TRIANGULAR
            if (pos_ciclo < (periodo_muestras / 2)) {
                val = (u32)((double)pos_ciclo * 4095.0 / (double)(periodo_muestras/2));
            } else {
                int pos_bajada = pos_ciclo - (periodo_muestras/2);
                val = (u32)(4095.0 - ((double)pos_bajada * 4095.0 / (double)(periodo_muestras/2)));
            }
        }

        val = (u32)((float)val * amplitud);
        if (val > 4095) val = 4095;
        DAC_WriteRAM(addr, val);
    }
    DAC_StartSequence();
}

// ==========================================================
// 4. MAIN - DEMOSTRACIÓN DE FILTRO FIR HARDWARE
// ==========================================================
int main() {
    init_platform();
    xil_printf("\n\r=== PRACTICA FINAL 1.4.2: FILTRO FIR VHDL ===\n\r");
    xil_printf("Comparativa: ADC Crudo (Ruido) vs ADC Filtrado (Hardware)\n\r");

    // Configuración Inicial
    int onda_actual = 2;        // Empezamos con Senoidal (se ve mejor el filtro)
    int periodo_actual = 256;   // Un poco lenta para ver los datos
    float amp_actual = 0.9;

    Update_Waveform(onda_actual, periodo_actual, amp_actual);

    u32 adc_raw;
    u32 adc_fir; // <--- Valor del filtro FIR
    u32 freq_val;
    char tecla;

    while(1) {
        // --- CONTROL TECLADO ---
        if (XUartPs_IsReceiveData(STDIN_BASEADDRESS)) {
            tecla = inbyte();
            if (tecla == '1') Update_Waveform(1, periodo_actual, amp_actual);
            if (tecla == '2') Update_Waveform(2, periodo_actual, amp_actual);
            if (tecla == '3') Update_Waveform(3, periodo_actual, amp_actual);
            if (tecla == 'w') { periodo_actual /= 2; Update_Waveform(onda_actual, periodo_actual, amp_actual); }
            if (tecla == 's') { periodo_actual *= 2; Update_Waveform(onda_actual, periodo_actual, amp_actual); }
        }

        // --- LECTURA DE DATOS ---

        // 1. Leer ADC tal cual llega (con ruido)
        adc_raw = Read_DSP_Value(MUX_SEL_ADC) & 0xFFF;

        // 2. Leer ADC procesado por la FPGA (Filtro FIR Gaussiano)
        // ESTO ES LO QUE PIDE EL PUNTO 1.4.2
        adc_fir = Read_DSP_Value(MUX_SEL_FIR) & 0xFFF;

        // 3. Leer Frecuencia
        freq_val = Read_DSP_Value(MUX_SEL_FREQ) & 0xFFFF;
        u32 freq_hz = freq_val * 763;

        // --- IMPRIMIR COMPARATIVA ---
        // Fíjate como 'adc_fir' debería ser más estable que 'adc_raw'
        xil_printf("ADC Raw: %04d | >> FIR HW: %04d << | Freq: %d Hz\r",
                   adc_raw, adc_fir, freq_hz);

        usleep(100000); // 100ms
    };

    cleanup_platform();
    return 0;
}
