
`timescale 1ns / 1ps

module tb_mbist_fault_SA1;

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

    // MBIST Controller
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

    // SRAM with SA1 fault
    sram_256x8_fault #(
        .FAULT_ENABLE(1),
        .FAULT_ADDR(8'd42),
        .FAULT_BIT(0),
        .FAULT_TYPE(1)
    ) dut_sram (
        .clk(clk),
        .we(sram_we),
        .re(sram_re),
        .addr(sram_addr),
        .din(sram_din),
        .dout(sram_dout)
    );

    // Clock generation
    always #5 clk = ~clk;

    // Performance counters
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

    // Main test sequence
    initial begin

        clk = 0;
        rst = 1;
        start = 0;

        $display("====================================");
        $display("     SRAM SA1 FAULT INJECTION TEST");
        $display("====================================");

        $display("Fault Type    : STUCK-AT-1");
        $display("Fault Address : 42");
        $display("Fault Bit     : 0");

        #20;
        rst = 0;

        #10;
        start = 1;

        #10;
        start = 0;

        $display("MBIST started.");

        wait(done || fail);
        #1;

        $display("------------------------------------");

        if (fail &&
            sram_addr == 8'd42 &&
            sram_din == 8'h00 &&
            sram_dout == 8'h01) begin

            $display("MBIST STATUS : FAIL");
            $display("SA1 fault successfully detected!");

            $display("------------------------------------");
            $display("Fault Address : %0d", sram_addr);
            $display("Expected Data : %h", sram_din);
            $display("Actual Data   : %h", sram_dout);

            $display("------------------------------------");
            $display("Total Writes  : %0d", write_count);
            $display("Total Reads   : %0d", read_count);
            $display("Test Cycles   : %0d", test_cycles);

            $display("------------------------------------");
            $display("FINAL RESULT: PASS");
            $display("SA1 detection verified.");

        end
        else begin

            $display("ERROR: SA1 fault detection verification failed.");

            $display("Done          : %b", done);
            $display("Fail          : %b", fail);
            $display("Address       : %h", sram_addr);
            $display("Expected Data : %h", sram_din);
            $display("Actual Data   : %h", sram_dout);

            $display("FINAL RESULT: FAIL");

        end

        $display("====================================");

        #20;
        $finish;
    end

    // Simulation timeout
    initial begin
        #1000000;
        $display("ERROR: Simulation timeout!");
        $finish;
    end

endmodule
