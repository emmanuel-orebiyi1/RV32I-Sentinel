`timescale 1ns/1ps

module tb_sentinel_event_counter;

  reg         clk;
  reg         resetn;
  reg         violation;

  wire [31:0] event_count;

  integer errors;

  sentinel_event_counter dut (
    .clk         (clk),
    .resetn      (resetn),
    .violation   (violation),
    .event_count (event_count)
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
    clk       = 1'b0;
    resetn    = 1'b0;
    violation = 1'b0;
    errors    = 0;

    // ----------------------------------------
    // TEST 1: Reset
    // ----------------------------------------
    repeat (2) @(posedge clk);
    #1;

    check(event_count === 32'h00000000,
          "Reset clears event counter.");

    // Release reset.
    @(negedge clk);
    resetn = 1'b1;

    // ----------------------------------------
    // TEST 2: No violation
    // ----------------------------------------
    repeat (3) @(posedge clk);
    #1;

    check(event_count === 32'h00000000,
          "Counter remains unchanged without violations.");

    // ----------------------------------------
    // TEST 3: Single violation
    // ----------------------------------------
    @(negedge clk);
    violation = 1'b1;

    @(posedge clk);
    #1;

    check(event_count === 32'h00000001,
          "Single violation increments counter once.");

    // Deassert violation.
    @(negedge clk);
    violation = 1'b0;

    repeat (2) @(posedge clk);
    #1;

    check(event_count === 32'h00000001,
          "Counter holds value after violation ends.");

    // ----------------------------------------
    // TEST 4: Multiple distinct violations
    // ----------------------------------------
    @(negedge clk);
    violation = 1'b1;

    @(posedge clk);
    #1;

    @(negedge clk);
    violation = 1'b0;

    @(posedge clk);
    #1;

    @(negedge clk);
    violation = 1'b1;

    @(posedge clk);
    #1;

    check(event_count === 32'h00000003,
          "Three violation events produce count of three.");

    // ----------------------------------------
    // TEST 5: Consecutive asserted cycles
    // ----------------------------------------
    @(negedge clk);
    violation = 1'b1;

    repeat (3) @(posedge clk);
    #1;

    check(event_count === 32'h00000006,
          "Each asserted clock cycle increments counter.");

    @(negedge clk);
    violation = 1'b0;

    // ----------------------------------------
    // TEST 6: Saturation
    // ----------------------------------------
    // Testbench-only preload to exercise the
    // otherwise impractical 32-bit upper limit.
    @(negedge clk);
    dut.event_count = 32'hFFFFFFFF;
    violation       = 1'b1;

    @(posedge clk);
    #1;

    check(event_count === 32'hFFFFFFFF,
          "Counter saturates at maximum value.");

    @(negedge clk);
    violation = 1'b0;

    // ----------------------------------------
    // TEST 7: Reset after counting
    // ----------------------------------------
    resetn = 1'b0;

    @(posedge clk);
    #1;

    check(event_count === 32'h00000000,
          "Reset clears a previously saturated counter.");

    // ----------------------------------------
    // FINAL RESULT
    // ----------------------------------------
    $display("--------------------------------");
    $display("Event counter errors: %0d", errors);

    if (errors == 0)
      $display("ALL EVENT COUNTER TESTS PASSED.");
    else
      $display("EVENT COUNTER TESTS FAILED.");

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