`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Testbench: Snake_Game_tb
// Purpose  : Self-checking test of the game-logic CORNER CASES that the basic
//            Snake_Game_tb does not cover:
//              * anti-reverse rule (cannot instantly turn back into the neck)
//              * eating grows the score
//              * food always respawns inside the board and never on the snake
//              * self-collision ends the game
//              * hitting each of the four walls ends the game
//              * restart from game-over returns to play with score 0
//              * the start screen appears ONLY once (first_boot), never again
//                after an in-game restart
//
//   Uses a small 10x8 grid so setup is fast. NOTE: on this small grid the pseudo-
//   random food respawn can take ~100 cycles (the LFSR rarely lands in the tiny
//   valid window), so after eating we WAIT until food actually moves before
//   issuing more moves.
//////////////////////////////////////////////////////////////////////////////////
module Snake_Game_tb;

    localparam GW = 10, GH = 8;
    localparam UP=2'd0, DOWN=2'd1, LEFT=2'd2, RIGHT=2'd3;

    reg         clk = 0, rstn = 0, tick = 0, dir_valid = 0, restart = 0;
    reg  [1:0]  dir_in = RIGHT;
    wire        q_snake;
    wire [5:0]  head_x, head_y, food_x, food_y;
    wire [1:0]  head_dir;
    wire [13:0] score;
    wire        in_play, game_over, start_screen;
    integer     errors = 0;

    Snake_Game #(.GRID_W(GW), .GRID_H(GH)) dut (
        .clk(clk), .rstn(rstn), .tick(tick),
        .dir_in(dir_in), .dir_valid(dir_valid), .restart(restart),
        .q_x(6'd0), .q_y(6'd0), .q_snake(q_snake),
        .head_x(head_x), .head_y(head_y), .food_x(food_x), .food_y(food_y),
        .head_dir(head_dir), .score(score),
        .in_play(in_play), .game_over(game_over), .start_screen(start_screen)
    );

    always #5 clk = ~clk;

    task chk(input cond, input [80*8:1] label);
        begin
            if (cond) $display("  PASS %0s", label);
            else begin $display("  FAIL %0s", label); errors = errors + 1; end
        end
    endtask

    task do_tick; begin
        @(negedge clk); tick = 1'b1;
        @(negedge clk); tick = 1'b0;
        repeat (6) @(negedge clk);
    end endtask

    task set_dir(input [1:0] d); begin
        @(negedge clk); dir_in = d; dir_valid = 1'b1;
        @(negedge clk); dir_valid = 1'b0;
    end endtask

    task press_enter; begin
        @(negedge clk); restart = 1'b1;
        @(negedge clk); restart = 1'b0;
        repeat (4) @(negedge clk);
    end endtask

    task boot; begin
        rstn = 1'b0; tick = 0; dir_valid = 0; restart = 0; dir_in = RIGHT;
        repeat (4) @(negedge clk);
        rstn = 1'b1;
        repeat (GW*GH + 40) @(negedge clk);   // clear + setup
    end endtask

    // wait until the food coordinate changes away from (fx,fy) (respawn complete)
    task wait_respawn(input [5:0] fx, input [5:0] fy);
        integer n;
        begin
            n = 0;
            while (((food_x === fx) && (food_y === fy)) && n < 3000) begin
                @(negedge clk); n = n + 1;
            end
        end
    endtask

    integer k;
    reg [5:0] hx0, hy0, of_x, of_y;
    reg saw_start;
    initial begin
        // ---------------- boot -> start screen ----------------
        boot;
        chk(start_screen === 1'b1 && in_play === 1'b0 && game_over === 1'b0,
            "boot shows start screen");
        press_enter;
        chk(in_play === 1'b1 && start_screen === 1'b0, "Enter starts play");

        // ---------------- anti-reverse ----------------
        hx0 = head_x; hy0 = head_y;              // (5,4), heading RIGHT
        set_dir(LEFT);                           // LEFT is the reverse -> must be ignored
        do_tick;
        chk(head_x === hx0 + 1 && head_y === hy0 && game_over === 1'b0,
            "anti-reverse: kept moving RIGHT, no reversal");

        // ---------------- eating grows the score ----------------
        boot; press_enter;                       // fresh game
        of_x = food_x; of_y = food_y;            // apple at (7,4)
        do_tick; do_tick;                        // reach and eat it
        chk(score === 14'd1 && game_over === 1'b0, "eating apple -> score 1");

        // ---------------- food respawns legally ----------------
        wait_respawn(of_x, of_y);
        chk((food_x !== of_x || food_y !== of_y), "food respawned (moved)");
        chk(food_x >= 6'd1 && food_x <= GW-2 && food_y >= 6'd1 && food_y <= GH-2,
            "food inside interior");
        chk(!(food_x === head_x && food_y === head_y), "food not on the head");

        // ---------------- self-collision ends the game ----------------
        boot; press_enter;
        of_x = food_x; of_y = food_y;
        do_tick; do_tick;                        // eat -> length 4
        wait_respawn(of_x, of_y);                // let it resume moving
        set_dir(DOWN);  do_tick;                 // (7,5)
        set_dir(LEFT);  do_tick;                 // (6,5)
        set_dir(UP);    do_tick;                 // into own body -> OVER
        chk(game_over === 1'b1, "self-collision -> game over");

        // ---------------- all four walls end the game ----------------
        boot; press_enter; set_dir(DOWN);
        for (k = 0; k < 12 && game_over !== 1'b1; k = k + 1) do_tick;
        chk(game_over === 1'b1, "bottom wall -> game over");

        boot; press_enter; set_dir(UP);
        for (k = 0; k < 12 && game_over !== 1'b1; k = k + 1) do_tick;
        chk(game_over === 1'b1, "top wall -> game over");

        boot; press_enter; set_dir(DOWN); do_tick; set_dir(LEFT);
        for (k = 0; k < 12 && game_over !== 1'b1; k = k + 1) do_tick;
        chk(game_over === 1'b1, "left wall -> game over");

        boot; press_enter; set_dir(DOWN); do_tick; set_dir(RIGHT);
        for (k = 0; k < 12 && game_over !== 1'b1; k = k + 1) do_tick;
        chk(game_over === 1'b1, "right wall -> game over");

        // ---------------- restart from game-over ----------------
        press_enter;                             // from the game-over just above
        repeat (GW*GH + 60) @(negedge clk);
        chk(in_play === 1'b1 && score === 14'd0 && start_screen === 1'b0,
            "restart from game-over -> fresh play, score 0");

        // ---------------- start screen only ONCE ----------------
        boot; press_enter;                       // first_boot cleared here
        do_tick; do_tick;
        press_enter;                             // mid-play restart
        saw_start = 1'b0;
        for (k = 0; k < GW*GH + 80; k = k + 1) begin
            @(negedge clk);
            if (start_screen) saw_start = 1'b1;
        end
        chk(saw_start === 1'b0 && in_play === 1'b1,
            "start screen NOT shown again after an in-game restart");

        if (errors == 0) $display("\n[Snake_Game_tb] ALL TESTS PASSED");
        else             $display("\n[Snake_Game_tb] %0d FAILURE(S)", errors);
        $finish;
    end

endmodule
