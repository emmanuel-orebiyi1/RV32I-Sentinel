`timescale 1ns/1ps

module tb_sentinel_monitor;

  reg         clk;
  reg         resetn;

  reg         violation;
  reg  [31:0] fault_addr;
  reg  [3:0]  fault_reason;
  reg         mem_instr;
  reg  [3:0]  mem_wstrb;

  reg         trace_valid;
  reg  [35:0] trace_data;

  reg         trace_enable;
  reg         trace_clear;
  reg  [3:0]  trace_read_index;

  wire        fault_valid;
  wire [31:0] fault_addr_reg;
  wire [31:0] fault_info;

  wire [31:0] event_count;

  wire [4:0]  trace_count;
  wire        trace_overflow;
  wire [35:0] trace_read_data;

  integer errors;

  sentinel_monitor dut (
    .clk              (clk),
    .resetn           (resetn),

    .violation        (violation),
    .fault_addr       (fault_addr),
    .fault_reason     (fault_reason),
    .mem_instr        (mem_instr),
    .mem_wstrb        (mem_wstrb),

    .trace_valid      (trace_valid),
    .trace_data       (trace_data),

    .trace_enable     (trace_enable),
    .trace_clear      (trace_clear),
    .trace_read_index (trace_read_index),

    .fault_valid      (fault_valid),
    .fault_addr_reg   (fault_addr_reg),
    .fault_info       (fault_info),

    .event_count      (event_count),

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

  task send_violation;
    input [31:0] address;
    input [3:0]  reason;
    input        instruction;
    input [3:0]  strobes;
    begin
      @(negedge clk);
      violation    = 1'b1;
      fault_addr   = address;
      fault_reason = reason;
      mem_instr    = instruction;
      mem_wstrb    = strobes;

      @(posedge clk);
      #1;
      violation = 1'b0;
    end
  endtask

  task send_trace;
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

  initial begin
    clk              = 1'b0;
    resetn           = 1'b0;

    violation        = 1'b0;
    fault_addr       = 32'd0;
    fault_reason     = 4'd0;
    mem_instr        = 1'b0;
    mem_wstrb        = 4'd0;

    trace_valid      = 1'b0;
    trace_data       = 36'd0;

    trace_enable     = 1'b1;
    trace_clear      = 1'b0;
    trace_read_index = 4'd0;

    errors           = 0;

    $display("--------------------------------");
    $display("SENTINEL MONITOR INTEGRATION TESTS");
    $display("--------------------------------");

    // TEST 1: Reset
    #25;
    resetn = 1'b1;
    #2;

    check(fault_valid == 1'b0,
          "Fault logger reset.");

    check(event_count == 32'd0,
          "Event counter reset.");

    check(trace_count == 5'd0,
          "Trace buffer reset.");

    check(trace_overflow == 1'b0,
          "Trace overflow reset.");

    // TEST 2: First security violation
    $display("TEST 2: Fault monitoring");

    send_violation(
      32'h00002000,
      4'h1,
      1'b0,
      4'b1111
    );

    check(fault_valid == 1'b1,
          "Fault logger marks fault as valid.");

    check(fault_addr_reg == 32'h00002000,
          "Fault address captured.");

    check(fault_info[3:0] == 4'h1,
          "Fault reason captured.");

    check(fault_info[5] == 1'b1,
          "Write operation recorded.");

    check(fault_info[4] == 1'b0,
          "Data access identified correctly.");

    check(fault_info[9:6] == 4'b1111,
          "Write strobes captured.");

    check(event_count == 32'd1,
          "First violation counted.");

    // TEST 3: Subsequent violation
    $display("TEST 3: Multiple violation events");

    send_violation(
      32'hFFFF0000,
      4'h1,
      1'b0,
      4'b0001
    );

    check(event_count == 32'd2,
          "Second violation counted.");

    check(fault_addr_reg == 32'hFFFF0000,
          "Latest fault address replaces previous address.");

    check(fault_info[9:6] == 4'b0001,
          "Latest fault information captured.");

    // TEST 4: Processor trace capture
    $display("TEST 4: Processor trace monitoring");

    send_trace(36'h000000111);
    send_trace(36'h000000222);
    send_trace(36'h000000333);

    check(trace_count == 5'd3,
          "Three processor trace events captured.");

    trace_read_index = 4'd0;
    #1;
    check(trace_read_data == 36'h000000111,
          "Oldest trace event readable.");

    trace_read_index = 4'd2;
    #1;
    check(trace_read_data == 36'h000000333,
          "Newest trace event readable.");

    check(trace_overflow == 1'b0,
          "Trace buffer has not overflowed.");

    // TEST 5: Trace capture disable
    $display("TEST 5: Trace capture control");

    @(negedge clk);
    trace_enable = 1'b0;
    trace_valid  = 1'b1;
    trace_data   = 36'h000000444;

    @(posedge clk);
    #1;
    trace_valid = 1'b0;

    check(trace_count == 5'd3,
          "Disabled trace capture does not change count.");

    // TEST 6: Trace clear
    $display("TEST 6: Trace clear");

    @(negedge clk);
    trace_clear = 1'b1;

    @(posedge clk);
    #1;
    trace_clear = 1'b0;

    check(trace_count == 5'd0,
          "Trace clear resets buffer count.");

    check(trace_overflow == 1'b0,
          "Trace clear resets overflow.");

    // Verify fault history and event count remain intact.
    check(fault_valid == 1'b1,
          "Trace clear does not erase fault history.");

    check(event_count == 32'd2,
          "Trace clear does not reset event counter.");

    $display("--------------------------------");

    if (errors == 0) begin
      $display("ALL SENTINEL MONITOR TESTS PASSED.");
    end
    else begin
      $display("SENTINEL MONITOR TESTS FAILED: %0d errors.",
               errors);
    end

    $display("Errors: %0d", errors);
    $display("--------------------------------");

    $finish;
  end

endmodule