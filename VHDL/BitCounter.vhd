library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity BitCounter is
    Port ( 
        CLK          : in  STD_LOGIC;
        RST          : in  STD_LOGIC;
        enSift       : in  STD_LOGIC;
        ShiftCounter : out STD_LOGIC_VECTOR (3 downto 0) -- Cuenta de 0 a 15 (16 ciclos)
    );
end BitCounter;

architecture Behavioral of BitCounter is
    signal count_int : unsigned(3 downto 0) := (others => '0');
begin

    process(CLK, RST)
    begin
        if RST = '1' then
            count_int <= (others => '0');
        elsif rising_edge(CLK) then
            if enSift = '1' then
                count_int <= count_int + 1;
            else
                -- Si no estamos transmitiendo, reseteamos el contador a 0
                -- para que esté listo para la próxima vez.
                count_int <= (others => '0');
            end if;
        end if;
    end process;

    ShiftCounter <= std_logic_vector(count_int);

end Behavioral;