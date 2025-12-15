library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity TopLevel_DAC_System is
    Port ( 
        CLK_200MHZ : in  STD_LOGIC;
        RST        : in  STD_LOGIC;
        START_BTN  : in  STD_LOGIC;
        
        -- Interfaz de Escritura RAM
        WR_ENA_IN  : in  STD_LOGIC;
        ADDR_WR_IN : in  STD_LOGIC_VECTOR(13 downto 0);
        DATA_WR_IN : in  STD_LOGIC_VECTOR(11 downto 0);
        
        -- Interfaz ADC (Pmod JD)
        ADC_MISO   : in  STD_LOGIC;
        ADC_SCLK   : out STD_LOGIC;
        ADC_nCS    : out STD_LOGIC;
        
        -- Salidas de Datos hacia el Procesador (AXI)
        ADC_DATA_OUT : out STD_LOGIC_VECTOR(11 downto 0);
        MAV_DATA_OUT : out STD_LOGIC_VECTOR(11 downto 0); -- NUEVO
        FREQ_DATA_OUT: out STD_LOGIC_VECTOR(15 downto 0); -- NUEVO
        
        -- Salidas DAC (Pmod JC)
        PMOD_SCLK  : out STD_LOGIC;
        PMOD_nSYNC : out STD_LOGIC;
        PMOD_DIN   : out STD_LOGIC
    );
end TopLevel_DAC_System;

architecture Behavioral of TopLevel_DAC_System is

    -- Señales de interconexión DAC
    signal clk_25mhz_int : std_logic; 
    signal addr_ram      : std_logic_vector(13 downto 0);
    signal data_ram      : std_logic_vector(11 downto 0);
    signal data_to_dac   : std_logic_vector(15 downto 0);
    signal start_fsm     : std_logic;
    signal done_fsm      : std_logic;

    -- Señales de interconexión ADC y DSP
    signal adc_data_internal : std_logic_vector(11 downto 0);
    signal adc_drdy_pulse    : std_logic; 
    signal mav_result        : std_logic_vector(11 downto 0);
    signal freq_result       : std_logic_vector(15 downto 0);

    -- Componentes
    component DAC_Controller
        Port ( 
            CLK_IN : in STD_LOGIC; RST : in STD_LOGIC; START_IN : in STD_LOGIC; DATA_IN : in STD_LOGIC_VECTOR(15 downto 0);
            DONE_OUT : out STD_LOGIC; DAC_SCLK : out STD_LOGIC; DAC_nSYNC : out STD_LOGIC; DAC_DIN : out STD_LOGIC;
            CLK_OUT_SYS : out STD_LOGIC 
        );
    end component;

    component AddCtrl
        Port ( 
            CLK : in STD_LOGIC; RST : in STD_LOGIC; BTN_START : in STD_LOGIC; TX_DONE : in STD_LOGIC;
            ADDR_RAM : out STD_LOGIC_VECTOR(13 downto 0); START_STROBE : out STD_LOGIC
        );
    end component;

    component RAM_DAC
        Port ( clk : in STD_LOGIC; wr_ena : in STD_LOGIC; addr_rd : in STD_LOGIC_VECTOR(13 downto 0); addr_wr : in STD_LOGIC_VECTOR(13 downto 0); data_in : in STD_LOGIC_VECTOR(11 downto 0); data_out : out STD_LOGIC_VECTOR(11 downto 0) );
    end component;
    
    component ADC_Controller
        Port ( 
            CLK_200MHZ : in STD_LOGIC; RST : in STD_LOGIC; START : in STD_LOGIC;
            MISO : in STD_LOGIC; SCLK : out STD_LOGIC; nCS : out STD_LOGIC;
            DATA_OUT : out STD_LOGIC_VECTOR (11 downto 0); DRDY : out STD_LOGIC
        );
    end component;
    
    component DSP_Module
        Port ( 
            CLK : in STD_LOGIC; RST : in STD_LOGIC; SAMPLE_RDY : in STD_LOGIC; SAMPLE_IN : in STD_LOGIC_VECTOR(11 downto 0);
            MAV_OUT : out STD_LOGIC_VECTOR(11 downto 0); FREQ_OUT : out STD_LOGIC_VECTOR(15 downto 0)
        );
    end component;

begin

    -- 1. Controlador del DAC
    Inst_DAC_Controller: DAC_Controller
    port map(
        CLK_IN      => CLK_200MHZ,
        RST         => RST,
        START_IN    => start_fsm,
        DATA_IN     => data_to_dac,
        DONE_OUT    => done_fsm,
        DAC_SCLK    => PMOD_SCLK,
        DAC_nSYNC   => PMOD_nSYNC,
        DAC_DIN     => PMOD_DIN,
        CLK_OUT_SYS => clk_25mhz_int 
    );

    -- 2. Controlador de Direcciones
    Inst_AddCtrl: AddCtrl
    port map(
        CLK          => clk_25mhz_int, 
        RST          => RST,
        BTN_START    => START_BTN,
        TX_DONE      => done_fsm,      
        ADDR_RAM     => addr_ram,
        START_STROBE => start_fsm
    );

    -- 3. Memoria RAM
    Inst_RAM: RAM_DAC
    port map(
        clk      => clk_25mhz_int,
        wr_ena   => WR_ENA_IN,   
        addr_wr  => ADDR_WR_IN,  
        data_in  => DATA_WR_IN,  
        addr_rd  => addr_ram,
        data_out => data_ram
    );
    
    -- 4. Controlador ADC
    Inst_ADC: ADC_Controller
    port map(
        CLK_200MHZ => CLK_200MHZ, 
        RST        => RST,
        START      => '1',        
        MISO       => ADC_MISO,
        SCLK       => ADC_SCLK,
        nCS        => ADC_nCS,
        DATA_OUT   => adc_data_internal,
        DRDY       => adc_drdy_pulse    
    );
    
    -- 5. Módulo DSP (Procesamiento)
    Inst_DSP: DSP_Module
    port map(
        CLK        => CLK_200MHZ,
        RST        => RST,
        SAMPLE_RDY => adc_drdy_pulse, 
        SAMPLE_IN  => adc_data_internal,
        MAV_OUT    => mav_result,
        FREQ_OUT   => freq_result
    );
    
    -- ==========================================
    -- ADAPTACIÓN DE SALIDAS
    -- ==========================================
    
    -- DAC: Relleno de ceros
    data_to_dac <= "00" & data_ram & "00";
    
    -- Salidas hacia el AXI (Procesador)
    ADC_DATA_OUT  <= adc_data_internal;
    MAV_DATA_OUT  <= mav_result;
    FREQ_DATA_OUT <= freq_result;

end Behavioral;