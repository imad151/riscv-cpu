module decoder
(
    input [15:0]    inst_i,
    input [4:0]     psr_flags_i,

    output reg [4:0] TRI_SEL,
    output reg [5:0] ALU_SEL,
    output reg       WR,
    output reg       JMP,
    output reg       BR,
    output reg       IMM_EX_SEL,
    output reg       MUX_SEL0,
    output reg       MUX_SEL1,
    output reg       SHIFT_IMM,
    output reg       LUI,
    output reg       WE
);

`include "ALU_modes.vh"
`include "opcodes.vh"

parameter TRI_SEL_MEM = 5'b10000;
parameter TRI_SEL_PC  = 5'b01000;
parameter TRI_SEL_REG = 5'b00100;
parameter TRI_SEL_ALU = 5'b00010;
parameter TRI_SEL_SHI = 5'b00001;
   
wire [3:0] opcode;
wire [3:0] Rdest;
wire [7:0] imm;
wire [3:0] opcode_ex;
wire [3:0] Rsrc;

assign opcode    = inst_i[15:12];
assign Rdest     = inst_i[11:8];
assign imm       = inst_i[7:0];
assign opcode_ex = inst_i[7:4];
assign Rsrc      = inst_i[3:0];

// PSR flag aliases for readability
// psr_flags_i [4:0] = { F, L, C, N, Z }
wire F, L, C, N, Z;
assign F = psr_flags_i[4];
assign L = psr_flags_i[3];
assign C = psr_flags_i[2];
assign N = psr_flags_i[1];
assign Z = psr_flags_i[0];

always @(*) begin
    ////////////////////////////////////////////////////////////////////////////
    // WE set
    ////////////////////////////////////////////////////////////////////////////
    WE = 1'b0;   // default value
    if ((opcode == MEM_OP) && (opcode_ex == STOR_OPex))
        WE = 1'b1;

    ////////////////////////////////////////////////////////////////////////////
    // LUI set
    ////////////////////////////////////////////////////////////////////////////
    LUI = 1'b0;   // default value
    if (opcode == LUI_OP)
        LUI = 1'b1;

    ////////////////////////////////////////////////////////////////////////////
    // SHIFT_IMM set
    ////////////////////////////////////////////////////////////////////////////
    SHIFT_IMM = 1'b0;   // default value
    if ((opcode == SHI_OP) && (opcode_ex[3:1] == SHII_OPex))
        SHIFT_IMM = 1'b1;

    ////////////////////////////////////////////////////////////////////////////
    // MUX_SEL set
    ////////////////////////////////////////////////////////////////////////////
    MUX_SEL0 = 1'b0;   // default value
    MUX_SEL1 = 1'b0;   // default value

    if ( (opcode == ADDI_OP) || (opcode == SUBI_OP) || (opcode == CMPI_OP) ||
         (opcode == ANDI_OP) || (opcode == ORI_OP) || (opcode == XORI_OP) ||
         (opcode == MOVI_OP) || (opcode == LUI_OP) )
    begin
        MUX_SEL0 = 1'b1;
        MUX_SEL1 = 1'b1;
    end

    IMM_EX_SEL = 1'b0;
    if ( (opcode == ADDI_OP) || (opcode == SUBI_OP) || (opcode == CMPI_OP) )
        IMM_EX_SEL = 1'b1;

    ////////////////////////////////////////////////////////////////////////////
    // JMP set
    // JMP=1 causes the PC to load jump_tgt_i (a register value) and the IR
    // to inject a NOP on the next clock edge (pipeline flush).
    //
    // Two instruction types can set JMP=1:
    //
    // 1) JAL (Jump And Link):
    //    opcode=0100(MEM_OP), opex=1000(JAL_OPex)
    //    Unconditionally jumps to the address in Rsrc register.
    //    Also stores PC+1 into the Rdest (Rlink) register.
    //    JMP is ALWAYS 1 for JAL regardless of PSR flags.
    //
    // 2) Jcond (Conditional Jump):
    //    opcode=0100(MEM_OP), opex=1100(Jcond_OPex)
    //    Jumps to the address in Rsrc register IF the condition encoded
    //    in the Rdest field is satisfied by the current PSR flags.
    //    The 4-bit Rdest field encodes the condition (see table below).
    //
    // Condition table (Rdest = 'cond' bits):
    //   0000 EQ   : Z=1  (equal)
    //   0001 NEQ  : Z=0  (not equal)
    //   0010 C=1  : C=1  (unsigned overflow / carry)
    //   0011 C=0  : C=0  (no unsigned overflow)
    //   0100 LT   : L=1  (unsigned less-than, B < A)
    //   0101 NLT  : L=0  (unsigned not-less-than, B >= A)
    //   0110 SLT  : N=1  (signed less-than)
    //   0111 SNLT : N=0  (signed not-less-than)
    //   1000 F=1  : F=1  (signed overflow)
    //   1001 F=0  : F=0  (no signed overflow)
    //   1010 NLE  : L=0 and Z=0  (unsigned greater-than)
    //   1011 LE   : L=1 or  Z=1  (unsigned less-than-or-equal)
    //   1100 SNLE : N=0 and Z=0  (signed greater-than)
    //   1101 SLE  : N=1 or  Z=1  (signed less-than-or-equal)
    //   1110 JMP  : always 1     (unconditional jump)
    //   1111 NOP  : always 0     (never jump, effectively a NOP)
    ////////////////////////////////////////////////////////////////////////////
    JMP = 1'b0;   // default value
    if (opcode == MEM_OP) begin
        if (opcode_ex == JAL_OPex) begin
            // JAL: unconditional jump-and-link
            JMP = 1'b1;
        end
        else if (opcode_ex == Jcond_OPex) begin
            // Jcond: jump only if PSR condition is satisfied
            case (Rdest)
                4'b0000: JMP = Z;                // EQ:   Z=1
                4'b0001: JMP = ~Z;               // NEQ:  Z=0
                4'b0010: JMP = C;                // C=1
                4'b0011: JMP = ~C;               // C=0
                4'b0100: JMP = L;                // LT unsigned:  L=1
                4'b0101: JMP = ~L;               // NLT unsigned: L=0
                4'b0110: JMP = N;                // SLT signed:   N=1
                4'b0111: JMP = ~N;               // SNLT signed:  N=0
                4'b1000: JMP = F;                // signed overflow: F=1
                4'b1001: JMP = ~F;               // no signed overflow: F=0
                4'b1010: JMP = (~L) & (~Z);      // NLE: L=0 and Z=0
                4'b1011: JMP = L | Z;            // LE:  L=1 or Z=1
                4'b1100: JMP = (~N) & (~Z);      // SNLE: N=0 and Z=0
                4'b1101: JMP = N | Z;            // SLE:  N=1 or Z=1
                4'b1110: JMP = 1'b1;             // always jump
                4'b1111: JMP = 1'b0;             // never jump
                default: JMP = 1'b0;
            endcase
        end
    end

    ////////////////////////////////////////////////////////////////////////////
    // BR set
    // BR=1 causes the PC to compute PC + sign_ext(displacement) and the IR
    // to inject a NOP on the next clock edge (pipeline flush).
    //
    // Only Bcond instructions set BR:
    //   opcode=1100(Bcond_OP)
    //   The 4-bit Rdest field encodes the same condition as Jcond above.
    //   The branch target = curr_PC + sign_ext(displacement[7:0]).
    //   Displacement is a signed 8-bit relative offset embedded in inst[7:0].
    //
    // Unlike Jcond (which uses a register for target address), Bcond uses
    // a PC-relative displacement ? useful for short loops and local conditionals.
    ////////////////////////////////////////////////////////////////////////////
    BR = 1'b0;   // default value
    if (opcode == Bcond_OP) begin
        case (Rdest)
            4'b0000: BR = Z;
            4'b0001: BR = ~Z;
            4'b0010: BR = C;
            4'b0011: BR = ~C;
            4'b0100: BR = L;
            4'b0101: BR = ~L;
            4'b0110: BR = N;
            4'b0111: BR = ~N;
            4'b1000: BR = F;
            4'b1001: BR = ~F;
            4'b1010: BR = (~L) & (~Z);
            4'b1011: BR = L | Z;
            4'b1100: BR = (~N) & (~Z);
            4'b1101: BR = N | Z;
            4'b1110: BR = 1'b1;
            4'b1111: BR = 1'b0;
            default: BR = 1'b0;
        endcase
    end

    ////////////////////////////////////////////////////////////////////////////
    // WR set
    ////////////////////////////////////////////////////////////////////////////
    WR = 1'b0;   // default value
    if ( ((opcode == ALU_OP) && (opcode_ex == ADD_OPex)) ||
         ((opcode == ALU_OP) && (opcode_ex == SUB_OPex)) ||
         ((opcode == ALU_OP) && (opcode_ex == AND_OPex)) ||
         ((opcode == ALU_OP) && (opcode_ex == OR_OPex)) ||
         ((opcode == ALU_OP) && (opcode_ex == XOR_OPex)) ||
         ((opcode == ALU_OP) && (opcode_ex == MOV_OPex)) ||
         (opcode == ADDI_OP) || (opcode == SUBI_OP) || (opcode == ANDI_OP) ||
         (opcode == ORI_OP) || (opcode == XORI_OP) || (opcode == MOVI_OP) ||
         (opcode == SHI_OP) || (opcode == LUI_OP) ||
         ((opcode == MEM_OP) && (opcode_ex == LOAD_OPex)) ||
         ((opcode == MEM_OP) && (opcode_ex == JAL_OPex)) // LOAD, JAL
     ) begin
        WR = 1'b1;
    end

    ////////////////////////////////////////////////////////////////////////////
    // ALU_SEL set
    ////////////////////////////////////////////////////////////////////////////
    ALU_SEL = ALU_SEL_OR;   // default operation
    if ( ((opcode == ALU_OP) && (opcode_ex == ADD_OPex)) ||
         (opcode == ADDI_OP) )
        ALU_SEL = ALU_SEL_ADD;
   
    else if ( ((opcode == ALU_OP) && (opcode_ex == SUB_OPex)) ||
         (opcode == SUBI_OP) )
       ALU_SEL = ALU_SEL_SUB;
   
    else if ( ((opcode == ALU_OP) && (opcode_ex == CMP_OPex)) ||
         (opcode == CMPI_OP) )
       ALU_SEL = ALU_SEL_CMP;
   
    else if ( ((opcode == ALU_OP) && (opcode_ex == AND_OPex)) ||
         (opcode == ANDI_OP) )
       ALU_SEL = ALU_SEL_AND;
   
    else if ( ((opcode == ALU_OP) && (opcode_ex == XOR_OPex)) ||
         (opcode == XORI_OP) )
       ALU_SEL = ALU_SEL_XOR;
   
    ////////////////////////////////////////////////////////////////////////////
    // TRI_SEL set
    ////////////////////////////////////////////////////////////////////////////
    TRI_SEL = TRI_SEL_REG;   // default value
    if ((opcode == MEM_OP) && (opcode_ex == LOAD_OPex))
        TRI_SEL = TRI_SEL_MEM;
   
    else if ((opcode == MEM_OP) && (opcode_ex == JAL_OPex))
        TRI_SEL = TRI_SEL_PC;
   
    else if (((opcode == ALU_OP) && (opcode_ex != MOV_OPex)) ||
        (opcode == ADDI_OP) || (opcode == SUBI_OP) || 
        (opcode == CMPI_OP) || (opcode == ANDI_OP) || 
        (opcode == ORI_OP) || (opcode == XORI_OP))
        TRI_SEL = TRI_SEL_ALU;
   
    else if (((opcode == SHI_OP) && (opcode_ex == SHII_OPex)) ||
        (opcode == LUI_OP))
        TRI_SEL = TRI_SEL_SHI;

end

endmodule
