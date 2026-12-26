
`timescale 1ns/1ps

module tb_legitimate_activation;

    reg clk;
    reg resetn;
    reg [7:0] sensor_switches;
    reg uart_rx;

    wire protocol_error;
    wire uart_framing_error;
    wire access_allowed;
    wire violation;
    wire [3:0] fault_reason;

    wire equipment_led;
    wire [6:0] HEX0, HEX1, HEX2, HEX3;

    wire trace_valid;
    wire [35:0] trace_data;
    wire trap;

    integer violations;
    integer cycles;
    integer errors;

    rv32i_sentinel_system dut (
        .clk(clk),
        .resetn(resetn),
        .sensor_switches(sensor_switches),
        .uart_rx(uart_rx),

        .protocol_error(protocol_error),
        .uart_framing_error(uart_framing_error),

        .access_allowed(access_allowed),
        .violation(violation),
        .fault_reason(fault_reason),

        .equipment_led(equipment_led),

        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3),

        .trace_valid(trace_valid),
        .trace_data(trace_data),
        .trap(trap)
    );

    always #10 clk = ~clk;

    always @(posedge clk) begin
        if (resetn && violation)
            violations = violations + 1;
    end

    initial begin
        clk = 0;
        resetn = 0;
        sensor_switches = 8'hA5;
        uart_rx = 1'b1;

        violations = 0;
        cycles = 0;
        errors = 0;

        repeat (5) @(posedge clk);

        @(negedge clk);
        resetn = 1;

        repeat (200) begin
            @(posedge clk);
            cycles = cycles + 1;
        end

        #1;

        $display("--------------------------------");
        $display("PHASE 6.1: LEGITIMATE EQUIPMENT ACTIVATION");

        // Test 1: Equipment activation
        if (equipment_led === 1'b1)
            $display("PASS: Equipment activated successfully.");
        else begin
            $display(
                "FAIL: Equipment LED = %b",
                equipment_led
            );
            errors = errors + 1;
        end

        // Test 2: No security violation
        if (violations == 0)
            $display("PASS: No security violations generated.");
        else begin
            $display(
                "FAIL: Violation events = %0d",
                violations
            );
            errors = errors + 1;
        end

        // Test 3: Monitor event counter
        if (dut.memory.event_count === 32'd0)
            $display("PASS: Monitor violation counter remains zero.");
        else begin
            $display(
                "FAIL: Monitor event counter = %0d",
                dut.memory.event_count
            );
            errors = errors + 1;
        end

        // Test 4: Fault logger remains inactive
        if (dut.memory.fault_valid === 1'b0)
            $display("PASS: No fault was recorded.");
        else begin
            $display("FAIL: Unexpected fault recorded.");
            errors = errors + 1;
        end

        // Test 5: Processor remains operational
        if (trap === 1'b0)
            $display("PASS: Processor did not enter trap state.");
        else begin
            $display("FAIL: Processor entered trap state.");
            errors = errors + 1;
        end

        // Test 6: No protocol errors
        if (protocol_error === 1'b0)
            $display("PASS: No protocol errors.");
        else begin
            $display("FAIL: Protocol error detected.");
            errors = errors + 1;
        end

        $display("--------------------------------");
        $display("Cycles:     %0d", cycles);
        $display("Violations: %0d", violations);

        if (errors == 0)
            $display("PHASE 6.1 PASSED.");
        else
            $display("PHASE 6.1 FAILED: %0d error(s).", errors);

        $display("--------------------------------");
        $finish;
    end

    initial begin
        #200000;
        $display("FAIL: Simulation timeout.");
        $finish;
    end

endmodule
