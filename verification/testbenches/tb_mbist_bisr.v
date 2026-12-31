`timescale 1ns / 1ps

// Diagnosis and repair test using the ten-instance multi-fault SRAM.
// FAULTS = 0 : fault-free.  NUM_SPARES < 8 : unrepairable case.
module tb_mbist_bisr;

    parameter NUM_SPARES = 8;
    parameter FAULTS = 1;

    reg clk = 1'b0;
    reg reset = 1'b1;
    reg start = 1'b0;
    reg user_we = 1'b0;
    reg user_re = 1'b0;
    reg [7:0] user_addr = 8'h00;
    reg [7:0] user_din = 8'h00;
    reg [7:0] log_index = 8'h00;

    wire [7:0] user_dout, mem_addr, mem_din, mem_dout;
    wire mem_we, mem_re, busy, done, pass, repaired, unrepairable, log_valid;
    wire [7:0] log_addr, log_syndrome, log_count;
    wire [4:0] log_elements;

    integer errors = 0;
    integer a, p, n;
    reg [7:0] exp_addr [0:7];
    reg [7:0] exp_syn  [0:7];

    always #5 clk = ~clk;

    mbist_bisr_top #(.NUM_SPARES(NUM_SPARES)) dut (
        .clk(clk), .reset(reset), .start(start),
        .user_we(user_we), .user_re(user_re), .user_addr(user_addr),
        .user_din(user_din), .user_dout(user_dout),
        .mem_we(mem_we), .mem_re(mem_re), .mem_addr(mem_addr),
        .mem_din(mem_din), .mem_dout(mem_dout),
        .busy(busy), .done(done), .pass(pass), .repaired(repaired),
        .unrepairable(unrepairable),
        .log_index(log_index), .log_valid(log_valid), .log_addr(log_addr),
        .log_syndrome(log_syndrome), .log_elements(log_elements),
        .log_count(log_count)
    );

    sram_256x8_multi_fault #(
        .F0_ENABLE(FAULTS), .F1_ENABLE(FAULTS), .F2_ENABLE(FAULTS),
        .F3_ENABLE(FAULTS), .F4_ENABLE(FAULTS), .F5_ENABLE(FAULTS),
        .F6_ENABLE(FAULTS), .F7_ENABLE(FAULTS), .F8_ENABLE(FAULTS),
        .F9_ENABLE(FAULTS)
    ) memory (
        .clk(clk), .we(mem_we), .re(mem_re), .addr(mem_addr),
        .din(mem_din), .dout(mem_dout)
    );

    task check;
        input ok;
        input [8*40-1:0] what;
        begin
            if (ok !== 1'b1) begin
                errors = errors + 1;
                $display("CHECK FAILED: %0s", what);
            end
        end
    endtask

    initial begin
        // Expected log order follows first detection during March C-.
        exp_addr[0] = 42;  exp_syn[0] = 8'h01;
        exp_addr[1] = 50;  exp_syn[1] = 8'h01;
        exp_addr[2] = 100; exp_syn[2] = 8'h03;
        exp_addr[3] = 128; exp_syn[3] = 8'h01;
        exp_addr[4] = 150; exp_syn[4] = 8'h01;
        exp_addr[5] = 173; exp_syn[5] = 8'h01;
        exp_addr[6] = 200; exp_syn[6] = 8'h24;
        exp_addr[7] = 224; exp_syn[7] = 8'h01;

        repeat (3) @(negedge clk);
        reset = 1'b0;
        @(negedge clk) start = 1'b1;
        @(negedge clk) start = 1'b0;
        wait (done === 1'b1);
        @(negedge clk);

        $display("NUM_SPARES=%0d FAULTS=%0d", NUM_SPARES, FAULTS);
        $display("pass=%b repaired=%b unrepairable=%b logged=%0d",
                 pass, repaired, unrepairable, log_count);

        for (n = 0; n < log_count; n = n + 1) begin
            log_index = n;
            #1;
            $display("LOG %0d: address=%0d syndrome=%h elements(M5..M1)=%b",
                     n, log_addr, log_syndrome, log_elements);
        end

        if (FAULTS == 0) begin
            check(pass && !repaired && !unrepairable, "fault-free status");
            check(log_count == 0, "fault-free log empty");
        end
        else if (NUM_SPARES < 8) begin
            check(unrepairable && !pass && !repaired, "unrepairable status");
            check(log_count == NUM_SPARES, "log full");
        end
        else begin
            check(pass && repaired && !unrepairable, "repaired status");
            check(log_count == 8, "eight faulty addresses");
            for (n = 0; n < 8; n = n + 1) begin
                // Log order is by detecting element, so search by address.
                p = 0;
                for (a = 0; a < 8; a = a + 1) begin
                    log_index = a;
                    #1;
                    if (log_valid && log_addr == exp_addr[n] &&
                        log_syndrome == exp_syn[n] && log_elements != 0)
                        p = p + 1;
                end
                check(p == 1, "log entry address and syndrome");
            end
        end

        // Functional write/read of every word through the repaired memory.
        if (pass) begin
            for (p = 0; p < 4; p = p + 1) begin
                for (a = 0; a < 256; a = a + 1) begin
                    @(negedge clk);
                    user_we = 1'b1;
                    user_addr = a;
                    user_din = a ^ {p[1:0], p[1:0], p[1:0], p[1:0]};
                end
                @(negedge clk) user_we = 1'b0;
                for (a = 0; a < 256; a = a + 1) begin
                    @(negedge clk);
                    user_re = 1'b1;
                    user_addr = a;
                    @(negedge clk);
                    user_re = 1'b0;
                    check(user_dout ===
                          (a[7:0] ^ {p[1:0], p[1:0], p[1:0], p[1:0]}),
                          "user port data");
                end
            end
        end

        if (errors == 0)
            $display("BISR TEST: PASS");
        else
            $display("BISR TEST: FAIL (%0d errors)", errors);
        $finish;
    end

    initial begin
        #500000;
        $display("BISR TEST: FAIL (timeout)");
        $finish;
    end

endmodule
