`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: Text_Overlay
// Description: Decides, for the current pixel, which on-screen TEXT character (if
//              any) covers it and in which colour. It produces the character code
//              (t_ch), the font row/column inside that character (t_fr,t_fc), a
//              text-on flag (t_on) and the text colour (t_col); the Drawer then
//              looks the glyph up in Font_ROM. It draws the start-screen text
//              ("SNAKE" + blinking "PRESS ENTER / TO START PLAYING") and, when not
//              on the start screen, the game-over text ("GAME OVER", "SCORE: dddd",
//              "PRESS ENTER", "TO PLAY AGAIN"). All addressing uses >> and & only.
//////////////////////////////////////////////////////////////////////////////////
module Text_Overlay(
    input  wire        clk,
    input  wire [10:0] pix_x,
    input  wire [10:0] pix_y,
    input  wire        start_screen,
    input  wire [15:0] bcd,

    output reg         t_on,
    output reg  [7:0]  t_ch,
    output reg  [2:0]  t_fr,
    output reg  [2:0]  t_fc,
    output reg  [11:0] t_col
);
    localparam C_T1     = 12'hFE3;   // GAME OVER colour
    localparam C_T2     = 12'hFFF;   // score colour
    localparam C_T3     = 12'h6DF;   // "PRESS ENTER" prompt colour
    localparam C_STTITLE= 12'h6F8;   // "SNAKE" title colour
    localparam C_STPROMPT=12'hFF6;   // start-screen prompt colour

    // ---- slow blink (~1.5 Hz) for the start-screen prompt ----
    reg [25:0] blink_cnt = 26'd0;
    always @(posedge clk) blink_cnt <= blink_cnt + 1'b1;
    wire blink = blink_cnt[25];       // toggles about every 0.34 s at 100 MHz

    // ---------------- game-over text : 8x8 pixel font, power-of-two scales -----
    //    y  80..143  "GAME OVER"      scale 8 (64px/char), 9 chars,  x0=112
    //    y 230..261  "SCORE: dddd"    scale 4 (32px/char), 11 chars, x0=224
    //    y 340..371  "PRESS ENTER"    scale 4,              11 chars, x0=224
    //    y 420..451  "TO PLAY AGAIN"  scale 4,              13 chars, x0=192
    localparam L1_X=112, L1_Y=80,  L1_N=9;
    localparam L2_X=224, L2_Y=230, L2_N=11;
    localparam L3_X=224, L3_Y=340, L3_N=11;
    localparam L4_X=192, L4_Y=420, L4_N=13;

    wire l1_on = (pix_x>=L1_X)&&(pix_x<L1_X+L1_N*64)&&(pix_y>=L1_Y)&&(pix_y<L1_Y+64);
    wire l2_on = (pix_x>=L2_X)&&(pix_x<L2_X+L2_N*32)&&(pix_y>=L2_Y)&&(pix_y<L2_Y+32);
    wire l3_on = (pix_x>=L3_X)&&(pix_x<L3_X+L3_N*32)&&(pix_y>=L3_Y)&&(pix_y<L3_Y+32);
    wire l4_on = (pix_x>=L4_X)&&(pix_x<L4_X+L4_N*32)&&(pix_y>=L4_Y)&&(pix_y<L4_Y+32);

    // scale 8 -> char index >>6, font col/row >>3 ; scale 4 -> >>5 and >>2
    wire [3:0] l1_ci=(pix_x-L1_X)>>6; wire [2:0] l1_fc=((pix_x-L1_X)>>3)&3'h7; wire [2:0] l1_fr=((pix_y-L1_Y)>>3)&3'h7;
    wire [3:0] l2_ci=(pix_x-L2_X)>>5; wire [2:0] l2_fc=((pix_x-L2_X)>>2)&3'h7; wire [2:0] l2_fr=((pix_y-L2_Y)>>2)&3'h7;
    wire [3:0] l3_ci=(pix_x-L3_X)>>5; wire [2:0] l3_fc=((pix_x-L3_X)>>2)&3'h7; wire [2:0] l3_fr=((pix_y-L3_Y)>>2)&3'h7;
    wire [3:0] l4_ci=(pix_x-L4_X)>>5; wire [2:0] l4_fc=((pix_x-L4_X)>>2)&3'h7; wire [2:0] l4_fr=((pix_y-L4_Y)>>2)&3'h7;

    // ---------------- start screen text ----------------------------------------
    //    y 140..203  "SNAKE"            scale 8 (64px/char),  5 chars, x0=240
    //    y 340..371  "PRESS ENTER"      scale 4 (32px/char), 11 chars, x0=224
    //    y 400..431  "TO START PLAYING" scale 4,             16 chars, x0=144
    localparam S1_X=240, S1_Y=140, S1_N=5;
    localparam S2_X=224, S2_Y=340, S2_N=11;
    localparam S3_X=144, S3_Y=400, S3_N=16;

    wire s1_on = (pix_x>=S1_X)&&(pix_x<S1_X+S1_N*64)&&(pix_y>=S1_Y)&&(pix_y<S1_Y+64);
    wire s2_on = (pix_x>=S2_X)&&(pix_x<S2_X+S2_N*32)&&(pix_y>=S2_Y)&&(pix_y<S2_Y+32);
    wire s3_on = (pix_x>=S3_X)&&(pix_x<S3_X+S3_N*32)&&(pix_y>=S3_Y)&&(pix_y<S3_Y+32);

    wire [3:0] s1_ci=(pix_x-S1_X)>>6; wire [2:0] s1_fc=((pix_x-S1_X)>>3)&3'h7; wire [2:0] s1_fr=((pix_y-S1_Y)>>3)&3'h7;
    wire [3:0] s2_ci=(pix_x-S2_X)>>5; wire [2:0] s2_fc=((pix_x-S2_X)>>2)&3'h7; wire [2:0] s2_fr=((pix_y-S2_Y)>>2)&3'h7;
    wire [3:0] s3_ci=(pix_x-S3_X)>>5; wire [2:0] s3_fc=((pix_x-S3_X)>>2)&3'h7; wire [2:0] s3_fr=((pix_y-S3_Y)>>2)&3'h7;

    always @(*) begin
        t_on=1'b0; t_ch=" "; t_fr=3'd0; t_fc=3'd0; t_col=C_T1;
        if (start_screen) begin
            // ---- start menu ----
            if (s1_on) begin                       // "SNAKE" title (steady)
                t_on=1'b1; t_col=C_STTITLE; t_fr=s1_fr; t_fc=s1_fc;
                case (s1_ci)
                    4'd0:t_ch="S";4'd1:t_ch="N";4'd2:t_ch="A";4'd3:t_ch="K";4'd4:t_ch="E";
                    default:t_ch=" ";
                endcase
            end else if (s2_on) begin              // "PRESS ENTER" (blinks)
                t_on=blink; t_col=C_STPROMPT; t_fr=s2_fr; t_fc=s2_fc;
                case (s2_ci)
                    4'd0:t_ch="P";4'd1:t_ch="R";4'd2:t_ch="E";4'd3:t_ch="S";4'd4:t_ch="S";4'd5:t_ch=" ";
                    4'd6:t_ch="E";4'd7:t_ch="N";4'd8:t_ch="T";4'd9:t_ch="E";4'd10:t_ch="R";default:t_ch=" ";
                endcase
            end else if (s3_on) begin              // "TO START PLAYING" (blinks)
                t_on=blink; t_col=C_STPROMPT; t_fr=s3_fr; t_fc=s3_fc;
                case (s3_ci)
                    4'd0:t_ch="T";4'd1:t_ch="O";4'd2:t_ch=" ";4'd3:t_ch="S";4'd4:t_ch="T";
                    4'd5:t_ch="A";4'd6:t_ch="R";4'd7:t_ch="T";4'd8:t_ch=" ";4'd9:t_ch="P";
                    4'd10:t_ch="L";4'd11:t_ch="A";4'd12:t_ch="Y";4'd13:t_ch="I";4'd14:t_ch="N";
                    4'd15:t_ch="G";default:t_ch=" ";
                endcase
            end
        end else if (l1_on) begin
            t_on=1'b1; t_col=C_T1; t_fr=l1_fr; t_fc=l1_fc;
            case (l1_ci)
                4'd0:t_ch="G";4'd1:t_ch="A";4'd2:t_ch="M";4'd3:t_ch="E";4'd4:t_ch=" ";
                4'd5:t_ch="O";4'd6:t_ch="V";4'd7:t_ch="E";4'd8:t_ch="R";default:t_ch=" ";
            endcase
        end else if (l2_on) begin
            t_on=1'b1; t_col=C_T2; t_fr=l2_fr; t_fc=l2_fc;
            case (l2_ci)
                4'd0:t_ch="S";4'd1:t_ch="C";4'd2:t_ch="O";4'd3:t_ch="R";4'd4:t_ch="E";
                4'd5:t_ch=":";4'd6:t_ch=" ";
                4'd7:t_ch="0"+bcd[15:12];4'd8:t_ch="0"+bcd[11:8];
                4'd9:t_ch="0"+bcd[7:4];default:t_ch="0"+bcd[3:0];
            endcase
        end else if (l3_on) begin
            t_on=1'b1; t_col=C_T3; t_fr=l3_fr; t_fc=l3_fc;
            case (l3_ci)
                4'd0:t_ch="P";4'd1:t_ch="R";4'd2:t_ch="E";4'd3:t_ch="S";4'd4:t_ch="S";4'd5:t_ch=" ";
                4'd6:t_ch="E";4'd7:t_ch="N";4'd8:t_ch="T";4'd9:t_ch="E";4'd10:t_ch="R";default:t_ch=" ";
            endcase
        end else if (l4_on) begin
            t_on=1'b1; t_col=C_T3; t_fr=l4_fr; t_fc=l4_fc;
            case (l4_ci)
                4'd0:t_ch="T";4'd1:t_ch="O";4'd2:t_ch=" ";4'd3:t_ch="P";4'd4:t_ch="L";
                4'd5:t_ch="A";4'd6:t_ch="Y";4'd7:t_ch=" ";4'd8:t_ch="A";4'd9:t_ch="G";
                4'd10:t_ch="A";4'd11:t_ch="I";4'd12:t_ch="N";default:t_ch=" ";
            endcase
        end
    end
endmodule
