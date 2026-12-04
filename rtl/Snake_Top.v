`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: Snake_Top   
// Description: Top level of the Snake game for the Basys3 (Artix-7 xc7a35t).
//
//   - 100MHz clock (W5). 
//     The whole game runs from the keyboard:
//        8/5/4/6 = up/down/left/right ,  Enter = (re)start.
//   - Score is shown in decimal on all four 7-segment digits.
//   - Everything runs in ONE 100MHz clock domain (VGA uses a pixel-enable, not a
//     derived clock) plus the PS2Clk domain, so timing closes cleanly.
//////////////////////////////////////////////////////////////////////////////////
module Snake_Top(
    input  wire       clk,          // W5  100 MHz
    input  wire       PS2Clk,       // C17
    input  wire       PS2Data,      // B17

    output wire [3:0] vgaRed,
    output wire [3:0] vgaGreen,
    output wire [3:0] vgaBlue,
    output wire       Hsync,
    output wire       Vsync,

    output wire [6:0] seg,          // a..g (active low)
    output wire [3:0] an,
    output wire       dp
);
    // grid geometry 
    localparam CELL   = 20;
    localparam GRID_W = 40;
    localparam GRID_H = 30;

    // ---------------- internal power-on reset ----------------
    // The board buttons are intentionally disabled: btnC is NOT used. Instead we
    // generate our own active-low reset that asserts automatically right after the
    // device is programmed and then stays high forever. The whole game is therefore
    // controlled only from the keyboard (Enter = start / restart, 8/5/4/6 = steer).
    // (btnC stays a top-level input pin but is never read, so it does nothing.)
    reg  [7:0] por_cnt = 8'd0;           // powers up at 0 -> rstn low for 128 cycles
    reg        rstn    = 1'b0;
    always @(posedge clk) begin
        if (!por_cnt[7]) begin
            por_cnt <= por_cnt + 1'b1;
            rstn    <= 1'b0;
        end else begin
            rstn    <= 1'b1;             // release reset and hold; never reasserts
        end
    end

    // ---------------- move-speed tick (~8 moves / second) ----------------
  
    localparam TICK_MAX = 24'd12_500_000;   // 100e6 / 8
    reg  [23:0] tickcnt = 24'd0;
    reg         tick    = 1'b0;
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            tickcnt <= 24'd0;
            tick    <= 1'b0;
        end else if (tickcnt == TICK_MAX-1) begin
            tickcnt <= 24'd0;
            tick    <= 1'b1;
        end else begin
            tickcnt <= tickcnt + 1'b1;
            tick    <= 1'b0;
        end
    end

    // ---------------- keyboard ----------------
    wire [7:0] scancode;
    wire       keyPressed;
    Ps2_Interface ps2 (
        .PS2Clk(PS2Clk), .rstn(rstn), .PS2Data(PS2Data),
        .scancode(scancode), .keyPressed(keyPressed)
    );

    wire [1:0] dir;
    wire       dir_valid, restart;
    Key_Sync keys (
        .clk(clk), .rstn(rstn),
        .keyPressed(keyPressed), .scancode(scancode),
        .dir(dir), .dir_valid(dir_valid), .restart(restart)
    );

    // ---------------- game logic ----------------
    wire [5:0]  head_x, head_y, food_x, food_y;
    wire [1:0]  head_dir;
    wire [13:0] score;
    wire        in_play, game_over, start_screen;
    wire [5:0]  q_x, q_y;
    wire        q_snake;

    Snake_Game #(.GRID_W(GRID_W), .GRID_H(GRID_H)) game (
        .clk(clk), .rstn(rstn), .tick(tick),
        .dir_in(dir), .dir_valid(dir_valid), .restart(restart),
        .q_x(q_x), .q_y(q_y), .q_snake(q_snake),
        .head_x(head_x), .head_y(head_y),
        .food_x(food_x), .food_y(food_y),
        .head_dir(head_dir), .score(score),
        .in_play(in_play), .game_over(game_over), .start_screen(start_screen)
    );

    // ---------------- video ----------------
    wire [10:0] pix_x, pix_y;
    wire [11:0] pixel_color;

    VGA_Interface vga (
        .clk(clk), .rstn(rstn), .pixel_color(pixel_color),
        .vgaRed(vgaRed), .vgaGreen(vgaGreen), .vgaBlue(vgaBlue),
        .Hsync(Hsync), .Vsync(Vsync),
        .pix_x(pix_x), .pix_y(pix_y), .active()
    );

    // score -> BCD (registered; score changes at most a few times/sec so the
    // 1-cycle latency is irrelevant, and this keeps the converter off any
    // critical path). 11 bits covers the whole board.
    wire [15:0] bcd_comb;
    reg  [15:0] bcd;
    Bin_To_Bcd #(.WIDTH(11)) b2b (.bin(score[10:0]), .bcd(bcd_comb));
    always @(posedge clk) bcd <= bcd_comb;

    Drawer #(.CELL(CELL), .GRID_W(GRID_W), .GRID_H(GRID_H)) draw (
        .clk(clk),
        .pix_x(pix_x), .pix_y(pix_y),
        .in_play(in_play), .game_over(game_over), .start_screen(start_screen),
        .head_x(head_x), .head_y(head_y), .head_dir(head_dir),
        .food_x(food_x), .food_y(food_y), .bcd(bcd),
        .cell_x(q_x), .cell_y(q_y), .q_snake(q_snake),
        .pixel_color(pixel_color)
    );

    // ---------------- 7-segment score ----------------
    Seg_7_Display seg7 (
        .x(bcd), .clk(clk), .clr(~rstn),
        .a_to_g(seg), .an(an), .dp(dp)
    );

endmodule
