`timescale 1ns / 1ps

//////////////////////////////////////////////////////////////////////////////////
// Company:  Tel Aviv University
// Engineer: <malak abu shkara> , <maisam atamleh>
//
// Module Name: Snake_Game
//
// Description:
// Main game logic of the Snake project.
//
// The module is responsible for:
// 1. Storing the snake body.
// 2. Moving the snake.
// 3. Preventing immediate direction reversal.
// 4. Detecting wall and self collisions.
// 5. Detecting food consumption.
// 6. Generating new food positions.
// 7. Updating the score.
// 8. Controlling the start screen and game-over state.
//
// The design is fully parametric in the grid dimensions.
//
// MEMORY:
// occ[]  = one bit for every cell.
//          A value of 1 means that the cell is occupied by the snake.
//
// body[] = FIFO memory containing the snake cells.
//          The oldest cell is the tail.
//
// TIMING:
// The next move is calculated and registered before the movement tick.
// This reduces the combinational critical path.
//
// Direction encoding:
// UP=0, DOWN=1, LEFT=2, RIGHT=3
//
// Opposite direction:
// direction ^ 1
//////////////////////////////////////////////////////////////////////////////////

module Snake_Game #(
    parameter GRID_W = 40,
    parameter GRID_H = 30
)(
    //======================================================================
    // Clock and control inputs
    //======================================================================
    input  wire        clk,
    input  wire        rstn,
    input  wire        tick,

    //======================================================================
    // Keyboard direction inputs
    //======================================================================
    input  wire [1:0]  dir_in,
    input  wire        dir_valid,
    input  wire        restart,

    //======================================================================
    // Grid query interface
    //
    // The Drawer supplies q_x and q_y.
    // q_snake indicates whether that cell contains the snake.
    //======================================================================
    input  wire [5:0]  q_x,
    input  wire [5:0]  q_y,
    output wire        q_snake,

    //======================================================================
    // Game outputs
    //======================================================================
    output reg  [5:0]  head_x,
    output reg  [5:0]  head_y,
    output reg  [5:0]  food_x,
    output reg  [5:0]  food_y,
    output reg  [1:0]  head_dir,
    output reg  [13:0] score,

    //======================================================================
    // Game-state outputs
    //======================================================================
    output wire        in_play,
    output wire        game_over,
    output wire        start_screen
);


    //======================================================================
    // Direction Encoding
    //======================================================================

    localparam UP    = 2'd0,
               DOWN  = 2'd1,
               LEFT  = 2'd2,
               RIGHT = 2'd3;


    //======================================================================
    // Grid Size
    //======================================================================

    localparam N_CELLS = GRID_W * GRID_H;


    //======================================================================
    // Finite State Machine States
    //
    // S_CLEAR : Clear the occupancy memory.
    // S_SETUP : Place the initial three-cell snake.
    // S_IDLE  : Wait for the next movement tick.
    // S_CALC  : Calculate and perform the next movement.
    // S_WTAIL : Remove the previous tail cell.
    // S_FOOD  : Find a new legal food position.
    // S_OVER  : Game-over state.
    // S_START : Start screen, waiting for Enter.
    //======================================================================

    localparam S_CLEAR = 4'd0,
               S_SETUP = 4'd1,
               S_IDLE  = 4'd2,
               S_CALC  = 4'd3,
               S_WTAIL = 4'd4,
               S_FOOD  = 4'd5,
               S_OVER  = 4'd6,
               S_START = 4'd7;


    //======================================================================
    // Main FSM State Register
    //======================================================================

    reg [3:0] st = S_CLEAR;


    //======================================================================
    // First-Boot Flag
    //
    // This flag is initially 1.
    // It causes the start screen to appear only after programming.
    //
    // After the first Enter press, it becomes 0.
    // Later restarts start the game directly without showing the menu again.
    //======================================================================

    reg first_boot = 1'b1;


    //======================================================================
    // Snake Body FIFO Size
    //
    // RING is chosen according to the total number of grid cells.
    // RBITS is the required address width for that FIFO.
    //======================================================================

    localparam RING  = (GRID_W*GRID_H <= 2048) ? 2048 :
                       (GRID_W*GRID_H <= 4096) ? 4096 : 8192;

    localparam RBITS = (RING == 2048) ? 11 :
                       (RING == 4096) ? 12 : 13;


    //======================================================================
    // Initial Snake Position
    //
    // HX and HY are the center coordinates of the game grid.
    //======================================================================

    localparam integer HX = GRID_W/2;
    localparam integer HY = GRID_H/2;


    //======================================================================
    // Internal Control Registers
    //======================================================================

    reg [12:0] clr_addr;
    reg [1:0]  setcnt;
    reg [1:0]  next_dir;
    reg [15:0] lfsr;

    reg [RBITS-1:0] head_ptr;
    reg [RBITS-1:0] tail_ptr;


    //======================================================================
    // Occupancy Grid Memory
    //
    // occ[cell] = 1 means that the cell contains part of the snake.
    // occ[cell] = 0 means that the cell is empty.
    //
    // This memory is implemented as distributed LUT RAM.
    // It provides asynchronous reading and synchronous writing.
    //======================================================================

    (* ram_style = "distributed" *)
    reg occ [0:N_CELLS-1];

    reg        occ_we;
    reg [12:0] occ_waddr;
    reg        occ_wdata;


    //======================================================================
    // Occupancy Memory Write Process
    //======================================================================

    always @(posedge clk) begin
        if (occ_we)
            occ[occ_waddr] <= occ_wdata;
    end


    //======================================================================
    // Snake Body FIFO Memory
    //
    // body[] stores the snake cells in movement order.
    //
    // tail_ptr points to the current tail.
    // head_ptr points to the location where the next head cell is written.
    //
    // This memory is intended to infer block RAM.
    //======================================================================

    reg [12:0] body [0:RING-1];

    reg             body_we;
    reg [RBITS-1:0] body_waddr;
    reg [12:0]      body_wdata;


    //======================================================================
    // Body FIFO Write Process
    //======================================================================

    always @(posedge clk) begin
        if (body_we)
            body[body_waddr] <= body_wdata;
    end


    //======================================================================
    // Tail Read Register
    //
    // Block RAM has synchronous read behavior.
    // Therefore, the current tail cell is registered in tail_idx_r.
    //======================================================================

    reg [12:0] tail_idx_r;

    always @(posedge clk)
        tail_idx_r <= body[tail_ptr];


    //======================================================================
    // Next Direction Selection
    //
    // apply_dir chooses the direction that will actually be applied.
    //
    // If next_dir is opposite to head_dir, the current direction is kept.
    // Opposite directions differ by XOR with 01.
    //======================================================================

    reg [1:0] apply_dir;


    //======================================================================
    // Combinational Next-Head Coordinates
    //
    // nx and ny are the coordinates the head will move to.
    //======================================================================

    reg [5:0] nx;
    reg [5:0] ny;

    always @(*) begin
        apply_dir = (next_dir == (head_dir ^ 2'b01)) ?
                    head_dir :
                    next_dir;

        nx = head_x;
        ny = head_y;

        case (apply_dir)
            UP:    ny = head_y - 1'b1;
            DOWN:  ny = head_y + 1'b1;
            LEFT:  nx = head_x - 1'b1;
            RIGHT: nx = head_x + 1'b1;
        endcase
    end


    //======================================================================
    // Next Cell Address
    //
    // Converts two-dimensional grid coordinates into a one-dimensional
    // memory address.
    //
    // index = row * GRID_W + column
    //======================================================================

    wire [12:0] nidx = ny*GRID_W + nx;


    //======================================================================
    // Food Collision Detection
    //
    // grow becomes 1 when the next head location equals the food location.
    //======================================================================

    wire grow = (nx == food_x) && (ny == food_y);


    //======================================================================
    // Wall Collision Detection
    //
    // The outermost grid cells are treated as walls.
    //======================================================================

    wire hit_wall = (nx == 0)          ||
                    (nx == GRID_W-1)   ||
                    (ny == 0)          ||
                    (ny == GRID_H-1);


    //======================================================================
    // Registered Next-Move Evaluation
    //
    // The combinational movement values are registered every clock cycle.
    //
    // When a movement tick arrives, the FSM uses these registered values.
    // This reduces the timing path between the head position and RAM writes.
    //======================================================================

    reg [1:0]  apply_dir_r;
    reg [5:0]  nx_r;
    reg [5:0]  ny_r;
    reg [12:0] nidx_r;
    reg        grow_r;
    reg        hitwall_r;
    reg        occ_next_r;

    always @(posedge clk) begin
        apply_dir_r <= apply_dir;
        nx_r        <= nx;
        ny_r        <= ny;
        nidx_r      <= nidx;
        grow_r      <= grow;
        hitwall_r   <= hit_wall;
        occ_next_r  <= occ[nidx];
    end


    //======================================================================
    // Self-Collision Detection
    //
    // If the next cell is already occupied, the snake hits itself.
    //======================================================================

    wire hit_self_r = occ_next_r;


    //======================================================================
    // Food Candidate Generation
    //
    // Candidate coordinates are taken from different LFSR bits.
    //======================================================================

    wire [5:0] cand_x = lfsr[5:0];
    wire [5:0] cand_y = lfsr[13:8];


    //======================================================================
    // Food Candidate Memory Address
    //======================================================================

    wire [12:0] cand_i = cand_y*GRID_W + cand_x;


    //======================================================================
    // Registered Food Candidate Evaluation
    //
    // The candidate coordinates, range check, and occupancy test
    // are registered to improve timing.
    //======================================================================

    reg [5:0] cand_x_r;
    reg [5:0] cand_y_r;
    reg       occ_cand_r;
    reg       cand_rng_r;

    always @(posedge clk) begin
        cand_x_r   <= cand_x;
        cand_y_r   <= cand_y;
        occ_cand_r <= occ[cand_i];

        cand_rng_r <= (cand_x >= 1)        &&
                      (cand_x <= GRID_W-2) &&
                      (cand_y >= 1)        &&
                      (cand_y <= GRID_H-2);
    end


    //======================================================================
    // Valid Food Candidate
    //
    // A food candidate is valid when:
    // 1. It is inside the playable grid.
    // 2. It is not occupied by the snake.
    //======================================================================

    wire cand_ok_r = cand_rng_r && !occ_cand_r;


    //======================================================================
    // Initial Snake Placement
    //
    // The initial snake contains three horizontal cells:
    //
    // setcnt = 0 -> left cell
    // setcnt = 1 -> middle cell
    // setcnt = 2 -> head cell
    //======================================================================

    reg [12:0] setup_cell;

    always @(*) begin
        case (setcnt)
            2'd0:
                setup_cell = HY*GRID_W + (HX-2);

            2'd1:
                setup_cell = HY*GRID_W + (HX-1);

            default:
                setup_cell = HY*GRID_W + HX;
        endcase
    end


    //======================================================================
    // Drawer Query Output
    //
    // The Drawer asks whether coordinate (q_x,q_y) contains the snake.
    //
    // If the coordinate is outside the grid, q_snake is 0.
    //======================================================================

    assign q_snake = (q_x < GRID_W && q_y < GRID_H) ?
                     occ[q_y*GRID_W + q_x] :
                     1'b0;


    //======================================================================
    // Game-State Output Signals
    //======================================================================

    assign in_play = (st == S_IDLE)  ||
                     (st == S_CALC)  ||
                     (st == S_WTAIL) ||
                     (st == S_FOOD);

    assign game_over = (st == S_OVER);

    assign start_screen = (st == S_START);


    //======================================================================
    // Memory Write Control
    //
    // This combinational block determines which memory is written
    // according to the current FSM state.
    //
    // Default values disable both write enables.
    //======================================================================

    always @(*) begin

        // Default occupancy-memory values
        occ_we    = 1'b0;
        occ_waddr = 13'd0;
        occ_wdata = 1'b0;

        // Default body-memory values
        body_we    = 1'b0;
        body_waddr = {RBITS{1'b0}};
        body_wdata = 13'd0;

        case (st)

            //--------------------------------------------------------------
            // Clear occupancy memory
            //--------------------------------------------------------------
            S_CLEAR: begin
                occ_we    = 1'b1;
                occ_waddr = clr_addr;
                occ_wdata = 1'b0;
            end


            //--------------------------------------------------------------
            // Place one initial snake cell
            //--------------------------------------------------------------
            S_SETUP: begin
                occ_we    = 1'b1;
                occ_waddr = setup_cell;
                occ_wdata = 1'b1;

                body_we    = 1'b1;
                body_waddr = setcnt;
                body_wdata = setup_cell;
            end


            //--------------------------------------------------------------
            // Add the new head cell
            //--------------------------------------------------------------
            S_CALC: begin
                if (!(hitwall_r || hit_self_r)) begin
                    occ_we    = 1'b1;
                    occ_waddr = nidx_r;
                    occ_wdata = 1'b1;

                    body_we    = 1'b1;
                    body_waddr = head_ptr;
                    body_wdata = nidx_r;
                end
            end


            //--------------------------------------------------------------
            // Remove the previous tail cell
            //--------------------------------------------------------------
            S_WTAIL: begin
                occ_we    = 1'b1;
                occ_waddr = tail_idx_r;
                occ_wdata = 1'b0;
            end


            //--------------------------------------------------------------
            // Other states do not write memory
            //--------------------------------------------------------------
            default: ;
        endcase
    end


    //======================================================================
    // Main Game Finite State Machine
    //
    // This sequential block controls:
    // 1. Reset behavior
    // 2. Direction updates
    // 3. Enter/restart behavior
    // 4. Memory clearing
    // 5. Snake initialization
    // 6. Snake movement
    // 7. Tail removal
    // 8. Food generation
    // 9. Game-over behavior
    //======================================================================

    always @(posedge clk or negedge rstn) begin

        //==================================================================
        // Asynchronous Active-Low Reset
        //==================================================================
        if (!rstn) begin
            st         <= S_CLEAR;
            clr_addr   <= 13'd0;
            lfsr       <= 16'hACE1;

            head_dir   <= RIGHT;
            next_dir   <= RIGHT;

            score      <= 14'd0;

            head_x     <= HX[5:0];
            head_y     <= HY[5:0];

            food_x     <= (GRID_W-3);
            food_y     <= HY[5:0];

            head_ptr   <= 0;
            tail_ptr   <= 0;
            setcnt     <= 2'd0;

            first_boot <= 1'b1;
        end

        else begin

            //==============================================================
            // LFSR Update
            //
            // Produces a pseudo-random sequence used for food generation.
            //==============================================================
            lfsr <= {
                lfsr[14:0],
                lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]
            };


            //==============================================================
            // Direction Update
            //
            // The requested direction is saved only if:
            // 1. dir_valid is active.
            // 2. The direction is not opposite to the current direction.
            //==============================================================
            if (dir_valid && (dir_in != (head_dir ^ 2'b01)))
                next_dir <= dir_in;


            //==============================================================
            // Enter / Restart Handling
            //
            // On the start screen:
            //     Enter starts the first game.
            //
            // In every other state:
            //     Enter performs a full game restart.
            //
            // first_boot is cleared so the start screen is not shown again.
            //==============================================================
            if (restart) begin
                first_boot <= 1'b0;

                if (st == S_START) begin
                    st <= S_IDLE;
                end

                else begin
                    st       <= S_CLEAR;
                    clr_addr <= 13'd0;
                end
            end

            else begin

                //==========================================================
                // Main FSM State Selection
                //==========================================================
                case (st)

                    //------------------------------------------------------
                    // S_CLEAR
                    //
                    // Clear one occupancy-memory cell every clock cycle.
                    //------------------------------------------------------
                    S_CLEAR: begin
                        if (clr_addr == N_CELLS-1) begin
                            st     <= S_SETUP;
                            setcnt <= 2'd0;
                        end

                        else begin
                            clr_addr <= clr_addr + 1'b1;
                        end
                    end


                    //------------------------------------------------------
                    // S_SETUP
                    //
                    // Place the initial three-cell snake.
                    //------------------------------------------------------
                    S_SETUP: begin
                        case (setcnt)

                            2'd0: begin
                                setcnt <= 2'd1;
                            end

                            2'd1: begin
                                setcnt <= 2'd2;
                            end

                            default: begin
                                head_x   <= HX[5:0];
                                head_y   <= HY[5:0];

                                head_dir <= RIGHT;
                                next_dir <= RIGHT;

                                head_ptr <= 3;
                                tail_ptr <= 0;

                                score    <= 14'd0;

                                food_x   <= (GRID_W-3);
                                food_y   <= HY[5:0];

                                st <= first_boot ?
                                      S_START :
                                      S_IDLE;
                            end
                        endcase
                    end


                    //------------------------------------------------------
                    // S_START
                    //
                    // Keep showing the start menu until Enter is pressed.
                    //------------------------------------------------------
                    S_START: begin
                        st <= S_START;
                    end


                    //------------------------------------------------------
                    // S_IDLE
                    //
                    // Wait for the next movement tick.
                    //------------------------------------------------------
                    S_IDLE: begin
                        if (tick)
                            st <= S_CALC;
                    end


                    //------------------------------------------------------
                    // S_CALC
                    //
                    // Evaluate the registered next cell.
                    //
                    // If collision occurs:
                    //     Move to S_OVER.
                    //
                    // Otherwise:
                    //     Add a new head.
                    //     Update the direction.
                    //     Either remove the tail or generate new food.
                    //------------------------------------------------------
                    S_CALC: begin
                        if (hitwall_r || hit_self_r) begin
                            st <= S_OVER;
                        end

                        else begin
                            head_ptr <= head_ptr + 1'b1;

                            head_x   <= nx_r;
                            head_y   <= ny_r;

                            head_dir <= apply_dir_r;

                            if (grow_r) begin
                                score <= score + 1'b1;
                                st    <= S_FOOD;
                            end

                            else begin
                                st <= S_WTAIL;
                            end
                        end
                    end


                    //------------------------------------------------------
                    // S_WTAIL
                    //
                    // Advance the tail pointer after the previous tail
                    // cell has been cleared from occupancy memory.
                    //------------------------------------------------------
                    S_WTAIL: begin
                        tail_ptr <= tail_ptr + 1'b1;
                        st       <= S_IDLE;
                    end


                    //------------------------------------------------------
                    // S_FOOD
                    //
                    // Continue checking pseudo-random candidate positions
                    // until a valid empty cell is found.
                    //------------------------------------------------------
                    S_FOOD: begin
                        if (cand_ok_r) begin
                            food_x <= cand_x_r;
                            food_y <= cand_y_r;
                            st     <= S_IDLE;
                        end
                    end


                    //------------------------------------------------------
                    // S_OVER
                    //
                    // Remain in game-over until Enter is pressed.
                    //------------------------------------------------------
                    S_OVER: begin
                        st <= S_OVER;
                    end


                    //------------------------------------------------------
                    // Safety default
                    //------------------------------------------------------
                    default: begin
                        st <= S_CLEAR;
                    end
                endcase
            end
        end
    end

endmodule