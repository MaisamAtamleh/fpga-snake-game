`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: VGA_Interface
// Description: General 800x600@72Hz VGA controller (50MHz pixel rate).
//              This version does NOT create a derived clock. Instead it runs on
//              the 100MHz system clock and uses a pixel-enable pulse (pix_en)
//              that is high every other cycle (=50MHz). This keeps the whole
//              design in ONE clock domain, which is what makes it pass timing
//              and implementation cleanly.
//
//              The interface is intentionally "general": it only outputs the
//              raw pixel coordinates (pix_x, pix_y) and the syncs. All the
//              screen-division / drawing logic lives in the Drawer module.
//////////////////////////////////////////////////////////////////////////////////
module VGA_Interface(
    input  wire        clk,          // 100 MHz system clock
    input  wire        rstn,         // async active-low reset
    input  wire [11:0] pixel_color,  // {R[3:0],G[3:0],B[3:0]} for current pixel

    output reg  [3:0]  vgaRed,
    output reg  [3:0]  vgaGreen,
    output reg  [3:0]  vgaBlue,
    output reg         Hsync,
    output reg         Vsync,
    output wire [10:0] pix_x,        // raw horizontal pixel index (0..H_TOTAL-1)
    output wire [10:0] pix_y,        // raw vertical   pixel index (0..V_TOTAL-1)
    output wire        active        // 1 while inside the 800x600 visible area
);

    // ---- 800x600 @ 72Hz, 50MHz pixel clock, sync = active low ----
    localparam H_VISIBLE = 800;
    localparam H_FRONT   = 56;
    localparam H_SYNC     = 120;
    localparam H_BACK    = 64;
    localparam H_TOTAL   = 1040;

    localparam V_VISIBLE = 600;
    localparam V_FRONT   = 37;
    localparam V_SYNC     = 6;
    localparam V_BACK    = 23;
    localparam V_TOTAL   = 666;

    reg        pix_en;               // 50MHz enable (toggles every 100MHz cycle)
    reg [10:0] hcount;
    reg [10:0] vcount;

    wire visible = (hcount < H_VISIBLE) && (vcount < V_VISIBLE);

    assign pix_x  = hcount;
    assign pix_y  = vcount;
    assign active = visible;

    // pixel-enable generator: high every 2nd system-clock cycle -> 50MHz pace
    always @(posedge clk or negedge rstn) begin
        if (!rstn) pix_en <= 1'b0;
        else       pix_en <= ~pix_en;
    end

    // horizontal / vertical counters advance only on pixel-enable
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            hcount <= 11'd0;
            vcount <= 11'd0;
        end else if (pix_en) begin
            if (hcount == H_TOTAL - 1) begin
                hcount <= 11'd0;
                if (vcount == V_TOTAL - 1) vcount <= 11'd0;
                else                       vcount <= vcount + 1'b1;
            end else begin
                hcount <= hcount + 1'b1;
            end
        end
    end

    // sync + color are registered on the same pixel-enable so they stay aligned
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            Hsync    <= 1'b1;
            Vsync    <= 1'b1;
            vgaRed   <= 4'b0;
            vgaGreen <= 4'b0;
            vgaBlue  <= 4'b0;
        end else if (pix_en) begin
            Hsync <= ~((hcount >= H_VISIBLE + H_FRONT) &&
                       (hcount <  H_VISIBLE + H_FRONT + H_SYNC));
            Vsync <= ~((vcount >= V_VISIBLE + V_FRONT) &&
                       (vcount <  V_VISIBLE + V_FRONT + V_SYNC));

            if (visible) begin
                vgaRed   <= pixel_color[11:8];
                vgaGreen <= pixel_color[7:4];
                vgaBlue  <= pixel_color[3:0];
            end else begin
                vgaRed   <= 4'b0;      // blanking region must be black
                vgaGreen <= 4'b0;
                vgaBlue  <= 4'b0;
            end
        end
    end

endmodule
