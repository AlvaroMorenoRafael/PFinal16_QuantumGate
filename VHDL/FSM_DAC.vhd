library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity FSM_DAC is
    Port ( 
        CLK          : in  STD_LOGIC;
        RST          : in  STD_LOGIC;
        START        : in  STD_LOGIC;
        ShiftCounter : in  STD_LOGIC_VECTOR (3 downto 0); -- Contador de 4 bits
        
        -- Salidas de control
        enSift       : out STD_LOGIC;
        DONE         : out STD_LOGIC;
        nSYNC        : out STD_LOGIC;
        LoadData     : out STD_LOGIC
    );
end FSM_DAC;

architecture Behavioral of FSM_DAC is

    -- Definición de estados según tu diagrama
    type state_type is (IDLE, SiftOUT, SyncData);
    signal current_state, next_state : state_type;

begin

    -- Proceso secuencial: Actualización del estado
    process(CLK, RST)
    begin
        if RST = '1' then
            current_state <= IDLE;
        elsif rising_edge(CLK) then
            current_state <= next_state;
        end if;
    end process;

    -- Proceso combinacional: Lógica de siguiente estado y salidas
    process(current_state, START, ShiftCounter)
    begin
        -- Valores por defecto para evitar latches
        next_state <= current_state;
        
        -- Asignación de salidas por defecto (se sobreescriben en cada case)
        enSift   <= '0';
        DONE     <= '0';
        nSYNC    <= '1';
        LoadData <= '0';

        case current_state is
        
            when IDLE =>
                -- Salidas definidas en el diagrama para IDLE
                enSift   <= '0';
                DONE     <= '1';
                nSYNC    <= '1';
                LoadData <= '1'; -- Preparado para cargar dato inicial
                
                -- Transición
                if START = '1' then
                    next_state <= SiftOUT;
                else
                    next_state <= IDLE;
                end if;

            when SiftOUT =>
                -- Salidas definidas en el diagrama para SiftOUT
                enSift   <= '1'; -- Habilita el desplazamiento y el contador
                DONE     <= '0';
                nSYNC    <= '0'; -- Baja nSYNC para iniciar transacción SPI
                LoadData <= '0';
                
                -- Transición: Esperar hasta que el contador llegue a 15 ("1111")
                if ShiftCounter = "1111" then
                    next_state <= SyncData;
                else
                    next_state <= SiftOUT;
                end if;

            when SyncData =>
                -- Salidas definidas en el diagrama para SyncData
                enSift   <= '0';
                DONE     <= '0'; -- Ojo: En tu diagrama DONE está a '0' aquí
                nSYNC    <= '1'; -- Sube nSYNC para terminar transacción
                LoadData <= '0';
                
                -- Transición: Esperar a que START baje a '0'
                if START = '0' then
                    next_state <= IDLE;
                else
                    next_state <= SyncData;
                end if;
                
            when others =>
                next_state <= IDLE;
        end case;
    end process;

end Behavioral;