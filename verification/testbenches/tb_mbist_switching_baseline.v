
`timescale 1ns / 1ps

module tb_mbist_switching_baseline;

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

    // Memory operation counters
    integer read_count;
    integer write_count;

    // Switching activity counters
    integer addr_transitions;
    integer din_transitions;
    integer dout_transitions;
    integer we_transitions;
    integer re_transitions;

    integer total_transitions;

    // Previous sampled values
    reg [7:0] prev_addr;
    reg [7:0] prev_din;
    reg [7:0] prev_dout;

    reg prev_we;
    reg prev_re;

    reg measuring;

    // Count individual bit transitions
    function integer count_bits;
        input [7:0] value;
        integer j;
        begin
            count_bits = 0;

            for (j = 0; j < 8; j = j + 1)
                count_bits = count_bits + value[j];
        end
    endfunction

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

    // SRAM
    sram_256x8 memory (
        .clk(clk),
        .we(we),
        .re(re),
        .addr(addr),
        .din(din),
        .dout(dout)
    );

    // Operation and switching activity measurement
    always @(posedge clk) begin

        // Count actual memory operations at clock edge
        if (!reset) begin

            if (we === 1'b1)
                write_count = write_count + 1;

            if (re === 1'b1)
                read_count = read_count + 1;

        end

        // Sample signals after sequential updates settle
        #1;

        if (measuring) begin

            // Address bus transitions
            if ((^(addr ^ prev_addr)) !== 1'bx)
                addr_transitions =
                    addr_transitions +
                    count_bits(addr ^ prev_addr);

            // Input data bus transitions
            if ((^(din ^ prev_din)) !== 1'bx)
                din_transitions =
                    din_transitions +
                    count_bits(din ^ prev_din);

            // Output data bus transitions
            if ((^(dout ^ prev_dout)) !== 1'bx)
                dout_transitions =
                    dout_transitions +
                    count_bits(dout ^ prev_dout);

            // Write enable transitions
            if ((we ^ prev_we) !== 1'bx)
                we_transitions =
                    we_transitions + (we ^ prev_we);

            // Read enable transitions
            if ((re ^ prev_re) !== 1'bx)
                re_transitions =
                    re_transitions + (re ^ prev_re);

            // Update previous samples
            prev_addr = addr;
            prev_din  = din;
            prev_dout = dout;

            prev_we = we;
            prev_re = re;

            // Stop measurement at completion
            if (done)
                measuring = 1'b0;

        end

    end

    // Main simulation sequence
    initial begin

        reset = 1'b1;
        start = 1'b0;

        measuring = 1'b0;

        read_count = 0;
        write_count = 0;

        addr_transitions = 0;
        din_transitions = 0;
        dout_transitions = 0;
        we_transitions = 0;
        re_transitions = 0;

        total_transitions = 0;

        // Apply reset
        repeat (3) @(posedge clk);

        @(negedge clk);
        reset = 1'b0;

        // Initialize previous signal values
        @(negedge clk);

        prev_addr = addr;
        prev_din  = din;
        prev_dout = dout;

        prev_we = we;
        prev_re = re;

        // Start measurement and MBIST
        measuring = 1'b1;
        start = 1'b1;

        @(negedge clk);
        start = 1'b0;

        // Wait for complete March C- execution
        wait(done == 1'b1);

        #2;

        // Calculate total switching activity
        total_transitions =
            addr_transitions +
            din_transitions +
            dout_transitions +
            we_transitions +
            re_transitions;

        // Display results
        $display("");
        $display("========================================");
        $display(" MARCH C- BASELINE SWITCHING ACTIVITY");
        $display("========================================");

        $display("READ OPERATIONS  = %0d", read_count);
        $display("WRITE OPERATIONS = %0d", write_count);
        $display("TOTAL OPERATIONS = %0d",
                 read_count + write_count);

        $display("----------------------------------------");

        $display("ADDRESS TRANSITIONS = %0d",
                 addr_transitions);

        $display("DIN TRANSITIONS     = %0d",
                 din_transitions);

        $display("DOUT TRANSITIONS    = %0d",
                 dout_transitions);

        $display("WE TRANSITIONS      = %0d",
                 we_transitions);

        $display("RE TRANSITIONS      = %0d",
                 re_transitions);

        $display("----------------------------------------");

        $display("TOTAL BIT TRANSITIONS = %0d",
                 total_transitions);

        $display("----------------------------------------");

        $display("ERROR COUNT = %0d", error_count);
        $display("DONE = %b", done);
        $display("FAIL = %b", fail);

        if (done &&
            !fail &&
            read_count == 1280 &&
            write_count == 1280 &&
            error_count == 0) begin

            $display("BASELINE SWITCHING TEST: PASS");

        end

        else begin

            $display("BASELINE SWITCHING TEST: FAIL");

        end

        $display("========================================");

        #10;
        $finish;

    end

    // Simulation timeout protection
    initial begin

        #100000;

        $display("ERROR: Simulation timeout!");
        $finish;

    end

endmodule
