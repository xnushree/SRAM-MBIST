
`timescale 1ns / 1ps

module sram_256x8_multi_fault #(

    // Fault instance 0: SA0 at address 42, bit 0
    parameter F0_ENABLE = 1,
    parameter [7:0] F0_ADDR = 8'd42,
    parameter integer F0_BIT = 0,
    parameter integer F0_TYPE = 0,

    // Fault instance 1: SA1 at address 128, bit 0
    parameter F1_ENABLE = 1,
    parameter [7:0] F1_ADDR = 8'd128,
    parameter integer F1_BIT = 0,
    parameter integer F1_TYPE = 1,

    // Fault instance 2: STR at address 173, bit 0
    parameter F2_ENABLE = 1,
    parameter [7:0] F2_ADDR = 8'd173,
    parameter integer F2_BIT = 0,
    parameter integer F2_TYPE = 2,

    // Fault instance 3: STF at address 224, bit 0
    parameter F3_ENABLE = 1,
    parameter [7:0] F3_ADDR = 8'd224,
    parameter integer F3_BIT = 0,
    parameter integer F3_TYPE = 3,

    // Fault instances 4 and 5: different faults at address 100
    parameter F4_ENABLE = 1,
    parameter [7:0] F4_ADDR = 8'd100,
    parameter integer F4_BIT = 0,
    parameter integer F4_TYPE = 0,

    parameter F5_ENABLE = 1,
    parameter [7:0] F5_ADDR = 8'd100,
    parameter integer F5_BIT = 1,
    parameter integer F5_TYPE = 1,

    // Fault instances 6 and 7: SA0 at separate addresses
    parameter F6_ENABLE = 1,
    parameter [7:0] F6_ADDR = 8'd50,
    parameter integer F6_BIT = 0,
    parameter integer F6_TYPE = 0,

    parameter F7_ENABLE = 1,
    parameter [7:0] F7_ADDR = 8'd150,
    parameter integer F7_BIT = 0,
    parameter integer F7_TYPE = 0,

    // Fault instances 8 and 9: STF on two bits at address 200
    parameter F8_ENABLE = 1,
    parameter [7:0] F8_ADDR = 8'd200,
    parameter integer F8_BIT = 2,
    parameter integer F8_TYPE = 3,

    parameter F9_ENABLE = 1,
    parameter [7:0] F9_ADDR = 8'd200,
    parameter integer F9_BIT = 5,
    parameter integer F9_TYPE = 3

)(
    input wire clk,
    input wire we,
    input wire re,
    input wire [7:0] addr,
    input wire [7:0] din,
    output reg [7:0] dout
);

    reg [7:0] mem [0:255];
    reg [7:0] write_value;

    // Construct the combined fault-affected write data.
    always @(*) begin
        write_value = din;

        if (F0_ENABLE && addr == F0_ADDR) begin
            case (F0_TYPE)
                0: write_value[F0_BIT] = 1'b0;
                1: write_value[F0_BIT] = 1'b1;
                2: if (mem[addr][F0_BIT] == 1'b0 &&
                       din[F0_BIT] == 1'b1)
                       write_value[F0_BIT] = 1'b0;
                3: if (mem[addr][F0_BIT] == 1'b1 &&
                       din[F0_BIT] == 1'b0)
                       write_value[F0_BIT] = 1'b1;
            endcase
        end

        if (F1_ENABLE && addr == F1_ADDR) begin
            case (F1_TYPE)
                0: write_value[F1_BIT] = 1'b0;
                1: write_value[F1_BIT] = 1'b1;
                2: if (mem[addr][F1_BIT] == 1'b0 &&
                       din[F1_BIT] == 1'b1)
                       write_value[F1_BIT] = 1'b0;
                3: if (mem[addr][F1_BIT] == 1'b1 &&
                       din[F1_BIT] == 1'b0)
                       write_value[F1_BIT] = 1'b1;
            endcase
        end

        if (F2_ENABLE && addr == F2_ADDR) begin
            case (F2_TYPE)
                0: write_value[F2_BIT] = 1'b0;
                1: write_value[F2_BIT] = 1'b1;
                2: if (mem[addr][F2_BIT] == 1'b0 &&
                       din[F2_BIT] == 1'b1)
                       write_value[F2_BIT] = 1'b0;
                3: if (mem[addr][F2_BIT] == 1'b1 &&
                       din[F2_BIT] == 1'b0)
                       write_value[F2_BIT] = 1'b1;
            endcase
        end

        if (F3_ENABLE && addr == F3_ADDR) begin
            case (F3_TYPE)
                0: write_value[F3_BIT] = 1'b0;
                1: write_value[F3_BIT] = 1'b1;
                2: if (mem[addr][F3_BIT] == 1'b0 &&
                       din[F3_BIT] == 1'b1)
                       write_value[F3_BIT] = 1'b0;
                3: if (mem[addr][F3_BIT] == 1'b1 &&
                       din[F3_BIT] == 1'b0)
                       write_value[F3_BIT] = 1'b1;
            endcase
        end

        if (F4_ENABLE && addr == F4_ADDR) begin
            case (F4_TYPE)
                0: write_value[F4_BIT] = 1'b0;
                1: write_value[F4_BIT] = 1'b1;
                2: if (mem[addr][F4_BIT] == 1'b0 &&
                       din[F4_BIT] == 1'b1)
                       write_value[F4_BIT] = 1'b0;
                3: if (mem[addr][F4_BIT] == 1'b1 &&
                       din[F4_BIT] == 1'b0)
                       write_value[F4_BIT] = 1'b1;
            endcase
        end

        if (F5_ENABLE && addr == F5_ADDR) begin
            case (F5_TYPE)
                0: write_value[F5_BIT] = 1'b0;
                1: write_value[F5_BIT] = 1'b1;
                2: if (mem[addr][F5_BIT] == 1'b0 &&
                       din[F5_BIT] == 1'b1)
                       write_value[F5_BIT] = 1'b0;
                3: if (mem[addr][F5_BIT] == 1'b1 &&
                       din[F5_BIT] == 1'b0)
                       write_value[F5_BIT] = 1'b1;
            endcase
        end

        if (F6_ENABLE && addr == F6_ADDR) begin
            case (F6_TYPE)
                0: write_value[F6_BIT] = 1'b0;
                1: write_value[F6_BIT] = 1'b1;
                2: if (mem[addr][F6_BIT] == 1'b0 &&
                       din[F6_BIT] == 1'b1)
                       write_value[F6_BIT] = 1'b0;
                3: if (mem[addr][F6_BIT] == 1'b1 &&
                       din[F6_BIT] == 1'b0)
                       write_value[F6_BIT] = 1'b1;
            endcase
        end

        if (F7_ENABLE && addr == F7_ADDR) begin
            case (F7_TYPE)
                0: write_value[F7_BIT] = 1'b0;
                1: write_value[F7_BIT] = 1'b1;
                2: if (mem[addr][F7_BIT] == 1'b0 &&
                       din[F7_BIT] == 1'b1)
                       write_value[F7_BIT] = 1'b0;
                3: if (mem[addr][F7_BIT] == 1'b1 &&
                       din[F7_BIT] == 1'b0)
                       write_value[F7_BIT] = 1'b1;
            endcase
        end

        if (F8_ENABLE && addr == F8_ADDR) begin
            case (F8_TYPE)
                0: write_value[F8_BIT] = 1'b0;
                1: write_value[F8_BIT] = 1'b1;
                2: if (mem[addr][F8_BIT] == 1'b0 &&
                       din[F8_BIT] == 1'b1)
                       write_value[F8_BIT] = 1'b0;
                3: if (mem[addr][F8_BIT] == 1'b1 &&
                       din[F8_BIT] == 1'b0)
                       write_value[F8_BIT] = 1'b1;
            endcase
        end

        if (F9_ENABLE && addr == F9_ADDR) begin
            case (F9_TYPE)
                0: write_value[F9_BIT] = 1'b0;
                1: write_value[F9_BIT] = 1'b1;
                2: if (mem[addr][F9_BIT] == 1'b0 &&
                       din[F9_BIT] == 1'b1)
                       write_value[F9_BIT] = 1'b0;
                3: if (mem[addr][F9_BIT] == 1'b1 &&
                       din[F9_BIT] == 1'b0)
                       write_value[F9_BIT] = 1'b1;
            endcase
        end
    end

    // Synchronous SRAM operation
    always @(posedge clk) begin
        if (we) begin
            mem[addr] <= write_value;
        end
        else if (re) begin
            dout <= mem[addr];
        end
    end

endmodule
