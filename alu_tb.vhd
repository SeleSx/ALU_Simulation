-- alu_tb.vhd
-- Self-checking testbench for the ALU.
--
-- run_test drives the inputs, waits for the combinational logic to
-- settle, then compares the result and the three flags against the
-- expected values. Each case prints a single PASS or FAIL line. At
-- the end we print a summary and assert that nothing failed, so the
-- simulator exits non-zero if anything is broken.
--
-- 24 cases below. Every opcode has at least two scenarios, and every
-- flag has at least one positive and one negative case.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use ieee.std_logic_textio.all;

entity alu_tb is
end entity alu_tb;

architecture sim of alu_tb is

    -- Signals connected to the DUT.
    signal A_tb      : std_logic_vector(7 downto 0) := (others => '0');
    signal B_tb      : std_logic_vector(7 downto 0) := (others => '0');
    signal Op_tb     : std_logic_vector(3 downto 0) := (others => '0');
    signal R_tb      : std_logic_vector(7 downto 0);
    signal Z_tb      : std_logic;
    signal C_tb      : std_logic;
    signal O_tb      : std_logic;

    -- Pretty-print the opcode so the log shows "ADD" instead of "0000".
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

    -- Hook the ALU up to the testbench signals.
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

    -- Stimulus and checking happen in the same process so that the
    -- pass/fail counters and the run_test helper share state.
    stim : process
        variable pass_cnt : integer := 0;
        variable fail_cnt : integer := 0;
        variable l        : line;

        -- Apply one set of inputs, wait, then check the outputs.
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
            wait for 10 ns;          -- let the combinational logic settle

            ok := (R_tb = expR) and (Z_tb = expZ)
                                and (C_tb = expC)
                                and (O_tb = expO);

            -- Build the log line piece by piece. textio doesn't have
            -- printf, so we just stack writes.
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

        -- ADD (opcode 0000) ---------------------------------------------------
        -- 15 + 10 = 25 (the spec example)
        run_test(x"0F", x"0A", "0000", x"19", '0', '0', '0');
        -- 200 + 100 = 300; low byte 0x2C, unsigned carry out
        run_test(x"C8", x"64", "0000", x"2C", '0', '1', '0');
        -- 80 + 80 = 160; both operands positive, result reads negative
        run_test(x"50", x"50", "0000", x"A0", '0', '0', '1');
        -- 0 + 0; zero flag should fire
        run_test(x"00", x"00", "0000", x"00", '1', '0', '0');
        -- 0xFF + 0x01 wraps to zero with carry; both Z and C high
        run_test(x"FF", x"01", "0000", x"00", '1', '1', '0');

        -- SUB (opcode 0001) ---------------------------------------------------
        -- 10 - 10 = 0 (the spec example)
        run_test(x"0A", x"0A", "0001", x"00", '1', '0', '0');
        -- 5 - 10 = -5 (0xFB), borrow set
        run_test(x"05", x"0A", "0001", x"FB", '0', '1', '0');
        -- 0x80 - 0x01; negative minus positive that reads positive
        run_test(x"80", x"01", "0001", x"7F", '0', '0', '1');
        -- 0x7F - 0xFF; +127 - (-1) = +128 which does not fit.
        -- Hits borrow and overflow at the same time.
        run_test(x"7F", x"FF", "0001", x"80", '0', '1', '1');

        -- AND (opcode 0010) ---------------------------------------------------
        -- 10101010 AND 11110000 = 10100000 (the spec example)
        run_test(x"AA", x"F0", "0010", x"A0", '0', '0', '0');
        run_test(x"FF", x"00", "0010", x"00", '1', '0', '0');

        -- OR (opcode 0011) ----------------------------------------------------
        run_test(x"AA", x"0F", "0011", x"AF", '0', '0', '0');
        run_test(x"00", x"00", "0011", x"00", '1', '0', '0');

        -- XOR (opcode 0100) ---------------------------------------------------
        run_test(x"FF", x"0F", "0100", x"F0", '0', '0', '0');
        -- x XOR x is always zero
        run_test(x"AA", x"AA", "0100", x"00", '1', '0', '0');

        -- NOT (opcode 0101) ---------------------------------------------------
        -- B is set to something non-zero on purpose, to confirm it is ignored.
        run_test(x"AA", x"00", "0101", x"55", '0', '0', '0');
        run_test(x"FF", x"5A", "0101", x"00", '1', '0', '0');

        -- INC (opcode 0110) ---------------------------------------------------
        run_test(x"0F", x"00", "0110", x"10", '0', '0', '0');
        -- 0xFF + 1 wraps to 0: carry and zero at once
        run_test(x"FF", x"00", "0110", x"00", '1', '1', '0');
        -- 0x7F + 1 crosses the signed boundary
        run_test(x"7F", x"00", "0110", x"80", '0', '0', '1');

        -- DEC (opcode 0111) ---------------------------------------------------
        run_test(x"10", x"00", "0111", x"0F", '0', '0', '0');
        -- 0x00 - 1 needs a borrow
        run_test(x"00", x"00", "0111", x"FF", '0', '1', '0');
        -- 0x80 - 1 crosses the signed boundary the other way
        run_test(x"80", x"00", "0111", x"7F", '0', '0', '1');
        -- 0x01 - 1 lands on zero
        run_test(x"01", x"00", "0111", x"00", '1', '0', '0');

        -- Summary -------------------------------------------------------------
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
        wait;
    end process stim;

end architecture sim;
