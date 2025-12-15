library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity ADC_Controller is
    Port ( 
        CLK_200MHZ : in  STD_LOGIC;
        RST        : in  STD_LOGIC;
        START      : in  STD_LOGIC; -- Habilita la conversión continua
        
        -- Puerto SPI (PmodAD1)
        MISO       : in  STD_LOGIC; -- Master In Slave Out (Datos del ADC)
        SCLK       : out STD_LOGIC;
        nCS        : out STD_LOGIC;
        
        -- Salida de Datos
        DATA_OUT   : out STD_LOGIC_VECTOR (11 downto 0);
        DRDY       : out STD_LOGIC  -- Data Ready (Pulso cuando termina)
    );
end ADC_Controller;

architecture Behavioral of ADC_Controller is

    -- Estados de tu diagrama manuscrito
    type state_type is (HOLD, BPORCH, SHIFTING, FPORCH);
    signal current_state : state_type := HOLD;

    -- Generación de reloj de 12.5 MHz (200 / 16)
    -- Conmutamos cada 8 ciclos de 200MHz
    signal clk_cnt    : integer range 0 to 7 := 0; 
    signal sclk_int   : std_logic := '1';
    signal sclk_en    : std_logic := '0'; -- Enable para la lógica en el flanco de bajada

    -- Contadores de la FSM
    signal bit_cnt    : integer range 0 to 16 := 0;
    signal porch_cnt  : integer range 0 to 3  := 0;
    
    -- Registro de desplazamiento (16 bits para alojar los 12 datos + ceros)
    signal shift_reg  : std_logic_vector(15 downto 0) := (others => '0');

begin

    -- 1. Prescaler para generar SCLK (12.5 MHz)
    process(CLK_200MHZ, RST)
    begin
        if RST = '1' then
            clk_cnt <= 0;
            sclk_int <= '1'; -- SPI Mode 0 o similar, idle high usualmente
            sclk_en <= '0';
        elsif rising_edge(CLK_200MHZ) then
            sclk_en <= '0'; -- Pulso por defecto off
            if clk_cnt = 7 then
                clk_cnt <= 0;
                sclk_int <= not sclk_int; -- Conmutar reloj
                
                -- Generamos un "enable" justo cuando el SCLK va a caer (Falling Edge)
                -- para cambiar de estados, ya que el ADC saca datos en falling edge
                if sclk_int = '1' then 
                    sclk_en <= '1'; 
                end if;
            else
                clk_cnt <= clk_cnt + 1;
            end if;
        end if;
    end process;

    SCLK <= sclk_int;

    -- 2. Máquina de Estados (Tu diagrama)
    process(CLK_200MHZ, RST)
    begin
        if RST = '1' then
            current_state <= HOLD;
            nCS <= '1';
            DRDY <= '0';
            bit_cnt <= 0;
            porch_cnt <= 0;
            DATA_OUT <= (others => '0');
        elsif rising_edge(CLK_200MHZ) then
            
            -- La FSM avanza al ritmo del SCLK (usando sclk_en)
            if sclk_en = '1' then
                
                case current_state is
                
                    when HOLD =>
                        nCS <= '1';
                        DRDY <= '0';
                        porch_cnt <= 0;
                        bit_cnt <= 0;
                        
                        if START = '1' then
                            current_state <= BPORCH;
                        end if;

                    when BPORCH =>
                        nCS <= '0'; -- Bajamos CS para iniciar
                        
                        -- Diagrama: cnt < 1 (esperamos 1 ciclo)
                        if porch_cnt < 1 then
                            porch_cnt <= porch_cnt + 1;
                        else
                            porch_cnt <= 0;
                            current_state <= SHIFTING;
                        end if;

                    when SHIFTING =>
                        nCS <= '0';
                        
                        -- Desplazamiento (Capturamos el bit que entra por MISO)
                        shift_reg <= shift_reg(14 downto 0) & MISO;
                        
                        if bit_cnt < 15 then
                            bit_cnt <= bit_cnt + 1;
                        else
                            bit_cnt <= 0;
                            current_state <= FPORCH;
                        end if;

                    when FPORCH =>
                        nCS <= '0'; -- Diagrama dice CS=0 aquí
                        
                        if porch_cnt < 3 then -- Esperamos 3 ciclos
                            porch_cnt <= porch_cnt + 1;
                        else
                            -- Fin de transmisión
                            nCS <= '1'; -- Subimos CS
                            DRDY <= '1'; -- Avisamos que hay dato nuevo
                            
                            -- El AD7476A devuelve 4 ceros y luego 12 bits de datos.
                            -- Dependiendo del alineamiento, tomamos los 12 bits correctos.
                            -- Usualmente son los últimos 12 bits válidos.
                            DATA_OUT <= shift_reg(11 downto 0); 
                            
                            current_state <= HOLD;
                        end if;
                        
                end case;
            else
                DRDY <= '0'; -- El pulso dura solo 1 ciclo de reloj lento
            end if;
        end if;
    end process;

end Behavioral;