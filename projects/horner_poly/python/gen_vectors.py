#!/usr/bin/env python3
"""Write test vectors for the horner_poly testbenches.

Usage: gen_vectors.py --out <dir> [--seed S] [--runs R] [--config VH]
                      [--degree N] [--exp-bits E] [--man-bits M]

Degree and format must match the generated RTL. They are read from the config header
written by gen/generate (--config, default source/rtl/genout/horner_poly6/horner_poly_config.vh);
--degree/--exp-bits/--man-bits override it (without a header: 6/8/23). For every vector set <t> three files are written into <dir>,
one hex word per line ($readmemh-friendly), W = 1+E+M bits:
  <t>_in.hex   N+2 lines per vector: x, a_0, a_1, ..., a_N   (W bits each)
  <t>_exp.hex  1 line per vector:    {invalid, overflow, y}  (W+2 bits,
                                     bit W+1 = invalid, bit W = overflow)
  <t>_cnt.hex  1 line: number of vectors

Vector sets:
  basic     the examples of horner_poly_ref (resized to N+1 coefficients)
  corner    special x (+-0, denormals, min/max normal, +-1), Inf/NaN in x and in every
            coefficient position, denormal coefficients, overflow in fmul/fadd and by
            rounding, underflow flush in fmul/fadd, signed zeros, exact cancellation,
            RNE ties both ways, rounding carry in fadd and fmul, far alignment, sticky bit,
            fadd result just below the smallest normal, Inf * x < 1 after an overflow
  random    --runs vectors, a_k and x uniform in [-1, 1] (function approximation)
  wide      --runs vectors, a_k and x random normals with exponent 2^-70..2^70
            (many overflows, some flushes)
  bits      --runs vectors, a_k and x uniformly random bit patterns (Inf/NaN,
            denormals, every exponent; toggle coverage)
  stream    6 groups of 64 vectors that share their coefficients (the pipeline can
            be streamed one x per cycle): random [-1, 1], exp Taylor with x in [-2, 2],
            wide range (overflows between normal results), all-ones coefficients with
            special x (Inf/NaN/denormal/zero) every 5th vector, a NaN coefficient (all
            invalid), random bit patterns without Inf/NaN coefficients (stream_test,
            reset_test, protocol_test)

Expected values come from horner_poly_ref.horner_bit. The default seed is fixed so
runs are reproducible.
"""

import argparse
import os
import random
import re

import horner_poly_ref as ref
from horner_poly_ref import FpFormat, horner_bit, mask, pack, to_fp, to_frac, to_hex


def convert(bits, f):
    """Re-encode a binary32 example value in format f."""
    s, e, m = ref.fields(bits, ref.BINARY32)
    if e == ref.BINARY32.EMAX:
        return f.QNAN if m else pack(s, f.EMAX, 0, f)
    if e == 0 and m == 0:
        return pack(s, 0, 0, f)
    if e == 0:
        return pack(s, 0, 1, f)                    # keep "denormal" as a denormal of f
    return to_fp(to_frac(bits, ref.BINARY32), f)


def basic(n, f):
    v = []
    for _, coefs, x in ref.EXAMPLES:
        c = [convert(a, f) for a in coefs][:n + 1]
        v.append((c + [pack(0, 0, 0, f)] * (n + 1 - len(c)), convert(x, f)))
    return v


def fmul_carry_pair(f):
    """Significands a, b in [1, 2) whose product lies in [2 - half ulp, 2): it rounds up
    to exactly 2.0 (rounding carry in the fmul). Returns (a, b) as encodings."""
    p = f.M + 1
    two, half_ulp = 1 << (2 * p - 1), 1 << (p - 2)
    for sa in range((1 << (p - 1)) * 1414 // 1000, 1 << p):
        sb = -(-(two - half_ulp) // sa)
        if sa * sb < two and sb < (1 << p):
            return pack(0, f.BIAS, sa & mask(f.M), f), pack(0, f.BIAS, sb & mask(f.M), f)
    raise ValueError("no fmul carry pair")


def fadd_carry_sticky_pair(f):
    """p, a with p + a >= 2 (carry in the fadd), guard = 1, round = 0 and only the sticky
    bit of the alignment shifter set, LSB even: the sticky bit alone decides between a tie
    (round down to even) and above the tie (round up). Returns (p, a) as encodings."""
    p = f.M + 1
    big = (1 << p) - 2                             # 1.11..10, exponent 0
    for d in range(4, p + 3):
        for ms in range(1 << (p - 1), 1 << p):
            full = ms << 3
            st = (full & ((1 << d) - 1)) != 0
            s = (big << 3) + ((full >> d) | st)
            if (s >> (p + 3)) and (s >> 3) & 1 and not (s >> 1) & 3 and st and s & 1 and not (s >> 4) & 1:
                return pack(0, f.BIAS, big & mask(f.M), f), pack(0, f.BIAS - d, ms & mask(f.M), f)
    raise ValueError("no fadd carry/sticky pair")


def corner(n, f):
    one, two, half, zero, nzero = (to_fp(1.0, f), to_fp(2.0, f), to_fp(0.5, f),
                                   pack(0, 0, 0, f), pack(1, 0, 0, f))
    inf, ninf, snan = pack(0, f.EMAX, 0, f), pack(1, f.EMAX, 0, f), pack(0, f.EMAX, 1, f)
    dmin, dmax = 1, (1 << f.M) - 1
    ulp1 = to_fp(2.0 ** -f.M, f)                   # ulp of 1.0
    hulp1 = to_fp(2.0 ** -(f.M + 1), f)            # half ulp of 1.0

    def lin(a1, x, a0):                            # y = a1*x + a0, higher coefficients 0
        return [a0, a1] + [zero] * (n - 1), x

    def top(aN, x, aN1=zero, rest=zero):           # first stage: aN*x + a_{N-1}
        return [rest] * (n - 1) + [aN1, aN], x

    ones = [one] * (n + 1)
    alt = [one if k % 2 == 0 else to_fp(-1.0, f) for k in range(n + 1)]
    maxs = [f.MAXN] * (n + 1)
    v = []
    for x in (zero, nzero, dmin, dmax, f.MINN, f.MINN | 1 << (f.W - 1), f.MAXN,
              one, to_fp(-1.0, f), two, half):
        v += [(ones, x), (alt, x)]
    v += [([zero] * (n + 1), one), (maxs, zero), (maxs, one)]
    # invalid: Inf/NaN in x and in every coefficient position
    for x in (inf, ninf, f.QNAN, snan):
        v.append((ones, x))
    for k in range(n + 1):
        for bad in (inf, f.QNAN):
            c = list(ones)
            c[k] = bad
            v.append((c, half))
    # denormal coefficients in every position (read as zero)
    for k in range(n + 1):
        c = list(ones)
        c[k] = dmax | (k & 1) << (f.W - 1)
        v.append((c, two))
    v += [
        top(f.MAXN, two),                          # fmul overflow in stage 1
        top(f.MAXN | 1 << (f.W - 1), two),         # negative overflow
        top(f.MAXN, one, f.MAXN),                  # fadd overflow in stage 1
        lin(f.MAXN, one, to_fp(2.0 ** (f.BIAS - f.M - 1), f)),  # overflow by rounding (tie, odd)
        top(f.MINN, half),                         # fmul underflow -> +0
        top(f.MINN | 1 << (f.W - 1), half),        # fmul underflow -> -0
        top(f.MINN | 1 << (f.M - 1), one, f.MINN | 1 << (f.W - 1)),  # fadd 1.5min - min -> flush
        ([nzero] * (n + 1), one),                  # -0 everywhere -> -0
        ([zero] + [nzero] * n, one),               # -0 + +0 -> +0
        lin(one, two, to_fp(-2.0, f)),             # exact cancellation -> +0
        lin(one, one, hulp1),                      # tie, even -> 1.0
        lin(one | 1, one, hulp1),                  # tie, odd -> up
        lin(to_fp(1.0 + 2.0 ** -((f.M + 1) // 2), f),             # fmul tie, even -> down
            to_fp(1.0 + 2.0 ** -(f.M + 1 - (f.M + 1) // 2), f), zero),
        lin(to_fp(1.5, f), one | 1, zero),                         # fmul tie, odd -> up
        lin(pack(0, f.BIAS, (1 << f.M) - 1, f), one, hulp1),  # 1.11..1 + tie -> 2.0 (carry)
        lin(one, one, to_fp(2.0 ** -(f.M + 30), f)),          # far alignment -> 1.0
        lin(one, one, hulp1 + 1),                  # just above half ulp (sticky) -> up
        lin(one, one, to_fp(-(2.0 ** -(f.M + 2)), f)),        # 1 - quarter ulp -> 1.0
        lin(one, one, ulp1 | 1 << (f.W - 1)),      # 1 - ulp, exponent decreases
        lin(two, half, to_fp(-1.0 + 2.0 ** -f.M, f)),         # massive cancellation
        lin(*fmul_carry_pair(f), zero),            # fmul rounds up to 2.0 (carry, exponent + 1)
        lin(one, *fadd_carry_sticky_pair(f)),      # fadd carry, only the shifter sticky bit -> up
        lin(one, f.MINN | 3 << (f.M - 2), f.MINN | 1 << (f.W - 1)),  # 1.75min - min = 0.75min -> +0
        lin(one, f.MINN, dmax),                    # min + denormal coefficient (read as 0) -> min
        top(f.MAXN, half, f.MAXN),                 # fadd overflow in step 1, then Inf * 0.5 = Inf
    ]
    return v


def rand_set(rng, runs, n, f):
    return [([to_fp(rng.uniform(-1, 1), f) for _ in range(n + 1)], to_fp(rng.uniform(-1, 1), f))
            for _ in range(runs)]


def wide_set(rng, runs, n, f):
    def r():
        return pack(rng.getrandbits(1), rng.randint(max(1, f.BIAS - 70), min(f.EMAX - 1, f.BIAS + 70)),
                    rng.getrandbits(f.M), f)
    return [([r() for _ in range(n + 1)], r()) for _ in range(runs)]


def bits_set(rng, runs, n, f):
    return [([rng.getrandbits(f.W) for _ in range(n + 1)], rng.getrandbits(f.W))
            for _ in range(runs)]


def stream_set(rng, n, f, group=64):
    def normal_bits():
        return pack(rng.getrandbits(1), rng.randint(1, f.EMAX - 1), rng.getrandbits(f.M), f)

    def wide():
        return pack(rng.getrandbits(1), rng.randint(max(1, f.BIAS - 70), min(f.EMAX - 1, f.BIAS + 70)),
                    rng.getrandbits(f.M), f)

    specials = [pack(0, f.EMAX, 0, f), pack(1, f.EMAX, 0, f), f.QNAN, 1, pack(1, 0, 0, f), pack(0, 0, 0, f)]
    taylor = [to_fp(1.0 / ref.F(k), f) for k in range(n + 1)]
    ones = [to_fp(1.0, f)] * (n + 1)
    nanc = list(ones)
    nanc[n // 2] = f.QNAN
    groups = [
        ([to_fp(rng.uniform(-1, 1), f) for _ in range(n + 1)], lambda i: to_fp(rng.uniform(-1, 1), f)),
        (taylor, lambda i: to_fp(rng.uniform(-2, 2), f)),
        ([wide() for _ in range(n + 1)], lambda i: wide()),
        (ones, lambda i: specials[(i // 5) % len(specials)] if i % 5 == 4 else to_fp(rng.uniform(-2, 2), f)),
        (nanc, lambda i: to_fp(rng.uniform(-1, 1), f)),
        ([normal_bits() for _ in range(n + 1)], lambda i: rng.getrandbits(f.W)),
    ]
    return [(list(c), gx(i)) for c, gx in groups for i in range(group)]


def write(out, name, vecs, n, f):
    with open(os.path.join(out, f"{name}_in.hex"), "w") as fi, \
         open(os.path.join(out, f"{name}_exp.hex"), "w") as fe:
        for coefs, x in vecs:
            assert len(coefs) == n + 1
            y, ovf, inv = horner_bit(coefs, x, f)
            for w in [x] + coefs:
                fi.write(to_hex(w, f.W) + "\n")
            fe.write(to_hex(inv << (f.W + 1) | ovf << f.W | y, f.W + 2) + "\n")
    with open(os.path.join(out, f"{name}_cnt.hex"), "w") as fc:
        fc.write(f"{len(vecs):08x}\n")
    return len(vecs)


DEFAULT_CONFIG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "source", "rtl",
                              "genout", f"horner_poly{ref.DEGREE}", "horner_poly_config.vh")


def read_config(path):
    """`define <NAME>_<KEY> <int> lines of the generated config header -> {KEY: int}."""
    cfg = {}
    if os.path.exists(path):
        for m in re.finditer(r"^`define\s+\w+?_(DEGREE|E|M)\s+(\d+)", open(path).read(), re.M):
            cfg[m.group(1)] = int(m.group(2))
    return cfg


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", required=True)
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--runs", type=int, default=200)
    ap.add_argument("--config", default=DEFAULT_CONFIG)
    ap.add_argument("--degree", type=int)
    ap.add_argument("--exp-bits", type=int)
    ap.add_argument("--man-bits", type=int)
    a = ap.parse_args()
    cfg = read_config(a.config)
    n = a.degree or cfg.get("DEGREE", ref.DEGREE)
    f = FpFormat(a.exp_bits or cfg.get("E", 8), a.man_bits or cfg.get("M", 23))
    assert n >= 1
    rng = random.Random(a.seed)
    os.makedirs(a.out, exist_ok=True)
    sets = {
        "basic": basic(n, f),
        "corner": corner(n, f),
        "random": rand_set(rng, a.runs, n, f),
        "wide": wide_set(rng, a.runs, n, f),
        "bits": bits_set(rng, a.runs, n, f),
        "stream": stream_set(rng, n, f),
    }
    total = sum(write(a.out, k, v, n, f) for k, v in sets.items())
    print(f"gen_vectors: degree {n}, {f}, seed {a.seed}: "
          + ", ".join(f"{k} {len(v)}" for k, v in sets.items()) + f" ({total} vectors) -> {a.out}")


if __name__ == "__main__":
    main()
