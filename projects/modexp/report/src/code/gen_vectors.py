#!/usr/bin/env python3
"""Write test vectors for the modexp testbenches.

Usage: gen_vectors.py --out <dir> [--seed S] [--runs N]

For every vector set <t> four files are written into <dir>, one hex word per line
($readmemh-friendly):
  <t>_in.hex   3 lines per vector: n, e, b       (WIDTH bits, 8 hex digits)
  <t>_exp.hex  1 line per vector:  {error, r}    (WIDTH+1 bits, 9 hex digits,
                                                  bit WIDTH = error flag)
  <t>_lat.hex  1 line per vector:  latency in cycles from the start cycle to the
                                   done cycle (modexp_ref.modexp_cycles, 8 hex digits)
  <t>_cnt.hex  1 line: number of vectors (8 hex digits)

Vector sets:
  basic     the examples of modexp_ref.main (basic_test, reset_test, protocol_test)
  corner    n < 2 (error), n = 2, n = max, b = 0/1/n-1/n/max, e = 0/1/2/max,
            alternating exponents, every single exponent bit (corner_test)
  branch    one or more vectors per FSM branch, see comments (branch_test)
  random    --runs random vectors, n in [2, 2^WIDTH-1], b and e uniform (random_test)
  small_n   --runs random vectors with small moduli n in [2, 255] (random_test)

Expected values come from modexp_ref.modexp_bit and are cross-checked against
modexp_ref.modexp_ideal. The default seed is fixed so runs are reproducible.
"""

import argparse
import os
import random

from modexp_ref import (EXAMPLES, WIDTH, mask, modexp_bit, modexp_cycles,
                        modexp_ideal, to_hex)

M = mask(WIDTH)


def corner():
    v = [
        (7, 3, 0), (7, 3, 1), (0, 0, 0), (M, M, 1),             # n < 2 -> error
        (1, M, 2), (2, M, 2), (3, M, 2), (M, 0, 2), (M, 1, 2),  # n = 2
        (0, 0, M), (1, M, M), (M - 1, M, M), (M - 1, M - 1, M), (M, M, M),
        (M, 1, M - 1), (2, 1 << (WIDTH - 1), M), (3, 1, M), (3, 2, M),
        (M, M, M - 1), (2, WIDTH - 1, 1 << (WIDTH - 1) | 1),
        (0, 0, 2), (0, 1, 3), (1, 0, 3), (M, 0, M),              # zero / one cases
        (0x12345678, 0xAAAAAAAA, 0xFFFFFFFB),                   # alternating e
        (0x12345678, 0x55555555, 0xFFFFFFFB),
        (0xDEADBEEF, 0x80000001, 0xCAFEBABF),
        (65537, 65537, 4294967291),                             # largest 32-bit prime
        (2, 4294967290, 4294967291),                            # Fermat: 1
    ]
    v += [(3, 1 << k, 1000003) for k in range(WIDTH)]           # every exponent bit
    return v


def branch():
    return [
        (7, 3, 0),                  # S_CHECK -> S_ERROR (n = 0)
        (7, 3, 1),                  # S_CHECK -> S_ERROR (n = 1)
        (4, 0, 7),                  # S_EXP_SCAN -> S_RES_ONE (e = 0); b even: S_MM_DBL -> S_RED_DONE
        (5, 1, 3),                  # e = 1: S_EXP_INIT -> S_OUT; b odd: S_MM_SUB -> S_RED_DONE
        (4, 13, 497),               # S_SQ_DONE -> S_MUL_INIT / S_EXP_NEXT, S_EXP_NEXT both ways
        (2, 1 << (WIDTH - 1), 1000003),  # e[31] = 1: S_EXP_SCAN -> S_EXP_INIT at once, squares only
        (3, 0xFFFF, 1000003),       # multiply after every square, R even and odd
        (6, 0xFF, 1001),            # S_MM_DBL/SUB -> S_SQ_DONE / S_MUL_DONE, both parities
        (M, M, M - 2),              # long runs of S_MM_ADD/SUB
    ]


def rand(rng, runs, nmax):
    return [(rng.randint(0, M), rng.randint(0, M), rng.randint(2, nmax))
            for _ in range(runs)]


def write(out, name, vecs):
    with open(os.path.join(out, f"{name}_in.hex"), "w") as fi, \
         open(os.path.join(out, f"{name}_exp.hex"), "w") as fe, \
         open(os.path.join(out, f"{name}_lat.hex"), "w") as fl:
        for b, e, n in vecs:
            r, err = modexp_bit(b, e, n)
            assert (r, err) == modexp_ideal(b, e, n), (b, e, n)
            fi.write(f"{to_hex(n)}\n{to_hex(e)}\n{to_hex(b)}\n")
            fe.write(f"{to_hex(err << WIDTH | r, WIDTH + 1)}\n")
            fl.write(f"{modexp_cycles(b, e, n):08x}\n")
    with open(os.path.join(out, f"{name}_cnt.hex"), "w") as fc:
        fc.write(f"{len(vecs):08x}\n")
    print(f"{name}: {len(vecs)} vectors")


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--out", required=True)
    ap.add_argument("--seed", type=int, default=20261120)
    ap.add_argument("--runs", type=int, default=50)
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)
    rng = random.Random(a.seed)
    write(a.out, "basic", EXAMPLES)
    write(a.out, "corner", corner())
    write(a.out, "branch", branch())
    write(a.out, "random", rand(rng, a.runs, M))
    write(a.out, "small_n", rand(rng, a.runs, 255))


if __name__ == "__main__":
    main()
