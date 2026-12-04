`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Testbench: Drawer_tb   (for the SPLIT Drawer: Drawer + Screen_Divider +
//                         Cell_Features + Text_Overlay + Font_ROM)
// Purpose  : Self-checking test of the pixel Drawer covering EVERY colour the
//            module can output, across all three screen modes plus off-screen
//            blanking:
//              in-play : wall inner/outer edge, background, grid line, apple body,
//                        apple leaf, snake head, snake eye, snake body, blanking
//              start   : frame, background, "SNAKE" title glyph, blinking prompt
//                        (dark when blink=0, lit when blink=1)
//              gameover: frame, background, "GAME OVER" glyph, glyph gap, score
//                        digit glyph, "PRESS ENTER" prompt glyph
//
//   Method: the Drawer derives cell/offset from the raster position with counters,
//   and its colour path is pipelined (~3-4 clocks). So to test one pixel we raster
//   pix_y then pix_x up to the target, HOLD steady to flush the pipeline, then
//   sample pixel_color. Text/glyph pixel coordinates were precomputed from the
//   Font_ROM glyphs.
//
//   NOTE (split version): the prompt-blink counter now lives inside the
//   Text_Overlay sub-module (instance name "text_i"), so it is forced through the
//   hierarchical path  dut.text_i.blink_cnt  instead of dut.blink_cnt.
//////////////////////////////////////////////////////////////////////////////////
module Drawer_tb;

    localparam CELL = 20, GRID_W = 40, GRID_H = 30;
    localparam UP=2'd0, DOWN=2'd1, LEFT=2'd2, RIGHT=2'd3;

    reg         clk = 0;
    reg  [10:0] pix_x = 0, pix_y = 0;
    reg         in_play, game_over, start_screen;
    reg  [5:0]  head_x, head_y, food_x, food_y;
    reg  [1:0]  head_dir;
    reg  [15:0] bcd;
    reg         q_snake;
    wire [5:0]  cell_x, cell_y;
    wire [11:0] pixel_color;
    integer     errors = 0;

    // colours (must match Drawer.v / Text_Overlay.v)
    localparam C_BG=12'h123, C_GRID=12'h234, C_WALL=12'h29C, C_WALL2=12'h4BE,
               C_BODY2=12'h2E6, C_HEAD=12'h5F8, C_EYE=12'h001, C_FOOD=12'hE22,
               C_LEAF=12'h2C3, C_OVBG=12'h300, C_FRAME=12'hE44,
               C_T1=12'hFE3, C_T2=12'hFFF, C_T3=12'h6DF,
               C_STBG=12'h021, C_STFRAME=12'h3D6, C_STTITLE=12'h6F8,
               C_STPROMPT=12'hFF6, BLACK=12'h000;

    Drawer #(.CELL(CELL), .GRID_W(GRID_W), .GRID_H(GRID_H)) dut (
        .clk(clk), .pix_x(pix_x), .pix_y(pix_y),
        .in_play(in_play), .game_over(game_over), .start_screen(start_screen),
        .head_x(head_x), .head_y(head_y), .head_dir(head_dir),
        .food_x(food_x), .food_y(food_y), .bcd(bcd),
        .cell_x(cell_x), .cell_y(cell_y), .q_snake(q_snake),
        .pixel_color(pixel_color)
    );

    always #5 clk = ~clk;

    // raster to (tx,ty) then hold steady so the pipeline flushes
    task goto_pixel(input [10:0] tx, input [10:0] ty);
        integer a;
        begin
            @(negedge clk); pix_x = 0; pix_y = 0;
            @(negedge clk);
            for (a = 1; a <= ty; a = a + 1) begin @(negedge clk); pix_y = a[10:0]; end
            for (a = 1; a <= tx; a = a + 1) begin @(negedge clk); pix_x = a[10:0]; end
            repeat (8) @(negedge clk);
        end
    endtask

    task expect_color(input [11:0] exp, input [64*8:1] label);
        begin
            if (pixel_color === exp) $display("  PASS %0s -> %h", label, pixel_color);
            else begin
                $display("  FAIL %0s -> %h (expected %h)", label, pixel_color, exp);
                errors = errors + 1;
            end
        end
    endtask

    task neutral;
        begin
            in_play=0; game_over=0; start_screen=0;
            head_x=6'd20; head_y=6'd20; head_dir=RIGHT;
            food_x=6'd30; food_y=6'd25; bcd=16'h0000; q_snake=1'b0;
        end
    endtask

    initial begin
        neutral; @(negedge clk);

        // ================= IN-PLAY board (flat features) =================
        neutral; in_play=1;
        goto_pixel(0*CELL+10, 0*CELL+10);  expect_color(C_WALL,  "in_play wall inner (0,0)");
        goto_pixel(0*CELL+0 , 0*CELL+10);  expect_color(C_WALL2, "in_play wall outer edge");
        goto_pixel(5*CELL+10, 5*CELL+10);  expect_color(C_BG,    "in_play background (5,5)");
        goto_pixel(5*CELL+0 , 5*CELL+10);  expect_color(C_GRID,  "in_play grid line (5,5)");

        neutral; in_play=1; food_x=6'd7; food_y=6'd7;
        goto_pixel(7*CELL+10, 7*CELL+10);  expect_color(C_FOOD,  "in_play apple body (7,7)");
        goto_pixel(7*CELL+10, 7*CELL+2 );  expect_color(C_LEAF,  "in_play apple leaf (7,7)");

        neutral; in_play=1; head_x=6'd8; head_y=6'd8; head_dir=RIGHT;
        goto_pixel(8*CELL+10, 8*CELL+10);  expect_color(C_HEAD,  "in_play head body (8,8)");
        goto_pixel(8*CELL+14, 8*CELL+6 );  expect_color(C_EYE,   "in_play head eye (8,8)");

        neutral; in_play=1; q_snake=1'b1;
        goto_pixel(6*CELL+10, 6*CELL+10);  expect_color(C_BODY2, "in_play snake body (6,6)");

        neutral; in_play=1;
        goto_pixel(41*CELL+10, 5*CELL+10); expect_color(BLACK,   "in_play off-screen blank");

        // ================= START screen =================
        neutral; start_screen=1;
        goto_pixel(0*CELL+10, 0*CELL+10);  expect_color(C_STFRAME, "start frame (0,0)");
        goto_pixel(5*CELL+10, 5*CELL+10);  expect_color(C_STBG,    "start background (5,5)");
        goto_pixel(11'd252, 11'd144);      expect_color(C_STTITLE, "start SNAKE 'S' lit");
        goto_pixel(11'd226, 11'd341);      expect_color(C_STBG,    "start prompt dark (blink=0)");
        force dut.text_i.blink_cnt = 26'h2000000;                  // bit25 = 1 (split hierarchy)
        goto_pixel(11'd226, 11'd341);      expect_color(C_STPROMPT,"start prompt lit (blink=1)");
        release dut.text_i.blink_cnt;

        // ================= GAME OVER =================
        neutral; game_over=1; bcd=16'h0007;                      // last score digit = 7
        goto_pixel(0*CELL+10, 0*CELL+10);  expect_color(C_FRAME, "over frame (0,0)");
        goto_pixel(5*CELL+10, 5*CELL+10);  expect_color(C_OVBG,  "over background (5,5)");
        goto_pixel(11'd124, 11'd84);       expect_color(C_T1,    "over 'G' glyph lit");
        goto_pixel(11'd116, 11'd84);       expect_color(C_OVBG,  "over 'G' gap = background");
        goto_pixel(11'd546, 11'd231);      expect_color(C_T2,    "over score digit '7' lit");
        goto_pixel(11'd226, 11'd341);      expect_color(C_T3,    "over prompt 'P' lit");

        if (errors == 0) $display("\n[Drawer_tb] ALL TESTS PASSED");
        else             $display("\n[Drawer_tb] %0d FAILURE(S)", errors);
        $finish;
    end

endmodule
