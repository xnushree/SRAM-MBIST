`timescale 1ns / 1ps

// Word-level redundancy. Accesses to a logged faulty address are served by a
// spare register word. Read latency matches the synchronous SRAM (1 cycle).
// The main SRAM is external, so its connections are unchanged.
module mbist_spare_repair #(
    parameter NUM_SPARES = 8
)(
    input  wire clk,
    input  wire repair_en,

    input  wire [NUM_SPARES-1:0]   entry_valid,
    input  wire [NUM_SPARES*8-1:0] entry_addr,

    input  wire we,
    input  wire re,
    input  wire [7:0] addr,
    input  wire [7:0] din,

    input  wire [7:0] mem_dout,
    output wire [7:0] dout
);

    reg [7:0] spare [0:NUM_SPARES-1];
    reg [7:0] spare_q;
    reg       hit_q;

    reg [NUM_SPARES-1:0] match;
    reg [7:0] selected;
    integer i;

    always @(*) begin
        selected = 8'h00;
        for (i = 0; i < NUM_SPARES; i = i + 1) begin
            match[i] = repair_en && entry_valid[i] &&
                       (entry_addr[i*8 +: 8] == addr);
            if (match[i])
                selected = selected | spare[i];
        end
    end

    integer k;

    always @(posedge clk) begin
        if (we) begin
            for (k = 0; k < NUM_SPARES; k = k + 1)
                if (match[k])
                    spare[k] <= din;
        end
        else if (re) begin
            hit_q   <= |match;
            spare_q <= selected;
        end
    end

    assign dout = (repair_en && hit_q) ? spare_q : mem_dout;

endmodule
