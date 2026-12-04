`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: Key_Sync
// Description: Clock-domain crossing + decoder for the keyboard. Takes the
//              PS2-domain 'keyPressed' pulse and 'scancode', synchronizes them
//              into the 100MHz system clock with 2-FF synchronizers, detects the
//              rising edge of a new key press, and emits single-cycle control
//              pulses for the snake game.
//
//   Keypad keys used (make-codes):
//      8 = 0x75 -> UP      5 = 0x73 -> DOWN
//      4 = 0x6B -> LEFT    6 = 0x74 -> RIGHT
//      Enter = 0x5A -> restart
//
//   Direction encoding (shared with Snake_Game):
//      UP=2'd0  DOWN=2'd1  LEFT=2'd2  RIGHT=2'd3
//////////////////////////////////////////////////////////////////////////////////
module Key_Sync(
    input  wire       clk,
    input  wire       rstn,
    input  wire       keyPressed,   // PS2-domain new-press pulse
    input  wire [7:0] scancode,     // PS2-domain scancode

    output reg  [1:0] dir,          // decoded direction
    output reg        dir_valid,    // 1-cycle pulse: a direction key was pressed
    output reg        restart       // 1-cycle pulse: Enter was pressed
);
    localparam UP=2'd0, DOWN=2'd1, LEFT=2'd2, RIGHT=2'd3;

    // 2-FF synchronizers
    reg       kp_s1, kp_s2, kp_s3;
    reg [7:0] sc_s1, sc_s2;

    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            kp_s1 <= 1'b0; kp_s2 <= 1'b0; kp_s3 <= 1'b0;
            sc_s1 <= 8'b0; sc_s2 <= 8'b0;
        end else begin
            kp_s1 <= keyPressed; kp_s2 <= kp_s1; kp_s3 <= kp_s2;
            sc_s1 <= scancode;   sc_s2 <= sc_s1;
        end
    end

    wire press_edge = kp_s2 & ~kp_s3;   // rising edge of a new press

    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            dir       <= RIGHT;
            dir_valid <= 1'b0;
            restart   <= 1'b0;
        end else begin
            dir_valid <= 1'b0;
            restart   <= 1'b0;
            if (press_edge) begin
                case (sc_s2)
                    8'h75: begin dir <= UP;    dir_valid <= 1'b1; end
                    8'h73: begin dir <= DOWN;  dir_valid <= 1'b1; end
                    8'h6B: begin dir <= LEFT;  dir_valid <= 1'b1; end
                    8'h74: begin dir <= RIGHT; dir_valid <= 1'b1; end
                    8'h5A: begin restart <= 1'b1;                 end
                    default: ; // ignore any other key
                endcase
            end
        end
    end

endmodule
