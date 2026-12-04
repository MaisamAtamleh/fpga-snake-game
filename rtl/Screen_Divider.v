`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: Screen_Divider
// Description: Turns the raw pixel coordinate into a grid cell + offset WITHOUT the
//              '/' operator (constant division fails timing). Counters track which
//              cell the current pixel is in (cellx, celly) and the offset inside
//              that cell (ox, oy). This is the exact counter logic that used to sit
//              inside the Drawer.
//////////////////////////////////////////////////////////////////////////////////
module Screen_Divider #(
    parameter CELL = 20
)(
    input  wire        clk,
    input  wire [10:0] pix_x,
    input  wire [10:0] pix_y,
    output reg  [5:0]  cellx,
    output reg  [5:0]  celly,
    output reg  [5:0]  ox,
    output reg  [5:0]  oy
);
    reg [10:0] px_d = 11'd0, py_d = 11'd0;

    initial begin
        cellx = 6'd0; celly = 6'd0; ox = 6'd0; oy = 6'd0;
    end

    always @(posedge clk) begin
        px_d <= pix_x;
        py_d <= pix_y;
        if (pix_x != px_d) begin                 // moved to a new pixel column
            if (pix_x == 11'd0) begin cellx <= 6'd0; ox <= 6'd0; end
            else if (ox == CELL-1) begin ox <= 6'd0; cellx <= cellx + 1'b1; end
            else                     ox <= ox + 1'b1;
        end
        if (pix_y != py_d) begin                 // moved to a new line
            if (pix_y == 11'd0) begin celly <= 6'd0; oy <= 6'd0; end
            else if (oy == CELL-1) begin oy <= 6'd0; celly <= celly + 1'b1; end
            else                     oy <= oy + 1'b1;
        end
    end
endmodule
