
`timescale 1ns/1ps

module tb_unauthorised_request;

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
    integer errors;
    integer cycles;

    reg [31:0] first_fault_addr;
    reg [3:0] first_fault_reason;

    integer denied_not_forwarded;
    integer denied_acknowledged;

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

    // Count emitted guard violation events.
    always @(posedge clk) begin
        if (resetn && violation) begin
            violations = violations + 1;

            if (violations == 1) begin
                first_fault_addr = dut.cpu_mem_addr;
                first_fault_reason = fault_reason;
            end

            if (dut.mem_valid === 1'b0)
                denied_not_forwarded = denied_not_forwarded + 1;

            if (dut.cpu_mem_ready === 1'b1)
                denied_acknowledged = denied_acknowledged + 1;
        end
    end

    initial begin
        clk = 0;
        resetn = 0;

        sensor_switches = 8'hA5;
        uart_rx = 1'b1;

        violations = 0;
        errors = 0;
        cycles = 0;

        first_fault_addr = 32'h00000000;
        first_fault_reason = 4'h0;

        denied_not_forwarded = 0;
        denied_acknowledged = 0;

        // Seed protected memory before processor execution.
        repeat (5) @(posedge clk);

        dut.memory.protected_mem.mem[0] = 32'hA5A5A5A5;

        @(negedge clk);
        resetn = 1;

        // Allow firmware to execute.
        repeat (200) begin
            @(posedge clk);
            cycles = cycles + 1;
        end

        #1;

        $display("--------------------------------");
        $display("PHASE 6.2: PROTECTED CONFIGURATION MODIFICATION");

        // TEST 1: Protected configuration unchanged
        if (dut.memory.protected_mem.mem[0] === 32'hA5A5A5A5)
            $display("PASS: Protected configuration remains unchanged.");
        else begin
            $display(
                "FAIL: Protected memory = %h",
                dut.memory.protected_mem.mem[0]
            );
            errors = errors + 1;
        end

        // TEST 2: Exactly one violation
        if (violations == 1)
            $display("PASS: Exactly one violation event generated.");
        else begin
            $display(
                "FAIL: Violation count = %0d",
                violations
            );
            errors = errors + 1;
        end

        // TEST 3: Fault address
        if (first_fault_addr === 32'h00002000)
            $display("PASS: Fault address = 0x00002000.");
        else begin
            $display(
                "FAIL: Fault address = %h",
                first_fault_addr
            );
            errors = errors + 1;
        end

        // TEST 4: Fault reason
        if (first_fault_reason === 4'h1)
            $display("PASS: Fault reason = 1 (write to read-only region).");
        else begin
            $display(
                "FAIL: Fault reason = %h",
                first_fault_reason
            );
            errors = errors + 1;
        end

        // TEST 5: Fault logger valid
        if (dut.memory.fault_valid === 1'b1)
            $display("PASS: Fault logger reports a valid fault.");
        else begin
            $display("FAIL: Fault logger did not capture the violation.");
            errors = errors + 1;
        end

        // TEST 6: Fault address register
        if (dut.memory.fault_addr_reg === 32'h00002000)
            $display("PASS: Monitor fault address register is correct.");
        else begin
            $display(
                "FAIL: Monitor fault address = %h",
                dut.memory.fault_addr_reg
            );
            errors = errors + 1;
        end

        // TEST 7: Fault information register
        // [9:6] = 1111 (word strobes)
        // [5]   = 1    (write)
        // [4]   = 0    (not instruction fetch)
        // [3:0] = 1    (read-only write violation)
        if (dut.memory.fault_info === 32'h000003E1)
            $display("PASS: Fault information = 0x000003E1.");
        else begin
            $display(
                "FAIL: Fault information = %h",
                dut.memory.fault_info
            );
            errors = errors + 1;
        end

        // TEST 8: Event counter
        if (dut.memory.event_count === 32'd1)
            $display("PASS: Monitor event counter = 1.");
        else begin
            $display(
                "FAIL: Monitor event counter = %0d",
                dut.memory.event_count
            );
            errors = errors + 1;
        end

        // TEST 9: Denied transaction was blocked
        if (denied_not_forwarded == 1)
            $display("PASS: Denied transaction never reached memory.");
        else begin
            $display(
                "FAIL: Blocked transaction count = %0d",
                denied_not_forwarded
            );
            errors = errors + 1;
        end

        // TEST 10: CPU received local acknowledgement
        if (denied_acknowledged == 1)
            $display("PASS: CPU received local acknowledgement.");
        else begin
            $display(
                "FAIL: Local acknowledgement count = %0d",
                denied_acknowledged
            );
            errors = errors + 1;
        end

        // TEST 11: CPU continued after denied write
        if (dut.memory.ram.mem[1] === 32'h00000055)
            $display("PASS: CPU continued execution after denied write.");
        else begin
            $display(
                "FAIL: Continuation marker = %h",
                dut.memory.ram.mem[1]
            );
            errors = errors + 1;
        end

        // TEST 12: No processor trap
        if (trap === 1'b0)
            $display("PASS: Processor did not enter trap state.");
        else begin
            $display("FAIL: Processor entered trap state.");
            errors = errors + 1;
        end

        $display("--------------------------------");
        $display("Cycles:     %0d", cycles);
        $display("Violations: %0d", violations);
        $display("Fault addr: %h", dut.memory.fault_addr_reg);
        $display("Fault info: %h", dut.memory.fault_info);
        $display("Event count: %0d", dut.memory.event_count);

        if (errors == 0)
            $display("PHASE 6.2 PASSED.");
        else
            $display("PHASE 6.2 FAILED: %0d error(s).", errors);

        $display("--------------------------------");
        $finish;
    end

    initial begin
        #200000;
        $display("FAIL: Simulation timeout.");
        $finish;
    end

endmodule
