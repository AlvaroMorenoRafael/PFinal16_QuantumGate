library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity Prescaler is
    Port ( 
        CLK_IN  : in  STD_LOGIC; -- Reloj de 200 MHz
        RST     : in  STD_LOGIC;
        CLK_OUT : out STD_LOGIC  -- Reloj de 25 MHz
    );
end Prescaler;

architecture Behavioral of Prescaler is
    -- Contador para dividir por 8. Conmutamos cada 4 ciclos.
    -- Rango 0 a 3 son 4 estados.
    signal counter : integer range 0 to 3 := 0;
    signal clk_temp : std_logic := '0';
begin

    process(CLK_IN, RST)
    begin
        if RST = '1' then
            counter <= 0;
            clk_temp <= '0';
        elsif rising_edge(CLK_IN) then
            if counter = 3 then
                clk_temp <= not clk_temp; -- Conmutar estado
                counter <= 0;
            else
                counter <= counter + 1;
            end if;
        end if;
    end process;

    CLK_OUT <= clk_temp;

end Behavioral;