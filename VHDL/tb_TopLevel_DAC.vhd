library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_TopLevel_DAC is

end tb_TopLevel_DAC;

architecture Behavioral of tb_TopLevel_DAC is

    -- 1. Declaramos el componente 
    component TopLevel_DAC_System
        Port ( 
            CLK_200MHZ : in  STD_LOGIC;
            RST        : in  STD_LOGIC;
            START_BTN  : in  STD_LOGIC;
            
            -- Interfaz de Escritura RAM 
            WR_ENA_IN  : in  STD_LOGIC;
            ADDR_WR_IN : in  STD_LOGIC_VECTOR(13 downto 0);
            DATA_WR_IN : in  STD_LOGIC_VECTOR(11 downto 0);
            
            -- Interfaz ADC 
            ADC_MISO   : in  STD_LOGIC;
            ADC_SCLK   : out STD_LOGIC;
            ADC_nCS    : out STD_LOGIC;
            
            -- Salidas de Datos hacia el Procesador 
            ADC_DATA_OUT : out STD_LOGIC_VECTOR(11 downto 0);
            MAV_DATA_OUT : out STD_LOGIC_VECTOR(11 downto 0);
            FREQ_DATA_OUT: out STD_LOGIC_VECTOR(15 downto 0);
            
            -- Salidas DAC
            PMOD_SCLK  : out STD_LOGIC;
            PMOD_nSYNC : out STD_LOGIC;
            PMOD_DIN   : out STD_LOGIC
        );
    end component;

    -- 2. Señales para conectar al componente
    signal tb_CLK_200MHZ : std_logic := '0';
    signal tb_RST        : std_logic := '0';
    signal tb_START_BTN  : std_logic := '0';

    -- Señales NUEVAS para las entradas que faltaban (Inicializadas a 0)
    signal tb_WR_ENA_IN  : std_logic := '0';
    signal tb_ADDR_WR_IN : std_logic_vector(13 downto 0) := (others => '0');
    signal tb_DATA_WR_IN : std_logic_vector(11 downto 0) := (others => '0');
    signal tb_ADC_MISO   : std_logic := '0'; -- Simularemos que el ADC envía ceros por ahora

    -- Señales de salida (para observar)
    signal tb_PMOD_SCLK  : std_logic;
    signal tb_PMOD_nSYNC : std_logic;
    signal tb_PMOD_DIN   : std_logic;
    
    -- Señales de salida NUEVAS (para ver qué hace el DSP)
    signal tb_ADC_SCLK   : std_logic;
    signal tb_ADC_nCS    : std_logic;
    signal tb_ADC_DATA_OUT : std_logic_vector(11 downto 0);
    signal tb_MAV_DATA_OUT : std_logic_vector(11 downto 0);
    signal tb_FREQ_DATA_OUT: std_logic_vector(15 downto 0);

    -- Constante para definir la velocidad del reloj (200 MHz -> 5 ns)
    constant CLK_PERIOD : time := 5 ns;

begin

    -- 3. Instanciamos el Top Level (UUT) con TODOS los puertos mapeados
    uut: TopLevel_DAC_System
    port map (
        CLK_200MHZ => tb_CLK_200MHZ,
        RST        => tb_RST,
        START_BTN  => tb_START_BTN,
        
        -- Conectamos lo nuevo de la RAM
        WR_ENA_IN  => tb_WR_ENA_IN,
        ADDR_WR_IN => tb_ADDR_WR_IN,
        DATA_WR_IN => tb_DATA_WR_IN,
        
        -- Conectamos lo nuevo del ADC
        ADC_MISO   => tb_ADC_MISO,
        ADC_SCLK   => tb_ADC_SCLK,
        ADC_nCS    => tb_ADC_nCS,
        
        -- Conectamos las salidas DSP
        ADC_DATA_OUT  => tb_ADC_DATA_OUT,
        MAV_DATA_OUT  => tb_MAV_DATA_OUT,
        FREQ_DATA_OUT => tb_FREQ_DATA_OUT,
        
        -- Conectamos lo viejo del DAC
        PMOD_SCLK  => tb_PMOD_SCLK,
        PMOD_nSYNC => tb_PMOD_nSYNC,
        PMOD_DIN   => tb_PMOD_DIN
    );

    -- 4. Proceso de Generación de Reloj (200 MHz)
    clk_process : process
    begin
        tb_CLK_200MHZ <= '0';
        wait for CLK_PERIOD/2;
        tb_CLK_200MHZ <= '1';
        wait for CLK_PERIOD/2;
    end process;

    -- 5. Proceso de Estímulos
    stim_proc: process
    begin
        -- Estado inicial
        tb_RST <= '1';        
        tb_START_BTN <= '0';
        
        -- Aseguramos que no escribimos en RAM por accidente
        tb_WR_ENA_IN <= '0'; 
        
        wait for 100 ns;

        -- Soltamos Reset
        tb_RST <= '0';
        wait for 100 ns;

        -- Damos la señal de arranque
        tb_START_BTN <= '1';
        wait for 200 ns;      
        tb_START_BTN <= '0';  

        -- Simulamos un poco de tiempo
        wait for 5000 ns;

        -- Fin de la prueba
       
    end process;

end Behavioral;