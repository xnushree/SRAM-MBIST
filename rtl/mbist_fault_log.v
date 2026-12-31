`timescale 1ns / 1ps

// Fault diagnosis log and redundancy analysis.
// One entry per failing word address. Repeated failures at an address are
// merged: failing bits and March elements are OR-ed into the same entry.
// Entry i is assigned to spare word i. If a new failing address arrives when
// all entries are used, "overflow" is set and the memory is unrepairable.
module mbist_fault_log #(
    parameter NUM_SPARES = 8                      // 1 to 255
)(
    input  wire clk,
    input  wire clear,                            // synchronous

    input  wire capture_en,
    input  wire cmp_valid,
    input  wire [7:0] cmp_addr,
    input  wire [7:0] cmp_expected,
    input  wire [7:0] cmp_observed,
    input  wire [2:0] cmp_element,                // March element 1..5

    output reg  [NUM_SPARES-1:0]   entry_valid,
    output reg  [NUM_SPARES*8-1:0] entry_addr,
    output reg  [NUM_SPARES*8-1:0] entry_syndrome,
    output reg  [NUM_SPARES*5-1:0] entry_elements, // bit 0 = M1 ... bit 4 = M5
    output reg  [7:0] entry_count,
    output reg  overflow
);

    wire [7:0] syndrome = cmp_expected ^ cmp_observed;
    wire mismatch = capture_en && cmp_valid && (syndrome != 8'h00);

    reg [4:0] element_bit;
    reg hit;
    integer i;

    always @(*) begin
        case (cmp_element)
            3'd1:    element_bit = 5'b00001;
            3'd2:    element_bit = 5'b00010;
            3'd3:    element_bit = 5'b00100;
            3'd4:    element_bit = 5'b01000;
            3'd5:    element_bit = 5'b10000;
            default: element_bit = 5'b00000;
        endcase

        hit = 1'b0;
        for (i = 0; i < NUM_SPARES; i = i + 1)
            if (entry_valid[i] && entry_addr[i*8 +: 8] == cmp_addr)
                hit = 1'b1;
    end

    integer k;

    always @(posedge clk) begin
        if (clear) begin
            entry_valid    <= {NUM_SPARES{1'b0}};
            entry_addr     <= {NUM_SPARES*8{1'b0}};
            entry_syndrome <= {NUM_SPARES*8{1'b0}};
            entry_elements <= {NUM_SPARES*5{1'b0}};
            entry_count    <= 8'd0;
            overflow       <= 1'b0;
        end
        else if (mismatch) begin
            for (k = 0; k < NUM_SPARES; k = k + 1) begin
                if (entry_valid[k] && entry_addr[k*8 +: 8] == cmp_addr) begin
                    entry_syndrome[k*8 +: 8] <=
                        entry_syndrome[k*8 +: 8] | syndrome;
                    entry_elements[k*5 +: 5] <=
                        entry_elements[k*5 +: 5] | element_bit;
                end
                else if (!hit && entry_count == k) begin
                    entry_valid[k]           <= 1'b1;
                    entry_addr[k*8 +: 8]     <= cmp_addr;
                    entry_syndrome[k*8 +: 8] <= syndrome;
                    entry_elements[k*5 +: 5] <= element_bit;
                    entry_count              <= entry_count + 8'd1;
                end
            end

            if (!hit && entry_count == NUM_SPARES)
                overflow <= 1'b1;
        end
    end

endmodule
