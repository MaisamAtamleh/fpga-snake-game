`timescale 1ns/10ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: Seg_7_Display
// Description: 4-digit 7-segment scanner (reused from lab 1). Displays the 16-bit
//              input 'x' as four hex nibbles. In the snake game we feed it BCD
//              nibbles (from Bin_To_Bcd) so it shows a decimal score 0..9999.
//              The decimal point is disabled here for a clean score.
//////////////////////////////////////////////////////////////////////////////////
module Seg_7_Display(
    input  [15:0]    x,
    input            clk,
    input            clr,          // active-high async clear (tie to ~rstn)
    output reg [6:0] a_to_g,
    output reg [3:0] an,
    output wire      dp
);
    wire [1:0] s;
    reg  [3:0] digit;

    reg [19:0] clkdiv = 20'b0;
    assign s  = clkdiv[19:18];     // ~2.6ms per digit, ~10ms full refresh
    assign dp = 1'b1;              // 1 = off (active low). No dot for the score.

    always @(posedge clk)
        case (s)
            0: digit = x[3:0];
            1: digit = x[7:4];
            2: digit = x[11:8];
            3: digit = x[15:12];
            default: digit = x[3:0];
        endcase

    // 7-seg decoder (active low). Bit order: a_to_g = {g,f,e,d,c,b,a}
    always @(*)
        case (digit)
            0: a_to_g = 7'b1000000;
            1: a_to_g = 7'b1111001;
            2: a_to_g = 7'b0100100;
            3: a_to_g = 7'b0110000;
            4: a_to_g = 7'b0011001;
            5: a_to_g = 7'b0010010;
            6: a_to_g = 7'b0000010;
            7: a_to_g = 7'b1111000;
            8: a_to_g = 7'b0000000;
            9: a_to_g = 7'b0010000;
            'hA: a_to_g = 7'b0001000;
            'hB: a_to_g = 7'b0000011;
            'hC: a_to_g = 7'b1000110;
            'hD: a_to_g = 7'b0100001;
            'hE: a_to_g = 7'b0000110;
            'hF: a_to_g = 7'b0001110;
            default: a_to_g = 7'b1111111;
        endcase

    // one active-low anode at a time
    always @(*) begin
        an       = 4'b1111;
        an[s]    = 1'b0;
    end

    always @(posedge clk or posedge clr) begin
        if (clr) clkdiv <= 20'b0;
        else     clkdiv <= clkdiv + 1'b1;
    end

endmodule
