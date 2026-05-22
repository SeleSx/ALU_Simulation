--------------------------------------------------------------------------------
-- File        : alu_tb.vhd
-- Description : Self-checking testbench for the 8-bit ALU.
--
--   Strategy:
--     * For every opcode, drive (A, B, Opcode) and wait a delay so the
--       combinational logic settles.
--     * Compare Result/Z/C/O against the expected values via a helper
--       procedure that writes a PASS / FAIL line to the simulation console.
--     * Maintain pass/fail counters and print a summary at the end.
--
--   The cases below cover all 8 instructions and every flag condition
--   (zero, carry, borrow, signed overflow on add/sub/inc/dec).
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use ieee.std_logic_textio.all;

entity alu_tb is
end entity alu_tb;

architecture sim of alu_tb is

    -- DUT ports
    signal A_tb      : std_logic_vector(7 downto 0) := (others => '0');
    signal B_tb      : std_logic_vector(7 downto 0) := (others => '0');
    signal Op_tb     : std_logic_vector(3 downto 0) := (others => '0');
    signal R_tb      : std_logic_vector(7 downto 0);
    signal Z_tb      : std_logic;
    signal C_tb      : std_logic;
    signal O_tb      : std_logic;

    -- Mnemonic for human-readable logs
    function opname(op : std_logic_vector(3 downto 0)) return string is
    begin
        case op is
            when "0000" => return "ADD";
            when "0001" => return "SUB";
            when "0010" => return "AND";
            when "0011" => return "OR ";
            when "0100" => return "XOR";
            when "0101" => return "NOT";
            when "0110" => return "INC";
            when "0111" => return "DEC";
            when others => return "???";
        end case;
    end function;

begin

    ----------------------------------------------------------------------------
    -- DUT instance
    ----------------------------------------------------------------------------
    dut : entity work.alu
        port map (
            A      => A_tb,
            B      => B_tb,
            Opcode => Op_tb,
            Result => R_tb,
            Z      => Z_tb,
            C      => C_tb,
            O      => O_tb
        );

    ----------------------------------------------------------------------------
    -- Stimulus + checker
    ----------------------------------------------------------------------------
    stim : process
        variable pass_cnt : integer := 0;
        variable fail_cnt : integer := 0;
        variable l        : line;

        --------------------------------------------------------------
        -- run_test : apply inputs and check outputs
        --------------------------------------------------------------
        procedure run_test (
            constant a_val : in std_logic_vector(7 downto 0);
            constant b_val : in std_logic_vector(7 downto 0);
            constant op    : in std_logic_vector(3 downto 0);
            constant expR  : in std_logic_vector(7 downto 0);
            constant expZ  : in std_logic;
            constant expC  : in std_logic;
            constant expO  : in std_logic
        ) is
            variable ok : boolean;
        begin
            A_tb  <= a_val;
            B_tb  <= b_val;
            Op_tb <= op;
            wait for 10 ns;

            ok := (R_tb = expR) and (Z_tb = expZ)
                                and (C_tb = expC)
                                and (O_tb = expO);

            -- Write a single status line for the test case.
            write(l, string'("["));
            write(l, opname(op));
            write(l, string'("]  A="));
            hwrite(l, a_val);
            write(l, string'(" B="));
            hwrite(l, b_val);
            write(l, string'(" -> R="));
            hwrite(l, R_tb);
            write(l, string'("  Z="));
            write(l, Z_tb);
            write(l, string'(" C="));
            write(l, C_tb);
            write(l, string'(" O="));
            write(l, O_tb);
            write(l, string'("   (expected R="));
            hwrite(l, expR);
            write(l, string'(" Z="));
            write(l, expZ);
            write(l, string'(" C="));
            write(l, expC);
            write(l, string'(" O="));
            write(l, expO);
            write(l, string'(")  "));

            if ok then
                write(l, string'("PASS"));
                pass_cnt := pass_cnt + 1;
            else
                write(l, string'("FAIL"));
                fail_cnt := fail_cnt + 1;
            end if;
            writeline(output, l);
        end procedure run_test;

    begin
        report "==== ALU testbench starting ====" severity note;

        ------------------------------------------------------------------
        -- ADD  (opcode 0000)
        ------------------------------------------------------------------
        -- Spec example: 15 + 10 = 25
        run_test(x"0F", x"0A", "0000", x"19", '0', '0', '0');
        -- Carry case  : 200 + 100 = 300 -> 0x2C, C=1
        run_test(x"C8", x"64", "0000", x"2C", '0', '1', '0');
        -- Signed overflow: 80 + 80 = 160 -> 0xA0  (+,+ -> -)
        run_test(x"50", x"50", "0000", x"A0", '0', '0', '1');
        -- Zero case   : 0 + 0 = 0, Z=1
        run_test(x"00", x"00", "0000", x"00", '1', '0', '0');
        -- Carry + zero: 0xFF + 0x01 = 0x00, C=1, Z=1
        run_test(x"FF", x"01", "0000", x"00", '1', '1', '0');

        ------------------------------------------------------------------
        -- SUB  (opcode 0001)
        ------------------------------------------------------------------
        -- Spec example: 10 - 10 = 0, Z=1
        run_test(x"0A", x"0A", "0001", x"00", '1', '0', '0');
        -- Borrow case : 5 - 10 = -5 -> 0xFB, C=1
        run_test(x"05", x"0A", "0001", x"FB", '0', '1', '0');
        -- Signed overflow: 0x80 - 0x01 = 0x7F  (-,+ -> +)
        run_test(x"80", x"01", "0001", x"7F", '0', '0', '1');
        -- Signed overflow + borrow: 0x7F - 0xFF
        --   = +127 - (-1) = +128 -> wraps to 0x80 (-128); needs borrow
        run_test(x"7F", x"FF", "0001", x"80", '0', '1', '1');

        ------------------------------------------------------------------
        -- AND  (opcode 0010)
        ------------------------------------------------------------------
        -- Spec example: 10101010 AND 11110000 = 10100000
        run_test(x"AA", x"F0", "0010", x"A0", '0', '0', '0');
        -- Zero result
        run_test(x"FF", x"00", "0010", x"00", '1', '0', '0');

        ------------------------------------------------------------------
        -- OR   (opcode 0011)
        ------------------------------------------------------------------
        run_test(x"AA", x"0F", "0011", x"AF", '0', '0', '0');
        run_test(x"00", x"00", "0011", x"00", '1', '0', '0');

        ------------------------------------------------------------------
        -- XOR  (opcode 0100)
        ------------------------------------------------------------------
        run_test(x"FF", x"0F", "0100", x"F0", '0', '0', '0');
        -- x XOR x = 0
        run_test(x"AA", x"AA", "0100", x"00", '1', '0', '0');

        ------------------------------------------------------------------
        -- NOT  (opcode 0101)  -- B is ignored
        ------------------------------------------------------------------
        run_test(x"AA", x"00", "0101", x"55", '0', '0', '0');
        run_test(x"FF", x"5A", "0101", x"00", '1', '0', '0');

        ------------------------------------------------------------------
        -- INC  (opcode 0110)
        ------------------------------------------------------------------
        -- Plain increment
        run_test(x"0F", x"00", "0110", x"10", '0', '0', '0');
        -- Carry + zero : 0xFF + 1 = 0x00, C=1, Z=1
        run_test(x"FF", x"00", "0110", x"00", '1', '1', '0');
        -- Signed overflow: 0x7F + 1 = 0x80
        run_test(x"7F", x"00", "0110", x"80", '0', '0', '1');

        ------------------------------------------------------------------
        -- DEC  (opcode 0111)
        ------------------------------------------------------------------
        -- Plain decrement
        run_test(x"10", x"00", "0111", x"0F", '0', '0', '0');
        -- Borrow : 0x00 - 1 = 0xFF, C=1
        run_test(x"00", x"00", "0111", x"FF", '0', '1', '0');
        -- Signed overflow: 0x80 - 1 = 0x7F
        run_test(x"80", x"00", "0111", x"7F", '0', '0', '1');
        -- Zero result : 0x01 - 1 = 0x00, Z=1
        run_test(x"01", x"00", "0111", x"00", '1', '0', '0');

        ------------------------------------------------------------------
        -- Summary
        ------------------------------------------------------------------
        write(l, string'("==== Summary : "));
        write(l, pass_cnt);
        write(l, string'(" passed, "));
        write(l, fail_cnt);
        write(l, string'(" failed ===="));
        writeline(output, l);

        assert fail_cnt = 0
            report "One or more ALU test cases FAILED."
            severity failure;

        report "==== ALU testbench finished ====" severity note;
        wait;  -- stop the simulation
    end process stim;

end architecture sim;
