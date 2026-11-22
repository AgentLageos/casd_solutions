#!/usr/bin/env python3
"""Reference model for modexp: r = b^e mod n, unsigned WIDTH-bit integers.

Two models:
  modexp_ideal  exact math (Python pow), the specification
  modexp_bit    bit-accurate model of the planned hardware: same operations in the
                same order as the datapath, every intermediate checked against its
                register width

Hardware algorithm (bit-accurate model):
  1. n < 2                      -> error = 1, r = 0, nothing computed
  2. b' = modmul(1, b)          -> b mod n, reusing the modular multiplier
  3. skip leading zero bits of e (shift e left); e == 0 -> r = 1
  4. R = b' (consumes the MSB of e), then for every remaining bit of e:
       R = modmul(R, R)         square
       R = modmul(R, b') if bit multiply

modmul(x, y) is the interleaved shift-add (Blakley) modular multiplication, x < n:
  P = 0
  for i = WIDTH-1 .. 0:
      P = 2P;      if P >= n: P -= n
      if y[i]:  P = P + x; if P >= n: P -= n
P < n holds after every conditional subtraction, so 2P and P + x are < 2n and fit
WIDTH+1 bits. The compare "P >= n" is the carry of P - n in a WIDTH+2 bit
subtractor (sign bit), so one adder/subtractor does all the work.
"""

import random
import sys

WIDTH = 32


def mask(w):
    return (1 << w) - 1


def to_hex(v, w=WIDTH):
    return f"{v & mask(w):0{(w + 3) // 4}x}"


def from_hex(s):
    return int(s, 16)


class Stats:
    """Collects range information of the bit-accurate model."""

    def __init__(self):
        self.max_p = 0            # largest value before a conditional subtraction
        self.modmuls = 0
        self.squares = 0
        self.mults = 0

    def p(self, v, w):
        assert 0 <= v <= mask(w + 1), f"intermediate {v:#x} exceeds {w + 1} bits"
        self.max_p = max(self.max_p, v)


def cond_sub(p, n, w, st):
    """P >= n ? P - n : P, via the sign of the WIDTH+2 bit difference."""
    st.p(p, w)
    assert p < 2 * n, "intermediate not below 2n"
    diff = (p - n) & mask(w + 2)
    neg = (diff >> (w + 1)) & 1
    return p if neg else diff


def modmul(x, y, n, w=WIDTH, st=None):
    st = st or Stats()
    st.modmuls += 1
    assert 0 <= x < n
    p = 0
    for i in range(w - 1, -1, -1):
        p = cond_sub(p << 1, n, w, st)          # double
        if (y >> i) & 1:
            p = cond_sub(p + x, n, w, st)       # add
    return p


def modexp_ideal(b, e, n):
    """Specification. Returns (r, error)."""
    if n < 2:
        return 0, 1
    return pow(b, e, n), 0


def modexp_bit(b, e, n, w=WIDTH, st=None):
    """Bit-accurate hardware model. Returns (r, error)."""
    st = st or Stats()
    for v in (b, e, n):
        assert 0 <= v <= mask(w)
    if n < 2:
        return 0, 1
    bred = modmul(1, b, n, w, st)               # b mod n
    if e == 0:
        return 1, 0
    k = w - 1
    while not (e >> k) & 1:                     # skip leading zeros
        k -= 1
    r = bred                                    # MSB of e
    for i in range(k - 1, -1, -1):
        r = modmul(r, r, n, w, st)
        st.squares += 1
        if (e >> i) & 1:
            r = modmul(r, bred, n, w, st)
            st.mults += 1
    return r, 0


def modexp_cycles(b, e, n, w=WIDTH):
    """Latency of the planned FSM (doc/design.md) in clock cycles: from the cycle
    in which start is sampled in S_IDLE to the S_DONE cycle (done = 1), inclusive
    of S_DONE, exclusive of the start cycle. Mirrors the state sequence."""
    def mm(y):                                  # S_MM_DBL per bit, + S_MM_ADD/SUB per 1-bit
        return w + 2 * bin(y).count("1")
    t = 3 * (w // 8) + 1                        # S_LOAD_N/E/B, S_CHECK
    if n < 2:
        return t + 1 + w // 8 + 1               # S_ERROR, S_OUT, S_DONE
    t += 1 + mm(b) + 1                          # S_RED_INIT, modmul(1, b), S_RED_DONE
    bred = b % n
    if e == 0:
        return t + w + 1 + w // 8 + 1           # S_EXP_SCAN x w, S_RES_ONE, S_OUT, S_DONE
    k = e.bit_length() - 1
    t += (w - 1 - k) + 1 + 1                    # S_EXP_SCAN, S_EXP_INIT
    r = bred
    for i in range(k - 1, -1, -1):
        t += 1 + mm(r) + 1                      # S_SQ_INIT, modmul(R, R), S_SQ_DONE
        r = r * r % n
        if (e >> i) & 1:
            t += 1 + mm(r) + 1                  # S_MUL_INIT, modmul(B, R), S_MUL_DONE
            r = r * bred % n
        t += 1                                  # S_EXP_NEXT
    return t + w // 8 + 1                       # S_OUT, S_DONE


def check(b, e, n, w=WIDTH, verbose=False):
    st = Stats()
    ideal = modexp_ideal(b, e, n)
    bit = modexp_bit(b, e, n, w, st)
    if verbose:
        print(f"b={b:>10} e={e:>10} n={n:>10} | ideal r={ideal[0]:>10} err={ideal[1]}"
              f" | bit r={bit[0]:>10} err={bit[1]} | {'OK' if ideal == bit else 'MISMATCH'}"
              f"  (sq={st.squares}, mul={st.mults}, {modexp_cycles(b, e, n, w)} cycles)")
    return ideal == bit, st


EXAMPLES = [
    (4, 13, 497),                   # textbook example: 445
    (2, 10, 1000),                  # 1024 mod 1000 = 24
    (3, 0, 7),                      # e = 0 -> 1
    (0, 5, 7),                      # b = 0 -> 0
    (5, 1, 3),                      # b >= n, e = 1 -> b mod n = 2
    (123456789, 987654321, 1000000007),
    (mask(WIDTH), mask(WIDTH), mask(WIDTH)),        # b = n -> 0
    (mask(WIDTH) - 1, mask(WIDTH), mask(WIDTH)),    # (-1)^odd = n-1
    (2, mask(WIDTH), 2),            # n = 2
    (7, 3, 1),                      # n = 1 -> error
    (7, 3, 0),                      # n = 0 -> error
]


def main():
    print(f"modexp reference, WIDTH = {WIDTH}\n")
    for b, e, n in EXAMPLES:
        check(b, e, n, verbose=True)

    runs = int(sys.argv[1]) if len(sys.argv) > 1 else 2000
    rng = random.Random(1)
    fails = 0
    max_p = 0
    cyc = []
    for _ in range(runs):
        n = rng.randint(2, mask(WIDTH))
        b = rng.randint(0, mask(WIDTH))
        e = rng.randint(0, mask(WIDTH))
        ok, st = check(b, e, n)
        fails += not ok
        max_p = max(max_p, st.max_p)
        cyc.append(modexp_cycles(b, e, n))
    print(f"\n{runs} random vectors: {fails} mismatches")
    print(f"largest intermediate before cond. subtraction: {max_p:#x} "
          f"({max_p.bit_length()} bits, limit {WIDTH + 1})")
    print("every intermediate before a conditional subtraction < 2n (asserted)")
    print(f"latency over random vectors: min {min(cyc)}, mean {sum(cyc) / len(cyc):.0f}, "
          f"max {max(cyc)} cycles")
    m = mask(WIDTH)
    print(f"latency b = e = n-1 = 2^{WIDTH}-2 (near worst case): "
          f"{modexp_cycles(m - 1, m, m)} cycles")
    print("result is exact (integer arithmetic): abs. error = 0, no overflow possible")


if __name__ == "__main__":
    main()
