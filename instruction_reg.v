module instruction_reg
(
    input        rst_i,
    input        clk_i,
    input        jump_i,
    input        branch_i,
    input [15:0] inst_i,

    output reg [15:0]   inst_o,
    output reg [7:0]    imm_o,
    output reg [7:0]    displacement_o,
    output reg [3:0]    addr_a_o,
    output reg [3:0]    addr_b_o
);

// NOP = 0x0020: opcode=0000(ALU), Rdest=0000, opex=0010(OR), Rsrc=0000
// r0 = r0 OR r0 ? completely harmless, no visible architectural effect.
localparam NOP = 16'h0020;

// -----------------------------------------------------------------------
// Instruction Register (IR) ? holds the currently executing instruction.
//
// 2-Stage Pipeline Behaviour:
//   Each clock edge latches inst_i into inst_o so it can be decoded and
//   executed in the next cycle while the following instruction is fetched.
//
// NOP Injection ? pipeline flush after jump or branch:
//   When jump_i=1 or branch_i=1, the PC has already redirected to the
//   target address. The instruction arriving on inst_i was fetched from
//   the OLD sequential path and must NOT execute. We inject NOP (0x0020)
//   to waste that pipeline slot harmlessly (1-cycle branch/jump penalty).
//
// Field extraction:
//   All output fields are derived from the instruction that will actually
//   be latched (NOP when flushing, inst_i otherwise). This keeps addr_a_o,
//   addr_b_o, imm_o, and displacement_o consistent with inst_o at all times.
//
//   addr_a_o [3:0]       = inst[3:0]   ? Rsrc  (register file read port A)
//   addr_b_o [3:0]       = inst[11:8]  ? Rdest (register file read port B / write addr)
//   imm_o    [7:0]       = inst[7:0]   ? 8-bit immediate (for ALUi instructions)
//   displacement_o [7:0] = inst[7:0]   ? branch offset   (for Bcond instructions)
//   imm and displacement share the same bit field; the decoder selects which
//   semantic applies based on the opcode.
// -----------------------------------------------------------------------
always @(posedge rst_i or posedge clk_i) begin
    if (rst_i == 1'b1) begin
        inst_o         <= NOP;
        imm_o          <= 8'h0;
        displacement_o <= 8'h0;
        addr_a_o       <= 4'h0;
        addr_b_o       <= 4'h0;
    end
    else begin
        if (jump_i == 1'b1 || branch_i == 1'b1) begin
            // Flush: replace the incoming instruction with NOP
            inst_o         <= NOP;
            imm_o          <= NOP[7:0];    // 0x20
            displacement_o <= NOP[7:0];    // 0x20
            addr_a_o       <= NOP[3:0];    // 4'h0
            addr_b_o       <= NOP[11:8];   // 4'h0
        end
        else begin
            // Normal: latch the fetched instruction and extract its fields
            inst_o         <= inst_i;
            imm_o          <= inst_i[7:0];
            displacement_o <= inst_i[7:0];
            addr_a_o       <= inst_i[3:0];
            addr_b_o       <= inst_i[11:8];
        end
    end
end

endmodule
