
`timescale 1ns / 1ps

module tb_mbist;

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

    integer i;

    integer write_count;
    integer read_count;

    integer count_00;
    integer count_FF;
    integer count_AA;
    integer count_55;

    // ------------------------------------------------
    // MBIST CONTROLLER INSTANTIATION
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
    // SRAM INSTANTIATION
    // ------------------------------------------------

    sram_256x8 dut_sram (

        .clk(clk),
        .we(sram_we),
        .re(sram_re),
        .addr(sram_addr),
        .din(sram_din),
        .dout(sram_dout)
    );

    // ------------------------------------------------
    // CLOCK GENERATION
    // 10 ns clock period
    // ------------------------------------------------

    always #5 clk = ~clk;

    // ------------------------------------------------
    // OPERATION COUNTERS
    // ------------------------------------------------

    always @(posedge clk) begin

        if (!rst) begin

            if (sram_we) begin

                write_count = write_count + 1;

                case (sram_din)

                    8'h00: count_00 = count_00 + 1;
                    8'hFF: count_FF = count_FF + 1;
                    8'hAA: count_AA = count_AA + 1;
                    8'h55: count_55 = count_55 + 1;

                endcase

            end

            if (sram_re)
                read_count = read_count + 1;

        end

    end

    // ------------------------------------------------
    // MAIN TEST SEQUENCE
    // ------------------------------------------------

    initial begin

        // Initialize signals

        clk = 0;
        rst = 1;
        start = 0;

        write_count = 0;
        read_count = 0;

        count_00 = 0;
        count_FF = 0;
        count_AA = 0;
        count_55 = 0;

        $display("====================================");
        $display("     MULTI-PATTERN SRAM MBIST");
        $display("====================================");

        // Apply reset

        #20;
        rst = 0;

        // Start MBIST

        #10;
        start = 1;

        #10;
        start = 0;

        $display("MBIST started.");

        // Wait for completion or failure

        wait(done || fail);

        #1;

        // --------------------------------------------
        // CHECK FAILURE STATUS
        // --------------------------------------------

        if (fail) begin

            $display("------------------------------------");
            $display("MBIST STATUS: FAIL");
            $display("Mismatch detected.");
            $display("Address: %h", sram_addr);
            $display("Expected pattern: %h", sram_din);
            $display("Actual data: %h", sram_dout);
            $display("FINAL RESULT: FAIL");

            $finish;

        end

        // --------------------------------------------
        // CHECK OPERATION COUNTS
        // --------------------------------------------

        $display("------------------------------------");
        $display("MBIST completed.");
        $display("Checking operation counts...");

        $display("Total writes: %0d", write_count);
        $display("Total reads : %0d", read_count);

        $display("Pattern 00 writes: %0d", count_00);
        $display("Pattern FF writes: %0d", count_FF);
        $display("Pattern AA writes: %0d", count_AA);
        $display("Pattern 55 writes: %0d", count_55);

        if (write_count != 1024 ||
            read_count != 1024 ||
            count_00 != 256 ||
            count_FF != 256 ||
            count_AA != 256 ||
            count_55 != 256) begin

            $display("ERROR: Incorrect operation counts.");
            $display("FINAL RESULT: FAIL");

            $finish;

        end

        // --------------------------------------------
        // VERIFY FINAL SRAM CONTENTS
        // --------------------------------------------

        $display("------------------------------------");
        $display("Checking all 256 SRAM locations...");

        for (i = 0; i < 256; i = i + 1) begin

            if (dut_sram.mem[i] !== 8'h55) begin

                $display("ERROR at address %0d", i);
                $display("Expected: 55");
                $display("Actual: %h", dut_sram.mem[i]);

                $display("FINAL RESULT: FAIL");

                $finish;

            end

        end

        // --------------------------------------------
        // FINAL RESULT
        // --------------------------------------------

        $display("------------------------------------");
        $display("All 256 SRAM locations verified.");
        $display("All four patterns completed.");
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
