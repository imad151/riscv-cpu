module shifter
(
	input [15:0]    data_i,
	input [4:0]     rl_shift_amt_i,
	input           lui_i,

	output [15:0]   data_o
);

// -----------------------------------------------------------------------
// 4-stage cascaded barrel shifter.
//
// rl_shift_amt_i is a 5-bit TWO'S COMPLEMENT signed integer:
//   bit[4] = sign:  0 = shift LEFT,  1 = shift RIGHT
//   bits[3:0] = encoded magnitude in 2's complement form
//
// For LEFT shifts  (bit[4]=0): stage select bits = amt[3:0] directly.
//   e.g. 5'b00101 = +5  -> shift left  by 5  (stages for 4 and 1 activate)
//
// For RIGHT shifts (bit[4]=1): stage select bits = 2's-complement negation
//   of amt[3:0], computed via carry-chain XOR (no +/- operators used).
//   e.g. 5'b11111 = -1  -> neg(1111)=0001 -> shift right by 1
//   e.g. 5'b10001 = -15 -> neg(0001)=1111 -> shift right by 15
//   Special case: 5'b10000 = -16 -> lower 4 bits are 0000, negation overflows
//   4 bits, so the output is forced to 16'h0000 (shift right >= 16 = zero).
//
// lui_i: overrides everything. Places data_i[7:0] into the upper byte and
//   zero-fills the lower byte. Used by the LUI instruction.
//   (no +/- operators used anywhere in this module per project constraint)
//
// Stage structure (both paths computed in parallel):
//   Stage 0: optionally shift by 8 bits
//   Stage 1: optionally shift by 4 bits
//   Stage 2: optionally shift by 2 bits
//   Stage 3: optionally shift by 1 bit
//   Stage 4: direction MUX - selects left or right path output
//
// Each stage has a left path (lpath) and right path (rpath), both 16 bits.
// The stage_N wires pack {rpath_N, lpath_N[upper_bits]} to match the
// skeleton wire dimensions. Only stage_4 (16 bits) feeds the output.
// -----------------------------------------------------------------------

// Raw shift amount bits
wire a0, a1, a2, a3;
assign a0 = rl_shift_amt_i[0];
assign a1 = rl_shift_amt_i[1];
assign a2 = rl_shift_amt_i[2];
assign a3 = rl_shift_amt_i[3];

// 2's complement negation of amt[3:0] for the right-shift path select signals.
// Derived using carry-chain XOR: ~a[3:0] + 1 without any + operator.
//   neg[0] = a[0]                              (LSB is invariant under negation)
//   neg[1] = ~a[1] ^ ~a[0]
//   neg[2] = ~a[2] ^ (~a[1] & ~a[0])
//   neg[3] = ~a[3] ^ (~a[2] & ~a[1] & ~a[0])
wire neg0, neg1, neg2, neg3;
assign neg0 =  a0;
assign neg1 = (~a1) ^ (~a0);
assign neg2 = (~a2) ^ ((~a1) & (~a0));
assign neg3 = (~a3) ^ ((~a2) & (~a1) & (~a0));

// Special case: -16 (5'b10000). amt[3:0]=0000 so neg=0000, no stages fire.
// A 16-bit value shifted right by 16 is always zero.
wire zero_right;
assign zero_right = rl_shift_amt_i[4] & ~(a3 | a2 | a1 | a0);

// -----------------------------------------------------------------------
// Stage 0: optionally shift by 8
// Left  path: shift left  by 8 if a3=1, else pass data_i
// Right path: shift right by 8 if neg3=1, else pass data_i
// -----------------------------------------------------------------------
wire [15:0] lpath_0, rpath_0;
assign lpath_0 = (a3   == 1'b1) ? {data_i[7:0],   8'b0} : data_i;
assign rpath_0 = (neg3 == 1'b1) ? {8'b0, data_i[15:8]}  : data_i;

// Pack stage_0 [30:0] = { rpath_0[15:0], lpath_0[15:1] }  (16 + 15 = 31 bits)
wire [30:0] stage_0;
assign stage_0 = {rpath_0, lpath_0[15:1]};

// -----------------------------------------------------------------------
// Stage 1: optionally shift by 4 (feeds from lpath_0 / rpath_0 directly)
// -----------------------------------------------------------------------
wire [15:0] lpath_1, rpath_1;
assign lpath_1 = (a2   == 1'b1) ? {lpath_0[11:0],  4'b0} : lpath_0;
assign rpath_1 = (neg2 == 1'b1) ? {4'b0, rpath_0[15:4]}  : rpath_0;

// Pack stage_1 [22:0] = { rpath_1[15:0], lpath_1[15:9] }  (16 + 7 = 23 bits)
wire [22:0] stage_1;
assign stage_1 = {rpath_1, lpath_1[15:9]};

// -----------------------------------------------------------------------
// Stage 2: optionally shift by 2 (feeds from lpath_1 / rpath_1 directly)
// -----------------------------------------------------------------------
wire [15:0] lpath_2, rpath_2;
assign lpath_2 = (a1   == 1'b1) ? {lpath_1[13:0],  2'b0} : lpath_1;
assign rpath_2 = (neg1 == 1'b1) ? {2'b0, rpath_1[15:2]}  : rpath_1;

// Pack stage_2 [18:0] = { rpath_2[15:0], lpath_2[15:13] }  (16 + 3 = 19 bits)
wire [18:0] stage_2;
assign stage_2 = {rpath_2, lpath_2[15:13]};

// -----------------------------------------------------------------------
// Stage 3: optionally shift by 1 (feeds from lpath_2 / rpath_2 directly)
// -----------------------------------------------------------------------
wire [15:0] lpath_3, rpath_3;
assign lpath_3 = (a0   == 1'b1) ? {lpath_2[14:0],  1'b0} : lpath_2;
assign rpath_3 = (neg0 == 1'b1) ? {1'b0, rpath_2[15:1]}  : rpath_2;

// Pack stage_3 [16:0] = { rpath_3[15:0], lpath_3[15] }  (16 + 1 = 17 bits)
wire [16:0] stage_3;
assign stage_3 = {rpath_3, lpath_3[15]};

// -----------------------------------------------------------------------
// Stage 4: direction select
// sign=1 (right shift): use rpath_3; force zero if special -16 case
// sign=0 (left  shift): use lpath_3
// -----------------------------------------------------------------------
wire [15:0] stage_4;
assign stage_4 = (rl_shift_amt_i[4] == 1'b1) ? (zero_right ? 16'h0000 : rpath_3)
                                               : lpath_3;

// LUI override: shift lower byte into upper byte
assign data_o = (lui_i == 1'b1) ? {data_i[7:0], 8'h00} : stage_4;

endmodule
