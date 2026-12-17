
`timescale 1ns / 1ps

module mbist_controller #(
    parameter ADDR_WIDTH = 8,
    parameter DATA_WIDTH = 8,
    parameter [DATA_WIDTH-1:0] TEST_PATTERN = 8'hAA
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

    localparam IDLE    = 3'b000;
    localparam INIT    = 3'b001;
    localparam WRITE   = 3'b010;
    localparam READ    = 3'b011;
    localparam COMPARE = 3'b100;
    localparam NEXT    = 3'b101;
    localparam DONE    = 3'b110;
    localparam FAIL    = 3'b111;

    // ------------------------------------------------
    // INTERNAL REGISTERS
    // ------------------------------------------------

    reg [2:0] state;
    reg [2:0] next_state;

    reg [ADDR_WIDTH-1:0] address_counter;

    // ------------------------------------------------
    // SEQUENTIAL LOGIC
    // ------------------------------------------------

    always @(posedge clk or posedge rst) begin

        if (rst) begin
            state           <= IDLE;
            address_counter <= {ADDR_WIDTH{1'b0}};
        end

        else begin

            state <= next_state;

            case (state)

                INIT: begin
                    address_counter <= {ADDR_WIDTH{1'b0}};
                end

                NEXT: begin
                    if (address_counter != {ADDR_WIDTH{1'b1}})
                        address_counter <= address_counter + 1'b1;
                end

                default: begin
                    address_counter <= address_counter;
                end

            endcase

        end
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
                if (sram_dout !== TEST_PATTERN)
                    next_state = FAIL;
                else
                    next_state = NEXT;
            end

            NEXT: begin
                if (address_counter == {ADDR_WIDTH{1'b1}})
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
        sram_din  = TEST_PATTERN;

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
