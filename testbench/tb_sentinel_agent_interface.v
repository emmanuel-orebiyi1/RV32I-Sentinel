
`timescale 1ns/1ps

module tb_sentinel_agent_interface;

    // =================================================
    // 1. SIGNAL DECLARATIONS
    // =================================================

    reg clk;
    reg resetn;
    reg uart_rx;
    reg cmd_ready;

    wire cmd_valid;

    wire [7:0] cmd_id;
    wire [7:0] resource_id;
    wire [1:0] operation;
    wire [31:0] command_value;

    wire protocol_error;
    wire uart_framing_error;

    localparam integer BIT_TIME = 8680;

    integer errors;
    integer protocol_errors;
    integer accepted_commands;

    // =================================================
    // 2. DUT INSTANTIATION
    // =================================================

    sentinel_agent_interface #(
        .CLK_FREQ(50000000),
        .BAUD_RATE(115200)
    ) dut (
        .clk(clk),
        .resetn(resetn),
        .uart_rx(uart_rx),

        .cmd_ready(cmd_ready),
        .cmd_valid(cmd_valid),

        .cmd_id(cmd_id),
        .resource_id(resource_id),
        .operation(operation),
        .command_value(command_value),

        .protocol_error(protocol_error),
        .uart_framing_error(uart_framing_error)
    );

    // =================================================
    // 3. CLOCK GENERATION
    // =================================================

    always #10 clk = ~clk;

    // =================================================
    // 4. EVENT MONITORING
    // =================================================

    always @(posedge clk) begin

        if (protocol_error)
            protocol_errors = protocol_errors + 1;

        if (cmd_valid && cmd_ready)
            accepted_commands = accepted_commands + 1;

    end

    // =================================================
    // 5. UART BYTE TRANSMISSION TASK
    // =================================================

    task send_uart_byte;

        input [7:0] value;
        input stop_bit;

        integer i;

        begin

            @(negedge clk);

            // Start bit
            uart_rx = 1'b0;
            #(BIT_TIME);

            // Eight data bits, LSB first
            for (i = 0; i < 8; i = i + 1) begin

                uart_rx = value[i];
                #(BIT_TIME);

            end

            // Stop bit
            uart_rx = stop_bit;
            #(BIT_TIME);

            // Return to idle
            uart_rx = 1'b1;
            #(BIT_TIME);

        end

    endtask

    // =================================================
    // 6. VALID COMMAND FRAME TRANSMISSION
    // =================================================

    task send_valid_command;

        input [7:0] id;
        input [7:0] resource;
        input [1:0] op;
        input [31:0] value;

        reg [7:0] checksum;

        begin

            checksum =
                id ^
                resource ^
                {6'b0, op} ^
                value[7:0] ^
                value[15:8] ^
                value[23:16] ^
                value[31:24];

            // Frame:
            // A5 | ID | RESOURCE | OP |
            // VALUE[7:0] | VALUE[15:8] |
            // VALUE[23:16] | VALUE[31:24] | CHECKSUM

            send_uart_byte(8'hA5, 1'b1);
            send_uart_byte(id, 1'b1);
            send_uart_byte(resource, 1'b1);
            send_uart_byte({6'b0, op}, 1'b1);

            send_uart_byte(value[7:0], 1'b1);
            send_uart_byte(value[15:8], 1'b1);
            send_uart_byte(value[23:16], 1'b1);
            send_uart_byte(value[31:24], 1'b1);

            send_uart_byte(checksum, 1'b1);

        end

    endtask

    // =================================================
    // 7. INVALID CHECKSUM FRAME
    // =================================================

    task send_bad_checksum_command;

        begin

            send_uart_byte(8'hA5, 1'b1);
            send_uart_byte(8'h11, 1'b1);
            send_uart_byte(8'h22, 1'b1);
            send_uart_byte(8'h01, 1'b1);

            send_uart_byte(8'h44, 1'b1);
            send_uart_byte(8'h33, 1'b1);
            send_uart_byte(8'h22, 1'b1);
            send_uart_byte(8'h11, 1'b1);

            // Deliberately incorrect checksum
            send_uart_byte(8'hFF, 1'b1);

        end

    endtask

    // =================================================
    // 8. SIMULATION TIMEOUT
    // =================================================

    initial begin

        #10000000;

        $display("----------------------------------------");
        $display("SIMULATION TIMEOUT.");
        $display("The testbench did not complete.");
        $display("Check UART reception and decoder state.");
        $display("----------------------------------------");

        $finish;

    end

    // =================================================
    // 9. MAIN TEST SEQUENCE
    // =================================================

    initial begin

        // ---------------------------------------------
        // INITIALIZATION
        // ---------------------------------------------

        clk = 1'b0;
        resetn = 1'b0;
        uart_rx = 1'b1;

        // Keep mailbox busy initially.
        // This allows us to inspect cmd_valid.
        cmd_ready = 1'b0;

        errors = 0;
        protocol_errors = 0;
        accepted_commands = 0;

        repeat (5) @(posedge clk);

        @(negedge clk);
        resetn = 1'b1;

        repeat (5) @(posedge clk);

        // ---------------------------------------------
        // TEST 1: VALID COMMAND RECEPTION
        // ---------------------------------------------

        $display("----------------------------------------");
        $display("TEST 1: Valid UART command");

        send_valid_command(
            8'h12,
            8'h34,
            2'b01,
            32'h12345678
        );

        wait (cmd_valid == 1'b1);

        #1;

        if (
            cmd_id == 8'h12 &&
            resource_id == 8'h34 &&
            operation == 2'b01 &&
            command_value == 32'h12345678
        ) begin

            $display("PASS: Valid command decoded correctly.");

        end else begin

            $display("FAIL: Command fields incorrect.");

            $display("ID:       %h", cmd_id);
            $display("Resource: %h", resource_id);
            $display("Operation:%h", operation);
            $display("Value:    %h", command_value);

            errors = errors + 1;

        end

        // Accept first command.
        @(negedge clk);
        cmd_ready = 1'b1;

        wait (cmd_valid == 1'b0);

        $display("PASS: Command accepted by mailbox.");

        // ---------------------------------------------
        // TEST 2: MAILBOX BACKPRESSURE
        // ---------------------------------------------

        $display("----------------------------------------");
        $display("TEST 2: Mailbox backpressure");

        @(negedge clk);
        cmd_ready = 1'b0;

        send_valid_command(
            8'h56,
            8'h78,
            2'b10,
            32'hAABBCCDD
        );

        wait (cmd_valid == 1'b1);

        #1;

        if (
            cmd_id == 8'h56 &&
            resource_id == 8'h78 &&
            operation == 2'b10 &&
            command_value == 32'hAABBCCDD
        ) begin

            $display("PASS: Second command decoded correctly.");

        end else begin

            $display("FAIL: Second command fields incorrect.");

            errors = errors + 1;

        end

        // Keep mailbox busy and verify stability.
        repeat (20) @(posedge clk);

        #1;

        if (
            cmd_valid &&
            cmd_id == 8'h56 &&
            resource_id == 8'h78 &&
            operation == 2'b10 &&
            command_value == 32'hAABBCCDD
        ) begin

            $display("PASS: Command held while mailbox is busy.");

        end else begin

            $display("FAIL: Command was not held.");

            errors = errors + 1;

        end

        // Release second command.
        @(negedge clk);
        cmd_ready = 1'b1;

        wait (cmd_valid == 1'b0);

        $display("PASS: Command released after mailbox became ready.");

        // ---------------------------------------------
        // TEST 3: INVALID CHECKSUM
        // ---------------------------------------------

        $display("----------------------------------------");
        $display("TEST 3: Checksum validation");

        send_bad_checksum_command();

        // Allow decoder to process the error pulse.
        repeat (20) @(posedge clk);

        #1;

        if (
            cmd_valid == 1'b0 &&
            protocol_errors == 1
        ) begin

            $display("PASS: Invalid checksum rejected.");

        end else begin

            $display("FAIL: Checksum rejection failed.");

            errors = errors + 1;

        end

        // ---------------------------------------------
        // TEST 4: INVALID OPERATION
        // ---------------------------------------------

        $display("----------------------------------------");
        $display("TEST 4: Operation validation");

        // Sync byte
        send_uart_byte(8'hA5, 1'b1);

        // Command ID
        send_uart_byte(8'h10, 1'b1);

        // Resource ID
        send_uart_byte(8'h20, 1'b1);

        // Invalid operation: upper six bits are nonzero.
        send_uart_byte(8'h04, 1'b1);

        repeat (20) @(posedge clk);

        #1;

        if (
            cmd_valid == 1'b0 &&
            protocol_errors == 2
        ) begin

            $display("PASS: Invalid operation rejected.");

        end else begin

            $display("FAIL: Invalid operation rejection failed.");

            errors = errors + 1;

        end

        // ---------------------------------------------
        // TEST 5: UART FRAMING ERROR
        // ---------------------------------------------

        $display("----------------------------------------");
        $display("TEST 5: UART framing error");

        // Begin a partial command.
        send_uart_byte(8'hA5, 1'b1);

        // Send byte with invalid stop bit.
        send_uart_byte(8'h33, 1'b0);

        repeat (20) @(posedge clk);

        #1;

        if (
            cmd_valid == 1'b0 &&
            protocol_errors == 3
        ) begin

            $display("PASS: Framing error aborts partial frame.");

        end else begin

            $display("FAIL: Framing error recovery failed.");

            errors = errors + 1;

        end

        // ---------------------------------------------
        // 10. FINAL TEST REPORT
        // ---------------------------------------------

        $display("----------------------------------------");

        if (errors == 0) begin

            $display("ALL AGENT INTERFACE TESTS PASSED.");

        end else begin

            $display(
                "AGENT INTERFACE TEST FAILED: %0d error(s).",
                errors
            );

        end

        $display("Protocol errors:   %0d", protocol_errors);
        $display("Accepted commands: %0d", accepted_commands);

        $display("----------------------------------------");

        $finish;

    end

endmodule
