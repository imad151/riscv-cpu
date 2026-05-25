module top_processor
(
    //clk & reset
    CLK,
    RESET,
    //instruction memory
    IMEM_ADDRESS,
    IMEM_DATA,
    //data memory
    DMEM_ADDRESS,
    DMEM_DATA_WRITE,
    DMEM_DATA_READ,
    DMEM_WRITE_ENABLE
);

input  CLK;
input  RESET;
output [15:0] IMEM_ADDRESS;
input  [15:0] IMEM_DATA;
output [15:0] DMEM_ADDRESS;
output [15:0] DMEM_DATA_WRITE;
input  [15:0] DMEM_DATA_READ;
output DMEM_WRITE_ENABLE;

wire [15:0] PC_OUT;
wire [15:0] SRC;
wire [15:0] DEST;
wire [15:0] INST_REG_OUT;
wire [7:0] IMM;
wire [7:0] DISP;
wire [3:0] ADDR_A;
wire [3:0] ADDR_B;
wire [4:0] PSR_FLCNZ_IN;
wire [4:0] PSR_FLCNZ_OUT;
wire [4:0] TRI_SEL;
wire [5:0] ALU_SEL;
wire WR;
wire JMP;
wire BR;
wire IMM_EX_SEL;
wire MUX_SEL0;
wire MUX_SEL1;
wire SHIFT_IMM;
wire LUI;
wire WE;
wire [15:0] MUX0_IN_0;
wire [15:0] MUX0_IN_1;
wire [15:0] MUX0_OUT;
wire [15:0] MUX1_IN_0;
wire [15:0] MUX1_IN_1;
wire [15:0] MUX1_OUT;
wire [4:0] MUX2_IN_0;
wire [4:0] MUX2_IN_1;
wire [4:0] MUX2_OUT;
wire [15:0] TRI_BUF0_IN;
wire [15:0] TRI_BUF1_IN;
wire [15:0] TRI_BUF2_IN;
wire [15:0] TRI_BUF3_IN;
wire [15:0] TRI_BUF4_IN;
wire [15:0] RF_DATA_IN;
   
// -----------------------------------------------------------------------
// Memory interface assignments
// IMEM_ADDRESS: the PC drives instruction memory address
// DMEM_ADDRESS: SRC (Rsrc register value) drives data memory address
// DMEM_DATA_WRITE: DEST (Rdest register value) is written to data memory
// DMEM_WRITE_ENABLE: decoder asserts WE for STOR instructions
// -----------------------------------------------------------------------
assign IMEM_ADDRESS = PC_OUT;

assign DMEM_ADDRESS = SRC;
assign DMEM_DATA_WRITE = DEST;
assign DMEM_WRITE_ENABLE = WE;

// -----------------------------------------------------------------------
// MUX0: selects ALU input A
//   MUX_SEL0=0 -> A = SRC  (register Rsrc, for register-register ops)
//   MUX_SEL0=1 -> A = sign/zero-extended immediate (for ALUi ops)
// IMM_EX_SEL: 0=zero-extend, 1=sign-extend the 8-bit immediate to 16 bits
// -----------------------------------------------------------------------
assign MUX0_IN_0 = SRC;
assign MUX0_IN_1[15:8] = (IMM_EX_SEL == 1'b0) ? 8'h0 : {8{IMM[7]}};
assign MUX0_IN_1[7:0] = IMM;
mux16_2to1
    mux16_2to1_0(
        MUX_SEL0,
        MUX0_IN_0, MUX0_IN_1,
        MUX0_OUT
    );

// -----------------------------------------------------------------------
// MUX1: selects ALU input B (and shifter data input)
//   MUX_SEL1=0 -> B = DEST (register Rdest value)
//   MUX_SEL1=1 -> B = sign/zero-extended immediate (for ALUi / MOVI / LUI)
// -----------------------------------------------------------------------
assign MUX1_IN_0 = DEST;
assign MUX1_IN_1[15:8] = (IMM_EX_SEL == 1'b0) ? 8'h0 : {8{IMM[7]}};
assign MUX1_IN_1[7:0] = IMM;
mux16_2to1
    mux16_2to1_1(
        .MUXSEL(MUX_SEL1),
        .Din0(MUX1_IN_0),
        .Din1(MUX1_IN_1),
        .Dout(MUX1_OUT)
    );

// -----------------------------------------------------------------------
// MUX2: selects the shift amount for the shifter (rl_shift_amt)
//   SHIFT_IMM=0 -> shift amount = SRC[4:0]  (register-based shift, LSH)
//   SHIFT_IMM=1 -> shift amount = IMM[4:0]  (immediate shift, LSHI)
// -----------------------------------------------------------------------
assign MUX2_IN_0 = SRC[4:0];
assign MUX2_IN_1 = IMM[4:0];
mux5_2to1
    mux5_2to1_0(
        .MUXSEL(SHIFT_IMM),
        .Din0(MUX2_IN_0),
        .Din1(MUX2_IN_1),
        .Dout(MUX2_OUT)
    );

// -----------------------------------------------------------------------
// Tri-state buffers: share the RF_DATA_IN bus
// Only one should be enabled at a time (one-hot TRI_SEL from decoder).
//   TRI_SEL[0] = shifter output   -> RF_DATA_IN (for SHI, LUI)
//   TRI_SEL[1] = ALU output       -> RF_DATA_IN (for ALU ops, ALUi ops)
//   TRI_SEL[2] = MUX0_OUT (SRC/imm) -> RF_DATA_IN (for MOV, MOVI)
//   TRI_SEL[3] = PC_OUT            -> RF_DATA_IN (for JAL: store return addr)
//   TRI_SEL[4] = DMEM_DATA_READ   -> RF_DATA_IN (for LOAD)
// -----------------------------------------------------------------------
tristate_buf16
    tristate_buf16_0(
        .ENABLE(TRI_SEL[0]),
        .Din(TRI_BUF0_IN),
        .Dout(RF_DATA_IN)
    );

tristate_buf16
    tristate_buf16_1(
        .ENABLE(TRI_SEL[1]),
        .Din(TRI_BUF1_IN),
        .Dout(RF_DATA_IN)
    );

assign TRI_BUF2_IN = MUX0_OUT;
tristate_buf16
    tristate_buf16_2(
        .ENABLE(TRI_SEL[2]),
        .Din(TRI_BUF2_IN),
        .Dout(RF_DATA_IN)
    );

assign TRI_BUF3_IN = PC_OUT;
tristate_buf16
    tristate_buf16_3(
        .ENABLE(TRI_SEL[3]),
        .Din(TRI_BUF3_IN),
        .Dout(RF_DATA_IN)
    );

assign TRI_BUF4_IN = DMEM_DATA_READ;
tristate_buf16
    tristate_buf16_4(
        .ENABLE(TRI_SEL[4]),
        .Din(TRI_BUF4_IN),
        .Dout(RF_DATA_IN)
    );

// -----------------------------------------------------------------------
// Program Counter
// PC_OUT: current fetch address sent to instruction memory
// jump_tgt: the register value to jump to = SRC (Rsrc output from reg file)
//   For Jcond/JAL: Rsrc holds the target address
// displacement: from IR, used for Bcond PC-relative branches
// -----------------------------------------------------------------------
pc u_pc(
    .rst_i(RESET),
    .clk_i(CLK),
    .jump_i(JMP),
    .branch_i(BR),
    .displacement_i(DISP),
    .jump_tgt_i(SRC),
    .addr_imem_o(PC_OUT)
);

// -----------------------------------------------------------------------
// Instruction Register
// Latches IMEM_DATA each cycle; injects NOP when JMP or BR fires.
// Outputs the decoded instruction fields to the rest of the datapath.
// -----------------------------------------------------------------------
instruction_reg u_ir(
    .rst_i(RESET),
    .clk_i(CLK),
    .jump_i(JMP),
    .branch_i(BR),
    .inst_i(IMEM_DATA),
    .inst_o(INST_REG_OUT),
    .imm_o(IMM),
    .displacement_o(DISP),
    .addr_a_o(ADDR_A),
    .addr_b_o(ADDR_B)
);

// -----------------------------------------------------------------------
// Decoder
// Combinationally decodes INST_REG_OUT and PSR flags into all control signals.
// -----------------------------------------------------------------------
decoder u_dec(
    .inst_i(INST_REG_OUT),
    .psr_flags_i(PSR_FLCNZ_OUT),
    .TRI_SEL(TRI_SEL),
    .ALU_SEL(ALU_SEL),
    .WR(WR),
    .JMP(JMP),
    .BR(BR),
    .IMM_EX_SEL(IMM_EX_SEL),
    .MUX_SEL0(MUX_SEL0),
    .MUX_SEL1(MUX_SEL1),
    .SHIFT_IMM(SHIFT_IMM),
    .LUI(LUI),
    .WE(WE)
);

// -----------------------------------------------------------------------
// Register File
// Dual read ports (ADDR_A=Rsrc, ADDR_B=Rdest), single write port (ADDR_B).
// WR: write enable from decoder.
// RF_DATA_IN: data to write, selected from tri-state bus.
// SRC = data at Rsrc (port A output) ? used for ALU A, DMEM addr, jump target
// DEST = data at Rdest (port B output) ? used for ALU B, DMEM write data
// -----------------------------------------------------------------------
register_file u_rf(
    .rst_i(RESET),
    .clk_i(CLK),
    .wr_i(WR),
    .data_i(RF_DATA_IN),
    .addr_a_i(ADDR_A),
    .addr_b_i(ADDR_B),
    .data_a_o(SRC),
    .data_b_o(DEST)
);

// -----------------------------------------------------------------------
// ALU
// A = MUX0_OUT: either SRC or sign/zero-extended immediate
// B = MUX1_OUT: either DEST or sign/zero-extended immediate
// ALU_SEL: operation mode from decoder
// TRI_BUF1_IN: ALU result going onto RF_DATA_IN bus via tri-state buffer 1
// PSR_FLCNZ_IN: raw {F,L,C,N,Z} flags going to PSR for selective latching
// -----------------------------------------------------------------------
alu u_alu(
    .A_i(MUX0_OUT),
    .B_i(MUX1_OUT),
    .alu_sel_i(ALU_SEL),
    .flags_o(PSR_FLCNZ_IN),
    .alu_o(TRI_BUF1_IN)
);

// -----------------------------------------------------------------------
// Program Status Register
// Selectively latches flags on clock edge based on ALU operation type.
// PSR_FLCNZ_OUT feeds back to the decoder for conditional branch/jump decisions.
// -----------------------------------------------------------------------
psr u_psr(
    .rst_i(RESET),
    .clk_i(CLK),
    .alu_sel_i(ALU_SEL),
    .flags_i(PSR_FLCNZ_IN),
    .flags_o(PSR_FLCNZ_OUT)
);

// -----------------------------------------------------------------------
// Barrel Shifter
// data_i = MUX1_OUT: either DEST register value or immediate
// rl_shift_amt_i = MUX2_OUT: either SRC[4:0] (LSH) or IMM[4:0] (LSHI)
// lui_i: when set, forces 8-bit left shift regardless of shift amount
// TRI_BUF0_IN: shifter result onto RF_DATA_IN bus via tri-state buffer 0
// -----------------------------------------------------------------------
shifter u_shifter(
    .data_i(MUX1_OUT),
    .rl_shift_amt_i(MUX2_OUT),
    .lui_i(LUI),
    .data_o(TRI_BUF0_IN)
);

endmodule
