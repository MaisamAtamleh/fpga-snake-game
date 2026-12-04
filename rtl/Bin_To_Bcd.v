`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <your name 1> , <your name 2>
//
// Module Name: Bin_To_Bcd
// Description: Combinational binary -> 4-digit packed BCD using the double-dabble
//              (shift-and-add-3) algorithm. Handles values 0..9999 (enough for
//              the snake score, which is bounded by the number of interior cells).
//              Output: bcd = {thousands, hundreds, tens, units}.
//////////////////////////////////////////////////////////////////////////////////
module Bin_To_Bcd #(
    parameter WIDTH = 14           // input width (2^14 = 16383 > board cells)
)(
    input  wire [WIDTH-1:0] bin,
    output reg  [15:0]      bcd    // 4 x 4-bit decimal digits
);
    integer i;
    reg [3:0] th, hu, te, un;

    always @(*) begin
        th = 4'd0; hu = 4'd0; te = 4'd0; un = 4'd0;
        for (i = WIDTH-1; i >= 0; i = i - 1) begin
            // add-3 to any digit >= 5 before shifting
            if (th >= 5) th = th + 4'd3;
            if (hu >= 5) hu = hu + 4'd3;
            if (te >= 5) te = te + 4'd3;
            if (un >= 5) un = un + 4'd3;
            // shift left, carrying between digits
            th = {th[2:0], hu[3]};
            hu = {hu[2:0], te[3]};
            te = {te[2:0], un[3]};
            un = {un[2:0], bin[i]};
        end
        bcd = {th, hu, te, un};
    end
endmodule
