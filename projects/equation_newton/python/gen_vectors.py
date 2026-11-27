#!/usr/bin/env python3
"""Write test vectors for the equation_newton testbenches.

Usage: gen_vectors.py --out <dir> [--seed S] [--runs R]

For every vector set <t> these files are written into <dir>, one hex word per line
($readmemh-friendly):
  <t>_in.hex   11 lines per vector, the words in load order (32 bits each):
               a0, a1, a2, a3, a4, a5, a6, x0, tol, bound, max_iter
               (max_iter in the low 8 bits, the upper bits are often random: ignored by the DUT)
  <t>_exp.hex  1 line per vector, 48 bits: {iters[7:0], status[7:0], root[31:0]}
               status one-hot: bit 0 converged, 1 exact, 2 maxiter, 3 stalled,
               4 derivzero, 5 diverged, 6 invalid, 7 overflow (equation_newton_ref.ST_*)
  <t>_cyc.hex  1 line per vector, 16 bits: latency C in cycles from S_CHECK (the cycle
               after the last load word) to S_DONE (equation_newton_ref.newton_cycles)
  <t>_cnt.hex  1 line: number of vectors

Vector sets:
  basic    the examples of equation_newton_ref
  corner   Inf/NaN in every float word position, overflow of f(x), of every k*a_k, of f'(x),
           of f/f' and of x - q, f/f' flushed to 0, f'(x) = 0 at x0 and at a later iterate,
           constant / zero polynomial, exact roots (+-0, at x0, f = -0), max_iter 0/1/2/255
           and junk upper bits, tol 0 / -0 / denormal / negative / huge, bound 0 / negative /
           denormal / equal to |x|, denormal x0 and coefficients, stall (xn == x), 2-cycles
           (xn == x_{k-1}: exact 0 <-> 1 and between floats near a root), multiple roots
  roots    --runs vectors: c * prod(x - r_i) with 1..6 roots in [-4, 4], x0 near one root,
           tol from {0, 1e-6, 1e-3, random}, max_iter 255 or random (normal operation)
  far      --runs/2 vectors: same polynomials, x0 uniform in [-8, 8], random bound
           (other basins, divergence, cycles)
  random   --runs vectors: coefficients uniform in [-1, 1] or random normals, x0 in [-8, 8],
           random tol, bound and max_iter (all statuses, data path toggles)
  bits     --runs/4 vectors: every word a random bit pattern (Inf/NaN, denormals, every
           exponent; mostly invalid / overflow / diverged)
  branch   one vector per way out of the FSM (every exit of the 8 check states, incl. each
           overflow source and both stall checks); together all 37 FSM transitions

Expected values come from equation_newton_ref.newton_bit. The default seed is fixed so runs
are reproducible.
"""

import argparse
import os
import random

import equation_newton_ref as ref
from equation_newton_ref import (BIG, DEGREE, F, MAX_ITER_BITS, ST_BITS, W, fp, neg, newton_bit,
                                 newton_cycles, pack, poly, rand_root_case, to_fp, to_hex)


def vec(coefs, x0, tol, bound, max_iter):
    return (list(coefs), x0, tol, bound, max_iter)


def basic(rng, runs):
    return [vec(*e[1:]) for e in ref.EXAMPLES]


def corner(rng, runs):
    v = []
    sq2 = poly(-2, 0, 1)
    cub = poly(-2, -1, 0, 1)
    one = fp(1)
    # Inf / NaN in every float word position (10 words; max_iter is never special)
    for pos in range(DEGREE + 4):
        for sp in [F.QNAN, F.INF, neg(F.INF), F.INF | 1]:
            c = list(sq2)
            x0, tol, bound = one, fp(1e-3), BIG
            if pos <= DEGREE:
                c[pos] = sp
            elif pos == DEGREE + 1:
                x0 = sp
            elif pos == DEGREE + 2:
                tol = sp
            else:
                bound = sp
            v.append(vec(c, x0, tol, bound, 255))
    # overflow: f(x0); k*a_k for every k = 2..6 (k = 1 is exact); f'(x) but not f(x);
    # f/f'; x - q
    v.append(vec(poly(0, 0, 0, 0, 0, 0, 1), fp(1e10), fp(0), BIG, 255))
    for k in range(2, DEGREE + 1):
        c = [fp(0)] * (DEGREE + 1)
        c[0], c[k] = fp(-1), fp(3.45e38 / k)                # k*a_k = 3.45e38 > max
        v.append(vec(c, fp(0.5), fp(0), BIG, 255))
    v.append(vec(poly(0, 0, 3e38 / 4 * 0.99), fp(0.5), fp(0), BIG, 255))   # 2*a2 fits; x halves until x^2 is flushed
    v.append(vec(poly(0, 0, 1.1e38), fp(1.6), fp(0), BIG, 255))            # f' = 3.5e38 overflows
    v.append(vec(poly(1e30, 0, 1), fp(1e-30), fp(0), BIG, 255))            # f/f' = 5e59
    v.append(vec(poly(-4e28, 1e-10), fp(2e38), fp(0), BIG, 255))           # x - q = 4e38
    # f/f' flushed to +-0 (q below the smallest normal): converged even with tol 0
    v.append(vec(poly(1e-30, 1e30), fp(0), fp(0), BIG, 255))
    v.append(vec(poly(-1e-30, 1e30), fp(0), fp(0), BIG, 255))
    # f'(x) = 0: at x0, after one update (x^2 + 1 from 1: x1 = 0), constant polynomial;
    # zero polynomial: f = 0 everywhere -> exact at x0
    v.append(vec(sq2, fp(0), fp(0), BIG, 255))
    v.append(vec(sq2, neg(fp(0)), fp(0), BIG, 255))
    v.append(vec(poly(1, 0, 1), one, fp(0), BIG, 255))
    v.append(vec(poly(3), one, fp(0), BIG, 255))
    v.append(vec(poly(0), one, fp(0), BIG, 255))
    # exact roots: x0 = +-0 with a0 = 0, f(x0) = -0, root at x0, exact root after updates
    v.append(vec(poly(0, 1), fp(0), fp(0), BIG, 255))
    v.append(vec(poly(0, 1), neg(fp(0)), fp(0), BIG, 255))
    v.append(vec(poly(0, -1, 0, 1), one, fp(0), BIG, 255))                 # f(1) = -0? 1 - 1 = +0
    v.append(vec(poly(0, 0, 0, 1), neg(fp(0)), fp(0), BIG, 255))           # f(-0) = -0
    v.append(vec(poly(-4, 0, 1), fp(-2), fp(0), BIG, 255))
    v.append(vec(poly(-6, 11, -6, 1), fp(10), fp(0), BIG, 255))
    # max_iter 0, 1, 2, 255, junk upper bits
    for mi in [0, 1, 2, 4, 255, 0xDEADBE00 | 3, 0xFFFFFF00]:
        v.append(vec(cub, fp(1.5), fp(0), BIG, mi))
    # tol variants (|tol| is used, denormal = 0), tol equal to a step |q|
    for tol in [fp(0), neg(fp(0)), 1, (1 << 23) - 1, fp(1e-6), neg(fp(1e-6)), fp(1e-3), fp(0.5),
                F.MAXN, neg(F.MAXN)]:
        v.append(vec(cub, fp(3), tol, BIG, 255))
    v.append(vec(sq2, one, fp(0.5), BIG, 255))                             # |q0| = 0.5 = tol
    v.append(vec(sq2, one, fp(0.5) - 1, BIG, 255))                         # tol just below
    # bound variants: 0 (x0 = 0 passes, x0 != 0 diverges), negative (|bound|), denormal,
    # equal to |x0| (not > bound), one ulp below, divergence after several updates
    v.append(vec(poly(-2, 1), fp(0), fp(0), fp(0), 255))
    v.append(vec(sq2, one, fp(0), fp(0), 255))
    v.append(vec(sq2, one, fp(0), neg(fp(10)), 255))
    v.append(vec(sq2, fp(-1), fp(0), 1, 255))
    v.append(vec(sq2, fp(2), fp(1e-6), fp(2), 255))
    v.append(vec(sq2, fp(2), fp(1e-6), fp(2) - 1, 255))
    v.append(vec(sq2, fp(1.5), fp(0), fp(1.5), 255))                       # x drops below 1.5
    v.append(vec(poly(1, 0, 1), fp(0.5), fp(0), fp(10), 255))              # no real root: wanders off
    v.append(vec(sq2, fp(1e-3), fp(1e-6), fp(100), 255))
    # denormal x0 (read as 0 by the operators, compared with its raw bits), denormal
    # coefficients (read as 0)
    v.append(vec(poly(-2, 1), 1, fp(0), BIG, 255))
    v.append(vec(poly(-2, 1), 1, fp(0), 0, 255))                           # |x0| > bound = +0 bitwise
    v.append(vec([fp(-2), 5, fp(1), 7, 0, 0, 1 | (1 << 31)], one, fp(0), BIG, 255))
    # stall (tol 0), 2-cycles, multiple roots, close roots
    v.append(vec(sq2, one, fp(0), BIG, 255))
    v.append(vec(poly(-1, 0, 18, 0, -48, 0, 32), fp(0.95), fp(0), BIG, 255))
    v.append(vec(poly(2, -2, 0, 1), fp(0), fp(1e-6), BIG, 255))         # exact 2-cycle 0 <-> 1: stalled
    v.append(vec(poly(2, -2, 0, 1), fp(0), fp(1e-6), BIG, 1))           # max_iter before the 2-cycle
    # 2-cycles between floats 3 ulp / 7 ulp apart around a root (found by a random search)
    v.append(vec([0x40bfa691, 0x406a3737, 0xbfcf8fed, 0xbf7a8df9, 0, 0, 0], 0xbfcc3ae0, fp(0), BIG, 255))
    v.append(vec([0xc0217ab3, 0xc0a0bd0c, 0xc047481f, 0xbf1b999f, 0, 0, 0], 0xbfe17a27, fp(0), BIG, 255))
    v.append(vec(poly(1, -2, 1), fp(2), fp(1e-6), BIG, 255))
    v.append(vec(poly(-1, 3, -3, 1), fp(3), fp(0), BIG, 255))
    v.append(vec(poly(-1, 4, -6, 4, -1), fp(0), fp(0), BIG, 255))
    v.append(vec(poly(1.0001, -2.0001, 1), fp(2), fp(0), BIG, 255))
    # negative roots, negative leading coefficient, degree 6 with large coefficients
    v.append(vec(poly(2, 1, 0, -1), fp(-3), fp(1e-6), BIG, 255))
    v.append(vec(poly(-720, 1764, -1624, 735, -175, 21, -1), fp(6.6), fp(0), BIG, 255))
    return v


def roots(rng, runs):
    v = []
    for i in range(runs):
        mode = ["zero", "1e-6", "1e-3"][i % 3]
        coefs, x0, tol, bound = rand_root_case(rng, mode)
        if i % 7 == 0:
            tol = to_fp(rng.uniform(0, 0.1))
        mi = 255 if i % 5 else rng.randrange(1 << MAX_ITER_BITS)
        v.append(vec(coefs, x0, tol, bound, mi))
    return v


def far(rng, runs):
    v = []
    for i in range(max(1, runs // 2)):
        coefs, _, tol, _ = rand_root_case(rng, ["zero", "1e-6", "1e-3"][i % 3])
        x0 = to_fp(rng.uniform(-8, 8))
        bound = to_fp(10 ** rng.uniform(0, 8)) if i % 4 else BIG
        v.append(vec(coefs, x0, tol, bound, 255 if i % 3 else rng.randrange(64)))
    return v


def rand_normal(rng, emin, emax):
    return pack(rng.getrandbits(1), rng.randint(emin, emax) + F.BIAS, rng.getrandbits(F.M))


def random_set(rng, runs):
    v = []
    for i in range(runs):
        if i % 2:
            coefs = [to_fp(rng.uniform(-1, 1)) for _ in range(DEGREE + 1)]
        else:
            coefs = [rand_normal(rng, -20, 20) if rng.random() < 0.8 else to_fp(0.0)
                     for _ in range(DEGREE + 1)]
        x0 = to_fp(rng.uniform(-8, 8))
        tol = to_fp(10 ** rng.uniform(-9, 0)) if rng.random() < 0.8 else to_fp(0.0)
        bound = to_fp(10 ** rng.uniform(0, 30)) if rng.random() < 0.7 else BIG
        v.append(vec(coefs, x0, tol, bound, rng.getrandbits(32)))
    return v


def bits(rng, runs):
    return [vec([rng.getrandbits(W) for _ in range(DEGREE + 1)], rng.getrandbits(W),
                rng.getrandbits(W), rng.getrandbits(W), rng.getrandbits(W))
            for _ in range(max(1, runs // 4))]


def branch(rng, runs):
    """One vector per way out of the FSM (every exit edge of doc/design.md section 9); the
    ones that iterate also take the loop edges, so the set takes all 37 transitions."""
    sq2 = poly(-2, 0, 1)
    one = fp(1)
    c6 = [fp(-1), 0, 0, 0, 0, 0, fp(3.45e38 / 6)]
    return [
        vec(sq2, F.QNAN, fp(1e-6), BIG, 255),                        # S_CHECK: invalid
        vec(c6, fp(0.5), fp(0), BIG, 255),                           # S_DER_CHECK: 6*a6 overflow
        vec(sq2, one, fp(0), fp(0), 255),                            # S_BOUND_CHECK: |x0| > bound
        vec(poly(0, 0, 0, 0, 0, 0, 1), fp(1e10), fp(0), BIG, 255),   # S_F_CHECK: f overflow
        vec(poly(-4, 0, 1), fp(-2), fp(0), BIG, 255),                # S_F_CHECK: exact
        vec(poly(-2, -1, 0, 1), fp(1.5), fp(0), BIG, 1),             # S_F_CHECK: maxiter (1 update)
        vec(poly(0, 0, 1.1e38), fp(1.6), fp(0), BIG, 255),           # S_DF_CHECK: f' overflow
        vec(sq2, fp(0), fp(0), BIG, 255),                            # S_DF_CHECK: derivzero
        vec(poly(1e30, 0, 1), fp(1e-30), fp(0), BIG, 255),           # S_DIV_CHECK: f/f' overflow
        vec(poly(-4e28, 1e-10), fp(2e38), fp(0), BIG, 255),          # S_SUB_CHECK: x - q overflow
        vec(sq2, one, fp(1e-6), BIG, 255),                           # S_STEP_CHECK: converged
        vec(sq2, one, fp(0), BIG, 255),                              # S_STEP_CHECK: stalled xn == x
        vec(poly(2, -2, 0, 1), fp(0), fp(1e-6), BIG, 255),           # S_STEP_CHECK: stalled xn == xp
        vec(sq2, fp(1e-3), fp(1e-6), fp(100), 255),                  # diverged after an update
    ]


# branch is last: write_set draws junk max_iter bits from the shared rng, appending keeps the
# other sets unchanged
SETS = {"basic": basic, "corner": corner, "roots": roots, "far": far, "random": random_set,
        "bits": bits, "branch": branch}


def write_set(out, name, vecs, rng):
    sts = {}
    with open(os.path.join(out, f"{name}_in.hex"), "w") as fin, \
         open(os.path.join(out, f"{name}_exp.hex"), "w") as fexp, \
         open(os.path.join(out, f"{name}_cyc.hex"), "w") as fcyc:
        for coefs, x0, tol, bound, mi in vecs:
            if mi < (1 << MAX_ITER_BITS) and rng.random() < 0.5:
                mi |= rng.getrandbits(W - MAX_ITER_BITS) << MAX_ITER_BITS   # junk upper bits
            for w in list(coefs) + [x0, tol, bound, mi]:
                fin.write(to_hex(w, W) + "\n")
            root, st, it = newton_bit(coefs, x0, tol, bound, mi)
            fexp.write(to_hex(it << (W + ST_BITS) | st << W | root, W + ST_BITS + MAX_ITER_BITS) + "\n")
            fcyc.write(to_hex(newton_cycles(coefs, x0, tol, bound, mi), 16) + "\n")
            sts[ref.st_name(st)] = sts.get(ref.st_name(st), 0) + 1
    with open(os.path.join(out, f"{name}_cnt.hex"), "w") as fc:
        fc.write(f"{len(vecs):x}\n")
    return sts


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--out", required=True)
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--runs", type=int, default=200)
    args = p.parse_args()
    os.makedirs(args.out, exist_ok=True)
    rng = random.Random(args.seed)
    for name, fn in SETS.items():
        vecs = fn(rng, args.runs)
        sts = write_set(args.out, name, vecs, rng)
        print(f"{name:7s} {len(vecs):4d} vectors  {dict(sorted(sts.items()))}")


if __name__ == "__main__":
    main()
