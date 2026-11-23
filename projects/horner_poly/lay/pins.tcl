setPinAssignMode -pinEditInBatch true
# one editPin per side, every bit of a bus listed on its own (in[0] in[1] ...)
# control and data inputs left, data outputs right, status outputs bottom
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise -side Left -layer MET3 -spreadType center -spacing 5 -fixedPin 1 -pin {clk rst __INPUT_PINS__}
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise -side Right -layer MET3 -spreadType center -spacing 5 -fixedPin 1 -pin {__OUTPUT_PINS__}
editPin -fixOverlap 1 -unit MICRON -spreadDirection clockwise -side Bottom -layer MET2 -spreadType center -spacing 5 -fixedPin 1 -pin {__STATUS_PINS__}
setPinAssignMode -pinEditInBatch false
