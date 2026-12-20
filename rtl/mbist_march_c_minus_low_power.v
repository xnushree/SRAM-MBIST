
`timescale 1ns / 1ps

module mbist_march_c_minus_low_power (

    input wire clk,
    input wire reset,
    input wire start,

    // SRAM interface
    output reg we,
    output reg re,
    output wire [7:0] addr,
    output wire [7:0] din,
    input wire [7:0] dout,

    // MBIST status
    output reg done,
    output reg fail,

    // Fault monitoring
    output reg [10:0] error_count,
    output reg [7:0] first_fail_addr
);

    // FSM states
    localparam IDLE       = 5'd0;
    localparam M0_WRITE   = 5'd1;

    localparam M1_READ    = 5'd2;
    localparam M1_COMPARE = 5'd3;
    localparam M1_WRITE   = 5'd4;

    localparam M2_READ    = 5'd5;
    localparam M2_COMPARE = 5'd6;
    localparam M2_WRITE   = 5'd7;

    localparam M3_READ    = 5'd8;
    localparam M3_COMPARE = 5'd9;
    localparam M3_WRITE   = 5'd10;

    localparam M4_READ    = 5'd11;
    localparam M4_COMPARE = 5'd12;
    localparam M4_WRITE   = 5'd13;

    localparam M5_READ    = 5'd14;
    localparam M5_COMPARE = 5'd15;

    localparam FINISHED   = 5'd16;

    reg [4:0] state;
    reg [7:0] address;

    // Retained SRAM input data
    reg [7:0] din_hold;

    // SRAM connections
    assign addr = address;
    assign din  = din_hold;

    // SRAM control signals
    always @(*) begin

        we = 1'b0;
        re = 1'b0;

        case (state)

            M0_WRITE,
            M1_WRITE,
            M2_WRITE,
            M3_WRITE,
            M4_WRITE: begin
                we = 1'b1;
            end

            M1_READ,
            M2_READ,
            M3_READ,
            M4_READ,
            M5_READ: begin
                re = 1'b1;
            end

            default: begin
                we = 1'b0;
                re = 1'b0;
            end

        endcase

    end

    // Retain data and prepare the next March write value
    always @(posedge clk) begin

        if (reset) begin

            din_hold <= 8'h00;

        end

        else begin

            case (state)

                M1_COMPARE,
                M3_COMPARE: begin
                    din_hold <= 8'hFF;
                end

                M2_COMPARE,
                M4_COMPARE: begin
                    din_hold <= 8'h00;
                end

                default: begin
                    din_hold <= din_hold;
                end

            endcase

        end

    end

    // March C- FSM
    always @(posedge clk) begin

        if (reset) begin

            state           <= IDLE;
            address         <= 8'd0;

            done            <= 1'b0;
            fail            <= 1'b0;

            error_count     <= 11'd0;
            first_fail_addr <= 8'd0;

        end

        else begin

            case (state)

                IDLE: begin

                    if (start) begin

                        address <= 8'd0;
                        state   <= M0_WRITE;

                        done    <= 1'b0;
                        fail    <= 1'b0;

                        error_count     <= 11'd0;
                        first_fail_addr <= 8'd0;

                    end

                end

                // M0: ↑(w0)
                M0_WRITE: begin

                    if (address == 8'd255) begin

                        address <= 8'd0;
                        state   <= M1_READ;

                    end

                    else begin

                        address <= address + 1'b1;

                    end

                end

                // M1: ↑(r0,w1)
                M1_READ: begin
                    state <= M1_COMPARE;
                end

                M1_COMPARE: begin

                    if (dout != 8'h00) begin

                        fail <= 1'b1;
                        error_count <= error_count + 1'b1;

                        if (!fail)
                            first_fail_addr <= address;

                    end

                    state <= M1_WRITE;

                end

                M1_WRITE: begin

                    if (address == 8'd255) begin

                        address <= 8'd0;
                        state   <= M2_READ;

                    end

                    else begin

                        address <= address + 1'b1;
                        state   <= M1_READ;

                    end

                end

                // M2: ↑(r1,w0)
                M2_READ: begin
                    state <= M2_COMPARE;
                end

                M2_COMPARE: begin

                    if (dout != 8'hFF) begin

                        fail <= 1'b1;
                        error_count <= error_count + 1'b1;

                        if (!fail)
                            first_fail_addr <= address;

                    end

                    state <= M2_WRITE;

                end

                M2_WRITE: begin

                    if (address == 8'd255) begin

                        address <= 8'd255;
                        state   <= M3_READ;

                    end

                    else begin

                        address <= address + 1'b1;
                        state   <= M2_READ;

                    end

                end

                // M3: ↓(r0,w1)
                M3_READ: begin
                    state <= M3_COMPARE;
                end

                M3_COMPARE: begin

                    if (dout != 8'h00) begin

                        fail <= 1'b1;
                        error_count <= error_count + 1'b1;

                        if (!fail)
                            first_fail_addr <= address;

                    end

                    state <= M3_WRITE;

                end

                M3_WRITE: begin

                    if (address == 8'd0) begin

                        address <= 8'd255;
                        state   <= M4_READ;

                    end

                    else begin

                        address <= address - 1'b1;
                        state   <= M3_READ;

                    end

                end

                // M4: ↓(r1,w0)
                M4_READ: begin
                    state <= M4_COMPARE;
                end

                M4_COMPARE: begin

                    if (dout != 8'hFF) begin

                        fail <= 1'b1;
                        error_count <= error_count + 1'b1;

                        if (!fail)
                            first_fail_addr <= address;

                    end

                    state <= M4_WRITE;

                end

                M4_WRITE: begin

                    if (address == 8'd0) begin

                        address <= 8'd0;
                        state   <= M5_READ;

                    end

                    else begin

                        address <= address - 1'b1;
                        state   <= M4_READ;

                    end

                end

                // M5: ↑(r0)
                M5_READ: begin
                    state <= M5_COMPARE;
                end

                M5_COMPARE: begin

                    if (dout != 8'h00) begin

                        fail <= 1'b1;
                        error_count <= error_count + 1'b1;

                        if (!fail)
                            first_fail_addr <= address;

                    end

                    if (address == 8'd255) begin

                        state <= FINISHED;

                    end

                    else begin

                        address <= address + 1'b1;
                        state   <= M5_READ;

                    end

                end

                FINISHED: begin

                    done  <= 1'b1;
                    state <= FINISHED;

                end

                default: begin

                    state   <= IDLE;
                    address <= 8'd0;

                end

            endcase

        end

    end

endmodule
