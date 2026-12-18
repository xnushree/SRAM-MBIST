
`timescale 1ns / 1ps

module sram_256x8_fault #(

    parameter FAULT_ENABLE = 1,
    parameter [7:0] FAULT_ADDR = 8'd42,
    parameter integer FAULT_BIT = 0,

    // 0 = Stuck-at-0
    // 1 = Stuck-at-1
    parameter integer FAULT_TYPE = 0

)(

    input wire clk,
    input wire we,
    input wire re,

    input wire [7:0] addr,
    input wire [7:0] din,

    output reg [7:0] dout

);

    // SRAM storage
    reg [7:0] mem [0:255];

    // Selected faulty bit
    localparam [7:0] FAULT_MASK =
        (8'b00000001 << FAULT_BIT);

    always @(posedge clk) begin

        if (we) begin

            if (FAULT_ENABLE && addr == FAULT_ADDR) begin

                case (FAULT_TYPE)

                    // Stuck-at-0
                    0: begin
                        mem[addr] <= din & ~FAULT_MASK;
                    end

                    // Stuck-at-1
                    1: begin
                        mem[addr] <= din | FAULT_MASK;
                    end

                    // Invalid fault type: normal write
                    default: begin
                        mem[addr] <= din;
                    end

                endcase

            end

            else begin

                // Normal SRAM write
                mem[addr] <= din;

            end

        end

        else if (re) begin

            // Synchronous SRAM read
            dout <= mem[addr];

        end

    end

endmodule
