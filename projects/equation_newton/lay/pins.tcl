setPinAssignMode -pinEditInBatch true
# one editPin per side, every bit of a bus listed on its own (in[0] in[1] ...)
# control and data inputs left (clk rst start din_valid din[31:0], 36 pins), data output right
# (root[31:0], 32 pins), status outputs bottom (status[7:0] iters[7:0] done busy, 18 pins)
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise -side Left -layer MET3 -spreadType center -spacing 5 -fixedPin 1 -pin {clk rst start din_valid din[0] din[1] din[2] din[3] din[4] din[5] din[6] din[7] din[8] din[9] din[10] din[11] din[12] din[13] din[14] din[15] din[16] din[17] din[18] din[19] din[20] din[21] din[22] din[23] din[24] din[25] din[26] din[27] din[28] din[29] din[30] din[31]}
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise -side Right -layer MET3 -spreadType center -spacing 5 -fixedPin 1 -pin {root[0] root[1] root[2] root[3] root[4] root[5] root[6] root[7] root[8] root[9] root[10] root[11] root[12] root[13] root[14] root[15] root[16] root[17] root[18] root[19] root[20] root[21] root[22] root[23] root[24] root[25] root[26] root[27] root[28] root[29] root[30] root[31]}
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise -side Bottom -layer MET2 -spreadType center -spacing 5 -fixedPin 1 -pin {status[0] status[1] status[2] status[3] status[4] status[5] status[6] status[7] iters[0] iters[1] iters[2] iters[3] iters[4] iters[5] iters[6] iters[7] done busy}
setPinAssignMode -pinEditInBatch false
