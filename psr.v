/*
 * Program status register
 * FLCNZ for each bit [4:0]
 */

module psr
(
    input       rst_i,
    input       clk_i,
    input [5:0] alu_sel_i,
    input [4:0] flags_i,        //FLCNZ
    
    output reg [4:0] flags_o    //selected FLCNZ
);

`include "ALU_modes.vh"

// -----------------------------------------------------------------------
// Selective flag propagation on rising clock edge.
//
// The PSR does NOT blindly latch all flags every cycle. Instead:
//
// - ADD or SUB operation: only the F and C flags are updated.
//     F (flags_o[4]): signed overflow, meaningful for signed arithmetic.
//     C (flags_o[2]): unsigned overflow/underflow, meaningful for unsigned arithmetic.
//     L, N, Z are preserved from their previous values.
//
// - CMP operation: only L, N, and Z flags are updated.
//     L (flags_o[3]): unsigned less-than (B < A unsigned).
//     N (flags_o[1]): signed less-than (B < A signed).
//     Z (flags_o[0]): equality (A == B).
//     F and C are preserved from their previous values.
//
// - All other operations (AND, OR, XOR, etc.): no flags are updated.
//     All five flag registers maintain their current state.
//
// This selective propagation means the PSR always holds the most recently
// computed meaningful flags for each category, ready for use by
// subsequent branch/jump instructions.
// -----------------------------------------------------------------------
always @(posedge rst_i or posedge clk_i) begin
    if (rst_i == 1'b1)
        flags_o <= 5'b0;
    else begin
        if (alu_sel_i == ALU_SEL_ADD || alu_sel_i == ALU_SEL_SUB) begin
            flags_o[4] <= flags_i[4]; // F: signed overflow
            flags_o[2] <= flags_i[2]; // C: unsigned overflow
            // L, N, Z unchanged
        end
        else if (alu_sel_i == ALU_SEL_CMP) begin
            flags_o[3] <= flags_i[3]; // L: unsigned less-than
            flags_o[1] <= flags_i[1]; // N: signed less-than
            flags_o[0] <= flags_i[0]; // Z: equal
            // F, C unchanged
        end
        // else: all other ops ? maintain all flag registers as-is
    end
end

endmodule
