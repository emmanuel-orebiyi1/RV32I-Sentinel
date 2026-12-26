
`timescale 1ns/1ps

module tb_sentinel_memory;

    reg clk;
    reg resetn;

    // CPU memory interface
    reg         mem_valid;
    reg         mem_instr;
    wire        mem_ready;
    reg  [31:0] mem_addr;
    reg  [31:0] mem_wdata;
    reg  [3:0]  mem_wstrb;
    wire [31:0] mem_rdata;

    // External agent interface
    reg         cmd_valid;
    wire        cmd_ready;
    reg  [7:0]  cmd_id;
    reg  [7:0]  resource_id;
    reg  [1:0]  operation;
    reg  [31:0] command_value;

    // Physical I/O
    reg  [7:0] sensor_switches;
    wire       equipment_led;
    wire [6:0] HEX0, HEX1, HEX2, HEX3;

    integer errors;

    // DUT
    sentinel_memory dut (
        .clk(clk),
        .resetn(resetn),

        .mem_valid(mem_valid),
        .mem_instr(mem_instr),
        .mem_ready(mem_ready),
        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),
        .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata),

        .cmd_valid(cmd_valid),
        .cmd_ready(cmd_ready),
        .cmd_id(cmd_id),
        .resource_id(resource_id),
        .operation(operation),
        .command_value(command_value),

        .sensor_switches(sensor_switches),

        .equipment_led(equipment_led),

        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3)
    );

    always #10 clk = ~clk;

    // ----------------------------------------
    // CPU-style bus read transaction
    // ----------------------------------------
    task bus_read;
        input [31:0] address;
        begin
            @(negedge clk);
            mem_valid = 1'b1;
            mem_instr = 1'b0;
            mem_addr  = address;
            mem_wstrb = 4'b0000;
            mem_wdata = 32'b0;

            #1;

            if (mem_ready !== 1'b1)
                $display("WARNING: Read transaction not ready.");

            @(posedge clk);
            #1;
            mem_valid = 1'b0;
        end
    endtask

    // ----------------------------------------
    // CPU-style bus write transaction
    // ----------------------------------------
    task bus_write;
        input [31:0] address;
        input [31:0] data;
        input [3:0]  strobe;
        begin
            @(negedge clk);
            mem_valid = 1'b1;
            mem_instr = 1'b0;
            mem_addr  = address;
            mem_wdata = data;
            mem_wstrb = strobe;

            #1;

            if (mem_ready !== 1'b1)
                $display("WARNING: Write transaction not ready.");

            @(posedge clk);
            #1;
            mem_valid = 1'b0;
            mem_wstrb = 4'b0000;
        end
    endtask

    // ----------------------------------------
    // External command submission
    // ----------------------------------------
    task submit_command;
        input [7:0] id;
        input [7:0] resource;
        input [1:0] op;
        input [31:0] value;
        begin
            @(negedge clk);
            cmd_id        = id;
            resource_id   = resource;
            operation     = op;
            command_value = value;
            cmd_valid     = 1'b1;

            #1;

            if (cmd_ready !== 1'b1) begin
                $display("FAIL: Mailbox not ready for command.");
                errors = errors + 1;
            end

            @(posedge clk);
            #1;
            cmd_valid = 1'b0;
        end
    endtask

    // ----------------------------------------
    // Check helper
    // ----------------------------------------
    task check_read;
        input [31:0] address;
        input [31:0] expected;
        input [255:0] description;
        begin
            bus_read(address);

            if (mem_rdata === expected)
                $display("PASS: %0s", description);
            else begin
                $display("FAIL: %0s | Expected=%h Actual=%h",
                         description, expected, mem_rdata);
                errors = errors + 1;
            end
        end
    endtask

    // ----------------------------------------
    // Main test sequence
    // ----------------------------------------
    initial begin

        clk = 0;
        resetn = 0;

        mem_valid = 0;
        mem_instr = 0;
        mem_addr = 0;
        mem_wdata = 0;
        mem_wstrb = 0;

        cmd_valid = 0;
        cmd_id = 0;
        resource_id = 0;
        operation = 0;
        command_value = 0;

        sensor_switches = 8'hA5;

        errors = 0;

        repeat (5) @(posedge clk);
        @(negedge clk);
        resetn = 1;

        // ====================================
        // TEST 1: ROM read
        // ====================================
        check_read(
            32'h00000000,
            32'h00500093,
            "ROM firmware read"
        );

        // ====================================
        // TEST 2: Operational RAM write/read
        // ====================================
        bus_write(
            32'h00001000,
            32'hAABBCCDD,
            4'b1111
        );

        check_read(
            32'h00001000,
            32'hAABBCCDD,
            "Operational RAM write/read"
        );

        // ====================================
        // TEST 3: Protected RAM write/read
        // ====================================
        bus_write(
            32'h00002000,
            32'h12345678,
            4'b1111
        );

        check_read(
            32'h00002000,
            32'h12345678,
            "Protected RAM write/read (pre-enforcement)"
        );

        // ====================================
        // TEST 4: Sensor input
        // ====================================
        check_read(
            32'hFFFF0000,
            32'h000000A5,
            "Sensor input read"
        );

        // ====================================
        // TEST 5: Equipment control
        // ====================================
        bus_write(
            32'hFFFF0004,
            32'h00000001,
            4'b0001
        );

        if (equipment_led === 1'b1)
            $display("PASS: Equipment activated.");
        else begin
            $display("FAIL: Equipment activation.");
            errors = errors + 1;
        end

        bus_write(
            32'hFFFF0004,
            32'h00000000,
            4'b0001
        );

        if (equipment_led === 1'b0)
            $display("PASS: Equipment deactivated.");
        else begin
            $display("FAIL: Equipment deactivation.");
            errors = errors + 1;
        end

        // ====================================
        // TEST 6: Mailbox reset state
        // ====================================
        check_read(
            32'hFFFF0020,
            32'h00000002,
            "Mailbox initially empty"
        );

        if (cmd_ready === 1'b1)
            $display("PASS: Mailbox ready for command.");
        else begin
            $display("FAIL: Mailbox not ready after reset.");
            errors = errors + 1;
        end

        // ====================================
        // TEST 7: Submit first command
        // ====================================
        submit_command(
            8'h11,
            8'h02,
            2'b01,
            32'h00000001
        );

        check_read(
            32'hFFFF0020,
            32'h00000001,
            "Mailbox reports pending command"
        );

        // ====================================
        // TEST 8: Read command fields
        // ====================================
        check_read(
            32'hFFFF0024,
            32'h00000011,
            "Command ID read"
        );

        check_read(
            32'hFFFF0028,
            32'h00000002,
            "Resource ID read"
        );

        check_read(
            32'hFFFF002C,
            32'h00000001,
            "Operation read"
        );

        check_read(
            32'hFFFF0030,
            32'h00000001,
            "Command value read"
        );

        // ====================================
        // TEST 9: Prevent command overwrite
        // ====================================
        @(negedge clk);
        cmd_id        = 8'h22;
        resource_id   = 8'h03;
        operation     = 2'b10;
        command_value = 32'hDEADBEEF;
        cmd_valid     = 1'b1;

        #1;

        if (cmd_ready === 1'b0)
            $display("PASS: Pending mailbox blocks overwrite.");
        else begin
            $display("FAIL: Mailbox accepted overwrite.");
            errors = errors + 1;
        end

        @(posedge clk);
        #1;
        cmd_valid = 1'b0;

        check_read(
            32'hFFFF0030,
            32'h00000001,
            "Original command value remains unchanged"
        );

        // ====================================
        // TEST 10: Acknowledge first command
        // ====================================
        bus_write(
            32'hFFFF0034,
            32'h00000001,
            4'b0001
        );

        check_read(
            32'hFFFF0020,
            32'h00000002,
            "Mailbox empty after acknowledgement"
        );

        if (cmd_ready === 1'b1)
            $display("PASS: Mailbox ready after acknowledgement.");
        else begin
            $display("FAIL: Mailbox did not become ready.");
            errors = errors + 1;
        end

        // ====================================
        // TEST 11: Submit second command
        // ====================================
        submit_command(
            8'h22,
            8'h03,
            2'b10,
            32'hDEADBEEF
        );

        check_read(
            32'hFFFF0020,
            32'h00000001,
            "Second command captured"
        );

        check_read(
            32'hFFFF0024,
            32'h00000022,
            "Second command ID"
        );

        check_read(
            32'hFFFF0028,
            32'h00000003,
            "Second resource ID"
        );

        check_read(
            32'hFFFF002C,
            32'h00000002,
            "Second operation"
        );

        check_read(
            32'hFFFF0030,
            32'hDEADBEEF,
            "Second command value"
        );

        // ====================================
        // Final result
        // ====================================
        $display("--------------------------------");
        if (errors == 0)
            $display("ALL SENTINEL MEMORY TESTS PASSED.");
        else
            $display("SENTINEL MEMORY TEST FAILED: %0d error(s).",
                     errors);
        $display("--------------------------------");

        $finish;
    end

endmodule
