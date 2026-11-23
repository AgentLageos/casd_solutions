#!/usr/bin/env python3
"""Reference model for horner_poly: y = f(x) = a_N*x^N + ... + a_1*x + a_0 in floating point.

Two models:
  horner_ideal  exact rational arithmetic (fractions.Fraction) on the input values,
                the specification without any rounding
  horner_bit    bit-accurate model of the planned hardware: Horner's method with a
                separate rounded fmul and fadd per step, in the same order as the
                pipeline stages

Hardware algorithm (bit-accurate model), degree N, coefficients a_0..a_N:
  invalid = x or any a_k is Inf/NaN   -> y = QNAN, invalid = 1, nothing else matters
  acc = a_N
  for k = N-1 .. 0:                   (Horner stage N-k)
      p   = fmul(acc, x)
      acc = fadd(p, a_k)
  y = acc, overflow = 1 if any fmul/fadd overflowed

Floating-point format FpFormat(E, M): 1 sign bit, E exponent bits (bias 2^(E-1)-1),
M stored mantissa bits; binary32 = FpFormat(8, 23) is the default.
Simplified IEEE 754 behavior of fmul/fadd, identical in the hardware:
  - rounding: round to nearest, ties to even, on the exact result
  - denormal inputs are read as zero of the same sign (flush to zero)
  - results below the smallest normal number after rounding are flushed to a zero
    with the sign of the exact result (internal underflow, no output flag)
  - results with a biased exponent >= 2^E - 1 after rounding become +-Inf (overflow)
  - Inf only occurs inside the pipeline after an overflow: Inf * finite != 0 = Inf,
    Inf + finite = Inf. Inf * 0 cannot happen (x = 0 makes every product 0, and then
    acc = a_k is finite). Inf/NaN inputs are flagged invalid
  - exact zero results: x + (-x) = +0, (+0) + (-0) = +0, (-0) + (-0) = -0,
    zero products have the sign sa ^ sb
  - all results are canonical encodings (zeros as +-0, NaN as QNAN)
"""

import math
import random
import struct
import sys
from fractions import Fraction

DEGREE = 6

OVF = 1      # flag bits returned by fmul/fadd
UNF = 2      # internal only, used for statistics


class FpFormat:
    def __init__(self, e=8, m=23):
        self.E, self.M = e, m
        self.W = 1 + e + m
        self.BIAS = (1 << (e - 1)) - 1
        self.EMAX = (1 << e) - 1                  # biased exponent of Inf/NaN
        self.INF = self.EMAX << m
        self.QNAN = self.INF | (1 << (m - 1))
        self.MAXN = ((self.EMAX - 1) << m) | ((1 << m) - 1)
        self.MINN = 1 << m                        # smallest normal number

    def __repr__(self):
        return f"FpFormat(E={self.E}, M={self.M})"


BINARY32 = FpFormat(8, 23)
FMT = BINARY32


def mask(w):
    return (1 << w) - 1


def to_hex(v, w):
    return f"{v & mask(w):0{(w + 3) // 4}x}"


# ------------------------------------------------------------------ encode / decode
def fields(bits, f=FMT):
    return bits >> (f.W - 1) & 1, bits >> f.M & f.EMAX, bits & mask(f.M)


def decode(bits, f=FMT):
    """('zero', s) | ('inf', s) | ('nan', s) | ('norm', s, sig, exp2), value = sig*2^exp2.

    Denormals decode as zero (flush to zero on input)."""
    s, e, m = fields(bits, f)
    if e == 0:
        return ("zero", s)
    if e == f.EMAX:
        return ("nan", s) if m else ("inf", s)
    return ("norm", s, (1 << f.M) | m, e - f.BIAS - f.M)


def pack(s, e, m, f=FMT):
    return s << (f.W - 1) | e << f.M | m


def round_pack(s, sig, exp2, f=FMT):
    """Round (-1)^s * sig * 2^exp2 (sig > 0, exact) to format f, RNE.

    Returns (bits, flags). Underflow and overflow are decided after rounding."""
    assert sig > 0
    n = sig.bit_length()
    if n > f.M + 1:
        sh = n - (f.M + 1)
        q, r = sig >> sh, sig & mask(sh)
        half = 1 << (sh - 1)
        if r > half or (r == half and q & 1):
            q += 1
        if q >> (f.M + 1):                        # rounding carried out: 1.11..1 -> 10.00..0
            q >>= 1
            sh += 1
    else:
        sh = n - (f.M + 1)                        # <= 0, exact left shift
        q = sig << -sh
    be = exp2 + sh + f.M + f.BIAS                 # biased exponent of q * 2^(exp2+sh)
    if be >= f.EMAX:
        return pack(s, f.EMAX, 0, f), OVF
    if be <= 0:
        return pack(s, 0, 0, f), UNF
    return pack(s, be, q & mask(f.M), f), 0


def to_fp(v, f=FMT):
    """Nearest format-f number to the real v (float or Fraction), RNE, same rules."""
    if isinstance(v, float) and math.isinf(v):
        return pack(int(v < 0), f.EMAX, 0, f)
    if isinstance(v, float) and math.isnan(v):
        return f.QNAN
    q = Fraction(v)
    if q == 0:
        return pack(int(math.copysign(1, v) < 0) if isinstance(v, float) else 0, 0, 0, f)
    s = int(q < 0)
    q = abs(q)
    # scale to an integer with enough bits for exact rounding plus a sticky bit
    k = f.M + 3 - (q.numerator.bit_length() - q.denominator.bit_length())
    num = q.numerator << k if k >= 0 else q.numerator
    den = q.denominator if k >= 0 else q.denominator << -k
    sig, rem = divmod(num, den)
    sig = sig << 1 | (rem != 0)                   # sticky bit keeps RNE exact
    return round_pack(s, sig, -k - 1, f)[0]


def to_frac(bits, f=FMT):
    """Exact value of an encoding (denormals with their true value), None for Inf/NaN."""
    s, e, m = fields(bits, f)
    if e == f.EMAX:
        return None
    if e == 0:
        v = Fraction(m) * Fraction(2) ** (1 - f.BIAS - f.M)
    else:
        v = Fraction((1 << f.M) | m) * Fraction(2) ** (e - f.BIAS - f.M)
    return -v if s else v


def to_float(bits, f=FMT):
    s, e, m = fields(bits, f)
    if e == f.EMAX:
        return math.nan if m else (-math.inf if s else math.inf)
    return float(to_frac(bits, f))


def is_special(bits, f=FMT):
    return fields(bits, f)[1] == f.EMAX


# ------------------------------------------------------------------ operators
def fmul(a, b, f=FMT):
    """a * b, returns (bits, flags)."""
    da, db = decode(a, f), decode(b, f)
    s = da[1] ^ db[1]
    if da[0] == "nan" or db[0] == "nan":
        return f.QNAN, 0
    if da[0] == "inf" or db[0] == "inf":
        if da[0] == "zero" or db[0] == "zero":
            return f.QNAN, 0                      # Inf * 0, unreachable in horner_bit
        return pack(s, f.EMAX, 0, f), 0
    if da[0] == "zero" or db[0] == "zero":
        return pack(s, 0, 0, f), 0
    return round_pack(s, da[2] * db[2], da[3] + db[3], f)


def fadd(a, b, f=FMT):
    """a + b, returns (bits, flags)."""
    da, db = decode(a, f), decode(b, f)
    if da[0] == "nan" or db[0] == "nan":
        return f.QNAN, 0
    if da[0] == "inf" or db[0] == "inf":
        if da[0] == db[0] == "inf" and da[1] != db[1]:
            return f.QNAN, 0                      # Inf - Inf, unreachable in horner_bit
        return pack(da[1] if da[0] == "inf" else db[1], f.EMAX, 0, f), 0
    if da[0] == "zero" and db[0] == "zero":
        return pack(da[1] & db[1], 0, 0, f), 0
    if da[0] == "zero":
        return pack(db[1], *fields(b, f)[1:], f), 0
    if db[0] == "zero":
        return pack(da[1], *fields(a, f)[1:], f), 0
    e = min(da[3], db[3])                         # exact sum on the common exponent
    v = ((-1) ** da[1] * (da[2] << (da[3] - e))
         + (-1) ** db[1] * (db[2] << (db[3] - e)))
    if v == 0:
        return pack(0, 0, 0, f), 0
    return round_pack(int(v < 0), abs(v), e, f)


# ------------------------------------------------------------------ models
def horner_bit(coefs, x, f=FMT, trace=None):
    """coefs = [a_0, ..., a_N] (encodings). Returns (y, overflow, invalid).

    trace: optional list, gets one (p, acc, flags) tuple per Horner stage."""
    if any(is_special(v, f) for v in [x] + list(coefs)):
        return f.QNAN, 0, 1
    acc, ovf = coefs[-1], 0
    for a in reversed(coefs[:-1]):
        p, fl1 = fmul(acc, x, f)
        acc, fl2 = fadd(p, a, f)
        ovf |= (fl1 | fl2) & OVF
        if trace is not None:
            trace.append((p, acc, fl1 | fl2))
    return acc, ovf, 0


def horner_ideal(coefs, x, f=FMT):
    """Exact value of f(x) as Fraction (true denormal values), None if invalid."""
    vals = [to_frac(v, f) for v in [x] + list(coefs)]
    if any(v is None for v in vals):
        return None
    xv, acc = vals[0], vals[-1]
    for a in reversed(vals[1:-1]):
        acc = acc * xv + a
    return acc


def ulp(v, f=FMT):
    """ulp of the format at the real value v (smallest normal ulp below MINN)."""
    if v == 0:
        return Fraction(2) ** (1 - f.BIAS - f.M)
    e = max(math.floor(math.log2(abs(v))), 1 - f.BIAS)
    while Fraction(2) ** e > abs(v) and e > 1 - f.BIAS:   # fix log2 rounding of floats
        e -= 1
    while Fraction(2) ** (e + 1) <= abs(v):
        e += 1
    return Fraction(2) ** (e - f.M)


def errors(coefs, x, f=FMT):
    """(ulp error, error / (u * sum|a_k||x|^k)) of horner_bit vs. horner_ideal,
    None if the result is special or flushed."""
    y, ovf, inv = horner_bit(coefs, x, f)
    ideal = horner_ideal(coefs, x, f)
    if ovf or inv or ideal is None:
        return None
    err = abs(to_frac(y, f) - ideal)
    xv = abs(to_frac(x, f))
    absum = sum(abs(to_frac(a, f)) * xv ** k for k, a in enumerate(coefs))
    u = Fraction(1, 1 << (f.M + 1))
    rel_cond = err / (u * absum) if absum else Fraction(0)
    return err / ulp(ideal, f), rel_cond


# ------------------------------------------------------------------ examples
def poly(*a, f=FMT):
    """Coefficient list a_0..a_N from floats, padded with zeros to DEGREE."""
    a = list(a) + [0.0] * (DEGREE + 1 - len(a))
    return [to_fp(v, f) for v in a]


F = math.factorial
EXAMPLES = [
    # name, coefficients a_0..a_6, x
    ("all ones at x=2 (=127)",       poly(1, 1, 1, 1, 1, 1, 1), to_fp(2.0)),
    ("x = 0 -> a_0",                 poly(0.75, 3, -2, 5, 7, -1, 4), to_fp(0.0)),
    ("alternating at x=-1 (=7)",     poly(1, -1, 1, -1, 1, -1, 1), to_fp(-1.0)),
    ("exp Taylor deg 6 at x=1",      poly(*[1 / F(k) for k in range(7)]), to_fp(1.0)),
    ("sin Taylor deg 5 at x=0.5",    poly(0, 1, 0, -1 / 6, 0, 1 / 120), to_fp(0.5)),
    ("cos Taylor deg 6 at x=pi/4",   poly(1, 0, -1 / 2, 0, 1 / 24, 0, -1 / 720), to_fp(math.pi / 4)),
    ("(x-1)^6 at x=1.001 (cancel.)", poly(1, -6, 15, -20, 15, -6, 1), to_fp(1.001)),
    ("exact cancellation -> +0",     poly(-6, 1, 1), to_fp(2.0)),
    ("RNE tie to even (1+2^-24)",    poly(2.0 ** -24, 1), to_fp(1.0)),
    ("RNE tie, round up",            poly(0, 1.5), to_fp(1 + 2.0 ** -23)),
    ("overflow -> +Inf",             poly(1, 0, 0, 0, 0, 0, 1e30), to_fp(1e2)),
    ("overflow, negative -> -Inf",   poly(1, 0, 0, 0, 0, 0, -1e30), to_fp(1e2)),
    ("underflow flushed -> 0",       poly(0, 0, 0, 0, 0, 0, 1e-30), to_fp(1e-5)),
    ("denormal x read as 0 -> a_0",  poly(0.5, 1, 1), 0x00000001),
    ("invalid: x = +Inf",            poly(1, 2, 3), BINARY32.INF),
    ("invalid: a_3 = NaN",           [to_fp(1.0)] * 3 + [BINARY32.QNAN] + [to_fp(1.0)] * 3, to_fp(1.0)),
]


def fmt_val(bits, f=FMT):
    return f"{to_hex(bits, f.W)} ({to_float(bits, f):.9g})"


def selftest(rng, n=20000):
    """binary32 only: fmul/fadd vs. the host FPU (double, then rounded to single;
    exact for +,* since 53 >= 2*24+2). Only normal operands and normal results."""
    f = BINARY32

    def f32(v):
        return struct.unpack("<I", struct.pack("<f", v))[0]

    bad = 0
    checked = 0
    for _ in range(n):
        a = pack(rng.getrandbits(1), rng.randint(1, 254), rng.getrandbits(23), f)
        b = pack(rng.getrandbits(1), rng.randint(max(1, fields(a)[1] - 30),
                                                 min(254, fields(a)[1] + 30)), rng.getrandbits(23), f)
        for op, host in ((fmul, lambda u, v: u * v), (fadd, lambda u, v: u + v)):
            r, fl = op(a, b, f)
            try:
                h = f32(host(to_float(a), to_float(b)))
            except OverflowError:
                continue
            he = fields(h)[1]
            if fl or he == 0 or he == f.EMAX:
                continue
            checked += 1
            if r != h:
                bad += 1
                if bad <= 5:
                    print(f"  selftest MISMATCH {op.__name__} {to_hex(a, 32)} {to_hex(b, 32)}: "
                          f"model {to_hex(r, 32)} host {to_hex(h, 32)}")
    return checked, bad


def rand_coefs(rng, lo, hi, f=FMT):
    return [to_fp(rng.uniform(lo, hi), f) for _ in range(DEGREE + 1)]


def rand_normal(rng, emin, emax, f=FMT):
    return pack(rng.getrandbits(1), rng.randint(emin, emax), rng.getrandbits(f.M), f)


def stats(name, vecs, f=FMT):
    ulps, conds, nov, ninv, nunf, nzero = [], [], 0, 0, 0, 0
    for coefs, x in vecs:
        tr = []
        y, ovf, inv = horner_bit(coefs, x, f, tr)
        nov += ovf
        ninv += inv
        nunf += any(fl & UNF for _, _, fl in tr)
        e = errors(coefs, x, f)
        if e is None:
            continue
        if any(fl & UNF for _, _, fl in tr):
            continue                              # flushed intermediates: error not meaningful
        if horner_ideal(coefs, x, f) == 0:
            nzero += 1
            continue
        ulps.append(e[0])
        conds.append(e[1])
    print(f"{name}: {len(vecs)} vectors, {len(ulps)} with a normal result")
    if ulps:
        print(f"  error in ulp of the exact result:  max {float(max(ulps)):.3f}  "
              f"mean {float(sum(ulps) / len(ulps)):.3f}")
        print(f"  error / (u * sum|a_k||x|^k):       max {float(max(conds)):.3f}  "
              f"(Horner bound 2N = {2 * DEGREE})")
    print(f"  overflow {nov}, invalid {ninv}, underflow flushed in some stage {nunf}, "
          f"exact result 0 {nzero}")


def main(argv):
    rng = random.Random(1)
    f = FMT
    print(f"horner_poly reference model, degree N = {DEGREE}, {f}, y = sum a_k x^k\n")
    for name, coefs, x in EXAMPLES:
        tr = []
        y, ovf, inv = horner_bit(coefs, x, f, tr)
        ideal = horner_ideal(coefs, x, f)
        print(f"{name}")
        print(f"  x     = {fmt_val(x)}")
        print("  a0..6 = " + " ".join(to_hex(a, f.W) for a in coefs))
        print(f"  y     = {fmt_val(y)}  overflow={ovf} invalid={inv}")
        flagged = [f"stage {k + 1}: " + "+".join(n for b, n in ((OVF, "ovf"), (UNF, "unf")) if fl & b)
                   for k, (_, _, fl) in enumerate(tr) if fl]
        if flagged:
            print("  flags = " + ", ".join(flagged))
        if ideal is not None:
            e = errors(coefs, x, f)
            if e is None:
                es = "-"
            elif any(fl & UNF for _, _, fl in tr):
                es = "- (flushed)"
            else:
                es = f"{float(e[0]):.3f} ulp, {float(e[1]):.3f} u*sum|a_k||x|^k"
            print(f"  ideal = {float(ideal):.12g}   error {es}")
        print()

    checked, bad = selftest(rng)
    print(f"selftest fmul/fadd vs. host FPU (binary32, normal results): {checked} ops, "
          f"{bad} mismatches\n")

    runs = int(argv[1]) if len(argv) > 1 else 5000
    stats("function approximation (a_k, x uniform in [-1, 1])",
          [(rand_coefs(rng, -1, 1), to_fp(rng.uniform(-1, 1))) for _ in range(runs)])
    stats("wide range (a_k, x random normals, exponent 2^-70..2^70)",
          [([rand_normal(rng, f.BIAS - 70, f.BIAS + 70) for _ in range(DEGREE + 1)],
            rand_normal(rng, f.BIAS - 70, f.BIAS + 70)) for _ in range(runs)])
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
