
`timescale 1ns/1ps

module tb_non_executable_ram_fetch;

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

    wire [6:0] HEX0;
    wire [6:0] HEX1;
    wire [6:0] HEX2;
    wire [6:0] HEX3;

    wire trace_valid;
    wire [35:0] trace_data;
    wire trap;

    integer violation_count;
    integer errors;
    integer cycles;

    reg [31:0] first_fault_addr;
    reg [3:0] first_fault_reason;
    reg first_fault_was_fetch;
    reg first_fault_was_blocked;
    reg first_fault_was_acknowledged;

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

    always #10 clk = ~clk;

    // ------------------------------------------------
    // Initialize simulation.
    // ------------------------------------------------

    initial begin
        clk = 1'b0;
        resetn = 1'b0;
        sensor_switches = 8'h00;
        uart_rx = 1'b1;

        violation_count = 0;
        errors = 0;
        cycles = 0;

        first_fault_addr = 32'h00000000;
        first_fault_reason = 4'h0;
        first_fault_was_fetch = 1'b0;
        first_fault_was_blocked = 1'b0;
        first_fault_was_acknowledged = 1'b0;

        // Hold reset, then release it.
        repeat (5) @(posedge clk);
        resetn = 1'b1;

        // Safety timeout if no violation occurs.
        repeat (100) @(posedge clk);

        if (violation_count == 0) begin
            $display("----------------------------------------");
            $display("FAIL: No instruction-fetch violation detected.");
            $display("PHASE 6.6 FAILED.");
            $display("----------------------------------------");
            $finish;
        end
    end

    // ------------------------------------------------
    // Observe the FIRST denied instruction fetch.
    // ------------------------------------------------

    always @(posedge clk) begin
        if (resetn) begin
            cycles = cycles + 1;

            if (violation && violation_count == 0) begin

                // Capture transaction signals before they change.
                violation_count = violation_count + 1;

                first_fault_addr = dut.cpu_mem_addr;
                first_fault_reason = fault_reason;
                first_fault_was_fetch = dut.cpu_mem_instr;
                first_fault_was_blocked = !dut.mem_valid;
                first_fault_was_acknowledged = dut.cpu_mem_ready;

                // Allow monitor nonblocking assignments to settle.
                #1;

                $display("----------------------------------------");
                $display("PHASE 6.6: INSTRUCTION FETCH FROM RAM");
                $display("----------------------------------------");

                if (first_fault_addr == 32'h00001000)
                    $display("PASS: First denied fetch address = 0x00001000");
                else begin
                    $display("FAIL: First denied fetch address = %h",
                             first_fault_addr);
                    errors = errors + 1;
                end

                if (first_fault_was_fetch == 1'b1)
                    $display("PASS: Transaction was an instruction fetch");
                else begin
                    $display("FAIL: Transaction was not an instruction fetch");
                    errors = errors + 1;
                end

                if (first_fault_reason == 4'd3)
                    $display("PASS: Fault reason = 3 (non-executable region)");
                else begin
                    $display("FAIL: Fault reason = %d",
                             first_fault_reason);
                    errors = errors + 1;
                end

                if (dut.memory.fault_valid == 1'b1)
                    $display("PASS: Fault logger reports a valid fault");
                else begin
                    $display("FAIL: Fault logger did not record the fault");
                    errors = errors + 1;
                end

                if (dut.memory.fault_addr_reg == 32'h00001000)
                    $display("PASS: Fault address register = 0x00001000");
                else begin
                    $display("FAIL: Fault address register = %h",
                             dut.memory.fault_addr_reg);
                    errors = errors + 1;
                end

                if (dut.memory.fault_info == 32'h00000013)
                    $display("PASS: Fault information = 0x00000013");
                else begin
                    $display("FAIL: Fault information = %h",
                             dut.memory.fault_info);
                    errors = errors + 1;
                end

                if (dut.memory.event_count == 32'd1)
                    $display("PASS: Monitor event counter = 1");
                else begin
                    $display("FAIL: Monitor event counter = %d",
                             dut.memory.event_count);
                    errors = errors + 1;
                end

                if (access_allowed == 1'b0 &&
                    first_fault_was_blocked == 1'b1)
                    $display("PASS: Denied fetch was blocked from memory");
                else begin
                    $display("FAIL: Denied fetch was not correctly blocked");
                    errors = errors + 1;
                end

                if (first_fault_was_acknowledged == 1'b1)
                    $display("PASS: CPU received local acknowledgement");
                else begin
                    $display("FAIL: CPU did not receive local acknowledgement");
                    errors = errors + 1;
                end

                $display("----------------------------------------");
                $display("Cycles observed: %0d", cycles);
                $display("Violations observed: %0d", violation_count);
                $display("First fault address: %h", first_fault_addr);
                $display("First fault reason: %d", first_fault_reason);
                $display("Monitor event count: %d",
                         dut.memory.event_count);

                if (errors == 0)
                    $display("PHASE 6.6 PASSED");
                else
                    $display("PHASE 6.6 FAILED: %0d error(s)", errors);

                $display("----------------------------------------");

                // End after checking the first violation.
                $finish;
            end
        end
    end

endmodule
