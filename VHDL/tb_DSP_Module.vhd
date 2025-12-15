library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_DSP_Module is
-- El testbench no tiene puertos
end tb_DSP_Module;

architecture Behavioral of tb_DSP_Module is

    -- 1. Componente a probar (UUT)
    component DSP_Module
        Port ( 
            CLK        : in  STD_LOGIC;
            RST        : in  STD_LOGIC;
            SAMPLE_RDY : in  STD_LOGIC;
            SAMPLE_IN  : in  STD_LOGIC_VECTOR (11 downto 0);
            
            MAV_OUT    : out STD_LOGIC_VECTOR (11 downto 0);
            FREQ_OUT   : out STD_LOGIC_VECTOR (15 downto 0)
        );
    end component;

    -- 2. Señales internas
    signal tb_CLK        : std_logic := '0';
    signal tb_RST        : std_logic := '0';
    signal tb_SAMPLE_RDY : std_logic := '0';
    signal tb_SAMPLE_IN  : std_logic_vector(11 downto 0) := (others => '0');
    
    signal tb_MAV_OUT    : std_logic_vector(11 downto 0);
    signal tb_FREQ_OUT   : std_logic_vector(15 downto 0);

    -- Reloj de simulación (100 MHz -> 10 ns)
    constant CLK_PERIOD  : time := 10 ns; 
    
    -- El tamaño de ventana que pusimos en el DSP
    constant WINDOW_SIZE : integer := 16384; 

begin

    -- 3. Conexión del componente (UUT)
    uut: DSP_Module
    port map (
        CLK        => tb_CLK,
        RST        => tb_RST,
        SAMPLE_RDY => tb_SAMPLE_RDY,
        SAMPLE_IN  => tb_SAMPLE_IN,
        MAV_OUT    => tb_MAV_OUT,
        FREQ_OUT   => tb_FREQ_OUT
    );

    -- 4. Proceso de Reloj
    clk_proc: process
    begin
        tb_CLK <= '0';
        wait for CLK_PERIOD/2;
        tb_CLK <= '1';
        wait for CLK_PERIOD/2;
    end process;

    -- 5. Proceso de Estímulos (Generación de onda)
    stim_proc: process
    begin
        -- === INICIO ===
        report "Iniciando Simulacion DSP...";
        
        -- Reset inicial
        tb_RST <= '1';
        wait for 100 ns;
        tb_RST <= '0';
        wait for 100 ns;

  
        -- PRUEBA: Onda Cuadrada "Metralleta" (0 -> 4095 -> 0...)
        -- Llenaremos la ventana entera (16384 muestras)
      
        
        for i in 0 to WINDOW_SIZE + 10 loop
            
            -- En cada vuelta del bucle, cambiamos el valor
            -- i par   -> 4095 (3.3V)
            -- i impar -> 0    (0V)
            if (i mod 2) = 0 then
                tb_SAMPLE_IN <= std_logic_vector(to_unsigned(4095, 12)); 
            else
                tb_SAMPLE_IN <= std_logic_vector(to_unsigned(0, 12));
            end if;

            -- Generamos el pulso SAMPLE_RDY (simula que el ADC tiene un dato nuevo)
            wait until falling_edge(tb_CLK);
            tb_SAMPLE_RDY <= '1';
            wait for CLK_PERIOD; -- El pulso dura 1 ciclo de reloj
            tb_SAMPLE_RDY <= '0';
            
            -- Esperamos un poco (simulamos tiempo entre muestras)
            wait for CLK_PERIOD * 4; 
        end loop;

        -- Esperamos al final para ver si las salidas cambian
        wait for 200 ns;
        
      
        wait; -- Detener simulación
    end process;

end Behavioral;