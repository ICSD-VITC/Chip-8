`timescale 1ns/1ps

module tb_stack_chip8;

    reg clk;
    reg reset;
    reg push;
    reg pop;
    reg [15:0] data_in;

    wire [15:0] data_out;
    wire empty;
    wire full;

    integer errors;
    integer i;

    reg [15:0] pushed_addrs [0:15];

    stack uut_stack (
        .clk(clk),
        .reset(reset),
        .push(push),
        .pop(pop),
        .data_in(data_in),
        .data_out(data_out),
        .empty(empty),
        .full(full)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    initial begin
        $dumpfile("tb_stack_chip8.vcd");
        $dumpvars(0, tb_stack_chip8);

        errors = 0;
        reset = 1'b1;
        push = 1'b0;
        pop = 1'b0;
        data_in = 16'h0000;

        repeat (2) @(posedge clk);
        #1;

        if (empty !== 1'b1 || full !== 1'b0 || data_out !== 16'h0000) begin
            $display("[FAIL][STACK] Reset failed: empty=%b full=%b data_out=%h", empty, full, data_out);
            errors = errors + 1;
        end
        else begin
            $display("[PASS][STACK] Reset state verified.");
        end

        @(negedge clk);
        reset = 1'b0;

        for (i = 0; i < 16; i = i + 1) begin
            pushed_addrs[i] = 16'h0200 + i;

            @(negedge clk);
            data_in = pushed_addrs[i];
            push = 1'b1;
            pop = 1'b0;

            @(posedge clk);
            #1;

            if (data_out !== pushed_addrs[i]) begin
                $display("[FAIL][STACK] Push %0d mismatch: got %h expected %h", i, data_out, pushed_addrs[i]);
                errors = errors + 1;
            end
        end

        @(negedge clk);
        push = 1'b0;

        #1;
        if (full !== 1'b1 || empty !== 1'b0) begin
            $display("[FAIL][STACK] Full flag check failed.");
            errors = errors + 1;
        end
        else begin
            $display("[PASS][STACK] 16-entry push and full flag verified.");
        end

        @(negedge clk);
        data_in = 16'h9999;
        push = 1'b1;

        @(posedge clk);
        #1;

        if (full !== 1'b1 || data_out !== pushed_addrs[15]) begin
            $display("[FAIL][STACK] Overflow protection failed.");
            errors = errors + 1;
        end
        else begin
            $display("[PASS][STACK] Overflow protection verified.");
        end

        @(negedge clk);
        push = 1'b0;

        for (i = 15; i >= 13; i = i - 1) begin
            @(negedge clk);
            pop = 1'b1;

            @(posedge clk);
            #1;

            if (data_out !== pushed_addrs[i-1]) begin
                $display("[FAIL][STACK] Pop mismatch: got %h expected %h", data_out, pushed_addrs[i-1]);
                errors = errors + 1;
            end
        end

        @(negedge clk);
        pop = 1'b0;

        $display("[INFO][STACK] Three pop operations completed.");

        @(negedge clk);
        data_in = 16'hBEEF;
        push = 1'b1;
        pop = 1'b1;

        @(posedge clk);
        #1;

        if (data_out !== pushed_addrs[12]) begin
            $display("[FAIL][STACK] Simultaneous push/pop changed stack.");
            errors = errors + 1;
        end
        else begin
            $display("[PASS][STACK] Simultaneous push/pop behaviour verified.");
        end

        @(negedge clk);
        push = 1'b0;
        pop = 1'b0;

        for (i = 12; i >= 0; i = i - 1) begin
            @(negedge clk);
            pop = 1'b1;

            @(posedge clk);
            #1;

            if (i > 0) begin
                if (data_out !== pushed_addrs[i-1]) begin
                    $display("[FAIL][STACK] Drain mismatch: got %h expected %h", data_out, pushed_addrs[i-1]);
                    errors = errors + 1;
                end
            end
            else begin
                if (empty !== 1'b1 || data_out !== 16'h0000) begin
                    $display("[FAIL][STACK] Final pop did not empty stack.");
                    errors = errors + 1;
                end
            end
        end

        @(negedge clk);
        pop = 1'b0;

        if (empty !== 1'b1 || full !== 1'b0 || data_out !== 16'h0000) begin
            $display("[FAIL][STACK] Empty state verification failed.");
            errors = errors + 1;
        end
        else begin
            $display("[PASS][STACK] LIFO drain and empty flag verified.");
        end

        @(negedge clk);
        pop = 1'b1;

        @(posedge clk);
        #1;

        if (empty !== 1'b1 || data_out !== 16'h0000) begin
            $display("[FAIL][STACK] Underflow protection failed.");
            errors = errors + 1;
        end
        else begin
            $display("[PASS][STACK] Underflow protection verified.");
        end

        @(negedge clk);
        pop = 1'b0;

        if (errors == 0)
            $display("\n[RESULT][STACK] ALL STACK TESTS PASSED (0 ERRORS).");
        else
            $display("\n[RESULT][STACK] COMPLETED WITH %0d ERROR(S).", errors);

        $finish;
    end

endmodule
