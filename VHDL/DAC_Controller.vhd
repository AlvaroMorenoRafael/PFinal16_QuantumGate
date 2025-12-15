library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity DAC_Controller is
    Port ( 
        -- Entradas del sistema principal
        CLK_IN      : in  STD_LOGIC; -- Reloj de entrada (200 MHz de la Zybo)
        RST         : in  STD_LOGIC;
        START_IN    : in  STD_LOGIC; -- Señal de inicio (viene del AddCtrl)
        DATA_IN     : in  STD_LOGIC_VECTOR (15 downto 0); -- Dato a transmitir
        
        -- Salida de Reloj para otros módulos (ESTO ES LO NUEVO)
        CLK_OUT_SYS : out STD_LOGIC; -- Salida de 25 MHz para sincronizar RAM y AddCtrl
        
        -- Salida de Estado
        DONE_OUT    : out STD_LOGIC; -- Pulso que indica "he terminado de enviar"
        
        -- Salidas Físicas hacia el PmodDA1
        DAC_SCLK    : out STD_LOGIC;
        DAC_nSYNC   : out STD_LOGIC;
        DAC_DIN     : out STD_LOGIC
    );
end DAC_Controller;

architecture Behavioral of DAC_Controller is

    -- ==========================================
    -- DECLARACIÓN DE COMPONENTES INTERNOS
    -- ==========================================
    -- Estos son los bloques que hicimos al principio. 
    -- Tienen que estar añadidos al proyecto.

    component Prescaler
        Port ( 
            CLK_IN  : in  STD_LOGIC; 
            RST     : in  STD_LOGIC; 
            CLK_OUT : out STD_LOGIC 
        );
    end component;
    
    component FSM_DAC
        Port ( 
            CLK          : in  STD_LOGIC; 
            RST          : in  STD_LOGIC; 
            START        : in  STD_LOGIC; 
            ShiftCounter : in  STD_LOGIC_VECTOR (3 downto 0);
            enSift       : out STD_LOGIC; 
            DONE         : out STD_LOGIC; 
            nSYNC        : out STD_LOGIC; 
            LoadData     : out STD_LOGIC 
        );
    end component;

    component BitCounter
        Port ( 
            CLK          : in  STD_LOGIC; 
            RST          : in  STD_LOGIC; 
            enSift       : in  STD_LOGIC; 
            ShiftCounter : out STD_LOGIC_VECTOR (3 downto 0) 
        );
    end component;

    component ShiftRegister
        Port ( 
            CLK      : in  STD_LOGIC; 
            RST      : in  STD_LOGIC; 
            LoadData : in  STD_LOGIC; 
            enSift   : in  STD_LOGIC;
            DATA_IN  : in  STD_LOGIC_VECTOR (15 downto 0); 
            SDO      : out STD_LOGIC 
        );
    end component;

    -- ==========================================
    -- SEÑALES INTERNAS (CABLES)
    -- ==========================================
    signal clk_25mhz   : std_logic;                   -- El reloj lento generado
    signal enSift      : std_logic;                   -- Cable de enable del FSM al registro/contador
    signal loadData    : std_logic;                   -- Cable de carga del FSM al registro
    signal shift_count : std_logic_vector(3 downto 0);-- Cuenta actual (0..15)

begin

    -- 1. PRESCALER: De 200MHz a 25MHz
    Inst_Prescaler: Prescaler 
    port map(
        CLK_IN  => CLK_IN, 
        RST     => RST, 
        CLK_OUT => clk_25mhz -- Guardamos el resultado en la señal interna
    );

    -- ¡IMPORTANTE! Aquí sacamos el reloj hacia afuera para AddCtrl y RAM
    CLK_OUT_SYS <= clk_25mhz; 
    
    -- También usamos este reloj como SCLK del DAC (modo 0,0 o similar)
    DAC_SCLK    <= clk_25mhz; 

    -- 2. FSM: El cerebro
    Inst_FSM: FSM_DAC 
    port map(
        CLK          => clk_25mhz, -- Usamos ya el reloj lento
        RST          => RST, 
        START        => START_IN, 
        ShiftCounter => shift_count, -- Entrada: ¿Por qué bit vamos?
        
        -- Salidas de control
        enSift       => enSift, 
        DONE         => DONE_OUT, 
        nSYNC        => DAC_nSYNC, 
        LoadData     => loadData
    );

    -- 3. BIT COUNTER: Cuenta los ciclos de transmisión
    Inst_BitCounter: BitCounter 
    port map(
        CLK          => clk_25mhz, 
        RST          => RST, 
        enSift       => enSift,      -- Solo cuenta si la FSM dice que sí
        ShiftCounter => shift_count  -- Le dice a la FSM el número actual
    );

    -- 4. SHIFT REGISTER: Serializa los datos
    Inst_ShiftRegister: ShiftRegister 
    port map(
        CLK      => clk_25mhz, 
        RST      => RST, 
        LoadData => loadData,    -- Carga el dato paralelo cuando la FSM lo indica
        enSift   => enSift,      -- Desplaza bits cuando la FSM lo indica
        DATA_IN  => DATA_IN,     -- Dato de 16 bits que viene de fuera
        SDO      => DAC_DIN      -- Salida serie hacia el pin físico
    );

end Behavioral;