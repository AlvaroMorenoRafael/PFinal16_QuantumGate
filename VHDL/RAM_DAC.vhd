----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 28.10.2025 16:33:29
-- Design Name: 
-- Module Name: RAM - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

ENTITY RAM_DAC IS
GENERIC(
    d_width : INTEGER := 12; --ancho del de la palabra
    addr_width : INTEGER := 14); --ancho del bus de direcciones
PORT(
    clk : IN STD_LOGIC; --system clock
    wr_ena : IN STD_LOGIC; --write enable
    addr_rd : IN STD_LOGIC_VECTOR(addr_width-1 DOWNTO 0); -- RANGE 0 TO size-1; --address to read
    addr_wr : IN STD_LOGIC_VECTOR(addr_width-1 DOWNTO 0); -- RANGE 0 TO size-1; --address to write
    data_in : IN STD_LOGIC_VECTOR(d_width-1 DOWNTO 0); --input data to write
    data_out : OUT STD_LOGIC_VECTOR(d_width-1 DOWNTO 0)
); --output data read
END RAM_DAC;

architecture logic of RAM_DAC is

    TYPE memory IS ARRAY((2**addr_width)-1 DOWNTO 0) OF STD_LOGIC_VECTOR(d_width-1 DOWNTO 0);
    
    -- =============================================================
    -- CAMBIA ESTO: Inicializamos la RAM con algunos valores de prueba
    -- =============================================================
    SIGNAL ram : memory := (
        0 => x"000",  -- 0V       (Hexadecimal 000)
        1 => x"111",  -- Poquito  (Hexadecimal 111)
        2 => x"333",  -- Bajo     (Hexadecimal 333)
        3 => x"555",  -- Medio-Bajo
        4 => x"800",  -- Mitad    (Mitad de rango, aprox 1.6V si Vcc=3.3)
        5 => x"AAA",  -- Medio-Alto
        6 => x"CCC",  -- Alto
        7 => x"FFF",  -- Máximo   (3.3V)
        8 => x"000",  -- Vuelta a 0
        others => (others => '0') -- El resto de la memoria a 0
    );

begin
-- ... el resto de tu código sigue igual ...

PROCESS(clk)
    BEGIN
    IF(clk'EVENT AND clk = '1') THEN
    IF(wr_ena = '1') THEN --write enable is asserted
    ram(TO_INTEGER(UNSIGNED(addr_wr))) <= data_in; --write input data into memory
    END IF;
    data_out <= ram(TO_INTEGER(UNSIGNED(addr_rd))); --output data at the stored address
    END IF;
END PROCESS;

end logic;