//============================================================
// 4x4 Keypad -> HD44780 16x2 LCD (8-bit mode)
// Verilog port of the 8051 C program
//   KEY_COL (P0[3:0]) -> col[3:0]   (inputs, need pull-ups)
//   KEY_ROW (P1[3:0]) -> row[3:0]   (outputs, active low)
//   LCD_PORT (P2)     -> lcd_data[7:0]
//   RS=P3.7, RW=P3.6, EN=P3.5 -> lcd_rs, lcd_rw, lcd_en
// Set CLK_HZ to your board's clock frequency.
//============================================================

//------------------------------------------------------------
// Top level
//------------------------------------------------------------
module keypad_lcd_top #(
    parameter CLK_HZ = 50_000_000
)(
    input  wire       clk,
    input  wire       rst,          // active-high reset
    input  wire [3:0] col,          // keypad columns (pull-up)
    output wire [3:0] row,          // keypad rows
    output wire       lcd_rs,
    output wire       lcd_rw,
    output wire       lcd_en,
    output wire [7:0] lcd_data
);

    wire       key_valid;
    wire [7:0] key_ascii;
    wire       lcd_busy;

    keypad_scanner #(.CLK_HZ(CLK_HZ)) u_keypad (
        .clk       (clk),
        .rst       (rst),
        .col       (col),
        .row       (row),
        .key_valid (key_valid),
        .key_ascii (key_ascii)
    );

    lcd_ctrl #(.CLK_HZ(CLK_HZ)) u_lcd (
        .clk      (clk),
        .rst      (rst),
        .wr       (key_valid & ~lcd_busy),
        .rs_in    (1'b1),            // data write
        .data_in  (key_ascii),
        .busy     (lcd_busy),
        .lcd_rs   (lcd_rs),
        .lcd_rw   (lcd_rw),
        .lcd_en   (lcd_en),
        .lcd_data (lcd_data)
    );

endmodule


//------------------------------------------------------------
// Keypad scanner (same flow as get_key() in the C code)
//   1. ground all rows, wait for all keys released
//   2. wait for a key press
//   3. 20 ms debounce, re-check
//   4. scan rows one at a time to find row + column
//   5. output ASCII of '0'..'9','A'..'F' as a 1-cycle pulse
//------------------------------------------------------------
module keypad_scanner #(
    parameter CLK_HZ = 50_000_000
)(
    input  wire       clk,
    input  wire       rst,
    input  wire [3:0] col,
    output reg  [3:0] row,
    output reg        key_valid,
    output reg  [7:0] key_ascii
);

    localparam US       = CLK_HZ / 1_000_000;
    localparam DEBOUNCE = 20_000 * US;     // 20 ms
    localparam SETTLE   = 10 * US;         // 10 us row settle

    localparam S_REL    = 3'd0,  // wait for release
               S_PRESS  = 3'd1,  // wait for press
               S_DEB    = 3'd2,  // debounce
               S_SCAN   = 3'd3,  // drive one row
               S_SETTLE = 3'd4,  // let signals settle
               S_READ   = 3'd5;  // read columns

    reg [2:0]  state;
    reg [24:0] cnt;
    reg [1:0]  ridx;
    reg [1:0]  cidx;
    reg [3:0]  nib;

    // 2-FF synchronizer for the asynchronous column inputs
    reg [3:0] col_s1, col_s;
    always @(posedge clk) begin
        col_s1 <= col;
        col_s  <= col_s1;
    end

    always @(posedge clk) begin
        if (rst) begin
            state     <= S_REL;
            cnt       <= 0;
            ridx      <= 0;
            row       <= 4'b0000;
            key_valid <= 1'b0;
            key_ascii <= 8'h00;
        end else begin
            key_valid <= 1'b0;

            case (state)
                // K1: ground all rows, wait until all keys released
                S_REL: begin
                    row <= 4'b0000;
                    cnt <= 0;
                    if (col_s == 4'b1111)
                        state <= S_PRESS;
                end

                // K2: wait for a key press
                S_PRESS: begin
                    row <= 4'b0000;
                    cnt <= 0;
                    if (col_s != 4'b1111)
                        state <= S_DEB;
                end

                // OVER: 20 ms debounce, then check again
                S_DEB: begin
                    row <= 4'b0000;
                    if (cnt == DEBOUNCE - 1) begin
                        cnt <= 0;
                        if (col_s == 4'b1111)
                            state <= S_PRESS;    // false trigger
                        else begin
                            ridx  <= 0;
                            state <= S_SCAN;
                        end
                    end else
                        cnt <= cnt + 1;
                end

                // OVER1: ground one row at a time (FE, FD, FB, F7)
                S_SCAN: begin
                    case (ridx)
                        2'd0: row <= 4'b1110;
                        2'd1: row <= 4'b1101;
                        2'd2: row <= 4'b1011;
                        2'd3: row <= 4'b0111;
                    endcase
                    cnt   <= 0;
                    state <= S_SETTLE;
                end

                S_SETTLE: begin
                    if (cnt == SETTLE - 1) begin
                        cnt   <= 0;
                        state <= S_READ;
                    end else
                        cnt <= cnt + 1;
                end

                // Read columns; if a zero is found -> decode (FIND / MATCH)
                S_READ: begin
                    if (col_s != 4'b1111) begin
                        case (col_s)
                            4'b1110: begin nib <= {ridx, 2'd0}; key_valid <= 1'b1;
                                           key_ascii <= ({ridx,2'd0} < 10) ? (8'h30 + {ridx,2'd0}) : (8'h37 + {ridx,2'd0}); end
                            4'b1101: begin nib <= {ridx, 2'd1}; key_valid <= 1'b1;
                                           key_ascii <= ({ridx,2'd1} < 10) ? (8'h30 + {ridx,2'd1}) : (8'h37 + {ridx,2'd1}); end
                            4'b1011: begin nib <= {ridx, 2'd2}; key_valid <= 1'b1;
                                           key_ascii <= ({ridx,2'd2} < 10) ? (8'h30 + {ridx,2'd2}) : (8'h37 + {ridx,2'd2}); end
                            4'b0111: begin nib <= {ridx, 2'd3}; key_valid <= 1'b1;
                                           key_ascii <= ({ridx,2'd3} < 10) ? (8'h30 + {ridx,2'd3}) : (8'h37 + {ridx,2'd3}); end
                            default: ;   // multiple keys: ignore
                        endcase
                        state <= S_REL;           // wait for release before next key
                    end else if (ridx == 2'd3) begin
                        state <= S_REL;           // nothing found, restart
                    end else begin
                        ridx  <= ridx + 1'b1;
                        state <= S_SCAN;
                    end
                end

                default: state <= S_REL;
            endcase
        end
    end

endmodule


//------------------------------------------------------------
// HD44780 LCD controller (8-bit mode, write-only, RW = 0)
// Power-up init: 0x38, 0x0E, 0x01, 0x06, 0x80  (same as lcd_init())
// Pulse 'wr' while busy=0 to send a command (rs_in=0) or data (rs_in=1)
//------------------------------------------------------------
module lcd_ctrl #(
    parameter CLK_HZ = 50_000_000
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       wr,
    input  wire       rs_in,
    input  wire [7:0] data_in,
    output wire       busy,
    output reg        lcd_rs,
    output wire       lcd_rw,
    output reg        lcd_en,
    output reg  [7:0] lcd_data
);

    localparam US      = CLK_HZ / 1_000_000;
    localparam T_POWER = 20_000 * US;   // 20 ms after power-up
    localparam T_PULSE = 2 * US;        // setup / EN-high time (2 us)
    localparam T_WAIT  = 2_000 * US;    // 2 ms after each write (covers Clear)

    localparam S_POWER = 3'd0,
               S_LOAD  = 3'd1,
               S_IDLE  = 3'd2,
               S_SETUP = 3'd3,
               S_EN    = 3'd4,
               S_WAIT  = 3'd5;

    reg [2:0]  state;
    reg [24:0] cnt;
    reg [2:0]  init_idx;
    reg        init_done;

    assign lcd_rw = 1'b0;                 // write only
    assign busy   = (state != S_IDLE);

    // Initialization command ROM
    reg [7:0] init_rom;
    always @(*) begin
        case (init_idx)
            3'd0:    init_rom = 8'h38;    // 2 lines, 5x7
            3'd1:    init_rom = 8'h0E;    // display on, cursor blinking
            3'd2:    init_rom = 8'h01;    // clear display
            3'd3:    init_rom = 8'h06;    // increment cursor
            default: init_rom = 8'h80;    // cursor to line 1 start
        endcase
    end

    always @(posedge clk) begin
        if (rst) begin
            state     <= S_POWER;
            cnt       <= 0;
            init_idx  <= 0;
            init_done <= 1'b0;
            lcd_rs    <= 1'b0;
            lcd_en    <= 1'b0;
            lcd_data  <= 8'h00;
        end else begin
            case (state)
                S_POWER: begin
                    if (cnt == T_POWER - 1) begin
                        cnt   <= 0;
                        state <= S_LOAD;
                    end else
                        cnt <= cnt + 1;
                end

                S_LOAD: begin             // load next init command
                    lcd_rs   <= 1'b0;
                    lcd_data <= init_rom;
                    cnt      <= 0;
                    state    <= S_SETUP;
                end

                S_IDLE: begin
                    lcd_en <= 1'b0;
                    cnt    <= 0;
                    if (wr) begin
                        lcd_rs   <= rs_in;
                        lcd_data <= data_in;
                        state    <= S_SETUP;
                    end
                end

                S_SETUP: begin            // RS/data stable before EN rises
                    if (cnt == T_PULSE - 1) begin
                        cnt    <= 0;
                        lcd_en <= 1'b1;
                        state  <= S_EN;
                    end else
                        cnt <= cnt + 1;
                end

                S_EN: begin               // EN high
                    if (cnt == T_PULSE - 1) begin
                        cnt    <= 0;
                        lcd_en <= 1'b0;   // falling edge latches data
                        state  <= S_WAIT;
                    end else
                        cnt <= cnt + 1;
                end

                S_WAIT: begin             // LCD internal execution time
                    if (cnt == T_WAIT - 1) begin
                        cnt <= 0;
                        if (!init_done) begin
                            if (init_idx == 3'd4) begin
                                init_done <= 1'b1;
                                state     <= S_IDLE;
                            end else begin
                                init_idx <= init_idx + 1'b1;
                                state    <= S_LOAD;
                            end
                        end else
                            state <= S_IDLE;
                    end else
                        cnt <= cnt + 1;
                end

                default: state <= S_POWER;
            endcase
        end
    end

endmodule
