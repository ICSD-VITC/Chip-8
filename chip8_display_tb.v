`timescale 1ns / 1ps

module chip8_display_tb;

    // =========================================
    // 1. INPUT SIGNALS
    // =========================================

    reg clk_chip = 0;
    reg clk_vga  = 0;
    reg rst = 1;

    reg clear = 0;
    reg pixel_we = 0;

    reg [5:0] pixel_x = 0;
    reg [4:0] pixel_y = 0;
    reg pixel_data = 0;

    reg [5:0] inspect_x = 0;
    reg [4:0] inspect_y = 0;

    // =========================================
    // 2. OUTPUT SIGNALS
    // =========================================

    wire inspect_pixel;
    wire hsync;
    wire vsync;
    wire [2:0] rgb;
    wire [9:0] vga_x;
    wire [9:0] vga_y;

    // =========================================
    // 3. TESTBENCH VARIABLES
    // =========================================

    integer passed = 0;
    integer failed = 0;
    integer i, j;
    integer pulse_count;
    reg [9:0] saved_x;

    // =========================================
    // 4. CLOCK GENERATION
    // =========================================

    // Accelerated CHIP-8 clock for simulation.
    // Replace with the required simulated frequency if needed.
    always #10 clk_chip = ~clk_chip;

    // Approximately 27 MHz FPGA clock.
    always #18.518 clk_vga = ~clk_vga;

    // =========================================
    // 5. DEVICE UNDER TEST (DUT)
    // =========================================
    //
    // The DUT must implement this proposed interface.
    // The inspect_* ports are verification/debug ports.
    //
    chip8_display DUT (
        .clk_chip(clk_chip),
        .clk_vga(clk_vga),
        .rst(rst),
        .clear(clear),
        .pixel_we(pixel_we),
        .pixel_x(pixel_x),
        .pixel_y(pixel_y),
        .pixel_data(pixel_data),
        .inspect_x(inspect_x),
        .inspect_y(inspect_y),
        .inspect_pixel(inspect_pixel),
        .hsync(hsync),
        .vsync(vsync),
        .rgb(rgb),
        .vga_x(vga_x),
        .vga_y(vga_y)
    );

    // =========================================
    // 6. TASK: WRITE ONE PIXEL
    // =========================================

    task write_pixel;
        input [5:0] x;
        input [4:0] y;
        input data;
        begin
            @(negedge clk_chip);
            pixel_x = x;
            pixel_y = y;
            pixel_data = data;
            pixel_we = 1;

            @(negedge clk_chip);
            pixel_we = 0;
        end
    endtask

    // =========================================
    // 7. TASK: CHECK ONE PIXEL
    // =========================================

    task check_pixel;
        input [5:0] x;
        input [4:0] y;
        input expected;
        begin
            @(negedge clk_chip);
            inspect_x = x;
            inspect_y = y;
            #1;

            if (inspect_pixel === expected) begin
                $display("PASS: Pixel (%0d,%0d) = %b",
                         x, y, expected);
                passed = passed + 1;
            end
            else begin
                $display("FAIL: Pixel (%0d,%0d), Expected=%b Got=%b",
                         x, y, expected, inspect_pixel);
                failed = failed + 1;
            end
        end
    endtask

    // =========================================
    // 8. TASK: CLEAR FRAMEBUFFER
    // =========================================

    task clear_screen;
        begin
            @(negedge clk_chip);
            clear = 1;

            @(negedge clk_chip);
            clear = 0;

            repeat (3)
                @(negedge clk_chip);
        end
    endtask

    // =========================================
    // 9. MAIN TEST SEQUENCE
    // =========================================

    initial begin
        $display("");
        $display("==================================");
        $display(" CHIP-8 DISPLAY VERIFICATION");
        $display("==================================");

        // TEST 1: RESET
        $display("\nTEST 1: RESET");
        repeat (3) @(negedge clk_chip);
        rst = 0;
        repeat (3) @(negedge clk_chip);

        check_pixel(0, 0, 0);
        check_pixel(63, 31, 0);

        // TEST 2: WHITE PIXEL WRITING
        $display("\nTEST 2: WHITE PIXEL WRITING");
        write_pixel(10, 10, 1);
        check_pixel(10, 10, 1);

        // TEST 3: BLACK PIXEL WRITING
        $display("\nTEST 3: BLACK PIXEL WRITING");
        write_pixel(10, 10, 0);
        check_pixel(10, 10, 0);

        // TEST 4: INDEPENDENT PIXEL STORAGE
        $display("\nTEST 4: INDEPENDENT PIXEL STORAGE");
        write_pixel(5, 5, 1);
        write_pixel(20, 15, 1);

        check_pixel(5, 5, 1);
        check_pixel(20, 15, 1);
        check_pixel(5, 6, 0);
        check_pixel(21, 15, 0);

        // TEST 5: CORNER PIXEL VERIFICATION
        $display("\nTEST 5: CORNER PIXEL VERIFICATION");
        write_pixel(0, 0, 1);
        write_pixel(63, 0, 1);
        write_pixel(0, 31, 1);
        write_pixel(63, 31, 1);

        check_pixel(0, 0, 1);
        check_pixel(63, 0, 1);
        check_pixel(0, 31, 1);
        check_pixel(63, 31, 1);

        // TEST 6: CHECKERBOARD PATTERN
        $display("\nTEST 6: CHECKERBOARD PATTERN");
        clear_screen();

        for (j = 0; j < 32; j = j + 1) begin
            for (i = 0; i < 64; i = i + 1) begin
                write_pixel(i, j, (i + j) % 2);
            end
        end

        check_pixel(0, 0, 0);
        check_pixel(1, 0, 1);
        check_pixel(0, 1, 1);
        check_pixel(1, 1, 0);
        check_pixel(63, 31, 0);

        // TEST 7: OVERWRITING PIXELS
        $display("\nTEST 7: OVERWRITING PIXELS");
        write_pixel(15, 15, 1);
        write_pixel(15, 15, 0);
        check_pixel(15, 15, 0);

        // TEST 8: CLEAR ENTIRE FRAMEBUFFER
        $display("\nTEST 8: CLEAR DISPLAY");
        clear_screen();

        check_pixel(0, 0, 0);
        check_pixel(10, 10, 0);
        check_pixel(32, 16, 0);
        check_pixel(63, 31, 0);

        // TEST 9: INDEPENDENT CLOCK OPERATION
        // This checks that VGA scan coordinates continue to change
        // while the CHIP-8 clock is held low.
        $display("\nTEST 9: INDEPENDENT CLOCK OPERATION");
        @(negedge clk_vga);
        saved_x = vga_x;

        force clk_chip = 0;
        repeat (100) @(negedge clk_vga);

        if (vga_x !== saved_x) begin
            $display("PASS: VGA operates independently");
            passed = passed + 1;
        end
        else begin
            $display("FAIL: VGA scan counter stopped");
            failed = failed + 1;
        end

        release clk_chip;

        // TEST 10: HORIZONTAL SYNC WIDTH
        // Assumes 640x480 timing with 800 total clocks per line
        // and a 96-clock active-low horizontal sync pulse.
        $display("\nTEST 10: HORIZONTAL SYNC");
        @(negedge hsync);
        pulse_count = 0;

        while (hsync == 0) begin
            @(posedge clk_vga);
            pulse_count = pulse_count + 1;
        end

        if (pulse_count == 96) begin
            $display("PASS: Horizontal sync width = 96 clocks");
            passed = passed + 1;
        end
        else begin
            $display("FAIL: Horizontal sync width = %0d", pulse_count);
            failed = failed + 1;
        end

        // TEST 11: VGA PIXEL OUTPUT
        // Assumes each 64x32 source pixel is scaled to 10x15
        // VGA pixels and active-video RGB is 3'b111 for white.
        $display("\nTEST 11: VGA PIXEL OUTPUT");
        write_pixel(3, 2, 1);

        // Source pixel (3,2) should cover:
        // VGA X = 30..39; VGA Y = 30..44.
        wait (vga_x == 35 && vga_y == 37);
        #1;

        if (rgb == 3'b111) begin
            $display("PASS: VGA displays white pixel");
            passed = passed + 1;
        end
        else begin
            $display("FAIL: VGA pixel output incorrect; RGB=%b", rgb);
            failed = failed + 1;
        end

        // TEST 12: VERTICAL SYNC WIDTH
        // Assumes 800 clocks per line and a 2-line
        // active-low vertical sync pulse.
        $display("\nTEST 12: VERTICAL SYNC");
        @(negedge vsync);
        pulse_count = 0;

        while (vsync == 0) begin
            @(posedge clk_vga);
            pulse_count = pulse_count + 1;
        end

        if (pulse_count == 1600) begin
            $display("PASS: Vertical sync width = 2 lines");
            passed = passed + 1;
        end
        else begin
            $display("FAIL: Vertical sync width = %0d clocks",
                     pulse_count);
            failed = failed + 1;
        end

        // FINAL REPORT
        $display("");
        $display("==================================");
        $display(" VERIFICATION RESULTS");
        $display("==================================");
        $display("TOTAL PASSED = %0d", passed);
        $display("TOTAL FAILED = %0d", failed);
        $display("==================================");

        if (failed == 0)
            $display("ALL TESTS PASSED");
        else
            $display("SOME TESTS FAILED");

        $finish;
    end

endmodule
