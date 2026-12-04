`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: Drawer
// Description: Turns the raw pixel coordinate from the VGA controller into a colour.
//              The bulky sub-tasks are now separate modules for clarity:
//                * Screen_Divider - pixel -> cell (cellx,celly) + offset (ox,oy)
//                * Cell_Features  - per-cell classification (wall/food/head/...)
//                * Text_Overlay   - which on-screen text character covers the pixel
//                * Font_ROM       - the 8x8 glyph bits
//              This top keeps only the wiring and the 3-stage colour pipeline
//              (stage1 registers -> board colour + font byte -> final colour). The
//              external ports and the behaviour are identical to the original.
//////////////////////////////////////////////////////////////////////////////////
module Drawer #(
    parameter CELL   = 20,
    parameter GRID_W = 40,
    parameter GRID_H = 30
)(
    input  wire        clk,
    input  wire [10:0] pix_x,
    input  wire [10:0] pix_y,

    input  wire        in_play,
    input  wire        game_over,
    input  wire        start_screen,   

    input  wire [5:0]  head_x,
    input  wire [5:0]  head_y,
    input  wire [1:0]  head_dir,
    input  wire [5:0]  food_x,
    input  wire [5:0]  food_y,
    input  wire [15:0] bcd,

    output wire [5:0]  cell_x,
    output wire [5:0]  cell_y,
    input  wire        q_snake,

    output reg  [11:0] pixel_color
);
    // board colours (used by the stage-2 board colour) + screen frame/background
    localparam C_BG    = 12'h123;
    localparam C_GRID  = 12'h234;
    localparam C_WALL  = 12'h29C;
    localparam C_WALL2 = 12'h4BE;
    localparam C_BODY  = 12'h1C4;
    localparam C_BODY2 = 12'h2E6;
    localparam C_HEAD  = 12'h5F8;
    localparam C_EYE   = 12'h001;
    localparam C_FOOD  = 12'hE22;
    localparam C_LEAF  = 12'h2C3;
    localparam C_OVBG  = 12'h300;   // game-over background
    localparam C_FRAME = 12'hE44;   // game-over frame
    localparam C_STBG    = 12'h021; // start-screen background
    localparam C_STFRAME = 12'h3D6; // start-screen frame

    // =====================================================================
    //  Screen division  ->  cell + offset
    // =====================================================================
    wire [5:0] cellx, celly, ox, oy;
    Screen_Divider #(.CELL(CELL)) divider (
        .clk(clk), .pix_x(pix_x), .pix_y(pix_y),
        .cellx(cellx), .celly(celly), .ox(ox), .oy(oy)
    );
    assign cell_x = cellx;
    assign cell_y = celly;

    // =====================================================================
    //  Per-cell board features 
    // =====================================================================
    wire visible, is_wall, is_food, is_head, inset;
    wire apple_body, apple_leaf, grid_line, body_par, ov_frame, eye;
    Cell_Features #(.CELL(CELL), .GRID_W(GRID_W), .GRID_H(GRID_H)) feats (
        .cellx(cellx), .celly(celly), .ox(ox), .oy(oy),
        .head_x(head_x), .head_y(head_y), .head_dir(head_dir),
        .food_x(food_x), .food_y(food_y),
        .visible(visible), .is_wall(is_wall), .is_food(is_food), .is_head(is_head),
        .inset(inset), .apple_body(apple_body), .apple_leaf(apple_leaf),
        .grid_line(grid_line), .body_par(body_par), .ov_frame(ov_frame), .eye(eye)
    );

    // =====================================================================
    //  On-screen text (blink)
    // =====================================================================
    wire        t_on;
    wire [7:0]  t_ch;
    wire [2:0]  t_fr, t_fc;
    wire [11:0] t_col;
    Text_Overlay text_i (
        .clk(clk), .pix_x(pix_x), .pix_y(pix_y),
        .start_screen(start_screen), .bcd(bcd),
        .t_on(t_on), .t_ch(t_ch), .t_fr(t_fr), .t_fc(t_fc), .t_col(t_col)
    );

    // =====================================================================
    //  STAGE 1 registers
    // =====================================================================
    reg qsnake_r, wall_r, food_r, head_r, inset_r, appleB_r, appleL_r, eye_r;
    reg grid_r, par_r, vis_r, over_r, play_r, ovframe_r, ton_r, start_r;
    reg [7:0]  tch_r;
    reg [2:0]  tfr_r, tfc_r;
    reg [11:0] tcol_r;

    always @(posedge clk) begin
        qsnake_r<=q_snake; wall_r<=is_wall; food_r<=is_food; head_r<=is_head;
        inset_r<=inset; appleB_r<=apple_body; appleL_r<=apple_leaf; eye_r<=eye;
        grid_r<=grid_line; par_r<=body_par; vis_r<=visible;
        over_r<=game_over; play_r<=in_play; ovframe_r<=ov_frame; start_r<=start_screen;
        ton_r<=t_on; tch_r<=t_ch; tfr_r<=t_fr; tfc_r<=t_fc; tcol_r<=t_col;
    end

    // =====================================================================
    //  STAGE 2 : board colour + font byte (both registered)
    // =====================================================================
    reg [11:0] board_c;
    always @(*) begin
        if (wall_r)       board_c = inset_r ? C_WALL : C_WALL2;
        else if (food_r)  board_c = appleL_r ? C_LEAF : (appleB_r ? C_FOOD : C_BG);
        else if (head_r)  board_c = inset_r ? (eye_r ? C_EYE : C_HEAD) : C_BG;
        else if (qsnake_r)board_c = inset_r ? (par_r ? C_BODY : C_BODY2) : C_BG;
        else              board_c = grid_r ? C_GRID : C_BG;
    end

    wire [7:0] fbits;
    Font_ROM font_i (.ch(tch_r), .row(tfr_r), .bits(fbits));

    reg [11:0] board_r2, tcol_r2;
    reg [7:0]  fbits_r;
    reg [2:0]  tfc_r2;
    reg        ton_r2, vis_r2, over_r2, play_r2, ovframe_r2, start_r2;
    always @(posedge clk) begin
        board_r2   <= board_c;
        fbits_r    <= fbits;
        tcol_r2    <= tcol_r;
        tfc_r2     <= tfc_r;
        ton_r2     <= ton_r;
        vis_r2     <= vis_r;
        over_r2    <= over_r;
        play_r2    <= play_r;
        ovframe_r2 <= ovframe_r;
        start_r2   <= start_r;
    end

    // =====================================================================
    //  STAGE 3 : final colour
    // =====================================================================
    wire text_pix = ton_r2 & fbits_r[7 - tfc_r2];
    always @(posedge clk) begin
        if (!vis_r2)       pixel_color <= 12'h000;
        else if (start_r2) pixel_color <= text_pix ? tcol_r2 :
                                          (ovframe_r2 ? C_STFRAME : C_STBG);
        else if (over_r2)  pixel_color <= text_pix ? tcol_r2 :
                                          (ovframe_r2 ? C_FRAME : C_OVBG);
        else if (play_r2)  pixel_color <= board_r2;
        else               pixel_color <= 12'h000;
    end

endmodule
