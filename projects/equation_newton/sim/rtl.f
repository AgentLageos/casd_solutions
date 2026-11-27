// RTL of equation_newton, one file per line relative to sim/, leaves first, top last.
// Plain paths only (no +incdir, -v, ...): syn/design.tcl and the verilator Makefile read this file too.
// horner_poly6 and its building blocks from the library project ../horner_poly (referenced, not copied;
// the generated variant source/rtl/genout/horner_poly6 must exist: gen/generate in ../horner_poly)
../../horner_poly/source/rtl/dff_reg.v
../../horner_poly/source/rtl/pipeline_register.v
../../horner_poly/source/rtl/delay_line.v
../../horner_poly/source/rtl/valid_shift_register.v
../../horner_poly/source/rtl/mux2.v
../../horner_poly/source/rtl/or_reduce.v
../../horner_poly/source/rtl/adder.v
../../horner_poly/source/rtl/addsub.v
../../horner_poly/source/rtl/multiplier.v
../../horner_poly/source/rtl/cmp_lt.v
../../horner_poly/source/rtl/lzc.v
../../horner_poly/source/rtl/right_shifter_sticky.v
../../horner_poly/source/rtl/fp_unpack.v
../../horner_poly/source/rtl/fp_is_special.v
../../horner_poly/source/rtl/fp_round.v
../../horner_poly/source/rtl/fp_special_mux.v
../../horner_poly/source/rtl/fp_mul_sign_exp.v
../../horner_poly/source/rtl/fp_mul_normalize.v
../../horner_poly/source/rtl/fp_add_flags.v
../../horner_poly/source/rtl/fp_add_normalize.v
../../horner_poly/source/rtl/fp_mul.v
../../horner_poly/source/rtl/fp_add.v
../../horner_poly/source/rtl/genout/horner_poly6/horner_poly.v
// equation_newton
../source/rtl/dff_en_reg.v
../source/rtl/sticky_flag_register.v
../source/rtl/counter.v
../source/rtl/shift_register.v
../source/rtl/eq_const.v
../source/rtl/eq_cmp.v
../source/rtl/mux8.v
../source/rtl/coef_storage.v
../source/rtl/load_decoder.v
../source/rtl/deriv_write_decoder.v
../source/rtl/k_rom.v
../source/rtl/fp_negate.v
../source/rtl/fp_is_zero.v
../source/rtl/fp_div_sign_exp.v
../source/rtl/div_step.v
../source/rtl/status_decoder.v
../source/rtl/equation_newton_state_handler.v
../source/rtl/equation_newton_control_decoder.v
../source/rtl/equation_newton_exit_encoder.v
../source/rtl/equation_newton.v
