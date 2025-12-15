library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity EdgeDetector is
    Port ( 
        CLK       : in  STD_LOGIC;
        RST       : in  STD_LOGIC;
        INPUT_SIG : in  STD_LOGIC; -- Señal de entrada (ej. Botón START)
        PULSE_OUT : out STD_LOGIC  -- Pulso de salida (dura 1 ciclo de reloj)
    );
end EdgeDetector;

architecture Behavioral of EdgeDetector is
    -- Señales internas para guardar el estado actual y el anterior
    signal s_reg  : STD_LOGIC := '0';
    signal s_prev : STD_LOGIC := '0';
begin

    process(CLK, RST)
    begin
        if RST = '1' then
            s_reg  <= '0';
            s_prev <= '0';
        elsif rising_edge(CLK) then
            -- Registro de desplazamiento de 2 etapas
            s_reg  <= INPUT_SIG; -- Guardamos el valor actual
            s_prev <= s_reg;     -- Guardamos el valor del ciclo anterior
        end if;
    end process;

    -- Lógica de detección de flanco ascendente (Rising Edge):
    -- Hay flanco si: Ahora vale '1' (s_reg) Y Antes valía '0' (s_prev)
    PULSE_OUT <= s_reg and (not s_prev);

end Behavioral;