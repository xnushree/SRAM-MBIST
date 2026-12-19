
`timescale 1ns / 1ps

module tb_mbist_march_c_minus_SA1;

    reg clk;
    reg reset;
    reg start;

    wire we;
    wire re;
    wire [7:0] addr;
    wire [7:0] din;
    wire [7:0] dout;

    wire done;
    wire fail;

    wire [10:0] error_count;
    wire [7:0] first_fail_addr;

    integer read_count;
    integer write_count;
    integer mismatch_count;
    integer unique_fault_count;

    // Tracks distinct faulty addresses
    reg [255:0] fault_address_bitmap;

    // Clock generation: 10 ns period
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // March C- controller
    mbist_march_c_minus dut (
        .clk(clk),
        .reset(reset),
        .start(start),

        .we(we),
        .re(re),
        .addr(addr),
        .din(din),
        .dout(dout),

        .done(done),
        .fail(fail),

        .error_count(error_count),
        .first_fail_addr(first_fail_addr)
    );

    // SA1 fault-injected SRAM
    sram_256x8_fault #(
        .FAULT_ENABLE(1),
        .FAULT_ADDR(8'd42),
        .FAULT_BIT(0),
        .FAULT_TYPE(1)
    ) memory (
        .clk(clk),
        .we(we),
        .re(re),
        .addr(addr),
        .din(din),
        .dout(dout)
    );

    // Operation counting and unique-address tracking
    always @(posedge clk) begin

        if (!reset) begin

            if (we)
                write_count = write_count + 1;

            if (re)
                read_count = read_count + 1;

            // M1: Expect 00
            // M2: Expect FF
            // M3: Expect 00
            // M4: Expect FF
            // M5: Expect 00

            if ((dut.state == 5'd3 && dout != 8'h00) ||
                (dut.state == 5'd6 && dout != 8'hFF) ||
                (dut.state == 5'd9 && dout != 8'h00) ||
                (dut.state == 5'd12 && dout != 8'hFF) ||
                (dut.state == 5'd15 && dout != 8'h00)) begin

                mismatch_count = mismatch_count + 1;

                if (!fault_address_bitmap[addr]) begin

                    fault_address_bitmap[addr] = 1'b1;
                    unique_fault_count = unique_fault_count + 1;

                end

            end

        end

    end

    // Main experiment
    initial begin

        reset = 1'b1;
        start = 1'b0;

        read_count = 0;
        write_count = 0;
        mismatch_count = 0;
        unique_fault_count = 0;

        fault_address_bitmap = 256'b0;

        // Apply reset
        repeat (3) @(posedge clk);

        @(negedge clk);
        reset = 1'b0;

        // Start MBIST
        @(negedge clk);
        start = 1'b1;

        @(negedge clk);
        start = 1'b0;

        // Wait for complete test
        wait(done == 1'b1);
        #1;

        // Display results
        $display("----------------------------------------");
        $display("    MARCH C- SA1 FAULT RESULTS");
        $display("----------------------------------------");

        $display("Fault Type          = SA1");
        $display("Fault Address       = 42");
        $display("Fault Bit           = 0");

        $display("Reads               = %0d", read_count);
        $display("Writes              = %0d", write_count);

        $display("Total Operations    = %0d",
                 read_count + write_count);

        $display("Error Count         = %0d", error_count);
        $display("Testbench Mismatches= %0d", mismatch_count);

        $display("Unique Fault Addresses = %0d",
                 unique_fault_count);

        $display("First Fault Address = %0d",
                 first_fail_addr);

        $display("DONE = %b", done);
        $display("FAIL = %b", fail);

        $display("----------------------------------------");

        // Verify expected SA1 detection
        if (done &&
            fail &&
            read_count == 1280 &&
            write_count == 1280 &&
            error_count == 3 &&
            mismatch_count == 3 &&
            unique_fault_count == 1 &&
            first_fail_addr == 8'd42) begin

            $display("MARCH C- SA1 FAULT TEST: PASS");

        end

        else begin

            $display("MARCH C- SA1 FAULT TEST: FAIL");

        end

        $display("----------------------------------------");

        #20;
        $finish;

    end

    // Timeout protection
    initial begin

        #100000;

        $display("ERROR: Simulation timeout!");
        $finish;

    end

endmodule
