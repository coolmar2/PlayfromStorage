library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.std_logic_arith.all;

entity ram_codec_fsm is
    generic (
        RAM_SIZE : natural := 262144
    );
    port (
        rst : in std_logic;
        clk : in std_logic;
        play : in std_logic;
        left_right : in std_logic;
        codec_idle : in std_logic;
        codec_start : out std_logic;
        reg_addr : out std_logic_vector(6 downto 0);
        reg_data : out std_logic_vector(8 downto 0);
        left_out : out std_logic_vector(15 downto 0);
        right_out : out std_logic_vector(15 downto 0);
        CE : out std_logic;
        WE : out std_logic;
        OE : out std_logic;
        UB : out std_logic;
        LB : out std_logic;
        ram_addr : out std_logic_vector(17 downto 0);
        ram_data : inout std_logic_vector(15 downto 0)
    );
end ram_codec_fsm;

architecture behavioral of ram_codec_fsm is
    type TState is (idle, config0, config1, wait0, wait1, read_ram0, read_ram1, read_ram2, read_ram3);
    signal state : TState;
    signal left_right_1 : std_logic;
    constant ROM_SIZE : natural := 9;
    type memory is array (natural range 0 to ROM_SIZE-1) of std_logic_vector(15 downto 0);
    constant config_rom : memory := (
        "0001111000000000", -- Reset reg.
        "0000111000000010", -- Digital Audio Interface Format reg.
        "0000101000010001", -- Digital Audio Path Control reg.
        "0001000000001101", -- Sampling Control reg. (8 kHz, USB mode)
        "0001001000000001", -- Active reg.
        "0000100000010000", -- Analog Audio Path Control reg.
        "0000110000000000", -- Power Down Control reg.
        "0000000000011000", -- Left Line In reg.
        "0000001000011000"  -- Right Line In reg.
    );
begin
    process(clk, rst)
        variable rom_ptr : natural range 0 to ROM_SIZE;
        variable ram_ptr : natural range 0 to RAM_SIZE-1;
        variable data_reg : std_logic_vector(15 downto 0);
    begin
        if (rst = '0') then
            -- assign initial values to signals and variables
            state <= idle;
            rom_ptr := 0;
            ram_ptr := 0;
            codec_start <= '0';
            left_right_1 <= '1';
            CE <= '1';
            WE <= '1';
            OE <= '1';
            UB <= '1';
            LB <= '1';
            left_out <= (others => '0');
            right_out <= (others => '0');
            reg_addr <= (others => '0');
            reg_data <= (others => '0');
        
		  elsif (clk'event and clk = '1') then
            case state is
                when idle =>
                    CE <= '0'; -- enable SRAM chip
                    if (play = '1') then
                        state <= config0;
                    else
                        state <= idle;
                    end if;

                when config0 =>
                    data_reg := config_rom(rom_ptr);
                    reg_addr <= data_reg(15 downto 9);
                    reg_data <= data_reg(8 downto 0);
                    codec_start <= '1';
                    state <= wait0;

                when wait0 =>
                    if (codec_idle = '1') then
                        state <= wait1;
                    else
                        state <= wait0;
                    end if;

                when wait1 =>
                    if (codec_idle = '0') then
                        state <= config1;
                        codec_start <= '0';
                    else
                        state <= wait1;
                    end if;

                when config1 =>
                    rom_ptr := rom_ptr + 1;
                    if rom_ptr = ROM_SIZE then
                        ram_ptr := 0;
                        state <= read_ram0;
                    else
                        state <= config0;
                    end if;

                when read_ram0 =>
                    if (left_right = '1' and left_right_1 = '0') then
                        ram_addr <= conv_std_logic_vector(ram_ptr, 18);
                        WE <= '1';
                        ram_data <= (others => 'Z');
                        state <= read_ram1;
                    else
                        state <= read_ram0;
                    end if;
                    left_right_1 <= left_right;

                when read_ram1 =>
                    OE <= '1';
                    UB <= '1';
                    LB <= '1';
                    state <= read_ram2;

                when read_ram2 =>
                    data_reg := ram_data;
                    state <= read_ram3;

                when read_ram3 =>
                    OE <= '0';
                    UB <= '0';
                    LB <= '0';
                    left_out <= data_reg;
                    right_out <= data_reg;
                    ram_ptr := ram_ptr + 1;
                    if ram_ptr = RAM_SIZE then
                        ram_ptr := 0;
                    end if;
                    state <= read_ram0;

            end case;
        end if;
    end process;
end behavioral;
