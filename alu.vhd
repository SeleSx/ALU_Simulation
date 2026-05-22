--------------------------------------------------------------------------------
-- File        : alu.vhd
-- Description : 8-bit combinational Arithmetic Logic Unit
--
--   Inputs    : A, B    (8-bit operands)
--               Opcode  (4-bit operation selector)
--   Outputs   : Result  (8-bit)
--               Z       (Zero flag      : 1 if Result = 0)
--               C       (Carry/borrow   : 1 if a carry-out / borrow occurs)
--               O       (Overflow flag  : 1 on signed arithmetic overflow)
--
--   Supported operations:
--     0000 ADD   A + B
--     0001 SUB   A - B
--     0010 AND   A and B
--     0011 OR    A or  B
--     0100 XOR   A xor B
--     0101 NOT   not A          (B is ignored)
--     0110 INC   A + 1
--     0111 DEC   A - 1
--
--   The design is purely combinational and uses a single case statement,
--   which makes it modular, readable and synthesizable.
--------------------------------------------------------------------------------

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity alu is
    port (
        A      : in  std_logic_vector(7 downto 0);
        B      : in  std_logic_vector(7 downto 0);
        Opcode : in  std_logic_vector(3 downto 0);
        Result : out std_logic_vector(7 downto 0);
        Z      : out std_logic;
        C      : out std_logic;
        O      : out std_logic
    );
end entity alu;

architecture behavioral of alu is
begin
    process (A, B, Opcode)
        -- 9-bit working values let us capture the carry/borrow in bit 8
        variable a_ext   : unsigned(8 downto 0);
        variable b_ext   : unsigned(8 downto 0);
        variable tmp     : unsigned(8 downto 0);
        variable res_v   : std_logic_vector(7 downto 0);
        variable c_v     : std_logic;
        variable o_v     : std_logic;
    begin
        -- Safe defaults: logical ops leave C and O cleared
        res_v := (others => '0');
        c_v   := '0';
        o_v   := '0';

        a_ext := '0' & unsigned(A);
        b_ext := '0' & unsigned(B);

        case Opcode is

            ----------------------------------------------------------------
            -- 0000 : ADD  (A + B)
            ----------------------------------------------------------------
            when "0000" =>
                tmp   := a_ext + b_ext;
                res_v := std_logic_vector(tmp(7 downto 0));
                c_v   := tmp(8);                       -- unsigned carry-out
                -- Signed overflow: operands share sign, result differs
                if (A(7) = B(7)) and (res_v(7) /= A(7)) then
                    o_v := '1';
                end if;

            ----------------------------------------------------------------
            -- 0001 : SUB  (A - B)
            ----------------------------------------------------------------
            when "0001" =>
                tmp   := a_ext - b_ext;
                res_v := std_logic_vector(tmp(7 downto 0));
                c_v   := tmp(8);                       -- borrow flag
                -- Signed overflow: operands differ in sign and result sign
                -- differs from A's sign.
                if (A(7) /= B(7)) and (res_v(7) /= A(7)) then
                    o_v := '1';
                end if;

            ----------------------------------------------------------------
            -- 0010 : AND
            ----------------------------------------------------------------
            when "0010" =>
                res_v := A and B;

            ----------------------------------------------------------------
            -- 0011 : OR
            ----------------------------------------------------------------
            when "0011" =>
                res_v := A or B;

            ----------------------------------------------------------------
            -- 0100 : XOR
            ----------------------------------------------------------------
            when "0100" =>
                res_v := A xor B;

            ----------------------------------------------------------------
            -- 0101 : NOT A    (B is ignored)
            ----------------------------------------------------------------
            when "0101" =>
                res_v := not A;

            ----------------------------------------------------------------
            -- 0110 : INC  (A + 1)
            ----------------------------------------------------------------
            when "0110" =>
                tmp   := a_ext + 1;
                res_v := std_logic_vector(tmp(7 downto 0));
                c_v   := tmp(8);                       -- carry when A = 0xFF
                -- Signed overflow occurs only at 0x7F -> 0x80
                if A = x"7F" then
                    o_v := '1';
                end if;

            ----------------------------------------------------------------
            -- 0111 : DEC  (A - 1)
            ----------------------------------------------------------------
            when "0111" =>
                tmp   := a_ext - 1;
                res_v := std_logic_vector(tmp(7 downto 0));
                c_v   := tmp(8);                       -- borrow when A = 0x00
                -- Signed overflow occurs only at 0x80 -> 0x7F
                if A = x"80" then
                    o_v := '1';
                end if;

            ----------------------------------------------------------------
            -- Reserved opcodes: produce zero, all flags low.
            ----------------------------------------------------------------
            when others =>
                res_v := (others => '0');
        end case;

        -- Drive outputs
        Result <= res_v;
        C      <= c_v;
        O      <= o_v;

        if res_v = x"00" then
            Z <= '1';
        else
            Z <= '0';
        end if;
    end process;
end architecture behavioral;
