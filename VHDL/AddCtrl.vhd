library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity AddCtrl is
    Port ( 
        CLK         : in  STD_LOGIC; -- Reloj de 25MHz
        RST         : in  STD_LOGIC;
        BTN_START   : in  STD_LOGIC; -- Botón físico
        TX_DONE     : in  STD_LOGIC; -- Señal que viene del DAC avisando que terminó
        
        -- Salida hacia la RAM
        ADDR_RAM    : out STD_LOGIC_VECTOR (13 downto 0); -- ESTA ES LA SALIDA DEL CONTADOR
        
        -- Salida de control hacia el DAC
        START_STROBE: out STD_LOGIC
    );
end AddCtrl;

architecture Behavioral of AddCtrl is

    -- Componente para detectar el botón
    component EdgeDetector
        Port ( CLK : in STD_LOGIC; RST : in STD_LOGIC; INPUT_SIG : in STD_LOGIC; PULSE_OUT : out STD_LOGIC );
    end component;

    signal start_pulse : std_logic;
    signal active      : std_logic := '0';
    
    -- ===============================================================
    -- AQUÍ ESTÁ EL CONTADOR DE DIRECCIONES (Señal interna)
    -- ===============================================================
    signal addr_cnt    : unsigned(13 downto 0) := (others => '0'); 

begin

    -- Instancia del Detector de Flanco
    Inst_EdgeDetector: EdgeDetector 
    port map(
        CLK => CLK, RST => RST, INPUT_SIG => BTN_START, PULSE_OUT => start_pulse
    );

    -- ===============================================================
    -- PROCESO DEL CONTADOR DE DIRECCIONES
    -- ===============================================================
    process(CLK, RST)
    begin
        if RST = '1' then
            addr_cnt <= (others => '0');
            active   <= '0';
        elsif rising_edge(CLK) then
        
            -- 1. Lógica de Activación
            if start_pulse = '1' then
                active <= '1'; -- Empezamos a funcionar si se pulsa el botón
            end if;

            -- 2. Lógica del Contador (Incrementa la dirección)
            -- Si estamos activos Y el DAC nos dice que ya envió el dato anterior (TX_DONE)...
            if active = '1' and TX_DONE = '1' then
                
                -- ...Pasamos a la siguiente dirección de memoria (+1)
                addr_cnt <= addr_cnt + 1;
                
                -- (Opcional) Si quisieras que pare al llegar al final de la memoria:
                -- if addr_cnt = "11111111111111" then active <= '0'; end if;
                
            end if;
        end if;
    end process;

    -- Sacamos el valor del contador hacia la RAM
    ADDR_RAM     <= std_logic_vector(addr_cnt);
    
    -- Mantenemos la señal START activa para el DAC mientras estemos reproduciendo
-- Elimina o comenta la línea: START_STROBE <= active;

-- Y cámbiala por esta lógica:
-- Solo mandamos START al DAC si estamos activos Y el DAC ha terminado la transmisión anterior (está listo)
START_STROBE <= active AND TX_DONE;

end Behavioral;