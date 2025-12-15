#include <stdio.h>
#include <math.h>           // <--- Necesario para seno/coseno
#include "platform.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "xil_io.h"
#include "sleep.h"
#include "xuartps_hw.h"     // <--- Necesario para leer el teclado

// ==========================================================
// 1. DEFINICIONES DE HARDWARE (Tu config original)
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
#define MUX_SEL_ADC         0x00
#define MUX_SEL_MAV         0x10
#define MUX_SEL_FREQ        0x20
#define MASK_MUX_BITS       0x30

#define PI 3.14159265

// ==========================================================
// 2. FUNCIONES AUXILIARES DE HARDWARE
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
    ctrl &= ~MASK_MUX_BITS;
    ctrl |= mode_selector;
    Xil_Out32(DAC_BASE_ADDR + REG_CONTROL_OFFSET, ctrl);
    return Xil_In32(DAC_BASE_ADDR + REG_READ_OFFSET);
}

// ==========================================================
// 3. NUEVA FUNCIÓN: GENERADOR DE ONDAS MATEMÁTICO
// ==========================================================
// tipo: 1=Cuadrada, 2=Senoidal, 3=Triangular
// periodo_muestras: Cuantas muestras dura un ciclo (Menos = Mas agudo)
// amplitud: 0.0 a 1.0 (Volumen)
void Update_Waveform(int tipo, int periodo_muestras, float amplitud) {
    u32 ram_size = 16384;
    u32 val = 0;
    int i;

    xil_printf("\n\r>>> Generando Onda: Tipo %d | Periodo %d | Amp %.2f <<<\n\r",
               tipo, periodo_muestras, amplitud);

    for (u32 addr = 0; addr < ram_size; addr++) {
        // Calculamos la posición relativa dentro del ciclo (0 a periodo)
        int pos_ciclo = addr % periodo_muestras;

        // --- LOGICA DE FORMAS DE ONDA ---
        if (tipo == 1) { // CUADRADA
            if (pos_ciclo < (periodo_muestras / 2))
                val = 4095;
            else
                val = 0;
        }
        else if (tipo == 2) { // SENOIDAL
            // Formula: Centro + (Mitad * sin(angulo))
            // Angulo va de 0 a 2*PI
            double angulo = (double)pos_ciclo * 2.0 * PI / (double)periodo_muestras;
            val = (u32)(2047.0 + (2047.0 * sin(angulo)));
        }
        else if (tipo == 3) { // TRIANGULAR
            // Subida en la primera mitad, bajada en la segunda
            if (pos_ciclo < (periodo_muestras / 2)) {
                // Rampa subida
                val = (u32)((double)pos_ciclo * 4095.0 / (double)(periodo_muestras/2));
            } else {
                // Rampa bajada
                int pos_bajada = pos_ciclo - (periodo_muestras/2);
                val = (u32)(4095.0 - ((double)pos_bajada * 4095.0 / (double)(periodo_muestras/2)));
            }
        }

        // --- APLICAR AMPLITUD ---
        val = (u32)((float)val * amplitud);

        // --- SEGURIDAD ---
        if (val > 4095) val = 4095; // Nunca pasar de 3.3V

        DAC_WriteRAM(addr, val);
    }

    xil_printf(">>> Onda cargada en RAM. Reiniciando DAC...\n\r");
    DAC_StartSequence();
}

// ==========================================================
// 4. MAIN INTERACTIVO
// ==========================================================
int main() {
    init_platform();
    xil_printf("\n\r=== GENERADOR DE FUNCIONES & MEDIDOR DSP ===\n\r");
    xil_printf("Instrucciones de Control:\n\r");
    xil_printf(" [1] Onda Cuadrada   [2] Onda Senoidal   [3] Onda Triangular\n\r");
    xil_printf(" [w] Subir Frecuencia (Menos periodo)    [s] Bajar Frecuencia\n\r");
    xil_printf(" [d] Subir Volumen   [a] Bajar Volumen\n\r");
    xil_printf("============================================================\n\r");

    // Configuración Inicial
    int onda_actual = 1;        // Empezamos con Cuadrada
    int periodo_actual = 128;   // Periodo medio
    float amp_actual = 1.0;     // Volumen maximo

    // Cargamos la primera onda
    Update_Waveform(onda_actual, periodo_actual, amp_actual);

    // Variables de lectura
    u32 adc_raw, mav_raw, freq_count;
    u32 adc_mv, mav_mv, freq_hz;
    char tecla;

    while(1) {
        // --- A. GESTION DE TECLADO (NON-BLOCKING) ---
        // Comprobamos si hay una tecla pulsada en la terminal UART
        if (XUartPs_IsReceiveData(STDIN_BASEADDRESS)) {
            tecla = inbyte(); // Leemos la tecla

            int cambio = 0;

            // Logica del menu
            if (tecla == '1') { onda_actual = 1; cambio=1; }
            if (tecla == '2') { onda_actual = 2; cambio=1; }
            if (tecla == '3') { onda_actual = 3; cambio=1; }

            if (tecla == 'w') {
                periodo_actual /= 2; // Doble frecuencia
                if(periodo_actual < 8) periodo_actual = 8; // Limite agudo
                cambio=1;
            }
            if (tecla == 's') {
                periodo_actual *= 2; // Mitad frecuencia
                if(periodo_actual > 4096) periodo_actual = 4096; // Limite grave
                cambio=1;
            }

            if (tecla == 'a') { amp_actual -= 0.1; if(amp_actual < 0.1) amp_actual=0.1; cambio=1; }
            if (tecla == 'd') { amp_actual += 0.1; if(amp_actual > 1.0) amp_actual=1.0; cambio=1; }

            if (cambio) {
                Update_Waveform(onda_actual, periodo_actual, amp_actual);
                usleep(100000); // Pausa para que leas el mensaje
            }
        }

        // --- B. LECTURA DE DATOS (TU CODIGO ORIGINAL) ---
        adc_raw    = Read_DSP_Value(MUX_SEL_ADC) & 0xFFF;
        mav_raw    = Read_DSP_Value(MUX_SEL_MAV) & 0xFFF;
        freq_count = Read_DSP_Value(MUX_SEL_FREQ) & 0xFFFF;

        adc_mv = (adc_raw * 3300) / 4096;
        mav_mv = (mav_raw * 3300) / 4096;

        // Nota: Al cambiar el periodo, la frecuencia real cambia.
        // Tu hardware mide cruces. Si cambias el periodo de la onda en RAM,
        // la frecuencia leida DEBERÍA cambiar.
        freq_hz = freq_count * 763;

        // Imprimir
        xil_printf("ADC: %04d (%04d mV) | MAV: %04d | Freq: %d Hz | Onda: %d\r",
                   adc_raw, adc_mv, mav_raw, freq_hz, onda_actual);

        usleep(200000); // Refresco
    };

    cleanup_platform();
    return 0;
}
