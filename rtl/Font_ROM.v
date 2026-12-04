`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: Font_ROM
// Description: Combinational 8x8 font. Given an ASCII code and a row (0..7) it
//              returns the 8 pixels of that row (bit7 = leftmost). Glyphs are
//              5 pixels wide, left-aligned in bits [7:3]. Rows 0..6 are packed
//              into 56 bits (row 7 is blank). Only the characters used by the
//              game-over screen are defined.
//////////////////////////////////////////////////////////////////////////////////
module Font_ROM(
    input  wire [7:0] ch,
    input  wire [2:0] row,
    output wire [7:0] bits
);
    reg [55:0] g;
    always @(*) begin
        case (ch)
            "A": g = 56'h70_88_88_F8_88_88_88;
            "C": g = 56'h70_88_80_80_80_88_70;
            "E": g = 56'hF8_80_80_F0_80_80_F8;
            "G": g = 56'h70_88_80_B8_88_88_70;
            "I": g = 56'hF8_20_20_20_20_20_F8;
            "K": g = 56'h88_90_A0_C0_A0_90_88;
            "L": g = 56'h80_80_80_80_80_80_F8;
            "M": g = 56'h88_D8_A8_A8_88_88_88;
            "N": g = 56'h88_C8_A8_98_88_88_88;
            "O": g = 56'h70_88_88_88_88_88_70;
            "P": g = 56'hF0_88_88_F0_80_80_80;
            "R": g = 56'hF0_88_88_F0_A0_90_88;
            "S": g = 56'h78_80_80_70_08_08_F0;
            "T": g = 56'hF8_20_20_20_20_20_20;
            "V": g = 56'h88_88_88_88_88_50_20;
            "Y": g = 56'h88_88_50_20_20_20_20;
            "0": g = 56'h70_88_98_A8_C8_88_70;
            "1": g = 56'h20_60_20_20_20_20_70;
            "2": g = 56'h70_88_08_30_40_80_F8;
            "3": g = 56'hF8_10_20_10_08_88_70;
            "4": g = 56'h10_30_50_90_F8_10_10;
            "5": g = 56'hF8_80_F0_08_08_88_70;
            "6": g = 56'h30_40_80_F0_88_88_70;
            "7": g = 56'hF8_08_10_20_40_40_40;
            "8": g = 56'h70_88_88_70_88_88_70;
            "9": g = 56'h70_88_88_78_08_10_60;
            ":": g = 56'h00_20_20_00_20_20_00;
            default: g = 56'h00_00_00_00_00_00_00;   // space / unknown
        endcase
    end
    assign bits = (row == 3'd7) ? 8'h00 : g[55 - row*8 -: 8];
endmodule
