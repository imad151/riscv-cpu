module pc
(
    input        rst_i,
    input        clk_i,
    input        jump_i,
    input        branch_i,
    input [7:0]  displacement_i,
    input [15:0] jump_tgt_i,

    output [15:0] addr_imem_o // this is instruction pointer
);

wire [15:0] disp_signEx_c;
wire [15:0] addr_incr_c;
wire [15:0] next_addr_imem_w;
reg [15:0] curr_addr_imem_r;

wire dummy_co_w;
wire [1:0] dummy_fc_w;

// Sign-extend the 8-bit displacement to 16 bits (two's complement)
assign disp_signEx_c[15:8] = {8{displacement_i[7]}};
assign disp_signEx_c[7:0] = displacement_i;

// addr_incr_c selects what to ADD to the current PC:
//   Normal / Jump: add 1 (increment by one instruction)
//   Branch:        add sign-extended displacement (relative branch target)
assign addr_incr_c = (branch_i == 1'b0) ? 16'b1 : disp_signEx_c;

// The current PC value is the instruction memory address output
assign addr_imem_o = curr_addr_imem_r;

// CLA16 computes next_addr_imem_w = curr_addr_imem_r + addr_incr_c
// This gives PC+1 for normal instructions, or PC+displacement for branches.
cla16
    cla16_0(
        .A_i(addr_incr_c),
        .B_i(curr_addr_imem_r),
        .CARRYIN_i(1'b0),
        .CARRYOUT_no(dummy_co_w),
        .flag_overflow_o(dummy_fc_w),
        .sum_o(next_addr_imem_w)
    );

// -----------------------------------------------------------------------
// PC update logic: synchronous with asynchronous reset.
//
// On reset:  PC = 0 (fetch from address 0 on startup)
//
// On jump (jump_i=1, from JAL or Jcond when condition met):
//   PC = jump_tgt_i ? the target address is read directly from a register
//   (Rsrc field of the instruction, supplied by the register file via the
//    tri-state bus). Used for Jcond and JAL instructions.
//
// On branch (branch_i=1, from Bcond when condition met):
//   PC = next_addr_imem_w = curr_PC + sign_ext(displacement)
//   The displacement is a relative offset from the CURRENT PC position.
//   (In a 2-stage pipeline, PC already points one ahead, so the branch
//    target = curr_PC + displacement accounts for this correctly.)
//
// Normal (neither jump nor branch):
//   PC = next_addr_imem_w = curr_PC + 1
//   Sequential instruction fetch.
//
// Note: jump takes priority over branch. Both cannot be active simultaneously
// in a well-formed program because they use different instruction types.
// -----------------------------------------------------------------------
always @(posedge rst_i or posedge clk_i) begin
    if (rst_i == 1'b1)
        curr_addr_imem_r <= 16'h0;
    else begin
        if (jump_i == 1'b1)
            curr_addr_imem_r <= jump_tgt_i;
        else
            curr_addr_imem_r <= next_addr_imem_w;
    end
end

endmodule
