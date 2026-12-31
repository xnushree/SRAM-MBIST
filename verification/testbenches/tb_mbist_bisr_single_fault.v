`timescale 1ns / 1ps

// One injected fault; override parameters to sweep type, address and bit.
module tb_mbist_bisr_single_fault;

    parameter FAULT_TYPE = 0;       // 0 SA0, 1 SA1, 2 STR, 3 STF
    parameter FAULT_ADDR = 0;
    parameter FAULT_BIT  = 0;

    reg clk = 1'b0;
    reg reset = 1'b1;
    reg start = 1'b0;

    wire [7:0] mem_addr, mem_din, mem_dout;
    wire mem_we, mem_re, done, pass, repaired, unrepairable, log_valid;
    wire [7:0] log_addr, log_syndrome, log_count;

    always #5 clk = ~clk;

    mbist_bisr_top #(.NUM_SPARES(1)) dut (
        .clk(clk), .reset(reset), .start(start),
        .user_we(1'b0), .user_re(1'b0), .user_addr(8'h00), .user_din(8'h00),
        .user_dout(),
        .mem_we(mem_we), .mem_re(mem_re), .mem_addr(mem_addr),
        .mem_din(mem_din), .mem_dout(mem_dout),
        .busy(), .done(done), .pass(pass), .repaired(repaired),
        .unrepairable(unrepairable),
        .log_index(8'd0), .log_valid(log_valid), .log_addr(log_addr),
        .log_syndrome(log_syndrome), .log_elements(), .log_count(log_count)
    );

    sram_256x8_fault #(
        .FAULT_ADDR(FAULT_ADDR),
        .FAULT_BIT(FAULT_BIT),
        .FAULT_TYPE(FAULT_TYPE)
    ) memory (
        .clk(clk), .we(mem_we), .re(mem_re), .addr(mem_addr),
        .din(mem_din), .dout(mem_dout)
    );

    initial begin
        repeat (3) @(negedge clk);
        reset = 1'b0;
        @(negedge clk) start = 1'b1;
        @(negedge clk) start = 1'b0;
        wait (done === 1'b1);
        @(negedge clk);

        if (pass && repaired && !unrepairable && log_count == 1 && log_valid &&
            log_addr == FAULT_ADDR && log_syndrome == (8'h01 << FAULT_BIT))
            $display("SINGLE FAULT TEST: PASS");
        else
            $display("SINGLE FAULT TEST: FAIL type=%0d addr=%0d bit=%0d",
                     FAULT_TYPE, FAULT_ADDR, FAULT_BIT);
        $finish;
    end

    initial begin
        #500000;
        $display("SINGLE FAULT TEST: FAIL (timeout)");
        $finish;
    end

endmodule
