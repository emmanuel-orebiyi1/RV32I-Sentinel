`timescale 1ns/1ps

module tb_sentinel_trace_capture;

  reg         clk;
  reg         resetn;

  reg         capture_enable;
  reg         trace_valid;
  reg  [35:0] trace_data;

  reg         trace_clear;
  reg  [3:0]  trace_read_index;

  wire [4:0]  trace_count;
  wire        trace_overflow;
  wire [35:0] trace_read_data;

  integer errors;
  integer i;

  sentinel_trace_capture dut (
    .clk              (clk),
    .resetn           (resetn),

    .capture_enable   (capture_enable),
    .trace_valid      (trace_valid),
    .trace_data       (trace_data),

    .trace_clear      (trace_clear),
    .trace_read_index (trace_read_index),

    .trace_count      (trace_count),
    .trace_overflow   (trace_overflow),
    .trace_read_data  (trace_read_data)
  );

  always #10 clk = ~clk;

  task check;
    input             condition;
    input [8*100-1:0] message;
    begin
      if (condition) begin
        $display("PASS: %0s", message);
      end
      else begin
        $display("FAIL: %0s", message);
        errors = errors + 1;
      end
    end
  endtask

  task send_event;
    input [35:0] value;
    begin
      @(negedge clk);
      trace_valid = 1'b1;
      trace_data  = value;

      @(posedge clk);
      #1;
      trace_valid = 1'b0;
    end
  endtask

  task read_event;
    input [3:0] index;
    begin
      trace_read_index = index;
      #1;
    end
  endtask

  initial begin
    clk              = 1'b0;
    resetn           = 1'b0;

    capture_enable   = 1'b1;
    trace_valid      = 1'b0;
    trace_data       = 36'd0;

    trace_clear      = 1'b0;
    trace_read_index = 4'd0;

    errors           = 0;

    $display("--------------------------------");
    $display("SENTINEL TRACE CAPTURE TESTS");
    $display("--------------------------------");

    // TEST 1: Reset
    #25;
    resetn = 1'b1;
    #2;

    check(trace_count == 5'd0,
          "Reset clears trace count.");

    check(trace_overflow == 1'b0,
          "Reset clears overflow flag.");

    check(trace_read_data == 36'd0,
          "Empty buffer returns zero.");

    // TEST 2: Capture three events
    $display("TEST 2: Basic event capture");

    send_event(36'h000000111);
    send_event(36'h000000222);
    send_event(36'h000000333);

    check(trace_count == 5'd3,
          "Three events captured.");

    check(trace_overflow == 1'b0,
          "No overflow before buffer fills.");

    read_event(4'd0);
    check(trace_read_data == 36'h000000111,
          "First event is oldest.");

    read_event(4'd1);
    check(trace_read_data == 36'h000000222,
          "Second event is correctly stored.");

    read_event(4'd2);
    check(trace_read_data == 36'h000000333,
          "Third event is correctly stored.");

    read_event(4'd3);
    check(trace_read_data == 36'd0,
          "Invalid read index returns zero.");

    // TEST 3: Capture disabled
    $display("TEST 3: Capture enable");

    @(negedge clk);
    capture_enable = 1'b0;
    trace_valid    = 1'b1;
    trace_data     = 36'h000000444;

    @(posedge clk);
    #1;

    trace_valid = 1'b0;

    check(trace_count == 5'd3,
          "Disabled capture does not increment count.");

    read_event(4'd2);
    check(trace_read_data == 36'h000000333,
          "Disabled capture does not overwrite buffer.");

    @(negedge clk);
    capture_enable = 1'b1;

    // TEST 4: Fill remaining entries
    $display("TEST 4: Buffer capacity");

    for (i = 0; i < 13; i = i + 1) begin
      send_event(36'h000001000 + i);
    end

    check(trace_count == 5'd16,
          "Buffer count reaches sixteen.");

    check(trace_overflow == 1'b0,
          "Filling the buffer does not yet set overflow.");

    // TEST 5: Circular overwrite
    $display("TEST 5: Circular overwrite");

    send_event(36'h00000ABCD);

    check(trace_count == 5'd16,
          "Count remains sixteen after overwrite.");

    check(trace_overflow == 1'b1,
          "Overflow indicates an overwritten event.");

    read_event(4'd0);
    check(trace_read_data == 36'h000000222,
          "Oldest retained event advances after overwrite.");

    read_event(4'd15);
    check(trace_read_data == 36'h00000ABCD,
          "Newest event is available at final index.");

    // TEST 6: Clear
    $display("TEST 6: Trace clear");

    @(negedge clk);
    trace_clear = 1'b1;

    @(posedge clk);
    #1;
    trace_clear = 1'b0;

    check(trace_count == 5'd0,
          "Clear resets trace count.");

    check(trace_overflow == 1'b0,
          "Clear resets overflow flag.");

    read_event(4'd0);
    check(trace_read_data == 36'd0,
          "Cleared buffer is logically empty.");

    $display("--------------------------------");

    if (errors == 0) begin
      $display("ALL TRACE CAPTURE TESTS PASSED.");
    end
    else begin
      $display("TRACE CAPTURE TESTS FAILED: %0d errors.",
               errors);
    end

    $display("Errors: %0d", errors);
    $display("--------------------------------");

    $finish;
  end

endmodule