`timescale 1ns/1ps

module tb_command_mailbox;

  reg         clk;
  reg         resetn;

  reg         cmd_valid;
  wire        cmd_ready;

  reg  [7:0]  cmd_id;
  reg  [7:0]  resource_id;
  reg  [1:0]  operation;
  reg  [31:0] command_value;

  reg         cpu_ack;

  wire [31:0] status;
  wire [7:0]  command_id;
  wire [7:0]  command_resource;
  wire [1:0]  command_operation;
  wire [31:0] command_value_out;

  integer errors;

  sentinel_command_mailbox dut (
    .clk               (clk),
    .resetn            (resetn),

    .cmd_valid         (cmd_valid),
    .cmd_ready         (cmd_ready),

    .cmd_id            (cmd_id),
    .resource_id       (resource_id),
    .operation         (operation),
    .command_value     (command_value),

    .cpu_ack           (cpu_ack),

    .status            (status),
    .command_id        (command_id),
    .command_resource  (command_resource),
    .command_operation (command_operation),
    .command_value_out (command_value_out)
  );

  always #5 clk = ~clk;

  initial begin
    clk           = 0;
    resetn        = 0;

    cmd_valid     = 0;
    cmd_id        = 0;
    resource_id   = 0;
    operation     = 0;
    command_value = 0;

    cpu_ack       = 0;
    errors        = 0;

    // TEST 1: Reset state
    #12;
    if (status === 32'h00000002 && cmd_ready === 1'b1)
      $display("PASS: Mailbox reset state.");
    else begin
      $display("FAIL: Mailbox reset state.");
      errors = errors + 1;
    end

    resetn = 1;

    // TEST 2: Submit first command
    @(negedge clk);
    cmd_valid     = 1;
    cmd_id        = 8'h01;
    resource_id   = 8'h10;
    operation     = 2'b01;
    command_value = 32'h00000001;

    @(posedge clk);
    #1;
    if ((status[0] === 1'b1) &&
        (cmd_ready === 1'b0) &&
        (command_id === 8'h01) &&
        (command_resource === 8'h10) &&
        (command_operation === 2'b01) &&
        (command_value_out === 32'h00000001))
      $display("PASS: Command captured correctly.");
    else begin
      $display("FAIL: Command capture.");
      errors = errors + 1;
    end

    // TEST 3: Prevent overwrite while pending
    @(negedge clk);
    cmd_id        = 8'h02;
    resource_id   = 8'h20;
    operation     = 2'b10;
    command_value = 32'h12345678;

    #1;
    if (cmd_ready === 1'b0)
      $display("PASS: Mailbox blocks overwrite.");
    else begin
      $display("FAIL: Mailbox accepted command while busy.");
      errors = errors + 1;
    end

    // Keep valid asserted through the next clock.
    @(posedge clk);
    #1;
    if ((command_id === 8'h01) &&
        (command_value_out === 32'h00000001))
      $display("PASS: Pending command remains unchanged.");
    else begin
      $display("FAIL: Pending command was overwritten.");
      errors = errors + 1;
    end

    // TEST 4: Acknowledge first command
    @(negedge clk);
    cmd_valid = 0;
    cpu_ack   = 1;

    @(posedge clk);
    #1;
    if ((status === 32'h00000002) &&
        (cmd_ready === 1'b1))
      $display("PASS: CPU acknowledgement clears pending.");
    else begin
      $display("FAIL: Acknowledgement failed.");
      errors = errors + 1;
    end

    // TEST 5: Accept second command
    @(negedge clk);
    cpu_ack   = 0;
    cmd_valid = 1;

    @(posedge clk);
    #1;
    if ((command_id === 8'h02) &&
        (command_resource === 8'h20) &&
        (command_operation === 2'b10) &&
        (command_value_out === 32'h12345678))
      $display("PASS: Second command accepted.");
    else begin
      $display("FAIL: Second command capture.");
      errors = errors + 1;
    end

    // TEST 6: Simultaneous acknowledgement and new command
    @(negedge clk);
    cpu_ack       = 1;
    cmd_valid     = 1;

    cmd_id        = 8'h03;
    resource_id   = 8'h30;
    operation     = 2'b01;
    command_value = 32'hAABBCCDD;

    @(posedge clk);
    #1;
    if ((status[0] === 1'b1) &&
        (command_id === 8'h03) &&
        (command_resource === 8'h30) &&
        (command_value_out === 32'hAABBCCDD))
      $display("PASS: Simultaneous acknowledgement and capture.");
    else begin
      $display("FAIL: Simultaneous handshake.");
      errors = errors + 1;
    end

    cpu_ack   = 0;
    cmd_valid = 0;

    $display("--------------------------------");
    if (errors == 0)
      $display("ALL MAILBOX TESTS PASSED.");
    else
      $display("MAILBOX TESTS FAILED: %0d error(s).", errors);
    $display("--------------------------------");

    $finish;
  end

endmodule