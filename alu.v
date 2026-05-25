module alu
(
	input [15:0] A_i,
	input [15:0] B_i,
	input [5:0]  alu_sel_i,

	output     [4:0]    flags_o, // F, L, C, N, Z
	output reg [15:0]   alu_o
);

`include "ALU_modes.vh"

reg CARRYIN_w;
wire CARRYOUT_nw;
wire [1:0] alu_ovf_w;
wire [15:0] cla_sum_w;
   
cla16
	cla16_0(
		.A_i(A_i),
		.B_i(B_i),
		.CARRYIN_i(CARRYIN_w),
		.CARRYOUT_no(CARRYOUT_nw),
		.flag_overflow_o(alu_ovf_w),
		.sum_o(cla_sum_w)
	);

// -----------------------------------------------------------------------
// flags_o [4:0] = { F, L, C, N, Z }
//
// F (flag_o[4]) ? Signed overflow flag
//   Sourced directly from CLA's F output (flag_overflow_o[1]).
//   Meaningful only for signed ADD and SUB operations.
//
// L (flag_o[3]) ? Unsigned less-than flag (for CMP/SUB)
//   L=1 means B < A as unsigned numbers.
//   For SUB/CMP (CARRYIN=1, computing B-A): borrow occurred when B<A.
//   alu_ovf_w[0] is the C flag = 1 when underflow (B<A), so L = alu_ovf_w[0].
//   Note: L is only stored into PSR when alu_sel==CMP.
//
// C (flag_o[2]) ? Unsigned overflow/underflow flag
//   Sourced directly from CLA's C output (flag_overflow_o[0]).
//   Meaningful for unsigned ADD (overflow) and unsigned SUB (underflow).
//
// N (flag_o[1]) ? Signed less-than flag (for CMP/SUB)
//   N=1 means B < A as signed numbers.
//   For signed subtraction B-A: if result is negative, MSB = 1.
//   N = MSB of CLA result = cla_sum_w[15].
//   Note: N is only stored into PSR when alu_sel==CMP.
//
// Z (flag_o[0]) ? Zero / Equal flag (for CMP)
//   Z=1 means A == B (result of B-A is exactly zero).
//   Z = 1 when cla_sum_w == 16'h0000.
//   Implemented as NOR of all 16 result bits (no + or - used).
// -----------------------------------------------------------------------
assign flags_o[4] = alu_ovf_w[1];
assign flags_o[3] = alu_ovf_w[0];
assign flags_o[2] = alu_ovf_w[0];
assign flags_o[1] = cla_sum_w[15];
assign flags_o[0] = ~(cla_sum_w[15] | cla_sum_w[14] | cla_sum_w[13] | cla_sum_w[12] |
                      cla_sum_w[11] | cla_sum_w[10] | cla_sum_w[9]  | cla_sum_w[8]  |
                      cla_sum_w[7]  | cla_sum_w[6]  | cla_sum_w[5]  | cla_sum_w[4]  |
                      cla_sum_w[3]  | cla_sum_w[2]  | cla_sum_w[1]  | cla_sum_w[0]);

always @(*) begin
	CARRYIN_w = 1'b0;
	alu_o = cla_sum_w;

	case (alu_sel_i)
	ALU_SEL_SUB:
		CARRYIN_w = 1'b1;
	ALU_SEL_CMP:
		CARRYIN_w = 1'b1;
	ALU_SEL_AND:
		alu_o = A_i & B_i;
	ALU_SEL_OR:
		alu_o = A_i | B_i;
	ALU_SEL_XOR:
		alu_o = A_i ^ B_i;
	default:
		;
	endcase
end

endmodule
