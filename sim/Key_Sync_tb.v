`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Testbench: Key_Sync_tb
// Purpose  : EXHAUSTIVE test of the keyboard decoder over EVERY scancode (0..255).
//            For each code we drive one synchronized key press and check the
//            decoded outputs: the four arrow keys give the right direction pulse,
//            Enter gives a restart pulse, and every other code produces no pulse.
//////////////////////////////////////////////////////////////////////////////////
module Key_Sync_tb;

    reg        clk = 0, rstn, keyPressed;
    reg  [7:0] scancode;
    wire [1:0] dir;
    wire       dir_valid, restart;
    integer    errors = 0, c;

    localparam UP=2'd0, DOWN=2'd1, LEFT=2'd2, RIGHT=2'd3;

    Key_Sync dut (.clk(clk), .rstn(rstn), .keyPressed(keyPressed), .scancode(scancode),
                  .dir(dir), .dir_valid(dir_valid), .restart(restart));

    always #5 clk = ~clk;

    // expected decode for a scancode
    task expected(input [7:0] sc, output want_dv, output want_rs, output [1:0] want_dir);
        begin
            want_dv = 1'b0; want_rs = 1'b0; want_dir = 2'd0;
            case (sc)
                8'h75: begin want_dv=1; want_dir=UP;    end
                8'h73: begin want_dv=1; want_dir=DOWN;  end
                8'h6B: begin want_dv=1; want_dir=LEFT;  end
                8'h74: begin want_dv=1; want_dir=RIGHT; end
                8'h5A: begin want_rs=1;                 end
                default: ;
            endcase
        end
    endtask

    task press_and_check(input [7:0] sc);
        integer k;
        reg dv, rs; reg [1:0] dcap;
        reg wdv, wrs; reg [1:0] wdir;
        begin
            expected(sc, wdv, wrs, wdir);
            dv=0; rs=0; dcap=2'd0;
            @(negedge clk); scancode = sc; keyPressed = 1'b1;
            @(negedge clk); keyPressed = 1'b0;
            for (k = 0; k < 8; k = k + 1) begin
                @(negedge clk);
                if (dir_valid) begin dv = 1; dcap = dir; end
                if (restart)   rs = 1;
            end
            if (!(dv === wdv && rs === wrs && (wdv !== 1'b1 || dcap === wdir))) begin
                $display("  FAIL sc=%h got dv=%b rs=%b dir=%0d ; want dv=%b rs=%b dir=%0d",
                          sc, dv, rs, dcap, wdv, wrs, wdir);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        rstn = 1'b0; keyPressed = 1'b0; scancode = 8'h00;
        repeat (4) @(negedge clk);
        rstn = 1'b1;
        @(negedge clk);
        for (c = 0; c < 256; c = c + 1) press_and_check(c[7:0]);
        if (errors == 0) $display("[Key_Sync_tb] ALL 256 SCANCODES PASSED");
        else             $display("[Key_Sync_tb] %0d FAILURE(S)", errors);
        $finish;
    end

endmodule
