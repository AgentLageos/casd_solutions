setPinAssignMode -pinEditInBatch true
# one editPin per side, every bit of a bus listed on its own (in[0] in[1] ...)
# control and data inputs left, data outputs right, status outputs bottom
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise -side Left -layer MET3 -spreadType center -spacing 5 -fixedPin 1 -pin {clk rst start din[0] din[1] din[2] din[3] din[4] din[5] din[6] din[7]}
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise -side Right -layer MET3 -spreadType center -spacing 5 -fixedPin 1 -pin {dout[0] dout[1] dout[2] dout[3] dout[4] dout[5] dout[6] dout[7]}
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise -side Bottom -layer MET2 -spreadType center -spacing 5 -fixedPin 1 -pin {dout_valid done error}
setPinAssignMode -pinEditInBatch false
