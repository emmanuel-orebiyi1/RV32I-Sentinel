`timescale 1ns/1ps

module tb_sentinel_command_decoder;

  reg         clk;
  reg         resetn;

  reg  [7:0]  byte_data;
  reg         byte_valid;
  reg         uart_framing_error;

  reg         cmd_ready;

  wire        cmd_valid;
  wire [7:0]  cmd_id;
  wire [7:0]  resource_id;
  wire [1:0]  operation;
  wire [31:0] command_value;
  wire        protocol_error;

  integer errors;
  integer protocol_errors;

  sentinel_command_decoder dut (
    .clk                (clk),
    .resetn             (resetn),

    .byte_data          (byte_data),
    .byte_valid         (byte_valid),
    .uart_framing_error (uart_framing_error),

    .cmd_ready          (cmd_ready),
    .cmd_valid          (cmd_valid),

    .cmd_id             (cmd_id),
    .resource_id        (resource_id),
    .operation          (operation),
    .command_value      (command_value),

    .protocol_error     (protocol_error)
  );

  always #10 clk = ~clk;

  always @(posedge clk) begin
    if (protocol_error)
      protocol_errors = protocol_errors + 1;
  end

  task send_byte;
    input [7:0] value;
    begin
      @(negedge clk);
      byte_data  = value;
      byte_valid = 1'b1;

      @(negedge clk);
      byte_valid = 1'b0;
    end
  endtask

  task send_valid_frame;
    input [7:0]  id;
    input [7:0]  resource;
    input [7:0]  op;
    input [31:0] value;

    reg [7:0] check;
    begin
      check = id ^ resource ^ op ^
              value[7:0] ^ value[15:8] ^
              value[23:16] ^ value[31:24];

      send_byte(8'hA5);
      send_byte(id);
      send_byte(resource);
      send_byte(op);
      send_byte(value[7:0]);
      send_byte(value[15:8]);
      send_byte(value[23:16]);
      send_byte(value[31:24]);
      send_byte(check);
    end
  endtask

  initial begin
    clk                = 0;
    resetn             = 0;

    byte_data          = 0;
    byte_valid         = 0;
    uart_framing_error = 0;

    cmd_ready          = 0;

    errors             = 0;
    protocol_errors    = 0;

    repeat (5) @(posedge clk);
    @(negedge clk);
    resetn = 1;

    repeat (3) @(posedge clk);

    // TEST 1: Valid frame decoding.
    send_valid_frame(
      8'h12,
      8'h03,
      8'h01,
      32'h12345678
    );

    wait (cmd_valid == 1'b1);
    #1;

    if (cmd_id == 8'h12 &&
        resource_id == 8'h03 &&
        operation == 2'b01 &&
        command_value == 32'h12345678)
      $display("PASS: Valid command decoded correctly.");
    else begin
      $display("FAIL: Incorrect command fields.");
      errors = errors + 1;
    end

    // TEST 2: Command must remain stable while mailbox is busy.
    repeat (5) @(posedge clk);
    #1;

    if (cmd_valid &&
        cmd_id == 8'h12 &&
        resource_id == 8'h03 &&
        operation == 2'b01 &&
        command_value == 32'h12345678)
      $display("PASS: Command held while mailbox is busy.");
    else begin
      $display("FAIL: Command was not held.");
      errors = errors + 1;
    end

    // Accept the command.
    @(negedge clk);
    cmd_ready = 1'b1;

    @(negedge clk);
    cmd_ready = 1'b0;

    if (cmd_valid == 1'b0)
      $display("PASS: Parser released accepted command.");
    else begin
      $display("FAIL: Parser did not release command.");
      errors = errors + 1;
    end

    // TEST 3: Invalid checksum.
    send_byte(8'hA5);
    send_byte(8'h21);
    send_byte(8'h04);
    send_byte(8'h02);
    send_byte(8'h11);
    send_byte(8'h22);
    send_byte(8'h33);
    send_byte(8'h44);
    send_byte(8'h00); // Deliberately incorrect checksum.

    wait (protocol_errors == 1);
    #1;

    if (!cmd_valid)
      $display("PASS: Invalid checksum rejected.");
    else begin
      $display("FAIL: Bad checksum produced a command.");
      errors = errors + 1;
    end

    // TEST 4: Invalid operation encoding.
    send_byte(8'hA5);
    send_byte(8'h31);
    send_byte(8'h05);
    send_byte(8'h04); // Upper operation bits are nonzero.

    wait (protocol_errors == 2);
    #1;

    if (!cmd_valid)
      $display("PASS: Invalid operation rejected.");
    else begin
      $display("FAIL: Invalid operation produced a command.");
      errors = errors + 1;
    end

    // TEST 5: UART framing error aborts partial frame.
    send_byte(8'hA5);
    send_byte(8'h41);

    @(negedge clk);
    uart_framing_error = 1'b1;

    @(negedge clk);
    uart_framing_error = 1'b0;

    wait (protocol_errors == 3);
    #1;

    if (!cmd_valid)
      $display("PASS: UART framing error aborts partial frame.");
    else begin
      $display("FAIL: Partial frame was accepted.");
      errors = errors + 1;
    end

    $display("----------------------------------------");

    if (errors == 0)
      $display("ALL COMMAND DECODER TESTS PASSED.");
    else
      $display("COMMAND DECODER TEST FAILED: %0d error(s).", errors);

    $display("Protocol errors detected: %0d", protocol_errors);
    $display("----------------------------------------");

    $finish;
  end

endmodule