`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 15.12.2026 15:27:17
// Design Name: 
// Module Name: tb_sram
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module tb_sram;

    reg clk;
    reg we, re;
    reg [7:0] addr;
    reg [7:0] din;
    wire [7:0] dout;

    integer errors;

    // SRAM instantiation
    sram_256x8 DUT (
        .clk(clk),
        .we(we),
        .re(re),
        .addr(addr),
        .din(din),
        .dout(dout)
    );

    // Clock generation: 10 ns
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Test all addresses with one data pattern
    task run_pattern;
        input [7:0] base;

        integer j;
        reg [7:0] expected;

        begin

            // WRITE PHASE
            for (j = 0; j < 256; j = j + 1) begin

                @(negedge clk);
                addr = j;
                din = base ^ j;
                we = 1;
                re = 0;

                @(posedge clk);
                #1;

            end

            // READ PHASE
            for (j = 0; j < 256; j = j + 1) begin

                expected = base ^ j;

                @(negedge clk);
                addr = j;
                we = 0;
                re = 1;

                @(posedge clk);
                #1;

                if (dout !== expected) begin
                    $display(
                        "FAIL: Address=%h Expected=%h Got=%h",
                        addr, expected, dout
                    );
                    errors = errors + 1;
                end

            end

            @(negedge clk);
            re = 0;

        end
    endtask

    // Main test sequence
    initial begin

        we = 0;
        re = 0;
        addr = 0;
        din = 0;
        errors = 0;

        #10;

        $display("Starting SRAM Verification");

        run_pattern(8'h00);
        run_pattern(8'hFF);
        run_pattern(8'hAA);
        run_pattern(8'h55);

        if (errors == 0)
            $display("ALL TESTS PASSED!");
        else
            $display("TESTS FAILED: %0d errors", errors);

        $finish;

    end

endmodule

