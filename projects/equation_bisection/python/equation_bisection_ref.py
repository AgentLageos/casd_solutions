#!/usr/bin/env python3
"""Reference model for equation_bisection: a root of f(x) = a6*x^6 + ... + a1*x + a0
in [a, b] by the bisection method.

Two models:
  bisect_ideal  exact rational arithmetic (fractions.Fraction): exact f, exact midpoints,
                the specification without any rounding. true_root() runs it on to a
                width far below one ulp and gives the root the hardware should find
  bisect_bit    bit-accurate model of the planned hardware: f(x) by horner_bit of the
                horner_poly reference model (the RTL instantiates horner_poly6), midpoint
                and width with the same rounded fadd

Inputs (binary32 encodings, loaded in this order over the serial interface):
  a0..a6     coefficients
  a, b       interval ends, any order (a > b is fine, a == b too)
  tol        stop when |b - a| <= tol
  max_iter   unsigned integer in the low MAX_ITER_BITS bits of its word, the number of
             f(m) evaluations allowed

Hardware algorithm (bisect_bit):
  invalid  = a0..a6, a, b or tol is Inf/NaN            -> error INVALID
  fa = f(a): overflow -> error OVERFLOW; fa = +-0 -> root a, EXACT, 0 iterations
  fb = f(b): overflow -> error OVERFLOW; fb = +-0 -> root b, EXACT, 0 iterations
  sign fa == sign fb                                    -> error NOSIGN
  sa = sign fa (fb is not kept: sign fb = not sa while the interval brackets the root)
  it = 0
  loop:
    m = half(fadd(a, b))       rounded once, then exponent - 1 (exact, a result below
                               the smallest normal number is flushed to +-0);
                               fadd overflow -> error OVERFLOW
    d = |fadd(b, -a)|          rounded width; an overflow gives Inf (> every tol), no error
    d <= tol                   -> root m, CONVERGED  (|m - r| <= tol/2 if f's signs are right)
    m == a or m == b (bitwise) -> root m, STALLED: a and b are neighbouring floats, the rounded
                                  midpoint is one of them, the interval can't shrink any more
    it == max_iter             -> root m, MAXITER
    fm = f(m): overflow -> error OVERFLOW; fm = +-0 -> root m, EXACT
    sign fm == sa: a = m  else: b = m
    it = it + 1
  On an error the root output is QNAN. iters = number of f(m) evaluations.
  "d <= tol" is an unsigned compare of the magnitude bits (valid for non-negative floats
  incl. +Inf). With tol = 0 the loop ends by STALLED (root to 1 ulp), EXACT or MAXITER.
  STALLED compares bit patterns: m = +0 next to a = -0 is not "equal", that costs one more
  pass (f(+0) = f(-0) has the sign of f(a), so a = m and the next m equals a).

Result: (root, status, iters), status = one-hot bit set (ST_* below), also the hardware
encoding of the status output.
"""

import math
import os
import random
import sys
from fractions import Fraction

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                                "..", "..", "horner_poly", "python"))
import horner_poly_ref as hp                              # noqa: E402
from horner_poly_ref import (BINARY32 as F, OVF, fadd, fields, horner_bit,  # noqa: E402
                             horner_ideal, is_special, pack, to_float, to_fp, to_frac,
                             to_hex, ulp)

DEGREE = 6
W = F.W
MAX_ITER_BITS = 8

ST_CONVERGED = 1 << 0
ST_EXACT = 1 << 1
ST_MAXITER = 1 << 2
ST_NOSIGN = 1 << 3
ST_INVALID = 1 << 4
ST_OVERFLOW = 1 << 5
ST_STALLED = 1 << 6
ST_NAMES = ["converged", "exact", "maxiter", "nosign", "invalid", "overflow", "stalled"]
ST_ERRORS = ST_NOSIGN | ST_INVALID | ST_OVERFLOW


def st_name(st):
    return "|".join(n for i, n in enumerate(ST_NAMES) if st >> i & 1) or "-"


# ------------------------------------------------------------------ operators
def sign(bits):
    return bits >> (W - 1) & 1


def is_zero(bits):
    return fields(bits)[1] == 0                               # +-0 (denormals never occur)


def neg(bits):
    return bits ^ (1 << (W - 1))


def mag(bits):
    return bits & ((1 << (W - 1)) - 1)


def half(bits):
    """bits / 2 for a finite encoding: exponent - 1, flush to +-0 below the smallest normal."""
    s, e, m = fields(bits)
    if e <= 1:
        return pack(s, 0, 0)
    return pack(s, e - 1, m)


def midpoint(a, b):
    """(m, overflow): m = RNE(a + b) / 2."""
    s, fl = fadd(a, b)
    if fl & OVF:
        return F.QNAN, 1
    return half(s), 0


def width(a, b):
    """|RNE(b - a)| (Inf on overflow)."""
    return mag(fadd(b, neg(a))[0])


# ------------------------------------------------------------------ models
def bisect_bit(coefs, a, b, tol, max_iter, trace=None):
    """coefs = [a0..a6] (encodings). Returns (root, status, iters).

    trace: optional list, gets one (a, b, m, d, fm) tuple per loop pass (fm None if not
    evaluated, m and d None if the midpoint add overflowed)."""
    max_iter &= (1 << MAX_ITER_BITS) - 1
    if any(is_special(v) for v in list(coefs) + [a, b, tol]):
        return F.QNAN, ST_INVALID, 0
    fa, ovf, _ = horner_bit(coefs, a)
    if ovf:
        return F.QNAN, ST_OVERFLOW, 0
    if is_zero(fa):
        return a, ST_EXACT, 0
    fb, ovf, _ = horner_bit(coefs, b)
    if ovf:
        return F.QNAN, ST_OVERFLOW, 0
    if is_zero(fb):
        return b, ST_EXACT, 0
    sa = sign(fa)
    if sa == sign(fb):
        return F.QNAN, ST_NOSIGN, 0
    it = 0
    while True:
        m, movf = midpoint(a, b)
        if movf:
            if trace is not None:
                trace.append((a, b, None, None, None))
            return F.QNAN, ST_OVERFLOW, it
        d = width(a, b)
        if d <= mag(tol):
            if trace is not None:
                trace.append((a, b, m, d, None))
            return m, ST_CONVERGED, it
        if m == a or m == b:
            if trace is not None:
                trace.append((a, b, m, d, None))
            return m, ST_STALLED, it
        if it == max_iter:
            if trace is not None:
                trace.append((a, b, m, d, None))
            return m, ST_MAXITER, it
        fm, ovf, _ = horner_bit(coefs, m)
        if trace is not None:
            trace.append((a, b, m, d, fm))
        if ovf:
            return F.QNAN, ST_OVERFLOW, it + 1
        if is_zero(fm):
            return m, ST_EXACT, it + 1
        if sign(fm) == sa:
            a = m
        else:
            b = m
        it += 1


# FSM schedule of doc/design.md (cycle 0 = S_CHECK, the cycle after the last load word):
#   S_CHECK 0 | invalid: S_ERR_INVALID 1, S_DONE 2
#   S_FA_ISSUE 1, S_FB_ISSUE 2, S_FAB_WAIT 3..1+L, S_FB_CAPTURE 2+L, S_FA_CHECK 3+L,
#   S_FB_CHECK 4+L; a result state and S_DONE follow a check state
#   pass k starts at T = 5+L+PASS*k: S_MID_ISSUE T, S_WID_ISSUE T+1, S_ADD_WAIT, S_MID_LOAD T+3
#   (fp_add latency A_LAT = 3), S_WID_LOAD T+4, S_MID_CHECK T+5, S_STEP_CHECK T+6,
#   S_FM_ISSUE T+7, S_FM_WAIT T+8..T+7+L, S_FM_CHECK T+8+L, S_UPDATE_A/B T+9+L
HORNER_LAT = 30                                   # horner_poly6 LATENCY
PASS = 10 + HORNER_LAT                            # cycles per full iteration
LOAD_WORDS = 11


def bisect_cycles(coefs, a, b, tol, max_iter):
    """Cycles from S_CHECK (0) to S_DONE (inclusive index) of the FSM in doc/design.md."""
    t = []
    root, st, it = bisect_bit(coefs, a, b, tol, max_iter, trace=t)
    L = HORNER_LAT
    if st == ST_INVALID:
        return 2
    fa, ovfa, _ = horner_bit(coefs, a)
    if ovfa or is_zero(fa):
        return 5 + L                              # S_FA_CHECK 3+L, result, S_DONE
    if not t:
        return 6 + L                              # S_FB_CHECK 4+L, result, S_DONE
    k = len(t) - 1                                # index of the last pass
    T = 5 + L + PASS * k
    last = t[-1]
    if last[2] is None or st == ST_CONVERGED:     # leaves from S_MID_CHECK
        return T + 7
    if st in (ST_STALLED, ST_MAXITER):            # leaves from S_STEP_CHECK
        return T + 8
    return T + 10 + L                             # leaves from S_FM_CHECK (exact / overflow)


def poly_exact(cv, x):
    """Exact f(x), cv = coefficient values (Fraction) a0..a6."""
    acc = cv[-1]
    for c in reversed(cv[:-1]):
        acc = acc * x + c
    return acc


def bisect_ideal(coefs, a, b, tol, max_iter):
    """Exact bisection on the exact values of the encodings, same stop criteria.

    Returns (root as Fraction, status, iters); root None on an error."""
    if any(is_special(v) for v in list(coefs) + [a, b, tol]):
        return None, ST_INVALID, 0
    cv = [to_frac(c) for c in coefs]
    av, bv, tv = to_frac(a), to_frac(b), abs(to_frac(tol))
    fa, fb = poly_exact(cv, av), poly_exact(cv, bv)
    if fa == 0:
        return av, ST_EXACT, 0
    if fb == 0:
        return bv, ST_EXACT, 0
    if (fa < 0) == (fb < 0):
        return None, ST_NOSIGN, 0
    it = 0
    while True:
        m = (av + bv) / 2
        if abs(bv - av) <= tv:
            return m, ST_CONVERGED, it
        if it == max_iter:
            return m, ST_MAXITER, it
        fm = poly_exact(cv, m)
        if fm == 0:
            return m, ST_EXACT, it + 1
        if (fm < 0) == (fa < 0):
            av = m
        else:
            bv = m
        it += 1


def true_root(coefs, a, b):
    """The root the exact bisection converges to (to 2^-40 ulp), None without sign change."""
    cv = [to_frac(c) for c in coefs]
    av, bv = to_frac(a), to_frac(b)
    fa, fb = poly_exact(cv, av), poly_exact(cv, bv)
    if fa == 0:
        return av
    if fb == 0:
        return bv
    if (fa < 0) == (fb < 0):
        return None
    while abs(bv - av) > ulp((av + bv) / 2) / (1 << 40):
        m = (av + bv) / 2
        fm = poly_exact(cv, m)
        if fm == 0:
            return m
        if (fm < 0) == (fa < 0):
            av = m
        else:
            bv = m
    return (av + bv) / 2


# ------------------------------------------------------------------ examples
def poly(*a):
    """Coefficient encodings a0..a6 from floats, padded with zeros."""
    v = [to_fp(float(x)) for x in a]
    return v + [to_fp(0.0)] * (DEGREE + 1 - len(v))


def fp(v):
    return to_fp(float(v))


FMAX = to_float(F.MAXN)

# (name, coefs a0..a6, a, b, tol, max_iter)
EXAMPLES = [
    ("x^2 - 2 on [1, 2], tol 1e-6 (sqrt 2)",          poly(-2, 0, 1), fp(1), fp(2), fp(1e-6), 255),
    ("x^2 - 2 on [1, 2], tol 0 (to 1 ulp)",           poly(-2, 0, 1), fp(1), fp(2), fp(0), 255),
    ("x^3 - x - 2 on [1, 2], tol 1e-4",               poly(-2, -1, 0, 1), fp(1), fp(2), fp(1e-4), 255),
    ("x^3 - x - 2 on [2, 1] (a > b), tol 1e-4",       poly(-2, -1, 0, 1), fp(2), fp(1), fp(1e-4), 255),
    ("x^3 - x - 2, max_iter 5",                       poly(-2, -1, 0, 1), fp(1), fp(2), fp(0), 5),
    ("x^3 - x - 2, max_iter 0",                       poly(-2, -1, 0, 1), fp(1), fp(2), fp(0), 0),
    ("x^6 - 1 on [0, 4]: midpoint hits 1 exactly",    poly(-1, 0, 0, 0, 0, 0, 1), fp(0), fp(4), fp(0), 255),
    ("x^2 - 4 on [2, 5]: f(a) = 0",                   poly(-4, 0, 1), fp(2), fp(5), fp(0), 255),
    ("x^2 + 1 on [-1, 2]: no sign change",            poly(1, 0, 1), fp(-1), fp(2), fp(0), 255),
    ("x^2 - 2 with a = NaN",                          poly(-2, 0, 1), F.QNAN, fp(2), fp(0), 255),
    ("x^2 - 2 with tol = +Inf",                       poly(-2, 0, 1), fp(1), fp(2), F.INF, 255),
    ("x^6 on [1e10, 1e20]: f(a) overflows",           poly(0, 0, 0, 0, 0, 0, 1), fp(1e10), fp(1e20), fp(0), 255),
    ("x - 2.5e38 on [2e38, 3e38]: a + b overflows",   poly(-2.5e38, 1), fp(2e38), fp(3e38), fp(0), 255),
    ("x on [-max, max]: width Inf, m = 0 exact",      poly(0, 1), F.MAXN, neg(F.MAXN), fp(0), 255),
    ("x on [-min, 1.5 min]: m flushed to 0, exact",   poly(0, 1), neg(F.MINN), F.MINN | (1 << 22), fp(0), 255),
    ("x^2 - 2, tol 2 > width: no f(m)",               poly(-2, 0, 1), fp(1), fp(2), fp(2), 255),
    ("(x-1)(x-2)(x-3) on [0, 10], tol 1e-5",          poly(-6, 11, -6, 1), fp(0), fp(10), fp(1e-5), 255),
    ("T6(x) on [0.9, 1] (root cos(pi/12)), tol 0",    poly(-1, 0, 18, 0, -48, 0, 32), fp(0.9), fp(1), fp(0), 255),
    ("Taylor-6 of e^x minus 2 on [0, 1] (ln 2)",     poly(-1, 1, 1/2, 1/6, 1/24, 1/120, 1/720), fp(0), fp(1), fp(1e-7), 255),
    ("(x-1)^3 on [0, 3] (triple root), tol 0",        poly(-1, 3, -3, 1), fp(0), fp(3), fp(0), 255),
    ("x - 1e-30 on [0, 1], tol 0: 100 halvings",      poly(-1e-30, 1), fp(0), fp(1), fp(0), 255),
]


def fmt_val(bits):
    return f"{to_hex(bits, W)} ({to_float(bits):.9g})"


def fmt_frac(v):
    return "-" if v is None else f"{float(v):.9g}"


def run_examples():
    print("Examples: hardware model (bisect_bit) vs. exact bisection (bisect_ideal) and true root")
    for name, coefs, a, b, tol, mi in EXAMPLES:
        root, st, it = bisect_bit(coefs, a, b, tol, mi)
        iroot, ist, iit = bisect_ideal(coefs, a, b, tol, mi)
        rt = true_root(coefs, a, b) if not (st & ST_INVALID) else None
        print(f"\n{name}")
        print(f"  a = {fmt_val(a)}  b = {fmt_val(b)}  tol = {fmt_val(tol)}  max_iter = {mi}")
        print(f"  bit:   root = {fmt_val(root)}  status = {st_name(st)}  iters = {it}")
        print(f"  ideal: root = {fmt_frac(iroot)}  status = {st_name(ist)}  iters = {iit}")
        if rt is not None and not (st & ST_ERRORS):
            err = abs(to_frac(root) - rt)
            print(f"  true root = {fmt_frac(rt)}  |root - true| = {float(err):.3g}"
                  f" = {float(err / ulp(rt)):.3g} ulp")


# ------------------------------------------------------------------ statistics
def rand_root_case(rng, tol_mode):
    """Polynomial c*prod(x - r_i) with 1..6 roots in [-4, 4], interval around one root."""
    n = rng.randint(1, DEGREE)
    roots = sorted(Fraction(rng.uniform(-4, 4)) for _ in range(n))
    c = Fraction(rng.choice([-1, 1]) * rng.uniform(0.5, 2))
    cv = [c]
    for r in roots:                                           # multiply by (x - r)
        cv = [-r * cv[0]] + [cv[i - 1] - r * cv[i] for i in range(1, len(cv))] + [cv[-1]]
    coefs = [to_fp(v) for v in cv] + [to_fp(0.0)] * (DEGREE + 1 - len(cv))
    k = rng.randrange(n)
    lo = roots[k - 1] if k > 0 else roots[k] - 2
    hi = roots[k + 1] if k + 1 < n else roots[k] + 2
    a = to_fp(roots[k] - (roots[k] - lo) * Fraction(rng.uniform(0.05, 0.95)))
    b = to_fp(roots[k] + (hi - roots[k]) * Fraction(rng.uniform(0.05, 0.95)))
    if rng.random() < 0.5:
        a, b = b, a
    tol = {"zero": to_fp(0.0), "1e-6": to_fp(1e-6), "1e-3": to_fp(1e-3)}[tol_mode]
    return coefs, a, b, tol


def root_bound(coefs, rt, tol):
    """Error bound of the hardware root around the true root rt: tol/2 + 1 ulp (rounded
    midpoint, tie of two neighbouring floats) + the radius in which the sign of the rounded
    Horner evaluation can be wrong, gamma_2N * sum|a_k||r|^k / |f'(r)| (first-order,
    gamma_2N = 2N*u / (1 - 2N*u), u = 2^-24). None for a multiple root (f'(r) = 0)."""
    cv = [to_frac(c) for c in coefs]
    df = poly_exact([k * c for k, c in enumerate(cv)][1:] + [Fraction(0)], rt)
    if df == 0:
        return None
    u = Fraction(1, 1 << 24)
    gamma = 2 * DEGREE * u / (1 - 2 * DEGREE * u)
    s = sum(abs(c) * abs(rt) ** k for k, c in enumerate(cv))
    return abs(to_frac(tol)) / 2 + ulp(rt) + gamma * s / abs(df)


def stats(rng, runs):
    print(f"\nError statistic, {runs} random cases per tol: c*prod(x - r_i), 1..6 roots in [-4, 4],"
          " interval around one root, max_iter 255")
    print("  bound = tol/2 + 1 ulp + gamma_12 * sum|a_k||r|^k / |f'(r)| (sign of the rounded f can be"
          " wrong inside this radius)")
    for tol_mode in ["1e-3", "1e-6", "zero"]:
        counts, iters, same, skipped = {}, [], 0, 0
        errs = {}                                             # status -> [(ulp error, error / tol, error / bound)]
        for _ in range(runs):
            coefs, a, b, tol = rand_root_case(rng, tol_mode)
            root, st, it = bisect_bit(coefs, a, b, tol, 255)
            counts[st_name(st)] = counts.get(st_name(st), 0) + 1
            if st & ST_ERRORS:
                continue
            iroot, ist, iit = bisect_ideal(coefs, a, b, tol, 255)
            iters.append(it)
            same += (ist == st and iit == it)
            rt = true_root(coefs, a, b)
            bnd = root_bound(coefs, rt, tol) if rt is not None else None
            if bnd is None:
                skipped += 1                                  # no exact sign change / multiple root
                continue
            err = abs(to_frac(root) - rt)
            tv = to_frac(tol)
            errs.setdefault(st_name(st), []).append(
                (float(err / ulp(rt)), float(err / tv) if tv else None, float(err / bnd)))
        print(f"\n  tol = {tol_mode}: status {counts}")
        print(f"    iterations: min {min(iters)}, mean {sum(iters) / len(iters):.1f}, max {max(iters)};"
              f" same status and iterations as exact bisection: {same}/{len(iters)}")
        for name, e in sorted(errs.items()):
            u = sorted(x[0] for x in e)
            line = f"    {name:9s} {len(e):4d}: |root - true| max {u[-1]:.3g} ulp, median {u[len(u) // 2]:.3g} ulp"
            t = [x[1] for x in e if x[1] is not None]
            if t:
                line += f"; > tol/2: {sum(x > 0.5 for x in t)}"
            line += f"; / bound max {max(x[2] for x in e):.3g}, > bound: {sum(x[2] > 1 for x in e)}"
            print(line)
        if skipped:
            print(f"    {skipped} cases without an exact sign change of the rounded-coefficient polynomial skipped")


def worst_case_iters():
    """Iterations to tol = 0 for the widest intervals (exponent range)."""
    print("\nIteration count for wide intervals (tol 0, f(x) = x - r, max_iter 255):")
    for a, b, r in [(fp(0), fp(1), 1e-30), (fp(0), fp(1), 3e-38), (neg(F.MAXN), F.MAXN, 1e-30),
                    (fp(1), fp(2), 1.7)]:
        root, st, it = bisect_bit(poly(-r, 1), a, b, fp(0), 255)
        print(f"  [{to_float(a):.3g}, {to_float(b):.3g}], r = {r:g}: status {st_name(st)}, iters {it},"
              f" root {to_float(root):.9g}")


def latency(rng, runs):
    print(f"\nLatency (bisect_cycles, cycles from S_CHECK to S_DONE; + {LOAD_WORDS + 1} for start and"
          f" an uninterrupted load), {PASS} cycles per iteration:")
    for name, coefs, a, b, tol, mi in EXAMPLES[:8]:
        print(f"  {bisect_cycles(coefs, a, b, tol, mi):5d}  {name}")
    for tol_mode in ["1e-3", "1e-6", "zero"]:
        c = sorted(bisect_cycles(*rand_root_case(rng, tol_mode), 255) for _ in range(runs))
        print(f"  random roots, tol {tol_mode}: min {c[0]}, mean {sum(c) / len(c):.0f}, max {c[-1]}")


def main(argv):
    runs = int(argv[1]) if len(argv) > 1 else 2000
    run_examples()
    worst_case_iters()
    latency(random.Random(7), runs)
    stats(random.Random(2026), runs)


if __name__ == "__main__":
    main(sys.argv)
