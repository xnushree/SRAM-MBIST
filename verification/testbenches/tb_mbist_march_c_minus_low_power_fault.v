
`timescale 1ns / 1ps

module tb_mbist_march_c_minus_low_power_fault;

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

    // Observe the controller FSM for verification.
    wire [4:0] state;
    assign state = dut.state;

    integer read_count;
    integer write_count;
    integer mismatch_count;

    integer addr_transitions;
    integer din_transitions;
    integer dout_transitions;
    integer we_transitions;
    integer re_transitions;
    integer total_transitions;

    integer i;
    integer j;
    integer detected_instances;
    integer detected_addresses;
    integer faulty_bits_at_address;
    integer expected_data;

    reg [7:0] prev_addr;
    reg [7:0] prev_din;
    reg [7:0] prev_dout;
    reg prev_we;
    reg prev_re;

    reg measuring;

    // One bit per SRAM address and data bit.
    reg [2047:0] observed_mismatch;

    // Expected injected fault configuration.
    integer fault_addr [0:9];
    integer fault_bit [0:9];
    integer fault_type [0:9];

    reg [9:0] fault_detected;

    // Clock generation
    initial begin
        clk = 1'b0;
    end

    always #5 clk = ~clk;

    // Optimized MBIST controller
    mbist_march_c_minus_low_power dut (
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

    // Existing ten-instance SRAM fault model
    sram_256x8_multi_fault memory (
        .clk(clk),
        .we(we),
        .re(re),
        .addr(addr),
        .din(din),
        .dout(dout)
    );

    // Fault configuration
    initial begin
        fault_addr[0] = 42;
        fault_bit[0]  = 0;
        fault_type[0] = 0;

        fault_addr[1] = 128;
        fault_bit[1]  = 0;
        fault_type[1] = 1;

        fault_addr[2] = 173;
        fault_bit[2]  = 0;
        fault_type[2] = 2;

        fault_addr[3] = 224;
        fault_bit[3]  = 0;
        fault_type[3] = 3;

        fault_addr[4] = 100;
        fault_bit[4]  = 0;
        fault_type[4] = 0;

        fault_addr[5] = 100;
        fault_bit[5]  = 1;
        fault_type[5] = 1;

        fault_addr[6] = 50;
        fault_bit[6]  = 0;
        fault_type[6] = 0;

        fault_addr[7] = 150;
        fault_bit[7]  = 0;
        fault_type[7] = 0;

        fault_addr[8] = 200;
        fault_bit[8]  = 2;
        fault_type[8] = 3;

        fault_addr[9] = 200;
        fault_bit[9]  = 5;
        fault_type[9] = 3;
    end

    // Initialize and monitor the test
    always @(posedge clk) begin

        if (reset) begin
            read_count = 0;
            write_count = 0;
            mismatch_count = 0;

            addr_transitions = 0;
            din_transitions = 0;
            dout_transitions = 0;
            we_transitions = 0;
            re_transitions = 0;

            observed_mismatch = 2048'b0;
            fault_detected = 10'b0;

            measuring = 0;

            prev_addr = addr;
            prev_din = din;
            prev_dout = dout;
            prev_we = we;
            prev_re = re;
        end

        else begin

            if (start)
                measuring = 1;

            if (we)
                write_count = write_count + 1;

            if (re)
                read_count = read_count + 1;

            if (measuring) begin

                // Address transitions
                for (j = 0; j < 8; j = j + 1) begin
                    if (addr[j] !== prev_addr[j])
                        addr_transitions = addr_transitions + 1;
                end

                // DIN transitions
                for (j = 0; j < 8; j = j + 1) begin
                    if (din[j] !== prev_din[j])
                        din_transitions = din_transitions + 1;
                end

                // DOUT transitions
                for (j = 0; j < 8; j = j + 1) begin
                    if (dout[j] !== prev_dout[j])
                        dout_transitions = dout_transitions + 1;
                end

                if (we !== prev_we)
                    we_transitions = we_transitions + 1;

                if (re !== prev_re)
                    re_transitions = re_transitions + 1;

                // Expected data for each comparison state.
                expected_data = -1;

                case (state)
                    5'd3:  expected_data = 0;   // M1_COMPARE
                    5'd6:  expected_data = 255; // M2_COMPARE
                    5'd9:  expected_data = 0;   // M3_COMPARE
                    5'd12: expected_data = 255; // M4_COMPARE
                    5'd15: expected_data = 0;   // M5_COMPARE
                endcase

                // Record every mismatching address and bit.
                if (expected_data >= 0) begin

                    if (dout !== expected_data) begin

                        mismatch_count = mismatch_count + 1;

                        for (j = 0; j < 8; j = j + 1) begin

                            if (dout[j] !== expected_data[j])
                                observed_mismatch[addr * 8 + j] = 1'b1;

                        end

                    end

                end

                prev_addr = addr;
                prev_din = din;
                prev_dout = dout;
                prev_we = we;
                prev_re = re;

            end
        end
    end

    // Main test sequence and report
    initial begin

        reset = 1'b1;
        start = 1'b0;

        read_count = 0;
        write_count = 0;
        mismatch_count = 0;

        addr_transitions = 0;
        din_transitions = 0;
        dout_transitions = 0;
        we_transitions = 0;
        re_transitions = 0;

        total_transitions = 0;
        detected_instances = 0;
        detected_addresses = 0;

        measuring = 0;
        observed_mismatch = 2048'b0;
        fault_detected = 10'b0;

        #20;
        reset = 1'b0;

        #10;
        start = 1'b1;

        #10;
        start = 1'b0;

        wait(done == 1'b1);
        #10;

        measuring = 0;

        $display("");
        $display("================================================");
        $display(" LOW-POWER MARCH C- COMPREHENSIVE FAULT REPORT");
        $display("================================================");

        $display("");
        $display("INDIVIDUAL FAULT INSTANCE RESULTS");

        for (i = 0; i < 10; i = i + 1) begin

            if (observed_mismatch[
                fault_addr[i] * 8 + fault_bit[i]
            ]) begin

                fault_detected[i] = 1'b1;
                detected_instances = detected_instances + 1;

                case (fault_type[i])
                    0: $display(
                        "Address %0d | Bit %0d | SA0 | DETECTED",
                        fault_addr[i], fault_bit[i]
                    );

                    1: $display(
                        "Address %0d | Bit %0d | SA1 | DETECTED",
                        fault_addr[i], fault_bit[i]
                    );

                    2: $display(
                        "Address %0d | Bit %0d | STR | DETECTED",
                        fault_addr[i], fault_bit[i]
                    );

                    3: $display(
                        "Address %0d | Bit %0d | STF | DETECTED",
                        fault_addr[i], fault_bit[i]
                    );
                endcase

            end

            else begin

                case (fault_type[i])
                    0: $display(
                        "Address %0d | Bit %0d | SA0 | NOT DETECTED",
                        fault_addr[i], fault_bit[i]
                    );

                    1: $display(
                        "Address %0d | Bit %0d | SA1 | NOT DETECTED",
                        fault_addr[i], fault_bit[i]
                    );

                    2: $display(
                        "Address %0d | Bit %0d | STR | NOT DETECTED",
                        fault_addr[i], fault_bit[i]
                    );

                    3: $display(
                        "Address %0d | Bit %0d | STF | NOT DETECTED",
                        fault_addr[i], fault_bit[i]
                    );
                endcase

            end

        end

        $display("");
        $display("FAULTY ADDRESS SUMMARY");

        for (i = 0; i < 256; i = i + 1) begin

            faulty_bits_at_address = 0;

            for (j = 0; j < 8; j = j + 1) begin

                if (observed_mismatch[i * 8 + j])
                    faulty_bits_at_address =
                        faulty_bits_at_address + 1;

            end

            if (faulty_bits_at_address > 0) begin

                detected_addresses = detected_addresses + 1;

                $display(
                    "Address %0d : %0d mismatching bit(s)",
                    i, faulty_bits_at_address
                );

            end

        end

        total_transitions = addr_transitions +
                            din_transitions +
                            dout_transitions +
                            we_transitions +
                            re_transitions;

        $display("");
        $display("INJECTED FAULT INSTANCES : 10");
        $display("DETECTED FAULT INSTANCES : %0d",
                 detected_instances);
        $display("DETECTED FAULTY ADDRESSES: %0d",
                 detected_addresses);

        $display("");
        $display("READ OPERATIONS          : %0d", read_count);
        $display("WRITE OPERATIONS         : %0d", write_count);
        $display("TOTAL OPERATIONS         : %0d",
                 read_count + write_count);

        $display("CONTROLLER ERROR COUNT   : %0d", error_count);
        $display("TESTBENCH MISMATCH COUNT : %0d", mismatch_count);
        $display("FIRST FAIL ADDRESS       : %0d", first_fail_addr);

        $display("");
        $display("ADDRESS TRANSITIONS      : %0d", addr_transitions);
        $display("DIN TRANSITIONS          : %0d", din_transitions);
        $display("DOUT TRANSITIONS         : %0d", dout_transitions);
        $display("WE TRANSITIONS           : %0d", we_transitions);
        $display("RE TRANSITIONS           : %0d", re_transitions);
        $display("TOTAL BIT TRANSITIONS    : %0d",
                 total_transitions);

        $display("");
        $display("DONE                     : %b", done);
        $display("FAIL                     : %b", fail);

        if (done && fail &&
            detected_instances == 10 &&
            detected_addresses == 8 &&
            read_count == 1280 &&
            write_count == 1280) begin

            $display("COMPREHENSIVE TEST STATUS: PASS");

        end

        else begin

            $display("COMPREHENSIVE TEST STATUS: FAIL");

        end

        $display("================================================");

        $finish;

    end

    // Simulation timeout
    initial begin

        #100000;

        $display("ERROR: Simulation timeout.");
        $finish;

    end

endmodule