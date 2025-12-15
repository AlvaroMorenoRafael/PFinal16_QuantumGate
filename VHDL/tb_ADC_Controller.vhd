library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_ADC_Controller is

end tb_ADC_Controller;

architecture Behavioral of tb_ADC_Controller is

    -- 1. Declaramos el componente a probar (UUT)
    component ADC_Controller
        Port ( 
            CLK_200MHZ : in  STD_LOGIC;
            RST        : in  STD_LOGIC;
            START      : in  STD_LOGIC;
            MISO       : in  STD_LOGIC;
            SCLK       : out STD_LOGIC;
            nCS        : out STD_LOGIC;
            DATA_OUT   : out STD_LOGIC_VECTOR (11 downto 0);
            DRDY       : out STD_LOGIC
        );
    end component;

    -- 2. Señales internas
    signal tb_CLK_200MHZ : std_logic := '0';
    signal tb_RST        : std_logic := '0';
    signal tb_START      : std_logic := '0';
    signal tb_MISO       : std_logic := '0'; -- Entrada al controlador (Salida del ADC falso)
    
    signal tb_SCLK       : std_logic;
    signal tb_nCS        : std_logic;
    signal tb_DATA_OUT   : std_logic_vector(11 downto 0);
    signal tb_DRDY       : std_logic;

    -- Constante del reloj (200 MHz -> 5 ns)
    constant CLK_PERIOD : time := 5 ns;

begin

    -- 3. Instanciamos la unidad bajo prueba (UUT)
    uut: ADC_Controller
    port map (
        CLK_200MHZ => tb_CLK_200MHZ,
        RST        => tb_RST,
        START      => tb_START,
        MISO       => tb_MISO,
        SCLK       => tb_SCLK,
        nCS        => tb_nCS,
        DATA_OUT   => tb_DATA_OUT,
        DRDY       => tb_DRDY
    );

    -- 4. Generación de Reloj
    clk_process : process
    begin
        tb_CLK_200MHZ <= '0';
        wait for CLK_PERIOD/2;
        tb_CLK_200MHZ <= '1';
        wait for CLK_PERIOD/2;
    end process;

    -- 5. Proceso Principal de Estímulos (Control)
    stim_proc: process
    begin
        -- Reset inicial
        tb_RST <= '1';
        wait for 100 ns;
        tb_RST <= '0';
        
        wait for 100 ns;
        
        -- Iniciamos el controlador
        tb_START <= '1';

        -- Dejamos correr la simulación un tiempo suficiente para ver
        -- un par de conversiones completas.
        -- Cada conversión tarda 16 ciclos de 12.5MHz (aprox 1.3 us) + tiempos muertos
        wait for 5000 ns;

    end process;

    -- 6. PROCESO DE SIMULACIÓN DEL ADC (El "Mock" o Falso ADC)

    adc_emulator_proc: process
        -- Vamos a simular que el ADC envía el valor 0xABC (decimal 2748)
        -- Formato: 4 ceros de relleno + 12 bits de datos
        variable data_to_send : std_logic_vector(15 downto 0) := x"0ABC"; 
    begin
        -- Estado de reposo: MISO suele estar en alta impedancia o 0
        tb_MISO <= '0';
        
        -- Esperamos a que el Controlador baje el Chip Select (Inicio de transacción)
        wait until falling_edge(tb_nCS);
        
        -- Transmitimos los 16 bits
        for i in 15 downto 0 loop
            -- El ADC real cambia el dato en el flanco de bajada del SCLK
            -- para que el controlador lo lea en el flanco de subida (o viceversa según modo)
            -- Asumiremos que cambiamos datos cuando SCLK baja.
            wait until falling_edge(tb_SCLK);
            
            tb_MISO <= data_to_send(i); -- Sacamos el bit correspondiente
        end loop;

        -- Preparamos un dato diferente para la siguiente vuelta (ej. 0xFFF)
        data_to_send := x"0FFF";

    end process;

end Behavioral;