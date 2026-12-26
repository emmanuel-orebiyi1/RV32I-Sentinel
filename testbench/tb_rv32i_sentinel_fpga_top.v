
`timescale 1ns/1ps

module tb_rv32i_sentinel_fpga_top;

    // -----------------------------------------
    // FPGA inputs
    // -----------------------------------------

    reg CLOCK_50 = 0;
    reg [3:0] KEY = 4'b1111;
    reg [17:0] SW = 18'b0;
    reg UART_RXD = 1'b1;

    // -----------------------------------------
    // FPGA outputs
    // -----------------------------------------

    wire [8:0] LEDG;

    wire [6:0] HEX0;
    wire [6:0] HEX1;
    wire [6:0] HEX2;
    wire [6:0] HEX3;

    integer errors = 0;
    integer trap_seen = 0;
    reg trap_reported = 0;

    // 50 MHz clock
    always #10 CLOCK_50 = ~CLOCK_50;

    // -----------------------------------------
    // Actual FPGA top-level module
    // -----------------------------------------

    rv32i_sentinel_fpga_top dut (
        .CLOCK_50(CLOCK_50),
        .KEY(KEY),
        .SW(SW),
        .UART_RXD(UART_RXD),

        .LEDG(LEDG),

        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3)
    );

    // -----------------------------------------
    // Monitor LEDG3 (CPU trap)
    // -----------------------------------------

    always @(posedge CLOCK_50) begin

        if (KEY[0] == 1'b0) begin
            trap_reported <= 0;
        end

        else if (LEDG[3] === 1'b1) begin

            trap_seen = 1;

            if (!trap_reported) begin
                $display("");
                $display("======================================");
                $display("[%0t] FAILURE: LEDG3 ASSERTED", $time);
                $display("CPU TRAP DETECTED");
                $display("LEDG = %b", LEDG);
                $display("Fault reason = %h", LEDG[8:5]);
                $display("======================================");

                trap_reported <= 1;
            end
        end
    end

    // -----------------------------------------
    // Test procedure
    // -----------------------------------------

    initial begin

        $display("");
        $display("======================================");
        $display(" RV32I-Sentinel FPGA TOP TEST");
        $display("======================================");

        $display("Expected firmware:");
        $display("Original 10-instruction diagnostic");
        $display("");

        // Initial reset
        KEY = 4'b1111;
        SW = 18'b0;
        UART_RXD = 1'b1;

        #100;

        KEY[0] = 1'b0;

        $display("[%0t] KEY0 asserted: reset active", $time);

        #200;

        if (LEDG[3] !== 1'b0) begin
            $display("FAIL: LEDG3 did not clear during reset");
            errors = errors + 1;
        end
        else begin
            $display("PASS: LEDG3 cleared during reset");
        end

        // Release reset
        KEY[0] = 1'b1;

        $display("[%0t] KEY0 released: CPU running", $time);

        // Allow firmware to execute
        #20000;

        $display("");
        $display("========== FIRST RUN RESULTS ==========");

        $display("LEDG[8:0] = %b", LEDG);
        $display("Equipment LED = %b", LEDG[0]);
        $display("Access violation = %b", LEDG[1]);
        $display("CPU trap = %b", LEDG[3]);
        $display("Protocol error = %b", LEDG[4]);
        $display("Fault reason = %h", LEDG[8:5]);

        // Expected equipment activation
        if (LEDG[0] === 1'b1) begin
            $display("PASS: Equipment output activated");
        end
        else begin
            $display("FAIL: Equipment output not activated");
            errors = errors + 1;
        end

        // Expected no access violation
        if (LEDG[1] === 1'b0) begin
            $display("PASS: No access violation");
        end
        else begin
            $display("FAIL: Access violation detected");
            errors = errors + 1;
        end

        // Expected no CPU trap
        if (LEDG[3] === 1'b0 && trap_seen == 0) begin
            $display("PASS: CPU did not trap");
        end
        else begin
            $display("FAIL: CPU trap detected");
            errors = errors + 1;
        end

        // Expected no protocol error
        if (LEDG[4] === 1'b0) begin
            $display("PASS: No protocol error");
        end
        else begin
            $display("FAIL: Protocol error detected");
            errors = errors + 1;
        end

        // Expected zero fault reason
        if (LEDG[8:5] === 4'b0000) begin
            $display("PASS: Fault reason is zero");
        end
        else begin
            $display("FAIL: Nonzero fault reason");
            errors = errors + 1;
        end

        // -------------------------------------
        // Reset recovery test
        // -------------------------------------

        $display("");
        $display("========== RESET RECOVERY TEST ==========");

        KEY[0] = 1'b0;

        #200;

        trap_seen = 0;

        if (LEDG[3] === 1'b0) begin
            $display("PASS: Reset clears CPU trap");
        end
        else begin
            $display("FAIL: CPU trap remains asserted during reset");
            errors = errors + 1;
        end

        // Restart CPU
        KEY[0] = 1'b1;

        #20000;

        if (LEDG[3] === 1'b0 && trap_seen == 0) begin
            $display("PASS: CPU remains trap-free after reset");
        end
        else begin
            $display("FAIL: CPU trapped after reset release");
            errors = errors + 1;
        end

        // -------------------------------------
        // Final report
        // -------------------------------------

        $display("");
        $display("======================================");

        if (errors == 0) begin
            $display("FINAL RESULT: ALL TESTS PASSED");
        end
        else begin
            $display("FINAL RESULT: %0d TEST(S) FAILED", errors);
        end

        $display("======================================");

        $finish;

    end

endmodule
