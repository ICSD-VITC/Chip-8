`timescale 1ns / 1ps

module tb_keypad_lcd_top;

    // Use 1 MHz in simulation so US = CLK_HZ / 1_000_000 = 1.
    // This keeps all ms/us delays exact while simulating 50x faster than 50 MHz.
    // Do NOT set CLK_HZ below 1_000_000, or US truncates to 0 in the RTL.
    localparam CLK_HZ     = 1_000_000;
    localparam CLK_PERIOD = 1000; // 1000 ns = 1 us per clock cycle

    reg        clk;
    reg        rst;
    reg  [3:0] col;
    wire [3:0] row;
    wire       lcd_rs;
    wire       lcd_rw;
    wire       lcd_en;
    wire [7:0] lcd_data;

    // Instantiate DUT
    keypad_lcd_top #(
        .CLK_HZ(CLK_HZ)
    ) uut (
        .clk      (clk),
        .rst      (rst),
        .col      (col),
        .row      (row),
        .lcd_rs   (lcd_rs),
        .lcd_rw   (lcd_rw),
        .lcd_en   (lcd_en),
        .lcd_data (lcd_data)
    );

    // Clock generation (1 MHz)
    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD / 2) clk = ~clk;
    end

    //--------------------------------------------------------
    // Behavioral 4x4 Matrix Keypad Model (with pull-ups on col)
    // key_matrix[r*4 + c] == 1 means switch at (row r, col c) is closed.
    // Any closed switch pulls col[c] low whenever row[r] is driven low.
    //--------------------------------------------------------
    reg [15:0] key_matrix;
    integer r, c;

    always @(*) begin
        col = 4'b1111;
        for (r = 0; r < 4; r = r + 1) begin
            for (c = 0; c < 4; c = c + 1) begin
                if (key_matrix[r*4 + c] && (row[r] == 1'b0))
                    col[c] = 1'b0;
            end
        end
    end

    //--------------------------------------------------------
    // Self-checking LCD Bus Monitor (captures on falling edge of lcd_en)
    //--------------------------------------------------------
    integer    init_count;
    integer    data_count;
    integer    errors;
    reg  [7:0] last_data;
    reg  [7:0] expected_init;

    always @(negedge lcd_en) begin
        if (!rst) begin
            if (lcd_rw !== 1'b0) begin
                $display("[FAIL] t=%0t: lcd_rw=%b (expected 0)", $time, lcd_rw);
                errors = errors + 1;
            end

            if (lcd_rs === 1'b0) begin
                case (init_count)
                    0:       expected_init = 8'h38;
                    1:       expected_init = 8'h0E;
                    2:       expected_init = 8'h01;
                    3:       expected_init = 8'h06;
                    4:       expected_init = 8'h80;
                    default: expected_init = 8'hFF;
                endcase

                if (lcd_data === expected_init) begin
                    $display("[PASS] t=%0t: LCD Init Cmd #%0d = 0x%02h", $time, init_count, lcd_data);
                end else begin
                    $display("[FAIL] t=%0t: LCD Init Cmd #%0d = 0x%02h (expected 0x%02h)",
                             $time, init_count, lcd_data, expected_init);
                    errors = errors + 1;
                end
                init_count = init_count + 1;
            end else begin
                last_data  = lcd_data;
                data_count = data_count + 1;
                $display("[INFO] t=%0t: LCD Data Write = 0x%02h ('%c')", $time, lcd_data, lcd_data);
            end
        end
    end

    // Helper: compute expected ASCII for key 0..15 ('0'..'9', 'A'..'F')
    function [7:0] expected_ascii;
        input [3:0] val;
        begin
            expected_ascii = (val < 4'd10) ? (8'h30 + val) : (8'h37 + val);
        end
    endfunction

    // Helper: simulate a key press (with brief contact bounce), hold past
    // the 20 ms debounce + scan, release, and check the LCD output
    task press_and_check_key;
        input [1:0] r_idx;
        input [1:0] c_idx;
        reg   [3:0] key_val;
        reg   [7:0] exp;
        integer     prev_writes;
        begin
            key_val     = {r_idx, c_idx};
            exp         = expected_ascii(key_val);
            prev_writes = data_count;

            // Simulate brief mechanical contact bounce (~120 us)
            repeat (3) begin
                key_matrix[key_val] = 1'b1;
                repeat (20) @(posedge clk);
                key_matrix[key_val] = 1'b0;
                repeat (20) @(posedge clk);
            end

            // Hold key steadily for 21 ms (> 20 ms debounce + row scan)
            key_matrix[key_val] = 1'b1;
            repeat (21_000) @(posedge clk);

            // Release key and wait 3 ms for scanner S_REL & LCD T_WAIT (2 ms)
            key_matrix[key_val] = 1'b0;
            repeat (3_000) @(posedge clk);

            if (data_count !== prev_writes + 1) begin
                $display("[FAIL] Key (%0d,%0d) -> expected 1 LCD write, got %0d",
                         r_idx, c_idx, data_count - prev_writes);
                errors = errors + 1;
            end else if (last_data !== exp) begin
                $display("[FAIL] Key (%0d,%0d) -> got 0x%02h ('%c'), expected 0x%02h ('%c')",
                         r_idx, c_idx, last_data, last_data, exp, exp);
                errors = errors + 1;
            end else begin
                $display("[PASS] Key (%0d,%0d) -> '%c' verified on LCD", r_idx, c_idx, last_data);
            end
        end
    endtask

    //--------------------------------------------------------
    // Main Test Sequence
    //--------------------------------------------------------
    integer rr, cc, prev_cnt;

    initial begin
        // Initialize state
        rst        = 1'b1;
        key_matrix = 16'h0000;
        init_count = 0;
        data_count = 0;
        errors     = 0;
        last_data  = 8'h00;

        // Release active-high reset
        repeat (10) @(posedge clk);
        rst = 1'b0;

        // 1. Wait for LCD power-up (20 ms) + 5 init commands (~10 ms)
        $display("\n--- Test 1: LCD Initialization ---");
        repeat (31_000) @(posedge clk);
        if (init_count !== 5) begin
            $display("[FAIL] Expected 5 LCD init commands, got %0d", init_count);
            errors = errors + 1;
        end

        // 2. Glitch / debounce rejection test (5 ms press < 20 ms debounce)
        $display("\n--- Test 2: Debounce Glitch Rejection ---");
        prev_cnt = data_count;
        key_matrix[0] = 1'b1;
        repeat (5_000) @(posedge clk);
        key_matrix[0] = 1'b0;
        repeat (20_000) @(posedge clk); // allow debounce counter to finish
        if (data_count !== prev_cnt) begin
            $display("[FAIL] Glitch triggered an unexpected LCD write!");
            errors = errors + 1;
        end else begin
            $display("[PASS] 5 ms glitch cleanly rejected");
        end

        // 3. Test all 16 keys (0..9, A..F)
        $display("\n--- Test 3: All 16 Keypad Keys ---");
        for (rr = 0; rr < 4; rr = rr + 1) begin
            for (cc = 0; cc < 4; cc = cc + 1) begin
                press_and_check_key(rr[1:0], cc[1:0]);
            end
        end

        // 4. Simultaneous multi-key press on same row (should be ignored)
        $display("\n--- Test 4: Simultaneous Multi-Key Press ---");
        prev_cnt = data_count;
        key_matrix[4] = 1'b1; // Row 1, Col 0 ('4')
        key_matrix[6] = 1'b1; // Row 1, Col 2 ('6')
        repeat (21_000) @(posedge clk);
        key_matrix[4] = 1'b0;
        key_matrix[6] = 1'b0;
        repeat (3_000) @(posedge clk);
        if (data_count !== prev_cnt) begin
            $display("[FAIL] Multi-key press should have been ignored!");
            errors = errors + 1;
        end else begin
            $display("[PASS] Multi-key press on same row ignored");
        end

        // Final verdict
        $display("\n========================================");
        if (errors == 0)
            $display("ALL TESTS PASSED (0 errors)");
        else
            $display("SIMULATION FAILED (%0d errors)", errors);
        $display("========================================\n");

        $finish;
    end

    // Waveform dump (for GTKWave / Icarus Verilog)
    initial begin
        $dumpfile("tb_keypad_lcd_top.vcd");
        $dumpvars(0, tb_keypad_lcd_top);
    end
endmodule
