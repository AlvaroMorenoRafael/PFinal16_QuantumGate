library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity pepino_v1_0_S00_AXI is
	generic (
		-- Width of S_AXI data bus
		C_S_AXI_DATA_WIDTH	: integer	:= 32;
		-- Width of S_AXI address bus
		C_S_AXI_ADDR_WIDTH	: integer	:= 4
	);
	port (
		
		-- PUERTOS EXTERNOS (SALIDAS AL DAC PMOD)
		
		PMOD_SCLK  : out std_logic;
		PMOD_nSYNC : out std_logic;
		PMOD_DIN   : out std_logic;

      
        VIDEO_FREQ_OUT : out std_logic_vector(15 downto 0);

      
		-- PUERTOS EXTERNOS (ENTRADAS/SALIDAS AL ADC PMOD)
	
        ADC_MISO   : in  std_logic;
        ADC_SCLK   : out std_logic;
        ADC_nCS    : out std_logic;

		-- Global Clock Signal
		S_AXI_ACLK	: in std_logic;
		-- Global Reset Signal. This Signal is Active LOW
		S_AXI_ARESETN	: in std_logic;
		-- Write address (issued by master, acceped by Slave)
		S_AXI_AWADDR	: in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
		-- Write channel Protection type.
		S_AXI_AWPROT	: in std_logic_vector(2 downto 0);
		-- Write address valid. 
		S_AXI_AWVALID	: in std_logic;
		-- Write address ready. 
		S_AXI_AWREADY	: out std_logic;
		-- Write data (issued by master, acceped by Slave) 
		S_AXI_WDATA	: in std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
		-- Write strobes. 
		S_AXI_WSTRB	: in std_logic_vector((C_S_AXI_DATA_WIDTH/8)-1 downto 0);
		-- Write valid. 
		S_AXI_WVALID	: in std_logic;
		-- Write ready. 
		S_AXI_WREADY	: out std_logic;
		-- Write response. 
		S_AXI_BRESP	: out std_logic_vector(1 downto 0);
		-- Write response valid. 
		S_AXI_BVALID	: out std_logic;
		-- Response ready. 
		S_AXI_BREADY	: in std_logic;
		-- Read address (issued by master, acceped by Slave)
		S_AXI_ARADDR	: in std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
		-- Protection type. 
		S_AXI_ARPROT	: in std_logic_vector(2 downto 0);
		-- Read address valid. 
		S_AXI_ARVALID	: in std_logic;
		-- Read address ready. 
		S_AXI_ARREADY	: out std_logic;
		-- Read data (issued by slave)
		S_AXI_RDATA	: out std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
		-- Read response. 
		S_AXI_RRESP	: out std_logic_vector(1 downto 0);
		-- Read valid. 
		S_AXI_RVALID	: out std_logic;
		-- Read ready. 
		S_AXI_RREADY	: in std_logic
	);
end pepino_v1_0_S00_AXI;

architecture arch_imp of pepino_v1_0_S00_AXI is


    -- 1. DECLARACIÓN DEL COMPONENTE (TOP LEVEL)

    component TopLevel_DAC_System
        Port ( 
            CLK_200MHZ : in  STD_LOGIC;
            RST        : in  STD_LOGIC;
            START_BTN  : in  STD_LOGIC;
            
            -- Escritura RAM
            WR_ENA_IN  : in  STD_LOGIC;
            ADDR_WR_IN : in  STD_LOGIC_VECTOR(13 downto 0);
            DATA_WR_IN : in  STD_LOGIC_VECTOR(11 downto 0);
            
            -- ADC Físico
            ADC_MISO     : in  STD_LOGIC;
            ADC_SCLK     : out STD_LOGIC;
            ADC_nCS      : out STD_LOGIC;
            
            -- Salidas de Datos (Internas hacia AXI)
            ADC_DATA_OUT : out STD_LOGIC_VECTOR(11 downto 0);
            MAV_DATA_OUT : out STD_LOGIC_VECTOR(11 downto 0);
            FREQ_DATA_OUT: out STD_LOGIC_VECTOR(15 downto 0);

            -- DAC Físico
            PMOD_SCLK  : out STD_LOGIC;
            PMOD_nSYNC : out STD_LOGIC;
            PMOD_DIN   : out STD_LOGIC
        );
    end component;

	-- AXI4LITE signals
	signal axi_awaddr	: std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
	signal axi_awready	: std_logic;
	signal axi_wready	: std_logic;
	signal axi_bresp	: std_logic_vector(1 downto 0);
	signal axi_bvalid	: std_logic;
	signal axi_araddr	: std_logic_vector(C_S_AXI_ADDR_WIDTH-1 downto 0);
	signal axi_arready	: std_logic;
	signal axi_rdata	: std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal axi_rresp	: std_logic_vector(1 downto 0);
	signal axi_rvalid	: std_logic;

	constant ADDR_LSB  : integer := (C_S_AXI_DATA_WIDTH/32)+ 1;
	constant OPT_MEM_ADDR_BITS : integer := 1;

	signal slv_reg0	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg1	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg2	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg3	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal slv_reg_rden	: std_logic;
	signal slv_reg_wren	: std_logic;
	signal reg_data_out	:std_logic_vector(C_S_AXI_DATA_WIDTH-1 downto 0);
	signal byte_index	: integer;
	signal aw_en	: std_logic;
    
    -- Señal auxiliar para invertir el reset
    signal rst_active_high : std_logic;
    
    -- Señales para traer los datos internos al AXI
    signal adc_val_wire : std_logic_vector(11 downto 0);
    signal mav_val_wire : std_logic_vector(11 downto 0);
    signal freq_val_wire: std_logic_vector(15 downto 0);
    
    -- Selector de lectura (Bits 5 y 4 del Registro 0)
    signal read_selector : std_logic_vector(1 downto 0);

    
    -- SEÑALES PARA EL FILTRO FIR (Low Pass 5-Taps)
 
    -- Array para las últimas 5 muestras
    type t_tap_array is array (0 to 4) of unsigned(11 downto 0);
    signal fir_taps : t_tap_array;

    -- Array para los productos (12 bits * coef max 6 = 15 bits, usamos 16)
    type t_prod_array is array (0 to 4) of unsigned(15 downto 0);
    signal fir_products : t_prod_array;

    -- Acumulador de la suma total
    signal fir_sum : unsigned(19 downto 0); 

    -- Salida final filtrada
    signal adc_fir_out : std_logic_vector(11 downto 0);

begin
	-- I/O Connections assignments
	S_AXI_AWREADY	<= axi_awready;
	S_AXI_WREADY	<= axi_wready;
	S_AXI_BRESP	<= axi_bresp;
	S_AXI_BVALID	<= axi_bvalid;
	S_AXI_ARREADY	<= axi_arready;
	S_AXI_RDATA	<= axi_rdata;
	S_AXI_RRESP	<= axi_rresp;
	S_AXI_RVALID	<= axi_rvalid;

	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then 
	    if S_AXI_ARESETN = '0' then
	      axi_awready <= '0';
	      aw_en <= '1';
	    else
	      if (axi_awready = '0' and S_AXI_AWVALID = '1' and S_AXI_WVALID = '1' and aw_en = '1') then
	        axi_awready <= '1';
	        aw_en <= '0';
	      elsif (S_AXI_BREADY = '1' and axi_bvalid = '1') then
	        aw_en <= '1';
	        axi_awready <= '0';
	      else
	        axi_awready <= '0';
	      end if;
	    end if;
	  end if;
	end process;

	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then 
	    if S_AXI_ARESETN = '0' then
	      axi_awaddr <= (others => '0');
	    else
	      if (axi_awready = '0' and S_AXI_AWVALID = '1' and S_AXI_WVALID = '1' and aw_en = '1') then
	        axi_awaddr <= S_AXI_AWADDR;
	      end if;
	    end if;
	  end if;                   
	end process; 

	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then 
	    if S_AXI_ARESETN = '0' then
	      axi_wready <= '0';
	    else
	      if (axi_wready = '0' and S_AXI_WVALID = '1' and S_AXI_AWVALID = '1' and aw_en = '1') then
	          axi_wready <= '1';
	      else
	        axi_wready <= '0';
	      end if;
	    end if;
	  end if;
	end process; 

	slv_reg_wren <= axi_wready and S_AXI_WVALID and axi_awready and S_AXI_AWVALID ;

	process (S_AXI_ACLK)
	variable loc_addr :std_logic_vector(OPT_MEM_ADDR_BITS downto 0); 
	begin
	  if rising_edge(S_AXI_ACLK) then 
	    if S_AXI_ARESETN = '0' then
	      slv_reg0 <= (others => '0');
	      slv_reg1 <= (others => '0');
	      slv_reg2 <= (others => '0');
	      slv_reg3 <= (others => '0');
	    else
	      loc_addr := axi_awaddr(ADDR_LSB + OPT_MEM_ADDR_BITS downto ADDR_LSB);
	      if (slv_reg_wren = '1') then
	        case loc_addr is
	          when b"00" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg0(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when b"01" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg1(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when b"10" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg2(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when b"11" =>
	            for byte_index in 0 to (C_S_AXI_DATA_WIDTH/8-1) loop
	              if ( S_AXI_WSTRB(byte_index) = '1' ) then
	                slv_reg3(byte_index*8+7 downto byte_index*8) <= S_AXI_WDATA(byte_index*8+7 downto byte_index*8);
	              end if;
	            end loop;
	          when others =>
	            slv_reg0 <= slv_reg0;
	            slv_reg1 <= slv_reg1;
	            slv_reg2 <= slv_reg2;
	            slv_reg3 <= slv_reg3;
	        end case;
	      end if;
	    end if;
	  end if;                   
	end process; 

	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then 
	    if S_AXI_ARESETN = '0' then
	      axi_bvalid  <= '0';
	      axi_bresp   <= "00"; 
	    else
	      if (axi_awready = '1' and S_AXI_AWVALID = '1' and axi_wready = '1' and S_AXI_WVALID = '1' and axi_bvalid = '0'  ) then
	        axi_bvalid <= '1';
	        axi_bresp  <= "00"; 
	      elsif (S_AXI_BREADY = '1' and axi_bvalid = '1') then    
	        axi_bvalid <= '0';                      
	      end if;
	    end if;
	  end if;                   
	end process; 

	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then 
	    if S_AXI_ARESETN = '0' then
	      axi_arready <= '0';
	      axi_araddr  <= (others => '1');
	    else
	      if (axi_arready = '0' and S_AXI_ARVALID = '1') then
	        axi_arready <= '1';
	        axi_araddr  <= S_AXI_ARADDR;            
	      else
	        axi_arready <= '0';
	      end if;
	    end if;
	  end if;                   
	end process; 

	process (S_AXI_ACLK)
	begin
	  if rising_edge(S_AXI_ACLK) then
	    if S_AXI_ARESETN = '0' then
	      axi_rvalid <= '0';
	      axi_rresp  <= "00";
	    else
	      if (axi_arready = '1' and S_AXI_ARVALID = '1' and axi_rvalid = '0') then
	        axi_rvalid <= '1';
	        axi_rresp  <= "00"; 
	      elsif (axi_rvalid = '1' and S_AXI_RREADY = '1') then
	        axi_rvalid <= '0';
	      end if;             
	    end if;
	  end if;
	end process;

	slv_reg_rden <= axi_arready and S_AXI_ARVALID and (not axi_rvalid) ;

  
    -- PROCESO DE LECTURA (MULTIPLEXADO CON SELECTOR)
    -- Selector: Usamos los bits 5 y 4 del Registro 0
    read_selector <= slv_reg0(5 downto 4);

	process (slv_reg0, slv_reg1, slv_reg2, slv_reg3, axi_araddr, S_AXI_ARESETN, slv_reg_rden, read_selector, adc_val_wire, mav_val_wire, freq_val_wire, adc_fir_out)
	variable loc_addr :std_logic_vector(OPT_MEM_ADDR_BITS downto 0);
	begin
	    loc_addr := axi_araddr(ADDR_LSB + OPT_MEM_ADDR_BITS downto ADDR_LSB);
	    case loc_addr is
	      when b"00" =>
	        reg_data_out <= slv_reg0;
	      when b"01" =>
	        reg_data_out <= slv_reg1;
	      when b"10" =>
	        reg_data_out <= slv_reg2;
	      when b"11" =>
            --  Leemos diferentes cosas según el selector
            case read_selector is
                when "00" => -- Modo 0: Leer ADC Raw
                    reg_data_out <= x"00000" & adc_val_wire;
                when "01" => -- Modo 1: Leer MAV
                    reg_data_out <= x"00000" & mav_val_wire;
                when "10" => -- Modo 2: Leer Frecuencia
                    reg_data_out <= x"0000" & freq_val_wire;
                when "11" => -- Modo 3: Leer FILTRO FIR (NUEVO)
                    reg_data_out <= x"00000" & adc_fir_out;
                when others =>
                    reg_data_out <= (others => '0');
            end case;
	      when others =>
	        reg_data_out  <= (others => '0');
	    end case;
	end process; 

	process( S_AXI_ACLK ) is
	begin
	  if (rising_edge (S_AXI_ACLK)) then
	    if ( S_AXI_ARESETN = '0' ) then
	      axi_rdata  <= (others => '0');
	    else
	      if (slv_reg_rden = '1') then
	          axi_rdata <= reg_data_out;     
	      end if;   
	    end if;
	  end if;
	end process;


	-- ADD USER LOGIC HERE
	
	rst_active_high <= not S_AXI_ARESETN;
	
	-- ASIGNAMOS EL REGISTRO 3 A LA SALIDA DEL VGA
	-- Cuando escribas en C en el offset del registro 3, sale por aquí.
	VIDEO_FREQ_OUT <= slv_reg3(15 downto 0);

    -- 2. INSTANCIACIÓN DEL SISTEMA COMPLETO (DAC + ADC + DSP)
	Inst_DAC_System : TopLevel_DAC_System
    port map (
        CLK_200MHZ => S_AXI_ACLK,
        RST        => rst_active_high,
        START_BTN  => slv_reg0(0),
        
        -- Escritura RAM
        WR_ENA_IN  => slv_reg0(1),        
        ADDR_WR_IN => slv_reg1(13 downto 0), 
        DATA_WR_IN => slv_reg2(11 downto 0), 
        
        -- Conexiones ADC Físicas
        ADC_MISO     => ADC_MISO,
        ADC_SCLK     => ADC_SCLK,
        ADC_nCS      => ADC_nCS,
        
        -- Salidas de Datos (Internas hacia el Mux de lectura)
        ADC_DATA_OUT => adc_val_wire, 
        MAV_DATA_OUT => mav_val_wire,
        FREQ_DATA_OUT=> freq_val_wire,
        
        -- Conexiones DAC Físicas
        PMOD_SCLK  => PMOD_SCLK,
        PMOD_nSYNC => PMOD_nSYNC,
        PMOD_DIN   => PMOD_DIN
    );


    -- 3. PROCESO DEL FILTRO FIR (Coeficientes: 1, 4, 6, 4, 1)

    process(S_AXI_ACLK)
    begin
        if rising_edge(S_AXI_ACLK) then
            if S_AXI_ARESETN = '0' then
                fir_taps <= (others => (others => '0'));
                fir_sum  <= (others => '0');
                adc_fir_out <= (others => '0');
            else
                -- A. SHIFT REGISTER (Tubería de muestras)
                fir_taps(4) <= fir_taps(3);
                fir_taps(3) <= fir_taps(2);
                fir_taps(2) <= fir_taps(1);
                fir_taps(1) <= fir_taps(0);
                fir_taps(0) <= unsigned(adc_val_wire); -- Entrada desde el ADC interno

                -- B. MULTIPLICACIÓN (Coeficientes: 1, 4, 6, 4, 1)
                
                fir_products(0) <= "0000" & fir_taps(0);             -- x[n] * 1
                fir_products(1) <= "00"   & fir_taps(1) & "00";      -- x[n-1] * 4
                fir_products(2) <= resize(fir_taps(2) * 6, 16);      -- x[n-2] * 6
                fir_products(3) <= "00"   & fir_taps(3) & "00";      -- x[n-3] * 4
                fir_products(4) <= "0000" & fir_taps(4);             -- x[n-4] * 1

                -- C. ACUMULACIÓN (Suma total)
                fir_sum <= resize(fir_products(0), 20) + 
                           resize(fir_products(1), 20) + 
                           resize(fir_products(2), 20) + 
                           resize(fir_products(3), 20) + 
                           resize(fir_products(4), 20);

                -- D. NORMALIZACIÓN (Dividir por 16)
                adc_fir_out <= std_logic_vector(fir_sum(15 downto 4));
            end if;
        end if;
    end process;

	-- User logic ends

end arch_imp;