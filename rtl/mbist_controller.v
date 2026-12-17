
`timescale 1ns / 1ps

module mbist_controller #(
    parameter ADDR_WIDTH = 8,
    parameter DATA_WIDTH = 8
)(
    input wire clk,
    input wire rst,
    input wire start,

    // SRAM interface
    input wire [DATA_WIDTH-1:0] sram_dout,

    output reg sram_we,
    output reg sram_re,
    output reg [ADDR_WIDTH-1:0] sram_addr,
    output reg [DATA_WIDTH-1:0] sram_din,

    // MBIST status
    output wire busy,
    output wire done,
    output wire fail
);

    // ------------------------------------------------
    // FSM STATE DEFINITIONS
    // ------------------------------------------------

    localparam IDLE         = 4'b0000;
    localparam INIT         = 4'b0001;
    localparam WRITE        = 4'b0010;
    localparam READ         = 4'b0011;
    localparam COMPARE      = 4'b0100;
    localparam NEXT_ADDRESS = 4'b0101;
    localparam NEXT_PATTERN = 4'b0110;
    localparam DONE         = 4'b0111;
    localparam FAIL         = 4'b1000;

    // ------------------------------------------------
    // INTERNAL REGISTERS
    // ------------------------------------------------

    reg [3:0] state;
    reg [3:0] next_state;

    reg [ADDR_WIDTH-1:0] address_counter;

    // Four patterns: 00, FF, AA, 55
    reg [1:0] pattern_index;

    reg [DATA_WIDTH-1:0] current_pattern;

    // ------------------------------------------------
    // SEQUENTIAL LOGIC
    // ------------------------------------------------

    always @(posedge clk or posedge rst) begin

        if (rst) begin
            state           <= IDLE;
            address_counter <= {ADDR_WIDTH{1'b0}};
            pattern_index   <= 2'b00;
        end

        else begin

            state <= next_state;

            case (state)

                INIT: begin
                    address_counter <= {ADDR_WIDTH{1'b0}};
                    pattern_index   <= 2'b00;
                end

                NEXT_ADDRESS: begin

                    if (address_counter != {ADDR_WIDTH{1'b1}})
                        address_counter <= address_counter + 1'b1;

                end

                NEXT_PATTERN: begin

                    if (pattern_index != 2'b11) begin
                        pattern_index   <= pattern_index + 1'b1;
                        address_counter <= {ADDR_WIDTH{1'b0}};
                    end

                end

                default: begin
                    address_counter <= address_counter;
                    pattern_index   <= pattern_index;
                end

            endcase

        end
    end

    // ------------------------------------------------
    // PATTERN SELECTION LOGIC
    // ------------------------------------------------

    always @(*) begin

        case (pattern_index)

            2'b00: current_pattern = 8'h00;
            2'b01: current_pattern = 8'hFF;
            2'b10: current_pattern = 8'hAA;
            2'b11: current_pattern = 8'h55;

            default: current_pattern = 8'h00;

        endcase

    end

    // ------------------------------------------------
    // COMBINATIONAL NEXT-STATE LOGIC
    // ------------------------------------------------

    always @(*) begin

        next_state = state;

        case (state)

            IDLE: begin
                if (start)
                    next_state = INIT;
            end

            INIT: begin
                next_state = WRITE;
            end

            WRITE: begin
                next_state = READ;
            end

            READ: begin
                next_state = COMPARE;
            end

            COMPARE: begin

                if (sram_dout !== current_pattern)
                    next_state = FAIL;
                else
                    next_state = NEXT_ADDRESS;

            end

            NEXT_ADDRESS: begin

                if (address_counter == {ADDR_WIDTH{1'b1}})
                    next_state = NEXT_PATTERN;
                else
                    next_state = WRITE;

            end

            NEXT_PATTERN: begin

                if (pattern_index == 2'b11)
                    next_state = DONE;
                else
                    next_state = WRITE;

            end

            DONE: begin
                next_state = DONE;
            end

            FAIL: begin
                next_state = FAIL;
            end

            default: begin
                next_state = IDLE;
            end

        endcase

    end

    // ------------------------------------------------
    // SRAM CONTROL OUTPUT LOGIC
    // ------------------------------------------------

    always @(*) begin

        sram_we   = 1'b0;
        sram_re   = 1'b0;
        sram_addr = address_counter;
        sram_din  = current_pattern;

        case (state)

            WRITE: begin
                sram_we = 1'b1;
            end

            READ: begin
                sram_re = 1'b1;
            end

            default: begin
                sram_we = 1'b0;
                sram_re = 1'b0;
            end

        endcase

    end

    // ------------------------------------------------
    // STATUS OUTPUTS
    // ------------------------------------------------

    assign busy = (state != IDLE) &&
                  (state != DONE) &&
                  (state != FAIL);

    assign done = (state == DONE);

    assign fail = (state == FAIL);

endmodule
