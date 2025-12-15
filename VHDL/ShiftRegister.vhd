library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity ShiftRegister is
    Port ( 
        CLK       : in  STD_LOGIC;
        RST       : in  STD_LOGIC;
        LoadData  : in  STD_LOGIC;                     -- Señal de la FSM
        enSift    : in  STD_LOGIC;                     -- Señal de la FSM
        DATA_IN   : in  STD_LOGIC_VECTOR (15 downto 0);-- Dato paralelo (12 bits + relleno)
        SDO       : out STD_LOGIC                      -- Salida Serie (DIN del DAC)
    );
end ShiftRegister;

architecture Behavioral of ShiftRegister is
    signal temp_reg : STD_LOGIC_VECTOR (15 downto 0) := (others => '0');
begin

    process(CLK, RST)
    begin
        if RST = '1' then
            temp_reg <= (others => '0');
        elsif rising_edge(CLK) then
            if LoadData = '1' then
                -- Carga paralela: Preparamos el dato para enviar
                temp_reg <= DATA_IN; 
            elsif enSift = '1' then
                -- Desplazamiento a la izquierda: 
                -- El bit 14 pasa al 15, el 13 al 14... y entra un '0' al final
                temp_reg <= temp_reg(14 downto 0) & '0';
            end if;
        end if;
    end process;

    -- El bit más significativo (MSB) es el que sale hacia el DAC
    SDO <= temp_reg(15);

end Behavioral;