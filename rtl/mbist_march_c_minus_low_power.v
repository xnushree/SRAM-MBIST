
`timescale 1ns / 1ps

module mbist_march_c_minus_low_power #(
    parameter UNMASK_INTERVAL = 16,
    parameter UNMASK_DURATION = 1
) (

    input wire clk,
    input wire reset,
    input wire start,

    // SRAM interface
    output reg we,
    output reg re,
    output wire [7:0] addr,
    output wire [7:0] din,
    input wire [7:0] dout,

    // MBIST status
    output reg done,
    output reg fail,

    // Fault monitoring
    output reg [10:0] error_count,
    output reg [7:0] first_fail_addr,

    // Diagnosis interface (valid during COMPARE states)
    output wire cmp_valid,
    output wire [7:0] cmp_expected,
    output wire [2:0] cmp_element
);

    // FSM states
    localparam IDLE       = 5'd0;
    localparam M0_WRITE   = 5'd1;

    localparam M1_READ    = 5'd2;
    localparam M1_COMPARE = 5'd3;
    localparam M1_WRITE   = 5'd4;

    localparam M2_READ    = 5'd5;
    localparam M2_COMPARE = 5'd6;
    localparam M2_WRITE   = 5'd7;

    localparam M3_READ    = 5'd8;
    localparam M3_COMPARE = 5'd9;
    localparam M3_WRITE   = 5'd10;

    localparam M4_READ    = 5'd11;
    localparam M4_COMPARE = 5'd12;
    localparam M4_WRITE   = 5'd13;

    localparam M5_READ    = 5'd14;
    localparam M5_COMPARE = 5'd15;

    localparam FINISHED   = 5'd16;

    reg [4:0] state;
    reg [7:0] address;

    // =====================================================
    // DATA ISOLATION
    // =====================================================

    reg [7:0] din_hold;
    
    // PERIODIC DATA UNMASKING CONTROL
    reg [15:0] unmask_counter;
    reg [15:0] unmask_duration_counter;
    reg unmask_active;
    reg unmask_pending;

    assign addr = address;

    // Observation-only signals for the diagnosis logic.
    assign cmp_valid = (state == M1_COMPARE) || (state == M2_COMPARE) ||
                       (state == M3_COMPARE) || (state == M4_COMPARE) ||
                       (state == M5_COMPARE);

    assign cmp_expected = ((state == M2_COMPARE) || (state == M4_COMPARE))
                          ? 8'hFF : 8'h00;

    assign cmp_element = (state == M1_COMPARE) ? 3'd1 :
                         (state == M2_COMPARE) ? 3'd2 :
                         (state == M3_COMPARE) ? 3'd3 :
                         (state == M4_COMPARE) ? 3'd4 :
                         (state == M5_COMPARE) ? 3'd5 : 3'd0;

    // Periodic data-bus release.
    // din_hold always retains the March write data. During an active
    // release window, 8'h00 is exposed only when SRAM write enable is low.
    assign din = (unmask_active && !we) ? 8'h00 : din_hold;

    // =====================================================
    // SWITCHING ACTIVITY MONITORING REGISTERS
    // =====================================================

    // Previous sampled signal values
    reg [7:0] prev_addr;
    reg [7:0] prev_din;
    reg [7:0] prev_dout;

    reg prev_we;
    reg prev_re;

    // Indicates whether a valid read result has been sampled
    reg prev_dout_valid;

    // Individual transition counters
    reg [15:0] addr_transition_count;
    reg [15:0] din_transition_count;
    reg [15:0] dout_transition_count;
    reg [15:0] we_transition_count;
    reg [15:0] re_transition_count;

    // Combined transition counter
    reg [31:0] total_transition_count;

    // =====================================================
    // FUNCTION: COUNT BIT TRANSITIONS
    // =====================================================

    function [3:0] count_bit_transitions;

        input [7:0] value;
        integer bit_index;

        begin

            count_bit_transitions = 4'd0;

            for (bit_index = 0; bit_index < 8;
                 bit_index = bit_index + 1) begin

                count_bit_transitions =
                    count_bit_transitions + value[bit_index];

            end

        end

    endfunction

    // =====================================================
    // SRAM CONTROL SIGNALS
    // =====================================================

    always @(*) begin

        we = 1'b0;
        re = 1'b0;

        case (state)

            M0_WRITE,
            M1_WRITE,
            M2_WRITE,
            M3_WRITE,
            M4_WRITE: begin

                we = 1'b1;

            end

            M1_READ,
            M2_READ,
            M3_READ,
            M4_READ,
            M5_READ: begin

                re = 1'b1;

            end

            default: begin

                we = 1'b0;
                re = 1'b0;

            end

        endcase

    end

    // =====================================================
    // DATA ISOLATION CONTROL
    // =====================================================

    always @(posedge clk) begin

        if (reset) begin

            din_hold <= 8'h00;

        end

        else begin

            case (state)

                M1_COMPARE,
                M3_COMPARE: begin

                    din_hold <= 8'hFF;

                end

                M2_COMPARE,
                M4_COMPARE: begin

                    din_hold <= 8'h00;

                end

                default: begin

                    din_hold <= din_hold;

                end

            endcase

        end

    end

    // =====================================================
    // PERIODIC DATA UNMASKING CONTROL
    // =====================================================

    // The interval counter schedules a release event. If the event is
    // scheduled outside a READ state, it remains pending until the next
    // READ state, whose following COMPARE cycle is a safe non-write window.
    // The release changes only the externally visible din bus; din_hold,
    // which supplies all SRAM write data, is never modified by this logic.

    always @(posedge clk) begin

        if (reset) begin

            unmask_counter          <= 16'd0;
            unmask_duration_counter <= 16'd0;
            unmask_active           <= 1'b0;
            unmask_pending          <= 1'b0;

        end

        else if ((state == IDLE) && start) begin

            unmask_counter          <= 16'd0;
            unmask_duration_counter <= 16'd0;
            unmask_active           <= 1'b0;
            unmask_pending          <= 1'b0;

        end

        else if ((state == IDLE) || (state == FINISHED)) begin

            unmask_counter          <= 16'd0;
            unmask_duration_counter <= 16'd0;
            unmask_active           <= 1'b0;
            unmask_pending          <= 1'b0;

        end

        else begin

            // Maintain an active release window for the configured
            // number of clock cycles. The output mux independently
            // guarantees that write data is never unmasked.
            if (unmask_active) begin

                if (unmask_duration_counter >= (UNMASK_DURATION - 1)) begin

                    unmask_active           <= 1'b0;
                    unmask_duration_counter <= 16'd0;

                end

                else begin

                    unmask_duration_counter <=
                        unmask_duration_counter + 1'b1;

                end

            end

            // Count active MBIST cycles until the next event. Pause
            // while an event is pending or a release window is active.
            if (!unmask_pending && !unmask_active) begin

                if (unmask_counter >= (UNMASK_INTERVAL - 1)) begin

                    unmask_counter <= 16'd0;
                    unmask_pending <= 1'b1;

                end

                else begin

                    unmask_counter <= unmask_counter + 1'b1;

                end

            end

            // Activate only on a READ state. The FSM advances to the
            // corresponding COMPARE state on this same clock edge, so
            // the one-cycle default release is visible in COMPARE.
            // WRITE states are never selected as release windows.
            if (unmask_pending && !unmask_active) begin

                case (state)

                    M1_READ,
                    M2_READ,
                    M3_READ,
                    M4_READ,
                    M5_READ: begin

                        unmask_active           <= 1'b1;
                        unmask_pending          <= 1'b0;
                        unmask_duration_counter <= 16'd0;

                    end

                    default: begin
                        // Keep the release pending until a READ state.
                    end

                endcase

            end

        end

    end

    // =====================================================
    // SWITCHING ACTIVITY MONITORING
    // =====================================================

    always @(posedge clk) begin

        if (reset) begin

            // Reset previous sampled values
            prev_addr <= 8'h00;
            prev_din  <= 8'h00;
            prev_dout <= 8'h00;

            prev_we <= 1'b0;
            prev_re <= 1'b0;

            prev_dout_valid <= 1'b0;

            // Reset individual counters
            addr_transition_count <= 16'd0;
            din_transition_count  <= 16'd0;
            dout_transition_count <= 16'd0;

            we_transition_count <= 16'd0;
            re_transition_count <= 16'd0;

            // Reset total counter
            total_transition_count <= 32'd0;

        end

        else if ((state == IDLE) && start) begin

            // Initialize measurement reference values
            prev_addr <= addr;
            prev_din  <= din;

            prev_dout <= 8'h00;

            prev_we <= we;
            prev_re <= re;

            prev_dout_valid <= 1'b0;

            // Start fresh activity measurement
            addr_transition_count <= 16'd0;
            din_transition_count  <= 16'd0;
            dout_transition_count <= 16'd0;

            we_transition_count <= 16'd0;
            re_transition_count <= 16'd0;

            total_transition_count <= 32'd0;

        end

        else begin

            // Address bus transitions
            addr_transition_count <=
                addr_transition_count +
                count_bit_transitions(addr ^ prev_addr);

            // Input data bus transitions
            din_transition_count <=
                din_transition_count +
                count_bit_transitions(din ^ prev_din);

            // Output data bus transitions
            // Count only after a preceding read cycle
            if (prev_re) begin

                if (prev_dout_valid) begin

                    dout_transition_count <=
                        dout_transition_count +
                        count_bit_transitions(dout ^ prev_dout);

                end

                prev_dout <= dout;
                prev_dout_valid <= 1'b1;

            end

            // Write enable transitions
            we_transition_count <=
                we_transition_count + (we ^ prev_we);

            // Read enable transitions
            re_transition_count <=
                re_transition_count + (re ^ prev_re);

            // Combined switching activity
            total_transition_count <=
                total_transition_count +
                count_bit_transitions(addr ^ prev_addr) +
                count_bit_transitions(din ^ prev_din) +
                ((prev_re && prev_dout_valid) ?
                    count_bit_transitions(dout ^ prev_dout) : 4'd0) +
                (we ^ prev_we) +
                (re ^ prev_re);

            // Update previous sampled values
            prev_addr <= addr;
            prev_din  <= din;

            prev_we <= we;
            prev_re <= re;

        end

    end

    // =====================================================
    // MARCH C- FINITE STATE MACHINE
    // =====================================================

    always @(posedge clk) begin

        if (reset) begin

            state   <= IDLE;
            address <= 8'd0;

            done <= 1'b0;
            fail <= 1'b0;

            error_count <= 11'd0;
            first_fail_addr <= 8'd0;

        end

        else begin

            case (state)

                // IDLE
                IDLE: begin

                    if (start) begin

                        address <= 8'd0;
                        state <= M0_WRITE;

                        done <= 1'b0;
                        fail <= 1'b0;

                        error_count <= 11'd0;
                        first_fail_addr <= 8'd0;

                    end

                end

                // M0: ↑(w0)
                M0_WRITE: begin

                    if (address == 8'd255) begin

                        address <= 8'd0;
                        state <= M1_READ;

                    end

                    else begin

                        address <= address + 1'b1;

                    end

                end

                // M1: ↑(r0,w1)
                M1_READ: begin

                    state <= M1_COMPARE;

                end

                M1_COMPARE: begin

                    if (dout != 8'h00) begin

                        fail <= 1'b1;
                        error_count <= error_count + 1'b1;

                        if (!fail)
                            first_fail_addr <= address;

                    end

                    state <= M1_WRITE;

                end

                M1_WRITE: begin

                    if (address == 8'd255) begin

                        address <= 8'd0;
                        state <= M2_READ;

                    end

                    else begin

                        address <= address + 1'b1;
                        state <= M1_READ;

                    end

                end

                // M2: ↑(r1,w0)
                M2_READ: begin

                    state <= M2_COMPARE;

                end

                M2_COMPARE: begin

                    if (dout != 8'hFF) begin

                        fail <= 1'b1;
                        error_count <= error_count + 1'b1;

                        if (!fail)
                            first_fail_addr <= address;

                    end

                    state <= M2_WRITE;

                end

                M2_WRITE: begin

                    if (address == 8'd255) begin

                        address <= 8'd255;
                        state <= M3_READ;

                    end

                    else begin

                        address <= address + 1'b1;
                        state <= M2_READ;

                    end

                end

                // M3: ↓(r0,w1)
                M3_READ: begin

                    state <= M3_COMPARE;

                end

                M3_COMPARE: begin

                    if (dout != 8'h00) begin

                        fail <= 1'b1;
                        error_count <= error_count + 1'b1;

                        if (!fail)
                            first_fail_addr <= address;

                    end

                    state <= M3_WRITE;

                end

                M3_WRITE: begin

                    if (address == 8'd0) begin

                        address <= 8'd255;
                        state <= M4_READ;

                    end

                    else begin

                        address <= address - 1'b1;
                        state <= M3_READ;

                    end

                end

                // M4: ↓(r1,w0)
                M4_READ: begin

                    state <= M4_COMPARE;

                end

                M4_COMPARE: begin

                    if (dout != 8'hFF) begin

                        fail <= 1'b1;
                        error_count <= error_count + 1'b1;

                        if (!fail)
                            first_fail_addr <= address;

                    end

                    state <= M4_WRITE;

                end

                M4_WRITE: begin

                    if (address == 8'd0) begin

                        address <= 8'd0;
                        state <= M5_READ;

                    end

                    else begin

                        address <= address - 1'b1;
                        state <= M4_READ;

                    end

                end

                // M5: ↑(r0)
                M5_READ: begin

                    state <= M5_COMPARE;

                end

                M5_COMPARE: begin

                    if (dout != 8'h00) begin

                        fail <= 1'b1;
                        error_count <= error_count + 1'b1;

                        if (!fail)
                            first_fail_addr <= address;

                    end

                    if (address == 8'd255) begin

                        state <= FINISHED;

                    end

                    else begin

                        address <= address + 1'b1;
                        state <= M5_READ;

                    end

                end

                // FINISHED
                FINISHED: begin

                    done <= 1'b1;
                    state <= FINISHED;

                end

                default: begin

                    state <= IDLE;
                    address <= 8'd0;

                end

            endcase

        end

    end

endmodule
