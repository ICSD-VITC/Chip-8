`timescale 1ns / 1ps

module tb_chip8_memory();

    reg clk;
    reg we;
    reg [11:0] addr;
    reg [7:0] din;
    wire [7:0] dout;

    integer errors; // Tracks total failures

    chip8_memory uut (
        .clk(clk),
        .we(we),
        .addr(addr),
        .din(din),
        .dout(dout)
    );

    always #5 clk = ~clk;

    initial begin
        clk = 0;
        we = 0;
        addr = 0;
        din = 0;
        errors = 0;

        $display("Starting CHIP-8 Verilog Memory Testbench...");
        $display("-------------------------------------------");

        @(negedge clk); // Wait for first full clock cycle

        // TEST 1: Initialization
        addr = 12'h200;
        @(negedge clk);
        if (dout !== 8'h00) begin
            $display("[FAIL] Expected 0x00 at 0x200, got %h", dout);
            errors = errors + 1;
        end else begin
            $display("[PASS] Memory initialized to zeros.");
        end

        // TEST 2: Font Loading
        addr = 12'h050;
        @(negedge clk);
        if (dout !== 8'hF0) begin
            $display("[FAIL] Expected 0xF0 at 0x050, got %h", dout);
            errors = errors + 1;
        end

        addr = 12'h051;
        @(negedge clk);
        if (dout !== 8'h90) begin
            $display("[FAIL] Expected 0x90 at 0x051, got %h", dout);
            errors = errors + 1;
        end

        if (errors == 0) $display("[PASS] Fontset loaded.");

        // TEST 3: Valid Write and Read
        we = 1;
        addr = 12'h200;
        din = 8'hAB;
        @(negedge clk);

        addr = 12'hFFF;
        din = 8'h12;
        @(negedge clk);

        we = 0;

        addr = 12'h200;
        @(negedge clk);
        if (dout !== 8'hAB) begin
            $display("[FAIL] Expected 0xAB at 0x200, got %h", dout);
            errors = errors + 1;
        end

        addr = 12'hFFF;
        @(negedge clk);
        if (dout !== 8'h12) begin
            $display("[FAIL] Expected 0x12 at 0xFFF, got %h", dout);
            errors = errors + 1;
        end

        // Final verdict
        if (errors == 0)
            $display("\nSUCCESS: All memory tests passed!");
        else
            $display("\nFAILED: %0d test(s) failed.", errors);

        $finish;
    end

endmodule