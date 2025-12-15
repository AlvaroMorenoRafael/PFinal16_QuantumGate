library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity DSP_Module is
    Port ( 
        CLK        : in  STD_LOGIC;
        RST        : in  STD_LOGIC;
        SAMPLE_RDY : in  STD_LOGIC;
        SAMPLE_IN  : in  STD_LOGIC_VECTOR (11 downto 0);
        
        MAV_OUT    : out STD_LOGIC_VECTOR (11 downto 0);
        FREQ_OUT   : out STD_LOGIC_VECTOR (15 downto 0)
    );
end DSP_Module;

architecture Behavioral of DSP_Module is

    -- Ventana grande para que la frecuencia no de 0
    constant WINDOW_SIZE : integer := 16384; 
    constant DC_OFFSET   : integer := 2048;

    signal accumulator   : unsigned(25 downto 0) := (others => '0'); 
    
    -- CORRECCIÓN AQUÍ: Inicializamos a 0 para evitar el error "XXX"
    signal abs_value     : unsigned(11 downto 0) := (others => '0'); 
    
    signal prev_sample   : std_logic_vector(11 downto 0) := (others => '0');
    signal cross_counter : unsigned(15 downto 0) := (others => '0');
    
    signal sample_cnt    : integer range 0 to WINDOW_SIZE := 0;

begin

    process(CLK, RST)
    begin
        if RST = '1' then
            accumulator <= (others => '0');
            cross_counter <= (others => '0');
            sample_cnt <= 0;
            MAV_OUT <= (others => '0');
            FREQ_OUT <= (others => '0');
            prev_sample <= (others => '0');
            abs_value <= (others => '0'); -- Reset explícito también
        elsif rising_edge(CLK) then
            
            if SAMPLE_RDY = '1' then
                
                -- 1. CÁLCULO MAV
                -- Calculamos el valor absoluto
                if unsigned(SAMPLE_IN) >= DC_OFFSET then
                    abs_value <= unsigned(SAMPLE_IN) - DC_OFFSET;
                else
                    abs_value <= DC_OFFSET - unsigned(SAMPLE_IN);
                end if;
                
                -- Acumulamos (Nota: abs_value tiene un ciclo de retardo, es normal)
                accumulator <= accumulator + abs_value;

                -- 2. FRECUENCIA
                if (unsigned(prev_sample) < DC_OFFSET) and (unsigned(SAMPLE_IN) >= DC_OFFSET) then
                    cross_counter <= cross_counter + 1;
                end if;
                
                prev_sample <= SAMPLE_IN;

                -- 3. GESTIÓN DE VENTANA
                if sample_cnt = WINDOW_SIZE - 1 then
                    -- Fin de ventana: Actualizamos salidas
                    
                    -- División por 16384 (Tomamos bits 25 downto 14)
                    MAV_OUT <= std_logic_vector(accumulator(25 downto 14));
                    
                    FREQ_OUT <= std_logic_vector(cross_counter);
                    
                    -- Reset contadores
                    accumulator <= (others => '0');
                    cross_counter <= (others => '0');
                    sample_cnt <= 0;
                else
                    sample_cnt <= sample_cnt + 1;
                end if;
                
            end if; 
        end if;
    end process;

end Behavioral;