#!/usr/bin/env python3
"""Write test vectors for the equation_bisection testbenches.

Usage: gen_vectors.py --out <dir> [--seed S] [--runs R]

For every vector set <t> three files are written into <dir>, one hex word per line
($readmemh-friendly):
  <t>_in.hex   11 lines per vector, the words in load order (32 bits each):
               a0, a1, a2, a3, a4, a5, a6, a, b, tol, max_iter
               (max_iter in the low 8 bits, the upper bits are random: ignored by the DUT)
  <t>_exp.hex  1 line per vector, 47 bits: {iters[7:0], status[6:0], root[31:0]}
               status one-hot: bit 0 converged, 1 exact, 2 maxiter, 3 nosign,
               4 invalid, 5 overflow, 6 stalled (equation_bisection_ref.ST_*)
  <t>_cyc.hex  1 line per vector, 16 bits: latency C in cycles from S_CHECK (the cycle
               after the last load word) to S_DONE (equation_bisection_ref.bisect_cycles)
  <t>_cnt.hex  1 line: number of vectors

Vector sets:
  branch   one vector per way through the FSM (every exit of every check state, both
           updates, wait loops): branch_test
  basic    the examples of equation_bisection_ref
  corner   root at a / at b, no sign change (both signs), Inf/NaN in every input word
           position, overflow of f(a), f(b), f(m) and of the midpoint add, max_iter 0, 1,
           255 and with junk upper bits, tol 0 / denormal / huge / negative (|tol| is used),
           a > b, a == b, midpoint flushed to 0, width overflow, -0 endpoints, f(m) = -0,
           update of a and of b in both sign orders, linear / constant polynomials
  roots    --runs vectors: c * prod(x - r_i) with 1..6 roots in [-4, 4], interval around one
           root, tol from {0, 1e-6, 1e-3, random}, max_iter 255 or random (normal operation)
  random   --runs vectors: coefficients uniform in [-1, 1] or random normals, interval ends
           in [-8, 8], random tol and max_iter (all statuses, data path toggles)
  bits     --runs/4 vectors: every word a random bit pattern (Inf/NaN, denormals, every
           exponent; mostly invalid / nosign / overflow)

Expected values come from equation_bisection_ref.bisect_bit. The default seed is fixed so
runs are reproducible.
"""

import argparse
import os
import random

import equation_bisection_ref as ref
from equation_bisection_ref import (DEGREE, F, MAX_ITER_BITS, W, bisect_bit, bisect_cycles, fp,
                                    neg, pack, poly, rand_root_case, to_fp, to_hex)


def vec(coefs, a, b, tol, max_iter):
    return (list(coefs), a, b, tol, max_iter)


def branch(rng, runs):
    sq2, cub = poly(-2, 0, 1), poly(-2, -1, 0, 1)
    one, two = fp(1), fp(2)
    return [
        vec(sq2, F.QNAN, two, fp(0), 255),                          # S_CHECK: invalid
        vec(poly(0, 0, 0, 0, 0, 0, 1), fp(1e10), one, fp(0), 255),  # S_FA_CHECK: f(a) overflow
        vec(poly(-4, 0, 1), two, fp(5), fp(0), 255),                # S_FA_CHECK: f(a) = 0
        vec(poly(-1, 0, 0, 0, 0, 0, 1), fp(0.5), fp(1e10), fp(0), 255),  # S_FB_CHECK: f(b) overflow
        vec(poly(-4, 0, 1), fp(5), two, fp(0), 255),                # S_FB_CHECK: f(b) = 0
        vec(poly(1, 0, 1), fp(-1), two, fp(0), 255),                # S_FB_CHECK: nosign
        vec(poly(-2.5e38, 1), fp(2e38), fp(3e38), fp(0), 255),      # S_MID_CHECK: a + b overflow
        vec(sq2, one, two, fp(2), 255),                             # S_MID_CHECK: converged, 0 passes
        vec(cub, one, two, fp(1e-4), 255),                          # converged after updates of a and b
        vec(sq2, one, two, fp(0), 255),                             # S_STEP_CHECK: stalled, m == b
        vec(sq2, 0xbfb504f4, 0xbfb504f3, fp(0), 255),               # S_STEP_CHECK: stalled, m == a
        vec(cub, one, two, fp(0), 5),                               # S_STEP_CHECK: maxiter
        vec([0x7c35fda2, 0xf2b68b96, 0x62a120fa, 0xfed28d0a, 0xfe0ad42c, 0, 0],
            0x3d6cce92, 0xc043fec7, fp(0), 255),                    # S_FM_CHECK: f(m) overflow
        vec(poly(-1, 0, 0, 0, 0, 0, 1), fp(0), fp(4), fp(0), 255),  # S_FM_CHECK: f(m) = 0
    ]


def basic(rng, runs):
    return [vec(*e[1:]) for e in ref.EXAMPLES]


def corner(rng, runs):
    v = []
    sq2 = poly(-2, 0, 1)
    cub = poly(-2, -1, 0, 1)
    one = fp(1)
    two = fp(2)
    # roots at the interval ends, f(a) = -0 / f(b) = -0
    v.append(vec(poly(-4, 0, 1), fp(2), fp(5), fp(0), 255))
    v.append(vec(poly(-4, 0, 1), fp(5), fp(2), fp(0), 255))
    v.append(vec(poly(0, 1), neg(fp(0)), one, fp(0), 255))    # f(-0) = -0 * 1 + 0 = +0
    v.append(vec(poly(0, -1), one, fp(0), fp(0), 255))        # f(0) = +0, exact root at b
    v.append(vec(poly(0, 0, 0, 0, 0, 0, 1), fp(-1), fp(0), fp(0), 255))
    # no sign change: both positive, both negative, constant, all-zero polynomial
    v.append(vec(poly(1, 0, 1), fp(-1), two, fp(0), 255))
    v.append(vec(poly(-1, 0, -1), fp(-1), two, fp(0), 255))
    v.append(vec(poly(3), fp(-1), two, fp(0), 255))
    v.append(vec(poly(0), fp(-1), two, fp(0), 255))           # f = 0 everywhere: exact at a
    v.append(vec(sq2, fp(1.5), fp(1.5), fp(0), 255))          # a == b, f(a) != 0: nosign
    v.append(vec(poly(-1, 1), one, one, fp(0), 255))          # a == b == root: exact
    # Inf / NaN in every input word position (11 words, max_iter is never special)
    for pos in range(DEGREE + 4):
        for sp in [F.QNAN, F.INF, neg(F.INF), F.INF | 1]:
            c = list(sq2)
            a, b, tol = one, two, fp(1e-3)
            if pos <= DEGREE:
                c[pos] = sp
            elif pos == DEGREE + 1:
                a = sp
            elif pos == DEGREE + 2:
                b = sp
            else:
                tol = sp
            v.append(vec(c, a, b, tol, 255))
    # overflow of f(a), f(b), f(m) (found by a random search over huge coefficients:
    # intermediate Horner values overflow at m but cancel at a and b) and of the midpoint
    # add in the first and in a later pass
    x6 = poly(0, 0, 0, 0, 0, 0, 1)
    v.append(vec(x6, fp(1e10), fp(1), fp(0), 255))
    v.append(vec(poly(-1, 0, 0, 0, 0, 0, 1), fp(0.5), fp(1e10), fp(0), 255))
    for c, a, b in [([0x7c35fda2, 0xf2b68b96, 0x62a120fa, 0xfed28d0a, 0xfe0ad42c, 0, 0], 0x3d6cce92, 0xc043fec7),
                    ([0xf9a6cb26, 0, 0xfe7a3eac, 0x7a6254db, 0, 0, 0x7ad0a985], 0xc069f135, 0x40578112),
                    ([0x70684b10, 0xf6d9fd47, 0x6584c24c, 0xe0cb3285, 0xfe5e7db9, 0x7d891512, 0], 0x3ef0fd7c, 0x4055c7cb)]:
        v.append(vec(c, a, b, fp(0), 255))
    v.append(vec(poly(-2.5e38, 1), fp(2e38), fp(3e38), fp(0), 255))
    v.append(vec(poly(-3.3e38, 1), fp(0), F.MAXN, fp(0), 255))
    v.append(vec(poly(3.3e38, 1), neg(F.MAXN), fp(0), fp(0), 255))
    # max_iter 0, 1, 255, junk upper bits, tol variants
    for mi in [0, 1, 2, 255, 0xDEADBE00 | 3, 0xFFFFFF00]:
        v.append(vec(cub, one, two, fp(0), mi))
    for tol in [fp(0), neg(fp(0)), 1, (1 << 23) - 1, fp(1e-6), neg(fp(1e-6)), fp(0.5), fp(1), fp(2),
                F.MAXN, neg(F.MAXN)]:
        v.append(vec(cub, one, two, tol, 255))
    # tol exactly equal to a width (d <= tol must take the "equal" case)
    v.append(vec(cub, one, two, fp(0.25), 255))
    v.append(vec(cub, one, two, fp(0.25) - 1, 255))
    # a > b, negative intervals, sign orders f(a) < 0 < f(b) and f(a) > 0 > f(b)
    v.append(vec(cub, two, one, fp(1e-5), 255))
    v.append(vec(poly(2, -1, 0, 1), fp(-2), fp(-1), fp(1e-5), 255))
    v.append(vec(poly(2, 1, 0, -1), one, two, fp(1e-5), 255))
    v.append(vec(poly(2, 1, 0, -1), two, one, fp(1e-5), 255))
    # midpoint flushed to +-0, width overflow, wide intervals, tiny roots
    v.append(vec(poly(0, 1), neg(F.MINN), F.MINN | (1 << 22), fp(0), 255))
    v.append(vec(poly(0, 1), F.MINN, neg(F.MINN | (1 << 22)), fp(0), 255))
    v.append(vec(poly(0, 1), F.MAXN, neg(F.MAXN), fp(0), 255))
    v.append(vec(poly(-1e-30, 1), neg(F.MAXN), F.MAXN, fp(0), 255))
    v.append(vec(poly(-3e-38, 1), fp(0), one, fp(0), 255))
    v.append(vec(poly(-1, 1), neg(F.MAXN), F.MAXN, fp(0), 255))
    # stalled: m rounds to a / to b (RNE tie to the even neighbour), m = +0 next to a = -0
    # (one more pass, then m == a), max_iter equal to the stall pass
    v.append(vec(sq2, one, two, fp(0), 255))
    v.append(vec(poly(-2, 0, 1), fp(-2), fp(-1), fp(0), 255))
    v.append(vec(poly(-2 * 2.0 ** -126, 4), neg(fp(0)), F.MINN | (1 << 22), fp(0), 255))
    v.append(vec(sq2, 0x3fb504f3, 0x3fb504f4, fp(0), 255))
    v.append(vec(sq2, 0xbfb504f4, 0xbfb504f3, fp(0), 255))
    v.append(vec(sq2, one, two, fp(0), 23))
    v.append(vec(sq2, one, two, fp(0), 24))
    # f(m) = -0 exactly, linear with negative slope, Chebyshev / Taylor / triple root
    v.append(vec(poly(0, -1), fp(-1), fp(1), fp(0), 255))
    v.append(vec(poly(-1, 3, -3, 1), fp(0), fp(3), fp(0), 255))
    v.append(vec(poly(-1, 0, 18, 0, -48, 0, 32), fp(0.9), one, fp(0), 255))
    return v


def roots(rng, runs):
    v = []
    for i in range(runs):
        mode = ["zero", "1e-6", "1e-3"][i % 3]
        coefs, a, b, tol = rand_root_case(rng, mode)
        if i % 7 == 0:
            tol = to_fp(rng.uniform(0, 0.1))
        mi = 255 if i % 5 else rng.randrange(1 << MAX_ITER_BITS)
        v.append(vec(coefs, a, b, tol, mi))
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
        a, b = to_fp(rng.uniform(-8, 8)), to_fp(rng.uniform(-8, 8))
        tol = to_fp(10 ** rng.uniform(-9, 0)) if rng.random() < 0.8 else to_fp(0.0)
        mi = rng.getrandbits(32)
        v.append(vec(coefs, a, b, tol, mi))
    return v


def bits(rng, runs):
    return [vec([rng.getrandbits(W) for _ in range(DEGREE + 1)], rng.getrandbits(W),
                rng.getrandbits(W), rng.getrandbits(W), rng.getrandbits(W))
            for _ in range(max(1, runs // 4))]


SETS = {"branch": branch, "basic": basic, "corner": corner, "roots": roots, "random": random_set, "bits": bits}


def write_set(out, name, vecs, rng):
    with open(os.path.join(out, f"{name}_in.hex"), "w") as fin, \
         open(os.path.join(out, f"{name}_exp.hex"), "w") as fexp, \
         open(os.path.join(out, f"{name}_cyc.hex"), "w") as fcyc:
        for coefs, a, b, tol, mi in vecs:
            if mi < (1 << MAX_ITER_BITS) and rng.random() < 0.5:
                mi |= rng.getrandbits(W - MAX_ITER_BITS) << MAX_ITER_BITS   # junk upper bits
            for w in list(coefs) + [a, b, tol, mi]:
                fin.write(to_hex(w, W) + "\n")
            root, st, it = bisect_bit(coefs, a, b, tol, mi)
            fexp.write(to_hex(it << (W + 7) | st << W | root, W + 15) + "\n")
            fcyc.write(to_hex(bisect_cycles(coefs, a, b, tol, mi), 16) + "\n")
    with open(os.path.join(out, f"{name}_cnt.hex"), "w") as fc:
        fc.write(f"{len(vecs):x}\n")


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
        write_set(args.out, name, vecs, rng)
        sts = {}
        for coefs, a, b, tol, mi in vecs:
            st = ref.st_name(bisect_bit(coefs, a, b, tol, mi)[1])
            sts[st] = sts.get(st, 0) + 1
        print(f"{name:7s} {len(vecs):4d} vectors  {sts}")


if __name__ == "__main__":
    main()
