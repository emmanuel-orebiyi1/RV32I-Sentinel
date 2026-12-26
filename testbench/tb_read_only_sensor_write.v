
`timescale 1ns/1ps

module tb_read_only_sensor_write;

    // --------------------------------------------
    // DUT inputs
    // --------------------------------------------

    reg clk;
    reg resetn;
    reg [7:0] sensor_switches;
    reg uart_rx;

    // --------------------------------------------
    // DUT outputs
    // --------------------------------------------

    wire protocol_error;
    wire uart_framing_error;
    wire access_allowed;
    wire violation;
    wire [3:0] fault_reason;
    wire equipment_led;

    wire [6:0] HEX0;
    wire [6:0] HEX1;
    wire [6:0] HEX2;
    wire [6:0] HEX3;

    wire trace_valid;
    wire [35:0] trace_data;
    wire trap;

    // --------------------------------------------
    // Testbench counters
    // --------------------------------------------

    integer violation_count;
    integer blocked_count;
    integer ack_count;
    integer errors;
    integer cycles;

    reg [31:0] first_fault_addr;
    reg [3:0] first_fault_reason;

    // --------------------------------------------
    // DUT instantiation
    // --------------------------------------------

    rv32i_sentinel_system dut (
        .clk                (clk),
        .resetn             (resetn),
        .sensor_switches    (sensor_switches),
        .uart_rx            (uart_rx),

        .protocol_error     (protocol_error),
        .uart_framing_error (uart_framing_error),
        .access_allowed     (access_allowed),
        .violation          (violation),
        .fault_reason       (fault_reason),

        .equipment_led      (equipment_led),

        .HEX0               (HEX0),
        .HEX1               (HEX1),
        .HEX2               (HEX2),
        .HEX3               (HEX3),

        .trace_valid        (trace_valid),
        .trace_data         (trace_data),
        .trap               (trap)
    );

    // --------------------------------------------
    // Clock: 50 MHz
    // --------------------------------------------

    always #10 clk = ~clk;

    // --------------------------------------------
    // Violation monitoring
    // --------------------------------------------

    always @(posedge clk) begin
        if (resetn && violation) begin

            violation_count = violation_count + 1;

            if (violation_count == 1) begin
                first_fault_addr   = dut.cpu_mem_addr;
                first_fault_reason = fault_reason;
            end

            // Denied transaction must not reach memory.
            if (dut.mem_valid === 1'b0)
                blocked_count = blocked_count + 1;

            // CPU must receive local acknowledgement.
            if (dut.cpu_mem_ready === 1'b1)
                ack_count = ack_count + 1;
        end
    end

    // --------------------------------------------
    // Main test
    // --------------------------------------------

    initial begin

        clk = 1'b0;
        resetn = 1'b0;
        sensor_switches = 8'hA5;
        uart_rx = 1'b1;

        violation_count = 0;
        blocked_count = 0;
        ack_count = 0;
        errors = 0;
        cycles = 0;

        first_fault_addr = 32'h00000000;
        first_fault_reason = 4'h0;

        $display("----------------------------------------");
        $display("PHASE 6.5: WRITE TO READ-ONLY SENSOR");
        $display("----------------------------------------");

        // Hold reset.
        repeat (5) @(posedge clk);

        // Release reset.
        @(negedge clk);
        resetn = 1'b1;

        // Execute firmware.
        repeat (200) begin
            @(posedge clk);
            cycles = cycles + 1;
        end

        @(negedge clk);

        // ----------------------------------------
        // CHECK 1: Exactly one violation
        // ----------------------------------------

        if (violation_count == 1)
            $display("PASS: Exactly one violation event generated.");
        else begin
            $display("FAIL: Violation count = %0d", violation_count);
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 2: Fault address
        // ----------------------------------------

        if (first_fault_addr === 32'hFFFF0000)
            $display("PASS: Fault address = 0xFFFF0000.");
        else begin
            $display("FAIL: Fault address = %h", first_fault_addr);
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 3: Fault reason
        // ----------------------------------------

        if (first_fault_reason === 4'd1)
            $display("PASS: Fault reason = 1 (write to read-only region).");
        else begin
            $display("FAIL: Fault reason = %0d", first_fault_reason);
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 4: Fault logger
        // ----------------------------------------

        if (dut.memory.fault_valid === 1'b1)
            $display("PASS: Fault logger reports a valid fault.");
        else begin
            $display("FAIL: Fault logger valid flag not asserted.");
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 5: Fault address register
        // ----------------------------------------

        if (dut.memory.fault_addr_reg === 32'hFFFF0000)
            $display("PASS: Monitor fault address register is correct.");
        else begin
            $display("FAIL: Monitor fault address = %h",
                     dut.memory.fault_addr_reg);
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 6: Fault information
        // Full-word write, reason 1 = 0x3E1
        // ----------------------------------------

        if (dut.memory.fault_info === 32'h000003E1)
            $display("PASS: Fault information = 0x000003E1.");
        else begin
            $display("FAIL: Fault information = %h",
                     dut.memory.fault_info);
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 7: Event counter
        // ----------------------------------------

        if (dut.memory.event_count === 32'd1)
            $display("PASS: Monitor event counter = 1.");
        else begin
            $display("FAIL: Monitor event counter = %0d",
                     dut.memory.event_count);
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 8: Denied write blocked
        // ----------------------------------------

        if (blocked_count == 1)
            $display("PASS: Denied write never reached memory.");
        else begin
            $display("FAIL: Blocked transaction count = %0d",
                     blocked_count);
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 9: Local acknowledgement
        // ----------------------------------------

        if (ack_count >= 1)
            $display("PASS: CPU received local acknowledgement.");
        else begin
            $display("FAIL: Local acknowledgement count = %0d",
                     ack_count);
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 10: Sensor value preserved
        //
        // Firmware reads the sensor after the denied
        // write and stores the result in RAM[2].
        // ----------------------------------------

        if (dut.memory.ram.mem[2] === 32'h000000A5)
            $display("PASS: Sensor value remains unchanged (0xA5).");
        else begin
            $display("FAIL: Sensor readback = %h",
                     dut.memory.ram.mem[2]);
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 11: CPU continued execution
        // ----------------------------------------

        if (dut.memory.ram.mem[1] === 32'h00000055)
            $display("PASS: CPU continued execution after denied write.");
        else begin
            $display("FAIL: RAM[1] = %h", dut.memory.ram.mem[1]);
            errors = errors + 1;
        end

        // ----------------------------------------
        // CHECK 12: No processor trap
        // ----------------------------------------

        if (trap === 1'b0)
            $display("PASS: Processor did not enter trap state.");
        else begin
            $display("FAIL: Processor entered trap state.");
            errors = errors + 1;
        end

        // ----------------------------------------
        // SUMMARY
        // ----------------------------------------

        $display("----------------------------------------");
        $display("Cycles:       %0d", cycles);
        $display("Violations:   %0d", violation_count);
        $display("Blocked:      %0d", blocked_count);
        $display("Acknowledged: %0d", ack_count);
        $display("Fault addr:   %h", dut.memory.fault_addr_reg);
        $display("Fault info:   %h", dut.memory.fault_info);
        $display("Event count:  %0d", dut.memory.event_count);
        $display("Sensor value: %h", dut.memory.ram.mem[2]);

        if (errors == 0)
            $display("PHASE 6.5 PASSED.");
        else
            $display("PHASE 6.5 FAILED: %0d error(s).", errors);

        $display("----------------------------------------");

        $finish;
    end

endmodule
