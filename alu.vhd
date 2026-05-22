-- alu.vhd
-- 8-bit ALU. One combinational process, a single case statement.
--
-- Ports
--   A, B     : 8-bit operands
--   Opcode   : 4-bit selector
--   Result   : 8-bit
--   Z        : 1 when Result is zero
--   C        : carry-out for ADD/INC, borrow for SUB/DEC, 0 for logical ops
--   O        : 1 on signed arithmetic overflow
--
-- Opcodes
--   0000 ADD   A + B
--   0001 SUB   A - B
--   0010 AND   A and B
--   0011 OR    A or  B
--   0100 XOR   A xor B
--   0101 NOT   not A     (B is ignored)
--   0110 INC   A + 1
--   0111 DEC   A - 1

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
        -- One extra bit on top of each operand. After ADD or SUB,
        -- position 8 of the result is the unsigned carry/borrow.
        variable a_ext   : unsigned(8 downto 0);
        variable b_ext   : unsigned(8 downto 0);
        variable tmp     : unsigned(8 downto 0);

        variable res_v   : std_logic_vector(7 downto 0);
        variable c_v     : std_logic;
        variable o_v     : std_logic;
    begin
        -- Defaults first so every branch ends up assigning all three
        -- outputs. Without this the synthesizer would infer latches
        -- on the logical-op branches.
        res_v := (others => '0');
        c_v   := '0';
        o_v   := '0';

        a_ext := '0' & unsigned(A);
        b_ext := '0' & unsigned(B);

        case Opcode is

            -- 0000 : ADD  (A + B)
            when "0000" =>
                tmp   := a_ext + b_ext;
                res_v := std_logic_vector(tmp(7 downto 0));
                c_v   := tmp(8);
                -- Signed overflow: same sign in, different sign out.
                if (A(7) = B(7)) and (res_v(7) /= A(7)) then
                    o_v := '1';
                end if;

            -- 0001 : SUB  (A - B)
            when "0001" =>
                tmp   := a_ext - b_ext;
                res_v := std_logic_vector(tmp(7 downto 0));
                c_v   := tmp(8);                       -- borrow when A < B
                -- Same idea as ADD, applied to A + (-B):
                -- the signs of the inputs are flipped, so the
                -- overflow check flips too.
                if (A(7) /= B(7)) and (res_v(7) /= A(7)) then
                    o_v := '1';
                end if;

            -- 0010 : AND
            when "0010" =>
                res_v := A and B;

            -- 0011 : OR
            when "0011" =>
                res_v := A or B;

            -- 0100 : XOR
            when "0100" =>
                res_v := A xor B;

            -- 0101 : NOT A  (B is not used)
            when "0101" =>
                res_v := not A;

            -- 0110 : INC  (A + 1)
            when "0110" =>
                tmp   := a_ext + 1;
                res_v := std_logic_vector(tmp(7 downto 0));
                c_v   := tmp(8);                       -- 1 only when A was 0xFF
                -- Only one input value flips the sign bit on +1.
                if A = x"7F" then
                    o_v := '1';
                end if;

            -- 0111 : DEC  (A - 1)
            when "0111" =>
                tmp   := a_ext - 1;
                res_v := std_logic_vector(tmp(7 downto 0));
                c_v   := tmp(8);                       -- 1 only when A was 0x00
                -- Mirror of INC: only 0x80 flips the sign bit on -1.
                if A = x"80" then
                    o_v := '1';
                end if;

            -- Anything else (opcodes 1xxx) is not defined by the spec.
            -- Keep the result at zero, flags low.
            when others =>
                res_v := (others => '0');
        end case;

        Result <= res_v;
        C      <= c_v;
        O      <= o_v;

        -- Z is a function of the final 8-bit result and nothing else,
        -- so we set it once after the case.
        if res_v = x"00" then
            Z <= '1';
        else
            Z <= '0';
        end if;
    end process;
end architecture behavioral;
