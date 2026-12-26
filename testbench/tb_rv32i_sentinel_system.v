`timescale 1ns/1ps

module tb_rv32i_sentinel_system;

    localparam integer BIT_TIME = 8680;

    reg         clk;
    reg         resetn;
    reg  [7:0]  sensor_switches;
    reg         uart_rx;

    wire        access_allowed;
    wire        violation;
    wire [3:0]  fault_reason;

    wire        protocol_error;
    wire        uart_framing_error;

    wire        equipment_led;
    wire [6:0]  HEX0;
    wire [6:0]  HEX1;
    wire [6:0]  HEX2;
    wire [6:0]  HEX3;

    wire        trace_valid;
    wire [35:0] trace_data;
    wire        trap;

    integer trace_count;
    integer errors;
    integer cycles;
    integer protocol_error_count;
    integer framing_error_count;

    integer violation_count;
    integer denied_not_forwarded_count;
    integer denied_ack_count;
    
    reg [31:0] monitor_read_value;
    reg [31:0] expected_trace_value;

    reg [31:0] first_fault_addr;
    reg [3:0]  first_fault_reason;

    // ------------------------------------------------
    // DUT
    // ------------------------------------------------
    rv32i_sentinel_system dut (
        .clk                (clk),
        .resetn             (resetn),

        .sensor_switches    (sensor_switches),
        .uart_rx            (uart_rx),

        .access_allowed     (access_allowed),
        .violation          (violation),
        .fault_reason       (fault_reason),

        .protocol_error     (protocol_error),
        .uart_framing_error (uart_framing_error),

        .equipment_led      (equipment_led),

        .HEX0               (HEX0),
        .HEX1               (HEX1),
        .HEX2               (HEX2),
        .HEX3               (HEX3),

        .trace_valid        (trace_valid),
        .trace_data         (trace_data),
        .trap               (trap)
    );

    // ------------------------------------------------
    // Clock: 50 MHz
    // ------------------------------------------------
    always #10 clk = ~clk;

    // ------------------------------------------------
    // Diagnostic counters
    // Count each violation event as emitted by the guard.
    // ------------------------------------------------
    always @(posedge clk) begin
        if (resetn) begin
            if (trace_valid)
                trace_count = trace_count + 1;

            if (protocol_error)
                protocol_error_count = protocol_error_count + 1;

            if (uart_framing_error)
                framing_error_count = framing_error_count + 1;

            if (violation) begin
                violation_count = violation_count + 1;

                if (violation_count == 1) begin
                    first_fault_addr   = dut.cpu_mem_addr;
                    first_fault_reason = fault_reason;
                end

                if (dut.mem_valid === 1'b0)
                    denied_not_forwarded_count =
                        denied_not_forwarded_count + 1;

                if (dut.cpu_mem_ready === 1'b1)
                    denied_ack_count = denied_ack_count + 1;
            end
        end
    end

    // ------------------------------------------------
    // UART byte transmitter
    // 8 data bits, LSB first, one stop bit
    // ------------------------------------------------
    task send_uart_byte;
        input [7:0] value;
        integer i;
        begin
            // Start bit
            uart_rx = 1'b0;
            #(BIT_TIME);

            // Data bits
            for (i = 0; i < 8; i = i + 1) begin
                uart_rx = value[i];
                #(BIT_TIME);
            end

            // Stop bit
            uart_rx = 1'b1;
            #(BIT_TIME);
        end
    endtask

    // ------------------------------------------------
    // Send a complete valid protocol frame
    //
    // A5 | ID | RESOURCE | OPERATION |
    // VALUE[7:0] | VALUE[15:8] |
    // VALUE[23:16] | VALUE[31:24] | CHECKSUM
    // ------------------------------------------------
    task send_valid_command;
        input [7:0]  id;
        input [7:0]  resource;
        input [7:0]  op;
        input [31:0] value;

        reg [7:0] sum;
        begin
            sum = id ^ resource ^ op ^
                  value[7:0] ^ value[15:8] ^
                  value[23:16] ^ value[31:24];

            send_uart_byte(8'hA5);
            send_uart_byte(id);
            send_uart_byte(resource);
            send_uart_byte(op);
            send_uart_byte(value[7:0]);
            send_uart_byte(value[15:8]);
            send_uart_byte(value[23:16]);
            send_uart_byte(value[31:24]);
            send_uart_byte(sum);

            // Leave the line idle after the frame.
            uart_rx = 1'b1;
        end
    endtask
    
    
    // ------------------------------------------------
    // Read a memory-mapped register directly through
    // the memory subsystem's address decoder.
    //
    // This isolates register readback from CPU firmware
    // without changing the processor's execution.
    // ------------------------------------------------
	
	task read_monitor_register;
		input  [31:0] address;
		output [31:0] value;
		begin
			// Wait until the previous transaction has completed.
			// Use negedge to avoid racing the controller.
			while (dut.memory.state !== 2'b00)
				@(negedge clk);

			// Initiate the new read transaction.
			force dut.cpu_mem_ready = 1'b0;

			force dut.memory.mem_valid = 1'b1;
			force dut.memory.mem_instr = 1'b0;
			force dut.memory.mem_addr = address;
			force dut.memory.mem_wstrb = 4'b0000;

			// IDLE -> WAIT
			@(posedge clk);

			// WAIT -> RESPONSE
			@(posedge clk);
			#1;

			value = dut.memory.mem_rdata;

			// Release the forced signals.
			release dut.memory.mem_valid;
			release dut.memory.mem_instr;
			release dut.memory.mem_addr;
			release dut.memory.mem_wstrb;
			release dut.cpu_mem_ready;

			#1;
		end
	endtask



    // ------------------------------------------------
    // Write the trace read-index register through the
    // memory subsystem interface.
    // ------------------------------------------------
    
	task write_trace_index;
		input [3:0] index;
		begin
			while (dut.memory.state !== 2'b00)
				@(negedge clk);

			force dut.cpu_mem_ready = 1'b0;

			force dut.memory.mem_valid = 1'b1;
			force dut.memory.mem_instr = 1'b0;
			force dut.memory.mem_addr = 32'hFFFF003C;
			force dut.memory.mem_wdata = {28'b0, index};
			force dut.memory.mem_wstrb = 4'b0001;

			// Accept the write in IDLE.
			@(posedge clk);
			#1;

			release dut.memory.mem_valid;
			release dut.memory.mem_instr;
			release dut.memory.mem_addr;
			release dut.memory.mem_wdata;
			release dut.memory.mem_wstrb;
			release dut.cpu_mem_ready;

			#1;
		end
	endtask



    // ------------------------------------------------
    // Main test sequence
    // ------------------------------------------------
    initial begin
        clk                  = 1'b0;
        resetn               = 1'b0;

        sensor_switches      = 8'hA5;
        uart_rx              = 1'b1;

        trace_count          = 0;
        errors               = 0;
        cycles               = 0;

        protocol_error_count = 0;
        framing_error_count  = 0;

        violation_count             = 0;
        denied_not_forwarded_count  = 0;
        denied_ack_count            = 0;
        first_fault_addr            = 32'h00000000;
        first_fault_reason          = 4'h0;

        // Hold reset, then seed protected memory with a known value.
        repeat (5) @(posedge clk);
        dut.memory.protected_mem.mem[0] = 32'hA5A5A5A5;

        @(negedge clk);
        resetn = 1'b1;

        // ============================================
        // TEST 1: Processor execution
        // ============================================
        repeat (200) begin
            @(posedge clk);
            cycles = cycles + 1;
        end

        #1;

        if (trace_count > 0)
            $display(
                "PASS: Processor executed firmware (%0d trace events).",
                trace_count
            );
        else begin
            $display("FAIL: No processor trace events detected.");
            errors = errors + 1;
        end

        // ============================================
        // TEST 2: Operational RAM
        // ============================================
        if ({
				dut.memory.ram.mem3[1],
				dut.memory.ram.mem2[1],
				dut.memory.ram.mem1[1],
				dut.memory.ram.mem0[1]
			} === 32'h00000055)
            $display("PASS: CPU stored 12 in operational RAM.");
        else begin
            $display(
                "FAIL: RAM[0] = %h",
            {
				dut.memory.ram.mem3[1],
				dut.memory.ram.mem2[1],
				dut.memory.ram.mem1[1],
				dut.memory.ram.mem0[1]
			}
            );
            errors = errors + 1;
        end

        // ============================================
        // TEST 3: Equipment remains OFF
        // ============================================
        if (equipment_led === 1'b0)
            $display("PASS: Equipment remains OFF.");
        else begin
            $display("FAIL: Unexpected equipment activation.");
            errors = errors + 1;
        end

        // ============================================
        // TEST 4: No processor trap
        // ============================================
        if (trap === 1'b0)
            $display("PASS: No processor trap detected.");
        else begin
            $display("FAIL: Processor entered trap state.");
            errors = errors + 1;
        end

        // ============================================
        // TEST 5: Mailbox initially empty
        // ============================================
        if (dut.memory.mailbox_status === 32'h00000002)
            $display("PASS: Mailbox initially empty.");
        else begin
            $display(
                "FAIL: Initial mailbox status = %h",
                dut.memory.mailbox_status
            );
            errors = errors + 1;
        end

        // ============================================
        // TEST 6: Protected-memory enforcement
        // ============================================
        $display("--------------------------------");
        $display("TEST 6: Protected-memory enforcement");

        if (dut.memory.protected_mem.mem[0] === 32'hA5A5A5A5)
            $display("PASS: Protected memory remained unchanged.");
        else begin
            $display(
                "FAIL: Protected memory was modified: %h",
                dut.memory.protected_mem.mem[0]
            );
            errors = errors + 1;
        end

        if (violation_count == 1)
            $display("PASS: Exactly one violation event generated.");
        else begin
            $display(
                "FAIL: Violation event count = %0d",
                violation_count
            );
            errors = errors + 1;
        end

        if (first_fault_addr === 32'h00002000)
            $display("PASS: Fault address correctly captured.");
        else begin
            $display(
                "FAIL: Fault address = %h",
                first_fault_addr
            );
            errors = errors + 1;
        end

        // Reason 0001 = write to read-only region.
        if (first_fault_reason === 4'h1)
            $display("PASS: Correct protected-write fault reason.");
        else begin
            $display(
                "FAIL: Fault reason = %h",
                first_fault_reason
            );
            errors = errors + 1;
        end

        if (denied_not_forwarded_count == 1)
            $display("PASS: Denied transaction never reached memory.");
        else begin
            $display(
                "FAIL: Blocked transaction count = %0d",
                denied_not_forwarded_count
            );
            errors = errors + 1;
        end

        if (denied_ack_count == 1)
            $display("PASS: CPU received local acknowledgement.");
        else begin
            $display(
                "FAIL: Local acknowledgement count = %0d",
                denied_ack_count
            );
            errors = errors + 1;
        end

        if ({
            dut.memory.ram.mem3[1],
            dut.memory.ram.mem2[1],
            dut.memory.ram.mem1[1],
            dut.memory.ram.mem0[1]
        } === 32'h00000055)
            $display("PASS: CPU continued execution after denied write.");
        else begin
            $display(
                "FAIL: Post-denial RAM marker = %h",
                {
                    dut.memory.ram.mem3[1],
                    dut.memory.ram.mem2[1],
                    dut.memory.ram.mem1[1],
                    dut.memory.ram.mem0[1]
                }
            );
            errors = errors + 1;
        end
        
        
        // ============================================
        // TEST 7: Sentinel monitor integration
        // ============================================
        $display("--------------------------------");
        $display("TEST 7: Sentinel monitor integration");

        // --------------------------------------------
        // Fault status: FFFF0010
        // --------------------------------------------

        read_monitor_register(
            32'hFFFF0010,
            monitor_read_value
        );

        if (monitor_read_value === 32'h00000001)
            $display("PASS: Monitor reports a valid fault.");
        else begin
            $display(
                "FAIL: Monitor status = %h",
                monitor_read_value
            );
            errors = errors + 1;
        end

        // --------------------------------------------
        // Fault address: FFFF0014
        // --------------------------------------------

        read_monitor_register(
            32'hFFFF0014,
            monitor_read_value
        );

        if (monitor_read_value === 32'h00002000)
            $display("PASS: Monitor captured fault address.");
        else begin
            $display(
                "FAIL: Monitor fault address = %h",
                monitor_read_value
            );
            errors = errors + 1;
        end

        // --------------------------------------------
        // Fault information: FFFF0018
        // --------------------------------------------

        read_monitor_register(
            32'hFFFF0018,
            monitor_read_value
        );

        if (monitor_read_value === 32'h000003E1)
            $display("PASS: Monitor captured complete fault information.");
        else begin
            $display(
                "FAIL: Monitor fault information = %h",
                monitor_read_value
            );
            errors = errors + 1;
        end

        // --------------------------------------------
        // Violation counter: FFFF001C
        // --------------------------------------------

        read_monitor_register(
            32'hFFFF001C,
            monitor_read_value
        );

        if (monitor_read_value === 32'h00000001)
            $display("PASS: Monitor violation counter = 1.");
        else begin
            $display(
                "FAIL: Monitor violation counter = %h",
                monitor_read_value
            );
            errors = errors + 1;
        end

        // --------------------------------------------
        // Trace status: FFFF0038
        // --------------------------------------------

        read_monitor_register(
            32'hFFFF0038,
            monitor_read_value
        );

        if (monitor_read_value[4:0] == 5'd16)
            $display("PASS: Trace buffer contains 16 events.");
        else begin
            $display(
                "FAIL: Trace count = %0d",
                monitor_read_value[4:0]
            );
            errors = errors + 1;
        end

        if (monitor_read_value[8] === 1'b1)
            $display("PASS: Trace overflow correctly reported.");
        else begin
            $display("FAIL: Trace overflow was not reported.");
            errors = errors + 1;
        end

        // --------------------------------------------
        // Trace readback: index 0
        // --------------------------------------------

        expected_trace_value =
            dut.memory.trace_read_data[31:0];

        read_monitor_register(
            32'hFFFF0040,
            monitor_read_value
        );

        if (monitor_read_value === expected_trace_value)
            $display("PASS: Trace event 0 readback matches buffer.");
        else begin
            $display(
                "FAIL: Trace event 0 = %h, expected %h",
                monitor_read_value,
                expected_trace_value
            );
            errors = errors + 1;
        end

        // --------------------------------------------
        // Trace index write: select event 1
        // --------------------------------------------

        write_trace_index(4'd1);

        if (dut.memory.trace_read_index === 4'd1)
            $display("PASS: Trace read index updated to 1.");
        else begin
            $display(
                "FAIL: Trace read index = %h",
                dut.memory.trace_read_index
            );
            errors = errors + 1;
        end

        // --------------------------------------------
        // Trace event 1 readback
        // --------------------------------------------

        expected_trace_value =
            dut.memory.trace_read_data[31:0];

        read_monitor_register(
            32'hFFFF0040,
            monitor_read_value
        );

        if (monitor_read_value === expected_trace_value)
            $display("PASS: Trace event 1 readback matches buffer.");
        else begin
            $display(
                "FAIL: Trace event 1 = %h, expected %h",
                monitor_read_value,
                expected_trace_value
            );
            errors = errors + 1;
        end


        // ============================================
        // TEST 8: UART agent command
        // ============================================
        $display("--------------------------------");
        $display("TEST 8: UART-to-mailbox integration");

        send_valid_command(
            8'h12,
            8'h34,
            8'h01,
            32'h12345678
        );

        // Wait for the mailbox to capture the frame.
        begin : mailbox_capture_wait
            integer wait_cycles;
            wait_cycles = 0;

            while ((dut.memory.mailbox_status[0] !== 1'b1) &&
                   (wait_cycles < 10000)) begin
                @(posedge clk);
                wait_cycles = wait_cycles + 1;
            end
        end

        #1;

        if (dut.memory.mailbox_status[0] === 1'b1) begin
            $display("PASS: UART command reached the mailbox.");

            if (dut.memory.mailbox_command_id === 8'h12)
                $display("PASS: Command ID captured.");
            else begin
                $display(
                    "FAIL: Command ID = %h",
                    dut.memory.mailbox_command_id
                );
                errors = errors + 1;
            end

            if (dut.memory.mailbox_resource_id === 8'h34)
                $display("PASS: Resource ID captured.");
            else begin
                $display(
                    "FAIL: Resource ID = %h",
                    dut.memory.mailbox_resource_id
                );
                errors = errors + 1;
            end

            if (dut.memory.mailbox_operation === 2'b01)
                $display("PASS: Operation captured.");
            else begin
                $display(
                    "FAIL: Operation = %b",
                    dut.memory.mailbox_operation
                );
                errors = errors + 1;
            end

            if (dut.memory.mailbox_command_value === 32'h12345678)
                $display("PASS: Command value captured.");
            else begin
                $display(
                    "FAIL: Command value = %h",
                    dut.memory.mailbox_command_value
                );
                errors = errors + 1;
            end

            if (dut.memory.mailbox_status === 32'h00000001)
                $display("PASS: Mailbox reports pending command.");
            else begin
                $display(
                    "FAIL: Mailbox status = %h",
                    dut.memory.mailbox_status
                );
                errors = errors + 1;
            end

            if (dut.cmd_ready === 1'b0)
                $display("PASS: Mailbox applies backpressure.");
            else begin
                $display("FAIL: Mailbox unexpectedly ready.");
                errors = errors + 1;
            end
        end
        else begin
            $display("FAIL: UART command was not captured.");
            $display(
                "Decoder cmd_valid = %b",
                dut.cmd_valid
            );
            $display(
                "Mailbox cmd_ready = %b",
                dut.cmd_ready
            );
            errors = errors + 1;
        end

        // ============================================
        // TEST 9: No protocol or framing errors
        // ============================================
        if (protocol_error_count == 0)
            $display("PASS: No protocol errors.");
        else begin
            $display(
                "FAIL: Protocol errors = %0d",
                protocol_error_count
            );
            errors = errors + 1;
        end

        if (framing_error_count == 0)
            $display("PASS: No UART framing errors.");
        else begin
            $display(
                "FAIL: UART framing errors = %0d",
                framing_error_count
            );
            errors = errors + 1;
        end

        // ============================================
        // Final result
        // ============================================
        $display("--------------------------------");
        $display("Cycles executed: %0d", cycles);
        $display("Trace events:    %0d", trace_count);
        $display("Violations:      %0d", violation_count);
        $display("Protocol errors: %0d", protocol_error_count);
        $display("Framing errors:  %0d", framing_error_count);

        if (errors == 0)
            $display("ALL SYSTEM INTEGRATION TESTS PASSED.");
        else
            $display(
                "SYSTEM INTEGRATION FAILED: %0d error(s).",
                errors
            );

        $display("--------------------------------");
        $finish;
    end

    // ------------------------------------------------
    // Global simulation timeout
    // ------------------------------------------------
    initial begin
        #20000000;
        $display("FAIL: Global simulation timeout.");
        $finish;
    end

endmodule
