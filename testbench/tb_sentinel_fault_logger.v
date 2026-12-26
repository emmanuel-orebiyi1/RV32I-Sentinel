`timescale 1ns/1ps

module tb_sentinel_fault_logger;

  reg         clk;
  reg         resetn;

  reg         violation;
  reg  [31:0] fault_addr;
  reg  [3:0]  fault_reason;
  reg         mem_instr;
  reg  [3:0]  mem_wstrb;

  wire        fault_valid;
  wire [31:0] fault_addr_reg;
  wire [31:0] fault_info;

  integer errors;

  sentinel_fault_logger dut (
    .clk            (clk),
    .resetn         (resetn),

    .violation      (violation),
    .fault_addr     (fault_addr),
    .fault_reason   (fault_reason),
    .mem_instr      (mem_instr),
    .mem_wstrb      (mem_wstrb),

    .fault_valid    (fault_valid),
    .fault_addr_reg (fault_addr_reg),
    .fault_info     (fault_info)
  );

  always #10 clk = ~clk;

  task check;
    input             condition;
    input [8*100-1:0] message;
    begin
      if (condition)
        $display("PASS: %0s", message);
      else begin
        $display("FAIL: %0s", message);
        errors = errors + 1;
      end
    end
  endtask

  initial begin
    clk          = 1'b0;
    resetn       = 1'b0;

    violation    = 1'b0;
    fault_addr   = 32'h00000000;
    fault_reason = 4'h0;
    mem_instr    = 1'b0;
    mem_wstrb    = 4'b0000;

    errors       = 0;

    // ----------------------------------------
    // TEST 1: Reset state
    // ----------------------------------------
    repeat (2) @(posedge clk);
    #1;

    check(fault_valid === 1'b0,
          "Fault valid clears during reset.");

    check(fault_addr_reg === 32'h00000000,
          "Fault address clears during reset.");

    check(fault_info === 32'h00000000,
          "Fault information clears during reset.");

    // Release reset.
    @(negedge clk);
    resetn = 1'b1;

    // ----------------------------------------
    // TEST 2: No event, no capture
    // ----------------------------------------
    repeat (2) @(posedge clk);
    #1;

    check(fault_valid === 1'b0,
          "No fault is recorded without a violation.");

    // ----------------------------------------
    // TEST 3: Protected-memory write violation
    // ----------------------------------------
    @(negedge clk);
    violation    = 1'b1;
    fault_addr   = 32'h00002000;
    fault_reason = 4'h1;
    mem_instr    = 1'b0;
    mem_wstrb    = 4'b1111;

    @(posedge clk);
    #1;

    check(fault_valid === 1'b1,
          "Violation sets the sticky fault-valid flag.");

    check(fault_addr_reg === 32'h00002000,
          "Protected-write fault address captured.");

    check(fault_info === 32'h000003E1,
          "Protected-write fault information encoded.");

    // Deassert event. Captured information must persist.
    @(negedge clk);
    violation = 1'b0;

    repeat (3) @(posedge clk);
    #1;

    check(fault_valid === 1'b1,
          "Fault-valid remains asserted after event.");

    check(fault_addr_reg === 32'h00002000,
          "Fault address persists after event.");

    check(fault_info === 32'h000003E1,
          "Fault information persists after event.");

    // ----------------------------------------
    // TEST 4: A later violation updates record
    // ----------------------------------------
    @(negedge clk);
    violation    = 1'b1;
    fault_addr   = 32'hFFFF0004;
    fault_reason = 4'h2;
    mem_instr    = 1'b0;
    mem_wstrb    = 4'b0000;

    @(posedge clk);
    #1;

    check(fault_addr_reg === 32'hFFFF0004,
          "Latest violation replaces previous fault address.");

    check(fault_info === 32'h00000002,
          "Read violation information encoded correctly.");

    // ----------------------------------------
    // TEST 5: Instruction-fetch violation
    // ----------------------------------------
    @(negedge clk);
    violation    = 1'b1;
    fault_addr   = 32'h00002004;
    fault_reason = 4'h3;
    mem_instr    = 1'b1;
    mem_wstrb    = 4'b0000;

    @(posedge clk);
    #1;

    check(fault_addr_reg === 32'h00002004,
          "Instruction-fetch fault address captured.");

    check(fault_info === 32'h00000013,
          "Instruction-fetch fault information encoded.");

    // ----------------------------------------
    // Final result
    // ----------------------------------------
    @(negedge clk);
    violation = 1'b0;

    $display("--------------------------------");
    $display("Fault logger errors: %0d", errors);

    if (errors == 0)
      $display("ALL FAULT LOGGER TESTS PASSED.");
    else
      $display("FAULT LOGGER TESTS FAILED.");

    $display("--------------------------------");
    $finish;
  end

  // Global timeout
  initial begin
    #100000;
    $display("FAIL: Testbench timeout.");
    $finish;
  end

endmodule