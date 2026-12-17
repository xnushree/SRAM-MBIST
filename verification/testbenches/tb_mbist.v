
`timescale 1ns / 1ps

module tb_mbist;

    // -----------------------------------------
    // TESTBENCH SIGNALS
    // -----------------------------------------

    reg clk;
    reg rst;
    reg start;

    wire sram_we;
    wire sram_re;

    wire [7:0] sram_addr;
    wire [7:0] sram_din;
    wire [7:0] sram_dout;

    wire busy;
    wire done;
    wire fail;

    integer i;
    integer error_count;

    // -----------------------------------------
    // MBIST CONTROLLER INSTANTIATION
    // -----------------------------------------

    mbist_controller #(
        .ADDR_WIDTH(8),
        .DATA_WIDTH(8),
        .TEST_PATTERN(8'hAA)
    ) dut_controller (

        .clk(clk),
        .rst(rst),
        .start(start),

        .sram_dout(sram_dout),

        .sram_we(sram_we),
        .sram_re(sram_re),
        .sram_addr(sram_addr),
        .sram_din(sram_din),

        .busy(busy),
        .done(done),
        .fail(fail)
    );

    // -----------------------------------------
    // SRAM INSTANTIATION
    // -----------------------------------------

    sram_256x8 dut_sram (

        .clk(clk),
        .we(sram_we),
        .re(sram_re),

        .addr(sram_addr),
        .din(sram_din),

        .dout(sram_dout)
    );

    // -----------------------------------------
    // CLOCK GENERATION
    // 10 ns clock period
    // -----------------------------------------

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // -----------------------------------------
    // MAIN TEST SEQUENCE
    // -----------------------------------------

    initial begin

        // Initialize inputs
        rst = 1'b1;
        start = 1'b0;
        error_count = 0;

        $display("");
        $display("====================================");
        $display("       SRAM MBIST VERIFICATION");
        $display("====================================");

        // Apply reset
        #20;
        rst = 1'b0;

        // Start MBIST
        #10;
        start = 1'b1;

        #10;
        start = 1'b0;

        $display("MBIST started.");

        // Wait for completion
        wait(done || fail);

        #1;

        // ---------------------------------
        // CHECK MBIST STATUS
        // ---------------------------------

        if (fail) begin

            $display("MBIST CONTROLLER RESULT: FAIL");
            $display("Failure address: %0d", sram_addr);

            $display("FINAL RESULT: FAIL");

            $finish;

        end

        // ---------------------------------
        // VERIFY ALL MEMORY LOCATIONS
        // ---------------------------------

        if (done) begin

            $display("MBIST controller completed.");
            $display("Checking all 256 SRAM locations...");

            for (i = 0; i < 256; i = i + 1) begin

                if (dut_sram.mem[i] !== 8'hAA) begin

                    error_count = error_count + 1;

                    $display(
                        "ERROR: Address %0d, Expected AA, Actual %h",
                        i,
                        dut_sram.mem[i]
                    );

                end

            end

            // ---------------------------------
            // FINAL RESULT
            // ---------------------------------

            if (error_count == 0) begin

                $display("------------------------------------");
                $display("All 256 memory locations verified.");
                $display("MBIST STATUS: PASS");
                $display("FINAL RESULT: PASS");
                $display("------------------------------------");

            end

            else begin

                $display("------------------------------------");
                $display("Total errors: %0d", error_count);
                $display("FINAL RESULT: FAIL");
                $display("------------------------------------");

            end

        end

        #20;
        $finish;

    end

    // -----------------------------------------
    // SIMULATION TIMEOUT
    // -----------------------------------------

    initial begin

        #30000;

        $display("ERROR: Simulation timeout!");
        $finish;

    end

endmodule
