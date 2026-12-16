`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 15.12.2026 15:24:48
// Design Name: 
// Module Name: sram_256x8
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////



module sram_256x8 (
    input wire clk,
    input wire we,
    input wire re,

    input wire [7:0] addr,
    input wire [7:0] din,

    output reg [7:0] dout
);

    reg [7:0] mem [0:255];

    always @(posedge clk) begin

        if (we) 
        begin
            mem[addr] <= din;
        end

        else if (re) 
        begin
            dout <= mem[addr];
        end
        
    end
endmodule

