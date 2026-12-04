`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: Ps2_Interface
// Description: Reads make/break codes from the PS/2 keyboard. Samples on the
//              falling edge of PS2Clk into an 11-bit shift register. When a full
//              frame is captured it decodes press/release, ignoring E0 (extended)
//              prefixes and handling F0 (break). 'keyPressed' pulses (in the
//              PS2Clk domain) when a NEW key press is seen; 'scancode' holds it.
//
//              NOTE: keyPressed / scancode are in the PS2Clk domain. They are
//              synchronized to the 100MHz domain in Key_Sync before use.
//////////////////////////////////////////////////////////////////////////////////
module Ps2_Interface(
    input  wire       PS2Clk,
    input  wire       rstn,
    input  wire       PS2Data,

    output reg [7:0]  scancode,
    output reg        keyPressed
);

    reg [10:0] packet;
    reg [3:0]  bit_count;
    reg        break_seen;
    reg        key_down;

    wire [10:0] next_packet   = {PS2Data, packet[10:1]};
    wire [7:0]  received_byte = next_packet[8:1];

    always @(negedge PS2Clk or negedge rstn) begin
        if (!rstn) begin
            packet     <= 11'b0;
            bit_count  <= 4'd0;
            scancode   <= 8'b0;
            keyPressed <= 1'b0;
            break_seen <= 1'b0;
            key_down   <= 1'b0;
        end else begin
            keyPressed <= 1'b0;
            packet     <= next_packet;

            if (bit_count == 4'd10) begin
                bit_count <= 4'd0;

                if (received_byte == 8'hE0) begin
                    // ignore extended prefix
                end else if (received_byte == 8'hF0) begin
                    break_seen <= 1'b1;
                end else begin
                    if (break_seen) begin
                        break_seen <= 1'b0;
                        if (received_byte == scancode) key_down <= 1'b0;
                    end else begin
                        if (!key_down || received_byte != scancode)
                            keyPressed <= 1'b1;
                        scancode <= received_byte;
                        key_down <= 1'b1;
                    end
                end
            end else begin
                bit_count <= bit_count + 1'b1;
            end
        end
    end

endmodule
