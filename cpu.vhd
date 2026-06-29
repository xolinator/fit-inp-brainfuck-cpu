-- cpu.vhd: Simple 8-bit CPU (BrainF*ck interpreter)
-- Copyright (C) 2020 Brno University of Technology,
--                    Faculty of Information Technology
-- Author(s): Oliver Golec (xgolec00)
--

library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_arith.all;
use ieee.std_logic_unsigned.all;

-- ----------------------------------------------------------------------------
--                        Entity declaration
-- ----------------------------------------------------------------------------
entity cpu is
 port (
   CLK   : in std_logic;  -- hodinovy signal
   RESET : in std_logic;  -- asynchronni reset procesoru
   EN    : in std_logic;  -- povoleni cinnosti procesoru
 
   -- synchronni pamet ROM
   CODE_ADDR : out std_logic_vector(11 downto 0); -- adresa do pameti
   CODE_DATA : in std_logic_vector(7 downto 0);   -- CODE_DATA <- rom[CODE_ADDR] pokud CODE_EN='1'
   CODE_EN   : out std_logic;                     -- povoleni cinnosti
   
   -- synchronni pamet RAM
   DATA_ADDR  : out std_logic_vector(9 downto 0); -- adresa do pameti
   DATA_WDATA : out std_logic_vector(7 downto 0); -- ram[DATA_ADDR] <- DATA_WDATA pokud DATA_EN='1'
   DATA_RDATA : in std_logic_vector(7 downto 0);  -- DATA_RDATA <- ram[DATA_ADDR] pokud DATA_EN='1'
   DATA_WE    : out std_logic;                    -- cteni (0) / zapis (1)
   DATA_EN    : out std_logic;                    -- povoleni cinnosti 
   
   -- vstupni port
   IN_DATA   : in std_logic_vector(7 downto 0);   -- IN_DATA <- stav klavesnice pokud IN_VLD='1' a IN_REQ='1'
   IN_VLD    : in std_logic;                      -- data platna
   IN_REQ    : out std_logic;                     -- pozadavek na vstup data
   
   -- vystupni port
   OUT_DATA : out  std_logic_vector(7 downto 0);  -- zapisovana data
   OUT_BUSY : in std_logic;                       -- LCD je zaneprazdnen (1), nelze zapisovat
   OUT_WE   : out std_logic                       -- LCD <- OUT_DATA pokud OUT_WE='1' a OUT_BUSY='0'
 );
end cpu;


-- ----------------------------------------------------------------------------
--                      Architecture declaration
-- ----------------------------------------------------------------------------
architecture behavioral of cpu is

signal pc : std_logic_vector(11 downto 0) := "000000000000";
signal pc_inc : std_logic;
signal pc_dec : std_logic;
signal pc_ld : std_logic;

signal cnt : std_logic_vector(11 downto 0) := "000000000000";
signal cnt_inc : std_logic;
signal cnt_dec : std_logic;

signal ptr : std_logic_vector(9 downto 0) := "0000000000";
signal ptr_inc : std_logic;
signal ptr_dec : std_logic;

signal mux_switch : std_logic_vector(1 downto 0) := "00";
signal mux_out : std_logic_vector(7 downto 0) := "00000000";

type t_stack is array (0 to 16) of std_logic_vector(11 downto 0);
	signal stack : t_stack := (others=>(others=>'0'));
	signal stack_index : integer := 0;
	signal ras_pop : std_logic;
	signal ras_push : std_logic;

type fsm_state is (inst_default, inst_fetch, inst_decode, inst_ptr_inc, inst_ptr_dec, inst_cell_inc, inst_cell_inc_next, inst_cell_inc_end, inst_while_lb, inst_while_lb_cond, inst_while_lb_body,
					inst_while_lb_finish, inst_while_rb, inst_while_rb_next, inst_cell_dec, inst_cell_dec_next, inst_cell_dec_end, inst_putchar, inst_putchar_next, inst_getchar, inst_getchar_next, inst_null);
		signal p_state : fsm_state := inst_default; -- actual state
		signal n_state : fsm_state  := inst_default; -- next state

begin
	
	pc_proc: process (RESET, CLK, pc_inc, pc_dec)
	begin
		if (RESET = '1') then
			pc <= (others=>'0');
		elsif (rising_edge(CLK)) then
			if (pc_inc = '1') then
				pc <= pc + 1;
			elsif (pc_dec = '1') then
				pc <= pc - 1;
			elsif (pc_ld = '1') then
				pc <= stack(stack_index - 1);
			end if;
		end if;
	end process;

	ptr_proc: process (RESET, CLK, ptr_inc, ptr_dec)
	begin
		if (RESET = '1') then
			ptr <= (others=>'0');
		elsif (rising_edge(CLK)) then
			if (ptr_inc = '1') then
				ptr <= ptr + 1;
			elsif (ptr_dec = '1') then
				ptr <= ptr - 1;
			end if;
		end if;
	end process;

	cnt_proc: process (RESET, CLK, cnt_dec, cnt_inc)
	begin
		if (RESET = '1') then
			cnt <= (others=>'0');
		elsif (rising_edge(CLK)) then
			if (cnt_inc = '1') then
				cnt <= cnt + 1;
			elsif (cnt_dec = '1') then
				cnt <= cnt - 1;
			end if;
		end if;
	end process;

	mux: process(RESET, CLK, mux_switch)
	begin
		if (RESET = '1') then
			mux_out <= (others => '0');
		elsif (rising_edge(CLK)) then
			case mux_switch is
				when "00" => mux_out <= IN_DATA;
				when "10" => mux_out <= DATA_RDATA + 1;
				when "01" => mux_out <= DATA_RDATA - 1;
				when others => mux_out <= (others => '0');
			end case;
		end if;
	end process;

	ras_proc: process (RESET, CLK, ras_push, ras_pop)
	begin
		if (RESET = '1') then
			stack_index <= 0;
		elsif (rising_edge(CLK)) then
			if (ras_push = '1') then
				stack(stack_index) <= pc;
				stack_index <= stack_index + 1;
			elsif (ras_pop = '1') then
				stack_index <= stack_index - 1;
				end if;
		end if;
	end process;
	
	OUT_DATA <= DATA_RDATA;
	CODE_ADDR <= pc;
	DATA_ADDR <= ptr;
	DATA_WDATA <= mux_out;

	pstate_logic: process(RESET, CLK, EN)
	begin
		if (RESET = '1') then
			p_state <= inst_default;		
		elsif (rising_edge(CLK)) then
			if( EN = '1') then
				p_state <= n_state;
			end if;
		end if;
		
	end process;
 
	nstate_mealy: process(p_state, cnt, CODE_DATA, OUT_BUSY, IN_VLD, DATA_RDATA)
	begin
	
		pc_inc <= '0';
		pc_dec <= '0';
		ptr_inc <= '0';
		ptr_dec <= '0';
		pc_ld <= '0';
		cnt_inc <= '0';
		cnt_dec <= '0';
		ras_push <= '0';
		ras_pop <= '0';
		DATA_WE <= '0';
		DATA_EN <= '0';
		OUT_WE <= '0';
		IN_REQ <= '0';
		CODE_EN <= '0';
		mux_switch <= "00";
		
		n_state <= p_state;

		case p_state is
			when inst_default=>
				n_state <= inst_fetch;
				
			when inst_fetch => 
				CODE_EN <= '1';
				n_state <= inst_decode;
				
			when inst_decode =>
				case (CODE_DATA) is
					when X"3E" => n_state <= inst_ptr_inc;
					when X"3C" => n_state <= inst_ptr_dec;
					when X"2B" => n_state <= inst_cell_inc;
					when X"2D" => n_state <= inst_cell_dec;
					when X"5B" => n_state <= inst_while_lb;
					when X"5D" => n_state <= inst_while_rb;
					when X"2C" => n_state <= inst_getchar;
					when X"2E" => n_state <= inst_putchar;
					when X"00" => n_state <= inst_null;
					when others =>
						pc_inc <= '1';
						n_state <= inst_fetch;
				end case;
				
			when inst_ptr_inc =>
				ptr_inc <= '1';
				pc_inc <= '1';
				n_state <= inst_fetch;
				
			when inst_ptr_dec =>
				ptr_dec <= '1';
				pc_inc <= '1';
				n_state <= inst_fetch;
				
			when inst_cell_inc =>
				DATA_EN <= '1';
				n_state <= inst_cell_inc_next;
			
			when inst_cell_inc_next =>
				mux_switch <= "10";
				n_state <= inst_cell_inc_end;
				
			when inst_cell_inc_end =>
				DATA_EN <= '1';
				DATA_WE <= '1';
				pc_inc <= '1';
				n_state <= inst_fetch;
				
			when inst_cell_dec =>
				DATA_EN <= '1';
				n_state <= inst_cell_dec_next;
				
			when inst_cell_dec_next =>
				mux_switch <= "01";
				n_state <= inst_cell_dec_end;
				
			when inst_cell_dec_end =>
				DATA_EN <= '1';
				DATA_WE <= '1';
				pc_inc <= '1';
				n_state <= inst_fetch;

			when inst_putchar =>
				DATA_EN <= '1';
				n_state <= inst_putchar_next;
				
			when inst_putchar_next =>
				if(OUT_BUSY = '0') then
					OUT_WE <= '1';
					pc_inc <= '1';
					n_state <= inst_fetch;
				else 
					DATA_EN <= '1';
					n_state <= inst_putchar_next;
				end if;
			
			when inst_getchar =>
				IN_REQ <= '1';
				n_state <= inst_getchar_next;
				
			when inst_getchar_next =>
				if(IN_VLD = '0') then
					n_state <= inst_getchar_next;
				else
					DATA_EN <= '1';
					DATA_WE <= '1';
					pc_inc <= '1';
					n_state <= inst_fetch;
				end if;
				
			when inst_while_lb =>
				DATA_EN <= '1';
				pc_inc <= '1';
				n_state <= inst_while_lb_cond;
				
			when inst_while_lb_cond =>
				if(DATA_RDATA = "00000000") then
					CODE_EN <= '1';
					cnt_inc <= '1';
					n_state <= inst_while_lb_body;
				else
					ras_push <= '1';
					n_state <= inst_fetch;
				end if;
			
			when inst_while_lb_body =>
				if(cnt = "0000") then
					n_state <= inst_fetch;
				else
					if (CODE_DATA = X"5B") then
						cnt_inc <= '1';
					elsif (CODE_DATA = X"5D") then
						cnt_dec <= '1';
					end if;
					pc_inc <= '1';
					n_state <= inst_while_lb_finish;
				end if;
			
			when inst_while_lb_finish =>
				CODE_EN <= '1';
				n_state <= inst_while_lb_body;

			when inst_while_rb =>
				DATA_EN <= '1';
				n_state <= inst_while_rb_next;

			when inst_while_rb_next =>
				if (DATA_RDATA = "00000000") then
					pc_inc <= '1';
					ras_pop <= '1';
					n_state <= inst_fetch;
					
				else	
					pc_ld <= '1';
					n_state <= inst_fetch;
				end if;
				
			when inst_null =>
				n_state <= inst_null;
				
		end case;
	end process;



end behavioral;