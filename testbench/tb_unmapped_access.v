
`timescale 1ns/1ps

module tb_unmapped_access;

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
    integer blocked_count;
    integer ack_count;
    integer errors;
    integer cycles;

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
        blocked_count = 0;
        ack_count = 0;
        errors = 0;
        cycles = 0;

        repeat (5) @(posedge clk);
        resetn = 1'b1;

        // Allow firmware to execute.
        repeat (100) @(posedge clk);

        $display("----------------------------------------");
        $display("PHASE 6.7: UNMAPPED MEMORY ACCESS");
        $display("----------------------------------------");

        if (violation_count == 1)
            $display("PASS: Exactly one violation detected");
        else begin
            $display("FAIL: Violation count = %0d", violation_count);
            errors = errors + 1;
        end

        if (dut.memory.fault_valid == 1'b1)
            $display("PASS: Fault logger reports a valid fault");
        else begin
            $display("FAIL: Fault logger did not record a fault");
            errors = errors + 1;
        end

        if (dut.memory.fault_addr_reg == 32'h00003000)
            $display("PASS: Fault address = 0x00003000");
        else begin
            $display("FAIL: Fault address = %h",
                     dut.memory.fault_addr_reg);
            errors = errors + 1;
        end

        if (dut.memory.fault_info[3:0] == 4'd4)
			$display("PASS: Recorded fault reason = 4 (unmapped address)");
		else begin
			$display("FAIL: Recorded fault reason = %d",
					 dut.memory.fault_info[3:0]);
			errors = errors + 1;
		end

        if (dut.memory.fault_info == 32'h00000004)
            $display("PASS: Fault information = 0x00000004");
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

        if (blocked_count >= 1)
            $display("PASS: Unmapped request was blocked");
        else begin
            $display("FAIL: No blocked request observed");
            errors = errors + 1;
        end

        if (ack_count >= 1)
            $display("PASS: CPU received local acknowledgement");
        else begin
            $display("FAIL: CPU received no local acknowledgement");
            errors = errors + 1;
        end

        if (dut.memory.ram.mem[1] == 32'h00000055)
            $display("PASS: CPU continued execution and stored marker");
        else begin
            $display("FAIL: Continuation marker = %h",
                     dut.memory.ram.mem[1]);
            errors = errors + 1;
        end

        if (trap == 1'b0)
            $display("PASS: Processor did not enter trap state");
        else begin
            $display("FAIL: Processor entered trap state");
            errors = errors + 1;
        end

        $display("----------------------------------------");
        $display("Cycles:       %0d", cycles);
        $display("Violations:   %0d", violation_count);
        $display("Blocked:      %0d", blocked_count);
        $display("Acknowledged: %0d", ack_count);
        $display("Fault addr:   %h", dut.memory.fault_addr_reg);
        $display("Fault info:   %h", dut.memory.fault_info);
        $display("Event count:  %0d", dut.memory.event_count);

        if (errors == 0)
            $display("PHASE 6.7 PASSED");
        else
            $display("PHASE 6.7 FAILED: %0d error(s)", errors);

        $display("----------------------------------------");
        $finish;
    end

    // ------------------------------------------------
    // Count denied transactions.
    // ------------------------------------------------

    always @(posedge clk) begin
        if (resetn) begin
            cycles = cycles + 1;

            if (violation) begin
                violation_count = violation_count + 1;

                if (dut.mem_valid == 1'b0)
                    blocked_count = blocked_count + 1;

                if (dut.cpu_mem_ready == 1'b1)
                    ack_count = ack_count + 1;
            end
        end
    end

endmodule
