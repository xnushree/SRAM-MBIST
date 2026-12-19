`timescale 1ns / 1ps

module tb_mbist_march_c_minus_multi_fault;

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
    integer i;

    reg [255:0] detected_address_bitmap;
    reg [7:0] detected_fault_bits [0:255];

    reg [7:0] expected_data;
    reg [7:0] mismatch_mask;

    reg [255:0] expected_address_bitmap;

    reg [7:0] expected_fault_bits_42;
    reg [7:0] expected_fault_bits_50;
    reg [7:0] expected_fault_bits_100;
    reg [7:0] expected_fault_bits_128;
    reg [7:0] expected_fault_bits_150;
    reg [7:0] expected_fault_bits_173;
    reg [7:0] expected_fault_bits_200;
    reg [7:0] expected_fault_bits_224;

    // Clock generation
    always #5 clk = ~clk;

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

    // SRAM with ten simultaneous fault instances
    sram_256x8_multi_fault fault_sram (
        .clk(clk),
        .we(we),
        .re(re),
        .addr(addr),
        .din(din),
        .dout(dout)
    );

    // Count memory operations
    always @(posedge clk) begin
        if (!reset) begin
            if (we)
                write_count = write_count + 1;

            if (re)
                read_count = read_count + 1;
        end
    end

    // Check data during stable compare states.
    // Falling-edge sampling avoids the rising-edge
    // DUT/SRAM nonblocking-assignment race.
    always @(negedge clk) begin
        if (!reset) begin

            case (dut.state)

                3, 6, 9, 12, 15: begin

                    // Correct March C- expected data:
                    // M1, M3, M5 expect 00
                    // M2, M4 expect FF

                    if ((dut.state == 3) ||
                        (dut.state == 9) ||
                        (dut.state == 15))
                        expected_data = 8'h00;
                    else
                        expected_data = 8'hFF;

                    mismatch_mask = dout ^ expected_data;

                    if (mismatch_mask != 8'h00) begin

                        mismatch_count = mismatch_count + 1;

                        detected_address_bitmap[addr] = 1'b1;

                        detected_fault_bits[addr] =
                            detected_fault_bits[addr] | mismatch_mask;

                        $display(
                            "MISMATCH: Address=%0d Expected=%h Actual=%h Mask=%h",
                            addr, expected_data, dout, mismatch_mask
                        );

                    end
                end

            endcase
        end
    end

    initial begin

        clk = 0;
        reset = 1;
        start = 0;

        read_count = 0;
        write_count = 0;
        mismatch_count = 0;
        unique_fault_count = 0;

        detected_address_bitmap = 256'b0;
        expected_address_bitmap = 256'b0;

        expected_fault_bits_42  = 8'h01;
        expected_fault_bits_50  = 8'h01;
        expected_fault_bits_100 = 8'h03;
        expected_fault_bits_128 = 8'h01;
        expected_fault_bits_150 = 8'h01;
        expected_fault_bits_173 = 8'h01;
        expected_fault_bits_200 = 8'h24;
        expected_fault_bits_224 = 8'h01;

        expected_address_bitmap[42]  = 1'b1;
        expected_address_bitmap[50]  = 1'b1;
        expected_address_bitmap[100] = 1'b1;
        expected_address_bitmap[128] = 1'b1;
        expected_address_bitmap[150] = 1'b1;
        expected_address_bitmap[173] = 1'b1;
        expected_address_bitmap[200] = 1'b1;
        expected_address_bitmap[224] = 1'b1;

        for (i = 0; i < 256; i = i + 1)
            detected_fault_bits[i] = 8'h00;

        $display("========================================");
        $display(" MARCH C- MULTI-FAULT TEST");
        $display(" Ten simultaneous fault instances");
        $display("========================================");

        repeat (3) @(negedge clk);

        reset = 0;

        @(negedge clk);
        start = 1;

        @(negedge clk);
        start = 0;

        wait(done == 1'b1);

        // Allow final monitor updates to settle
        @(negedge clk);

        for (i = 0; i < 256; i = i + 1) begin
            if (detected_address_bitmap[i])
                unique_fault_count = unique_fault_count + 1;
        end

        $display("");
        $display("========== FINAL RESULTS ==========");
        $display("Reads              : %0d", read_count);
        $display("Writes             : %0d", write_count);
        $display("Total operations   : %0d",
                 read_count + write_count);
        $display("Mismatches         : %0d", mismatch_count);
        $display("Unique addresses   : %0d",
                 unique_fault_count);
        $display("Controller errors  : %0d", error_count);
        $display("First fail address : %0d", first_fail_addr);
        $display("DONE               : %b", done);
        $display("FAIL               : %b", fail);

        $display("");
        $display("========== ADDRESS CHECK ==========");

        $display("Address 42  detected bits: %h",
                 detected_fault_bits[42]);
        $display("Address 50  detected bits: %h",
                 detected_fault_bits[50]);
        $display("Address 100 detected bits: %h",
                 detected_fault_bits[100]);
        $display("Address 128 detected bits: %h",
                 detected_fault_bits[128]);
        $display("Address 150 detected bits: %h",
                 detected_fault_bits[150]);
        $display("Address 173 detected bits: %h",
                 detected_fault_bits[173]);
        $display("Address 200 detected bits: %h",
                 detected_fault_bits[200]);
        $display("Address 224 detected bits: %h",
                 detected_fault_bits[224]);

        $display("");
        $display("========== VERIFICATION ==========");

        if ((read_count == 1280) &&
            (write_count == 1280) &&
            (read_count + write_count == 2560) &&
            (mismatch_count > 0) &&
            (unique_fault_count == 8) &&
            (detected_address_bitmap == expected_address_bitmap) &&
            (detected_fault_bits[42] == expected_fault_bits_42) &&
            (detected_fault_bits[50] == expected_fault_bits_50) &&
            (detected_fault_bits[100] == expected_fault_bits_100) &&
            (detected_fault_bits[128] == expected_fault_bits_128) &&
            (detected_fault_bits[150] == expected_fault_bits_150) &&
            (detected_fault_bits[173] == expected_fault_bits_173) &&
            (detected_fault_bits[200] == expected_fault_bits_200) &&
            (detected_fault_bits[224] == expected_fault_bits_224) &&
            (error_count == mismatch_count) &&
            (done == 1'b1) &&
            (fail == 1'b1)) begin

            $display("MULTI-FAULT TEST: PASS");

        end
        else begin

            $display("MULTI-FAULT TEST: FAIL");

        end

        $display("========================================");

        $finish;

    end

endmodule