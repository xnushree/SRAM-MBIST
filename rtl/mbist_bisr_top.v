`timescale 1ns / 1ps

// Built-in self-test and self-repair wrapper for a 256 x 8 SRAM.
// start -> March C- -> log faults -> enable spares -> March C- retest.
// When the engine is not busy, the user port accesses the repaired memory.
module mbist_bisr_top #(
    parameter NUM_SPARES = 8
)(
    input  wire clk,
    input  wire reset,
    input  wire start,

    // User (functional) port, ignored while busy
    input  wire user_we,
    input  wire user_re,
    input  wire [7:0] user_addr,
    input  wire [7:0] user_din,
    output wire [7:0] user_dout,

    // External SRAM
    output wire mem_we,
    output wire mem_re,
    output wire [7:0] mem_addr,
    output wire [7:0] mem_din,
    input  wire [7:0] mem_dout,

    // Status
    output wire busy,
    output reg  done,
    output reg  pass,                 // usable: fault free or repaired
    output reg  repaired,
    output reg  unrepairable,

    // Diagnosis log readout
    input  wire [7:0] log_index,
    output reg  log_valid,
    output reg  [7:0] log_addr,
    output reg  [7:0] log_syndrome,
    output reg  [4:0] log_elements,
    output wire [7:0] log_count
);

    localparam S_IDLE  = 3'd0;
    localparam S_CLEAR = 3'd1;
    localparam S_RESET = 3'd2;
    localparam S_START = 3'd3;
    localparam S_RUN   = 3'd4;
    localparam S_END   = 3'd5;

    reg [2:0] state;
    reg repair_en;

    assign busy = (state != S_IDLE) && (state != S_END);

    wire bist_we, bist_re, bist_done, bist_fail;
    wire [7:0] bist_addr, bist_din, repaired_dout;
    wire cmp_valid;
    wire [7:0] cmp_expected;
    wire [2:0] cmp_element;

    wire ctl_reset = reset || (state == S_CLEAR) || (state == S_RESET);

    mbist_march_c_minus_low_power controller (
        .clk(clk),
        .reset(ctl_reset),
        .start(state == S_START),
        .we(bist_we),
        .re(bist_re),
        .addr(bist_addr),
        .din(bist_din),
        .dout(repaired_dout),
        .done(bist_done),
        .fail(bist_fail),
        .error_count(),
        .first_fail_addr(),
        .cmp_valid(cmp_valid),
        .cmp_expected(cmp_expected),
        .cmp_element(cmp_element)
    );

    assign mem_we   = busy ? bist_we   : user_we;
    assign mem_re   = busy ? bist_re   : user_re;
    assign mem_addr = busy ? bist_addr : user_addr;
    assign mem_din  = busy ? bist_din  : user_din;

    assign user_dout = repaired_dout;

    wire [NUM_SPARES-1:0]   entry_valid;
    wire [NUM_SPARES*8-1:0] entry_addr;
    wire [NUM_SPARES*8-1:0] entry_syndrome;
    wire [NUM_SPARES*5-1:0] entry_elements;
    wire overflow;

    mbist_fault_log #(.NUM_SPARES(NUM_SPARES)) fault_log (
        .clk(clk),
        .clear(reset || (state == S_CLEAR)),
        .capture_en(!repair_en),
        .cmp_valid(cmp_valid),
        .cmp_addr(bist_addr),
        .cmp_expected(cmp_expected),
        .cmp_observed(repaired_dout),
        .cmp_element(cmp_element),
        .entry_valid(entry_valid),
        .entry_addr(entry_addr),
        .entry_syndrome(entry_syndrome),
        .entry_elements(entry_elements),
        .entry_count(log_count),
        .overflow(overflow)
    );

    mbist_spare_repair #(.NUM_SPARES(NUM_SPARES)) repair (
        .clk(clk),
        .repair_en(repair_en),
        .entry_valid(entry_valid),
        .entry_addr(entry_addr),
        .we(mem_we),
        .re(mem_re),
        .addr(mem_addr),
        .din(mem_din),
        .mem_dout(mem_dout),
        .dout(repaired_dout)
    );

    integer i;

    always @(*) begin
        log_valid    = 1'b0;
        log_addr     = 8'h00;
        log_syndrome = 8'h00;
        log_elements = 5'h00;
        for (i = 0; i < NUM_SPARES; i = i + 1) begin
            if (log_index == i) begin
                log_valid    = entry_valid[i];
                log_addr     = entry_addr[i*8 +: 8];
                log_syndrome = entry_syndrome[i*8 +: 8];
                log_elements = entry_elements[i*5 +: 5];
            end
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            state        <= S_IDLE;
            repair_en    <= 1'b0;
            done         <= 1'b0;
            pass         <= 1'b0;
            repaired     <= 1'b0;
            unrepairable <= 1'b0;
        end
        else begin
            case (state)
                S_IDLE, S_END: begin
                    if (start) begin
                        state        <= S_CLEAR;
                        repair_en    <= 1'b0;
                        done         <= 1'b0;
                        pass         <= 1'b0;
                        repaired     <= 1'b0;
                        unrepairable <= 1'b0;
                    end
                end

                S_CLEAR, S_RESET: state <= S_START;

                S_START: state <= S_RUN;

                S_RUN: begin
                    if (bist_done) begin
                        if (!bist_fail) begin
                            state    <= S_END;
                            done     <= 1'b1;
                            pass     <= 1'b1;
                            repaired <= repair_en;
                        end
                        else if (!repair_en && !overflow) begin
                            repair_en <= 1'b1;
                            state     <= S_RESET;
                        end
                        else begin
                            state        <= S_END;
                            done         <= 1'b1;
                            unrepairable <= 1'b1;
                        end
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
