`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: Cell_Features
// Description: Pure-combinational per-cell classification for the in-play board.
//              Given the current cell (cellx,celly), the offset inside it (ox,oy)
//              and the head/food positions, it reports whether the pixel belongs
//              to a wall, food (apple body / leaf), the head (and its eye), a grid
//              line, etc. These are exactly the per-cell wires that used to live in
//              the Drawer; they are registered by the Drawer's stage-1 pipeline.
//////////////////////////////////////////////////////////////////////////////////
module Cell_Features #(
    parameter CELL   = 20,
    parameter GRID_W = 40,
    parameter GRID_H = 30
)(
    input  wire [5:0] cellx,
    input  wire [5:0] celly,
    input  wire [5:0] ox,
    input  wire [5:0] oy,
    input  wire [5:0] head_x,
    input  wire [5:0] head_y,
    input  wire [1:0] head_dir,
    input  wire [5:0] food_x,
    input  wire [5:0] food_y,

    output wire       visible,
    output wire       is_wall,
    output wire       is_food,
    output wire       is_head,
    output wire       inset,
    output wire       apple_body,
    output wire       apple_leaf,
    output wire       grid_line,
    output wire       body_par,
    output wire       ov_frame,
    output reg        eye
);
    localparam UP=2'd0, DOWN=2'd1, LEFT=2'd2, RIGHT=2'd3;

    assign visible = (cellx < GRID_W) && (celly < GRID_H);

    assign is_wall = (cellx==0)||(cellx==GRID_W-1)||(celly==0)||(celly==GRID_H-1);
    assign is_food = (cellx==food_x)&&(celly==food_y);
    assign is_head = (cellx==head_x)&&(celly==head_y);
    assign inset   = (ox>=1)&&(ox<=CELL-2)&&(oy>=1)&&(oy<=CELL-2);

    wire [5:0] adx = (ox>=CELL/2)?(ox-CELL/2):(CELL/2-ox);
    wire [5:0] ady = (oy>=CELL/2)?(oy-CELL/2):(CELL/2-oy);
    assign apple_body = ((adx*adx+ady*ady) <= (CELL*CELL)/6);
    assign apple_leaf = (oy<CELL/3)&&(ox>=CELL/2)&&(ox<=CELL/2+2);
    assign grid_line  = (ox==0)||(oy==0);
    assign body_par   = (cellx+celly)&1'b1;
    assign ov_frame   = (cellx==0)||(cellx==GRID_W-1)||(celly==0)||(celly==GRID_H-1);

    always @(*) begin
        eye = 1'b0;
        case (head_dir)
            RIGHT: eye=((ox>=CELL-7&&ox<=CELL-5)&&((oy>=5&&oy<=7)||(oy>=CELL-8&&oy<=CELL-6)));
            LEFT:  eye=((ox>=4&&ox<=6)          &&((oy>=5&&oy<=7)||(oy>=CELL-8&&oy<=CELL-6)));
            UP:    eye=((oy>=4&&oy<=6)          &&((ox>=5&&ox<=7)||(ox>=CELL-8&&ox<=CELL-6)));
            DOWN:  eye=((oy>=CELL-7&&oy<=CELL-5)&&((ox>=5&&ox<=7)||(ox>=CELL-8&&ox<=CELL-6)));
        endcase
    end
endmodule
