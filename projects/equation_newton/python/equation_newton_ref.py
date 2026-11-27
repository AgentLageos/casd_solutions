#!/usr/bin/env python3
"""Reference model for equation_newton: a root of f(x) = a6*x^6 + ... + a1*x + a0 by
Newton's method, x_{k+1} = x_k - f(x_k) / f'(x_k), from a start value x0.

Two models:
  newton_ideal  Newton's method on the exact values of the inputs with exact f, f' and
                division, the specification without float rounding (to keep the numbers
                small, x is rounded to IDEAL_BITS = 200 significant bits per iteration,
                ~2^-176 relative to binary32: invisible at binary32 precision)
  newton_bit    bit-accurate model of the planned hardware: f(x) and f'(x) by horner_bit of
                the horner_poly reference model (the RTL instantiates horner_poly6 once and
                uses it alternately with the coefficients of f and of f'), derivative
                coefficients k*a_k by the same rounded fmul, f/f' by a correctly rounded
                division (fdiv), x - q by the same rounded fadd

Inputs (binary32 encodings, loaded in this order over the serial interface):
  a0..a6     coefficients
  x0         start value
  tol        stop when the Newton step |q| = |f(x)/f'(x)| <= |tol|
  bound      error DIVERGED when an iterate |x| > |bound|
  max_iter   unsigned integer in the low MAX_ITER_BITS bits of its word: the number of
             Newton updates allowed

Hardware algorithm (newton_bit):
  invalid = a0..a6, x0, tol or bound is Inf/NaN           -> error INVALID
  d_{k-1} = fmul(k, a_k), k = 1..6, d_6 = 0                (coefficients of f', computed once;
                                     exact for k = 1, 2, 4 unless they overflow, rounded for
                                     3, 5, 6) any overflow -> error OVERFLOW
  x = x0, xp = x0, it = 0          (xp = previous iterate x_{k-1}; x0 at the start, so the
                                     first pass checks xn == x twice)
  loop:
    |x| > |bound|            -> error DIVERGED  (unsigned compare of the 31 magnitude bits)
    fx  = f(x):  overflow    -> error OVERFLOW
                 fx = +-0    -> root x, EXACT
    it == max_iter           -> root x, MAXITER (fx was evaluated so an exact root at the
                                last iterate is still reported as EXACT)
    dfx = f'(x): overflow    -> error OVERFLOW
                 dfx = +-0   -> error DERIVZERO (horizontal tangent)
    q   = fdiv(fx, dfx): overflow -> error OVERFLOW (an underflow flushes q to +-0)
    xn  = fadd(x, -q):  overflow  -> error OVERFLOW
    it  = it + 1
    |q| <= |tol|             -> root xn, CONVERGED (unsigned magnitude compare as above)
    xn == x or xn == xp      -> root xn, STALLED (bitwise compares, only reachable with
                                |q| > |tol|, e.g. tol = 0): xn == x: the step rounds away, x
                                can't change any more; xn == xp: 2-cycle x_{k+1} == x_{k-1},
                                Newton oscillates between two floats (usually neighbours
                                around the root; an exact 2-cycle far from a root, like
                                x^3 - 2x + 2 from 0, also ends here: STALLED means "no more
                                progress", not "root found")
    xp = x, x = xn
  On an error the root output is QNAN. iters = number of Newton updates (it).
  The step criterion uses |q| instead of the rounded difference |xn - x|: it is free (q is
  computed anyway), the two differ only by the rounding of x - q.
  With tol = 0 the loop ends by EXACT, STALLED or MAXITER; longer cycles (3 and more
  floats, chaotic orbits) end by MAXITER.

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
from horner_poly_ref import (BINARY32 as F, OVF, decode, fadd, fields, fmul,  # noqa: E402
                             horner_bit, is_special, mask, pack, round_pack, to_float,
                             to_fp, to_frac, to_hex, ulp)

DEGREE = 6
W = F.W
MAX_ITER_BITS = 8
LOAD_WORDS = DEGREE + 5                           # a0..a6, x0, tol, bound, max_iter

ST_CONVERGED = 1 << 0
ST_EXACT = 1 << 1
ST_MAXITER = 1 << 2
ST_STALLED = 1 << 3
ST_DERIVZERO = 1 << 4
ST_DIVERGED = 1 << 5
ST_INVALID = 1 << 6
ST_OVERFLOW = 1 << 7
ST_BITS = 8
ST_NAMES = ["converged", "exact", "maxiter", "stalled", "derivzero", "diverged", "invalid",
            "overflow"]
ST_ERRORS = ST_DERIVZERO | ST_DIVERGED | ST_INVALID | ST_OVERFLOW


def st_name(st):
    return "|".join(n for i, n in enumerate(ST_NAMES) if st >> i & 1) or "-"


# ------------------------------------------------------------------ operators
def sign(bits):
    return bits >> (W - 1) & 1


def is_zero(bits):
    return fields(bits)[1] == 0                   # +-0 (denormals are read as zero)


def neg(bits):
    return bits ^ (1 << (W - 1))


def mag(bits):
    return bits & mask(W - 1)


def fdiv(a, b, f=F):
    """a / b, correctly rounded (RNE on the exact quotient), returns (bits, flags).

    Same rules as fmul/fadd of horner_poly: denormal inputs read as zero, results below
    the smallest normal flushed to zero, overflow -> +-Inf with OVF. In equation_newton both
    operands are always finite and non-zero (f(x) = 0 and f'(x) = 0 leave the loop before
    the division); the special cases are modeled for completeness.
    Hardware: restoring division of the significands, one quotient bit per cycle, M+2 bits
    (incl. guard) plus a sticky bit from the remainder: that is exactly the information RNE
    needs, so the result equals this model."""
    da, db = decode(a, f), decode(b, f)
    s = da[1] ^ db[1]
    if da[0] == "nan" or db[0] == "nan" or (da[0] == db[0] and da[0] in ("zero", "inf")):
        return f.QNAN, 0
    if da[0] == "inf" or db[0] == "zero":
        return pack(s, f.EMAX, 0, f), 0
    if da[0] == "zero" or db[0] == "inf":
        return pack(s, 0, 0, f), 0
    k = f.M + 3                                   # quotient sig_a * 2^k / sig_b has >= M+3 bits
    q, r = divmod(da[2] << k, db[2])
    return round_pack(s, q << 1 | (r != 0), da[3] - db[3] - k - 1, f)


K_FP = [to_fp(float(k)) for k in range(DEGREE + 1)]   # constants 0.0, 1.0, ..., 6.0


def deriv_coefs(coefs):
    """(d, overflow): d = [fmul(1, a1), fmul(2, a2), ..., fmul(6, a6), +0] (coefficients of f')."""
    d, ovf = [], 0
    for k in range(1, DEGREE + 1):
        p, fl = fmul(K_FP[k], coefs[k])
        d.append(p)
        ovf |= fl & OVF
    return d + [to_fp(0.0)], ovf


# ------------------------------------------------------------------ models
def newton_bit(coefs, x0, tol, bound, max_iter, trace=None):
    """coefs = [a0..a6] (encodings). Returns (root, status, iters).

    trace: optional list, gets one (x, fx, dfx, q, xn) tuple per loop pass (entries None
    where the pass ended before computing them)."""
    max_iter &= mask(MAX_ITER_BITS)
    if any(is_special(v) for v in list(coefs) + [x0, tol, bound]):
        return F.QNAN, ST_INVALID, 0
    dcoefs, ovf = deriv_coefs(coefs)
    if ovf:
        return F.QNAN, ST_OVERFLOW, 0
    x, xp, it = x0, x0, 0

    def tr(*v):
        if trace is not None:
            trace.append(tuple(v) + (None,) * (5 - len(v)))

    while True:
        if mag(x) > mag(bound):
            tr(x)
            return F.QNAN, ST_DIVERGED, it
        fx, ovf, _ = horner_bit(coefs, x)
        if ovf:
            tr(x, fx)
            return F.QNAN, ST_OVERFLOW, it
        if is_zero(fx):
            tr(x, fx)
            return x, ST_EXACT, it
        if it == max_iter:
            tr(x, fx)
            return x, ST_MAXITER, it
        dfx, ovf, _ = horner_bit(dcoefs, x)
        if ovf:
            tr(x, fx, dfx)
            return F.QNAN, ST_OVERFLOW, it
        if is_zero(dfx):
            tr(x, fx, dfx)
            return F.QNAN, ST_DERIVZERO, it
        q, fl = fdiv(fx, dfx)
        if fl & OVF:
            tr(x, fx, dfx, q)
            return F.QNAN, ST_OVERFLOW, it
        xn, fl = fadd(x, neg(q))
        tr(x, fx, dfx, q, xn)
        if fl & OVF:
            return F.QNAN, ST_OVERFLOW, it
        it += 1
        if mag(q) <= mag(tol):
            return xn, ST_CONVERGED, it
        if xn == x or xn == xp:
            return xn, ST_STALLED, it
        xp, x = x, xn


# FSM schedule of doc/design.md (cycle 0 = S_CHECK, the cycle after the last load word):
#   S_CHECK 0 | invalid: S_RESULT 1, S_DONE 2
#   S_DERIV 1..9 (k*a_k on the pipelined fp_mul), S_DER_CHECK 10 | overflow: C = 12
#   pass k starts at T = 11 + PASS*k:
#     S_BOUND_CHECK T                                   | diverged: C = T + 2
#     S_F_ISSUE T+1, S_F_WAIT T+2..T+1+L, S_F_CHECK T+2+L | f overflow / exact / maxiter: C = T+4+L
#     S_DF_ISSUE T+3+L, S_DF_WAIT .., S_DF_CHECK T+4+2L | f' overflow / derivzero: C = T+6+2L
#     S_DIV_INIT T+5+2L, S_DIV_STEP (DIV_STEPS cycles), S_DIV_ROUND, S_DIV_CHECK T+7+2L+DIV_STEPS
#                                                       | q overflow: C = T+9+2L+DIV_STEPS
#     S_SUB_SUM, S_SUB_ROUND, S_SUB_CHECK T+10+2L+DIV_STEPS | x - q overflow: C = T+12+2L+DIV_STEPS
#     S_UPDATE, S_STEP_CHECK T+12+2L+DIV_STEPS          | converged / stalled: C = T+14+2L+DIV_STEPS
#   a result state S_RESULT and S_DONE follow every exit
HORNER_LAT = 30                                   # horner_poly6 LATENCY
DIV_STEPS = F.M + 2                               # quotient bits: 24 significand + guard
PASS = 13 + 2 * HORNER_LAT + DIV_STEPS            # cycles per full iteration (98)
START = 11                                        # S_CHECK + 9 x S_DERIV + S_DER_CHECK


def newton_cycles(coefs, x0, tol, bound, max_iter):
    """Cycles from S_CHECK (0) to S_DONE (inclusive index) of the FSM in doc/design.md."""
    t = []
    root, st, it = newton_bit(coefs, x0, tol, bound, max_iter, trace=t)
    if st == ST_INVALID:
        return 2
    if not t:                                     # k*a_k overflow, before the loop
        return START + 1
    T = START + PASS * (len(t) - 1)
    L, D = HORNER_LAT, DIV_STEPS
    n = sum(v is not None for v in t[-1])         # how far the last pass got
    if st in (ST_CONVERGED, ST_STALLED):
        return T + 14 + 2 * L + D
    return {1: T + 2,                             # diverged at S_BOUND_CHECK
            2: T + 4 + L,                         # S_F_CHECK
            3: T + 6 + 2 * L,                     # S_DF_CHECK
            4: T + 9 + 2 * L + D,                 # S_DIV_CHECK
            5: T + 12 + 2 * L + D}[n]             # S_SUB_CHECK


IDEAL_BITS = 200


def rnd(v, p=IDEAL_BITS):
    """Fraction v rounded (to nearest) to p significant bits."""
    if v == 0:
        return v
    e = v.numerator.bit_length() - v.denominator.bit_length() - p
    sc = Fraction(2) ** -e
    return Fraction(round(v * sc)) / sc


def poly_exact(cv, x):
    """Exact f(x), cv = coefficient values (Fraction) a0..aN."""
    acc = cv[-1]
    for c in reversed(cv[:-1]):
        acc = acc * x + c
    return acc


def dpoly(cv):
    return [k * c for k, c in enumerate(cv)][1:]


def newton_ideal(coefs, x0, tol, bound, max_iter):
    """Newton's method on the exact input values, same stop criteria (no overflow, no
    stall). Returns (root as Fraction, status, iters); root None on an error."""
    max_iter &= mask(MAX_ITER_BITS)
    if any(is_special(v) for v in list(coefs) + [x0, tol, bound]):
        return None, ST_INVALID, 0
    cv = [to_frac(c) for c in coefs]
    dv = dpoly(cv)
    x, tv, bv = to_frac(x0), abs(to_frac(tol)), abs(to_frac(bound))
    it = 0
    while True:
        if abs(x) > bv:
            return None, ST_DIVERGED, it
        fx = poly_exact(cv, x)
        if fx == 0:
            return x, ST_EXACT, it
        if it == max_iter:
            return x, ST_MAXITER, it
        dfx = poly_exact(dv, x)
        if dfx == 0:
            return None, ST_DERIVZERO, it
        q = fx / dfx
        x = rnd(x - q)
        it += 1
        if abs(q) <= tv:
            return x, ST_CONVERGED, it


def true_root_near(coefs, x, iters=400):
    """The root of the polynomial with the (rounded) coefficient encodings that Newton's
    method reaches from x in high precision; None if it doesn't settle."""
    cv = [to_frac(c) for c in coefs]
    dv = dpoly(cv)
    x = to_frac(x)
    for _ in range(iters):
        fx = poly_exact(cv, x)
        if fx == 0:
            return x
        dfx = poly_exact(dv, x)
        if dfx == 0:
            return None
        q = fx / dfx
        x = rnd(x - q)
        if abs(q) <= abs(x) * Fraction(1, 1 << 150) or abs(q) < Fraction(1, 1 << 300):
            return x
    return None


# ------------------------------------------------------------------ examples
def poly(*a):
    """Coefficient encodings a0..a6 from floats, padded with zeros."""
    v = [to_fp(float(x)) for x in a]
    return v + [to_fp(0.0)] * (DEGREE + 1 - len(v))


def fp(v):
    return to_fp(float(v))


BIG = F.MAXN                                      # bound "no limit" (largest finite float)

# (name, coefs a0..a6, x0, tol, bound, max_iter)
EXAMPLES = [
    ("x^2 - 2 from 1, tol 1e-6 (sqrt 2)",                poly(-2, 0, 1), fp(1), fp(1e-6), BIG, 255),
    ("x^2 - 2 from 1, tol 0 (to the last bit)",          poly(-2, 0, 1), fp(1), fp(0), BIG, 255),
    ("x^3 - x - 2 from 1.5, tol 1e-6",                   poly(-2, -1, 0, 1), fp(1.5), fp(1e-6), BIG, 255),
    ("x^3 - x - 2 from -3 (far start), tol 1e-6",        poly(-2, -1, 0, 1), fp(-3), fp(1e-6), BIG, 255),
    ("(x-1)(x-2)(x-3) from 10, tol 1e-5",                poly(-6, 11, -6, 1), fp(10), fp(1e-5), BIG, 255),
    ("x^6 - 1 from 2, tol 0",                            poly(-1, 0, 0, 0, 0, 0, 1), fp(2), fp(0), BIG, 255),
    ("T6(x) from 0.95 (root cos(pi/12)), tol 0",         poly(-1, 0, 18, 0, -48, 0, 32), fp(0.95), fp(0), BIG, 255),
    ("Taylor-6 of e^x minus 2 from 1 (ln 2), tol 1e-7",  poly(-1, 1, 1/2, 1/6, 1/24, 1/120, 1/720), fp(1), fp(1e-7), BIG, 255),
    ("(x-1)^2 from 2 (double root, linear), tol 1e-6",   poly(1, -2, 1), fp(2), fp(1e-6), BIG, 255),
    ("(x-1)^3 from 3 (triple root), tol 0",              poly(-1, 3, -3, 1), fp(3), fp(0), BIG, 255),
    ("x^2 - 4 from 2: f(x0) = 0",                        poly(-4, 0, 1), fp(2), fp(0), BIG, 255),
    ("x - 1e-30 from 1: x1 rounds to 0, then exact",     poly(-1e-30, 1), fp(1), fp(0), BIG, 255),
    ("x^2 - 2, tol 10 > first step",                     poly(-2, 0, 1), fp(1), fp(10), BIG, 255),
    ("x^2 - 2, max_iter 0",                              poly(-2, 0, 1), fp(1), fp(0), BIG, 0),
    ("x^2 - 2, max_iter 3",                              poly(-2, 0, 1), fp(1), fp(0), BIG, 3),
    ("x^3 - 2x + 2 from 0: 2-cycle 0, 1, 0 (no root)",   poly(2, -2, 0, 1), fp(0), fp(1e-6), BIG, 20),
    ("x^2 - 2 from 0: f'(0) = 0",                        poly(-2, 0, 1), fp(0), fp(1e-6), BIG, 255),
    ("x^2 - 2 from 1e-3, bound 100: x1 = 1000",          poly(-2, 0, 1), fp(1e-3), fp(1e-6), fp(100), 255),
    ("x^2 - 2 from 1, bound 0.5: x0 outside",            poly(-2, 0, 1), fp(1), fp(1e-6), fp(0.5), 255),
    ("x^2 + 1 from 0.5 (no real root), bound 1e3",       poly(1, 0, 1), fp(0.5), fp(1e-6), fp(1e3), 255),
    ("x^2 - 2 with x0 = NaN",                            poly(-2, 0, 1), F.QNAN, fp(0), BIG, 255),
    ("x^2 - 2 with bound = +Inf",                        poly(-2, 0, 1), fp(1), fp(0), F.INF, 255),
    ("x^6 from 1e10: f(x0) overflows",                   poly(0, 0, 0, 0, 0, 0, 1), fp(1e10), fp(0), BIG, 255),
    ("a6 = 3e38: 6*a6 overflows",                        poly(-1, 0, 0, 0, 0, 0, 3e38), fp(0.5), fp(0), BIG, 255),
    ("x^2 + 1e30 from 1e-30: f/f' overflows",            poly(1e30, 0, 1), fp(1e-30), fp(0), BIG, 255),
]


def fmt_val(bits):
    return f"{to_hex(bits, W)} ({to_float(bits):.9g})"


def fmt_frac(v):
    return "-" if v is None else f"{float(v):.9g}"


def run_examples():
    print("Examples: hardware model (newton_bit) vs. exact Newton (newton_ideal) and true root")
    for name, coefs, x0, tol, bound, mi in EXAMPLES:
        root, st, it = newton_bit(coefs, x0, tol, bound, mi)
        iroot, ist, iit = newton_ideal(coefs, x0, tol, bound, mi)
        print(f"\n{name}")
        print(f"  x0 = {fmt_val(x0)}  tol = {fmt_val(tol)}  bound = {fmt_val(bound)}  max_iter = {mi}")
        print(f"  bit:   root = {fmt_val(root)}  status = {st_name(st)}  iters = {it}")
        print(f"  ideal: root = {fmt_frac(iroot)}  status = {st_name(ist)}  iters = {iit}")
        if not (st & ST_ERRORS):
            rt = true_root_near(coefs, root)
            if rt is not None:
                err = abs(to_frac(root) - rt)
                print(f"  true root = {fmt_frac(rt)}  |root - true| = {float(err):.3g}"
                      f" = {float(err / ulp(rt)):.3g} ulp")


def trace_example(idx):
    name, coefs, x0, tol, bound, mi = EXAMPLES[idx]
    t = []
    newton_bit(coefs, x0, tol, bound, mi, trace=t)
    d, _ = deriv_coefs(coefs)
    print(f"\nTrace of '{name}': f' coefficients {[to_float(c) for c in d]}")
    for k, (x, fx, dfx, q, xn) in enumerate(t):
        cols = [f"x={to_float(x):.9g}"] + [f"{n}={to_float(v):.9g}" for n, v in
                                           [("f", fx), ("f'", dfx), ("q", q), ("xn", xn)] if v is not None]
        print(f"  pass {k}: " + "  ".join(cols))


# ------------------------------------------------------------------ statistics
def rand_root_case(rng, tol_mode, dist=0.3):
    """Polynomial c*prod(x - r_i) with 1..6 roots in [-4, 4] (distinct by >= 0.2), start
    value near one root: x0 = r + dist * (gap to the next root) * U(-1, 1)."""
    n = rng.randint(1, DEGREE)
    while True:
        roots = sorted(Fraction(rng.uniform(-4, 4)) for _ in range(n))
        if all(b - a >= Fraction(1, 5) for a, b in zip(roots, roots[1:])):
            break
    c = Fraction(rng.choice([-1, 1]) * rng.uniform(0.5, 2))
    cv = [c]
    for r in roots:                               # multiply by (x - r)
        cv = [-r * cv[0]] + [cv[i - 1] - r * cv[i] for i in range(1, len(cv))] + [cv[-1]]
    coefs = [to_fp(v) for v in cv] + [to_fp(0.0)] * (DEGREE + 1 - len(cv))
    k = rng.randrange(n)
    gaps = [roots[k] - roots[k - 1] if k > 0 else 2, roots[k + 1] - roots[k] if k + 1 < n else 2]
    x0 = to_fp(roots[k] + Fraction(rng.uniform(-1, 1)) * dist * min(gaps))
    tol = {"zero": to_fp(0.0), "1e-6": to_fp(1e-6), "1e-3": to_fp(1e-3)}[tol_mode]
    return coefs, x0, tol, BIG


def root_bound(coefs, rt):
    """Error bound of a binary32 Newton fixed point around the true root rt: 1 ulp (rounding
    of x - q, a final step of up to 1/2 ulp) + the radius in which the rounded Horner
    evaluation of f can be zero or have the wrong sign, gamma_2N * sum|a_k||r|^k / |f'(r)|
    (first-order, gamma_2N = 2N*u / (1 - 2N*u), u = 2^-24). The rounding of f' and of the
    division only changes the convergence speed, not the fixed point. None for a multiple
    root (f'(r) = 0)."""
    cv = [to_frac(c) for c in coefs]
    df = poly_exact(dpoly(cv), rt)
    if df == 0:
        return None
    u = Fraction(1, 1 << 24)
    gamma = 2 * DEGREE * u / (1 - 2 * DEGREE * u)
    s = sum(abs(c) * abs(rt) ** k for k, c in enumerate(cv))
    return ulp(rt) + gamma * s / abs(df)


def stats(rng, runs):
    print(f"\nError statistic, {runs} random cases per tol: c*prod(x - r_i), 1..6 roots in [-4, 4],"
          " x0 within 30 % of the gap around one root, max_iter 255")
    print("  bound = 1 ulp + gamma_12 * sum|a_k||r|^k / |f'(r)| (rounded f can be 0 or have the wrong"
          " sign inside this radius); converged: + tol")
    for tol_mode in ["1e-3", "1e-6", "zero"]:
        counts, iters, same, skipped = {}, [], 0, 0
        errs = {}                                 # status -> [(ulp error, error / bound)]
        for _ in range(runs):
            coefs, x0, tol, bound = rand_root_case(rng, tol_mode)
            root, st, it = newton_bit(coefs, x0, tol, bound, 255)
            counts[st_name(st)] = counts.get(st_name(st), 0) + 1
            if st & ST_ERRORS:
                continue
            iroot, ist, iit = newton_ideal(coefs, x0, tol, bound, 255)
            iters.append(it)
            same += (ist == st and iit == it)
            rt = true_root_near(coefs, root)
            bnd = root_bound(coefs, rt) if rt is not None else None
            if bnd is None:
                skipped += 1
                continue
            if st == ST_CONVERGED:
                bnd += abs(to_frac(tol))
            err = abs(to_frac(root) - rt)
            errs.setdefault(st_name(st), []).append((float(err / ulp(rt)), float(err / bnd)))
        print(f"\n  tol = {tol_mode}: status {counts}")
        print(f"    iterations: min {min(iters)}, mean {sum(iters) / len(iters):.2f}, max {max(iters)};"
              f" same status and iterations as exact Newton: {same}/{len(iters)}")
        for name, e in sorted(errs.items()):
            u = sorted(x[0] for x in e)
            print(f"    {name:9s} {len(e):4d}: |root - true| max {u[-1]:.3g} ulp, median {u[len(u) // 2]:.3g} ulp,"
                  f" mean {sum(u) / len(u):.3g} ulp; / bound max {max(x[1] for x in e):.3g},"
                  f" > bound: {sum(x[1] > 1 for x in e)}")
        if skipped:
            print(f"    {skipped} cases without a simple root nearby skipped")


def far_start(rng, runs):
    """Robustness: start values anywhere in [-8, 8] (basins of other roots, flat regions)."""
    print(f"\nFar start values, {runs} cases: same polynomials, x0 uniform in [-8, 8], tol 1e-6,"
          " bound 1e6, max_iter 255")
    counts, iters = {}, []
    for _ in range(runs):
        coefs, _, tol, _ = rand_root_case(rng, "1e-6")
        x0 = to_fp(rng.uniform(-8, 8))
        root, st, it = newton_bit(coefs, x0, tol, fp(1e6), 255)
        counts[st_name(st)] = counts.get(st_name(st), 0) + 1
        if not st & ST_ERRORS:
            iters.append(it)
    print(f"  status {counts}")
    print(f"  iterations: min {min(iters)}, mean {sum(iters) / len(iters):.2f}, max {max(iters)}")


def latency(rng, runs):
    print(f"\nLatency (newton_cycles, cycles from S_CHECK to S_DONE; + {LOAD_WORDS + 1} for start and"
          f" an uninterrupted load), {PASS} cycles per iteration:")
    for name, coefs, x0, tol, bound, mi in EXAMPLES[:8]:
        print(f"  {newton_cycles(coefs, x0, tol, bound, mi):6d}  {name}")
    for tol_mode in ["1e-3", "1e-6", "zero"]:
        c = sorted(newton_cycles(*rand_root_case(rng, tol_mode), 255) for _ in range(runs))
        print(f"  random roots, tol {tol_mode}: min {c[0]}, mean {sum(c) / len(c):.0f}, max {c[-1]}")
    print(f"  upper bound (255 iterations, then the last pass to S_F_CHECK): "
          f"{START + PASS * 255 + 4 + HORNER_LAT}")


def main(argv):
    runs = int(argv[1]) if len(argv) > 1 else 1000
    run_examples()
    trace_example(0)
    trace_example(15)
    latency(random.Random(11), runs // 4)
    stats(random.Random(2026), runs)
    far_start(random.Random(7), runs)


if __name__ == "__main__":
    main(sys.argv)
