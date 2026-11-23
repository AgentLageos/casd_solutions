// RTL of horner_poly, one file per line relative to sim/, leaves first, top last.
// Plain paths only (no +incdir, -v, ...): syn/design.tcl and the verilator Makefile read this file too.
// The top in genout/ is written by gen/generate.
../source/rtl/dff_reg.v
../source/rtl/pipeline_register.v
../source/rtl/delay_line.v
../source/rtl/valid_shift_register.v
../source/rtl/mux2.v
../source/rtl/or_reduce.v
../source/rtl/adder.v
../source/rtl/addsub.v
../source/rtl/multiplier.v
../source/rtl/cmp_lt.v
../source/rtl/lzc.v
../source/rtl/right_shifter_sticky.v
../source/rtl/fp_unpack.v
../source/rtl/fp_is_special.v
../source/rtl/fp_round.v
../source/rtl/fp_special_mux.v
../source/rtl/fp_mul_sign_exp.v
../source/rtl/fp_mul_normalize.v
../source/rtl/fp_add_flags.v
../source/rtl/fp_add_normalize.v
../source/rtl/fp_mul.v
../source/rtl/fp_add.v
../source/rtl/genout/horner_poly.v
