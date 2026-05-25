module register_file
(
    input           rst_i,
    input           clk_i,
    input           wr_i,
    input [15:0]    data_i,
    input [3:0]     addr_a_i,
    input [3:0]     addr_b_i,

    output reg [15:0] data_a_o,
    output reg [15:0] data_b_o
);

reg [15:0] reg0_r;
reg [15:0] reg1_r;
reg [15:0] reg2_r;
reg [15:0] reg3_r;
reg [15:0] reg4_r;
reg [15:0] reg5_r;
reg [15:0] reg6_r;
reg [15:0] reg7_r;

// -----------------------------------------------------------------------
// WRITE LOGIC: synchronous to rising clock edge, asynchronous reset
// Write is enabled only when wr_i == 1.
// addr_b_i is used as the write address (only lower 3 bits matter
// since we have 8 registers).
// --------------------------------------------------------------------
always @(posedge rst_i or posedge clk_i) begin
    if (rst_i == 1'b1) begin
        reg0_r <= 16'h0;
        reg1_r <= 16'h0;
        reg2_r <= 16'h0;
        reg3_r <= 16'h0;
        reg4_r <= 16'h0;
        reg5_r <= 16'h0;
        reg6_r <= 16'h0;
        reg7_r <= 16'h0;
    end
    else begin
        if (wr_i == 1'b1) begin
            case (addr_b_i[2:0])
                3'd0: reg0_r <= data_i;
                3'd1: reg1_r <= data_i;
                3'd2: reg2_r <= data_i;
                3'd3: reg3_r <= data_i;
                3'd4: reg4_r <= data_i;
                3'd5: reg5_r <= data_i;
                3'd6: reg6_r <= data_i;
                3'd7: reg7_r <= data_i;
            endcase
        end
    end
end

// -----------------------------------------------------------------------
// READ LOGIC ? combinational (asynchronous)
// Outputs update immediately whenever addr_a_i, addr_b_i, or any
// register value changes ? no clock edge required.
// addr_a_i selects data_a_o, addr_b_i selects data_b_o.
// Both ports can read simultaneously and independently.
// -----------------------------------------------------------------------
always @(*) begin
    case (addr_a_i[2:0])
        3'd0: data_a_o = reg0_r;
        3'd1: data_a_o = reg1_r;
        3'd2: data_a_o = reg2_r;
        3'd3: data_a_o = reg3_r;
        3'd4: data_a_o = reg4_r;
        3'd5: data_a_o = reg5_r;
        3'd6: data_a_o = reg6_r;
        3'd7: data_a_o = reg7_r;
        default: data_a_o = 16'h0;
    endcase

    case (addr_b_i[2:0])
        3'd0: data_b_o = reg0_r;
        3'd1: data_b_o = reg1_r;
        3'd2: data_b_o = reg2_r;
        3'd3: data_b_o = reg3_r;
        3'd4: data_b_o = reg4_r;
        3'd5: data_b_o = reg5_r;
        3'd6: data_b_o = reg6_r;
        3'd7: data_b_o = reg7_r;
        default: data_b_o = 16'h0;
    endcase
end

endmodule