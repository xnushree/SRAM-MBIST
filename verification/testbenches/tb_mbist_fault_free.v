
`timescale 1ns / 1ps

module tb_mbist_fault_free;

    // ------------------------------------------------
    // TESTBENCH SIGNALS
    // ------------------------------------------------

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

    integer write_count;
    integer read_count;
    integer test_cycles;
    integer i;

    // ------------------------------------------------
    // MBIST CONTROLLER
    // ------------------------------------------------

    mbist_controller #(
        .ADDR_WIDTH(8),
        .DATA_WIDTH(8)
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

    // ------------------------------------------------
    // FAULT-FREE SRAM
    // ------------------------------------------------

    sram_256x8_fault #(
        .FAULT_ENABLE(0),
        .FAULT_ADDR(8'd42),
        .FAULT_BIT(0)
    ) dut_sram (

        .clk(clk),
        .we(sram_we),
        .re(sram_re),
        .addr(sram_addr),
        .din(sram_din),
        .dout(sram_dout)
    );

    // ------------------------------------------------
    // CLOCK GENERATION
    // ------------------------------------------------

    always #5 clk = ~clk;

    // ------------------------------------------------
    // PERFORMANCE COUNTERS
    // ------------------------------------------------

    always @(posedge clk) begin

        if (rst) begin

            write_count = 0;
            read_count = 0;
            test_cycles = 0;

        end

        else begin

            if (busy)
                test_cycles = test_cycles + 1;

            if (sram_we)
                write_count = write_count + 1;

            if (sram_re)
                read_count = read_count + 1;

        end

    end

    // ------------------------------------------------
    // MAIN TEST SEQUENCE
    // ------------------------------------------------

    initial begin

        clk = 0;
        rst = 1;
        start = 0;

        $display("====================================");
        $display("     FAULT-FREE SRAM MBIST TEST");
        $display("====================================");

        $display("Fault Injection : DISABLED");
        $display("Memory Size     : 256 x 8");
        $display("Test Patterns   : 00, FF, AA, 55");

        // Reset
        #20;
        rst = 0;

        // Start MBIST
        #10;
        start = 1;

        #10;
        start = 0;

        $display("MBIST started.");

        // Wait for completion or unexpected failure
        wait(done || fail);

        #1;

        $display("------------------------------------");

        // ------------------------------------------------
        // CHECK MBIST STATUS
        // ------------------------------------------------

        if (!done || fail) begin

            $display("ERROR: Fault-free SRAM failed MBIST.");
            $display("DONE = %b", done);
            $display("FAIL = %b", fail);

            $display("FINAL RESULT: FAIL");

            $finish;

        end

        // ------------------------------------------------
        // CHECK OPERATION COUNTS
        // ------------------------------------------------

        $display("MBIST completed successfully.");

        $display("Total Writes : %0d", write_count);
        $display("Total Reads  : %0d", read_count);
        $display("Test Cycles  : %0d", test_cycles);

        if (write_count != 1024 ||
            read_count != 1024) begin

            $display("ERROR: Incorrect operation counts.");
            $display("FINAL RESULT: FAIL");

            $finish;

        end

        // ------------------------------------------------
        // VERIFY FINAL SRAM CONTENTS
        // ------------------------------------------------

        $display("------------------------------------");
        $display("Checking all SRAM locations...");

        for (i = 0; i < 256; i = i + 1) begin

            if (dut_sram.mem[i] !== 8'h55) begin

                $display("ERROR at address: %0d", i);
                $display("Actual data: %h", dut_sram.mem[i]);

                $display("FINAL RESULT: FAIL");

                $finish;

            end

        end

        // ------------------------------------------------
        // FINAL RESULT
        // ------------------------------------------------

        $display("------------------------------------");
        $display("All 256 locations verified.");
        $display("No false-positive failure detected.");
        $display("MBIST STATUS: PASS");
        $display("FINAL RESULT: PASS");

        $display("====================================");

        #20;
        $finish;

    end

    // ------------------------------------------------
    // SIMULATION TIMEOUT
    // ------------------------------------------------

    initial begin

        #1000000;

        $display("ERROR: Simulation timeout!");
        $finish;

    end

endmodule
