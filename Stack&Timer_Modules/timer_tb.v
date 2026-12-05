`timescale 1ns/1ps

module tb_timer_chip8;

    reg clk;
    reg reset;
    reg load;
    reg [7:0] load_value;
    reg tick_60hz;

    wire [7:0] timer_value;

    integer errors;
    integer expected_val;
    integer countdown_errors;

    timer uut_timer (
        .clk(clk),
        .reset(reset),
        .load(load),
        .load_value(load_value),
        .tick_60hz(tick_60hz),
        .timer_value(timer_value)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        $dumpfile("tb_timer_chip8.vcd");
        $dumpvars(0, tb_timer_chip8);

        errors = 0;
        countdown_errors = 0;

        reset = 1'b1;
        load = 1'b0;
        load_value = 8'h00;
        tick_60hz = 1'b0;

        repeat (2) @(posedge clk);
        #1;

        if (timer_value !== 8'd0) begin
            $display("[FAIL][TIMER] Reset failed: got %0d expected 0", timer_value);
            errors = errors + 1;
        end
        else begin
            $display("[PASS][TIMER] Reset state verified.");
        end

        @(negedge clk);
        reset = 1'b0;

        @(negedge clk);
        load = 1'b1;
        load_value = 8'd6;
        tick_60hz = 1'b0;

        @(posedge clk);
        #1;

        if (timer_value !== 8'd6) begin
            $display("[FAIL][TIMER] Load failed: got %0d expected 6", timer_value);
            errors = errors + 1;
        end
        else begin
            $display("[PASS][TIMER] Load operation verified (value = 6).");
        end

        @(negedge clk);
        load = 1'b0;

        repeat (2) begin
            @(negedge clk);
            tick_60hz = 1'b0;

            @(posedge clk);
            #1;
        end

        if (timer_value !== 8'd6) begin
            $display("[FAIL][TIMER] Timer changed without tick: got %0d expected 6", timer_value);
            errors = errors + 1;
        end
        else begin
            $display("[PASS][TIMER] Hold without tick_60hz verified.");
        end

        countdown_errors = 0;

        for (expected_val = 5; expected_val >= 0; expected_val = expected_val - 1) begin
            @(negedge clk);
            tick_60hz = 1'b1;

            @(posedge clk);
            #1;

            if (timer_value !== expected_val) begin
                $display("[FAIL][TIMER] Countdown mismatch: got %0d expected %0d", timer_value, expected_val);
                errors = errors + 1;
                countdown_errors = countdown_errors + 1;
            end

            @(negedge clk);
            tick_60hz = 1'b0;
        end

        if (countdown_errors == 0)
            $display("[PASS][TIMER] Countdown from 6 to 0 verified.");
        else
            $display("[FAIL][TIMER] Countdown encountered %0d error(s).", countdown_errors);

        @(negedge clk);
        tick_60hz = 1'b1;

        @(posedge clk);
        #1;

        if (timer_value !== 8'd0) begin
            $display("[FAIL][TIMER] Zero floor failed: got %0d expected 0", timer_value);
            errors = errors + 1;
        end
        else begin
            $display("[PASS][TIMER] Zero floor protection verified.");
        end

        @(negedge clk);
        tick_60hz = 1'b0;

        @(negedge clk);
        load = 1'b1;
        load_value = 8'd10;
        tick_60hz = 1'b1;

        @(posedge clk);
        #1;

        if (timer_value !== 8'd10) begin
            $display("[FAIL][TIMER] Load priority failed: got %0d expected 10", timer_value);
            errors = errors + 1;
        end
        else begin
            $display("[PASS][TIMER] Load priority over tick verified.");
        end

        @(negedge clk);
        load = 1'b0;
        tick_60hz = 1'b0;

        @(negedge clk);
        reset = 1'b1;

        @(posedge clk);
        #1;

        if (timer_value !== 8'd0) begin
            $display("[FAIL][TIMER] Mid-run reset failed: got %0d expected 0", timer_value);
            errors = errors + 1;
        end
        else begin
            $display("[PASS][TIMER] Mid-run synchronous reset verified.");
        end

        @(negedge clk);
        reset = 1'b0;

        @(negedge clk);
        reset = 1'b1;
        load = 1'b1;
        load_value = 8'd100;
        tick_60hz = 1'b1;

        @(posedge clk);
        #1;

        if (timer_value !== 8'd0) begin
            $display("[FAIL][TIMER] Reset priority failed: got %0d expected 0", timer_value);
            errors = errors + 1;
        end
        else begin
            $display("[PASS][TIMER] Reset priority over load and tick verified.");
        end

        @(negedge clk);
        reset = 1'b0;
        load = 1'b0;
        tick_60hz = 1'b0;

        if (errors == 0)
            $display("\n[RESULT][TIMER] ALL TIMER TESTS PASSED (0 ERRORS).");
        else
            $display("\n[RESULT][TIMER] COMPLETED WITH %0d ERROR(S).", errors);

        $finish;
    end

endmodule
